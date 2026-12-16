"""Blender 5.2, run with -b --factory-startup -P tools/dawn_room.py.
Open front/right cutaway. The two cameras share a single furnished room."""
import bpy, random, math, sys
from pathlib import Path
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
out=Path(__file__).resolve().parents[1]/'godot_project/opening/art'
out.mkdir(exist_ok=True,parents=True)
scene=bpy.context.scene
scene.render.engine='CYCLES'
scene.cycles.samples=8
scene.cycles.max_bounces=3
scene.cycles.use_denoising=True
scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new('Sky fill')
scene.world.color=(.12,.15,.21)
scene.view_settings.view_transform='AgX'
scene.view_settings.look='AgX - Medium High Contrast'
scene.view_settings.exposure=.5
random.seed(27)
mats={}
def finish(ob,ink):
    if ink not in mats:
        m=mats[ink]=bpy.data.materials.new(ink)
        m.diffuse_color=tuple((a/255)**2.2 for a in bytes.fromhex(ink))+(1.,)
        m.roughness=.71
        m.use_nodes=True
        bsdf=m.node_tree.nodes.get('Principled BSDF')
        bsdf.inputs['Base Color'].default_value=m.diffuse_color
        bsdf.inputs['Roughness'].default_value=.71
    ob.data.materials.append(mats[ink])
    return ob
def box(name,x,y,z,w,d,h,ink,bevel=.015):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z))
    ob=bpy.context.object
    ob.name=name
    for v in ob.data.vertices:v.co=Vector((v.co.x*w,v.co.y*d,v.co.z*h))
    if bevel:
        b=ob.modifiers.new('Worn edges','BEVEL')
        b.width=min(w/4,h/4,d/4,bevel)
        b.segments=2
    return finish(ob,ink)
def pot(x,y,z,rad,H,ink,profile=None):
    vs=[];fs=[]
    profile=profile or [(0,.64),(.16,.85),(.53,1),(.76,.88),(.86,.48),(.98,.46),(1,.58)]
    for j,(h,r) in enumerate(profile):
        for i in range(16):
            a=i*math.pi/8
            vs.append((x+r*rad*math.cos(a),y+r*rad*math.sin(a),z+h*H))
            k=16*j+i;l=16*j+(i+1)%16
            if j:fs.append((k-16,l-16,l,k))
    me=bpy.data.meshes.new('Turned clay')
    me.from_pydata(vs,[],fs)
    ob=bpy.data.objects.new('Ceramic',me)
    scene.collection.objects.link(ob)
    finish(ob,ink)
def light(x,y,z,p,rgb,size):
    bpy.ops.object.light_add(type='POINT',location=(x,y,z))
    l=bpy.context.object.data
    l.energy=p;l.color=rgb;l.shadow_soft_size=size
wood='673723';oak='a3663b';dark='402736';cream='f5daa1'
inks=['7d3c30','d58a4b','467771','a94b32','fbe4bc']
box('Limewash',0,5.63,3.35,12,.18,7,'ceaa78')
box('End wall',-6,2.78,3.3,.18,5.7,7,'b68d66')
for i in range(21):
    box('Floorboards',0,i*.275,0,12,.274,.09,random.choice([oak,wood,'805234']))
for h in [3.72,6.28]:
    box('Loft',0,2.76,h,12,5.6,.15,wood)
    for x in [-5.5,-3,-1,1,3,5.5]:box('Joist',x,2.76,h-.16,.17,5.6,.24,wood)
for x in [-5.45,-2.2,-.83,.88,2.4,4.85]:
    box('Wall stud',x,5.44,3.1,.15,.17,6.2,wood)
for h in [.36,1.13,3.13,4.38,5.87]:box('Rail',0,5.41,h,12,.18,.11,wood)
# A dresser visible behind the left window, and a small pantry upstairs.
for x,base in [(-3.78,1.15),(.0,4.0)]:
    for j in range(3):
        z=base+j*.61
        box('Cupboard shelf',x,5.18,z,2.44,.67,.076,oak)
        for i in range(6):
            u=x-1+i*.385
            pot(u,5.09,z+.04,.16,random.uniform(.26,.51),random.choice(inks))
    for sign in [-1,1]:box('Cupboard side',x+sign*1.2,5.18,base+.61,.09,.65,1.82,wood)
# Table near the sunny window, loaf, painted jug, two chairs.
box('Kitchen table',3.62,2.39,1.45,2.55,1.26,.13,oak,.04)
for x in (2.55,4.7):
    for y in (1.91,2.87):box('Table leg',x,y,.72,.12,.12,1.44,wood)
for x in (2.6,4.52):
    box('Seat',x,3.65,.73,.88,.78,.13,oak)
    for dx in [-.34,.34]:
        box('Chair back',x+dx,3.94,.98,.075,.075,1.96,wood)
        box('Chair leg',x+dx,3.33,.35,.075,.075,.7,wood)
    for z in [1.52,1.74,1.96]:box('Slat',x,3.94,z,.8,.09,.09,oak)
pot(3.25,2.44,1.52,.258,.67,'448384')
pot(3.25,2.44,1.82,.26,.07,cream,[(0,1),(1,1)])
pot(3.91,2.12,1.52,.34,.29,'e09945',[(0,.8),(.19,1),(.71,.92),(1,.03)])
for x in (-4.02,-3.47):
    pot(x,1.35,1.28,.18,.39,'cf6734')
box('Windowsill',-3.73,1.38,1.22,1.82,.51,.11,oak)
# The entry opens onto a low red runner and a peg rail.
box('Runner',0,2.5,.065,1.36,4.94,.034,'9f4334')
for x in (-.53,.53):box('Woven border',x,2.5,.087,.04,4.94,.01,cream)
box('Hall bench',0,4.72,.67,1.58,.76,.14,oak)
for x in [-.66,.66]:box('Leg',x,4.7,.33,.13,.52,.66,wood)
for x in [-.51,-.25,.44]:box('Peg',x,5.29,1.86,.08,.4,.09,oak)
for x in [-.51,-.25]:box('Linen',x,5.14,1.46,.23,.06,.78,'718a85')
for x,y,z,p in [(-4,2.9,2.95,125),(3.5,2.68,2.74,145),(.3,4,2.3,35),(0,3.7,5.4,90)]:
    light(x,y,z,p,(1,.61,.29),.55)
light(-2,-1,3,105,(.66,.83,1),2)
for x in [-3.7,3.6]:
    box('Pendant chain',x,3.1,3.2,.025,.025,.81,dark)
    pot(x,3.1,2.46,.26,.29,'ad6533',[(0,1),(.22,.93),(1,.21)])
    light(x,3.1,2.39,19,(1,.46,.12),.12)
def bake(key,pos,at,w,h):
    bpy.ops.object.camera_add(location=pos)
    camera=scene.camera=bpy.context.object
    camera.name='Room '+key
    camera.rotation_euler=(Vector(at)-Vector(pos)).to_track_quat('-Z','Y').to_euler()
    camera.data.type='ORTHO'
    camera.data.ortho_scale=w/100
    scene.render.resolution_x=w;scene.render.resolution_y=h
    scene.render.filepath=str(out/('room_'+key+'.png'))
    if '--model-only' not in sys.argv:bpy.ops.render.render(write_still=True)
bake('front',(0,-20,5.5),(0,0,3.3),1440,720)
bake('side',(26,2.8,4.3),(6,2.8,2.1),720,440)
if '--model-only' in sys.argv:
    folder=Path(__file__).resolve().parents[1]/'exports/dawn'
    folder.mkdir(parents=True,exist_ok=True)
    scene.camera=bpy.data.objects['Room front']
    scene.render.resolution_x=1440
    scene.render.resolution_y=720
    scene.render.filepath='//room_preview.png'
    bpy.ops.object.select_all(action='DESELECT')
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.region_3d.view_perspective='CAMERA'
            area.spaces.active.shading.color_type='MATERIAL'
            area.spaces.active.overlay.show_overlays=False
    bpy.ops.wm.save_as_mainfile(filepath=str(folder/'kitchen.blend'))
