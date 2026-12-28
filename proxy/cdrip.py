#!/usr/bin/env python3
# ai_comment: Rips an audio CD to <root>/<artist>/<album>/NN. <track>.flac, unless it is
# ai_comment: already there. Track names come from MusicBrainz. Needs cdparanoia and flac.
import argparse
import base64
import fcntl
import glob
import hashlib
import json
import logging
import os
import re
import struct
import subprocess
import sys
import time
import urllib.error
import urllib.request

log = logging.getLogger("cdrip")

# ai_comment: Linux CD-ROM ioctls (linux/cdrom.h)
CDROMREADTOCHDR, CDROMREADTOCENTRY, CDROMEJECT = 0x5305, 0x5306, 0x5309
CDROM_DRIVE_STATUS, CDROM_DISC_STATUS, CDROM_LOCKDOOR = 0x5326, 0x5327, 0x5329
CDS_DISC_OK, CDS_AUDIO, CDS_MIXED = 4, 100, 105
CDROM_LBA, LEADOUT = 1, 0xAA
USER_AGENT = "roku-tvh-cdrip/1.0 (https://github.com/riban-bw/roku-tvh)"


def wait_for_disc(fd, timeout=30):
    end = time.monotonic() + timeout
    while fcntl.ioctl(fd, CDROM_DRIVE_STATUS, 0x7FFFFFFF) != CDS_DISC_OK:
        if time.monotonic() > end:
            raise RuntimeError("no disc, or the drive is not ready")
        time.sleep(1)


def toc_entry(fd, track):
    # ai_comment: struct cdrom_tocentry; returns (is a data track, start sector)
    buf = struct.pack("BBBxiB3x", track, 0, CDROM_LBA, 0, 0)
    _, adr_ctrl, _, lba, _ = struct.unpack("BBBxiB3x", fcntl.ioctl(fd, CDROMREADTOCENTRY, buf))
    return bool((adr_ctrl >> 4) & 4), lba


def read_toc(fd):
    # ai_comment: (first track, last audio track, {track: offset}, leadout), offsets as
    # ai_comment: MusicBrainz counts them (sector + 150)
    first, last = struct.unpack("BB", fcntl.ioctl(fd, CDROMREADTOCHDR, bytes(2)))
    offsets, leadout = {}, None
    for t in range(first, last + 1):
        data, lba = toc_entry(fd, t)
        if not data:
            offsets[t] = lba + 150
        elif offsets:
            # ai_comment: "enhanced" CD: the data session starts 11400 sectors after the audio
            leadout = lba - 11400 + 150
            break
    if not offsets:
        raise RuntimeError("no audio tracks")
    if leadout is None:
        leadout = toc_entry(fd, LEADOUT)[1] + 150
    return min(offsets), max(offsets), offsets, leadout


def disc_id(first, last, offsets, leadout):
    # ai_comment: the MusicBrainz disc ID algorithm
    text = "%02X%02X%08X" % (first, last, leadout)
    text += "".join("%08X" % offsets.get(t, 0) for t in range(1, 100))
    digest = hashlib.sha1(text.encode()).digest()
    return base64.b64encode(digest, b"._").decode().replace("=", "-")


def credit(artists):
    return "".join(a["name"] + a.get("joinphrase", "") for a in artists or [])


def pick_release(data, did, count):
    # ai_comment: prefer a release listing this exact disc, else one with the same track count
    releases = sorted(data.get("releases", []), key=lambda r: (r.get("date") or "9999", r.get("id", "")))
    for exact in (True, False):
        for rel in releases:
            media = rel.get("media", [])
            for medium in media:
                if len(medium.get("tracks", [])) != count:
                    continue
                if exact and not any(d.get("id") == did for d in medium.get("discs", [])):
                    continue
                album = rel["title"]
                if len(media) > 1:
                    album += " (Disc %d)" % medium.get("position", 1)
                artist = credit(rel.get("artist-credit"))
                return {"artist": artist, "album": album, "date": rel.get("date", ""),
                        "tracks": [{"title": t["title"],
                                    "artist": credit(t.get("artist-credit")) or artist}
                                   for t in medium["tracks"]]}
    return None


def lookup(did, first, last, offsets, leadout):
    # ai_comment: None if MusicBrainz does not know the disc; raises if it cannot be asked,
    # ai_comment: so that a network fault does not file a known album as "Unknown"
    toc = "+".join(str(n) for n in [first, last, leadout] + [offsets[t] for t in sorted(offsets)])
    url = ("https://musicbrainz.org/ws/2/discid/%s?toc=%s&inc=artist-credits+recordings"
           "&fmt=json&cdstubs=no" % (did, toc))
    for attempt in range(5):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(req, timeout=20) as r:
                return pick_release(json.load(r), did, len(offsets))
        except urllib.error.HTTPError as ex:
            if ex.code == 404:
                return None
            error = ex
        except (OSError, ValueError) as ex:
            error = ex
        log.warning("MusicBrainz: %s", error)
        time.sleep(3 * (attempt + 1))
    raise RuntimeError("cannot reach MusicBrainz: insert the disc again later")


def safe(name, limit=180):
    # ai_comment: a file name valid on ext4, NTFS and exFAT
    name = re.sub(r'[\\/:*?"<>|\x00-\x1f]', "-", name)
    name = name.encode()[:limit].decode("utf-8", "ignore")
    return name.strip(" .") or "Unknown"


def existing(folder, number):
    return glob.glob(os.path.join(glob.escape(folder), "%02d. *.flac" % number))


def rip_track(device, number, path, tags):
    wav, part = path + ".wav", path + ".part"
    try:
        # ai_comment: -X fails on a skip instead of keeping a damaged track
        subprocess.run(["cdparanoia", "-q", "-X", "-d", device, str(number), wav], check=True)
        cmd = ["flac", "--silent", "--best", "--verify", "-f", "-o", part]
        cmd += ["--tag=%s=%s" % (k, v) for k, v in tags.items() if v]
        subprocess.run(cmd + [wav], check=True)
        os.replace(part, path)   # ai_comment: only a complete file gets the final name
    finally:
        for f in (wav, part):
            if os.path.exists(f):
                os.unlink(f)


def rip(device, root, fd):
    first, last, offsets, leadout = read_toc(fd)
    did = disc_id(first, last, offsets, leadout)
    numbers = sorted(offsets)

    # ai_comment: a disc ripped here before is recognised by its marker, even offline
    for marker in glob.glob(os.path.join(glob.escape(root), "*", "*", ".discid-" + glob.escape(did))):
        if all(existing(os.path.dirname(marker), n) for n in numbers):
            log.info("already ripped: %s", os.path.dirname(marker))
            return 0

    info = lookup(did, first, last, offsets, leadout)
    if info is None:
        log.warning("disc %s is not in MusicBrainz", did)
        info = {"artist": "Unknown Artist", "album": "Unknown Album [%s]" % did, "date": "",
                "tracks": [{"title": "Track %02d" % n, "artist": ""} for n in numbers]}

    folder = os.path.join(root, safe(info["artist"]), safe(info["album"]))
    if all(existing(folder, n) for n in numbers):
        log.info("already ripped: %s", folder)
        return 0
    os.makedirs(folder, exist_ok=True)

    failed = []
    for n, track in zip(numbers, info["tracks"]):
        if existing(folder, n):
            continue
        path = os.path.join(folder, "%02d. %s.flac" % (n, safe(track["title"])))
        log.info("ripping track %d of %d: %s", n, numbers[-1], track["title"])
        tags = {"ARTIST": track["artist"], "ALBUMARTIST": info["artist"], "ALBUM": info["album"],
                "TITLE": track["title"], "TRACKNUMBER": str(n), "TRACKTOTAL": str(len(numbers)),
                "DATE": info["date"], "MUSICBRAINZ_DISCID": did}
        try:
            rip_track(device, n, path, tags)
        except subprocess.CalledProcessError as ex:
            log.error("track %d failed: %s", n, ex)
            failed.append(n)
    if failed:
        log.error("incomplete, clean the disc and insert it again: tracks %s", failed)
        return 1
    open(os.path.join(folder, ".discid-" + did), "w").close()
    log.info("done: %s", folder)
    return 0


def eject(fd):
    try:
        fcntl.ioctl(fd, CDROM_LOCKDOOR, 0)
        fcntl.ioctl(fd, CDROMEJECT, 0)
    except OSError as ex:
        log.warning("cannot eject: %s", ex)


def main():
    p = argparse.ArgumentParser(description="Rip an audio CD to FLAC")
    p.add_argument("--device", default="/dev/sr0")
    p.add_argument("--mount", default="/mnt/2TB_USB", help="must be mounted before ripping")
    p.add_argument("--output", default="/mnt/2TB_USB/audio/flac")
    p.add_argument("--no-eject", action="store_true")
    args = p.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    # ai_comment: without this an unplugged USB disk would fill the system disk
    if not os.path.ismount(args.mount):
        log.error("%s is not mounted", args.mount)
        return 1
    fd = os.open(args.device, os.O_RDONLY | os.O_NONBLOCK)
    try:
        wait_for_disc(fd)
        if fcntl.ioctl(fd, CDROM_DISC_STATUS, 0) not in (CDS_AUDIO, CDS_MIXED):
            log.info("not an audio CD: nothing to do")
            return 0
        result = rip(args.device, args.output, fd)
        if not args.no_eject:
            eject(fd)
        return result
    except (RuntimeError, OSError) as ex:
        log.error("%s", ex)
        return 1
    finally:
        os.close(fd)


if __name__ == "__main__":
    sys.exit(main())
