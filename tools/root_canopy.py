"""One valley oak. Only the two lower scaffold branches carry the trail."""
import bpy
import numpy as np
from math import cos, sin, tau
from random import Random
from mathutils import Vector

import dawn_midground_forest as f
import whiteflower_pass as wf
import root_oak_base as base
from root_oak_base import _path, UP


class Heartwood:
    """Join crotches and root flares before applying grain to the continuous skin."""
    def __init__(self):
        self.vertices, self.faces = [], []
        self.spines = []

    def limb(self, knots, steps=4):
        path = list(_path(knots, steps))
        self.spines.append(path)
        side = Vector((0.,-1.,0.))
        if abs((path[1][0]-path[0][0]).normalized().dot(side))>.91:
            side = Vector((1.,0.,0.))
        segments = 26 if len(self.spines)==1 else 16
        for i,(p,r) in enumerate(path):
            axis = (path[min(i+1,len(path)-1)][0]-path[max(i-1,0)][0]).normalized()
            side = (side - axis*side.dot(axis)).normalized()
            other = axis.cross(side)
            off = len(self.vertices)
            for j in range(segments):
                a = tau*j/segments
                t = i/(len(path)-1)
                flute = .045*sin(5*a+t*4.1)+.027*sin(9*a-t*3.4)+.019*cos(3*a+t*7)
                self.vertices.append(tuple(p+(side*cos(a)+other*sin(a))*r*(1+flute)))
                if i:
                    k = (j+1)%segments
                    self.faces.append((off+j-segments,off+k-segments,off+k,off+j))
            if i == 0:
                self.faces.append(tuple(reversed(range(off,off+segments))))
        self.faces.append(tuple(range(off,off+segments)))
        return path

    def finish(self, bg):
        mesh = bpy.data.meshes.new("OakVolume")
        mesh.from_pydata(self.vertices, [], self.faces)
        mesh.update()
        obj = bpy.data.objects.new("OakVolume",mesh)
        bpy.context.scene.collection.objects.link(obj)
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        mesh.remesh_voxel_size = .078
        mesh.use_remesh_preserve_volume = True
        bpy.ops.object.voxel_remesh()
        for kind in ("SMOOTH","DECIMATE"):
            mod = obj.modifiers.new(kind,kind)
            if kind=="SMOOTH":
                mod.factor = .64
                mod.iterations = 5
            else:
                mod.ratio = min(1., 24800/max(1,len(obj.data.polygons)*2))
                mod.use_collapse_triangulate = True
            bpy.ops.object.modifier_apply(modifier=kind)
        mesh = obj.data
        mesh.update()
        points = np.array([v.co[:] for v in mesh.vertices])
        # Directions follow the actual flow of the fibres. The closest segment
        # supplies a local arc length and transverse coordinate at each vertex.
        best = np.full(len(points), 1.e6)
        u,v = np.zeros(len(points)),np.zeros(len(points))
        for spine in self.spines:
            length = 0.
            side = Vector((0.,-1.,0.))
            for (a,r),(b,s) in zip(spine,spine[1:]):
                step = b-a
                dist = step.length
                tangent = step.normalized()
                side = (side-tangent*side.dot(tangent)).normalized()
                across = tangent.cross(side)
                # Limit the projection to a bounding box around this segment.
                p = np.array(a)
                region = np.flatnonzero(np.all(abs(points-p)<max(r,s)*1.43+dist+.2,axis=1))
                delta = points[region]-p
                w = np.clip(np.sum(delta*np.array(tangent),axis=1)/max(.001,dist),0.,1.)
                cross = delta-w[:,None]*np.array(step)
                error = np.linalg.norm(cross,axis=1)-(r+w*(s-r))
                use = error<best[region]
                ids = region[use]
                best[ids] = error[use]
                u[ids] = (cross[use]*np.array(across)).sum(axis=1)
                v[ids] = length + w[use]*dist
                length += dist
        assert np.isfinite(points).all() and np.max(best)<.26
        grain = u+.036*np.sin(v*2.1+4*u)+.018*np.cos(7*u-v)
        groove = .48+.21*np.sin(grain*16+v*.29)+.15*np.cos(grain*31+v*.6)+.08*np.sin(grain*41-v)
        acc = bg["Oak"]
        verts=[]
        for i,vertex in enumerate(mesh.vertices):
            n = vertex.normal.copy()
            p = vertex.co+n*((float(groove[i])-.5)*.042)
            shade = min(1.,max(.06,float(groove[i])+.15*n.z))
            col = f.lerp3((.135,.09,.064),(.69,.493,.291),shade)
            uv = (float(grain[i])*.81,float(v[i])*.33)
            # Mark this continuous bark for lichen on upward-facing ridges.
            verts.append((acc.add_vert(p),uv,(*col,.18),n))
        for poly in mesh.polygons:
            ids,uvs,cols,normals = map(list,zip(*(verts[i] for i in poly.vertices)))
            acc.add_face(ids,uvs,cols,normals)
        print("OAK_VOLUME",len(points),"vertices", len(mesh.polygons),"faces")
        bpy.data.objects.remove(obj,do_unlink=True)
        bpy.data.meshes.remove(mesh)


def _perch(oak, bg, curves, name, controls, rng):
    # Measurements are taken at the top of the bark, not the limb's centre.
    path = oak.limb([(x,y,z-r,r) for x,y,z,r in controls])
    points = [(round(p.x,3), round(p.z+r,3)) for p,r in path[::2]]
    curves.append(dict(id=name,kind="bough",material="wood",points=points))
    for i in (4,5,len(path)-6,len(path)-5):
        p,r=path[i]
        wf.add_fern_tuft(bg["Fern"],p+Vector((0,.15,r-.04)),rng.uniform(.23,.37),rng)
    return path


def grow(bg, fg, footprints, curves):
    rng = Random(264803)
    oak = Heartwood()
    # A single oak over the spring. The bole keeps its direction through the
    # two low junctions, then gives way to a lighter crown above the player.
    stem = oak.limb([(203.48,3.49,4.24,1.91),(203.33,3.28,6.63,1.73),
        (203.22,3.19,8.65,1.31),(203.56,2.88,10.69,1.17),
        (204.15,2.31,12.28,1.14),(204.39,2.29,13.67,1.04),
        (204.13,2.33,15.47,.99),(203.92,2.48,17.68,.92),
        (204.11,2.91,19.24,.756),(203.94,3.14,20.61,.661),
        (204.61,3.94,22.91,.535),(204.82,4.12,24.57,.395),
        (204.49,4.4,26.88,.225),(205.16,4.42,28.3,.106)])
    base.ground(bg,fg,footprints,oak)
    west = _perch(oak,bg,curves,"Giant_LowWest",[
        (196.82,1.10,14.40,.192),(197.61,1.22,14.29,.244),
        (198.55,1.08,14.09,.302),(199.51,1.13,14.07,.348),
        (200.68,1.15,14.28,.453),(202.13,1.24,14.48,.519),
        (203.47,1.43,14.19,.612),(204.35,2.01,13.73,.73)],rng)
    east = _perch(oak,bg,curves,"Giant_MidEast",[
        (204.40,1.66,18.45,.613),(205.59,1.52,18.74,.526),
        (206.64,2.17,18.96,.444),(207.88,3.59,19.03,.38),
        (209.18,5.57,18.86,.352),(210.66,7.84,18.69,.295),
        (211.94,9.76,18.79,.247),(212.95,10.86,19.03,.19)],rng)
    # A clear band of sky between the load-bearing limbs and the crown.
    leaders = []
    for knots in [
        [(203.94,3.03,20.57,.56),(202.8,3.3,21.3,.47),(201.84,3.26,22.27,.42),
         (200.05,3.12,22.82,.344),(198.21,3.81,22.89,.252),(196.,3.48,23.76,.111)],
        [(201.89,3.28,22.24,.33),(201.41,4.24,23.92,.29),
         (201.83,4.41,25.95,.155),(201.09,4.,26.88,.084)],
        [(204.60,3.85,22.87,.37),(205.95,3.74,23.97,.316),(207.2,4.48,24.39,.265),
         (208.92,5.18,24.42,.20),(210.71,6.05,25.21,.094)],
        [(204.33,3.65,22.03,.39),(204.44,5.08,22.78,.28),
         (205.71,6.1,24.27,.225),(205.77,7.04,26.28,.098)],
        [(200.82,1.21,13.86,.243),(199.98,1.63,13.16,.19),
         (199.27,2.61,12.82,.121),(198.10,3.24,13.01,.088)],
        [(209.19,5.57,18.51,.227),(210.19,6.38,17.86,.17),
         (210.79,7.14,17.02,.122),(211.66,8.12,16.67,.079)],
    ]:
        leaders.append(oak.limb(knots))
    oak.finish(bg)
    # Asymmetric airy fans. No clumps across the headroom between the branches.
    for branch,idx,d,r,k in [
        (stem,-1,(1.4,1.3,2.49),.12,2.85),(stem,-6,(-2.58,.14,2.3),.24,2.32),
        (leaders[0],-1,(-3.45,.28,1.34),.145,2.42),(leaders[0],-6,(-1.,1.1,3.81),.16,1.73),
        (leaders[0],-9,(-2.89,1.22,1.14),.245,1.69),(leaders[1],-1,(-1.2,-.52,2.4),.131,2.64),
        (leaders[1],-6,(-2.32,-.94,1.73),.163,1.76),
        (leaders[2],-1,(2.22,.21,1.2),.144,1.72),(leaders[2],-6,(1.03,.12,2.48),.2,1.49),
        (leaders[3],-1,(2.1,-.58,2.69),.148,2.65),(leaders[3],-5,(2.34,1.16,1.3),.139,1.68),
        (leaders[4],-1,(-.72,.76,-.62),.103,.81),(leaders[5],-1,(.72,1.42,-.17),.103,.81),
        (west,0,(-.26,1.28,-.31),.187,.46),(east,-1,(.32,.74,-.26),.17,.39),
        (west,20,(-1.46,1.37,-1.62),.159,.82),(east,10,(1.24,1.62,-1.75),.139,.75),
        (leaders[4],6,(-1.38,.61,-1.15),.127,.84),
        (leaders[5],6,(1.64,1.18,-1.24),.105,1.02),
        (leaders[0],8,(-2.11,-.56,-.51),.213,1.09),
        (leaders[2],11,(1.85,-1.05,1.46),.123,.93)
    ]:
        _spray(bg,rng,branch[idx][0],d,r,k)
    # Lateral shoots under the two outer tips, with their weight on the wood.
    for b,i,s in ((west,6,-1),(east,-4,1)):
        p,r = b[i]
        _spray(bg,rng,p,(s*1.09,.71,-.87),r*.54,.53)


def _twig(bg, rng, points, thickness):
    if thickness[0] > .075:
        points, thickness = zip(*_path([(*v,r) for v,r in zip(points,thickness)], 3))
    f.add_organic_tube(bg["Oak"], points, thickness, 8 if thickness[0] > .18 else 5,
                       f.hex_rgb(rng.choice(["735039", "835f42", "604530"])),
                       .45, .92, rng, bark_twist=.1, ridge_amp=.08)


def _foliage(bg, rng, tip, radius):
    # Smaller, interlocking leaf sprays instead of a single card across the fork.
    palette = ("577939", "759343", "698531", "89a34a", "a0b753")
    f.add_foliage_dome(bg["Crown"], tip + UP*(radius*.09),
                       radius*1.12, radius*.73, radius*.59, 13, radius*.82,
                       f.hex_rgb(rng.choice(palette)), rng)
    if radius > .74:
        # Smaller sprays catch the low light along the broken outline.
        for side in (-1.,1.):
            p = tip+Vector((side*rng.uniform(.5,.88),rng.uniform(-.48,.04),rng.uniform(-.16,.18)))*radius
            r = rng.uniform(.39,.73)*radius
            f.add_foliage_dome(bg["Crown"],p,r,r*.82,r*.63,6,r,
                               f.hex_rgb(rng.choice(palette)),rng)


def _spray(bg, rng, origin, reach, radius, leaves):
    """The leading shoot and the laterals break direction on different nodes."""
    d = Vector(reach)
    side = 1 if d.x > 0 else -1
    elbow = Vector((d.x*rng.uniform(.03,.21), .15*radius, -.18*d.z))
    a = origin + d*.25 + elbow*.66
    b = origin + d*.52 + elbow*.75
    c = origin + d*.76 + Vector((-.04*d.x, .12, .047*d.z))
    end = origin + d
    _twig(bg, rng, [origin,a,b,c,end], [radius,radius*.77,radius*.52,radius*.24,.018])
    for j, joint in enumerate((a,b,c)):
        direction = -side if j == 1 else side
        run = Vector((direction*rng.uniform(.54,1.06), rng.uniform(-.30,.51),
                      rng.uniform(.44,1.04))) * leaves
        tip = joint + run
        fork = joint + run*.55 + Vector((.12*direction,0.,-.09))*leaves
        _twig(bg,rng,[joint,fork,tip],[radius*(.43-.095*j),radius*.16,.012])
        _foliage(bg,rng,tip,leaves*rng.uniform(.62,.94))
        if leaves > .7 and j != 1:
            off = fork+Vector((direction*.55,-.31,.16))*leaves
            _twig(bg,rng,[fork,off-UP*.19,off],[radius*.14,.037,.009])
            _foliage(bg,rng,off,leaves*.46)
    _foliage(bg,rng,end,leaves)


def woodland(bg, curves):
    """Fill in leaf fans on the lower route, keeping the jump spans readable."""
    rng = Random(12408)
    wood = [Vector(p) for p in bg["Oak"].verts if p[2] < 14. and p[1] < 5.]
    def bud(x,y,z):
        near = Vector((x,y,z))
        return min(wood,key=lambda p:(p-near).length_squared)

    for c in curves:
        key = c["id"]
        if not key.startswith(("FirstOak_", "RightOak")):
            continue
        sign = -1 if "_West" in key else 1
        marks = c["points"][::sign]
        x,z = marks[-1]
        _spray(bg,rng,bud(x,.86,z-.2),(sign*.38,1.34,-1.16),.14,.59)
        x,z = marks[len(marks)//2]
        _spray(bg,rng,bud(x,1.51,z-.28),(sign*1.21,1.35,-1.39),.14,.69)
    # Short suckers on the clearing edge leave the combat space open.
    _spray(bg,rng,bud(239.32,3.79,11.16),(3.94,.75,1.37),.27,1.51)
    _spray(bg,rng,bud(238.36,3.73,11.44),(-3.19,1.01,1.94),.26,1.22)
