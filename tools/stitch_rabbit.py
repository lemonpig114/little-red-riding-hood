"""Stitched cottontail. Blender 5 background build. -- [alert|load|flight|all] [pixels]"""
from pathlib import Path
import bpy, sys, math, numpy as np
from mathutils import Vector as V, Matrix
from math import sin,cos,pi,sqrt
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
out=Path(__file__).resolve().parents[1]/'art/enemies/stitch'
out.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.render.engine='CYCLES'
sc.cycles.samples=10
sc.cycles.max_bounces=3
sc.cycles.use_denoising=True
sc.render.resolution_percentage=100
sc.render.resolution_x=int(args[1]) if len(args)>1 else 1200
sc.render.resolution_y=int(sc.render.resolution_x*.80)
sc.render.image_settings.file_format='PNG'
sc.render.image_settings.color_mode='RGB'
sc.render.film_transparent=False
sc.view_settings.view_transform='AgX'
sc.view_settings.look='AgX - Medium High Contrast'
sc.world=bpy.data.worlds.new('Linen')
sc.world.use_nodes=True
sc.world.node_tree.nodes.get('Background').inputs[0].default_value=(.55,.61,.73,1)
sc.world.node_tree.nodes.get('Background').inputs[1].default_value=.55
sc.render.use_persistent_data=False
sc.render.use_file_extension=True
bpy.context.preferences.filepaths.save_version=0
def mat(name,rgb,rough=.8,spec=.2):
    m=bpy.data.materials.new(name);m.diffuse_color=(*rgb,1);m.use_nodes=True
    n=m.node_tree.nodes.get('Principled BSDF')
    n.inputs['Base Color'].default_value=(*rgb,1)
    n.inputs['Roughness'].default_value=rough
    n.inputs['Specular IOR Level'].default_value=spec
    return m
hair=mat('Agouti | guard hairs',(.35,.22,.13))
tone=hair.node_tree.nodes.new('ShaderNodeVertexColor');tone.layer_name='Pigment'
hair.node_tree.links.new(tone.outputs[0],hair.node_tree.nodes['Principled BSDF'].inputs[0])
cream=mat('Ivory',(.79,.63,.45))
rim=mat('Lid | umber',(.041,.017,.015))
dark=mat('Velvet',(.022,.009,.01))
iris=mat('Burnt copper',(.265,.051,.014),.29,.3)
pupil=mat('Obsidian',(.006,.002,.003),.16,.33)
linen=mat('Unbleached paper',(.44,.392,.33))
thread=mat('Oxblood thread',(.23,.009,.012))
pink=mat('Ear | muted rose',(.32,.115,.089))
nose=mat('Nose leather',(.116,.042,.035))
whisk=mat('Vibrissae',(.35,.23,.15))
def link(obj):
    col.objects.link(obj);return obj
def mesh(name,v,f,m):
    data=bpy.data.meshes.new(name);data.from_pydata(v,[],f);data.update()
    ob=link(bpy.data.objects.new(name,data))
    if m:data.materials.append(m)
    for p in data.polygons:p.use_smooth=True
    return ob
def oval(name,p,r,m=None,rot=0):
    if isinstance(m,float):rot,m=m,None
    p=V(p);verts=[];faces=[]
    R=Matrix.Rotation(rot,3,'Y') if isinstance(rot,(int,float)) else rot
    for i in range(19):
        a=pi*(i+.0001)/18.0002
        for k in range(32):
            u=k*pi/16
            verts.append(p+R@V((r[0]*sin(a)*cos(u),r[1]*sin(a)*sin(u),r[2]*cos(a))))
            if i:
                j=i*32+k;h=i*32+(k+1)%32
                faces.append((j-32,j,h,h-32))
    return mesh(name,verts,faces,m)
def linkbone(a,b,r,w=None,extra=.02):
    a,b=V(a),V(b);v=b-a
    return oval('Muscle',(a+b)*.5,(r,w or r,v.length*.5+extra),None,v.to_track_quat('Z','Y').to_matrix())
def cord(name,pts,r,m,ends=None):
    d=bpy.data.curves.new(name,'CURVE');d.dimensions='3D';d.resolution_u=5;d.bevel_depth=r;d.bevel_resolution=2
    spline=d.splines.new('BEZIER');spline.bezier_points.add(len(pts)-1)
    for i,(q,p) in enumerate(zip(spline.bezier_points,pts)):
        q.co=p;q.handle_left_type='AUTO';q.handle_right_type='AUTO';q.radius=ends[i] if ends else 1.
    o=link(bpy.data.objects.new(name,d));o.data.materials.append(m)
def unit(v):return v/np.maximum(np.linalg.norm(v,axis=1,keepdims=True),1e-7)
def colorize(data,cols):
    attr=data.color_attributes.new(name='Pigment',type='FLOAT_COLOR',domain='POINT')
    attr.data.foreach_set('color',np.column_stack([cols,np.ones(len(cols))]).astype('f').ravel())
def coat(ob,tag,count):
    data=ob.data
    xyz=np.empty(3*len(data.vertices),'f');norm=xyz.copy()
    data.vertices.foreach_get('co',xyz);data.vertices.foreach_get('normal',norm)
    xyz=xyz.reshape(-1,3);norm=norm.reshape(-1,3)
    def paint(xyz,n):
        x,y,z=xyz.T; nx,ny,nz=n.T
        val=np.clip(.55-.34*nz-.17*np.sin(3*x+z*4)+.05*np.cos(24*x+z*19),0,1)
        pale=np.clip((-nz-.09)*1.4,0,1)
        if tag=='Mask':
            dx=x-H.x;dz=z-H.z
            pale=np.maximum(pale,np.clip((-dz-.065)*9,0,1))
            eye=np.sqrt(((dx+.096)/.151)**2+((dz-.082)/.121)**2)
            pale=np.maximum(pale,np.clip(1.6-eye,0,1))
            val*=1-.9*np.exp(-((dx+.19+dz*.48)/.10)**2)
            pale*=np.clip(1.3-5*(dz-.1),.12,1)
        if tag=='Bib':pale=np.maximum(pale,np.clip((-x-.60)*3.4,0,1)*np.clip(.85-nz,0,1))
        if tag=='Scut':pale=np.maximum(pale,.67)
        if tag=='Paw':pale=np.maximum(pale,np.clip((.22-z)*6,0,.9))
        if tag=='Ears':
            progress=(xyz-np.array(earbase))@np.array(earaxis)
            pale*=.06
            val=.35+.1*np.sin(progress*6)
        if tag in ('Bib','Haunch'):val*=np.clip(.97-.87*np.maximum(0,nz),.08,1.)
        val=val[:,None];pale=pale[:,None]
        shade=1.
        if tag=='Ears':shade=np.clip(1.-(progress[:,None]/earlen-.75)*5,.155,1.)
        return shade*(((1-val)*[.112,.071,.058]+val*[.56,.39,.249])*(1-pale)+pale*[.88,.751,.565])
    colorize(data,paint(xyz,norm));data.materials.append(hair)
    data.calc_loop_triangles()
    idx=np.empty(len(data.loop_triangles)*3,'i');data.loop_triangles.foreach_get('vertices',idx)
    faces=idx.reshape(-1,3);tri=xyz[faces]
    areas=np.linalg.norm(np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]),axis=1)
    f=faces[rng.choice(len(faces),count,p=areas/areas.sum())]
    uv=rng.dirichlet([1,1,1],count)[:,:,None]
    p=(xyz[f]*uv).sum(1);n=unit((norm[f]*uv).sum(1))
    flow=np.tile([.82,0.,-.47],(count,1))
    if tag=='Mask':flow[:,2]=np.where(p[:,2]>H.z,.41,-.33)
    if tag=='Ears':flow[:]=earaxis
    if tag=='Paw':flow[:]=[-.23,0,-1.]
    if tag=='Scut':flow[:]=[1.,0,.56]
    flow+=rng.normal(0,.13,flow.shape)
    d=unit(flow-(flow*n).sum(1,keepdims=True)*n)
    width=rng.uniform(.0014,.0048,(count,1))
    cross=unit(np.cross(d,n))*width
    size={'Mask':.027,'Bib':.057,'Haunch':.05,'Paw':.028,'Scut':.078,'Ears':.022}[tag]
    length=rng.uniform(.52,1.35,(count,1))*size
    if tag=='Mask':
        distance=np.hypot((p[:,0]-H.x+.098)/.097,(p[:,2]-H.z-.078)/.076)
        length*=np.clip((distance-.87)*3,0.,1.)[:,None]
    root=p-.003*n
    tip=p+(d+n*rng.uniform(.18,.49,(count,1)))*length
    mid=p+(.5*d+.24*n)*length
    pts=np.stack((root-cross,root+cross,mid+cross*.7,mid-cross*.7,tip),axis=1)
    indices=(np.arange(count)[:,None,None]*5+np.array([[0,1,2],[0,2,3],[3,2,4]])).astype('i')
    fur=bpy.data.meshes.new(tag+' | Fur')
    fur.vertices.add(count*5);fur.vertices.foreach_set('co',pts.astype('f').ravel())
    fur.loops.add(count*9);fur.loops.foreach_set('vertex_index',indices.ravel())
    fur.polygons.add(count*3);fur.polygons.foreach_set('loop_start',np.arange(0,count*9,3,dtype='i'))
    fur.update()
    cols=paint(p,n)*rng.uniform(.38,1.52,(count,1))
    colorize(fur,(cols[:,None,:]*np.array([.72,.72,.95,.95,1.29])[None,:,None]).reshape(-1,3))
    fur.materials.append(hair)
    link(bpy.data.objects.new(tag+' | directional coat',fur))
def sculpt(objs,tag,count):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:o.select_set(True)
    o=objs[0];bpy.context.view_layer.objects.active=o
    if len(objs)>1:bpy.ops.object.join()
    o.name=tag;o.data.remesh_voxel_size=.009 if tag=='Mask' else .014
    bpy.ops.object.voxel_remesh()
    mod=o.modifiers.new('Blend','SMOOTH');mod.factor=.87;mod.iterations=5
    bpy.ops.object.modifier_apply(modifier=mod.name)
    for face in o.data.polygons:face.use_smooth=True
    coat(o,tag,count)
    return o

def make_ear(s,angle,lateral,length):
    global ET,earaxis,earbase,earlen
    base=H+V((.104,s*(.145 if angle>1. else .12),.17))
    axis=V((sin(angle),lateral,cos(angle))).normalized()
    side=V((axis.z,0,-axis.x)).normalized()
    front=axis.cross(side)*s
    earaxis=list(axis);earbase=list(base);earlen=length
    def point(t,w,depth):
        return base+axis*(length*t)+side*(w+.067*sin(pi*t)-.054*t*t)+front*(depth+.09*t*t)
    def width(t):
        return .041*(1-t)+.132*sin(pi*t)**.54
    # One continuous folded shell. Raised cartilage lips shade a recessed bowl.
    def shell(t,w,back=False):
        arch=sin(pi*t)**.58
        fold=.018*cos(t*14+w*2)*max(0.,1.-t*2)
        return point(t,w*width(t),arch*(.109*w*w+fold+.011*w*cos(5*t)+(-.029 if back else 0)))
    vs=[];fs=[];colors=[]
    N=96;M=49
    for j in range(N+1):
        t=j/N
        for i in range(M*2):
            back=i>=M
            w=(i if not back else 2*M-1-i)*2/(M-1)-1
            vs.append(shell(t,w,back))
            edge=abs(w)
            g=min(1.,edge**2*.55+abs(t-.52)**2*2+.16*rng.random())
            ink=np.array([.32,.205,.127]) if back else (1-g)*np.array([.255,.078,.061])+g*np.array([.68,.378,.216])
            if not back:
                vein=abs(w+.21*sin(6*t)-.10)
                ink*=1-.27*math.exp(-vein**2*1000)*sin(pi*t)
            if not back:
                for jv in range(6):
                    root=.23+.084*jv
                    u=(t-root)/.215
                    if 0<u<1:
                        path=.10-.21*sin(6*root)+(-1)**jv*(u*.73+.035*sin(u*7))
                        ink*=1-.22*(1-u)*math.exp(-((w-path)/.035)**2)
                ink=ink*(1-.46*edge**5)+np.array([.83,.63,.43])*.46*edge**5
            colors.append(ink*max(.14,1.-max(0.,t-.79)*5.8)*(1.-.17*rng.random()))
            if j:
                a=j*M*2+i;b=j*M*2+(i+1)%(M*2)
                face=(a-M*2,b-M*2,b,a)
                fs.append(face if s<0 else face[::-1])
    o=mesh('Folded pinna',vs,fs,hair);colorize(o.data,np.array(colors))
    for m in [-1,1]:
        cord('Cartilage',[shell(t,m*(.39+.33*t)) for t in [.08,.17,.27,.38,.51,.62]],.009,pink,[.01,.98,1,.51,.2,.01])
    for k in range(230):
        t=rng.uniform(.081,.90)
        w=rng.choice([-1,1])*rng.uniform(.76,1.)
        r=shell(t,w)
        vec=axis*rng.uniform(.019,.055)-side*w*rng.uniform(.006,.039)
        cord('Inner fringe',[r,r+vec*.56+front*.009,r+vec+front*.011],rng.uniform(.00045,.0012),cream,[.7,1.,.025])
    vs=[];fs=[];colors=[]
    for i in range(11200):
        back=i<5900
        t=rng.uniform(.025,.995)
        w=rng.uniform(-1,1) if back or i%5==0 else rng.choice([-1,1])*rng.uniform(.76,1.)
        r=shell(t,w,back)
        wide=side*rng.uniform(.0006,.00185)
        d=front*(-1 if back else 1)
        fluff=not back and (abs(w)>.72 or t<.26)
        strand=rng.uniform(.013,.043) if fluff else rng.uniform(.012,.031)
        step=axis+side*(rng.normal(0,.2)-w*(.48 if fluff else .15))
        tip=r+(step+d*.32)*strand
        vs.extend((r-wide,r+wide,tip));fs.append((3*i,3*i+1,3*i+2))
        c=np.array([.72,.53,.34] if fluff else [.37,.235,.164])*rng.uniform(.58,1.39)*max(.09,1.-max(0.,t-.8)*6.)
        colors.extend([c*.7,c*.74,c*1.1])
    colorize(mesh('Ear down',vs,fs,hair).data,np.array(colors))

def face():
    parts=[oval('Cranium',H,(.379,.31,.337)),oval('Nasal bridge',H+V((-.206,0,-.046)),(.283,.237,.19),-.51),
           oval('Jaw',H+V((-.21,0,-.171)),(.218,.21,.119))]
    for s in [-1,1]:
        parts.append(oval('Jowl',H+V((-.088,s*.119,-.09)),(.242,.189,.221)))
        parts.append(oval('Pad',H+V((-.367,s*.083,-.159)),(.117,.111,.109)))
    sculpt(parts,'Mask',25600)
    oval('Nose',H+V((-.484,0,-.137)),(.032,.071,.037),nose)
    for s in [-1,1]:
        oval('Nostril',H+V((-.502,s*.047,-.133)),(.011,.016,.012),dark)
        def pt(x,y,z):return H+V((x,s*y,z))
        cord('Cleft',[pt(-.505,.005,-.15),pt(-.486,.013,-.202),pt(-.451,.049,-.227)],.006,rim)
        # The eye is set into the side of the skull. Fur and lids overlap the globe.
        def ep(x,y,z):return pt(-.098+x,.28+y+.23*x,.078+z+.076*x)
        # A single glossy convex eye beneath the lids. Pigment follows the globe.
        lens=hair.copy();lens.name='Chestnut | corneal reflection'
        bs=lens.node_tree.nodes.get('Principled BSDF')
        bs.inputs['Roughness'].default_value=.175
        bs.inputs['Specular IOR Level'].default_value=.39
        vs=[];fs=[];colors=[]
        for j in range(35):
            r=(j+.001)/34.001
            for i in range(96):
                a=i*pi/48
                x=.082*cos(a)*r;z=.063*sin(a)*r*(1.-.23*cos(a)**2)
                vs.append(ep(x,.014+.044*(1-r*r),z))
                dist=math.hypot(x+.004,(z-.003)*1.09)
                lit=max(0.,.66-.48*sin(a))*(.72+.28*sin(39*a)**2)
                pigment=np.array([.008,.004,.004])+np.array([.112,.039,.011])*lit*min(1,max(0,(dist-.046)*275))*min(1,max(0,(.070-dist)*142))
                colors.append(pigment)
                if j:
                    h=j*96+i;l=j*96+(i+1)%96
                    face=(h-96,h,l,l-96)
                    fs.append(face if s<0 else face[::-1])
        colorize(mesh('Cornea',vs,fs,lens).data,np.array(colors))
        for k in [-1,1]:
            cord('Eyelid',[ep(-.085,.01,-.008),ep(-.061,.028,k*.039),ep(.002,.027,k*.057),ep(.056,.027,k*.042),ep(.084,.009,.001)],.006,rim,[.22,.82,1,.83,.06])
        for j in range(11):
            a=rng.uniform(-.33,.20)
            cord('Whisker',[pt(-.364,.184,-.13-j*.006),pt(-.446,.308,-.141-j*.006+a*.34),pt(-.55-rng.random()*.18,.52,-.164-j*.006+a)],.00235,whisk,[1,.66,.025])
def joint(a,b,upper,lower,sign):
    delta=b-a;span=delta.length
    u=delta.normalized()
    along=(span*span+upper*upper-lower*lower)/(2*span)
    return a+along*u+V((-u.z,0,u.x)).normalized()*sign*sqrt(max(.0001,upper*upper-along*along))
def rabbit(k):
    global H,rng
    rng=np.random.default_rng(88169)
    H=V([(-1.026,0,1.294),(-1.17,0,.862),(-1.41,0,1.24)][k])
    A=V([(-.576,0,.831),(-.607,0,.60),(-.81,0,1.09)][k])
    B=V([(.442,0,.76),(.443,0,.72),(.655,0,1.15)][k])
    chest=oval('Withers',A,(.458,.407,.49))
    flank=oval('Loin',B,(.612,.497,.642))
    mid=(A+B)*.5
    body=sculpt([chest,flank,oval('Back',mid+V((0,0,.082)),(.82 if k<2 else .96,.425,.477)),
          linkbone(A,H,.33,.301,.073),oval('Ruff',A+V((-.15,0,.126)),(.319,.329,.367))],'Bib',54800)
    sculpt([oval('Tail',B+V((.635,0,.043)),(.215,.179,.18),-.56),oval('Tail tip',B+V((.75,0,.092)),(.152,.12,.114),-.51)],'Scut',7400)
    face()
    for s in [-1,1]:
        make_ear(s,([.46,-.055],[1.15,.79],[1.35,1.105])[k][int(s>0)],(.49 if k==2 else .37 if k==1 else .245)*s,1.16 if s<0 else 1.014)
        hip=B+V((0,s*.30,.018))
        heel=V([(.666-.063*s,s*.36,.139),(.68-.052*s,s*.36,.129),(1.63+.047*s,s*.32,.725+.075*s)][k])
        knee=joint(hip,heel,.554,.576,-1)
        thigh=oval('Quadriceps',hip.lerp(knee,.34),(.378,.254,.492),(.49 if k<2 else -.06))
        sculpt([thigh,linkbone(hip,knee,.299,.213,.135),linkbone(knee,heel,.156,.128,.107),oval('Hock',heel,(.12,.104,.096))],'Haunch',23800)
        toe=heel+V((-.524,0,-.061) if k<2 else (.405,0,-.193+.042*s))
        shoulder=A+V((0,s*.246,.019))
        wrist=V([(-.533-s*.082,s*.262,.124),(-.773-s*.101,s*.258,.106),(-1.35+s*.125,s*.25,.593-s*.134)][k])
        elbow=joint(shoulder,wrist,.336,.446,1)
        foretip=wrist+V((-.238,0,-.048) if k==0 else ((-.236,0,-.03) if k==1 else (-.189,0,-.16)))
        paw=[linkbone(heel,toe,.084,.108,.048),linkbone(shoulder,elbow,.184,.146,.105),
             linkbone(elbow,wrist,.098,.092,.074),linkbone(wrist,foretip,.078,.093,.034)]
        for end in [toe,foretip]:
            for i in [-1,0,1]:
                q=end+V((.023*abs(i),i*.055,0))
                paw.append(oval('Digit',q,(.096,.043,.069)))
                oval('Claw',q+V((.086 if k==2 and end==toe else -.086,0,-.027)),(.034,.017,.018),rim)
        sculpt(paw,'Paw',16700)
    # Place the two stitches on the actual curved shoulder surface.
    for j in range(2):
        for d in [-1,1]:
            path=[]
            for i in range(7):
                u=i/6
                x=A.x-.022+.116*j+.061*(u-.5)
                z=A.z+.153+.049*j+.109*d*(u-.5)
                ok,q,_,_=body.ray_cast(V((x,-1,z)),V((0,1,0)))
                path.append(V((x,q.y-.016-.023*sin(pi*u),z)))
            cord('Mending',path,.009,thread,[.5,1,1,1,1,1,.5])
def camera(pos,focus,size):
    cam=link(bpy.data.objects.new('Plate',bpy.data.cameras.new('Ortho')))
    cam.location=pos;cam.rotation_euler=(V(focus)-V(pos)).to_track_quat('-Z','Y').to_euler()
    cam.data.type='ORTHO';cam.data.ortho_scale=size;sc.camera=cam
def light(pos,energy,size,colr):
    lamp=link(bpy.data.objects.new('Softbox',bpy.data.lights.new('Silk','AREA')))
    lamp.location=pos;lamp.data.energy=energy;lamp.data.size=size;lamp.data.color=colr
    lamp.rotation_euler=(V((0,0,.92))-V(pos)).to_track_quat('-Z','Y').to_euler()
col=sc.collection
light((-3,-4,6),550,4,(1,.859,.72))
light((2,2.6,4),685,3,(1,.88,.71))
mesh('Paper',[(-100,-100,0),(100,-100,0),(100,1000,0),(-100,1000,0)],[(0,1,2,3)],linen)
for k,name in enumerate(['alert','load','flight']):
    if args and args[0] not in ('all',name):continue
    col=bpy.data.collections.new(name)
    sc.collection.children.link(col)
    rabbit(k)
    centre=[(-.123,0,1.26),(-.16,0,.91),(.025,0,1.08)][k]
    camera([(-2.6,-10,2.46),(-4.85,-10,2.13),(-1.08,-10,2.89)][k],centre,[3.6,3.49,4.78][k])
    if k==0:
        cam0=sc.camera
        camera((-3.45,-10,2.8),(-.78,0,1.76),2.30)
        sc.render.filepath=str(out/'portrait.png')
        bpy.ops.render.render(write_still=True)
        sc.camera=cam0
    sc.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)
    col.hide_render=True;col.hide_viewport=True
    if k==0:hero=col;cam=sc.camera
if 'hero' in globals():
    hero.hide_render=False;hero.hide_viewport=False;sc.camera=cam
    sc.render.filepath='//alert.png'
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                area.spaces.active.region_3d.view_perspective='CAMERA'
                area.spaces.active.overlay.show_overlays=False
                area.spaces.active.shading.color_type='VERTEX'
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'Stitch.blend'),compress=True)
