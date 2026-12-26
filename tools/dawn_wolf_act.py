"""Wolf V6, Blender 5.2. Create an editable entry performance without overwriting old actions.

blender -b --factory-startup -t 8 --python-exit-code 11 -P tools/dawn_wolf_act.py -- --watch
blender -b --factory-startup -t 6 --python-exit-code 11 -P tools/dawn_wolf_act.py -- --fields

The larger head turn and polite greeting are rendered from V6 in 3D. The
remaining stage business uses projected actual skinned/rigid surface delta
samples, retaining the original source cel, paw patches and scene rendering.
"""
import base64
import math
import os
from pathlib import Path
import sys
import zlib

# Small lattice solve, no reason to use all BLAS threads in each process.
os.environ["OPENBLAS_NUM_THREADS"]="1"
os.environ["OMP_NUM_THREADS"]="1"
os.environ["MKL_NUM_THREADS"]="1"
import bpy
import numpy as np
from mathutils import Matrix, Euler, Vector
from bpy_extras.object_utils import world_to_camera_view

ROOT=Path(__file__).resolve().parents[1]
MOTION=ROOT/"art/grey_wolf/motion"
ART=ROOT/"godot_project/opening/art"
QA=ROOT/"exports/dawn/wolf_performance"
SRC=QA/"greeting_source"
TRACK=ROOT/"godot_project/opening/wolf_act_track.gd"
WATCH=29
FRAME=160
MID=(14,17,18,19,20,21,22,24,29,32,36,39,44,46,37,38)
POSE_ORDERS=("pitch","yaw","ear_l","ear_r","jaw","scent")
RESX,RESY=756,494
X=np.array([0]+list(range(72,743,10))+[756])
Y=np.array([0,44,62,80,98,116,134,152]+list(range(172,473,10))+[494])
G=np.stack(np.meshgrid(X,Y),axis=-1).reshape((-1,2))
SITES=np.flatnonzero((G[:,0]>=72)&(G[:,0]<=432)&(G[:,1]>=44)&(G[:,1]<=292))
GP=G[SITES].astype(float)
XX=(X[:-1]+X[1:])*.5
YY=(Y[:-1]+Y[1:])*.5
site_index=np.full(len(G),-1,dtype=np.int32)
site_index[SITES]=np.arange(len(SITES))
dist2=((GP[:,None,:]-GP[None,:,:])**2).sum(axis=2)
KERNEL=np.exp(-dist2/192.)*(dist2<16**2)
field_data={}
meta_data={}
volume_checks={}
face_audit={}
src_cache={}
s=None
rig=None


def ready(file):
    global s,rig
    bpy.ops.wm.open_mainfile(filepath=str(MOTION/(file+".blend")))
    s=bpy.context.scene
    rig=next(x for x in s.objects if x.type=="ARMATURE")
    assert s.camera.data.type=="ORTHO"
    assert (s.render.resolution_x,s.render.resolution_y)==(RESX,RESY)


def bump(name,x=0,y=0,z=0):
    p=rig.pose.bones[name]
    R=p.bone.matrix_local.to_3x3()
    q=(R.transposed()@Euler((x,y,z)).to_matrix()@R).to_quaternion()
    p.rotation_quaternion=q@p.rotation_quaternion


def markers():
    return bpy.data.objects["Nod"],bpy.data.objects["Mandible"]


def reset(frame):
    for b in rig.pose.bones:
        b.matrix_basis=Matrix.Identity(4)
    s.frame_set(frame)
    bpy.context.view_layer.update()


def cam_px(vec):
    p=world_to_camera_view(s,s.camera,vec)
    return np.array((RESX*p.x,RESY*(1-p.y)),dtype=float)


def watchedit(j):
    """Head first, cervical arc following, ears not glued to either."""
    t=j/(WATCH-1)
    head=t*(1.16-.16*t)
    neck=t*(.74+.26*t)
    # Keep the forefeet exactly in the original plane. Neck and head
    # articulate separately; add a slight down-gaze over the shoulder.
    bump("Neck",.068*neck+.041*math.sin(math.pi*t),-.023*t,.680*neck)
    bump("Head",.097*head+.116*math.sin(math.pi*t),-.053*t,.990*head)
    for side,sign in [("L",1),("R",-1)]:
        o=bpy.data.objects.get("Listen."+side)
        if o:
            o.rotation_euler.x+=.047*t*sign
            o.rotation_euler.z+=.078*t*sign
    bpy.context.view_layer.update()


def write_watch():
    ready("WolfTalk")
    reset(136)
    stored={p.name:p.matrix_basis.copy() for p in rig.pose.bones}
    ears=[bpy.data.objects["Listen.L"],bpy.data.objects["Listen.R"]]
    ear_base=[o.rotation_euler.copy() for o in ears]
    rig.animation_data_clear()
    for o in ears:
        o.animation_data_clear()
    for o in bpy.data.collections["04 | Amber"].objects:
        o.animation_data_clear()
    for name,m in stored.items():
        rig.pose.bones[name].matrix_basis=m
    bpy.context.view_layer.update()
    feet={p.name:p.matrix.copy() for p in rig.pose.bones if "paw" in p.name}
    for j in range(WATCH):
        f=FRAME+j
        s.frame_set(f)
        for name,m in stored.items():
            rig.pose.bones[name].matrix_basis=m
        for o,e in zip(ears,ear_base):
            o.rotation_euler=e
        watchedit(j)
        for p in rig.pose.bones:
            p.keyframe_insert(data_path="rotation_quaternion",frame=f,group=p.name)
            p.keyframe_insert(data_path="location",frame=f,group=p.name)
        for o in ears:
            o.keyframe_insert(data_path="rotation_euler",frame=f)
        drift=max((rig.pose.bones[k].matrix.translation-v.translation).length for k,v in feet.items())
        assert drift<.002,(j,drift)
    s.frame_start,s.frame_end=FRAME,FRAME+WATCH-1
    s.timeline_markers.clear()
    for i,label in [(0,"Release to V6 brake11"),(9,"Profile / down the bank"),(18,"Eye line over near shoulder"),(28,"Rear limit, all paws planted")]:
        s.timeline_markers.new(label,frame=FRAME+i)
    rig["Dawn blocking"]="160–188: planted profile to rear; gaze, shoulder and mouth are layered by the opening director."
    rig["Original source"]="WolfTalk.blend / brake11 camera and base. Existing skin weights unchanged."
    s.frame_set(FRAME)
    s.cycles.samples=3
    s.render.use_persistent_data=True
    s.render.resolution_percentage=100
    s.render.use_border=False
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(MOTION/"WolfPerformance.blend"),compress=True)
    SRC.mkdir(exist_ok=True,parents=True)
    clips=[0,14,28] if "--smoke" in sys.argv else range(WATCH)
    for j in clips:
        s.frame_set(FRAME+j)
        bpy.context.view_layer.update()
        s.render.filepath=str(ART/f"wolfwatch{j:02d}.png") if "--smoke" not in sys.argv else str(SRC/f"smoke_watch{j:02d}.png")
        print("WATCH",j,flush=True)
        bpy.ops.render.render(write_still=True)
        # A small true 3D second render gives the greeting a real oral
        # cavity, rather than stretching fur when the mouth opens.
        controls=rig.animation_data
        active=controls.action
        pose={p.name:p.matrix_basis.copy() for p in rig.pose.bones}
        controls.action=None
        for p in rig.pose.bones:
            p.matrix_basis=pose[p.name]
        bump("Jaw",.166)
        bpy.context.view_layer.update()
        nod,_=markers()
        center=cam_px(nod.matrix_world@Vector((0.,-1.18,-.495)))
        tile=(144,96)
        x,y=[int(round(a-b/2)) for a,b in zip(center,tile)]
        x,y=max(2,min(x,RESX-tile[0]-2)),max(2,min(y,RESY-tile[1]-2))
        s.render.use_border=s.render.use_crop_to_border=True
        s.render.border_min_x,s.render.border_max_x=x/RESX,(x+tile[0])/RESX
        s.render.border_min_y,s.render.border_max_y=(RESY-y-tile[1])/RESY,(RESY-y)/RESY
        s.render.filepath=str(SRC/f"open{j:02d}.png")
        (SRC/f"open{j:02d}.txt").write_text(f"{x},{y},{tile[0]},{tile[1]}")
        bpy.ops.render.render(write_still=True)
        s.render.use_border=s.render.use_crop_to_border=False
        controls.action=active


def vec_project(obj,coords):
    cam=np.array(s.camera.matrix_world.inverted()@obj.matrix_world)
    v=coords@cam[:3,:3].T+cam[:3,3]
    v[:,:2]*=(RESX/s.camera.data.ortho_scale,-RESX/s.camera.data.ortho_scale)
    v[:,:2]+=(RESX/2,RESY/2)
    return v


def surfaces():
    select=[]
    prefixes=("Forehead","Nasal plane","Chin","Palate","Lip seam","Pinna","Orbital fold","Scapula","Canine","Inner lip")
    for ob in s.objects:
        if ob.type=="MESH" and ob.name.startswith(prefixes):
            coords=np.empty(len(ob.data.vertices)*3,"f")
            ob.data.vertices.foreach_get("co",coords)
            coords=coords.reshape((-1,3))
            jump=2 if len(coords)>2000 else 1
            select.append((ob,coords[::jump].copy(),jump))
    return select


def surface_pixels(select):
    out=[]
    graph=bpy.context.evaluated_depsgraph_get()
    for o,static,jump in select:
        e=o.evaluated_get(graph)
        if o.modifiers:
            xyz=np.empty(len(e.data.vertices)*3,dtype="f")
            e.data.vertices.foreach_get("co",xyz)
            coords=xyz.reshape((-1,3))[::jump]
        else:
            coords=static
        out.append(vec_project(e,coords))
    return np.concatenate(out)


def raster_info(p):
    row=np.searchsorted(YY,p[:,1])
    col=np.searchsorted(XX,p[:,0])
    ids=site_index[row*len(X)+col]
    valid=ids>=0
    indices=ids[valid]
    z=p[valid,2]
    close=np.full(len(GP),-np.inf)
    np.maximum.at(close,indices,z)
    weight=np.exp(7.*(z-close[indices]))
    mass=np.bincount(indices,weights=weight,minlength=len(GP))
    denom=np.maximum(.2,KERNEL@(mass>0))
    return valid,indices,weight,mass,KERNEL,denom


def projection(p,q,info):
    valid,indices,weight,mass,kernel,denom=info
    displacement=q[valid,:2]-p[valid,:2]
    vals=np.stack([np.bincount(indices,weights=d*weight,minlength=len(GP)) for d in displacement.T],axis=1)
    vals/=np.maximum(mass[:,None],.001)
    field=(kernel@vals)/denom[:,None]
    # Fixed exit patches and paws. Very low frequencies are merged with
    # the native breathing mesh only inside the moving upper silhouette.
    fade=np.clip((298-GP[:,1])/25.,0.,1.)*np.clip((442-GP[:,0])/28.,0.,1.)
    fade*=np.clip((GP[:,0]-58)/22,0.,1.)
    return field*fade[:,None]


def nose_px():
    return cam_px(bpy.data.objects["Nod"].matrix_world@Vector((0,-2.04,-.274)))


def scent_reach():
    # Retarget the nape along a short diagonal: reach down and forward
    # over the rim. Solve with bounded rotations, not a translation or
    # scale of the muzzle. Keep all four limbs in their original pose.
    joints=("Spine","Chest","Neck","Head")
    pose={p.name:p.matrix_basis.copy() for p in rig.pose.bones}
    fixed={p.name:p.matrix.copy() for p in rig.pose.bones if p.name.startswith(("Shoulder","Thigh"))}
    tip=nose_px()
    J=[]
    for n in joints:
        bump(n,.038)
        bpy.context.view_layer.update()
        J.append((nose_px()-tip)/.038)
        rig.pose.bones[n].matrix_basis=pose[n]
        bpy.context.view_layer.update()
    A=np.stack(J,axis=1)
    reg=np.diag([310.,140.,85.,67.])
    wanted=np.array((-14.0,20.0))
    angles=np.linalg.solve(A.T@A+reg,A.T@wanted)
    angles=np.clip(angles,[-.12,-.21,-.23,-.25],[.12,.21,.23,.25])
    for n,x in zip(joints,angles):
        bump(n,float(x))
    bpy.context.view_layer.update()
    for n,m in fixed.items():
        rig.pose.bones[n].matrix=m
    bpy.context.view_layer.update()


def apply_channel(name,ears,preserve,key):
    if name=="scent":
        if key.startswith(("listen","wolfsmell")):
            scent_reach()
        return
    if name in ("pitch","yaw"):
        points={p.name:p.matrix.copy() for p in rig.pose.bones if p.name.startswith(("Shoulder","Thigh"))}
        if name=="pitch":
            bump("Spine",.011)
            bump("Chest",.034)
            bump("Neck",.101)
            bump("Head",.104)
        else:
            bump("Chest",0,0,.026)
            bump("Neck",0,.013,.114)
            bump("Head",.010,.039,.126)
        bpy.context.view_layer.update()
        for k,m in points.items():
            rig.pose.bones[k].matrix=m
    elif name in ("ear_l","ear_r"):
        o=ears.get("L" if name.endswith("l") else "R")
        if o:
            sign=1 if name.endswith("l") else -1
            o.rotation_euler.x-=.32
            o.rotation_euler.y+=.15*sign
            o.rotation_euler.z+=.47*sign
    elif name=="jaw":
        bump("Jaw",.115)
    bpy.context.view_layer.update()


def eye(side,nod,blink):
    q=side
    local=Vector((q*(.472-.824*.022+.56*.049),-.878-.56*.022-.824*.049,.164-.046*.022))
    v=nod.matrix_world@local
    center=cam_px(v)
    along=cam_px(nod.matrix_world@(local+Vector((q*.824,.56,.046))*.150))-center
    up=cam_px(nod.matrix_world@(local+Vector((0,0,.115))))-center
    lens=nod.matrix_world.to_3x3()@Vector((q*.56,-.824,.14))
    toward=s.camera.matrix_world.to_quaternion()@Vector((0,0,1))
    cosine=lens.normalized().dot(toward)
    real_limbus=False
    if not blink and cosine>0.05:
        dg=bpy.context.evaluated_depsgraph_get()
        ray_target=v
        origin=ray_target+toward*9
        hit,loc,_,_,o,_=s.ray_cast(dg,origin,-toward,distance=10.)
        real_limbus=bool(hit and o and o.name.startswith(("Amber","Catchlight","Wet lid","Inner canthus")) and (loc-v).length<.36)
    visible=0.0 if blink or not real_limbus else min(1.,max(.13,(cosine-.035)*2.0))
    return [*center,*along,*up,visible]


def pack_meta(key,blink):
    nod,jaw=markers()
    near=eye(1,nod,blink)
    far=eye(-1,nod,blink)
    # Preserve baked eyelids. This is the UV for the actually visible
    # eye, not a proportional offset from a head silhouette.
    pt=lambda obj,v:cam_px(obj.matrix_world@Vector(v))
    ends=[*pt(nod,(0,-2.04,-.274)),*pt(jaw,(0,-1.00,-.20))]
    for a in ("Forepaw.L","Forepaw.R","Hindpaw.L","Hindpaw.R"):
        ends.extend(cam_px(rig.matrix_world@rig.pose.bones[a].head))
    meta_data[key]=np.round(np.array([*near,*far,*ends]),3).tolist()


def fields_group(file,rows,mesh=True):
    ready(file)
    # Fields sample the polygonal support under the coat. Actual render
    # curves are huge and never queried here: remove them only from this
    # in-memory copy so they don't re-evaluate for every bone delta.
    for o in list(s.objects):
        if o.type=="CURVES":
            bpy.data.objects.remove(o,do_unlink=True)
    objects=surfaces() if mesh else None
    ears={a:bpy.data.objects.get("Listen."+a) for a in "LR"}
    # WolfMotion predates the Listen pivots. Re-create their equivalent
    # in memory, without changing its saved rig or neutral rendered pose.
    for sign,side in [(1,"L"),(-1,"R")]:
        if ears[side]:continue
        o=bpy.data.objects.new("ActEar."+side,None)
        s.collection.objects.link(o)
        o.parent=bpy.data.objects["Nod"]
        o.location=(sign*.65,-.12,.595)
        for ear in bpy.data.collections["02 | Ears"].objects:
            if ear.type not in {"MESH","CURVES"}:continue
            p=ear.data.attributes.get("position")
            if p and len(p.data) and (p.data[0].vector.x>0)==(sign>0):
                ear.parent=o
                ear.matrix_parent_inverse=Matrix.Translation(-o.location)
        ears[side]=o
    for idx,(key,frame,blink) in enumerate(rows):
        if idx%12==0:print("FIELD",file,idx,len(rows),key,flush=True)
        reset(frame)
        pack_meta(key,blink)
        if not mesh:continue
        baseline=surface_pixels(objects)
        info=raster_info(baseline)
        pose={p.name:p.matrix_basis.copy() for p in rig.pose.bones}
        control={k:o.rotation_euler.copy() for k,o in ears.items() if o}
        feet={p.name:p.matrix.copy() for p in rig.pose.bones if "paw" in p.name}
        channels=[]
        for channel in POSE_ORDERS:
            for p in rig.pose.bones:
                p.matrix_basis=pose[p.name]
            for k,rot in control.items():
                ears[k].rotation_euler=rot
            bpy.context.view_layer.update()
            apply_channel(channel,ears,feet,key)
            drift=max((rig.pose.bones[k].matrix.translation-v.translation).length for k,v in feet.items())
            assert drift<.002,(key,channel,drift)
            channels.append(projection(baseline,surface_pixels(objects),info))
        numeric=np.rint(np.concatenate(channels,axis=1)*4.).clip(-127,127).astype("i1")
        field_data[key]=base64.b64encode(zlib.compress(numeric.tobytes(),8)).decode("ascii")
        if key in ("wolfwatch00","wolfwatch14","wolfwatch28","idle00","stride01","listen24","talk13","brake11"):
            print("MAP",key,"max",np.abs(numeric.astype(int)).max(axis=0)/4.,"eye gains",meta_data[key][6],meta_data[key][13],flush=True)


def series(name,n,start,step=1,blinks=()):
    return [(f"{name}{i:02d}",start+step*i,i in blinks) for i in range(n)]


def write_fields():
    fields_group("WolfTalk", series("stride",24,101)+series("brake",12,125)+series("talk",96,1,blinks=(14,15,16,53,54)))
    fields_group("WolfMotion",series("idle",18,33,4))
    fields_group("WolfListen",series("listen",48,1,2,(7,8,35))+[(f"wolfsmell{j:02d}",2+2*i,False) for j,i in enumerate(MID)])
    fields_group("WolfPerformance",series("wolfwatch",WATCH,FRAME))
    fields_group("WolfBound",series("bound",32,150),mesh=False)
    with TRACK.open("w",encoding="utf8",newline="\n") as f:
        f.write("extends RefCounted\n# Generated from the V6 armature and skinned surface; see tools/dawn_wolf_act.py.\n")
        f.write("const CHANNELS=6\nconst SNIFF_BETWEEN="+str(list(MID))+"\nconst INDICES="+str(SITES.tolist())+"\n")
        f.write("const PLATES={\n")
        for key,t in field_data.items():
            f.write(f'\t"{key}":"{t}",\n')
        f.write("}\nconst META={\n")
        for key,a in meta_data.items():
            f.write(f'\t"{key}":{a},\n')
        f.write("}\n")
    print("POSE PLATES",len(field_data),"META",len(meta_data),"ROI",len(SITES),"BYTES",TRACK.stat().st_size)


def write_sniff():
    ready("WolfListen")
    s.cycles.samples=3
    s.render.use_persistent_data=True
    for j,i in enumerate(MID):
        if "--sniff-tail" in sys.argv and j<14:continue
        reset(2+2*i)
        s.render.filepath=str(ART/f"wolfsmell{j:02d}.png")
        print("SNIFF BETWEEN",i,i+1,flush=True)
        bpy.ops.render.render(write_still=True)


if "--sniff" in sys.argv:
    write_sniff()
elif "--fields" in sys.argv:
    write_fields()
elif "--watch" in sys.argv:
    write_watch()
else:
    raise SystemExit("choose --watch or --fields")

