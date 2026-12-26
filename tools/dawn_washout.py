"""Standalone Washout asset for the first act. See art/dawn_washout/README.md."""
import argparse
import math
from math import cos, exp, pi, sin, tau
from pathlib import Path
import random
import sys

import bpy
from mathutils import Vector

REPO = Path(__file__).resolve().parents[1]
SOURCE = REPO / "art/dawn_washout"
QA = REPO / "exports/dawn/washout_refine"
OUTPUT = REPO / "godot_project/opening/art/washout.png"
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--blockout", action="store_true")
parser.add_argument("--variant", choices=("hybrid", "model"), default="hybrid")
parser.add_argument("--evidence", action="store_true")
parser.add_argument("--preview", action="store_true", help="Do not write game PNG or source blend.")
args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
QA.mkdir(parents=True, exist_ok=True)
SOURCE.mkdir(parents=True, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.resolution_x, scene.render.resolution_y = 1200, 450
scene.render.resolution_percentage = 100
scene.view_settings.view_transform = "Standard"
scene.world = bpy.data.worlds.new("Pale open sky")
scene.world.use_nodes = True
scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (.46,.52,.59,1)
scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = .59
rng = random.Random(82145)
rand = rng.uniform


def collection(name):
    c = bpy.data.collections.new(name)
    scene.collection.children.link(c)
    return c


def aimed(obj, target):
    obj.rotation_euler = (Vector(target)-obj.location).to_track_quat("-Z","Y").to_euler()


def camera(name, at, look, width):
    data = bpy.data.cameras.new(name)
    obj = bpy.data.objects.new(name, data)
    lighting.objects.link(obj)
    obj.location = at
    aimed(obj, look)
    data.type = "ORTHO"
    data.ortho_scale = width
    return obj


def light(name, kind, at, look, power, color, size):
    data = bpy.data.lights.new(name, kind)
    obj = bpy.data.objects.new(name, data)
    lighting.objects.link(obj)
    obj.location = at
    aimed(obj,look)
    data.energy, data.color = power, color
    if kind == "SUN":
        data.angle = size
    else:
        data.shape, data.size = "DISK", size
    return obj


lighting = collection("00 | Two cameras and meadow light")
wood = collection("01 | Trunk, hairline breaks and old fork")
wear = collection("02 | Exposed fibers and old branch eye")
contact = collection("03 | Two compressed bank contacts")
specimens = collection("04 | Small damp-side growth")
game_cam = camera("GAME • 1200 x 450 • 100 world pixels per metre", (0,-12,0), (0,0,0),8)
angle_cam = camera("CHECK • oblique from snapped end", (-5.1,-10,5.3), (0,0,-.30),8.0)
sun = light("Warm high-morning sun", "SUN", (-4,-5,8), (0,0,-.2), 2.33,(1,.87,.69),.26)
fill = light("Open front sky", "AREA", (1,-4,1.6), (0,0,-.4), 105,(.86,.92,1),6)
bounce = light("Meadow bounce • only underneath", "AREA", (0,-2,-2.2),(0,0,-.38),29,(.80,.85,.60),5.0)
scene.camera = game_cam


def rgb(hexcol):
    def lin(k):
        x = k/255
        return x/12.92 if x<.04045 else ((x+.055)/1.055)**2.4
    return tuple(lin(x) for x in bytes.fromhex(hexcol)) + (1,)


def diffuse(name, tone):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = rgb(tone)
    n = mat.node_tree.nodes
    n.remove(n.get("Principled BSDF"))
    shader = n.new("ShaderNodeBsdfDiffuse")
    shader.inputs["Color"].default_value = mat.diffuse_color
    shader.inputs["Roughness"].default_value = .46
    mat.node_tree.links.new(shader.outputs[0],n.get("Material Output").inputs["Surface"])
    shader.location=(420,80)
    n.get("Material Output").location=(630,80)
    return mat, shader


def grain(name, stops, stretch, scale, bump):
    mat, shader = diffuse(name, stops[1][1])
    nt = mat.node_tree
    uv = nt.nodes.new("ShaderNodeTexCoord")
    uv.location=(-820,90)
    distortion = nt.nodes.new("ShaderNodeVectorMath")
    distortion.operation = "MULTIPLY"
    distortion.inputs[1].default_value = stretch
    distortion.location=(-615,120)
    nt.links.new(uv.outputs["UV"],distortion.inputs[0])
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.location=(-420,120)
    n.inputs["Scale"].default_value = scale
    n.inputs["Detail"].default_value = 2.65
    n.inputs["Roughness"].default_value = .64
    n.inputs["Distortion"].default_value = .38
    nt.links.new(distortion.outputs[0],n.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.location=(-190,190)
    ramp.label="Native paint colours"
    ramp.color_ramp.elements.remove(ramp.color_ramp.elements[1])
    for i,(p, hx) in enumerate(stops):
        elt = ramp.color_ramp.elements[0] if not i else ramp.color_ramp.elements.new(p)
        elt.position, elt.color = p,rgb(hx)
    nt.links.new(n.outputs["Fac"],ramp.inputs[0])
    nt.links.new(ramp.outputs[0],shader.inputs["Color"])
    relief = nt.nodes.new("ShaderNodeBump")
    relief.location=(170,-120)
    relief.inputs["Strength"].default_value = .38
    relief.inputs["Distance"].default_value = bump
    nt.links.new(n.outputs["Fac"],relief.inputs["Height"])
    nt.links.new(relief.outputs[0],shader.inputs["Normal"])
    return mat,shader,ramp,uv


bark = grain("01 • Weathered chestnut bark | switchable AI glaze",
             [(.17,"554437"),(.39,"78624d"),(.62,"9d8362"),(.82,"b09b77")],(2.3,10,1),5.3,.008)
heart = grain("02 • Wind-split heartwood | switchable AI glaze",
              [(.18,"78614a"),(.38,"95734e"),(.65,"b49265"),(.84,"cfb182")],(10,5,1),4,.009)
sap = grain("03 • Old pale sapwood | switchable AI glaze",
            [(.16,"8d7454"),(.4,"b19365"),(.68,"c6aa78"),(.85,"d2b78b")],(8,13,1),3,.009)
rind = diffuse("04 • Exposed dry fibers", "c0a27a")[0]
inner = diffuse("05 • Dark peeling cambium", "6a5240")[0]
seam = diffuse("06 • Intermittent old split", "625140")[0]
dry = diffuse("07 • Burnished ridge edge", "a59275")[0]
knot_ridge = diffuse("08 • Knot rim", "967453")[0]
knot_dark = grain("09 • Worn grain in the knot hollow",[(.18,"4d4235"),(.40,"67503c"),(.65,"887052"),(.85,"997f5c")],(12,5,1),5,.004)[0]


def mesh(name, verts, faces, coll, mats, indices=None, tex=None, smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    obj = bpy.data.objects.new(name,data)
    coll.objects.link(obj)
    for mat in mats:
        data.materials.append(mat)
    if tex is not None:
        uv = data.uv_layers.new(name="Paint UV")
    for i,p in enumerate(data.polygons):
        if indices is not None:
            p.material_index = indices[i]
        p.use_smooth = smooth
        if tex is not None:
            for lp,co in zip(p.loop_indices,tex[i]):
                uv.data[lp].uv = co
    return obj


# Coordinates: +X points uphill, -Y at game camera and +Z up.
# (x, centerline y, vertical radius, depth radius, collision-aligned crest)
profile = [
    (-3.81,.070,.465,.496,-.012),(-3.34,.045,.470,.494,.008),
    (-2.83,.028,.458,.487,.017),(-2.35,.010,.426,.467,.006),
    (-1.82,-.020,.398,.450,-.012),(-1.28,-.040,.401,.423,.003),
    (-.60,-.050,.424,.444,.013),(.15,-.062,.407,.429,.015),
    (.78,-.027,.388,.409,.008),(1.47,.030,.364,.368,-.009),
    (2.05,.080,.341,.345,-.010),(2.59,.104,.318,.317,.005),
    (3.14,.141,.285,.286,.010),(3.79,.172,.244,.250,-.013),
]


def sample(x):
    for a,d in zip(profile[:-1],profile[1:]):
        if x<=d[0]:
            t=max(0,(x-a[0])/(d[0]-a[0]))
            return [l+(r-l)*t for l,r in zip(a[1:],d[1:])]
    return profile[-1][1:]


def skin(x,a,extra=0):
    cy, rz, ry, top = sample(x)
    # Broad bark lobes have near-longitudinal continuity. Crest stays true.
    flute = .008*sin(a*9+x*1.22)+.013*sin(a*5-x*.78)+.005*sin(a*14+x*2.1)
    yz = cy-(ry+flute+extra)*cos(a)
    zz = top-rz+(rz+extra)*sin(a)+flute*(1-max(0,sin(a))**4)
    if zz>top and extra==0:
        zz=top
    return (x,yz,zz)


def bark_uv(x,a):
    # Surface unwrap; seam is behind the trunk. The displacement bends the
    # printed grain around the sculpted branch collar instead of crossing it.
    u=(x+3.90)/7.8
    v=.51+a*.276
    w=exp(-((x-.64)/.84)**2-((a-.14)/.51)**2)
    return (u+.024*w*sin(a*6),v+.041*w*math.tanh((a-.14)*13)+.013*sin(x*1.9+a*2))


def end_x(a,left):
    if left:
        # Old failure leans toward camera, with a split shoulder above the cut.
        return -3.465+.250*cos(a)-.196*max(0,sin(a))**4+.06*sin(3*a+.8)+.045*sin(7*a-.7)
    return 3.602+.084*cos(a+.62)+.081*max(0,sin(a))+.071*sin(3*a+.42)+.039*sin(7*a+1.9)


N=72
angles=[-pi+i*tau/N for i in range(N)]
sections=[None,-3.11]+[-3.02+i*.104 for i in range(62)]+[3.365, None]
verts=[]
for j,x in enumerate(sections):
    for a in angles:
        if x is None:
            ex=end_x(a,j==0)
            verts.append(skin(ex,a))
        else:
            verts.append(skin(x,a))
faces=[]
tex=[]
for j in range(len(sections)-1):
    for i,a in enumerate(angles):
        ai=j*N+i
        bi=j*N+(i+1)%N
        face=(ai,ai+N,bi+N,bi)
        faces.append(face)
        tex.append([bark_uv(verts[v][0],a if k in (0,1) else a+tau/N) for k,v in enumerate(face)])
trunk=mesh("Trunk • continuous tapered bark shell",verts,faces,wood,[bark[0]],tex=tex,smooth=True)


def cap(left):
    edge=[skin(end_x(a,left),a) for a in angles]
    center=Vector((-3.425 if left else 3.605,.012 if left else .15,-.426 if left else -.268))
    vv=[]
    ff=[]
    mm=[]
    uv=[]
    rings=[1,.895,.72,.49,.24,.065]
    for j,f in enumerate(rings):
        for a,e in zip(angles,edge):
            p=center.lerp(Vector(e),f)
            if j:
                # Flat facets from deep elongated splits, not ring-shaped steps.
                g=.098*sin(a*2+.7)+.047*sin(a*7-.2)
                p.x+=(1 if left else -1)*(1-f)*(.085+g+.035*sin(a*3+f*8))
                p.x+=(1 if left else -1)*.033*exp(-((sin(a+.72))/.17)**2)*sin(pi*f)
            vv.append(tuple(p))
    vv.append(tuple(center))
    def face(inds,mat):
        inds=tuple(inds if left else inds[::-1])
        ff.append(inds)
        mm.append(mat)
        uv.append([(.5+(p[1]-center.y)*(.83 if left else 1.54)+.12*(p[2]-center.z),
                    .5+(p[2]-center.z)*(.93 if left else 1.64)) for p in (vv[i] for i in inds)])
    for j in range(len(rings)-1):
        for i,a in enumerate(angles):
            k=j*N+i
            l=j*N+(i+1)%N
            # A patchy pale band with an offset dark core.
            boundary=.64+.12*sin(a-1.15)+.07*sin(a*3+.22)
            mat=1 if (rings[j]+rings[j+1])/2>boundary else 0
            face((k,l,l+N,k+N),mat)
    for i in range(N):
        j=(len(rings)-1)*N
        face((j+i,j+(i+1)%N,len(vv)-1),0)
    return mesh("Left • oblique wind fracture" if left else "Right • buried worn end",
                vv,ff,wood,[heart[0],sap[0]],mm,uv,True)


left_cap=cap(True)
right_cap=cap(False)


def rail(name, stations, coll, mats, mode="bark"):
    """Closed bent tubular branches or ragged, flattened shards."""
    vv=[]
    ff=[]
    tex=[]
    inds=[]
    count=16
    for j,(x,y,z,w,h) in enumerate(stations):
        p=Vector((x,y,z))
        tip=Vector(stations[min(j+1,len(stations)-1)][:3])
        base=Vector(stations[max(j-1,0)][:3])
        direction=(tip-base).normalized()
        across=direction.cross(Vector((0,0,1))).normalized()
        if across.length<.01:
            across=Vector((0,1,0))
        up=across.cross(direction).normalized()
        for i in range(count):
            a=tau*i/count
            shape=1+.13*sin(3*a+j*.7)+.052*sin(5*a-j)
            vv.append(tuple(p+shape*(across*w*cos(a)+up*h*sin(a))))
            k=j*count+i
            l=j*count+(i+1)%count
            if j:
                ff.append((k-count,k,l,l-count))
                tex.append([(q[0],q[1]) for q in [(j*.17+.08,i/count),((j+1)*.17+.08,i/count),((j+1)*.17+.08,(i+1)/count),(j*.17+.08,(i+1)/count)]])
                inds.append(1 if len(mats)>1 and mode=="split" and (count//4<i<count//2+2) else 0)
    for f in (tuple(range(count)),tuple(range(len(vv)-1,len(vv)-count-1,-1))):
        ff.append(f)
        tex.append([(.5+.43*cos(tau*i/count),.5+.43*sin(tau*i/count)) for i in range(count)])
        inds.append(len(mats)-1)
    if mats[0] == bark[0]:
        for i,f in enumerate(ff[:-2]):
            mapped=[]
            for k in f:
                xx,yy,zz=vv[k]
                cy,rz,ry,top=sample(xx)
                a=math.atan2((zz-top+rz)/rz,-(yy-cy)/ry)
                mapped.append(bark_uv(xx,a))
            tex[i]=mapped
    return mesh(name,vv,ff,coll,mats,inds,tex,True)


rail("Fracture • lower bark tongue",[
    (-3.01,-.30,-.70,.17,.068),(-3.29,-.36,-.76,.13,.080),
    (-3.52,-.43,-.71,.073,.050),(-3.66,-.46,-.61,.038,.033),
    (-3.69,-.46,-.52,.007,.012)
],wood,[bark[0],inner],"split")
rail("Fracture • short blond shoulder",[
    (-3.13,-.285,-.200,.09,.072),(-3.37,-.29,-.227,.07,.048),
    (-3.61,-.32,-.254,.044,.024),(-3.76,-.295,-.189,.004,.005)
],wood,[sap[0],rind],"split")
rail("Fracture • long fiber under torn rind",[
    (-3.13,-.22,-.48,.101,.059),(-3.42,-.26,-.51,.083,.041),
    (-3.65,-.295,-.56,.038,.026),(-3.81,-.27,-.544,.004,.006)
],wood,[heart[0],rind],"split")
rail("Right • old downward fork wedged in the lip",[
    (2.63,.04,-.282,.150,.142),(2.93,-.080,-.364,.137,.132),
    (3.14,-.194,-.459,.116,.098),(3.31,-.253,-.553,.095,.071),
    (3.51,-.284,-.610,.066,.045),(3.62,-.282,-.615,.038,.030)
],wood,[bark[0],heart[0]])
rail("Right • scuffed heel",[
    (3.15,.028,-.353,.108,.046),(3.32,-.008,-.407,.085,.038),
    (3.53,-.055,-.471,.053,.027),(3.66,-.078,-.475,.022,.014)
],wood,[sap[0],rind],"split")


def render(path, cam=game_cam):
    scene.camera=cam
    scene.render.filepath=str(path)
    bpy.ops.render.render(write_still=True)


def blockouts():
    layer=bpy.context.view_layer
    clay,_=diffuse("Check • clay", "b7afa0")
    black=bpy.data.materials.new("Check • black silhouette")
    black.use_nodes=True
    em=black.node_tree.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value=(0,0,0,1)
    black.node_tree.links.new(em.outputs[0],black.node_tree.nodes["Material Output"].inputs["Surface"])
    hidden=[(c,c.hide_render) for c in (contact,specimens)]
    for c,_ in hidden:
        c.hide_render=True
    layer.material_override=black
    render(QA/"00_silhouette.png")
    layer.material_override=clay
    render(QA/"01_clay_game.png")
    render(QA/"02_clay_oblique.png",angle_cam)
    layer.material_override=None
    scene.camera=game_cam
    for c,v in hidden:
        c.hide_render=v
    bpy.data.materials.remove(clay)
    bpy.data.materials.remove(black)


if args.blockout:
    blockouts()
    raise SystemExit(0)

# Pin a few broad brush-like grain marks to the actual trunk. They taper,
# pause, and follow the bark lobe; they are not floating strokes.
def surface_mark(name, samples, width, material, coll=wear, relief=.003):
    vv=[]
    tex=[]
    for i,(x,a) in enumerate(samples):
        w=width*(.06+.94*max(0,sin(pi*i/(len(samples)-1)))**.7)*(1+.14*sin(i*1.31))
        for delta in (-w,w):
            vv.append(skin(x,a+delta,relief))
    faces=[(k,k+2,k+3,k+1) for k in range(0,len(vv)-2,2)]
    for j,face in enumerate(faces):
        tex.append([bark_uv(samples[i//2][0],samples[i//2][1]) for i in face])
    return mesh(name,vv,faces,coll,[material],tex=tex,smooth=True)


def grain_line(tag,x0,x1,a0,amp,phase,weight,mat):
    samples=[]
    for i in range(14):
        t=i/13
        x=x0+(x1-x0)*t
        a=a0+amp*(sin(t*4+phase)-sin(phase))+.018*sin(9*t+phase)
        samples.append((x,a))
    return surface_mark(tag,samples,weight,mat)


for i,(x0,x1,a0,amp,phase,w,material) in enumerate([
        (-3.14,-1.90,.83,.026,.9,.014,dry),
        (-3.05,-2.26,.72,.049,.2,.011,seam),
        (-3.17,-2.73,.46,.059,1.3,.024,seam),
        (-2.93,-1.76,.32,.071,1.4,.015,dry),
        (-2.58,-1.11,-.13,.047,.8,.016,seam),
        (-1.78,-.89,-.52,.047,.7,.013,dry),
        (-1.08,-.68,-.50,.038,1.3,.009,seam),
        (-.36,.14,.54,.059,2.1,.010,dry),
        (1.36,2.88,.70,.031,1.4,.012,seam),
        (1.77,2.92,.59,.048,1.8,.019,dry),
        (2.44,3.37,.32,.041,.4,.013,seam),
        (1.19,2.56,-.39,.047,.7,.017,seam),
        (2.31,3.12,-.56,.074,.2,.025,inner),
]):
    grain_line("Interrupted grain %02d"%i,x0,x1,a0,amp,phase,w,material)

# Irregular low branch collar. The centre is recessed within a sculpted
# swelling, not a circle painted onto the front camera projection.
kv=[]
kf=[]
kt=[]
km=[]
cx,ca=.64,.15
levels=[(1.46,.001),(1.12,.012),(.92,.027),(.70,.040),(.49,.031),(.31,.015),(.11,.016)]
count=48
for f,depth in levels:
    for i in range(count):
        a=i*tau/count
        u=f*(1+.12*sin(a*3+.7)+.08*sin(a*5-.6))
        x=cx+.405*u*cos(a)+.092*u*sin(a)
        angle=ca+.335*u*sin(a)+.094*u*cos(a)
        kv.append(skin(x,angle,depth))
        kt.append(bark_uv(x,angle))
kv.append(skin(cx,ca,.013))
kt.append(bark_uv(cx,ca))
for j in range(len(levels)-1):
    for i in range(count):
        k=j*count+i
        l=j*count+(i+1)%count
        kf.append((k,l,l+count,k+count))
        az=i*tau/count
        km.append(0 if j<2 else 1 if j==2 and sin(az+.64)>.05 else 2 if j>=4 or (j==3 and sin(az+.75)<.6) else 0)
for i in range(count):
    j=(len(levels)-1)*count
    kf.append((j+i,j+(i+1)%count,len(kv)-1))
    km.append(2)
mesh("Branch eye • raised rim and sunken centre", kv,kf,wear,[bark[0],knot_ridge,knot_dark],km,
     [[kt[k] for k in f] for f in kf],True)

for i,(offset,amp,start,end,material) in enumerate([
        (.24,.33,-.22,1.46,seam),(.29,.38,-.05,1.72,dry),
        (-.28,-.32,.04,1.65,seam),(.14,.27,.30,1.35,inner),
        (-.16,-.29,.20,1.28,dry)]):
    grain = []
    for j in range(24):
        x=start+(end-start)*j/23
        a=ca+offset+amp*exp(-((x-.64)/.45)**2)+.02*sin(x*8+i)
        grain.append((x,a))
    surface_mark("Flow bending past branch eye %d"%i,grain,.014 if i else .020,material)

# Clamp the bright rupture to a few broken, different-length strakes.
for i,(x,z,y,ll,w) in enumerate([
        (-3.488,-.159,-.290,.29,.011),(-3.510,-.203,-.337,.227,.014),
        (-3.594,-.259,-.339,.291,.017),(-3.589,-.564,-.366,.345,.018),
        (-3.560,-.528,-.348,.204,.010),(-3.589,-.634,-.402,.282,.011),
        (-3.632,-.707,-.345,.311,.011),(-3.483,-.732,-.389,.196,.007)
]):
    rail("Wind split • isolated fiber %02d"%i,[
        (x,y,z,.003,.003),(x+ll*.29,y-.008,z+w*.5,w,w*.7),
        (x+ll*.6,y-.012,z+w*.21,w*.62,w*.48),(x+ll,y+.015,z-w*.14,.0016,.0016)
    ],wear,[rind if i%3 else dry])


# Contacts are baked as two tiny local pieces only, not a backdrop. Use
# the existing terrain profile to seat the toes. There is no shadow in the span.
soil_palette=[diffuse("Bank • "+name,c)[0] for name,c in [
    ("cool pressed earth","856d48"),("light dry crumb","a68b5e"),("ochre break","91794f")]]
leaf_palette=[diffuse("Leaf • "+name,c)[0] for name,c in [
    ("bent blade foot","626138"),("muted olive","747840"),("warm dry tip","8e8c51")]]
lichen=diffuse("Lichen • old desaturated silt olive","868255")[0]
moss_green=diffuse("Moss • low wet olive","657043")[0]


def floor_z(x):
    xw=5270+100*x
    points=[(4740,87),(4930,87),(5180,190),(5410,190),(5620,90),(5890,43)]
    for (xa,ya),(xb,yb) in zip(points,points[1:]):
        if xw<=xb:
            return (55-ya-(xw-xa)/(xb-xa)*(yb-ya))*.01
    return .12


def contact_shadow(name,x,z,width,height,slope):
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    nt=mat.node_tree
    nt.nodes.clear()
    uv=nt.nodes.new("ShaderNodeTexCoord")
    grad=nt.nodes.new("ShaderNodeVectorMath")
    grad.operation="DISTANCE"
    grad.inputs[1].default_value=(.5,.5,0)
    ramp=nt.nodes.new("ShaderNodeValToRGB")
    r=ramp.color_ramp
    r.interpolation="EASE"
    r.elements[0].position=.10
    r.elements[0].color=(.29,.29,.29,1)
    r.elements[1].position=.50
    r.elements[1].color=(0,0,0,1)
    clear=nt.nodes.new("ShaderNodeBsdfTransparent")
    dark=nt.nodes.new("ShaderNodeEmission")
    dark.inputs["Color"].default_value=rgb("594b38")
    mix=nt.nodes.new("ShaderNodeMixShader")
    out=nt.nodes.new("ShaderNodeOutputMaterial")
    for a,d in [(uv.outputs["UV"],grad.inputs[0]),(grad.outputs["Value"],ramp.inputs[0]),
                (ramp.outputs["Color"],mix.inputs[0]),(clear.outputs[0],mix.inputs[1]),
                (dark.outputs[0],mix.inputs[2]),(mix.outputs[0],out.inputs["Surface"])]:
        nt.links.new(a,d)
    vv=[(x+dx,.48,z+dz+slope*dx) for dx,dz in [(-width,-height),(width,-height),(width,height),(-width,height)]]
    obj=mesh(name,vv,[(0,1,2,3)],contact,[mat],tex=[[(0,0),(1,0),(1,1),(0,1)]])
    obj.visible_shadow=False
    obj.visible_diffuse=False


contact_shadow("Left • local contact glaze", -3.62,-.638,.32,.110,-.19)
contact_shadow("Right • local contact glaze", 3.60,-.539,.33,.081,.20)


def crumb(name,x,y,z,w,h,depth,coll,mats):
    vv=[(x-w*.91,y+.19*depth,z-h*.3),(x+w*.61,y+.73*depth,z-h*.37),
        (x+w*.80,y-.52*depth,z-h*.25),(x-w*.61,y-.76*depth,z-h*.2),
        (x-w*.51,y-.16*depth,z+h*.58),(x+w*.22,y+.22*depth,z+h*1.0),
        (x+w*.54,y-.40*depth,z+h*.33),(x-w*.19,y-.64*depth,z+h*.29)]
    ff=[(0,1,2,3),(4,7,6,5),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)]
    return mesh(name,vv,ff,coll,mats,[rng.randrange(len(mats)) for i in ff])


for side,crust in [(-1,[(-3.80,-.555),(-3.69,-.606),(-3.56,-.674),(-3.43,-.743)]),
                   (1,[(3.38,-.618),(3.49,-.598),(3.60,-.606),(3.73,-.555),(3.79,-.524)])]:
    for i,(x,z) in enumerate(crust):
        crumb(("Left" if side<0 else "Right")+" • mud chip %d"%i,x,rand(-.57,-.46),z,
              rand(.036,.087),rand(.024,.050),rand(.035,.065),contact,soil_palette)

for i in range(9):
    side=-1 if i<4 else 1
    base_x=rand(-3.84,-3.55) if side<0 else rand(3.52,3.80)
    base_z=rand(-.65,-.55) if side<0 else rand(-.62,-.51)
    length=rand(.115,.24)*side
    if side<0:
        length=max(length,-3.96-base_x)
    h=rand(.027,.056)
    y=rand(-.62,-.55)
    width=rand(.011,.019)
    points=[(base_x,y,base_z-width),(base_x,y-.008,base_z+width),
            (base_x+length*.55,y-.024,base_z+h-width),
            (base_x+length*.55,y-.028,base_z+h+width*.6),
            (base_x+length,y-.035,base_z+h+.005)]
    mesh("Crushed blade %02d"%i,points,[(0,2,3,1),(2,4,3)],contact,leaf_palette,[i%2,1+i%2])

# A single sheltered low tuft and dusted lichen on its broken edge.
for i in range(15):
    x=2.26+(rng.random()**1.4)*.50
    a=-.49+rand(-.25,.12)*(1-abs(x-2.46))
    p=skin(x,a,.009)
    crumb("Damp patch • fragment %02d"%i,*p,rand(.017,.055),rand(.009,.025),
          rand(.012,.032),specimens,[moss_green,lichen if i%5==0 else leaf_palette[0]])
for i,(x,a) in enumerate([(-2.58,.14),(-2.49,.16),(-2.42,.132),(-2.41,.224)]):
    p=skin(x,a,.004)
    crumb("Dry lichen • fleck %d"%i,*p,rand(.015,.032),rand(.006,.010),
          rand(.007,.014),specimens,[lichen])


def layer_paint(pigment,path,factor):
    mat,shader,ramp,uv=pigment
    nt=mat.node_tree
    texture=nt.nodes.new("ShaderNodeTexImage")
    texture.name,texture.label="IMAGEGEN • selected color only","ImageGen • even albedo, no normal/shadow map"
    texture.location=(-400,430)
    texture.image=bpy.data.images.load(str(path),check_existing=True)
    texture.image.pack()
    texture.image.filepath="//dawn_washout/"+path.name
    texture.interpolation="Linear"
    texture.extension="EXTEND"
    nt.links.new(uv.outputs["UV"],texture.inputs["Vector"])
    mix=nt.nodes.new("ShaderNodeMixRGB")
    mix.name,mix.label="AI contribution","0 = native model | glaze strength"
    mix.location=(110,190)
    mix.inputs[0].default_value=factor
    nt.links.new(ramp.outputs[0],mix.inputs[1])
    nt.links.new(texture.outputs["Color"],mix.inputs[2])
    nt.links.new(mix.outputs[0],shader.inputs["Color"])
    return (mix,factor)


layers=[]
if args.variant=="hybrid" or args.evidence:
    bark_file=SOURCE/"bark_uv.png"
    fracture_file=SOURCE/"fracture_uv.png"
    if bark_file.is_file() and fracture_file.is_file():
        layers=[layer_paint(bark,bark_file,.69),layer_paint(heart,fracture_file,.62),
                layer_paint(sap,fracture_file,.48)]
    elif args.variant=="hybrid":
        raise SystemExit("Hybrid requires bark_uv.png and fracture_uv.png. Use --variant model otherwise.")


def sun_bleach(pigment):
    # Pigment, not baked texture lighting: exposed bark above the equator
    # weathered paler. The smooth normal-based mask avoids a flat top stripe.
    mat,shader,_,_=pigment
    nt=mat.node_tree
    before=shader.inputs["Color"].links[0].from_socket
    geo=nt.nodes.new("ShaderNodeNewGeometry")
    geo.location=(-420,-365)
    split=nt.nodes.new("ShaderNodeSeparateXYZ")
    split.location=(-210,-350)
    fade=nt.nodes.new("ShaderNodeMapRange")
    fade.interpolation_type="SMOOTHERSTEP"
    fade.inputs["From Min"].default_value=.07
    fade.inputs["From Max"].default_value=.94
    fade.location=(-35,-360)
    wash=nt.nodes.new("ShaderNodeMixRGB")
    wash.label="Sun-bleached crest • upper bark only"
    wash.blend_type="ADD"
    wash.inputs[2].default_value=(.071,.044,.019,1)
    wash.location=(310,310)
    nt.links.new(geo.outputs["Normal"],split.inputs[0])
    nt.links.new(split.outputs["Z"],fade.inputs[0])
    nt.links.new(fade.outputs["Result"],wash.inputs[0])
    nt.links.new(before,wash.inputs[1])
    nt.links.new(wash.outputs[0],shader.inputs["Color"])


sun_bleach(bark)

def pick(variant):
    for node,factor in layers:
        node.inputs[0].default_value=factor if variant=="hybrid" else 0
    scene["Selected material"] = variant


if args.evidence:
    pick("model")
    render(QA/"10_model.png")
    if layers:
        pick("hybrid")
        render(QA/"11_hybrid.png")
    pick(args.variant)
    contact.hide_render=True
    render(QA/"12_oblique.png",angle_cam)
    contact.hide_render=False
    scene.camera=game_cam

if not args.preview:
    pick(args.variant)
    render(OUTPUT)
    scene.camera=game_cam
    scene["Game export"] = "RGBA 1200x450 | width 8 | Godot 4870,-95 @ 2/3"
    scene["Collision crest"] = "y=55 | x=4910..5630 | sprite row ~225"
    scene["Source"] = "tools/dawn_washout.py | art/dawn_washout/README.md"
    # Open the source looking through the game camera; the inspect camera is separate.
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=="VIEW_3D":
                area.spaces.active.region_3d.view_perspective="CAMERA"
    scene.render.filepath="//../godot_project/opening/art/washout.png"
    bpy.ops.wm.save_as_mainfile(filepath=str(REPO/"art/dawn_washout.blend"))

