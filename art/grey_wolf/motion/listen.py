"""Append a four second listening and scenting action to the V6 pose library."""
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
for name,i in [('Listen',0),('Blink',7),('Scent',19),('Lift',34),('Look',42)]:
 s.timeline_markers.new(name,frame=1+2*i)
for j in range(49):
 f=1+2*j
 pose(f,j/48,False)
 def ramp(a,z):return smooth((j-a)/(z-a))
 def pulse(a,peak,z):return ramp(a,peak)-ramp(peak,z)
 alert=pulse(2,10,21)
 down=ramp(15,25)-ramp(33,43)
 nose=pulse(24,26,28)+.88*pulse(28,30,32)
 listen=pulse(1,5,15)
 rotate('Neck',-.022-.06*alert+.65*down+.038*nose,0,.14+.082*alert-.106*down)
 rotate('Head',.058-.04*sin(.62)-.058*alert+.242*down+.068*nose,.061*alert,.12-.09*sin(.42)+.148*alert-.054*down)
 rotate('Jaw',.029-.024*down)
 for n in ['Neck','Head','Jaw']:bones[n].keyframe_insert(data_path='rotation_quaternion',frame=f)
 for q,o in ears.items():
  turn=(listen if q==1 else pulse(4,8,14))+.37*pulse(36,38,42)
  o.rotation_euler=(-.42*turn+.09*down,.22*q*turn,q*(.69*turn-.12*down))
  o.keyframe_insert(data_path='rotation_euler',frame=f)
 blink=j in (7,8,35)
 for o in eye_parts:
  o.hide_render=o.hide_viewport=((o in closed)!=blink)
  for prop in ('hide_render','hide_viewport'):o.keyframe_insert(data_path=prop,frame=f)
s.frame_set(1)
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(out/'WolfListen.blend'),compress=True)
coords=[]
for j in range(48):
 s.frame_set(1+2*j)
 p=world_to_camera_view(s,cam,root.matrix_world@Vector((.472-.824*.022+.56*.05,-.878-.56*.022-.824*.05,.163)))
 coords.append('Vector2(%.2f,%.2f)'%(756*p.x,494*(1-p.y)))
 for paw in ('Forepaw.L','Forepaw.R','Hindpaw.L','Hindpaw.R'):
  assert abs(yz(bones[paw].head)-checks[1+2*j,paw])<.002
(dest.parent/'eye_track.gd').write_text('extends RefCounted\n# Projected near iris, in pixels of each listening frame.\nconst POS=[\n'+',\n'.join(coords)+'\n]\n')
for j in dict.fromkeys([0,5,7,11,26,38,*range(48)]):
 s.frame_set(1+2*j)
 s.render.filepath=str(dest/('listen%02d.png'%j))
 b.ops.render.render(write_still=True)
