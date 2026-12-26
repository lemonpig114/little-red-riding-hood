"""Continuous picture-book scroll for the route over the *upper* wagon bridge.

The first two planes preserve the registration of the artist's original
fork_bank / fork_field. Nothing here modifies the wolf's original target.
No generated picture contains a full-screen transition alpha.
"""
from math import sin, cos, exp, pi, sqrt
import random
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import dawn_fork as fork
import dawn_grove as g
from dawn_grove import line, shape, oval, col, mix, r, choose, limb, tuft, noise
from dawn_patinas import ART, field

def saturate(x):return np.clip(x,0,1)
def ramp(a,b,x):
    s=saturate((x-a)/(b-a))
    return s*s*(3-2*s)
def palette(c):return np.asarray(tuple(bytes.fromhex(c)),dtype='f')
def lay(image):
    g.im=image
    g.d=ImageDraw.Draw(g.im)
def rough(amount=.66,grain=1):
    # Large gouache plane, fixed to its world anchor. Never touch the alpha
    # with a horizontal ramp. Colour is resampled with the silhouette.
    w,h=g.im.size
    a=np.asarray(g.im)
    y,x=np.ogrid[:h,:w]
    dx=np.clip(np.round(x+amount*(noise(8)+.41*noise(3))).astype(np.int32),0,w-1)
    dy=np.clip(np.round(y+amount*(noise(7)+.45*noise(2))).astype(np.int32),0,h-1)
    a=a[dy,dx]
    paper=(noise(29)*2.81+noise(9)*1.88+noise(4)*1.68+noise(1)*1.83)*grain
    for i in range(3):a[:,:,i]=np.clip(a[:,:,i].astype('f')+paper,0,255)
    return Image.fromarray(a).convert('RGBa').filter(ImageFilter.GaussianBlur(.33)).convert('RGBA')
def save(name,im):
    prefix='ford2_' if name=='downs' else 'ford_'
    im.save(ART/(prefix+name+'.png'),compress_level=3)
    print(name,im.size,flush=True)

def vale():
    # Retain the old skyline and individual cloud shapes. Remap the pigments
    # along these same contours into apricot and violet. No overlapping skies.
    src=Image.open(ART/'fork_bank.png').convert('RGB')
    w,h=5000,src.height
    old=np.array(src)
    wide=np.concatenate((old,old[:,-2:-(w-src.width+2):-1]),axis=1)
    x0=2010
    x=np.arange(x0,w,dtype='f')[None,:]
    y=np.arange(h,dtype='f')[:,None]
    ink=wide[:,x0:].astype('f')
    rng=np.random.default_rng(886)
    shape_size=(w-x0,h)
    grain=field(rng,shape_size,28,36)*2.71+field(rng,shape_size,6,7)*1.83+field(rng,shape_size,2,2)*2.09
    tint=ramp(2030,3020,x)
    # In the existing valley, follow the highest of the three ridge silhouettes.
    at=np.minimum(x,2*src.width-x-2)
    crest=np.minimum.reduce([477+44*j+49*np.cos(at*.007+2*j)+20*np.sin(at*.014)+6*np.sin(at*.061)+13*np.sin(at*.03+j) for j in range(3)])
    air=ramp(crest+7,crest-12,y+grain*.48)
    value=.21*ink[:,:,0]+.68*ink[:,:,1]+.11*ink[:,:,2]
    # White cloud down on the warmer horizon is pale melon, not stark white.
    cloud=ramp(220,252,ink[:,:,0])*ramp(235,190,ink[:,:,2])
    sky=[(0,'524d78'),(199,'9d6882'),(316,'e98e79'),(431,'fbbc86'),(588,'ffe5ac')]
    low=[(24,'51475c'),(81,'805967'),(124,'ae6f67'),(161,'da8e71'),(195,'efa97e'),(230,'ffc78e'),(255,'f6bd8d')]
    sunx,suny=3258.,418.
    radius=np.hypot(x-sunx,y-suny)
    warmth=np.exp(-((x-sunx)/592.)**2-((y-suny)/212.)**2)
    band=np.exp(-np.abs((x-sunx)/185.)**1.8-((y-suny)/134.)**2)
    for i in range(3):
        v=np.interp(value,[k for k,_ in low],[g.rgb(s)[i] for _,s in low])
        zenith=np.interp(y,[k for k,_ in sky],[g.rgb(s)[i] for _,s in sky])
        k=v*(1-air)+air*zenith
        k+=cloud*[18,32,19][i]+grain*.57
        k+=warmth*[17,15,6][i]+band*[13,23,9][i]
        k-=ramp(3670,4750,x)*[38,35,21][i]
        k=k*(1-ramp(49,47.5,radius+grain*.19))+(g.rgb('fff9cc')[i]+grain*.29)*ramp(49,47.5,radius+grain*.19)
        wide[:,x0:,i]=np.clip(ink[:,:,i]*(1-tint)+k*tint,0,255)
    im=Image.fromarray(wide).convert('RGBA')
    # Long, broken wakes in the sky, all on the same registration as the sun.
    d=ImageDraw.Draw(im)
    for x1,y1,length in [(2755,355,188),(2866,378,274),(3020,397,115),(3318,379,187),(3410,365,109),(3530,326,242),(3212,431,88)]:
        for j in range(18):
            x=x1+r(-.12,.98)*length
            v=y1+r(-3,4)
            l=r(.04,.28)*length
            c=mix(im.getpixel((int(x),int(v)))[:3],'ffdf9d',r(.08,.37))
            d.polygon([(x,v),(x+.56*l,v-r(.5,2)),(x+l,v+.2),(x+.4*l,v+r(.5,2.4))],c)
    for j in range(9):
        x=3296+j*21
        v=372-j*4+abs(j-5)*9+r(-4,6)
        q=r(4,8.3)
        d.line([(x-q,v-r(2,6)),(x-2,v-1),(x,v+1),(x+q*.47,v-r(0,3)),(x+q,v-r(1,5))],fill='#86615e',width=2)
    save('vale',im)

def pool(x,y,s,pal):
    # An irregular mass and a few disconnected leaf planes.
    tuft(x,y,s,pal)
    for i in range(int(s*.27)):
        a=r(-.96,1.)
        b=r(-.62,.32)
        q=r(.033,.126)*s
        k=choose([pal[1],pal[2]]) if b<-.3 else choose([pal[0],pal[1]])
        x0=x+s*a
        y0=y+s*b
        shape([(x0,y0),(x0+q,y0-.71*q),(x0+1.37*q,y0),(x0+.4*q,y0+.56*q)],k)

def grassy(x,y,w,colours,n=13):
    oval(x,y,w*.73,w*.072,colours[0])
    for j in range(n):
        a,b=r(-.75,.64),r(-1,1)
        base=x+a*w*.74
        h=w*r(.21,.7)*(1-.42*abs(a))
        v=y+r(-.034,.029)*w
        u=h*(a+.24*b+.21)
        q=r(.05,.18)*w
        shape([(base,v),(base+u*.37-q*.24,v-h*.57),(base+u,v-h),(base+q*.58+u*.47,v-h*.42),(base+q,v)],choose(colours))
        if j%3==0:line([(base+q*.32,v-h*.14),(base+u,v-h)],colours[-1],1)

def pathfill(f,a,b,c,step=5):
    shape([(x,f(x)) for x in range(a,b+step,step)]+[(b,g.h+10),(a,g.h+10)],c)

def wilds(center,start,end,n,depth,drop=1.,warm=False):
    # Clusters following a folding contour. Variable radii avoid a ruler-flat
    # lower boundary even in the trough of the hill.
    for _ in range(n):
        x=r(start,end)
        if r(0,1)>.64+.25*sin(.018*x)+.11*cos(.038*x):continue
        w=r(14,72)*depth
        y=center(x)+drop*r(7,69)*depth
        h=r(5,32)*depth
        tone=choose(['e4af5d','f7cf78','f9e2a2','dba056']) if warm else choose(['ffd989','fae3a7','fff0c5','dfb751','c4b9df','b1abd3'])
        for j in range(int(r(5,24)*depth)):
            t=r(-1,1)
            xx=x+w*t
            yy=y+(center(xx)-center(x))*.75+h*r(-1,1)*sqrt(1-t*t)
            if yy<center(xx)+4 or yy>g.h-6:continue
            q=r(1.,2.81)*depth
            oval(xx+1,yy+q*.6,q*1.16,q*.67,'847742' if warm else '747d40')
            oval(xx,yy,q,q*.8,col(tone,r(-13,9)))
            if q>3.1 and j%3==0:oval(xx-1.6,yy-1.1,q*.36,q*.48,'fce6a8')

def old_oak(x,y,s,variant,bark='334637',light='9d8558',leaves=('354f40','536c3f','8c9844')):
    # These two trunks silhouette against the meadow, unlike the repeating
    # distant forest. Grow long curves from their flared toes before forking.
    # A lit splinter and the moss both follow the local axis of that limb.
    def bend(nodes,half,base,lit,scars):
        p=np.asarray([(*point,q) for point,q in zip(nodes,half)],dtype='f')
        p=np.vstack((p[:1],p,p[-1:]))
        path=[]
        for i in range(len(p)-3):
            a,b,c,d=p[i:i+4]
            for j in range(7):
                k=j/7.
                path.append(b+.5*k*((c-a)+k*((2*a-5*b+4*c-d)+k*(3*(b-c)-a+d))))
        path.append(p[-1])
        path=np.asarray(path)
        limb(path[:,:2],path[:,2],base,lit)
        tang=np.gradient(path[:,:2],axis=0)
        side=(tang[:,::-1]*[1,-1])/np.maximum(.01,np.linalg.norm(tang,axis=1))[:,None]
        for _ in range(scars):
            i=r_int(1,len(path)-5)
            offset=r(-.92,.77)
            k=min(len(path),i+r_int(3,14))
            c=mix(base,lit,r(.25,.6) if offset<0 else r(.01,.22))
            center=path[i:k,:2]
            lift=path[i:k,2:3]*side[i:k]
            left=center+lift*offset
            right=left+lift*np.sin(np.linspace(0,pi,k-i))[:,None]*r(.027,.168)
            shape([tuple(pt) for pt in np.vstack((left,right[::-1]))],col(c,r(-9,4)))
        return path
    lean=(-1 if variant%2 else 1)*s
    def at(z):
        return x+lean*(.28*sin(z*.012)+.51*z/260)+s*.17*sin(z*.019+variant)*sin(z*.008)
    knots=[-7,25,76,148,244,318,433,564,698,796]
    nodes=[(at(z),y-z) for z in knots]
    for i in [1,2,3,4]:
        h=[202,305,387,468][i-1]+r(-14,35)
        sign=(-1)**(variant+i)
        width=s*r(.36,.57)
        span=sign*r(112,203)
        a=at(h)
        b=y-h
        q=r(.71,1.32)
        arm=[(a,b),(a+span*.32,b-32*q),(a+span*.57,b-73*q),
                (a+span*.81,b-96*q),(a+span,b-151*q)]
        bend(arm,[width*f for f in (1.2,.94,.68,.38,.03)],bark,light,17)
        u,v=arm[2]
        bend([(u,v),(u+.18*span,v-43),(u+.16*span,v-88),(u+.24*span,v-120)],
                [width*.57,width*.37,width*.18,.2],bark,light,8)
        for u,v in (arm[-1],(u+.24*span,v-120)):
            pool(u,v,r(38,82),leaves)
    bend(nodes,[s*f for f in [1.75,1.19,.97,.87,.77,.72,.57,.41,.26,.11]],bark,light,104)
    for side in [-1,1]:
        for j in range(2):
            a=x+side*s*r(1.48,1.96)
            b=y+r(-2,10)
            toe=[(x+side*s*.36,y-r(47,84)),(x+side*s*.73,y-23),
                 (x+side*s*1.06,y-8),(a,b),(a+side*r(18,57),b+r(-6,4))]
            bend(toe,[s*f for f in [.11,.37,.31,.13,.02]],bark,mix(light,bark,.19),19)
    for j in range(36):
        a=x+r(-1.45,1.29)*s
        b=y+r(-6,6)+min(3,-.046*(x-a))
        oval(a,b,r(3,14),r(1,3),mix(leaves[0],leaves[1],r(.05,.92)))

def meadow_brush(crest,a,b,count,depth,sunset=False):
    # Broken islands of colour across the face of a slope. Run the brush
    # along the tangent; leave some broad rests between blooms and shadows.
    state=random.getstate()
    colours=['c7924b','a67440','ce9244','e3ab64','a86e43'] if sunset else ['94a146','718044','abb04f','b5ad53','687c3f']
    for _ in range(count):
        x=r(a,b)
        y=crest(x)+r(72,depth)
        q=r(16,82)
        if sin(.012*x+.026*y)+cos(.018*x-.041*y)<-.87:continue
        tilt=(crest(x+20)-crest(x-20))/182+r(-.10,.09)
        k=choose(colours)
        for j in range(r_int(4,15)):
            l=r(.12,.67)*q
            h=r(1,6)
            u=r(-1,1)*q
            xx=x+u
            yy=y+r(-h,h)*1.73+u*tilt
            if yy<crest(xx)+17:continue
            if yy>=g.h:continue
            shad=g.im.getpixel((int(xx),int(yy)))
            if shad[3]<255:continue
            ink=col(mix(shad[:3],k,r(.34,.76)),r(-6,6))
            shape([(xx-l,yy-l*tilt),(xx-l*.29,yy-h*.73),(xx+l*.6,yy+tilt*l*.62-h*.87),
                    (xx+l,yy+l*tilt),(xx,yy+h*.37),(xx-l*.48,yy+h*.55-l*.49*tilt)],ink)
    random.setstate(state)

def copse():
    fork.start(1700,1510,817)
    # Ground, major tree, spreading roots and the associated contact dark are
    # all on the one non-parallax plate. The old spur leaves on the left.
    def brow(x):
        return (1160+fork.path(x+15190)-15+5*sin(x*.036)+4*cos(x*.081)
            +max(0,142-x)*2.93+max(0,x-938)*.61+max(0,x-1285)*1.35)
    for j,c in enumerate(['5a6f40','738445','8b9547','899447']):
        f=lambda x:brow(x)+j*43+14*sin(x*.015+j*.75)
        pathfill(f,-20,1720,c)
        for i in range(420):
            x=r(4,1608)
            oval(x,f(x)+r(1,54),r(3,24),r(.7,4),col(c,r(-14,19)))
    roots=[(318,27),(417,42),(558,31),(817,47),(953,38)]
    for j,(x,w) in enumerate(roots):
        y=brow(x)+13
        # Uneven lit turf visible between separate shrub groups.
        oval(x+35,y,w*2.49,w*.3,'455738')
        oval(x,y,w*1.87,w*.174,'324535')
        old_oak(x,y,w,j)
        for branch in range(11):
            X=x+r(-113,122)
            Y=r(46,302)+.24*abs(X-x)
            pool(X,Y,r(69,126),('304e41','55703e','919741'))
    for x,y,q in [(97,1030,63),(214,934,88),(315,937,59),(514,954,93),(643,914,82),(744,883,70),
                  (857,868,46),(977,864,62),(1060,898,54),(1123,942,45),(1199,990,32),(1270,1035,36),
                  (390,1027,68),(588,995,49),(864,982,63),(1040,1018,52)]:
        for j in range(4):
            X=x+r(-q*.53,q*.58)
            Y=max(y+r(-q*.25,q*.24),brow(X)-24)
            pool(X,Y,r(.55,1.)*q,('314937','526835','939d43') if j<2 else ('2f4938','5b7639','96a146'))
    for i in range(61):
        x=r(204,1354)
        if 765<x<1006 and i%4:continue
        grassy(x,brow(x)+r(8,34),r(13,36),['435a35','677936','8c9642','acc15a'],r_int(5,10))
    for x,y,q in [(184,988,82),(321,1011,65),(517,1047,77),(646,1030,67),(789,979,50),
                  (898,1040,72),(963,1080,55),(1135,1060,41),(1272,1116,33)]:
        for j in range(4):
            pool(x+r(-31,35),y+r(-13,19),q*r(.51,1.07),('28443b','435f38','879346'))
    save('copse',rough(.69))

r_int=random.randint


def home(x,y):
    # Original oak offsets and relative scales. Tint the pigment, not the
    # alpha, then break the sunlit edge on the side facing the low sun.
    for a,b,k in [(-144,2,.83),(-49,-7,1.04),(85,-2,.91)]:
        oval(x+a+36,y+b,88,6,'886547')
        oval(x+a+5,y+b+1,30,3,'745844')
        parent=g.im
        lay(Image.new('RGBA',(210,248)))
        fork.oak(104,229,k)
        arr=np.array(g.im)
        old=arr[:,:,:3].astype('f')
        value=(.16*old[:,:,0]+.68*old[:,:,1]+.16*old[:,:,2])
        edge=arr[:,:,3]>0
        rim=edge&(~np.roll(edge,(2,3),axis=(0,1)))
        colors=[(45,'594956'),(73,'635255'),(102,'85614b'),(132,'a37a4d'),(163,'c99857'),(210,'ddad68')]
        for i in range(3):
            arr[:,:,i]=np.interp(value,[val for val,_ in colors],[g.rgb(c)[i] for _,c in colors]).astype('uint8')
        rr,cc=np.ogrid[:248,:210]
        select=rim&(np.sin(rr*.16+cc*.09)+np.cos(cc*.31)>.036)
        arr[select,:3]=palette('e0aa60')
        parent.alpha_composite(Image.fromarray(arr),(int(x+a-104),int(y+b-229)))
        lay(parent)
        # Small leaves glint only along a few upper-left branches.
        for j in range(25):
            a0=r(-58,18)
            b0=r(-156,-104)
            oval(x+a+a0*k,y+b+b0*k,r(1,3.5),r(.55,1.72),choose(['bc864b','d29e55','9f7447']))
    # The long plane, chimney, barrel window and three vertical windows repeat
    # the familiar hill house. No white paint, black holes or emissive windows.
    oval(x+26,y,96,7,'836347')
    shape([(x-49,y),(x-49,y-31),(x+33,y-56),(x+66,y-31),(x+66,y)],'bf8961')
    shape([(x+15,y),(x+15,y-32),(x+40,y-53),(x+64,y-32),(x+64,y)],'a6725e')
    line([(x-48,y-27),(x+10,y-27)],'986250',6)
    shape([(x+13,y-32),(x+40,y-58),(x+65,y-32),(x+65,y-25),(x+39,y-47),(x+16,y-25)],'865456')
    for u in (-46,-24,12,63):
        line([(x+u,y-1),(x+u,y-29)],'976550',2)
    shape([(x-42,y-39),(x-42,y-72),(x-32,y-72),(x-32,y-36)],'865654')
    line([(x-41,y-68),(x-41,y-49)],'d09262',3)
    line([(x-44,y-71),(x-30,y-71)],'694950',4)
    line([(x-44,y-73),(x-35,y-73)],'edaf6e',2)
    shape([(x-61,y-30),(x-35,y-62),(x+40,y-62),(x+18,y-29)],'b86046')
    for i in range(132):
        u=r(0,1)
        v=r(0,1)
        q=x-60+26*v+72*u
        t=col(choose(['c07649','c35f44','a44940','ba5140']),r(-5,6))
        line([(q,y-31-30*v),(q+r(2,7),y-31-30*v)],t)
    line([(x-61,y-30),(x+15,y-30),(x+40,y-63),(x+71,y-29)],'70454c',4)
    shape([(x+33,y-62),(x+42,y-62),(x+72,y-29),(x+65,y-29)],'82444e')
    line([(x-35,y-62),(x+40,y-62)],'eba160',3)
    line([(x-61,y-31),(x-35,y-62),(x-5,y-62)],'f2b365',2)
    for u in (-32,-9,47):
        line([(x+u,y-21),(x+u,y-10)],'704d4e',8)
        line([(x+u-2,y-19),(x+u-2,y-11)],'b88462',2)
        line([(x+u-4,y-8),(x+u+5,y-8)],'dc9e69',1)
    line([(x+25,y-21),(x+25,y)],'7c4c48',9)
    oval(x+39,y-37,4,4,'694952')
    for u in range(-83,84,7):
        if 16<u<35:continue
        pool(x+u,y+5+.00055*u*u,r(7,13),('6f573c','8c683c','b58c46'))

def downs():
    fork.start(6160,1100,23124)
    # The first crest covers the tail of the fork field along its silhouette.
    # Each subsequent fold starts *below* the preceding one, so no sheet edges
    # emerge while walking backwards.
    def ridge(x):
        return (495+17*sin(.007*x)+7*cos(.022*x)+27*sin(x*.012)
                -115*exp(-((x-2195)/375)**2)+147*exp(-((x-4180)/326)**2)
                -68*exp(-((x-4540)/215)**2)+max(0,2170-x)**1.52*.025)
    for x in range(2130,6220,8):
        y=ridge(x)
        t=ramp(2230,3780,x)
        pal=tuple(mix(c,d,t) for c,d in zip(('55765c','829054','a3ad57'),('9f685c','bc7950','d7985c')))
        s=r(9,29)
        if 2470<x<3330:s*=2.12
        if abs(x-4500)<175 or abs(x-4220)<155:s*=.41
        pool(x,y-r(0,17),s,pal)
    for j in range(3):
        f=lambda x:ridge(x)+28*j+11*sin(x*.014+j*.88)
        for x in range(1700,6170,3):
            c=mix(['9aa94b','899645','738844'][j],['c48b53','a57a48','a57b47'][j],ramp(2270,3660,x))
            line([(x,f(x)),(x,1100)],c,5)
        for i in range(2190):
            x=r(1790,6120)
            y=f(x)+r(0,79)
            c=mix(choose(['98a646','b4b451','8e993b'] ),choose(['d7a054','dc994d','936442']),ramp(2300,3710,x))
            oval(x,y,r(3,27),r(.4,3.1),col(c,r(-11,11)))
    meadow_brush(ridge,2010,2780,420,295)
    state=random.getstate()
    for j,a,b in [(0,2110,2320),(1,2200,2470),(2,2470,2720)]:
        band=lambda x:ridge(x)+124+25*j+32*sin(x*.019+j)
        wilds(band,a,b,18,.69)
    random.setstate(state)
    wilds(ridge,1780,2660,205,.84)
    # Distant silver course twists away into one low pasture, not a canyon.
    for j,pal in enumerate([('5b7251','768847','a8aa51'),('45634f','687a45','999647')]):
        for x in range(2260,3360,18):
            y=ridge(x)+13+53*j-55*sin(.011*x-j)
            s=r(24,67)
            pool(x,y,s,pal)
        for x in range(2340+j*95,3380,96):
            y=ridge(x)+25+j*42
            if x>3120 and j==0:continue
            g.tree(x,y,r(8,21),['637157','485f49'][j],['aeab65','92834f'][j],pal)
    # The sunlit terrace carries the backwater and its hedges. Without this
    # tongue of land the trees could form a freestanding arch over the sky.
    def levee(x):
        return 476+6*sin(x*.014)+5*sin(x*.029)+.00024*(x-3940)**2
    pathfill(levee,3160,4770,'b07248')
    state=random.getstate()
    for i in range(2187):
        x=r(3410,4450)
        y=levee(x)+r(0,157)
        oval(x,y,r(2,37),r(.5,3.36),col(choose(['c88652','b67645','d29250','aa6f44']),r(-10,13)))
    for x in range(3560,4276,14):
        pool(x,levee(x)+4,r(4,11),('a26848','b57647','d8924e'))
    random.setstate(state)
    def farhill(x):
        return 482+9*sin(.027*(x-4500))+14*cos(.014*x)+.00036*(x-4510)**2+max(0,4150-x)*1.16
    pathfill(farhill,3870,5930,'b58544')
    for i in range(1250):
        x=r(3910,5500)
        y=farhill(x)+r(2,99)
        oval(x,y,r(2,23),r(.4,2.8),col(choose(['b88b4b','d29d54','ad7c42']),r(-8,8)))
    # Stagger the opposite shore against the distant sky and river.
    for x in range(3640,4314,9):
        y=levee(x)+14+7*cos(x*.019)+.49*max(0,3800-x)
        pool(x,y,r(9,22),('805a4b','976137','cd8d46'))
    for x in range(4670,5620,11):
        y=506+29*cos(x*.011)-.025*(x-4660)
        pool(x,y,r(9,33),('85554a','986343','bf8848'))
    for x in range(4752,5360,203):
        y=541+32*cos(x*.007)
        g.tree(x,y,r(7,16),'815044','b38857',('875649','ad7044','cb9051'))
    # A gently sloping meadow pins the trees, house, hedge and return track to one plane.
    def slope(x):
        return 483+17*sin(.014*(x-4500))+.00063*(x-4495)**2-15*exp(-((x-4580)/128)**2)
    pathfill(slope,3750,5420,'b78746')
    for i in range(1060):
        x=r(4070,5060)
        oval(x,slope(x)+r(3,90),r(1,18),r(.4,2.1),choose(['e0ab56','ce964c','aa7340','d69b4f']))
    meadow_brush(slope,4010,4970,517,238,True)
    state=random.getstate()
    wilds(lambda x:slope(x)+122+21*sin(x*.022),4335,4760,36,.72,warm=True)
    random.setstate(state)
    trail=[(4537,496),(4514,504),(4448,511),(4420,516),(4442,523),(4537,528),(4560,538),(4503,547)]
    for a,b in zip(trail,trail[1:]):line([a,b],'e9b466',4)
    for x in range(4590,4855,15):
        y=501+13*sin(.013*x)
        line([(x,y-9),(x+1,y+2)],'865942',2)
        line([(x,y-5),(x+15,y-5+2.7*cos(.013*x))],'8e6042',2)
    home(4510,492)
    # The river and its immediate apron are registered by dawn_reach.py.
    # Keep this broader floodplain neutral ochre; no bright second river.
    # Reserve the original track, which remains physically separate from water.
    def lowground(x):
        return 531+14*cos(.018*x)+14*sin(.007*x)
    for y in range(540,1010):
        for x in range(3736,4430,15):
            if abs(y-lowground(x)-72) > 101:continue
            c=mix('bb8350','b47f4c',.48+.27*sin(1.3*x+y*.14))
            if y%3==0:oval(x+r(-8,6),y+r(-.8,1.),r(3,18),r(.5,2.1),col(c,r(-11,9)))
    for j in range(4):
        for x in range(3380,5210,11):
            y=558+j*46+14*sin(x*.012+j)+17*cos(.006*x+j*2)-.048*abs(x-4320)
            if (3690<x<4460 and y<634) or (y<536 and 4300<x<4695):continue
            if sin(.014*x+2*j)<-.66 and j>0:continue
            s=r(6,17)+j*1.9
            pool(x,y,s,('805541','a06b3b','d39a4a') if j==0 else ('654741','815b38','b88340'))
    # Preserve the old fork register until the new, opaque hill has climbed in front.
    portrait=rough(.64,.9)
    old=Image.open(ART/'fork_field.png').convert('RGBA')
    base=Image.new('RGBA',portrait.size)
    cut=2136
    edge=np.asarray(portrait.getchannel('A'))[:,cut-1]
    print('old field cut exposed rows:',np.count_nonzero((np.asarray(old.getchannel('A'))[:,cut-1]>0)&(edge[:old.height]<255)),flush=True)
    base.paste(old.crop((0,0,cut,old.height)),(0,0))
    base.alpha_composite(portrait)
    save('downs',base)


def nearbank():
    fork.start(6260,1090,238910)
    # Same atlas pivot as the old drifting flowers. Three coherent foothills
    # lead into the woods, where the road is briefly screened by rising roots.
    def ground(x):
        return (509+38*cos(.0052*x)-21*sin(.009*x)+11*cos(.012*x)
                +425*exp(-(x/193.)**2)-93*exp(-((x-1970)/375)**2)
                +208*exp(-((x-3958)/445)**4)-87*exp(-((x-4870)/505)**2)
                +42*exp(-((x-3210)/183)**2))
    def plant(a,b,j):
        def treebase(x):
            return ground(x)+j*19-11*sin(x*.017+j)
        c=0
        for x in range(a,b,87):
            if c%5==1 or (2690<x<2880):c+=1;continue
            y=treebase(x)
            q=r(13,34) if j else r(8,19)
            t=ramp(1720,3250,x)
            bark=mix('4f6850','725543',t) if not j else mix('405b47','67493d',t)
            bright=mix('989851','bd8b4f',t)
            pal=tuple(mix(k,v,t) for k,v in zip(('435e47','607b40','a4a64c'),('674b3b','856239','bd8a43')))
            oval(x+51,y,q*3.4,q*.58,pal[0])
            old_oak(x,y,q,c+j,bark,bright,pal)
            for a0 in [-1,1]:
                end=x+a0*q*r(1.88,3.3)
                limb([(x,y-q),(x+a0*q*.74,y-3),(end,y+5)],[q*.77,q*.38,.25],bark,bright)
            for j0 in range(r_int(1,3)):
                pool(x+r(-34,59),y+r(0,12),r(21,51),pal)
            c+=1
    plant(1853,2850,0)
    plant(2250,2967,1)
    plant(4700,6150,0)
    for j in range(3):
        def contour(x):
            return ground(x)+j*61+23*sin(x*.0063+j*1.5)+max(0,278-x)*(.25+j*.39)
        for x in range(0,g.w,3):
            t=ramp(1667,3364,x)
            ink=mix(['9da24c','96a046','748744'][j],['ae7c3e','915f38','704b39'][j],t)
            y=contour(x)
            line([(x,y),(x,g.h)],ink,5)
            if x%9==0:
                oval(x,y,r(6,21),r(1,5.9),col(ink,r(-8,12)))
        for i in range(2760):
            x=r(140,g.w)
            t=ramp(1620,3340,x)
            y=contour(x)+r(2,83)
            c=mix(['b6b353','a7a44c','858e42'][j],['d8a451','bd8743','946437'][j],t)
            oval(x,y,r(2,31),r(.55,3.88),col(c,r(-21,15)))
        wilds(contour,350,2110,212,1.1+j*.16)
        wilds(contour,2650,3880,71,.73+j*.14,warm=True)
        wilds(contour,4380,5540,56,.83+j*.12,warm=True)
    for x in range(1690,3640,27):
        if 2650<x<2780 or (x>3050 and sin(x*.027)<.37):continue
        y=ground(x)+10*cos(.027*x)+14*sin(.014*x)
        t=ramp(1850,3370,x)
        pal=tuple(mix(k,v,t) for k,v in zip(('304e3d','4c673d','8d9846'),('6c493d','896338','bf8c43')))
        pool(x,y+r(-7,11),r(21,61)*(1-.44*t),pal)
    for x in [451,608,1400,1575,1620]:
        y=ground(x)
        pool(x,y-4,r(38,85),('425b3d','667d3d','a0a64b'))
    # Unequal meadow shoulders. A few small shadows retard the reveal of
    # the house; none are wide enough to blank a screen.
    for x in range(4258,6140,31):
        y=ground(x)
        if x<4470 and sin(.033*x)<-.42:continue
        pool(x,y+r(-4,8),r(28,59),('554440','745536','ac803f'))
    for x in (3230,3314,3375,3456,4365,4440,4481):
        y=ground(x)
        q=r(24,54)
        for j in range(3):
            pool(x+r(-31,31),y-j*q*.33,q*r(.81,1.51),('5b4736','805c35','b38849'))
    save('bank',rough(.78))

if __name__=='__main__':
    for name,build in [('vale',vale),('downs',downs),('bank',nearbank),('copse',copse)]:
        if len(sys.argv)==1 or name in sys.argv[1:]:
            random.seed(913)
            build()
