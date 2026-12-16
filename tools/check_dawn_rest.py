"""Run with Blender on WolfWait.blend to check the saved FK action."""
import bpy as b
from bpy_extras.object_utils import world_to_camera_view
s=b.context.scene
rig=b.data.objects['Grey Wolf • FK']
bones=rig.pose.bones
assert (s.frame_start,s.frame_end)==(145,216)
pts={}
for k in range(145,218):
    s.frame_set(k)
    for name in ('Forepaw.L','Hindpaw.L','Forepaw.R','Hindpaw.R','Chest','Tail3','Head'):
        pb=bones[name]
        p=pb.tail.copy()
        pts.setdefault(name,[]).append(p)
    p=world_to_camera_view(s,s.camera,pts['Tail3'][-1])
    assert .60<p.x<.985 and .08<p.y<.7
for name,points in pts.items():
    delta=max((p-points[0]).length for p in points)
    assert (points[0]-points[-1]).length<.002,name
    if 'paw' in name:assert delta<.002,(name,delta)
    else:assert delta>.04,(name,delta)
    print(name,delta)
print('WolfWait FK verified')

