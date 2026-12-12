"""Build the independent turntable model. Blender 5.2 -b -P build.py -- final"""
from pathlib import Path
import bpy,bmesh,math,random,sys
from math import sin,cos,pi,exp,sqrt
from mathutils import Vector
random.seed(156)
out=Path(__file__).resolve().parent
project=out.parents[1]/'godot_project'
src=project/'assets/character/red_riding_hood/正面.png'
final='final' in sys.argv
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.view_settings.view_transform='Standard'
scene.render.engine='CYCLES'
scene.cycles.samples=5 if final else 2
scene.cycles.use_denoising=False
scene.world=bpy.data.worlds.new('Linen')
scene.world.color=(.63,.60,.57)
bpy.context.preferences.filepaths.save_version=0
tex=bpy.data.images.load(str(src))
tex.pack()
scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.55,.52,.49,1)
# Coordinates x, distance towards the viewer, and distance down from the hood.
# The projection is 1250 units high, scaled to 1.25 m in the exported model.
def world(p):return (p[0]*.001,-p[1]*.001,(1245-p[2])*.001)
def group(name):
    global col
    col=bpy.data.collections.new(name);scene.collection.children.link(col)
def material(name,k):
    m=bpy.data.materials.new(name)
    n=m.node_tree.nodes;n.clear()
    def node(t,x,y=0):
        a=n.new('ShaderNode'+t);a.location=(x,y);return a
    def link(a,b):m.node_tree.links.new(a,b)
    im=node('TexImage',-610,420);im.image=tex
    normal=node('NewGeometry',-920)
    dot=node('VectorMath',-660);dot.operation='DOT_PRODUCT'
    dot.inputs[1].default_value=(-.42,-.35,.79)
    link(normal.outputs['Normal'],dot.inputs[0])
    ramp=node('ValToRGB',-420)
    r=ramp.color_ramp;r.interpolation='LINEAR'
    for i,(t,v) in enumerate([(0,.63),(.13,.83),(.48,.88),(.55,1.06),(1,1.12)]):
        if k==1:v=.88+v*.135
        if k==2:v*=.42
        e=r.elements[i] if i<2 else r.elements.new(t)
        e.position=t;e.color=(v,v,v,1)
    link(dot.outputs['Value'],ramp.inputs[0])
    edges=node('LayerWeight',-650,-320)
    f=node('Math',-408,-320);f.operation='POWER';f.inputs[1].default_value=4
    link(edges.outputs['Facing'],f.inputs[0])
    mul=node('MixRGB',-70,100);mul.blend_type='MULTIPLY';mul.inputs[0].default_value=1
    link(im.outputs[0],mul.inputs[1]);link(ramp.outputs[0],mul.inputs[2])
    ink=node('MixRGB',150,100);link(f.outputs[0],ink.inputs[0]);link(mul.outputs[0],ink.inputs[1]);ink.inputs[2].default_value=(.014,.007,.008,1)
    em=node('Emission',380);link(ink.outputs[0],em.inputs[0]);link(em.outputs[0],node('OutputMaterial',590).inputs[0])
    return m
mats=[material('01 • Gouache',0),material('02 • Porcelain',1),material('03 • Underfold',2)]
def grid(name,U,V,sample,k=0,closed=False):
    verts=[]; faces=[];uvs=[]
    for j in range(V+1):
        for i in range(U+1):
            pos,(x,y)=sample(i/U,j/V)
            verts.append(world(pos));uvs.append((x/711+k,1-y/1245))
            a=len(verts)-1
            if i and j:faces.append((a-U-2,a-U-1,a,a-1))
    me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.update()
    uv=me.uv_layers.new()
    for loop in me.loops:uv.data[loop.index].uv=uvs[loop.vertex_index]
    bm=bmesh.new();bm.from_mesh(me)
    if closed:bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=.000001)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]);bm.to_mesh(me);bm.free()
    for f in me.polygons:f.use_smooth=True
    ob=bpy.data.objects.new(name,me);col.objects.link(ob);me.materials.append(mats[k])
    return ob
def lerp(rows,t):
    s=t*(len(rows)-1);i=min(int(s),len(rows)-2);u=s-i
    return tuple(a+(b-a)*u for a,b in zip(rows[i],rows[i+1]))
# Texture swatches sampled directly from the original painting.
skin=(341,182,13,13);hair=(319,106,17,39);white=(368,662,25,86);lace=(456,847,32,33)
red=(316,41,20,22);wine=(251,376,31,40);jet=(310,576,44,103);leather=(307,1098,13,79)
line=(311,290,12,19);silver=(296,994,17,22)
def swatch(box,u,v):
    x,y,w,h=box;return (x+(u-.5)*w,y+(v-.5)*h)
def lathe(name,rows,box,k=0,uv=None,n=32):
    def point(u,v):
        x,d,z,w,h=lerp(rows,v);a=2*pi*(u-.5)
        p=(x+w*sin(a),d+h*cos(a),z)
        return p,uv(a,v,p) if uv else swatch(box,.5+.46*sin(a),v)
    return grid(name,n,len(rows)-1,point,k,True)
def oval(name,x,d,z,w,h,l,box,k=0,n=20):
    return lathe(name,[(x,d,z+l*sin(a),w*cos(a),h*cos(a)) for a in [(j/10-.5)*pi for j in range(11)]],box,k,n=n)
def strand(name,rows,box,k=0,n=10,ratio=.67,steps=0):
    # Catmull-Rom centre line, with a tapered elliptical cross section.
    def curve(t):
        s=t*(len(rows)-1);i=min(int(s),len(rows)-2);u=s-i
        return .5*(2*P[i+1]+(P[i+2]-P[i])*u+(2*P[i]-5*P[i+1]+4*P[i+2]-P[i+3])*u*u+(-P[i]+3*P[i+1]-3*P[i+2]+P[i+3])*u**3)
    P=[Vector(p) for p in [rows[0]]+rows+[rows[-1]]]
    def path(v):
        pt=curve(v);axis=(curve(min(1,v+.001))-curve(max(0,v-.001))).xyz.normalized()
        a=axis.cross(Vector((0,1,0))).normalized()
        if a.length<.5:a=Vector((1,0,0))
        return pt.xyz,max(.03,pt.w),a,axis.cross(a).normalized()
    count=steps or 4*(len(rows)-1)
    cache=[path(j/count) for j in range(count+1)]
    def sample(u,v):
        center,w,a,b=cache[round(v*count)]
        t=u*2*pi
        return center+w*(a*cos(t)+b*ratio*sin(t)),swatch(box,.5+.49*cos(t),v)
    return grid(name,n,count,sample,k,True)
group('01  /  Face')
def face_uv(a,v,p):
    x,d,z=p
    bound=max(12,54-max(0,z-175)*.89)
    return (355+max(-bound,min(bound,x))*.98,min(210,max(100,z)))
head=[(0,0,z,w,d) for z,w,d in [(46,1,1),(54,51,51),(80,76,72),(114,82,80),(142,79,80),(158,76,78),(172,71,76),(184,64,71),(197,55,63),(209,38,53),(219,18,38),(224,0,20)]]
# Move the jaw forward and add a subtle nose bridge.
def facial(u,v):
    x,d,z,w,h=lerp(head,v);a=(u-.5)*2*pi
    x=w*sin(a);d=h*cos(a)+max(0,z-161)**2*.0091
    d+=max(0,cos(a))*(8.3*exp(-(x/6.8)**2-((z-181)/9)**2)-2.7*exp(-((abs(x)-31)/15)**2-((z-157)/9)**2))
    return (x,d,z),face_uv(a,v,(x,d,z))
grid('Head | painted eyes',96,55,facial,1,True)
lathe('Neck',[(0,7,175,34,31),(0,7,230,32,30),(0,5,288,46,35)],skin,1)
for q in [-1,1]:
    oval('Ear',q*73,4,165,13,10,24,skin,1)
group('02  /  Bodice')
lathe('Velvet and linen',[(0,0,z,w,d) for z,w,d in [(251,40,38),(283,95,52),(316,102,64),(363,86,69),(416,69,56),(448,69,53),(478,76,60)]],jet,uv=lambda a,v,p:(356+max(-65,min(65,a*68)),max(319,min(p[2],437))))
lathe('Collar',[(0,7,223,42,38),(0,7,238,47,42),(0,6,269,50,46),(0,6,277,52,48)],white,uv=lambda a,v,p:(355+32*sin(a),230+35*v))
lathe('Sash',[(0,0,428,73,59),(0,0,443,75,60),(0,0,454,76,62)],jet,uv=lambda a,v,p:(355+63*sin(a),432+v*17))
for z in [335,358,381,405]:
    oval('Button',0,69-(z-355)**2*.004,z,4.5,5,5,silver,2)
group('03  /  Tiered skirts')
def skirt(name,bottom,radius,depth,amp,phase,box,k=0,split=False,slant=0):
    def point(u,v):
        a=pi*(2*u-1)
        if split:a=(1 if u>=.5 else -1)*(.06+.24*v)+a*(1-(.06+.24*v)/pi)
        folds=sin(15*a+phase+v*.46)*.66+.28*sin(29*a+phase-1.14*v)+.17*cos(9*a+v)
        rr=66+(radius-66)*v**1.22+amp*v*folds
        dd=52+(depth-52)*v**1.24+amp*v*folds
        l=bottom+(11*sin(a*5+phase)+6*cos(a*14+phase)+3*sin(61*a)+1.65*sin(123*a)+slant*cos(a))*v**4
        z=447+(l-447)*v
        x=sin(a)*rr;d=cos(a)*dd-28*v*v
        if split:
            return (x,d,z),swatch(box,.5+.46*sin(5*a+.23*v),v)
        return (x,d,z),swatch(box,.5+.48*sin(8*a),v)
    if not split:grid(name,192,20,point,k,True)
    else:
        for q in (-1,1):grid(name,128,21,lambda u,v:point(.5+q*(.00002+.49998*u),v),k)
skirt('Underskirt',924,246,201,13,1,lace,2)
skirt('Ivory flounce',885,252,208,11,4,(456,845,33,36))
skirt('Linen pleats',822,240,198,12,4,(386,760,34,40))
skirt('Dark tier',795,244,207,13,4,(303,579,53,150),0,True,-38)
skirt('Cream centre',790,211,165,7,4,white)
skirt('Split overskirt',702,223,184,12,4,(306,580,54,185),0,True,-19)
# Lace trim follows the same folds as its parent hem.
def trim(z,r,d,amp,phase,slant,box,k,split):
    for q in [-1,1]:
        def point(u,v):
            a=q*(.30+u*(pi-.3)) if split else q*pi*u
            f=sin(15*a+phase+.46)*.66+.28*sin(29*a+phase-1.14)+.17*cos(9*a+1)
            h=z+11*sin(a*5+phase)+6*cos(a*14+phase)+3*sin(61*a)+1.65*sin(123*a)+slant*cos(a)
            b=abs(sin(42*a))
            return ((r+amp*f+v*4)*sin(a),(d+amp*f+v*4)*cos(a)-28,h-4+v*(5+5*b)),swatch(box,.5+.45*cos(17*a),v)
        grid('Scalloped edging',224,3,point,k)
trim(885,252,208,11,4,0,lace,0,False)
trim(822,240,198,12,4,0,lace,0,False)
trim(702,223,184,12,4,-19,jet,0,True)
trim(795,244,207,13,4,-38,jet,0,True)

# Ruched ivory apron between the dark panels.
def apron(u,v):
    a=(u-.5)*(.135+.42*v);r=55+119*v**1.2+5*v*sin(a*33)
    return ((68+132*v**1.19)*sin(a),r*cos(a)-28*v*v,451+v*277+v**4*(4*sin(a*53)+2*cos(a*111))),swatch(white,u,v)
grid('Front inset',64,20,apron)
group('04  /  Boots and stockings')
for q in (-1,1):
    x=q*66;d=q*58
    lathe('Stocking',[(x,d,z,r,r*.94) for z,r in [(723,38),(880,32),(924,28),(965,29),(1075,22)]],(293,950,34,44))
    lathe('Laced boot',[(x,d+c,z,r,h) for z,r,h,c in [(983,37,35,0),(1015,32,31,0),(1077,30,28,0),(1147,27,25,1),(1173,31,32,6),(1197,33,51,20),(1216,36,64,31),(1235,37,68,32),(1245,35,66,32),(1245,0,0,32)]],leather,uv=lambda a,v,p:(293+28*sin(a),min(1236,p[2])) if abs(a)<1.41 else swatch(leather,.5+.45*sin(a),v))
    for z,r in [(981,38),(1013,35),(1107,32),(1158,31)]:
        lathe('Leather band',[(x,d,z-6,r,r),(x,d,z,r+1,r+1),(x,d,z+7,r,r)],(293,995,61,17))
        oval('Buckle',x-24,d+r*.76,z,6,4,8,silver)
    lathe('Sole',[(x,d+32,z,r,h) for z,r,h in [(1230,37,67),(1238,38,69),(1245,35,68)]],leather,2)
group('05  /  Sleeves and hands')
for q in (-1,1):
    def arm(z):return (q*(84+.292*(z-300)),(z-350)*.13,z)
    lathe('Puffed sleeve',[(*arm(z),r,r*.91) for z,r in [(287,23),(314,35),(350,37),(401,28),(463,36),(515,44),(549,34),(563,21)]],(253,523,16,22))
    def cuff(u,v):
        a=u*2*pi;r=20+v*8+3*sin(11*a)
        x,d,z=arm(558+v*(32+4*cos(11*a)))
        return (x+r*sin(a),d+r*cos(a),z),swatch(lace,.5+.45*sin(a*3),v)
    grid('Pleated cuff',66,6,cuff,0,True)
    x,d,z=arm(579)
    lathe('Palm',[(x+q*dx,d+c,z+h,w,b) for dx,c,h,w,b in [(0,0,-14,14,13),(2,1,16,11,11),(8,5,38,16,12),(13,8,55,16,10),(14,8,62,9,6)]],skin,1)
    for j in range(4):
        f=q*(j*6-8)
        strand('Finger',[(x+q*11+f,d+7+j*1.2,z+49,5),(x+q*20+f,d+9+j,z+70,4.4),(x+q*17+f,d+13,z+86-j*2,3.5),(x+q*11+f,d+14,z+92-j*2,1)],skin,1,8,.9)
    strand('Thumb',[(x,d+7,z+30,8),(x-q*7,d+14,z+48,6),(x-q*5,d+18,z+64,3)],skin,1)
group('06  /  Riding cloak')
# Tailored panels. Angular opening runs from the throat to behind the elbow.
def mantle(name,length,k,box,overlay=0):
    for q in [-1,1]:
        def point(u,v):
            start=.015+1.25*(v**.79)
            a=q*(start+(pi-start)*u)
            r=76+151*v**.65+75*v**2+overlay
            w=sin(9*a+.86*v)*15*v+sin(21*a)*3*v
            x=(r+w)*sin(a);d=(83+137*v+w+overlay)*cos(a)-v**2*197
            z=260+length*v*(.68+.32*u)+v**3*(17*sin(a*5)+11*cos(a*11)+6*sin(a*31)+5*sin(a*62)+2*sin(a*127))
            return (x,d,z),swatch(box,.5+.45*sin(a*2.5),v)
        grid(name,160,29,point,k)
mantle('Mantle lining',610,2,(256,372,38,67))
mantle('Madder velvet',583,0,(248,379,42,69),5)
for q in [-1,1]:
    def capelet(u,v):
        a=q*(.04+.92*v+(pi-.04-.92*v)*u)
        r=80+132*v**.68+6*cos(11*a)*v
        x=r*sin(a);d=(99+123*v+8*sin(9*a)*v)*cos(a)-61*v
        z=246+225*v+v*v*(21*cos(4*a)+6*sin(a*19)+3*cos(a*65))
        return (x,d,z),swatch((266,355,48,55),.5+.43*sin(4*a),v)
    grid('Shoulder cape',124,18,capelet)
    strand('Collar roll',[(0,94,281,6),(q*43,79,258,17),(q*83,40,247,20),(q*98,-12,247,16),(q*67,-62,255,15),(0,-76,263,11)],wine,0,14)
group('07  /  Ribbons')
for z,d,scale in [(282,106,1),(443,67,.67)]:
    for q in (-1,1):
        oval('Bow',q*30*scale,d,z+9*scale,31*scale,14*scale,16*scale,(316,301,25,19))
        strand('Ribbon end',[(q*8,d+6,z+2,7*scale),(q*20*scale,d,z+25*scale,12*scale),(q*35*scale,d-1,z+56*scale,14*scale),(q*46*scale,d,z+74*scale,9*scale)],jet,0,12,.23)
    oval('Rosette',0,d+11,z,13*scale,10*scale,15*scale,(357,281,23,23))
group('08  /  Curls')
oval('Hair mass',0,-22,145,99,73,102,hair)
for side in [-1,1]:
    for j in range(7):
        strand('Ear lock',[(side*54,36,74,13),(side*80,46-j*6,117,15),(side*(80+j*2),41-j*7,159,14),(side*(75+j*4),44-j*7,199,11),(side*(91+j*4),42-j*4,227+2*j,8),(side*(109+j*4),49-j*3,246+4*j,5),(side*(117+j*6),45-j*4,239+4*j,.13)],hair,2 if j in [4,6] else 0,12,.7)

for q in [-1,1]:
    for j in range(11):
        t=j/10
        m=1 if q==-1 else .88
        x=70+j*.6
        def lockrow(X,D,Z,W):return (q*X,D,Z,W)
        rows=[lockrow(55,9-j*5,97,8),lockrow(x,11-j*5,169,13),
              lockrow(x+7*sin(j),6-6*j,199,12+j%3),
              lockrow(101+12*sin(j*3),39-7*j,226+j*2,11),
              lockrow(139+j*6,21-10*j-32*m,260+26*sin(j*1.4),10),
              lockrow(175+8*j+21*sin(j),-67-j*16,336+35*sin(j),9),
              lockrow(158+7*j,-149-j*13,366+43*cos(j*2.4),6),
              lockrow(180+7*j,-152-j*12,410+34*cos(j*2.4),.1)]
        strand('Wind curl',rows,hair,2 if j in (4,8) else 0,10,.54)
        strand('Flyaway',[(X+q*16*sin(i+j),D+6,Z+14*sin(i*2+j),w*.14) for i,(X,D,Z,w) in enumerate(rows)],hair,0,6,.8)
    for j in range(6):
        f=j/5
        strand('Ringlet',[(q*61,51,158,4),(q*84,47,208,7),(q*(108+7*j),61-8*j,242+j*7,6),(q*(138+11*j),55-16*j,250+15*j,5),(q*(159+10*j),32-23*j,271+18*j,4),(q*(149+8*j),26-26*j,293+18*j,3),(q*(125+9*j),28-21*j,297+16*j,2),(q*(123+7*j),35-18*j,283+13*j,1.5),(q*(132+8*j),46-22*j,279+14*j,.16)],hair,0,8,.68)
    for j in range(5):
        strand('Loop',[(q*96,-31,194,3),(q*136,-60,223+14*j,3),(q*(185+13*j),-117,219+23*j,5),(q*(205+12*j),-171,235+15*j,5),(q*(195+11*j),-212,281+21*j,3),(q*207,-232,307+27*j,2),(q*193,-224,287+27*j,.1)],hair,0,9,.8)
    for j in range(3):
        strand('Temple',[(q*52,61,85,14),(q*71,49,137,14),(q*(64+j*9),55,183,9),(q*(78+j*8),55,215,8),(q*(69+9*j),66,249+j*8,6),(q*(93+j*8),88,272+j*6,.1)],hair,0,12,.44)
    for j in range(3):
        strand('Fringe',[(q*(j*15+8),55,66,16),(q*(j*15+12),77-j*5,98,15),(q*(j*19+13),79-j*6,122,10),(q*(j*20+8),83-j*6,145-j*6,1)],hair,0,14,.52)
strand('Parting',[(0,62,58,16),(0,82,101,15),(-4,85,134,9),(2,85,154,.05)],hair)
group('09  /  Hood')
# Horseshoe-shaped arch at the opening closes at the back seam.
def hood(u,v):
    a=(u-.5)*pi
    width,top,base,depth=lerp([(144,34,186,131),(136,23,208,93),(132,11,221,46),(126,1,225,-14),(124,11,223,-63),(121,24,237,-98),(105,84,236,-118),(70,124,251,-148),(1,235,246,-167)],v)
    x=sin(a)*(width+8*sin(v*12+cos(a)*3))
    d=depth-(1-v)**3*121*abs(sin(a))**2+sin(6*v+3*a)*5
    z=top+(base-top)*((1-cos(a))*(1-.65*(1-v)**6)+abs(sin(a))**1.21*.65*(1-v)**6)+4*sin(7*a+11*v)*sin(pi*v)
    return (x,d,z),swatch((271,354,48,59),.5+.44*sin(1.7*a+v),v)
grid('Hood crown',84,48,hood)
for q in [-1,1]:
    def flap(u,v):
        (x,d,z),_=hood(.5+q*.5,u)
        return (x*(1-v)+q*(50+31*sin(u*pi))*v,d*(1-v)+v*(76-183*u),z*(1-v)+v*(263-11*sin(pi*u))),swatch(wine,u,v)
    grid('Hood fall',48,14,flap)
for i,(box,width,k) in enumerate([(wine,7,2),(red,5,0)]):
    pts=[]
    for j in range(37):
        (x,d,z),_=hood(j/36,0)
        pts.append((x,d+4,z-i*4,width))
    strand('Bias binding',pts,box,k,10,.84,80)

# Retain a slight contrapposto in the neutral pose.
for ob in list(scene.objects):
    group_id=int(ob.users_collection[0].name[:2])
    for vert in ob.data.vertices:
        x,y,h=vert.co*1000;z=1245-h
        if (group_id==1 and ob.name!='Neck') or (group_id==8 and ob.name.startswith(('Fringe','Parting','Temple'))):
            x*=1.065
            y=y*1.055-14
            z=(z-137)*1.065+140
        if group_id==4:
            a=min(1,max(0,(z-845)/275))
            x+=a*(7 if x>0 else -23)
            y+=a*(27 if x>0 else 4)
            if x<0:y-=max(0,-y-82)*.30
            if z>1125:
                y-=max(0,1-abs(z-1210)/85)*6
        if group_id==5:
            s=max(0,min(1,(z-390)/236))
            x+=s*(26 if x>0 else -30)
            y-=s*(59 if x>0 else 19)
        if group_id==6 and ob.name.startswith('Mantle lining'):
            z+=max(0,z-460)*.095
        if group_id==3:
            z+=max(0,z-450)*.011
        vert.co=world((x,-y,z))
group('10  /  Studio')
data=bpy.data.cameras.new('Orthographic');data.type='ORTHO';data.ortho_scale=1.41
cam=bpy.data.objects.new('Camera',data);col.objects.link(cam)
scene.camera=cam
scene.render.resolution_x=1050 if final else 510
scene.render.resolution_y=1500 if final else 730
scene.render.resolution_percentage=100
for angle,name in [(0,'front'),(40,'turn'),(72,'side')]:
    a=math.radians(angle)
    cam.location=(-4*sin(a),-4*cos(a),.84)
    cam.rotation_euler=(Vector((0,0,.627))-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)
if final:
    scene.render.filepath='//camera.png'
    for a in bpy.context.screen.areas:
        if a.type=='VIEW_3D':
            a.spaces.active.region_3d.view_perspective='CAMERA'
            a.spaces.active.overlay.show_overlays=False
            a.spaces.active.shading.color_type='TEXTURE'
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'RedHood.blend'))
    bpy.ops.object.select_all(action='DESELECT')
    parts=[ob for ob in scene.objects if ob.type=='MESH']
    for ob in parts:ob.select_set(True)
    bpy.context.view_layer.objects.active=parts[0]
    bpy.ops.object.join()
    ob=bpy.context.object;ob.name='RedHood';ob.data.materials.clear()
    bpy.ops.export_scene.gltf(filepath=str(project/'assets/character/red_hood_study.glb'),use_selection=True,export_materials='NONE',export_animations=False)

