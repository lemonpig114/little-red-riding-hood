"""Blender 5.2: open Stitch.blend in background, then -P tools/rig_stitch.py.
Non-destructive: writes Stitch_rig.blend beside the source.
"""
import bpy, numpy as np, math
from pathlib import Path
from mathutils import Vector as V, Quaternion as Q
from math import sin,cos,pi,sqrt
out=Path(bpy.data.filepath).parent
assert Path(bpy.data.filepath).name=='Stitch.blend'
bpy.context.preferences.filepaths.save_version=0
sc=bpy.context.scene
for name in ['load','flight']:
    c=bpy.data.collections[name]
    for ob in list(c.objects):bpy.data.objects.remove(ob,do_unlink=True)
    bpy.data.collections.remove(c)
bpy.ops.outliner.orphans_purge(do_recursive=True)
col=bpy.data.collections['alert']
members=[o for o in col.objects if o.type in {'MESH','CURVE'}]
bpy.ops.object.select_all(action='DESELECT')
# Convert whiskers, stitches and ear fringe to bind them in the same space.
for o in members:
    if o.type=='CURVE':o.select_set(True)
bpy.context.view_layer.objects.active=bpy.data.objects['Cleft']
bpy.ops.object.convert(target='MESH')
members=[o for o in col.objects if o.type=='MESH']
arm=bpy.data.armatures.new('Stitch')
rig=bpy.data.objects.new('ARM_Stitch',arm)
sc.collection.objects.link(rig)
bpy.context.view_layer.objects.active=rig
bpy.ops.object.select_all(action='DESELECT')
rig.select_set(True);rig.show_in_front=True;arm.display_type='STICK'
bpy.ops.object.mode_set(mode='EDIT')
def bone(name,a,b,parent=None,ctrl=False):
    e=arm.edit_bones.new(name)
    e.head=a;e.tail=b;e.use_deform=not ctrl
    if parent:e.parent=arm.edit_bones[parent]
    if parent and (e.head-e.parent.tail).length<1e-5 and not ctrl:e.use_connect=True
    return e
def joint(a,b,l,r,sign):
    v=b-a;u=v.normalized()
    q=(v.length_squared+l*l-r*r)/(2*v.length)
    return a+u*q+V((-u.z,0,u.x)).normalized()*sign*sqrt(l*l-q*q)
A=V((-.576,0,.831));B=V((.442,0,.76));H=V((-1.026,0,1.294))
base=H.lerp(A,.36)
bone('root',(0,0,0),(-.45,0,0),ctrl=True)
bone('pelvis',B,B+V((-.19,0,.05)),'root')
bone('spine',B+V((-.19,0,.05)),(-.252,0,.87),'pelvis')
bone('chest',(-.252,0,.87),A,'spine')
bone('neck',A,base,'chest')
bone('head',base,H+V((-.36,0,-.10)),'neck')
bone('nose',H+V((-.37,0,-.13)),H+V((-.51,0,-.14)),'head')
bone('tail',B+V((.46,0,0)),B+V((.85,0,.12)),'pelvis')
legs={};axes={}
for s,side in [(-1,'.L'),(1,'.R')]:
    hip=B+V((0,s*.30,.018));heel=V((.666-.063*s,s*.36,.139))
    knee=joint(hip,heel,.554,.576,-1)
    shoulder=A+V((0,s*.246,.019));wrist=V((-.533-s*.082,s*.262,.124))
    elbow=joint(shoulder,wrist,.336,.446,1)
    legs[side]=(hip,knee,heel,shoulder,elbow,wrist)
    bone('rump'+side,hip,knee,'pelvis')
    bone('calf_coat'+side,knee,heel,'rump'+side)
    for prefix,start,mid,end,tip,parent in [
        ('front',shoulder,elbow,wrist,wrist+V((-.238,0,-.048)),'chest'),
        ('hind',hip,knee,heel,heel+V((-.524,0,-.061)),'pelvis')]:
        bone(prefix+'_upper'+side,start,mid,parent)
        bone(prefix+'_lower'+side,mid,end,prefix+'_upper'+side)
        bone(prefix+'_paw'+side,end,tip,prefix+'_lower'+side)
        bone('IK_'+prefix+side,end,tip,'root',True)
    begin=H+V((.104,s*.12,.17))
    a=.46 if s<0 else -.055
    axis=V((sin(a),.245*s,cos(a))).normalized()*(1.16 if s<0 else 1.014)
    axes[side]=(begin,axis)
    prev='head'
    for j in range(3):
        name='ear_%d'%j+side
        bone(name,begin+axis*(j/3),begin+axis*((j+1)/3),prev)
        prev=name
bpy.ops.object.mode_set(mode='POSE')
for pb in rig.pose.bones:
    pb.rotation_mode='QUATERNION'
    if pb.name.startswith('calf_coat'):
        c=pb.constraints.new('STRETCH_TO')
        c.target=rig;c.subtarget='IK_hind'+pb.name[-2:]
        c.rest_length=pb.bone.length;c.volume='NO_VOLUME'
    if pb.name.startswith('IK_'):
        pb.bone.color.palette='THEME04'
        key=pb.name[3:-2];side=pb.name[-2:]
        low=rig.pose.bones[key+'_lower'+side]
        ik=low.constraints.new('IK');ik.target=rig;ik.subtarget=pb.name;ik.chain_count=2;ik.use_stretch=False
        paw=rig.pose.bones[key+'_paw'+side]
        c=paw.constraints.new('COPY_ROTATION');c.target=rig;c.subtarget=pb.name
    elif pb.name.startswith('ear'):pb.bone.color.palette='THEME03'
bpy.ops.object.mode_set(mode='OBJECT')
def fade(a,b,x):
    u=np.clip((x-a)/(b-a),0.,1.)
    return u*u*(3-2*u)
def dist(p,a,b):
    v=np.array(b-a)
    d=p-np.array(a)
    f=np.clip(np.sum(d*v,axis=1)/np.dot(v,v),0.,1.)
    return np.linalg.norm(d-f[:,None]*v,axis=1)
def weights(name,p):
    x,y,z=p.T
    side='.L' if y.mean()<0 else '.R'
    hip,knee,heel,sh,el,wr=legs[side]
    if name.startswith(('Folded','Cartilage','Inner fringe','Ear down')):
        a,b=axes[side]
        t=np.sum((p-np.array(a))*np.array(b),axis=1)/b.length_squared
        one=fade(.19,.47,t);two=fade(.53,.80,t)
        return {'ear_0'+side:1-one,'ear_1'+side:one-two,'ear_2'+side:two}
    if name.startswith(('Bib','Mending')):
        hipw=fade(-.12,.30,x)
        chest=fade(.08,-.51,x)
        neck=chest*fade(.91,1.26,z)*fade(-.4,-.85,x)
        return {'pelvis':hipw,'spine':1-hipw-chest,'chest':chest-neck,'neck':neck}
    if name.startswith('Haunch'):
        calf=fade(.015,.235,dist(p,hip,knee)-dist(p,knee,heel))*fade(.56,.22,z)
        rump=fade(.72,1.22,z)*.53
        return {'rump'+side:1-calf-rump,'calf_coat'+side:calf,'pelvis':rump}
    if name.startswith(('Paw','Claw')):
        hind=x>-.12
        # Distinguish distal digits from the forearm by distance to its centreline.
        toe=heel+V((-.524,0,-.061));ft=wr+V((-.238,0,-.048))
        hind=dist(p,toe,heel)<np.minimum(dist(p,ft,wr),np.minimum(dist(p,el,wr),dist(p,el,sh)))
        front=(~hind).astype(float)
        upper=fade(-.11,.10,dist(p,el,wr)-dist(p,sh,el))*front
        pad=fade(.234,.108,z)*fade(.05,-.073,x-wr.x)*front
        pad=np.minimum(pad,front-upper)
        return {'hind_paw'+side:hind.astype(float),'front_upper'+side:upper,
                'front_lower'+side:front-upper-pad,'front_paw'+side:pad}
    if name.startswith('Scut'):return 'tail'
    if name.startswith(('Nose','Nostril','Cleft')):return 'nose'
    if name.startswith('Mask'):
        n=fade(-1.37,-1.52,x)*.72
        return {'head':1-n,'nose':n}
    return 'head'

total=0
for obj in members:
    n=len(obj.data.vertices)
    xyz=np.empty(n*3,'f');obj.data.vertices.foreach_get('co',xyz)
    pts=xyz.reshape(-1,3)
    # Guard hairs use their root weights for the full strand, avoiding stretching.
    stride=5 if 'directional coat' in obj.name else (3 if 'Ear down' in obj.name else 1)
    w=weights(obj.name,pts[::stride])
    if isinstance(w,str):
        obj.vertex_groups.new(name=w).add(list(range(n)),1.,'REPLACE')
    else:
        values=np.maximum(np.stack(list(w.values()),axis=1),0)
        assert np.allclose(values.sum(1),1,atol=.0001),obj.name
        q=np.rint(255*values).astype(int)
        q[np.arange(len(q)),q.argmax(1)]+=255-q.sum(1)
        for key,vals in zip(w,q.T):
            if not vals.any():continue
            group=obj.vertex_groups.new(name=key)
            for b in np.unique(vals):
                if b==0:continue
                idx=np.flatnonzero(vals==b)
                vertices=(idx[:,None]*stride+np.arange(stride)).ravel()
                group.add(vertices.tolist(),float(b)/255,'REPLACE')
    obj.parent=rig
    mod=obj.modifiers.new('Stitch deformation','ARMATURE')
    mod.object=rig;mod.use_deform_preserve_volume=True
    total+=n
print('Bound',len(members),'meshes /',total,'vertices /',len(arm.bones),'bones')
sc.render.fps=30
sc.frame_start=1;sc.frame_end=48
prev={}
for f,load,fly,reach,fall in [(1,0,0,0,0),(6,0,0,0,0),(13,1,0,0,0),(16,.75,0,0,0),(19,0,.46,.48,0),(23,0,1,1,0),(26,0,.72,.66,.5),(29,0,.30,.16,1),(31,.40,.08,0,.95),(34,.85,0,0,0),(39,.21,0,0,0),(45,0,0,0,0),(48,0,0,0,0)]:
    for pb in rig.pose.bones:
        name=pb.name
        side=-1 if name.endswith('.L') else 1
        delta=V((0,0,0));r=0.
        if name=='root':delta.z=.48*fly
        if name=='pelvis':
            delta=V((.054*load,0,-.071*load+.042*fly))
            r=-.12*load+.028*fly-.076*fall
        if name=='spine':r=-.038*load
        if name=='neck':r=-.24*load-.21*fly
        if name=='head':r=.28*load+.13*fly+.064*fall
        if name.startswith('ear_'):
            seg=int(name[4])
            r=[.75,.10,-.04][seg]*load+[.87,.15,-.05][seg]*fly+.04*fall
            if side>0:r*=1.28
            if f in (6,39):r+=.105*side if seg==0 else -.029*side
        if name=='tail':r=-.19*load+.10*fly
        if name.startswith('rump'):r=-.76*reach
        if name=='nose' and f in (6,16,39,45):delta.z=.009
        if name.startswith('IK_front'):
            delta=V((-(.435+.126*side)*reach,0,(.253+.038*side)*fly-.48*fall*fly))
            r=-.38*reach
        if name.startswith('IK_hind'):
            delta=V((.716*reach+.035*fall,0,(.338+.074*side)*reach+.18*fall+.098*sin(pi*reach)))
            r=-2.68*reach-.28*fall
        basis=pb.bone.matrix_local.to_3x3()
        pb.location=basis.inverted()@delta
        q=Q(basis.inverted()@V((0,1,0)),r)
        if name in prev and q.dot(prev[name])<0:q.negate()
        prev[name]=q.copy();pb.rotation_quaternion=q
        if name in ('pelvis','root','nose') or name.startswith('IK_'):pb.keyframe_insert('location',frame=f)
        if not name.endswith(('_upper.L','_lower.L','_upper.R','_lower.R','_paw.L','_paw.R')):pb.keyframe_insert('rotation_quaternion',frame=f)
rig.animation_data.action.name='Stitch | hop study (in place)'
for f,label in [(1,'Alert'),(13,'Compress'),(23,'Extend'),(29,'Fore contact'),(34,'Recover'),(48,'Alert')]:
    sc.timeline_markers.new(label,frame=f)
sc.camera=bpy.data.objects['Plate']
sc.camera.data.ortho_scale=4.52
sc.camera.location.x+=.21
sc.render.resolution_x=900;sc.render.resolution_y=720
sc.cycles.samples=5
for f in [1,13,23,29,34,48]:
    sc.frame_set(f)
    for side in ['.L','.R']:
        for part in ['front','hind']:
            a=rig.pose.bones[part+'_paw'+side].head
            b=rig.pose.bones['IK_'+part+side].head
            err=(a-b).length
            print('effector',f,part,side,round(err,5))
    if f in (13,23):
        sc.render.filepath=str(out/('rig_%02d.png'%f))
        bpy.ops.render.render(write_still=True)
sc.frame_set(1)
sc.render.filepath='//rig_preview.png'
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.overlay.show_overlays=True
            area.spaces.active.overlay.show_floor=False
            area.spaces.active.overlay.show_extras=False
            area.spaces.active.overlay.show_relationship_lines=False
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Stitch_rig.blend'),compress=True)
