"""Blender -b --factory-startup -P tools/portal_crag.py"""
import bpy, random
from math import sin,cos,pi,tau,exp
from pathlib import Path
out=Path(__file__).resolve().parents[1]/'art/portal_crag'
out.mkdir(exist_ok=True,parents=True)
random.seed(19)
r=random.uniform
pick=random.choice
bpy.ops.wm.read_factory_settings(use_empty=True)
s=bpy.context.scene
s.render.engine='CYCLES'
s.cycles.samples=4
s.cycles.use_denoising=False
s.view_settings.view_transform='Standard'
s.render.film_transparent=True
s.render.resolution_x,s.render.resolution_y=1800,1260
s.render.resolution_percentage=100
s.render.image_settings.color_mode='RGBA'
bpy.ops.object.camera_add(location=(9,-6.3,40))
s.camera=bpy.context.object
s.camera.data.type='ORTHO'
s.camera.data.ortho_scale=18
mat=bpy.data.materials.new('Slate and wood sorrel')
mat.use_nodes=True
nodes=mat.node_tree.nodes
emit=nodes.new('ShaderNodeEmission')
attr=nodes.new('ShaderNodeVertexColor')
attr.layer_name='Paint'
links=mat.node_tree.links
links.new(attr.outputs[0],emit.inputs[0])
links.new(emit.outputs[0],nodes.get('Material Output').inputs[0])
vs=[];fs=[];cs=[]
def vertex(x,y,z,c,t=1):
    vs.append((x/100,-y/100,z/100))
    cs.extend(min(1,max(0,a*t/255))**2.2 for a in c)
    cs.append(1.)
    return len(vs)-1
def flush(name):
    m=bpy.data.meshes.new(name)
    m.from_pydata(vs,[],fs)
    m.color_attributes.new(name="Paint",type="FLOAT_COLOR",domain="POINT").data.foreach_set('color',cs)
    m.materials.append(mat)
    ob=bpy.data.objects.new(name,m)
    s.collection.objects.link(ob)
    vs.clear();fs.clear();cs.clear()

def shard(x,y,z,w,h,c,tilt=0,stone=False):
    count=10 if stone else 7
    phase=r(0,tau)
    def shade(yy,k):
        if stone:
            u=exp(-max(0,yy-260)/344)*k
            return tuple(base+u*a for a,base in zip(c,(6,10,18)))
        return tuple(v*k for v in c)
    center=vertex(x+w*r(-.32,.32),y,z+w*.41,shade(y,.83))
    for j in range(count):
        a=phase+tau*j/count
        u,v=cos(a),sin(a)
        if stone:
            u,v=map(lambda a: (1 if a>0 else -1)*abs(a)**.63,(u,v))
        X=x+w*u*r(.88,1.11)
        Y=y+h*v*r(.91,1.08)
        X+=tilt*(Y-y)
        f=max(0,-.7*u-.87*v)
        vertex(X,Y,z,shade(Y,(.4+.87*f)*r(.73,1.28)))
        vertex(x+(X-x)*.86,y+(Y-y)*.82,z+w*r(.11,.27),shade(Y,(.65+.52*f)*r(.78,1.19)))
    for j in range(count):
        i=center+1+j*2
        k=center+1+((j+1)%count)*2
        fs.extend([(i,k,k+1,i+1),(center,i+1,k+1)])

def leaf(x,y,z,l,w,a,c):
    u,v=cos(a)*l,sin(a)*l
    dx,dy=sin(a)*w,-cos(a)*w
    i=vertex(x,y,z,c,.52)
    vertex(x+u*.46+dx,y+v*.46+dy,z,c,.94)
    vertex(x+u*.4,y+v*.4,z+1.2,c,1.15)
    vertex(x+u*.45-dx,y+v*.45-dy,z,c,.72)
    vertex(x+u,y+v,z,c,1.38)
    fs.extend([(i,i+1,i+2),(i+2,i+1,i+4),(i,i+2,i+3),(i+2,i+4,i+3)])

dark=(10,15,22)
outline=[(66,232),(1732,232),(1696,410),(1560,590),(1410,983),(1530,1360),(233,1360),(327,1000),(216,712),(180,500)]
fs.append(tuple(vertex(x,y,-220,dark) for x,y in outline))
for row in range(6):
    y=355+row*187
    edge=[110,207,246,310,268,233][row]
    x=edge
    while x<1800-edge:
        w=r(61,168)
        h=r(145,306)
        Y=max(252+h,y+r(-80,76))
        cx=min(1800-edge-w*1.1,x+w*.6)
        shard(cx,Y,-160+row*22,w,h,pick([(62,68,77),(40,56,69),(59,57,68),(38,49,57)]),r(-.33,.17),True)
        x+=w*1.27
for j in range(228):
    w=r(8,72)
    h=r(30,225)
    y=264+h+r(0,442)
    x=r(100+.26*(y-250),1700-.26*(y-250))
    shard(x,y,r(3,75),w,h,pick([(18,29,40),(50,52,62),(25,37,48),(33,42,55)]),-.24+sin(x*.007)*.15,True)
for i in range(45):
    x=89+i*36.6
    h=r(43,140)
    shard(x,250+h,98,r(29,65),h,(59,61,65),.16*sin(x*.004),True)
flush('Split slate')
greens=[(65,79,44),(108,113,60),(74,93,51),(157,140,67),(76,89,53)]
for j in range(480):
    x=r(58,1742)
    y=235+r(3,31)+sin(x*.025)*9
    shard(x,y,186,r(14,47),r(7,26),pick(greens))
for j in range(41):
    x=r(60,1740)
    l=r(43,317)*(1.3 if x<200 or x>1600 else .8)
    phase=r(0,tau)
    for i in range(int(l/6)):
        y=244+6*i
        a=phase+i*.36
        u=x+7*sin(a)
        leaf(u,y,220,12,1.8,pi/2-.42*cos(a),(78,75,44))
        if r(0,1)<.7:
            leaf(u,y,221,r(14,44)*(1-.67*i*6/l),r(5,12),pi/2+(-1)**i*r(.21,1.38),pick(greens[:3]))
for j in range(2940):
    x=r(52,1747)
    y=r(230,267)
    leaf(x,y,229,r(5,28),r(2,8),r(-pi,pi),pick(greens))
for j in range(180):
    x=r(64,1740)
    h=r(3,19)
    shard(x,236,236,r(5,24),h,pick([(76,72,56),(120,105,82),(151,134,96)]))
flush('Overhang')
for j in range(269):
    x=r(58,1741)
    h=r(16,60)*(1+.46*sin(x*.024)+.29*sin(x*.063))
    for k in range(10):
        leaf(x+r(-8,8),r(229,241),250,r(.37,1.15)*h,r(1,4),r(-2.56,-.61),pick(greens+[(175,146,71),(206,177,81)]))
for x in (112,276,552,622,979,999,1330,1655):
    for j in range(9):
        u=x+r(-44,46)
        a=r(-2.26,-.89)
        h=r(34,117)
        leaf(u,237,254,h,1.55,a,(145,139,68))
        X=u+h*cos(a)
        Y=237+h*sin(a)
        radius=r(5,14)
        for k in range(5):
            leaf(X,Y,255,radius,radius*.48,a+k*tau/5,(255,242,210))
        shard(X,Y,258,3.4,3,(241,174,55))
flush('Meadow')
s.render.filepath=str(out/'crag.png')
import sys
if 'wind' in sys.argv:
    sys.path.insert(0,str(Path(__file__).parent))
    from grove_layers import bake
    bake(s,'crag',{'base':('Split slate',None),'ivy':(('Overhang','Meadow'),(0,0,1800,710))})
else:bpy.ops.render.render(write_still=True)
