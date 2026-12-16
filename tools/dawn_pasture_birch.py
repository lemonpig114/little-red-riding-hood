"""Bake only the solitary birch where the stone wall meets the pasture.

blender -b --factory-startup -P tools/dawn_pasture_birch.py
The shared orchard and woodland textures are untouched. Coordinates are the
opening's painted world units: y up, ground at 0, original 1024 x 1536 frame.
"""
from math import sin, cos, pi, hypot
import random
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import dawn_tree as brush

NAME = 'pasture_birch'
brush.apple = False
brush.height = 1536
brush.sc.render.resolution_x, brush.sc.render.resolution_y = 1024, brush.height
brush.cam.location.y = (brush.height / 2 - 26) / 100
brush.cam.data.ortho_scale = brush.height / 100
random.seed(517)
r = random.uniform

# Keep the original planted root, trunk gesture, scale and bark registration.
def trunk(t):
    return 36 * sin(6 * t) - 78 * t

brush.limb([(trunk(i/8), 1340*i/8 - 14, (49*(1-i/8)+4) * (1.36 if i==0 else 1))
            for i in range(9)], 10)

# Deliberately unequal tiers. Each fork starts on a parent knot, not at the
# centre of a disembodied leaf cloud. Retain windows towards the mill and flock.
def side(points, depth=2):
    brush.limb(points, depth)

side([(9,400,17),(57,475,14),(128,520,12),(198,542,9),(255,583,6),(309,663,1)])
side([(128,520,10),(151,574,8),(145,636,5),(170,722,1)])
side([(198,542,7),(270,536,5),(321,560,3),(367,614,1)])
side([(-10,538,17),(-62,605,14),(-120,654,12),(-206,681,9),(-295,733,6),(-355,818,1)])
side([(-120,654,9),(-149,716,7),(-163,794,4),(-210,848,1)])
side([(-206,681,6),(-256,673,4),(-317,693,1)])
side([(-43,702,15),(8,761,13),(82,804,11),(151,873,9),(238,903,6),(306,976,1)])
side([(82,804,9),(93,866,7),(82,946,5),(107,1010,1)])
side([(151,873,7),(198,944,4),(213,1022,1)])
side([(-76,858,13),(-157,928,10),(-245,965,7),(-277,1054,4),(-322,1129,1)])
side([(-157,928,7),(-172,1007,5),(-217,1082,1)])
side([(-94,1005,10),(-27,1087,8),(63,1121,6),(134,1198,1)])
side([(-27,1087,6),(-17,1183,4),(19,1262,1)])
side([(-100,1119,9),(-153,1187,7),(-230,1259,1)])
side([(-71,842,10),(-28,890,8),(1,949,4),(-33,1015,2)],-4)
side([(-15,558,11),(-61,576,8),(-128,561,5),(-174,576,2)],-3)
side([(-20,594,10),(31,651,8),(44,721,4),(93,765,2)],-5)
side([(-91,1288,5),(-54,1357,3),(-53,1401,1)])

brush.render(NAME)

# The fine twigs live on the same wind grid as their leaves, so they move
# together instead of exposing a row of static bare tips during a gust.
# A pinna curves away from a supporting limb, then bends under its own weight.
def spray(x, y, X, Y, spread, depth, light=0.0):
    dx, dy = X - x, Y - y
    length = hypot(dx,dy)
    nx, ny = -dy/length, dx/length
    sign = 1 if dx>0 else -1
    bow = r(.06,.16) * spread
    def axis(t):
        return x + dx*t, y + dy*t + bow*sin(t*pi)
    def tone(value):
        value = max(0.,min(1.,value))
        if value<.48:
            return brush.mix((20,46,37),(89,114,54),value/.48)
        return brush.mix((89,114,54),(219,207,106),(value-.48)/.52)
    def stem(a,b,c,d,w,v,z):
        brush.twig(a,b,c,d,w,v,z)
    # Brush z-depth and pigment brightness are continuous across each spray.
    # Stagger tips rather than emitting the same two leaves at regular steps.
    for j in range(4):
        stem(*axis(j/4),*axis((j+1)/4),3.-j*.55,2.45-j*.55,-9)
    count = max(9,round(spread*.16+length*.048))
    for j in range(count):
        t = min(.99,(j+r(.06,.93))/count)
        a,b = axis(t*.83)
        lateral = (-1 if j%2 else 1) * spread*r(.55,1.1)*(.58+sin(t*pi)*.46)
        f,g = axis(min(1.,t+.19))
        f += nx*lateral + sign*r(-8,14)
        g += ny*lateral - spread*r(.12,.52)
        rise = r(.1,.44)*spread
        sway = r(-6,6)
        def arc(u):
            return a+(f-a)*u+sway*sin(pi*u), b+(g-b)*u+rise*sin(pi*u)
        z = depth+r(-8,9)
        for k in range(3):
            stem(*arc(k/3),*arc((k+1)/3),1.5-k*.39,1.11-k*.39,-8)
        amount = max(7,int(hypot(f-a,g-b)/6))
        for i in range(amount+1):
            u = min(1.,(i+r(.03,.99))/amount)
            A,B = arc(u)
            shade = (.445 + .31*(B-(y+dy*t))/spread
                     - .10*(A-X)/spread + light + r(-.10,.10) -.19*max(0.,(y+dy*t-B)/spread))
            angle = r(-1.28,1.35)+sign*.26 + (.2 if i%2 else -.2)
            L = r(16,31)*(1-.11*u)
            brush.leaf(A,B,z+u*3,angle,L,L*r(.31,.45),tone(shade))
            if r(0,1)<.39:
                brush.leaf(A,B,z+4,-.5*angle+r(-.65,.65),L*.85,L*.34,tone(shade+r(-.06,.08)))

# Individual branch fans overlap along their inside edges, leaving the first
# third of the larger side branches open. Lower sprays turn down naturally;
# the crown tapers and catches more of the yellow morning light.
fans = [
    (255,583,357,648,62,32,.04),(309,663,355,706,51,45,.12),
    (321,560,391,540,44,30,-.04),(198,542,278,506,53,54,.01),
    (151,574,225,623,51,72,.09),(145,636,199,706,53,51,.13),
    (170,722,260,753,53,67,.15),(145,636,124,623,36,61,.04),
    (-206,681,-290,654,52,49,.05),(-295,733,-373,707,62,43,.09),
    (-355,818,-414,789,52,31,.16),(-295,733,-332,828,59,53,.15),
    (-163,794,-280,843,64,70,.12),(-149,716,-212,764,60,48,.12),
    (-210,848,-197,908,50,62,.10),(-62,605,-115,616,34,72,-.04),
    (151,873,249,843,61,46,-.03),(238,903,334,894,66,54,.06),
    (306,976,352,1015,48,35,.10),(238,903,289,1006,61,55,.13),
    (198,944,198,1020,66,27,.07),(213,1022,259,1068,58,42,.16),
    (93,866,143,836,50,65,.04),(82,946,129,1005,55,58,.13),
    (8,761,66,747,39,49,-.02),(-37,707,-61,738,41,55,.03),
    (-245,965,-364,948,55,45,.02),(-277,1054,-362,1028,64,33,.09),
    (-322,1129,-338,1150,49,55,.10),(-217,1082,-303,1131,60,60,.08),
    (-172,1007,-223,989,45,38,.06),(-157,928,-123,928,63,39,.09),
    (-94,1005,-60,1034,64,46,-.05),(-27,1087,87,1084,68,44,.03),
    (63,1121,171,1160,68,63,.13),(134,1198,176,1240,52,38,.16),
    (-17,1183,46,1227,77,36,.06),(19,1262,93,1286,58,53,.12),
    (-100,1119,-162,1139,57,61,.11),(-153,1187,-258,1176,66,45,.09),
    (-230,1259,-258,1294,45,54,.14),(-153,1187,-180,1294,61,42,.15),
    (-97,1228,-24,1291,69,65,.06),(-91,1288,-161,1335,60,38,.12),
    (-54,1357,22,1367,53,53,.12),(-53,1401,-88,1422,46,66,.19),
    # A few shaded sprays close the canopy at the inner forks, not across
    # the outer silhouette; the sky should show through between boughs.
    (-157,928,-228,859,61,18,-.04),(-245,965,-292,964,66,20,.01),
    (-76,858,-51,920,65,42,-.04),(-28,890,29,969,68,37,.03),
    (1,949,-38,1040,47,64,.11),(-17,1183,-130,1190,77,49,.01),
    (93,866,191,895,67,40,-.06),(82,946,194,991,67,53,.07),
    (44,721,141,786,63,36,-.07),(31,651,79,642,48,61,-.14),
    (-61,576,-116,578,56,25,-.06),(-128,561,-193,556,50,38,-.12),
    (-120,654,-172,647,53,52,.07),(-149,716,-213,710,62,40,-.03),
    (-206,681,-276,752,75,29,-.05),(-76,858,-135,829,63,47,.07),
    (151,574,255,570,60,21,-.11),(255,583,316,620,61,34,-.08),
    (198,542,265,483,56,24,-.08),(145,636,251,679,65,62,.02),
]
for fan in fans:
    spray(*fan)
brush.split_leaves(NAME, Path(__file__).name)
brush.render(NAME+'_leaf')
