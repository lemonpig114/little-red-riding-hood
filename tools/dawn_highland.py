"""blender -b -t 6 -P tools/dawn_highland.py. One unit = 100 opening pixels."""
import bpy as b, math, random
from pathlib import Path
from mathutils import Vector
from math import sin,cos,tau
b.ops.wm.read_factory_settings(use_empty=True)
b.context.preferences.filepaths.save_version=0
s=b.context.scene
s.render.engine='CYCLES'
s.cycles.samples=7
s.cycles.use_denoising=True
s.render.film_transparent=True
s.render.resolution_percentage=100
s.view_settings.view_transform='Standard'
s.world=b.data.worlds.new('Skylight')
s.world.color=(.37,.41,.49)
b.ops.object.light_add(type='SUN',rotation=(.5,-.62,-.45))
b.context.object.data.energy=2.65
b.context.object.data.angle=.19
b.ops.object.camera_add(location=(0,-12,0),rotation=(math.pi/2,0,0))
s.camera=b.context.object
s.camera.data.type='ORTHO'
s.camera.data.ortho_scale=8
s.render.resolution_x=1200
s.render.resolution_y=450
out=Path(__file__).resolve().parents[1]
r=random.Random(254)
u=r.uniform
def pigment(name,a,c):
    m=b.data.materials.new(name)
    m.use_nodes=True
    t=m.node_tree
    n=t.nodes.new('ShaderNodeTexNoise')
    n.inputs['Scale'].default_value=9
    n.inputs['Detail'].default_value=5
    t.links.new(t.nodes.new('ShaderNodeTexCoord').outputs['Object'],n.inputs[0])
    if name in ('Heartwood','Root bark'):
        grain=t.nodes.new('ShaderNodeVectorMath')
        grain.operation='MULTIPLY'
        grain.inputs[1].default_value=(.13,1.25,1.65)
        t.links.new(n.inputs[0].links[0].from_socket,grain.inputs[0])
        t.links.new(grain.outputs[0],n.inputs[0])
        n.inputs['Distortion'].default_value=.34
    ramp=t.nodes.new('ShaderNodeValToRGB')
    for e,h,p in zip(ramp.color_ramp.elements,[a,c],[.28,.74]):
        e.color=[(v/255)**2.2 for v in bytes.fromhex(h)]+[1]
        e.position=p
    t.links.new(n.outputs[0],ramp.inputs[0])
    t.links.new(ramp.outputs[0],t.nodes.get('Principled BSDF').inputs[0])
    return m
bark=pigment('Silver bark','776854','ede2bd')
timber=pigment('Heartwood','733515','ffc580')
ink=pigment('Scars','53250e','97481c')
moss=pigment('Lichen','384022','9b9d42')
gold=pigment('Brackets','98431e','ffbd55')
rock=pigment('Slate','38323a','867765')
def lump(pos,size,m,detail=1,angle=0):
    b.ops.mesh.primitive_ico_sphere_add(subdivisions=detail,location=pos)
    o=b.context.object
    o.scale=size
    o.rotation_euler.y=angle
    o.data.materials.append(m)
    for v in o.data.vertices:v.co*=u(.88,1.12)
    return o
def log(points,mat):
    verts=[];faces=[]
    for j,(x,y,z,w) in enumerate(points):
        for i in range(20):
            a=i*tau/20
            v=w*u(.94,1.05)
            verts.append((x+u(-.022,.022),y-v*cos(a),z+v*sin(a)))
            k=j*20+i;l=j*20+(i+1)%20
            if j:faces.append((k-20,l-20,l,k))
    faces.extend([list(range(19,-1,-1)),list(range(len(verts)-20,len(verts)))])
    mesh=b.data.meshes.new('Wood')
    mesh.from_pydata(verts,[],[f[::-1] for f in faces])
    mesh.materials.append(mat)
    obj=b.data.objects.new('Birch',mesh)
    s.collection.objects.link(obj)
    return obj
def render(name):
    # Keep building this shared scene and the other PNGs; the log has its own source.
    if name == 'washout' and (out/'tools/dawn_washout.py').is_file():
        print('Skipping washout.png; rebuild with tools/dawn_washout.py')
        return
    s.render.filepath=str(out/'godot_project/opening/art'/(name+'.png'))
    if '--roots' not in __import__('sys').argv or name=='birch_flare':
        b.ops.render.render(write_still=True)
def fill(power):
    b.ops.object.light_add(type='AREA',location=(-1,-3,2))
    lamp=b.context.object
    lamp.rotation_euler=Vector((1,3,-2)).to_track_quat('-Z','Y').to_euler()
    lamp.data.energy=power
    lamp.data.shape='DISK'
    lamp.data.size=5
    return lamp
bounce=fill(115)
wood=b.data.collections.new('Washout')
s.collection.children.link(wood)
pts=[]
for i in range(31):
    x=-3.60+i*.24
    w=.38-.021*x+.014*sin(x*5)
    pts.append((x,.04*sin(x),-w+.045*cos(x*1.5),w))
log(pts,timber)
for x,y,z,w in pts[1:-1]:
    for i in range(6):
        a=u(-1,1.4)
        lump((x+u(-.13,.13),y-w*cos(a),z+w*sin(a)),(u(.08,.26),.027,u(.006,.017)),ink,1,u(-.05,.05))
for x in [-2.65,-1.46,1.93,3.13]:
    log([(x,0,-.42,.16),(x+.25,-.14,-.63,.11),(x+.46,-.25,-.89,.065)],timber)
    for i in range(26):
        lump((x+u(-.43,.43),-.26,u(-.15,-.076)),(u(.05,.21),.125,u(.04,.125)),moss)
for x in [-2.1,1.59]:
    for i in range(5):lump((x+u(-.23,.23),-.405,-.19-.071*i),(.13,.15,.045),gold,2,u(-.25,.25))
for o in list(s.objects):
    if o.type=='MESH':
        wood.objects.link(o)
        s.collection.objects.unlink(o)
render('washout')
wood.hide_render=True
bounce.hide_render=True
for x,w,h in [(-3.2,.7,.35),(-2.35,.87,.53),(-1.4,1.04,.78),(.1,1.78,.84),(1.85,.88,.57),(2.7,.64,.35),(3.24,.48,.23)]:
    o=lump((x,0,-h-.036-max(0,abs(x)-1.3)*.36),(w,.86,h),rock,2)
    for v in o.data.vertices:
        if v.co.z>.45:v.co.z=.95+u(-.07,.07)
    for i in range(26):
        lump((x+u(-.65,.65)*w,-.57,u(-.28,-.11)-max(0,abs(x)-1.3)*.36),(.13,.14,u(.05,.155)),moss)
for i in range(28):
    x=u(-3,3)
    lump((x,-.76,-1.44+u(-.2,.23)),(u(.21,.63),.4,u(.26,.61)),rock)
if '--wood' not in __import__('sys').argv:render('watchstone')
ridge=b.data.collections.new('Watchstone')
s.collection.children.link(ridge)
for o in list(s.collection.objects):
    if o.type=='MESH':
        ridge.objects.link(o)
        s.collection.objects.unlink(o)
ridge.hide_render=True
bounce.hide_render=False
root=pigment('Root bark','97653c','f5d496')
# The flare meets the uphill birch. Fine roots fork down the embankment.
for side in [-1,1]:
    for branch in range(4):
        points=[]
        for j in range(19):
            t=j/18
            x=side*t*(1.55+.52*branch)
            w=(.32-.032*branch)*(1-t)**1.4+.012
            z=.12*(1-t)**4-abs(x)*(.14 if side<0 else .27)+.04*sin(t*13+branch)+.012*branch
            points.append((x,-.11*branch+.13*cos(6*t),z,w))
        log(points if side>0 else points[::-1],bark if branch<2 else root)
        for x,y,z,w in points[3:14]:
            if u(0,1)<.6:lump((x,y-w,z+.57*w),(.107,.061,.047),moss)
render('birch_flare')
ridge.hide_render=False
wood.hide_render=False
for o in ridge.objects:o.location.x+=10
for o in wood.objects:o.location.x-=10
b.ops.wm.save_as_mainfile(filepath=str(out/'art/dawn_highland.blend'))
