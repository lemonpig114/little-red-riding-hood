"""Render the small V6 contact plates for the six frames with visible leg overlap.
Blender: -b art/grey_wolf/motion/WolfTalk.blend -P tools/dawn_pause_patches.py
Then pack with py tools/pack_dawn_pause.py.
"""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from dawn_pause import bpy, root, s, plant, set_frame

# The far paw is hidden behind the near one on these cels. 3D must reveal
# that missing silhouette: render just the overlapping pair with the original
# view/material. The grid handles the other leg pair, chest and tail.
clips={
    'stride01':(102,True), 'brake01':(126,True),
    'stride06':(107,False), 'stride13':(114,True),
    'stride14':(115,True), 'stride19':(120,False),
}
rig=bpy.data.objects['Grey Wolf • FK']
set_frame(rig,1)
soles={b.name:b.matrix.copy() for b in rig.pose.bones if 'paw' in b.name}
s.render.use_border=True
s.render.use_crop_to_border=True
s.cycles.samples=3
out=root/'exports/dawn/pause/occluded'
out.mkdir(parents=True,exist_ok=True)
for key,(pose,rear) in clips.items():
    edge=424 if rear else 174
    s.render.border_min_x=edge/756
    s.render.border_max_x=(edge+238)/756
    s.render.border_min_y=1-462/494
    s.render.border_max_y=1-280/494
    for i,mix in enumerate((.25,.50,.75,1.)):
        set_frame(rig,pose)
        plant(rig,soles,mix)
        saved=rig.animation_data.action
        rig.animation_data.action=None
        s.render.filepath=str(out/('%s_%s.png'%(key,i)))
        bpy.ops.render.render(write_still=True)
        rig.animation_data.action=saved
