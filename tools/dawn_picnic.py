"""Blender 5.2: bake the two independent basket props in the same light."""
import bpy as b
from math import *
from mathutils import Vector
from pathlib import Path
root=Path(__file__).resolve().parents[1]
b.ops.wm.read_factory_settings(use_empty=True)
s=b.context.scene
s.render.engine='CYCLES'
s.cycles.samples=16
s.cycles.use_denoising=True
s.render.film_transparent=True
s.render.resolution_x=s.render.resolution_y=512
s.render.resolution_percentage=100
s.view_settings.view_transform='AgX'
s.view_settings.look='AgX - Medium High Contrast'
s.world=b.data.worlds.new('Afternoon')
s.world.color=(.48,.39,.33)
def add(name,data,loc):
    o=b.data.objects.new(name,data)
    s.collection.objects.link(o)
    o.location=loc
    return o
cam=add('Still life',b.data.cameras.new('Lens'),(0,-14,5))
cam.data.type='ORTHO'
cam.data.ortho_scale=4.
cam.rotation_euler=Vector((0,14,-3)).to_track_quat('-Z','Y').to_euler()
s.camera=cam
for loc,power,size,col in [((-4,-4,7),790,4,(1,.86,.69)),((3,2,5),970,3,(1,.71,.45)),((3,-4,4),270,2,(.72,.86,1))]:
    lamp=add('Softbox',b.data.lights.new('Sky','AREA'),loc)
    lamp.data.energy=power
    lamp.data.size=size
    lamp.data.color=col
    lamp.rotation_euler=(Vector((0,0,1.6))-lamp.location).to_track_quat('-Z','Y').to_euler()
def material(hexcode,rough=.58):
    m=b.data.materials.new(hexcode)
    m.use_nodes=True
    bs=m.node_tree.nodes['Principled BSDF']
    bs.inputs['Base Color'].default_value=tuple((v/255)**2.2 for v in bytes.fromhex(hexcode))+(1.,)
    bs.inputs['Roughness'].default_value=rough
    return m
glass=material('203f37',.16)
wax=material('982035',.31)
gold=material('e6af55',.32)
cork=material('a66940')
paper=material('ffedba')
berry=material('bf1830',.28)
jam=material('841731',.26)
sponge=material('c47b3b')
white=material('fff5dd')
leaf=material('53703c')
def finish(o,name,mat):
    o.parent=group
    o.name=name
    o.data.materials.append(mat)
    for p in o.data.polygons:p.use_smooth=True
    return o
def profile(name,rings,mat,folds=0,amount=0):
    pts=[];faces=[]
    n=max(72,folds*5)
    for j,(radius,z) in enumerate(rings):
        for i in range(n):
            t=tau*i/n
            r=radius*(1.+amount*cos(folds*t))
            pts.append((r*cos(t),r*sin(t),z))
            k=j*n+i; q=j*n+(i+1)%n
            if j:faces.append((k-n,q-n,q,k))
    faces.extend([tuple(reversed(range(n))),tuple(range(len(pts)-n,len(pts)))])
    me=b.data.meshes.new(name)
    me.from_pydata(pts,[],faces)
    return finish(add(name,me,(0,0,0)),name,mat)
def ball(name,pos,size,mat):
    b.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=16,location=pos)
    o=b.context.object
    o.scale=size
    return finish(o,name,mat)
def band(name,r,z,h,mat):
    profile(name,[(r-.016,z),(r,z+.012),(r,z+h-.012),(r-.016,z+h)],mat)
def bake(name,x):
    group.location.x=x
    cam.location.x=x
    s.render.filepath=str(root/'godot_project/opening/art'/('picnic_'+name+'.png'))
    b.ops.render.render(write_still=True)
group=add('Elderberry wine',None,(0,0,0))
profile('Green bottle',[(.52,.18),(.64,.23),(.69,.32),(.695,1.85),(.68,2),(.61,2.16),(.43,2.34),(.29,2.43),(.235,2.58),(.224,3.41),(.29,3.43),(.29,3.6),(.21,3.63)],glass)
band('Parchment',.7,.78,1.02,paper)
for z in [.83,1.71]:band('Gold edge',.704,z,.044,gold)
for j in range(3):
    for i in range(3-j):
        x=(i-(2-j)/2)*.17
        ball('Grape',(x,-sqrt(.7**2-x*x),1.39-.16*j),(.095,.036,.095),jam)
ball('Vine leaf',(.06,-.704,1.56),(.14,.033,.055),leaf).rotation_euler.y=-.4
band('Cork',.195,3.55,.23,cork)
profile('Wax seal',[(.245,2.99),(.25,3.35),(.31,3.42),(.31,3.62),(.24,3.66)],wax)
band('Collar',.26,3.04,.08,gold)
bake('bottle',0)
group=add('Berry cake',None,(0,0,0))
profile('Pleated paper',[(1.04,.66),(1.12,.68),(1.31,1.43),(1.30,1.48)],paper,36,.023)
profile('Brioche',[(1.21,1.31),(1.32,1.54),(1.32,1.88),(1.25,2.12),(1.12,2.24)],sponge,15,.022)
band('Jam layer',1.34,1.74,.13,jam)
band('Cream filling',1.33,1.65,.11,white)
profile('Icing',[(1.31,2.05),(1.34,2.13),(1.22,2.28),(.96,2.35),(.14,2.39)],white,14,.02)
for i in range(14):
    t=tau*i/14
    ball('Cream rosette',(.98*cos(t),.98*sin(t),2.35),(.218,.218,.167),white)
for x,y,z in [(-.45,-.16,2.57),(.34,-.22,2.6),(-.02,.28,2.78)]:
    ball('Berry',(x,y,z),(.33,.31,.33),berry)
    for d in [-1,1]:
        ball('Leaf',(x+.18*d,y,z+.27),(.27,.13,.07),leaf).rotation_euler.y=-d*.37
bake('cake',6)
cam.data.ortho_scale=11
cam.location.x=3
b.ops.wm.save_as_mainfile(filepath=str(root/'exports/dawn/picnic.blend'),compress=True)
