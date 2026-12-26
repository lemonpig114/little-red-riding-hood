"""Blender 5.2 / Cycles. Build the editable upper wagon crossing (not the old post bridge).
The camera is aligned to the walking axis. 1 BU = 100 Godot drawing units.
The 7.3° yaw shows returns in the joints; camera roll cancels screen slope.
"""
import argparse
from math import pi,sin,cos,sqrt,hypot,exp
from pathlib import Path
import random
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
from dawn_fluvial import MEAN, STONE, PEBBLE, WEST, bed, limits, clamp, step, raw, survey

root=Path(__file__).resolve().parents[1]
source=root/'art/dawn_crossing'
proof=root/'exports/dawn/ford_rework'
parser=argparse.ArgumentParser()
parser.add_argument('--draft',action='store_true')
parser.add_argument('--edited',action='store_true',help='render the open .blend as edited instead of regenerating the model')
parser.add_argument('--resume-optics',action='store_true',help='keep completed geometry and shadow passes from this exact edited .blend')
parser.add_argument('--model-only',action='store_true')
parser.add_argument('--view',action='store_true')
parser.add_argument('--reflect',action='store_true',help='bake the below-water mirror and shadow alignment')
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
out=proof/('study' if args.draft else 'bake')
out.mkdir(exist_ok=True,parents=True)
r=random.Random(171281)
u=r.uniform
pick=r.choice
sc=bpy.context.scene
sc.render.engine='CYCLES'
sc.cycles.device='CPU'
sc.cycles.use_denoising=False
sc.render.film_transparent=True
sc.view_settings.view_transform='Standard'
sc.render.image_settings.file_format='PNG'
sc.render.image_settings.color_mode='RGBA'
sc.render.resolution_percentage=100
sc.render.use_file_extension=True
sc.cycles.max_bounces=1
sc.cycles.diffuse_bounces=1
sc.cycles.use_adaptive_sampling=False
sc.cycles.use_light_tree=True
sc.render.use_motion_blur=False
sc.render.use_persistent_data=False
bpy.context.preferences.filepaths.save_version=0
# pass_index is the visible plate, not an arbitrary asset index.
SOFFIT,ROAD,RAIL,BANK,WATER,WING,BED,GAUGE,COBBLE=1,2,3,4,5,6,8,9,10
CATEGORIES=('01 · Ring & intrados','02 · Spandrels','03 · Treads & coping','04 · Splayed walls',
            '05 · Oak & iron','06 · Lamps','07 · Earth & shingle','08 · Stream bed','09 · Optical bench')
groups={}
inks={}
textures={}
toward=Vector((.125,.972,-.191)).normalized()
right=(Vector((1,0,0))-toward*toward.x).normalized()
up=right.cross(toward).normalized()
sun_dir=Vector((-.69,.44,.58)).normalized()
view_w,view_h=3200,1120
# The texture begins at (20000,-420); aim below foot level to include water.
centre=up*((14-(-420+view_h/2))/100)
def lin(hexcode):
    def f(q):
        v=q/255.
        return v/12.92 if v<.04045 else ((v+.055)/1.055)**2.4
    return tuple(map(f,bytes.fromhex(hexcode)))+(1.,)
def ink(colour,kind='limestone'):
    if (colour,kind) in inks:return inks[colour,kind]
    m=bpy.data.materials.new(kind+' · '+colour)
    m.use_nodes=True
    m.diffuse_color=lin(colour)
    m.pass_index={'limestone':1,'umber':2,'oak':3,'metal':4,'lamp':5,'heath':6,'water':7}[kind]
    n=m.node_tree.nodes
    n.clear()
    link=m.node_tree.links.new
    shader=n.new('ShaderNodeBsdfDiffuse')
    shader.location=(20,60)
    shader.inputs['Roughness'].default_value=.65
    output=n.new('ShaderNodeOutputMaterial')
    output.location=(270,60)
    link(shader.outputs[0],output.inputs['Surface'])
    shader.inputs[0].default_value=m.diffuse_color
    if kind in textures:
        pic=n.new('ShaderNodeTexImage')
        pic.image=textures[kind]
        pic.location=(-630,50)
        stain=n.new('ShaderNodeMixRGB')
        stain.blend_type='MULTIPLY'
        stain.location=(-280,30)
        stain.inputs[0].default_value=.72
        stain.inputs[1].default_value=tuple(k*2.07 for k in m.diffuse_color[:3])+(1.,)
        link(pic.outputs['Color'],stain.inputs[2])
        link(stain.outputs[0],shader.inputs[0])
    inks[colour,kind]=m
    return m

def obj(label,coords,polys,m,group,layer,edge=0,axis=None,open_surface=False):
    mesh=bpy.data.meshes.new(label)
    mesh.from_pydata(coords,[],polys)
    if not open_surface:
        bm=bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
        bm.to_mesh(mesh)
        bm.free()
    mesh.update()
    mesh.materials.append(m)
    # Face-local stone cuts and aligned grain. Birch trees are not in this bake.
    uv=mesh.uv_layers.new(name='Dry brush')
    offset=(u(0,1),u(0,1))
    for poly in mesh.polygons:
        normal=poly.normal
        if axis and abs(normal.dot(axis))<.95:
            a=axis
            b=normal.cross(a).normalized()
            scale=.31,.81
        else:
            k=max(range(3),key=lambda i:abs(normal[i]))
            a=Vector((0,1,0) if k==0 else (1,0,0))
            b=Vector((0,1,0) if k==2 else (0,0,1))
            scale=(.25,.32) if m.pass_index in [2,6] else (.38,.53)
        for j in poly.loop_indices:
            p=mesh.vertices[mesh.loops[j].vertex_index].co
            uv.data[j].uv=(offset[0]+a.dot(p)*scale[0],offset[1]+b.dot(p)*scale[1])
    o=bpy.data.objects.new(label,mesh)
    o.pass_index=layer
    groups[group].objects.link(o)
    if edge>0:
        mod=o.modifiers.new('Weathered arris','BEVEL')
        mod.width=edge
        mod.segments=2
        mod.limit_method='ANGLE'
        mod.angle_limit=.36
        mod.use_clamp_overlap=True
    return o

def prism(label,p,q,*a,**kw):
    n=len(p)
    faces=[tuple(range(n))[::-1],tuple(range(n,2*n))]
    for i in range(n):faces.append((i,(i+1)%n,(i+1)%n+n,i+n))
    return obj(label,p+q,faces,*a,**kw)
def slab(label,x1,x2,y1,y2,z1,z2,m,g,layer,edge=.012,chip=.0):
    if chip:
        c=[min(u(.28,1)*chip,(y2-y1)*.28,(x2-x1)*.26) for i in range(4)]
        xy=[(x1+c[0],y1),(x2-c[1],y1),(x2,y1+c[1]),(x2,y2-c[2]),
            (x2-c[2],y2),(x1+c[3],y2),(x1,y2-c[3]),(x1,y1+c[0])]
    else:xy=[(x1,y1),(x2,y1),(x2,y2),(x1,y2)]
    return prism(label,[(x,y,z1) for x,y in xy],[(x,y,z2) for x,y in xy],m,g,layer,edge)
def beam(label,a,b,w,d,m,g=5,edge=.009):
    a=Vector(a)
    b=Vector(b)
    t=(b-a).normalized()
    u=t.cross(Vector((0,1,0)) if abs(t.y)<.9 else Vector((0,0,1))).normalized()*w*.5
    v=t.cross(u).normalized()*d*.5
    def square(p):return [p-u-v,p+u-v,p+u+v,p-u+v]
    return prism(label,square(a),square(b),m,g,RAIL,edge,axis=t)
def lathe(label,a,b,ra,rb,m,g=5,layer=RAIL,n=8):
    a=Vector(a)
    b=Vector(b)
    t=(b-a).normalized()
    u=t.cross(Vector((0,1,0)) if abs(t.y)<.95 else Vector((0,0,1))).normalized()
    v=t.cross(u)
    def cap(p,r):return [p+r*(cos(2*pi*(i+.5)/n)*u+sin(2*pi*(i+.5)/n)*v) for i in range(n)]
    return prism(label,cap(a,ra),cap(b,rb),m,g,layer,0,axis=t)
def chips(label,x,y,z,w,d,h,m,layer=BANK):
    # Irregular water-worn crown. The lower ring intersects the sloping soil.
    n=r.randint(5,8)
    a=u(0,pi)
    pts=[(w*cos(a+2*pi*i/n)*u(.79,1.15),d*sin(a+2*pi*i/n)*u(.86,1.13)) for i in range(n)]
    rings=[[(x+px*t,y+py*t,z+h*(l+u(-.08,.07))) for px,py in pts] for t,l in [(.77,-.9),(1,.16),(.78,.67),(.44,.87)]]
    faces=[tuple(reversed(range(n))),tuple(range(3*n,4*n))]
    for j in range(3):
        for i in range(n):
            k=j*n+i
            l=j*n+(i+1)%n
            faces.extend([(k,l,l+n),(k,l+n,k+n)])
    return obj(label,sum(rings,[]),faces,m,7,layer)
def initialize():
    for ob in list(bpy.data.objects):bpy.data.objects.remove(ob,do_unlink=True)
    for col in list(bpy.data.collections):bpy.data.collections.remove(col)
    for item in list(bpy.data.materials):bpy.data.materials.remove(item,do_unlink=True)
    for i,text in enumerate(CATEGORIES,1):
        col=bpy.data.collections.new(text)
        sc.collection.children.link(col)
        groups[i]=col
    for name in ('limestone','umber','oak','heath'):
        pic=bpy.data.images.load(str(source/(name+'.png')))
        pic.pack()
        pic.filepath='//dawn_crossing/'+name+'.png'
        textures[name]=pic
    if not sc.world:sc.world=bpy.data.worlds.new('Evening wash')
    sc.world.use_nodes=True
    bg=sc.world.node_tree.nodes.get('Background')
    bg.inputs[0].default_value=(.71,.79,1,1)
    bg.inputs[1].default_value=.56
    data=bpy.data.lights.new('Amber · river left','SUN')
    data.energy=4.55
    data.angle=.116
    data.color=(1,.74,.44)
    sun=bpy.data.objects.new('Low sun · downstream',data)
    sun.location=sun_dir*16
    sun.rotation_euler=(-sun_dir).to_track_quat('-Z','Y').to_euler()
    groups[9].objects.link(sun)
    for name,w in [('GAME · 100 px per metre',32),('WORK · Splayed returns',37)]:
        cam=bpy.data.cameras.new(name)
        cam.type='ORTHO'
        cam.ortho_scale=w
        v=bpy.data.objects.new(name,cam)
        groups[9].objects.link(v)
        if w==32:
            v.location=centre-toward*51
            v.rotation_euler=Matrix((right,up,-toward)).transposed().to_euler()
            sc.camera=v
        else:
            v.location=(17,-36,17)
            v.rotation_euler=(Vector((0,-1.4,-1))-v.location).to_track_quat('-Z','Y').to_euler()
    sc['Godot registration']='Top left 20000,-420. Road centreline 21600,14. Camera GAME, 3200x1120.'
    sc['Sun vector']=list(sun_dir)


def limestone(c):
    return ink(pick(c.split()))
def masonry():
    # Tempered elliptical arch. Radial joints alternate through the barrel.
    vous='bc9e81 b69b87 cfaf88 a79080 c3a78c b7a38f b39880 c2a487'
    blocks='968779 897c72 9c8778 8f7d72 998571 a48c78 9c8b7b'
    mort=ink('776959')
    def arc(a,extra=0):
        return ((5.27+extra)*sin(a),-3.02+(2.15+extra)*cos(a))
    def full(label,quad,y0,y1,m,layer=ROAD,bev=.015):
        return prism(label,[(x,y0,z) for x,z in quad],[(x,y1,z) for x,z in quad],m,1,layer,bev)
    angles=[-.5*pi]
    for i in range(1,32):
        angles.append(pi*(i/31-.5)+(u(-.007,.007) if i not in [15,16] else 0))
    for i,(a,b) in enumerate(zip(angles,angles[1:])):
        outer=u(.493,.535) if i!=15 else .614
        # Core carries the deck; slightly recessed mortar, no see-through joints.
        x1,z1=arc(a,.08)
        x2,z2=arc(b,.08)
        full('Arch · continuous bedding',[(x1,z1),(x2,z2),(x2,-.065),(x1,-.065)],-2.689,2.65,mort,SOFFIT,0)
        p=[arc(a+.0015),arc(b-.0015),arc(b-.0015,outer),arc(a+.0015,outer)]
        for low,high in [(-2.876,-2.407),(2.37,2.75)]:
            full('Crown · lock' if i==15 else 'Ring · %02d'%i,p,
                 low+u(-.017,.015)-(.071 if i==15 else 0),high,
                 ink('d4b585') if i==15 else limestone(vous),ROAD if low<0 else SOFFIT,u(.014,.032))
        # Bell-mouth springing and a recessed second ring. At a downward angle
        # a straight barrel disappears behind its front edge: build the reveal.
        cuts=[(-2.44,-.016),(-1.78,-.418),(-1.05,-.829),(-.69,-.916),(.64,-.916),(1.75,-.916),(2.395,-.07)]
        for j,((low,d1),(high,d2)) in enumerate(zip(cuts,cuts[1:])):
            def inner(Y,d):
                quad=[arc(a+.001,d),arc(b-.001,d),arc(b-.001,.135),arc(a+.001,.135)]
                return [(x,Y,z) for x,z in quad]
            prism('Soffit · %02d / %d'%(i,j),inner(low,d1),inner(high,d2),limestone(blocks),1,SOFFIT,.009)
    # Side spandrels are cut against the outside of the ring, not through it.
    for sign in [-1,1]:
        def limit(z):
            return 5.77*sqrt(max(0,1-((max(-3.02,z)+3.02)/2.65)**2))
        slab('Core · under spring',*sorted([sign*5.32,sign*8.55]),-2.681,2.643,-3.86,-.056,mort,2,ROAD,0)
        for row in range(8):
            top=-.21-row*.405
            bottom=top-.405
            x=limit(top)
            boundary=limit(bottom)
            k=0
            while x<8.5:
                end=min(8.55,max(x+u(.62,1.29),boundary+.37))
                if end>8.18:end=8.55
                if k==0:
                    curve=[(sign*(limit(bottom+.008+v*.389)+.011),bottom+.008+v*.389) for v in [0,.25,.5,.75,1.]]
                else:curve=[(sign*(x+.01),bottom+.01),(sign*(x+.01),top-.009)]
                outline=curve+[(sign*(end-.009),top-.009),(sign*(end-.009),bottom+.008)]
                for low,high in [(-2.755-u(0,.042),-2.57),(2.57,2.74)]:
                    prism('Spandrel · '+str(row),[(X,low,Z) for X,Z in outline],[(X,high,Z) for X,Z in outline],limestone(blocks),2,ROAD,u(.01,.022))
                x=end
                k+=1
        # Return is a masonry volume, keyed into the existing 31-voussoir arch.
        # Each coping slab pitches down and bends in plan as the wall turns.
        # The east bank wraps over its tail rather than deleting a front face.
        length=4.53 if sign>0 else 3.17
        def ref(t):
            return (sign*(6.73+t*length),
                    -2.87-(2.18 if sign>0 else 1.77)*t-(.67 if sign>0 else .58)*t*t,
                    -.174-(.94 if sign>0 else .76)*t-.27*t*t)
        def frame(t,normal=0.,batter=0.):
            x,y,z=ref(t)
            d=Vector((sign*length,-(2.18 if sign>0 else 1.77)-(1.34 if sign>0 else 1.16)*t))
            inward=Vector((-d.y*sign,d.x*sign)).normalized()
            return (x+inward.x*normal+batter*.09*sign,y+inward.y*normal-batter*.13,z)
        def wall(label,a,b,lo,hi,m,width,cap=False):
            # Earth side carries farther into the drive; outer side faces the water.
            f=[]
            for level in [lo,hi]:
                tmp=[]
                for t,d in [(a,-1),(b,-1),(b,1),(a,1)]:
                    x,y,z=frame(t,d*width*(1.15 if d>0 else 1.),max(0.,-level)*.55)
                    tmp.append((x,y,max(-4.23,z+level)))
                f.append(tmp)
            return prism(label,*f,m,4,WING,.035 if cap else .014)
        wall('Wing · buried heart',0.,1.,-4.45,-.152,mort,.399)
        for row in range(9):
            t=-.029 if row%2==0 else 0.
            while t<.999:
                b=min(1.,t+u(.59,1.04)/length)
                if b>.91:b=1.
                z=-.25-row*.388
                wall('Wing · battered course %02d'%row,max(0.,t)+.002,b-.003,z-.382,z+.01,limestone(blocks),.43+.009*row)
                t=b
        stitches=[0.,.129,.287,.447,.62,.794,1.] if sign>0 else [0.,.201,.446,.679,1.]
        for j,(a,b) in enumerate(zip(stitches,stitches[1:])):
            wall('Wing · raking coping %02d'%j,a+.002,b-.002,-.23,.028-len(stitches)*.004,limestone(vous),.515,True)
        for j in range(4):
            a=4.93-j*.044
            x1,x2=sorted((sign*a,sign*(6.72+j*.09)))
            slab('Springing · battered footing no. %d'%j,x1,x2,-3.18-j*.156,2.82,-3.0-j*.301,-2.738-j*.301,limestone(blocks),2,WING,.035,.101)
        # Two weathered blocks at the water line. This keyed witness course
        # was built through the lowest trough, not painted onto the water.
        if sign>0:
            ex,ey,ez=STONE
            stone=ink('ac9079')
            seam_z=ez+.011
            slab('Gauge · east submerged pedestal',ex-.12,ex+1.14,ey-.02,-3.72,ez-.63,seam_z-.028,ink('8d7770'),4,GAUGE,.02,.065)
            slab('Gauge · seam (east)',ex-.049,ex+.99,ey-.013,-3.62,seam_z-.027,seam_z+.009,ink('78615e'),4,GAUGE,.004,.018)
            slab('Gauge · scar and arris (east)',ex-.036,ex+1.15,ey-.033,-3.43,seam_z+.003,ez+.237,stone,4,GAUGE,.023,.073)
            slab('Gauge · inner bedding',ex+.31,ex+1.19,ey+.14,-3.11,ez-.80,ez+.41,mort,4,WING,.03,.1)
    # Locking voussoir carries a small, weatherworn, gilded mason's daisy.
    for i in range(6):
        a=i*pi/3.
        lathe('Rubbing · petal',(.047*sin(a),-2.948,-.54+.047*cos(a)),(.127*sin(a),-2.952,-.54+.127*cos(a)),.025,.045,ink('997a56'),1,ROAD,6)
    lathe('Rubbing · heart',(0,-2.94,-.54),(0,-2.99,-.54),.042,.049,ink('d6b178'),1,ROAD)

def pavers():
    # Irregular eroded bed retreats away from the visible outer tread joints.
    base=[(-8.58,-2.834),(8.24,-2.834),(8.97,-2.42),(9.53,-1.65),
          (9.62,.64),(9.24,1.89),(8.57,2.795),(-8.7,2.795),(-9.43,1.82),(-9.51,-1.38)]
    prism('Tread · tapered mortar',[(x,y,-.234) for x,y in base],
          [(x,y,-.052) for x,y in base],ink('8e7862','umber'),3,ROAD,.025)
    # Non-identical coursing. The edge stones project beyond the apron.
    for j,(y1,y2) in enumerate([(-2.947,-2.48),(-2.48,-1.60),(-1.60,-.66),(-.66,.24),(.24,1.18),(1.18,2.12),(2.12,2.83)]):
        edge=j==0 or j==6
        a=[-8.45,-8.93,-9.09,-9.60,-9.47,-8.90,-8.31][j]
        stop=[8.4,8.94,9.32,9.66,9.21,9.07,8.63][j]
        while a<stop-.1:
            b=min(a+u(.68,1.22),stop)
            if b>stop-.42:b=stop
            if edge:
                z=u(.037,.056) if j==0 else u(.089,.115)
                m=limestone('b8a48a c6ac8d cab395 a89079 b6a28b cbb08e')
            else:
                z=u(-.015,.009)
                m=limestone('b89d80 b09882 b49c86 baa285 b8a183 b19982 a98e79 b99b7c')
            front=y1-(u(-.008,.034) if j==0 else -.01)
            slab('Verge · near lip' if edge else 'Flag · staggered',a+.006,b-.006,front,y2-.01,
                 -.215 if edge else -.08,z,m,3,ROAD,u(.013,.026) if edge else .009,u(.039,.12))
            a=b
    # A shadow shelf supports the near lip, with occasional drainage slots.
    for j in range(19):
        x=-8.47+.885*j
        slab('Drip stone',x+.007,x+.878,-2.847,-2.59,-.282,-.207,ink('927e70'),3,ROAD,.012)
        if j in [1,4,13,16]:
            slab('Scupper',x+.14,x+.39,-2.866,-2.84,-.263,-.207,ink('554747'),3,ROAD,.007)
    # Earth is geometrically above the stone, not a translucent orange patch.
    for side in [-1,1]:
        sign=side
        n=39
        def line(k):
            Y=-2.96+k*5.89/(n-1)
            run=8.68+.3*sin(Y*2.5+.71*sign)+.28*cos(Y*5.7)+.09*sin(Y*10)
            if sign>0:run-=.13
            return Y,run
        pts=[]
        faces=[]
        for i in range(n):
            y,x=line(i)
            for j in range(16):
                X=x+(13.74-x)*j/15
                Z=(.019+u(-.009,.013))*(1 if j else .5)+.093*max(0,abs(y)-2.25)
                if X>10.4 and sign<0:Z+=(X-10.4)*.091
                if X>13. and sign>0:Z-=(X-13)*.173
                pts.append((sign*X,y,Z))
                if i and j:
                    a=i*16+j
                    face=(a-17,a-16,a,a-1)
                    faces.append(face if sign>0 else face[::-1])
        obj('Wheel path · eroded edge',pts,faces,ink('b79868','umber'),3,ROAD,open_surface=True)
        for i in range(46):
            y=u(-2.6,2.6)
            x=sign*u(8.,10.53)
            chips('Tread · embedded',x,y,.009,u(.027,.15),u(.06,.22),u(.016,.048),limestone('a28a69 c5a480 b99872 9e815d'),ROAD)


def fence():
    oak=ink('705039','oak')
    weather=ink('835f42','oak')
    foot=ink('604535','oak')
    iron=ink('534749','metal')
    gleam=ink('aa7b45','metal')
    Y=2.43
    P=[-7.24,-5.45,-3.65,-1.83,0,1.83,3.65,5.45,7.24]
    for i,x in enumerate(P):
        end=i==0 or i==8
        width=.26 if end else .177
        H=1.49 if end else 1.31
        for j,(d,a,b) in enumerate([(.27,.082,.177),(.216,.179,.325),(.24,.317,.372)]):
            if not end:d*=.815
            slab('Mortise · plinth',x-d,x+d,Y-d,Y+d,a,b,limestone('9c886f bfa081 ad9175'),5,RAIL,.018,.035)
        beam('Oak · upright',(x,Y,.297),(x,Y,H),width,width,oak,5,.013)
        for z in [.39,.49,H-.132]:
            d=width*.5+.014
            slab('Wrought collar',x-d,x+d,Y-d,Y+d,z,z+.051,iron,5,RAIL,.005,.013)
            lathe('Bronze pin',(x,Y-d,z+.026),(x,Y-d-.027,z+.026),.021,.017,gleam)
        q=width*.5+.036
        slab('Oak · end grain',x-q,x+q,Y-q,Y+q,H-.02,H+.046,weather,5,RAIL,.009,.032)
        if end:
            # Lantern grows from the actual corner post. Bracket, foot, cage, cowl, finial.
            def profile(name,z,h,lo,hi,m,k=8):
                return lathe(name,(x,Y,z),(x,Y,z+h),lo,hi,m,6,RAIL,k)
            profile('Iron · foot',1.523,.091,.172,.146,iron)
            profile('Iron · spindle',1.60,.141,.079,.052,iron)
            profile('Lamp · saucer',1.72,.089,.09,.266,iron)
            profile('Lamp · brass return',1.802,.034,.264,.253,gleam)
            profile('Lamp · amber glass',1.822,.356,.179,.234,ink('ffd07e','lamp'),6)
            for j in range(6):
                a=(j+.5)*pi/3.
                lathe('Lamp · stile',(x+.196*cos(a),Y+.196*sin(a),1.814),
                      (x+.246*cos(a),Y+.246*sin(a),2.192),.021,.023,iron,6,RAIL,6)
            profile('Lamp · hood lip',2.171,.06,.295,.301,iron)
            profile('Lamp · roof',2.23,.126,.301,.114,iron)
            profile('Lamp · ventilator',2.352,.062,.086,.086,gleam)
            profile('Lamp · flue cap',2.409,.037,.118,.084,iron)
            profile('Lamp · finial',2.432,.139,.047,.015,iron)
            profile('Lamp · bead',2.543,.041,.052,.019,gleam)
    for i,(a,b) in enumerate(zip(P,P[1:])):
        for z,width,m in [(.419,.086,foot),(1.134,.136,weather)]:
            beam('Through-rail',(a,Y,z),(b,Y,z),width,width+.021,m)
        for t in (.25,.5,.75):
            X=a+(b-a)*t
            beam('Pale',(X,Y,.443),(X,Y,1.111),.064,.068,oak)
            if t==.5:
                lathe('Carved pendant',(X,Y,.765),(X,Y,.918),.043,.094,weather)
                lathe('Carved pendant',(X,Y,.918),(X,Y,1.024),.094,.047,weather)
        for x,sgn in [(a,1),(b,-1)]:
            beam('Knee brace',(x,Y, .812),(x+sgn*.341,Y,1.119),.078,.099,foot)
        if i in [0,7]:
            X=a if i==0 else b
            beam('Holdfast · buried strut',(X,Y-.574,.093),(X,Y, .78),.079,.088,iron)
            slab('Holdfast · anchor',X-.073,X+.073,Y-.711,Y-.476,.003,.102,iron,5,RAIL,.014,.027)

def terrain():
    # A single surveyed mesh in cross-sections. Wet shelves and dry banks
    # never have unrelated x masks or a seam at the mean water elevation.
    ys=np.unique(np.r_[np.linspace(-24.,-10.,30),np.linspace(-10.,-2.,65),
                       np.linspace(-2.,3.,25),np.linspace(3.,25.5,56)])
    offsets=[-17.,-14.,-11.,-8.,-6.45,-5.56,-4.7,-4.1,-3.4,-2.9,-2.58,-2.3,-2.08,
             -1.82,-1.65,-1.47,-1.26,-1.08,-.86,-.66,-.44,-.22,0.,
             .22,.44,.66,.86,1.08,1.26,1.47,1.65,1.82,2.08,2.3,2.58,2.9,3.4,4.1,4.7,5.56,6.45,8.,11.,14.,17.]
    pos=[]
    faces=[]
    shades=[]
    soils={
        'bed':'5d5c60 686564 696764 666461 6a6660 5d625d',
        'silt':'846952 816e5d 7b6e5f 806b5c 796759 806e5f',
        'bank':'695343 705a4d 6d594c 755f51 695748 6a5946',
        'loam':'795f45 7b6549 7d654d 776148 7e6548 7e6448',
        'grass':'7a7e42 797d44 808145 85854a 85884d 7b7f46'}
    ids={k:[ink(c,'heath' if k=='grass' else 'umber') for c in v.split()] for k,v in soils.items()}
    for j,y in enumerate(ys):
        l,r=limits(y)
        width=offsets[-1]
        for k,d in enumerate(offsets):
            x=(l+d if d<0 else r+d) if d!=0 else (l+r)*.5
            # Nine samples across the actual wet reach, not one giant quad.
            if abs(d)<3.4:
                x=(l+r)*.5+d*((r-l)*.5+3.4)/3.4
            else:x=(l+d if d<0 else r+d)
            y0=y+.025*sin(j*1.239+k*.71)
            x+=.051*sin(k*1.618+y*2.832)
            z=bed(x,y0)
            # Cap major land on the accessible tread. The texture handoff
            # occurs farther out; no artistic override inside the confluence.
            if abs(x)>8.1 and -3.8<y0<3.7:
                road=.011+.30*max(0.,(-x-12.)*.31)**1.112-.256*max(0.,x-13.)*.57
                rise=step(8.1,11.1,abs(x))*step(-3.8,-2.7,y0)*step(3.7,2.77,y0)
                z=z*(1-rise)+(road-.087+sin(x*1.12)*.026)*rise
            # Deep floodplain continues invisibly beneath the distant overlap.
            if y0>9.:
                z-=step(9.,22.,y0)*.163
            if y0<0.:
                foot=step(8.54,10.95,abs(x))*step(15.8,11.37,abs(x))
                z+=.46*foot*exp(-((y0+3.62)/.91)**2)
            pos.append((x,y0,z))
            if not (j and k):continue
            n=j*len(offsets)+k
            q=n-len(offsets)
            faces.extend([(q-1,q,n),(q-1,n,n-1)])
            h=sum(pos[i][2] for i in (q-1,q,n,n-1))*.25
            k0='bed' if h<MEAN-.52 else 'silt' if h<MEAN+.28 else 'bank' if h<MEAN+1.28 else 'loam' if h<MEAN+2.18 or abs(y0)<2.85 else 'grass'
            c=int(clamp(.45+.17*sin(y*1.28+x*1.42)+.15*cos(x*3.16+y*.73)+.21*u(-1,1))*6)
            shades.extend([ids[k0][min(c,5)]]*2)
    floor=obj('Alluvium · asymmetric continuous section',pos,faces,ids['loam'][1],7,BED,open_surface=True)
    materials=list(dict.fromkeys(shades))
    floor.data.materials.clear()
    for m in materials:floor.data.materials.append(m)
    for p,m in zip(floor.data.polygons,shades):p.material_index=materials.index(m)
    rocks='8c8172 827668 6b6766 918276 756c66 9a8974 76675d'
    for i in range(413):
        y=u(-21.4,10.2)
        l,r=limits(y)
        if i%3:
            sign=-1 if i%2 else 1
            offset=u(-1.93,3.54) if sign>0 else u(-1.31,2.8)
            x=(l if sign<0 else r)+sign*offset
            if abs(y)<3.4 and abs(x)>4.63:continue
            h=u(.041,.24) if offset<1.2 else u(.059,.32)
            w=u(.104,.39) if offset<.63 else u(.12,.48)
        else:
            x=u(l+.3,r-.1)
            w=u(.07,.32)
            h=u(.041,.115)
        if hypot(x-PEBBLE[0],y-PEBBLE[1])<.88 or hypot(x-STONE[0],y-STONE[1])<.72:continue
        z=bed(x,y)
        chips('Alluvium · embedded stone',x,y,z+h*.10,w,w*u(.52,1.43),h,limestone(rocks),BANK)
    # Flattened cobble has a dry near crest, a submerged lower face and a
    # small visible shoulder at the same elevation as the witness seam.
    x,y,z=PEBBLE
    chips('Gauge · half immersed eastern cobble',x,y,z-.171,.426,.333,.295,ink('b4a18a'),COBBLE)
    x,y,z=WEST
    chips('Eddy · west shoulder',x,y,z-.234,.391,.57,.432,ink('948878'),BANK)
    # Probe sea-level visibility. Excluded in the dry beauty; retained in
    # editable source. This is geometry for cast shadows, not playable water.
    probe=slab('Diagnostic · water shadow receiver',-15.,15.,-32.,24.57,MEAN-.013,MEAN,ink('a7a5ae','water'),8,WATER,0)
    probe.hide_render=True

def passes():
    v=sc.view_layers[0]
    for k in ('diffuse_direct','diffuse_color','ambient_occlusion','z','normal','position','material_index','object_index'):
        setattr(v,'use_pass_'+k,True)
    v.update_render_passes()
    t=bpy.data.node_groups.new('Separated paint','CompositorNodeTree')
    sc.compositing_node_group=t
    src=t.nodes.new('CompositorNodeRLayers')
    src.scene=sc
    src.location=(-300,0)
    dst=t.nodes.new('CompositorNodeOutputFile')
    dst.location=(195,-100)
    dst.name='Gouache · passes'
    dst.format.media_type='IMAGE'
    dst.format.file_format='OPEN_EXR'
    dst.format.color_depth='16'
    dst.directory='//../exports/dawn/ford_rework/bake/'
    dst.file_name=''
    dst.save_as_render=False
    dst.file_output_items.clear()
    keys={'Image':'paint','Alpha':'alpha','Depth':'depth','Normal':'normal','Position':'xyz',
          'Object Index':'plate','Material Index':'material','Diffuse Color':'albedo',
          'Diffuse Direct':'direct','Ambient Occlusion':'occlusion'}
    for a in src.outputs:
        if a.enabled and a.name in keys:
            item=dst.file_output_items.new('RGBA',keys[a.name])
            t.links.new(a,dst.inputs[item.name])
    t.interface.new_socket(name='Result',in_out='OUTPUT',socket_type='NodeSocketColor')
    result=t.nodes.new('NodeGroupOutput')
    result.location=(208,120)
    t.links.new(src.outputs[0],result.inputs[0])

def render():
    sc.camera=next(q for q in bpy.data.objects if q.name.startswith('GAME'))
    sc.render.resolution_x,sc.render.resolution_y=(3200,1120) if args.draft else (4800,1680)
    sc.cycles.samples=6 if args.draft else 20
    file=sc.compositing_node_group.nodes['Gouache · passes']
    def save_passes(dest,keep=None):
        dest.mkdir(exist_ok=True,parents=True)
        file.directory=str(dest)
        bpy.ops.render.render()
        for inp in file.file_output_items:
            name=inp.name
            if keep is not None and name not in keep:continue
            pic=bpy.data.images.load(str(dest/(name+'.exr')),check_existing=False)
            pic.alpha_mode='CHANNEL_PACKED'
            w,h=pic.size
            ar=np.empty(w*h*4,dtype=np.float32)
            pic.pixels.foreach_get(ar)
            a=ar.reshape(h,w,4)[::-1]
            if name in ['alpha','depth','plate','material','occlusion']:a=a[:,:,0]
            else:a=a[:,:,:3]
            np.save(dest/(name+'.npy'),a.astype(np.float16))
            bpy.data.images.remove(pic)
    if args.resume_optics:
        assert args.edited and args.reflect and (out/'xyz.npy').is_file() and (out/'shadow_probe'/'plate.npy').is_file()
    else:
        save_passes(out)
        np.save(out/'sun.npy',np.asarray(sc['Sun vector'],dtype='f'))
    probe=next(o for o in sc.objects if o.name=='Diagnostic · water shadow receiver')
    if args.reflect:
        # Real direct light on the reference surface with the same occluders.
        probe.hide_render=False
        sc.render.resolution_x,sc.render.resolution_y=3200,1120
        sc.cycles.samples=8 if args.draft else 12
        if not args.resume_optics:
            save_passes(out/'shadow_probe',{'direct','plate'})
        probe.hide_render=True
        sc.render.use_compositing=False
        for m in bpy.data.materials:
            if not m.use_nodes:continue
            t=m.node_tree
            n=t.nodes
            output=next((q for q in n if q.type=='OUTPUT_MATERIAL'),None)
            if not output or not output.inputs[0].links:continue
            original=output.inputs[0].links[0].from_socket
            basis=n.new('ShaderNodeNewGeometry')
            xyz=n.new('ShaderNodeSeparateXYZ')
            check=n.new('ShaderNodeMath');check.operation='GREATER_THAN'
            check.inputs[1].default_value=MEAN-.002
            gone=n.new('ShaderNodeBsdfTransparent')
            m0=n.new('ShaderNodeMixShader')
            for a,b in [(basis.outputs['Position'],xyz.inputs[0]),(xyz.outputs['Z'],check.inputs[0]),
                        (gone.outputs[0],m0.inputs[1]),(original,m0.inputs[2]),(check.outputs[0],m0.inputs[0]),
                        (m0.outputs[0],output.inputs[0])]:t.links.new(a,b)
            m['_reflection_override']=m0.name
        c=sc.camera
        oldloc=c.location.copy()
        oldrot=c.rotation_euler.copy()
        refl=lambda v:Vector((v.x,v.y,-v.z))
        c.location.z=2*MEAN-oldloc.z
        c.rotation_euler=Matrix((refl(right),-refl(up),-refl(toward))).transposed().to_euler()
        sc.cycles.transparent_max_bounces=32
        sc.cycles.samples=7 if args.draft else 14
        sc.cycles.use_denoising=True
        sc.render.film_transparent=True
        sc.render.filepath=str(out/'mirror_flipped.png')
        bpy.ops.render.render(write_still=True)
        c.location=oldloc
        c.rotation_euler=oldrot
        for m in bpy.data.materials:
            if '_reflection_override' not in m:continue
            t=m.node_tree
            mix0=t.nodes[m['_reflection_override']]
            src=mix0.inputs[2].links[0].from_socket
            target=mix0.outputs[0].links[0].to_socket
            t.links.new(src,target)
            t.nodes.remove(mix0)
            del m['_reflection_override']
    if args.view:
        sc.camera=next(q for q in bpy.data.objects if q.name.startswith('WORK'))
        sc.render.resolution_x=2520
        sc.render.resolution_y=1376
        sc.render.use_compositing=False
        sc.render.film_transparent=False
        sc.cycles.samples=12 if args.draft else 16
        sc.cycles.use_denoising=True
        sc.render.filepath=str(out/'oblique.png')
        bpy.ops.render.render(write_still=True)
if not args.edited:
    initialize()
    masonry()
    pavers()
    fence()
    terrain()
    passes()
    sc.render.resolution_x,sc.render.resolution_y=4800,1680
    sc.cycles.samples=20
    sc.render.filepath='//../exports/dawn/ford_rework/bake/preview.png'
    meshes=[o.data for o in bpy.data.objects if o.type=='MESH']
    print('MESHES',len(meshes),'VALIDATION changed',sum(m.validate() for m in meshes),flush=True)
    print('PROJECTION right',right,'up',up,flush=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(root/'art/dawn_crossing.blend'),compress=True)
if not args.model_only:render()
