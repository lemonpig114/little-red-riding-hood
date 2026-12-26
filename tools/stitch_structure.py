"""Offline Blender pass, run both stitch_frames and stitch_reactions with -- --structure."""
from pathlib import Path
import ctypes as ct
import bpy
import numpy as np

out=Path(__file__).resolve().parents[1]/'exports/stitch_structure'
lib=ct.CDLL(str(out/'depth.dll'))
lib.draw.argtypes=[ct.c_void_p,ct.c_int,ct.c_int,ct.c_void_p,ct.c_void_p,ct.c_int,ct.c_int]
lib.draw.restype=None
parts={'Bib':1,'Mask':2,'Scut':3,'Folded pinna':4,'Haunch':6,'Paw':8}
cache={}

def capture(sc,name):
    bpy.context.view_layer.update()
    deps=bpy.context.evaluated_depsgraph_get()
    w,h=896,704
    cam=sc.camera
    view=cam.matrix_world.inverted()
    proj=cam.calc_matrix_camera(deps,x=w,y=h)
    buf=np.zeros((h,w,7),np.float32)
    buf[:,:,0]=-100
    for ob in bpy.data.collections['alert'].objects:
        key=ob.name.split('.')[0]
        if key not in parts:continue
        o=ob.evaluated_get(deps)
        mesh=o.data
        count=len(mesh.vertices)
        if ob.name not in cache:
            tri=np.empty((len(mesh.loop_triangles),3),np.int32)
            mesh.loop_triangles.foreach_get('vertices',tri.ravel())
            rest=np.empty((count,3),'f')
            ob.data.vertices.foreach_get('co',rest.ravel())
            part=parts[key]+int(parts[key]>=4 and rest[:,1].mean()>0)
            if key=='Folded pinna':
                assert count==97*98
                j,i=np.divmod(np.arange(count),98)
                rest[:,0]=np.where(i<49,i,97-i)/24.-1
                rest[:,2]=j/96.
            cache[ob.name]=tri,rest,part
        tri,rest,part=cache[ob.name]
        mat=view @ o.matrix_world
        raster=np.array(proj @ mat,'f')
        pos=np.empty_like(rest)
        mesh.vertices.foreach_get('co',pos.ravel())
        v=np.empty((count,8),'f')
        v[:,:2]=((pos @ raster[:2,:3].T+raster[:2,3])*[1,-1]+1)*[w/2,h/2]
        v[:,2]=pos @ np.array(mat[2][:3],'f')+mat[2][3]
        v[:,3:5]=rest[:,[0,2]]
        mesh.vertices.foreach_get('normal',pos.ravel())
        normal=pos @ np.array(mat.to_3x3().inverted(),'f')
        normal/=np.maximum(.00001,np.linalg.norm(normal,axis=1,keepdims=True))
        normal[normal[:,2]<0]*=-1
        v[:,5:]=normal[:,[2,0,1]]*[1,1,-1]
        lib.draw(buf.ctypes.data,w,h,v.ctypes.data,tri.ctypes.data,len(tri),part)
    np.savez_compressed(out/(name+'.npz'),data=buf.astype(np.float16))
    print('structure',name,flush=True)
