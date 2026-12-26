"""Draw the sloping deer track and the road beyond bank5 in world coordinates."""
from pathlib import Path
from PIL import Image,ImageDraw
import random,math,sys,numpy as np
from dawn_verge import shoulder, rooted_grass
root=Path(__file__).resolve().parents[1]/'godot_project/opening'
out=root/'art'
road=[[10200,40],[10410,40],[10760,94],[10940,94],[11240,38],[11690,38],[12050,-38],[12410,-38],[12750,14],[14000,14]]
ridge=[[7570,36],[7860,-110],[8190,-211],[8310,-246],[8650,-246],[8750,-242],[8920,-216],[9190,-147],[9510,-107],[9810,-30],[10090,60],[10330,115]]
rng=random.Random(1107)
U=rng.uniform
ri=rng.randint
def color(s,amount=0):
    return tuple(int(min(255,max(0,v+amount))) for v in bytes.fromhex(s))

def deer_verge(im,draw,line):
    # Leave stretches of exposed moss between low sprays. Each root follows
    # the local slope, so the fans also sit in the soil on the steep ascent.
    r=random.Random(2815)
    for back in (True,False):
        x=0
        while x<len(line):
            x+=r.randint(32,92)
            depth=r.uniform(-42,-31) if back else r.uniform(19,27)
            height=r.uniform(11,24) if back else r.uniform(6,12)
            tone=r.choice([(145,156,81),(104,129,64),(91,112,54),(164,157,82)])
            for _ in range(r.randint(2,5)):
                u=x+r.randint(-19,19)
                if not 0<=u<len(line):continue
                y=line[u]+depth+r.uniform(-3,3)
                if not im.getpixel((u,int(y)))[3]:continue
                rooted_grass(im,draw,u,y,height*r.uniform(.5,1.12),r.uniform(8,18),r,tone,r.randint(3,6))

def surface(profile,lo,w,top,name,raised,dst=out):
    xs=np.arange(w)
    line=np.interp(xs+lo,*zip(*profile))-top
    dy=np.arange(1000)[:,None]-line[None,:]
    dy+=np.interp(xs,xs[::15],[U(-5,5) for _ in xs[::15]])
    breaks=[-90,-45,-35,12,32,61,79,135,280,510]
    palette=['849149','abb455','dfbd7d','c39660','ab984a','52622e','45392d','292428','171820','121520']
    if raised:
        palette=['50674c','87934f','b1a76c','797447','696438','46522e','40472a','313125','1e2625','152022']
        breaks=[-49,-20,-14,8,22,30,45,74,180,320]
    pigment=dy
    if raised:
        # Moss in the hollow beneath the wolf's ledge, lit through the birches.
        amount=np.clip(1-abs(xs+lo-8480)/535,0,1)
        pigment=dy-np.maximum(dy-65,0)*amount*(.72+.06*np.cos(xs*.042))
    if not raised:
        world=xs+lo
        # Tapered paint washes follow the shoulder, leaving the tread and silhouettes alone.
        relief=8*np.sin(world*.036)+5*np.cos(world*.068)+6*np.sin(world*.014)
        verge=np.clip(1-np.abs(dy-61)/33,0,1)*relief
        verge+=np.clip(1-np.abs(dy+65)/25,0,1)*(-.52*relief)
        pigment=dy+verge
    arr=np.zeros((1000,w,4),np.uint8)
    for i,v in enumerate(zip(*map(color,palette))):arr[:,:,i]=np.interp(pigment,breaks,v)
    arr[:,:,3]=255*(dy>breaks[0]+2)
    im=Image.fromarray(arr)
    d=ImageDraw.Draw(im)
    for j in range(w):
        x=ri(0,w-1);y=line[x]+U(-16,19)*(1 if raised else 1.88)
        r=U(2,14)
        d.ellipse((x-r,y,x+r,y+U(1,4)),color(rng.choice(['aa804d','d7aa70','f3d797','ae9552']) if not raised else '878355',U(-18,19)))
    for j in range(w//(10 if raised else 18)):
        x=ri(0,w-1);z=line[x]+(ri(30,87) if raised else ri(67,100))
        w0=U(13,59);h=U(13,38)
        c=rng.choice(['443e38','53483b','5b5048','615947'])
        pts=[(x-w0,z+h),(x-w0*.73,z),(x+w0*.28,z-4),(x+w0,z+8),(x+w0*.75,z+h*1.6),(x-w0*.6,z+h*1.4)]
        d.polygon(pts,color(c,-24));d.polygon(pts[:4]+[(x+w0*.63,z+h),(x-w0*.68,z+h)],color(c))
        d.line(pts[1:3],color(c,29),3)
    for j in range(w//(2 if raised else 9)):
        x=ri(0,w-1)
        y=line[x]+(rng.choice([-42,23]) if raised else rng.choice([-73,48]))
        for k in range(7):
            u=x+U(-12,12);h=U(8,33);v=u+U(-14,14)
            # Consume the old sequence so lane pebbles, pigment and rocks do not shift.
            points=[(u,y),(v,y-h),(u+U(2,8),y)]
            ink=color(rng.choice(['536039','737641','909148','a0a350']),U(-24,10))
    if raised:deer_verge(im,d,line)
    else:shoulder(im,d,line,lo)
    for j in range(w//10):
        x=ri(0,w-1);y=line[x]+U(-25,40)
        k=U(-4,5)
        d.polygon([(x-6,y+k),(x,y-2),(x+7,y-k),(x-1,y+2)],color(rng.choice(['e3ad57','b56f37','9c7831','996444'])))
    data=np.array(im)
    shade=np.clip(xs/280,0,1)*(.16+.09*np.sin(xs*.012)+.09*np.sin(xs*.025)) if not raised else .11
    noise=np.random.default_rng(99).normal(0,5,dy.shape)
    for i,col in enumerate([30,42,54]):
        data[:,:,i]=np.clip(data[:,:,i]*(1.-shade)+shade*col+noise,0,255)
    if raised:
        data[:,:,3]=np.minimum(data[:,:,3],np.clip(np.minimum(xs,w-1-xs)*1.5,0,255))
    else:
        data[:,:,3]=np.minimum(data[:,:,3],np.clip(xs*.76,0,255))
    Image.fromarray(data).save(dst/(name+'.png'))
if __name__ == "__main__":
    (root/'hollow_profile.gd').write_text('extends RefCounted\nconst ROAD = '+str(road)+'\nconst RIDGE = '+str(ridge)+'\n')
    if '--ridge' not in sys.argv:surface(road,9820,4080,-280,'hollow_lane',False)
    surface(ridge,7570,2760,-545,'deer_track',True)
