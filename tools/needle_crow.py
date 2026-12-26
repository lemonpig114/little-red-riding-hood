"""Blender 5.2 background build: blender -b -t 6 --python-exit-code 7 -P tools/needle_crow.py -- [proof]"""
from pathlib import Path
from math import sin, cos, pi, sqrt, exp, radians
from mathutils import Vector as V, Quaternion
import bpy, sys, random

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT/'art/enemies/needle_crow'
proof = 'proof' in sys.argv
if proof:
    OUT=ROOT/'exports/valley/needle_crow_proof'
OUT.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
rng = random.Random(731)
sc.render.engine = 'CYCLES'
sc.cycles.samples = 4 if proof else 9
sc.cycles.max_bounces = 3
sc.cycles.use_denoising = True
sc.render.resolution_percentage = 100
sc.render.image_settings.file_format = 'PNG'
sc.view_settings.view_transform = 'AgX'
sc.view_settings.look = 'AgX - Medium High Contrast'
sc.world = bpy.data.worlds.new('Morning haze')
if bpy.app.version < (5, 0, 0):sc.world.use_nodes=True
bg=sc.world.node_tree.nodes.get('Background')
bg.inputs[0].default_value=(.74,.78,.93,1)
bg.inputs[1].default_value=.46

def group(name):
    c=bpy.data.collections.new(name)
    sc.collection.children.link(c)
    return c
bird=group('01    Needle crow')
wings=group('02    Flight feathers')
gear=group('03    Steel quill')
stage=group('04    Portrait studio')

def mat(name,c,rough=.56,spec=.24,metal=0,texture=0):
    m=bpy.data.materials.new(name)
    if bpy.app.version < (5, 0, 0):m.use_nodes=True
    m.diffuse_color=(*c,1)
    nt=m.node_tree
    bs=nt.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=(*c,1)
    bs.inputs['Roughness'].default_value=rough
    bs.inputs['Specular IOR Level'].default_value=spec
    bs.inputs['Metallic'].default_value=metal
    if texture:
        noise=nt.nodes.new('ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value=texture
        noise.inputs['Detail'].default_value=3
        noise.location=(-620,50)
        ramp=nt.nodes.new('ShaderNodeValToRGB')
        ramp.location=(-370,50)
        for el,k in zip(ramp.color_ramp.elements,(.42,1.58)):
            el.color=(*(v*k for v in c),1)
        nt.links.new(noise.outputs[0],ramp.inputs[0])
        nt.links.new(ramp.outputs[0],bs.inputs['Base Color'])
        bump=nt.nodes.new('ShaderNodeBump')
        bump.inputs['Strength'].default_value=.13
        bump.inputs['Distance'].default_value=.0017
        bump.location=(-260,-300)
        nt.links.new(noise.outputs[0],bump.inputs['Height'])
        nt.links.new(bump.outputs[0],bs.inputs['Normal'])
    return m
coat=mat('Soot | breast',(.024,.021,.032),.72,.17,0,36)
down=mat('Velvet | throat',(.014,.012,.020),.74,.15,0,52)
ink=mat('Ink | cleft',(.003,.002,.004),.77,.08)
bill=mat('Horn | upper',(.028,.026,.037),.44,.26,0,56)
claw=mat('Horn | claw',(.013,.011,.018),.34,.32)
tarsus=mat('Ash | scales',(.045,.033,.035),.59,.19,0,48)
iris=mat('Smoked amber',(.13,.053,.014),.23,.38)
pupil=mat('Obsidian',(.004,.002,.003),.14,.45)
light=mat('Skylight',(.94,.86,.68),.22)
steel=mat('Tempered silver',(.42,.47,.53),.23,.4,.84)
shaft=mat('Satin | rachis',(.054,.049,.069),.47,.19)
feathers=[mat('Remex %02d'%i,r,.54,.24,0,46) for i,r in enumerate([
    (.026,.023,.039),(.038,.033,.052),(.021,.021,.036),(.039,.037,.058),
    (.03,.029,.053),(.045,.038,.053),(.041,.043,.066)])]

# Vane space is attached to each feather, independent of folding and wing pitch.
# Bands run from the central shaft towards each tip. Gradients shade the root
# and fringe without painting a uniform hard outline around every covert.
def vane_material(m):
    import numpy as np
    y,x=np.mgrid[0:768,0:256]
    t=(y+.5)/768
    v=2*(x+.5)/256-1
    a=abs(v)
    fibres=t-(.197+.06*t)*a-.062*a*a+.005*np.sin(27*t+3*v)+.0018*np.cos(x*.68+y*.12)
    rand=np.random.default_rng(9307)
    streaks=sum(np.interp((fibres+.26)*n,np.arange(2*n),rand.normal(size=2*n))*gain
                for n,gain in [(41,.028),(167,.085),(305,.097)])
    gloss=np.exp(-((t-.74-.125*v)/.205)**2)
    value=(.406+.37*t+.364*gloss+streaks+.046*(v<0))*(1-.41*a**4)
    value+=.28*np.exp(-(v/.018)**2)*(1-.63*t)
    rgba=np.ones((768,256,4),dtype='f')
    rgba[:,:,:3]=value[:,:,None]*m.diffuse_color[:3]
    rgba[:,:,2]*=1+.14*gloss
    tex=bpy.data.images.new(m.name+' | barb field',256,768,float_buffer=True)
    tex.colorspace_settings.name='Non-Color'
    tex.pixels.foreach_set(rgba.ravel())
    tex.pack()
    tree=m.node_tree
    node=tree.nodes.new('ShaderNodeTexImage')
    node.location=(-550,40)
    node.image=tex
    node.extension='EXTEND'
    bs=tree.nodes.get('Principled BSDF')
    tree.links.new(node.outputs[0],bs.inputs['Base Color'])
    bump=tree.nodes.new('ShaderNodeBump')
    bump.location=(-245,-275)
    bump.inputs['Strength'].default_value=.18
    bump.inputs['Distance'].default_value=.007
    tree.links.new(node.outputs[0],bump.inputs['Height'])
    tree.links.new(bump.outputs[0],bs.inputs['Normal'])
    return m
palette=[vane_material(mat('Silk %d'%i,r,.68,.14)) for i,r in enumerate(
    [(.026,.023,.032),(.037,.031,.044),(.031,.028,.037),(.040,.035,.045)])]

def mesh(name,vs,fs,ms,ids=None,c=bird):
    me=bpy.data.meshes.new(name)
    me.from_pydata(vs,[],fs)
    for m in ms:me.materials.append(m)
    if ids is not None:me.polygons.foreach_set('material_index',ids)
    me.polygons.foreach_set('use_smooth',[True]*len(fs))
    if me.validate(verbose=True):raise ValueError(name)
    ob=bpy.data.objects.new(name,me)
    c.objects.link(ob)
    return ob

bind={}
def rigid(ob,bone):
    bind[ob]=bone
    return ob

def rings(name,rows,m,bone=None,c=bird):
    n=len(rows[0])
    vs=[p for row in rows for p in row]
    fs=[(i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j)
        for i in range(len(rows)-1) for j in range(n)]
    fs+=[tuple(reversed(range(n))),tuple(range(len(vs)-n,len(vs)))]
    ob=mesh(name,vs,fs,[m],c=c)
    if bone:rigid(ob,bone)
    return ob

def curve(name,pts,rr,m,bone,n=10,c=bird):
    rows=[]
    pts=list(map(V,pts))
    a=V((0,1,0))
    for i,(p,r) in enumerate(zip(pts,rr)):
        d=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
        if abs(a.dot(d))>.998:a=V((1,0,0))
        b=d.cross(a).normalized()
        a=b.cross(d)
        rows.append([p+(cos(j*2*pi/n)*a+sin(j*2*pi/n)*b)*r for j in range(n)])
    return rings(name,rows,m,bone,c)
def ball(name,p,s,m,bone):
    rows=[]
    for i in range(21):
        t=(i/20-.5)*(pi-.002)
        rows.append([V(p)+V((s[0]*cos(t)*cos(j*pi/16),s[1]*cos(t)*sin(j*pi/16),s[2]*sin(t))) for j in range(32)])
    return rigid(rings(name,rows,m),bone)

# One continuous skin from forehead down to rump. Each station gives x, dorsal
# height, ventral height and half breadth. Catmull-Rom interpolation in 3D.
stations=[
(-.552,.808,.79,.016),(-.53,.883,.755,.085),(-.464,.958,.704,.143),
(-.382,.997,.614,.173),(-.299,.994,.48,.186),(-.223,.963,.396,.196),
(-.14,.912,.338,.212),(-.045,.878,.308,.218),(.062,.826,.305,.205),
(.162,.77,.333,.188),(.28,.697,.387,.148),(.388,.611,.425,.108),
(.46,.528,.457,.058),(.492,.484,.472,.012)]
def station(t):
    k=min(int(t),len(stations)-2)
    u=t-k
    a,b,c,d=[V(stations[max(0,min(k+i,len(stations)-1))]) for i in (-1,0,1,2)]
    return b+.5*u*((c-a)+u*((2*a-5*b+4*c-d)+u*(-a+3*b-3*c+d)))
def skin(t,phi):
    x,top,bot,w=station(t)
    return V((x,w*cos(phi),((top+bot)+(top-bot)*sin(phi))*.5))
body=rings('Mantle | continuous skin',[[skin(i/8,j*2*pi/80) for j in range(80)] for i in range(105)],coat)
bind[body]='soft'

# Fine overlapping tapered strands follow the mantle. Raised ends break the
# neck silhouette, with longer throat hackles running down from the lower jaw.
vs=[];fs=[];ids=[]
for i in range(14600):
    t=rng.uniform(.35,11.6)
    a=rng.uniform(0,2*pi)
    p=skin(t,a)
    if t>6 and abs(cos(a))>.5 and t<8.2:continue
    tangent=(skin(t+.05,a)-p).normalized()
    across=(skin(t,a+.04)-p).normalized()
    normal=across.cross(tangent).normalized()
    l=rng.uniform(.022,.063)*(1.35 if sin(a)<-.48 else 1)
    w=rng.uniform(.0006,.003)
    drift=tangent*l+across*rng.uniform(-.005,.005)
    start=p+normal*.0005
    k=len(vs)
    vs.extend([start-across*w,start+across*w,start+drift*.55+normal*.002,start+drift+normal*rng.uniform(.001,.007)])
    fs.extend([(k,k+1,k+2),(k+2,k+1,k+3),(k,k+2,k+3)])
    ids.extend([rng.choice([0,0,0,1,2,3])]*3)
bind[mesh('Contours | soft mantle',vs,fs,[coat,down,feathers[1],feathers[4]],ids)]='soft'
for i in range(23):
    y=rng.uniform(-.113,.113)
    x=-.454+abs(y)*.35+rng.uniform(-.012,.035)
    z=.714+abs(y)*.5
    l=rng.uniform(.132,.213)*(1-abs(y)*2)
    curve('Hackle %02d'%i,[(x,y,z),(x+.018,y,z-.063),(x+.045,y*1.08,z-l*.77),(x+.058,y*1.1,z-l)],[.031,.021,.009,.0005],rng.choice([down,coat,feathers[0]]),'head')
# Curved paired mandibles and dark cutting seam.
for sign,material,title in [(1,bill,'Culmen'),(-1,claw,'Mandible')]:
    rows=[]
    for i in range(31):
        u=i/30
        x=-.782+.304*u
        seam=.642+.225*u-.078*u*u
        h=(.002+.079*u**.72+.028*sin(pi*u))*(1 if sign==1 else .49)
        w=.001+.088*u**.83
        rows.append([(x,w*cos(a*pi/20),seam+sign*(.001+h*sin(a*pi/20)**1.32)) for a in range(21)][::sign])
    rings(title,rows,material,'head' if sign==1 else 'jaw')
for side in (-1,1):
    s=side
    ball('Naris',(-.581,.038*s,.806),(.016,.009,.0065),ink,'head')
    x,z=-.432,.841
    for name,y,r,m in [('Orbital rim',.145,.041,down),('Limbus',.151,.035,claw),('Iris',.159,.029,iris),('Pupil',.164,.024,pupil)]:
        ball(name,(x,s*y,z),(r,.017 if name!='Pupil' else .015,r),m,'head')
    ball('Catchlight',(x-.009,s*.178,z+.011),(.0052,.0035,.0052),light,'head')
    ball('Reflex',(x+.011,s*.176,z-.009),(.0021,.002,.0021),iris,'head')
    curve('Brow',[(-.49,.122*s,.858),(-.445,.15*s,.879),(-.392,.168*s,.883),(-.332,.176*s,.884)],[.008,.011,.008,.0004],coat,'head')

# Cambered vanes with center rachis, two unequal webs and small edge notches.
# A paired layout defines each feather in both rest and spread coordinates.
def fan(name,s,bone,layout,tail=False):
    vs=[];fs=[];ids=[];spread=[];uv=[]
    cuts=random.Random(109)
    for a,b,w,A,B,W,layer in layout:
        color=rng.choice([0,1,2]) if layer<2 else rng.choice([1,2,3])
        notch=cuts.randint(12,17)
        trim=.93+.065*sin(117.3*b[0]+77.4*b[2])
        for j in range(21):
            t=j/20
            f=max(.007,(sin(pi*t**1.19))**(.65 if layer==0 else .43))
            if layer==0:f*=1.31-.86*t
            for col,v in enumerate([-1,-.67,-.28,-.023,0,.023,.28,.67,1]):
                u=f*v*(.79 if v<0 else 1.)*(.72 if j==notch and col==8 else .9 if j==notch+2 and col==0 else 1.)
                relief=(1-abs(v)**1.5)*.125+(.038 if col==4 else 0.)
                def point(start,end,r,flat):
                    st=V(start); delta=V(end)-st
                    up=V((0,0,1)) if flat else V((0,1,0))
                    width=up.cross(delta).normalized()
                    if tail and abs(end[1])<=.121:
                        width=V((0,.42,-1.38*end[1]/.12)).normalized()
                    p=st+delta*t*(trim if abs(layer)>=2 else 1)+r*width*(u-.36*sin(pi*t))
                    p+=up*(r*(relief*f+.21*sin(pi*t)))
                    if not flat:
                        # Folded coverts follow the convexity of the breast.
                        p.y+=.052*sin(pi*t)*(1-.3*layer/4)
                        if layer<0:
                            p.y=.127+.023*t
                        if layer>=2:
                            p.y=.085+.174*sqrt(max(.008,1-((p.x-.093)/.45)**2-((p.z-.623+.32*p.x)/.233)**2))+.005*(layer-2)+.014*t+.013*f*relief-.027*(1-t)**2+.007*f*(1-v*v)
                    elif not tail:
                        # Curved airfoil and a swept, recurved hand.
                        p.y*=1.0323
                        p.z+=.16*max(0,p.y-1.08)**2
                        p.x+=.041*(max(0,p.y-.98)/.72)**2
                        if layer>=2:
                            p.z=.689+.066*sqrt(max(.01,1-((p.x+.061)/.325)**2-((p.y-.526)/.688)**2))+.017*t+.004*(layer-2)+.005*f*relief
                        elif layer==1:
                            p.z-=.036*t
                        elif layer<0:
                            p.z=.681-.072*sqrt(max(.01,1-((p.x+.081)/.305)**2-((p.y-.535)/.675)**2))-.012*t+.005*layer-.008*relief
                        if layer>=2:
                            p.z+=.008*f*(1-v*v)
                        if layer==1 and p.y<.43:
                            p.x-=.16*max(0,(.43-p.y)/.31)*t
                    if flat and not tail:
                        p.y=.153+(p.y-.153)*1.1851
                        # Flex the wrist away from the face; the distal primaries
                        # continue forward on their own arc.
                        span=max(0,p.y-.153)/1.89
                        p.x+=.123*sin(pi*span)-.056*span**3
                        p.x=-.086+(p.x+.086)*1.16
                    p.y*=s
                    return p
                uv.append((.5+.492*v*f,.015+.967*t))
                vs.append(point(a,b,w,tail))
                spread.append(point(A,B,W,True))
                if col and j:
                    k=len(vs)-1
                    fs.append((k-10,k-9,k,k-1)[::s])
                    ids.append(color)
    ob=rigid(mesh(name,vs,fs,palette,ids,wings),bone)
    coords=ob.data.uv_layers.new(name='Vane')
    coords.data.foreach_set('uv',[a for face in fs for i in face for a in uv[i]])
    ob.shape_key_add(name='Basis')
    key=ob.shape_key_add(name='Fan')
    for p,co in zip(key.data,spread):p.co=co
    return ob

tails=[]
for j in range(12):
    q=(j-5.5)/5.5
    tails.append(((.215,q*.07,.516-abs(q)*.045),(.852-q*q*.049,.12*q,.212-.116*q*q),.055,
                  (.215,q*.07,.516-abs(q)*.045),(.864-q*q*.133,.294*q,.177-.052*q*q),.062,1))
fan('Rectrices | 12',1,'tail',tails,True)
for side,s in [('L',-1),('R',1)]:
    wing=side+'_wing'
    layout=[]
    for i in range(10):
        q=i/9
        layout.append(((.097-q*.149,.126+.036*q,.674-.112*q),(.734-.203*q+.022*sin(4.8*q),.073+.049*q,.369-.137*q),
                      .063,(-.21+.19*q,.685-.065*q,.714-.028*q),
                      (-.354+.93*q,1.612-.60*q**2+.063*sin(pi*q)+.026*sin(1.6*pi*q)-.038*cos(4*pi*q)+.027*sin(4.5*i),.688-.058*q),.125,0))
    for i in range(11):
        q=i/10
        layout.append(((-.155+.235*q,.173-.059*q,.626+.155*q),(.305+.297*q,.159-.058*q,.302+.116*q),
                      .074,(-.105+.085*q,.16+.55*q,.686+.018*q),
                      (.435+.105*q+.055*sin(pi*q),.188+.828*q,.567+.057*q),.101,1))
    for layer,n in [(2,11),(3,12),(4,12),(5,10)]:
        for j in range(n):
            q=j/(n-1)
            k=layer-2
            x=-.163+.218*q-.018*k+.014*sin(4*q+k)
            z=.631+.139*q+.013*k
            end_x=x+.354-.066*k+.074*q+.012*sin(j*3+k)
            end_z=z-.225+.046*k+.036*q+.012*cos(j*3+k)
            layout.append(((x,.176-.075*q+.004*k,z),(end_x,.227-.092*q+.006*k,end_z),
                         .053-k*.003,(-.197-.042*k,.136+.646*q,.724+.023*k),
                        (.295-.118*k-.146*q+.036*sin(2.7*j+k),.268+.889*q-.067*k+.021*sin(j*2),.71+.022*k-.05*(1-q)),.094,layer))
    for layer in range(3):
        for j in range(13):
            q=j/12
            layout.append(((-.13+.19*q,.126,.604+.12*q),(.21+.17*q,.132,.445+.132*q),
                           .045,(-.205-.037*layer,.153+.685*q,.635),
                           (.26-.131*layer-.077*q,.205+.84*q-.057*layer+.012*cos(j),.62),.081,-1-layer))
    fan(side+' | primaries, secondaries, coverts',s,wing,layout)
    # Rounded leading edge with an opening shape that follows the coverts.
    rows=[];open_rows=[]
    for j in range(31):
        u=j/30
        f=max(.012,sin(pi*u)**.52)
        rows.append([(-.247+.724*u,s*(.156-.047*u+.064*f*cos(a*pi/16)),
                      .652-.201*u+.122*f*sin(a*pi/16)) for a in range(32)][::s])
        open_rows.append([(-.072-.061*u+.151*f*cos(a*pi/16),s*(.095+.961*u),
                          .679+.01*u+.051*f*sin(a*pi/16)) for a in range(32)][::-s])
    shoulder=rings(side+' | patagium',rows,feathers[2],wing,wings)
    shoulder.shape_key_add(name='Basis')
    key=shoulder.shape_key_add(name='Fan')
    for p,co in zip(key.data,[v for row in open_rows for v in row]):p.co=co
    # Scaled tarsometatarsus and three forward digits with opposing hallux.
    leg=side+'_leg'
    foot=side+'_foot'
    x=-.044*s
    y=.111*s
    curve(side+' | thigh',[(x-.015,y,.42),(x+.06,y,.313),(x+.106,y,.24)],[.068,.042,.025],coat,leg,18)
    # Taper the ankle cuff into the tarsus, adding a fringe of down.
    for j in range(24):
        a=2*pi*j/24
        off=V((.74*cos(a),sin(a),.54*cos(a)))
        start=V((x+.039,y,.34))+off*.046
        mid=V((x+.077,y,.284))+off*.044
        tip=V((x+.11,y,.229+.012*sin(j*3)))+off*.029
        curve(side+' | breeches',[start,mid,tip],[.014,.011,.0003],(coat,down,feathers[0])[j%3],leg,6)
    ankle=V((x+.105,y,.262))
    base=V((x-.069,y,.039))
    curve(side+' | tarsus',[ankle,ankle.lerp(base,.17),ankle.lerp(base,.73),base],[.027,.02,.016,.019],tarsus,leg)
    for i in range(12):
        a=ankle.lerp(base,.27+i*.058)
        b=ankle.lerp(base,.31+i*.058)
        r=.019-.00018*i
        curve('Scute',[a,b],[r*.93,r],bill,leg)
    for i in [-1,0,1,2]:
        dx=.098 if i==2 else -.158+.029*abs(i)
        dy=.026*s if i==2 else i*.065
        tip=V((base.x+dx,y+dy,.023))
        p=[base,base.lerp(tip,.37)+V((0,0,-.012)),base.lerp(tip,.74)+V((0,0,-.008)),tip]
        curve('Digit',p,[.015,.014,.012,.009],tarsus,foot)
        d=(tip-base).normalized()
        curve('Talon',[tip,tip+d*.018+V((0,0,.002)),tip+d*.032+V((0,0,-.004)),tip+d*.04+V((0,0,-.017))],[.0095,.008,.0045,.00045],claw,foot)
spike=curve('Quill | removable steel spine',[(-.68,.049,.752),(-.708,.032,.731),(-.759,0,.692),(-.971,-.128,.528),(-1.114,-.215,.415)],[.006,.012,.011,.006,.0001],steel,'head',18,gear)
# Corrections keep the quill seated at the beak cleft, even with a pitched head.
for v in spike.data.vertices:v.co.z-=.036

# Rig only after topology validation. The mantle has one continuous neck blend.
arm=bpy.data.armatures.new('Needle crow')
rig=bpy.data.objects.new('ARM_NeedleCrow',arm)
bird.objects.link(rig)
bpy.context.view_layer.objects.active=rig
rig.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
def bone(name,a,b,parent=None):
    eb=arm.edit_bones.new(name)
    eb.head=a;eb.tail=b
    if parent:eb.parent=arm.edit_bones[parent]
bone('root',(0,0,0),(0,0,.25))
bone('spine',(0,0,.54),(-.215,0,.76),'root')
bone('head',(-.235,0,.746),(-.51,0,.804),'spine')
bone('jaw',(-.48,0,.79),(-.78,0,.642),'head')
bone('tail',(.22,0,.51),(.79,0,.18),'spine')
for side,s in [('L',-1),('R',1)]:
    bone(side+'_wing',(-.086,.153*s,.689),(-.14,.85*s,.7),'spine')
    x=-.044*s
    bone(side+'_leg',(x,.111*s,.357),(x-.069,.111*s,.039),'spine')
    bone(side+'_foot',(x-.069,.111*s,.039),(x-.244,.111*s,.02),side+'_leg')
bpy.ops.object.mode_set(mode='OBJECT')
arm.display_type='STICK'
for ob,bn in bind.items():
    if bn=='soft':
        head=ob.vertex_groups.new(name='head')
        chest=ob.vertex_groups.new(name='spine')
        for p in ob.data.vertices:
            w=min(1,max(0,(-p.co.x+.44*(p.co.z-.74)-.105)/.243))
            w=w*w*(3-2*w)
            if w>0:head.add([p.index],w,'REPLACE')
            if w<1:chest.add([p.index],1-w,'REPLACE')
    else:
        ob.vertex_groups.new(name=bn).add(range(len(ob.data.vertices)),1.,'REPLACE')
    mod=ob.modifiers.new('Skeleton','ARMATURE')
    mod.object=rig
    ob.parent=rig

def rotate(b,axis,deg):
    p=rig.pose.bones[b]
    p.rotation_mode='QUATERNION'
    p.rotation_quaternion=Quaternion(p.bone.matrix_local.to_3x3().inverted()@V(axis),radians(deg))
    p.keyframe_insert('rotation_quaternion')
def pose(frame,title,opening,flap,pitch,needle):
    sc.frame_set(frame)
    sc.timeline_markers.new(title,frame=frame)
    rotate('spine',(0,1,0),pitch)
    rotate('head',(0,1,0),-pitch*.62+(3 if not opening else -4))
    rotate('jaw',(0,1,0),-4 if needle else 0)
    rotate('tail',(0,1,0),-7*opening)
    for side,s in [('L',-1),('R',1)]:
        wing=rig.pose.bones[side+'_wing']
        local=wing.bone.matrix_local.to_3x3().to_quaternion()
        twist=0 if frame in (1,15) else (-14 if frame==45 else (37 if frame==25 else -3))
        # A pitched stroke plane carries both wrists toward the target.
        sweep=37 if frame==35 else (14 if frame==25 else 0)
        q=Quaternion((0,1,0),radians(-pitch*.88+sweep)) @ Quaternion((1,0,0),radians(s*flap)) @ Quaternion((0,1,0),radians(twist))
        wing.rotation_quaternion=local.inverted() @ q @ local
        wing.keyframe_insert('rotation_quaternion')
        rotate(side+'_leg',(0,1,0),-67*opening)
        rotate(side+'_foot',(0,1,0),-41*opening)
    for ob in wings.objects:
        if ob.data.shape_keys:
            k=ob.data.shape_keys.key_blocks['Fan']
            k.value=opening
            k.keyframe_insert('value')
    spike.hide_render=not needle
    spike.hide_viewport=not needle
    spike.keyframe_insert('hide_render')
    spike.keyframe_insert('hide_viewport')
pose(1,'Perch',0,0,0,False)
pose(15,'Measure span',1,0,-19,False)
pose(25,'Lift',1,50,-12,False)
pose(35,'Cast',1,-57,-26,False)
pose(45,'Steel',1,40,-24,True)
sc.frame_start=1
sc.frame_end=45
rig.animation_data.action.name='Needle crow | pose studies'

def aim(o,target):
    o.rotation_euler=(V(target)-o.location).to_track_quat('-Z','Y').to_euler()
def area(name,p,power,size,color):
    l=bpy.data.lights.new(name,'AREA')
    l.energy=power;l.shape='DISK';l.size=size;l.color=color
    o=bpy.data.objects.new(name,l);stage.objects.link(o)
    o.location=p;aim(o,(0,0,.53))
area('Window',(-2,-2.6,3.6),193,3.0,(1,.88,.79))
area('Honey edge',(-.4,2.2,2.5),300,1.65,(1,.7,.38))
area('Feather rim',(-2.3,1.05,1.43),125,1.12,(1,.76,.49))
area('Sky bounce',(1.9,-1.1,2),99,2,(.65,.75,1))
paper=mat('Ivory',(.83,.701,.523),.95,.07,0,180)
floor=mesh('Paper',[(-200,-200,0),(200,-200,0),(200,200,0),(-200,200,0)],[(0,1,2,3)],[paper],c=stage)
cam=bpy.data.objects.new('Portrait',bpy.data.cameras.new('Portrait'))
stage.objects.link(cam)
cam.data.type='ORTHO'
sc.camera=cam
def camera(f):
    sc.frame_set(f)
    if f==1:
        target=(.045,0,.501)
        cam.location=(-1.75,-8,1.75)
        w,h,span=1320,920,1.97
    elif f==15:
        target=(0,0,.54)
        cam.location=(-4,-.04,8)
        w,h,span=1640,950,4.62
    elif f==45:
        target=(-.08,0,.901)
        cam.location=(-3.4,-7,3.18)
        w,h,span=1420,990,4.55
    else:
        target=(0,0,.882 if f==25 else .035)
        cam.location=(-8,-.49,.64)
        w,h,span=1220,940,4.18
    aim(cam,target)
    cam.data.ortho_scale=span
    sc.render.resolution_x=w;sc.render.resolution_y=h
    sc.render.resolution_percentage=64 if proof else 100
    floor.location.z=0 if f==1 else -2
    sc.render.filepath=str(OUT/('%02d.png'%f))

# Check evaluated deformations including both wing extremes.
def bounds(frame,objects,axis):
    sc.frame_set(frame)
    bpy.context.view_layer.update()
    graph=bpy.context.evaluated_depsgraph_get()
    vs=[p.co[axis] for ob in objects for p in ob.evaluated_get(graph).data.vertices]
    return min(vs),max(vs)
lo,hi=bounds(1,list(bind),2)
left,right=bounds(15,list(wings.objects),1)
print('STANDING',lo,hi,'SPAN',left,right,'RATIO', (right-left)/(hi-lo),flush=True)
for f in (25,35):
    print('EXTREME',f,flush=True)
    halves=[bounds(f,[ob for ob in wings.objects if ob.name.startswith(prefix)],2) for prefix in ('L ','R ')]
    assert max(abs(x-y) for x,y in zip(*halves))<.0001, halves
assert abs(left+right)<.001 and abs((right-left)/(hi-lo)-1.8/.45)<.002
# Each pose has its own inspection camera; timeline markers switch viewpoints.
main_camera=cam
for marker in sc.timeline_markers:
    f=marker.frame
    if f!=1:
        cam=bpy.data.objects.new(marker.name,bpy.data.cameras.new(marker.name))
        stage.objects.link(cam)
        cam.data.type='ORTHO'
    camera(f)
    marker.camera=cam
    floor.keyframe_insert('location')
cam=main_camera
camera(1)
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            v=area.spaces.active
            v.region_3d.view_perspective='CAMERA'
            v.overlay.show_overlays=False
            v.shading.color_type='MATERIAL'
            v.shading.light='STUDIO'
            v.shading.show_cavity=True
            v.shading.cavity_type='WORLD'
if 'attack' in sys.argv:
    sc.timeline_markers.clear()
    sc.frame_set(35)
    sc.camera=main_camera
    floor.animation_data_clear()
    floor.location=(0,4,0)
    floor.rotation_euler.x=pi/2
    main_camera.location=V((-.17,0,.08))+V((-1.35,-10,.56))
    aim(main_camera,(-.17,0,.08))
    main_camera.data.ortho_scale=3.33
    sc.render.resolution_x=1050
    sc.render.resolution_y=740
    sc.render.resolution_percentage=100
    sc.render.filepath=str(OUT/'attack.png')
    bpy.ops.render.render(write_still=True)
    sys.exit(0)
if not proof:
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'NeedleCrow.blend'),compress=True)
for f in [1,45,25,35,15]:
    cam=next(m.camera for m in sc.timeline_markers if m.frame==f)
    camera(f)
    sc.camera=cam
    bpy.ops.render.render(write_still=True)

