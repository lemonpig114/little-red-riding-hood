"""Build the continuous creek behind the playable oak and bridge. Blender +Y is upstream."""
import sys, random
from pathlib import Path
from math import sin, cos, exp, tau, pi
import bpy, bmesh
from mathutils import Vector, Euler, kdtree
sys.path.insert(0, str(Path(__file__).resolve().parent))
import dawn_midground_forest as f

f.clear_scene()
rng = random.Random(27129)
u = rng.uniform
out = f.ROOT / "godot_project/valley/grove"
collection = f.get_or_create_collection("Post bridge - river catchment")
parts = {}
for name, tex in dict(Earth="terrain_forest_meadow", Oak="bark_oak", Birch="bark_birch_mid",
                      Crown="foliage_cluster_oak", Hazel="foliage_cluster_shrub", Stone="terrain_forest_meadow").items():
    parts[name] = f.MeshAccumulator(name, f.make_preview_material(name, tex+".png", alpha_clip=name in ("Crown","Hazel")))

def axis(y):
    return 50.1 + 2.6*sin(.21*y) - .21*y

def width(y):
    return 10.6 - 6.9*f.smoothstep(0, 17, y) + .75*cos(.72*y)

def height(x,y):
    d = abs(x-axis(y))-width(y)
    step = f.smoothstep(-1.1, 1.3, d)
    high = f.smoothstep(-.8, 9., d)
    ridge = .88*sin(.29*x+.21*y)+.69*sin(.67*x-.31*y)+.31*sin(x*.8+y*1.14)
    base = 2.05+ridge+.072*y+2.1*exp(-((x-21)/6)**2)-1.4*exp(-((x-28)/4)**2-((y-5)/7)**2)
    return -4.8*(1-f.smoothstep(-1,4,y))-3.75+step*1.57+high*base+.14*sin(x*1.78+y*.91)+.08*sin(x*4.3-y*2.1)

def earth(x,y):
    t = f.clamp(.52+.27*sin(x*.84+y*.36)+.21*cos(y*2.2-x*.8))
    return f.lerp3(f.hex_rgb("364735"),f.hex_rgb("9f9a53"),t)

f.build_terrain_strip(parts["Earth"],-23,112,-1,49,370,170,height,earth)
def grow(x,y,z,h,r,lean):
    pale=r<.32
    trunk=parts["Birch" if pale else "Oak"]
    bark=f.hex_rgb("987c67" if pale else "885f4d")
    green=f.hex_rgb(rng.choice(["9db05c","aabe6d","728747","718748"]))
    close=y<23
    phase=u(0,tau)
    sweep=u(.25,.57) if pale else u(.32,.91)
    up=Vector((0,0,1))
    def radial(a):
        return Vector((cos(a),sin(a),0))
    def spine(t):
        w=t*(2-t)
        p=Vector((x+lean*w,y,z-.28+h*t))
        p+=radial(phase)*sweep*sin(t*7)*min(t*5,1)
        p+=radial(phase+1.8)*sweep*.42*sin(t*11)*w
        return p
    def girth(t):
        return r*(1.02-t**1.6+.76*exp(-t*22)+.05*sin(17*t))
    def tube(points,radii,n):
        f.add_organic_tube(trunk,points,radii,n,bark,.53,.99,rng,ridge_amp=.097)
    def bloom(p,k,n):
        f.add_foliage_dome(parts["Crown"],p,k,k*u(.62,1.03),k*u(.45,.81),n,k*.81,green,rng)
    steps=25 if close else 15
    samples=[j/steps for j in range(steps+1)]
    tube([spine(t) for t in samples],[max(r*.04,girth(t)) for t in samples],10 if close else 7)
    if close:
        for j in range(6):
            a=j*tau/6+u(-.4,.4)
            run=radial(a)*r*u(2.4,4.9)
            root=[spine(.028)]
            for t in [.28,.58,.81,1.]:
                p=spine(0)+run*t+radial(a+1.57)*r*.28*sin(t*6)
                p.z=height(p.x,p.y)+r*(.94-1.31*t)
                root.append(p)
            tube(root,[r*s for s in [.76,.47,.24,.13,.035]],6)
    # Spiral phyllotaxis, varied insertion height and a crown biased toward the opening.
    count=rng.randint(5,7) if close else 4
    start=u(.26,.45) if not pale else u(.37,.58)
    for j in range(count):
        t=start+(.88-start)*(j+u(.03,.89))/count
        a=phase+j*2.39996+u(-.46,.46)
        length=h*(1.-.67*t)*u(.28,.48)
        base=spine(t)
        radius=girth(t)*u(.48,.77)
        lateral=radial(a)
        side=radial(a+pi/2)
        bend=u(-.34,.34)
        lift=u(.03,.37)+t*.65
        curl=u(.04,.14)
        def arm(s):
            run=lateral*(.79*s+.14*sin(pi*s))
            rise=up*(lift*s+.26*s*s+curl*sin(2*pi*s))
            crook=side*(bend*sin(pi*s)+.05*sin(3*pi*s))
            return base+length*(run+rise+crook)+up*(.022*length*sin(11*s))
        ts=[i/12 for i in range(13)] if close else [i/6 for i in range(7)]
        tube([arm(s) for s in ts],[radius*(1.19-.97*s-.16*sin(pi*s)) for s in ts],7 if close else 5)
        bloom(arm(1),max(.74,length*.48),18)
        for m in range(2 if close else 1):
            s=u(.26,.49)+m*.29
            start_p=arm(s)
            v=radial(a+(-1 if m else 1)*u(.68,1.74))
            reach=length*u(.35,.63)
            twig=[]
            for q in range(7):
                t2=q/6
                twig.append(start_p+reach*(v*t2+up*(.24*t2+.69*t2*t2)+lateral*.16*sin(t2*5)))
            tube(twig,[radius*(1-s)*(.63-.57*q/6) for q in range(7)],5)
            bloom(twig[-1],reach*.66,10)
            if close:
                tip=twig[4]+reach*(up*.61-side*.25)
                tube([twig[3],twig[4]+lateral*.13,tip],[radius*.19,radius*.11,.009],4)
                bloom(tip,reach*.31,6)
    bloom(spine(1),h*.17,23)

for x,y,h,r,lean in [(12,5,14,.53,1),(18,8,15,.63,-2),(24,13,17,.31,2),(25,12,16,.22,-.5),
                     (30.6,10,16,.38,-2),(37.8,6,17,.56,1.7),(39,10,14,.22,.8),(60,8,17,.61,-2),
                     (63,5,12,.29,-1),(71,4,16,.7,2)]+[
    (u(-10,95),u(13,47),u(10,24),u(.16,.64),u(-2.8,2.8)) for i in range(115)]:
    z=height(x,y)
    if z < -1.7: continue
    grow(x,y,z,h,r,lean)

for i in range(296):
    y = u(2,35)
    x = u(2,84) if i%2 else axis(y)+rng.choice([-1,1])*(width(y)+u(1,6))
    z = height(x,y)
    if z < -2.38: continue
    k = u(.32,1.26)
    f.add_storybook_shrub(parts["Hazel"],(x,y,z+.16*k),k,k*.78,k*u(.44,.91),
                          f.hex_rgb(rng.choice(["7e974b","627d46","a8ae64"])),rng,lobes=2)

# Intersect tilted fracture planes with a rounded core. The same family of
# joints repeats within one outcrop; stream cobbles have softer worn corners.
stone_random = random.Random(2397)
ru = stone_random.uniform
def core(level):
    bm=bmesh.new()
    bmesh.ops.create_icosphere(bm,subdivisions=level,radius=1.)
    bm.verts.index_update()
    data=([v.co.copy() for v in bm.verts], [tuple(v.index for v in face.verts) for face in bm.faces])
    bm.free()
    return data

cores=[core(2),core(3)]
footprints=[]
def rock(x,y,z,k,angle=None):
    acc=parts["Stone"]
    wet=z < -2.31
    angle=ru(-.62,.62) if angle is None else angle
    rot=Euler((ru(-.18,.21),ru(-.24,.26),angle)).to_matrix()
    size=Vector((k,ru(.57,.91)*k,ru(.38,.78)*k))
    planes=[]
    for axis in range(3):
        for sign in [-1,1]:
            normal=Vector([ru(-.24,.24) for _ in range(3)])
            normal[axis]=sign
            planes.append(normal.normalized()/ru(.75,1.05))
    for _ in range(5):
        planes.append(Vector([ru(-1.,1.) for _ in range(3)]).normalized()/ru(.94,1.27))
    # Sink into the bank and build a contact footprint for the terrain wash.
    if not wet:
        z-=.19*k
    origin=Vector((x,y,z))
    footprints.append((origin,k))
    directions,faces=cores[int(k>.79 and y<18)]
    offset=len(acc.verts)
    shade=ru(.74,1.12)
    colors=[]
    normals=[]
    for d in directions:
        # A rounded maximum keeps the face broad and bevels only the arris.
        exponent=5 if wet else 23
        weights=[max(.0,d.dot(n))**exponent for n in planes]
        distance=sum(weights)**(-1/exponent)
        n=sum((p*w for p,w in zip(planes,weights)),Vector()).normalized()
        local=d*distance*size*ru(.965,1.035)
        p=origin+rot@local
        acc.add_vert(p)
        normal=(rot@Vector([n[j]/size[j] for j in range(3)])).normalized()
        normals.append(tuple(normal))
        colors.append((shade*.38,shade*.344,shade*.319,f.clamp(.5+.58*d.z)))
    for face in faces:
        a,b,c=(Vector(acc.verts[offset+i]) for i in face)
        flat=(b-a).cross(c-a).normalized()
        bevel=[Vector(normals[i]).lerp(flat,.18 if wet else .44).normalized() for i in face]
        acc.add_face([offset+i for i in face],[(0,0)]*3,[colors[i] for i in face],bevel)

for i in range(154):
    y=u(.5,30)
    x=axis(y)+rng.choice([-1,1])*(width(y)+u(-1.85,2.35))
    rock(x,y,height(x,y)-.04,u(.23,1.24))
for i in range(40):
    y=u(4.,22.)
    rock(axis(y)+u(-3,3),y,-2.94,u(.17,.83))

# Broken mats of woodrush; grade from waterline to pale tips on the sunny shoulders.
grass=parts["Earth"]
for i in range(1430):
    x,y=u(7,77),u(1,24)
    if height(x,y)<-2.5: continue
    for n in range(5):
        bx,by=x+u(-.6,.6),y+u(-.45,.45)
        z=height(bx,by)-.06
        h=u(.13,.54)
        for j in range(5):
            a=u(0,tau)
            w=u(.018,.055)
            dx,dy=cos(a)*w,sin(a)*w
            low=(.07,.115,.056,.53)
            high=rng.choice([(.36,.42,.12,.94),(.51,.48,.19,1.),(.24,.34,.09,.89)])
            l=grass.add_vert((bx-dx,by-dy,z))
            r=grass.add_vert((bx+dx,by+dy,z))
            tip=grass.add_vert((bx+dy*h*18,by-dx*h*18,z+h*u(.46,1.)))
            grass.add_face([l,r,tip],[(0,0)]*3,[low,low,high],[(0,0,1)]*3)
for i in range(125):
    x,y=u(15,70),u(1,12)
    if height(x,y)>-2.41:
        rock(x,y,height(x,y)-.07,u(.18,.72))
# Colonies in damp hollows, rather than isolated round bushes on the bank face.
for i in range(40):
    x,y=u(22,38),u(1.5,5.8)
    z=height(x,y)
    k=u(.27,.81)
    if z < -3.15: continue
    rock(x,y,z-.16,k)
    f.add_storybook_shrub(parts["Hazel"],(x+.15,y,z+.15*k),k,.61*k,.64*k,
                          f.hex_rgb(rng.choice(["586540","819152","99ac5e"])),rng,lobes=2)

# Granite ribs, exposed at the steepest part of the slope and either side
# of the old piers. Each has a half-buried footing and a fan of loose scree.
for x,y,k,az in [(19,4,1.9,.22),(23.8,4.8,1.56,-.31),(26.4,3.9,2.12,-.24),
                 (30.7,5.3,1.12,.31),(32.6,3.4,1.87,.32),(35.4,4.9,1.34,.4),
                 (39.8,7.1,1.64,-.19),(43.8,9,1.28,-.1),(49,9,.86,.14),
                 (54.2,10,1.11,-.17),(61.2,5,2.04,-.24),(65,3.8,1.61,-.32)]:
    rock(x,y,height(x,y)-.13,k,az)
    for i in range(12):
        a=ru(.05,pi-.05)
        px=x+cos(a)*k*ru(.83,1.29)
        py=y-sin(a)*k*ru(.44,.95)
        rock(px,py,height(px,py)-.05,k*ru(.09,.47),az+ru(-.25,.25))

# Stone contact occlusion, anchored to the actual ground rather than a screen-space decal.
ground=parts["Earth"]
tree=kdtree.KDTree(len(footprints))
for i,(p,k) in enumerate(footprints):
    tree.insert(p,i)
tree.balance()
occlusion={}
idx=0
for face in ground.faces:
    for vertex in face:
        if vertex not in occlusion:
            p=Vector(ground.verts[vertex])
            ao=1.
            for center,i,d in tree.find_range(p,3.6):
                k=footprints[i][1]
                distance=(d+.31*max(0,p.z-center.z))/k
                ao=min(ao,.24+.76*f.smoothstep(.55,1.47,distance))
            occlusion[vertex]=ao
        r,g,b,a=ground.loop_cols[idx]
        ao=occlusion[vertex]
        ground.loop_cols[idx]=(r*ao,g*ao,b*ao,a)
        idx+=1

# Oak shoots at the play plane. Only their parent socket moves with the spring.
for key,tex in [("Shoot","bark_oak"),("Buds","foliage_cluster_oak")]:
    parts[key]=f.MeshAccumulator(key,f.make_preview_material(key,tex+".png",alpha_clip=key=="Buds"))
for x,z,dx,dz in [(23.2,4.84,1.61,-.83),(24.07,4.94,.68,-.52),(29.61,4.77,1.91,-.54),
                  (31.75,4.83,1.43,.92),(34.61,5.28,-.77,-.65)]:
    base=Vector((x,0,z))
    for side in [1,-1]:
        path=[]
        for i in range(11):
            t=i/10
            p=base+Vector((dx*t,.26*t,dz*t-.27*sin(pi*t)+.061*sin(7*t)))
            if side<0 and t>.3:
                p+=Vector((-.38*dx,.31,-dz*.84))*(t-.3)
            path.append(p)
        f.add_organic_tube(parts["Shoot"],path,[.079*(1-i*.091) for i in range(11)],7,
                           f.hex_rgb("764529"),.39,.83,rng)
        for j in [6,9,10]:
            k=u(.18,.35)
            f.add_foliage_dome(parts["Buds"],path[j],k,k*.91,k*.62,11,k*.87,
                               f.hex_rgb("809044"),rng)
bpy.context.preferences.filepaths.save_version=0
# Split opaque and cutout surfaces into spatial cells for frustum and shadow culling.
# Keep each corner normal/UV intact, including where a branch crosses a cell.
def chunks(name, src):
    if name in ("Shoot", "Buds"):
        return [src]
    tiles={}
    offset=0
    for face in src.faces:
        x,y,z=src.verts[face[0]]
        key=(int((x+25)//13), int((y+1)//14), int((z+3)//13))
        if key not in tiles:
            tiles[key]=(f.MeshAccumulator(name+"_"+str(len(tiles)),src.material),{})
        dst, remap=tiles[key]
        for i in face:
            if i not in remap:
                remap[i]=dst.add_vert(src.verts[i])
        section=slice(offset,offset+len(face))
        dst.add_face([remap[i] for i in face],src.loop_uvs[section],src.loop_cols[section],src.loop_norms[section])
        offset+=len(face)
    return [chunk for chunk,_ in tiles.values()]

objs=[]
for name,acc in parts.items():
    for tile in chunks(name,acc):
        objs.append(tile.to_blender_object(collection))
f.export_objects(objs,out/"post_forest.glb")
bpy.ops.wm.save_as_mainfile(filepath=str(f.ROOT/"art/post_forest.blend"),compress=True)
