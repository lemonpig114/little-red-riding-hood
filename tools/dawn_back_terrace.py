"""Paint the cottage's back terrace, independent of the front bank and collision."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

opening = Path(__file__).resolve().parents[1] / "godot_project" / "opening"
left, top, width, height = 560, -300, 1336, 400
x = np.arange(width, dtype="f") + left
y = np.arange(height, dtype="f")[:, None] + top
rng = np.random.default_rng(6112026)

def smooth(a, b, value):
    t = np.clip((value-a)/(b-a), 0, 1)
    return t*t*(3-2*t)

def noise(dx, dy):
    samples = rng.normal(0, 1, (height//dy+2, width//dx+2)).astype("f")
    return np.array(Image.fromarray(samples).resize((width, height), Image.Resampling.BICUBIC))

def palette(value, stops, tones):
    return np.stack([np.interp(value, stops, channel) for channel in zip(*[bytes.fromhex(k) for k in tones])], 2)

def curve(anchors):
    xx, yy = np.array(anchors).T
    panel = np.clip(np.searchsorted(xx, x)-1, 0, len(xx)-2)
    t = smooth(xx[panel], xx[panel+1], x)
    return yy[panel]*(1-t)+yy[panel+1]*t

# The high patch only fills the corner behind the right wall. The old shoulder
# remains visible in the dip below the laundry and beyond the first birch.
crest = curve([(560,-245), (700,-219), (857,-161), (1000,-179),
               (1230,-127), (1410,-103), (1600,-140), (1896,-93)])
crest += 6*np.sin(x/37) + 2*np.sin(x/9)
lip = curve([(560,-164), (745,-143), (887,-104), (990,-127),
             (1170,-77), (1320,-56), (1490,-81), (1630,-96), (1896,-41)])
lip += 6*np.sin(x/45) + 3*np.cos(x/17)
coarse, middle, fine, grain = noise(110,44), noise(28,13), noise(7,4), noise(2,2)
u = (y-crest)/(lip-crest)
cap = palette(u+coarse*.05+middle*.06, [0,.25,.56,.84,1.04],
              ["a5ab5d","afb263","8d9a51","7e8944","707a3a"])

# Sunlit grass rolls into shaded turf that merges
# with the darker grass behind the fence. Avoid a horizontal stripe.
depth = y-lip + middle*6 + fine*2
bank = palette(depth+coarse*5, [-7,5,18,43,84,120],
               ["828d43","717d3d","778643","909a50","78813c","555f39"])
blend = smooth(-5,9,depth)[...,None]
rgb = cap*(1-blend) + bank*blend
rgb += (7*coarse + 4*middle + 3*fine + 2*grain)[...,None]

# Shadows follow the projected rear foundation and the first apple tree.
# They are applied over the exposed rock as well as the soil.
def shadow(cx, cy, rx, ry):
    return np.exp(-((x-cx)/rx)**2-((y-cy)/ry)**2)

shade = (34*shadow(743,-126,55,48) + 29*shadow(801,-35,43,48) +
         36*shadow(950,-22,138,69) + 15*shadow(1003,-102,180,64))
shade *= np.clip(1 + .12*middle + .08*fine,.5,1.4)
base = Image.fromarray(np.clip(rgb,0,255).astype("uint8")).convert("RGBA")
marks = Image.new("RGBA", base.size)
d = ImageDraw.Draw(marks)

# Tilted slabs emerging from the turf. The first seam meets the rear wall
# above the top rail; the small second seam is seen between the two rails.
def ledge(cx, cy, w, h, tilt):
    def point(u, v):
        return (cx-left+u*w, cy-top+v*h+u*tilt)
    a,b,c,e,f,g,k = [point(*p) for p in [(-.53,.07),(-.39,-.35),(.22,-.53),
                     (.49,-.3),(.46,.27),(.21,.46),(-.37,.39)]]
    knee, shoulder = point(.18,-.04),point(-.32,-.06)
    tone = int(rng.integers(-9,9))
    def pigment(color):
        return tuple(i+tone for i in color)+(223,)
    d.polygon([a,b,c,e,f,g,k], pigment((115,101,79)))
    d.polygon([a,b,c,e,knee,shoulder], pigment((161,149,112)))
    d.polygon([knee,e,f,g], pigment((86,76,64)))
    d.line([a,k,g,f], (58,51,39,155), 3)
    d.line([b,c], (182,173,125,190), 2)
    for _ in range(int(w/6)):
        u,v = rng.uniform(-.36,.08),rng.uniform(-.25,.35)
        d.line([point(u,v),point(u+.14,v-.03)], (177,157,118,95), 1)

for stone in [(756,-125,59,34,7), (796,-116,32,21,4), (831,-104,52,25,10),
              (862,-97,23,11,3), (821,-50,45,24,-4), (849,-44,23,14,1),
              (1031,-65,53,25,-6), (1069,-57,38,16,2), (1102,-53,23,12,-3),
              (1270,-39,37,17,-5), (1304,-37,28,12,2), (1463,-58,55,29,-7), (1500,-51,21,13,-3), (1519,-79,46,19,-6), (1553,-84,31,16,-2)]:
    ledge(*stone)

# Low clumps break the lip at unequal intervals. Keep the cap open and
# brush pigment along the contour rather than planting another flower row.
for _ in range(138):
    i = int(rng.integers(10,width-12))
    j = lip[i]-top+rng.uniform(-9,38)
    for _ in range(7):
        a, b = i+rng.uniform(-9,9), j+rng.uniform(-2,3)
        h = rng.uniform(4,15)
        color = [(115,127,58,195),(173,164,80,165),(75,86,44,176)][rng.integers(3)]
        d.polygon([(a-2,b),(a+rng.uniform(-5,7),b-h),(a+2,b)],color)
for _ in range(1350):
    i = int(rng.integers(0,width-20))
    j = int(rng.uniform(crest[i]-top+1,-top+24))
    color = (237,212,140,68) if rng.random()<.56 else (39,49,28,65)
    d.line((i,j,i+rng.integers(3,11),j+rng.integers(-3,4)),color,int(rng.integers(1,4)))

base = Image.alpha_composite(base,marks)
rgb = np.asarray(base)[:,:,:3] - shade[...,None]*[1.1,.91,.61]
alpha = (smooth(-3,5,y-crest+fine*2+grain) * smooth(560,715,x)
         * (1-smooth(1580,1860,x)) * (1-smooth(36,88,y)))
base = Image.fromarray(np.clip(rgb,0,255).astype("uint8"))
base.putalpha(Image.fromarray((255*alpha).astype("uint8")))
base.save(opening/"art/cottage_back_terrace.png")
