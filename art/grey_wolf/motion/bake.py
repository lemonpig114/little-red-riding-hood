from math import *
from pathlib import Path
from mathutils import Vector,Euler
import bpy as b
out=Path(__file__).parent
dest=out.parents[2]/'godot_project/valley/wolf'
s=b.context.scene
s.frame_set(1)
rig=b.data.objects['Grey Wolf • FK']
rig.animation_data_clear()
bones=rig.pose.bones
cam=s.camera
cam.animation_data_clear()
cam.data.animation_data_clear()
cam.location=(39,2.4,7.0)
cam.rotation_euler=(Vector((0,5.2,5.05))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.ortho_scale=19.9
s.timeline_markers.clear()
s.render.fps=24
s.render.resolution_x,s.render.resolution_y=756,494
s.render.film_transparent=True
s.render.image_settings.color_mode='RGBA'
s.cycles.samples=4
s.render.use_persistent_data=True
b.data.objects['Paper'].hide_render=True
def rotate(n,x,y=0,z=0):
 pb=bones[n]
 R=pb.bone.matrix_local.to_3x3()
 pb.rotation_quaternion=(R.transposed()@Euler((x,y,z)).to_matrix()@R).to_quaternion()
def yz(p):return complex(p.y,p.z)
def delta(n):return yz(bones[n].bone.tail_local-bones[n].bone.head_local)
def spin(a):return complex(cos(a),sin(a))
def arg(v):return atan2(v.imag,v.real)
checks={}
def smooth(x):
 x=min(1,max(0,x))
 return x*x*(3-2*x)
def pose(frame,t,walking,stop=False):
 blend=smooth(t) if stop else 0
 phase=0 if stop else t*tau
 for pb in bones:pb.rotation_quaternion=(1,0,0,0)
 lift=-.441-.091*cos(2*phase-.16) if walking else -.115+.042*sin(phase)
 lift+=(-.115-lift)*blend
 bones['Root'].location=(0,0,lift)
 rotate('Neck',.085+.032*sin(2*phase) if walking else -.022*cos(phase),0,.035 if walking else .14+.085*sin(phase))
 rotate('Head',.012+.029*cos(2*phase) if walking else .058+.04*sin(phase-.62),.026*sin(phase),.06 if walking else .12+.09*sin(phase-.42))
 rotate('Jaw',.017+.012*cos(phase))
 for i in range(4):
  a=phase-i*.48
  rotate('Tail'+str(i),.04*cos(a)-.036,.104*sin(a) if walking else .069*sin(a),.024*sin(a))
 if stop:
  rotate('Neck',.085-.107*blend,0,.035+.105*blend)
  rotate('Head',.041+(.058-.04*sin(.62)-.041)*blend,0,.06+(.06-.09*sin(.42))*blend)
  for i in range(4):
   a=-i*.48
   rotate('Tail'+str(i),.04*cos(a)-.036,(.104-.035*blend)*sin(a),.024*sin(a))
 for side,k in [('.L',0),('.R',.5)]:
  for front in (True,False):
   names=['Arm','Radius','Wrist','Forepaw'] if front else ['Thigh','Shin','Hock','Hindpaw']
   a,c,h,p=[n+side for n in names]
   u=(t+k+(0 if front else .24))%1
   swing=max(0,(u-.6)/.4)
   reach=5.1*(u-.3-swing*swing*(3-2*swing))
   arc=sin(pi*swing)**2
   target=complex((2.66 if front else 9.18)+reach,(.46 if front else .49)+(.72 if front else .56)*arc)
   if not walking:target=yz(bones[p].bone.head_local)
   if stop:
    rest=yz(bones[p].bone.head_local)
    shift=1-(1-t)**2.45
    if not k:
     arc=0
     reach=(-1.53 if front else -.306)*(1-shift)
     target=rest-(.98 if front else 1.136)*(1-shift)
    else:
     u=(.5 if front else .74)+.5*t
     swing=min(1,max(0,(u-.6)/.4))
     arc=sin(pi*swing)**2
     start=(2.66 if front else 9.18)+5.1*((.5 if front else .74)-.3)
     reach=(start+1.05*shift-rest.real)*(1-smooth(swing))
     # Match the last swing at entry and let the rear paw plant first.
     if not front:
      reach-=((5.1-(start-rest.real))*smooth(.35))*(1-smooth(t/.52))
      reach-=1.05*(1-shift)*smooth(t/.52)
     target=rest+reach+1j*(.55 if front else .56)*arc
     reach+=(.62 if front else -.97)*(1-smooth(t/.52))
   base=yz(bones[a].bone.head_local)+1j*lift
   shoulder=0
   if front:
    shoulder=.26*reach if walking else 0
    base+=delta('Shoulder'+side)*(spin(shoulder)-1)
    rotate('Shoulder'+side,shoulder)
   lower=(.26*reach+(.42 if front else -.17)*arc) if walking else 0
   v=target-base-delta(h)*spin(lower)
   A,B=abs(delta(a)),abs(delta(c))
   if abs(v)>A+B:print('reach error',frame,a,abs(v)-A-B,flush=True)
   alpha=arg(v)+(1 if front else -1)*acos(min(1,(A*A+abs(v)**2-B*B)/(2*A*abs(v))))
   aa=alpha-arg(delta(a))
   bb=arg(v-A*spin(alpha))-arg(delta(c))
   rotate(a,aa-shoulder);rotate(c,bb-aa);rotate(h,lower-bb)
   rotate(p,.39*arc*(1-swing)-lower if walking else 0)
   checks[frame,p]=target
 for pb in bones:pb.keyframe_insert(data_path='rotation_quaternion',frame=frame)
 bones['Root'].keyframe_insert(data_path='location',frame=frame)
jobs=[]
for name,start,N,step in [('walk',1,24,1),('idle',33,18,4),('settle',113,12,1)]:
 s.timeline_markers.new(name,frame=start)
 for j in range(N+1):
  f=start+j*step
  pose(f,j/N,name!='idle',name=='settle')
  if j<N:jobs.append((f,dest/('%s%02d.png'%(name,j))))
s.frame_start=1;s.frame_end=24
for f in sorted(set(k[0] for k in checks)):
 s.frame_set(f)
 for p in ('Forepaw.L','Forepaw.R','Hindpaw.L','Hindpaw.R'):
  err=abs(yz(bones[p].head)-checks[f,p])
  assert err<.002,(f,p,err)
for n in ('Forepaw.L','Hindpaw.L','Forepaw.R','Hindpaw.R'):
 assert abs(checks[113,n]-checks[1,n])<.001,(n,checks[113,n],checks[1,n])
 assert abs(checks[125,n]-checks[33,n])<.001
print("All paw trajectories and joins verified", flush=True)
s.frame_set(1)
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(out/'WolfMotion.blend'),compress=True)
for f,path in jobs:
 if f<113 and "--settle" in __import__("sys").argv:continue
 s.frame_set(f);s.render.filepath=str(path)
 b.ops.render.render(write_still=True)

