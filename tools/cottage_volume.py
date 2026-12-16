"""Blender 5.2: -b --factory-startup -P tools/cottage_volume.py -- draft|final|bake
All distances in metres. The front doorway is at the origin, +Z is up.
"""
import bpy,math,sys,runpy,random,bmesh
from pathlib import Path
from mathutils import Vector,Matrix
from math import sin,cos,pi,radians
base=Path(__file__).resolve().parent
folder=base.parent/'exports/dawn'
art=base.parent/'godot_project/opening/art'
mode=sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.name='白桦村 · 小红帽的家'
sc.render.engine='CYCLES'
sc.cycles.samples=9
sc.cycles.max_bounces=4
sc.cycles.transparent_max_bounces=12
sc.cycles.use_denoising=True
sc.render.film_transparent=True
sc.render.image_settings.color_mode='RGBA'
sc.render.resolution_percentage=100
sc.view_settings.view_transform='AgX'
sc.view_settings.look='AgX - Medium High Contrast'
sc.view_settings.exposure=.42
sc.world=bpy.data.worlds.new('Morning sky')
sc.world.color=(.43,.55,.73)
random.seed(539)
def group(name):
    global coll
    coll=bpy.data.collections.new(name)
    sc.collection.children.link(coll)
def obj(name,data):
    o=bpy.data.objects.new(name,data)
    coll.objects.link(o)
    return o
def rgb(h):return tuple((v/255)**2.2 for v in bytes.fromhex(h))+(1.,)
def color(h,grain=0,rough=.74):
    m=bpy.data.materials.new(h)
    m.use_nodes=True
    m.diffuse_color=rgb(h)
    nt=m.node_tree
    p=nt.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=rgb(h)
    p.inputs['Roughness'].default_value=rough
    if grain:
        def node(name,x,y):
            n=nt.nodes.new('ShaderNode'+name);n.location=(x,y);return n
        tex=node('TexCoord',-1050,0)
        scale=node('VectorMath',-820,0);scale.operation='MULTIPLY'
        scale.inputs[1].default_value=(4,4,.38) if grain==1 else ((.38,4,4) if grain==2 else (1,1,1))
        nt.links.new(tex.outputs['Object'],scale.inputs[0])
        n=node('TexNoise',-600,0)
        nt.links.new(scale.outputs[0],n.inputs[0])
        n.inputs['Scale'].default_value=7 if grain<3 else 17
        n.inputs['Detail'].default_value=4
        n.inputs['Roughness'].default_value=.65
        ramp=node('ValToRGB',-360,200)
        for e,t,f in zip(ramp.color_ramp.elements,[.27,.74],[.42,1.32] if grain<3 else [.65,1.18]):
            e.position=t;e.color=tuple(a*f for a in rgb(h)[:3])+(1.,)
        nt.links.new(n.outputs[0],ramp.inputs[0])
        nt.links.new(ramp.outputs[0],p.inputs['Base Color'])
        b=node('Bump',-320,-140)
        b.inputs['Distance'].default_value=.015;b.inputs['Strength'].default_value=.28
        nt.links.new(n.outputs[0],b.inputs['Height']);nt.links.new(b.outputs[0],p.inputs['Normal'])
    return m
cream=color('f3d69f',3)
oak=color('804830',1);beam=color('74412a',2)
walnut=color('522d24',1);ash=color('bc7743',1)
blue=color('408082',1);blue2=color('29606b',2)
iron=color('382b30',0,.38)
gold=color('e5a442',0,.32)
gold.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value=.72
rock=[color(h,3) for h in ['94857b','988775','837376','81756a','a79683']]
slate=color('534b50',3)
linen=color('ffe4c0',3)
pane=color('9ccbd7')
nt=pane.node_tree
p=nt.nodes.get('Principled BSDF')
p.inputs['Roughness'].default_value=.14
passage=nt.nodes.new('ShaderNodeBsdfTransparent');passage.location=(-200,350)
mix=nt.nodes.new('ShaderNodeMixShader');mix.location=(270,200)
mix.inputs[0].default_value=.075
nt.links.new(passage.outputs[0],mix.inputs[1]);nt.links.new(p.outputs[0],mix.inputs[2])
nt.links.new(mix.outputs[0],nt.nodes.get('Material Output').inputs[0])
def mesh(name,vs,fs,mat,bevel=0):
    data=bpy.data.meshes.new(name)
    data.from_pydata(vs,[],fs)
    data.materials.append(mat)
    o=obj(name,data)
    if bevel:
        b=o.modifiers.new('Soft edge','BEVEL')
        b.width=bevel;b.segments=2;b.harden_normals=True
    return o
def block(name,pos,size,mat,b=.012):
    w,d,h=[n/2 for n in size]
    v=[(x,y,z) for z in (-h,h) for x,y in [(-w,-d),(w,-d),(w,d),(-w,d)]]
    f=[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    o=mesh(name,v,f,mat,min(b,w*.65,d*.65,h*.65));o.location=pos
    return o
def peg(name,pos,rad,mat):
    data=bpy.data.meshes.new(name)
    bm=bmesh.new();bmesh.ops.create_icosphere(bm,subdivisions=2,radius=rad)
    bm.to_mesh(data);bm.free()
    data.materials.append(mat)
    o=obj(name,data);o.location=pos
    return o
# Each wall has an outward-facing local -Y. Build around openings.
def wall(name,center,angle,length,windows,entry=False):
    group(name)
    origin=Vector(center)
    rot=Matrix.Rotation(angle,3,'Z')
    def place(o):
        o.location=origin+rot@o.location
        o.rotation_euler=(rot@o.rotation_euler.to_matrix()).to_euler()
        return o
    def box(tag,x,y,z,w,d,h,m,b=.012):
        return place(block(tag,(x,y,z),(w,d,h),m,b))
    def rail(tag,a,b,y,width,depth,m):
        dx=b[0]-a[0];dz=b[1]-a[1]
        o=block(tag,((a[0]+b[0])/2,y,(a[1]+b[1])/2),(math.hypot(dx,dz),depth,width),m)
        o.rotation_euler.y=-math.atan2(dz,dx)
        return place(o)
    half=length/2
    side=length<6
    holes=[]
    for x,w in windows:holes.append((x-w/2,x+w/2,1.48,3.04))
    if entry:holes.append((-.79,.79,0,2.69))
    last=-half
    for l,r,b,t in sorted(holes)+[(half,half,0,3.85)]:
        if l>last:box('抹灰墙',.5*(last+l),.115,1.925,l-last,.23,3.85,cream,0)
        if b:box('窗下墙',.5*(l+r),.115,b/2,r-l,.23,b,cream,0)
        if t<3.85:box('过梁墙',.5*(l+r),.115,(t+3.85)/2,r-l,.23,3.85-t,cream,0)
        last=r
    if side:
        v=[(x,y,z) for y in (0,.2) for x,z in [(-half,3.85),(half,3.85),(0,6.75)]]
        place(mesh('三角山墙',v,[(0,1,2),(3,5,4),(1,0,3,4),(2,1,4,5),(0,2,5,3)],cream))
        for x in [-1.75,-.92,0,.92,1.75]:
            h=2.9-abs(x)*2.9/half
            box('山墙柱',x,-.044,3.85+h/2,.135,.14,h,beam)
        for sign in [-1,1]:
            rail('斜梁',(0,4.13),(sign*1.24,5.26),-.04,.13,.13,oak)
            rail('檐口',(0,6.67),(sign*2.75,3.8),-.06,.2,.18,beam)
    box('石基砂浆',0,.12,-.68,length,.32,1.36,slate,0)
    for j in range(6):
        x=-half
        while x<half-.01:
            w=random.uniform(.61,.96)
            if half-x-w<.34:w=half-x
            if not entry or x+w<-.84 or x>.84 or j>=2:
                box('砌石',x+w*.5,-.022,.633-.36*j,w-.014,random.uniform(.17,.23),.353,random.choice(rock),.032)
            x+=w
    for a,b in ([(-half,-.81),(.81,half)] if entry else [(-half,half)]):
        box('地袱',(a+b)/2,-.054,.89,b-a,.177,.152,beam)
    for x in ([-half+.075,half-.075] if side else [-5.8,-1.94,1.94,5.8]):
        box('柱',x,-.045,2.28,.19,.177,2.95,oak)
        for k in [-1,1]:
            if abs(x+k*.62)<half:
                rail('榫撑',(x,2.69),(x+k*.58,3.43),-.024,.12,.135,beam)
    for z in [3.46,3.73]:box('横梁',0,-.052,z,length,.19,.182,beam)
    for x,w in windows:
        # Inset glazing, mullions and deep mouldings on both faces.
        box('玻璃',x,.11,2.26,w,.019,1.56,pane,.002)
        for k in [-1,1]:
            box('窗框',x+k*w*.5,.061,2.26,.105,.37,1.65,walnut)
            box('窗框线脚',x+k*(w*.5-.06),-.09,2.26,.028,.04,1.55,ash)
            for j in range(5):
                X=x+k*(w*.5-.04-j*.049)
                box('亚麻帘',X,.27+.032*sin(j*2),2.26,.059,.046,1.56,linen,.018)
            X=x+k*(w*.5+.32)
            for i in range(4):box('百叶窗板',X+(i-1.5)*.116,-.055,2.26,.113,.077,1.46,blue)
            for z in [1.72,2.8]:
                box('窗板横档',X,-.12,z,.49,.066,.079,blue2)
                for sign in [-1,1]:place(peg('铆钉',(X+sign*.172,-.158,z),.022,iron))
            rail('窗板斜档',(X-k*.17,1.76),(X+k*.17,2.76),-.12,.068,.06,blue2)
        box('中梃',x,.032,2.26,.061,.135,1.56,beam)
        box('窗棂',x,.024,2.42,w,.115,.065,beam)
        box('上框',x,.045,3.04,w+.26,.36,.13,walnut)
        box('窗台',x,.005,1.48,w+.28,.48,.105,beam)
        for k in [-1,1]:box('托木',x+.39*k*w,-.14,1.27,.105,.25,.33,oak)
wall('01 · 门面',(0,0,0),0,11.8,[(-3.65,1.58),(3.65,1.58)],True)
wall('02 · 东墙',(5.9,2.8,0),pi/2,5.6,[(0,1.46)])
wall('03 · 西墙',(-5.9,2.8,0),-pi/2,5.6,[(0,1.46)])
wall('04 · 后墙',(0,5.6,0),pi,11.8,[(-3.68,1.44),(0,1.36)])
group('庭院 · 石砌花床')
soil=color('513325',3)
for sign in [-1,1]:
    block('花床土',(sign*3.895,-.36,-.49),(4.29,.62,.46),soil)
    for row in range(3):
        for i in range(7):
            block('花床围石',(sign*(1.99+.62*i),-.687,-.399-.323*row),(.613,.155,.319),random.choice(rock),.03)
        for x in [1.69,6.068]:
            block('收边石',(sign*x,-.34,-.399-.323*row),(.16,.642,.319),random.choice(rock),.03)
block('花床土',(6.24,2.8,-.52),(.63,5.63,.54),soil)
for row in range(3):
    for i in range(9):
        block('花床围石',(6.546,.31+.625*i,-.399-.323*row),(.155,.62,.319),random.choice(rock),.03)
    for y in [-.052,5.635]:
        block('收边石',(6.23,y,-.399-.323*row),(.62,.155,.319),random.choice(rock),.03)
group('05 · 门廊')
block('基座',(0,2.8,-.66),(11.49,5.27,1.31),slate)
for k in [-1,1]:
    block('门框',(.865*k,.02,1.38),(.17,.43,2.85),oak)
    block('石墩',(.876*k,-.025,.19),(.263,.5,.38),rock[0],.03)
    block('门楣托臂',(k*.88,-.36,2.77),(.15,1.05,.159),beam)
    block('托臂斜撑',(k*.88,-.42,2.53),(.139,.70,.126),walnut).rotation_euler.x=-.65
block('横楣',(0,-.08,2.77),(2.4,.42,.22),beam)
block('门槛',(0,-.205,.0),(1.81,.80,.131),rock[4])
for j in range(5):
    for k in (-1,0,1):
        block('门阶',(.949*k,-.78-.308*j,-.665-.107*j),(.944,.318,1.304-.214*j),rock[(k+j)%5],.023)
block('檐底',(0,-.465,3.06),(2.63,1.11,.115),walnut).rotation_euler.x=.37
for j in range(3):
    for i in range(9):
        block('门廊陶瓦',((i-4)*.299,-.885+j*.348,2.98+j*.15),(.295,.463,.084),color(random.choice(['974937','b55839','ab4931']),3),.022).rotation_euler.x=.32
# Small, warm porch lantern.
lamp=color('ffbd55')
p=lamp.node_tree.nodes.get('Principled BSDF')
p.inputs['Emission Color'].default_value=rgb('ffbe67');p.inputs['Emission Strength'].default_value=2.6
block('挂钩',(1.385,-.21,2.51),(.045,.48,.045),iron)
block('提环',(1.385,-.43,2.425),(.033,.033,.19),iron)
block('灯罩',(1.385,-.43,2.101),(.26,.26,.393),lamp)
for z in [1.897,2.31]:block('黄铜灯盖',(1.385,-.43,z),(.348,.348,.06),gold)
for i in [-1,1]:
    for j in [-1,1]:block('灯框',(1.385+i*.135,-.43+j*.135,2.1),(.023,.023,.40),iron)
group('06 · 铰链门')
hinge=obj('门轴 · Z旋转',None);hinge.location=(-.773,.086,.06)
hinge.empty_display_size=.09
for i in range(9):
    block('门板',(.086+.172*i,0,1.31),(.171,.107,2.616),ash if i%3==1 else oak).parent=hinge
for h in [.29,2.27]:
    block('穿带',(.77,-.082,h),(1.53,.079,.142),beam).parent=hinge
    block('铁合页',(.38,-.138,h),(.84,.05,.091),iron).parent=hinge
    for x in [.12,.34,.59,.76]:peg('黄铜钉',(x,-.17,h),.028,gold).parent=hinge
block('锁牌',(1.32,-.074,1.09),(.154,.045,.278),iron,.022).parent=hinge
peg('铜把手',(1.32,-.156,1.11),.092,gold).parent=hinge
group('07 · 屋内')
with bpy.data.libraries.load(str(folder/'kitchen.blend'),link=False) as (src,dst):
    dst.objects=[name for name in src.objects if not name.startswith(('Room ','End wall','Limewash','Loft','Joist','Wall stud','Rail'))]
for ob in dst.objects:
    if ob is None:continue
    if ob.name.startswith('Floorboards'):
        ob.scale.x=.966
        if ob.location.y<.16 or ob.location.y>5.36:continue
    if ob.type=='LIGHT' and ob.location.y<0:continue
    if ob.name.startswith(('Cupboard','Ceramic')) and ob.location.z>3.7:continue
    coll.objects.link(ob)
block('阁楼地板',(0,2.8,3.67),(11.53,5.41,.14),beam)


# The old cutaway contained a second dresser under an artificial ceiling.
# Keep only objects with headroom under the actual roof.
for ob in list(coll.objects):
    if ob.type=='MESH' and min((ob.matrix_basis@v.co).z for v in ob.data.vertices)>3.7:
        coll.objects.unlink(ob)
for name in ['roof','bloom']:
    module=base/f'cottage_{name}.py'
    if module.exists():runpy.run_path(str(module))['build']()
    else:assert mode=='draft',name
group('08 · 阳光与实机相机')
def aim(name,kind,pos,target,energy,tint,size):
    light=bpy.data.lights.new(name,kind)
    lamp=obj(name,light)
    lamp.location=pos
    lamp.rotation_euler=(Vector(target)-Vector(pos)).to_track_quat('-Z','Y').to_euler()
    light.energy=energy;light.color=tint
    if kind=='SUN':light.angle=size
    else:light.shape='DISK';light.size=size
aim('晨光','SUN',(-5,-8,9),(0,0,0),3.65,(1,.835,.64),.123)
aim('村口反光','AREA',(7,-7,5),(0,1,2),830,(1,.89,.77),8.)
aim('树下散射','AREA',(10,3,5),(5,2,2),350,(.82,.90,1.),7.)
aim('天光','AREA',(3,6,10),(0,1,3),1300,(.96,.94,1.),8.)
def camera(name,yaw,elevation,target,width):
    cam=obj(name,bpy.data.cameras.new(name))
    cam.data.type='ORTHO';cam.data.ortho_scale=width
    a,b=map(radians,(yaw,elevation))
    v=Vector((sin(a)*cos(b),-cos(a)*cos(b),sin(b)))
    cam.location=Vector(target)+v*35.
    cam.rotation_euler=(-v).to_track_quat('-Z','Y').to_euler()
    return cam
game=camera('01 · 门前',18,8,(0,0,3.5),18)
three=camera('02 · 斜面与窗台',33,22,(0,2.8,3.15),17.6)
back=camera('03 · 另一坡',-145,26,(0,2.8,3.15),17.6)
def setup(camera,w,h):
    sc.camera=camera;sc.render.resolution_x=w;sc.render.resolution_y=h
def still(path):
    sc.render.filepath=str(path)
    bpy.ops.render.render(write_still=True)
setup(three,1536,1120)
sc.render.filepath='//cottage_3d.png'
if mode=='draft':
    setup(three,880,640)
    sc.cycles.samples=4
    still(folder/'volume_draft.png')
else:
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            view=area.spaces.active
            view.overlay.show_overlays=False
            view.shading.color_type='MATERIAL'
            view.shading.show_cavity=True
            view.shading.cavity_type='WORLD'
            view.region_3d.view_location=Vector((0,2.8,3.15))
            view.region_3d.view_distance=15.
            view.region_3d.view_rotation=three.rotation_euler.to_quaternion()
            view.region_3d.view_perspective='ORTHO'
    for frame,deg in [(1,0),(30,94),(52,94),(82,0)]:
        hinge.rotation_euler.z=radians(deg)
        hinge.keyframe_insert(data_path='rotation_euler',frame=frame)
    sc.frame_start=1;sc.frame_end=82;sc.frame_set(1)
    print('Model objects:',len(sc.objects),flush=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(folder/'cottage_3d.blend'),compress=True)
    if mode=='final':
        still(folder/'cottage_3d.png')
        setup(back,1056,768)
        sc.cycles.samples=5
        still(folder/'cottage_reverse.png')

