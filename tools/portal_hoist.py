"""Blender 5.2: blender -b -t 4 -P tools/portal_hoist.py

Replaces the 2D draw_line old rope hoist at the cleft in Room 0 (x = 2837..2977)
with a true sculpted 3D weathered oak & hemp rope hoist matching the valley's
3D shading and night-time lighting pipeline.

Coordinate convention (1 Blender unit = 1 valley canvas pixel):
  - World anchor in valley 2D = (2905, 275)
  - West post base: 2D (2837, 257) -> Blender (-68, 0, +18)
  - East post base: 2D (2977, 294) -> Blender (+72, 0, -19)
  - Blender +X -> Godot +X (right)
  - Blender +Z -> Godot +Y (up)
  - Blender -Y -> Godot +Z (toward camera)

Exports:
  - art/portal_hoist.blend
  - godot_project/valley/grove/portal_hoist.glb
    Meshes:
      * HoistStatic (two weathered timber bollards, forged iron rings, rope wraps,
        moss cushions, and sagging braided hemp span rope)
      * DropRope (vertical knotted hoist rope revealed when Room 23 is opened)
"""
from math import cos, pi, sin, tau
from pathlib import Path
from random import Random

import bmesh
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
SCENE = ROOT / "art" / "portal_hoist.blend"
GAME = ROOT / "godot_project" / "valley" / "grove" / "portal_hoist.glb"

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
rng = Random(2905)

MAT_WOOD = 0.0
MAT_ROPE = 0.33
MAT_MOSS = 0.66
MAT_IRON = 0.85  # Dark metallic hardware handled in hoist/briar shader or iron class


def hex_srgb(h: str):
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0)


def lerp(a, b, t):
    return a + (b - a) * t


def lerp3(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else (hi if v > hi else v)


def darken(c, k):
    f = max(0.0, 1.0 - k)
    return (c[0] * f, c[1] * f, c[2] * f)


C_POST_DARK = hex_srgb("40291f")
C_POST_MID = hex_srgb("634332")
C_POST_TOP = hex_srgb("8c6649")
C_IRON = hex_srgb("332e33")
C_ROPE_DARK = hex_srgb("6c4d35")
C_ROPE_LIGHT = hex_srgb("9e7852")
C_MOSS_DARK = hex_srgb("29381e")
C_MOSS_TIP = hex_srgb("55642e")


class HoistBuilder:
    def __init__(self, name: str):
        self.name = name
        self.bm = bmesh.new()
        self.uv_layer = self.bm.loops.layers.uv.new("UVMap")
        self.uv2_layer = self.bm.loops.layers.uv.new("UV2")
        self.col_layer = self.bm.loops.layers.color.new("Col")

    def add_quad(self, p0, p1, p2, p3, uv0, uv1, uv2, uv3, c0, c1, c2, c3, ao0, ao1, ao2, ao3, mat_id, w0=0.0, w1=0.0, w2=0.0, w3=0.0):
        vs = [self.bm.verts.new(p) for p in (p0, p1, p2, p3)]
        try:
            f = self.bm.faces.new(vs)
        except ValueError:
            return
        f.smooth = True
        for lp, uv, col, ao, w in zip(f.loops, (uv0, uv1, uv2, uv3), (c0, c1, c2, c3), (ao0, ao1, ao2, ao3), (w0, w1, w2, w3)):
            lp[self.uv_layer].uv = uv
            lp[self.uv2_layer].uv = (mat_id, clamp(w))
            lp[self.col_layer] = (clamp(col[0]), clamp(col[1]), clamp(col[2]), clamp(ao, 0.2, 1.0))

    def add_tri(self, p0, p1, p2, uv0, uv1, uv2, c0, c1, c2, ao0, ao1, ao2, mat_id, w=0.0):
        vs = [self.bm.verts.new(p) for p in (p0, p1, p2)]
        try:
            f = self.bm.faces.new(vs)
        except ValueError:
            return
        f.smooth = False
        for lp, uv, col, ao in zip(f.loops, (uv0, uv1, uv2), (c0, c1, c2), (ao0, ao1, ao2)):
            lp[self.uv_layer].uv = uv
            lp[self.uv2_layer].uv = (mat_id, clamp(w))
            lp[self.col_layer] = (clamp(col[0]), clamp(col[1]), clamp(col[2]), clamp(ao, 0.2, 1.0))

    def add_tube(self, pts, rads, sides, c_start, c_end, mat_id, flute_amp=0.08, flute_freq=6, twist=3.0, ao0=0.6, ao1=0.95, cap_top=False, wind_fn=None, uv_scale=0.015):
        n = len(pts)
        rings, cols, aos, vs, ws = [], [], [], [], []
        v_len = 0.0
        axis = Vector((0.0, -1.0, 0.0))
        ph = rng.uniform(0.0, tau)
        for i in range(n):
            t = i / (n - 1)
            p = pts[i]
            if i > 0:
                v_len += (p - pts[i - 1]).length * uv_scale
            tan = (pts[1] - pts[0]) if i == 0 else ((pts[-1] - pts[-2]) if i == n - 1 else (pts[i + 1] - pts[i - 1]))
            tan = tan.normalized() if tan.length > 1e-6 else Vector((0, 0, 1))
            if abs(tan.dot(axis)) > 0.95:
                axis = Vector((1, 0, 0)) if abs(tan.x) < 0.8 else Vector((0, 1, 0))
            side = tan.cross(axis).normalized()
            axis = side.cross(tan).normalized()
            r = rads[i]
            ring, rc, ra = [], [], []
            for k in range(sides):
                ang = tau * k / sides
                rad_v = axis * cos(ang) + side * sin(ang)
                fl = 1.0 + flute_amp * sin(flute_freq * ang + twist * v_len + ph)
                ring.append(p + rad_v * (r * fl))
                val = 0.5 + 0.5 * sin(flute_freq * ang + twist * v_len + ph)
                rc.append(darken(lerp3(c_start, c_end, t), 0.14 * (1.0 - val)))
                ra.append(clamp(lerp(ao0, ao1, t) * (0.84 + 0.16 * val), 0.25, 1.0))
            rings.append(ring)
            cols.append(rc)
            aos.append(ra)
            vs.append(v_len)
            ws.append(wind_fn(t) if wind_fn else 0.0)
        for i in range(1, n):
            for k in range(sides):
                kn = (k + 1) % sides
                self.add_quad(
                    rings[i - 1][k], rings[i - 1][kn], rings[i][kn], rings[i][k],
                    (k / sides, vs[i - 1]), ((k + 1) / sides, vs[i - 1]), ((k + 1) / sides, vs[i]), (k / sides, vs[i]),
                    cols[i - 1][k], cols[i - 1][kn], cols[i][kn], cols[i][k],
                    aos[i - 1][k], aos[i - 1][kn], aos[i][kn], aos[i][k],
                    mat_id, ws[i - 1], ws[i - 1], ws[i], ws[i],
                )
        if cap_top:
            top = rings[-1]
            cen = sum(top, Vector()) / sides + (pts[-1] - pts[-2]).normalized() * 2.5
            for k in range(sides):
                kn = (k + 1) % sides
                self.add_tri(top[k], top[kn], cen, (0, 0), (1, 0), (0.5, 0.5), C_POST_TOP, C_POST_TOP, darken(C_POST_TOP, 0.12), 0.92, 0.92, 0.85, MAT_ROPE)

    def add_moss(self, center, rx, ry, rz):
        u_s, v_s = 10, 4
        ph = rng.uniform(0, tau)
        rings = []
        for iv in range(v_s + 1):
            phi = (pi * 0.52) * (iv / v_s)
            ring = []
            for iu in range(u_s):
                th = tau * iu / u_s
                lb = 1.0 + 0.22 * sin(3 * th + ph)
                ring.append((center + Vector((rx * sin(phi) * cos(th) * lb, ry * sin(phi) * sin(th) * lb, rz * cos(phi))), iv / v_s))
            rings.append(ring)
        for iv in range(1, v_s + 1):
            for iu in range(u_s):
                iun = (iu + 1) % u_s
                p0, t0 = rings[iv - 1][iu]
                p1, _ = rings[iv - 1][iun]
                p2, t1 = rings[iv][iun]
                p3, _ = rings[iv][iu]
                c0 = lerp3(C_MOSS_TIP, C_MOSS_DARK, t0)
                c1 = lerp3(C_MOSS_TIP, C_MOSS_DARK, t1)
                self.add_quad(p0, p1, p2, p3, (iu / u_s, t0), ((iu + 1) / u_s, t0), ((iu + 1) / u_s, t1), (iu / u_s, t1), c0, c0, c1, c1, lerp(0.88, 0.45, t0), lerp(0.88, 0.45, t0), lerp(0.88, 0.45, t1), lerp(0.88, 0.45, t1), MAT_MOSS)

    def commit(self, mat):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        mesh.materials.append(mat)
        if mesh.color_attributes:
            mesh.color_attributes.active_color_index = 0
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        return obj


shared_mat = bpy.data.materials.new("HoistMat")
shared_mat.use_nodes = True
shared_mat.use_backface_culling = False
nt = shared_mat.node_tree
bsdf = nt.nodes.get("Principled BSDF")
if bsdf:
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Col"
    nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.85

# =====================================================================
# 1. STATIC HOIST POSTS, IRON COLLARS, ROPE LASHINGS & SPANNING CORD
# =====================================================================
hb = HoistBuilder("HoistStatic")

# West post (2837, 257) -> (-68, 0, +18); East post (2977, 294) -> (+72, 0, -19)
POSTS = [
    (Vector((-68.0, 2.0, 10.0)), Vector((-76.0, -2.0, 89.0)), -1.0),
    (Vector((72.0, 2.0, -27.0)), Vector((64.0, -2.0, 52.0)), 1.0),
]

for base, top, side in POSTS:
    # Hand-hewn timber bollard (slightly wider weathered base, tapered notched neck, beveled top!)
    pts = []
    rads = []
    for j in range(11):
        t = j / 10.0
        p = base.lerp(top, t)
        # Slight hand-hewn organic bend
        p.x += sin(t * pi) * side * 1.4
        r = 12.2 if j < 2 else (10.8 - 1.2 * t)
        if 0.60 < t < 0.80:
            r *= 0.89  # Rope-worn neck groove!
        if t > 0.92:
            r *= 0.82  # Weathered chamfered crown
        pts.append(p)
        rads.append(r)
    hb.add_tube(pts, rads, 12, C_POST_DARK, C_POST_MID, MAT_WOOD, flute_amp=0.10, flute_freq=6, twist=1.2, ao0=0.42, ao1=0.92, cap_top=True)

    # Forged iron collar ring near upper third
    collar_p = base.lerp(top, 0.83)
    c_pts = []
    for k in range(15):
        ang = tau * k / 14
        c_pts.append(collar_p + Vector((10.4 * cos(ang), 10.4 * sin(ang), 0.0)))
    hb.add_tube(c_pts, [2.6] * 15, 7, C_IRON, C_IRON, MAT_WOOD, flute_amp=0.02, ao0=0.55, ao1=0.78)

    # 4 turns of weathered hemp lashing wrapped snugly around the rope-worn neck
    for turn in range(4):
        z_t = 0.61 + turn * 0.052
        wrap_c = base.lerp(top, z_t)
        w_pts = []
        for k in range(17):
            ang = tau * k / 16
            rad_w = 10.7 + 0.5 * sin(ang * 3.0 + turn)
            w_pts.append(wrap_c + Vector((rad_w * cos(ang), rad_w * sin(ang), 1.2 * sin(ang))))
        hb.add_tube(w_pts, [2.5] * 17, 7, C_ROPE_DARK, C_ROPE_LIGHT, MAT_ROPE, flute_amp=0.14, flute_freq=3, twist=6.5, ao0=0.60, ao1=0.88)

    # Damp velvety moss pad gripping the post base
    hb.add_moss(base + Vector((side * 5.0, -6.0, 9.0)), 14.0, 10.0, 7.5)
    hb.add_moss(base + Vector((-side * 6.0, -5.0, 6.0)), 10.5, 8.5, 5.5)

# Thick braided catenary span rope connecting west post to east post
# Original 2D cord: (2830+140*t, 207+37*t+22*sin(PI*t)) -> Blender relative to (2905, 275):
#   x = -75 + 140*t, z = 68 - 37*t - 22*sin(pi*t)
cord_pts = []
for i in range(29):
    t = i / 28.0
    x = -75.0 + 140.0 * t
    z = 68.0 - 37.0 * t - 22.0 * sin(pi * t)
    y = -3.0 - 3.5 * sin(pi * t)
    cord_pts.append(Vector((x, y, z)))
hb.add_tube(
    cord_pts, [4.6] * len(cord_pts), 9,
    C_ROPE_DARK, C_ROPE_LIGHT, MAT_ROPE,
    flute_amp=0.18, flute_freq=3, twist=8.5,
    ao0=0.68, ao1=0.92,
    wind_fn=lambda t: 0.32 * sin(pi * t),
)

# Central tied hitch knot on the span rope (t = 0.5)
mid_k = cord_pts[14]
k_pts = [mid_k + Vector((5.5 * cos(tau * i / 12), -3.0 + 4.5 * sin(tau * i / 12), 5.5 * sin(tau * i / 12))) for i in range(13)]
hb.add_tube(k_pts, [3.4] * 13, 7, C_ROPE_DARK, C_ROPE_LIGHT, MAT_ROPE, flute_amp=0.16, flute_freq=3, twist=6.0, ao0=0.62, ao1=0.86, wind_fn=lambda _t: 0.30)

hoist_obj = hb.commit(shared_mat)

# =====================================================================
# 2. UNLOCKABLE VERTICAL CLIMBING ROPE ("DropRope", shown when Room 23 open)
# =====================================================================
db = HoistBuilder("DropRope")
drop_top = cord_pts[14]
drop_bot = Vector((-5.0, -4.0, -191.0))  # 2D (2900, 466) -> (-5, *, -191)
d_pts = []
for i in range(25):
    t = i / 24.0
    p = drop_top.lerp(drop_bot, t)
    p.x += 2.2 * sin(t * pi * 2.0)
    d_pts.append(p)
db.add_tube(
    d_pts, [4.8] * len(d_pts), 9,
    C_ROPE_DARK, C_ROPE_LIGHT, MAT_ROPE,
    flute_amp=0.18, flute_freq=3, twist=9.0,
    ao0=0.78, ao1=0.45,
    wind_fn=lambda t: 0.28 + 0.45 * t,
)
# Sculpted climbing knots spaced down the drop rope
for kt in (0.14, 0.30, 0.46, 0.62, 0.78, 0.92):
    idx = int(kt * (len(d_pts) - 1))
    kp = d_pts[idx]
    ring_p = [kp + Vector((5.8 * cos(tau * j / 10), 5.8 * sin(tau * j / 10), 1.6 * sin(tau * j / 10))) for j in range(11)]
    db.add_tube(ring_p, [3.2] * 11, 7, C_ROPE_DARK, C_ROPE_LIGHT, MAT_ROPE, flute_amp=0.15, flute_freq=3, twist=5.0, ao0=0.65, ao1=0.85, wind_fn=lambda _t, k=kt: 0.28 + 0.45 * k)

drop_obj = db.commit(shared_mat)

bpy.context.scene.unit_settings.system = "METRIC"
bpy.ops.wm.save_as_mainfile(filepath=str(SCENE))

print("Portal hoist triangles:", sum(len(f.vertices) - 2 for ob in (hoist_obj, drop_obj) for f in ob.data.polygons))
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
print("Hoist written to", GAME)
