"""Blender 5.2 background authoring of two independent kitchen gardens."""
import bpy as b, random as r
from math import *
from mathutils import Vector as V
from pathlib import Path
root=Path(__file__).resolve().parents[1]
r.seed(148)
R=r.uniform
sc=b.context.scene
b.ops.wm.read_factory_settings(use_empty=True)
sc=b.context.scene
sc.render.engine='CYCLES';sc.cycles.samples=12
sc.cycles.use_denoising=True
sc.render.resolution_x=670;sc.render.resolution_y=220;sc.render.resolution_percentage=100
sc.render.film_transparent=True
sc.world=b.data.worlds.new('Warm sky');sc.world.use_nodes=True;sc.world.node_tree.nodes.get('Background').inputs[0].default_value=(.41,.46,.53,1)
sc.view_settings.view_transform='AgX'
sc.view_settings.look='AgX - Medium High Contrast'
mats=[]
for h in '593a2a 785437 99704c 584730 5a7236 77903e 476036 94a757 84985c b5be6b 527652 749361 e88423 d56318 eaa137 a6904c f8efa1'.split():
 m=b.data.materials.new(h);m.diffuse_color=tuple((v/255)**2.2 for v in bytes.fromhex(h))+(1,);m.roughness=.82;m.use_nodes=True;m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=m.diffuse_color;mats.append(m)
def obj(name,data,p):
 o=b.data.objects.new(name,data);sc.collection.objects.link(o);o.location=p;return o
cam=obj('Garden',b.data.cameras.new('Orthographic'),(3.35,-12,3.56));cam.data.type='ORTHO';cam.data.ortho_scale=6.7
cam.rotation_euler=V((0,12,-2.9)).to_track_quat('-Z','Y').to_euler();sc.camera=cam
for a,v,k in [('Daylight',(-4,-3,6),5),('Rim',(2,4,3),3)]:
 o=obj(a,b.data.lights.new(a,'SUN'),v);o.data.energy=k;o.data.angle=.24;o.data.color=(1,.86,.65);o.rotation_euler=(-V(v)).to_track_quat('-Z','Y').to_euler()
verts=[];faces=[];inks=[]
def grid(n,m,f,col):
 q=len(verts)
 for i in range(n+1):
  for j in range(m+1):
   verts.append(tuple(f(i/n,j/m)))
   if i*j:
    a=q+i*(m+1)+j
    faces.append((a-m-2,a-m-1,a,a-1));inks.append(col)
def finish(name):
 me=b.data.meshes.new(name);me.from_pydata(verts,[],faces)
 for mat in mats:me.materials.append(mat)
 me.polygons.foreach_set('material_index',inks)
 o=obj(name,me,(off,0,0));o.parent=bed
 verts.clear();faces.clear();inks.clear()
def stem(ps,w,c):
 def f(t,u):
  i=round(t*(len(ps)-1));d=ps[min(i+1,len(ps)-1)]-ps[max(i-1,0)]
  a=d.orthogonal().normalized();v=d.normalized().cross(a)
  return ps[i]+w*(a*cos(tau*u)+v*sin(tau*u))
 grid(len(ps)-1,5,f,c)
def ball(p,s,c,pump=False):
 def f(t,u):
  a=tau*u;v=pi*t;d=sin(v)*(1-.089*cos(10*a) if pump else 1)
  return p+V((s[0]*d*cos(a),s[1]*d*sin(a),s[2]*cos(v)*(1-.16*abs(cos(v))**10 if pump else 1)))
 grid(22 if pump else 5,70 if pump else 8,f,c)
def pumpkin(x,y,g,c):
 p=V((x,y,g*.65+.048))
 ball(p,(g,g,g*.84),c,True)
 stem([p+g*V((.18*t*t,.05*t,.60+.46*t)) for t in [0,.4,.7,1]],g*.091,3)
def leaf(p,a,l,h,w,c,cup=0):
 d=V((cos(a),sin(a),0));q=V((-sin(a),cos(a),0))
 def f(t,u):
  v=u*2-1
  width=w*sin(pi*t)**(.43 if cup else .7)*(1+.075*sin(24*t+v))
  return p+d*(l*t+cup*sin(pi*t))+q*(v*width)+V((0,0,h*t+(.07+abs(l)*.21)*sin(pi*t)+width*(.33*v*v+.095*sin(9*t+v))))
 grid(10,6,f,c)
 stem([f(i/9,.5)+V((0,0,.006)) for i in range(9)],.007,9 if cup else 7)
def cabbage(x,y,g):
 p=V((x,y,.064))
 ball(p+V((0,0,g*.77)),(g*.59,g*.59,g*.65),8)
 for j in range(17):
  u=j/16
  leaf(p,2.4*j,g*(1.5-1.41*u),g*(.45+.98*u),g*(.72-.31*u),r.choice([10,6,11] if j<8 else [8,7,9]),g*(.15+.43*u))
def vine(x,y,g):
 p=V((x,y,.06))
 for j in range(9):
  a=j*2.4;h=R(.20,.86)*g
  q=p+V((cos(a)*.34,sin(a)*.24,h))
  stem([p,p.lerp(q,.5)+V((0,0,.086)),q],.014,5)
  leaf(q,a,R(.24,.48)*g,R(-.12,.24),.195*g,r.choice([4,5,6]))
 for d in (-1,1):
  ps=[p+V((d*t*.8,-.22*sin(t*4),.075+.055*sin(t*8))) for t in [i/12 for i in range(13)]]
  stem(ps,.015,4)
  for j in [4,9,12]:leaf(ps[j],R(0,tau),.21,.065,.11,5)
for n in [1,2]:
 off=(n-1)*8
 bed=obj('Kitchen garden '+str(n),None,(0,0,0))
 for x,g in ([(1.58,1.31),(4.74,1.58)] if n==1 else [(1.72,1.55),(4.86,1.02)]):
  ball(V((x,0,-.054)),(g,.57,.141),0)
  for j in range(75):
   a=R(0,tau);u=R(.2,1)
   ball(V((x+u*g*cos(a),.51*u*sin(a),.059-.087*u*u)),(R(.051,.155),.08,R(.041,.09)),r.choice([0,1,1,2,3]))
 finish('Mounded earth')
 if n==1:
  vine(1.87,.14,1.19);vine(4.03,.17,.87)
  pumpkin(1.38,-.17,.409,12);pumpkin(2.09,-.23,.267,14)
  cabbage(4.76,-.1,.344);cabbage(5.6,.04,.264)
 else:
  cabbage(.84,.06,.318);cabbage(1.72,-.18,.37);cabbage(2.61,.08,.248)
  vine(5.13,.12,1.22);pumpkin(4.72,-.12,.39,13)
 finish('Squash and brassicas')
 cam.location.x=3.35+off
 sc.render.filepath=str(root/'godot_project/opening/art'/('produce%d.png'%n))
 b.ops.render.render(write_still=True)
cam.location.x=3.35
b.ops.wm.save_as_mainfile(filepath=str(root/'exports/dawn/produce.blend'),compress=True)

