"""Blender -b --factory-startup -P tools/grove_rocks.py"""
import bpy, random
from math import sin,cos,pi,tau,exp
from pathlib import Path
out=Path(__file__).resolve().parents[1]/'art/grove_rocks'
out.mkdir(exist_ok=True,parents=True)
random.seed(19)
r=random.uniform
pick=random.choice
bpy.ops.wm.read_factory_settings(use_empty=True)
s=bpy.context.scene
s.render.engine='CYCLES'
s.cycles.samples=6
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
tex=nodes.new('ShaderNodeTexCoord')
stretch=nodes.new('ShaderNodeVectorMath')
stretch.operation='MULTIPLY'
stretch.inputs[1].default_value=(1.0,3.5,1.0)
links.new(tex.outputs['Object'],stretch.inputs[0])
grit=nodes.new('ShaderNodeTexNoise')
grit.inputs['Scale'].default_value=3.2
grit.inputs['Detail'].default_value=4
links.new(stretch.outputs[0],grit.inputs[0])
value=nodes.new('ShaderNodeMapRange')
value.inputs['To Min'].default_value=.35
value.inputs['To Max'].default_value=1.62
links.new(grit.outputs['Fac'],value.inputs[0])
shade=nodes.new('ShaderNodeVectorMath')
shade.operation='SCALE'
links.new(attr.outputs[0],shade.inputs[0])
links.new(value.outputs[0],shade.inputs['Scale'])
links.new(shade.outputs[0],emit.inputs[0])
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

# The long diagonal run and stairs have separate stone courses and flora.
s.render.threads_mode='FIXED'
s.render.threads=6
base=(12,19,30)
stone=[(57,63,76),(51,61,71),(61,66,73),(55,54,65),(43,55,69)]
green=[(74,86,42),(94,101,55),(55,68,40),(131,129,61),(101,110,64)]
gold=[(180,145,65),(176,166,77),(214,183,87)]

def slab(cx,ceiling,w,h,z,tilt,c,depth):
    pts=[(-.48,.13),(-.28,.012),(.16,0),(.44,.042),(.53,.23),(.46,.8),(.08,1),(-.4,.94),(-.53,.7)]
    ring=[]
    def color(y,k):
        light=max(0,1-depth/790)**2*max(0,1-y*h/810)**1.45
        return [v+(a*k-v)*light for v,a in zip(base,c)]
    for j,(x,y) in enumerate(pts):
        x+=r(-.05,.05)
        y+=r(0,.051)
        ring.append((x,y))
    for j,(x,y) in enumerate(ring):
        d=tilt*h*y
        edge=[.9,1.3,1.32,1.1,.65,.33,.25,.48,.47][j]
        i=vertex(cx+x*w+d,ceiling+y*h,z,color(y,edge*.62))
        k=r(.82,.96)
        vertex(cx+x*w*k+d,ceiling+(y*.89+.043)*h,z+9,color(y,edge*r(.94,1.21)))
        vertex(cx+x*w*(k-.09)+d,ceiling+(y*.83+.091)*h,z+14,color(y,(.75+edge*.29)*r(.78,1.14)))
    mid=vertex(cx+r(-.21,.21)*w+tilt*h*.47,ceiling+.47*h,z+17,color(.47,.82))
    for j in range(9):
        i=mid-27+3*j
        k=mid-27+3*((j+1)%9)
        fs.extend([(i,k,k+1,i+1),(i+1,k+1,k+2,i+2),(i+2,k+2,mid)])

def fern(x,y,z,L,a,c):
    X,Y=x,y
    for i in range(10):
        l=L*.1
        angle=a+.105*i
        leaf(X,Y,z,l*1.21,.88,angle,c)
        X+=l*cos(angle)
        Y+=l*sin(angle)
        for sign in [-1,1]:
            leaf(X,Y,z+1,L*(.18-.013*i),L*.032,angle+sign*r(.74,1.28),c)

def garden(x0,x1,Y,tufts,vines,blooms):
    L=x1-x0
    for j in range(int(L*.48)):
        x=r(x0,x1)
        y=Y(x)+r(4,26)+sin(x*.038)*7
        shard(x,y,173,r(8,32),r(7,21),pick(green))
    for j in range(int(L*1.86)):
        x=r(x0,x1)
        leaf(x,Y(x)+r(2,34),205,r(7,23),r(2,6),r(-pi,pi),pick(green))
    for x,l in vines:
        for k in range(3):
            X=x+r(-16,16)
            v=l*r(.52,1.23)
            p=r(0,tau)
            for i in range(int(v/7)):
                u=X+12*sin(p+i*.235)+i*.18
                y=Y(x)+i*7+8
                leaf(u,y,208,13,1.7,pi/2-.42*cos(p+i*.235),(75,71,46))
                if r(0,1)<.83:
                    leaf(u,y,210,r(18,38)*(1-.7*i*7/v),r(4,11),pi/2+(-1)**i*r(.29,1.41),pick(green[:3]))
    for j in range(int(L*.1)):
        x=r(x0,x1)
        shard(x,Y(x)+6,214,r(5,24),r(4,12),pick([(84,73,59),(143,121,82),(97,93,74)]))
    for j in range(int(L*.22)):
        x=r(x0,x1)
        h=r(5,20)+sum(H*exp(-((x-X)/35)**2) for X,H in tufts)
        for k in range(9):
            leaf(x+r(-6,6),Y(x)+r(-3,11),237,h*r(.41,1.11),r(1.1,3.6),r(-2.45,-.57),pick(green+gold))
    for x,h in tufts:
        for j in range(3):
            fern(x,Y(x),243,r(42,75),r(-2.88,-1.13),pick(green))
    for x in blooms:
        for j in range(6):
            u=x+r(-29,29)
            a=r(-2.1,-.91)
            h=r(33,105)
            leaf(u,Y(u)+4,250,h,1.5,a,(134,129,67))
            X,Yf=u+h*cos(a),Y(u)+4+h*sin(a)
            radius=r(6,13)
            for k in range(5):
                leaf(X,Yf,255,radius,radius*.46,a+k*tau/5,(247,236,205))
            shard(X,Yf,259,3,3,(241,175,62))
    flush('Wild thyme')

def stage(width,height,outline):
    for obj in list(s.objects):
        if obj.type=='MESH':
            bpy.data.objects.remove(obj,do_unlink=True)
    s.camera.location=(width/200,-height/200,40)
    s.camera.data.ortho_scale=max(width,height)/100
    s.render.resolution_x,s.render.resolution_y=width,height
    fs.append(tuple(vertex(x,y,-230,base) for x,y in outline))

def save(name):
    import sys
    if 'wind' in sys.argv:
        sys.path.insert(0,str(Path(__file__).parent))
        from grove_layers import bake
        layers={'base':(('Weathered','Folded'),None)}
        if name=='steps.png':
            for i,obj in enumerate(o for o in s.objects if o.name.startswith('Wild thyme')):
                obj.name='Step'+str(i)
                layers[str(i)]=(obj.name,[(0,425,340,250),(180,275,580,405),(600,80,640,500)][i])
        else:layers['ivy']=('Wild thyme',(0,0,900,700))
        return bake(s,name[:-4],layers)
    s.render.filepath=str(out/name)
    bpy.ops.render.render(write_still=True)

stage(1240,1400,[(62,596),(278,596),(275,438),(698,431),(693,244),(1125,244),(1149,421),(1088,650),(1160,990),(1110,1430),(90,1430),(140,1000)])
for j in range(6):
    for x in range(198,1030,127):
        y= max(604 if x<350 else 448 if x<780 else 270,584+j*148)
        slab(x,y,r(148,275),r(211,414),-191+j*21,-.09,pick(stone),max(0,y-461))
    # Keep the rear buttress below the upper lip.
    slab(1033,y,r(148,275),r(211,414),-191+j*21,-.09,pick(stone),max(0,y-461))
for x0,x1,y,lean in [(143,257,565,.09),(317,621,408,.21),(741,1060,230,-.19)]:
    for j in range(5):
        x=x0
        while x<=x1+9:
            w=r(107,183)
            d=j*114
            slab(x,y+13+d+r(0,20),w,r(212,372),-48-j*26,lean+r(-.14,.13),pick(stone),d)
            x+=w*.75
    for j in range(17):
        x=r(x0,x1)
        d=r(98,390)
        slab(x,y+d,r(39,97),r(91,213),17,lean+r(-.09,.09),pick(stone),d)
for x,y,w,h,t in [(153,565,137,137,.2),(274,574,130,105,.17),(331,409,165,101,.27),(473,405,175,155,.22),(605,415,169,141,.24),(771,234,202,205,-.26),(939,238,182,141,-.31),(1071,230,152,126,-.22)]:
    slab(x,y+3,w,h,101,t,(67,68,69),0)
flush('Weathered ledges')
garden(93,268,lambda x:565,[(118,21)],[],[])
garden(262,681,lambda x:408,[(305,50),(494,23),(632,26)],[(270,174),(319,70),(517,108)],[])
garden(681,1133,lambda x:230,[(722,26),(948,43),(1069,19)],[(705,99),(960,237),(989,150),(1104,66)],[937])
save('steps.png')
stage(900,1300,[(40,170),(764,513),(817,1380),(64,1360)])
for j in range(7):
    for x in range(115,754,109):
        d=j*143
        slab(x,163+.5*x+d,r(143,158 if x==115 else 215),r(220,392),-164+j*23,.04,pick(stone),d)
for j in range(48):
    x=r(155,713)
    d=r(68,383)
    slab(x,133+.5*x+d,r(42,129),r(111,273),24,-.31,pick(stone),d)
for x in range(98,788,99):
    slab(x,97+.5*x,137,r(124,236),96,-.03 if x==98 else -.26,(63,67,71),0)
flush('Folded slate')
garden(65,751,lambda x:100+.5*x,[(138,30),(270,25),(414,43),(578,22)],[(156,126),(296,172),(419,221),(443,127),(583,75)],[392])
save('slope.png')
