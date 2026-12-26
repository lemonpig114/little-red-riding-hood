"""Paint the three entrance-only plates; keep legacy grove0..2 for the return forest.

The x values in this source share the older grove's painting coordinates.
A 192 px extension lets silhouettes begin below the left bank, never at
a visible sheet boundary. The last pixels match the mature grove exactly;
its untouched right side is drawn from the old atlas, not another texture.
"""
from pathlib import Path
from math import cos, exp, pi, sin, sqrt, tau
import argparse
import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT/"godot_project/opening/art"
QA = ROOT/"exports/dawn/grove_transition"
LEFT = -192
SEAM = 1680
W,H=SEAM-LEFT,1130
cli=argparse.ArgumentParser(description=__doc__)
cli.add_argument("--outline",action="store_true",help="Flat spatial model, for the first camera check")
cli.add_argument("--output",type=Path,default=ART)
args=cli.parse_args()
args.output.mkdir(parents=True,exist_ok=True)
r=random.Random()
pencils=np.random.default_rng(60421)
image=None
draw=None
plane=0


def rgb(code):
    return tuple(bytes.fromhex(code)) if isinstance(code,str) else tuple(code)


def tone(color, amount=0):
    return tuple(int(min(255,max(0,x+amount))) for x in rgb(color))


def blend(a,b,t):
    return tuple(int(x+(y-x)*t) for x,y in zip(rgb(a),rgb(b)))


def init(index):
    global image,draw,plane
    plane=index
    r.seed(730+index*13)
    image=Image.new("RGBA",(W,H))
    draw=ImageDraw.Draw(image)


def shape(points,color):
    draw.polygon([(x-LEFT,y) for x,y in points],fill=rgb(color))


def dot(x,y,rx,ry,color):
    draw.ellipse((x-LEFT-rx,y-ry,x-LEFT+rx,y+ry),fill=rgb(color))


def dab(x,y,w,h,c,angle=0):
    """Four- or six-sided dry guache tip, not a repeating round speck."""
    pts=[]
    for i in range(6):
        a=i*tau/6
        dx=w*cos(a)*r.uniform(.78,1.13)
        dy=h*sin(a)*r.uniform(.74,1.15)
        pts.append((x+dx*cos(angle)-dy*sin(angle),y+dx*sin(angle)+dy*cos(angle)))
    shape(pts,c)


def ridge(coords,rag=0):
    xs,ys=zip(*coords)
    def top(x):
        return float(np.interp(x,xs,ys))+rag*(sin(x*.058)+.38*cos(x*.17)+.19*sin(x*.39))
    return top


def mass(top,color,x0=-183,x1=SEAM):
    shape([(x,top(x)) for x in range(x0,x1+3,3)]+[(x1,H),(x0,H)],color)


def brush(x,y,rx,ry,palette,age=1.,base=True,lod=1.):
    dark,mid,light=palette
    if age<1.:
        dark,mid,light=(blend(c,"abb38d",1-age) for c in (dark,mid,light))
    if base:
        pts=[]
        for i in range(27):
            a=i*tau/27
            wiggle=1+.10*sin(7*a+x*.023)+.085*cos(11*a+y*.052)+r.uniform(-.06,.08)
            pts.append((x+rx*cos(a)*wiggle,y+ry*sin(a)*wiggle))
        shape(pts,dark)
    if args.outline:
        return
    count=max(7,int(rx*.58*lod))
    for i in range(count):
        a=r.uniform(0,tau)
        radius=sqrt(r.random())
        u,v=cos(a)*radius,sin(a)*radius
        size=r.uniform(.024,.14)*rx+1.65
        val=min(1,max(0,(.21-u*.19-v*.59)+r.uniform(-.22,.29)))
        target=blend(mid,light,val) if v<.09 else blend(dark,mid,.48+val*.36)
        dab(x+rx*.93*u,y+ry*.87*v,size,size*r.uniform(.38,.77),tone(target,r.uniform(-5,5)),r.uniform(-.65,.55))
    # Many smaller broken edges around only the lit shoulder.
    if plane>0:
        for i in range(max(3,int(rx*.23*lod))):
            a=r.uniform(pi*.79,pi*1.84)
            leng=r.uniform(.84,1.05)
            u,v=cos(a)*leng,sin(a)*leng
            size=r.uniform(1.3,4.1) if plane==1 else r.uniform(1.7,6.6)
            dab(x+rx*u,y+ry*v,size,size*.55,tone(light,r.uniform(-14,4)),r.uniform(-.9,.9))


def limb(nodes,widths,shade,lit):
    def stroke(lo,hi,color):
        left=[]
        right=[]
        for i,(x,y) in enumerate(nodes):
            a,b=nodes[max(0,i-1)]
            c,d=nodes[min(len(nodes)-1,i+1)]
            k=widths[i]/max(1,math.hypot(c-a,d-b))
            left.append((x+(d-b)*k*lo,y-(c-a)*k*lo))
            right.append((x+(d-b)*k*hi,y-(c-a)*k*hi))
        shape(left+right[::-1],color)
    stroke(-1,1,shade)
    if not args.outline:
        stroke(-.98,.52,blend(shade,lit,.23))
        stroke(.21,1,blend(shade,lit,.65))
        stroke(.72,1,lit)


def tree(x,y,height,width,lean,wood,leaves,crown=1.,birch=False):
    steps=[(x,y),(x+lean*.09-2,y-height*.14),(x+lean*.21+1,y-height*.34),
           (x+lean*.43-2,y-height*.56),(x+lean*.73-1,y-height*.79),(x+lean,y-height)]
    limb(steps,[width*1.48,width*.93,width*.80,width*.57,width*.35,width*.08],*wood)
    for j,(i,dx,dy) in enumerate([(2,-.16,.24),(3,.24,.21),(4,-.20,.18),(4,.18,.19)]):
        a,b=steps[i]
        size=width*(.57 if j<2 else .39)
        tx=a+height*dx*r.uniform(.80,1.07)
        ty=b-height*dy*r.uniform(.82,1.12)
        limb([(a,b),(a+(tx-a)*.43,b+(ty-b)*.26),(tx,ty)], [size,size*.52,.45],*wood)
        if j==0 and height>250:
            limb([(a+(tx-a)*.43,b+(ty-b)*.26),(tx-height*.02,ty-height*.045),(tx-height*.045,ty-height*.10)],
                 [size*.35,size*.20,.26],*wood)
        rx=height*r.uniform(.108,.178)*crown
        brush(tx,ty,rx,rx*r.uniform(.54,.68),leaves,lod=.70)
    tx,ty=steps[-1]
    radius=height*.18*crown
    brush(tx-height*.033,ty+height*.025,radius,radius*.67,leaves)
    if birch and not args.outline:
        for i in range(int(height*.47)):
            t=r.uniform(.04,.82)
            x2=x+lean*(t**1.37)+r.uniform(-.65,.70)*width*(1-t*.54)
            y2=y-height*t
            w=r.uniform(.8,4.7)*min(1.4,width/11)
            c=tone(wood[0],r.uniform(-11,8))
            dab(x2,y2,w,r.uniform(.42,1.28),c,r.uniform(-.23,.18))
        for i in range(5):
            t=r.uniform(.04,.55)
            x2=x+lean*(t**1.45)
            y2=y-height*t
            shape([(x2-width*.65,y2),(x2-width*.11,y2-1),(x2+width*.27,y2+1),
                   (x2+width*.21,y2+2),(x2-width*.55,y2+1)],wood[0])


def strata(top, colors, widths):
    for i,(c,w) in enumerate(zip(colors,widths)):
        mass(lambda x:top(x)+w+sin(x*.014+i)*11+sin(x*.027+.8*i)*4,c)


def floor_paint(top,colors,density,spread,lo,hi):
    if args.outline:
        return
    for i in range(density):
        x=r.uniform(lo,hi)
        y=top(x)+r.uniform(3,spread)
        wide=r.uniform(4,34)*(1+(y-top(x))*.0025)
        dab(x,y,wide,r.uniform(.55,3.9),tone(r.choice(colors),r.uniform(-4,4)),r.uniform(-.16,.16))
    for i in range(int(density*.51)):
        x=r.uniform(lo,hi)
        y=top(x)+r.uniform(3,spread*.83)
        a=r.uniform(2,9)
        s=r.uniform(-.65,.99)
        shape([(x-a*.38,y),(x+a*.25,y+.4),(x+s*a,y-a*.55)],tone(r.choice(colors),r.uniform(-5,6)))


def root_shadow(x,y,rx,ry,dark,lit):
    if args.outline:
        return
    # Grain and pigment changes end along a believable sloping toe rather
    # than a large translucent cast-shadow card.
    for j in range(6):
        dx=rx*j*.146
        yy=y+ry*.32*j
        radius=rx*(.33-.032*j)
        dab(x+dx,yy,radius,ry*(.73-.072*j),blend(dark,lit,j*.11),.21)


def bake(index):
    src=np.asarray(image,dtype=np.float32)
    a=src[:,:,3]
    if not args.outline:
        # Brush tooth at an image-pixel scale. RGB noise never multiplies
        # translucency; the painted shapes alone determine coverage.
        yy,xx=np.ogrid[:H,:W]
        def noise(scale):
            x=pencils.standard_normal((H//scale+1,W//scale+1),dtype=np.float32)
            return np.asarray(Image.fromarray(x).resize((W,H),Image.Resampling.BICUBIC))
        i=(xx+1.17*noise(11)+.55*noise(2)).round().astype(np.int32).clip(0,W-1)
        j=(yy+.85*noise(6)+.53*noise(2)).round().astype(np.int32).clip(0,H-1)
        src=src[j,i]
        a=src[:,:,3]
        washy=(1.05*noise(29)+1.56*noise(9)+.92*noise(3)+1.45*noise(1))
        # Warm reflected light follows the facing banks, not the frame.
        # Keep the far gap quieter (lower contrast) behind the wolf.
        x=xx+LEFT
        warmth=np.zeros((H,W),np.float32)
        pools=[
            [(484,526,193,113,.51),(1003,492,206,136,.66),(1337,403,134,142,.36)],
            [(266,649,169,77,.72),(551,571,130,91,.54),(976,563,219,136,.49)],
            [(148,633,95,60,.55),(398,670,132,72,.72),(741,627,107,81,.52),(1133,660,118,74,.44)],
        ][index]
        for px,py,dx,dy,power in pools:
            warmth+=power*np.exp(-((x-px)/dx)**2-((yy-py)/dy)**2)
        for k,warm in enumerate((17,13,6)):
            src[:,:,k]+=warmth*warm
        for k,factor in enumerate((1,.94,.83)):
            src[:,:,k]+=factor*washy
        src=src.clip(0,255).astype(np.uint8)
        pic=Image.fromarray(src).convert("RGBa").filter(ImageFilter.GaussianBlur([.62,.48,.33][index])).convert("RGBA")
    else:
        pic=image.convert("RGBa").filter(ImageFilter.GaussianBlur(.53)).convert("RGBA")
    # This narrow joint is already deep in the forest, beyond the wolf.
    # Premultiplied interpolation here joins like foliage/earth to like;
    # there is no screen-space veil or transparency over the pasture.
    x0=[1420,1490,1510][index]
    a=pic.crop((x0-LEFT,0,W,H)).convert("RGBa")
    old=Image.open(ART/("grove%d.png"%index)).convert("RGBA").crop((x0,0,SEAM,H)).convert("RGBa")
    n=np.asarray(a,dtype=np.float32)
    prev=np.asarray(old,dtype=np.float32)
    v=np.clip((np.arange(SEAM-x0,dtype=np.float32)-4)/(SEAM-x0-12),0,1)
    t=(v*v*(3-2*v))[None,:,None]
    joint=np.uint8(np.round(n*(1-t)+prev*t))
    pic.paste(Image.fromarray(joint,mode="RGBa").convert("RGBA"),(x0-LEFT,0))
    # Make the atlas overlap identical down to the stored RGB edge pixels.
    old_edge=Image.open(ART/("grove%d.png"%index)).convert("RGBA").crop((SEAM-7,0,SEAM,H))
    pic.paste(old_edge,(W-7,0))
    pic.save(args.output/("grove_entry%d.png"%index),compress_level=5)
    print("entry",index,pic.size,"outline" if args.outline else "paint")


def far_crest():
    init(0)
    line=ridge([(-190,902),(-100,823),(10,784),(100,752),(180,733),(240,715),
                (305,675),(384,594),(451,548),(545,484),(648,447),(737,394),
                (834,379),(927,411),(1017,402),(1126,373),(1238,344),(1370,365),
                (1466,379),(1552,411),(SEAM,388)],4.1)
    mass(line,"a8b58e" if not args.outline else "9bb697")
    if not args.outline:
        strata(line,["9fae86","a5b487","9baf87","9aa985"],[15,36,66,104])
        floor_paint(line,["a7b58b","acb98e","94a684","adb68b"],325,132,-35,SEAM)
    for x in [195,263,315,365,447,484,557,611,665,748,808,842,887,973,1037,1134,1178,1258,1323,1412,1493,1551]:
        h=r.uniform(14,39) if x<350 else r.uniform(28,64)
        if 870<x<1100:
            h*=.49
        tx=x+r.uniform(-15,12)
        yy=line(tx)+r.uniform(4,15)
        brush(tx,yy-h*.35,h*r.uniform(.48,.73),h*r.uniform(.47,.71),
                ("8caa86","98b18a","b4bd92"),age=.91,lod=.6)
    # The little bridge between the canopy and the pasture removes the
    # last red roof from view at the wolf reveal. Leave gaps under it.
    for x,h,lean in [(372,58,-6),(416,76,8)]:
        tree(x,line(x)+20,h,4.6,lean,("859982","9caa89"),
             ("697f56","839854","a7b66b"),1.18)
    brush(378,line(378)+4,23,17,("6c8055","819450","a9b661"),lod=.65)
    state=r.getstate()
    for x in range(308,469,11):
        brush(x,line(x)+10,18,15,("71855d","8b9b59","acb96f"),lod=.55)
    r.setstate(state)
    # Frame the sky above the wolf without introducing a dark stem into
    # the patch of open shade behind its nose and ears.
    for x,h,lean in [(813,116,-11),(867,100,16),(1118,118,-6),(1157,139,17)]:
        tree(x,line(x)+14,h,3.2,lean,("8eaa8b","a7b996"),
             ("92ad86","a1b28c","b3bd96"),1.03)
    if not args.outline:
        # Breezy far trees spaced along the curve, not a sawtooth silhouette.
        for x in [535,567,646,676,749,787,1220,1283,1355,1485,1556]:
            y=line(x)+r.uniform(12,23)
            height=r.uniform(50,108)
            tree(x,y,height,r.uniform(1.7,3.1),r.uniform(-9,10),
                 ("8ca18a","a5b29a"),("88a686","98ae89","b0b894"),crown=.94)
        # Open shade behind the wolf is a quiet, diffuse clearing. This
        # gentle stroke shapes a hill side, not a back-light on the sprite.
        for i in range(90):
            x=r.uniform(817,1148)
            y=line(x)+r.uniform(28,169)
            d=1-.6*min(1,abs(x-970)/175)
            dab(x,y,r.uniform(9,37),r.uniform(1.3,4.7),
                blend("9eac85","b1b98b",r.uniform(.22,.70)*d),r.uniform(-.15,.03))
    bake(0)


def middle_bank():
    init(1)
    base=ridge([(-190,913),(-96,855),(15,751),(95,680),(177,636),(244,619),
                (327,589),(415,564),(506,521),(588,492),(670,462),(741,452),(836,472),
                (920,499),(1030,509),(1133,488),(1217,455),(1310,427),(1418,423),
                (1530,467),(SEAM,475)],3.25)
    # Only a few saplings, mainly grouped. Keep the wolf-side pocket free.
    for x,ht,wd,lean in [(322,123,4.1,-8),(373,170,5.6,12),(514,161,5.3,19),
                          (648,219,7.8,-17),(708,178,6.3,11),(1233,226,8.4,16),
                          (1319,253,11.3,-21),(1402,195,8.7,20),(1527,256,10.9,19)]:
        tree(x,base(x)+15,ht,wd,lean,("687f70","b0b297"),
             ("698470","81986b","a8b27d"),.94,True)
    mass(base,"8c9e6b" if not args.outline else "7a986c")
    if not args.outline:
        strata(base,["87996a","7f9465","788e66","82956a","799363"],[14,32,56,89,146])
        floor_paint(base,["899d6d","93a271","a2a875","7c9166","8a9f73","aab481"],575,205,-65,SEAM)
    for x,rx,h in [(128,37,21),(201,42,21),(270,29,13),(357,39,27),(467,58,32),
                   (536,38,22),(622,45,21),(693,33,24),(779,48,21),(860,33,13),
                   (1088,30,12),(1166,46,22),(1239,35,17),(1324,48,26),(1411,75,38),
                   (1492,38,23),(1558,45,25)]:
        brush(x,base(x)-h*.22,rx,h*.67,("728863","829a68","abb27a"),lod=.68)
    bake(1)


def near_toe():
    init(2)
    foot=ridge([(-190,915),(-113,842),(-38,771),(15,713),(62,648),(111,616),(171,606),
                (248,623),(322,630),(404,647),(490,641),(576,614),(657,601),(731,606),
                (823,628),(926,645),(1030,644),(1138,617),(1255,602),
                (1348,616),(1475,592),(1554,571),(SEAM,597)],3.05)
    mass(foot,"748b55" if not args.outline else "577b4d")
    if not args.outline:
        strata(foot,["768a57","718454","6c8054","698059","6f8252"],[12,28,57,92,154])
        floor_paint(foot,["7e925a","8e9c62","a9aa68","687e55","87945e","768953"],505,170,-90,SEAM)
    # The narrow birch at 76 is the same occluder for the tower and sail;
    # the wolf's area (~850..1110) has no foreground bark or bright leaves.
    for x,ht,w,lean in [(74,423,12.8,-24),(293,368,10.0,24),(559,464,15.9,-24),
                         (626,339,9.7,19),(1206,424,15.0,33),(1388,462,17.3,-23),(1518,459,15.2,28)]:
        y=foot(x)+13
        root_shadow(x,y,54,10,"607352","819159")
        if x in (74,559,1206) and not args.outline:
            limb([(x,y-15),(x+18,y-4),(x+w*2.9,y+10)],[w*.63,w*.43,.8],
                 "656e51","959875")
        dark="50675a" if x!=74 else "5d7060"
        light="969e80" if x in (559,626,1388) else "a5a98a"
        tree(x,y,ht,w,lean,(dark,light),("496857","657e55","9eab6b"),.86,True)
    for x,rx,h in [(3,33,16),(106,42,18),(168,25,12),(229,45,21),(344,35,17),
                   (424,27,12),(486,45,25),(597,44,27),(697,31,19),(756,48,23),
                   (1156,38,15),(1233,63,33),(1308,29,18),(1410,59,31),(1497,35,17),(1590,62,29)]:
        y=foot(x)+4
        brush(x,y-h*.20,rx,h*.65,("586f51","798c5b","a1a769"),lod=.84)
        if x in (106,229,486,597,756,1233,1410,1590):
            brush(x+rx*.51,y+h*.31,rx*.42,h*.43,("5b7452","86945c","aeb071"),lod=.62)
    bake(2)


if __name__=="__main__":
    far_crest()
    middle_bank()
    near_toe()

