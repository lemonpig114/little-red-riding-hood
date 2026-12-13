"""Blender 5.2: build V3 from the editable V2, preserving its face data."""
import bpy, bmesh, sys, math
from pathlib import Path
from math import pi, sin, cos, exp
from mathutils import Vector, Quaternion

out = Path(__file__).resolve().parent
project = out.parents[2] / 'godot_project'
final = 'final' in sys.argv
bpy.ops.wm.open_mainfile(filepath=str(out.parent / 'v2' / 'RedHood_v2.blend'))
scene = bpy.context.scene
bpy.context.preferences.filepaths.save_version = 0
groups = {int(c.name[:2]): c for c in scene.collection.children}
paint = bpy.data.materials['01 • Gouache']
skin = bpy.data.materials['02 • Porcelain']
# Blender needs only red for shading. Green and blue are Godot shader parameters.
for material in (paint,skin):
    tree=material.node_tree
    dye=next(n for n in tree.nodes if n.type=='VERTEX_COLOR')
    destination=dye.outputs[0].links[0].to_socket
    sep=tree.nodes.new('ShaderNodeSeparateColor')
    sep.location=(-475,760)
    tree.links.new(dye.outputs[0],sep.inputs[0])
    tree.links.new(sep.outputs[0],destination)
for ob in list(groups[8].objects):
    if ob.name != 'Hair mass':
        bpy.data.objects.remove(ob, do_unlink=True)
for ob in list(groups[5].objects):
    if ob.name.startswith(('Glove palm', 'Curved fingers', 'Thumb')):
        bpy.data.objects.remove(ob, do_unlink=True)
for i, name in [(14, 'OpenHands'), (15, 'Fists')]:
    groups[i] = bpy.data.collections.new(f'{i}  /  {name}')
    scene.collection.children.link(groups[i])

def sat(t): return min(1, max(0,t))
def smooth(t):
    t=sat(t)
    return t*t*(3-2*t)

def xyz(x,d,z):
    return (x*.001, -d*.001, (1245-z)*.001)

def spline(rows,t):
    k=sat(t)*(len(rows)-1)
    i=min(int(k),len(rows)-2)
    u=k-i
    a,b,c,d=[rows[max(0,min(j,len(rows)-1))] for j in range(i-1,i+3)]
    return .5*(2*b+(c-a)*u+(2*a-5*b+4*c-d)*u*u+(-a+3*b-3*c+d)*u**3)

# Vertex channels encode painted shade, transverse position and root-to-tip distance.
def surface(group,name,U,V,sample):
    vertices=[]; colors=[]; texels=[]; faces=[]
    for j in range(V+1):
        for i in range(U):
            p,uv,shade,w,t=sample(i/U,j/V)
            vertices.append(xyz(*p))
            colors.append((sat(shade/1.15),sat(w),sat(t),1.))
            texels.append((uv[0]/711+int(group!=8),1-uv[1]/1245))
            if j:
                a=j*U+i
                b=j*U+(i+1)%U
                faces.append((a-U,b-U,b,a))
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(vertices,[],faces)
    mesh.update()
    dye=mesh.color_attributes.new(name='Dye',type='FLOAT_COLOR',domain='POINT')
    for item,c in zip(dye.data,colors): item.color=c
    uv=mesh.uv_layers.new()
    for loop in mesh.loops: uv.data[loop.index].uv=texels[loop.vertex_index]
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    bm.to_mesh(mesh);bm.free()
    for face in mesh.polygons: face.use_smooth=True
    ob=bpy.data.objects.new(name,mesh)
    groups[group].objects.link(ob)
    mesh.materials.append(paint if group==8 else skin)

def path_frames(rows,segments,normal,twist):
    # Transport the frame around tight curls without flipping at inflections.
    P=[Vector(r) for r in rows]
    frames=[]
    depth=Vector(normal)
    for j in range(segments+1):
        t=j/segments
        pt=spline(P,t)
        tangent=(spline(P,t+.001)-spline(P,t-.001)).xyz.normalized()
        if j:
            depth=previous.rotation_difference(tangent) @ depth
        across=tangent.cross(depth).normalized()
        depth=across.cross(tangent).normalized()
        previous=tangent
        turn=Quaternion(tangent,twist*sin(t*pi*1.26))
        frames.append((pt.xyz,max(pt.w,.035),turn @ across,turn @ depth))
    return frames

def lock(name,rows,q,light=1,ratio=.41,twist=.5,view=None,fine=False):
    steps=(len(rows)-1)*(4 if fine else 6)
    frames=path_frames([(q*x,d+22,z,w) for x,d,z,w in rows],steps,view or (q*.74,.68,.035),twist*q)
    def point(u,v):
        c,r,a,b=frames[round(steps*v)]
        w=cos(2*pi*u); f=sin(2*pi*u)
        # Broad gently concave planes, round spine, knife-edge tips.
        y=ratio*(f+.14*cos(w*5.4+v*2)*abs(f))
        pos=c+r*(a*w+b*y)
        # Feed the roots below the crown, then widen the silhouette past the collar.
        x,d,z=pos
        mask=smooth((245-z)/44)*smooth((59-d)/47)*smooth((abs(x)-60)/40)
        pos.x*=1-.27*mask
        pos.z+=smooth((abs(x)-97)/62)*smooth((9-d)/108)*smooth((330-z)/85)*17
        shade=light*(.85+.15*smooth(v*3.6)+.037*sin(12*v+2*w)-.08*w*w)
        return pos,(326+w*6+3*sin(v*5),94+28*v),shade,.5+.5*w,v
    surface(8,name,8 if fine else 16,steps,point)

def wisp(rows,q,shade=1,**opts):
    lock('Flyaway',rows,q,shade,.64,.23,fine=True,**opts)

# Crown, split bangs and face-framing curls. The original face sits at d=118.
lock('Split fringe',[(0,62,48,7),(0,91,81,17),(2,97,111,14),(-3,100,135,7),(1,100,149,.05)],1,1.09,.34,.17,(0,1,0))
for q in (-1,1):
    front=(q*.19,.98,0)
    lock('Swept fringe',[(6,59,51,11),(15,92,79,19),(22,94,107,17),(33,94,126,10),(49,86,143,.06)],q,1.08,.31,.24,front)
    lock('Long fringe',[(24,57,52,10),(42,81,83,20),(52,79,104,15),(62,76,127,12),(71,68,154,.08)],q,1.02,.36,-.23,front)
    wisp([(4,88,83,1),(10,103,107,1.4),(17,104,131,1.2),(27,101,140,.02)],q,1.09,view=front)
    lock('Side part',[(35,34,59,9),(63,60,92,23),(77,56,127,19),(87,48,150,13),(103,37,171,4),(112,40,164,.04)],q,.99,.48,.26)
    lock('Ear shadow',[(48,19,64,18),(76,21,126,23),(80,10,176,24),(84,-9,220,24),(104,-52,253,17),(129,-103,299,.1)],q,.69,.66,.43)
    lock('Temple wave',[(39,56,74,8),(55,82,112,12),(65,78,149,9),(73,66,177,8),(82,60,211,8),(97,73,229,6),(99,93,247,3),(87,97,253,.04)],q,1.05,.49,-.53)
    lock('Cheek wisp',[(66,63,115,4),(70,72,147,6),(68,71,174,4),(71,78,191,3),(81,90,201,.05)],q,1.1,.38,.24)
    lock('Ear sweep',[(56,41,66,11),(76,50,111,18),(92,39,145,14),(104,18,168,11),(109,-18,192,9),(99,-40,209,6),(90,-32,203,.04)],q,1.02,.41,.29)
    wisp([(64,61,110,1),(85,71,146,1.6),(102,79,160,1.8),(108,73,182,1.6),(105,67,196,1),(96,63,187,.04)],q,1.04)
    wisp([(72,50,137,1),(95,61,169,2),(115,62,183,2),(127,54,205,1.8),(121,50,217,1.2),(112,51,214,.04)],q)
    lock('Ear veil',[(60,52,95,9),(80,52,133,13),(85,46,169,13),(85,48,195,10),(95,64,213,7),(103,74,223,.05)],q,.9,.38,.43)
    lock('Jaw ringlet',[(85,24,149,7),(99,20,176,11),(105,35,201,9),(113,55,216,7),(118,64,241,5),(106,70,254,3),(101,63,246,.04)],q,.95,.47,.48)
    wisp([(85,28,180,2),(98,32,215,2.5),(113,53,239,2),(130,56,245,1.2),(139,55,232,.02)],q,1.08)

# Irregular curls in three depth bands. Each large lock has a distinct turn,
# not a scaled duplicate. Shorter, lower contrast locks recede behind the neck.
for q in [-1,1]:
    def flowing(name,rows,shade=1,ratio=.45,twist=.4):
        adjusted=[]
        for j,(x,d,z,w) in enumerate(rows):
            t=j/(len(rows)-1)
            if q>0:
                x-=15*t
                d+=19*sin(t*5)
                z+=12*sin(4*t)+4*t
            adjusted.append((x,d,z,w))
        lock(name,adjusted,q,shade,ratio,twist,view=(q*.88,.47,.14))
    flowing('Under the hood',[(65,-12,143,21),(82,-34,190,36),(105,-62,223,31),(137,-93,267,34),(154,-143,298,26),(139,-171,345,10),(144,-183,357,.1)],.69,.77,.24)
    flowing('Inside spiral',[(90,-11,179,9),(106,-34,211,19),(144,-61,237,20),(161,-86,271,16),(173,-99,304,14),(162,-104,323,10),(147,-97,315,5),(151,-87,305,.1)],.79,.58,-.72)
    flowing('Nape',[(68,-47,158,17),(84,-69,214,24),(108,-99,246,21),(129,-165,261,25),(146,-217,296,16),(155,-227,321,12),(147,-212,347,7),(143,-200,341,.1)],.78,.63,.26)
    flowing('High arc',[(82,7,179,9),(104,-14,210,15),(128,-43,235,14),(152,-91,249,11),(172,-134,224,9),(194,-147,219,8),(214,-157,237,5),(216,-158,258,3),(208,-155,261,.05)],1.01,.43,-.49)
    flowing('Broad wave',[(83,33,155,6),(94,11,191,13),(137,-16,220,14),(157,-49,252,21),(180,-99,257,20),(205,-128,270,16),(214,-141,293,10),(207,-154,315,6),(191,-150,316,3),(187,-141,304,.08)],1.03,.38,.37)
    flowing('Lower loop',[(91,21,184,8),(115,9,218,16),(145,-22,246,19),(164,-61,282,23),(176,-112,301,18),(199,-151,317,15),(209,-158,342,10),(200,-154,372,7),(178,-143,378,4),(172,-136,362,.08)],.99,.43,-.35)
    flowing('Back curl',[(93,-34,201,8),(112,-79,237,20),(150,-132,260,19),(171,-182,268,14),(197,-214,284,11),(203,-224,306,7),(194,-220,318,4),(183,-211,319,.05)],.91,.46,.63)
    flowing('Loose end',[(111,-16,224,9),(139,-47,263,14),(168,-90,314,14),(182,-87,339,11),(181,-78,361,7),(173,-67,372,4),(166,-65,369,.05)],1.01,.45,-.3)
    flowing('Over the shoulder',[(85,19,175,5),(99,24,209,10),(125,21,232,10),(147,4,245,10),(158,-16,269,8),(152,-34,288,4),(140,-38,288,.04)],1.03,.39,-.3)
    wisp([(91,52,197,1),(105,40,229,2),(139,12,236,1.7),(163,-40,222,1.7),(172,-76,238,1.3),(160,-97,243,.1)],q,1.04)
    wisp([(94,36,213,1),(112,36,228,2.5),(144,21,229,2.7),(163,-6,242,2),(175,-24,263,1.5),(166,-30,272,.1)],q)
    wisp([(128,-11,245,1),(155,-45,250,2.2),(184,-101,230,2.2),(209,-124,221,2),(228,-137,233,1.4),(233,-144,252,.05)],q,1.06)
    wisp([(153,-66,283,1),(175,-112,289,2),(203,-160,298,2.5),(229,-182,321,2.6),(235,-172,347,1.6),(225,-161,354,.04)],q,1.08)
    wisp([(152,-101,280,2),(188,-159,304,3),(205,-191,327,2.5),(218,-212,342,2),(216,-234,338,1.3),(206,-242,323,.03)],q)
    # Long underside of the wind sweep follows the cape. Keep the ends in
    # separate arcs so the negative space reads at the game's sprite scale.
    flowing('Mantle curl',[(88,37,206,7),(112,25,231,13),(139,5,260,17),(161,-29,297,19),(180,-49,329,16),(188,-74,350,15),(186,-102,374,12),(166,-131,390,8),(160,-141,381,4),(161,-137,373,.05)],.82,.54,-.45)
    flowing('Long spiral',[(86,53,186,4),(103,42,215,9),(121,28,244,10),(150,7,269,15),(172,-26,295,15),(193,-54,328,13),(204,-74,373,11),(198,-72,409,7),(189,-56,413,4),(183,-49,400,.07)],.96,.4,.6)
    flowing('Shoulder wisp',[(97,48,208,2),(114,43,237,7),(142,25,257,11),(165,-8,269,8),(182,-34,292,7),(186,-35,317,4),(177,-29,326,.07)],1.02,.43,.5)
    wisp([(147,19,246,1),(159,12,266,2),(183,-26,281,2),(202,-31,312,2.1),(200,-29,336,1.7),(189,-36,343,.04)],q,.95)
    wisp([(152,-80,285,1),(191,-123,303,3),(211,-123,342,2.4),(208,-121,382,2.4),(193,-130,399,1.5),(184,-129,393,.05)],q,.84)
    flowing('S curl',[(94,15,191,5),(123,24,213,9),(131,11,247,12),(143,-22,265,12),(170,-51,275,9),(182,-72,298,6),(179,-84,320,3),(170,-76,331,.1)],1.05,.37,-.5)
    flowing('Lower spiral',[(83,27,199,4),(96,19,225,8),(127,-24,250,16),(144,-56,277,17),(169,-63,316,15),(189,-82,337,11),(176,-114,368,8),(157,-119,363,5),(153,-113,353,.1)],.84,.45,.75)
    wisp([(93,41,181,1),(112,55,217,1.3),(140,37,241,2.6),(176,9,243,2.1),(181,-29,262,1),(171,-36,275,.1)],q,.86)
    wisp([(138,-4,247,1),(161,-45,276,3),(174,-75,287,3),(205,-118,275,2),(225,-140,286,2),(223,-145,295,.1)],q,1.08)
    wisp([(123,-79,247,2),(159,-124,274,2),(179,-146,310,3),(185,-142,338,2),(173,-150,347,1),(170,-160,339,.1)],q,.88)

# Coordinates in the hand frame run from little finger to index, out of
# the back of the hand, then down the wrist. Reflected for the other arm.
def make_hand(q,closed):
    g=15 if closed else 14
    palm_angle=(.015 if closed else .34) if q<0 else .09
    origin=Vector((-187,71,621) if q<0 else (183,121,607))
    across=Vector((-q*sin(palm_angle),cos(palm_angle),0))
    back=Vector((q*cos(palm_angle),sin(palm_angle),0))
    down=Vector((q*(.24 if q<0 else .32),.04 if q<0 else .17,1))
    def to_world(x,y,h):
        return origin+x*across+y*back+h*down+Vector((0,min(0,h)*.36,0))
    def flesh(w,t):
        return (345+4*w,184+8*t)
    stations=[(-20,8,7,-1),(-8,11,10,0),(0,12.4,11.3,0),(9,14,11.4,.25),
              (21,18,12,.5),(33,20.4,11,.6),(39,20.3,10.3,.4),(44,17,8.1,-.3),(47,9,5,-1),(48,0,0,-1)]
    sections=[Vector(r) for r in stations]
    def palm(u,v):
        h,r,s,b=spline(sections,v)
        a=2*pi*u
        xx=cos(a);yy=sin(a)
        x=r*xx
        h+=(1.8*xx-3*xx*xx)*smooth(v)
        y=s*math.copysign(abs(yy)**.73,yy)+b
        y+=.8*cos(x*.64)*smooth((v-.48)*4)*max(0,yy)
        shade=.915+.057*yy-.16*exp(-((h-1)/9)**2)-.038*abs(xx)
        return to_world(x,y,h),flesh(xx,v),shade,.5+.5*yy,v
    surface(g,'Palm',40,27,palm)

    def digit(name,points,light=1):
        rows=[(*to_world(x,y,h),r) for x,y,h,r in points]
        steps=(len(rows)-1)*5
        frames=path_frames(rows,steps,back,0)
        def pad(u,v):
            c,r,a,b=frames[round(v*steps)]
            t=u*2*pi
            xx=cos(t); yy=sin(t)
            pos=c+r*(a*xx+b*yy*.96)
            shade=light*(.88+.11*yy-.064*xx**2+.042*cos(4*pi*v))
            return pos,flesh(xx,v),shade,.5+.5*yy,v
        surface(g,name,14,steps,pad)
    # The middle knuckle leads. Curl increases towards the little finger.
    for j,(x,h,length,r) in enumerate([(-15.3,38,29,4.5),(-5.7,41,37,5.1),(4.45,43,41,5.35),(14.9,42,36,5.05)]):
        f=j/3
        if closed:
            points=[(x,2,h-6,r*1.12),(x,4,h+3,r*1.13),(x,-1,h+11,r),
                    (x,-10,h+13,r*.97),(x,-17,h+7,r*.96),(x,-18,h-1,r*.89),
                    (x,-15,h-8,r*.73),(x,-13,h-10,.1)]
        else:
            tilt=1.08-.47*f+(.13 if q>0 else 0)
            points=[(x,2,h-6,r*1.10),(x,3.4,h+2,r*1.04),
                    (x+f*2-2,2-3*tilt,h+.39*length,r*.97),
                    (x+f*3-3,1-9*tilt,h+.69*length,r*.9),
                    (x+f*4-3,1-16*tilt,h+.85*length,r*.82),
                    (x+f*4-2,-20*tilt,h+.91*length,r*.58),
                    (x+f*4-1,-22*tilt,h+.92*length,.07)]
        digit(['Little','Ring','Middle','Index'][j],points,.98+.018*f)
    thumb=[(8,-3,12,8),(14,-6,19,8.4),(19,-10,27,7)]
    if closed:thumb+=[(18,-17,36,6.7),(12,-21,42,6),(6,-23,45,4.4),(4,-23,46,.04)]
    else:thumb+=[(23,-13,36,6.4),(24,-16,46,5.3),(22,-18,51,4.2),(20,-19,53,.04)]
    digit('Opposed thumb',thumb,1.025)

for q in (-1,1):
    make_hand(q,False)
    make_hand(q,True)

# Weight on the far foot. Shoulder, waist and hip move in opposite directions;
# the same continuous deformation carries the clothes and their stitching.
def pose(group,p):
    x,d,z=p
    q=-1 if x<0 else 1
    if group==4:
        a=smooth((z-773)/248)
        x+=a*(1 if q>0 else 2)+(-7 if q<0 else 4)*math.exp(-((z-971)/88)**2)
        d+=a*(11 if q>0 else -7)+(-15 if q<0 else 10)*math.exp(-((z-927)/94)**2)
        if q<0: x+=7*sat((z-1068)/150)
        return x,d,z
    chest=smooth((z-240)/116)*(1-smooth((z-390)/202))
    hips=smooth((z-380)/200)*(1-smooth((z-625)/315))
    # Slightly rotate the ribcage toward the direction of travel.
    yaw=.071*chest-.044*hips
    x,d=x*cos(yaw)+d*sin(yaw),d*cos(yaw)-x*sin(yaw)
    x+=-5*chest+9*hips
    d+=8*chest-6*hips
    z+=x*(.047*chest-.031*hips)
    if group in (5,14,15):
        elbow=exp(-((z-450)/91)**2)
        wrist=smooth((z-465)/160)
        x+=q*(-elbow*4+wrist*(4 if q<0 else 8))
        d-=elbow*5+wrist*(21 if q<0 else 6)
        z+=wrist*(-9 if q<0 else 4)
    return x,d,z

for i in (2,3,4,5,6,7,11,12,13,14,15):
    for ob in groups[i].objects:
        for vert in ob.data.vertices:
            x,y,h=vert.co*1000
            vert.co=xyz(*pose(i,(x,-y,1245-h)))
        ob.data.update()

# Alternate hand meshes are both present in the GLB, one visible in Blender.
for ob in groups[15].objects:
    ob.hide_render=True
    ob.hide_set(True)
cam=scene.camera
scene.render.resolution_x=1050 if final else 560
scene.render.resolution_y=1500 if final else 800
scene.cycles.samples=5 if final else 2
for angle,name in [(0,'front'),(76,'side'),(40,'turn')]:
    a=math.radians(angle)
    cam.location=(-4*sin(a),-4*cos(a),.91)
    cam.rotation_euler=(Vector((0,0,.627))-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)

if final:
    scene.render.filepath='//camera.png'
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'RedHood_v3.blend'))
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
    bpy.ops.export_scene.gltf(filepath=str(project/'assets/character/red_hood_v3.glb'),use_selection=True,
        export_materials='NONE',export_vertex_color='ACTIVE',export_animations=False)
