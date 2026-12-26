"""Blender -b art/grey_wolf/motion/WolfTalk.blend -P tools/dawn_gallop.py
The V6 gallop uses the same paw IK and camera as the leap. 11.4 units per cycle.
"""
from math import pi, tau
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


rig.animation_data_clear()
for ear in ears:ear.animation_data_clear()
scene.cycles.samples=3
scene.render.use_persistent_data=True
output=root/'godot_project/opening/art'
for j in range(16):
    t=j/16
    lift=-.46-.14*cos(2*tau*(t-.18))+.062*sin(tau*(t-.17))
    bones['Root'].location=(0,0,lift)
    for front in (True,False):
        for sign,side in [(1,'.L'),(-1,'.R')]:
            u=(t-(0 if front else .455)+.071*sign)%1
            v=max(0,(u-.32)/.68)
            reach=11.4*(u-.16-v*v*(3-2*v))
            arch=sin(pi*v)**2
            up=arch*(1.14 if front else 1.07)+.31*sin(pi*v)
            bend=(.76 if front else .54)*arch+.16*reach
            leg(front,side,lift,reach,up,bend,arch*.8+.17*sin(tau*v))
    rotate('Neck',.115+.025*cos(2*tau*t),0,.035)
    rotate('Head',-.047-.028*cos(2*tau*t+.38),0,.05)
    rotate('Jaw',.032+.009*sin(tau*t))
    for i in range(4):
        rotate('Tail'+str(i),(.246 if i==0 else .01)+.048*sin(tau*t-i*.64),.036*cos(tau*t-i*.48))
    for i,ear in enumerate(ears):ear.rotation_euler=(-.23+.03*sin(2*tau*t),.09*(1-i*2),.11*(1-i*2))
    bpy.context.view_layer.update()
    scene.render.filepath=str(output/('gallop%02d.png'%j))
    if 'motion_capture' in globals():
        motion_capture(scene, 'gallop%02d'%j)
    else:
        bpy.ops.render.render(write_still=True)
