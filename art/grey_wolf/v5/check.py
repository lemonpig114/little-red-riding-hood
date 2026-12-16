"""Open GreyWolf_V5.blend in background and run with --python-exit-code 1."""
import bpy, numpy as np
s=bpy.context.scene
skin=bpy.data.objects['Forehead • neck • saddle']
hair=bpy.data.objects['Continuous coat']
nose=bpy.data.objects['Nasal plane']
assert min(v.co.y for v in nose.data.vertices)>-1.92
assert len(skin.data.vertices)==168*277
assert len(hair.data.curves)==585000
assert len(s.timeline_markers)==6
print("Hairs",sum(len(d.curves) for d in bpy.data.hair_curves))
p=np.array([v.co[:] for v in skin.data.vertices])
w=np.array([v.value for v in skin.data.attributes['turn'].data])
assert np.all(np.diff(w)<=0)
for i in range(1,7):
 s.frame_set(i)
 deps=bpy.context.evaluated_depsgraph_get()
 root=bpy.data.objects['Nod']
 geom=skin.evaluated_get(deps).data
 a=np.empty(len(p)*3,dtype='f')
 geom.vertices.foreach_get('co',a)
 x=a.reshape(-1,3)
 expected=p+w[:,None]*((p-np.array(root.location))@(np.array(root.rotation_euler.to_matrix()).T-np.eye(3)))
 error=np.max(abs(x-expected))
 assert error<.0001,(i,error)
 assert not any(np.linalg.norm(x.reshape(277,168,3)[1:]-x.reshape(277,168,3)[:-1],axis=2).ravel()>.25)
 print('Frame',i,'max positional error',error)
assert p[:,2].max()>9.94
for name,count in [('Brow guard',10),('Inner canthus',2),('Lower waterline',2)]:
 assert sum(o.name.startswith(name) for o in s.objects)==count
print('Crown height',p[:,2].max())
