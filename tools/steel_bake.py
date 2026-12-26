"""Bake the posed hedgehog source in orthographic profile for the valley."""
import bpy, sys, json
from mathutils import Vector
from pathlib import Path
sc=bpy.context.scene
out=Path(__file__).resolve().parents[1]/'godot_project/valley/steel'
out.mkdir(parents=True,exist_ok=True)
sc.render.film_transparent=True
sc.render.image_settings.color_mode='RGBA'
bpy.data.objects['Ground'].hide_render=True
cam=sc.camera
cam.location=(0,-10,1.55)
cam.rotation_euler=(Vector((0,0,1.10))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.ortho_scale=4.65
sc.render.resolution_x=608
sc.render.resolution_y=384
sc.cycles.samples=4
sc.cycles.max_bounces=2
sc.cycles.use_denoising=True
sc.render.use_persistent_data=True
frames=[1,10,17,19,35,39,42,59,65,72,80,82,98,104,6,14,18,24,27,32,37,40,45,49,62,68,76,81,87,90,94,96,101]
for f in frames:
    sc.frame_set(f)
    path=out/('%03d.png'%f)
    if path.exists() and 'force' not in sys.argv:continue
    sc.render.filepath=str(path)
    bpy.ops.render.render(write_still=True)

from math import pi, sin, cos
from mathutils import Matrix
arm=bpy.data.objects['ARM_SteelHedgehog']
sc.frame_set(1)
def bake_step(i):
    for k,prefix in enumerate(['L_fore','R_fore','R_hind','L_hind']):
        phase=(i/16+[0,.5,.09,.59][k])%1
        lift=.083*max(0,-sin(2*pi*phase))
        dx=.154-.616*phase if phase<=.5 else .154*cos((phase-.5)*2*pi)
        foot=arm.pose.bones[prefix+'_foot']
        calf=arm.pose.bones[prefix+'_lower']
        pivot=calf.bone.head_local
        ray=foot.bone.head_local-pivot
        end=ray+Vector((dx,0,lift))
        calf.matrix=Matrix.Translation(pivot)@ray.rotation_difference(end).to_matrix().to_4x4()@Matrix.Scale(end.length/ray.length,4,ray.normalized())@Matrix.Translation(-pivot)@calf.bone.matrix_local
        foot.matrix=Matrix.Translation((dx,0,lift))@foot.bone.matrix_local
    bpy.context.view_layer.update()
    sc.render.filepath=str(out/('%03d.png'%(200+i)))
    bpy.ops.render.render(write_still=True)
if 'stride' in sys.argv:
    for i in range(16):bake_step(i)

