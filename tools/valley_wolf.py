"""Blender background render with art/grey_wolf/v6/GreyWolf_V6.blend."""
from pathlib import Path
import bpy
from mathutils import Euler
from math import sin, pi

dest = Path(__file__).resolve().parents[1] / 'godot_project/valley/wolf'
dest.mkdir(exist_ok=True)
s = bpy.context.scene
s.frame_set(7)
s.render.film_transparent = True
s.render.image_settings.file_format = 'PNG'
s.render.image_settings.color_mode = 'RGBA'
s.render.resolution_x, s.render.resolution_y = 756, 494
s.render.resolution_percentage = 100
s.cycles.samples = 4
for o in s.objects:
    if o.name.startswith('Paper'):
        o.hide_render = True
rig = next(o for o in s.objects if o.type == 'ARMATURE')
rig.animation_data_clear()
for i in range(12):
    t = (1 - __import__('math').cos(pi*i/11))/2
    for name, angle in {'Head':(.015+.06*t, .04*sin(pi*t), -.22+.56*t),
                        'Neck':(0,0,.11*t), 'Tail1':(0,-.25+.35*t,0),
                        'Jaw':(.02+.06*t,0,0)}.items():
        bone = rig.pose.bones[name]
        basis = bone.bone.matrix_local.to_3x3()
        bone.rotation_quaternion = (basis.transposed() @ Euler(angle).to_matrix() @ basis).to_quaternion()
    s.render.filepath = str(dest / ('turn%02d.png' % i))
    if 'motion_capture' in globals():
        motion_capture(s, 'turn%02d'%i)
    else:
        bpy.ops.render.render(write_still=True)
