"""Blender 5.2 -b --factory-startup -P tools/portal_oak.py"""
import bpy, random, math
from math import sin,cos,pi,tau
from pathlib import Path
from mathutils import Vector
out=Path(__file__).resolve().parents[1]/'art/portal_oak'
out.mkdir(parents=True,exist_ok=True)
random.seed(51)
r=random.uniform
ch=random.choice
bpy.ops.wm.read_factory_settings(use_empty=True)
s=bpy.context.scene
s.render.engine='CYCLES'
s.cycles.samples=3
s.cycles.use_denoising=False
s.view_settings.view_transform='Standard'
s.render.film_transparent=True
s.render.resolution_x,s.render.resolution_y=2400,1800
s.render.resolution_percentage=100
s.render.image_settings.color_mode='RGBA'
bpy.ops.object.camera_add(location=(12,-9,40))
s.camera=bpy.context.object
s.camera.data.type='ORTHO'
s.camera.data.ortho_scale=24
mat=bpy.data.materials.new('Oil strokes')
mat.use_nodes=True
nodes=mat.node_tree.nodes
emit=nodes.new('ShaderNodeEmission')
attr=nodes.new('ShaderNodeVertexColor')
attr.layer_name='Paint'
links=mat.node_tree.links
links.new(attr.outputs[0],emit.inputs[0])
links.new(emit.outputs[0],nodes.get('Material Output').inputs[0])
vs=[];fs=[];cs=[]
def vertex(x,y,z,c):
    vs.append((x/100,-y/100,z/100))
    cs.extend((min(1,max(0,a/255))**2.2 for a in c))
    cs.append(1.)
def flush(name):
    m=bpy.data.meshes.new(name)
    m.from_pydata(vs,[],fs)
    m.color_attributes.new(name="Paint",type="FLOAT_COLOR",domain="POINT").data.foreach_set('color',cs)
    m.materials.append(mat)
    ob=bpy.data.objects.new(name,m)
    s.collection.objects.link(ob)
    vs.clear();fs.clear();cs.clear()
def twig(path,z,n=12,tone=1,sub=6):
    q=list(map(Vector,path))
    q=[q[0]]+q+[q[-1]]
    points=[]
    for j in range(1,len(q)-2):
        a,b,c,d=q[j-1:j+3]
        for k in range(sub):
            t=k/sub
            points.append(b+.5*t*(c-a+t*(2*a-5*b+4*c-d+t*(3*b-3*c+d-a))))
    points.append(q[-1])
    grain=[r(.58,1.25) for i in range(n)]
    phase=r(0,6)
    for j,(x,y,w) in enumerate(points):
        dx,dy,_=points[min(j+1,len(points)-1)]-points[max(0,j-1)]
        size=max(.01,math.hypot(dx,dy))
        nx,ny=dy/size,-dx/size
        start=len(vs)
        for i in range(n):
            a=tau*i/n+.42*sin(phase+j*.071)+.14*sin(j*.15+phase)
            h=cos(a)
            radius=max(.3,w)*(1+.048*sin(6*a+j*.13)+.023*cos(13*a-j*.17)+r(-.028,.028))
            light=max(0,(.74*nx-.67*ny)*h)
            v=tone*grain[i]*r(.77,1.16)*(.38+.6*light+.15*sin(j*.32+6*a)+.12*sin(j*.12+13*a))
            rim=light**3
            v*=.64 if sin(i*8+phase+j*.145)+sin(i*13-phase-j*.21)>1.12 else 1.07
            col=(18+72*v+56*rim,16+49*v+40*rim,25+37*v+15*rim)
            vertex(x+nx*h*radius,y+ny*h*radius,z+radius*sin(a),col)
            if j:
                b=start+i;c=start+(i+1)%n
                fs.append((b-n,c-n,c,b))
def leaf(x,y,z,w,h,a,c):
    u,v=cos(a),sin(a)
    k=len(vs)
    for X,Y,Z,f in [(-.47,0,0,.55),(-.07,-1,0,1.),(.56,0,0,1.22),(-.08,1,0,.64),(.04,0,3,.95)]:
        vertex(x+X*w*u-Y*h*v,y+X*w*v+Y*h*u,z+Z,[j*f for j in c])
    for i in range(4):fs.append((k+i,k+(i+1)%4,k+4))
def tuft(x,y,z,w,h,N,bright=0):
    for i in range(N):
        a=r(0,tau);t=r(0,1)**.52
        b=t*sin(a);d=t*cos(a)
        f=r(.66,1.05)*(.62+.32*d-.43*b+bright)
        if r(0,1)<.09:f*=1.65
        col=(23+97*f**2,29+76*f,34+27*f)
        length=r(16,50)
        leaf(x+w*d,y+h*b,z+r(-6,8),length,length*r(.14,.39),a*.5+r(-.75,.75),col)
def vine(x,y,z,l,w=2):
    ph=r(0,tau)
    p=[]
    for i in range(17):
        t=i/16
        X=x+sin(t*6+ph)*11+sin(t*12)*4
        Y=y+l*t
        p.append((X,Y,w*(1-t*.85)))
        if i and r(0,1)<.68:
            D=(-1)**i
            leaf(X+D*5,Y+8,z+4,r(18,32),r(5,10),pi*.5-D*.56,ch([(77,80,46),(47,55,44),(94,86,44)]))
    twig(p,z,5,.56,2)
# trunk, splitting limbs and buttress roots
twig([(720,1740,230),(710,1550,190),(595,1340,171),(600,1130,144),(746,912,159),(797,728,161),(724,510,132),(609,378,124),(592,149,106),(697,-180,84)],0,132,1.05,14)
for side in (-1,1):
    for j in range(6):
        x=671+j*26
        y=r(1640,1710)
        twig([(x-75,1350,r(20,70)),(x,1520,r(36,99)),(x+side*r(97,256),y-30,r(24,56)),(x+side*r(280,393),y,17),(x+side*r(434,546),y+25,1)],87+j*15,34,1,9)
twig([(615,1250,96),(426,1018,108),(370,746,90),(296,624,73),(107,550,47),(-80,364,32)],-40,56)
twig([(657,656,110),(853,462,88),(1110,409,74),(1239,251,61),(1233,57,48),(1378,-117,30)],-30,55)
twig([(1213,319,42),(1332,265,41),(1530,296,30),(1691,197,22),(1870,169,13),(1985,-27,4)],-32,29)
twig([(731,934,83),(1037,751,60),(1220,752,36),(1390,631,28),(1560,618,22),(1702,494,11),(1931,466,2)],-63,51)
twig([(1303,684,24),(1440,697,17),(1545,756,9),(1699,698,1)],-49,21)
twig([(399,911,46),(247,827,34),(179,857,24),(26,773,14),(-24,688,2)],43,27)
twig([(595,526,81),(455,378,62),(312,107,41),(168,11,25),(-75,-23,6)],-32,38)
# footpaths
twig([(650,1608,131),(804,1584,115),(957,1560,88),(1093,1545,76),(1224,1542,61),(1343,1513,43),(1431,1498,26),(1516,1468,5)],90,74,.9,11)
twig([(1110,1579,58),(1393,1535,45),(1531,1374,48),(1615,1336,63),(1769,1325,51),(1903,1319,43),(2010,1294,25),(2070,1285,14),(2175,1230,2)],-116,68,.94,12)
twig([(1761,1339,30),(1830,1385,22),(1931,1380,14),(2020,1310,4)],-120,21)
twig([(1220,1548,35),(1306,1566,22),(1411,1532,8),(1453,1546,1)],44,24)
flush("Heartwood")

for x,y in [(397,840),(201,567),(581,375),(811,443),(950,793),(1140,743),(1330,669),(1470,682),(1635,537),(1690,506),(390,1042)]:
    for i in range(6):
        vine(x+r(-51,51),y,51,r(72,248))
for x,y in [(174,560),(310,107),(606,281),(932,449),(1240,112),(1365,266),(1612,248),(1890,138),(1910,117),(1540,620),(1133,744),(226,845),(144,543),(1593,737),(1764,484)]:
    for i in range(10):
        a=r(-pi,0);l=r(100,284)
        X=x+l*cos(a);Y=y+l*sin(a)
        twig([(x,y,7),(x+(X-x)*.56+r(-50,50),y+(Y-y)*.42,4),(X,Y,1)],-90,8,1,4)
        tuft(X,Y,45 if i%3 else -95,r(65,124),r(55,96),245,r(-.15,.18))
    flush("Bough")
for x,y in [(942,1470),(1595,1270)]:
    for j in range(33):
        a=x+j*15;b=y+6*sin(a*.04)
        tuft(a,b+11,215,18,6,16,.29)
        if j in (2,3,10,13,19,20,21,29):vine(a,b+9,210,r(52,168))
        for i in range(8):
            leaf(a+r(-9,9),b+r(-6,10),221,r(13,32),r(1,4),r(.5,2.6),ch([(117,118,55),(171,147,89),(68,74,47)]))
for i in range(44):
    x,y=ch([(605,1191),(453,862),(607,471),(896,1439),(765,913),(510,1461),(370,773)])
    tuft(x+r(-49,49),y+r(-59,59),214,r(21,69),r(12,27),39,-.2)
flush("Woodland sorrel")
s.render.filepath=str(out/'oak.png')
bpy.ops.render.render(write_still=True)
