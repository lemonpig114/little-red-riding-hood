"""Bake a look over the shoulder from the existing V6 talking pose."""
import bpy as b,sys
from math import *
from mathutils import Euler
from pathlib import Path
root=Path(__file__).resolve().parents[1]
s=b.context.scene
bones=b.data.objects['Grey Wolf • FK'].pose.bones
s.frame_set(1)
b.data.objects['Grey Wolf • FK'].animation_data_clear()
s.cycles.samples=3
s.render.use_persistent_data=True
def rotate(n,x,y=0,z=0):
    pb=bones[n]
    R=pb.bone.matrix_local.to_3x3()
    pb.rotation_quaternion=(R.transposed()@Euler((x,y,z)).to_matrix()@R).to_quaternion()
def render(j):
    t=min(j,27)/27
    rotate('Neck',-.022+.045*t,0,.14+.82*t)
    rotate('Head',.058-.04*sin(.62)+.165*t,-.045*t,.12-.09*sin(.42)+1.10*t)
    rotate('Jaw',.029+max(j-27,0)*.032)
    b.context.view_layer.update()
    s.render.filepath=str(root/'godot_project/opening/art'/('wait%02d.png'%j))
    b.ops.render.render(write_still=True)
for j in ([27,16] if '--test' in sys.argv else range(34)):render(j)
