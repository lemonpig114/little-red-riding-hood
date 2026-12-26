"""Run in Blender on art/dawn_crossing.blend. Never resave the original."""
from pathlib import Path
import bpy
import numpy as np

out = Path(__file__).resolve().parents[1]/"exports/dawn/live"
out.mkdir(exist_ok=True, parents=True)
graph = bpy.context.evaluated_depsgraph_get()
verts, indices, lut = [], [], {}
for ob in bpy.context.scene.objects:
    if ob.type != 'MESH' or ob.pass_index not in (1,2,3,6,9):
        continue
    mesh = ob.evaluated_get(graph).data
    mesh.calc_loop_triangles()
    mat = mesh.materials[0]
    normals = mesh.corner_normals
    for tri in mesh.loop_triangles:
        for loop in reversed(tri.loops):
            point = mesh.vertices[mesh.loops[loop].vertex_index].co
            x,y,z = ob.matrix_world @ point
            a,b,c = ob.matrix_world.to_3x3() @ normals[loop].vector
            key = (x,z,-y,a,c,-b,mat.pass_index,ob.pass_index,*mat.diffuse_color)
            if key not in lut:
                lut[key]=len(verts)
                verts.append(key)
            indices.append(lut[key])
print('Bridge',len(verts),'vertices',len(indices)//3,'triangles')
data=np.array(verts,dtype='<f4')
with (out/'span.bin').open('wb') as f:
    np.array([len(verts),len(indices)],dtype='<i4').tofile(f)
    for a,b in [(0,3),(3,6),(6,8),(8,12)]:
        data[:,a:b].tofile(f)
    np.array(indices,dtype='<i4').tofile(f)

