"""Bake the road and its profile together. Run with py tools/dawn_path.py."""
from pathlib import Path
from PIL import Image,ImageDraw
import numpy as np, random as r, math, wave, sys
porch='--porch' in sys.argv
out=Path(__file__).resolve().parents[1]/'godot_project/opening'
art=out/'art'
art.mkdir(parents=True,exist_ok=True)
r.seed(204)
rng=np.random.default_rng(204)
R=r.uniform
p=[(-1200,0),(175,0),(355,80),(690,80),(1040,110),(1350,110),(1660,42),(1980,12),(2220,12),(2550,100),(2880,100),(3240,-16),(3550,-70),(3950,-70),(4260,24),(4740,87),(4930,87),(5180,190),(5410,190),(5620,90),(5890,43),(6220,-70),(6410,-95),(6570,-88),(6750,-142),(6850,-149),(6980,-115),(7180,-42),(7370,-23),(7520,26),(7620,30),(7810,-29),(8010,-48),(8210,-27),(8440,22),(8620,30),(8900,-23),(9030,-22),(9250,40),(10200,40)]
if not porch:(out/'profile.gd').write_text('extends RefCounted\nconst ROAD = '+str([list(a) for a in p])+'\n')
def y(x):return float(np.interp(x,*zip(*p)))
def c(hex,k=0):return tuple(max(0,min(255,int(v+k))) for v in bytes.fromhex(hex))
def stone(x,t,w,h,base):
    a=R(.06,.2)*w;b=h*.19
    shape=[(x,t+b),(x+a,t),(x+w-a,t+R(-3,3)),(x+w,t+b),(x+w-2,t+h-b),(x+w-a,t+h),(x+a,t+h-2),(x+1,t+h-b)]
    d.polygon(shape,c(base,-33))
    d.polygon([shape[0],shape[1],shape[2],(x+w-6,t+b),(x+w-a,t+h-7),(x+6,t+h-7)],c(base))
    d.line(shape[:3],c(base,42),3)
    for j in range(16):
        m=x+R(.12,.85)*w;n=t+R(.24,.81)*h
        d.line((m,n,m+R(2,9),n-R(0,3)),c(base,R(-24,14)),r.randint(1,3))
def grass(x,t,h,paint=False):
    base=r.choice(['637334','798337','a6a345','47582f','8c903b'])
    for j in range(7):
        u=x+R(-9,9);a=R(-.65,.65)*h
        # Consume the original sequence so stones and shadows stay registered.
        shape=[(u,t),(u+a,t-h*R(.42,1.14)),(u+R(2,8),t+1)]
        ink=c(base,R(-26,30))
        if paint:d.polygon(shape,ink)
def save(name,sigma=5):
    arr=np.array(im)
    h,w=arr.shape[:2]
    for size,scale in [(1,sigma),(7,sigma*.7),(53,0 if name.startswith('bank') else sigma)]:
        if not scale:continue
        grain=Image.fromarray(rng.normal(0,scale,(h//size+1,w//size+1)).astype('f')).resize((w,h),Image.Resampling.BICUBIC)
        arr[:,:,:3]=np.clip(arr[:,:,:3]+np.array(grain)[:,:,None],0,255)
    Image.fromarray(arr).save(art/(name+'.png'))
# Paint overlapping strips in world space, crop the shared continuous bank after shading.
W=11400;H=1000
xs=np.arange(W)-1200
ys=np.interp(xs,*zip(*p))+280
v=(np.arange(H)[:,None]-ys[None,:]).astype('f')
v+=np.interp(xs,np.arange(-1200,10300,20),rng.uniform(-5,5,len(np.arange(-1200,10300,20))))
arr=np.zeros((H,W,4),np.uint8)
for i,palette in enumerate(zip(*[c(k) for k in ['849149','abb455','dfbd7d','c39660','ab984a','52622e','45392d','292428','171820','121520']])):
    arr[:,:,i]=np.interp(v,[-90,-45,-35,12,32,61,79,135,280,510],palette)
arr[:,:,3]=(v>-87)*255
im=Image.fromarray(arr)
del arr,v
d=ImageDraw.Draw(im)
for i in range(7800):
    u=R(0,W); t=ys[int(u)]+R(-35,49)
    k=r.choice(['aa804d','d7aa70','f3d797','ae9552'])
    d.ellipse((u,t,u+R(1,15),t+R(1,4)),c(k))
for j in range(2):
    for i in range(900):
        x=R(1550,W-60);q=R(7,58)
        d.line((x,ys[int(x)]-22+26*j,x+q,ys[int(x+q)]-22+26*j),c('b58a54',R(-8,11)),r.randint(1,4))
for i in range(1350):
    x=R(0,W);t=ys[int(x)]
    if x<1390:continue
    grass(x,t-46,R(14,54))
    if i%3==0:stone(x,t+55,R(30,110),R(18,52),r.choice(['594534','685841','493934']))
for i in range(2100):
    x=R(0,W);grass(x,ys[int(x)]+R(46,77),R(11,36))
# Stone apron across the doorway and the full width of the porch.
if porch:
    # The stair itself belongs to the 3D cottage. Expose it behind the lane.
    lip=np.interp(xs,[-590,-460,-240,-177,73,134,310,440],[-87,-64,-49,-20,-8,-41,-78,-87])
    lip+=2*np.sin(xs*.13)+2*np.cos(xs*.31)
    for i in range(600,1640):
        d.line((i,0,i,int(ys[i]+lip[i])),(0,0,0,0))
    im=im.crop((0,0,1900,H))
    save('porch_lane',6)
    sys.exit(0)
for i in range(3):
    for j in range(6):
        stone(708+111*j+13*i,184+i*32,113,36,'aba18a')
for i in range(4):
    for j in range(5):
        stone(736+111*j+21*i,i*20+280,112,25,'90816b')
# steps
for i in range(4):stone(1340+i*45,280+20*i,89,27,'a69b81')
# Overhanging crowns shade the lane in broken pools, in world coordinates.
mask=Image.new('L',im.size)
pen=ImageDraw.Draw(mask)
for center in [740,1810,2245,2850,3180,3790,4630,6200,6740,7060,7660,7940,8840,9150]:
    for i in range(175):
        x=r.gauss(center+130,166)+1200;t=ys[int(x)]+R(-84,61)
        w=R(18,94)
        pen.ellipse((x-w,t-9,x+w,t+9),int(R(18,68)))
from PIL import ImageFilter
dark=Image.composite(Image.new('RGB',im.size,(33,33,52)),im.convert('RGB'),mask.filter(ImageFilter.GaussianBlur(6)))
dark.putalpha(im.getchannel('A'))
big=dark
for i in range(6):
    if '--trail' in sys.argv and i<3:continue
    im=big.crop((1900*i,0,1900*(i+1),H))
    save('bank%d'%i,6)
if '--trail' in sys.argv:sys.exit(0)
if '--banks' in sys.argv:sys.exit(0)
im=Image.new('RGBA',(704,260));d=ImageDraw.Draw(im)
for j in range(4):
    x=16
    while x<670:
        w=R(69,143)
        if x+w>614:w=688-x
        stone(x,47+45*j,w,48,r.choice(['877867','9c947d','726959','857c6a','aca28a']))
        x+=w
for i in range(45):grass(R(19,678),R(42,56),R(4,22),True)
save('wall')
im=Image.new('RGBA',(320,198));d=ImageDraw.Draw(im)
for x in [16,148]:
    d.polygon([(x,0),(x+20,1),(x+21,196),(x,196)],c('6e442c'))
    d.line((x+2,1,x+2,178),c('ae7947'),4)
for a in [34,95]:
    d.rectangle((0,a,319,a+22),c('875a36'))
    d.line((0,a,319,a),c('d49e5f'),3)
    d.line((0,a+21,319,a+21),c('4d3328'),4)
    for i in range(42):
        x=R(0,300);t=a+R(4,17)
        d.line((x,t,x+R(4,60),t+R(-2,2)),c('805733',R(-16,20)),1)
    for x in [26,158]:d.ellipse((x-3,a+7,x+3,a+13),c('3a2822'))
save('rail')
im=Image.new('RGBA',(670,220));d=ImageDraw.Draw(im)
for i in range(20):
    x=R(55,610);t=R(118,195)
    for j in range(12):
        a=R(-1.25,1.25);l=R(29,98)
        def pt(q,w):return (x+l*math.sin(a)*q+w*math.cos(a),t-l*math.cos(a)*q+w*math.sin(a))
        k=r.choice(['5c7637','7c913f','416441','93a550'])
        d.polygon([pt(0,0),pt(.6,-18),pt(1,0),pt(.67,19)],c(k))
        d.line([pt(0,0),pt(.9,0)],c(k,33),2)
for i in range(26):
    x=R(40,600);t=R(143,171);h=R(13,24)
    d.ellipse((x-h,t-h,x+h,t+h),c('bd6325'))
    for j in [-.6,0,.6]:d.ellipse((x+j*h-h*.37,t-h,x+j*h+h*.37,t+h),c('d87c28',R(-16,20)))
    d.line((x,t-h,x+4,t-h-10),c('46603b'),6)
save('garden')
# Short chirps with independent pitch envelopes, no recorded voices.
rate=24000
a=np.zeros(rate*16)
for t,f in [(0.18,2610),(.38,2350),(.64,2690),(1.04,2080),(5,3090),(5.2,3210),(8.2,1890),(8.42,2400),(12,2860),(12.38,2110),(12.62,2480)]:
    n=int(R(.11,.24)*rate);u=np.linspace(0,1,n)
    a[int(t*rate):int(t*rate)+n]+=np.sin(np.cumsum(f*(1+.15*np.sin(5*u)+.02*np.sin(40*u))*6.283/rate))*np.sin(np.pi*u)**2*R(.08,.23)
with wave.open(str(out/'finch.wav'),'wb') as w:
    w.setparams((1,2,rate,0,'NONE',''));w.writeframes((a*32767).astype('<i2').tobytes())
