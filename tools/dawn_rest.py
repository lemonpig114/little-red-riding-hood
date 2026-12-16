"""Run on WolfTalk.blend. Preserve existing clips, append the waiting loop."""
import bpy as b
from math import *
from mathutils import Euler
from pathlib import Path
from bpy_extras.object_utils import world_to_camera_view
project=Path(__file__).resolve().parents[1]
s=b.context.scene
rig=b.data.objects['Grey Wolf • FK']
bones=rig.pose.bones
s.frame_set(1)
def rotate(n,x,y=0,z=0):
    R=bones[n].bone.matrix_local.to_3x3()
    bones[n].rotation_quaternion=(R.transposed()@Euler((x,y,z)).to_matrix()@R).to_quaternion()
ears=[b.data.objects['Listen.'+side] for side in 'LR']
eyes=list(b.data.collections['04 | Amber'].objects)
closed={o for o in eyes if o.hide_render}
assert len(closed)==6
feet={p.name:p.head.copy() for p in bones if 'paw' in p.name}
shoulders={p.name:p.matrix.copy() for p in bones if 'Shoulder' in p.name}
start=145
s.frame_start=start
s.frame_end=start+71
s.timeline_markers.new('Look back • quiet breathing',frame=start)
for j in range(49):
    f=start+j*1.5
    a=tau*j/48
    inhale=sin(a)*(1+.17*cos(a))
    # Lift the thorax from the spine. Counterpose the two shoulder girdles.
    rotate('Spine',-.014*inhale)
    rotate('Chest',-.010*inhale)
    rotate('Neck',.023+.015*inhale,0,.96)
    rotate('Head',.058-.04*sin(.62)+.165+.009*inhale,-.045+.01*sin(a),.12-.09*sin(.42)+1.10+.024*sin(a))
    rotate('Jaw',.029)
    for i in range(4):
        delay=.32*i
        wave=sin(a)*cos(delay)-sin(a)**2*sin(delay)*cos(a)
        # Arc across the camera axis, with a smaller upward sweep.
        r=-i*.48
        rotate('Tail'+str(i),.04*cos(r)-.036+(.126 if i==0 else .035)*wave,
               .069*sin(r)+(.235 if i==0 else .081)*wave,.024*sin(r)+.035*wave)
    b.context.view_layer.update()
    for name,m in shoulders.items():bones[name].matrix=m
    for p in bones:
        p.keyframe_insert(data_path='rotation_quaternion',frame=f)
        if p.name in shoulders or p.name=='Root':p.keyframe_insert(data_path='location',frame=f)
    for k,o in enumerate(ears):
        flick=sin(pi*min(1,max(0,(j-6-k*3)/9)))**2
        o.rotation_euler=(-.24*flick,.10*(1-2*k)*flick,.42*(1-2*k)*flick)
        o.keyframe_insert(data_path='rotation_euler',frame=f)
    for o in eyes:
        o.hide_render=o.hide_viewport=((o in closed)!=(j in [34,35]))
        for prop in ('hide_render','hide_viewport'):o.keyframe_insert(data_path=prop,frame=f)
tips=[]
for j in range(49):
    f=start+1.5*j
    s.frame_set(int(f),subframe=f%1)
    for n,pos in feet.items():assert (bones[n].head-pos).length<.002,(j,n,bones[n].head,pos)
    tip=bones['Tail3'].tail.copy()
    tips.append(tip)
    p=world_to_camera_view(s,s.camera,tip)
    assert .60<p.x<.985 and .085<p.y<.7,(j,p)
assert (tips[0]-tips[-1]).length<.001
print('Paws fixed. Tail XYZ range', [max(t[i] for t in tips)-min(t[i] for t in tips) for i in range(3)],flush=True)
s.frame_set(start)
s.cycles.samples=3
s.render.use_persistent_data=True
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(project/'art/grey_wolf/motion/WolfWait.blend'),compress=True)
for j in dict.fromkeys([0,12,36,24,*range(48)]):
    f=start+j*1.5
    s.frame_set(int(f),subframe=f%1)
    s.render.filepath=str(project/'godot_project/opening/art'/('rest%02d.png'%j))
    b.ops.render.render(write_still=True)

