"""Render the crow from the valley's horizontal gameplay direction, in memory."""
from pathlib import Path
import bpy
import sys
from mathutils import Vector

scene=bpy.context.scene
folder=Path(bpy.data.filepath).parent
cam=scene.camera.copy()
cam.data=cam.data.copy()
cam.name='Platformer | orthographic'
scene.collection.objects.link(cam)
scene.timeline_markers.clear()
scene.camera=cam
scene.render.resolution_x=1440
scene.render.resolution_y=1080
scene.render.resolution_percentage=100
scene.cycles.samples=8
scene.render.image_settings.file_format='PNG'
cam.data.type='ORTHO'
cam.data.ortho_scale=4.44
cam.location=(-.145,-9,.697)
cam.rotation_euler=Vector((0,1,0)).to_track_quat('-Z','Y').to_euler()
# Keep the same plain backdrop in the side views. No changes saved to the model.
paper=scene.objects['Paper']
paper.animation_data_clear()
paper.location=(0,4,0)
paper.rotation_euler.x=1.5707963
for f in ([] if 'valley' in sys.argv else [35,25]):
    scene.frame_set(f)
    bpy.context.view_layer.update()
    graph=bpy.context.evaluated_depsgraph_get()
    pts=[v.co.copy() for ob in scene.objects if ob.type=='MESH' and ob.parent and not ob.hide_render for v in ob.evaluated_get(graph).data.vertices]
    print('SIDE',f,[(min(p[i] for p in pts),max(p[i] for p in pts)) for i in [0,2]],flush=True)
    scene.render.filepath=str(folder/('side_%02d.png'%f))
    bpy.ops.render.render(write_still=True)

# The rabbit's orthographic lens is slightly off a strict profile. Use its
# viewing direction for the combat preview so both wrists remain legible.
scene.frame_set(35)
direction=Vector((-1.35,-10,.56))
cam.location=Vector((-.17,0,.08))+direction
cam.rotation_euler=(-direction).to_track_quat('-Z','Y').to_euler()
cam.data.ortho_scale=3.33
scene.render.resolution_x=1536
scene.render.resolution_y=1080
scene.render.filepath=str(folder/'valley_35.png')
bpy.ops.render.render(write_still=True)
