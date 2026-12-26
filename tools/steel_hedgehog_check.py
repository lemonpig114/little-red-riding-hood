"""Read-only deformation checks. Run inside Blender on the saved SteelHedgehog.blend."""
import bpy
from mathutils import Vector
import numpy as np
from math import atan2, pi, radians
sc=bpy.context.scene
arm=bpy.data.objects['ARM_SteelHedgehog']
rigged=[o for o in sc.objects if o.type=='MESH' and o.parent==arm]
pins=[o for o in rigged if o.get('quills') and not o.name.startswith('Mantle')]
pins.extend([o for o in rigged if o.name.startswith('Mantle')])
print('RIG',len(arm.pose.bones),'bones, meshes',len(rigged), 'vertices',sum(len(o.data.vertices) for o in rigged),flush=True)
assert sum(o.get('quills',0) for o in pins[:-1])==612
for o in rigged:
    if o.parent_type=='BONE':
        assert o.parent_bone in arm.pose.bones
    else:
        assert len(o.vertex_groups)
        bad=sum(1 for v in o.data.vertices if len(v.groups)>4 or abs(sum(g.weight for g in v.groups)-1)>.001)
        print('Coat weights',o.name,len(o.data.vertices),bad)
        assert bad==0
def world(o):
    o=o.evaluated_get(dg)
    co=np.empty((len(o.data.vertices),3),'f')
    o.data.vertices.foreach_get('co',co.ravel())
    m=np.array(o.matrix_world,dtype='f')
    return co@m[:3,:3].T+m[:3,3]
def marker(n):return np.array(bpy.data.objects[n].evaluated_get(dg).matrix_world.translation)
paws=[o.name for o in sc.objects if o.name.startswith('Contact   /')]
assert len(paws)==4
def bounds(pts):
    return np.round(np.array([pts.min(0),pts.max(0)],float),4).tolist()
dg=bpy.context.evaluated_depsgraph_get()
roll=[];slip=[];buried=[];supports=[];rotation=[];grips=[];reach=[]
silhouettes={};bases={};ankle=[]
assert sc.frame_end==133
for f in range(1,sc.frame_end+1):
    sc.frame_set(f)
    paws_now=np.array([marker(n) for n in paws])
    if f==1:base=paws_now
    if f<=59:slip.append(abs(paws_now-base).max())
    if f<=59:reach.append(marker('Bite   /   nose')[0])
    if f in (1,10,17,19,35,39,42) or f>=59:
        pts=np.concatenate([world(o) for o in pins])
        assert np.isfinite(pts).all()
        if f in (72,80,82,92,98):
            size=np.ptp(pts,axis=0)
            silhouettes[f]=size
            # Outer contact points are used rather than the centre of the spherical roll.
            bases[f]=np.ptp(pts[pts[:,2]<.022,0])
            print('SILHOUETTE',f,'size',np.round(size*scale,1),'footprint',round(float(bases[f]*scale),1))
        if 72<=f<=92:
            ankle.append(marker('Roll   /   centre'))
        if f>=98:
            roll.append(pts[:,2].min())
            axis=arm.pose.bones['root'].matrix.to_3x3()@Vector((1,0,0))
            rotation.append(atan2(axis.z,axis.x))
        if f>=59:
            contact=min(world(o)[:,2].min() for o in rigged if ' /   claw' in o.name or o.name.endswith((' /   toe',' /   palm',' /   mandible','Rhinarium')))
            supports.append(min(contact,pts[:,2].min()))
        if 59<=f<=71:
            whiskers=np.concatenate([world(o) for o in rigged if o.name.startswith(('Rhinarium','Vibrissa','Naris','02   /   mandible'))])
            print('FOLD',f,'muzzle clearance',round(float(whiskers[:,2].min()),4))
            assert whiskers[:,2].min()>0
        if f in (1,10,17,19,35,39,42,59,62,65,67,69,72,80,82,92,98):
            nose=marker('Bite   /   nose')
            q=np.concatenate([world(o) for o in rigged if o.name.startswith(('Rhinarium','01   /   continuous','02   /   mandible','Vibrissa','Pinna','Cornea','L_','R_'))])
            if f==1:
                length=pts[:,0].max()-world(bpy.data.objects['Rhinarium'])[:,0].min()
                scale=273.6/pts[:,2].max()
                assert 391<length*scale<399,(length*scale)
                print('REST calibrated height/length',273.6,round(length*scale,2),'scale',round(scale,4))
            if f>=72:
                delta=q-marker('Roll   /   centre')
                if f<98:
                    z=delta[:,2]
                    dim=np.where(z<0,.459,.483)
                    r=z/dim
                    buried.append(np.linalg.norm(np.array([delta[:,0]/(.837*(1-.23*r)),delta[:,1]/(.632*(1-.153*r)),r]),axis=0).max())
                else:buried.append(np.linalg.norm(delta,axis=1).max()/.556)
            print(f,'pins',bounds(pts),'soft',bounds(q),'nose',np.round(nose,3),flush=True)
            for k in range(1,4):
                p=world(bpy.data.objects['Pin.%02d'%k])
                assert np.linalg.norm(marker('Grip.%02d'%k)-p[18*4])<1e-4
rotation=np.unwrap(rotation)
print('GUARD footprint & axial motion',bases,np.ptp(ankle,axis=0),'windup',rotation[6],flush=True)
assert abs(rotation[6]+radians(18))<.0001 and np.all(np.diff(rotation[:7])<0)
assert np.ptp(ankle,axis=0).max()<.01
for f in [72,80,82,92]:
    w,_,h=silhouettes[f]
    assert w>1.5*h and bases[f]>w*.43
assert silhouettes[80][2]<silhouettes[72][2]<silhouettes[82][2]
assert np.allclose(silhouettes[72],silhouettes[92],atol=.0001)
assert silhouettes[98][2]>silhouettes[72][2]*1.14
assert abs(silhouettes[98][0]/silhouettes[98][2]-1)<.06
rotation=rotation[6:]-rotation[6]
assert abs(rotation[-1]-2*pi)<.0001
print('Bite reach',round(float((reach[0]-min(reach))*scale),3),'roll angular slope',np.diff(rotation)[0],np.diff(rotation)[-1],'support min/max',min(supports),max(supports))
assert np.all(np.diff(rotation,2)>0)
assert max(abs(x) for x in supports)<.006
print('Guard core max radius',max(buried),'planted paw error',max(slip),'rotation lowest point range',min(roll),max(roll),flush=True)
assert max(slip)<.003
assert max(buried)<1.
assert abs(arm.pose.bones['root'].rotation_quaternion.w+np.cos(radians(9.)))<.0001
print('OK',flush=True)
