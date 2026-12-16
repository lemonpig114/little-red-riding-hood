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
s.cycles.samples=8 if final else 2
s.cycles.use_adaptive_sampling=False
s.cycles.use_denoising=False
s.render.resolution_percentage=100 if final else 46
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
    # Large pigment blooms, dry granular edges, then a narrow ink contour.
    def noise(scale,detail,x,y):
        a=node('TexNoise',x,y)
        a.inputs['Scale'].default_value=scale
        a.inputs['Detail'].default_value=detail
        a.inputs['Roughness'].default_value=.68
        a.inputs['Distortion'].default_value=.23
        link(geom.outputs['Position'],a.inputs['Vector'])
        return a.outputs[0]
    def math_node(mode,a,b,x,y,c=None):
        m=node('Math',x,y);m.operation=mode
        for i,k in enumerate([a,b,c]):
            if k is None:continue
            if isinstance(k,(int,float)):m.inputs[i].default_value=k
            else:link(k,m.inputs[i])
        return m.outputs[0]
    washes=noise(3.9,5,-1150,-210)
    salt=noise(38,3,-1150,-590)
    rim=node('LayerWeight',-660,-510);rim.inputs[0].default_value=.42
    light=math_node('MULTIPLY_ADD',dot.outputs['Value'],.425,-665,180,.265)
    variation=math_node('MULTIPLY_ADD',washes,0.88,-860,-155,-.44)
    dry=math_node('MULTIPLY_ADD',salt,.495,-860,-415,-.248)
    texture=math_node('ADD',variation,dry,-590,-145)
    broad=math_node('ADD',texture,light,-360,130)
    edge=math_node('POWER',rim.outputs['Facing'],6,-365,-400)
    value=math_node('MULTIPLY_ADD',edge,-.65,-160,130,broad)
    ramp=node('ValToRGB',60,140);r=ramp.color_ramp;r.interpolation='LINEAR'
    r.elements.remove(r.elements[1])
    for i,(point,c) in enumerate(zip([0,.16,.32,.51,.62,.745,.957],[0,0,1,1,2,2,3])):
        e=r.elements.new(point) if i else r.elements[0];e.color=rgb(colors[c])
    link(value,ramp.inputs[0])
    # Dry red earth pools on the lower legs and dulls the coat.
    height=node('SeparateXYZ',-880,-900); link(geom.outputs[0],height.inputs[0])
    mud=math_node('MULTIPLY_ADD',height.outputs[2],-.29,-590,-835,washes)
    muddy=math_node('MULTIPLY_ADD',mud,4,-400,-835,-1.64)
    stain=math_node('MULTIPLY_ADD',texture,1.74,-190,-635,-.22)
    mask=math_node('MAXIMUM',muddy,stain,40,-455)
    mix=node('MixRGB',360,80);mix.blend_type='MULTIPLY'
    link(mask,mix.inputs[0]);link(ramp.outputs[0],mix.inputs[1])
    mix.inputs[2].default_value=(1,.89,.82,1)
    em=node('Emission',610,100);em.inputs[1].default_value=glow
    link(mix.outputs[0] if glow==1 else ramp.outputs[0],em.inputs[0])
    link(em.outputs[0],node('OutputMaterial',850,100).inputs[0])
    return m
bone=ink('06 | Old ivory',['4d3430','937662','c3a68a','e5cdb2'])
fire=ink('11 | Candle',['ffcc87']*4,1.8)
random.seed(24)
black=ink('05 | India ink',['080509','110c0e','1c1619','2c1e1e'])

body=ink('Smoke',['38343c','625c60','8b8281','b7a797'])
mane=ink('Slate',['282633','433f4b','68636a','948887'])
silver=ink('Fawn',['53484a','907c70','bfaa91','e1cead'])
dark=ink('Stockings',['24222b','393642','534d56','786960'])
ear=ink('Rosewood',['392833','68454a','a67265','ce9f85'])
eye=ink('Honey',['ae5c22','d58a33','efa943','ffce69'])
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
    if name not in ['Claw','Ear tufts','Flank']:
        direction=c-a
        c+=direction*random.uniform(-.09,.14)
        c.z+=random.uniform(-.17,.084)
        if name in ['Brush','Hackle','Whiskers','Breeches','Elbow']:
            c.z-=random.uniform(.07,.26)
            b.z-=.063
        if name=='Hackle' and c.z<.58:c.z+=.37
        if name=='Crest':
            c.z+=random.uniform(-.09,.20)
        c.y+=random.uniform(-.085,.085)
    k=b.lerp(c,.57)
    if name!='Claw':k.z+=random.uniform(-.083,.034)
    return loft(name,[(*a,w*.52,h*.6),(*a.lerp(b,.56),w,h),(*b,w*bend,h*bend),(*k,w*.35,h*.29),(*c,.003,.003)],mat,8)
def line(pts,r,mat,name='Stroke'):
    return loft(name,[(*p,r*k,r*k) for p,k in zip(pts,[.22]+[1]*(len(pts)-2)+[.04])],mat,7)
group('01   |   Spine and chest')
profile('Ribcage',[(-1.96,2.21,.25,.32),(-1.6,2.18,.52,.72),(-1.23,2.13,.665,1.01),(-.76,2.18,.71,.96),(-.12,2.19,.61,.775),(.52,2.2,.43,.535),(.96,2.22,.425,.54),(1.46,2.12,.6,.74),(1.93,2.07,.385,.54),(2.02,2.09,.16,.18)],body,n=16,sub=2)

profile('Brush',[(1.55,2.43,.16,.19),(2,2.38,.24,.26),(2.35,2.08,.31,.33),(2.59,1.41,.37,.42),(2.97,.84,.42,.49),(3.54,.57,.43,.48),(4.12,.63,.3,.37),(4.55,.92,.15,.23),(4.68,1.32,.004,.004)],mane,axis=None,sub=2)
group('03   |   Limbs')
def paw(x,y,mat):
    ball('Pad',x+.04,y,.151,.309,.235,.184,mat)
    for j in [-1,0,1]:
        a=x-.13+.043*abs(j);b=y+.132*j
        ball('Toe',a,b,.115,.165,.102,.133,mat)
        lock((a-.07,b,.138),(a-.205,b,.129),(a-.23,b,.012),.056,.064,dark,'Claw')
for q in (-1,1):
    y=q*.415;near=q<0
    mat=mane if near else dark
    a=-1.49 if near else -.72
    profile('Foreleg',[(-1.04,2.72,.135,.21),(-1.2,2.35,.305,.41),(-1.24,1.93,.301,.41),(-1.23 if near else -.88,1.44,.22,.252),(-1.2 if near else -.82,1.28,.207,.226),(-1.34 if near else -.692,.94,.175,.182),(a+.12,.48,.125,.139),(a+.11,.36,.139,.147),(a,.18,.142,.14)],mat,y,'z',12,2)
    paw(a-.06,y,mat)
    for j in range(3):
        lock((-1.24+j*.035,y,1.83-j*.14),(-.98,y,1.54-j*.135),(-.68-j*.064,y,1.29-j*.154),.14,.15,mat,'Elbow')
    k=1.08 if near else .64; t=2.17 if near else 1.37
    profile('Haunch',[(1.38,2.77,.09,.15),(1.38,2.52,.303,.437),(1.39,2.12,.386,.581),(k+.165,1.75,.34,.522),(k,1.37,.256,.318),(k+.04,1.26,.219,.236),((k+t)*.5,1.055,.164,.248),(t-.12,.815,.11,.186),(t,.748,.128,.152),(t,.62,.117,.125),(t-.116,.347,.103,.117),(t-.2,.18,.142,.146)],mat,y*.89,'z',12,2)
    paw(t-.27,y*.89,mat)
    for j in range(4):
        lock((1.48-j*.065,y*.87,2.42-j*.2),(1.8-j*.08,y*.97,2.13-j*.196),(2.04-j*.096,y*.99,1.76-j*.145),.17,.23,mat,'Breeches')
group('04 | Mantle')
profile('Collar',[(-1.25,1.47,.29,.46),(-1.24,1.99,.69,.84),(-1.22,2.46,.79,.95),(-1.36,2.96,.73,.83),(-1.68,3.41,.56,.61),(-1.97,3.77,.34,.35)],body,0,'z',18,2)
profile('Cravat',[(-1.64,1.24,.01,.01),(-1.63,1.74,.43,.4),(-1.77,2.25,.55,.46),(-1.93,2.85,.49,.37),(-2.09,3.35,.39,.3)],bone,0,'z',16,2)
def tuft(a,b,c,w,h,m):
    a,b,c=map(Vector,(a,b,c))
    loft('Lock',[(*a,w*.45,h*.5),(*a.lerp(b,.55),w,h),(*b,w,h*.9),(*b.lerp(c,.58),w*.42,h*.41),(*c,.002,.002)],m,10,2)
for q in [-1,1]:
    for j in range(5):
        x=-1.86+.18*j;z=3.54-.18*j
        tuft((x,q*.32,z),(x+.33,q*.65,z-.4),(x+.84,q*.71,z-.86),.19,.29,[body,mane,body,mane,body][j])
    for j in range(4):
        x=-2.18+j*.13;z=3.29-j*.25
        tuft((x,q*.17,z),(x+.09,q*.45,z-.47),(x+.36,q*.51,z-1.06),.17,.23,[bone,silver,bone,silver][j])
    for j in range(4):
        tuft((2.28+j*.37,q*.16,1.88-.37*j),(2.66+j*.4,q*.33,1.1-.22*j),(3.18+j*.45,q*.28,.45+.063*j*j),.13,.19,[body,mane,body,dark][j])
group('05 | Face')
profile('Skull',[(-2.86,3.44,.19,.19),(-2.59,3.54,.468,.47),(-2.23,3.58,.59,.59),(-1.9,3.57,.54,.59),(-1.63,3.54,.36,.39),(-1.52,3.49,.12,.18)],body,n=20,sub=2)
profile('Muzzle',[(-3.32,3.39,.15,.12),(-3.04,3.4,.24,.17),(-2.77,3.45,.28,.2),(-2.52,3.48,.38,.26),(-2.23,3.51,.42,.32)],silver,sub=2)
profile('Chin',[(-3.28,3.28,.12,.06),(-3.09,3.22,.21,.12),(-2.73,3.22,.26,.16),(-2.42,3.29,.4,.26),(-2.08,3.32,.47,.32)],bone,sub=2)
ball('Nose',-3.29,0,3.425,.146,.213,.121,black)
for q in [-1,1]:
    def P(x,y,z):return (x,y*q,z)
    def stroke(points,r,m):line([P(*a) for a in points],r,m)
    f=.26 if q>0 else 0
    loft('Ear',[(*P(-2.05,.33,3.81),.2,.31),(*P(-2.03,.37,4.06),.21,.31),(*P(-1.94-f*.5,.44,4.38),.14,.2),(*P(-1.82-f,.49,4.75),.009,.012)],mane,12,2,'z')
    loft('Velvet',[(*P(-2.16,.474,3.98),.068,.14),(*P(-2.14,.51,4.15),.088,.17),(*P(-2.025-f*.5,.542,4.34),.044,.107),(*P(-1.86-f,.514,4.65),.003,.003)],ear,12,2,'z')
    for j in range(3):
        tuft(P(-2.37,.33,3.64-.135*j),P(-2.01,.57,3.56-.17*j),P(-1.58-.04*j,.6,3.53-.31*j),.116,.155,[mane,silver,bone][j])
    stroke([(-3.26,.115,3.32),(-3.16,.218,3.281),(-2.93,.255,3.263),(-2.69,.326,3.287),(-2.51,.438,3.348),(-2.36,.514,3.433)],.022,black)
    ball('Nostril',*P(-3.35,.17,3.45),.053,.032,.027,dark)
    for j in range(3):ball('Freckle',*P(-3.03+.08*j,.235+.018*j,3.37+.028*(j%2)),.014,.013,.013,mane)
    def lens(name,x,y,z,w,d,h,m):
        o=ball(name,*P(x,y,z),w,d,h,m)
        center=Vector(P(x,y,z))
        from mathutils import Matrix
        for v in o.data.vertices:
            v.co=center+Matrix.Rotation(q*.62,3,'Z')@Matrix.Rotation(-.14,3,'Y')@(v.co-center)
    lens('Lid',-2.523,.394,3.661,.176,.065,.096,black)
    lens('Iris',-2.563,.437,3.655,.105,.029,.077,eye)
    lens('Pupil',-2.591,.45,3.66,.05,.024,.069,black)
    ball('Glint',*P(-2.63,.448,3.695),.019,.019,.019,fire)
    stroke([(-2.69,.218,3.755),(-2.56,.319,3.827),(-2.39,.418,3.855),(-2.28,.434,3.799)],.039,silver)
    for j in range(8):
        t=j/7
        tuft(P(-2.17,.47,3.58-.27*t),P(-1.91,.61,3.51-.31*t),P(-1.56+.12*sin(j*2),.62,3.51-.58*t),.033,.045,[mane,body,silver,bone][j//2])
    for j in range(12):
        t=j/11
        tuft(P(-1.88+.8*t,.51,3.46-.78*t),P(-1.57+.88*t,.746,3.03-.8*t),P(-1.01+.98*t,.69,2.67-1.03*t+.1*sin(j*3)),.047,.085,[body,mane,body][j%3])
    for j in range(6):
        t=j/5
        tuft(P(-2.09+.12*t,.26,2.93-.71*t),P(-1.97+.15*t,.51,2.56-.73*t),P(-1.69+.17*t,.47,2.04-.68*t+.1*sin(j*2)),.063,.095,bone)
    for j in range(7):
        t=j/6
        tuft(P(2.55+t,.24,1.29-.7*t),P(3.12+.95*t,.38,.62+.07*t),P(3.81+.76*t,.22,.27+.63*t*t+.09*sin(j*4)),.05,.088,[dark,mane,body][j%3])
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
for i,(x,y,a,b,amount) in enumerate([(0,0,4.1,1.23,.31),(-1.57,-.415,.61,.36,.66),(-.79,.415,.58,.351,.7),(2.03,-.37,.59,.36,.73),(1.1,.37,.59,.36,.72),(-5.87,0,1.23,.68,.32),(-6.154,0,.37,.23,.65),(-5.49,.47,.39,.28,.55)]):
    h=-i*260
    off=node('VectorMath',-940,h);off.operation='SUBTRACT';off.inputs[1].default_value=(x,y,0)
    link(geom.outputs['Position'],off.inputs[0])
    scale=node('VectorMath',-745,h);scale.operation='MULTIPLY';scale.inputs[1].default_value=(1/a,1/b,0)
    link(off.outputs[0],scale.inputs[0])
    dist=node('VectorMath',-540,h);dist.operation='LENGTH';link(scale.outputs[0],dist.inputs[0])
    fall=node('MapRange',-340,h);fall.interpolation_type='SMOOTHERSTEP';fall.inputs[3].default_value=1-amount
    link(dist.outputs[1],fall.inputs[0])
    mul=node('Math',i*160,h);mul.operation='MULTIPLY';link(fall.outputs[0],mul.inputs[0]);link(prev,mul.inputs[1]);prev=mul.outputs[0]
em=node('Emission',1050,100);em.inputs[0].default_value=rgb('ded6c9')
link(prev,em.inputs[1]);link(em.outputs[0],node('OutputMaterial',1260,100).inputs[0])
def camera(name,vec,focus,width):
    d=bpy.data.cameras.new(name);d.type='ORTHO';d.ortho_scale=width
    a=bpy.data.objects.new(name,d);col.objects.link(a)
    a.location=Vector(vec)+Vector(focus);a.rotation_euler=(-Vector(vec)).to_track_quat('-Z','Y').to_euler()
    return a
side=camera('A | Profile',(0,-15,1.45),(.56,0,2.36),9.94)
hero=camera('B | Portrait',(-5,-18,2),(-1.89,0,3.27),4.96)
def render(cam,name,w,h):
    s.camera=cam;s.render.resolution_x=w;s.render.resolution_y=h
    s.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)
render(side,'profile',1920,1000)
render(hero,'portrait',1600,1080)
if final:
    for a in bpy.context.screen.areas:
        if a.type=='VIEW_3D':
            a.spaces.active.region_3d.view_perspective='CAMERA'
            a.spaces.active.overlay.show_overlays=False
            a.spaces.active.shading.color_type='MATERIAL'
    s.camera=side
    s.render.resolution_x=1920
    s.render.resolution_y=1000
    s.render.filepath='//preview.png'
    s.render.use_persistent_data=False
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'GreyWolf.blend'))


# Scale study only. Keep the original illustration layers out of the saved model.
import json
src=out.parents[1]/'godot_project/assets/character/red_riding_hood'
if final and (src/'layers_meta.json').is_file():
    group('08   |   Colour study')
    s.cycles.transparent_max_bounces=48
    s.cycles.max_bounces=48
    meta=json.loads((src/'layers_meta.json').read_text(encoding='utf-8-sig'))
    for layer in meta['layers']:
        if layer['z_index'] in (2,33,34,43,44,45):continue
        x,y,w,h=layer['rect']
        k=3.32/1208
        X=-5.87+(x-627)*k
        Z=(1242-y)*k-.015
        Y=(25-layer['z_index'])*.001
        ob=mesh(layer['name'],[(X,Y,Z),(X,Y,Z-h*k),(X+w*k,Y,Z-h*k),(X+w*k,Y,Z)],[(0,1,2,3)],black,0)
        uv=ob.data.uv_layers.new()
        for loop in ob.data.loops:uv.data[loop.index].uv=[(0,1),(0,0),(1,0),(1,1)][loop.vertex_index]
        m=bpy.data.materials.new(layer['name'])
        ob.data.materials[0]=m
        n=m.node_tree.nodes;n.clear()
        tex=node('TexImage',-500,0);tex.image=bpy.data.images.load(str(src/layer['file']))
        lit=node('Emission',-150,0);link(tex.outputs[0],lit.inputs[0])
        mix=node('MixShader',100,0);link(tex.outputs[1],mix.inputs[0])
        link(node('BsdfTransparent',-140,120).outputs[0],mix.inputs[1])
        link(lit.outputs[0],mix.inputs[2]);link(mix.outputs[0],node('OutputMaterial',340,0).inputs[0])
    study=camera('C | Colour study',(0,-15,1.15),(-1.12,0,2.34),13.22)
    render(study,'encounter',2400,1000)



