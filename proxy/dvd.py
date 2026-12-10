"""DVD playback for the proxy, through libdvdnav (ctypes, no extra Python
packages). libdvdread decrypts CSS-protected discs by itself when libdvdcss
is installed (Debian: the libdvd-pkg package builds it).

One drive, one session: the DVD virtual machine runs here. The Roku shows
menus as still pictures (rendered with ffmpeg, subpictures included) with the
button areas, and sends the remote's keys; titles are streamed as MPEG-2 PS
and converted to H.264 like recordings.

Session states:
    menu     a menu is waiting for a button (picture + buttons)
    play     a title is playing (or ready to): stream it
    stopped  the disc's program ended
    pending  the VM has moved on; advance() reads on to the next state
"""
import atexit
import ctypes
import ctypes.util
import fcntl
import logging
import os
import re
import secrets
import shutil
import subprocess
import tempfile
import threading
import time

log = logging.getLogger("tvh-proxy.dvd")

# events from dvdnav_get_next_block
BLOCK_OK, NOP, STILL_FRAME, SPU_STREAM_CHANGE, AUDIO_STREAM_CHANGE = 0, 1, 2, 3, 4
VTS_CHANGE, CELL_CHANGE, NAV_PACKET, STOP, HIGHLIGHT = 5, 6, 7, 8, 9
SPU_CLUT_CHANGE, HOP_CHANNEL, WAIT = 10, 12, 13
OK = 1
MENU_ESCAPE, MENU_TITLE, MENU_ROOT = 0, 2, 3
# audio formats (dvdnav_audio_stream_format) -> MPEG-PS stream id of physical stream 0
AUDIO_IDS = {0: (0x80, "ac3"), 2: (0x1C0, "mp2"), 3: (0x1C0, "mp2"),
             4: (0xA0, "lpcm"), 6: (0x88, "dts")}
# Linux CD-ROM ioctls
CDROMEJECT, CDROM_MEDIA_CHANGED, CDROM_DRIVE_STATUS, CDROM_LOCKDOOR = 0x5309, 0x5325, 0x5326, 0x5329
CDSL_CURRENT = 0x7FFFFFFF
DRIVE_STATES = {1: "nodisc", 2: "open", 3: "notready", 4: "ok"}

MENU_MAX_BYTES = 12 << 20     # motion menus: read at most this much
MENU_MAX_SECONDS = 25


class HighlightArea(ctypes.Structure):
    _fields_ = [("palette", ctypes.c_uint32), ("sx", ctypes.c_uint16), ("sy", ctypes.c_uint16),
                ("ex", ctypes.c_uint16), ("ey", ctypes.c_uint16), ("pts", ctypes.c_uint32),
                ("buttonN", ctypes.c_uint32)]


class CellChange(ctypes.Structure):
    _fields_ = [("cellN", ctypes.c_int), ("pgN", ctypes.c_int), ("cell_length", ctypes.c_int64),
                ("pg_length", ctypes.c_int64), ("pgc_length", ctypes.c_int64),
                ("cell_start", ctypes.c_int64), ("pg_start", ctypes.c_int64)]


class DvdError(Exception):
    pass


# ---------- Subpictures (menu buttons are often drawn in them) ----------
# ffmpeg's DVD subtitle decoder gives a menu's subpicture no display time,
# so it never shows on the picture: decode it here instead.

def spu_packet(data, sub_id):
    """The last complete subpicture packet of stream sub_id (0x20-0x3f)
    in MPEG-PS data, or None."""
    last, cur, need = None, bytearray(), 0
    for pos in range(0, len(data) - 2047, 2048):
        pack = data[pos:pos + 2048]
        if pack[:4] != b"\x00\x00\x01\xba":
            continue
        i = 14 + (pack[13] & 7)
        while i + 6 <= len(pack) and pack[i:i + 3] == b"\x00\x00\x01":
            sid = pack[i + 3]
            plen = (pack[i + 4] << 8) | pack[i + 5]
            end = i + 6 + plen
            if sid == 0xBD and i + 9 <= len(pack):
                start = i + 9 + pack[i + 8]
                if start < end and pack[start] == sub_id:
                    chunk = pack[start + 1:end]
                    if not cur:
                        need = (chunk[0] << 8) | chunk[1] if len(chunk) >= 2 else 0
                    cur += chunk
                    if need and len(cur) >= need:
                        last, cur, need = bytes(cur[:need]), bytearray(), 0
            i = end
    return last


def spu_rgba(pkt, clut, width, height):
    """Draws a subpicture packet as raw RGBA (width x height), or None."""
    if not pkt or len(pkt) < 4:
        return None
    size = len(pkt)
    dcsq = (pkt[2] << 8) | pkt[3]
    colors = [0, 1, 2, 3]
    alpha = [0, 15, 15, 15]
    area = None
    offsets = None
    seen = set()
    while dcsq + 4 <= size and dcsq not in seen:
        seen.add(dcsq)
        nxt = (pkt[dcsq + 2] << 8) | pkt[dcsq + 3]
        i = dcsq + 4
        stop = False
        while i < size:
            cmd = pkt[i]
            if cmd == 0xFF:
                break
            elif cmd in (0x00, 0x01):
                i += 1
            elif cmd == 0x02:
                stop = True
                i += 1
            elif cmd == 0x03 and i + 2 < size:
                b0, b1 = pkt[i + 1], pkt[i + 2]
                colors = [b1 & 15, b1 >> 4, b0 & 15, b0 >> 4]
                i += 3
            elif cmd == 0x04 and i + 2 < size:
                b0, b1 = pkt[i + 1], pkt[i + 2]
                alpha = [b1 & 15, b1 >> 4, b0 & 15, b0 >> 4]
                i += 3
            elif cmd == 0x05 and i + 6 < size:
                b = pkt[i + 1:i + 7]
                x1, x2 = (b[0] << 4) | (b[1] >> 4), ((b[1] & 15) << 8) | b[2]
                y1, y2 = (b[3] << 4) | (b[4] >> 4), ((b[4] & 15) << 8) | b[5]
                area = (x1, y1, x2, y2)
                i += 7
            elif cmd == 0x06 and i + 4 < size:
                offsets = ((pkt[i + 1] << 8) | pkt[i + 2], (pkt[i + 3] << 8) | pkt[i + 4])
                i += 5
            elif cmd == 0x07 and i + 2 < size:
                i += 1 + ((pkt[i + 1] << 8) | pkt[i + 2])
            else:
                break
        if stop or nxt == dcsq:
            break
        dcsq = nxt
    if not area or not offsets or not clut or not any(alpha):
        return None
    x1, y1, x2, y2 = area
    w, h = x2 - x1 + 1, y2 - y1 + 1
    if w <= 0 or h <= 0 or x1 >= width or y1 >= height:
        return None
    pixel = []
    for k in range(4):
        rgb = bytes.fromhex(clut[colors[k]])
        pixel.append(rgb + bytes([alpha[k] * 17]))
    out = bytearray(width * height * 4)
    pos = [offsets[0] * 2, offsets[1] * 2]   # in nibbles, per field

    def nibble(f):
        p = pos[f]
        pos[f] = p + 1
        if p // 2 >= size:
            return 0
        b = pkt[p // 2]
        return (b >> 4) if p % 2 == 0 else (b & 15)

    for row in range(h):
        f = row & 1
        x = 0
        while x < w:
            v = nibble(f)
            if v < 0x4:
                v = (v << 4) | nibble(f)
                if v < 0x10:
                    v = (v << 4) | nibble(f)
                    if v < 0x40:
                        v = (v << 4) | nibble(f)
            n, c = v >> 2, v & 3
            if n == 0 or x + n > w:
                n = w - x   # to the end of the line
            if alpha[c]:
                y, xs = y1 + row, x1 + x
                if y < height and xs < width:
                    n2 = min(n, width - xs)
                    o = (y * width + xs) * 4
                    out[o:o + n2 * 4] = pixel[c] * n2
            x += n
        if pos[f] % 2:
            pos[f] += 1   # each line starts on a byte
    return bytes(out)


_lib = None


def lib():
    """libdvdnav with argument types set (DvdError if missing)."""
    global _lib
    if _lib is not None:
        return _lib
    name = os.environ.get("DVDNAV_LIB") or ctypes.util.find_library("dvdnav") or "libdvdnav.so.4"
    try:
        L = ctypes.CDLL(name)
    except OSError as ex:
        raise DvdError("libdvdnav is not installed (sudo apt install libdvdnav4): %s" % ex)
    P, I, U8, U32, U64 = ctypes.c_void_p, ctypes.c_int32, ctypes.c_uint8, ctypes.c_uint32, ctypes.c_uint64
    pI = ctypes.POINTER(ctypes.c_int32)
    sigs = {
        "dvdnav_open": (I, [ctypes.POINTER(P), ctypes.c_char_p]),
        "dvdnav_close": (I, [P]),
        "dvdnav_err_to_string": (ctypes.c_char_p, [P]),
        "dvdnav_set_region_mask": (I, [P, I]),
        "dvdnav_set_readahead_flag": (I, [P, I]),
        "dvdnav_set_PGC_positioning_flag": (I, [P, I]),
        "dvdnav_menu_language_select": (I, [P, ctypes.c_char_p]),
        "dvdnav_audio_language_select": (I, [P, ctypes.c_char_p]),
        "dvdnav_spu_language_select": (I, [P, ctypes.c_char_p]),
        "dvdnav_get_next_block": (I, [P, ctypes.c_char_p, pI, pI]),
        "dvdnav_still_skip": (I, [P]),
        "dvdnav_wait_skip": (I, [P]),
        "dvdnav_get_number_of_titles": (I, [P, pI]),
        "dvdnav_title_play": (I, [P, I]),
        "dvdnav_part_play": (I, [P, I, I]),
        "dvdnav_describe_title_chapters": (U32, [P, I, ctypes.POINTER(ctypes.POINTER(U64)),
                                                 ctypes.POINTER(U64)]),
        "dvdnav_menu_call": (I, [P, ctypes.c_int]),
        "dvdnav_current_title_info": (I, [P, pI, pI]),
        "dvdnav_current_title_program": (I, [P, pI, pI, pI]),
        "dvdnav_get_current_time": (ctypes.c_int64, [P]),
        "dvdnav_time_search": (I, [P, U64]),
        "dvdnav_get_current_highlight": (I, [P, pI]),
        "dvdnav_get_current_nav_pci": (P, [P]),
        "dvdnav_get_highlight_area": (I, [P, I, I, ctypes.POINTER(HighlightArea)]),
        "dvdnav_upper_button_select": (I, [P, P]),
        "dvdnav_lower_button_select": (I, [P, P]),
        "dvdnav_left_button_select": (I, [P, P]),
        "dvdnav_right_button_select": (I, [P, P]),
        "dvdnav_button_activate": (I, [P, P]),
        "dvdnav_button_select": (I, [P, P, I]),
        "dvdnav_get_title_string": (I, [P, ctypes.POINTER(ctypes.c_char_p)]),
        "dvdnav_get_video_aspect": (U8, [P]),
        "dvdnav_get_video_resolution": (I, [P, ctypes.POINTER(U32), ctypes.POINTER(U32)]),
        "dvdnav_audio_stream_format": (ctypes.c_uint16, [P, U8]),
        "dvdnav_audio_stream_channels": (ctypes.c_uint16, [P, U8]),
        "dvdnav_get_audio_logical_stream": (ctypes.c_int8, [P, U8]),
        "dvdnav_get_active_audio_stream": (ctypes.c_int8, [P]),
        "dvdnav_is_domain_vts": (ctypes.c_int8, [P]),
    }
    for fname, (res, args) in sigs.items():
        f = getattr(L, fname)
        f.restype, f.argtypes = res, args
    _lib = L
    return L


def have_dvdcss():
    """True when libdvdcss can be loaded (needed for encrypted discs)."""
    for name in ("libdvdcss.so.2", ctypes.util.find_library("dvdcss")):
        if not name:
            continue
        try:
            ctypes.CDLL(name)
            return True
        except OSError:
            pass
    return False


def ycrcb_to_rgb(v):
    """DVD palette entry (0x00YYCrCb) -> "rrggbb"."""
    y, cr, cb = (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF
    r = y + 1.402 * (cr - 128)
    g = y - 0.344136 * (cb - 128) - 0.714136 * (cr - 128)
    b = y + 1.772 * (cb - 128)
    return "%02x%02x%02x" % tuple(max(0, min(255, int(round(c)))) for c in (r, g, b))


class Dvd:
    def __init__(self, device):
        self.device = device
        self.lock = threading.RLock()
        self.nav = None
        self.state = "closed"
        self.error = ""
        self.disc = ""
        self.gen = 0               # bumped by every new request that moves the VM
        self.buf = ctypes.create_string_buffer(2048)
        self.event = ctypes.c_int32()
        self.length = ctypes.c_int32()
        self.clut = None           # 16 "rrggbb" strings, from SPU_CLUT_CHANGE
        self.menu = None           # last rendered menu (see render_menu)
        self.images = {}           # token -> jpeg bytes (last few)
        self.still_infinite = False
        self.pending_block = None  # a title's first block, read while looking for a menu
        self.spu_stream = 0        # the menu's subpicture stream (physical)
        self.pictures = {}         # (disc, title) -> {"crop": filter or "", "progressive": bool}
        self.tmp = tempfile.mkdtemp(prefix="tvh-dvd-")
        atexit.register(self.cleanup)

    # ---------- drive ----------

    def is_device(self):
        try:
            return os.path.exists(self.device) and not os.path.isdir(self.device) and \
                os.stat(self.device).st_mode & 0o170000 == 0o060000
        except OSError:
            return False

    def drive_status(self):
        """"ok", "nodisc", "open", "notready", "nodrive" or "noaccess".
        A disc swapped since the last look closes the session."""
        if not os.path.exists(self.device):
            return "nodrive"
        if not self.is_device():
            return "ok"   # a VIDEO_TS folder or an .iso (testing)
        try:
            fd = os.open(self.device, os.O_RDONLY | os.O_NONBLOCK)
        except PermissionError:
            return "noaccess"
        except OSError:
            return "nodrive"
        try:
            st = DRIVE_STATES.get(fcntl.ioctl(fd, CDROM_DRIVE_STATUS, CDSL_CURRENT), "notready")
            try:
                changed = fcntl.ioctl(fd, CDROM_MEDIA_CHANGED, CDSL_CURRENT)
            except OSError:
                changed = 0
        except OSError:
            st, changed = "notready", 0
        finally:
            os.close(fd)
        if (st != "ok" or changed) and self.nav is not None:
            log.info("disc changed or removed (%s): closing", st)
            self.close()
        return st

    def drive(self):
        """The drive alone (no reading), for the Roku's home menu."""
        with self.lock:
            return {"drive": self.drive_status(), "decrypt": have_dvdcss()}

    def eject(self):
        with self.lock:
            self.gen += 1
            self.close()
            if not self.is_device():
                return
            fd = os.open(self.device, os.O_RDONLY | os.O_NONBLOCK)
            try:
                try:
                    fcntl.ioctl(fd, CDROM_LOCKDOOR, 0)
                except OSError:
                    pass
                fcntl.ioctl(fd, CDROMEJECT, 0)
            finally:
                os.close(fd)

    # ---------- session ----------

    def open(self):
        L = lib()
        nav = ctypes.c_void_p()
        if L.dvdnav_open(ctypes.byref(nav), self.device.encode()) != OK or not nav.value:
            raise DvdError("cannot read the disc in %s" % self.device)
        L.dvdnav_set_region_mask(nav, 0xFF)
        L.dvdnav_set_readahead_flag(nav, 1)
        L.dvdnav_set_PGC_positioning_flag(nav, 1)
        for f in (L.dvdnav_menu_language_select, L.dvdnav_audio_language_select,
                  L.dvdnav_spu_language_select):
            f(nav, b"en")
        name = ctypes.c_char_p()
        self.disc = ""
        if L.dvdnav_get_title_string(nav, ctypes.byref(name)) == OK and name.value:
            self.disc = name.value.decode("latin-1").strip()
        self.nav = nav
        self.state = "pending"
        self.auto_menu = True   # see menu_first
        self.error = ""
        self.clut = None
        self.menu = None
        log.info("opened disc %r in %s", self.disc, self.device)

    def close(self):
        if self.nav is not None:
            lib().dvdnav_close(self.nav)
            self.nav = None
        self.state = "closed"
        self.menu = None

    def fail(self, msg):
        log.warning("dvd: %s", msg)
        self.close()
        self.state = "error"
        self.error = msg

    def ensure_open(self):
        if self.nav is None:
            self.open()

    def next_block(self):
        """(event, bytes or None) from the VM."""
        L = lib()
        if L.dvdnav_get_next_block(self.nav, self.buf, ctypes.byref(self.event),
                                   ctypes.byref(self.length)) != OK:
            raise DvdError("read error: %s" % (L.dvdnav_err_to_string(self.nav) or b"").decode())
        ev = self.event.value
        if ev == BLOCK_OK:
            return ev, self.buf.raw[:self.length.value]
        if ev == STILL_FRAME:
            self.still_infinite = ctypes.cast(self.buf, ctypes.POINTER(ctypes.c_int))[0] == 0xFF
        elif ev == SPU_STREAM_CHANGE:
            # physical_wide, physical_letterbox, ... (bit 7: hidden)
            ents = ctypes.cast(self.buf, ctypes.POINTER(ctypes.c_int))
            wide = lib().dvdnav_get_video_aspect(self.nav) == 3
            self.spu_stream = (ents[0] if wide else ents[1]) & 0x1F
        elif ev == SPU_CLUT_CHANGE:
            ents = ctypes.cast(self.buf, ctypes.POINTER(ctypes.c_uint32))
            self.clut = [ycrcb_to_rgb(ents[i]) for i in range(16)]
        return ev, None

    def in_title(self):
        return bool(lib().dvdnav_is_domain_vts(self.nav))

    def title_info(self):
        t, p = ctypes.c_int32(), ctypes.c_int32()
        if lib().dvdnav_current_title_info(self.nav, ctypes.byref(t), ctypes.byref(p)) != OK:
            return 0, 0
        return t.value, p.value

    def program(self):
        t, pgc, pg = ctypes.c_int32(), ctypes.c_int32(), ctypes.c_int32()
        lib().dvdnav_current_title_program(self.nav, ctypes.byref(t), ctypes.byref(pgc), ctypes.byref(pg))
        return (self.in_title(), t.value, pgc.value, pg.value)

    def current_time(self):
        return max(0, lib().dvdnav_get_current_time(self.nav)) / 90000.0

    def chapters(self, title):
        """(duration seconds, [chapter start seconds])."""
        L = lib()
        times = ctypes.POINTER(ctypes.c_uint64)()
        dur = ctypes.c_uint64()
        n = L.dvdnav_describe_title_chapters(self.nav, title, ctypes.byref(times), ctypes.byref(dur))
        starts = [0.0]
        if n and times:
            # times[i] is the end of chapter i
            starts += [times[i] / 90000.0 for i in range(n - 1)]
            ctypes.CDLL(None).free(times)
        return dur.value / 90000.0, starts

    def titles(self):
        n = ctypes.c_int32()
        if lib().dvdnav_get_number_of_titles(self.nav, ctypes.byref(n)) != OK:
            return []
        out = []
        for t in range(1, n.value + 1):
            dur, starts = self.chapters(t)
            out.append({"title": t, "duration": int(dur), "chapters": len(starts)})
        return out

    def buttons(self):
        """([[sx, sy, ex, ey], ...], selected button number or 0)."""
        L = lib()
        pci = L.dvdnav_get_current_nav_pci(self.nav)
        out = []
        if pci:
            area = HighlightArea()
            for b in range(1, 37):
                if L.dvdnav_get_highlight_area(pci, b, 0, ctypes.byref(area)) != OK:
                    break
                out.append([area.sx, area.sy, area.ex, area.ey])
        sel = ctypes.c_int32()
        L.dvdnav_get_current_highlight(self.nav, ctypes.byref(sel))
        return out, sel.value

    def video_shape(self):
        L = lib()
        w, h = ctypes.c_uint32(), ctypes.c_uint32()
        if L.dvdnav_get_video_resolution(self.nav, ctypes.byref(w), ctypes.byref(h)) != OK or not h.value:
            w.value, h.value = 720, 576
        wide = L.dvdnav_get_video_aspect(self.nav) == 3
        return w.value, h.value, wide

    def audio_tracks(self):
        """The title's audio tracks: [{"n": logical number, "lang": "en",
        "format": "ac3", "channels": 6}], and the logical number playing."""
        L = lib()
        tracks = []
        names = {0: "ac3", 2: "mp2", 3: "mp2", 4: "lpcm", 6: "dts", 7: "sdds"}
        phys_of = {}
        for phys in range(8):
            logical = L.dvdnav_get_audio_logical_stream(self.nav, phys)
            if logical >= 0 and logical not in phys_of:
                phys_of[logical] = phys
        for n in sorted(phys_of):
            fmt = L.dvdnav_audio_stream_format(self.nav, n)
            if fmt == 0xFFFF:
                continue
            code = L.dvdnav_audio_stream_to_lang(self.nav, n)
            lang = "" if code in (0, 0xFFFF) else (chr(code >> 8) + chr(code & 0xFF)).strip("\x00 ")
            ch = L.dvdnav_audio_stream_channels(self.nav, n)
            tracks.append({"n": n, "lang": lang, "format": names.get(fmt, "?"),
                           "channels": 0 if ch == 0xFFFF else ch, "phys": phys_of[n]})
        active = -1
        phys = L.dvdnav_get_active_audio_stream(self.nav)
        if phys >= 0:
            active = L.dvdnav_get_audio_logical_stream(self.nav, phys)
        return tracks, active

    def audio(self, track=-1):
        """(PS stream id, codec name) of audio track `track` (logical number;
        -1: the one the disc chose), or (None, None)."""
        L = lib()
        tracks, active = self.audio_tracks()
        if track < 0:
            track = active
        for t in tracks:
            if t["n"] == track:
                fmt = L.dvdnav_audio_stream_format(self.nav, t["n"])
                base, codec = AUDIO_IDS.get(fmt, (0x80, "ac3"))
                return base + t["phys"], codec
        phys = L.dvdnav_get_active_audio_stream(self.nav)
        if phys < 0:
            return None, None
        return 0x80 + phys, "ac3"

    # ---------- moving through menus ----------

    def advance(self):
        """Run the VM until a menu waits for a button, a title starts or the
        disc stops. Collects the menu's video to show as a picture."""
        L = lib()
        data = bytearray()
        began = time.monotonic()
        while True:
            ev, block = self.next_block()
            if ev == BLOCK_OK:
                if self.in_title():
                    # a title's first blocks: hand over to the stream
                    # (it re-reads from here after a time search)
                    self.state = "play"
                    self.pending_block = block
                    return
                data += block
                if len(data) >= MENU_MAX_BYTES or time.monotonic() - began > MENU_MAX_SECONDS:
                    break   # a motion menu: show what we have
                if len(data) >= (3 << 20) and len(data) % (256 << 10) < 2048 and self.buttons()[0]:
                    break   # motion menu with its buttons showing
            elif ev == CELL_CHANGE:
                if self.in_title():
                    self.state = "play"
                    self.pending_block = None
                    return
            elif ev == STILL_FRAME:
                buttons, _ = self.buttons()
                if buttons or self.still_infinite:
                    break
                L.dvdnav_still_skip(self.nav)   # a timed picture without buttons
            elif ev == WAIT:
                L.dvdnav_wait_skip(self.nav)
            elif ev == STOP:
                self.state = "stopped"
                return
        if data:
            self.render_menu(bytes(data))
        self.state = "menu"

    def render_menu(self, data):
        """Last frame of the menu's video, subpictures drawn on, as JPEG."""
        w, h, wide = self.video_shape()
        out_w = (h * 16 // 9) if wide else (h * 4 // 3)
        src = os.path.join(self.tmp, "menu.vob")
        jpg = os.path.join(self.tmp, "menu.jpg")
        spu = os.path.join(self.tmp, "spu.rgba")
        with open(src, "wb") as f:
            f.write(data)
        base = ["ffmpeg", "-hide_banner", "-nostdin", "-loglevel", "error", "-y"]
        tail = ["-update", "1", "-q:v", "3", jpg]
        attempts = []
        try:
            overlay = spu_rgba(spu_packet(data, 0x20 + self.spu_stream), self.clut, w, h)
        except (IndexError, ValueError) as ex:
            log.info("subpicture not drawn: %s", ex)
            overlay = None
        if overlay:
            with open(spu, "wb") as f:
                f.write(overlay)
            attempts.append(base + ["-f", "mpeg", "-i", src,
                                    "-f", "rawvideo", "-pix_fmt", "rgba", "-s", "%dx%d" % (w, h), "-i", spu,
                                    "-filter_complex",
                                    "[0:v:0]scale=%d:%d[v];[v][1:v]overlay=eof_action=repeat,scale=%d:%d,setsar=1"
                                    % (w, h, out_w, h)] + tail)
        attempts.append(base + ["-f", "mpeg", "-i", src, "-map", "0:v:0",
                                "-vf", "scale=%d:%d,setsar=1" % (out_w, h)] + tail)
        for cmd in attempts:
            try:
                os.unlink(jpg)
            except OSError:
                pass
            r = subprocess.run(cmd, capture_output=True, timeout=60)
            if r.returncode == 0 and os.path.isfile(jpg) and os.path.getsize(jpg) > 0:
                break
            log.info("menu render: %s", r.stderr.decode("utf-8", "replace")[-300:])
        try:
            with open(jpg, "rb") as f:
                image = f.read()
        except OSError:
            image = b""
        token = secrets.token_hex(8)
        self.images = {k: v for k, v in list(self.images.items())[-3:]}
        self.images[token] = image
        self.menu = {"image": token if image else "", "width": w, "height": h, "wide": wide}

    # ---------- requests ----------

    def status(self):
        with self.lock:
            drive = self.drive_status()
            st = {"drive": drive, "decrypt": have_dvdcss(), "state": "none", "disc": ""}
            if drive != "ok":
                if self.state == "error":
                    self.state = "closed"
                return st
            try:
                if self.state == "error":
                    st.update(state="error", error=self.error)
                    return st
                self.ensure_open()
                if self.state == "pending":
                    self.gen += 1
                    self.advance()
                    self.menu_first()
            except DvdError as ex:
                self.fail(str(ex))
                st.update(state="error", error=self.error)
                return st
            return self.describe(st)

    def menu_first(self):
        """Some discs go from their intro straight into the film (a DVD
        player shows the menu only when asked). When a freshly started disc
        reaches its main feature without the user choosing it, go to the
        disc's menu instead - once; any key turns this off."""
        if self.state == "menu":
            self.auto_menu = False
        if self.state != "play" or not getattr(self, "auto_menu", False):
            return
        t, _ = self.title_info()
        dur, _ = self.chapters(t)
        longest = max([x["duration"] for x in self.titles()] or [0])
        if dur < 600 or dur < longest * 0.5:
            return   # an intro or a warning: let it play
        self.auto_menu = False
        L = lib()
        for which in (MENU_ROOT, MENU_TITLE):
            if L.dvdnav_menu_call(self.nav, which) == OK:
                log.info("title %d started by itself: showing the disc's menu", t)
                self.state = "pending"
                self.advance()
                return

    def describe(self, st):
        st["disc"] = self.disc
        st["state"] = self.state
        st["titles"] = self.titles()
        if self.state == "menu":
            buttons, sel = self.buttons()
            m = self.menu or {"image": "", "width": 720, "height": 576, "wide": True}
            st["menu"] = dict(m, buttons=buttons, selected=sel)
            if m["image"]:
                st["menu"]["image"] = "/dvd/image/%s.jpg" % m["image"]
        elif self.state == "play":
            t, chap = self.title_info()
            dur, starts = self.chapters(t)
            tracks, active = self.audio_tracks()
            st["play"] = {"title": t, "chapter": chap, "pos": int(self.current_time()),
                          "audio": [dict(a) for a in tracks], "audio_active": active,
                          "duration": int(dur), "chapters": [int(s) for s in starts]}
        return st

    def key(self, k):
        """A remote key in a menu (up, down, left, right, ok), or a jump:
        menu (root menu), title (title menu), resume (back to the title),
        skip (past a picture without buttons)."""
        L = lib()
        with self.lock:
            try:
                self.ensure_open()
                if self.state == "pending":
                    self.advance()
                self.auto_menu = False   # the user is choosing
                self.gen += 1
                before = self.program()
                pci = L.dvdnav_get_current_nav_pci(self.nav)
                moves = {"up": L.dvdnav_upper_button_select, "down": L.dvdnav_lower_button_select,
                         "left": L.dvdnav_left_button_select, "right": L.dvdnav_right_button_select}
                if k in moves:
                    if self.state == "menu" and pci:
                        moves[k](self.nav, pci)
                        # a button with "auto action" activates on selection
                        if self.program() != before:
                            self.state = "pending"
                elif k == "ok":
                    if self.state == "menu" and pci and self.buttons()[0]:
                        L.dvdnav_button_activate(self.nav, pci)
                        self.state = "pending"
                    elif self.state == "menu":
                        L.dvdnav_still_skip(self.nav)
                        self.state = "pending"
                elif k in ("menu", "title", "resume"):
                    which = {"menu": MENU_ROOT, "title": MENU_TITLE, "resume": MENU_ESCAPE}[k]
                    if L.dvdnav_menu_call(self.nav, which) == OK:
                        self.state = "pending"
                    elif k == "menu" and L.dvdnav_menu_call(self.nav, MENU_TITLE) == OK:
                        self.state = "pending"
                elif k == "restart":
                    self.close()
                    self.open()
                elif k.startswith("title:"):
                    t, _, c = k[6:].partition(":")
                    if c:
                        ok = L.dvdnav_part_play(self.nav, int(t), int(c))
                    else:
                        ok = L.dvdnav_title_play(self.nav, int(t))
                    if ok == OK:
                        self.state = "pending"
                if self.state == "pending":
                    self.advance()
                return self.describe({"drive": "ok", "decrypt": have_dvdcss()})
            except (DvdError, ValueError) as ex:
                self.fail(str(ex))
                return {"drive": "ok", "state": "error", "error": self.error}

    def image(self, token):
        return self.images.get(token)

    # ---------- playing a title ----------

    def detect_picture(self, title, duration):
        """What the title's picture needs, from three samples of it (once per
        title; moves the VM, so the caller positions it afterwards):
          crop         black bars recorded in the picture (a wide film
                       letterboxed in a 4:3 frame shows with borders on all
                       four sides): an ffmpeg crop that removes them, or ""
          progressive  film stored as whole frames but flagged interlaced
                       (usual on PAL discs): deinterlacing it only blurs and
                       shimmers, so it is left alone"""
        key = (self.disc, title)
        if key in self.pictures:
            return self.pictures[key]
        L = lib()
        samples = []
        for frac in (0.3, 0.5, 0.7):
            if L.dvdnav_time_search(self.nav, int(duration * frac * 90000)) != OK:
                continue
            data = bytearray()
            while len(data) < (3 << 20):
                ev, block = self.next_block()
                if block:
                    data += block
                elif ev == STILL_FRAME:
                    L.dvdnav_still_skip(self.nav)
                elif ev == WAIT:
                    L.dvdnav_wait_skip(self.nav)
                elif ev == STOP or (ev == CELL_CHANGE and not self.in_title()):
                    break
            if data:
                path = os.path.join(self.tmp, "sample%d.vob" % len(samples))
                with open(path, "wb") as f:
                    f.write(data)
                samples.append(path)

        def ffmpeg_log(path, vf):
            r = subprocess.run(["ffmpeg", "-hide_banner", "-nostdin", "-f", "mpeg", "-i", path,
                                "-map", "0:v:0", "-vf", vf, "-f", "null", "-"],
                               capture_output=True, timeout=120)
            return r.stderr.decode("utf-8", "replace")

        crop = ""
        w, h, _ = self.video_shape()
        # black bars: the largest picture seen in any sample
        top, bottom = h, -1
        for path in samples:
            found = re.findall(r"y1:(\d+) y2:(\d+)", ffmpeg_log(path, "cropdetect=limit=24:round=2:reset=0"))
            if found:
                top = min(top, int(found[-1][0]))
                bottom = max(bottom, int(found[-1][1]))
        if bottom > top:
            # whole picture lines, a multiple of 16 high, starting on an even
            # line so the fields stay in order
            ch = (bottom - top + 1) // 16 * 16
            y = (top + (bottom - top + 1 - ch) // 2) // 2 * 2
            if 0 < ch < h * 0.92 and ch >= h // 3:
                crop = "crop=%d:%d:0:%d" % (w, ch, y)
        # interlacing, judged inside the bars, each sample on its own (where
        # samples join the frames do not follow on and look interlaced)
        inter = prog = 0
        for path in samples:
            # single-frame verdicts: the multi-frame ones carry a few
            # interlaced-looking frames (after a jump) on to many more
            m = re.search(r"Single frame detection: TFF:\s*(\d+)\s*BFF:\s*(\d+)\s*Progressive:\s*(\d+)",
                          ffmpeg_log(path, (crop + "," if crop else "") + "idet"))
            if m:
                inter += int(m.group(1)) + int(m.group(2))
                prog += int(m.group(3))
        progressive = prog >= 20 and inter * 4 <= prog
        log.info("title %d: idet %d progressive, %d interlaced frames", title, prog, inter)
        log.info("title %d of %r: %s, %s", title, self.disc, crop or "no black bars",
                 "progressive" if progressive else "interlaced")
        self.pictures[key] = {"crop": crop, "progressive": progressive}
        return self.pictures[key]

    def prepare_stream(self, title, start, track=-1):
        """Position the VM for streaming title at start seconds. Returns
        (generation, info for ffmpeg) or raises DvdError."""
        L = lib()
        with self.lock:
            self.ensure_open()
            if self.state == "pending":
                self.advance()
            self.gen += 1
            t, _ = self.title_info()
            if self.state != "play" or t != title:
                if L.dvdnav_title_play(self.nav, title) != OK:
                    raise DvdError("cannot play title %d" % title)
                self.state = "play"
                self.pending_block = None
                if start < 1:
                    start = -1   # from the title's start: no search
            picture = {"crop": "", "progressive": False}
            duration, _ = self.chapters(title)
            if duration >= 300:   # not for short pieces (warnings, trailers)
                if (self.disc, title) not in self.pictures:
                    here = start if start >= 0 else -1
                    if here < 0 and self.pending_block is None:
                        here = self.current_time()
                    picture = self.detect_picture(title, duration)
                    # back to where playback starts
                    self.pending_block = None
                    if here < 1:
                        L.dvdnav_title_play(self.nav, title)
                        start = -1
                    else:
                        start = here
                        L.dvdnav_time_search(self.nav, int(here * 90000))
                else:
                    picture = self.pictures[(self.disc, title)]
            if start >= 0 and abs(start - self.current_time()) > 2:
                if L.dvdnav_time_search(self.nav, int(start * 90000)) != OK:
                    log.info("time search to %ss failed", start)
                self.pending_block = None
            w, h, wide = self.video_shape()
            # the shape of the picture, for the H.264 stream's sample aspect
            dar = (16, 9) if wide else (4, 3)
            sar_n, sar_d = dar[0] * h, dar[1] * w
            from math import gcd
            g = gcd(sar_n, sar_d)
            aid, acodec = self.audio(track)
            info = {"codec": "mpeg2video", "sar": "%d/%d" % (sar_n // g, sar_d // g),
                    "audio_id": aid, "audio_codec": acodec, "crop": picture["crop"],
                    "progressive": picture["progressive"]}
            return self.gen, info

    def feed(self, gen, pipe, stop):
        """Copy the title's blocks to ffmpeg until it ends (or the disc
        leaves the title, or another request takes over)."""
        L = lib()
        title = None
        pending = []
        try:
            with self.lock:
                if self.gen != gen:
                    return
                title, _ = self.title_info()
                if self.pending_block:
                    pending.append(self.pending_block)
                    self.pending_block = None
            while not stop.is_set():
                with self.lock:
                    if self.gen != gen or self.nav is None:
                        return
                    for _ in range(32):
                        ev, block = self.next_block()
                        if ev == BLOCK_OK:
                            pending.append(block)
                        elif ev == CELL_CHANGE:
                            t, _ = self.title_info()
                            if not self.in_title() or (title and t != title):
                                self.state = "pending"   # a menu, or the next title
                                return
                        elif ev == STILL_FRAME:
                            L.dvdnav_still_skip(self.nav)
                        elif ev == WAIT:
                            L.dvdnav_wait_skip(self.nav)
                        elif ev == STOP:
                            self.state = "stopped"
                            return
                if pending:
                    pipe.write(b"".join(pending))
                    pending = []
        except DvdError as ex:
            with self.lock:
                self.fail(str(ex))
        except (BrokenPipeError, OSError, ValueError):
            pass   # ffmpeg stopped (the Roku hung up)
        finally:
            try:
                if pending and not stop.is_set():
                    pipe.write(b"".join(pending))
            except (OSError, ValueError):
                pass
            try:
                pipe.close()
            except OSError:
                pass

    def cleanup(self):
        shutil.rmtree(self.tmp, ignore_errors=True)
