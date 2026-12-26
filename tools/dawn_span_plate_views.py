"""Blender 5.2: render the saved orthographic GAME registration in clay and object-ID colours.
Open the source file with blender -b <blend> -P tools/dawn_span_plate_views.py -- <directory>.
The file is not resaved. For a 1:1 game crop see dawn_water_proofs.py.
"""
from pathlib import Path
import math
import bpy
import sys

out=Path(sys.argv[sys.argv.index('--')+1]).resolve()
out.mkdir(parents=True,exist_ok=True)
sc=bpy.context.scene
sc.camera=next(o for o in sc.objects if o.name.startswith('GAME'))
sc.render.resolution_x=3200
sc.render.resolution_y=1120
sc.render.resolution_percentage=100
sc.render.engine='BLENDER_WORKBENCH'
sc.render.use_compositing=False
sc.render.film_transparent=False
sc.render.image_settings.file_format='PNG'
sc.render.image_settings.color_mode='RGB'
sc.view_settings.view_transform='Standard'
sc.display.render_aa='16'
shade=sc.display.shading
shade.light='STUDIO'
shade.studiolight_rotate_z=.25
shade.show_cavity=True
shade.cavity_type='BOTH'
shade.curvature_ridge_factor=.33
shade.curvature_valley_factor=.84
shade.cavity_ridge_factor=.53
shade.cavity_valley_factor=.85
shade.show_shadows=True
shade.background_type='WORLD'
sc.world.color=(.237,.257,.276)
shade.color_type='SINGLE'
shade.single_color=(.59,.57,.55)
sc.render.filepath=str(out/'clay.png')
for ob in sc.objects:
    if ob.name.startswith('Diagnostic ·'):
        ob.hide_render=True
bpy.ops.render.render(write_still=True)
shade.color_type='OBJECT'
for ob in sc.objects:
    p=ob.pass_index
    if ob.name.startswith('Wing ·') or p==6:colour=(.86,.39,.21,1.)
    elif p in [1,2]:colour=(.48,.59,.79,1.)
    elif p==3:colour=(.39,.32,.43,1.)
    elif p in [5,7]:colour=(.14,.61,.66,1.)
    elif p==8:colour=(.37,.53,.46,1.)
    else:colour=(.70,.63,.37,1.)
    ob.color=colour
sc.render.filepath=str(out/'object_colour.png')
bpy.ops.render.render(write_still=True)

