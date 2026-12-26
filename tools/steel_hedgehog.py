"""Steel hedgehog. Blender 5.2 / Cycles. Run from project root, see art/enemies/steel_hedgehog."""
from math import pi,cos,sin,sqrt,exp,atan2,radians
from pathlib import Path
import sys, bpy, math, random
import numpy as np
from mathutils import Vector as V, Matrix as M, Quaternion as Q
ROOT=Path(__file__).resolve().parents[1]
arg=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
proof='proof' in arg
OUT=ROOT/('exports/valley/hedgehog_studies' if proof else 'art/enemies/steel_hedgehog')
OUT.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
sc=bpy.context.scene
sc.render.engine='CYCLES'
sc.cycles.samples=4 if proof else 13
sc.cycles.max_bounces=4
sc.cycles.use_denoising=True
sc.render.fps=24
sc.render.image_settings.file_format='PNG'
sc.render.resolution_percentage=100
sc.view_settings.view_transform='AgX'
sc.view_settings.look='AgX - Medium High Contrast'
sc.world=bpy.data.worlds.new("Linen | studio")
sc.world.node_tree.nodes['Background'].inputs[0].default_value=(.61,.695,.94,1)
sc.world.node_tree.nodes['Background'].inputs[1].default_value=.31
seed=random.Random(644)
R=seed.uniform
rng=np.random.default_rng(721)
def group(name):
    c=bpy.data.collections.new(name)
    sc.collection.children.link(c)
    return c
skin=group('01   Hazelnut   /   coat')
face=group('02   Mask   /   senses')
feet=group('03   Paws   /   toes')
blade=group('04   Blue steel   /   mantle')
rigs=group('05   Skeleton   /   sockets')
stage=group('06   Ivory   /   studio')
def mat(name,c,rough=.52,spec=.24,metal=0,paint=False,bump=0):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*c,1)
    nt=m.node_tree
    bs=nt.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=(*c,1)
    bs.inputs['Roughness'].default_value=rough
    bs.inputs['Specular IOR Level'].default_value=spec
    bs.inputs['Metallic'].default_value=metal
    if paint:
        vc=nt.nodes.new('ShaderNodeVertexColor')
        vc.layer_name='Pigment'
        vc.location=(-400,300)
        nt.links.new(vc.outputs[0],bs.inputs['Base Color'])
    if bump:
        tex=nt.nodes.new('ShaderNodeTexNoise')
        tex.location=(-650,-210)
        tex.inputs['Scale'].default_value=bump
        tex.inputs['Detail'].default_value=3
        bumpn=nt.nodes.new('ShaderNodeBump')
        bumpn.location=(-305,-150)
        bumpn.inputs['Strength'].default_value=.21
        bumpn.inputs['Distance'].default_value=.0013
        nt.links.new(tex.outputs[0],bumpn.inputs['Height'])
        nt.links.new(bumpn.outputs[0],bs.inputs['Normal'])
    return m
fur=mat('Ochre  /  fine guard hair',(.285,.144,.058),.67,.16,paint=True)
fur.node_tree.nodes['Principled BSDF'].inputs['Sheen Weight'].default_value=.09
ear=mat('Cupped velvet',(.129,.057,.039),.60,.23,paint=True,bump=88)
nose=mat('Wet charcoal',(.021,.013,.012),.29,.37,bump=59)
ink=mat('Eyelids',(.023,.009,.007),.41,.24)
void=mat('Nose recess',(.002,.001,.001),.85,.11)
lip=mat('Lip',(.04,.013,.011))
tongue=mat('Tongue',(.34,.067,.077))
enamel=mat('Enamel',(.83,.67,.41),.32)
horn=mat('Burnished claw',(.092,.049,.032),.37,.32,bump=29)
whisk=mat('Whisker',(.085,.043,.019),.54,.119)
wisp=mat('Fair whisker',(.244,.125,.056),.56,.165)
eye=mat('Iris   /   chestnut',(.021,.013,.008),.187,.296,paint=True)
glint=mat('Window pin',(.97,.886,.75),.13,.5)
glint.node_tree.nodes['Principled BSDF'].inputs['Emission Color'].default_value=(1,.95,.85,1)
glint.node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value=1.2
steel=mat('Tempered steel   /   polished edge',(.174,.212,.258),.257,.38,.86,True)
steel.node_tree.nodes['Principled BSDF'].inputs['Coat Weight'].default_value=.043
rootmat=mat('Deep quill bed',(.04,.017,.013),.78,.12,paint=True)
def pigment(o,c):
    c=np.asarray(c)
    assert len(c)==len(o.data.vertices)
    attr=o.data.color_attributes.new(name='Pigment',type='FLOAT_COLOR',domain='POINT')
    attr.data.foreach_set('color',np.column_stack((c,np.ones(len(c)))).astype('f').ravel())
    o.data.color_attributes.active_color=attr
def link(name,d,g):
    o=bpy.data.objects.new(name,d)
    g.objects.link(o)
    return o
binding=[]
def obj(name,vs,fs,m,g=face,bone='head',cols=None):
    me=bpy.data.meshes.new(name)
    if isinstance(fs,np.ndarray):
        n,k=fs.shape
        me.vertices.add(len(vs))
        me.vertices.foreach_set('co',np.asarray(vs,'f').ravel())
        me.loops.add(n*k)
        me.loops.foreach_set('vertex_index',fs.astype('i').ravel())
        me.polygons.add(n)
        me.polygons.foreach_set('loop_start',np.arange(0,n*k,k,dtype='i'))
    else:me.from_pydata(vs,[],fs)
    me.update()
    me.polygons.foreach_set('use_smooth',np.ones(len(me.polygons),dtype=bool))
    o=link(name,me,g)
    me.materials.append(m)
    if cols is not None:pigment(o,cols)
    if bone:binding.append((o,bone))
    return o
def grid(n,k,reverse=False,close=False):
    fs=[]
    for j in range(n-1):
        for i in range(k):
            a=j*k+i;b=j*k+(i+1)%k
            f=(a,a+k,b+k,b)
            fs.append(f[::-1] if reverse else f)
    if close:
        fs.append(tuple(range(k)) if not reverse else tuple(reversed(range(k))))
        fs.append(tuple(range(n*k-1,n*k-k-1,-1)) if not reverse else tuple(range(n*k-k,n*k)))
    return fs
def oval(name,center,r,m,g=face,bone='head',ang=0,k=32,n=18):
    ca,sa=cos(ang),sin(ang)
    vs=[]
    for j in range(n):
        t=pi*((j+.001)/(n-1+.002)-.5)
        for i in range(k):
            a=2*pi*i/k
            x,y,z=r[0]*sin(t),r[1]*cos(t)*sin(a),r[2]*cos(t)*cos(a)
            vs.append(V(center)+V((ca*x-sa*z,y,sa*x+ca*z)))
    return obj(name,vs,grid(n,k,close=True),m,g,bone)
def interp(tab,t):
    i=min(int(t),len(tab)-2);u=t-i
    a,b,c,d=[np.array(tab[min(max(j,0),len(tab)-1)]) for j in range(i-1,i+3)]
    return b+.5*u*(c-a+u*(2*a-5*b+4*c-d+u*(-a+3*b-3*c+d)))
def tube(name,path,rad,m,bone='head',g=face,k=10,steps=4):
    points=[[*v,r] for v,r in zip(path,rad)]
    n=(len(path)-1)*steps+1
    rings=[interp(points,j/steps) for j in range(n)]
    vs=[]
    for j,p in enumerate(rings):
        d=V(rings[min(n-1,j+1)][:3]-rings[max(0,j-1)][:3]).normalized()
        a=d.orthogonal().normalized() if j==0 else (a-d*a.dot(d)).normalized()
        b=a.cross(d)
        for i in range(k):
            t=i*2*pi/k
            vs.append(V(p[:3])+(cos(t)*a+sin(t)*b)*max(.00008,p[3]))
    return obj(name,vs,grid(n,k,close=True),m,g,bone)
def norm(v):
    return v/np.maximum(.0000001,np.linalg.norm(v,axis=1,keepdims=True))
def sat(x):return np.clip(x,0.,1.)
def mix(x,a,b):return (1-x[:,None])*a+x[:,None]*b
def color(p,n,tag):
    x,y,z=p.T
    ax=abs(y)
    c=np.sin(15*x+17*z)*.05+np.sin(49*x-57*z+ax*33)*.026
    if tag=='body':
        # Dark eye and muzzle mask, two warm cheek bands and a pale skirt.
        tawny=sat(.52+c+.14*np.cos(4*x+2*z)-.28*n[:,2])
        base=mix(tawny,[.103,.046,.026],[.361,.18,.077])
        belly=sat((.665-z+.092*np.cos(4*x+2.6)+c*.55)*2.9)
        cheek=np.exp(-((z-.485-.38*(x+1.13))/.136)**2-((x+1.03)/.365)**2)
        base=mix(sat(belly*.76+cheek*.7),base,[.79,.548,.34])
        mask=np.exp(-((x+1.19)/.197)**2-((z-.575-.53*(x+1.19))/.124)**2)
        dark=sat((-1.20-x)*4+.91*mask+.32*np.exp(-((z-.40-.81*(x+1.32))/.107)**2-((x+1.29)/.225)**2))
        base=mix(dark,base,[.033,.016,.011])
        brow=np.exp(-((z-.695-.66*(x+1.19))/.075)**2-((x+1.175)/.203)**2)
        base=mix(brow*.48,base,[.732,.487,.239])
        hood=sat((z-.85+.21*x+.075*np.cos(6*x)+c)*4.3)
        ridge=.72+.195*np.cos(2.46*x+.39)+.04*np.sin(8*x+z*6+ax*4)+c*.97
        hood=sat((z-ridge)*5.6)*sat((x+1.38)*6.)
        part=sat((z-.72+.42*(x+1.22)-.043*np.sin(18*y+z*6))*11)*sat((-x-.77)*4)
        base=mix(.46*part,base,[.185,.093,.043])
        return mix(hood,base,[.053,.024,.014])
    if tag=='jaw':return mix(sat((-x-1.16)*3.),[.55,.35,.202],[.09,.045,.023])
    if tag=='ear':return mix(sat((z-.849)*4.),[.135,.067,.038],[.52,.291,.16])
    return mix(sat((z-.04)*1.9+c),[.066,.034,.022],[.372,.191,.089])
def coat(o,count,tag,size,bone,g):
    me=o.data
    p=np.empty(3*len(me.vertices),'f');n=p.copy()
    me.vertices.foreach_get('co',p);me.vertices.foreach_get('normal',n)
    p=p.reshape(-1,3);n=n.reshape(-1,3)
    if tag!='ear':pigment(o,color(p,n,tag)*.69)
    me.calc_loop_triangles()
    idx=np.empty(3*len(me.loop_triangles),'i')
    me.loop_triangles.foreach_get('vertices',idx)
    f=idx.reshape(-1,3);tri=p[f]
    area=np.linalg.norm(np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]),axis=1)
    if tag=='body':
        x,y,z=tri.mean(1).T
        area*=np.where((z>1.03)&(x>-.87),.12,np.where(x<-.91,1.58,1.))
    if tag=='ear':
        rim=(f[:,0]//60)
        area*=np.where((rim>11)&(rim<21),np.where(tri.mean(1)[:,2]>.96,1.,.45),.0)
    f=f[rng.choice(len(f),count,p=area/area.sum())]
    u=rng.dirichlet([1,1,1],count)[:,:,None]
    p=(p[f]*u).sum(1);n=norm((n[f]*u).sum(1))
    x,y,z=p.T
    flow=np.tile([.87,0.,-.42],(count,1))
    if tag=='body':
        facezone=sat((-x-.72)*2.75)
        flow[:,2]=-.45+.304*np.sin(6*x+4*z)+facezone*(.364+1.36*np.tanh(15*(z-.565-.44*(x+1.18))))
        flow[:,2]-=.67*sat((x-.7)*3)
        flow[:,1]=.08*np.sign(y)
        flow[:,2]+=.38*sat((z-.72)*6.)-.43*sat((.48-z)*8)
        flow[:,2]+=.29*np.sin(x*19+z*18+np.cos(y*27))
        size=size*(1-.579*facezone)*(.38+.62*sat((x+1.43)*6))
        eyeD=np.hypot((x+1.178)/.068,(z-.564)/.058)
        size*=.063+.937*sat((eyeD-.75)*2.45)
    elif tag=='paw':flow[:]=[-.9,0,-.22]
    elif tag=='leg':flow[:]=[.15,0,-1.]
    elif tag=='ear':flow[:]=[.4,0,.55]
    flow[:,2]+=.11*np.sin(x*37+y*41+z*82)
    flow+=rng.normal(0,.135,flow.shape)
    d=norm(flow-(flow*n).sum(1,keepdims=True)*n)
    l=(rng.uniform(.425,1.34,count)*size)[:,None]
    width=rng.uniform(.00053,.00249,(count,1))*np.clip(np.sqrt(l/.058),.51,1.35)
    cross=norm(np.cross(d,n))*width
    root=p-n*np.minimum(.0026,l*.076)
    tip=p+(d+n*rng.uniform(.133,.517,(count,1)))*l
    mid=p+(.49*d+.185*n)*l
    pts=np.stack((root-cross,root+cross,mid+.67*cross,mid-.67*cross,tip),axis=1)
    cols=color(p,n,tag)*np.clip(rng.normal(1,.415,(count,1)),.22,1.96)
    cols=cols[:,None,:]*np.array([.53,.53,.935,.935,1.33])[None,:,None]
    fs=(np.arange(count)[:,None,None]*5+np.array([[0,1,2],[0,2,3],[3,2,4]])).reshape(-1,3)
    return obj(o.name+'   /   guard hair',pts.reshape(-1,3),fs,fur,g,bone,cols.reshape(-1,3))

# Cross sections from nasal bridge to the base of the tail. Width, crown, throat.
profile=[(-1.493,.024,.236,.192),(-1.457,.086,.306,.181),(-1.384,.13,.403,.213),
 (-1.279,.205,.593,.268),(-1.18,.277,.797,.311),(-1.055,.348,.962,.334),
 (-.907,.416,1.118,.341),(-.731,.511,1.259,.353),(-.493,.594,1.402,.337),
 (-.206,.676,1.519,.312),(.098,.742,1.551,.283),(.402,.769,1.527,.263),
 (.641,.717,1.425,.258),(.856,.614,1.283,.291),(1.026,.457,1.082,.361),
 (1.112,.275,.929,.459),(1.149,.106,.778,.582),(1.154,.012,.702,.661)]
def section(i,a,tab=profile):
    x,w,h,b=interp(tab,i)
    return V((x,w*sin(a),(h+b)*.5+(h-b)*.5*cos(a)))
def trunk(name,tab,bone):
    n=8*(len(tab)-1)+1;k=88
    vs=[section(i/8,j*2*pi/k,tab) for i in range(n) for j in range(k)]
    return obj(name,vs,grid(n,k,close=True),fur,skin,bone)
main=trunk('01   /   continuous silhouette',profile,'@coat')
coat(main,237000,'body',.104,'@coat',skin)
jawtab=[(-1.435,.006,.159,.152),(-1.406,.059,.207,.149),(-1.315,.115,.258,.163),
 (-1.211,.146,.303,.221),(-1.095,.189,.374,.268),(-.957,.162,.439,.334),(-.91,.03,.41,.398)]
jawtab=[(x,y*1.09,h+.045,b+.006) for x,y,h,b in jawtab]
jaw=trunk('02   /   mandible',jawtab,'jaw')
coat(jaw,5600,'jaw',.031,'jaw',skin)
oval('Lower lip',(-1.287,0,.284),(.166,.105,.019),lip,bone='jaw',ang=.496)
oval('Mouth interior',(-1.268,0,.292),(.187,.107,.018),void,ang=.50)
oval('Tongue',(-1.317,0,.279),(.125,.085,.024),tongue,bone='jaw',ang=.5)
oval('Rhinarium',(-1.474,0,.212),(.071,.1,.066),nose,ang=.32,k=56,n=32)
tube('Philtrum',[(-1.545,0,.209),(-1.537,0,.179),(-1.508,0,.16),(-1.445,0,.168)],[.0016,.0029,.0021,.001],void)
for s in [-1,1]:
    side='L' if s<0 else 'R'
    def P(x,y,z):return V((x,s*y,z))
    def mp(c):return [P(*v) for v in c]
    oval('Naris.'+side,P(-1.522,.054,.222),(.008,.021,.014),void,ang=.46)
    tube('Nasal wing.'+side,mp([(-1.535,.043,.232),(-1.518,.060,.249),(-1.5,.082,.233),(-1.497,.09,.216)]),[.0015,.005,.005,.001],nose)
    for j in range(4):
        x=-1.391+.049*j;z=.225+.024*j;y=.054+.007*j
        tooth=tube('Canine' if j==1 else 'Incisor',mp([(x,y,z+.041),(x-.007,y+.009,z),(x+.004,y,z-(.041 if j==1 else .024))]),[.019,.017,.0004],enamel)
        tooth.shape_key_add(name='Covered')
        vis=tooth.shape_key_add(name='Lip raised')
        for pt in vis.data:pt.co.z-=.040 if j==1 else .027
        for f,v in [(1,0),(34,0),(36,.6),(39,1),(41,.43),(42,0)]:
            vis.value=v;vis.keyframe_insert('value',frame=f)
        tube('Lower incisor',mp([(x+.02,y-.01,z-.011),(x+.017,y-.005,z+.031),(x+.024,y-.005,z+.064)]),[.014,.011,.001],enamel,'jaw')
    tube('Upper lip',mp([(-1.447,.023,.19),(-1.397,.066,.23),(-1.327,.091,.26),(-1.24,.112,.301),(-1.107,.145,.349)]),[.003,.009,.013,.012,.005],lip)
    tube('Lower gum',mp([(-1.421,.016,.193),(-1.397,.048,.239),(-1.33,.072,.274),(-1.24,.083,.323),(-1.139,.104,.351)]),[.001,.01,.012,.011,.002],lip,'jaw')
    # Convex cornea on an angled orbital plane, recessed eyelid rim.
    C=P(-1.178,.273,.564)
    A=P(.819,.567,.097).normalized()
    D=P(-.568,.818,.024).normalized()
    B=A.cross(D)*s
    def ep(u,v,h):return C+u*A+v*B+h*D
    vs=[];cols=[];n=26;k=72
    for j in range(n):
        r=(j+.0001)/(n-1+.0001)
        for i in range(k):
            a=i*2*pi/k
            u=r*cos(a)*.062;v=r*sin(a)*.053*(1-.12*cos(a)**2)
            vs.append(ep(u,v,.001+.029*(1-r*r)))
            c=np.array([.0022,.0015,.0016])
            lit=(.64-.38*sin(a))*(.75+.25*cos(a*31)**2)
            c+=np.array([.053,.019,.004])*lit*sat((r-.61)*20)*sat((.924-r)*12)
            cols.append(c)
    obj('Cornea.'+side,vs,grid(n,k,s>0),eye,face,'head',cols)
    for d in [-1,1]:
        pts=[ep(.065*cos(a),.054*d*sin(a),.002) for a in np.linspace(0,pi,9)]
        tube('Upper lid' if d>0 else 'Waterline',pts,[.002,.005,.006,.008,.008,.007,.005,.004,.002],ink)
    oval('Catchlight.'+side,ep(-.018,.019,.026),(.0064,.0058,.0065),glint)
    oval('Pinlight.'+side,ep(.012,.028,.023),(.0026,.0029,.0026),glint)
    # Sculpted pinna, folded over the rim with a darker concha.
    C=P(-.939,.378,.917)
    A=P(.91,.405,-.08).normalized(); D=P(-.386,.90,.21).normalized()
    B=A.cross(D)*s
    def earpt(t,r,h):
        return C+A*(r*cos(t)*.127*(.932+.125*sin(t)))+B*(.135*r*sin(t))+D*(h+.009*sin(t*2+.35)*r)
    rings=[(.001,.044),(.31,.049),(.57,.059),(.737,.076),(.843,.083),(.943,.073),(1,.048),(.96,.012),(.79,-.025),(.42,-.047),(.002,-.06)]
    vs=[];cols=[];k=60;n=(len(rings)-1)*4+1
    for j in range(n):
        r,h=interp(rings,j/4)
        for i in range(k):
            a=i*pi*2/k
            vs.append(earpt(a,r,h))
            c=sat((h-.048)/.033)*(.42+.27*sin(a))
            cols.append(np.array([.018,.006,.005])+c*np.array([.257,.134,.066]))
    pinna=obj('Pinna.'+side,vs,grid(n,k,s>0,True),ear,face,side+'_ear',cols)
    coat(pinna,4650,'ear',.025,side+'_ear',face)
    tube('Helix.'+side,[earpt(a,r,h) for a,r,h in [(-2.46,.65,.081),(-1.51,.45,.091),(-.65,.419,.083),(.06,.47,.063),(.42,.63,.049)]],[.008,.019,.018,.009,.001],ink,side+'_ear')
    # Tapered whiskers growing from both sides of the rostrum.
    for j in range(20):
        x=R(-1.408,-1.304);y=.104+(x+1.41)*.63;z=.315+R(-.045,.032)+(x+1.41)*.55
        reach=R(.221,.357);dx=R(-.335,.081);dz=R(-.118,.198)
        tube('Vibrissa.'+side,mp([(x,y-.022,z),(x+dx*.29,y+reach*.28,z+.42*dz+.015),(x+dx*.67,y+reach*.66,z+.79*dz+.012),(x+dx,y+reach,z+dz)]),[.00165,.0013,.00078,.00005],wisp if j%6==3 else whisk,k=6)
    for j in range(4):
        tip=ep(R(-.175,.055),R(.113,.258),R(.08,.17))
        tube('Brow.'+side,[ep(-.018,.064,-.025),(ep(0,.096,.038)+tip)*.5,tip],[.0018,.0011,.00012],whisk,k=6)
# Short plantigrade limbs. Stagger front and hind feet on opposing diagonals.
legs=[]
for s in [-1,1]:
    for front in (True,False):
        prefix=('L_' if s<0 else 'R_')+('fore' if front else 'hind')
        a=V((-.58 if front else .656,s*(.285 if front else .365),.703))
        b=V(((-.432 if s<0 else -.612) if front else (.729 if s<0 else .572),s*(.334 if front else .424),.373))
        x=(-.374 if s<0 else -.745) if front else (.854 if s<0 else .474)
        c=V((x,s*(.355 if front else .454),.106))
        d=c+V((-.199,0,-.069))
        legs.append((prefix,a,b,c,d))
        def legseg(name,centers,bone,dens,length):
            k=36;vs=[]
            n=6*(len(centers)-1)+1
            for j in range(n):
                x,y,z,w,v=interp(centers,j/6)
                for l in range(k):
                    r=l*2*pi/k
                    vs.append((x+w*cos(r),y+v*sin(r),z))
            o=obj(name,vs,grid(n,k,False,True),fur,feet,bone)
            coat(o,dens,'leg',length,bone,feet)
        w=.19 if front else .235
        legseg(prefix+'   /   shoulder',[(*a,w,w),(*(a*.5+b*.5),w*.91,w*.91),(*b,.148,.134),(*(b+V((.003,0,-.074))),.062,.059)],prefix+'_upper',4800,.064)
        legseg(prefix+'   /   shank',[(*(b+V((0,0,.092))),.092,.102),(*b,.136,.129),(*(b*.5+c*.5),.102,.099),(*c,.092,.089),(*(c+V((0,0,-.048))),.049,.048)],prefix+'_lower',3640,.034)
        paw=prefix+'_foot'
        o=oval(prefix+'   /   palm',c+V((-.055,0,-.021)),(.143,.103,.074),fur,feet,paw,.215)
        coat(o,2360,'paw',.022,paw,feet)
        for j in range(-2,3):
            t=j/2
            root=V((x-.177+.053*t*t,c.y+t*.093,.049))
            o=oval(prefix+'   /   toe',root,(.092,.033,.044-.004*abs(t)),fur,feet,paw,.14,k=20,n=10)
            coat(o,480,'paw',.012,paw,feet)
            tube(prefix+'   /   claw',[root+V((-.039,0,.004)),root+V((-.084,.009*t,.008)),root+V((-.115,.016*t,-.011)),root+V((-.142,.023*t,-.047))],[.015,.021,.013,.00072],horn,paw,feet,k=12)
print('Coat ready',flush=True)

def seam():
    # Follow the curve of the mantle with a broken fringe of brown guard hairs.
    # The short down blends with the cinnamon coat; longest hairs divide the roots.
    gen=np.random.default_rng(8051)
    N=30500
    i=gen.uniform(2.82,14.55,N)
    amax=np.interp(i,[2.82,3.3,4.5,6.1,7.8,10,12.5,15],[.058,.26,.59,.93,1.42,1.676,1.97,2.16])
    a=(amax+gen.normal(.008,.186,N))*gen.choice([-1,1],N)
    a[:4300]=amax[:4300]*gen.uniform(-1,1,4300)
    a+=.078*np.sin(3*i+4*a)+.034*np.sin(12*i+4*a)
    a*=1-.32*sat(1-abs(i-5.6))
    axis=np.linspace(0,len(profile)-1,681)
    table=np.array([interp(profile,t) for t in axis])
    def pos(t,angle):
        x,w,h,b=[np.interp(t,axis,v) for v in table.T]
        return np.array([x,w*np.sin(angle),(b+h)*.5+.5*(h-b)*np.cos(angle)]).T
    p=pos(i,a)
    x,y,z=p.T
    tang=norm(pos(i+.008,a)-p)
    n=norm(np.cross(tang,pos(i,a+.012)-p))
    r=norm(np.cross(n,tang))
    flow=tang+.155*r*np.sign(y[:,None])
    flow+=gen.normal(0,.119,(N,3))
    drift=gen.uniform(.275,.948,(N,1))
    root=p-.003*n
    edge=(abs(a)-amax)
    long=sat((.27-edge)*2.1)*(.57+.43*sat((i-3)*.85))
    mag=gen.uniform(.38,1.45,N)*(.059+long*.189)*(.83+.17*np.sin(22*x+21*z))
    mag*=.39+.61*sat((i-2.82)*1.43)
    mag*=.70+.30*sat((i-3.4)/3.2)
    l=mag[:,None]
    V0=norm(flow+drift*n)
    mid=p+.48*l*(V0+.08*n)
    tip=p+l*norm(V0-.21*n)
    t=gen.uniform(.00114,.00447,(N,1))*(.5+long[:,None])
    wd=norm(np.cross(n,V0))*t
    pts=np.stack([root-wd*.61,root+wd*.61,mid+wd*.79,mid-wd*.79,tip],axis=1)
    dis=sat(.59+gen.normal(0,.243,N)+.142*np.sin(44*x+32*z)+edge*1.06)
    col=mix(dis,[.024,.01,.006],[.186,.082,.031])
    col*=gen.uniform(.27,1.53,(N,1))
    cols=col[:,None,:]*np.array([.56,.56,.81,.81,1.62])[None,:,None]
    fs=(np.arange(N)[:,None,None]*5+np.array([[0,1,2],[0,2,3],[3,2,4]])).reshape(-1,3)
    fringe=obj('Fringe   /   long copper bristles',pts.reshape(-1,3),fs,fur,skin,'@coat',cols.reshape(-1,3))
    fringe.shape_key_add(name='Bed')
    lift=fringe.shape_key_add(name='Alarm')
    flare=pts.copy()
    vec=n*.64+np.array([.07,0,.51])
    flare+=vec[:,None,:]*l[:,None,:]*np.array([0.,0.,.313,.313,.74])[None,:,None]
    lift.data.foreach_set('co',flare.astype('f').ravel())
    for f,v in [(1,0),(10,.64),(17,0),(19,1),(22,1),(29,0),(35,.51),(39,0),(59,0)]:
        lift.value=v;lift.keyframe_insert('value',frame=f)
seam()

# Each spine has its own socket, direction, section radius and camber.
# In guard, arc length across the mantle wraps around the core.
ORIGIN=V((0,0,.884))
UP=V((0,0,1))
def bounds(i):
    return float(np.interp(i,[3.3,4.5,6.1,7.8,10,12.5,15,16.6],[.26,.59,.93,1.42,1.676,1.97,2.16,2.32]))
def normal(i,a):
    return ((section(i+.002,a)-section(i-.002,a)).cross(section(i,a+.001)-section(i,a-.001))).normalized()
def interp1(i,values):
    return float(np.interp(i,[3.3,4.5,6.1,7.8,10,12.5,15,16.6],values))
def socket(i,w):
    a=w*bounds(i)
    v=normal(i,a)
    return section(i,a)-.023*v,v
def sphere(t,w):
    x=2*t-1
    r=sqrt(max(0.,1-x*x))
    return V((x,r*sin(w*pi),r*cos(w*pi)))
# Density compensates for the narrower root bands at the poles.
rows=[7,8,9,11,12,13,15,17,18,20,21,22,23,24,25,26,27,28,29,30,30,30,30,30,29,28,27,26,24,22,20,18,15,12,10,8]
rows=[round(q*.82) for q in rows]
total=sum(rows)
def row_i(t):
    return float(np.interp(t,[0,.2,.4,.6,.8,1],[3.34,5.39,7.53,10.55,13.36,16.39]))
poses=['Loose','Prickle','Burst','Press','Reach','Curl','Guard','Guard load','Guard burst','Roll']
keyed=[]
def shape(o,cloud):
    for key,ps in zip(poses,cloud):
        b=o.shape_key_add(name=key,from_mix=False)
        b.value=0.
        b.data.foreach_set('co',np.asarray(ps,'f').reshape(-1))
    keyed.append(o)
def rotY(point,pivot,a):
    return pivot+M.Rotation(a,3,'Y')@(point-pivot)
def low_core(m):
    # Broad oval shoulders, curved crown and a short skirt. The centre of the
    # soft body stays inside this shell, with ground height solved afterwards.
    z=m.z
    return V((.837*m.x*(1-.23*z),.632*m.y*(1-.153*z),.483*z if z>=0 else .459*z))
def low_guard(m,dm,rr,ll,under):
    """One root for all three guard poses. Only the flank and crown open."""
    base=ORIGIN+low_core(m)*(rr/.556)
    z=m.z
    fan=V((m.x*1.04,m.y,0))
    if fan.length<.001:fan=V((1,0,0))
    fan.normalize()
    skew=dm-m
    # Low needles radiate along the ground. Both grip and resting height
    # survive the load and the snap, regardless of which row is visible.
    foot=sat((-z-.04)/.58)
    anchor=sat((-z+.05)/.62)
    tier=sat((z+.32)/.93)
    back=V((.186,.018,.042))
    axis=V((m.x*1.21,m.y*.94,.85*z+.26))
    guard=(axis+back+skew*.61).normalized()
    load=(axis+V((.282,0,.105))+skew*.61).normalized()
    burst=(V((m.x*1.18,m.y*1.09,z*1.03+.126))+skew*.33).normalized()
    flat=fan+V((.026,0,0))+skew*.27
    flat.z=0.
    flat.normalize()
    def state(ray,span):
        v=ray.lerp(flat,anchor).normalized()
        length=(ll+.066)*(.96+.085*tier)*span
        length=length*(1-foot)+(.514+.74*(ll-.3))*foot
        delta=v*length
        # Splay the lowest tiers with a small uneven margin of exposed metal.
        edge=-.511+.13*(.404-ll)+(.038 if under else 0.)
        goal=(edge-base.z+ORIGIN.z)
        delta.z=max(goal,delta.z*(1-foot)+goal*foot)
        return (base,delta.normalized(),delta.length)
    return state(guard,1.),state(load,.652),state(burst,1.575)
def steelwork(i,w,t,strength,rad,hero=False,under=False):
    p,n=socket(i,w)
    theta=abs(w)
    f=interp1(i,[.128,.319,.554,.711,.757,.683,.507,.327])
    l=f*strength*(1-.28*theta**2)
    fade=max(sat((theta-.585)/.473),sat((5.92-i)*.35))
    l*=1-fade*R(.15,.54)
    a=radians(interp1(i,[77,65,51,40,28,-6,-43,-69])*(1-.5*theta**2)-22*theta**1.58+R(-4.4,4.4))
    out=(.42+.25*cos(i*.44))*w+R(-.065,.065)
    d=V((cos(a),out,sin(a))).normalized()
    # Drape around the rib cage instead of piercing it at the shoulder.
    d=(d+n*max(0,.172-d.dot(n))).normalized()
    if hero:
        d=(d+V((0,0,.08))).normalized()
        l*=1.06
    up=(n*.75+V((.195,.21*w,.52))).normalized()
    up=(up*.7+d*.3).normalized()
    # Guard barb directions diverge slightly to break perfectly regular pin rows.
    m=sphere(t,w)
    tangent=V((.089,R(-.078,.078),R(-.078,.078)))+m.cross(V((.186,.114,-.052)))
    dm=(m+tangent).normalized()
    rr=.492+R(-.014,.014)
    ll=(.384*strength+.029)*(1 if not under else .91)
    if hero:ll=.398
    if under:rr+=.006
    ll=min(ll,.897-rr)
    # A little room along the underside prevents a downward attack from sinking into the ground.
    ll=min(ll,(.879-rr)/max(.001,-dm.z))
    tip=ORIGIN+rr*m
    fore=sat((-p.x-.47)*1.88)
    pivot=V((-.78,0,.748))
    brace=p-V((.011,0,.113+.06*fore))
    bite=rotY(p,pivot,.366*fore)+V((-.37*fore-.069,0,-.045-.067*fore))
    # Travelling into guard, keep the back long and low throughout.
    rest,load,burst=low_guard(m,dm,rr,ll,under)
    hub,dguard,extent=rest
    pc=hub+V((.195*m.x,.046*m.y,.029*m.z))
    dc=dguard.lerp(d,.22*sat((m.z+.22)*1.56)).normalized()
    # Front and dorsal groups lift in sequence. Lower side quills fan back
    # along the flank, away from the eyes and the soft ear margin.
    flare=(up*.34+n*.66).normalized()
    lf=1+.238*(1-theta*.15)
    line=sat((theta-.423)*1.87)
    skirt=max(line,.99*sat((7.17-i)/1.4)*sat((theta-.26)*3.1))
    up=up.lerp(d,skirt*.94).normalized()
    flare=flare.lerp(d,skirt*.948).normalized()
    variants=[
      (p,d,l),(p-V((0,0,.055)),up,l*(1.085-.27*skirt)),
      (p-V((0,0,.086)),flare,l*(lf-.275*skirt)),
      (brace,(d+V((.11,0,-.15))).normalized(),l*.855),
      (bite,M.Rotation(.283*fore,3,'Y')@d,l),
      (pc,dc,extent*1.045),rest,load,burst,(tip,dm,ll)]
    return variants
def needles(specs,name,under=False):
    k=7 if under else 18
    if under:sections=[(0,.49),(.25,1),(.62,.82),(.998,.025)]
    else:sections=[(0,.55),(.105,.84),(.24,1),(.51,.912),(.739,.618),(.915,.274),(.999,.006)]
    colors=np.array([[.021,.012,.01],[.066,.036,.021],[.070,.051,.046],[.107,.121,.147],
                     [.214,.251,.302],[.417,.462,.528],[.86,.89,.931]])
    if under:colors=np.array([[.015,.008,.006],[.037,.017,.012],[.072,.039,.022],[.242,.157,.090]])
    count=len(specs)
    center=np.array([[v[0] for v in row[0]] for row in specs])
    direction=np.array([[v[1] for v in row[0]] for row in specs])
    lens=np.array([[v[2] for v in row[0]] for row in specs])
    radii=np.array([row[1] for row in specs])
    camber=rng.uniform(-.055,-.024,count)
    times,scales=np.array(sections).T
    nn=len(sections)*k
    aa=(np.arange(k)*2*pi/k)[None,:]+rng.uniform(-.145,.145,(count,1))
    cs=np.cos(aa);sn=np.sin(aa)
    cloud=[]
    for j in range(len(poses)):
        p=center[:,j];d=direction[:,j];lng=lens[:,j]
        a=norm(np.cross(np.array([0.,1.,0.]),d));b=np.cross(a,d)
        off=cs[:,:,None]*a[:,None,:]+sn[:,:,None]*b[:,None,:]
        c=p[:,None,:]+(lng[:,None]*times)[:,:,None]*d[:,None,:]
        c+=((camber*lng)[:,None]*(4*times*(1-times)))[:,:,None]*a[:,None,:]
        # Raise the crest without stretching the face, belly or feet.
        if j in (0,1,3,4):
            lift=(.157,.071,0,.044,.105)[j]
            c[:,:,2]+=lift*sat((c[:,:,2]-1.12)/.70)*times[None,:]*np.minimum(1.,lng[:,None]/.50)
        pos=c[:,:,None,:]+(radii[:,None]*scales)[:,:,None,None]*off[:,None,:,:]
        cloud.append(pos.reshape(-1,3))
    tone=rng.uniform(.52,1.12,(count,1,1,1))
    tone*=np.array([1.08 if count==1 else 1.])
    tint=rng.uniform(-.08,.08,(count,1,1,1))*np.array([1.,.43,-1.])
    stripe=np.ones((1,1,k,1))
    if not under:stripe[0,0,:,0]=[.79,.72,.65,.46,.79,1.04,1.46,1.03,.76,.69,.62,.54,.442,.67,.92,1.31,1.04,.89]
    cols=colors[None,:,None,:]*tone*(1+tint)*stripe
    fs=(np.arange(count)[:,None,None]*nn+np.array(grid(len(sections),k))).reshape(-1,4)
    o=obj(name,cloud[0],fs,rootmat if under else steel,blade,None,cols.reshape(-1,3))
    shape(o,cloud)
    o['quills']=count
    return o
def mantle():
    bins=[[],[],[]];small=[];pluck=[]
    prior=0
    for j,num in enumerate(rows):
        for k in range(num):
            z=(j+.5+R(-.255,.255))/len(rows)
            i=row_i(z)
            w=2*((k+(.31 if j%2 else .76)+R(-.162,.162))/num)-1
            t=(prior+num*(.5+R(-.43,.43)))/total
            if j==0 and k==0:t=.00024
            if j==len(rows)-1 and k==0:t=.99971
            hero=(j,k) in [(15,10),(19,12),(22,10)]
            strength=1.00 if hero else R(.724,1.043)
            rad=interp1(i,[.009,.018,.025,.029,.031,.031,.025,.016])*R(.83,1.15)
            rad*=1-.31*sat((abs(w)-.59)*2.46)
            if hero:rad=.034
            data=steelwork(i,w,t,strength,rad,hero)
            if hero:pluck.append((data,rad))
            else:bins[0 if j<10 else 1 if j<24 else 2].append((data,rad))
            for b in range(2):
                wa=max(-.999,min(.999,w+R(-.99,.99)/num))
                u=sat(t+R(-.54,.54)*num/total)
                small.append((steelwork(i+R(-.124,.115),wa,u,R(.47,.806),.017,False,True),rad*R(.48,.91)))
        prior+=num
    for h,l in zip(bins,['Cowl','Saddle','Train']):needles(h,l+'   /   blades')
    needles(small,'Mantle   /   black underfur',True)
    for j,(data,rad) in enumerate(pluck):
        o=needles([(data,rad)],'Pin.%02d'%(j+1))
        o['grip_fraction']=.739
        o['grip_ring']=4
        o['ring_size']=18
    # A single dark undercoat closes behind the spines during inversion.
    n=66;k=68
    cloud=[[] for _ in poses]
    for j in range(n):
        t=(j+.0001)/(n-1+.0002)
        for h in range(k):
            a=pi*2*h/k
            m=sphere(t,a/pi);p=ORIGIN+.556*m
            v=V((m.x*.938+.112,.551*m.y,.47*m.z+.879))
            pad=ORIGIN+low_core(m)
            for layer,q in zip(cloud,[v,v-.055*UP,v-.086*UP,v-.112*UP,v+V((-.12,0,-.04)),pad+V((.195*m.x,.046*m.y,.029*m.z)),pad,pad,pad,p]):
                layer.append(q)
    o=obj('Bristle bed',cloud[0],grid(n,k,close=True),rootmat,blade,None,[[.023,.012,.009]]*(n*k))
    shape(o,cloud)
    # A fine black-and-chestnut undercoat between the opening blades.
    # Same sampling of the elliptical inner shell in all defensive poses.
    gen=np.random.default_rng(914)
    count=20800
    q=norm(gen.standard_normal((count,3)))
    outer=np.array([low_core(V(m)) for m in q])
    axis=norm(.59*q+gen.normal(0,.139,q.shape)+[.59,0,.29])
    rim=norm(np.cross(axis,[0,0,1]))
    hair=(gen.uniform(.084,.218,count)*(.34+.66*sat((q[:,2]+.69)*2.1)))[:,None]
    wd=gen.uniform(.002,.007,(count,1))*rim
    color=mix(gen.random(count),[.025,.012,.007],[.196,.106,.055])
    col=color[:,None,:]*np.array([.41,.41,1.25])[None,:,None]
    fs=(np.arange(count)[:,None]*3+np.array([0,1,2])).astype('i')
    # Tucked well inside the original shell away from the three low poses.
    buried=np.array(ORIGIN)+.233*q
    hairs=[]
    for key in poses:
        if key.startswith('Guard') or key=='Curl':
            location=outer+np.array(ORIGIN)-.014*q
            if key=='Curl':location=location+q*[.195,.046,.029]
            end=location+hair*axis
        else:
            location=buried
            end=location+.051*axis
        hairs.append(np.stack((location-wd,location+wd,end),axis=1).reshape(-1,3))
    lining=obj('Guard   /   down',hairs[0],fs,rootmat,blade,None,col.reshape(-1,3))
    shape(lining,hairs)
mantle()
print('Mantle ready',total,flush=True)
def aim(o,target):
    o.rotation_euler=(V(target)-o.location).to_track_quat('-Z','Y').to_euler()
def area(name,xyz,watts,w,h,col,target=(0,0,.9)):
    light=bpy.data.lights.new(name,'AREA')
    light.energy=watts;light.shape='RECTANGLE';light.size=w;light.size_y=h;light.color=col
    o=link(name,light,stage);o.location=xyz;aim(o,target)
area('Ivory | face',(-3.55,-4.3,5.1),470,3.8,2.9,(1,.876,.706))
area('Gold | rim',(-1.5,2.52,3.64),492,3.35,.84,(1,.637,.31))
area('Glacier | back',(2.9,-.5,4.65),253,.75,3.68,(.655,.787,1.))
area('Silk | long bounce',(-.48,-3.7,1.153),32,3.93,.18,(.823,.879,1.))
area('Ribbon | glint',(-3.9,.11,1.76),98,.39,2.98,(1,.764,.5))
area('Cool rim | underside',(3.3,-2.93,.68),69,.53,2.83,(.75,.796,1.))
area('Ochre | bounce',(-2.7,-4.21,2.26),46,.346,2.9,(1,.72,.49))
paper=mat('Warm linen',(.66,.538,.402),.83,.09)
floor=obj('Ground',[(-200,-200,0),(200,-200,0),(200,200,0),(-200,200,0)],[(0,1,2,3)],paper,stage,None)
cam=link('Camera   /   profile',bpy.data.cameras.new('Profile'),stage)
cam.data.type='ORTHO';sc.camera=cam
def shot(name,focus,offset,span,width,height):
    cam.location=V(focus)+V(offset)
    aim(cam,focus)
    cam.data.ortho_scale=span
    sc.render.resolution_x=width
    sc.render.resolution_y=height
    sc.render.resolution_percentage=51 if proof else 100
    sc.render.filepath=str(OUT/(name+'.png'))
    bpy.context.view_layer.update()
def record():
    bpy.ops.render.render(write_still=True)
def view(name):
    if name=='portrait':shot(name,(-.712,0,.789),(-6.93,-7.25,2.11),2.29,1520,1290)
    elif name in ('guard','guard_load','burst_ball','ball','wind'):shot(name,(0,0,.866),(-.69,-10,1.31),3.43,1430,910)
    elif name=='bite':shot(name,(-.25,0,.946),(-1.36,-9,1.26),4.12,1620,980)
    elif name=='alert' or name=='sting':shot(name,(0,0,1.104),(-1.28,-9,1.225),4.35,1536,1070)
    else:shot(name,(0,0,1.023),(-1.32,-9,1.14),3.99,1620,1100)
if 'loose' in arg:
    bpy.context.view_layer.update()
    for oo in keyed: print(oo.name, tuple(oo.dimensions), [round(b.value,2) for b in oo.data.shape_keys.key_blocks], flush=True)
    view('loose')
    record()
    if 'portrait' in arg:
        view('portrait');record()
    sys.exit(0)

# One rig. Root is also the axle, pointing along the depth of the scene.
ad=bpy.data.armatures.new('Hazel   /   skeleton')
arm=link('ARM_SteelHedgehog',ad,rigs)
bpy.context.view_layer.objects.active=arm
arm.select_set(True)
arm.show_in_front=True
ad.display_type='STICK'
T=M.Translation
def Ry(a):return M.Rotation(a,4,'Y')
def turn(c,a):return T(c)@Ry(a)@T(-c)
bpy.ops.object.mode_set(mode='EDIT')
def bone(n,h,t,parent='root'):
    b=ad.edit_bones.new(n);b.head=h;b.tail=t
    if parent:b.parent=ad.edit_bones[parent]
neck=V((-.498,0,.759));atlas=V((-.78,0,.748));hinge=V((-1.109,0,.386))
bone('root',ORIGIN,ORIGIN+V((0,.64,0)),None)
bone('spine_01',(.604,0,.827),(.04,0,.787))
bone('spine_02',(.04,0,.787),neck,'spine_01')
bone('neck',neck,atlas,'spine_02')
bone('head',atlas,(-1.474,0,.212),'neck')
bone('jaw',hinge,(-1.397,0,.181),'head')
for sign,side in [(-1,'L'),(1,'R')]:
    bone(side+'_ear',(-.951,sign*.391,.821),(-.921,sign*.418,1.048),'head')
for name,a,b,c,d in legs:
    bone(name+'_upper',a,b,'spine_02' if 'fore' in name else 'spine_01')
    bone(name+'_lower',b,c,name+'_upper')
    bone(name+'_foot',c,d,'root')  # Ground-space FK feet do not inherit calf rotation.
bpy.ops.object.mode_set(mode='OBJECT')
def rigid(o,name):
    o.parent=arm;o.parent_type='BONE';o.parent_bone=name
    base=ad.bones[name]
    o.matrix_parent_inverse=(base.matrix_local@T((0,base.length,0))).inverted()
def blend(o):
    me=o.data
    xyz=np.empty((len(me.vertices),3),'f')
    me.vertices.foreach_get('co',xyz.ravel())
    if '  /   guard hair' in o.name:xyz[:]=np.repeat(xyz[::5].copy(),5,axis=0)
    # Adjacent bones only, quantized by group to avoid a per-vertex operator call.
    x=xyz[:,0]-.07*(xyz[:,2]-.62)
    def ramp(v):
        v=sat(v)
        return v*v*(3-2*v)
    A=ramp((x+.959)/.348);B=ramp((x+.611)/.445);C=ramp((x+.166)/.596)
    for key,w in zip(['head','neck','spine_02','spine_01'],[1-A,A-B,B-C,C]):
        g=o.vertex_groups.new(name=key)
        quant=np.rint(128*w).astype(np.int32)
        indices=quant.argsort()
        bounds=np.searchsorted(quant[indices],np.arange(130))
        for i in range(1,129):
            if bounds[i+1]>bounds[i]:g.add(indices[bounds[i]:bounds[i+1]].tolist(),i/128,'REPLACE')
    o.parent=arm
    am=o.modifiers.new('Coat deformation','ARMATURE');am.object=arm
for o,n in binding:
    if n=='@coat':blend(o)
    else:rigid(o,n)
for o in keyed:rigid(o,'root')
def mark(name,p,n):
    o=link(name,None,rigs)
    o.empty_display_type='SPHERE';o.empty_display_size=.016
    rigid(o,n);o.location=p
    return o
mark('Bite   /   nose',(-1.53,0,.204),'head')
mark('Bite   /   chin',(-1.40,0,.166),'jaw')
mark('Roll   /   centre',ORIGIN,'root')
for name,a,b,c,d in legs:mark('Contact   /   '+name,c+V((-.189,0,-.104)),name+'_foot')
for pin in [o for o in keyed if o.name.startswith('Pin.')]:
    # Vertex parent follows the actual pin right through the shape changes.
    o=link('Grip.'+pin.name[-2:],None,rigs)
    o.empty_display_type='CIRCLE';o.empty_display_size=.026
    o.parent=pin;o.parent_type='VERTEX'
    o.parent_vertices=(pin['ring_size']*pin['grip_ring'],0,0)
print('Skeleton ready',flush=True)
def align(a,b,c,d):
    u=b-a;v=d-c
    return T(c)@u.rotation_difference(v).to_matrix().to_4x4()@M.Scale(v.length/u.length,4,u.normalized())@T(-a)
def apply(f,channel,openjaw=0.,chin=0.,tuck=0.):
    # Pose transforms in armature space. The paws stay planted through a bite.
    step={'Prickle':.055,'Press':.113,'Burst':.086,'Curl':.095}.get(channel,0)
    reach=1. if channel=='Reach' else 0.
    ct=T((-.069*reach,0,-step-.045*reach))
    chest=T((-.031*reach,0,-step*.87))
    head=T((-.37*reach,0,-.067*reach-.033*(channel=='Press')))@ct@turn(atlas,chin)
    throat=T((-.222*reach,0,-.026*reach))@ct@turn(atlas,chin*.43)
    tuckm=T(ORIGIN)@M.Scale(1-.675*tuck,4)@T(-ORIGIN)
    # Draw the muzzle into the chest before removing the paw support.
    # Leave room for the long vibrissae as the lower quills take the weight.
    head=T((0,0,.173 if channel=='Curl' else 0.))@tuckm@turn(atlas,-.984*tuck)@head
    delta={'root':M.Identity(4),'spine_01':tuckm@chest,'spine_02':tuckm@ct,
           'neck':tuckm@turn(neck,-.39*tuck)@throat,'head':head,'jaw':head@turn(hinge,openjaw)}
    for side in ['L','R']:
        name=side+'_ear';cen=ad.bones[name].head_local
        delta[name]=head@turn(cen,(-.36*reach-.24*(channel in ['Prickle','Press'])-.59*tuck))
    for name,a,b,c,d in legs:
        na=(ct if 'fore' in name else chest)@a
        # The analytic pole points towards the elbow for the foreleg and the patella for the rear leg.
        axis=c-na
        dist=axis.length
        axis.normalize()
        pole=V((-axis.z,0,axis.x)).normalized()*(1 if 'fore' in name else -1)
        up=(b-a).length;low=(b-c).length
        along=(dist*dist+up*up-low*low)/(2*dist)
        bend=sqrt(max(0.,up*up-along*along))
        elbow=na+along*axis+(pole*bend)
        if not reach and not step:elbow=b.copy()
        elbow.y=b.y
        if tuck:
            elbow=elbow.lerp(V((.41*a.x,.83*b.y,.64)),tuck)
        ankle=c.lerp(V((.36*c.x,.60*c.y,.379)),tuck)
        if channel=='Curl':ankle.z-=.482
        delta[name+'_upper']=tuckm@align(a,b,na,elbow)
        delta[name+'_lower']=tuckm@align(b,c,elbow,ankle)
        delta[name+'_foot']=tuckm@T(ankle-c)@turn(c,.45*tuck)
    for name,matx in delta.items():
        b=arm.pose.bones[name]
        local=b.bone.matrix_local
        bp=delta[b.parent.name].inverted() if b.parent else M.Identity(4)
        b.matrix_basis=local.inverted()@bp@matx@local
        for field in ('location','rotation_quaternion','scale'):b.keyframe_insert(field,frame=f,group=name)
    for o in keyed:
        for b in list(o.data.shape_keys.key_blocks)[1:]:
            b.value=float(channel==b.name)
            b.keyframe_insert('value',frame=f)
def pose(f,label,channel,*rest):
    sc.timeline_markers.new(label,frame=f)
    apply(f,channel,*rest)
pose(1,'01   Nose down','Loose')
pose(10,'02   Erect','Prickle',0,.138)
pose(17,'03   Brace','Press',0,.132)
pose(19,'04   Thrust','Burst',-.043,.10)
pose(22,'Hold','Burst',0,.092)
pose(29,'Recover','Loose')
pose(35,'05   Jaw ready','Prickle',-.228,.31)
pose(39,'06   Lunge • planted feet','Reach',-.645,.446)
pose(42,'07   Snap','Reach',0,.36)
pose(53,'Recover','Loose')
pose(59,'08   Brace','Press',0,.122)
pose(65,'09   Fold','Curl',0,.124,.71)
pose(72,'10   Guard','Guard',0,0,1)
pose(80,'11   Wind under cover','Guard load',0,0,1)
pose(82,'12   Thrust under cover','Guard burst',0,0,1)
pose(85,'Hold','Guard burst',0,0,1)
pose(92,'Recover under cover','Guard',0,0,1)
pose(98,'13   Draw legs in • round','Roll',0,0,1)
# In-place angles grow quadratically. The root remains at the geometric centre.
# For a future game bake, read the angle from accumulated surface displacement.
root=arm.pose.bones['root']
WIND=104
END=WIND+29
lean=radians(18.)
for f in range(99,END+1):
    u=min(1.,(f-98)/(WIND-98))
    theta=lean*u*u*(3-2*u)-2*pi*(max(0,f-WIND)/29)**2
    root.rotation_quaternion=Q((cos(theta*.5),0,sin(theta*.5),0))
    root.keyframe_insert('rotation_quaternion',frame=f,group='root')
sc.timeline_markers.new('14   Rock back • release',frame=WIND)
sc.timeline_markers.new('15   Roll • one turn',frame=END)
# Once the paws retract, the lower envelope of the mantle replaces their ground contact.
# Only the root height is corrected. Do not alter blade shape or the angle of rotation.
def contact_curve():
    dg=bpy.context.evaluated_depsgraph_get()
    # Capture before writing any corrections, otherwise inserted keys feed the next sample.
    ground=[]
    candidates=[o for o in keyed if o.get('quills')]
    candidates.extend(o for o in feet.objects if o.name.endswith('palm') or ' /   claw' in o.name or o.name.endswith('toe'))
    candidates.extend((jaw,bpy.data.objects['Rhinarium']))
    for f in range(59,END+1):
        sc.frame_set(f)
        low=1.
        for o in candidates:
            ev=o.evaluated_get(dg)
            co=np.empty((len(ev.data.vertices),3),'f')
            ev.data.vertices.foreach_get('co',co.ravel())
            row=ev.matrix_world[2]
            low=min(low,float((co[:,0]*row.x+co[:,1]*row.y+co[:,2]*row.z+row.w).min()))
        ground.append(0. if f==59 else -low-.0019)
    print('Axle correction',min(ground),max(ground),flush=True)
    for f,v in enumerate(ground,59):
        root.location=(0,0,v)
        root.keyframe_insert('location',frame=f,group='root')
contact_curve()
sc.frame_start=1;sc.frame_end=END
arm.animation_data.action.name='Briar   /   jab • bite • guard • roll'
shots={'idle':1,'portrait':1,'alert':10,'load':17,'sting':19,'bite':39,'snap':42,'curl':65,'guard':72,'guard_load':80,'burst_ball':82,'ball':98,'wind':104}
sc.frame_set(1);view('idle')
# Save a clean opening view and a renderable, editable studio.
for screen in bpy.data.screens:
    for ar in screen.areas:
        if ar.type=='VIEW_3D':
            ar.spaces.active.region_3d.view_perspective='CAMERA'
            ar.spaces.active.overlay.show_overlays=False
            ar.spaces.active.shading.color_type='VERTEX'
            ar.spaces.active.shading.light='STUDIO'
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'SteelHedgehog.blend'),compress=True)
for name,f in shots.items():
    if name in arg or 'all' in arg:
        sc.frame_set(f);view(name);record()


def guard_plate():
    """Orthographic comparison of the actual baked mantle at one scale and ground level."""
    layer=group('07   Pose comparison   /   temporary')
    dg=bpy.context.evaluated_depsgraph_get()
    for f,x in [(72,-2.722),(82,.318),(98,3.032)]:
        sc.frame_set(f)
        for src in keyed:
            evaluated=src.evaluated_get(dg)
            me=bpy.data.meshes.new_from_object(evaluated,preserve_all_data_layers=True,depsgraph=dg)
            copy=link('F%03d  '%f+src.name,me,layer)
            copy.matrix_world=T((x,0,0))@evaluated.matrix_world
    for collection in (skin,face,feet,blade,rigs):collection.hide_render=True
    for o in stage.objects:
        if o.type=='LIGHT':
            o.data.energy*=4.08
            o.data.size*=2.24
            o.data.size_y*=2.24
            o.location=2.1*(o.location-ORIGIN)+ORIGIN
    shot('guard_compare',(0,0,.837),(0,-10,1.24),8.76,2160,625)
    record()
if 'guard_compare' in arg:guard_plate()
