"""Build the three gouache forest planes for the road in act I. py tools/dawn_grove.py"""
from pathlib import Path
from math import sin,cos,pi,sqrt,exp
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
dst=Path(__file__).resolve().parents[1]/'godot_project/opening/art'
rng=np.random.default_rng(77241)
r=random.uniform
choose=random.choice
def rgb(c):
    return tuple(bytes.fromhex(c)) if isinstance(c,str) else c
def col(c,k=0):
    return tuple(max(0,min(int(v+k),255)) for v in rgb(c))
def mix(a,b,t):
    t=max(0,min(t,1))
    return tuple(int(x*(1-t)+y*t) for x,y in zip(rgb(a),rgb(b)))
def begin(layer):
    global im,d,w,h,K
    random.seed(853+layer)
    K=layer
    w,h=[2830,3290,3600][K],1130
    im=Image.new('RGBA',(w,h))
    d=ImageDraw.Draw(im)
def shape(p,c):d.polygon(p,rgb(c))
def line(p,c,t=1):d.line(p,rgb(c),width=max(1,int(t)))
def oval(x,y,a,b,c):d.ellipse((x-a,y-b,x+a,y+b),rgb(c))
def mass(fn,c):
    shape([(x,fn(x)) for x in range(0,w+5,4)]+[(w,h),(0,h)],c)
def noise(scale):
    a=rng.standard_normal((h//scale+1,w//scale+1),dtype=np.float32)
    return np.array(Image.fromarray(a).resize((w,h),Image.Resampling.BICUBIC))
def finish():
    # Disturb both the silhouettes and inner edges. Pigment grain stays in world space.
    yy,xx=np.ogrid[:h,:w]
    ix=(xx+noise(9)*1.17+noise(3)*.75).round().astype(np.int32).clip(0,w-1)
    iy=(yy+noise(6)*1.25+noise(2)*.64).round().astype(np.int32).clip(0,h-1)
    p=np.asarray(im)[iy,ix].astype(np.float32)
    del ix,iy
    glow=np.zeros((h,w),np.float32)
    # Shafts from overhead gaps, diffusing as they reach the valley floor.
    for origin,width, power in [(645,37,.14),(1115,90,.35),(1218,13,.14),(1510,26,.1),(1925,53,.20),(2070,31,.17),(2340,91,.3),(2950,80,.19)]:
        drift=(yy-425)*.48
        gl=np.exp(-((xx+drift-origin)/(width+.05*yy))**2-((yy-430)/265)**2)
        glow+=gl*power
    glow+=.065*np.exp(-((yy-492)/134)**2)
    glow*=1.-.18*K
    paper=3.1*noise(46)+2.1*noise(15)+noise(7)*2+noise(2)*1.9+noise(1)*2.3
    for chan,v in enumerate((255,237,174)):
        p[:,:,chan]+=glow*(v-p[:,:,chan])+paper
    if K==0:
        # A soft, irregular tree line fades into the parent meadow.
        t=np.clip((xx+24*np.sin(yy*.026)+9*noise(32)-366)/398.,0,1)
        p[:,:,3]=255*t*t*(3-2*t)
    else:
        t=np.clip((xx+32*np.sin(yy*.031)+12*np.cos(yy*.067)-586)/138.,0,1)
        p[:,:,3]*=t*t*(3-2*t)
    pic=Image.fromarray(p.clip(0,255).astype('uint8'))
    pic=pic.convert('RGBa').filter(ImageFilter.GaussianBlur([.92,.57,.39][K])).convert('RGBA')
    pic.save(dst/('grove%d.png'%K),compress_level=2)
    print(K,flush=True)

def tuft(x,y,s,pal):
    # Irregular flattened leaf masses with pools of spotted light.
    dark,body,lit=pal
    oval(x,y,s*.8,s*.39,dark)
    for k in range(14):
        a=r(0,2*pi)
        u,v=cos(a)*s*.79,sin(a)*s*.38
        m=s*r(.16,.37)
        oval(x+u,y+v,m,m*r(.5,.83),col(dark if v>0 else body,r(-4,5)))
    for k in range(36):
        u,v=r(-.9,.9),r(-.5,.24)
        u*=sqrt(1-3*v*v)
        a=s*r(.03,.21)
        oval(x+u*s,y+v*s,a,.59*a,col(lit if v+.16*u<-.32 else body,r(-6,8)))
    if K and s>38:
        for k in range(int(s*.8)):
            u,v=r(-1,1),r(-.57,.64)
            a=x+u*s*(1-v*v)**.5;b=y+v*s
            q=r(2,7);j=r(-.65,.65)
            shape([(a,b),(a+q,b+q*j),(a+2*q,b+q*(1.25+j)),(a+.4*q,b+q)],col(choose([body,lit,dark]),r(-4,4)))
def limb(points,widths,base,lit):
    for u,v,c in [(-1,1,base),(-.07,.86,mix(base,lit,.24)),(-1,-.53,mix(base,lit,.57)),(-1,-.86,lit)]:
        left=[];right=[]
        for i,(x,y) in enumerate(points):
            a,b=points[max(i-1,0)]
            c1,d1=points[min(i+1,len(points)-1)]
            dx,dy=c1-a,d1-b
            q=widths[i]/max(.001,sqrt(dx*dx+dy*dy))
            left.append((x-dy*q*u,y+dx*q*u))
            right.append((x-dy*q*v,y+dx*q*v))
        shape(left+right[::-1],c)
def tree(x,y,s,base,lit,pal=None):
    lean=r(-1.7,1.7)*s
    pts=[(x+s*(r(-.43,.43)+.55*sin(i*1.2))+lean*i/9,y-i*77) for i in range(11)]
    limb(pts,[s*a for a in [1.8,1,.92,.91,.85,.65,.56,.43,.38,.32,.13]],base,lit)
    for k in range(2,8):
        X,Y=pts[k]
        direction=(-1)**k
        a=direction*r(50,150)*max(.4,s/19)**.5
        b=r(48,171)
        elbow=(X+a*.47,Y-b*.28)
        tip=(X+a,Y-b)
        limb([(X,Y),elbow,(X+.66*a,Y-b*.58),tip],[s*.61,s*.4,s*.23,.1],base,lit)
        limb([elbow,(X+.96*a,Y-b*.47),(X+a*1.46,Y-b*.64)],[s*.22,s*.13,.3],base,lit)
        if pal and Y-b<412:
            tuft(*tip,r(65,128),pal)
        if K==2 and Y<420 and random.random()<.54:
            for i in range(3):
                a1=elbow[0]+r(-16,16)
                y1=elbow[1]-r(0,44)
                q=r(30,100)
                line([(a1,y1),(a1+3,y1+q)],base,1)
                for j in range(int(q//5)):
                    X1=a1+3*j*5/q
                    Y1=y1+j*5
                    shape([(X1,Y1),(X1+(-1)**j*r(5,10),Y1+4),(X1+(-1)**j*5,Y1+11)],choose(pal))

def far():
    begin(0)
    for y in range(h):
        line([(0,y),(w,y)],mix('91bbba','ffeabb',y/410))
    for i,c in enumerate(['d2d2ad','a5bd9f','93ad94']):
        f=lambda x:351+55*i+27*sin(x*.011+i)+11*sin(x*.038)+27*cos(x*.005)
        mass(f,c)
        for x in range(0,w,8):
            oval(x,f(x),r(3,14),r(5,24),c)
    for i in range(3):
        ink=['afc5a3','94b298','789990'][i]
        top=['bdd0a6','aabc90','8fa582'][i]
        for x in range(300,w+40,13+i*12):
            clear=exp(-((x-1750)/164)**2)
            if random.random()<clear:continue
            u=x+r(-12,12)
            c=col(ink,r(-6,6))
            tree(u,545+26*i+r(-26,26),r(2,6)+3*i,c,top)
            tuft(u,r(181,394)-25*i,r(57,125),(ink,top,mix(top,'ecdf9a',.22)))
    for i in range(4):
        c=['b2bf93','a6b17e','849d76','698572'][i]
        fn=lambda x:496+i*46+49*sin(.005*x-i)+21*sin(.012*x+i)
        mass(fn,c)
        for x in range(0,w,27):
            tuft(x,fn(x),r(16,34),(c,c,mix(c,'fbdf98',.32)))
    finish()

def middle():
    begin(1)
    pal=('567871','788f69','a7ae6c')
    fn=lambda x:559+35*sin(.007*x)+16*sin(.009*x)
    for x in [640,743,834,944,1010,1275,1367,1464,1510,1689,1760,1880,2090,2320,2560,2720,2970,3080,3162]:
        tree(x,fn(x)+r(32,57),r(10,26),'5b7470','a2a47f',pal)
    shape([(x,fn(x)) for x in range(570,w+6,4)]+[(w,h),(570,h)],'798f63')
    for x in range(600,w+41,45):
        if sin(.008*x)<.6:tuft(x,fn(x),r(35,85),pal)
    for j in range(1150):
        x=r(605,w);y=fn(x)+r(2,123)
        oval(x,y,r(7,80),r(1,6),col(choose(['768c64','8c995e','969f62']),r(-5,5)))
    for x in range(640,w+51,59):
        tuft(x,r(112,227),r(90,186),pal)
    finish()
def near():
    begin(2)
    pal=('344f50','496a53','85904a')
    for x in [742,1010,1380,1496,1960,2280,2346,2840,3114,3260,3480]:
        tree(x,r(673,695),r(22,41),'46585a','818165',pal)
    for x in range(685,w+71,77):
        tuft(x,155+56*sin(.009*x)+r(-20,35),r(124,190),pal)
    for x in range(535,w+44,42):
        y=638+22*cos(x*.007)
        tuft(x,y,r(37,100),pal)
        if sin(x*.013)<-.32:
            tuft(x,y-22,r(29,66),('50734f','637e4e','b3ac59'))
    for i in range(550):
        x=r(720,w);y=r(575,640)
        oval(x,y,r(1,3),r(1,3),choose(['cbbc73','afac62','7d9050']))
    finish()
if __name__ == "__main__":
    far()
    middle()
    near()

