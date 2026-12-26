"""Bake the old downhill post road. Run py tools/dawn_postroad.py."""
from pathlib import Path
from math import sin, cos, pi
import random, re
import numpy as np
from PIL import Image, ImageDraw

root = Path(__file__).resolve().parents[1]/'godot_project/opening'
source = (root/'spur_profile.gd').read_text(encoding='utf8').split('const ORIGIN')[0]
px, py = np.array(re.findall(r'Vector2\((\d+),(-?\d+)\)',source),float).T
left, top, w, h = 14144, -420, 2256, 1320
X = np.arange(w)+left
floor = np.interp(X,px,py)-top
def foot(x):return floor[max(0,min(w-1,round(x)))]
random.seed(89323)
r = random.uniform
pick = random.choice
def rgb(c,d=0):return tuple(max(0,min(255,int(v+d))) for v in bytes.fromhex(c))
def poly(p,c,d=0):draw.polygon(p,rgb(c,d))
def line(p,c,n=1,d=0):draw.line(p,rgb(c,d),n)
def spot(x,y,a,b,c,d=0):draw.ellipse((x-a,y-b,x+a,y+b),rgb(c,d))
def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)

im=Image.new('RGBA',(w,h))
draw=ImageDraw.Draw(im)
# The exposed rock follows the hillside, while masonry courses remain level.
poly([(i,foot(i)+36) for i in range(0,w,4)]+[(w,h),(0,h)],'161c26')
for row in range(7):
    x=-int(r(0,160))
    while x<w:
        width=r(90,248)
        y=foot(x)+33+row*115+r(-33,10)
        slope=foot(x+width)-foot(x)+r(-37,41)
        a=(x+12,y); b=(x+width*.7,y+.7*slope-18)
        c=(x+width,y+slope+8); e=(x+width-23,y+slope+125)
        f=(x+width*.42,y+.42*slope+164); k=(x-15,y+115)
        d=r(-9,9)-min(row*5,22)
        poly([a,b,c,e,f,k],pick(['384047','3c4242','43413f','323b42']),d)
        poly([a,b,c,(x+width*.67,y+.69*slope+15),(x+6,y+28)],'595953',d)
        poly([c,e,f,(x+width*.66,y+.69*slope+58)],'252b33',d*.4)
        line([k,f,e],'151d25',4)
        x+=width

def block(x,y,width,height,c):
    p=[(x+7,y+1),(x+width-7,y-1),(x+width,y+7),
       (x+width-4,y+height-5),(x+width-13,y+height),(x+7,y+height-2),(x,y+height-10),(x-1,y+8)]
    d=r(-14,13)
    poly(p,c,d)
    poly([p[0],p[1],p[2],(x+width*.38,y+6),p[-1]],'b6a07b',d)
    poly([p[2],p[3],p[4],(x+width-11,y+10)],'423b36',d)
    line(p[3:7],'2e2a2a',3)
    for _ in range(9):
        u=x+r(8,width-14);v=y+r(7,height-6)
        line([(u,v),(u+r(2,8),v-2)],pick(['554f47','92856b']),2,d)

# Retaining courses settle into a continuous dark foundation.
cx=1360
cy=foot(cx)+184
for j in range(-6,11):
    y=cy+j*43
    x=934+r(-46,46)-max(0,j)*9
    while x<1740+max(0,j)*11:
        width=r(61,112)
        if y>foot(x+width*.4)+16:block(x,y,width,44,pick(['6d6558','625d53','706352','575553']))
        x+=width
spot(cx,cy,82,78,'1b2025')
poly([(cx-82,cy),(cx+82,cy),(cx+82,cy+140),(cx-82,cy+140)],'191f25')
for side in [-1,1]:
    for i in range(4):block(cx+(81 if side>0 else -121),cy+41*i,41,41,'777061')
for i in range(13):
    a=i*pi/13+.006;b=(i+1)*pi/13-.006
    def arc(t,rad):return cx+cos(t)*rad,cy-sin(t)*rad
    rad=135 if i==6 else r(118,124)
    p=[arc(a,80),arc(a,rad),arc(b,rad),arc(b,80)]
    d=r(-11,9)
    poly(p,'90816b' if i!=6 else 'b3a183',d)
    line(p[1:3],'cab28a',3,d)
    line([p[0],p[3]],'4c4239',5)
    line(p[:2],'433833',2)
# A rusted grille catches leaves and gravel below the spring line.
for dx in range(-70,71,23):
    x=cx+dx
    y=cy-(80**2-dx**2)**.5
    line([(x,y),(x,cy+95)],'4f4840',7)
    line([(x+2,y+3),(x+2,cy+93)],'8c7355',2)
for dy in [-24,15,55]:
    line([(cx-78,cy+dy),(cx+78,cy+dy)],'675543',7)
    line([(cx-78,cy+dy-3),(cx+78,cy+dy-3)],'998567',2)
for i in range(74):
    x=cx+r(-154,154);y=cy+r(74,182)-abs(x-cx)*.23
    rad=r(10,36)
    poly([(x-rad,y),(x-rad*.45,y-rad*.7),(x+rad*.65,y-rad*.6),
          (x+rad,y),(x+rad*.4,y+rad*.6),(x-rad*.8,y+rad*.5)],'464945',r(-18,12))
    line([(x-rad*.45,y-rad*.7),(x+rad*.65,y-rad*.6)],'77785a',3)

# Sun catches worn paving at the bend. Long gaps expose packed ochre soil.
for i in range(w):
    y=foot(i)
    back=y-54+6*sin(i*.019)+5*cos(i*.067)
    front=y+27+6*sin(i*.034)
    for a,b,c in [(back,y-21,'787d40'),(y-21,y-10,'a49459'),(y-10,front,'b19768'),
                  (front,front+10,'846643'),(front+10,front+20,'534a35')]:
        line([(i,a),(i,b)],c,d=7*sin(i*.025))
for _ in range(2200):
    x=r(1,w); y=foot(x)+r(-17,30)
    line([(x,y),(x+r(1,9),y+r(-1,3))],pick(['917348','d2b57d','c4a76f']),pick([1,2]))
for start,end in [(100,358),(443,703),(893,1050),(1090,1520),(1650,1810),(1960,2044)]:
    x=start
    while x<end:
        size=r(41,76)
        a=foot(x);b=foot(x+size)
        center=(a+b)/2
        tilt=(b-a)*.32
        q=[(x-3,center-tilt-9),(x+8,a-19),(x+size-3,b-20),
           (x+size+3,center+tilt+9),(x+size-7,center+tilt+15),(x+2,center-tilt+12)]
        d=r(-12,13)
        poly(q+[(x,center+19)],'655442',d)
        poly(q,pick(['b6a17b','ac9574','bcaa86','a69978']),d)
        line(q[3:6],'ddc797',3,d)
        line([q[0],q[5]],'685c4b',2)
        for _ in range(14):
            u=r(6,size-9); v=center+tilt*(2*u/size-1)+r(-9,9)
            line([(x+u,v),(x+u+r(1,7),v)],pick(['92826a','cfbc8e']),1,d)
        x+=size+1

# Wood posts with sagging rope, broken in two sections by the birches.
for run in [[528,724],[1092,1275,1456],[1736,1912]]:
    prev=None
    for x in run:
        y=foot(x)-30
        a=x+r(-12,12);b=y-r(78,102)
        poly([(x-12,y),(a-10,b),(a+10,b+1),(x+12,y+2)],'503927')
        poly([(x-6,y),(a-6,b),(a+6,b+1),(x+5,y-3)],'845835')
        line([(a+9,b),(x+10,y)],'ad8251',3)
        line([(a-10,b),(a+10,b+1)],'c99d63',4)
        if prev:
            pts=[]
            for t in np.linspace(0,1,48):
                pts.append((prev[0]*(1-t)+a*t,prev[1]*(1-t)+b*t+18+sin(pi*t)*24))
            line(pts,'563c2b',7);line([(u,v-2) for u,v in pts],'c6a16a',3)
        for j in range(4):
            line([(a-11,b+11+j*4),(a+11,b+10+j*4)],'be9960',3,r(-24,13))
        prev=a,b

# Moss follows the lip; irregular lengths of ivy reveal the arch beneath.
for _ in range(2400):
    x=r(0,w);y=foot(x)+pick([-39,39])+r(-11,10)
    spot(x,y,r(3,12),r(2,7),pick(['60612e','52592f','858337','767535']),r(-12,14))
for cx in [174,320,570,758,904,1090,1195,1511,1584,1690,1870,2055,2150]:
    for _ in range(random.randint(3,7)):
        x=cx+r(-43,43);y=foot(x)+39
        lean=r(-2.8,2.8)
        for j in range(random.randint(4,26)):
            u=x+5*sin(j*.64+x)+lean*j;v=y+j*9
            line([(x,v-10),(u,v+6)],'464a26',2)
            k=(-1)**j
            d=r(-12,12)-j*.8
            size=r(.63,1.25)*(1-j*.016)
            p=[(u,v),(u+k*11*size,v-4),(u+k*16*size,v+14*size),(u+k*4,v+9*size)]
            poly(p,'647339',d);poly(p[:3],'919044',d)

yy,xx=np.ogrid[:h,:w]
rng=np.random.default_rng(53)
def noise(s):
    return np.array(Image.fromarray(rng.standard_normal((h//s,w//s),dtype='f')).resize((w,h),Image.Resampling.BICUBIC))
def warp(v,n):return np.clip(np.rint(v+.67*noise(5)+.37*noise(2)).astype(int),0,n-1)
rgba=np.array(im)[warp(yy,h),warp(xx,w)].astype('f')
depth=yy-floor
shade=1-.64*smooth(48,353,depth)-.12*smooth(370,620,depth)
sun=1+.06*noise(64)+.025*noise(15)+.055*np.sin((xx+yy*.39)*.021)
grain=3*noise(1)+2*noise(4)
for i,k in enumerate([.88,.92,1.03]):
    rgba[:,:,i]=rgba[:,:,i]*sun*shade*(1+(k-1)*smooth(50,180,depth))+grain
rgba[:,:,3]*=smooth(4,128,xx)*(1-smooth(2050,2240,xx))
Image.fromarray(rgba.clip(0,255).astype('uint8')).save(root/'art/spur_postroad.png')
