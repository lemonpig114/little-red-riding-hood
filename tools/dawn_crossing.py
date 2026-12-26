"""Upper wagon bridge, seen looking downstream. py tools/dawn_crossing.py"""
from dawn_fork import *
import dawn_hollow as road

def sunset():
    start(3200,1320,816)
    for y in range(g.h):
        c=mix('635a80','f6a175',(y-40)/445) if y<485 else mix('f6a175','fff0b4',(y-485)/226)
        line([(0,y),(3200,y)],c)
    for i in range(75):
        x=r(0,3200);y=r(270,543);w=r(24,236)
        for j in range(11):
            oval(x+r(-w,w),y+r(-8,8),r(10,108),r(.6,8),'f7bf91' if y>400 else 'd58e85')
    for a in range(239,48,-1):
        oval(1500,536,a,a,(255,236,160,int(185*(1-a/240)**2)))
    sky=Image.new('RGBA',g.im.size)
    for y in range(g.h):
        c=mix('635a80','f6a175',(y-40)/445) if y<485 else mix('f6a175','fff0b4',(y-485)/226)
        ImageDraw.Draw(sky).line([(0,y),(3200,y)],c)
    g.im=Image.alpha_composite(sky,g.im)
    g.d=ImageDraw.Draw(g.im)
    oval(1500,536,49,49,'fffbd5')
    for j,c in enumerate(['ecaa83','cf8c79','a97774','795d69','544659']):
        def bank(x):
            return 650+j*74-min(240,abs(x-1510)*(.28+.067*j))+39*sin(x*.011+j)+17*cos(x*.023-j)
        mass(bank,c)
        for x in range(0,3200,5):
            y=bank(x);a=r(3,9+j*4)
            oval(x,y,a,a*1.3,c)
            if j>1 and r(0,1)<.31:
                shape([(x-9,y),(x,y-r(17,58)),(x+9,y)],c)
    # Broad pasture above the gorge. A stream meanders through the hay.
    for j,c in enumerate(['978153','877640','60613e']):
        def crest(x):return 681+j*44+22*sin(x*.009+j)-.054*abs(x-1510)
        mass(crest,c)
        for i in range(1450):
            x=r(0,3200);y=crest(x)+r(0,68)
            oval(x,y,r(1,11),r(.3,1.8),choose(['d7a653','6f6741','a99648']))
        for x in range(0,3200,11):
            if abs(x-1580)>260 and sin(.017*x+j)>.2:
                oval(x,crest(x),r(9,21),r(8,28),mix(c,'373440',.3))
    for y in range(654,1320):
        w=2+(y-654)**1.35*.124
        x=1580+100*sin(y*.051)*max(0,1-(y-654)/143)
        line([(x-w,y),(x+w,y)],mix('ffdf98','976872',(y-654)/170))
        if r(0,1)<.32:line([(x+r(-w,0),y),(x+r(0,w),y)],'ffc887')
    for i in range(11):
        x=1610+i*22;y=490-4*i+abs(i-6)*8+r(-7,7)
        line([(x-8,y-4),(x,y),(x+7,y-5)],'734551',2)
    paint('afterglow',.87,.55)

def crossing():
    start(2400,1120,719)
    # Low segmental arch spanning the shallow channel.
    for y in range(210,1120):
        line([(0,y),(2400,y)],mix('6b4852','394354',(y-450)/520))
    for i in range(1760):
        x=r(0,2400);y=r(465,1120)
        oval(x,y,r(3,67),r(.5,2.5),mix('644c57','d9a279',r(0,.6) if abs(x-1140)<220 else r(0,.23)))
    for y in range(350,558,42):
        for x in range(-100+(y//42%2)*52,2400,104):
            shape([(x,y),(x+100,y),(x+100,y+38),(x,y+38)],col('74534a',r(-16,10)))
    def arch(a,b):return (1270+(473+b)*cos(a),568-(149+b)*sin(a))
    for i in range(33):
        a=i*pi/33;b=a+.092
        shape([arch(a,0),arch(a,54),arch(b,54),arch(b,0)],col('916955',r(-19,9)))
        line([arch(a,1),arch(b,1)],'d9a378',4)
    shape([arch(i*pi/92,0) for i in range(93)],'3c3037')
    for y in range(528,605):
        line([(780,y),(1750,y)],mix('49343d','6b4852',(y-528)/77))
        for i in range(3):
            x=r(805,1725)
            oval(x,y,r(2,46),.8,choose(['926458','705453','563d42']))
    for y,c in [(230,'5d4442'),(246,'ab7458'),(263,'d79262'),(310,'ab7053'),(334,'503641'),(347,'795052')]:
        line([(0,y),(2400,y)],c,52 if y==263 else 25)
    for x in range(0,2400,96):
        line([(x,251),(x-17,327)],'965b47',3)
        line([(x+4,251),(x-13,327)],'d79365',3)
        line([(x-10,340),(x+83,340)],'d28c63',4)
    for i in range(2400):
        x=r(0,2400);y=r(249,332)
        oval(x,y,r(.5,6),r(.4,1.8),choose(['e6ac71','a4644c','ce8052']))
    for x in range(560,2010,160):
        for u in range(0,160 if x<2000 else 1,40):
            line([(x+u,130),(x+u,242)],'422b36',11)
            line([(x+u+5,130),(x+u+5,231)],'845046',3)
        shape([(x-13,105),(x+13,105),(x+13,246),(x-13,246)],'482f36')
        line([(x-17,105),(x+17,105)],'f1ad6e',6)
        line([(x+10,110),(x+10,227)],'95584a',6)
    for y in [134,212]:
        line([(544,y),(2020,y)],'402837',16)
        line([(544,y-8),(2020,y-8)],'efaa68',4)
    for x in [560,2000]:
        line([(x,243),(x,45)],'382634',17)
        shape([(x-30,52),(x-23,2),(x+23,2),(x+30,52)],'382634')
        shape([(x-18,42),(x-13,9),(x+13,9),(x+18,42)],'ffda83')
        line([(x,4),(x,46)],'794239',4)
    paint('span',.44,.3)
    start(2400,1080,815)
    for x,sign in [(734,-1),(1825,1)]:
        # Sloping reed beds run down to water height on both sides.
        for y in range(316,1080):
            u=x+sign*(max(0,y-540)*.77+sin(y*.032)*21+max(0,535-y)*1.32)
            line([(u,y),(x+sign*1050,y)],mix('887136','24242c',(y-319)/294))
            for j in range(4):
                a=u+sign*r(0,600)
                oval(a,y,r(5,35),r(1,5),col(mix('967f37','29232b',(y-324)/258),r(-15,15)))
        for i in range(64):
            y=r(530,910);a=x+sign*((y-540)*.77+r(-49,143))
            w=r(15,65)
            oval(a,y,w,.42*w,'342832')
            oval(a,y-w*.18,w*.89,w*.31,'604747')
            line([(a-w*.7,y-w*.30),(a+w*.35,y-w*.47)],'ac7960',3)
        for i in range(150):
            y=r(335,809);u=x+sign*(max(0,y-540)*.77+max(0,510-y)*1.32+r(0,438))
            for j in range(6):
                a=u+r(-30,30);b=y-r(14,76)
                shape([(u-4,y),(u+4,y),(a,b)],choose(['544627','66632a','383827','888137','aaa045']))
                if j==1 and i%4==0:line([(a,b),(a+4,b-23)],'542c25',6)
    # Fade only within the overlap with the two existing lane shoulders.
    y,x=np.ogrid[:g.h,:g.w]
    edge=np.minimum(x/290.,(2399-x)/180.)
    t=np.clip(edge+.22*np.sin(edge*3.14159)*np.clip(noise(28),-1,1)*np.clip(1-edge,0,1),0.,1.)
    alpha=np.asarray(g.im.getchannel('A'))*t*t*(3-2*t)
    g.im.putalpha(Image.fromarray(alpha.astype('uint8')))
    paint('abutments',.8,.35)
    road.surface([[22600,14],[22900,14],[23350,92],[23700,101],[24100,60],[25500,60]],22600,2900,-280,'east_lane',False,art)

if __name__=='__main__':
    sunset()
    crossing()
