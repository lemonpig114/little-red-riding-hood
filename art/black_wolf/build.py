"""Blender 5.2 | blender -b --factory-startup -P build.py -- final"""
import bpy, math, random, sys
from mathutils import Vector
from pathlib import Path
from math import sin, cos, pi
out=Path(__file__).resolve().parent
final='final' in sys.argv
bpy.ops.wm.read_factory_settings(use_empty=True)
s=bpy.context.scene
s.render.engine='CYCLES'
s.cycles.samples=5 if final else 1
s.cycles.use_denoising=False
s.render.resolution_percentage=100 if final else 55
s.view_settings.view_transform='Standard'
s.world=bpy.data.worlds.new('Mist')
s.world.color=(.70,.66,.60)
s.render.image_settings.file_format='PNG'
s.render.image_settings.color_mode='RGB'
s.render.use_persistent_data=True
s.render.film_transparent=False
bpy.context.preferences.filepaths.save_version=0
def rgb(h):
    return tuple((int(h[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
def ink(name,colors,glow=1):
    m=bpy.data.materials.new(name)
    m.diffuse_color=rgb(colors[1])

    n=m.node_tree.nodes; n.clear()
    def node(t,x,y=0):
        a=n.new('ShaderNode'+t);a.location=x,y;return a
    def link(a,b):m.node_tree.links.new(a,b)
    geom=node('NewGeometry',-1140)
    dot=node('VectorMath',-910,130);dot.operation='DOT_PRODUCT'
    link(geom.outputs['Normal'],dot.inputs[0]);dot.inputs[1].default_value=(-.44,-.21,.87)
    noise=node('TexNoise',-910,-150);noise.inputs['Scale'].default_value=26;noise.inputs['Detail'].default_value=4
    link(geom.outputs['Position'],noise.inputs[0])
    mul=node('Math',-680,-120);mul.operation='MULTIPLY';mul.inputs[1].default_value=.42
    link(noise.outputs[0],mul.inputs[0])
    add=node('Math',-490,80);link(dot.outputs['Value'],add.inputs[0]);link(mul.outputs[0],add.inputs[1])
    rim=node('LayerWeight',-700,-340);rim.inputs[0].default_value=.38
    mix=node('Math',-290,-100);mix.operation='MULTIPLY_ADD';mix.inputs[1].default_value=.3
    link(rim.outputs['Facing'],mix.inputs[0]);link(add.outputs[0],mix.inputs[2])
    ramp=node('ValToRGB',-60); r=ramp.color_ramp;r.interpolation='EASE'
    r.elements.remove(r.elements[1])
    for i,(t,c) in enumerate(zip([0,.24,.29,.72,.78,.965,1], [0,0,1,1,2,2,3])):
        e=r.elements.new(t) if i else r.elements[0];e.color=rgb(colors[c])
    link(mix.outputs[0],ramp.inputs[0])
    em=node('Emission',240);em.inputs[1].default_value=glow
    link(ramp.outputs[0],em.inputs[0]);link(em.outputs[0],node('OutputMaterial',460).inputs[0])
    return m
body=ink('01 | Soot',['10101a','1c1c29','2e2e3c','424351'])
mane=ink('02 | Raven',['0d0c15','171722','262633','393948'])
silver=ink('03 | Ash',['191820','282634','40404c','585968'])
dark=ink('04 | Velvet',['080710','101019','1a1924','292731'])
black=ink('05 | India ink',['06040a','09060d','0c0911','141019'])
bone=ink('06 | Old ivory',['665657','af9587','e3cfaf','fff1d4'])
claw=ink('07 | Horn',['19141b','332834','695964','9d8c85'])
ear=ink('08 | Mulberry',['160c17','311522','582133','843145'])
red=ink('09 | Scarlet',['380714','82152a','b22437','e04646'])
eye=ink('10 | Ember',['ff1424']*4,1.65)
fire=ink('11 | Glint',['ffbb75']*4,2)
random.seed(24)
def group(name):
    global col
    col=bpy.data.collections.new(name);s.collection.children.link(col)
def mesh(name,vs,fs,mat,sub=1):
    me=bpy.data.meshes.new(name);me.from_pydata(vs,[],fs);me.update()
    ob=bpy.data.objects.new(name,me);col.objects.link(ob);me.materials.append(mat)
    import bmesh
    bm=bmesh.new();bm.from_mesh(me);bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]);bm.to_mesh(me);bm.free()
    for p in me.polygons:p.use_smooth=True
    if sub:
        mod=ob.modifiers.new('Silk','SUBSURF');mod.levels=sub;mod.render_levels=sub
    return ob
# Cross sections (x,y,z, half breadth, half depth). The last axis follows the spine in profile.
def loft(name,rows,mat=body,n=10,sub=1,axis=None):
    v=[];f=[]
    for i,(x,y,z,w,h) in enumerate(rows):
        a=rows[max(i-1,0)];b=rows[min(i+1,len(rows)-1)]
        d=Vector((b[0]-a[0],b[1]-a[1],b[2]-a[2])).normalized()
        u=(Vector((0,1,0)).cross(d)).normalized()
        t=d.cross(u)
        if axis=='x':u=Vector((0,0,1));t=Vector((0,1,0))
        if axis=='z':u=Vector((1,0,0));t=Vector((0,1,0))
        for j in range(n):
            k=2*pi*j/n
            v.append(Vector((x,y,z))+t*w*cos(k)+u*h*sin(k))
            if i:
                p=i*n+j;q=i*n+(j+1)%n
                f.append((p-n,q-n,q,p))
    f.extend([tuple(reversed(range(n))),tuple(range(len(v)-n,len(v)))])
    return mesh(name,v,f,mat,sub)
def profile(name,rows,mat=body,y=0,axis='x',n=12,sub=1):
    return loft(name,[(x,y,z,w,h) for x,z,w,h in rows],mat,n,sub,axis)
def ball(name,x,y,z,a,b,c,mat):
    return profile(name,[(x+a*sin(t),z,b*cos(t),c*cos(t)) for t in [-1.54,-1.12,-.62,0,.62,1.12,1.54]],mat,y)
def lock(a,b,c,w,h,mat=mane,name='Hackle',bend=.8):
    a,b,c=map(Vector,(a,b,c))
    return loft(name,[(*a,w*.52,h*.6),(*a.lerp(b,.56),w,h),(*b,w*bend,h*bend),(*b.lerp(c,.55),w*.35,h*.29),(*c,.003,.003)],mat,8)
def line(pts,r,mat,name='Stroke'):
    return loft(name,[(*p,r*k,r*k) for p,k in zip(pts,[.22]+[1]*(len(pts)-2)+[.04])],mat,7)
group('01   |   Spine and chest')
profile('Ribcage',[(-1.96,2.21,.25,.32),(-1.6,2.18,.52,.72),(-1.23,2.13,.665,1.01),(-.76,2.18,.71,.96),(-.12,2.19,.61,.775),(.52,2.2,.43,.535),(.96,2.22,.425,.54),(1.46,2.12,.6,.74),(1.93,2.07,.385,.54),(2.02,2.09,.16,.18)],body,n=16,sub=2)
profile('Mantle',[(-2.53,2.12,.28,.35),(-2.06,2.19,.51,.59),(-1.72,2.22,.636,.88),(-1.29,2.24,.72,1.01),(-.85,2.35,.65,.96),(-.3,2.44,.49,.66),(.2,2.53,.16,.28)],mane,n=16,sub=2)
for i in range(7):
    x=-1.92+i*.18;z=2.82+.27*sin(i*.48)
    lock((x,0,z-.36),(x+.29,0,z+.1),(x+.6+random.random()*.24,0,z+.36-i*.03),.27,.24,mane,'Crest')
for q in (-1,1):
    for i in range(5):
        x=-.78+i*.38;z=1.32+.34*min(i*.39,1)
        lock((x,q*.18,z+.41),(x+.14,q*.2,z+.13),(x+.34,q*.21,z-.035-random.random()*.069),.16,.125,mane,'Belly')
group('02   |   Brush')
profile('Tail',[(1.62,2.38,.16,.21),(2,2.33,.26,.28),(2.33,2.04,.285,.345),(2.64,1.53,.34,.43),(3.05,1.15,.4,.5),(3.59,1.04,.37,.42),(4.08,1.22,.245,.31),(4.49,1.57,.12,.13),(4.7,1.93,.003,.003)],mane,axis=None,sub=2)
for q in [-1,1]:
    for j,(x,z,dx,dz,h) in enumerate([(1.86,2.36,.74,-.38,.195),(2.23,2.05,.83,-.58,.2),(2.5,1.67,1.04,-.32,.265),(2.83,1.34,1.21,.23,.26),(3.4,1.21,.87,.48,.19),(2.35,1.75,.65,-1.0,.18),(2.65,1.33,.9,-.84,.2),(2.91,1.14,1.15,-.59,.25),(3.42,1.02,.95,-.06,.21),(3.8,1.1,.9,.46,.17)]):
        lock((x,q*.13,z),(x+dx*.45,q*.32,z+dz*.68-.09),(x+dx,q*.18,z+dz),h*.74,h,[body,mane,dark][j%3],'Brush')
group('03   |   Limbs')
def paw(x,y,mat):
    ball('Pad',x+.04,y,.151,.309,.235,.184,mat)
    for j in [-1,0,1]:
        a=x-.13+.043*abs(j);b=y+.132*j
        ball('Toe',a,b,.115,.165,.102,.133,mat)
        lock((a-.07,b,.138),(a-.16,b,.111),(a-.234,b,.027),.05,.047,claw,'Claw')
for q in (-1,1):
    y=q*.415;near=q<0
    mat=body if near else dark
    a=-1.68 if near else -.48
    profile('Foreleg',[(-1.04,2.72,.135,.21),(-1.2,2.35,.305,.41),(-1.24,1.93,.301,.41),(-1.23 if near else -.88,1.44,.22,.252),(-1.2 if near else -.82,1.28,.207,.226),(-1.34 if near else -.692,.94,.175,.182),(a+.12,.48,.125,.139),(a+.11,.36,.139,.147),(a,.18,.142,.14)],mat,y,'z',12,2)
    paw(a-.06,y,mat)
    for j in range(3):
        lock((-1.24+j*.035,y,1.83-j*.14),(-.98,y,1.54-j*.135),(-.68-j*.064,y,1.29-j*.154),.14,.15,mat,'Elbow')
    k=1.08 if near else .64; t=2.17 if near else 1.37
    profile('Haunch',[(1.38,2.77,.09,.15),(1.38,2.52,.303,.437),(1.39,2.12,.386,.581),(k+.165,1.75,.34,.522),(k,1.37,.256,.318),(k+.04,1.26,.219,.236),((k+t)*.5,1.055,.164,.248),(t-.12,.815,.11,.186),(t,.748,.128,.152),(t,.62,.117,.125),(t-.116,.347,.103,.117),(t-.2,.18,.142,.146)],mat,y*.89,'z',12,2)
    paw(t-.27,y*.89,mat)
    for j in range(4):
        lock((1.48-j*.065,y*.87,2.42-j*.2),(1.8-j*.08,y*.97,2.13-j*.196),(2.04-j*.096,y*.99,1.76-j*.145),.17,.23,mat,'Breeches')
    lock((1.28,y*1.4,2.53),(1.025,y*1.56,2.15),(.93,y*1.47,1.72),.087,.157,mane,'Flank')
group('04   |   Ruff')
for q in [-1,1]:
    for j,(x,z,y,dx,dz,w,h) in enumerate([
        (-2,2.58,.34,1.18,.62,.24,.31),(-1.72,2.71,.39,1.25,.45,.25,.33),(-1.27,2.81,.45,1.33,.13,.24,.31),(-.96,2.68,.47,1.31,-.18,.19,.26),
        (-1.96,2.36,.48,1.09,.44,.21,.3),(-1.76,2.43,.555,1.34,.23,.215,.32),(-1.45,2.39,.58,1.32,-.16,.238,.33),(-1.09,2.22,.57,1.03,-.35,.18,.25),
        (-1.89,2.24,.47,.87,-.13,.25,.24),(-1.68,2.13,.55,1.11,-.34,.23,.28),(-1.37,2.12,.6,.87,-.58,.183,.266),
        (-1.98,2.14,.36,.33,-1.06,.16,.277),(-1.76,2.08,.45,.46,-.91,.19,.26),(-1.63,1.97,.49,.65,-.55,.172,.223),
        (-1.96,2.04,.21,.154,-1.07,.18,.21),(-1.76,1.89,.26,.28,-1.02,.165,.27)]):
        mid=(x+dx*.46,q*(y+.16),z+dz*.56-.082)
        lock((x,q*y,z),mid,(x+dx,q*(y+.14),z+dz),w,h,[body,mane,mane,dark][j%4])
        if j%3!=1:
            lock((x+.1,q*(y+.105),z+.067),(mid[0]+.1,q*(y+.26),mid[2]+.07),(x+dx*.92,q*(y+.18),z+dz+.115),w*.475,h*.43,mane if j%2 else body,'Wisps')
group('05   |   Skull')
profile('Cranium',[(-2.99,1.98,.176,.136),(-2.76,2.054,.315,.295),(-2.51,2.104,.486,.503),(-2.27,2.15,.55,.57),(-1.99,2.21,.465,.56),(-1.8,2.25,.325,.38)],body,n=16,sub=2)
profile('Muzzle',[(-3.545,1.758,.123,.082),(-3.39,1.79,.22,.16),(-3.13,1.85,.247,.165),(-2.88,1.926,.275,.182),(-2.604,1.981,.36,.24),(-2.45,2,.38,.24)],body,sub=2)
profile('Nose',[(-3.61,1.804,.115,.062),(-3.574,1.832,.219,.139),(-3.421,1.86,.244,.127),(-3.315,1.897,.147,.065)],black)
profile('Gums',[(-3.375,1.576,.109,.008),(-3.185,1.586,.176,.114),(-2.89,1.63,.206,.19),(-2.47,1.791,.298,.196),(-2.323,1.868,.315,.08)],black)
profile('Jaw',[(-3.4,1.42,.115,.042),(-3.28,1.394,.177,.091),(-3.04,1.425,.209,.124),(-2.66,1.565,.27,.151),(-2.347,1.777,.376,.215),(-2.15,1.94,.36,.18)],mane)
for q in [-1,1]:
    y=q*.335; start=set(col.objects[:])
    loft('Ear',[(-2.23,y,2.4,.188,.272),(-2.185,y*1.1,2.6,.195,.318),(-2.095,y*1.25,2.859,.127,.217),(-1.952,y*1.45,3.108,.07,.096),(-1.856,y*1.52,3.315,.004,.004)],mane,9,1,'z')
    loft('Conch',[(-2.31,q*.51,2.528,.054,.162),(-2.261,q*.557,2.709,.068,.174),(-2.12,q*.58,2.935,.039,.094),(-1.924,q*.553,3.199,.003,.003)],ear,9,1,'z')
    for j in range(3):
        lock((-2.25+j*.06,q*.527,2.478),(-2.181+j*.069,q*.58,2.595),(-2.165+j*.087,q*.594,2.704+j*.033),.046,.058,body,'Ear tufts')
    if q>0:
        for ob in set(col.objects[:])-start:
            for v in ob.data.vertices:
                v.co.x -= (v.co.z-2.33)*.32
                v.co.z += (v.co.z-2.33)*.04
    for j,(x,z,dy,dx,dz,h) in enumerate([(-2.47,2.26,.39,.855,.36,.192),(-2.51,2.11,.444,.935,.11,.216),(-2.447,2.035,.4,.883,-.189,.201),(-2.36,1.963,.374,.68,-.49,.21),(-2.23,1.903,.264,.302,-.623,.167)]):
        lock((x,q*dy,z),(x+dx*.52,q*(dy+.172),z+dz*.59-.084),(x+dx,q*(dy+.267),z+dz),.146,h,[mane,body,silver,mane,body][j],'Whiskers')
    ball('Nostril',-3.513,q*.192,1.843,.064,.031,.039,black)
    def lens(name,rows,mat):
        loft(name,[(x,q*y,z,w,h) for x,y,z,w,h in rows],mat,10,1,'x')
    lens('Eye socket',[(-2.938,.244,2.044,.02,.007),(-2.757,.348,2.081,.074,.136),(-2.571,.457,2.169,.066,.152),(-2.329,.51,2.345,.01,.009)],black)
    lens('Ember',[(-2.841,.352,2.076,.015,.004),(-2.737,.42,2.081,.031,.065),(-2.619,.483,2.142,.03,.078),(-2.474,.526,2.26,.01,.003)],eye)
    ball('Glint',-2.716,q*.449,2.105,.018,.021,.052,fire)
    lens('Brow',[(-2.919,.251,2.131,.028,.022),(-2.73,.357,2.209,.088,.107),(-2.52,.458,2.33,.103,.127),(-2.249,.466,2.526,.025,.008)],mane)
    lens('Kohl',[(-2.86,.293,2.075,.011,.024),(-2.72,.356,1.98,.023,.053),(-2.55,.469,1.927,.009,.008)],dark)
    lens('Lip',[(-3.54,.138,1.708,.032,.014),(-3.313,.201,1.675,.049,.064),(-3.04,.236,1.715,.056,.071),(-2.77,.305,1.767,.062,.059),(-2.485,.414,1.926,.048,.052),(-2.348,.456,2.02,.01,.003)],black)
    lens('Lower lip',[(-3.388,.095,1.464,.01,.01),(-3.224,.177,1.482,.038,.034),(-2.95,.221,1.553,.026,.042),(-2.617,.31,1.702,.03,.038),(-2.418,.391,1.909,.01,.015)],black)
    for j,(x,z,w,h,b) in enumerate([(-3.42,1.705,.03,.107,.169),(-3.336,1.708,.057,.233,.201),(-3.219,1.708,.044,.132,.219),(-3.122,1.737,.048,.127,.239),(-3.013,1.753,.056,.143,.262),(-2.898,1.764,.053,.127,.293),(-2.786,1.8,.056,.124,.324),(-3.265,1.461,.042,-.136,.174),(-3.119,1.492,.041,-.109,.201),(-3.006,1.52,.039,-.106,.219),(-2.907,1.551,.04,-.096,.256),(-2.804,1.599,.041,-.105,.282)]):
        b-=.016
        if h>0:
            z-=.043
            h-=.038
        loft('Fang',[(x,q*(b-.057),z+h*.19,w*.7,w*.79),(x,q*(b-.02),z,w*.93,w),(x,q*b,z-h*.35,w*.79,w*.86),(x+.012,q*b,z-h*.72,w*.47,w*.49),(x+w*.9,q*b,z-h,.002,.002)],bone,8,1,'z')
    for j in range(3):
        lock((-2.33,q*.46,2.075-j*.086),(-2.05,q*.647,2.012-j*.099),(-1.59+j*.076,q*.736,2.067-j*.175),.048,.054,body if j else mane,'Sideburn')
group('06   |   The torn ribbon')
for i in range(3):
    x=-1.484+.046*i;z=.601+i*.081
    profile('Wrap',[(x-.036,z-.062,.145,.166),(x,z,.163,.186),(x+.036,z+.064,.152,.177)],red,-.417,'z')
ball('Knot',-1.304,-.554,.682,.098,.082,.094,red)
for j,pts in enumerate([[(-1.32,.68),(-1.06,.59),(-.77,.621),(-.494,.778),(-.285,.74),(-.08,.808),(.119,.911)],[(-1.336,.685),(-1.123,.527),(-.934,.466),(-.745,.467),(-.479,.568),(-.335,.533)]]):
    loft('Tatter',[(x,-.562-.095*sin(i*1.46+j),z,.016,.004 if i==len(pts)-1 else (.068 if j==0 else .044)) for i,(x,z) in enumerate(pts)],red,8,2)
# Keep each sculpted part independently editable.
for ob in bpy.context.scene.objects:
    center=sum((v.co for v in ob.data.vertices),Vector())/len(ob.data.vertices)
    for v in ob.data.vertices: v.co-=center
    ob.location=center
group('07   |   Studio')
def shade(x,y,a,b):
    ob=mesh('Wash',[(x+dx*a,y+dy*b,-.014) for dx,dy in [(-1,-1),(1,-1),(1,1),(-1,1)]],[(0,1,2,3)],black,0)
    return ob
# Painted studio floor with contact washes
floor=shade(0,0,100,100)
m=bpy.data.materials.new('Parchment')
floor.data.materials[0]=m
n=m.node_tree.nodes;n.clear()
def node(t,x,y):
    a=n.new('ShaderNode'+t);a.location=x,y;return a
def link(a,b):m.node_tree.links.new(a,b)
geom=node('NewGeometry',-1200,100)
noise=node('TexNoise',-950,400);noise.inputs[2].default_value=68
link(geom.outputs['Position'],noise.inputs[0])
base=node('Math',-700,400);base.operation='MULTIPLY_ADD';base.inputs[1].default_value=.105;base.inputs[2].default_value=.91
link(noise.outputs[0],base.inputs[0]);prev=base.outputs[0]
for i,(x,y,a,b,amount) in enumerate([(0,0,4.1,1.23,.31),(-1.74,-.415,.61,.36,.66),(-.54,.415,.58,.351,.7),(1.9,-.37,.59,.36,.73),(1.1,.37,.59,.36,.72)]):
    h=-i*260
    off=node('VectorMath',-940,h);off.operation='SUBTRACT';off.inputs[1].default_value=(x,y,0)
    link(geom.outputs['Position'],off.inputs[0])
    scale=node('VectorMath',-745,h);scale.operation='MULTIPLY';scale.inputs[1].default_value=(1/a,1/b,0)
    link(off.outputs[0],scale.inputs[0])
    dist=node('VectorMath',-540,h);dist.operation='LENGTH';link(scale.outputs[0],dist.inputs[0])
    fall=node('MapRange',-340,h);fall.interpolation_type='SMOOTHERSTEP';fall.inputs[3].default_value=1-amount
    link(dist.outputs[1],fall.inputs[0])
    mul=node('Math',i*160,h);mul.operation='MULTIPLY';link(fall.outputs[0],mul.inputs[0]);link(prev,mul.inputs[1]);prev=mul.outputs[0]
em=node('Emission',1050,100);em.inputs[0].default_value=rgb('e5ded4')
link(prev,em.inputs[1]);link(em.outputs[0],node('OutputMaterial',1260,100).inputs[0])
def camera(name,vec,focus,width):
    d=bpy.data.cameras.new(name);d.type='ORTHO';d.ortho_scale=width
    a=bpy.data.objects.new(name,d);col.objects.link(a)
    a.location=Vector(vec)+Vector(focus);a.rotation_euler=(-Vector(vec)).to_track_quat('-Z','Y').to_euler()
    return a
side=camera('A | Profile',(0,-15,1.45),(.51,0,1.69),9.36)
hero=camera('B | Stalk',(-14,-11,3.74),(-.07,0,1.59),7.15)
def render(cam,name,w,h):
    s.camera=cam;s.render.resolution_x=w;s.render.resolution_y=h
    s.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)
render(side,'profile',1920,960)
render(hero,'stalk',1600,1080)
if final:
    for a in bpy.context.screen.areas:
        if a.type=='VIEW_3D':
            a.spaces.active.region_3d.view_perspective='CAMERA'
            a.spaces.active.overlay.show_overlays=False
            a.spaces.active.shading.color_type='MATERIAL'
    s.render.filepath='//preview.png'
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'BlackWolf.blend'))

