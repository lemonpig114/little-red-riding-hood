"""Bake animated NeedleCrow from its rig. See art/enemies/needle_crow/README.md."""
import bpy, sys
from math import sin, cos, pi, radians
from mathutils import Vector, Quaternion
from pathlib import Path

sc=bpy.context.scene
rig=bpy.data.objects['ARM_NeedleCrow']
out=Path(__file__).resolve().parents[1]/'godot_project/valley/crow'
out.mkdir(parents=True,exist_ok=True)
sc.timeline_markers.clear()
sc.frame_set(1)
rig.animation_data_clear()
spike=bpy.data.objects['Quill | removable steel spine']
spike.animation_data_clear()
shapes=[ob.data.shape_keys for ob in bpy.data.collections['02    Flight feathers'].objects]
for shape in shapes:shape.animation_data_clear()
bpy.data.objects['Paper'].hide_render=True
# The close portrait backlight blows out the far wing on each upstroke.
# Leave the warm moving highlights to the valley's canopy shader.
bpy.data.lights['Honey edge'].energy=18
bpy.data.lights['Honey edge'].color=(.85,.78,1.)
bpy.data.lights['Feather rim'].energy=70
sc.render.film_transparent=True
sc.render.resolution_x=384
sc.render.resolution_y=432
sc.render.resolution_percentage=100
sc.render.image_settings.color_mode='RGBA'
sc.render.use_persistent_data=True
sc.cycles.samples=3
sc.cycles.max_bounces=2
sc.view_settings.exposure=.34
cam=sc.camera
direction=Vector((-1.35,-10,.56))
cam.location=Vector((0,0,.665))+direction
cam.rotation_euler=(-direction).to_track_quat('-Z','Y').to_euler()
cam.data.ortho_scale=3.96
X,Y=(1,0,0),(0,1,0)
def turn(b,rot):
    bone=rig.pose.bones[b]
    base=bone.bone.matrix_local.to_quaternion()
    bone.rotation_quaternion=base.inverted()@rot@base
def q(a,r):
    return Quaternion(a,radians(r))

def pose(opening,flap,pitch,twist,sweep,look,tuck,tail,steel=False,jaw=0):
    turn('spine',q(Y,pitch))
    turn('head',q(Y,look-pitch))
    turn('jaw',q(Y,-4 if steel else jaw))
    turn('tail',q(Y,tail))
    for side,s in [('L',-1),('R',1)]:
        turn(side+'_wing',q(Y,-pitch*.88+sweep)@q(X,s*flap)@q(Y,twist))
        turn(side+'_leg',q(Y,-67*tuck))
        turn(side+'_foot',q(Y,-41*tuck))
    for shape in shapes:shape.key_blocks['Fan'].value=opening
    spike.hide_render=spike.hide_viewport=not steel

subframes = '--subframes' in sys.argv
clips = {}
def render(name,index,*args):
    if subframes:
        clips.setdefault(name, []).append(args)
        return
    bake(out/('%s%02d.png'%(name,index)),args)

def bake(target,args):
    if '--resume' in sys.argv and target.exists():return
    pose(*args)
    bpy.context.view_layer.update()
    sc.render.filepath=str(target)
    bpy.ops.render.render(write_still=True)

def arc(name,frames):
    for i,p in enumerate(frames):render(name,i,*p)

# Alert, standing. Feet stay planted as the nape and throat move.
for i in range(10):
    a=i*pi/5
    render('rest',i,0,0,0,0,0,3+4*sin(a)+2*sin(2*a),0,1.6*sin(a-.3))
arc('rise',[(0,0,0,0,0,-8,0,3),(.12,5,-2,4,2,-11,0,5),
    (.38,19,-5,12,8,-1,.15,7),(.68,36,-8,19,12,6,.26,9),
    (.95,53,-10,29,13,7,.47,6),(1,42,-11,32,17,1,.73,3),
    (1,8,-12,16,21,-3,.9,-3),(1,-33,-13,4,17,-5,1,-7)])
for steel in (False,True):
    for i in range(14):
        a=i*pi/7
        # Flex the wrists on recovery. The head counters the body's rocking.
        up=max(0,sin(a))
        render('carry' if steel else 'fly',i,1-.154*up,-33*cos(a)+6,
            -14-3*sin(a-.2),13+13*cos(a+.72)-19*up,7+11*cos(a),
            -12-2*sin(a-.36),1,-7+5*sin(a-.57),steel)
arc('cast',[(1,48,-11,33,11,-13,1,-5),(1,56,-8,39,12,-12,1,-2),
    (1,59,-7,42,10,-12,1,1),(1,48,-10,31,17,-13,1,-2),
    (1,18,-16,23,24,-15,1,-4),(1,-24,-22,9,33,-15,1,-6),
    (1,-57,-26,-3,37,-14,1,-7),(1,-54,-22,-1,32,-11,1,-6),
    (1,-42,-18,9,23,-9,1,-6),(1,-33,-14,24,18,-11,1,-7)])
arc('stoop',[(1,24,-17,18,2,-18,1,-7),(.9,25,-24,9,-8,-29,1,-7),
    (.73,18,-33,-2,-18,-36,1,-6),(.51,13,-41,-6,-23,-37,1,-7),
    (.32,8,-48,0,-18,-35,1,-4),(.22,6,-52,0,-12,-31,.86,0),
    (.29,9,-46,0,-8,-22,.55,4),(.52,21,-35,8,-5,-12,.35,8),
    (.78,36,-20,17,2,-2,.3,13),(.97,42,-11,23,8,5,.55,8)])
for i in range(8):
    a=i/7
    render('pluck',i,1-.35*sin(pi*a),33-15*sin(a*2*pi),-19-21*sin(pi*a),
           16,3,-20-42*sin(pi*a),.59,-1,i>=4)
for i in range(8):
    a=i/7
    render('throw',i,1,37-65*a,-12-15*a,26-17*a,14,-9+13*sin(2*pi*a),1,-6,i<5,-9 if i==5 else 0)
for i in range(6):
    a=i/5
    render('fall',i,.88*(1-a),21*(1-a),-16-7*a,6,13,-3-22*a,1,-6)

# Extra samples come from the same camera, bones, shape keys and lighting.
# Work in exports so a partial render never replaces a shipped cel.
if subframes:
    cache=Path(__file__).resolve().parents[1]/'exports/frame_rates/crow'
    cache.mkdir(parents=True,exist_ok=True)
    for name in ('fly','carry','rise','cast','stoop','throw','pluck','fall','rest'):
        keys=clips[name]
        loop=name in ('fly','carry','rest')
        steps=4 if name in ('fly','carry') else (12 if name=='rest' else 6)
        for i,first in enumerate(keys):
            if not loop and i==len(keys)-1:break
            second=keys[(i+1)%len(keys)]
            for j in range(1,steps):
                u=j/steps
                # The quill changes hands only at the authored key.
                args=[a+(b-a)*u if k!=8 else a for k,(a,b) in enumerate(zip(first,second))]
                if name in ('fly','carry'):
                    a=(i+u)*pi/7
                    up=max(0,sin(a))
                    args=[1-.154*up,-33*cos(a)+6,-14-3*sin(a-.2),
                          13+13*cos(a+.72)-19*up,7+11*cos(a),
                          -12-2*sin(a-.36),1,-7+5*sin(a-.57),name=='carry']
                bake(cache/('%s%02d_%02d.png'%(name,i,j)),args)
