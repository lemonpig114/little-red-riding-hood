import bpy as b,numpy as np
from mathutils import Vector,Matrix,Euler
from math import radians
from pathlib import Path
d=Path(__file__).parent
s=b.context.scene; objs=b.data.objects
head=objs['Nod']; jaw=objs['Mandible']
poses=[]
for i in range(1,7):
 s.frame_set(i);poses.append(head.rotation_euler.copy())
for o in [head,jaw]:
 o.animation_data_clear();o.rotation_euler=(0,0,0)
b.context.view_layer.update()
rig=objs.new('Grey Wolf • FK',b.data.armatures.new('Wolf skeleton'))
s.collection.objects.link(rig);rig.show_in_front=True;rig.data.display_type='OCTAHEDRAL'
b.context.view_layer.objects.active=rig;rig.select_set(True)
b.ops.object.mode_set(mode='EDIT')
def bone(n,a,z,parent=None):
 e=rig.data.edit_bones.new(n);e.head=a;e.tail=z
 if parent:e.parent=rig.data.edit_bones[parent]
bone('Root',(0,6,0),(0,7,0))
bone('Pelvis',(0,9,6),(0,7,6),'Root')
bone('Spine',(0,7,6),(0,4.7,6.2),'Pelvis')
bone('Chest',(0,4.7,6.2),(0,2.6,6.7),'Spine')
bone('Neck',(0,2.6,6.7),head.location,'Chest')
bone('Head',head.location,(0,-2.6,8.2),'Neck')
bone('Jaw',jaw.matrix_world.translation,(0,-2.64,7.68),'Head')
tail=[(0,9.62,6.49),(0,10.99,5.1),(.15,11.55,3.45),(.04,12.22,2.04),(-.25,12.91,1.23)]
for i in range(4):bone('Tail'+str(i),tail[i],tail[i+1],'Pelvis' if not i else 'Tail'+str(i-1))
for q,side in [(1,'.L'),(-1,'.R')]:
 f,h=(2.11,10.01) if q==1 else (3.28,8.21)
 for x,names,pts,parent in [(.845*q,['Shoulder','Arm','Radius','Wrist','Forepaw'],[(3.16,7.2),(2.35,5.55),(2.72+.29*(f-2.11),4.13),(f+.156,1.15),(f,.46),(f-.8,.23)],'Chest'),(.78*q,['Thigh','Shin','Hock','Hindpaw'],[(8.97,6.12),(8.38+(h-10)*.54,3.94),(h+.34,2.12),(h,.49),(h-.8,.23)],'Pelvis')]:
  for n,a,z in zip(names,pts,pts[1:]):
   bone(n+side,(x,*a),(x,*z),parent);parent=n+side
b.ops.object.mode_set(mode='OBJECT')
def attach(o,n):
 m=o.matrix_world.copy();o.parent=rig;o.parent_type='BONE';o.parent_bone=n
 bone=rig.data.bones[n]
 o.matrix_parent_inverse=(bone.matrix_local @ Matrix.Translation((0,bone.length,0))).inverted()
 o.matrix_basis=m
attach(jaw,'Jaw');attach(head,'Head')
helpers=b.data.collections.new('Skin transforms');s.collection.children.link(helpers)
refs={}
def ref(n):
 if n not in refs:
  o=objs.new('Driver • '+n,None);helpers.objects.link(o);o.empty_display_size=.025;o.hide_select=True
  attach(o,n);refs[n]=o
 return refs[n]
# Hair points use the same weighted rest-to-pose matrices as skin vertices.
def coat(o,weights):
 tree=b.data.node_groups.new(o.name+' FK','GeometryNodeTree')
 for io in ['INPUT','OUTPUT']:tree.interface.new_socket(name='Geometry',in_out=io,socket_type='NodeSocketGeometry')
 o.modifiers.new('Strand skin','NODES').node_group=tree
 link=tree.links.new
 def node(k,x,y):
  a=tree.nodes.new(k);a.location=(x,y);return a
 pos=node('GeometryNodeInputPosition',-970,300).outputs[0];acc=None
 for i,(name,w) in enumerate(weights.items()):
  y=-460*i
  a=o.data.attributes.new('bind_'+name,'FLOAT','POINT');a.data.foreach_set('value',np.repeat(w.astype('f'),4))
  info=node('GeometryNodeObjectInfo',-940,y);info.inputs['Object'].default_value=ref(name)
  rot=node('ShaderNodeVectorRotate',-700,y);rot.rotation_type='EULER_XYZ';link(pos,rot.inputs[0]);link(info.outputs['Rotation'],rot.inputs['Rotation'])
  add=node('ShaderNodeVectorMath',-480,y);add.operation='ADD';link(rot.outputs[0],add.inputs[0]);link(info.outputs['Location'],add.inputs[1])
  attr=node('GeometryNodeInputNamedAttribute',-480,y-210);attr.data_type='FLOAT';attr.inputs['Name'].default_value=a.name
  mul=node('ShaderNodeVectorMath',-240,y);mul.operation='SCALE';link(add.outputs[0],mul.inputs[0]);link(attr.outputs[0],mul.inputs['Scale'])
  if acc is None:acc=mul.outputs[0]
  else:
   plus=node('ShaderNodeVectorMath',0,y);plus.operation='ADD';link(acc,plus.inputs[0]);link(mul.outputs[0],plus.inputs[1]);acc=plus.outputs[0]
 setp=node('GeometryNodeSetPosition',500,0);link(acc,setp.inputs['Position']);link(node('NodeGroupInput',240,100).outputs[0],setp.inputs[0]);link(setp.outputs[0],node('NodeGroupOutput',740,0).inputs[0])
def smooth(x):
 t=np.clip(x,0,1);return t*t*(3-2*t)
for o in list(s.objects):
 if o.parent or o.type not in ('MESH','CURVES') or o.name=='Paper':continue
 hair=o.type=='CURVES';a=o.data.attributes['position'].data;p=np.empty(len(a)*3,'f');a.foreach_get('vector',p)
 x,y,z=p.reshape(-1,3)[::4 if hair else 1].T
 side='.L' if x.mean()>0 else '.R'
 if o.name.startswith(('Forehead','Continuous')):
  o.modifiers.remove(o.modifiers['Head to shoulders'])
  w=np.empty(len(a),'f');o.data.attributes['turn'].data.foreach_get('value',w);w=w[::4 if hair else 1]
  names=['Head','Neck','Chest','Spine','Pelvis']
  cuts=[1-w,(1-w)*smooth((y-1.3)/2.3),smooth((y-3.6)/2.3),smooth((y-6)/2.3)]
 elif o.name.startswith('Brush'):
  names=['Tail'+str(i) for i in range(4)];cuts=[smooth((h+.6-z)/1.2) for h in (5.1,3.45,2.04)]
 elif o.name.startswith(('Scapula','Thigh')):
  front=o.name.startswith('Scapula')
  names=(['Chest','Shoulder','Arm','Radius','Wrist','Forepaw'] if front else ['Pelvis','Thigh','Shin','Hock','Hindpaw'])
  names[1:]=[n+side for n in names[1:]]
  cuts=[smooth(.5+(h-z)/width) for h,width in ([(6.8,1.5),(5.55,1.45),(4.13,1.14),(1.15,.65),(.46,.37)] if front else [(6.24,2.1),(3.94,1.45),(2.12,.85),(.49,.41)])]
 else:
  assert o.name.startswith(('Metacarpal','Digit','Horn')),o.name
  attach(o,('Forepaw' if y.mean()<5 else 'Hindpaw')+side);continue
 weights={n:l-r for n,l,r in zip(names,[1]+cuts,cuts+[0])}
 if hair:coat(o,weights)
 else:
  for n,w in weights.items():
   g=o.vertex_groups.new(name=n)
   for j in np.flatnonzero(w>0):g.add([int(j)],float(w[j]),'REPLACE')
  o.modifiers.new('Wolf skin','ARMATURE').object=rig
for i,ang in enumerate(poses+[Euler((.04,0,.23))],1):
 s.frame_set(i)
 changes={'Head':ang}
 if i==7:
  changes.update({'Neck':(.025,0,.09),'Arm.L':(-.85,0,0),'Radius.L':(.42,0,0),'Wrist.L':(1.45,0,0),'Forepaw.L':(-.62,0,0),'Tail0':(0,-.33,0),'Tail1':(0,-.25,0),'Tail2':(.18,-.18,0),'Jaw':(.067,0,0)})
 for pb in rig.pose.bones:
  R=pb.bone.matrix_local.to_3x3()
  pb.rotation_quaternion=(R.transposed()@Euler(changes.get(pb.name,(0,0,0))).to_matrix()@R).to_quaternion()
  pb.keyframe_insert(data_path='rotation_quaternion',frame=i)
 if i==7:
  cam=s.camera
  cam.location=Vector((36,-10,10));cam.rotation_euler=(Vector((0,5.3,5.3))-cam.location).to_track_quat('-Z','Y').to_euler()
  cam.data.ortho_scale=19.9
  for attr in ['location','rotation_euler']:cam.keyframe_insert(data_path=attr,frame=i)
  cam.data.keyframe_insert(data_path='ortho_scale',frame=i)
  s.timeline_markers.new('FK test',frame=i)
s.frame_end=7;s.frame_set(1)
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(d/'GreyWolf_V6.blend'),compress=True)
for i,n in [(7,'step'),(1,'profile'),(3,'detail')]:
 s.frame_set(i)
 if i==3:
  s.render.resolution_x=s.render.resolution_y=1400
  cam.data.animation_data_clear();cam.data.ortho_scale=5.47;s.cycles.samples=9
 else:
  s.render.resolution_x=2100;s.render.resolution_y=1372;s.cycles.samples=5
 s.render.filepath=str(d/(n+'.png'));b.ops.render.render(write_still=True)

