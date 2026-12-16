"""Run on the saved cottage_3d.blend to bake the gameplay view."""
import bpy,sys,math
from pathlib import Path
base=Path(__file__).resolve().parents[1]
art=base/'godot_project/opening/art'
out=base/'exports/dawn'
s=bpy.context.scene
s.camera=bpy.data.objects['01 · 门前']
s.render.resolution_x=1800
s.render.resolution_y=1200
s.render.use_persistent_data=True
s.frame_set(1)
s.cycles.samples=10
plants=[o for o in s.objects if o.get('wind_layer')]
assert len(plants)==11, len(plants)
# Casement reflections are added in Godot. A stochastic transparent BSDF
# otherwise leaks speckled coverage into the animated holdout pass.
for o in s.objects:
    if o.name.startswith('玻璃'):o.visible_camera=False
for o in plants:o.visible_camera=False
s.render.filepath=str(art/'cottage.png')
print('Saved geometry',len(s.objects),'tiles',sum(o.name.startswith('陶瓦') for o in s.objects),flush=True)
bpy.ops.render.render(write_still=True)
s.render.use_border=True
s.render.use_crop_to_border=True
s.render.border_min_x=780/1800
s.render.border_max_x=1020/1800
s.render.border_min_y=220/1200
s.render.border_max_y=560/1200
for i in range(1,17):
    s.frame_set(1+round(29*i/16))
    s.render.filepath=str(art/('swing%02d.png'%i))
    bpy.ops.render.render(write_still=True)

s.frame_set(1)
s.render.use_border=False
s.render.use_crop_to_border=False
for o in s.objects:
    if o in plants:o.visible_camera=True
    elif o.type in {'MESH','CURVE','SURFACE'}:o.is_holdout=True
s.render.filepath=str(art/'house_greens.png')
bpy.ops.render.render(write_still=True)

