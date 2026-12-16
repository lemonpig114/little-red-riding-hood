"""Bake layered painterly slopes for the Dawn cottage, without changing the path profile."""
from pathlib import Path
import ast
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

opening = Path(__file__).resolve().parents[1] / "godot_project" / "opening"
profile = ast.literal_eval((opening / "profile.gd").read_text().split("ROAD =", 1)[1].strip())
out = opening / "art"
rng = np.random.default_rng(819)
left, top, width, height = -1200, -280, 4620, 1000
x = np.arange(width, dtype=np.float32) + left
y = np.arange(height, dtype=np.float32)[:, None] + top
floor = np.interp(x, *zip(*profile)).astype("f")

def smooth(a, b, v):
    t = np.clip((v-a)/(b-a), 0, 1)
    return t*t*(3-2*t)

def noise(dx, dy):
    z = rng.normal(0, 1, (height//dy+2, width//dx+2)).astype("f")
    return np.array(Image.fromarray(z).resize((width, height), Image.Resampling.BICUBIC))

def paint(p, positions, tones):
    return np.stack([np.interp(p, positions, values) for values in zip(*[bytes.fromhex(k) for k in tones])], axis=2).astype("f")

def image(rgb, opacity):
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), np.clip(opacity*255, 0, 255)]).astype("uint8"))

local = smooth(-1200, -950, x) * (1-smooth(1800, 3050, x))
fold = (25*np.sin(x/252)+17*np.sin(x/113)+13*np.cos(x/477))
depth = (y-floor-72)/(1.0+.22*np.sin(x/330)) + fold*smooth(28, 145, y-floor)
large = noise(200, 93)
medium = noise(63, 31)
fine = noise(7, 4)
grain = noise(2, 2)
rgb = paint(depth + large*24 + medium*12, [-14, 30, 130, 245, 365, 570, 740],
            ["747c42", "85894a", "676a39", "7b6545", "6a5741", "54483a", "3d372d"])
rgb += (6*large + 3*medium + 2.3*fine + 2*grain)[..., None]
face_alpha = smooth(29, 72, y-floor + fine*11 + medium*8) * local
base = image(rgb, np.ones(depth.shape, dtype="f"))
details = Image.new("RGBA", base.size)
d = ImageDraw.Draw(details)
# Brush dabs follow the slope; keep smaller pale accents and dark folds interleaved.
for _ in range(11400):
    i = int(rng.integers(0, width-20))
    dep = float(rng.uniform(32, 545))
    j = round(floor[i]-top+dep)
    if not 2 < j < height-15:
        continue
    k = int(rng.integers(3, 28))
    color = tuple(int(c) for c in np.clip(rgb[j, i] + rng.uniform(-21, 26), 0, 255))
    d.line((i, j, i+k, j+int(rng.integers(-5, 7))), (*color, int(rng.integers(45, 150))), int(rng.integers(1, 4)))

# Eroded outcrops form small, broken clusters instead of a repeated shelf.
for xc, dep, count in [(-740, 186, 10), (-340, 266, 9), (155, 154, 6), (490, 277, 11),
                      (990, 129, 7), (1260, 240, 7), (1560, 151, 8), (2000, 255, 10), (2330, 152, 8)]:
    for _ in range(count):
        i = round(xc-left+rng.normal(0,76))
        j = round(floor[i]-top+dep+rng.normal(0,24))
        w, h = rng.uniform(22, 91), rng.uniform(9, 28)
        points = [(i-w*.5,j+h*.15),(i-w*.28,j-h*.35),(i+w*.11,j-h*.5),
                  (i+w*.43,j-h*.15),(i+w*.53,j+h*.27),(i+w*.1,j+h*.5),(i-w*.37,j+h*.41)]
        pigment = int(rng.integers(-9, 18))
        d.polygon(points, tuple(v+pigment for v in (95,86,70))+(205,))
        d.line(points[:4], tuple(v+pigment for v in (154,140,110))+(130,), 2)
        d.line(points[4:], (55,45,36,115), 2)
        if rng.uniform() < .67:
            d.line((i-w*.27,j-h*.34,i+w*.07,j-h*.44), (130,137,77,155), 3)

# Foreground grass tips interrupt the lane edge without covering the walkable strip.
for _ in range(3250):
    i = int(rng.integers(12,width-12))
    dep = float(rng.uniform(56, 145) if rng.uniform()<.8 else rng.uniform(145, 315))
    j = round(floor[i]-top+dep)
    h = float(rng.uniform(2, 14 if dep<145 else 9))
    slant = float(rng.uniform(-.55,.65))*h
    ink = [(132,140,69,145),(96,114,57,155),(186,173,91,140),(66,82,44,155)][rng.integers(0,4)]
    d.polygon([(i-1,j),(i+slant,j-h),(i+2,j+1)], ink)
base = Image.alpha_composite(base, details.filter(ImageFilter.GaussianBlur(.33)))
base.putalpha(Image.fromarray((255*face_alpha).astype("uint8")))
# Blend the pre-existing porch/bank join at x=700 without touching either asset.
join, feather = 1900, 98
porch = np.asarray(Image.open(out / "porch_lane.png").convert("RGBA").crop((join-feather, 0, join, height)))
bank = np.asarray(Image.open(out / "bank1.png").convert("RGBA").crop((0, 0, feather, height)))
aa = np.concatenate((porch, porch[:, ::-1]), axis=1)
bb = np.concatenate((bank[:, ::-1], bank), axis=1)
u = np.arange(-feather, feather, dtype="f")
weight = smooth(-feather, feather, u)[None, :, None]
patch = aa*(1-weight)+bb*weight
patch[..., 3] *= (1-smooth(0, feather, abs(u))) * smooth(-48, -12, y-floor[join-feather:join+feather])
patch = Image.fromarray(patch.astype("uint8"))
patch.alpha_composite(base.crop((join-feather, 0, join+feather, height)))
base.paste(patch, (join-feather, 0))
base.save(out / "cottage_slope_front.png", optimize=True)

# A cooler shoulder behind the house, cut against the existing pasture and horizon.
ridge = np.interp(x, [-1200,-850,-420,0,400,820,1250,1750,2300,2860,3420],
                    [-42,-107,-172,-191,-154,-126,-146,-84,-55,22,86])
ridge += 12*np.sin(x/185) + 6*np.sin(x/71) + 3*np.sin(x/20)
back_depth = y-ridge
back_rgb = paint(back_depth+large*18+medium*8, [0,35,112,198,340], 
                 ["8c975d","969d5b","818c51","687b49","596744"])
back_rgb += (5*large+3*medium+2*fine+grain+np.maximum(fine-0.8, 0)*3)[...,None]
back_alpha = smooth(-4, 12, back_depth+fine*3) * local
image(back_rgb, back_alpha).crop((0,0,width,650)).save(out/"cottage_shoulder.png", optimize=True)

