"""Build and render the east cottage from its doorstep. Run with Blender -b -P."""
from pathlib import Path
import bpy, random, math
from math import pi,sin,cos,atan
from mathutils import Vector,Euler
root=Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
r=random.Random(3864)
u=r.uniform
s=bpy.context.scene
def obj(name,data):
 o=bpy.data.objects.new(name,data)
 s.collection.objects.link(o)
 return o
def material(name,hexcol,grain,stretch):
 m=bpy.data.materials.new(name)
 m.use_nodes=True
 n=m.node_tree.nodes
 link=m.node_tree.links.new
 col=[(int(hexcol[j:j+2],16)/255)**2.2 for j in [0,2,4]]
 p=n['Principled BSDF']
 p.inputs['Roughness'].default_value=.89
 p.inputs['Specular IOR Level'].default_value=.12
 noise=n.new('ShaderNodeTexNoise')
 scale=n.new('ShaderNodeVectorMath')
 scale.operation='MULTIPLY'
 scale.inputs[1].default_value=stretch
 link(n.new('ShaderNodeTexCoord').outputs['Object'],scale.inputs[0])
 link(scale.outputs[0],noise.inputs[0])
 noise.inputs['Scale'].default_value=grain
 noise.inputs['Detail'].default_value=3
 ramp=n.new('ShaderNodeValToRGB')
 a,b=ramp.color_ramp.elements
 a.position,b.position=.26,.74
 a.color=[c*.48 for c in col]+[1]
 b.color=[c*1.42 for c in col]+[1]
 link(noise.outputs['Fac'],ramp.inputs[0])
 link(ramp.outputs[0],p.inputs[0])
 bump=n.new('ShaderNodeBump')
 bump.inputs['Strength'].default_value=.24
 bump.inputs['Distance'].default_value=1.5
 link(noise.outputs['Fac'],bump.inputs['Height'])
 link(bump.outputs['Normal'],p.inputs['Normal'])
 return m
groups={}
def mesh(k,verts,faces,bevel):
 v,f=groups.setdefault((layer,k,bevel),([],[]))
 start=len(v)
 v.extend(verts)
 f.extend([tuple(start+j for j in face) for face in faces])
def box(k,x,y,z,w,d,h,b=1.4,rot=(0,0,0)):
 pos=Vector((x,y,z))
 mat=Euler(rot).to_matrix()
 vs=[pos+mat@Vector((i*w/2,j*d/2,l*h/2)) for l in (-1,1) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
 mesh(k,vs,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],b)
wood='714029'
trim='502f25'
beam='70422a'
brass='C79048'
stone=['928376','a99682','948377','b4a18d','b9a485']
tiles=['ae4831','af4327','b45235','bb4b33','a6402c','a5442f','bb563b']
wall='ebcfaa'
layer="Walls"
# Foundation and ochre render, pierced entry.
for x,w in [(-243,306),(375,570)]:box(wall,x,300,211,w,600,482,4)
box(wall,0,300,381,182,600,142,2)
box('211322',0,108,150,200,30,320)
box('36212a',0,48,1,190,120,8)
for row in range(2):
 for i in range(10):
  x=-342+111*i+row*32
  if abs(x)<136:continue
  box(r.choice(stone),x,-9,-14+row*53,110,37,52,4,(0,u(-.02,.02),0))
 for j in range(6):box(r.choice(stone),662,50+j*100,-14+row*53,36,100,52,4)
for x in [-386,136,645]:
 box(beam,x,-12,243,26,28,372,3)
 box(wood,x,-12,88,35,39,55)
box(beam,131,-17,413,1075,37,38,3)
for i in range(14):box(wood,-375+i*79,-38,402,17,99,21,2,(.19,0,0))
for x in [-396,660]:
 mesh(wall,[(x,0,437),(x,600,437),(x,300,727)],[(0,1,2) if x>0 else (0,2,1)],0)
layer="Roof"
# Roof panels and hand-laid overlapping tiles
pitch=atan(.91)
for side in (-1,1):
 box(trim,139,300+side*179,559,1214,502,28,3,(-side*pitch,0,0))
 for row in range(13):
  off=343-row*28
  for j in range(29):
   x=-444+41*j+19*(row%2)
   box(r.choice(tiles),x,300+side*off,745-off*.91+u(-2,2),41.2,54,13,3.3,(-side*(pitch+.103+u(-.018,.018)),0,u(-.024,.024)))
for j in range(23):box(r.choice(tiles),-439+j*52,300,754,54,40,27,8)
# Chimney
for j in range(8):
 for i in (-1,1):
  box(r.choice(['874533','95523e','8a483e']),459+24*i,227,612+j*28,47,87,28,2)
box(trim,459,227,827,116,111,20,3)
box('a3533b',459,227,845,111,105,18,3)
layer="Porch"
# Entry frame, inset panels and hinges
for sign in (-1,1):
 box(trim,sign*100,-12,160,25,34,328,2.7)
 box('a66639',sign*88,-30,152,6,7,309)
 box(r.choice(stone),sign*104,-18,22,35,49,50,4)
box(trim,0,-18,327,245,48,31,3)
box(wood,0,-17,351,285,48,19,2)
for i in range(8):
 box('c57942',i*28-98,-43,325,6,5,6,.8,(0,.78,0))
for j in range(3):
 box(stone[4-j],0,-34-j*27,-6-j*12,246+j*32,73+j*19,15,3)
a=-.69
layer="Door"
def door(k,x,y,z,w,d,h,b=1.1):
 box(k,-85+x*cos(a)-y*sin(a),-14+x*sin(a)+y*cos(a),z,w,d,h,b,(0,0,a))
door(wood,85,0,156,170,14,300)
for i in range(7):door(r.choice(['a85932','a15b35','964c29']),12+i*24,-8,155,23,7,297)
for x in (9,161):door(wood,x,-13,155,15,10,298)
for z in (17,123,291):door(beam,85,-14,z,159,10,20)
for z in [61,247]:
 door('39272b',29,-21,z,69,6,10)
 for x in [8,27,50]:door(brass,x,-26,z,4,3,5)
door('37232a',149,-18,144,16,9,34)
door(brass,149,-27,148,15,15,15,5)
door('4c2e23',85,-21,220,36,7,36,2)
door(brass,85,-26,220,22,4,22)
door('4c2e23',85,-28,220,14,4,14)
layer="Windows"
# Timber windows with faded green shutters, diamond highlights
for cx in (-245,274,506):
 box(trim,cx,-13,224,136,40,191,3)
 for sign in [-1,1]:
  for j in range(3):
   box(r.choice(['45323a','4b3943','584247']),cx+sign*30,-34,167+j*56,52,5,51)
   box('826255',cx+sign*30,-37,189+j*56,50,3,3,.6)
  for j in range(3):
   box(r.choice(['495847','4f6050','434f40']),cx+sign*(80+j*14),-23,226,13,19,174)
  for z in (162,285):box('343930',cx+sign*95,-35,z,45,7,10)
  box('96623c',cx+sign*61,-35,224,8,8,174)
 box('855232',cx,-37,224,7,9,169)
 box(wood,cx,-30,323,165,44,17,2)
 box(stone[3],cx,-33,123,166,61,14,2)
 for x in (-48,48):box(beam,cx+x,-23,102,16,38,34)
layer="Foliage"
# Climbing ivy and terracotta window boxes
def spray(x,y,z,count,w,h):
 for i in range(count):
  px=x+u(-w,w)
  zz=z+u(-h,h)
  color=r.choice(['44512a','777435','595929','858043','454e26'])
  if i%15==0:color=r.choice(['e7ac64','c86140','efd6ae'])
  center=Vector((px,y+u(-10,10),zz))
  a,b=u(5,10),u(6,12)
  basis=Euler((u(-.7,.7),u(-.95,.95),u(-.5,.5))).to_matrix()
  verts=[center+basis@Vector((i*a,j,k*b)) for i,j,k in [(0,0,1),(-1,0,.26),(-.88,0,-.3),(0,1,-1.12),(.87,0,-.24),(.95,0,.36),(0,-3,.19)]]
  mesh(color,verts,[(6,t,(t+1)%6) for t in range(6)],0)
for x in (-245,506):
 layer="Windows"
 box('90492c',x,-58,132,143,37,35)
 box('b76a42',x,-59,150,154,43,9)
 layer="Foliage"
 spray(x,-74,155,115,76,17)
for x in (-385,643):
 for j in range(23):
  spray(x+sin(j*.5)*13,-39,j*16+25,9,18,13)
 for j in range(14):spray(x+(1 if x<0 else -1)*j*13,-59,368+20*sin(j*.25),8,17,20)
for x in [-312,-165,212,320,470,561]:
 spray(x,-37,0,70,53,29)
layer="Walls"
# Oak framing and shuttered right gable
for y in [10,180,432,585]:
 box(wood,663,y,245,29,27,362,2)
box(wood,666,297,433,29,638,25,2)
box(wood,666,305,565,29,21,279,2)
for i in [-1,1]:
 box(trim,682,300+i*147,564,20,401,18,2,(-i*.71,0,0))
 box(wood,670,297+i*91,208,12,253,13,1.5,(i*.87,0,0))
layer="Roof"
# Curved barge end and timber fascia on roof verge
for x in [-468,746]:
 for i in [-1,1]:
  box(wood,x,300+i*176,568,19,492,23,2,(-i*pitch,0,0))
layer="Foliage"
# Small foliage curling down from the window boxes
for cx in [-245,506]:
 for offset in (-58,28,65):
  for i in range(r.randint(3,7)):
   spray(cx+offset+5*sin(i*1.1),-88,155-i*13,3,10,7)
layer="Windows"
# Curtain scallops and pale horizon glints, set back under the sash
for cx in [-245,274,506]:
 for side in [-1,1]:
  for j in range(3):
   x=cx+side*30
   z=167+j*56
   w=11 if j==0 else 6+j*3
   box("a17f69",x+side*(26-w*.5),-37,z,w,1,45,.23)
   box("876450",x+side*21,-38,z,3,1,45,.21)
   box("b08c71",x+side*17,-38,z,1.8,1,45,.18)
   for i in range(2):
    box("79504a",x-side*9,-37,z+(i*6+u(-5,5)),u(10,21),1,1.4,.17,(0,.12,0))
layer="Roof"
for i in range(90):
 x=u(-415,695)
 off=u(34,342)
 if x>414 and x<503:continue
 # Pinpricks of lichen follow the front slope
 for j in range(r.randint(2,8)):
  xx=x+u(-13,13)
  dd=off+u(-8,8)
  box(r.choice(["bc7537","a98047","75432c"]),xx,300-dd,752-dd*.91,u(2,7),5,1.8,0,(pitch,0,0))
cache={}
for (layer,k,b),(v,f) in groups.items():
 data=bpy.data.meshes.new(k)
 data.from_pydata(v,[],f)
 data.update()
 o=obj(k,data)
 o["part"]=layer
 if k not in cache:
  woodgrain=k in [wood,beam,trim,'a85932','a15b35','964c29']
  cache[k]=material(k,k,.044 if woodgrain else .05,(4,3,.4) if woodgrain else (1,1,1))
 o.data.materials.append(cache[k])
 if b:
  mod=o.modifiers.new('Rounded edges','BEVEL')
  mod.width=b
  mod.segments=2
  mod.harden_normals=True
  mod.use_clamp_overlap=False
s.world=bpy.data.worlds.new('Haze')
s.world.use_nodes=True
bg=s.world.node_tree.nodes.get('Background')
bg.inputs[0].default_value=(.81,.71,.77,1)
bg.inputs[1].default_value=.86
sun=obj('Dusk',bpy.data.lights.new('Dusk','SUN'))
sun.data.energy=3.6
sun.data.color=(1,.65,.37)
sun.data.angle=.15
sun.rotation_euler=Vector((.8,.74,-.42)).to_track_quat('-Z','Y').to_euler()
camera=obj('Porch',bpy.data.cameras.new('Porch'))
view=Vector((.147,-1,.142)).normalized()
camera.location=Vector((158,0,399))+view*3400
camera.rotation_euler=(-view).to_track_quat('-Z','Y').to_euler()
camera.data.type='ORTHO'
camera.data.ortho_scale=1392
camera.data.clip_end=8000
s.camera=camera
s.render.engine='CYCLES'
s.cycles.samples=10
s.cycles.max_bounces=2
s.cycles.use_denoising=True
s.render.resolution_x=1392
s.render.resolution_y=1056
s.render.resolution_percentage=100
s.render.film_transparent=True
s.render.image_settings.color_mode='RGBA'
s.render.filepath=str(root/'godot_project/opening/art/granny_dusk.png')
s.view_settings.view_transform='AgX'
s.view_settings.look='AgX - Medium High Contrast'
bpy.context.preferences.filepaths.save_version=0
if "--layers" not in __import__("sys").argv:
 bpy.ops.wm.save_as_mainfile(filepath=str(root/'art/granny_dusk.blend'))
 bpy.ops.render.render(write_still=True)


