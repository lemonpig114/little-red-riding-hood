"""Blender 5.2: -b art/grey_wolf/motion/WolfTalk.blend -P tools/dawn_bound.py.
The original rig and render camera are retained. Flight path belongs to Godot;
only the launch, paw arcs, ears and landing are baked here, not forward travel.
"""
from pathlib import Path
import sys
from math import acos, atan2, cos, sin
from mathutils import Euler
import bpy
from bpy_extras.object_utils import world_to_camera_view

root=Path(__file__).resolve().parents[1]
scene=bpy.context.scene
rig=bpy.data.objects['Grey Wolf • FK']
bones=rig.pose.bones
scene.frame_set(1)
feet={p.name:p.head.copy() for p in bones if 'paw' in p.name}
ears=[bpy.data.objects['Listen.'+s] for s in 'LR']
def rotate(name,angle,roll=0,turn=0):
    b=bones[name]
    basis=b.bone.matrix_local.to_3x3()
    b.rotation_quaternion=(basis.transposed()@Euler((angle,roll,turn)).to_matrix()@basis).to_quaternion()

def yz(v):return complex(v.y,v.z)
def arg(v):return atan2(v.imag,v.real)
def spin(a):return complex(cos(a),sin(a))
def delta(name):
    bone=bones[name].bone
    return yz(bone.tail_local-bone.head_local)
def leg(front,side,lift,reach,up,bend,paw):
    # Same side-on pole signs as the walk cycle. All targets are in the
    # original animal's armature plane, before Godot rotates into the leap.
    a,b,c,p=[n+side for n in (['Arm','Radius','Wrist','Forepaw'] if front else ['Thigh','Shin','Hock','Hindpaw'])]
    target=yz(feet[p])+complex(reach,up)
    base=yz(bones[a].bone.head_local)+1j*lift
    shoulder=.18*reach if front else 0.
    if front:
        rotate('Shoulder'+side,shoulder)
        base+=delta('Shoulder'+side)*(spin(shoulder)-1.)
    v=target-base-delta(c)*spin(bend)
    A,B=abs(delta(a)),abs(delta(b))
    angle=arg(v)+(1 if front else -1)*acos(max(-1,min(1,(A*A+abs(v)**2-B*B)/(2*A*abs(v)))))
    upper=angle-arg(delta(a))
    lower=arg(v-A*spin(angle))-arg(delta(b))
    rotate(a,upper-shoulder)
    rotate(b,lower-upper)
    rotate(c,bend-lower)
    rotate(p,paw-bend)

def ease(t):
    t=max(0,min(1,t))
    return t*t*(3-2*t)
def pulse(t,a,b,c,d):return ease((t-a)/(b-a))-ease((t-c)/(d-c))

start=150
scene.frame_start=start
scene.frame_end=start+31
for k,n in [(0,'Gather'),(7,'Spring'),(16,'Over stile'),(25,'Land'),(31,'Settle')]:
    scene.timeline_markers.new(n,frame=start+k)
# Parabolic flight begins on 7 and ends on 25. No locomotion below the paws
# during the crouch. The offside legs fold a fraction later than the near pair.
for j in range(32):
    load=pulse(j,0,5,5,9)
    land=pulse(j,22,27,27,31)
    air=pulse(j,6,11,21,26)
    lift=-.115-.87*load-.54*land-.24*air
    bones['Root'].location=(0,0,lift)
    for sign,side in [(1,'.L'),(-1,'.R')]:
        t=j-.55*sign
        fold=pulse(t,5,10,13,20)
        stretch=pulse(t,12,18,20,24)
        back=pulse(t,8,12,14,20)
        tuck=pulse(t,13,19,20,24)
        leg(True,side,lift,(1.07+.39*sign)*fold-2.48*stretch,1.95*fold+1.17*stretch,
            1.04*fold-.48*stretch,.83*fold+.26*stretch)
        leg(False,side,lift,(1.77-.32*sign)*back-1.31*tuck,1.01*back+1.74*tuck,
            .45*back-.62*tuck,.49*back+.63*tuck)
    rotate('Neck',-.022+.22*load+.11*land+.147*air,0,.14-.11*air)
    rotate('Head',.058-.04*sin(.62)-.12*load-.13*air,0,.12-.09*sin(.42)-.05*air)
    rotate('Jaw',.029+.046*air)
    for i in range(4):
        t=j-i*1.1
        sweep=pulse(t,1,6,6,11)*.42+pulse(t,9,17,20,27)*.64
        rotate('Tail'+str(i),.04*cos(-i*.48)-.036+sweep*(.58 if i==0 else .112),.069*sin(-i*.48),.024*sin(-i*.48))
    for i,ear in enumerate(ears):
        ear.rotation_euler=(-.47*air,.08*air*(1-i*2),.16*air*(1-i*2))
        ear.keyframe_insert(data_path='rotation_euler',frame=start+j)
    for p in bones:p.keyframe_insert(data_path='rotation_quaternion',frame=start+j)
    bones['Root'].keyframe_insert(data_path='location',frame=start+j)
for j in range(32):
    scene.frame_set(start+j)
    if j<=4 or j>=25:
        for name,foot in feet.items():assert (bones[name].head-foot).length<.002,(j,name,bones[name].head,foot)
    tip=world_to_camera_view(scene,scene.camera,bones['Tail3'].tail)
    assert .03<tip.x<.988 and .05<tip.y<.93,(j,tip)
print('Verified paw contacts and tail arc',flush=True)
scene.cycles.samples=3
scene.render.use_persistent_data=True
scene.frame_set(start)
if '--preview' not in sys.argv:
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(root/'art/grey_wolf/motion/WolfBound.blend'),compress=True)
    output=root/'godot_project/opening/art'
    frames=range(32)
else:
    output=root/'exports/dawn/fork'
    frames=[5,10,16,19,26]
for j in frames:
    scene.frame_set(start+j)
    scene.render.filepath=str(output/('bound%02d.png'%j))
    bpy.ops.render.render(write_still=True)
