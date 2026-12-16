"""Bake the Room 0 west briar. 2-D pigment, shaped from hand-placed canes.

Usage: py tools/dawn_bramble.py --output godot_project/valley
Axes in the art match Room 0 units: x=0 is the original wall at world 1560,
y=0 is the path floor. The rising roots stay when the crossing is cut.
"""
from argparse import ArgumentParser
from math import atan2, ceil, cos, hypot, pi, sin, sqrt
from pathlib import Path
import random

import numpy as np
from PIL import Image, ImageDraw

S=2
SIZE=(600,900)
ORIGIN=(300,898)
# The sparse upper skeins frame the old oak. The low crossing is interlocked.
# Tuple notation is x/y/half width in Room 0 units.
BACK=[
    [(-111,-10,12),(-109,-80,10),(-81,-146,10),(4,-206,8),(109,-259,6),(153,-317,3),(159,-364,.3)],
    [(186,-8,15),(149,-60,13),(105,-104,10),(49,-146,9),(-19,-185,7),(-93,-242,5),(-119,-297,.2)],
    [(111,-13,10),(94,-63,9),(100,-122,8),(164,-184,5),(198,-230,3),(202,-271,.2)],
    [(-105,-8,9),(-81,-38,8),(-4,-69,7),(87,-79,6),(146,-107,5),(197,-157,3),(229,-227,.2)],
    [(143,-2,12),(108,-74,11),(74,-160,9),(83,-249,7),(124,-326,5),(126,-400,3),(96,-462,.2)],
    [(-88,-13,10),(-64,-111,9),(-44,-214,7),(-70,-290,5),(-101,-354,4),(-92,-438,.2)],
    [(-113,-15,11),(-64,-58,9),(-19,-120,8),(-34,-175,7),(-85,-206,5),(-115,-260,.2)],
    [(165,-3,12),(129,-59,10),(65,-106,8),(-28,-118,7),(-96,-158,4),(-100,-218,.2)],
]
CORE=[
    [(-113,-6,15),(-89,-56,14),(-42,-134,12),(40,-208,10),(101,-286,8),(108,-361,6),(73,-419,4),(45,-494,2),(64,-530,.2)],
    [(176,-5,20),(152,-61,17),(96,-118,14),(34,-155,11),(-21,-228,9),(-29,-309,6),(-3,-399,4),(53,-454,2),(82,-486,.2)],
    [(-106,-22,12),(-114,-110,12),(-99,-173,9),(-54,-217,8),(-2,-256,7),(15,-308,5),(-24,-363,.2)],
    [(142,-1,15),(76,-32,13),(30,-59,10),(-13,-114,9),(-17,-174,7),(-50,-234,5),(-101,-274,.2)],
    [(182,-5,13),(184,-63,12),(155,-139,10),(103,-192,7),(55,-260,5),(47,-343,3),(78,-400,.2)],
    [(-102,-4,14),(-49,-32,12),(46,-48,10),(107,-77,8),(129,-131,6),(119,-197,4),(133,-257,.3)],
    [(-95,-4,13),(-75,-81,11),(-39,-129,9),(34,-147,8),(99,-167,6),(142,-212,5),(151,-276,2),(171,-303,.2)],
    [(139,-4,12),(115,-54,11),(63,-100,8),(2,-141,8),(-45,-194,6),(-58,-262,4),(-44,-317,2),(-21,-343,.2)],
    [(81,-10,12),(57,-50,11),(64,-101,8),(105,-143,6),(149,-162,5),(202,-160,3),(244,-195,.2)],
    [(-56,-24,9),(-74,-64,7),(-92,-105,6),(-105,-141,4),(-111,-185,.2)],
]
ROOTS=[
    [(-226,5,.3),(-192,6,3),(-163,3,8),(-139,-3,13),(-113,-8,18),(-104,-26,12),(-99,-38,6)],
    [(-205,11,.3),(-178,10,3),(-146,12,7),(-121,5,12),(-104,-9,15),(-85,-29,8)],
    [(275,13,.3),(250,6,7),(220,5,12),(191,3,16),(168,-9,20),(149,-27,11),(143,-48,7)],
    [(272,-5,.2),(249,-6,4),(220,-1,8),(188,-1,11),(166,-22,11),(176,-40,5)],
    [(258,17,.2),(223,15,3),(194,12,7),(164,9,14),(151,-3,16),(162,-29,8)],
    [(204,4,10),(207,-25,11),(222,-52,8),(245,-65,6),(268,-87,.3)],
    [(-127,5,9),(-163,-9,8),(-184,-21,5),(-206,-19,.2)],
]
FORKS=[
    ([-82,-155],[-121,-182],[-153,-214],[-163,-249]),
    ([111,-229],[159,-253],[208,-250],[240,-283]),
    ([48,-328],[12,-365],[1,-426],[20,-461]),
    ([94,-391],[133,-426],[158,-464],[154,-503]),
    ([49,-475],[30,-515],[32,-549],[12,-582]),
    ([106,-107],[174,-121],[201,-103],[233,-111]),
    ([-16,-221],[-51,-248],[-76,-304],[-65,-325]),
    ([-82,-78],[-116,-88],[-139,-109],[-153,-139]),
    ([130,-73],[171,-69],[209,-72],[227,-93]),
    ([-101,-132],[-116,-173],[-146,-168],[-164,-180]),
]

def smooth(path, ds=4):
    out=[]
    for j in range(len(path)-1):
        a=path[max(0,j-1)]; b=path[j]; c=path[j+1]; d=path[min(len(path)-1,j+2)]
        n=max(2,ceil(hypot(c[0]-b[0],c[1]-b[1])/ds))
        for i in range(n):
            t=i/n
            x,y=[.5*((2*q)+(-p+r)*t+(2*p-5*q+4*r-v)*t*t+(-p+3*q-3*r+v)*t*t*t)
                 for p,q,r,v in zip(a[:2],b[:2],c[:2],d[:2])]
            out.append((x,y,b[2]*(1-t)+c[2]*t))
    return out+[path[-1]]

def ink(color,light=0):
    return tuple(int(max(0,min(255,a+light))) for a in color)

class Plate:
    def __init__(self, size, origin, seed):
        self.img=Image.new("RGBA",(size[0]*S,size[1]*S))
        self.d=ImageDraw.Draw(self.img)
        self.origin=origin
        self.r=random.Random(seed)

    def at(self,p):
        return ((p[0]+self.origin[0])*S,(p[1]+self.origin[1])*S)

    def poly(self,points,fill):
        self.d.polygon([self.at(p) for p in points],fill=fill)

    def stroke(self,points,fill,width=1):
        self.d.line([self.at(p) for p in points],fill=fill,width=max(1,round(width*S)),joint="curve")

    def oval(self,p,rx,ry,color):
        self.d.ellipse([self.at((p[0]-rx,p[1]-ry)),self.at((p[0]+rx,p[1]+ry))],fill=color)

    def tube(self,path,variant, grain=True):
        arc=smooth(path)
        if len(arc)<2:return arc
        normals=[]
        for j,(x,y,w) in enumerate(arc):
            a=arc[max(0,j-1)];b=arc[min(len(arc)-1,j+1)]
            dx,dy=b[0]-a[0],b[1]-a[1]
            n=max(.001,hypot(dx,dy))
            normals.append((dy/n,-dx/n))
        def edge(k):
            return [(x+nx*w*k,y+ny*w*k) for (x,y,w),(nx,ny) in zip(arc,normals)]
        shade=[(34,43,32),(48,49,32),(59,47,34),(67,53,35),(85,66,40)][variant]
        def layer(l,h,lo):
            self.poly(edge(l)+edge(h)[::-1],ink(shade,lo))
        layer(-1.,1.,-11)
        layer(-.68,.92,3)
        # Bands sit on a cylindrical core; the edge facing the sky catches the paper light.
        lit=[]
        for j,((x,y,w),(nx,ny)) in enumerate(zip(arc,normals)):
            k=.49 if (-nx*.40-ny*.75)>0 else -.47
            lit.append((x+nx*w*k,y+ny*w*k))
        if variant!=0:
            for a in range(0,len(lit)-1,5):
                n=min(a+6,len(lit))
                u=1+7*sin(a*.12)+self.r.uniform(-2,4)
                self.stroke(lit[a:n],ink(shade,23+u),max(.63,min(2.3,arc[a][2]*.16)))
        if grain and max(p[2] for p in arc)>6:
            for j in range(0,len(arc)-7,self.r.randint(3,6)):
                v=self.r.uniform(-.74,.66)
                n=min(j+self.r.randint(3,10),len(arc))
                grainpath=[]
                for x,p in enumerate(arc[j:n],j):
                    a,b=normals[x];w=p[2]*v
                    grainpath.append((p[0]+a*w,p[1]+b*w))
                self.stroke(grainpath,ink(shade,self.r.choice([-9,-5,13,20])),self.r.uniform(.50,1.10))
        return arc

    def spikes(self,arc,variant,dense=1.):
        j=self.r.randint(3,8)
        while j<len(arc)-5:
            a,b=arc[j-1],arc[j+1]
            x,y,w=arc[j]
            along=atan2(b[1]-a[1],b[0]-a[0])
            side=self.r.choice([-1,1])
            a=along+side*self.r.uniform(1.05,1.7)
            l=self.r.uniform(9.,23.)+w*.50
            mid=(x+cos(a)*l*.55,y+sin(a)*l*.55)
            tip=(mid[0]+cos(a+side*.53)*l*.56,mid[1]+sin(a+side*.53)*l*.56)
            if w>.7:
                self.tube([(x,y,max(1.25,w*.56)),(*mid,max(.8,w*.20)),(*tip,.12)],min(4,variant+1),False)
            j+=max(3,round(self.r.uniform(5.7,10.6)/dense))

    def blade(self,p,angle,length,width,color):
        u=cos(angle);v=sin(angle)
        def y(a,b):
            return (p[0]+u*length*a-v*width*b,p[1]+v*length*a+u*width*b)
        upper=[(0,0),(.19,.23),(.27,.59),(.36,.54),(.44,.84),(.54,.69),(.62,.88),(.71,.59),(.82,.61),(1,0)]
        lower=[(1,0),(.80,-.49),(.70,-.43),(.60,-.76),(.52,-.61),(.41,-.72),(.31,-.45),(.20,-.45),(0,0)]
        self.poly([y(*k) for k in upper+lower],ink(color,-10))
        self.poly([y(*k) for k in [(0,0),(.21,-.10),(.54,-.18),(.83,-.10),(1,0)]+lower],ink(color,11))
        self.stroke([y(.06,0),y(.43,-.13),y(.80,-.09)],ink(color,28),.66)

    def compound(self,p,a,length,pal):
        x,y=p
        u,v=cos(a),sin(a)
        self.stroke([p,(x+u*length*.63,y+v*length*.63),(x+u*length,y+v*length)],(77,91,49),1.5)
        for t,k in [(0.24,-1),(.39,1),(.53,-1),(.68,1),(.85,-1),(1.,0)]:
            q=(x+u*length*t,y+v*length*t)
            L=self.r.uniform(.34,.58)*length*(1-.42*t)
            self.blade(q,a+k*self.r.uniform(.62,1.24),L,L*self.r.uniform(.24,.38),self.r.choice(pal))

    def finished(self, path):
        im=self.img.resize((self.img.width//S,self.img.height//S),Image.Resampling.LANCZOS)
        data=np.array(im, dtype=np.int16)
        grain=np.random.default_rng(798).normal(0,1.55,data.shape[:2])
        for k in range(3):data[...,k]=np.clip(data[...,k]+grain,0,255)
        Image.fromarray(data.astype(np.uint8)).save(path,optimize=True)

def wall(dst):
    p=Plate(SIZE,ORIGIN,240413)
    for path in BACK:
        arc=p.tube(path,1)
        p.spikes(arc,1,.84)
    for i,path in enumerate(CORE[:4]):
        arc=p.tube(path,2+(i%2))
        p.spikes(arc,2,1.)
    for i,path in enumerate(FORKS):
        path=[(x,y,w) for (x,y),w in zip(path,[5.8,4.4,2.38,.13])]
        arc=p.tube(path,2+(i%2))
        p.spikes(arc,2,.87)
    for i,path in enumerate(CORE[4:]):
        arc=p.tube(path,2+(i%2))
        p.spikes(arc,2,1.05)
    pal=[(72,92,55),(91,107,63),(105,116,65),(121,128,69),(53,78,54)]
    # Deliberate pockets instead of little leaf fans at every tip.
    for x,y,a,l,n in [(-108,-111,-2.4,48,4),(-46,-137,-2.75,44,3),(109,-182,-.32,44,4),
                      (70,-286,.14,42,3),(132,-345,-.65,42,2),(-105,-231,-1.65,45,2),
                      (24,-430,-1.81,43,2),(71,-497,-.76,36,2),(-16,-304,-1.76,35,2),
                      (132,-120,-.76,44,3),(182,-68,-.79,44,3),(-92,-54,-2.21,46,3),
                      (24,-108,-.61,35,3),(87,-67,-.83,42,3),(-23,-201,-.63,34,2)]:
        for i in range(n):
            q=(x+p.r.uniform(-10,10),y+p.r.uniform(-13,13))
            p.compound(q,a+p.r.uniform(-.66,.56),p.r.uniform(.63,1.18)*l,pal)
    for x,y in [(94,-211),(148,-135),(-81,-154),(111,-296)]:
        p.stroke([(x,y-10),(x+4,y-2),(x+8,y+4)],(101,101,54),1.55)
        for u,v in [(4,4),(10,7)]:
            p.oval((x+u,y+v),3.65,4.15,(139,70,45))
            p.oval((x+u-1,y+v-1.7),1.29,1.,(173,105,62))
    p.finished(dst/"briar.png")

def roots(dst):
    p=Plate((600,155),(300,125),35023)
    for x,w in [(-154,88),(169,108)]:
        for j in range(16):
            q=(x+p.r.uniform(-w*.65,w*.65),p.r.uniform(-5,15))
            p.oval(q,p.r.uniform(4,27),p.r.uniform(1.7,5.6),p.r.choice([(60,64,43,125),(71,73,43,95),(78,81,47,99),(38,49,36,85)]))
    for i,path in enumerate(ROOTS):
        arc=p.tube(path,2+i%2)
        p.spikes(arc,2,.70)
    for x,y,tilt in [(-98,-37,-.5),(-86,-28,-.27),(144,-47,.41),(176,-39,.47)]:
        p.oval((x,y),4.6,2.1,(153,119,72))
        p.stroke([(x-2,y),(x+2,y+tilt)],(111,86,53),.55)
    pal=[(82,96,57),(111,115,62),(132,131,69),(69,84,51)]
    for x,y,a,n in [(-167,-10,-2.34,3),(-129,0,-2.31,2),(-197,-16,-1.61,2),
                    (199,-30,-.98,3),(232,-55,-.60,3),(156,-3,-.43,2),(215,-4,-.65,3)]:
        for i in range(n):
            p.compound((x+p.r.uniform(-7,12),y+p.r.uniform(-10,8)),a+p.r.uniform(-.70,.62),
                       p.r.uniform(17,37),pal)
    p.finished(dst/"briar_roots.png")

if __name__=="__main__":
    arg=ArgumentParser()
    arg.add_argument("--output",type=Path,required=True)
    dest=arg.parse_args().output
    dest.mkdir(parents=True,exist_ok=True)
    roots(dest)
    wall(dest)

