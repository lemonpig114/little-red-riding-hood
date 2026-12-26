"""Paint the downstream continuation of the same ford survey.
This is a single variable-parallax land layer. It never fades another river in.
"""
from math import sin, cos, pi, exp
from pathlib import Path
import random
import argparse
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from dawn_fluvial import MEAN, limits, survey, bed, landscape, raw, step
from dawn_patinas import ART, ROOT, field
out=ROOT/'exports/dawn/ford_rework'
rng=random.Random(70112)
r=rng.uniform
pick=rng.choice
HEIGHT=589
ORIGIN=(0,179)
PALETTE=('c7a080','ba9680','a78774','c59f7a','a18778','a59180')

def project(x,y,z=MEAN):
    a,b,_=landscape(x,y,z)
    return a-ORIGIN[0],b-ORIGIN[1]
def tint(c,d,t):
    c=bytes.fromhex(c) if isinstance(c,str) else c
    d=bytes.fromhex(d) if isinstance(d,str) else d
    return tuple(int(min(255,max(0,v+(w-v)*t))) for v,w in zip(c,d))
def poly(d,pts,c):
    d.polygon(pts,fill="#"+c if isinstance(c,str) and not c.startswith("#") else c)
def ellipse(d,x,y,w,h,c):
    d.ellipse((x-w,y-h,x+w,y+h),fill="#"+c if isinstance(c,str) and not c.startswith("#") else c)
def chips(d,x,y,w,h,p,c):
    poly(d,[(x-w,y),(x-.14*w,y-h-.17*p),(x+w,y+p*.42),(x+.27*w,y+h+.48*p)],c)
def rgba():
    q=Image.new('RGBA',(3200,HEIGHT))
    d=ImageDraw.Draw(q)
    N=900
    yy=np.linspace(111.,-1.36,N)
    # Extend hidden behind the deck into the ray casting region, so the two
    # placements overlap at the same shore coordinates even without the deck.
    # Boundaries of this terrace roll around the river, falling short of
    # the house and its fence. Near edge overlaps physical stones in the arch.
    def apron(y,sign):
        l,r=limits(y)
        shore=l if sign<0 else r
        crown=(1.31+.27*sin(y*.83+sign)+.34*cos(y*.38)+.16*sin(y*2.17))*(1.+.027*y)
        return shore+sign*crown
    def strata(y,side,i):
        l,r=limits(y)
        a=l if side<0 else r
        b=apron(y,side)
        w=i/5
        xx=a+(b-a)*w
        z=MEAN+.08+.205*w+.057*sin(y*.72+i*.5)+.17*w*w
        return project(xx,y,z)
    for side in [-1,1]:
        for j,(a,b) in enumerate(zip(yy,yy[1:])):
            for i in range(5):
                k=sin(b*.144+i*.7)+.32*cos(.92*b+side*i)
                ink=tint([('a78061','a98a69','b59165','b18d58','b38650'),
                          ('ae8866','b3926b','b18b54','bb8f56','b68853')][side>0][i], 'dbaf66',.042*k)
                poly(d,[strata(a,side,i),strata(a,side,i+1),strata(b,side,i+1),strata(b,side,i)],ink)
    # Water is connected across both projection concessions. No broad flat
    # golden roads through the middle: cool slate, brown bank reflection,
    # floating apricot leaves. Portray the same cut of the surveyed channel.
    for i,(a,b) in enumerate(zip(yy,yy[1:])):
        ax,al,ar=survey(a)
        bx,bl,br=survey(b)
        val=.15+step(9.,57.,a)*.24
        for j in range(14):
            u0=j/7.-1
            u1=(j+1)/7.-1
            def x(m,l,r,u):return m+u*(l if u<0 else r)
            k=(sin(b*.481+u0*2.3)+.54*sin(b*1.37+u0*.71))*abs(u0)*.09
            const=.16*cos(b*.317+u0*1.89)*(1.-abs(u0))+.055*sin(u0*9.7)+.044*sin(b*1.27+u0*3.1)
            c=tint('546e7c','cf9b7b',val+abs(u0)*.23+k+const)
            poly(d,[project(x(ax,al,ar,u0),a),project(x(ax,al,ar,u1),a),
                    project(x(bx,bl,br,u1),b),project(x(bx,bl,br,u0),b)],c)
    for i in range(6670):
        y=r(-.85,102.)
        m,l,k=survey(y)
        a=r(-1.,1.)
        x=m+a*(l if a<0 else k)
        u,v=project(x,y)
        if not (1<u<3198 and 0<v<HEIGHT):continue
        c=q.getpixel((int(u),int(v)))
        if c[3]!=255:continue
        w=r(2.,29.)*(1-.28*step(27,83,y))
        h=r(.4,1.6)
        lights=r(0,1)<.146 and -.59<a<.27
        k=r(.14,.46) if lights else r(.08,.37)
        ink=tint(c[:3],pick(PALETTE if lights else ('50616b','a0917b','7c8183','928b84','5f6878','937c72')),k)
        chips(d,u,v,w,h,r(-1.4,1.2),ink)
    for i in range(3264):
        y=r(-.93,110.)
        shore=pick([-1,1])
        t=r(.03,.90)
        k=strata(y,shore,int(t*5))
        u,v=k
        if not (0<u<3199 and 0<v<HEIGHT):continue
        c=q.getpixel((int(u),int(v)))
        if c[3]!=255:continue
        width=r(2,19)*(1-.37*step(18,75,y))
        ink=tint(c[:3],pick(['786950','c7a260','cc9e5e','aa8053','8c7050','98915b']),r(.15,.68))
        chips(d,u,v,width,r(.4,2.6),r(-1.3,1.5),ink)
        if i%13==0:
            # A few thin shingle bars and rooted sedges on the actual outer shelf.
            c1=pick(['b4a47f','755b4c','aa986c','aa8254'])
            ellipse(d,u,v+1.7,width*.61,r(.7,1.8),'8d735a')
            chips(d,u,v,width*.52,r(.8,1.9),r(-.7,.7),c1)
        if i%19==0:
            for k in range(3):
                t=u+r(-4,4)
                d.line([(t,v),(t+r(-2,2),v-r(1,5))],fill=pick(['#697046','#8a844e','#bcb179']),width=1)
    # Narrow white-yellow accents are allowed only in a broken creek
    # reflection below the warm sky. Downstream head tucks behind shrubs.
    for j in range(258):
        y=r(10,98)
        edge=pick([-1,1])
        selection=limits(y)[edge>0]-edge*r(.11,.53)
        x,v=project(selection,y)
        if not (0<x<3199 and 0<v<HEIGHT):continue
        c=q.getpixel((int(x),int(v)))
        if c[3]!=255:continue
        chips(d,x,v,r(2,11),r(.35,1.03),r(-.77,.8),tint(c[:3],'c7b390',r(.19,.46)))
    # A low shelf hides the last bend naturally in the distance. The bank is
    # not a rectangular image cut. Scribe a rough contour across the small inlet.
    for k in range(69):
        tail=110.8-r(1.3,9.1)
        m,a,b=survey(tail)
        x=m+r(-a*1.04,b*1.08)
        u,v=project(x,tail,.19+MEAN)
        col=tint('a27957','c39862',r(.05,.84))
        ellipse(d,u,v+r(1,10),r(4,15),r(1.,3.4),col)
    # Break only the painted polygon edges by a sub-pixel brush.
    a=np.asarray(q).copy()
    gn=np.random.default_rng(83931)
    v,u=np.ogrid[:HEIGHT,:3200]
    px=(u+field(gn,(3200,HEIGHT),12,4)*.47).round().astype('i').clip(0,3199)
    py=(v+field(gn,(3200,HEIGHT),8,4)*.54).round().astype('i').clip(0,HEIGHT-1)
    a=a[py,px].copy()
    paper=field(gn,(3200,HEIGHT),8,5)*2.03+field(gn,(3200,HEIGHT),2,2)*1.25
    a[:,:,:3]=(a[:,:,:3]+paper[:,:,None]).clip(0,255).astype('uint8')
    return Image.fromarray(a).convert('RGBa').filter(ImageFilter.GaussianBlur(.34)).convert('RGBA')

def overview():
    im=Image.new('RGB',(1394,1225),'#292b30')
    d=ImageDraw.Draw(im)
    def transform(x,y):return 1040+11.45*x,97+7.67*(114-y)
    def plan(points):return [transform(x,y) for x,y in points]
    ys=np.linspace(-24.,111.,400)
    L=[(limits(y)[0],y) for y in ys]
    R=[(limits(y)[1],y) for y in ys]
    d.polygon(plan([(x-3,y) for x,y in L]+[(x+3,y) for x,y in reversed(R)]),fill='#656451')
    d.polygon(plan(L+R[::-1]),fill='#697e8b')
    d.line(plan([(survey(y)[0],y) for y in ys]),fill='#a6bfbd',width=2)
    for end in [-1,1]:
        v=[(end*5.27,-2.87),(end*5.27,2.74),(end*12.0,3.61),(end*11.7,-5.22),(end*6.73,-2.87)]
        d.polygon(plan(v),fill='#cda787',outline='#e6c297',width=2)
    d.line(plan([(-15,0),(-5.27,0),(5.27,0),(15,0)]),fill='#e8c49a',width=8)
    d.line(plan([(-5.27,2.8),(5.27,2.8)]),fill='#f5d2a9',width=2)
    d.line(plan([(0.,-15.8),(0.,-5.8),(0.,-1.),(-.08,6.),(-2.21,19.)]),fill='#f9e0a8',width=5)
    d.polygon(plan([(-2.21,19.),(-3.02,17.11),(-1.21,17.66)]),fill='#f9e0a8')
    d.line(plan([(19.,-.6),(13.,0.),(15.,7.),(29.,15.),(31.,21.)]),fill='#b48a5d',width=10)
    for j,txt in enumerate(['Upstream / camera position: near the bottom',
            'Water travels from south-facing GAME camera into the valley (+Y).',
            'The highlighted bridge clear span at the mean water level is about 10.5 m',
            'at the flared faces, narrowing through the throat. Brown = track.']):
        d.text((36,47+j*33),txt,fill='#f4dec1',font_size=20)
    for i,y in enumerate([3.,12.,25.,48.,75.,106.]):
        a,b=limits(y)
        x0,y0=transform(b,y)
        d.line(plan([(a,y),(b,y)]),fill='#add0c3',width=2)
        d.text((x0+13,y0-10),f"{y:.0f} m  /  {b-a:.1f} m wide",fill='#b1ccbd',font_size=18)
    d.text((38,1132),'Survey and texture both use the same two banks, samples and thalweg.',fill='#eac59b',font_size=23)
    im.save(out/'survey.png')

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('--images-only',action='store_true')
    a=p.parse_args()
    out.mkdir(exist_ok=True,parents=True)
    im=rgba()
    im.save(out/'backwater.png',compress_level=4)
    overview()
    if not a.images_only:im.save(ART/'ford2_backwater.png',compress_level=4)

