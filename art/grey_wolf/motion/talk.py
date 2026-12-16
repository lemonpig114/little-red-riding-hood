"""Append a four second listening and speaking action to the V6 pose library."""
from pathlib import Path
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Matrix
# Share the leg solver and camera of the walk cycle.
source=Path(__file__).with_name('bake.py').read_text(encoding='utf8')
exec(compile(source.split('jobs=[]')[0],'bake.py','exec'))
s.cycles.samples=3
root=b.data.objects['Nod']
ears={}
for q in (-1,1):
 o=b.data.objects.new('Listen.L' if q>0 else 'Listen.R',None)
 s.collection.objects.link(o)
 o.parent=root
 o.location=(q*.65,-.12,.595)
 o.empty_display_size=.09
 ears[q]=o
for ob in list(b.data.collections['02 | Ears'].objects):
 q=1 if ob.data.attributes['position'].data[0].vector.x>0 else -1
 ob.parent=ears[q]
 ob.matrix_parent_inverse=Matrix.Translation(-ears[q].location)
eye_parts=list(b.data.collections['04 | Amber'].objects)
closed={o for o in eye_parts if o.hide_render}
assert len(closed)==6,len(closed)
for o in eye_parts:o.animation_data_clear()
s.frame_start=1;s.frame_end=96

# Two short phrases. Values control the jaw opening in radians.
beats=[(0,.029),(18,.029),(23,.085),(26,.035),(30,.276),(35,.064),
       (39,.185),(42,.043),(47,.238),(52,.021),(57,.024),
       (61,.173),(64,.048),(69,.31),(74,.092),(78,.20),(83,.027),(96,.029)]
def speech(k):
 for (a,x),(z,y) in zip(beats,beats[1:]):
  if k<=z:return x+(y-x)*smooth((k-a)/(z-a))
for label,k in [('Listen',0),('Phrase A',23),('Pause',52),('Phrase B',58),('Rest',83)]:
 s.timeline_markers.new(label,frame=k+1)
for k in range(97):
 f=k+1
 pose(f,k/96,False)
 def ramp(a,z):return smooth((k-a)/(z-a))
 def pulse(a,peak,z):return ramp(a,peak)-ramp(peak,z)
 alert=pulse(3,17,31)
 listen=pulse(2,9,24)
 focus=ramp(18,32)-ramp(77,96)
 accent=pulse(24,33,45)-.52*pulse(46,52,60)+.86*pulse(61,72,85)
 rotate('Neck',-.022-.041*alert+.039*focus+.044*accent,0,.14+.069*alert-.019*focus)
 rotate('Head',.058-.04*sin(.62)-.041*alert+.038*accent-.11*(speech(k)-.029),.049*alert-.035*accent,.12-.09*sin(.42)+.13*alert-.029*focus)
 rotate('Jaw',speech(k))
 for n in ['Neck','Head','Jaw']:bones[n].keyframe_insert(data_path='rotation_quaternion',frame=f)
 # Slow overlapping arcs; tail tip trails the pelvis by nine frames.
 for i in range(4):
  phase=tau*k/96-i*.48
  a=tau*k/48-i*.39
  gain=ramp(0,13)-ramp(83,96)
  base=.04*cos(phase)-.036
  bend=base+gain*((.084+.204*cos(a)) if i==0 else (.012+.060*cos(a)))
  rotate('Tail'+str(i),bend,.069*sin(phase)+gain*.135*sin(a),.024*sin(phase))
  bones['Tail'+str(i)].keyframe_insert(data_path='rotation_quaternion',frame=f)
 for q,o in ears.items():
  turn=(listen if q==1 else pulse(7,14,27))+.36*pulse(48,53,61)+.21*pulse(73,79,85)
  o.rotation_euler=(-.38*turn,.18*q*turn,q*.61*turn)
  o.keyframe_insert(data_path='rotation_euler',frame=f)
 blink=k in (14,15,16,53,54)
 for o in eye_parts:
  o.hide_render=o.hide_viewport=((o in closed)!=blink)
  for prop in ('hide_render','hide_viewport'):o.keyframe_insert(data_path=prop,frame=f)
# Bake a wider gait sweep and dissolve it into the listening pose.
extra=[]
for label,start,count in [('stride',101,24),('brake',125,12)]:
 s.timeline_markers.new(label,frame=start)
 for j in range(count):
  f=start+j
  t=j/count
  stop=label=='brake'
  pose(f,t,True,stop)
  for i in range(4):
   a=(pi*t if stop else tau*t)-i*.44
   rest=-i*.48 if stop else tau*t-i*.48
   strength=1-smooth(t) if stop else 1
   bend=.04*cos(rest)-.036+strength*((.071+.133*cos(a)) if not i else (.014+.043*cos(a)))
   rotate('Tail'+str(i),bend,(.069 if stop else .104)*sin(rest)+strength*.089*sin(a),.024*sin(rest))
   bones['Tail'+str(i)].keyframe_insert(data_path='rotation_quaternion',frame=f)
  extra.append((f,label+'%02d.png'%j))
s.frame_set(1)
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(out/'WolfTalk.blend'),compress=True)
coords=[]
for j in range(96):
 s.frame_set(1+j)
 p=world_to_camera_view(s,cam,root.matrix_world@Vector((.472-.824*.022+.56*.05,-.878-.56*.022-.824*.05,.163)))
 coords.append('Vector2(%.2f,%.2f)'%(756*p.x,494*(1-p.y)))
 for paw in ('Forepaw.L','Forepaw.R','Hindpaw.L','Hindpaw.R'):
  assert abs(yz(bones[paw].head)-checks[1+j,paw])<.002
(dest.parent/'talk_track.gd').write_text('extends RefCounted\n# Projected near iris, in pixels of each speech frame.\nconst POS=[\n'+',\n'.join(coords)+'\n]\n')
for j in dict.fromkeys([69,48,52,30,24,0,84,*range(96)]):
 s.frame_set(1+j)
 s.render.filepath=str(dest/('talk%02d.png'%j))
 b.ops.render.render(write_still=True)

for f,filename in extra:
 s.frame_set(f)
 for paw in ('Forepaw.L','Forepaw.R','Hindpaw.L','Hindpaw.R'):
  assert abs(yz(bones[paw].head)-checks[f,paw])<.002
 s.render.filepath=str(dest/filename)
 b.ops.render.render(write_still=True)
