"""Blender 5.2: blender -b -t 4 -P tools/woodland_bench.py

Upgraded sculptural 3D woodland oak-and-iron rest bench for Whiteflower Valley
Room 0 (x = 723). Preserves exact seat/back/leg/armrest envelope so Red Riding
Hood's seating pose (bench_pose.gd) and bench_check.gd remain pixel-accurate,
while upgrading geometry to hand-hewn cambered planks, folded cloth ribbon bow
and swallowtail pennants, forged iron scroll brackets & riveted ferrules,
organic velvety moss pads & creeping ivy, grain-aligned UVs, and baked vertex AO.

Coordinate convention (metric):
  - Origin (0, 0, 0) on the ground between the two trestles
  - +X follows the length of the slats
  - -Y faces front (toward camera after export_yup=True)
  - +Z is up
"""
from math import cos, exp, pi, sin, sqrt, tau
from pathlib import Path
from random import Random

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[1]
SCENE = ROOT / "art" / "woodland_bench.blend"
GAME = ROOT / "godot_project" / "valley" / "grove" / "woodland_bench.glb"

rng = Random(682)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0


def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else (hi if v > hi else v)


def smoothstep(e0, e1, x):
    t = clamp((x - e0) / (e1 - e0))
    return t * t * (3.0 - 2.0 * t)


def dye(name, code, metal=0.0, rough=0.78):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    lin = tuple((c / 255.0) ** 2.2 for c in bytes.fromhex(code))
    mat.diffuse_color = (*lin, 1.0)
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = mat.diffuse_color
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    # Wire vertex color attribute (AO) into Multiply preview if present
    mat.use_backface_culling = False
    return mat


# Refined painterly dark-woodland palette (rich aged oak & walnut, deep burgundy sash, muted moss)
oak = [dye("Slat_" + str(i), h, 0.0, 0.80) for i, h in enumerate(("7e5337", "70462e", "865a3c", "694430"))]
rail = dye("Linden", "5c3828", 0.0, 0.84)
grain_dark = dye("Checks", "3c2119", 0.0, 0.90)
lit = dye("Worn", "a87c50", 0.0, 0.72)
iron = dye("Iron", "342e32", 0.62, 0.52)
stud = dye("Brass", "a17642", 0.78, 0.42)
reed = dye("Twine", "9c7752", 0.0, 0.92)
red = dye("Ribbon", "96272c", 0.0, 0.82)
edge = dye("RibbonHem", "c99662", 0.0, 0.78)
lichen = [dye("Lichen_" + str(i), h, 0.0, 0.95) for i, h in enumerate(("384523", "4d5a29", "606b30"))]
ivy = dye("Ivy", "314526", 0.0, 0.82)


def attach(o, name, mat, bevel=0.0):
    o.name = name
    o.data.materials.append(mat)
    if bevel:
        mod = o.modifiers.new("Worn arrises", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.harden_normals = False
    return o


def hewn_plank(name, pos, size, mat, pitch=0.0, arch=0.0, dish=0.0, bevel=0.0085, seed_v=0.0):
    """Hand-hewn oak timber plank with subtle worn camber, edge irregularities, and smooth bevel."""
    sx, sy, sz = size
    bm = bmesh.new()
    nx, ny, nz = 20, 4, 2
    # Build subdivided box grid directly in local space
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True)
    # Use clean structured grid via subdivide along X
    bm.free()

    # Build exact structured subdivided box (nx x ny x nz)
    bm = bmesh.new()
    # Create outer shell vertices on a regular surface lattice
    xs = [-0.5 * sx + sx * i / nx for i in range(nx + 1)]
    ys = [-0.5 * sy + sy * j / ny for j in range(ny + 1)]
    zs = [-0.5 * sz + sz * k / nz for k in range(nz + 1)]

    def deform(x, y, z):
        u = x / (0.5 * sx) if sx > 1e-4 else 0.0  # -1..1
        v = y / (0.5 * sy) if sy > 1e-4 else 0.0
        w = z / (0.5 * sz) if sz > 1e-4 else 0.0
        # Gentle hand-planed ripple along grain
        ripple = 0.0014 * sin(x * 7.5 + seed_v) + 0.0008 * cos(x * 19.0 - seed_v * 1.7)
        # Worn seat dish (gentle depression near center where travelers sit)
        z_out = z + ripple * (1.0 if w > 0 else 0.4)
        if dish > 0.0 and w > 0:
            z_out -= dish * exp(-((u * 1.35) ** 2)) * (0.5 + 0.5 * (1.0 - abs(v)))
        # Graceful craftsman arch on top backrest rail
        if arch > 0.0 and w > 0:
            z_out += arch * (1.0 - smoothstep(0.15, 0.96, abs(u)))
        # Subtle soft chamfering at corners + weathered edge wave
        edge_wave = 0.0012 * sin(x * 13.0 + seed_v * 2.3) * (abs(v) > 0.85)
        y_out = y + edge_wave
        return Vector((x, y_out, z_out))

    # Build 6 faces of the box with matching shared corner grid
    grid = {}

    def get_v(i, j, k):
        key = (i, j, k)
        if key not in grid:
            grid[key] = bm.verts.new(deform(xs[i], ys[j], zs[k]))
        return grid[key]

    # Top (+Z) and Bottom (-Z)
    for i in range(nx):
        for j in range(ny):
            bm.faces.new((get_v(i, j, nz), get_v(i + 1, j, nz), get_v(i + 1, j + 1, nz), get_v(i, j + 1, nz)))
            bm.faces.new((get_v(i, j + 1, 0), get_v(i + 1, j + 1, 0), get_v(i + 1, j, 0), get_v(i, j, 0)))
    # Front (-Y) and Back (+Y)
    for i in range(nx):
        for k in range(nz):
            bm.faces.new((get_v(i, 0, k), get_v(i + 1, 0, k), get_v(i + 1, 0, k + 1), get_v(i, 0, k + 1)))
            bm.faces.new((get_v(i + 1, ny, k), get_v(i, ny, k), get_v(i, ny, k + 1), get_v(i + 1, ny, k + 1)))
    # Left (-X) and Right (+X)
    for j in range(ny):
        for k in range(nz):
            bm.faces.new((get_v(0, j + 1, k), get_v(0, j, k), get_v(0, j, k + 1), get_v(0, j + 1, k + 1)))
            bm.faces.new((get_v(nx, j, k), get_v(nx, j + 1, k), get_v(nx, j + 1, k + 1), get_v(nx, j, k + 1)))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    o = bpy.data.objects.new(name, mesh)
    o.location = pos
    o.rotation_euler.x = pitch
    bpy.context.collection.objects.link(o)
    return attach(o, name, mat, bevel)


def bar(name, pos, size, mat, rounding=0.005, pitch=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos)
    o = bpy.context.object
    o.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.rotation_euler.x = pitch
    for f in o.data.polygons:
        f.use_smooth = True
    return attach(o, name, mat, rounding)


def tube(name, pts, r, mat, smooth=True, res=4, bevel_res=2):
    data = bpy.data.curves.new(name, type="CURVE")
    data.dimensions = "3D"
    data.bevel_depth = r
    data.bevel_resolution = bevel_res
    data.resolution_u = res
    data.use_fill_caps = True
    if smooth:
        curve = data.splines.new("BEZIER")
        curve.bezier_points.add(len(pts) - 1)
        for b, p in zip(curve.bezier_points, pts):
            b.co = p
            b.handle_left_type = b.handle_right_type = "AUTO"
    else:
        curve = data.splines.new("POLY")
        curve.points.add(len(pts) - 1)
        for b, p in zip(curve.points, pts):
            b.co = (*p, 1.0)
    o = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(o)
    return attach(o, name, mat)


def seed(name, pos, size, mat, subdiv=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, location=pos)
    o = bpy.context.object
    o.scale = size
    for f in o.data.polygons:
        f.use_smooth = True
    return attach(o, name, mat)


def patch(name, verts, faces, mat):
    m = bpy.data.meshes.new(name)
    m.from_pydata(verts, [], faces)
    for f in m.polygons:
        f.use_smooth = True
    m.update()
    o = bpy.data.objects.new(name, m)
    bpy.context.collection.objects.link(o)
    return attach(o, name, mat)


def bolt_with_washer(name, pos, radius, mat_bolt, mat_washer, axis="Z"):
    """Domed antique-brass carriage bolt seated in a dark forged iron washer."""
    if axis == "Z":
        seed(name + "_w", (pos[0], pos[1], pos[2] - 0.001), (radius * 1.42, radius * 1.42, 0.003), mat_washer, 1)
        seed(name, pos, (radius, radius, radius * 0.45), mat_bolt, 2)
    else:
        seed(name + "_w", (pos[0], pos[1] + 0.002, pos[2]), (radius * 1.38, 0.004, radius * 1.38), mat_washer, 1)
        seed(name, pos, (radius, radius * 0.58, radius), mat_bolt, 2)


def turned_finial(name, pos, pitch, mat_wood, mat_cap):
    """Sculpted beveled post finial with decorative collar molding."""
    bm = bmesh.new()
    # Lathe profile around local Z
    prof = [
        (-0.015, 0.044),
        (0.000, 0.049),
        (0.014, 0.047),
        (0.024, 0.036),
        (0.038, 0.044),
        (0.056, 0.034),
        (0.070, 0.016),
        (0.078, 0.002),
    ]
    sides = 8
    rings = []
    for z, r in prof:
        ring = []
        for k in range(sides):
            ang = tau * k / sides + pi / sides
            ring.append(bm.verts.new((r * cos(ang), r * sin(ang), z)))
        rings.append(ring)
    for i in range(1, len(rings)):
        r0, r1 = rings[i - 1], rings[i]
        for k in range(sides):
            kn = (k + 1) % sides
            f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
            f.smooth = True
    bm.faces.new(rings[-1]).smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    o = bpy.data.objects.new(name, m)
    o.location = pos
    o.rotation_euler.x = pitch
    bpy.context.collection.objects.link(o)
    return attach(o, name, mat_cap)


def moss_pad(name, center, rx, ry, rz, mat, tilt_x=0.0, tilt_y=0.0):
    """Flattened, organically lobed velvety woodland moss cushion (replaces round pebbles)."""
    bm = bmesh.new()
    u_steps, v_steps = 10, 4
    ph = rng.uniform(0.0, tau)
    rings = []
    for iv in range(v_steps + 1):
        phi = (pi * 0.52) * (iv / v_steps)
        ring = []
        for iu in range(u_steps):
            th = tau * iu / u_steps
            lobe = 1.0 + 0.26 * sin(3.0 * th + ph) + 0.16 * cos(5.0 * th - ph)
            bump = 1.0 + 0.14 * sin(4.0 * th + 2.5 * phi + ph)
            x = rx * sin(phi) * cos(th) * lobe
            y = ry * sin(phi) * sin(th) * lobe
            z = rz * cos(phi) * bump
            p = Matrix.Rotation(tilt_x, 3, "X") @ Matrix.Rotation(tilt_y, 3, "Y") @ Vector((x, y, z))
            ring.append(bm.verts.new(Vector(center) + p))
        rings.append(ring)
    for iv in range(1, v_steps + 1):
        r0, r1 = rings[iv - 1], rings[iv]
        for iu in range(u_steps):
            iun = (iu + 1) % u_steps
            f = bm.faces.new((r0[iu], r0[iun], r1[iun], r1[iu]))
            f.smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    o = bpy.data.objects.new(name, m)
    bpy.context.collection.objects.link(o)
    return attach(o, name, mat)


def ivy_leaf_at(name, pos, direction, normal_v, size, mat):
    """Tiny sculpted 3-lobed woodland ivy leaf hugging the damp bench legs."""
    d = Vector(direction).normalized()
    n = Vector(normal_v).normalized()
    s = d.cross(n).normalized()
    n = s.cross(d).normalized()
    p0 = Vector(pos)
    p_mid = p0 + d * (size * 0.48) + n * (size * 0.10)
    p_tip = p0 + d * size - n * (size * 0.04)
    p_l1 = p0 + d * (size * 0.36) - s * (size * 0.48) + n * (size * 0.06)
    p_l2 = p0 + d * (size * 0.68) - s * (size * 0.24) + n * (size * 0.04)
    p_r1 = p0 + d * (size * 0.36) + s * (size * 0.48) + n * (size * 0.06)
    p_r2 = p0 + d * (size * 0.68) + s * (size * 0.24) + n * (size * 0.04)
    verts = [p0, p_mid, p_tip, p_l1, p_l2, p_r1, p_r2]
    faces = [(0, 3, 1), (3, 4, 1), (4, 2, 1), (0, 1, 5), (5, 1, 6), (6, 1, 2)]
    return patch(name, verts, faces, mat)


def ribbon_strip(name, center_pts, widths, normals, thickness, mat, stitch_mat=None):
    """True 3D folded cloth ribbon strip with subtle thickness, center fold crease, and stitched edge."""
    bm = bmesh.new()
    n = len(center_pts)
    rows_top = []
    rows_bot = []
    stitch_l, stitch_r = [], []
    for i in range(n):
        p = Vector(center_pts[i])
        if i == 0:
            tan = (Vector(center_pts[1]) - p).normalized()
        elif i == n - 1:
            tan = (p - Vector(center_pts[-2])).normalized()
        else:
            tan = (Vector(center_pts[i + 1]) - Vector(center_pts[i - 1])).normalized()
        nrm = Vector(normals[i]).normalized()
        side = tan.cross(nrm)
        if side.length < 1e-4:
            side = Vector((1.0, 0.0, 0.0))
        side.normalize()
        nrm = side.cross(tan).normalized()
        hw = widths[i] * 0.5
        # Slight cloth cupping across ribbon width
        t_row = []
        b_row = []
        for k, s_f in enumerate((-1.0, -0.45, 0.0, 0.45, 1.0)):
            cup = (1.0 - s_f * s_f) * hw * 0.16
            pt = p + side * (hw * s_f) + nrm * cup
            t_row.append(bm.verts.new(pt + nrm * (thickness * 0.5)))
            b_row.append(bm.verts.new(pt - nrm * (thickness * 0.5)))
            if k == 0:
                stitch_l.append(pt + nrm * (thickness * 0.65) + side * (hw * 0.10))
            elif k == 4:
                stitch_r.append(pt + nrm * (thickness * 0.65) - side * (hw * 0.10))
        rows_top.append(t_row)
        rows_bot.append(b_row)

    for i in range(n - 1):
        for k in range(4):
            bm.faces.new((rows_top[i][k], rows_top[i][k + 1], rows_top[i + 1][k + 1], rows_top[i + 1][k])).smooth = True
            bm.faces.new((rows_bot[i][k + 1], rows_bot[i][k], rows_bot[i + 1][k], rows_bot[i + 1][k + 1])).smooth = True
        # Side edges
        bm.faces.new((rows_bot[i][0], rows_top[i][0], rows_top[i + 1][0], rows_bot[i + 1][0])).smooth = True
        bm.faces.new((rows_top[i][4], rows_bot[i][4], rows_bot[i + 1][4], rows_top[i + 1][4])).smooth = True

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    o = bpy.data.objects.new(name, m)
    bpy.context.collection.objects.link(o)
    attach(o, name, mat)
    if stitch_mat is not None:
        tube(name + "_stitch", stitch_l, 0.0018, stitch_mat, False, res=2, bevel_res=1)
        tube(name + "_stitchR", stitch_r, 0.0018, stitch_mat, False, res=2, bevel_res=1)
    return o


def paint_slat(slat, y, z, length, count, on_top=False):
    bpy.context.view_layer.update()
    verts, faces = [], []
    for _ in range(count):
        cx = rng.uniform(-length * 0.43, length * 0.43)
        half = min(rng.uniform(0.055, 0.28), length * 0.49 - abs(cx))
        gap = rng.uniform(-0.74, 0.74)
        ridge = rng.uniform(0.0009, 0.0032)
        i = len(verts)
        for u, d in [(-1, 0), (-0.36, 0.25), (0.33, 0.65), (1, 0.3), (0.29, 1.7), (-0.44, 1.45)]:
            p = (cx + u * half, y * gap + d * ridge, z + 0.0014) if on_top else (
                cx + u * half, -y - 0.0014, z * gap + d * ridge
            )
            verts.append(slat.matrix_world @ Vector(p))
        faces.append([i + j for j in range(6)])
    patch("Drying splits", verts, faces, grain_dark)


# =====================================================================
# 1. SEAT BOARDS (exact top surface z = 0.452m for bench_pose.gd!)
# =====================================================================
for i in range(4):
    y = -0.207 + i * 0.133
    obj = hewn_plank(
        f"Seat board_{i}", (0.0, y, 0.428), (2.02, 0.123, 0.048),
        oak[(i + 2) % 4], pitch=0.0, dish=0.0055 if i in (1, 2) else 0.0025,
        bevel=0.0085, seed_v=i * 3.1,
    )
    paint_slat(obj, 0.0615, 0.024, 2.02, 16, True)
    for x in (-0.814, 0.814):
        bolt_with_washer("Seat pin", (x, y, 0.454), 0.012, stud, iron, "Z")
    if i == 0:
        paint_slat(obj, 0.0615, 0.024, 2.02, 14)

# =====================================================================
# 2. BACKREST SLATS (exact tilt -0.205 rad, top plank gets subtle craftsman arch!)
# =====================================================================
for i, (z, width) in enumerate(((0.552, 0.090), (0.676, 0.098), (0.824, 0.142))):
    y = 0.206 + (z - 0.5) * 0.208
    obj = hewn_plank(
        f"Back rail_{i}", (0.0, y, z), (2.014, 0.047, width),
        oak[i], pitch=-0.205, arch=0.018 if i == 2 else 0.0,
        bevel=0.0085, seed_v=11.0 + i * 4.3,
    )
    paint_slat(obj, 0.0235, width * 0.5, 2.014, 22)
    for x in (-0.814, 0.0, 0.814):
        bolt_with_washer("Round bolt", (x, y - 0.026, z), 0.013, stud, iron, "Y")

# =====================================================================
# 3. APRONS, TRESTLES, SPLAYED LEGS, TURNED FINIALS & FORGED IRONWORK
# =====================================================================
hewn_plank("Front apron", (0, -0.188, 0.358), (1.63, 0.064, 0.080), rail, bevel=0.006, seed_v=21.0)
hewn_plank("Rear apron", (0, 0.172, 0.334), (1.63, 0.064, 0.099), rail, bevel=0.006, seed_v=25.0)
hewn_plank("Understretcher", (0.0, 0.032, 0.125), (1.72, 0.073, 0.092), rail, bevel=0.006, seed_v=29.0)
bar("Backstay", (0.0, 0.280, 0.643), (0.046, 0.042, 0.475), iron, 0.006, -0.205)

# Decorative forged iron center under-arch scroll beneath front apron
for s in (-1, 1):
    tube(
        f"Center_scroll_{s}",
        [(s * 0.02, -0.195, 0.32), (s * 0.16, -0.195, 0.295), (s * 0.26, -0.195, 0.24),
         (s * 0.22, -0.195, 0.205), (s * 0.17, -0.195, 0.228)],
        0.009, iron, True, res=5, bevel_res=2,
    )

for s in [-1, 1]:
    x = s * 0.814
    bar("Seat carrier", (x, -0.002, 0.369), (0.107, 0.558, 0.074), rail, 0.006)
    for y, inc in ((-0.215, -0.115), (0.218, 0.114)):
        bar("Splayed leg", (x, y, 0.184), (0.099, 0.097, 0.398), rail, 0.009, inc)
        # Riveted forged iron shoe ferrule
        bar("Iron shoe", (x, y + inc * 0.124, 0.047), (0.105, 0.105, 0.052), iron, 0.005, inc)
        for rx in (-0.032, 0.032):
            seed("Shoe rivet", (x + rx, y + inc * 0.124 - 0.053, 0.048), (0.006, 0.004, 0.006), stud, 1)
        bolt_with_washer("Wedge", (x, y - 0.052, 0.298), 0.012, stud, iron, "Y")
    bar("Trestle", (x, 0.0, 0.125), (0.075, 0.450, 0.075), rail, 0.005)
    bar("Finial", (x, 0.296, 0.665), (0.084, 0.086, 0.565), rail, 0.009, -0.205)
    turned_finial("Capped end", (x, 0.354, 0.942), -0.205, rail, lit)
    for y in [-0.242, 0.226]:
        # Curved forged knee brace
        tube(
            "Sway brace",
            [(x, y, 0.214), (x * 0.87, y * 0.90, 0.275), (x * 0.725, y * 0.81, 0.356)],
            0.015, iron, True, res=5, bevel_res=2,
        )
    # Hand-forged return scroll armrest (room preserved at open end for basket!)
    tube(
        "Hand rail",
        [(x, 0.23, 0.724), (x, 0.128, 0.664), (x, -0.14, 0.648),
         (x, -0.231, 0.598), (x, -0.223, 0.527), (x, -0.160, 0.510),
         (x, -0.140, 0.552), (x, -0.169, 0.574), (x, -0.181, 0.56)],
        0.018, iron, True, res=5, bevel_res=2,
    )
    tube(
        "Lower return",
        [(x, -0.174, 0.453), (x, -0.088, 0.577), (x, 0.035, 0.625), (x, 0.157, 0.67)],
        0.013, iron, True, res=5, bevel_res=2,
    )
    hewn_plank("Polished armrest", (x, -0.009, 0.672), (0.074, 0.303, 0.033), oak[2], pitch=0.059, bevel=0.012, seed_v=40.0 + s)

# =====================================================================
# 4. CARVED CRAFTSPERSON'S WHEAT EMBLEM (centered on top back rail)
# =====================================================================
for i in [-1, 0, 1]:
    a = i * 0.058
    tube("Wheat stalk", [(0.0, 0.233, 0.768), (a * 0.7, 0.244, 0.822), (a, 0.254, 0.874)], 0.0038, lit, True, res=3, bevel_res=1)
    for j in [0, 1, 2]:
        sx = a * (0.45 + j * 0.22)
        mark = seed(
            "Grain",
            (sx + (0.01 if j % 2 == 0 else -0.01), 0.241 + j * 0.0046, 0.815 + j * 0.021),
            (0.0085, 0.0045, 0.017), lit, 1,
        )
        mark.rotation_euler.y = 0.59 if j % 2 == 0 else -0.61

# =====================================================================
# 5. WEATHERED HEMP ROPE BINDING ON NEAR LEFT LEG
# =====================================================================
for j in range(6):
    points = []
    for i in range(17):
        t = tau * i / 16
        c, s_t = cos(t), sin(t)
        wob = 0.002 * sin(t * 5.0 + j)
        points.append((-0.814 + (0.059 + wob) * c, -0.218 + (0.059 + wob) * s_t, 0.244 + j * 0.0108 + 0.007 * s_t))
    tube("Hemp wrapping", points, 0.0062, reed, False, res=2, bevel_res=2)

# =====================================================================
# 6. SCULPTED FOLDED-CLOTH RED RIBBON & BOW (replaces thick sausage tubes!)
# =====================================================================
# Wrapped cloth band around the left back upright
wrap_pts, wrap_w, wrap_n = [], [], []
for k in range(13):
    t = k / 12.0
    ang = -pi * 0.15 + tau * 0.92 * t
    rx, ry = 0.056, 0.058
    p = Vector((-0.816 + rx * cos(ang), 0.282 + ry * sin(ang), 0.825 + 0.010 * sin(ang * 2.0)))
    wrap_pts.append(p)
    wrap_w.append(0.068 - 0.012 * abs(sin(ang)))
    wrap_n.append(Vector((cos(ang), sin(ang), 0.0)))
ribbon_strip("Sash", wrap_pts, wrap_w, wrap_n, 0.005, red)

# Pinched center cloth knot
knot_pts = [
    Vector((-0.858, 0.228, 0.858)),
    Vector((-0.856, 0.207, 0.843)),
    Vector((-0.858, 0.222, 0.822)),
]
ribbon_strip("Tie", knot_pts, [0.042, 0.050, 0.040], [Vector((-0.2, -1.0, 0.3)), Vector((-0.2, -1.0, 0.0)), Vector((-0.2, -1.0, -0.3))], 0.010, red)

# Two sculpted folded-cloth bow loops (wide puffed ribbon loops, pinched at knot!)
for side, z_lift in [(-1.0, 0.055), (1.0, 0.072)]:
    loop_pts, loop_w, loop_n = [], [], []
    for k in range(15):
        u = k / 14.0
        th = pi * u
        # Figure-loop out to side, arching slightly forward & up
        lx = -0.856 + side * (0.118 * sin(th) + 0.020 * sin(2.0 * th))
        ly = 0.214 - 0.064 * sin(th) + 0.018 * cos(2.0 * th)
        lz = 0.840 + z_lift * sin(th) + 0.026 * cos(th) * (1.0 - 2.0 * u)
        loop_pts.append(Vector((lx, ly, lz)))
        # Pinched narrow at the knot ends, wide & graceful at the loop crown!
        loop_w.append(0.022 + 0.048 * sin(th) ** 0.75)
        loop_n.append(Vector((side * 0.25 * cos(th), -0.92, 0.30 * sin(th))))
    ribbon_strip(f"Bow_{side}", loop_pts, loop_w, loop_n, 0.0045, red, edge)

# Two softly fluttering swallowtail cloth pennants (animated by tail vertex shader!)
for k, length in enumerate((0.318, 0.222)):
    pts, ws, nrms = [], [], []
    for j in range(18):
        u = j / 17.0
        x = -0.857 - (0.090 - k * 0.058) * u - 0.068 * sin(u * 3.4 + k * 0.5)
        y = 0.194 - 0.076 * sin(u * 2.55) - 0.024 * k - 0.012 * cos(u * 6.0)
        z = 0.838 - length * u
        pts.append(Vector((x, y, z)))
        ws.append(0.036 + 0.030 * smoothstep(0.0, 0.35, u))
        nrms.append(Vector((-0.25 - 0.18 * cos(u * 4.5), -0.92, 0.10)))
    # Build notched swallowtail pennant manually so the V-tip notch looks crisp!
    o_pen = ribbon_strip(f"Pennant_{k}", pts, ws, nrms, 0.004, red, edge)
    # Pull center bottom vertices slightly up to form a delicate swallowtail notch
    me = o_pen.data
    min_z = min(v.co.z for v in me.vertices)
    for v in me.vertices:
        if v.co.z < min_z + 0.012:
            # Find lateral center of tail bottom
            dx = abs(v.co.x - pts[-1].x)
            if dx < 0.014:
                v.co.z += 0.026 * (1.0 - dx / 0.014)
    me.update()

# =====================================================================
# 7. ORGANIC VELVETY MOSS PADS & CREEPING IVY (NO GLOWING SPHERE BLOBS!)
# =====================================================================
# Subtle damp moss cushions on upper rail ends and base of iron shoes
MOSS_SPECS = [
    # Top rail damp ends
    ((-0.905, 0.278, 0.892), 0.062, 0.028, 0.016, -0.20, 0.08),
    ((-0.955, 0.275, 0.886), 0.044, 0.024, 0.013, -0.20, 0.14),
    ((0.915, 0.278, 0.892), 0.068, 0.028, 0.017, -0.20, -0.06),
    ((0.968, 0.274, 0.885), 0.046, 0.022, 0.012, -0.20, -0.12),
    # Damp mossy collars around the 4 leg shoes (sinking softly to z=0)
    ((-0.814, -0.258, 0.022), 0.056, 0.036, 0.028, 0.25, 0.10),
    ((-0.862, -0.232, 0.016), 0.042, 0.038, 0.022, 0.15, -0.18),
    ((-0.768, -0.238, 0.014), 0.036, 0.030, 0.018, 0.18, 0.15),
    ((0.814, -0.258, 0.022), 0.058, 0.036, 0.029, 0.25, -0.10),
    ((0.864, -0.232, 0.016), 0.044, 0.036, 0.022, 0.15, 0.18),
    ((0.765, -0.236, 0.014), 0.034, 0.028, 0.017, 0.18, -0.14),
    # Rear leg subtle moss cushions
    ((-0.814, 0.242, 0.020), 0.048, 0.034, 0.024, -0.20, 0.08),
    ((0.814, 0.242, 0.020), 0.050, 0.034, 0.024, -0.20, -0.08),
]
for idx, (c, rx, ry, rz, tx, ty) in enumerate(MOSS_SPECS):
    moss_pad(f"MossPad_{idx}", c, rx, ry, rz, lichen[idx % len(lichen)], tx, ty)

# Tiny creeping woodland ivy sprigs climbing the damp lower legs
IVY_SPECS = [
    ((-0.858, -0.255, 0.055), (0.35, -0.15, 0.92), (-0.4, -0.9, 0.1), 0.042),
    ((-0.840, -0.264, 0.105), (0.52, -0.18, 0.84), (-0.2, -0.95, 0.15), 0.036),
    ((-0.778, -0.258, 0.048), (-0.42, -0.20, 0.88), (0.3, -0.92, 0.12), 0.034),
    ((0.856, -0.255, 0.052), (-0.38, -0.16, 0.91), (0.4, -0.9, 0.1), 0.040),
    ((0.835, -0.262, 0.098), (-0.50, -0.18, 0.85), (0.2, -0.95, 0.15), 0.035),
    ((0.775, -0.258, 0.045), (0.45, -0.20, 0.87), (-0.3, -0.92, 0.12), 0.032),
]
for idx, (p, d, n, sz) in enumerate(IVY_SPECS):
    ivy_leaf_at(f"IvyLeaf_{idx}", p, d, n, sz, ivy)

# =====================================================================
# 8. SAVE EDITABLE .BLEND, THEN CONVERT, COMPUTE UVs + BAKED VERTEX AO & EXPORT GLB
# =====================================================================
bpy.context.scene.unit_settings.system = "METRIC"
bpy.ops.wm.save_as_mainfile(filepath=str(SCENE))

bpy.ops.object.select_all(action="SELECT")
bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]
bpy.ops.object.convert(target="MESH")

for material in list(bpy.data.materials):
    selection = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.active_material == material]
    if not selection:
        continue
    bpy.ops.object.select_all(action="DESELECT")
    for o in selection:
        o.select_set(True)
    bpy.context.view_layer.objects.active = selection[0]
    if len(selection) > 1:
        bpy.ops.object.join()
    obj = selection[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    obj.name = material.name

    # Generate grain-aligned UVs & analytical sculptural Ambient Occlusion in COLOR_0!
    mesh = obj.data
    is_upright = material.name in ("Linden", "Iron")
    uv_layer = mesh.uv_layers.new(name="UVMap") if not mesh.uv_layers else mesh.uv_layers[0]
    col_attr = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    mesh.color_attributes.active_color_index = 0

    for poly in mesh.polygons:
        poly.use_smooth = True
        for li in poly.loop_indices:
            v = mesh.vertices[mesh.loops[li].vertex_index]
            co = v.co  # Blender space: X=length, Y=depth (+back, -front), Z=height
            nrm = v.normal
            # Plank-aligned UVs
            if is_upright:
                uv_layer.data[li].uv = (co.z * 1.4, (co.x + co.y) * 1.4)
            else:
                uv_layer.data[li].uv = (co.x * 0.85, (co.y + co.z) * 1.6)

            # Analytical sculptural Ambient Occlusion:
            # 1) Ground contact darkening near z = 0
            ao = 0.56 + 0.44 * smoothstep(0.0, 0.14, co.z)
            # 2) Under-seat cavity occlusion (underneath z < 0.41 between legs)
            if co.z < 0.415 and abs(co.x) < 0.86 and abs(co.y) < 0.25:
                under_t = smoothstep(0.18, 0.41, co.z) * (1.0 - smoothstep(0.15, 0.28, abs(co.y)))
                ao *= 1.0 - 0.34 * under_t
            # 3) Back-face / downward-facing surface darkening
            ao *= 0.72 + 0.28 * clamp(nrm.z * 0.55 - nrm.y * 0.35 + 0.45)
            # 4) Slats near trestle / backstay joints get subtle joint AO
            if material.name.startswith("Slat_"):
                joint_near = min(abs(co.x - 0.814), abs(co.x + 0.814), abs(co.x))
                ao *= 0.86 + 0.14 * smoothstep(0.02, 0.08, joint_near)
            # 5) Ribbon knot & fold interior occlusion
            if material.name.startswith("Ribbon"):
                ao *= 0.74 + 0.26 * smoothstep(0.24, 0.16, co.y)
            ao = clamp(ao, 0.26, 1.0)
            col_attr.data[li].color = (ao, ao, ao, 1.0)
    mesh.update()

print("Woodland bench triangles", sum(len(f.vertices) - 2 for ob in bpy.context.scene.objects if ob.type == "MESH" for f in ob.data.polygons))
bpy.ops.export_scene.gltf(
    filepath=str(GAME),
    export_format="GLB",
    export_cameras=False,
    export_lights=False,
    export_yup=True,
    export_normals=True,
    export_texcoords=True,
    export_vertex_color="ACTIVE",
    export_all_vertex_colors=True,
    export_attributes=True,
)
print("Bench written to", GAME)
