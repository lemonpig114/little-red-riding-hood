"""Blender 5.2. Build a posed study from the V3 source. Only writes V4 outputs."""
from pathlib import Path
from math import sin, cos, exp, pi, sqrt, radians
import sys
import bpy, bmesh
from mathutils import Vector

out = Path(__file__).resolve().parent
project = out.parents[2] / 'godot_project'
assets = project / 'assets/character'
final = 'final' in sys.argv
bpy.ops.wm.open_mainfile(filepath=str(out.parent / 'v3/RedHood_v3.blend'))
scene = bpy.context.scene
bpy.context.preferences.filepaths.save_version = 0
groups = {int(c.name[:2]):c for c in scene.collection.children}
for ob in list(groups[1].objects):
    bpy.data.objects.remove(ob,do_unlink=True)

def clamp(t): return min(1.,max(0.,t))
def ease(t):
    t=clamp(t)
    return t*t*(3-2*t)
def bell(t,c,r): return exp(-((t-c)/r)**2)
def xyz(x,d,z): return (x*.001,-d*.001,(1245-z)*.001)
def interp(rows,t):
    s=clamp(t)*(len(rows)-1)
    i=min(int(s),len(rows)-2)
    u=s-i
    a,b,c,d=[rows[max(0,min(j,len(rows)-1))] for j in range(i-1,i+3)]
    return tuple(.5*(2*y+(z-x)*u+(2*x-5*y+4*z-w)*u*u+(3*y-x-3*z+w)*u**3)
                 for x,y,z,w in zip(a,b,c,d))

# The same layered painting supplies both the wrapped UVs and Godot eye details.
image=bpy.data.images.load(str(assets/'red_riding_hood/头.png'))
image.pack()
porcelain=bpy.data.materials['02 • Porcelain'].copy()
porcelain.name='04 • Rose porcelain'
tree=porcelain.node_tree
pic=next(n for n in tree.nodes if n.type=='TEX_IMAGE')
pic.image=image
mix=tree.nodes.new('ShaderNodeMixRGB')
mix.location=(-410,365)
mix.inputs[1].default_value=(.86,.758,.715,1.)
mask=next(n for n in tree.nodes if n.type=='SEPARATE_COLOR')
dst=pic.outputs[0].links[0].to_socket
tree.links.new(mask.outputs[1],mix.inputs[0])
tree.links.new(pic.outputs[0],mix.inputs[2])
tree.links.new(mix.outputs[0],dst)

def surface(name,n,m,sample,tile):
    points=[]; faces=[]; coords=[]; colors=[]
    for j in range(m+1):
        for i in range(n):
            p,uv,dye,*alpha=sample(i/n,j/m)
            points.append(xyz(*p))
            coords.append((tile+uv[0]/179,1-uv[1]/256))
            colors.append((dye/1.15,alpha[0] if alpha else 1.,0.,1.))
            if j:
                a=j*n+i;b=j*n+(i+1)%n
                faces.append((a-n,b-n,b,a))
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(points,[],faces);mesh.update()
    layer=mesh.color_attributes.new(name='Dye',type='FLOAT_COLOR',domain='POINT')
    for item,c in zip(layer.data,colors):item.color=c
    uv=mesh.uv_layers.new()
    for loop in mesh.loops:uv.data[loop.index].uv=coords[loop.vertex_index]
    bm=bmesh.new();bm.from_mesh(mesh)
    bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=.0000002)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    bm.to_mesh(mesh);bm.free()
    for f in mesh.polygons:f.use_smooth=True
    obj=bpy.data.objects.new(name,mesh);groups[1].objects.link(obj)
    mesh.materials.append(porcelain)

# z, half-width, forward point, occiput, height gained under the mandible.
# The back of each jaw loop returns towards the base of the ear, not the chin.
profile=[
    (44,0,36,36,0),(50,41,77,-12,0),(66,68,101,-38,0),
    (91,82,115,-50,0),(116,87,120,-52,0),(136,86,121,-49,0),
    (146,81,121,-46,0),(157,79,120,-40,0),(166,78,120,-35,0),
    (174,76,121,-24,1),(183,72,120,-11,3),(191,68,118,2,6),
    (197,62,118,14,9),(203,56,117,26,12),(209,49,115,43,14),
    (216,36,115,61,13),(222,22,112,79,8),(225,11,109,92,4),
    (226,0,103,103,0)]
def skull(u,v):
    z,w,fore,rear,rise=interp(profile,v)
    a=(u-.5)*2*pi
    x=sin(a)*max(0,w);r=abs(x)
    c=cos(a);forward=max(c,0)
    z-=rise*(1-c)*.5
    # Rounded cheek, slightly flatter plane across the eyes, then a rising jaw.
    mid=.5*(fore+rear)
    d=mid+(fore-mid)*c
    d+=forward*(1-forward)*ease((z-76)/50)*(1-ease((z-183)/39))*19
    eye=bell(r,34,18)
    d+=forward**2*(
        -3.3*eye*bell(z,156,11)+1.8*eye*bell(z,146,6)
        +2.7*bell(r,42,22)*bell(z,177,13)
        +3.9*bell(r,0,7)*bell(z,173,15)+6.3*bell(r,0,7)*bell(z,184,5.5)
        -1.7*bell(r,0,5.5)*bell(z,191,3.9)
        +1.25*bell(r,0,10)*bell(z,201,3)+1.4*bell(r,0,8)*bell(z,207,2.8)
        -1.1*bell(r,0,11)*bell(z,212,2.1))
    # UV uses the unobstructed eye, avoiding fringe pixels in the frontal painting.
    px=137.8-min(r,70)*1.014
    py=115+(z-160)*1.015
    if z>188:
        px=131+x*.9
        py=162+(z-204)*.95
    px=min(144,max(67,px));py=min(168,max(44,py))
    eyes=ease((z-115)/10)*ease((188-z)/12)*ease((67-r)/8)
    mouth=ease((z-192)/6)*ease((217-z)/8)*ease((15-r)/6)
    coverage=(eyes+mouth)*ease((d-52)/22)
    shade=1.03-.13*(1-forward)-.07*ease((143-z)/15)
    return (x,d,z),(px,py),shade,coverage
surface('Sculpt | orbital rim, cheeks and jaw',160,118,skull,0)

# Neck slopes into the shoulder girdle; clavicular end is hidden in the bodice.
def neck(u,v):
    z,w,h,d=interp([(173,35,34,51),(195,32,31,50),(209,27,27,49),
                    (226,25.5,25,46),(244,26,24,42),(259,31,27,38),
                    (275,43,32,34),(288,55,36,29)],v)
    a=2*pi*u
    s=sin(a);c=cos(a)
    tendon=1.3*bell(abs(s),.8-.4*v,.14)*sin(v*pi)
    return ((w+tendon)*s,d+h*c,z),(74+9*s,182+v*19),.73+.18*v+.04*c
surface('Neck | taper and collar base',80,36,neck,2)

for q in (-1,1):
    def ear(u,v):
        a=2*pi*u
        w=sin(pi*v);axis=cos(pi*v)
        rim=2.6*bell(w,.87,.105)-2.7*bell(w,.36,.36)
        x=w*13*sin(a);y=w*21*cos(a)
        return (q*(84+x*.5+axis*8+rim),50-x*.86+axis*4,170+y-x*.25),(37-x*.77,120+y*.69),.99
    surface('Ear | helix',40,24,ear,1)

# S-curve from head through the planted foot. All related pieces share the same
# deformation so that piping, buttons, wrist and fingertips remain registered.
def pose(group,name,x,d,z):
    q=1 if x>=0 else -1
    if group in (1,8,9):
        if group==8:
            # Sweep the side locks behind the ears and let the silver ends curl in.
            if name.startswith(('Temple wave','Cheek wisp','Ear veil','Side part','Ear sweep')):
                d-=bell(z,169,32)*31
                x-=q*bell(z,169,31)*3
            if name.startswith(('Long fringe','Swept fringe','Split fringe')):
                d+=5.7*bell(z,118,31)
                z+=3*bell(x,0,37)
            loose=ease((abs(x)-105)/80)*ease((z-210)/110)
            d+=loose*(14*sin(z*.05)-7)
            z+=loose*11*sin(.08*x)
        if group==9:
            # Slightly closer framing at the temple.
            d-=ease((z-110)/80)*ease((d-50)/56)*10
        t=(1-ease((z-195)/88)) if group==1 else 1-ease((z-200)/148)
        a=.029*t
        d,z=45+(d-45)*cos(a)-(z-143)*sin(a),143+(d-45)*sin(a)+(z-143)*cos(a)
        x+=t*5
        d+=t*10
        z+=t*1.5
        return x,d,z
    if group==4:
        below=ease((z-828)/220)
        x+=below*(4 if q<0 else -2)
        d+=below*(-11 if q<0 else 7)
        # Relax the back knee, shape the calf and widen the contact at the soles.
        knee=bell(z,933,74)
        d+=knee*(15 if q<0 else -7)
        x+=knee*(9 if q<0 else -6)
        if q<0 and z>1060:
            x+=.16*(d+53)*ease((z-1060)/98)
        return x,d,z
    if group==2 and name.startswith(('Neck ruff','Standing collar')):
        # Lower the front lip of the ruffle; retain the upright nape.
        lip=ease((d+25)/99)
        z+=ease((289-z)/39)*(8+lip*8)
        x*=.87
        d=32+(d-32)*.89
    if group==7 and name.startswith(('Folded collar','Neck binding')):
        z+=5*ease((284-z)/35)
    chest=ease((z-233)/93)*(1-ease((z-372)/174))
    hip=ease((z-380)/191)*(1-ease((z-611)/281))
    weight=ease((z-234)/281)*(1-ease((z-622)/307))
    yaw=-.086*chest+.052*hip
    x,d=x*cos(yaw)+d*sin(yaw),d*cos(yaw)-x*sin(yaw)
    d+=6*chest-15*weight
    x+=13*weight
    z+=x*(-.102*chest+.048*hip)
    if group in (5,14,15):
        x-=q*bell(z,420,63)*9
        wrist=ease((z-451)/155)
        x+=wrist*(-17 if q<0 else -8)
        d+=wrist*(16 if q<0 else 5)
        z+=wrist*(6 if q<0 else 13)
        # Slight flexion at the wrist rather than straight extension of the forearm.
        if group in (14,15):
            flex=ease((z-595)/97)
            x-=q*flex*10
            d+=flex*(6 if q<0 else 12)
    if group in (3,11,12):
        train=ease((z-521)/373)
        d-=train*12
        x-=train*9
        z+=train*(4*sin(.028*x)+.035*d)
    if group==6:
        lift=ease((z-500)/220)*ease((-d+60)/210)
        d-=6*lift
        z-=lift*(26+17*sin(.047*x+.016*d))
    return x,d,z

# Close both sleeve heads with a soft gathered cap. Match the top ring of
# the existing bishop sleeve so the base outfit works without either cape.
for sleeve in list(groups[5].objects):
    if not sleeve.name.startswith('Bishop sleeve'):continue
    me=sleeve.data
    bm=bmesh.new();bm.from_mesh(me)
    rim=[e for e in bm.edges if e.is_boundary and min(v.co.z for v in e.verts)>.91]
    for lift,scale in [(.009,.94),(.008,.83),(.006,.62),(.004,.34),(.001,.04)]:
        new=bmesh.ops.extrude_edge_only(bm,edges=rim)['geom']
        verts=[v for v in new if isinstance(v,bmesh.types.BMVert)]
        center=sum((v.co for v in verts),Vector())/len(verts)
        for v in verts:
            v.co=center+scale*(v.co-center)+Vector((0,0,lift))
        rim=[e for e in new if isinstance(e,bmesh.types.BMEdge) and e.is_boundary]
    bmesh.ops.holes_fill(bm,edges=rim,sides=0)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    for f in bm.faces:
        if f.calc_center_median().z>.959:
            f.smooth=True
            for loop in f.loops:
                loop[bm.loops.layers.uv.active].uv=(.514,.51)
    bm.to_mesh(me);bm.free()

# Keep the Blender preview's ivory swatch clear of the painted eyelids.
# Godot consumes the longitudinal data in the vertex colours.
for obj in groups[8].objects:
    mesh=obj.data
    for loop in mesh.loops:
        c=mesh.color_attributes['Dye'].data[loop.vertex_index].color
        mesh.uv_layers.active.data[loop.index].uv=((318+10*c[1])/711,1-(89+19*c[2])/1245)

for number,group in groups.items():
    for obj in group.objects:
        if obj.type!='MESH': continue
        for vert in obj.data.vertices:
            x,y,h=vert.co*1000
            vert.co=xyz(*pose(number,obj.name,x,-y,1245-h))
        obj.data.update()
cam=scene.camera
scene.render.resolution_x=1050 if final else 560
scene.render.resolution_y=1500 if final else 800
scene.cycles.samples=5 if final else 2
for angle,name in [(0,'front'),(76,'side'),(40,'turn'),(40,'portrait')]:
    a=radians(angle)
    cam.location=(-4*sin(a),-4*cos(a),.91)
    cam.rotation_euler=(Vector((0,0,.627))-cam.location).to_track_quat('-Z','Y').to_euler()
    if name=='portrait':
        cam.data.ortho_scale=.64
        cam.location.z=1.31
        cam.rotation_euler=(Vector((-.045,0,1.054))-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)

cam.data.ortho_scale=1.41
cam.location.z=.91
cam.rotation_euler=(Vector((0,0,.627))-cam.location).to_track_quat('-Z','Y').to_euler()
if final:
    scene.render.filepath='//camera.png'
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'RedHood_v4.blend'))
    for ob in groups[15].objects:
        ob.hide_render=False
        ob.hide_set(False)
    for c in groups.values():
        parts=[ob for ob in c.objects if ob.type=='MESH']
        if not parts: continue
        bpy.ops.object.select_all(action='DESELECT')
        for ob in parts: ob.select_set(True)
        bpy.context.view_layer.objects.active=parts[0]
        if len(parts)>1: bpy.ops.object.join()
        ob=bpy.context.object
        ob.name=c.name.split('/')[1].strip().replace(' ','_')
        ob.data.materials.clear()
    bpy.ops.object.select_all(action='DESELECT')
    for ob in scene.objects: ob.select_set(ob.type=='MESH')
    bpy.ops.export_scene.gltf(filepath=str(project/'assets/character/red_hood_v4.glb'),use_selection=True,
        export_materials='NONE',export_vertex_color='ACTIVE',export_animations=False)
