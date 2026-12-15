#!/usr/bin/env python3
"""MPEG-2 to H.264 proxy for the TVHeadend Recordings Roku app.

Some Rokus cannot display MPEG-2 properly (small picture, green border).
This service converts MPEG-2 recordings and live channels from tvheadend to
H.264 + AAC on the fly, using the Raspberry Pi 4's hardware H.264 encoder
(h264_v4l2m2m) and falling back to software (libx264) if that fails.
Recordings are read straight from disk; live channels come from tvheadend.

    GET /recording/<dvr uuid>?start=<seconds>[&audio=stereo]
    GET /channel/<channel uuid>[?audio=stereo]
    GET /info/recording/<dvr uuid>    {"codec": "mpeg2video"} etc.
    GET /info/channel/<channel uuid>
    GET /health
    GET /music?start=<seconds>&u=<url>&u=<url>...
                                      the tracks as one gapless FLAC stream
    GET /music?start=<seconds>&speed=<n>[&len=<seconds>]&u=<url>
                                      one track n times as fast (negative:
                                      backwards over the len seconds before start)
    GET /thumb?u=<url>&t=<seconds>    a JPEG still from a video (e.g. on a DLNA
                                      server) that far in; cached
    GET /dvd/status                   the DVD drive, menu or title (see dvd.py)
    GET /dvd/key?k=up|down|left|right|ok|menu|title|resume|restart|title:T[:C]
    GET /dvd/play?title=<n>&start=<seconds>[&track=<n>][&audio=stereo]
                                      the title, converted to H.264
    GET /dvd/image/<token>.jpg        a menu picture (no login: the token is random)
    GET /dvd/eject

To keep CPU use low, only MPEG-2 video is re-encoded (anything else is
copied), audio is always copied, and the picture keeps its size: the 16:9
shape is written into the H.264 stream instead of scaling (--scale to scale).
Channel codecs are remembered in ~/.cache/tvh-proxy/channels.json.

Clients log in with their tvheadend username and password (HTTP Basic);
the proxy checks them against tvheadend, so no password is stored here.
Only the Python standard library and ffmpeg/ffprobe are needed.
"""
import argparse
import base64
import hashlib
import json
import logging
import os
import re
import socket
import subprocess
import tempfile
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import dvd as dvdlib

log = logging.getLogger("tvh-proxy")
ARGS = None
DVD = None   # dvdlib.Dvd for the drive
UUID_RE = re.compile(r"^[0-9a-fA-F]{32}$")

# credentials already checked against tvheadend: sha256(header) -> expiry
_auth_ok = {}
_auth_lock = threading.Lock()
# file path -> probe result
_file_info = {}
# channel uuid -> probe result (kept on disk: probing a channel tunes it)
_channel_info = {}
_channel_lock = threading.Lock()
CACHE_FILE = os.path.expanduser("~/.cache/tvh-proxy/channels.json")


# ---------- tvheadend ----------

def tvh_opener(user, password):
    if not user:
        return urllib.request.build_opener()
    mgr = urllib.request.HTTPPasswordMgrWithDefaultRealm()
    mgr.add_password(None, ARGS.tvh, user, password)
    return urllib.request.build_opener(
        urllib.request.HTTPDigestAuthHandler(mgr),
        urllib.request.HTTPBasicAuthHandler(mgr))


def tvh_get(opener, path, data=None, timeout=15):
    body = urllib.parse.urlencode(data).encode() if data is not None else None
    with opener.open(ARGS.tvh + path, data=body, timeout=timeout) as r:
        return r.read().decode("utf-8", "replace")


def recording_file(opener, uuid):
    """Path of a finished recording's file, from tvheadend."""
    try:
        res = json.loads(tvh_get(opener, "/api/idnode/load", {"uuid": uuid}))
        for e in res.get("entries", []):
            if e.get("filename"):
                return e["filename"]
            for p in e.get("params", []):
                if p.get("id") == "filename" and p.get("value"):
                    return p["value"]
    except (urllib.error.URLError, ValueError) as ex:
        log.info("idnode/load failed for %s: %s", uuid, ex)
    res = json.loads(tvh_get(opener, "/api/dvr/entry/grid_finished?limit=100000"))
    for e in res.get("entries", []):
        if e.get("uuid") == uuid:
            return e.get("filename")
    return None


def channel_url(opener, uuid):
    """A ticket URL for a live channel (no password on the ffmpeg command line)."""
    text = tvh_get(opener, "/play/ticket/stream/channel/" + uuid + "?profile=pass")
    for line in text.splitlines():
        line = line.strip()
        if line.startswith("http"):
            if "profile=" not in line:
                line += ("&" if "?" in line else "?") + "profile=pass"
            return line
    raise ValueError("Tvheadend returned no stream URL")


# ---------- ffmpeg ----------

def probe(source, live=False):
    """{"codec": ..., "sar": "16/11"} for the first video stream ({} if unknown)."""
    cmd = ["ffprobe", "-v", "error", "-select_streams", "v:0",
           "-show_entries", "stream=codec_name,sample_aspect_ratio,display_aspect_ratio",
           "-of", "json"]
    if live:
        cmd += ["-probesize", "2M", "-analyzeduration", "2M"]
    try:
        out = subprocess.run(cmd + [source], capture_output=True, text=True,
                             timeout=25).stdout
        streams = json.loads(out or "{}").get("streams", [])
    except (subprocess.TimeoutExpired, ValueError):
        return {}
    if not streams:
        return {}
    st = streams[0]
    sar = st.get("sample_aspect_ratio", "")
    if not re.match(r"^\d+:\d+$", sar) or sar.startswith("0:"):
        sar = ""
    return {"codec": st.get("codec_name", ""), "sar": sar.replace(":", "/")}


# ---------- Recorded lengths ----------
# tvheadend only knows a recording's scheduled times; a recording that was cut
# short (or failed part way) is shorter. The real length is measured with
# ffprobe, once per file, in a background thread, and kept in
# DURATION_FILE keyed by path and size (no logins are stored).

DURATION_FILE = os.path.expanduser("~/.cache/tvh-proxy/durations.json")
THUMB_DIR = os.path.expanduser("~/.cache/tvh-proxy/thumbs")
THUMB_KEEP = 1000                    # stills kept in THUMB_DIR (oldest go first)
_thumb_slots = threading.Semaphore(2)   # ffmpeg runs at once: the Pi is busy enough
_durations = None            # "path|size" -> seconds
_dur_lock = threading.Lock()
_dur_queue = []              # paths with sizes waiting to be measured
_dur_thread = None


def _dur_load():
    global _durations
    if _durations is None:
        try:
            with open(DURATION_FILE) as f:
                _durations = json.load(f)
        except (OSError, ValueError):
            _durations = {}


def _dur_save():
    try:
        os.makedirs(os.path.dirname(DURATION_FILE), exist_ok=True)
        tmp = DURATION_FILE + ".tmp"
        with open(tmp, "w") as f:
            json.dump(_durations, f)
        os.replace(tmp, DURATION_FILE)
    except OSError as ex:
        log.warning("could not save durations: %s", ex)


def measure_duration(path):
    """Seconds of media in the file (0 if unknown)."""
    try:
        out = subprocess.run(["nice", "-n", "15", "ffprobe", "-v", "error", "-show_entries", "format=duration",
                              "-of", "default=nw=1:nk=1", path],
                             capture_output=True, text=True, timeout=60).stdout.strip()
        return max(0, int(float(out)))
    except (subprocess.TimeoutExpired, ValueError, OSError):
        return 0


def _dur_worker():
    global _dur_thread
    done = 0
    while True:
        with _dur_lock:
            if not _dur_queue:
                _dur_thread = None
                if done:
                    _dur_save()
                return
            key, path = _dur_queue.pop(0)
        secs = measure_duration(path)
        with _dur_lock:
            _durations[key] = secs
        done += 1
        if done % 25 == 0:
            with _dur_lock:
                _dur_save()


def recording_durations(opener):
    """{uuid: seconds} for the finished recordings measured so far; starts
    measuring the rest."""
    global _dur_thread
    res = json.loads(tvh_get(opener, "/api/dvr/entry/grid_finished?limit=100000", timeout=30))
    out = {}
    with _dur_lock:
        _dur_load()
        queued = {k for k, _ in _dur_queue}
        for e in res.get("entries", []):
            path, size, uuid = e.get("filename"), e.get("filesize", 0), e.get("uuid")
            if not path or not uuid or e.get("sched_status") == "recording":
                continue
            key = "%s|%s" % (path, size)
            if key in _durations:
                if _durations[key] > 0:
                    out[uuid] = _durations[key]
            elif key not in queued and os.path.isfile(path):
                _dur_queue.append((key, path))
        if _dur_queue and _dur_thread is None:
            _dur_thread = threading.Thread(target=_dur_worker, daemon=True)
            _dur_thread.start()
    return out


def thumbnail(url, at):
    """JPEG bytes of a still from the video at url, about `at` seconds in
    (or from the start if it is shorter), at most 640 wide; None if ffmpeg
    cannot get one. Kept in THUMB_DIR, so each is made once."""
    key = hashlib.sha256(("%s|%d" % (url, at)).encode()).hexdigest()
    path = os.path.join(THUMB_DIR, key + ".jpg")
    try:
        with open(path, "rb") as f:
            os.utime(path)   # recently used: kept longer
            return f.read()
    except OSError:
        pass
    data = None
    with _thumb_slots:
        for start in ([at, 0] if at > 0 else [0]):
            cmd = ["ffmpeg", "-hide_banner", "-nostdin", "-loglevel", "error",
                   "-protocol_whitelist", "http,https,tcp,tls",
                   "-ss", str(start), "-i", url, "-frames:v", "1", "-an", "-sn",
                   "-vf", "scale='min(640,iw)':-2", "-q:v", "4", "-f", "image2", "-c:v", "mjpeg", "pipe:1"]
            try:
                out = subprocess.run(cmd, capture_output=True, timeout=40)
            except subprocess.TimeoutExpired:
                log.info("thumb: timed out for %s", url)
                return None
            if out.returncode == 0 and out.stdout:
                data = out.stdout
                break
    if not data:
        return None
    try:
        os.makedirs(THUMB_DIR, exist_ok=True)
        with open(path, "wb") as f:
            f.write(data)
        files = sorted((os.path.getmtime(os.path.join(THUMB_DIR, n)), n) for n in os.listdir(THUMB_DIR))
        for _, n in files[:max(0, len(files) - THUMB_KEEP)]:
            os.unlink(os.path.join(THUMB_DIR, n))
    except OSError as ex:
        log.warning("cannot keep thumbnail: %s", ex)
    return data


def file_info(path):
    if path not in _file_info:
        _file_info[path] = probe(path)
    return _file_info[path]


def load_channel_cache():
    try:
        with open(CACHE_FILE) as f:
            _channel_info.update(json.load(f))
    except (OSError, ValueError):
        pass


def channel_info(opener, uuid, url=None):
    with _channel_lock:
        info = _channel_info.get(uuid)
    if info:
        return info
    info = probe(url or channel_url(opener, uuid), live=True)
    if info.get("codec"):
        with _channel_lock:
            _channel_info[uuid] = info
            try:
                os.makedirs(os.path.dirname(CACHE_FILE), exist_ok=True)
                with open(CACHE_FILE, "w") as f:
                    json.dump(_channel_info, f)
            except OSError as ex:
                log.warning("cannot save %s: %s", CACHE_FILE, ex)
    return info


def ffmpeg_cmd(source, info, start=0, live=False, software=False):
    """source "-" reads a DVD title (MPEG-PS) from stdin; info then names
    its audio track (audio_id, audio_codec)."""
    copy_video = info.get("codec") not in ("mpeg2video", None, "")
    from_dvd = source == "-"
    cmd = ["ffmpeg", "-hide_banner", "-loglevel", "error",
           "-fflags", "+genpts+discardcorrupt",
           "-analyzeduration", "3M", "-probesize", "3M"]
    if not from_dvd:
        cmd.insert(2, "-nostdin")
    if start > 0 and not from_dvd:
        cmd += ["-ss", str(start)]
    if live:
        cmd += ["-reconnect", "1", "-reconnect_streamed", "1"]
    if from_dvd:
        audio = "0:i:%#x?" % info["audio_id"] if info.get("audio_id") else "0:a:0?"
        cmd += ["-f", "mpeg", "-i", "pipe:0", "-map", "0:v:0", "-map", audio, "-sn", "-dn"]
    else:
        cmd += ["-i", source, "-map", "0:v:0", "-map", "0:a:0?", "-sn", "-dn"]
    if copy_video:
        cmd += ["-c:v", "copy"]
    else:
        # deinterlace only interlaced frames (bwdif is the cheapest good one
        # on the Pi); keep the size and mark the shape, or scale if asked
        # one picture per field (50/s) keeps broadcast motion smooth;
        # --single-rate halves that, for a busier Pi
        rate = "send_frame" if ARGS.single_rate else "send_field"
        vf = "bwdif=mode=%s:parity=auto:deint=interlaced" % rate
        if info.get("progressive"):
            vf = "null"   # film flagged interlaced: leave the frames whole
        if info.get("crop"):
            vf = info["crop"] + "," + vf   # a DVD's recorded black bars
        if ARGS.scale:
            vf += ",scale=w='trunc(min(ih,720)*dar/2)*2':h='min(ih,720)',setsar=1"
        cmd += ["-vf", vf + ",format=yuv420p"]
        if software:
            cmd += ["-c:v", "libx264", "-preset", "ultrafast", "-tune", "film",
                    "-crf", "21", "-maxrate", "6M", "-bufsize", "12M"]
        else:
            # The Pi's encoder ignores the bitrate (giving about 2 Mbit/s,
            # soft on an HD TV) unless it is also given quantizer limits
            br = ARGS.dvd_bitrate if from_dvd else ARGS.bitrate
            cmd += ["-c:v", "h264_v4l2m2m", "-b:v", br, "-qmin", "10", "-qmax", "40", "-g", "50"]
        if not ARGS.scale:
            # the hardware encoder writes square pixels; set the real shape
            cmd += ["-bsf:v", "h264_metadata=sample_aspect_ratio=" + (info.get("sar") or "16/11")]
    # the Roku plays the broadcast audio (MP2, AAC, AC-3) as it is; a DVD's
    # DTS or LPCM, or anything when the app asks for stereo, becomes stereo AAC
    if info.get("stereo") or (from_dvd and info.get("audio_codec") not in ("ac3", "mp2", None)):
        cmd += ["-c:a", "aac", "-ac", "2", "-b:a", "192k"]
    else:
        cmd += ["-c:a", "copy"]
    cmd += ["-progress", "pipe:2", "-nostats",
            "-f", "mpegts", "-muxdelay", "0", "pipe:1"]
    return cmd


class Progress(threading.Thread):
    """Reads ffmpeg's stderr: how much video it has written (seconds),
    plus the last few error lines for the log."""

    def __init__(self, pipe):
        super().__init__(daemon=True)
        self.pipe = pipe
        self.seconds = 0.0
        self.errors = []

    def run(self):
        for raw in self.pipe:
            line = raw.decode("utf-8", "replace").strip()
            if line.startswith("out_time_us="):
                try:
                    self.seconds = int(line[12:]) / 1e6
                except ValueError:
                    pass
            elif line and not re.match(r"^\w+=", line):   # not a progress line
                self.errors = (self.errors + [line])[-5:]


# The Pi's hardware encoder driver can crash (kernel log: "bcm2835-codec:
# Mutex fail"); then every hardware ffmpeg hangs without output until the
# Pi is rebooted. After a hardware start gives nothing for HW_TIMEOUT
# seconds, use software encoding for HW_RETRY seconds before trying the
# hardware again.
HW_TIMEOUT = 12
HW_RETRY = 600
hw_broken_until = 0.0


def reap(proc):
    """Kill ffmpeg and collect it in the background: one stuck in the
    hardware driver can take a while to die."""
    proc.kill()
    threading.Thread(target=proc.wait, daemon=True).start()


def watch_client(sock, proc, gone):
    """Stops ffmpeg as soon as the Roku hangs up. The handler only notices
    a closed connection when it next writes, and it may be waiting for
    ffmpeg (a live channel with no data yet) or holding back a recording
    that is far enough ahead - meanwhile ffmpeg would hold its tuner and
    a hardware encoder session for good."""
    import select
    while proc.poll() is None:
        try:
            readable, _, _ = select.select([sock], [], [], 1.0)
            if not readable:
                continue
            if sock.recv(1, socket.MSG_PEEK) == b"":
                gone.set()
                proc.kill()
                return
            time.sleep(1)   # unexpected data from the client: ignore it
        except (OSError, ValueError):
            gone.set()
            proc.kill()
            return


# ---------- HTTP ----------

class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = "tvh-mpeg2-proxy/1.0"

    def log_message(self, fmt, *args):
        log.info("%s %s", self.address_string(), fmt % args)

    def send_text(self, code, text, extra=None):
        body = (text + "\n").encode()
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Connection", "close")
        for k, v in (extra or {}).items():
            self.send_header(k, v)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)
        self.close_connection = True

    def credentials(self):
        """(user, password) from the client's Basic header, checked against
        tvheadend; None if they were refused (a 401 has been sent)."""
        header = self.headers.get("Authorization", "")
        user, password = "", ""
        if header.lower().startswith("basic "):
            try:
                user, _, password = base64.b64decode(header[6:]).decode().partition(":")
            except ValueError:
                pass
        key = hashlib.sha256(header.encode()).hexdigest()
        with _auth_lock:
            if _auth_ok.get(key, 0) > time.time():
                return user, password
        try:
            tvh_get(tvh_opener(user, password), "/api/serverinfo", timeout=10)
        except urllib.error.HTTPError as ex:
            if ex.code in (401, 403):
                self.send_text(401, "Tvheadend login required",
                               {"WWW-Authenticate": 'Basic realm="tvheadend proxy"'})
                return None
            raise
        with _auth_lock:
            _auth_ok[key] = time.time() + 600
        return user, password

    def do_HEAD(self):
        self.do_GET()

    def do_GET(self):
        url = urllib.parse.urlparse(self.path)
        parts = [p for p in url.path.split("/") if p]
        query = urllib.parse.parse_qs(url.query)
        try:
            if parts == ["health"]:
                self.send_text(200, "ok")
                return
            if parts == ["music"]:
                if self.credentials() is None:
                    return
                self.music(query)
                return
            if parts and parts[0] == "dvd":
                self.dvd_request(parts[1:], query)
                return
            if parts == ["thumb"]:
                if self.credentials() is None:
                    return
                self.thumb(query)
                return
            if parts == ["durations"]:
                creds = self.credentials()
                if creds is None:
                    return
                self.send_json(recording_durations(tvh_opener(*creds)))
                return
            info_req = len(parts) == 3 and parts[0] == "info"
            if info_req:
                parts = parts[1:]
            if len(parts) != 2 or parts[0] not in ("recording", "channel") or not UUID_RE.match(parts[1]):
                self.send_text(404, "not found")
                return
            creds = self.credentials()
            if creds is None:
                return
            opener = tvh_opener(*creds)
            if parts[0] == "recording":
                path = recording_file(opener, parts[1])
                if not path or not os.path.isfile(path):
                    self.send_text(404, "recording file not found")
                    return
                info = file_info(path)
                if query.get("audio", [""])[0] == "stereo":
                    info = dict(info, stereo=True)
                if info_req:
                    self.send_json(info)
                    return
                try:
                    start = max(0, int(float(query.get("start", ["0"])[0])))
                except ValueError:
                    start = 0
                self.stream(path, info, start=start, label=os.path.basename(path))
            else:
                if info_req:
                    self.send_json(channel_info(opener, parts[1]))
                    return
                url = channel_url(opener, parts[1])
                info = channel_info(opener, parts[1], url)
                if not info:
                    info = {"codec": "mpeg2video"}   # could not probe: assume MPEG-2
                if query.get("audio", [""])[0] == "stereo":
                    info = dict(info, stereo=True)
                self.stream(url, info, live=True, label="channel " + parts[1])
        except (urllib.error.URLError, ValueError, OSError) as ex:
            log.warning("request %s failed: %s", self.path, ex)
            try:
                self.send_text(502, "Tvheadend request failed: %s" % ex)
            except OSError:
                pass

    def music(self, query):
        """Tracks from the media server as one continuous FLAC stream: the
        Roku's audio player leaves a gap between the items of a playlist,
        which breaks albums meant to run on (live albums, classical...)."""
        urls = [u for u in query.get("u", []) if re.match(r"^https?://", u)]
        if not urls:
            self.send_text(400, "no tracks")
            return
        try:
            start = max(0.0, float(query.get("start", ["0"])[0]))
        except ValueError:
            start = 0.0
        try:
            speed = float(query.get("speed", ["1"])[0])
            span = float(query.get("len", ["0"])[0])
        except ValueError:
            speed, span = 1.0, 0.0
        if abs(speed) > 1.01:
            self.music_scan(urls[0], start, speed, span)
            return
        # the whole stream takes the first track's sample rate and channels
        rate, channels = 44100, 2
        try:
            out = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "a:0",
                                  "-show_entries", "stream=sample_rate,channels", "-of", "json", urls[0]],
                                 capture_output=True, text=True, timeout=15).stdout
            st = json.loads(out or "{}").get("streams", [{}])[0]
            rate = int(st.get("sample_rate", rate))
            channels = int(st.get("channels", channels))
        except (subprocess.TimeoutExpired, ValueError, IndexError):
            pass
        lines = ["ffconcat version 1.0"]
        for i, u in enumerate(urls):
            lines.append("file '%s'" % u.replace("'", "'\\''"))
            if i == 0 and start > 0:
                lines.append("inpoint %.3f" % start)
        fd, listfile = tempfile.mkstemp(prefix="tvh-music-", suffix=".txt")
        with os.fdopen(fd, "w") as f:
            f.write("\n".join(lines) + "\n")
        cmd = ["ffmpeg", "-hide_banner", "-nostdin", "-loglevel", "error",
               "-protocol_whitelist", "file,http,https,tcp,tls", "-f", "concat", "-safe", "0",
               "-i", listfile, "-map", "0:a:0", "-af", "aresample=%d" % rate, "-ac", str(channels),
               "-c:a", "flac", "-compression_level", "0", "-f", "flac", "pipe:1"]
        self.send_response(200)
        self.send_header("Content-Type", "audio/flac")
        self.send_header("Cache-Control", "no-cache")
        self.send_header("Connection", "close")
        self.end_headers()
        self.close_connection = True
        if self.command == "HEAD":
            os.unlink(listfile)
            return
        log.info("music: %d tracks from %.0fs", len(urls), start)
        proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        gone = threading.Event()
        threading.Thread(target=watch_client, args=(self.connection, proc, gone), daemon=True).start()
        try:
            while True:
                chunk = proc.stdout.read(65536)
                if not chunk:
                    break
                self.wfile.write(chunk)
        except (BrokenPipeError, ConnectionResetError):
            pass
        finally:
            proc.kill()
            try:
                proc.wait(timeout=10)
            except subprocess.TimeoutExpired:
                reap(proc)
            err = proc.stderr.read().decode("utf-8", "replace").strip()
            if err and not gone.is_set():
                log.info("music ffmpeg: %s", err[-300:])
            os.unlink(listfile)

    def music_scan(self, url, start, speed, span):
        """Fast forward / rewind with sound: one track from start at speed
        times (atempo, so the pitch stays), or for a negative speed the span
        seconds before start, backwards (areverse buffers it: at most 5 min)."""
        speed = max(-128.0, min(128.0, speed))
        tempo = []
        left = abs(speed)
        while left > 2.0001:
            tempo.append("atempo=2.0")
            left /= 2.0
        tempo.append("atempo=%.4f" % left)
        if speed > 0:
            seek, filters = ["-ss", "%.3f" % start], tempo
        else:
            span = max(0.5, min(span or 60.0, 300.0, start))
            seek = ["-ss", "%.3f" % max(0.0, start - span), "-t", "%.3f" % span]
            filters = ["areverse"] + tempo
        cmd = ["ffmpeg", "-hide_banner", "-nostdin", "-loglevel", "error",
               "-protocol_whitelist", "file,http,https,tcp,tls"] + seek + ["-i", url,
               "-map", "0:a:0", "-af", ",".join(filters),
               "-c:a", "flac", "-compression_level", "0", "-f", "flac", "pipe:1"]
        self.send_response(200)
        self.send_header("Content-Type", "audio/flac")
        self.send_header("Cache-Control", "no-cache")
        self.send_header("Connection", "close")
        self.end_headers()
        self.close_connection = True
        if self.command == "HEAD":
            return
        log.info("music scan: %gx from %.0fs", speed, start)
        proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        gone = threading.Event()
        threading.Thread(target=watch_client, args=(self.connection, proc, gone), daemon=True).start()
        try:
            while True:
                chunk = proc.stdout.read(65536)
                if not chunk:
                    break
                self.wfile.write(chunk)
        except (BrokenPipeError, ConnectionResetError):
            pass
        finally:
            proc.kill()
            try:
                proc.wait(timeout=10)
            except subprocess.TimeoutExpired:
                reap(proc)
            err = proc.stderr.read().decode("utf-8", "replace").strip()
            if err and not gone.is_set():
                log.info("music scan ffmpeg: %s", err[-300:])

    def thumb(self, query):
        url = query.get("u", [""])[0]
        if not re.match(r"^https?://", url):
            self.send_text(400, "no video")
            return
        try:
            at = max(0, int(float(query.get("t", ["0"])[0])))
        except ValueError:
            at = 0
        data = thumbnail(url, at)
        if not data:
            self.send_text(404, "no picture")
            return
        self.send_response(200)
        self.send_header("Content-Type", "image/jpeg")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "max-age=86400")
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(data)

    def dvd_request(self, parts, query):
        if len(parts) == 2 and parts[0] == "image" and parts[1].endswith(".jpg"):
            data = DVD.image(parts[1][:-4])
            if not data:
                self.send_text(404, "no such picture")
                return
            self.send_response(200)
            self.send_header("Content-Type", "image/jpeg")
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Cache-Control", "max-age=3600")
            self.send_header("Connection", "close")
            self.end_headers()
            if self.command != "HEAD":
                self.wfile.write(data)
            self.close_connection = True
            return
        if self.credentials() is None:
            return
        arg = lambda name, default="": query.get(name, [default])[0]
        try:
            if parts == ["status"]:
                self.send_json(DVD.status())
            elif parts == ["drive"]:
                self.send_json(DVD.drive())
            elif parts == ["key"]:
                self.send_json(DVD.key(arg("k")))
            elif parts == ["eject"]:
                DVD.eject()
                self.send_json({"ok": True})
            elif parts == ["play"]:
                title = int(arg("title", "0"))
                start = max(0.0, float(arg("start", "0")))
                gen, info = DVD.prepare_stream(title, start, int(arg("track", "-1")))
                info["stereo"] = arg("audio") == "stereo"
                self.stream("-", info, start=start, label="DVD title %d" % title,
                            dvd_feed=(gen, title, start))
            else:
                self.send_text(404, "not found")
        except dvdlib.DvdError as ex:
            self.send_text(503, str(ex))

    def send_json(self, obj):
        body = json.dumps(obj).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Connection", "close")
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)
        self.close_connection = True

    def stream(self, source, info, start=0, live=False, label="", dvd_feed=None):
        copy_video = info.get("codec") not in ("mpeg2video", None, "")
        self.send_response(200)
        self.send_header("Content-Type", "video/mp2t")
        self.send_header("Cache-Control", "no-cache")
        self.send_header("Connection", "close")
        self.end_headers()
        self.close_connection = True
        if self.command == "HEAD":
            return
        global hw_broken_until
        software = time.monotonic() < hw_broken_until
        if software and not copy_video:
            log.info("hardware encoder marked broken: software for %s", label)
        for attempt in range(2):
            cmd = ffmpeg_cmd(source, info, start, live, software)
            log.info("start %s at %ss (%s)", label, start,
                     "copy" if copy_video else ("software" if software else "hardware"))
            proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                    stdin=subprocess.PIPE if dvd_feed else subprocess.DEVNULL)
            progress = Progress(proc.stderr)
            progress.start()
            gone = threading.Event()
            if dvd_feed:
                if attempt:
                    # the first try used up the disc's blocks: go back
                    gen, _ = DVD.prepare_stream(dvd_feed[1], dvd_feed[2])
                    dvd_feed = (gen,) + dvd_feed[1:]
                threading.Thread(target=DVD.feed, args=(dvd_feed[0], proc.stdin, gone),
                                 daemon=True).start()
            threading.Thread(target=watch_client, args=(self.connection, proc, gone), daemon=True).start()
            sent = 0
            began = None
            if not software and not copy_video:
                import select
                ready, _, _ = select.select([proc.stdout], [], [], HW_TIMEOUT)
                if not ready and not gone.is_set():
                    hw_broken_until = time.monotonic() + HW_RETRY
                    log.warning("hardware encoder gave nothing in %ds for %s: using software for %d min "
                                "(if this repeats, the Pi needs a reboot)", HW_TIMEOUT, label, HW_RETRY // 60)
                    reap(proc)
                    software = True
                    continue
            try:
                while True:
                    # Recordings: stay at most --lead seconds ahead of real
                    # time (the Roku would otherwise buffer minutes ahead,
                    # keeping the CPU busy for video that may never be watched)
                    if began is not None and not live:
                        while progress.seconds - (time.monotonic() - began) > ARGS.lead and not gone.is_set():
                            time.sleep(0.25)
                    chunk = proc.stdout.read(65536)
                    if not chunk:
                        break
                    self.wfile.write(chunk)
                    if began is None:
                        began = time.monotonic()
                    sent += len(chunk)
            except (BrokenPipeError, ConnectionResetError):
                gone.set()
            finally:
                proc.kill()
                try:
                    proc.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    reap(proc)   # stuck in the hardware driver
                progress.join(timeout=2)
                err = "\n".join(progress.errors)
            if gone.is_set():
                log.info("client closed %s after %d KB", label, sent // 1024)
                break   # nobody to send to: no retry
            if sent == 0 and not software and not copy_video:
                # hardware encoder busy or missing: try software once
                log.warning("hardware encode failed for %s: %s", label, err[-400:])
                software = True
                continue
            if err:
                log.info("ffmpeg: %s", err[-400:])
            break


def main():
    global ARGS
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--port", type=int, default=9983)
    p.add_argument("--bind", default="0.0.0.0")
    p.add_argument("--tvh", default="http://127.0.0.1:9981", help="Tvheadend web address")
    p.add_argument("--bitrate", default="5M", help="H.264 bitrate for converted TV (default 5M)")
    p.add_argument("--dvd-bitrate", default="6M", help="H.264 bitrate for DVDs (default 6M)")
    p.add_argument("--single-rate", action="store_true",
                   help="deinterlace to 25 pictures/s instead of 50 (less work for the Pi, less smooth)")
    p.add_argument("--lead", type=float, default=20,
                   help="seconds of a recording to convert ahead of playback (default 20)")
    p.add_argument("--dvd", default="/dev/sr0", help="DVD drive (or a VIDEO_TS folder / .iso)")
    p.add_argument("--scale", action="store_true",
                   help="scale to square pixels (e.g. 1024x576) instead of marking the shape; uses more CPU")
    ARGS = p.parse_args()
    global DVD
    DVD = dvdlib.Dvd(ARGS.dvd)
    load_channel_cache()
    ARGS.tvh = ARGS.tvh.rstrip("/")
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    server = ThreadingHTTPServer((ARGS.bind, ARGS.port), Handler)
    server.daemon_threads = True
    log.info("listening on %s:%d, tvheadend at %s", ARGS.bind, ARGS.port, ARGS.tvh)
    server.serve_forever()


if __name__ == "__main__":
    main()
