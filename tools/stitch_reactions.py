"""Blender -b art/enemies/stitch/Stitch_rig.blend -P tools/stitch_reactions.py
In-place, left-facing. Godot supplies translation and the ballistic trajectory.
"""
import bpy, numpy as np, sys
from math import sin, pi
from pathlib import Path
from mathutils import Vector as V, Quaternion as Q

src=Path(bpy.data.filepath)
if '--structure' in sys.argv:
    sys.path.insert(0,str(Path(__file__).parent))
    from stitch_structure import capture
assert src.name=='Stitch_rig.blend'
out=src.parents[3]/'godot_project/valley/stitch'
sc=bpy.context.scene
rig=bpy.data.objects['ARM_Stitch']
bones=rig.pose.bones
rig.animation_data_clear()
sc.timeline_markers.clear()
bpy.data.objects['Paper'].hide_render=True
sc.render.film_transparent=True
sc.render.image_settings.file_format='PNG'
sc.render.image_settings.color_mode='RGBA'
sc.render.resolution_x,sc.render.resolution_y=448,352
sc.render.resolution_percentage=100
sc.cycles.samples=4
sc.camera.data.ortho_scale=5.
sc.camera.location=(-1.35,-10,1.55)
sc.camera.rotation_euler=(V((0,0,.99))-sc.camera.location).to_track_quat('-Z','Y').to_euler()
sc.render.fps=24
sc.frame_start=1
frame=0
contacts=[o for o in bpy.data.collections['alert'].objects if o.type=='MESH' and
          o.name.startswith(('Bib','Paw','Haunch','Mask','Folded','Nose'))]
assert contacts

def set_bone(key,pitch=0,offset=(0,0,0),roll=0,yaw=0):
    b=bones[key]
    inv=b.bone.matrix_local.to_3x3().inverted()
    q=Q((1,0,0),roll) @ Q((0,1,0),pitch) @ Q((0,0,1),yaw)
    b.rotation_quaternion=inv.to_quaternion() @ q @ inv.to_quaternion().inverted()
    b.location=inv @ V(offset)

def ground():
    bpy.context.view_layer.update()
    deps=bpy.context.evaluated_depsgraph_get()
    z=10.
    for obj in contacts:
        o=obj.evaluated_get(deps)
        xyz=np.empty(len(o.data.vertices)*3,dtype=np.float32)
        o.data.vertices.foreach_get('co',xyz)
        row=o.matrix_world[2]
        z=min(z,(xyz.reshape(-1,3)*np.array(row[:3])).sum(1).min()+row[3])
    return z

def pose(clip,i,drive,bend,neck,ears,tuck=0,pitch=0,roll=0,land=0,limp=0):
    global frame
    frame+=1
    sc.frame_set(frame)
    if not i:sc.timeline_markers.new(clip,frame=frame)
    for b in bones:b.matrix_basis.identity()
    set_bone('pelvis',bend*.33,(drive*.092,0,-.105*land))
    set_bone('spine',bend*.42)
    set_bone('chest',bend*.25)
    set_bone('neck',neck,roll=-.18*limp,yaw=.07*drive)
    set_bone('head',-.36*neck-.16*limp,roll=.09*drive,yaw=.11*limp)
    set_bone('tail',-.22*drive-.28*land)
    for side,s in [('.L',-1),('.R',1)]:
        set_bone('ear_0'+side,ears*(1+.18*s)+.17*limp*s,roll=.15*s*limp)
        set_bone('ear_1'+side,.24*ears-.17*drive)
        set_bone('ear_2'+side,-.12*ears-.08*drive)
        set_bone('IK_front'+side,-.54*tuck-.27*limp,
                 (-.105*drive+.14*tuck-.19*limp+s*.08*land,s*.04*land,
                  (.32+.063*s)*tuck+.17*limp+.085*max(0,bend*6)))
        set_bone('IK_hind'+side,-.67*tuck-.23*limp,
                 (-.068*drive+.18*tuck+.09*s*limp,s*.06*land,(.29-.07*s)*tuck+.12*limp))
        set_bone('rump'+side,-.19*tuck+.08*land)
    pivot=V((0,0,.76))
    q=Q((0,1,0),-.112*limp) @ Q((1,0,0),roll) @ Q((0,1,0),pitch)
    offset=pivot-q@pivot
    set_bone('root',pitch,offset,roll)
    inv=bones['root'].bone.matrix_local.to_3x3().inverted()
    bones['root'].rotation_quaternion=inv.to_quaternion() @ q @ inv.to_quaternion().inverted()
    offset.z-=ground()
    bones['root'].location=inv @ offset
    for b in bones:
        if b.name in ('root','pelvis','spine','chest','neck','head','tail') or b.name.startswith(('ear_', 'IK_', 'rump')):
            for prop in ('rotation_quaternion','location'):b.keyframe_insert(prop,frame=frame)
    file=out/(clip+('%02d.png'%i))
    if '--resume' in sys.argv and file.exists() and clip!='fall':return
    if '--only' in sys.argv and clip not in sys.argv:return
    sc.render.filepath=str(file)
    if 'motion_capture' in globals():
        motion_capture(sc, file.stem)
    elif '--structure' in sys.argv:
        capture(sc,file.stem)
    else:
        bpy.ops.render.render(write_still=True)

# Roll onto the flank. Shoulder gives way before the hip, ears settle last.
for i,(a,r,w) in enumerate([(0,0,0),(.17,.09,.16),(.42,.28,.38),(.73,.52,.72),
    (.93,.87,1),(1,1.22,1),(.92,1.49,.84),(.84,1.57,.74),(.87,1.47,.87),
    (.95,1.39,.96),(1,1.43,1),(1,1.46,1),(1,1.45,1),(1,1.45,1)]):
    pose('fall',i,.62*(1-a),-.19*w,-.48*w,.40+1.14*a+.12*sin(i*1.1)*(1-i/14),
         .26*(1-a),-.09*w,.68*r,w,a)
for direction,side in [(1,'front'),(-1,'rear')]:
    for i,(lift,tuck,lag) in enumerate([(0,.02,.06),(.34,.19,-.13),(.65,.52,-.21),
            (.87,.81,-.06),(1,.96,.18),(.91,1,.44),(.71,.92,.69),(.46,.74,.83),
            (.18,.5,.91),(-.02,.21,.74)]):
        pose('fly_'+side,i,.65*direction,.044*lift,.12*direction*lift,.44+lag*.6,
             tuck,direction*.39*lift,-.18*lift)
    for i,w in enumerate([.36,.85,1,.92,.72,.54,.37,.22,.12,.03,0]):
        pose('brace_'+side,i,direction*w*.86,-.175*w,-.13*w,.89*w+.10*sin(i*.81),land=w)
    for high,cut in [(1,'up'),(-1,'down')]:
        for i,(u,lag) in enumerate([(.32,-.07),(.84,-.19),(1,.04),(.78,.34),(.48,.48),
                                      (.23,.34),(.02,.15),(-.09,.045),(0,0)]):
            pose('hit_'+side+'_'+cut,i,direction*u,.108*high*u,.19*high*u+.11*direction*u,
                 lag+.09*u,.09*u,land=.46*u)
rig.animation_data.action.name='Stitch | impact studies'
sc.frame_end=frame
sc.frame_set(1)
sc.render.filepath='//reaction_preview.png'
bpy.context.preferences.filepaths.save_version=0
if '--structure' not in sys.argv and 'motion_capture' not in globals():
    bpy.ops.wm.save_as_mainfile(filepath=str(src.with_name('Stitch_reactions.blend')),compress=True)
