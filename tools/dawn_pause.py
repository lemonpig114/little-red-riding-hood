"""Blender 5.2: -b art/grey_wolf/motion/WolfTalk.blend -P tools/dawn_pause.py.
Build projected V6 skin offsets for planting a raised paw and settling the tail.
This generates no new texture and does not modify existing .blend actions.
"""
import base64
import sys
from pathlib import Path
from math import acos, atan2, cos, sin

import bpy
import numpy as np
from mathutils import Matrix, Vector
from bpy_extras.object_utils import world_to_camera_view

root = Path(__file__).resolve().parents[1]
STEP = 10
X = np.arange(72, 743, STEP)
Y = np.arange(172, 473, STEP)
N = len(X)*len(Y)
YY, XX = np.meshgrid(Y, X, indexing='ij')
grid = np.stack((XX.ravel(), YY.ravel()), axis=1)
poses = {}
F, H = ('Forepaw', 'Hindpaw')
eyes = {}
foot = {}
bases = {}
s = bpy.context.scene


def set_frame(rig, frame):
    for b in rig.pose.bones:
        b.matrix_basis = Matrix.Identity(4)
    s.frame_set(frame)


def pix(v):
    p = world_to_camera_view(s, s.camera, v)
    return np.array((756*p.x, 494*(1-p.y)))


def points(objects):
    dg = bpy.context.evaluated_depsgraph_get()
    uv = []
    for o in objects:
        skin = o.evaluated_get(dg)
        v = np.empty(len(skin.data.vertices)*3, dtype='f')
        skin.data.vertices.foreach_get('co', v)
        b = np.array(s.camera.matrix_world.inverted() @ skin.matrix_world)
        v = v.reshape(-1,3) @ b[:3,:3].T + b[:3,3]
        v[:,:2] *= (756 / s.camera.data.ortho_scale, -756 / s.camera.data.ortho_scale)
        v[:,:2] += (378,247)
        uv.append(v)
    return np.concatenate(uv)


def project(p, q, changed, ell=7.2):
    # A sparse smooth map to the visible face of the skinned coat, not to the
    # skeleton. Pick the surface nearest the camera where two limbs overlap.
    cell = np.rint((p[:,:2]-(X[0],Y[0]))/STEP).astype(int)
    good = (cell[:,0]>=0) & (cell[:,0]<len(X)) & (cell[:,1]>=0) & (cell[:,1]<len(Y))
    ids = cell[good,1]*len(X)+cell[good,0]
    z = p[good,2]
    closest = np.full(N,-np.inf)
    np.maximum.at(closest,ids,z)
    weights = np.exp(8.*(z-closest[ids]))
    dv = q[good,:2]-p[good,:2]
    def add(w):
        return np.bincount(ids,weights=w,minlength=N)
    mass = add(weights)
    velocity = np.stack([add(a*weights)/np.maximum(1e-8,mass) for a in dv.T],axis=1)
    active = (mass>0) & (np.linalg.norm(velocity,axis=1)>1e-4)
    out = np.zeros((N,2))
    # Local interpolation into guard hair/silhouette only; no distant influence.
    if active.any():
        near = (np.abs(velocity).max(axis=1)>0)
        dx = grid[:,None,:]-grid[None,near,:]
        r = (dx**2).sum(axis=-1)
        kernel = np.exp(-r/(2*ell**2))*(r<=4*ell**2)
        normalized = kernel @ velocity[near] / np.maximum(1, kernel.sum(axis=1,keepdims=True))
        out = np.where((mass>0)[:, None], velocity, normalized)
    out[~changed(grid)] = 0.
    return out


def rz(m, angle):
    return Matrix.Rotation(angle, 3, 'X') @ m


def yz(v):
    return complex(v.y,v.z)


def cis(angle):
    return complex(cos(angle),sin(angle))


def plant(rig, soles, mix=1.):
    p = rig.pose.bones
    travels = []
    for front in (True,False):
        for side in ('.L','.R'):
            a,b,c,toe = [p[n+side] for n in
                        (('Arm','Radius','Wrist',F) if front else ('Thigh','Shin','Hock',H))]
            toe_anchor = toe.head.copy()
            tpl = soles[toe.name]
            height = toe_anchor.z-tpl.translation.z
            # Keep the X/Y of the existing footprint and do not disturb a
            # paw that is already flat on the contact plane.
            flat = toe.matrix.to_3x3().col[1].angle(tpl.to_3x3().col[1]) < .012
            if height < .012 and flat:
                travels.append((toe_anchor.copy(),toe_anchor.copy(),False))
                continue
            toe_anchor.z = toe_anchor.z*(1.-mix)+tpl.translation.z*mix
            # Rebuild the top two limbs with the V6 side-view bend signs.
            # Keep the metacarpal's pitch where anatomically possible.
            lower = c.tail-c.head
            P = yz(toe_anchor)-yz(a.head)
            A,B = a.length,b.length
            V = P-yz(lower)
            # If the original wrist direction would over-extend the elbow,
            # tip it gradually back towards vertical until it fits.
            for i in range(1,13):
                if abs(V) < A+B-1.e-5: break
                lower = lower.lerp(Vector((0, 0, -c.length)), i/12)
                lower.normalize()
                lower *= c.length
                V = P-yz(lower)
            d=abs(V)
            # A few extremes have a straight knee. Land nearer the shoulder
            # by the minimum required distance instead of stretching the shin.
            if d>A+B-1.e-5:
                new_y = (abs(A+B-1.e-4)**2-V.imag**2)**.5
                need = (new_y if V.real>0 else -new_y)-V.real
                toe_anchor.y += need
                V = complex(V.real+need,V.imag)
                d=abs(V)
            angle = atan2(V.imag,V.real)+(1 if front else -1)*acos(max(-1.,min(1.,(A*A+d*d-B*B)/(2*A*d))))
            elbow = a.head+Vector((0.,(A*cis(angle)).real,(A*cis(angle)).imag))
            wrist = toe_anchor-lower
            old = toe.head.copy()
            for limb, start, end in ((a,a.head.copy(),elbow),(b,elbow,wrist),(c,wrist,toe_anchor)):
                C=limb.matrix.to_3x3()
                direction = C.col[1].rotation_difference(end-start)
                limb.matrix=Matrix.Translation(start) @ direction.to_matrix().to_4x4() @ C.to_4x4()
                bpy.context.view_layer.update()
            toe.matrix = Matrix.Translation(toe_anchor) @ toe.matrix.to_quaternion().slerp(tpl.to_quaternion(),mix).to_matrix().to_4x4()
            bpy.context.view_layer.update()
            travels.append((old,toe.head.copy(),True))
    return travels


def tail(rig):
    p = rig.pose.bones
    # Small arcs about the four existing hinges. Distal segments lag at
    # runtime; the end has the most travel but does not wag the haunch.
    for i, pitch in enumerate((.075,.043,.023,.015)):
        b = p['Tail'+str(i)]
        R = b.bone.matrix_local.to_3x3()
        roll = (.19,.1,.06,.03)[i]
        b.rotation_quaternion = (R.transposed() @ Matrix.Rotation(pitch,3,'X') @ Matrix.Rotation(roll,3,'Y') @ R).to_quaternion() @ b.rotation_quaternion
    bpy.context.view_layer.update()


def iris(name):
    m = bpy.data.objects['Nod'].matrix_world
    pt = np.array((.472-.824*.022+.56*.05,-.878-.56*.022-.824*.05,.163))
    center = pix(m@Vector(pt))
    along = pix(m@Vector(pt+np.array((.56,-.824,0))*.14))-center
    up = pix(m@Vector(pt+(0,0,.125)))-center
    eyes[name]=(*center,*along,*up)


def measure(rows, eye_only=False):
    rig = bpy.data.objects['Grey Wolf • FK']
    set_frame(rig,1)
    soles = {b.name:b.matrix.copy() for b in rig.pose.bones if 'paw' in b.name}
    objs = [o for o in s.objects if o.type=='MESH' and
            o.name.startswith(('Forehead','Scapula','Thigh','Brush','Metacarpal','Digit','Horn'))]
    for name, frame in rows:
        set_frame(rig,frame)
        iris(name)
        if eye_only:continue
        p=points(objs)
        if name.startswith(('stride','brake')):
            legs=plant(rig,soles)
            field=project(p,points(objs),lambda at: at[:,1]>285)
            foot[name]=[(round(float(pix(a)[0]),2),round(float(pix(a)[1]),2),round(float(pix(b)[0]),2),round(float(pix(b)[1]),2),m) for a,b,m in legs]
            assert all(abs(pix(a)[0]-pix(b)[0])<7 or not m for a,b,m in legs), (name,legs)
        else:
            field=np.zeros((N,2))
        set_frame(rig,frame)
        tail(rig)
        swing=project(p,points(objs),lambda at: at[:,0]>525)
        data=np.rint(np.concatenate((field,swing),axis=1)*4).clip(-127,127).astype('i1')
        poses[name]=base64.b64encode(data.tobytes()).decode('ascii')
        print(name, 'plant and tail', np.abs(data.reshape(N,4)).max(axis=0)/4, flush=True)
        if '--preview' in sys.argv and name=='stride17':
            set_frame(rig,frame)
            plant(rig,soles)
            out=root/'exports/dawn/pause'
            out.mkdir(exist_ok=True,parents=True)
            saved=rig.animation_data.action
            rig.animation_data.action=None
            s.render.filepath=str(out/"stride17_ground_reference.png")
            bpy.ops.render.render(write_still=True)
            rig.animation_data.action=saved

if __name__ == "__main__":
    measure([('talk13',14)] + [('stride%02d'%i,101+i) for i in range(24)]
            + [('brake%02d'%i,125+i) for i in range(12)])
    measure([('talk%02d'%i,1+i) for i in range(96)],True)
    def switch(clip):
        global s
        bpy.ops.wm.open_mainfile(filepath=str(root/'art/grey_wolf/motion'/('Wolf'+clip+'.blend')))
        s=bpy.context.scene

    switch('Listen')
    measure([('listen%02d'%i,1+2*i) for i in (24,37)])
    measure([('listen%02d'%i,1+2*i) for i in range(48)],True)
    switch('Motion')
    measure([('idle00',33)])
    measure([('idle%02d'%i,33+4*i) for i in range(18)],True)
    eyes['wait00']=eyes['talk00']
    FILENAME=root/'godot_project/opening/pause_track.gd'
    # Deflate the mostly empty grid and its slowly varying signed deltas.
    import zlib
    def encode(value):
        a=zlib.compress(base64.b64decode(value),9)
        return base64.b64encode(a).decode('ascii')
    with FILENAME.open('w',encoding='utf8',newline='\n') as out:
        out.write('extends RefCounted\n# Generated by tools/dawn_pause.py. Deflate-compressed signed leg XY and tail XY, in quarter texels.\n')
        out.write('const X=%r\nconst Y=%r\nconst PLATES={\n'% (X.tolist(),Y.tolist()))
        for name,val in poses.items():
            out.write('\t"%s":"%s",\n' % (name,encode(val)))
        out.write('}\nconst EYES={\n')
        for name,val in eyes.items():
            out.write('\t"%s":[%s],\n'%(name,','.join('%.3f'%v for v in val)))
        out.write('}\nconst CONTACTS={\n')
        for name,legs in foot.items():
            out.write('\t"%s":[%s],\n'%(name,','.join('Vector4(%s)'%(','.join(map(str,a[:4]))) for a in legs)))
        out.write('}\n')
