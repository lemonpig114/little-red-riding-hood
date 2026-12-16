"""Blender -b --factory-startup --python-exit-code 1 -P tools/portal_bridge.py"""
import bpy, random, math
from math import pi,sin,cos,sqrt,tau
from pathlib import Path
out=Path(__file__).resolve().parents[1]/'art/portal_bridge'
out.mkdir(exist_ok=True,parents=True)
random.seed(334)
r=random.uniform
ch=random.choice
bpy.ops.wm.read_factory_settings(use_empty=True)
s=bpy.context.scene
s.render.engine='CYCLES'
s.cycles.samples=3
s.cycles.use_denoising=False
s.view_settings.view_transform='Standard'
s.render.film_transparent=True
s.render.resolution_x,s.render.resolution_y=2700,1440
s.render.resolution_percentage=100
s.render.image_settings.color_mode='RGBA'
bpy.ops.object.camera_add(location=(10.5,-7.2,40))
s.camera=bpy.context.object
s.camera.data.type='ORTHO'
s.camera.data.ortho_scale=27
mat=bpy.data.materials.new('Lichen and slate')
mat.use_nodes=True
nodes=mat.node_tree.nodes
emit=nodes.new('ShaderNodeEmission')
attr=nodes.new('ShaderNodeVertexColor')
attr.layer_name='Tint'
links=mat.node_tree.links
links.new(attr.outputs[0],emit.inputs[0])
links.new(emit.outputs[0],nodes.get('Material Output').inputs[0])
vs=[];fs=[];cs=[]
def vert(p,z,c):
    vs.append((p[0]/100,-p[1]/100,z/100))
    cs.extend((min(1,max(0,a/255))**2.2 for a in c))
    cs.append(1.)
def flush(name):
    m=bpy.data.meshes.new(name)
    m.from_pydata(vs,[],fs)
    m.color_attributes.new(name="Tint",type="FLOAT_COLOR",domain="POINT").data.foreach_set('color',cs)
    m.materials.append(mat)
    ob=bpy.data.objects.new(name,m)
    s.collection.objects.link(ob)
    vs.clear();fs.clear();cs.clear()
def shade(c,v):
    return tuple(i*v for i in c)
def poly(points,z,c):
    fs.append(tuple(range(len(vs),len(vs)+len(points))))
    for p in points:vert(p,z,c)
def box(x,y,w,h,z,c):
    poly([(x,y),(x+w,y),(x+w,y+h),(x,y+h)],z,c)
def line(x,y,a,b,w,z,c):
    l=math.hypot(a-x,b-y)
    u,v=(b-y)*w/l*.5,(x-a)*w/l*.5
    poly([(x+u,y+v),(a+u,b+v),(a-u,b-v),(x-u,y-v)],z,c)
def leaf(x,y,a,l,w,z,c):
    u,v=cos(a),sin(a)
    n=len(vs)
    for k,(d,j) in enumerate([(0,0),(.43,-w),(1,0),(.46,w),(.43,0)]):
        vert((x+d*l*u-j*v,y+d*l*v+j*u),z+(1.2 if k==4 else 0),shade(c,[.71,1.32,.97,.68,.91][k]))
    for k in range(4):fs.append((n+k,n+(k+1)%4,n+4))
def mix(a,b,t):return (a[0]*(1-t)+b[0]*t,a[1]*(1-t)+b[1]*t)
black=(23,23,32)
gold=(189,143,79)
wood=(68,49,44)
stone=(72,77,86)
def block(points,z,c,glint=(53,35,13)):
    # Split beveled courses into uneven facets.
    center=tuple(sum(p[k] for p in points)/len(points) for k in range(2))
    ps=[]
    for i,p in enumerate(points):
        ps.extend((mix(p,points[i-1],r(.03,.14)),mix(p,points[(i+1)%len(points)],r(.03,.14))))
    n=len(vs); m=len(ps)
    for p in ps:vert(p,z-12,shade(c,.44))
    for p in ps:
        rim=min(1,max(0,(center[1]-p[1])*.028+(center[0]-p[0])*.011))
        vert(mix(p,center,r(.08,.24)),z,tuple(v*r(.86,1.1)+rim*t for v,t in zip(c,glint)))
    vert(center,z+5,shade(c,r(.83,1.14)))
    for i in range(m):
        j=(i+1)%m
        fs.extend([(n+i,n+j,n+m+j,n+m+i),(n+i+m,n+j+m,n+m*2)])
    for _ in range(41):
        p=mix(mix(ch(ps),ch(ps),r(.1,.9)),center,r(.09,.59))
        leaf(*p,r(-.5,.5),r(2,18),r(.3,3.7),z+6,shade(c,r(.6,1.2)))
for center in (600,1800):
    for k in range(12):
        y=463+k*86
        dy=max(0,1080-y)
        dx=sqrt(max(0,491**2-dy**2))
        for side in [-1,1]:
            x=dx
            while x<599:
                w=min(600-x,r(87,183))
                if 600-x-w<42:w=600-x
                a,b=sorted((center+side*x,center+side*(x+w)))
                box(a-.5,y-1,b-a+1,88,-20,black)
                block([(a+1,y+1),(b-1,y+1),(b-1,y+85),(a+1,y+85)],1,shade(stone,r(.59,.93)))
                x+=w
        if dx==0:continue
    for k in range(25):
        def radial(j,d):
            return (center+cos(pi*j/25)*d,1080-sin(pi*j/25)*d)
        d=r(519,546)+(36 if k==12 else 0)
        poly([radial(k,407),radial(k+1,407),radial(k+1,520),radial(k,520)],10,black)
        block([radial(k+.01,406),radial(k+.99,406),radial(k+.99,d),radial(k+.01,d)],32,shade(stone,r(.81,1.18)))
    for side in [-1,1]:
        x=center+(402 if side>0 else -538)
        box(x,1079,136,410,8,black)
        for i in range(5):
            y=1080+92*i
            block([(x,y),(x+136,y),(x+136,y+91),(x,y+91)],31,shade(stone,r(.63,.96)))
for center in (0,1200,2400):
    for y,w in [(1046,222),(1082,233),(1115,211)]:
        block([(center-(w if center else 86),y),(center+w,y),(center+w,y+37),(center-(w if center else 86),y+37)],54,stone)
    for i in range(9):
        y=666+i*91
        w=48+12*i
        block([(center-w,y),(center+w,y),(center+w+12,y+90),(center-w-12,y+90)],46,shade(stone,r(.68,.94)))
    poly([(center-54,669),(center,586),(center+54,669)],42,black)
    line(center-54,669,center,586,9,51,gold)
    line(center,586,center+54,669,9,51,wood)
box(-1,419,2402,55,44,black)
for k in range(20):
    x=k*120;y=420+sin(k*1.4)*3
    block([(x,y),(x+120,y+r(-3,3)),(x+120,478),(x,478)],70,(107,101,94))
    line(x,y,x+118,y+1,r(2,6),80,(201,169,102))
flush('Two vaulted spans')
def plank(x,y,a,b,w,z):
    line(x,y,a,b,w,z,wood)
    for i in range(12):
        t=r(-.47,.47)*w
        j,l=r(0,.42),r(.55,1)
        sign=abs(a-x)>abs(b-y)
        p=(x+(0 if sign else t),y+(t if sign else 0))
        q=(a+(0 if sign else t),b+(t if sign else 0))
        line(*mix(p,q,j),*mix(p,q,l),r(.3,2),z+1,shade(wood,r(.42,1.67)))
for x in [43,298,553,808,1318,1573,1828,2083,2338]:
    plank(x,427,x-3,271,29,-80)
    box(x-21,284,39,11,-73,black)
    box(x-22,270,41,5,-72,gold)
    if x not in [808,2338]:
        plank(x,306,x+256,308,23,-62)
        plank(x,381,x+255,380,16,-66)
        line(x,295,x+255,297,3,-57,gold)
        for t in range(5):
            a=x+44*(t+1)
            plank(a,308,a-3,380,9,-70)
plank(808,306,985,326,22,-64)
plank(811,381,923,394,18,-64)
plank(1318,306,1160,395,23,-64)
plank(1318,381,1095,410,15,-66)
plank(2210,429,2206,42,35,0)
plank(2254,73,1998,73,22,12)
plank(2204,173,2113,74,15,10)
for y in [51,97,360,386]:box(2183,y,49,13,18,black)
flush('Rails')
line(2030,84,2030,147,7,10,black)
poly([(1968,151),(2030,107),(2092,151)],24,black)
line(1968,151,2030,107,5,25,gold)
poly([(1986,150),(2074,150),(2060,236),(2000,236)],25,(255,174,68))
for i in range(-2,3):line(2030+22*i,150,2030+15*i,236,5,26,wood)
box(1980,146,100,11,28,black)
box(1991,229,78,14,29,black)
poly([(1995,240),(2030,266),(2065,240)],26,wood)
leaf(2029,223,-pi/2,59,15,27,(255,248,146))
flush('Lantern')
for x,spread,count in [(112,61,6),(488,37,3),(1135,48,5),(1230,35,3),(1703,27,2),(2155,56,5)]:
    for i in range(count):
        a=x+r(-spread,spread);b=r(418,437)
        length=r(40,245)*(1.7 if abs(x-1200)<130 else 1)
        phase=r(0,tau)
        for k in range(int(length/8)):
            u=a+11*sin(phase+k*.25)+k*.4
            y=b+k*8
            line(u,y,a+11*sin(phase+(k+1)*.25)+(k+1)*.4,y+8,3,93,(43,44,30))
            if r(0,1)<.8:leaf(u,y,pi/2+(-1)**k*r(.38,1.28),r(10,36),r(3,11),98+r(0,5),ch([(64,78,43),(76,88,44),(39,56,39),(54,63,46)]))
    for i in range(2*spread):
        a=x+r(-spread,spread);b=r(417,432)
        leaf(a,b,r(-pi,0),r(5,24),r(2,5),100+r(0,7),ch([(81,94,39),(132,129,56),(166,140,67),(59,67,39)]))
flush('Trailing ivy and white flowers')
# Keep the old deck origin at x=0. The extra 300 pixels hold the buried
# western springer and a fan of slate bedding into the grassy bank.
random.seed(703)
block([(-7,421),(109,420),(111,477),(4,480),(-9,465)],118,(105,98,85))
block([(7,475),(89,479),(83,553),(12,559)],121,(68,69,72))
block([(-2,550),(100,551),(88,612),(-4,630)],123,(64,64,66))
for j,(x,y,w) in enumerate([(-44,601,145),(-83,672,169),(-69,752,172),(-111,836,203),(-122,919,187),(-158,990,253),(-197,1076,271),(-155,1162,265)]):
    block([(x,y+8),(x+w,y),(x+w-7,y+84),(x+6,y+98)],126+j,shade((68,68,74),1.-j*.074))
# The cut bank overlaps courses at different depths, with darker rock below.
for i,(x,y,w,h) in enumerate([(-119,579,141,165),(-65,625,118,122),(-187,648,131,212),(-129,716,173,184),(-79,821,153,206),(-155,875,144,273),(-206,748,128,214),(-117,970,166,317),(-158,1125,250,482)]):
    t=1. if i<2 else .92
    col=shade((46,54,69),t*max(.36,1.-(y-579)/590))
    block([(x,y+17),(x+w*.63,y),(x+w,y+24),(x+w*.84,y+h*.64),(x+w*.42,y+h),(x-14,y+h*.54)],151+i,col,shade((24,22,17),max(.16,1.-(y-579)/255)))
flush('Abutment')
for x,y,l in [(-85,591,113),(-38,598,157),(5,607,193),(24,627,112),(14,455,96)]:
    for j in range(l//7):
        u=x+sin(j*.51)*7+j*.56
        v=y+j*7
        line(u,v,u+3,v+8,2,191,(39,42,30))
        leaf(u,v,pi/2+(-1)**j*r(.42,1.18),r(11,26)*(1.-.42*j*7/l),r(3,8),194+r(0,3),ch([(53,63,37),(81,84,43),(60,68,38)]))
for i in range(235):
    x=r(-127,23)
    y=586+r(-8,17)+max(0,x+35)*.36
    leaf(x,y,r(-pi,.15),r(6,23),r(2,6),205+r(0,3),ch([(74,86,46),(101,96,50),(116,115,57),(52,65,38)]))
flush('West abutment: weathered return and slate scree')
s.render.filepath=str(out/'bridge.png')
import sys
if 'wind' in sys.argv:
    sys.path.insert(0,str(Path(__file__).parent))
    from grove_layers import bake
    bake(s,'bridge',{'base':(('Two vaulted','Rails','Abutment'),None),
        'lamp':('Lantern',(2250,70,160,210)),
        'ivy':('Trailing',(260,305,2440,575)),
        'bank':('West abutment',(120,410,290,440))})
else:bpy.ops.render.render(write_still=True)
