"""Blender 5.2: -b art/grey_wolf/motion/WolfTalk.blend -P tools/dawn_breath.py

Project a second FK layer onto the original 756x494 cel plates. Export only
vertex travel, not the fur textures. Never save over the source actions.
"""
import base64
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / "godot_project/opening/breath_track.gd"
PREVIEW = ROOT / "exports/dawn/breath"
X = np.arange(112, 473, 18)
Y = np.arange(44, 351, 18)
keys = {}


def projected(scene, objects):
    # Only the skinned coat surface and front legs move. Use the evaluated
    # Armature modifier (including original V6 weights), not bone endpoints.
    dg = bpy.context.evaluated_depsgraph_get()
    points = []
    for obj in objects:
        skin = obj.evaluated_get(dg)
        mesh = skin.data
        coords = np.empty(len(mesh.vertices)*3, 'f')
        mesh.vertices.foreach_get('co', coords)
        basis = np.array(scene.camera.matrix_world.inverted() @ skin.matrix_world)
        view = coords.reshape((-1, 3)) @ basis[:3, :3].T + basis[:3, 3]
        view[:, :2] *= (756 / scene.camera.data.ortho_scale, -756 / scene.camera.data.ortho_scale)
        view[:, :2] += (378, 247)
        points.append(view)
    return np.concatenate(points)


def inhale(rig):
    bones = rig.pose.bones
    fixed = {p.name:p.matrix.copy() for p in bones if p.name.startswith(('Arm.', 'Shoulder.', 'Head', 'Neck'))}
    # Small rotation about the rib cage, NOT a scale or root lift. Let the
    # withers ride above planted forelegs and keep the muzzle exactly still.
    for name, angle in (('Spine', -.025), ('Chest', -.017)):
        p = bones[name]
        basis = p.bone.matrix_local.to_3x3()
        p.rotation_quaternion = (basis.transposed() @ Matrix.Rotation(angle, 3, 'X') @ basis).to_quaternion()
    bpy.context.view_layer.update()
    neck = fixed['Neck']
    delta = bones['Chest'].tail - neck.translation
    neck.translation += delta
    aim = fixed['Head'].translation - neck.translation
    old = neck.to_3x3() @ Vector((0, 1, 0))
    rot = old.rotation_difference(aim).to_matrix().to_4x4()
    bones['Neck'].matrix = Matrix.Translation(neck.translation) @ rot @ neck.to_3x3().to_4x4()
    for suffix in ('.L', '.R'):
        shoulder = fixed['Shoulder'+suffix]
        shoulder.translation += delta * .55
        bones['Shoulder'+suffix].matrix = shoulder
    bpy.context.view_layer.update()
    for name in ('Head','Arm.L','Arm.R'):
        bones[name].matrix = fixed[name]
    bpy.context.view_layer.update()
    return delta


def residual(p, q):
    # Bin front-facing samples, then smooth the visible travel within a 1-cell
    # radius. At the boundary the projected head, hindquarters and paws are
    # rigid. The same lattice and UVs are used for every plate.
    cell = np.rint((p[:, :2] - (X[0], Y[0])) / 18).astype(int)
    valid = (cell[:, 0]>=0) & (cell[:, 0]<len(X)) & (cell[:, 1]>=0) & (cell[:, 1]<len(Y))
    ij = cell[valid, 1]*len(X) + cell[valid, 0]
    z = p[valid, 2]
    nearest = np.full(len(X)*len(Y), -np.inf)
    np.maximum.at(nearest, ij, z)
    weight = np.exp(5.*(z-nearest[ij]))
    travel = (q[valid, :2]-p[valid, :2]) * weight[:, None]
    def totals(values):
        return np.bincount(ij, weights=values, minlength=nearest.size).reshape(len(Y), len(X))
    mass = totals(weight)
    active = mass > 0
    data = np.stack([totals(c)/np.maximum(mass, 1e-6) for c in travel.T], axis=-1)
    y, x = np.indices(mass.shape)
    # Spread onto the overhanging fur along the silhouette, not just the skin.
    d2 = ((y.ravel()[:, None]-y[active])**2 + (x.ravel()[:, None]-x[active])**2)
    kernel = np.exp(-d2 / 1.8)
    field = (kernel @ data[active] / np.maximum(kernel.sum(axis=1,keepdims=True), .001))
    field = field.reshape(len(Y), len(X), 2)
    field[:, :2] = 0
    field[:, -1] = 0
    field[-1] = 0
    pixels = np.rint(field * 16)
    assert np.abs(pixels).max() < 128
    return pixels.astype('i1')

def bake(source):
    scene = bpy.context.scene
    rig = bpy.data.objects['Grey Wolf • FK']
    body = [o for o in scene.objects if o.type == 'MESH' and o.name.startswith(('Forehead', 'Scapula', 'Thigh'))]
    assert len(body) == 5
    assert scene.camera.data.type == 'ORTHO'
    for key, frame in source:
        # Matrix setters also touch unkeyed location channels; restore them
        # before sampling the next authored pose.
        for bone in rig.pose.bones:
            bone.matrix_basis = Matrix.Identity(4)
        scene.frame_set(frame)
        p = projected(scene, body)
        anchors = {b.name:b.matrix.copy() for b in rig.pose.bones if 'paw' in b.name or b.name in ('Head','Jaw','Tail3')}
        delta = inhale(rig)
        q = projected(scene, body)
        err = max((a.col[i]-rig.pose.bones[k].matrix.col[i]).length for k,a in anchors.items() for i in range(4))
        assert err < .0001, (key, err)
        field = residual(p, q)
        assert field[:,:,1].min() < -40
        keys[key] = base64.b64encode(field.tobytes()).decode('ascii')
        print(key, 'lift', round(delta.z, 3), 'surface y min(px)', field[:,:,1].min()/16, 'locked error',err, flush=True)
        if '--preview' in sys.argv and key in ('listen24','idle00','stride17'):
            PREVIEW.mkdir(exist_ok=True, parents=True)
            scene.render.filepath = str(PREVIEW / (key + '_reference.png'))
            anim = rig.animation_data
            action = anim.action
            anim.action = None
            bpy.ops.render.render(write_still=True)
            anim.action = action


assert Path(bpy.data.filepath).name == 'WolfTalk.blend'
bake([('idle00',1), ('talk13',14)] + [('stride%02d'%i,101+i) for i in range(24)]
     + [('brake%02d'%i,125+i) for i in range(12)])
bpy.ops.wm.open_mainfile(filepath=str(ROOT / 'art/grey_wolf/motion/WolfListen.blend'))
bake([('listen%02d'%i,1+2*i) for i in (24, 37)])
TARGET.write_text(
    'extends RefCounted\n# Generated by tools/dawn_breath.py. Signed XY pairs in 1/16th texels, row-major.\n'
    'const X = %s\nconst Y = %s\nconst PLATES = {\n%s}\n' % (
        X.tolist(), Y.tolist(),
        ''.join('\t"%s": "%s",\n' % item for item in keys.items())), encoding='utf8')
