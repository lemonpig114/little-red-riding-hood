"""Bake 32 orthographic rolls of one of NeedleCrow's spread right primaries."""
from math import sin, cos, pi, tau
from pathlib import Path

import bpy
from mathutils import Vector

scene = bpy.context.scene
out = Path(__file__).resolve().parents[1] / 'godot_project/valley/crow_fx'
out.mkdir(exist_ok=True, parents=True)
# One 21 by 9 grid per remex in tools/needle_crow.py. Preserve the wrist's
# curvature, vane relief and embedded barb textures from the actual bird.
wing = bpy.data.objects['R | primaries, secondaries, coverts'].data
fan = wing.shape_keys.key_blocks['Fan'].data
primary = 2
offset = 21*9*primary
grid = [pt.co.copy() for pt in fan[offset:offset+21*9]]
origin = grid[4]
axis = (grid[-5]-origin).normalized()
lateral = Vector((0,0,1)).cross(axis).normalized()
normal = axis.cross(lateral)
length = (grid[-5]-origin).length
silk = wing.materials[wing.polygons[primary*160].material_index]
back = wing.materials[1]
for material,roughness in ((silk,.46),(back,.58)):
    bs=material.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Roughness'].default_value=roughness
    bs.inputs['Specular IOR Level'].default_value=.23
for ob in scene.objects:
    ob.hide_render = True
scene.timeline_markers.clear()

def sample(t, col):
    row = min(19, int(t*20))
    p = grid[9*row+col].lerp(grid[9*(row+1)+col], t*20-row)-origin
    return Vector((p.dot(axis), p.dot(lateral), p.dot(normal))) / length

def center(t):
    if t < 0:
        return Vector((t, -.14*t-.18*t*t, .04*t))
    p = sample(t, 4)
    return Vector((p.x, .58*p.y, .8*p.z))

def chipped(t, side):
    cuts = [( .14,.018,.51),(.24,.013,.36),(.55,.016,.40),(.63,.007,.13),(.83,.012,.20)]
    if side > 0:
        cuts = [(.10,.017,.3),(.18,.008,.31),(.35,.013,.19),(.71,.015,.38),(.74,.005,.23)]
    return 1 - sum(depth*max(0, 1-abs(t-at)/w) for at,w,depth in cuts)

def part(name, verts, faces, material, coords=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(material)
    if coords:
        layer = mesh.uv_layers.new(name='Vane')
        layer.data.foreach_set('uv',[a for face in faces for k in face for a in coords[k]])
    for p in mesh.polygons:
        p.use_smooth=True
    mesh.update()
    return mesh

def web(side):
    verts, uv, faces = [], [], []
    count=160
    for i in range(count+1):
        t=i/count
        mid=sample(t,4)
        # A slightly wider vane and slanting separations read at play scale.
        for j,v in enumerate((-1,-.67,-.28,-.023,0,.023,.28,.67,1)):
            w=sample(t,j)-mid
            z=abs(v)
            w.y *= (1.75 if v<0 else 1.46)*(1-(1-chipped(t,v))*z**2)
            w.z += .005*side*(1-.94*z) - .019*z*z*sin(pi*t)
            w.x += .097*z*z*sin(pi*t)
            theta=(t-.42)*.58
            w.y,w.z=w.y*cos(theta)-w.z*sin(theta),w.z*cos(theta)+w.y*sin(theta)
            verts.append(center(t)+w)
            uv.append((.5+.48*v*sin(pi*t)**.4,.015+.967*t))
            if i and j:
                k=len(verts)-1
                faces.append((k-10,k-1,k,k-9)[::side])
    return part('Dorsal' if side==1 else 'Ventral',verts,faces,silk if side==1 else back,uv)

def rachis():
    # A round, tapered quill gives a real silhouette even at a quarter turn.
    mat=bpy.data.materials.new('Satin | rachis')
    if bpy.app.version < (5,0,0):
        mat.use_nodes=True
    bs=mat.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=(.23,.19,.19,1)
    bs.inputs['Roughness'].default_value=.4
    verts,faces=[],[]
    n=12
    for i in range(81):
        t=-.145+1.09*i/80
        p=center(t)
        r=.0165*(1-t)**.88
        for j in range(n):
            a=j*tau/n
            verts.append(p+Vector((0,r*cos(a)*.75,r*sin(a))))
            if i:
                k=i*n+j
                q=i*n+(j+1)%n
                faces.append((k-n,q-n,q,k))
    faces.append(tuple(reversed(range(n))))
    return part('Rachis',verts,faces,mat)

parts=[web(1),web(-1),rachis()]
cols,rows=4,8
cell_width,cell_height=1.28,.512
for i in range(cols*rows):
    # Align both ends of the shaft to the travelling axis.
    for mesh in parts:
        ob=bpy.data.objects.new(f'{mesh.name}.{i:02}',mesh)
        scene.collection.objects.link(ob)
        ob.rotation_euler.x=i*tau/(cols*rows)
        ob.location=((i%cols-1.5)*cell_width-.4275,(3.5-i//cols)*cell_height,0)

def sun(name,direction,power,color):
    light=bpy.data.lights.new(name,'SUN')
    light.energy=power
    light.color=color
    light.angle=.52
    light.use_shadow=False
    ob=bpy.data.objects.new(name,light)
    scene.collection.objects.link(ob)
    ob.rotation_euler=Vector(direction).to_track_quat('-Z','Y').to_euler()

sun('Sky',(.18,-.58,-1),2.55,(.68,.79,1.))
sun('Warm edge',(-.6,.9,-.32),1.7,(1.,.73,.54))
sun('Fill',(.4,.22,-1),.64,(.96,.86,1.))
camera=bpy.data.objects.new('Feather atlas',bpy.data.cameras.new('Orthographic'))
scene.collection.objects.link(camera)
camera.location=(0,0,7)
camera.data.type='ORTHO'
camera.data.ortho_scale=cols*cell_width
scene.camera=camera
scene.render.engine='CYCLES'
scene.cycles.samples=8
scene.cycles.max_bounces=1
scene.cycles.use_denoising=False
scene.render.film_transparent=True
scene.render.image_settings.file_format='PNG'
scene.render.image_settings.color_mode='RGBA'
scene.render.resolution_x=320*cols
scene.render.resolution_y=128*rows
scene.render.resolution_percentage=100
scene.view_settings.exposure=.36
scene.render.filepath=str(out/'feather_roll.png')
bpy.ops.render.render(write_still=True)
