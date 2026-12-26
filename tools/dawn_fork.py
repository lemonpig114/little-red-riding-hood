"""Rebuild the opening's fork and flower banks: py tools/dawn_fork.py.
The two profiles drive both the painted ground and the in-engine blocking.
The vista is a single registered far bank; the inner valley scrolls past it.
"""
from pathlib import Path
from math import sin,cos,pi,exp,sqrt
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import dawn_grove as g
import dawn_hollow as road
from dawn_verge import rooted_grass
from dawn_grove import shape,line,oval,tuft,col,mix,limb,mass,noise,r,choose

base=Path(__file__).resolve().parents[1]/'godot_project/opening'
art=base/'art'
# Join the existing horizontal ledge. No new platform or crossing on this road.
lane=[[14390,14],[14730,60],[15040,60],[15420,5],[15820,-66],[16240,-66],
      [16680,15],[17100,76],[17450,76],[17890,-14],[18230,-51],[18630,-51],
      [19160,41],[19500,41],[19850,-26],[20120,-26],[20560,14],[21200,14]]
steps=[[13840,3],[14145,-65],[14470,-155],[14610,-155],[14980,-242],
       [15220,-274],[15620,-274],[15880,-335]]
def write_profiles():
    (base/'fork_profile.gd').write_text('extends RefCounted\nconst ROAD = '+str(lane)+'\nconst STAIRS = '+str(steps)+'\n')
def start(w,h,seed):
    random.seed(seed)
    g.rng=np.random.default_rng(seed)
    g.K=1
    g.w,g.h=w,h
    g.im=Image.new('RGBA',(w,h))
    g.d=ImageDraw.Draw(g.im)
def paint(name,warp=.75,blur=.42,fog=False):
    # Use the same edge breakup and paper frequency as the birches.
    y,x=np.ogrid[:g.h,:g.w]
    p=np.asarray(g.im)[(y+warp*(noise(8)+.49*noise(3))).round().astype('int32').clip(0,g.h-1),
                       (x+warp*(noise(7)+.52*noise(2))).round().astype('int32').clip(0,g.w-1)].astype('float32')
    wash=3.*noise(35)+1.65*noise(13)+2.*noise(4)+2.25*noise(1)
    glow=0
    if fog:
        for X,R,light in [(920,80,.13),(1642,38,.09),(1982,105,.19),(2270,54,.16),(2560,98,.23),(2945,37,.09)]:
            glow+=light*np.exp(-((x+.43*(y-410)-X)/R)**2-((y-415)/271)**2)
    for i,v in enumerate([255,235,163]):p[:,:,i]+=wash+glow*(v-p[:,:,i])
    im=Image.fromarray(p.clip(0,255).astype('uint8'))
    if blur:im=im.convert('RGBa').filter(ImageFilter.GaussianBlur(blur)).convert('RGBA')
    if name is None:return im
    im.save(art/('fork_'+name+'.png'),compress_level=3)
    print(name,flush=True)
def cloud(x,y,w):
    for i in range(57):
        t=r(-1,1)
        v=y+w*(.058*sin(t*3.3)-r(.025,.23)*(1-t*t))
        a=w*r(.03,.18)
        oval(x+w*t,v,a,a*.73,'fff5d5')
        oval(x+w*t+6,v+a*.22,a*.86,a*.58,'f8e7ca')
    for i in range(23):oval(x+r(-1,1)*w,y+r(3,12),r(4,58),r(.3,2.6),'f9edcd')
def oak(x,y,k):
    def pos(p):return [(x+u*k,y+v*k) for u,v in p]
    def branch(p,size):
        limb(pos(p),[k*t for t in size],'505348','a09464')
    branch([(-3,0),(2,-22),(-3,-54),(1,-83),(-5,-125),(4,-145)],[14,9,7.4,6.8,4,1])
    for i in [-1,1]:
        branch([(-3,-3),(i*15,-1),(i*29,1)],[7,3,.4])
        branch([(0,-66+i*7),(i*28,-79),(i*38,-103),(i*56,-119)],[6,4.5,3,.2])
        branch([(i*28,-79),(i*56,-84),(i*70,-106)],[4,2,.3])
        branch([(0,-94),(i*19,-112),(i*24,-135)],[3.2,2,.3])
    for j,(u,v,s) in enumerate([(46,-105,28),(-46,-98,28),(3,-117,49),(-35,-129,39),(36,-144,39),(0,-155,48)]):
        pal=('3e6351','667f48','a9ac48') if j<3 else ('476c48','7e9544','c0bf57')
        tuft(x+u*k,y+v*k,s*k,pal)
    for i in range(20):
        u=r(-54,54);a=r(1,5)
        oval(x+k*u,y+k*r(-147,-111),a,a*r(.42,.8),choose(['bcb756','86963d','90a64d']))
def cottage(x,y):
    # Sunlit gable between the trunks; a narrow hedge, not the broken rail here.
    shape([(x-49,y),(x-49,y-31),(x+33,y-56),(x+66,y-31),(x+66,y)],'ddbc8d')
    shape([(x+15,y),(x+15,y-32),(x+40,y-53),(x+64,y-32),(x+64,y)],'fff0bf')
    shape([(x-42,y-39),(x-42,y-72),(x-32,y-72),(x-32,y-36)],'906856')
    line([(x-44,y-71),(x-30,y-71)],'684b44',4)
    shape([(x-61,y-30),(x-35,y-62),(x+40,y-62),(x+18,y-29)],'af4938')
    for i in range(125):
        u=r(0,1);v=r(0,1)
        q=x-61+26*v+73*u
        line([(q,y-31-30*v),(q+r(1,6),y-31-30*v)],col(choose(['d37543','d8603f','b34d35']),r(-6,14)))
    line([(x-61,y-30),(x+15,y-30),(x+40,y-63),(x+71,y-29)],'624036',4)
    line([(x-35,y-62),(x+40,y-62),(x+71,y-28)],'f6a35a',2)
    for u in (-45,12,63):line([(x+u,y),(x+u,y-30)],'8f6951',3)
    for u in (-32,-9,47):
        line([(x+u,y-21),(x+u,y-10)],'43504b',9)
        line([(x+u,y-21),(x+u,y-11)],'f0c690',1)
    line([(x+25,y-21),(x+25,y)],'86513b',9)
    oval(x+39,y-37,4,4,'604034')
    for u in range(-83,84,7):
        if 16<u<35:continue
        tuft(x+u,y+5+.00055*u*u,r(7,13),('4c6742','78853c','bbaf4c'))
def vista(terrain_only=False):
    start(3980,1220,7999)
    for y in range(670):line([(0,y),(g.w,y)],mix('67a8be','fff1c7',(y-178)/369))
    for x,y,w in [(770,391,282),(1200,435,188),(1755,411,210),(2030,329,127),(2370,462,221),(2910,350,393)]:
        cloud(x,y,w)
    if terrain_only:
        # Keep the same brush sequence for the ridge and the cottage.
        g.im.paste((0,0,0,0),(0,0,g.w,g.h))
    for j,c in enumerate(['b7c5b5','95b5b0','7a9f99']):
        f=lambda x:477+44*j+49*cos(.007*x+2*j)+20*sin(.014*x)+6*sin(.061*x)+13*sin(.03*x+j)
        mass(f,c)
        for x in range(0,g.w,4):
            v=f(x)
            line([(x,v+3),(x,v-r(1,10))],c,3)
        # Wash from the silhouette down, never across the sky.
        for x in range(g.w):
            top=f(x)
            for t in range(0,126,9):
                line([(x,top+t),(x,top+t+9)],mix(c,'fbe9be',t/198))
    for j,c in enumerate(['91a977','a6b86a','8ca656']):
        f=lambda x:580+j*53+22*cos(.009*x+j)+16*sin(.016*x+3*j)
        mass(f,c)
        for x in range(0,g.w,18):
            y=f(x)
            tuft(x,y,r(11,32),(mix('42675a',c,.45),c,mix('d5d277',c,.46)))
    for j in range(2):
        f=lambda x:616+47*j+15*sin(.003*x+2*j)-42*cos(.0072*(x-1420)+j)
        mass(f,['b7bd69','a1ab55'][j])
        for i in range(1050):
            x=r(1,g.w);y=f(x)+r(2,85)
            oval(x,y,r(4,36),r(.5,3),col(choose(['d4c468','bfc366','a6b152']),r(-3,6)))
    # Eastward from the west rim. The manor is north (left), the bell
    # tower beyond Mirror Lake is south. Keep the only red roof on the spur.
    def tower(x,y,w,h,spire,stone,slate):
        top=y-h
        shape([(x-w,y),(x-w,top),(x+w,top),(x+w,y)],stone)
        shape([(x-w,y),(x-w,top),(x,top),(x,y)],mix(stone,slate,.42))
        shape([(x-w-3,top),(x,top-spire),(x+w+3,top)],slate)
        line([(x,top-spire),(x+w+2,top)],mix(stone,'ffe1ae',.36),2)
        line([(x,top-spire),(x,top-spire-7)],slate,2)
        for a in [-.5,.38]:
            line([(x+a*w,top+5),(x+a*w,top+13)],slate,3)
    for x in range(790,1100,13):
        tuft(x,562+16*sin(x*.026),r(23,39),('718f81','84a28b','a8b389'))
    for x,w,h,spire in [(995,10,66,32),(1026,14,78,46),(1059,9,64,28)]:
        tower(x,585,w,h,spire,'c4bca0','72848a')
    shape([(981,578),(997,541),(1050,541),(1072,566),(1072,589)],'849391')
    line([(989,553),(1061,553)],'c6bfa0',4)
    for x in range(900,1110,11):
        tuft(x,573+9*sin(x*.04),r(16,34),('658579','7e9a77','a3af78'))
    # A bend in the last approach vanishes behind the hazel hedge.
    mass(lambda x:634-45*exp(-((x-1312)/184)**2)+8*sin(x*.019),'afba60')
    for i in range(610):
        x=r(990,1510);y=637-45*exp(-((x-1312)/184)**2)+8*sin(x*.019)+r(0,54)
        oval(x,y,r(1,14),r(.4,1.6),choose(['cacc70','e4d480','a1af52']))
    route=[(1340,597),(1328,606),(1220,615),(1200,623),(1240,634),(1173,652)]
    for a,b in zip(route,route[1:]):line([a,b],'efd58b',6)
    for x,y,k in [(1169,599,.83),(1264,590,1.04),(1398,595,.91)]:
        oval(x+26,y,89,6,'798f49');oak(x,y,k)
    cottage(1313,597)
    for i in range(7):
        x=1441+i*15
        tower(x,605+5*sin(i),8,23+6*cos(i),12,'cbbb92','837b70')
    tower(1476,602,11,64,37,'d4c59f','676d70')
    oval(1476,558,6,6,'edda9f')
    line([(1476,554),(1476,558),(1480,560)],'69695a',1)
    for x in range(1410,1650,9):
        tuft(x,607+8*cos(x*.037),r(12,24),('597868','79955e','a4ac63'))
    for j,pal in enumerate([('51756b','678b71','90a66f'),('3e665e','567c64','839951'),
                            ('335854','446d5d','73904e'),('28494b','355e4e','57784b')]):
        def ridge(x):return 648+j*43+20*sin(x*.016+j*2)+15*cos(x*.008+j)
        mass(ridge,pal[0])
        for x in range(0,g.w,11):
            tuft(x,ridge(x)+r(-7,11),r(11,24)+j*3,pal)
        if j==0:
            # The shore winds behind two wooded points.
            for x in range(1390,1675):
                t=(x-1530)/142
                y=624+11*t*t+3*sin(x*.053)+1.7*cos(x*.12)
                near=661-43*t*t+3*sin(x*.08)
                if near>y:line([(x,y),(x,near)],'83aca2',2)
                if x%9==0:tuft(x,y-4,r(6,14),('54776b','709268','9ca75b'))
            for i in range(62):
                x=r(1460,1587);y=r(633,648)
                oval(x,y,r(3,21),r(.3,1.2),choose(['bcd5ba','f5e7a9','77a7a1']))
            for x in range(1372,1700,7):
                y=663-37*exp(-((x-1390)/60)**2)-37*exp(-((x-1658)/78)**2)+5*cos(x*.06)
                tuft(x,y,r(11,25),('456555','5c8059','8b9e51'))
        if j==1:
            # The broken viaduct is well above the unseen stream bed.
            for x in [997,1059,1121]:
                shape([(x-6,736),(x-4,653),(x+5,653),(x+8,736)],'807f6a')
                line([(x+4,660),(x+7,735)],'bbb285',3)
                if x==1121:break
                for i in range(63):
                    y=699-37*sqrt(max(0,1-((i-31)/31)**2))
                    line([(x+i,653),(x+i,y)],'a59b78')
                    line([(x+i,y-4),(x+i,y)],'6c7161',3)
            line([(963,652),(1136,652)],'d8bf87',5)
            line([(963,656),(1136,656)],'796f56',3)
            for x in range(965,1136,14):line([(x,652),(x,645)],'a29b79',4)
            for x in [934,951,962,978,1146,1159,1163]:
                tuft(x,r(651,677),r(23,33),pal)
            for x in range(982,1151,10):
                tuft(x,715+11*sin(x*.074),r(12,24),pal)
    return paint(None if terrain_only else 'bank',.55,.54)
def drift(fn,start,end,n,depth):
    # Dense ribbons of ivory, bluebell and straw gold separated by grass.
    for i in range(n):
        x=r(start,end);a=r(.5,1.8)*depth
        y=fn(x)+r(2,62)*depth
        if sin(.017*x+y*.035)+sin(x*.033-y*.031)<-.42:continue
        c=choose(['fff0c7','ffd982','e1b854']) if sin(x*.022+y*.01)<.36 else choose(['a9a8ce','c1bee6','e1d5ee'])
        oval(x,y+1,a*1.4,a,'82874f')
        oval(x,y,a*1.2,a,col(c,r(-15,12)))
def banks():
    start(4700,1030,62179)
    # Middle valley. Leave the register under the three oaks open.
    def bank(x,y):
        opening=exp(-((x-1240.)/700.)**6)
        return y+(710+13*cos(.012*x)+7*sin(.026*x)-y)*opening
    for x in [269,410,571,641,2590,2670,2750,3015,3270,3400]:
        g.tree(x,690,r(11,29),'48635c','979960',('39605b','5b794b','929e4b'))
    for j,pal in enumerate([('466354','70905c','9caa56'),('315550','526e51','879348')]):
        f=lambda x:bank(x,567-95*sin(x*.0046+.85+j*.73)+11*cos(.017*x))+40*j
        for x in range(0,g.w,23):tuft(x,f(x),r(23,49),pal)
        mass(f,pal[1])
    for j,c in enumerate(['a4ae53','889345','a7a846']):
        f=lambda x:bank(x,584-89*cos(.0053*x+2*j)-54*cos(.002*x)-76*exp(-((x-2190)/515)**2))+55*j
        mass(f,c)
        for x in range(0,g.w,20):
            y=f(x)
            oval(x,y,r(7,24),r(1,7),col(c,r(-8,12)))
        for _ in range(1300):
            x=r(0,g.w)
            oval(x,f(x)+r(0,67),r(4,42),r(1,5),col(c,r(-16,20)))
        drift(f,1200,3880,6400,1.2+j*.31)
    for x in [1910,2030,2360]:tuft(x,540,67,('375b51','587749','9aa346'))
    paint('field',.83,.39,True)
def tread(x,y,w,h):
    notch=r(-5,3)
    p=[(x-w,y+notch),(x-w*.65,y-7),(x+w*.65,y-6),(x+w,y+2),(x+w-4,y+h),(x-w+3,y+h+3)]
    shape(p,'746350');shape(p[:4],'caba84')
    line(p[:2]+p[2:3],'e2cc98',2)
    line([(x-w+2,y+1),(x+w-4,y+2)],'e0cb99',2)
    for i in range(6):
        u=x+r(-w*.8,w*.8)
        oval(u,y+r(1,h*.8),r(1,7),r(1,2),choose(['6f6650','8b7a62','a48762']))
def path(x):return float(np.interp(x,*zip(*steps)))
def shortcut():
    start(2450,800,11627)
    f=lambda x:560+path(x+13600)
    for x in range(10,g.w,29):
        y=f(x)
        if x<470 or x>1770:tuft(x,y-36,r(49,85),('344f49','5c743d','a2a843'))
        else:tuft(x,y-26,r(18,39),('49654e','748745','b0ac53'))
    for dy,c in [(-24,'bab05e'),(-18,'e7bf74'),(-8,'b29754'),(14,'8e9542'),(36,'677532'),(72,'374c34'),(113,'223736')]:
        mass(lambda x:f(x)+dy+2*sin(.13*x)+3*cos(.041*x),c)
    for i in range(940):
        x=r(220,2210);y=f(x)+r(-11,14)
        oval(x,y,r(2,9),r(.6,2.1),choose(['e0bb80','8f7544','b09a60','ceaa67']))
    for x in [489,532,577,618,666,735,815,1130,1177,1220,1261,1318]:
        tread(x,f(x)-5,r(26,37),r(11,19))
    for i in range(272):
        x=r(0,g.w)
        y=f(x)+r(34,158)
        tuft(x,y,r(10,51),('344c34','62713e','8e9535'))
    # The hillside below the trail falls across the foreground rather than
    # ending in a vertical sprite edge.
    p=np.array(g.im)
    x=np.arange(g.w)
    p[:,:,3]=np.minimum(p[:,:,3],np.clip(np.minimum(x-113,2320-x)*1.5,0,255))
    g.im=Image.fromarray(p)
    paint('steps',.68,.26)
def wood(points,half):
    # Splintered ends, worn to a pale highlight along the upper face.
    for (x,y),(u,v) in zip(points,points[1:]):
        lx,ly=u-x,v-y
        norm=sqrt(lx*lx+ly*ly);dx=ly/norm;dy=-lx/norm
        def p(t,k):return (x+t*lx+dx*k*half,y+t*ly+dy*k*half)
        shape([p(0,-1),p(.93,-.84),p(.99,-.6),p(.97,-.32),p(1.04,.13),p(.98,.72),p(1,1),p(0,1)],'514031')
        shape([p(0,-.54),p(.92,-.66),p(1,.22),p(.958,.77),p(0,.69)],'865436')
        line([p(0,.77),p(.42,.87),p(.99,.91)],'cea065',4)
        for i in range(int(norm*.14)):
            t=r(.01,.85);k=r(-.56,.66)
            line([p(t,k),p(t+r(.04,.13),k+r(-.2,.2))],choose(['996744','61422e','bb864a','643f33']),r(1,3))
def gate():
    start(1790,630,7747)
    # x=13550, y=-500. Frame a low gap centred on 14240.
    for x in range(90,1580,44):
        y=500+path(13550+x)
        if 502<x<905:continue
        tuft(x,y-7,r(19,58),('314834','4e6839','959339'))
    for a,b in [((145,394),(452,346)),((174,449),(462,403)),((453,346),(567,383)),
                ((465,401),(657,427)),((1003,235),(826,332)),((997,310),(751,403)),
                ((1003,242),(1310,169)),((996,311),(1305,223)),((1304,169),(1514,142))]:
        wood([a,b],11)
    for x,y,u,v in [(183,493,132,332),(473,460,437,274),(767,427,793,360),(986,349,1016,195),(1305,264,1281,125)]:
        wood([(x,y),(u,v)],18)
        for h in (.38,.76):
            a=x+h*(u-x);b=y+h*(v-y)
            oval(a,b,4.4,4.2,'422d29');oval(a-1,b-1,2.6,2.4,'baa67e')
        for i in range(42):
            q=x+r(-29,29);v2=y+r(-3,8)
            # Advance the old stream; the subsequent posts and their bolts must stay identical.
            r(-24,21);r(19,62);r(2,7);choose(['9f9c39','68843c','4e702e','a9ab44'])
        patch=random.Random(719+x)
        for j in range(patch.randint(3,6)):
            dx=patch.uniform(-36,37)
            py=y+patch.uniform(-10,14)+.19*abs(dx)
            rooted_grass(g.im,g.d,x+dx,py,patch.uniform(9,25),patch.uniform(6,14),
                         patch,(127,139,69),patch.randint(3,6))
    for x,y,n in [(1017,222,92),(1284,153,53),(405,351,74),(1187,198,89),(977,277,64)]:
        line([(x,y),(x-11,y+n*.48),(x+4,y+n)],'424b22',3)
        for j in range(0,n,6):
            a=x-9*sin(pi*j/n);b=y+j;v=(-1)**(j//6)*r(7,21)
            shape([(a,b),(a+v*.86,b+2),(a+v,b+10),(a+4,b+13)],choose(['527331','878e35','75933a','a4a93b']))
    paint('rail',.53,.27)

def grass():
    start(3650,820,86334)
    # Large sunlit islands, then a cooler interval, and smaller pools near the trees.
    for i in range(3):
        f=lambda x:496+50*i+48*cos(x*.0036+1.3*i)+31*sin(.005*x)-54*cos(.0022*x-i)
        c=['909949','9b9c46','727f3d'][i]
        for x in range(0,g.w,15):oval(x,f(x),r(9,27),r(2,9),col(c,r(-12,10)))
        mass(f,c)
        for _ in range(1170):
            x=r(0,g.w);y=f(x)+r(1,101)
            oval(x,y,r(6,33),r(1,6),col(c,r(-18,20)))
        drift(f,0,g.w,8700,1.63+i*.42)
    for x in [175,342,548,2200,2360,2936,3250,3430]:
        tuft(x,r(476,552),r(77,124),('355443','526841','9a9d44'))
    p=np.array(g.im)
    x=np.arange(g.w)
    p[:,:,3]=np.minimum(p[:,:,3],np.clip(np.minimum(x,3649-x)*1.12,0,255))
    g.im=Image.fromarray(p)
    paint('drift',.66,.31,True)
def mouth():
    start(1230,1540,817)
    # A solid knoll behind the roots follows the same parallax as the trees.
    def brow(x):
        return 1160+path(x+15190)-12+6*sin(x*.038)+4*sin(x*.081)
    for dy,c in [(0,'667541'),(36,'738346'),(73,'82914d'),(109,'8c974b')]:
        mass(lambda x:brow(x)+dy+9*sin(x*.017+dy),c)
    state=random.getstate()
    for _ in range(1400):
        x=r(0,g.w);y=brow(x)+r(5,200)
        oval(x,y,r(1,16),r(.6,3),col('88904b',r(-22,16)))
    random.setstate(state)
    for x in [144,269,412,481,863,957]:
        y=1160+path(x+15190)
        g.tree(x,y,r(24,57),'304740','747552',('365844','547143','879442'))
        for dx in range(-68,64,25):
            tuft(x+dx,y+r(-3,17),r(15,33),('314c37','52683e','7f9046'))
    for i in range(78):
        x=r(-20,1250)
        y=965+127*sin(.004*x)+r(-53,48)
        tuft(x,y,r(36,98),('293f3c','445c37','858c36'))
    for x in range(-48,1300,51):
        tuft(x,brow(x)+r(-22,4),r(38,92),('384d37','5c703c','939b44'))
    p=np.array(g.im)
    x=np.arange(g.w)
    p[:,:,3]=np.minimum(p[:,:,3],np.clip(np.minimum(x,1229-x)*2.5,0,255))
    g.im=Image.fromarray(p)
    paint('copse',.85,.31)
if __name__=='__main__':
    from argparse import ArgumentParser
    parser=ArgumentParser(description=__doc__)
    parser.add_argument('--verge-only',action='store_true',
                        help='Repaint the lane shoulder and fence vegetation; no profiles.')
    parser.add_argument('--output',type=Path,default=art)
    parser.add_argument('--vista-only',action='store_true')
    parser.add_argument('--copse-only',action='store_true')
    opts=parser.parse_args()
    art=opts.output
    art.mkdir(parents=True,exist_ok=True)
    if opts.copse_only:
        mouth()
        raise SystemExit
    if opts.vista_only:
        vista()
        banks()
        raise SystemExit
    if opts.verge_only:
        road.surface(road.road,9820,4080,-280,'hollow_lane',False,art)
        road.rng.seed(1107)
    else:
        write_profiles()
    road.surface(road.road[-2:]+lane,13300,3900,-280,'fork_lane0',False,art)
    road.surface(lane,16850,3910,-280,'fork_lane1',False,art)
    gate()
    if not opts.verge_only:
        vista()
        banks()
        shortcut()
        grass()
        mouth()
