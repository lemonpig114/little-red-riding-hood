"""Reopen WolfTalk.blend in Blender and validate the action as played."""
import bpy as b
from math import degrees
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view
s=b.context.scene
rig=b.data.objects['Grey Wolf • FK']
bones=rig.pose.bones
tail=[]
feet={}
jaw={}
for f in [*range(1,98),*range(101,137)]:
 s.frame_set(f)
 tip=bones['Tail3'].tail
 p=world_to_camera_view(s,s.camera,tip)
 assert .60<p.x<.985 and .09<p.y<.7,(f,p)
 jaw[f]=degrees(bones['Jaw'].rotation_quaternion.angle)
 if f<=97:
  tail.append(Vector((p.x*756,p.y*494)))
  for n in ('Forepaw.L','Hindpaw.L','Forepaw.R','Hindpaw.R'):
   pos=bones[n].head.copy()
   assert (feet.setdefault(n,pos)-pos).length<.002
  assert b.data.objects['Amber • limbus'].hide_render==((f-1) in [14,15,16,53,54])
assert (tail[0]-tail[-1]).length<.001
assert max(jaw[f] for f in range(1,97))>16 and jaw[53]<2
for dim in (0,1):
 v=[p[dim] for p in tail]
 print('Tail axis',dim,'range',round(min(v),2),round(max(v),2),'px')
speed=[a-b for a,b in zip(tail[1:],tail)]
print('Tip max displacement',max(v.length for v in speed),'max change',max((a-b).length for a,b in zip(speed[1:],speed)))
print('Jaw range',min(jaw.values()),max(jaw.values()))
print('Talk, paw contact, blinks and tail checks passed')
