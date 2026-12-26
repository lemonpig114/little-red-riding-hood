"""Run with Blender -b art/enemies/stitch/Stitch_rig.blend -P tools/stitch_frames.py."""
import bpy, sys
from pathlib import Path
from math import pi, sin
from mathutils import Quaternion as Q, Vector as V

sc = bpy.context.scene
if '--structure' in sys.argv:
    sys.path.insert(0,str(Path(__file__).parent))
    from stitch_structure import capture
rig = bpy.data.objects['ARM_Stitch']
out = Path(bpy.data.filepath).parents[3]/'godot_project/valley/stitch'
out.mkdir(exist_ok=True)
bpy.data.objects['Paper'].hide_render = True
sc.render.film_transparent = True
sc.render.image_settings.file_format = 'PNG'
sc.render.image_settings.color_mode = 'RGBA'
sc.render.resolution_x, sc.render.resolution_y = 448, 352
sc.render.resolution_percentage = 100
sc.cycles.samples = 4
sc.camera.data.ortho_scale = 5.0
sc.camera.location = (-1.35,-10,1.55)
sc.camera.rotation_euler = (V((0,0,.99))-sc.camera.location).to_track_quat('-Z','Y').to_euler()
bones = rig.pose.bones

action = rig.animation_data.action
def render(name,frame,turn=0,pitch=0,tuck=0,breath=None):
    if '--dive' in sys.argv and not name.startswith('dive'): return
    if '--update' in sys.argv and not (name.startswith(('idle','dive')) or name in ('hop04','hop05','hop06')): return
    if '--back' in sys.argv and not name.startswith('back'): return
    rig.animation_data.action = action
    sc.frame_set(frame)
    rig.animation_data.action = None
    # Pivot around the ribs, with translation along the jump arc supplied by Godot.
    pivot = V((0,0,.79))
    q = Q((0,1,0),pitch) @ Q((0,0,1),turn*pi)
    root = bones['root']
    basis = root.bone.matrix_local.to_3x3()
    root.location = basis.inverted() @ (pivot - q @ pivot)
    root.rotation_quaternion = basis.to_quaternion().inverted() @ q @ basis.to_quaternion()
    for side in ['.L','.R']:
        paw = bones['IK_front'+side]
        paw.location += paw.bone.matrix_local.to_3x3().inverted() @ V((.68*tuck,0,.18*tuck))
    if breath is not None:
        # Rotate up the spine with planted paw IK. Nose and ears lag the inhale.
        a=breath
        lift=sin(a)
        for key,r in [('spine',.046*lift),('chest',.047*lift),('neck',-.061*lift),
                      ('head',-.041*sin(a-.38)),('tail',.085*sin(a-.6)),
                      ('ear_0.L',.062*sin(a-.65)),('ear_0.R',.098*sin(a-.98)),
                      ('ear_1.L',.042*sin(a-1.1)),('ear_1.R',.045*sin(a-1.3))]:
            b=bones[key]
            b.rotation_quaternion=Q(b.bone.matrix_local.to_3x3().inverted() @ V((0,1,0)),r)
        b=bones['nose']
        b.location=b.bone.matrix_local.to_3x3().inverted() @ V((-.009*sin(3*a),0,.013*sin(3*a)))
    sc.camera.data.shift_y = -.075 if name.startswith('dive') else 0.
    sc.render.filepath = str(out/(name+'.png'))
    if 'motion_capture' in globals():
        motion_capture(sc, name)
    elif '--structure' in sys.argv:
        capture(sc,name)
    else:
        bpy.ops.render.render(write_still=True)

for i,f in enumerate([1,4,6,8,10,12,13,17,19,21,23,25,27,29,31,34,37,40,43]):
    render('hop%02d'%i,f)
for i in range(20):
    render('idle%02d'%i,1,breath=i*pi/10)
for i,(f,p,k) in enumerate([(18,.10,.1),(19,.24,.44),(19,.42,.72),(20,.58,.91),
                            (22,.71,1),(23,.75,1),(22,.68,1),(20,.44,.73),(18,.2,.4),(16,0,0)]):
    render('dive%02d'%i,f,pitch=p,tuck=k)
for i,(f,t,p,k) in enumerate([(17,.03,.03,0),(18,.13,.07,.28),(19,.29,.12,.6),
        (19,.49,.08,.8),(19,.70,-.1,.8),(20,.87,-.28,.9),(22,.97,-.42,1),
        (23,1,-.51,1),(22,1,-.60,1),(19,1,-.39,.6),(17,1,-.11,.2),
        (34,1,0,0),(37,.88,0,0),(39,.66,0,0),(40,.36,0,0),(41,.11,0,0)]):
    render('kick%02d'%i,f,t,p,tuck=k)


# Push from the forepaws and tuck both feet before catching the retreat.
for i,(f,p,k) in enumerate([(15,0,0),(17,.14,0),(18,.22,.13),(19,.14,.47),
        (19,.01,.57),(18,-.13,.4),(17,-.16,.2),(16,-.06,0)]):
    render('back%02d'%i,f,pitch=p,tuck=k)
