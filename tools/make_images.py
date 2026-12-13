"""Generates the channel icons and splash screens into images/."""
import os, sys
from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "images")
BG = (16, 24, 32)
ACCENT = (46, 155, 255)

def font(size):
    for f in ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
              "/usr/share/fonts/dejavu/DejaVuSans-Bold.ttf"]:
        if os.path.exists(f):
            return ImageFont.truetype(f, size)
    return ImageFont.load_default()

def draw(w, h, path, sub=True):
    im = Image.new("RGB", (w, h), BG)
    d = ImageDraw.Draw(im)
    # TV outline with a play triangle
    s = min(w, h) * 0.42
    cx, cy = w / 2, h * (0.40 if sub else 0.5)
    d.rounded_rectangle([cx - s * 0.75, cy - s * 0.48, cx + s * 0.75, cy + s * 0.48],
                        radius=int(s * 0.08), outline=ACCENT, width=max(3, int(s * 0.05)))
    t = s * 0.25
    d.polygon([(cx - t * 0.7, cy - t), (cx - t * 0.7, cy + t), (cx + t, cy)], fill=(255, 255, 255))
    if sub:
        f = font(int(h * 0.10))
        text = "Tvheadend"
        tw = d.textlength(text, font=f)
        d.text(((w - tw) / 2, cy + s * 0.62), text, font=f, fill=(255, 255, 255))
    im.save(os.path.join(OUT, path))

def spinner(size, path):
    """Busy spinner: a ring of dots fading round; BusySpinner rotates it."""
    import math
    scale = 4  # draw large, then shrink for smooth edges
    big = size * scale
    im = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    n = 12
    r_ring = big * 0.38
    r_dot = big * 0.085
    for i in range(n):
        a = 2 * math.pi * i / n
        x = big / 2 + r_ring * math.sin(a)
        y = big / 2 - r_ring * math.cos(a)
        alpha = int(255 * (0.15 + 0.85 * i / (n - 1)))
        d.ellipse([x - r_dot, y - r_dot, x + r_dot, y + r_dot], fill=ACCENT + (alpha,))
    im.resize((size, size), Image.LANCZOS).save(os.path.join(OUT, path))

def ctl_icons(size=56):
    """White player-control icons on a transparent background."""
    S = size * 4  # draw large, shrink for smooth edges
    W = (255, 255, 255, 255)

    def new():
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        return im, ImageDraw.Draw(im)

    def tri(d, x0, x1, ymid, h, right=True):
        if right:
            d.polygon([(x0, ymid - h), (x0, ymid + h), (x1, ymid)], fill=W)
        else:
            d.polygon([(x1, ymid - h), (x1, ymid + h), (x0, ymid)], fill=W)

    def save(im, name):
        im.resize((size, size), Image.LANCZOS).save(os.path.join(OUT, "ctl_" + name + ".png"))

    c, u = S / 2, S / 16
    im, d = new(); tri(d, 5 * u, 12 * u, c, 4.5 * u); save(im, "play")
    im, d = new(); d.rectangle([4.5 * u, 3.5 * u, 7 * u, 12.5 * u], fill=W); d.rectangle([9 * u, 3.5 * u, 11.5 * u, 12.5 * u], fill=W); save(im, "pause")
    im, d = new(); d.rectangle([4 * u, 4 * u, 12 * u, 12 * u], fill=W); save(im, "stop")
    im, d = new(); tri(d, 1.5 * u, 8 * u, c, 4 * u, False); tri(d, 8 * u, 14.5 * u, c, 4 * u, False); save(im, "rewind")
    im, d = new(); tri(d, 1.5 * u, 8 * u, c, 4 * u); tri(d, 8 * u, 14.5 * u, c, 4 * u); save(im, "ffwd")
    im, d = new(); d.rectangle([3 * u, 4 * u, 5 * u, 12 * u], fill=W); tri(d, 5 * u, 13 * u, c, 4 * u, False); save(im, "stepback")
    im, d = new(); d.rectangle([11 * u, 4 * u, 13 * u, 12 * u], fill=W); tri(d, 3 * u, 11 * u, c, 4 * u); save(im, "stepfwd")
    # info: ring with an "i"
    im, d = new(); d.ellipse([2 * u, 2 * u, 14 * u, 14 * u], outline=W, width=int(1.3 * u))
    d.ellipse([7.1 * u, 4.2 * u, 8.9 * u, 6 * u], fill=W); d.rectangle([7.1 * u, 7 * u, 8.9 * u, 11.8 * u], fill=W); save(im, "info")
    # media info: a film frame with lines of text beside it
    im, d = new(); d.rounded_rectangle([1.5 * u, 3 * u, 14.5 * u, 13 * u], radius=u, outline=W, width=int(1.1 * u))
    for y in (5.6, 7.6, 9.6):
        d.rectangle([4 * u, y * u, 12 * u, (y + 0.9) * u], fill=W)
    save(im, "media")
    # picture size: a frame with arrows out to two corners
    im, d = new(); d.rectangle([3.5 * u, 5 * u, 12.5 * u, 11 * u], outline=W, width=int(1.1 * u))
    d.polygon([(0.8 * u, 2.3 * u), (4.8 * u, 2.3 * u), (0.8 * u, 6.3 * u)], fill=W)
    d.polygon([(15.2 * u, 13.7 * u), (11.2 * u, 13.7 * u), (15.2 * u, 9.7 * u)], fill=W)
    save(im, "size")
    # TV guide: a grid of programme blocks with a small picture in the corner
    im, d = new()
    for y, xs in ((2.5, [(1.5, 6.5), (7.3, 14.5)]), (5.7, [(1.5, 4.5), (5.3, 10.5), (11.3, 14.5)]), (8.9, [(1.5, 8.5)])):
        for x0, x1 in xs:
            d.rectangle([x0 * u, y * u, x1 * u, (y + 2.3) * u], fill=W)
    d.rectangle([9.5 * u, 9.5 * u, 14.5 * u, 13.5 * u], outline=W, width=int(0.9 * u))
    save(im, "guide")
    # channel list: lines with a picture in the corner
    im, d = new()
    for y in (2.5, 5.5, 8.5, 11.5):
        d.rectangle([1.5 * u, y * u, 2.9 * u, (y + 1.4) * u], fill=W)
        x1 = 8.2 if y >= 8.5 else 14.5
        d.rectangle([4 * u, (y + 0.2) * u, x1 * u, (y + 1.2) * u], fill=W)
    d.rectangle([9.5 * u, 9.5 * u, 14.5 * u, 13.5 * u], outline=W, width=int(0.9 * u))
    save(im, "channels")
    # channel up / down: chevron-style triangles
    im, d = new(); d.polygon([(c, 3.5 * u), (13 * u, 11.5 * u), (3 * u, 11.5 * u)], fill=W); save(im, "chup")
    im, d = new(); d.polygon([(c, 12.5 * u), (13 * u, 4.5 * u), (3 * u, 4.5 * u)], fill=W); save(im, "chdown")
    # audio: a speaker with sound waves
    im, d = new()
    d.rectangle([1.5 * u, 6 * u, 4.5 * u, 10 * u], fill=W)
    d.polygon([(4.5 * u, 6 * u), (8.5 * u, 2.5 * u), (8.5 * u, 13.5 * u), (4.5 * u, 10 * u)], fill=W)
    d.arc([7 * u, 5 * u, 12 * u, 11 * u], -55, 55, fill=W, width=int(1.1 * u))
    d.arc([7 * u, 2 * u, 15 * u, 14 * u], -55, 55, fill=W, width=int(1.1 * u))
    save(im, "audio")
    # shuffle: two crossing paths, each ending in an arrow head
    im, d = new()
    lw = int(1.2 * u)
    d.line([(1.5 * u, 4.5 * u), (5 * u, 4.5 * u), (10 * u, 11.5 * u), (12.5 * u, 11.5 * u)], fill=W, width=lw, joint="curve")
    d.line([(1.5 * u, 11.5 * u), (5 * u, 11.5 * u), (10 * u, 4.5 * u), (12.5 * u, 4.5 * u)], fill=W, width=lw, joint="curve")
    tri(d, 12 * u, 15 * u, 4.5 * u, 2 * u)
    tri(d, 12 * u, 15 * u, 11.5 * u, 2 * u)
    save(im, "shuffle")

    # search: a magnifying glass
    im, d = new()
    d.ellipse([2.5 * u, 2.5 * u, 10.5 * u, 10.5 * u], outline=W, width=int(1.6 * u))
    d.line([(9.2 * u, 9.2 * u), (13.5 * u, 13.5 * u)], fill=W, width=int(2.2 * u))
    save(im, "search")

    # playlist: three lines, a play triangle by the last
    im, d = new()
    for y in (4, 7.5, 11):
        d.rectangle([2 * u, (y - 0.8) * u, (9 if y == 11 else 13) * u, (y + 0.8) * u], fill=W)
    tri(d, 10.5 * u, 14.5 * u, 11 * u, 2.2 * u)
    save(im, "playlist")

os.makedirs(OUT, exist_ok=True)
spinner(48, "spinner.png")
def home_icons(size=200):
    """Large white icons for the home menu."""
    S = size * 4
    W = (255, 255, 255, 255)
    u = S / 16
    def new():
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        return im, ImageDraw.Draw(im)
    def save(im, name):
        im.resize((size, size), Image.LANCZOS).save(os.path.join(OUT, "home_" + name + ".png"))
    lw = int(0.9 * u)
    # live TV: a screen on a stand with an aerial
    im, d = new()
    d.rounded_rectangle([1.5 * u, 4.5 * u, 14.5 * u, 12.5 * u], radius=int(0.8 * u), outline=W, width=lw)
    d.line([(5 * u, 1.2 * u), (8 * u, 4.4 * u), (11 * u, 1.2 * u)], fill=W, width=lw)
    d.rectangle([5.5 * u, 13.3 * u, 10.5 * u, 14.2 * u], fill=W)
    d.polygon([(6.6 * u, 6.4 * u), (6.6 * u, 10.6 * u), (10.4 * u, 8.5 * u)], fill=W)
    save(im, "live")
    # recordings: a strip of film
    im, d = new()
    d.rounded_rectangle([2 * u, 2 * u, 14 * u, 14 * u], radius=int(0.8 * u), outline=W, width=lw)
    d.line([(4.6 * u, 2 * u), (4.6 * u, 14 * u)], fill=W, width=lw)
    d.line([(11.4 * u, 2 * u), (11.4 * u, 14 * u)], fill=W, width=lw)
    for y in (3.6, 6.6, 9.6, 12.6):
        d.rectangle([2.9 * u, (y - 0.35) * u, 3.7 * u, (y + 0.35) * u], fill=W)
        d.rectangle([12.3 * u, (y - 0.35) * u, 13.1 * u, (y + 0.35) * u], fill=W)
    d.line([(4.6 * u, 8 * u), (11.4 * u, 8 * u)], fill=W, width=lw)
    save(im, "recordings")
    # timers: a clock face
    im, d = new()
    d.ellipse([1.8 * u, 1.8 * u, 14.2 * u, 14.2 * u], outline=W, width=lw)
    import math
    for i in range(12):
        a = math.pi * i / 6
        r0, r1 = (4.7 if i % 3 == 0 else 5.2) * u, 5.6 * u
        d.line([(8 * u + r0 * math.sin(a), 8 * u - r0 * math.cos(a)), (8 * u + r1 * math.sin(a), 8 * u - r1 * math.cos(a))], fill=W, width=int(0.5 * u))
    d.line([(8 * u, 8 * u), (8 * u, 4 * u)], fill=W, width=lw)
    d.line([(8 * u, 8 * u), (10.8 * u, 9.8 * u)], fill=W, width=lw)
    d.ellipse([7.3 * u, 7.3 * u, 8.7 * u, 8.7 * u], fill=W)
    save(im, "timers")
    # settings: a cog
    im, d = new()
    for i in range(8):
        a = math.pi * i / 4
        pts = []
        for da, r in ((-0.2, 5.0), (-0.13, 6.6), (0.13, 6.6), (0.2, 5.0)):
            pts.append((8 * u + r * u * math.sin(a + da), 8 * u - r * u * math.cos(a + da)))
        d.polygon(pts, fill=W)
    d.ellipse([2.9 * u, 2.9 * u, 13.1 * u, 13.1 * u], fill=W)
    d.ellipse([5.8 * u, 5.8 * u, 10.2 * u, 10.2 * u], fill=(0, 0, 0, 0))
    save(im, "settings")
    # video (DLNA): a play button in a rounded frame
    im, d = new()
    d.rounded_rectangle([1.5 * u, 3 * u, 14.5 * u, 13 * u], radius=int(1.2 * u), outline=W, width=lw)
    d.polygon([(6.4 * u, 5.4 * u), (6.4 * u, 10.6 * u), (11 * u, 8 * u)], fill=W)
    save(im, "video")
    # music (DLNA): two beamed quavers
    im, d = new()
    d.ellipse([2.2 * u, 10.2 * u, 6.2 * u, 13.4 * u], fill=W)
    d.ellipse([9.2 * u, 8.6 * u, 13.2 * u, 11.8 * u], fill=W)
    d.rectangle([5.3 * u, 3.6 * u, 6.2 * u, 11.8 * u], fill=W)
    d.rectangle([12.3 * u, 2 * u, 13.2 * u, 10.2 * u], fill=W)
    d.polygon([(5.3 * u, 3.6 * u), (13.2 * u, 2 * u), (13.2 * u, 4.4 * u), (5.3 * u, 6 * u)], fill=W)
    save(im, "music")
    # DVD: a disc with its centre hole and a reflection
    im, d = new()
    d.ellipse([1.5 * u, 1.5 * u, 14.5 * u, 14.5 * u], outline=W, width=lw)
    d.ellipse([6 * u, 6 * u, 10 * u, 10 * u], outline=W, width=lw)
    d.arc([3.6 * u, 3.6 * u, 12.4 * u, 12.4 * u], 200, 250, fill=W, width=int(0.7 * u))
    d.arc([3.6 * u, 3.6 * u, 12.4 * u, 12.4 * u], 20, 70, fill=W, width=int(0.7 * u))
    save(im, "dvd")

def rec_dot(size=20):
    """Red dot marking a programme that is scheduled to record."""
    S = size * 4
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(im).ellipse([2, 2, S - 3, S - 3], fill=(255, 64, 64, 255))
    im.resize((size, size), Image.LANCZOS).save(os.path.join(OUT, "rec_dot.png"))

def hint_replay(size=30):
    """Instant Replay button for hint lines, like the label on the remote:
    a 3/4 circle from 6 o'clock anticlockwise round to 9 o'clock, with the
    arrow head at 9 o'clock (pointing down). White, tinted to the hint
    colour on the Roku."""
    S = size * 8
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    W = (255, 255, 255, 255)
    cx = cy = S / 2
    r = S * 0.33
    t = int(S * 0.11)
    # PIL draws clockwise from 3 o'clock: 9 o'clock (180) round to 6 (450)
    d.arc([cx - r, cy - r, cx + r, cy + r], start=180, end=450, fill=W, width=t)
    x = cx - r + t / 2 - 1   # centre line of the stroke at 9 o'clock
    w = S * 0.17
    d.polygon([(x - w, cy - S * 0.02), (x + w, cy - S * 0.02), (x, cy + S * 0.2)], fill=W)
    im.resize((size, size), Image.LANCZOS).save(os.path.join(OUT, "hint_replay.png"))

def hint_keys(size=30):
    """Remote buttons for hint lines (white, tinted on the Roku): rew, fwd,
    play (play/pause), back, the direction keys (a triangle in a ring) and
    arrows (all four)."""
    S = size * 8
    W = (255, 255, 255, 255)
    c = S / 2

    def new():
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        return im, ImageDraw.Draw(im)

    def save(im, name):
        im.resize((size, size), Image.LANCZOS).save(os.path.join(OUT, "hint_" + name + ".png"))

    def tri(d, cx, cy, r, direction):
        # solid triangle centred on (cx, cy), pointing left/right/up/down
        if direction == "right":
            pts = [(cx - r * 0.8, cy - r), (cx - r * 0.8, cy + r), (cx + r, cy)]
        elif direction == "left":
            pts = [(cx + r * 0.8, cy - r), (cx + r * 0.8, cy + r), (cx - r, cy)]
        elif direction == "up":
            pts = [(cx - r, cy + r * 0.8), (cx + r, cy + r * 0.8), (cx, cy - r)]
        else:
            pts = [(cx - r, cy - r * 0.8), (cx + r, cy - r * 0.8), (cx, cy + r)]
        d.polygon(pts, fill=W)

    # rewind / fast forward: two triangles
    for name, direction, sgn in [("rew", "left", -1), ("fwd", "right", 1)]:
        im, d = new()
        r = S * 0.22
        tri(d, c - sgn * S * 0.17, c, r, direction)
        tri(d, c + sgn * S * 0.17, c, r, direction)
        save(im, name)

    # play/pause: triangle and two bars
    im, d = new()
    tri(d, S * 0.3, c, S * 0.22, "right")
    bw = S * 0.09
    for x in (S * 0.6, S * 0.79):
        d.rectangle([x, c - S * 0.22, x + bw, c + S * 0.22], fill=W)
    save(im, "play")

    # back: arrow pointing left
    im, d = new()
    t = S * 0.11
    d.rectangle([S * 0.32, c - t / 2, S * 0.88, c + t / 2], fill=W)
    d.polygon([(S * 0.1, c), (S * 0.42, c - S * 0.27), (S * 0.42, c + S * 0.27)], fill=W)
    save(im, "back")

    # direction keys: a triangle in a ring
    ring = S * 0.07
    for direction in ("left", "right", "up", "down"):
        im, d = new()
        m = ring / 2 + 2
        d.ellipse([m, m, S - m, S - m], outline=W, width=int(ring))
        off = {"left": (-1, 0), "right": (1, 0), "up": (0, -1), "down": (0, 1)}[direction]
        tri(d, c + off[0] * S * 0.03, c + off[1] * S * 0.03, S * 0.2, direction)
        save(im, direction)

    # all four directions
    im, d = new()
    m = ring / 2 + 2
    d.ellipse([m, m, S - m, S - m], outline=W, width=int(ring))
    r = S * 0.1
    tri(d, c - S * 0.25, c, r, "left")
    tri(d, c + S * 0.25, c, r, "right")
    tri(d, c, c - S * 0.25, r, "up")
    tri(d, c, c + S * 0.25, r, "down")
    save(im, "arrows")

ctl_icons()
home_icons()
rec_dot()
hint_replay()
hint_keys()
# The channel icons and splash screens are drawn by hand: only the store
# poster is made, from the FHD icon.
store = os.path.join(OUT, "..", "docs", "store")
os.makedirs(store, exist_ok=True)
Image.open(os.path.join(OUT, "icon_focus_fhd.png")).convert("RGB").resize((540, 405), Image.LANCZOS) \
    .save(os.path.join(store, "poster_540x405.jpg"), "JPEG", quality=95)
