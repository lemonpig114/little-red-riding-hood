"""A tiny RGB/PNG compositor for the export frames. No imaging package needed."""
import base64
import functools
import json
import math
import random
import struct
import zlib
from pathlib import Path

W, H = 960, 540
PAPER = (235, 224, 197)
MUTED = (168, 178, 143)
GRID = (56, 74, 61)
GOLD = (220, 176, 107)
RED = (246, 127, 102)
THEMES = (
    ((36, 62, 48), (62, 92, 65), (217, 169, 103)),
    ((28, 54, 51), (55, 83, 67), (170, 184, 124)),
    ((24, 41, 45), (53, 68, 66), (244, 125, 103)),
)


class Canvas:
    def __init__(self):
        self.buf = bytearray(W * H * 3)

    def dot(self, x, y, rgb, alpha=255):
        if 0 <= x < W and 0 <= y < H:
            p = 3 * (y * W + x)
            if alpha >= 255:
                self.buf[p:p+3] = bytes(rgb)
            elif alpha > 0:
                for j in range(3):
                    self.buf[p+j] = (self.buf[p+j] * (255 - alpha) + rgb[j] * alpha) // 255

    def rect(self, x0, y0, x1, y1, rgb):
        x0, x1 = max(0, int(x0)), min(W, int(x1))
        y0, y1 = max(0, int(y0)), min(H, int(y1))
        if x1 <= x0 or y1 <= y0:
            return
        row = bytes(rgb) * (x1 - x0)
        for y in range(y0, y1):
            left = 3 * (y * W + x0)
            self.buf[left:left+len(row)] = row

    def polygon(self, vertices, rgb):
        edges = list(zip(vertices, vertices[1:] + vertices[:1]))
        lo = max(0, math.floor(min(y for _, y in vertices)))
        hi = min(H, math.ceil(max(y for _, y in vertices)))
        for y in range(lo, hi):
            yt = y + .5
            xs = []
            for (x0, y0), (x1, y1) in edges:
                if min(y0, y1) <= yt < max(y0, y1):
                    xs.append(x0 + (yt - y0) * (x1 - x0) / (y1 - y0))
            xs.sort()
            for a, b in zip(xs[::2], xs[1::2]):
                self.rect(math.ceil(a), y, math.ceil(b), y + 1, rgb)

    def line(self, a, b, rgb, width=1):
        x0, y0 = a
        x1, y1 = b
        steps = max(1, abs(x1-x0), abs(y1-y0))
        for j in range(steps + 1):
            x, y = round(x0 + j / steps * (x1 - x0)), round(y0 + j / steps * (y1 - y0))
            self.rect(x - width // 2, y - width // 2, x - width // 2 + width, y - width // 2 + width, rgb)

    def ellipse(self, cx, cy, rx, ry, rgb):
        for dy in range(-ry, ry+1):
            span = int(rx * math.sqrt(max(0, 1 - (dy / ry) ** 2)))
            self.rect(cx - span, cy + dy, cx + span + 1, cy + dy + 1, rgb)

    def png(self):
        def chunk(kind, data):
            return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
        scan = b"".join(b"\x00" + self.buf[j:j+3*W] for j in range(0, len(self.buf), 3*W))
        return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(scan, 5)) + chunk(b"IEND", b""))


@functools.lru_cache(maxsize=1)
def glyphs():
    source = json.loads(Path(__file__).with_name("glyphs.json").read_text(encoding="utf-8"))
    return {ch: (*row[:5], zlib.decompress(base64.b64decode(row[5]))) for ch, row in source.items()}


def text(canvas, value, x, y, px, color, limit=435):
    font = glyphs()
    origin = x
    y = int(y)
    value = " ".join(value.split())
    ratio = px / 38
    for ch in value:
        dx, dy, w, h, advance, alpha = font.get(ch, font["?"])
        left = x + round(dx*ratio)
        top = y + round(dy*ratio)
        right = left + round(w*ratio)
        bottom = top + round(h*ratio)
        if right > origin + limit:
            break
        for iy in range(max(0, bottom - top)):
            iyref = min(h-1, int(iy/ratio))
            for ix in range(max(0, right - left)):
                a = alpha[iyref*w + min(w-1, int(ix/ratio))]
                if a:
                    canvas.dot(left + ix, top + iy, color, a)
        x += max(1, round(advance*ratio))


def covered(value):
    font = glyphs()
    return bool(value) and all(ch in font or ch.isspace() for ch in value)


def stamp(c, center_x, center_y, rgb):
    c.polygon([(center_x, center_y-6), (center_x+6, center_y),
               (center_x, center_y+6), (center_x-6, center_y)], rgb)


def tree(c, x, base, height, rgb):
    x = int(x)
    c.rect(x - 1, base - height//2, x + 2, base+1, rgb)
    for offs in (0, 1, 2):
        top = base - height + offs * height // 6
        width = (height * (3 + offs)) // 17
        c.polygon([(x, top), (x + width, top + height*5//9),
                   (x + width//5, top + height*5//9 - 1), (x-width, top+height*5//9)], rgb)


def motif_strip(c, score, i, accent):
    s = score["sections"][i]
    voice_notes = [n for v in score["voices"] if v["patch"] == "piano" for n in v["notes"]
                   if s["start"] <= n[0] < s["end"] and n[-1]]
    if not voice_notes:
        voice_notes = [n for v in score["voices"] for n in v["notes"] if s["start"] <= n[0] < s["end"]]
    if not voice_notes:
        return
    lo = min(n[2] for n in voice_notes)
    hi = max(lo+10, max(n[2] for n in voice_notes))
    c.rect(75, 332, 411, 406, (29, 46, 39))
    for y in range(343, 398, 12):
        c.rect(75, y, 411, y+1, GRID)
    span = s["end"] - s["start"]
    for n in voice_notes:
        at, duration, pitch, velo, motif = n
        x = 80 + round(319 * (at - s["start"]) / span)
        width = max(3, round(319 * duration / span) - 2)
        y = 397 - round((pitch - lo) / (hi - lo) * 55)
        shade = accent if motif else MUTED
        c.rect(x, y, min(409, x+width), y+4, shade)


def landscape(c, i):
    sky, hills, accent = THEMES[min(i, 2)]
    randomizer = random.Random(291)
    c.rect(540, 87, 889, 429, (62, 77, 62))
    c.rect(542, 89, 887, 427, sky)
    c.ellipse(737 if i != 0 else 770, 176, 43, 43, hills)
    c.ellipse(737 if i != 0 else 770, 176, 37, 37, accent)
    if i > 0:
        c.ellipse(751, 166, 35, 33, sky)
    for _ in range(54):
        x, y = randomizer.randrange(552, 878), randomizer.randrange(105, 270)
        c.dot(x, y, MUTED, randomizer.randrange(60, 135))
    c.polygon([(542, 268), (613, 228), (664, 255), (722, 218), (782, 263),
               (830, 232), (886, 240), (887, 427), (542, 427)], hills)
    c.polygon([(542, 305), (620, 282), (697, 301), (768, 266), (814, 288),
               (886, 279), (887, 427), (542, 427)], (32, 52, 44))
    c.polygon([(542, 359), (627, 333), (685, 357), (742, 313), (833, 345),
               (886, 325), (887, 427), (542, 427)], (24, 39, 34))
    for a in range(16):
        x = 570 + a * 19
        y = randomizer.randrange(337, 405)
        height = randomizer.randrange(61, 127)
        tree(c, x, y, height, (21, 39, 33) if i != 2 else (20, 34, 34))
    c.polygon([(617, 426), (653, 392), (719, 368), (755, 345), (759, 344),
               (732, 373), (681, 396), (662, 426)], (87, 83, 60))
    c.line((647, 413), (675, 394), (154, 130, 83))
    c.line((683, 391), (717, 377), (154, 130, 83))
    if i == 0:
        c.rect(737, 318, 786, 346, (105, 97, 70))
        c.polygon([(728, 322), (761, 292), (794, 322)], (37, 37, 31))
        c.rect(749, 327, 760, 336, accent)
        c.rect(772, 327, 782, 336, accent)
        c.rect(763, 328, 770, 347, (57, 48, 36))
    elif i == 1:
        c.rect(754, 325, 756, 352, accent)
        c.polygon([(744, 326), (766, 321), (770, 325), (766, 329), (744, 332)], MUTED)
        stamp(c, 692, 386, accent)
    else:
        c.rect(739, 312, 778, 345, (95, 89, 69))
        c.polygon([(732, 316), (759, 291), (786, 316)], (33, 34, 31))
        c.rect(753, 321, 766, 346, (26, 34, 28))
        c.rect(753, 322, 754, 345, accent)
        c.rect(756, 330, 758, 332, accent)
    c.rect(542, 425, 887, 428, GRID)


def card(score, index):
    c = Canvas()
    section = score["sections"][index]
    for y in range(H):
        fade = int(5 * (1 - y / H))
        c.rect(0, y, W, y+1, (21 + fade, 35+fade, 29+fade))
    # Frame, registration marks, single accent.
    for x in (45, 913):
        c.rect(x, 42, x+1, 499, GRID)
    for y in (42, 498):
        c.rect(45, y, 914, y+1, GRID)
    for x, y in ((45, 42), (913, 42), (45, 498), (913, 498)):
        c.rect(x-3, y-3, x+4, y+4, GRID)
    stamp(c, 79, 93, RED)
    text(c, "STORY SCORE   /   VOL. 01", 93, 79, 16, MUTED)
    title = score["title"] if covered(score["title"]) else score["subtitle"]
    if not covered(title):
        title = "Little Red Riding Hood"
    text(c, title, 72, 120, 43 if len(title) < 17 else 29, PAPER, 455)
    if covered(score["subtitle"]) and score["subtitle"] != title:
        text(c, score["subtitle"], 74, 187, 17, MUTED, 452)
    c.rect(74, 230, 449, 231, GRID)
    _, _, accent = THEMES[min(index, 2)]
    text(c, f"CHAPTER  {index+1:02d} / {len(score['sections']):02d}", 74, 247, 14, accent)
    name = section["name"] if covered(section["name"]) else section["english"]
    if not covered(name):
        name = f"Section {index+1}"
    text(c, name, 74, 265, 39 if len(name) < 15 else 29, PAPER, 430)
    if covered(section["english"]) and section["english"] != name:
        text(c, section["english"], 76, 406, 16, MUTED)
    motif_strip(c, score, index, accent)
    landscape(c, min(index, 2))
    unit = score["totalUnits"]
    c.rect(76, 480, 887, 486, GRID)
    for j, item in enumerate(score["sections"]):
        a = 76 + int(809 * item["start"] / unit)
        b = 76 + int(809 * item["end"] / unit)
        c.rect(a, 480, max(b-2, a+1), 485, accent if j == index else (89, 99, 75))
    for i in range(0, unit + 1, 6):
        x = 76 + round(809 * i / unit)
        c.rect(x, 488, x+1, 492, GRID)
    return c.png()
