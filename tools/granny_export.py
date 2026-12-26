"""blender -b -P tools/granny_model.py -P tools/granny_export.py -- --layers, then granny_pack.gd."""
from pathlib import Path
import bpy
import numpy as np
from mathutils import Vector
out=Path(__file__).resolve().parents[1]/'exports/dawn/live'
out.mkdir(exist_ok=True,parents=True)
# Leaded diamonds on the two front windows.
bars=[]
faces=[]
for cx in (274,506):
 for dx in (-30,30):
  for j in range(3):
   center=Vector((cx+dx,-40.,167+j*56))
   for side in (-1,1):
    for s in (-1,1):
     a=center+Vector((0,0,25*side))
     b=center+Vector((26*s,0,0))
     d=(b-a).normalized()
     e=Vector((d.z,0,-d.x))*1.7
     n=len(bars)
     for y in (-1.1,1.1):
      bars.extend([q+Vector((0,y,0)) for q in (a-e,a+e,b+e,b-e)])
     for f in [(0,1,2,3),(4,7,6,5),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)]:
      faces.append(tuple(n+k for k in f))
mesh=bpy.data.meshes.new("Lead")
mesh.from_pydata(bars,[],faces)
obj=bpy.data.objects.new("Lead",mesh)
bpy.context.scene.collection.objects.link(obj)
bpy.context.view_layer.update()
graph=bpy.context.evaluated_depsgraph_get()
cam=bpy.context.scene.camera.matrix_world.inverted()
parts={}
for ob in bpy.context.scene.objects:
 if ob.type!='MESH':continue
 part="Windows" if ob==obj else ob["part"]
 verts,idx,lut=parts.setdefault(part,([],[],{}))
 mesh=ob.evaluated_get(graph).data
 mesh.calc_loop_triangles()
 normals=mesh.corner_normals
 ink='3c2624' if ob==obj else mesh.materials[0].name[:6]
 c=tuple((k/255.)**2.2 for k in bytes.fromhex(ink))
 for tri in mesh.loop_triangles:
  for loop in reversed(tri.loops):
   point=ob.matrix_world @ mesh.vertices[mesh.loops[loop].vertex_index].co
   x,y,z=point
   u,v,_=cam@point
   a,b,d=ob.matrix_world.to_3x3()@normals[loop].vector
   key=(x*.01,z*.01,-y*.01,a,d,-b,.5+u/1392,.5-v/1056,*c,float(ob!=obj))
   if key not in lut:
    lut[key]=len(verts)
    verts.append(key)
   idx.append(lut[key])
for part,(verts,idx,lut) in parts.items():
 data=np.array(verts,dtype='<f4')
 print('Cottage',len(verts),'vertices',len(idx)//3,'triangles')
 with (out/(part+'.bin')).open('wb') as f:
  np.array([len(verts),len(idx)],dtype='<i4').tofile(f)
  for a,b in [(0,3),(3,6),(6,8),(8,12)]:data[:,a:b].tofile(f)
  np.array(idx,dtype='<i4').tofile(f)
