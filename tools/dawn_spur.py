"""Paint the separate small-route rock rib and matching seam; no old field assets."""
from math import sin, cos, exp, pi
import numpy as np
from PIL import Image
from pathlib import Path
import dawn_grove as g
from dawn_grove import tuft, shape, line, limb, oval, mix, col, noise, r, choose
import random

dst=Path(__file__).resolve().parents[1]/"godot_project/opening/art"
def start(w,h,seed):
    g.w,g.h=w,h
    g.K=1
    g.rng=np.random.default_rng(seed)
    random.seed(seed)
    g.im=Image.new("RGBA",(w,h))
    g.d=__import__("PIL.ImageDraw",fromlist=["Draw"]).Draw(g.im)

def save(name):
    y,x=np.ogrid[:g.h,:g.w]
    p=np.asarray(g.im)[(y+noise(8)*.89+noise(2)*.37).round().astype("int32").clip(0,g.h-1),
                      (x+noise(9)*.96+noise(3)*.49).round().astype("int32").clip(0,g.w-1)].astype("float32")
    n=3.8*noise(34)+2.6*noise(9)+1.5*noise(3)+1.8*noise(1)
    p[:,:,:3]+=n[:,:,None]
    Image.fromarray(p.clip(0,255).astype("uint8")).save(dst/("spur_"+name+".png"),compress_level=3)
    print(name,flush=True)

def stony(poly,dark,light):
    shape(poly,dark)
    ys=[p[1] for p in poly];xs=[p[0] for p in poly]
    # Shared bedding planes with moss tucked only into the downward-facing cracks.
    limits=Image.new("1",(g.w,g.h))
    from PIL import ImageDraw
    ImageDraw.Draw(limits).polygon(poly,1)
    y0,y1=int(min(ys)),int(max(ys))
    x0,x1=int(min(xs)),int(max(xs))
    for y in range(y0+9,y1,22):
        left=x0+int(r(-16,30));right=x1-int(r(-16,21))
        for i in range(12):
            x=r(left,right);z=y-.13*(x-x0)+r(-8,8)
            if x<0 or x>=g.w or z<0 or z>=g.h or not limits.getpixel((int(x),int(z))):continue
            oval(x,z,r(5,17),r(1,4),col(choose([dark,light]),r(-15,13)))
        pts=[(x,y-.18*(x-x0)+8*sin(x*.043)) for x in range(left,right,6)]
        valid=[p for p in pts if 0<=p[0]<g.w and 0<=p[1]<g.h and limits.getpixel((int(p[0]),int(p[1])))]
        if len(valid)>2:line(valid,light,2)

def shoulder():
    # The outer heel of the hill; opens at the low left edge and climbs into
    # layered rock and fern above the short track.
    start(1800,770,68313)
    rim=[(0,582),(67,561),(170,536),(237,478),(279,437),(346,406),(425,321),
         (521,308),(592,255),(680,196),(764,186),(834,147),(938,117),(1043,130),
         (1110,154),(1228,129),(1343,194),(1433,248),(1556,281),(1668,383),(1800,401)]
    shape(rim+[(1800,770),(0,770)],"53674c")
    for i,(x,y) in enumerate(rim[2:-1]):
        tuft(x,y+31,r(37,110),("52684b","7a8d51","b2ab55"))
    rng=range(14)
    for j in rng:
        x=311+j*102+r(-30,30)
        y=float(np.interp(x,*zip(*rim)))+r(79,163)
        w=r(83,126);h=r(73,139)
        stony([(x-w,y+32),(x-w*.53,y-h*.53),(x+w*.31,y-h*.79),(x+w,y-h*.31),
               (x+w*.83,y+49),(x-w*.48,y+65)],
              choose(["45564c","5c6247","5b6651","59614b"]),choose(["79866d","929075","a09b74"]))
    for _ in range(138):
        x=r(20,1780);y=float(np.interp(x,*zip(*rim)))+r(26,198)
        tuft(x,y,r(20,58),("485c45","687d45","8e9549"))
    p=np.array(g.im)
    p[:,:,3]=np.minimum(p[:,:,3],np.clip(np.minimum(np.arange(g.w)*4.,(g.w-1-np.arange(g.w))*.9),0,255))
    g.im=Image.fromarray(p)
    save("shoulder")

def trail():
    # Exact scenic anchor of fork_profile.STAIRS. Only this band feathers
    # forward into the old rock face. The previous dawn_fork.py is untouched.
    start(2390,635,48716)
    xs=np.arange(g.w)
    xx=13480+xs
    pts=[[13840,3],[14145,-65],[14470,-155],[14610,-155],[14980,-242],[15220,-274],[15620,-274],[15880,-335]]
    floor=np.interp(xx,*zip(*pts))+450
    def f(x):return float(floor[max(0,min(g.w-1,round(x)))])
    for h,c in [(-35,"8c9a56"),(-23,"b6ac6f"),(-11,"c3ab70"),(12,"9a825a"),(26,"837752"),
                (40,"64704a"),(60,"545540"),(82,"424840"),(113,"3b473a"),(160,"435040")]:
        shape([(x,f(x)+h+4*sin(x*.023)+2*cos(x*.123)) for x in range(0,g.w+4,4)]+[(g.w,635),(0,635)],c)
    for x in range(52,2370,8):
        y=f(x)+r(-27,24)
        oval(x,y,r(2,9),r(.6,2.2),choose(["d2b784","664f37","ae9763","877148"]))
    key=[(634,21),(695,26),(762,31),(816,38),(869,43),(946,53),(1050,44),(1217,58),
         (1299,45),(1346,32),(1450,42),(1533,49),(1581,42),(1633,33),(1733,45),(1807,56),
         (1932,51),(2007,43),(2154,52),(2243,40)]
    for x,w in key:
        y=f(x)+r(-8,7)
        h=r(7,15)
        p=[(x-w,y+1),(x-w*.83,y-8),(x+w*.52,y-11),(x+w,y-3),(x+w*.92,y+h),(x-w*.72,y+h+2)]
        shape(p,"655445");shape(p[:4],"c4b087");line(p[1:3],"e6cea0",2)
        line([p[0],p[3]],"a28d68",2)
    for i in range(155):
        x=r(90,2340);y=f(x)+r(38,155)
        if i%2:stony([(x-31,y-4),(x-18,y-15),(x+17,y-18),(x+44,y+3),(x+21,y+19),(x-27,y+14)],"565641","837d5b")
        else:tuft(x,y,r(8,36),("344f42","65743d","9b9f57"))
    p=np.array(g.im)
    yy=np.arange(g.h)[:,None]-floor[None,:]
    fade=np.minimum(np.clip((171.-yy)*3,0,255),np.clip(np.minimum(xs-540.,g.w-1-xs)*1.14,0,255))
    p[:,:,3]=np.minimum(p[:,:,3],fade)
    g.im=Image.fromarray(p)
    save("tread")

def gate():
    start(596,788,66173)
    # A double-backed root with an unmistakable heartstone and five layers
    # of weathered slate. Both rooms show the same contour on either side.
    poly=[(6,748),(45,729),(102,676),(106,548),(170,467),(152,357),(200,271),(245,231),
          (342,247),(377,184),(443,191),(460,235),(510,260),(526,330),(576,377),(561,507),
          (541,575),(574,631),(554,703),(473,740),(438,765),(6,774)]
    stony(poly,"344039","526158")
    for j,(x,y,w,h) in enumerate([(151,670,69,63),(190,592,79,102),(276,522,119,103),
                                     (277,381,94,98),(398,322,121,128),(425,466,137,127),
                                     (435,616,100,105),(459,704,103,62)]):
        p=[(x-w,y+h*.39),(x-w*.8,y-h*.4),(x-w*.33,y-h),(x+w*.39,y-h*.81),
           (x+w,y-h*.22),(x+w*.69,y+h*.6),(x-14,y+h)]
        stony(p,choose(["43584a","414b41","4f6056","526354"]),choose(["5e7565","839383","7d8467"]))
        line([p[1],p[2],p[3]],choose(["788a64","75876a","a1ad7a"]),3)
    assert g.d
    # Hook-shaped exposed tree root across the shoulder.
    limb([(586,71),(548,207),(523,323),(455,406),(355,442),(299,481),(296,563),
          (250,630),(169,652),(97,705),(28,734)],
         [70,55,43,38,31,27,22,17,12,7,1],"554b37","ad8d5e")
    for j in range(20):
        x=r(169,544);y=r(295,734)
        if exp(-((x-333)/168)**2)>.54:tuft(x,y,r(12,38),("3f5b42","758852","b0af60"))
    for x,y,s in [(78,739,30),(135,728,34),(254,764,23),(469,748,38),(518,701,42)]:tuft(x,y,s,("3a5146","68794f","939b4c"))
    save("root")

if __name__=="__main__":
    shoulder()
    trail()
    gate()
