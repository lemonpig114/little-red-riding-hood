"""Build the independent turntable model. Blender 5.2 -b -P build.py -- final"""
from pathlib import Path
import bpy,bmesh,math,random,sys
from math import sin,cos,pi,exp,sqrt
from mathutils import Vector
random.seed(156)
out=Path(__file__).resolve().parent
project=out.parents[2]/'godot_project'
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
        v*=1.15
        e.position=t;e.color=(v,v,v,1)
    link(dot.outputs['Value'],ramp.inputs[0])
    edges=node('LayerWeight',-650,-320)
    f=node('Math',-408,-320);f.operation='POWER';f.inputs[1].default_value=4
    link(edges.outputs['Facing'],f.inputs[0])
    mul=node('MixRGB',-70,100);mul.blend_type='MULTIPLY';mul.inputs[0].default_value=1
    dye=node('VertexColor',-500,600);dye.layer_name='Dye'
    shadow=node('MixRGB',-282,482);shadow.blend_type='MULTIPLY';shadow.inputs[0].default_value=1
    link(im.outputs[0],shadow.inputs[1]);link(dye.outputs[0],shadow.inputs[2])
    link(shadow.outputs[0],mul.inputs[1]);link(ramp.outputs[0],mul.inputs[2])
    ink=node('MixRGB',150,100);link(f.outputs[0],ink.inputs[0]);link(mul.outputs[0],ink.inputs[1]);ink.inputs[2].default_value=(.014,.007,.008,1)
    em=node('Emission',380);link(ink.outputs[0],em.inputs[0]);link(em.outputs[0],node('OutputMaterial',590).inputs[0])
    return m
mats=[material('01 • Gouache',0),material('02 • Porcelain',1),material('03 • Underfold',2)]
def grid(name,U,V,sample,k=0,closed=False):
    verts=[]; faces=[];uvs=[];colors=[]
    for j in range(V+1):
        for i in range(U+1):
            pos,(x,y),*shading=sample(i/U,j/V)
            shade=min(1.15,shading[0]) if shading else 1
            colors.append((shade/1.15,shade/1.15,shade/1.15,1))
            verts.append(world(pos));uvs.append((x/711+k,1-y/1245))
            a=len(verts)-1
            if i and j:faces.append((a-U-2,a-U-1,a,a-1))
    me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.update()
    dye=me.color_attributes.new(name='Dye',type='FLOAT_COLOR',domain='POINT')
    for item,c in zip(dye.data,colors):item.color=c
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
# V2. Tailor each garment in its own pattern space. Z increases towards the feet.
def sat(t): return max(0,min(1,t))
def smooth(t):
    t=sat(t)
    return t*t*(3-2*t)
def bell(x,c,w): return exp(-((x-c)/w)**2)
def fray(x,seed):
    t=seed+119*x
    return sin(t)*1.6+sin(t*2.32)*1.3+sin(t*.29+2)*2.6-8*max(0,cos(t*.62+sin(t*.29)))**14
def stitch(name,fn,n,r,box=line,k=0):
    # A narrow piping with a transported frame, including near vertical seams.
    points=[Vector(fn(i/n)) for i in range(n+1)]
    axes=[]
    b=Vector((0,1,0))
    for i,p in enumerate(points):
        t=(points[min(i+1,n)]-points[max(0,i-1)]).normalized()
        a=t.cross(b).normalized()
        if a.length<.1:a=t.cross(Vector((1,0,0))).normalized()
        b=a.cross(t).normalized()
        axes.append((a,b))
    def sample(u,v):
        j=round(v*n);a,b=axes[j]
        return points[j]+r*(a*cos(2*pi*u)+b*sin(2*pi*u)),swatch(box,u,v)
    grid(name,6,n,sample,k,True)
def edge(name,fn,n,width,box,k=0):
    def band(u,v):
        x,d,z=fn(u)
        return (x*(1-.018*v),d*(1-.018*v),z+width*(v-.24)),swatch(box,.5+.45*sin(u*21),v)
    grid(name,n,2,band,k)
brass=(356,281,11,11)
soot=(328,301,11,9)
smoke=(285,1100,11,61)
linen=(368,639,16,105)
charcoal=(292,580,43,129)
velvet=(261,358,28,32)
group('02  /  Bodice')
# A shaped waist and a V-shaped ivory panel edged with dark piping.
torso=[(0,d,z,w,r) for z,w,r,d in [(244,43,37,4),(270,84,44,2),(297,102,50,0),(325,96,56,1),(362,87,66,2),(390,82,65,2),(414,75,59,1),(439,68,51,0),(453,67,51,0)]]
lathe('Fitted doublet',torso,charcoal,uv=lambda a,v,p:(304+10*cos(4*a+v),389+33*v),n=56)
def plastron(u,v):
    x,d,z,w,h=lerp(torso[:8],v)
    a=(2*u-1)*(.71-.53*v+.11*sin(pi*v))
    return ((w+1.6)*sin(a),d+(h+2+1.5*cos(8*pi*u))*cos(a),z),(360+(2*u-1)*(11-5*v),570+v*118)
grid('Pleated bib',40,28,plastron)
for q in [-1,1]:
    stitch('Braid',lambda v:plastron(.5+.5*q,v)[0],28,2,soot)
    for j in range(6):
        x,d,z=plastron(.5+q*.49,.57+.067*j)[0]
        oval('Jet beads',x,d+2,z,2,2,2,brass,n=8)
for z in range(340,425,18):
    oval('Button',0,72-((z-366)*.058)**2,z,4,3,4.4,soot)
    oval('Pin',-1,75-((z-366)*.058)**2,z-1,1.3,1,1.5,brass,n=8)
lathe('Standing collar',[(0,6,z,w,h) for z,w,h in [(222,38,36),(234,36,37),(257,44,43),(278,54,49)]],linen,uv=lambda a,v,p:(355+26*sin(a),232+30*v))
def ruff(u,v):
    a=2*pi*u;r=44+5*cos(22*a)+7*v
    return (r*sin(a),6+r*cos(a),264-v*(32+6*sin(19*a)+4*cos(7*a))),swatch(lace,.5+.47*cos(10*a),1-v),.72+.25*v
grid('Neck ruff',144,6,ruff,0,True)
lathe('Satin belt',[(0,0,z,r,d) for z,r,d in [(427,74,58),(430,77,61),(440,74,58),(447,77,61),(455,79,63)]],jet,uv=lambda a,v,p:(310+16*sin(2*a),434+v*14))

# Successive skirts have independent gathers, high and low points and lining.
# UV bands stay in the same painted fabric instead of spanning adjacent trims.
group('03  /  Petticoat')
def tier(name,start,end,r0,r1,d0,d1,split,phase,kind,opening=0):
    black=kind in ('top','panel')
    n=212 if black else 196
    for q in [-1,1]:
        def point(u,v):
            gap=(.035+opening*v**1.34) if split else 0.
            a=q*(gap+u*(pi-gap))
            m=abs(a)
            t=a+.052*sin(4*a+phase)+.027*sin(7*a-phase)+.043*v*sin(a*3+phase)
            gathers=cos(17*t+phase+v*.53)+.36*cos(34*t+phase*2+.6*v)+.2*sin(11*a-phase+v)
            ripple=sin(31*t+phase+v*.73)
            if kind in ('flounce','linen'):
                gathers=gathers*.71+.57*ripple
            swing=sin(5*a+phase)+.53*sin(9*a-.38)+.33*sin(18*a-phase)
            drop=12*swing+fray(a,phase)*.72
            if black:
                drop+=16*sin(3*m+.4+phase)-24*bell(m,.41,.13)+22*bell(m,.94,.14)+fray(a*1.6,phase)*.9
                drop+=16*bell(m,1.45,.054)-19*bell(m,1.23,.028)
                if kind=='panel':drop-=45*cos(a)
                else:drop+=27*bell(m,.25,.083)-18*bell(m,.83,.27)
            elif kind=='linen':drop+=7*cos(2*a)
            elif kind=='lining':drop=drop*.52+9*cos(a)
            z=start+v*(end-start)+drop*v**3
            # Fit by absolute height so a cutaway above never exposes a floating rail.
            s=max(0,(z-start)/(end-start))
            if kind=='linen':s=s**1.33
            w=r0+(r1-r0)*s
            h=d0+(d1-d0)*s
            # Folds deepen near the floor. Bias the hem towards the train.
            fold=(8 if black else 10)*gathers*(.06+.94*v**1.45)
            if kind=='inset':fold*=.46
            if kind=='linen':
                w-=max(0,z-end)*.55
                h-=max(0,z-end)*.49
            if kind=='lining':fold*=.7
            back=max(0,(z-450)/440)
            x=(w+fold)*sin(a)-8*back**2
            d=(h+fold)*cos(a)-44*back**2
            if black:
                f=.5-.5*cos(5.3*t+.12*v)
                coord=(326-(20+40*v)*f,463+v*(184+11*sin(t*9))) if kind=='top' else (304-19*sin(3*t+1.2),501+v*135)
                shade=(.96 if kind=='top' else .57)+.1*gathers
                if kind=='top':shade-=.21*bell(v,.02,.093)
                else:shade+=.31*smooth((v-.68)*4.8)
            elif kind=='lining':
                coord=swatch((290,945,33,46),.5+.44*sin(6*t),v)
                shade=.28+.28*v+.046*gathers
            else:
                if kind=='flounce':coord=(377+24*sin(t*8+.3),740+v*40)
                elif kind=='linen':coord=(377+17*sin(t*6+.4),824+v*47)
                else:coord=(360+(5+15*v)*sin(6*t),521+v*186)
                shade=(.52+.58*smooth((v-.49)*2.47) if kind!='inset' else .87+.13*v)+.064*gathers
                if kind=='flounce':shade=.55+.47*smooth((v-.30)*2.15)+.09*gathers
                if kind=='inset':shade-=.17*bell(v,.045,.19)
            # Worn selvedge and a penumbra below each overhanging tier.
            shade-=.09*bell(v,.998,.018)
            if kind=='panel':shade-=.14*bell(z,693+16*sin(4*a),24)
            if kind=='linen':shade-=.13*bell(z,799+7*sin(5*a),21)
            return (x,d,z),coord,shade
        grid(name,n,23 if black else 14,point)
        border=lambda u:point(u,1)[0]
        edge('Turned hem',border,n,4 if black else 3,soot if black else lace,2)
        if black:
            stitch('Bound edge',lambda v:point(0,v)[0],32,1.65,soot)
            stitch('Worn seam',lambda v:point(.007,v)[0],32,.84,smoke)
            for s in [.082,.184,.326]:
                stitch('Gore seam',lambda v:point(s+.013*sin(v*3),v)[0],26,.93,soot,2)
        if kind=='inset':
            stitch('Gathering tape',lambda u:point(u,.976)[0],n,1.3,smoke)
        if kind!='lining':
            # Broken groups of punctures above the frayed edge.
            for j in range(20):
                u=random.uniform(.025,.63)
                for t in (u,u+.004):
                    x,d,z=point(t,random.uniform(.956,.995))[0]
                    s=random.uniform(1.2,2.5)
                    oval('Eyelet',x,d,z,s,s,s*random.uniform(1,2),soot,2,6)
tier('Smoked lining',700,917,107,220,80,170,False,1,'lining')
tier('Milk tea lace',662,884,112,252,89,211,False,3,'linen')
group('11  /  Apron')
tier('Gathered flounce',665,796,124,206,101,174,False,4,'flounce')
tier('Ivory front',445,718,69,179,53,151,False,.4,'inset')
group('12  /  Overskirt')
tier('Open train',451,808,72,246,56,210,True,1.6,'panel',.368)
tier('Split velvet',449,695,75,214,59,184,True,.1,'top',.201)

group('04  /  Boots and stockings')
for q in (-1,1):
    # Toe-out and weight shift: the rear leg bends, the planted leg stays straight.
    def leg(z):
        t=smooth((z-771)/238)
        return (q*(51+t*(40 if q<0 else 25)),q*(16+t*21)-18*bell(z,968,128))
    lathe('Wool stocking',[(*leg(z),z,r,r*.94) for z,r in [(607,48),(727,46),(780,40),(842,35),(895,30),(938,29),(972,26),(1050,23)]],(293,949,36,57))
    x0,d0=leg(1100)
    yaw=-.17 if q<0 else .48
    def foot(x,d,z):return (x0+x*cos(yaw)+d*sin(yaw),d0+d*cos(yaw)-x*sin(yaw),z)
    def ring(name,rows,box,k=0,n=34):
        def sample(u,v):
            z,r,h,dc=lerp(rows,v)
            a=(2*u-1)*pi
            return foot(r*sin(a),dc+h*cos(a),z),swatch(box,.5+.44*sin(a),v),.90+.10*cos(a)
        grid(name,n,len(rows)-1,sample,k,True)
    shaft=[(981,32,32,-9),(1006,33,33,-6),(1034,32,32,-4),(1090,27,28,-2),(1125,26,26,0),(1147,29,29,0),(1154,27,29,1),(1166,30,34,3),(1186,31,44,9),(1196,33,51,17),(1210,34,51,17)]
    ring('Soft leather',shaft,(298,1080,28,94))
    ring('Turnover',[(988,25,25,-9),(980,37,37,-9),(985,39,38,-9),(1002,35,36,-6),(1019,37,38,-6),(1023,37,38,-6)],(267,1003,20,31))
    # Closed heel, raised arch and broad rounded toe built on cross sections along the last.
    last=[(-39,0,1191,1214),(-35,24,1171,1223),(-19,32,1153,1225),(4,32,1148,1223),(24,30,1160,1216),(45,32,1181,1226),(65,36,1190,1233),(91,38,1193,1233),(109,33,1199,1233),(120,22,1205,1233),(125,0,1217,1228)]
    for sole in (False,True):
        def cross(u,v):
            d,w,top,bottom=lerp(last,v)
            a=2*pi*u;s=sin(a);c=cos(a)
            x=(w*(1.035 if sole else 1))*math.copysign(abs(s)**.77,s)
            if sole:z=bottom+5-6*math.copysign(abs(c)**.32,c)
            else:z=bottom-(bottom-top)*(.5+.5*math.copysign(abs(c)**.72,c))
            uv=(291+24*s,1202+18*sat((d-64)/56)) if d>60 and not sole else swatch(smoke,.5+.4*s,v)
            return foot(x,d,z),(swatch(soot,u,v) if sole else uv),.94+.10*c
        grid('Welt' if sole else 'Vamp',36,40,cross,2 if sole else 0,True)
    ring('Block heel',[(1220,31,26,-12),(1239,30,25,-12),(1245,29,24,-12),(1245,0,0,-12)],smoke,2)
    for z,r,dc in [(1042,34,-4),(1114,30,0)]:
        ring('Strap',[(z-9,r,r,dc),(z-7,r+1,r+1,dc),(z+7,r+1,r+1,dc),(z+9,r,r,dc)],soot)
        def buckle(dx,dz):return foot(q*(r*.87+dx*.39),dc+r*.51-dx*.85,z+dz)
        strand('Pewter buckle',[(*buckle(a,b),1.75) for a,b in [(-7,-9),(7,-9),(7,9),(-7,9),(-7,-9)]],brass,0,7,1,10)
    rows=[(1010,30),(1028,29),(1046,30),(1065,26),(1084,25),(1104,25),(1124,27),(1142,28),(1158,33),(1173,43),(1185,56),(1192,68)]
    for sign in [-1,1]:
        strand('Facing',[(*foot(sign*16,d-4,z),2.6) for z,d in rows],soot,0,7,1,16)
        for j,(z,d) in enumerate(rows[:-1]):
            nz,nd=rows[j+1]
            oval('Stud',*foot(sign*14,d,z),2.6,2.6,2.6,brass,0,6)
            strand('Lace',[(*foot(sign*14,d,z),1.7),(*foot(0,(d+nd)/2+5,(z+nz)/2+sign),1.65),(*foot(-sign*14,nd,nz),1.65)],soot,0,6,1,5)
        strand('Tie',[(*foot(a*sign,d,z),1.55) for a,d,z in [(0,36,1016),(20,36,1037),(24,32,1062),(14,40,1052),(0,36,1016),(12,38,1063),(19,37,1088)]],soot,0,6,1,24)
    stitch('Toe piping',lambda u:foot(36*sin(pi*(u-.5)),77,1227-34*cos(pi*(u-.5))**.69),22,1.1,soot)

group('05  /  Sleeves and hands')
for q in (-1,1):
    # The elbow hangs behind the wrist, the palm turns inward, fingers curl independently.
    armrows=[(81,0,286,26),(99,-2,321,36),(119,-8,368,39),(130,-10,413,32),(136,-9,431,34),(140,-4,451,32),(145,4,469,34),(150,13,490,39),(155,26,517,44),(158,34,536,41),(160,42,550,32),(161,46,558,19)]
    def sleeve(u,v):
        x,d,z,r=lerp(armrows,v);a=2*pi*u
        d+=v**2*(18 if q<0 else 29)
        f=cos(a*9+v*2)+.52*sin(a*15-2*v)+.42*sin(5*a+v*5)
        r+=f*(1+v*2.4)
        z+=v*v*(3*sin(4*a)+4*sin(9*a))
        return (q*(x+r*sin(a)),d+.95*r*cos(a),z),swatch((366,624,24,131),.5+.48*sin(3*a),v),.64+.31*smooth((v-.4)*2)+.055*f-.22*bell(v,1,.09)
    grid('Bishop sleeve',80,33,sleeve,0,True)
    def cuff(u,v):
        a=u*2*pi
        x,r,z=lerp([(160,22,551),(162,23,558),(163,19,565),(164,22,570),(168,28,589),(169,29,594)],v)
        r+=(1.8+v*2.5)*sin(13*a);d=(61 if q<0 else 72)+18*v
        return (q*(x+r*sin(a)),d+r*cos(a),z+v*(3*sin(13*a)+3*cos(4*a))),swatch(lace,.5+.44*sin(3*a),v),.83+.13*v+.065*sin(13*a)
    grid('Gathered cuffs',104,15,cuff,0,True)
    for v in [.12,.4,1.]:
        stitch('Cuff trim',lambda u:cuff(u,v)[0],100,1.3,smoke)
    d=79 if q<0 else 90
    def hand(x,y,z):return (q*(170+x*.81+y*.58),d+y*.81-x*.58,z)
    lathe('Glove palm',[(*hand(x,y,z),w,b) for x,y,z,w,b in [(0,-6,572,14,13),(1,0,594,12,12),(4,5,610,14,12),(8,9,627,19,14),(11,11,639,16,12),(12,11,644,10,8)]],(345,189,11,12),1)
    for j,length in enumerate([33,41,39,31]):
        x=-2+8.9*j;z=634+(3 if j==3 else 0)
        strand('Curved fingers',[(*hand(x+dx,10+dy,z+length*t),r) for dx,dy,t,r in [(0,0,-.13,5.3),(3+j,2,.34,4.6),(1+j,6,.74,4.1),(-5+j,12,1,2.6),(-7+j,13,1.04,.1)]],(345,185,12,13),1,10,.94,13)
    strand('Thumb',[(*hand(x,y,z),r) for x,y,z,r in [(-3,8,612,8),(-12,16,627,6),(-13,24,638,5),(-9,27,644,3),(-8,27,645,.1)]],skin,1)

# Each rail is a cut from the fastening across the shoulder to centre back.
# The lower front edge follows the sleeve, then streams past the elbow.
group('06  /  Cloak')
def spline(rows,t):
    s=t*(len(rows)-1);i=min(int(s),len(rows)-2);u=s-i
    p0,p1,p2,p3=[rows[j] for j in (max(i-1,0),i,i+1,min(i+2,len(rows)-1))]
    return tuple(.5*(2*b+(c-a)*u+(2*a-5*b+4*c-d)*u**2+(3*b-a-3*c+d)*u**3) for a,b,c,d in zip(p0,p1,p2,p3))
neck=[(0,98,277),(34,87,266),(69,63,258),(83,33,252),(90,0,251),(78,-39,254),(58,-64,258),(32,-75,258),(0,-79,258)]
shoulder=[(38,80,328),(81,84,311),(114,66,311),(125,41,316),(137,-1,322),(121,-54,320),(87,-80,321),(44,-98,320),(0,-110,320)]
elbow=[(89,103,439),(128,92,423),(159,72,422),(177,33,431),(181,-27,440),(170,-94,446),(123,-140,451),(70,-158,465),(0,-176,469)]
train=[(120,119,481),(170,107,478),(204,46,480),(234,-62,557),(260,-149,611),(244,-218,638),(175,-252,658),(92,-287,668),(0,-300,684)]
tips=[(143,130,517),(211,92,497),(248,-38,570),(351,-194,686),(317,-297,742),(297,-345,840),(233,-361,805),(120,-385,830),(0,-403,822)]
short=[(46,92,351),(96,101,374),(143,91,401),(177,61,424),(194,-6,449),(173,-92,466),(132,-148,480),(79,-180,486),(0,-195,475)]
for short_cut in [False,True]:
    if short_cut:group('13  /  Capelet')
    for q in (-1,1):
        rails=[neck,shoulder,short] if short_cut else [neck,shoulder,elbow,train,tips]
        n=256
        cuts=[[spline(r,i/n) for r in rails] for i in range(n+1)]
        def panel(u,v):
            a=pi*u
            x,d,z=spline(cuts[round(u*n)],v)
            f=cos(a*10+sin(a*3)+v*.86+q*.51)+.5*sin(17*a-2*v)+.34*cos(27*a+q)
            fold=f*v*(6 if short_cut else 12)
            extra=11 if short_cut else 1
            x+=sin(a)*(fold+extra)
            d+=cos(a)*(fold+extra)
            cut=fray(a,q)+fray(a*.7,7)*.8+6*sin(8*a+q)+4*cos(20*a)
            if not short_cut:
                cut+=32*bell(u,.18,.009)+29*bell(u,.372,.009)-23*bell(u,.515,.016)+40*bell(u,.64,.011)-26*bell(u,.7,.025)+7*sin(39*a)
                d-=v**3*22*sin(a*2)
                d-=smooth((v-.54)*2.2)*smooth((u-.18)*4)*(23+19*sin(13*a+v*4))
                cut+=22*bell(u,.584,.01)-18*bell(u,.605,.024)
            z+=v**5*cut
            coord=(273-23*v+16*cos(a*3+.38*v),331+47*v+8*sin(a*3+v)) if short_cut else (270-28*v+14*cos(4*a+.42*v),337+47*v+9*sin(a*4-.65))
            shade=.9+.085*f+.11*v if short_cut else .94+.085*f-.27*bell(v,.465,.146)-.12*smooth((u-.44)*3)+.15*v**4
            return (q*x,d,z),coord,shade
        name='Shoulder mantle' if short_cut else 'Trailing cloak'
        grid(name,n,22 if short_cut else 36,panel)
        edge('Ragged cloth edge',lambda u:panel(u,1)[0],n,4,velvet,2)
        stitch('Selvedge',lambda v:panel(0,v)[0],48,1.55,velvet,2)
        if short_cut:
            stitch('Bias seam',lambda u:panel(u,.83)[0],n,1.18,velvet,2)
        else:
            # The lining shows as a deep wine colour inside the train.
            def lining(u,v):
                (x,d,z),uv,s=panel(u,v)
                a=pi*u
                return (x-q*4*sin(a),d-4*cos(a),z+2+v**5*(4+10*sin(12*a))),uv,.45+.14*v
            grid('Oxblood lining',n,28,lining)
        for j in range(23):
            u=random.uniform(.018,.81)
            for t in [u,u+.005]:
                x,d,z=panel(t,random.uniform(.93,.993))[0]
                w=random.uniform(1,2.4)
                oval('Moth marks',x,d,z,w,w,w*random.uniform(1,2.3),velvet,2,6)
group('07  /  Fastenings')
for q in [-1,1]:
    strand('Folded collar',[(0,98,282,7),(q*38,89,267,14),(q*74,68,250,21),(q*97,17,244,21),(q*77,-54,246,18),(0,-84,255,13)],velvet,0,16)
    strand('Neck binding',[(0,109,281,2),(q*34,104,268,3),(q*73,84,254,4),(q*102,22,253,4),(q*90,-47,253,2)],velvet,2)
for z,d,scale in [(282,113,1),(442,68,.74)]:
    for q in (-1,1):
        def bow(u,v):
            a=2*pi*u
            x=5+54*v+5*sin(a)*v
            y=(6+6*v)*cos(a)+6*sin(4*v)
            h=(7+16*v)*sin(a)+v*(17 if q<0 else 15)
            return (scale*q*x,d+scale*y,z+scale*h),(348-44*v,286+11*v+9*sin(a)),.89+.14*cos(a)
        grid('Satin loop',32,12,bow,0,True)
        def end(u,v):
            x=6+v*24+(u-.5)*(10+14*v)
            return (q*x*scale,d+scale*(4+5*sin(pi*v)+2*sin(2*pi*u)),z+scale*(7+67*v+v**4*(6*u+3*cos(2*pi*u)))),swatch(soot,u,v),.79+.18*sin(2*pi*u)
        grid('Streamers',15,15,end)
    oval('Knot',0,d+12,z,14*scale,9*scale,15*scale,soot)
    if scale==1:
        oval('Antique bezel',0,d+20,z,11,4,12,brass)
        for j in range(12):
            t=j*pi/6
            oval('Filigree',12*cos(t),d+22,z+13*sin(t),2,2,2,brass,n=8)
        oval('Garnet',0,d+25,z,6,3.5,7,wine,2)
        oval('Gleam',-2,d+28,z-3,1.9,1,2.5,skin)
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
    width,top,base,depth=lerp([(149,35,190,144),(140,23,209,104),(133,10,221,49),(130,1,225,-14),(128,8,226,-72),(126,18,237,-110),(123,82,236,-139),(71,124,251,-154),(1,235,246,-167)],v)
    x=sin(a)*(width+8*sin(v*12+cos(a)*3))
    d=depth-(1-v)**3*121*abs(sin(a))**2+sin(6*v+3*a)*5
    z=top+(base-top)*((1-cos(a))*(1-.65*(1-v)**6)+abs(sin(a))**1.21*.65*(1-v)**6)+4*sin(7*a+11*v)*sin(pi*v)
    fold=(sin(9*a+v*11)+.65*cos(4*a-18*v))*sin(pi*v)
    x+=sin(a)*fold*5
    z-=cos(a)*fold*4
    d+=13*bell(v,.01,.145)*cos(a)-14*bell(v,.75,.06)*sin(a)**2
    return (x,d,z),(271+15*sin(2*a+v)-16*v,327+49*v+7*cos(2*a-v))
grid('Hood crown',84,48,hood)
stitch('Hood seam',lambda u:hood(u,.102+.023*sin(pi*u))[0],96,1.12,velvet,2)
stitch('Crown seam',lambda v:hood(.5,v)[0],52,1.12,velvet,2)
for q in [-1,1]:
    def flap(u,v):
        (x,d,z),_=hood(.5+q*.5,u)
        return (x*(1-v)+q*(50+31*sin(u*pi))*v,d*(1-v)+v*(76-183*u),z*(1-v)+v*(263-11*sin(pi*u))),swatch(wine,u,v)
    grid('Hood fall',48,14,flap)
for i,(box,width,k) in enumerate([(wine,5,2),(red,3.4,0)]):
    pts=[]
    for j in range(37):
        (x,d,z),_=hood(j/36,0)
        pts.append((x,d+4,z-i*4,width))
    strand('Bias binding',pts,box,k,10,.84,80)

# Bias the upper body forward over the planted boot without changing the face mesh.
for ob in list(scene.objects):
    group_id=int(ob.users_collection[0].name[:2])
    for vert in ob.data.vertices:
        x,y,h=vert.co*1000;z=1245-h
        if (group_id==1 and ob.name!='Neck') or (group_id==8 and ob.name.startswith(('Fringe','Parting','Temple'))):
            x*=1.065
            y=y*1.055-14
            z=(z-137)*1.065+140
        if group_id==5:
            t=smooth((z-412)/196)
            x+=t*(-18 if x<0 else 14)
            y+=t*(18 if x<0 else -19)
            z+=t*(10 if x<0 else -4)
        y-=smooth((876-z)/520)*22
        if group_id in (2,3,4,5,6,7,11,12,13):
            z+=17*smooth((z-302)/260)*(1-smooth((z-992)/174))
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
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'RedHood_v2.blend'))
    # Keep separate garment meshes in Godot. Dye contains hand-directed fold occlusion.
    for c in list(scene.collection.children):
        parts=[ob for ob in c.objects if ob.type=='MESH']
        if not parts:continue
        bpy.ops.object.select_all(action='DESELECT')
        for ob in parts:ob.select_set(True)
        bpy.context.view_layer.objects.active=parts[0]
        bpy.ops.object.join()
        ob=bpy.context.object;ob.name=c.name.split(' / ')[1].strip().replace(' ','_')
        ob.data.materials.clear()
        print(ob.name,len(ob.data.vertices))
    bpy.ops.object.select_all(action='DESELECT')
    for ob in scene.objects:ob.select_set(ob.type=='MESH')
    bpy.ops.export_scene.gltf(filepath=str(project/'assets/character/red_hood_v2.glb'),use_selection=True,
        export_materials='NONE',export_vertex_color='ACTIVE',export_animations=False)
