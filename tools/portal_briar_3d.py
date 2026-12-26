"""Blender 5.2: blender -b -t 4 -P tools/portal_briar_3d.py

Builds a high-detail sculptural 3D wild dog-rose / blackthorn briar hedge and
persistent sheared root-mounds for Whiteflower Valley Room 0 (x = THORN = 1560).

Coordinate convention (1 Blender unit = 1 valley canvas pixel):
  - Blender +X -> Godot +X (right)
  - Blender +Z -> Godot +Y (up)
  - Blender -Y -> Godot +Z (toward camera; +Y goes deeper into the forest)

Vertex attributes exported in GLB:
  - Color (sRGB RGB + AO in Alpha): botanical pigment + baked contact/crevice AO
  - UVMap: surface grain / ring / leaf-blade texture UVs
  - UV2:  x = material class (0.0 bark/thorn, 0.33 cut heartwood, 0.66 moss,
              0.85 rose leaf, 1.0 rosehip), y = wind flexibility (0..1)

Exports:
  - art/portal_briar_3d.blend
  - godot_project/valley/grove/portal_briar.glb
"""
from math import atan2, cos, exp, pi, sin, sqrt, tau
from pathlib import Path
from random import Random

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[1]
SCENE = ROOT / "art" / "portal_briar_3d.blend"
GAME = ROOT / "godot_project" / "valley" / "grove" / "portal_briar.glb"

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0

rng = Random(384691)

# Material class codes packed into UV2.x
MAT_BARK = 0.0
MAT_PITH = 0.33
MAT_MOSS = 0.66
MAT_LEAF = 0.85
MAT_HIP = 1.0


def hex_srgb(h: str):
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0)


def lerp(a, b, t):
    return a + (b - a) * t


def lerp3(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else (hi if v > hi else v)


def smoothstep(e0, e1, x):
    t = clamp((x - e0) / (e1 - e0))
    return t * t * (3.0 - 2.0 * t)


def darken(c, k):
    f = max(0.0, 1.0 - k)
    return (c[0] * f, c[1] * f, c[2] * f)


def lighten(c, k):
    return (clamp(c[0] + (1.0 - c[0]) * k), clamp(c[1] + (1.0 - c[1]) * k), clamp(c[2] + (1.0 - c[2]) * k))


def bezier_pt(a: Vector, b: Vector, c: Vector, d: Vector, t: float) -> Vector:
    u = 1.0 - t
    return a * (u * u * u) + b * (3.0 * u * u * t) + c * (3.0 * u * t * t) + d * (t * t * t)


def bezier_tan(a: Vector, b: Vector, c: Vector, d: Vector, t: float) -> Vector:
    u = 1.0 - t
    v = (b - a) * (3.0 * u * u) + (c - b) * (6.0 * u * t) + (d - c) * (3.0 * t * t)
    return v.normalized() if v.length > 1e-6 else Vector((0.0, 0.0, 1.0))


def godot_to_blender(gx, gy, gz) -> Vector:
    # Godot (x, y_up, z_to_cam) -> Blender (x, -z_to_cam, y_up)
    return Vector((float(gx), -float(gz), float(gy)))


# Palette harmonized with Whiteflower Valley's painterly woodland oak & forest floor
C_BARK_DEEP = hex_srgb("38251e")
C_BARK_MID = hex_srgb("553a2d")
C_BARK_WARM = hex_srgb("6e4b38")
C_BARK_MOSSY = hex_srgb("43442a")
C_THORN_BASE = hex_srgb("633d2e")
C_THORN_TIP = hex_srgb("2b1915")
C_PITH_CORE = hex_srgb("c29c68")
C_PITH_RIM = hex_srgb("7a5337")
C_MOSS_DARK = hex_srgb("27361d")
C_MOSS_MID = hex_srgb("435429")
C_MOSS_TIP = hex_srgb("6a7536")
C_TWIG = hex_srgb("494b2b")
C_LEAF_DEEP = hex_srgb("2d4227")
C_LEAF_MID = hex_srgb("4c6131")
C_LEAF_OLIVE = hex_srgb("6e7539")
C_LEAF_RUSSET = hex_srgb("7e442c")
C_LEAF_AUTUMN = hex_srgb("9a5333")
C_HIP_DARK = hex_srgb("681d1c")
C_HIP_MID = hex_srgb("962c25")
C_HIP_BRIGHT = hex_srgb("b8442f")
C_CALYX = hex_srgb("3d4525")


class SculptBuilder:
    """Builds a single clean bmesh with UVMap, UV2 (mat_id, wind), and sRGB+AO vertex color."""

    def __init__(self, name: str, origin: Vector = Vector((0.0, 0.0, 0.0))):
        self.name = name
        self.origin = origin.copy()
        self.bm = bmesh.new()
        self.uv_layer = self.bm.loops.layers.uv.new("UVMap")
        self.uv2_layer = self.bm.loops.layers.uv.new("UV2")
        self.col_layer = self.bm.loops.layers.color.new("Col")
        # Cache loop data until face creation
        self._pending = []

    def _to_local(self, p: Vector) -> Vector:
        return p - self.origin

    def add_quad(self, p0, p1, p2, p3, uv0, uv1, uv2, uv3, c0, c1, c2, c3, ao0, ao1, ao2, ao3, mat_id, w0, w1, w2, w3):
        v0 = self.bm.verts.new(self._to_local(p0))
        v1 = self.bm.verts.new(self._to_local(p1))
        v2 = self.bm.verts.new(self._to_local(p2))
        v3 = self.bm.verts.new(self._to_local(p3))
        try:
            f = self.bm.faces.new((v0, v1, v2, v3))
        except ValueError:
            return
        f.smooth = True
        uvs = (uv0, uv1, uv2, uv3)
        cols = (c0, c1, c2, c3)
        aos = (ao0, ao1, ao2, ao3)
        winds = (w0, w1, w2, w3)
        for loop, uv, col, ao, w in zip(f.loops, uvs, cols, aos, winds):
            loop[self.uv_layer].uv = uv
            loop[self.uv2_layer].uv = (mat_id, clamp(w))
            loop[self.col_layer] = (clamp(col[0]), clamp(col[1]), clamp(col[2]), clamp(ao, 0.15, 1.0))

    def add_tri(self, p0, p1, p2, uv0, uv1, uv2, c0, c1, c2, ao0, ao1, ao2, mat_id, w0, w1, w2, smooth=True):
        v0 = self.bm.verts.new(self._to_local(p0))
        v1 = self.bm.verts.new(self._to_local(p1))
        v2 = self.bm.verts.new(self._to_local(p2))
        try:
            f = self.bm.faces.new((v0, v1, v2))
        except ValueError:
            return
        f.smooth = smooth
        for loop, uv, col, ao, w in zip(f.loops, (uv0, uv1, uv2), (c0, c1, c2), (ao0, ao1, ao2), (w0, w1, w2)):
            loop[self.uv_layer].uv = uv
            loop[self.uv2_layer].uv = (mat_id, clamp(w))
            loop[self.col_layer] = (clamp(col[0]), clamp(col[1]), clamp(col[2]), clamp(ao, 0.15, 1.0))

    def build_tube(
        self,
        points,
        radii,
        sides=12,
        base_col=C_BARK_MID,
        tip_col=C_BARK_WARM,
        mat_id=MAT_BARK,
        flute_amp=0.11,
        flute_freq=5,
        twist=1.8,
        wind_start=0.0,
        wind_end=0.0,
        ao_base=0.55,
        ao_tip=0.95,
        cap_end=False,
        cap_slant=None,
        cap_mat=MAT_PITH,
        uv_scale=0.012,
        ground_ao=True,
    ):
        n_pts = len(points)
        if n_pts < 2:
            return
        rings = []
        ring_cols = []
        ring_aos = []
        ring_vs = []
        ring_winds = []
        v_coord = 0.0
        axis = Vector((0.0, -1.0, 0.0))
        phase = rng.uniform(0.0, tau)

        for i in range(n_pts):
            t = i / (n_pts - 1)
            p = points[i]
            if i > 0:
                v_coord += (p - points[i - 1]).length * uv_scale
            if i == 0:
                tan = (points[1] - points[0]).normalized()
            elif i == n_pts - 1:
                tan = (points[-1] - points[-2]).normalized()
            else:
                tan = (points[i + 1] - points[i - 1]).normalized()
            if tan.length < 1e-6:
                tan = Vector((0.0, 0.0, 1.0))
            if abs(tan.dot(axis)) > 0.96:
                axis = Vector((1.0, 0.0, 0.0)) if abs(tan.x) < 0.8 else Vector((0.0, 1.0, 0.0))
            side = tan.cross(axis).normalized()
            axis = side.cross(tan).normalized()

            r = radii[i]
            ring = []
            cols = []
            aos = []
            for k in range(sides):
                ang = tau * k / sides
                radial = axis * cos(ang) + side * sin(ang)
                # Helical bark flutes & organic gnarl
                flute = 1.0 + flute_amp * sin(flute_freq * ang + twist * v_coord + phase)
                flute += flute_amp * 0.45 * cos((flute_freq + 2) * ang - twist * 1.4 * v_coord)
                # Flare subtly near ground on stumps/roots
                pt = p + radial * (r * flute)
                if cap_slant is not None and i == n_pts - 1:
                    # Oblique blade shear plane across the cut top
                    pt = pt + tan * radial.dot(cap_slant) * r * 0.65
                ring.append(pt)
                # Subtle organic bark tone modulation + crevice darkening in flute valleys
                valley = 0.5 + 0.5 * sin(flute_freq * ang + twist * v_coord + phase)
                c = lerp3(base_col, tip_col, t)
                c = darken(c, 0.14 * (1.0 - valley))
                # Damp mossiness close to ground level (Blender Z < 24)
                if ground_ao and mat_id == MAT_BARK and pt.z < 24.0:
                    moss_t = (1.0 - smoothstep(0.0, 24.0, pt.z)) * 0.42
                    c = lerp3(c, C_BARK_MOSSY, moss_t)
                cols.append(c)
                ao = lerp(ao_base, ao_tip, t) * (0.82 + 0.18 * valley)
                if ground_ao:
                    ao *= 0.58 + 0.42 * smoothstep(-4.0, 34.0, pt.z)
                # Slight depth AO for back-facing canes (Blender +Y is deeper into forest)
                if pt.y > 25.0:
                    ao *= 0.86
                aos.append(clamp(ao, 0.20, 1.0))

            rings.append(ring)
            ring_cols.append(cols)
            ring_aos.append(aos)
            ring_vs.append(v_coord)
            ring_winds.append(lerp(wind_start, wind_end, t))

        for i in range(1, n_pts):
            r_prev, r_curr = rings[i - 1], rings[i]
            c_prev, c_curr = ring_cols[i - 1], ring_cols[i]
            a_prev, a_curr = ring_aos[i - 1], ring_aos[i]
            vp, vc = ring_vs[i - 1], ring_vs[i]
            wp, wc = ring_winds[i - 1], ring_winds[i]
            for k in range(sides):
                kn = (k + 1) % sides
                u0 = k / sides
                u1 = (k + 1) / sides
                self.add_quad(
                    r_prev[k], r_prev[kn], r_curr[kn], r_curr[k],
                    (u0, vp), (u1, vp), (u1, vc), (u0, vc),
                    c_prev[k], c_prev[kn], c_curr[kn], c_curr[k],
                    a_prev[k], a_prev[kn], a_curr[kn], a_curr[k],
                    mat_id, wp, wp, wc, wc,
                )

        if cap_end and radii[-1] > 1.2:
            # Sculpted splintered heartwood cross-section (inner sapwood ring + jagged fibrous center!)
            outer = rings[-1]
            center = sum(outer, Vector()) / sides
            tan = (points[-1] - points[-2]).normalized()
            inner = []
            for k in range(sides):
                # Splintered fibrous step-up on the exit side of the shear
                splinter = rng.uniform(-0.8, 1.8) + (2.6 if k % 3 == 0 else 0.0)
                pt_in = center.lerp(outer[k], 0.72) + tan * splinter * (radii[-1] / 18.0)
                inner.append(pt_in)
            center_pt = center + tan * rng.uniform(0.5, 2.2)
            # Outer bark-to-sapwood bevel ring
            for k in range(sides):
                kn = (k + 1) % sides
                ang0 = tau * k / sides
                ang1 = tau * kn / sides
                uv_o0 = (0.5 + 0.48 * cos(ang0), 0.5 + 0.48 * sin(ang0))
                uv_o1 = (0.5 + 0.48 * cos(ang1), 0.5 + 0.48 * sin(ang1))
                uv_i0 = (0.5 + 0.34 * cos(ang0), 0.5 + 0.34 * sin(ang0))
                uv_i1 = (0.5 + 0.34 * cos(ang1), 0.5 + 0.34 * sin(ang1))
                self.add_quad(
                    outer[k], outer[kn], inner[kn], inner[k],
                    uv_o0, uv_o1, uv_i1, uv_i0,
                    C_PITH_RIM, C_PITH_RIM, C_PITH_CORE, C_PITH_CORE,
                    0.76, 0.76, 0.90, 0.90,
                    cap_mat, ring_winds[-1], ring_winds[-1], ring_winds[-1], ring_winds[-1],
                )
                # Inner heartwood wedge with radial grain variation
                c_mid = darken(C_PITH_CORE, rng.uniform(0.0, 0.14))
                self.add_tri(
                    inner[k], inner[kn], center_pt,
                    uv_i0, uv_i1, (0.5, 0.5),
                    c_mid, c_mid, darken(C_PITH_CORE, 0.12),
                    0.92, 0.92, 0.82,
                    cap_mat, ring_winds[-1], ring_winds[-1], ring_winds[-1],
                    smooth=False,
                )

    def add_curved_thorn(self, base: Vector, out_dir: Vector, along_dir: Vector, length: float, base_r: float, wind: float):
        """Wicked rose/blackthorn curved prickle with wide flattened decurrent base tapering to a dark hook."""
        out_n = out_dir.normalized()
        along_n = along_dir.normalized()
        # Hook curves slightly back or forward like real Rosa canina prickles
        p0 = base - out_n * (base_r * 0.45)
        p1 = base + out_n * (length * 0.42) + along_n * (length * 0.14)
        p2 = base + out_n * (length * 0.80) + along_n * (length * 0.44)
        p3 = base + out_n * (length * 0.96) + along_n * (length * 0.74)
        pts = [bezier_pt(p0, p1, p2, p3, j / 6.0) for j in range(7)]
        rads = [base_r * (1.28 * (1.0 - j / 6.0) ** 1.35 + 0.03) for j in range(7)]
        rads[-1] = 0.25
        self.build_tube(
            pts, rads, sides=7,
            base_col=C_THORN_BASE, tip_col=C_THORN_TIP,
            mat_id=MAT_BARK, flute_amp=0.04, flute_freq=3, twist=0.4,
            wind_start=wind, wind_end=wind,
            ao_base=0.68, ao_tip=0.98, cap_end=False, ground_ao=False,
        )

    def add_leaflet(self, base: Vector, direction: Vector, normal_hint: Vector, length: float, width: float, col, wind_base: float, wind_tip: float):
        """Sculpted 3D serrated dog-rose leaflet with arched midrib, folded V-cupping, and organic teeth."""
        d = direction.normalized()
        n = normal_hint.normalized()
        if abs(d.dot(n)) > 0.92:
            n = Vector((0.0, -1.0, 0.35)).normalized()
        side = d.cross(n).normalized()
        n = side.cross(d).normalized()
        if n.y > 0.3:  # Bias face slightly toward viewer (-Y in Blender) so leaves read clearly
            n = -n

        # 5 longitudinal stations along the curved leaflet spine (creates real cupped 3D lamina + serrated edges)
        stations = [
            (0.00, 0.05, 0.00, 0.00),
            (0.24, 0.72, 0.11, 0.07),
            (0.50, 1.00, 0.15, 0.10),
            (0.76, 0.70, 0.09, 0.04),
            (1.00, 0.00, -0.08, -0.06),
        ]
        # Build spine & left/right serrated margins
        spine_pts = []
        left_pts = []
        right_pts = []
        for idx, (u, wf, arch, cup) in enumerate(stations):
            # Subtle organic curl downward at tip
            p_mid = base + d * (length * u) + n * (length * arch)
            # Subtle serration ripple on edges
            serr = 1.0 + (0.14 if idx in (1, 3) else -0.04)
            hw = width * 0.5 * wf * serr
            p_l = p_mid - side * hw + n * (length * cup)
            p_r = p_mid + side * hw + n * (length * cup)
            spine_pts.append(p_mid)
            left_pts.append(p_l)
            right_pts.append(p_r)

        col_mid = darken(col, 0.16)
        col_edge_l = lighten(col, 0.06)
        col_edge_r = darken(col, 0.10)
        col_tip = lighten(col, 0.12)

        for i in range(4):
            u0, u1 = stations[i][0], stations[i + 1][0]
            w0 = lerp(wind_base, wind_tip, u0)
            w1 = lerp(wind_base, wind_tip, u1)
            ao0 = lerp(0.68, 0.96, u0)
            ao1 = lerp(0.68, 0.96, u1)
            cm0 = lerp3(col_mid, col_tip, u0 * 0.65)
            cm1 = lerp3(col_mid, col_tip, u1 * 0.65)
            cl0 = lerp3(col_edge_l, col_tip, u0 * 0.75)
            cl1 = lerp3(col_edge_l, col_tip, u1 * 0.75)
            cr0 = lerp3(col_edge_r, col_tip, u0 * 0.75)
            cr1 = lerp3(col_edge_r, col_tip, u1 * 0.75)
            if i < 3:
                self.add_quad(
                    spine_pts[i], left_pts[i], left_pts[i + 1], spine_pts[i + 1],
                    (0.5, u0), (0.0, u0), (0.0, u1), (0.5, u1),
                    cm0, cl0, cl1, cm1, ao0, ao0, ao1, ao1, MAT_LEAF, w0, w0, w1, w1,
                )
                self.add_quad(
                    spine_pts[i], spine_pts[i + 1], right_pts[i + 1], right_pts[i],
                    (0.5, u0), (0.5, u1), (1.0, u1), (1.0, u0),
                    cm0, cm1, cr1, cr0, ao0, ao1, ao1, ao0, MAT_LEAF, w0, w1, w1, w0,
                )
            else:
                self.add_tri(
                    spine_pts[i], left_pts[i], spine_pts[i + 1],
                    (0.5, u0), (0.0, u0), (0.5, 1.0),
                    cm0, cl0, col_tip, ao0, ao0, 0.98, MAT_LEAF, w0, w0, w1,
                )
                self.add_tri(
                    spine_pts[i], spine_pts[i + 1], right_pts[i],
                    (0.5, u0), (0.5, 1.0), (1.0, u0),
                    cm0, col_tip, cr0, ao0, 0.98, ao0, MAT_LEAF, w0, w1, w0,
                )

    def add_rosehip(self, stem_origin: Vector, droop_dir: Vector, scale: float, wind: float):
        """Plump sculpted urn-shaped wild dog-rose hip on a slender curved pedicel with 5 calyx sepals."""
        d = droop_dir.normalized()
        # Slender curved pedicel
        p_mid = stem_origin + d * (9.5 * scale) + Vector((0.0, -2.0 * scale, 2.5 * scale))
        p_neck = stem_origin + d * (18.0 * scale) + Vector((0.0, -3.5 * scale, -3.5 * scale))
        self.build_tube(
            [stem_origin, p_mid, p_neck],
            [1.15 * scale, 0.85 * scale, 1.05 * scale],
            sides=6, base_col=C_TWIG, tip_col=C_CALYX,
            mat_id=MAT_BARK, flute_amp=0.02, wind_start=wind * 0.85, wind_end=wind,
            ao_base=0.72, ao_tip=0.88, ground_ao=False,
        )
        # Hanging ovoid-urn berry axis (hangs gracefully downward-outward)
        hip_axis = (d * 0.45 + Vector((0.0, -0.15, -0.88))).normalized()
        hip_len = 13.5 * scale
        profile = [
            (0.00, 0.16, C_CALYX),
            (0.14, 0.56, C_HIP_DARK),
            (0.38, 0.94, C_HIP_MID),
            (0.66, 1.00, C_HIP_BRIGHT),
            (0.86, 0.68, C_HIP_MID),
            (0.96, 0.34, C_HIP_DARK),
            (1.00, 0.10, C_CALYX),
        ]
        pts = [p_neck + hip_axis * (hip_len * t) for t, _, _ in profile]
        rads = [4.9 * scale * rf for _, rf, _ in profile]
        # Build smooth lathe around hip_axis
        sides = 9
        ref = Vector((1.0, 0.0, 0.0)) if abs(hip_axis.x) < 0.8 else Vector((0.0, 1.0, 0.0))
        u_ax = hip_axis.cross(ref).normalized()
        v_ax = u_ax.cross(hip_axis).normalized()
        rings = []
        for idx, (t, rf, col) in enumerate(profile):
            ring = []
            for k in range(sides):
                ang = tau * k / sides
                rad_v = u_ax * cos(ang) + v_ax * sin(ang)
                ring.append(pts[idx] + rad_v * rads[idx])
            rings.append((ring, col, t))
        for i in range(1, len(rings)):
            r0, c0, t0 = rings[i - 1]
            r1, c1, t1 = rings[i]
            for k in range(sides):
                kn = (k + 1) % sides
                # Slight darkening on underside/back
                ao0 = 0.72 + 0.26 * (1.0 - abs(t0 - 0.55))
                ao1 = 0.72 + 0.26 * (1.0 - abs(t1 - 0.55))
                self.add_quad(
                    r0[k], r0[kn], r1[kn], r1[k],
                    (k / sides, t0), ((k + 1) / sides, t0), ((k + 1) / sides, t1), (k / sides, t1),
                    c0, c0, c1, c1, ao0, ao0, ao1, ao1,
                    MAT_HIP, wind, wind, wind, wind,
                )
        # 5 tiny reflexed star-like calyx tips at the apex of the rosehip
        apex = pts[-1]
        for k in range(5):
            ang = tau * k / 5.0 + rng.uniform(-0.15, 0.15)
            out_v = (u_ax * cos(ang) + v_ax * sin(ang) + hip_axis * 0.45).normalized()
            tip_v = apex + out_v * (4.2 * scale)
            side_v = out_v.cross(hip_axis).normalized() * (0.9 * scale)
            self.add_tri(
                apex - side_v, apex + side_v, tip_v,
                (0.0, 0.0), (1.0, 0.0), (0.5, 1.0),
                C_CALYX, C_CALYX, darken(C_CALYX, 0.25),
                0.78, 0.78, 0.90, MAT_LEAF, wind, wind, wind * 1.05,
            )

    def add_rose_spray(self, origin: Vector, direction: Vector, scale: float, wind_base: float, autumn_bias: float = 0.0, allow_hips: bool = True):
        """Natural 5-leaflet dog-rose compound twig spray with optional drooping rosehip cluster."""
        d = direction.normalized()
        end = origin + d * (58.0 * scale) + Vector((0.0, -4.0 * scale, -10.0 * scale))
        mid = origin.lerp(end, 0.5) + Vector((0.0, -5.0 * scale, 9.0 * scale))
        pts = [bezier_pt(origin, mid, mid, end, j / 6.0) for j in range(7)]
        rads = [lerp(2.4 * scale, 0.6 * scale, j / 6.0) for j in range(7)]
        self.build_tube(
            pts, rads, sides=6, base_col=C_TWIG, tip_col=C_LEAF_DEEP,
            mat_id=MAT_BARK, flute_amp=0.03,
            wind_start=wind_base, wind_end=clamp(wind_base + 0.35),
            ao_base=0.65, ao_tip=0.92, ground_ao=False,
        )
        # Choose a cohesive muted woodland palette for this spray
        if rng.random() < autumn_bias:
            leaf_col = lerp3(C_LEAF_RUSSET, C_LEAF_AUTUMN, rng.random())
        else:
            leaf_col = lerp3(C_LEAF_DEEP, C_LEAF_OLIVE, rng.uniform(0.15, 0.85))

        # 2 lateral pairs + 1 terminal leaflet (authentic pinnate dog-rose spray!)
        cam_n = Vector((0.0, -1.0, 0.30)).normalized()
        lateral_specs = [
            (0.32, -1, 0.95, 0.72),
            (0.38, 1, 0.90, 0.76),
            (0.66, -1, 0.76, 0.88),
            (0.72, 1, 0.72, 0.84),
        ]
        for t, sgn, ang_rad, sz in lateral_specs:
            p = bezier_pt(origin, mid, mid, end, t)
            tan = bezier_tan(origin, mid, mid, end, t)
            rot_m = Matrix.Rotation(sgn * ang_rad + rng.uniform(-0.18, 0.18), 3, Vector((0.0, -1.0, 0.18)).normalized())
            ld = (rot_m @ tan + Vector((0.0, rng.uniform(-0.35, 0.15), rng.uniform(-0.15, 0.25)))).normalized()
            l_len = rng.uniform(22.0, 32.0) * scale * sz
            l_wid = l_len * rng.uniform(0.42, 0.54)
            col_v = lerp3(leaf_col, C_LEAF_MID, rng.uniform(0.0, 0.35))
            wb = clamp(wind_base + t * 0.28)
            wt = clamp(wb + 0.32)
            self.add_leaflet(p, ld, cam_n, l_len, l_wid, col_v, wb, wt)

        # Terminal leaflet
        end_tan = bezier_tan(origin, mid, mid, end, 0.96)
        t_len = rng.uniform(26.0, 35.0) * scale
        self.add_leaflet(
            end, (end_tan + Vector((0.0, -0.18, 0.10))).normalized(), cam_n,
            t_len, t_len * 0.48, lighten(leaf_col, 0.06),
            clamp(wind_base + 0.32), clamp(wind_base + 0.65),
        )

        # Optional 1-2 wild rosehips tucked organically near the twig fork
        if allow_hips and rng.random() < 0.44:
            n_hips = 2 if rng.random() < 0.55 else 1
            for h_i in range(n_hips):
                hp = bezier_pt(origin, mid, mid, end, 0.60 + h_i * 0.24)
                hd = Vector((d.x * 0.55 + rng.uniform(-0.4, 0.4), -0.45, rng.uniform(-0.45, 0.15))).normalized()
                self.add_rosehip(hp, hd, scale * rng.uniform(0.78, 1.02), clamp(wind_base + 0.42))

    def add_moss_cushion(self, center: Vector, rx: float, ry: float, rz: float, tilt_y: float = 0.0):
        """Organic multi-lobed velvety moss pillow hugging root necks (replaces cartoon spheres)."""
        # Deformed irregular subdivided hemisphere flattened onto the root/soil
        u_steps = 10
        v_steps = 5
        phase = rng.uniform(0.0, tau)
        rings = []
        for iv in range(v_steps + 1):
            phi = (pi * 0.52) * (iv / v_steps)  # 0 at top -> ~pi/2 at skirt dipping slightly into soil
            sin_p = sin(phi)
            cos_p = cos(phi)
            ring = []
            for iu in range(u_steps):
                theta = tau * iu / u_steps
                lobe = 1.0 + 0.22 * sin(3.0 * theta + phase) + 0.14 * cos(5.0 * theta - phase * 1.3)
                bump = 1.0 + 0.16 * sin(4.0 * theta + 3.0 * phi + phase)
                x = rx * sin_p * cos(theta) * lobe
                y = ry * sin_p * sin(theta) * lobe
                z = rz * cos_p * bump + x * tilt_y
                pt = center + Vector((x, y, z))
                ring.append((pt, iv / v_steps, iu / u_steps))
            rings.append(ring)

        for iv in range(1, v_steps + 1):
            r_prev, r_curr = rings[iv - 1], rings[iv]
            for iu in range(u_steps):
                iun = (iu + 1) % u_steps
                p0, v0, u0 = r_prev[iu]
                p1, _, u1 = r_prev[iun]
                p2, v1, _ = r_curr[iun]
                p3, _, _ = r_curr[iu]
                c_top = lerp3(C_MOSS_MID, C_MOSS_TIP, 0.45)
                c0 = lerp3(c_top, C_MOSS_DARK, v0 * 0.9)
                c1 = lerp3(c_top, C_MOSS_DARK, v1 * 0.9)
                ao0 = lerp(0.90, 0.46, v0)
                ao1 = lerp(0.90, 0.46, v1)
                self.add_quad(
                    p0, p1, p2, p3,
                    (u0, v0), (u1, v0), (u1, v1), (u0, v1),
                    c0, c0, c1, c1, ao0, ao0, ao1, ao1,
                    MAT_MOSS, 0.0, 0.0, 0.0, 0.0,
                )

    def commit(self, mat):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        mesh.materials.append(mat)
        if mesh.color_attributes:
            mesh.color_attributes.active_color_index = 0
        obj = bpy.data.objects.new(self.name, mesh)
        obj.location = self.origin
        bpy.context.collection.objects.link(obj)
        return obj


# Shared material wired to Vertex Color so both Blender preview and glTF COLOR_0 work seamlessly
shared_mat = bpy.data.materials.new("BriarMat")
shared_mat.use_nodes = True
shared_mat.use_backface_culling = False
nt = shared_mat.node_tree
bsdf = nt.nodes.get("Principled BSDF")
if bsdf:
    vcol = nt.nodes.new("ShaderNodeVertexColor")
    vcol.layer_name = "Col"
    nt.links.new(vcol.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.85

# Exact 7 cane root/cut paths (same gameplay footprint as original briar_3d.gd, enriched with deeper 3D volume!)
# Format in Godot coordinates: (cut_foot, handle1, handle2, tip, base_radius)
CANE_PATHS = [
    ((142, 46, -64), (188, 308, -86), (-268, 376, -38), (-78, 690, -64), 17.5),
    ((-160, 34, -44), (-252, 238, -78), (222, 422, -20), (52, 584, -26), 19.0),
    ((98, 42, -18), (-188, 156, -86), (226, 298, -20), (182, 482, 26), 21.5),
    ((-104, 44, 2), (98, 298, 72), (-238, 262, -24), (-182, 434, 42), 19.0),
    ((168, 31, 24), (154, 184, 118), (-196, 66, 10), (-132, 344, 72), 23.0),
    ((-142, 33, 46), (-120, 206, 134), (226, 106, 38), (138, 342, 78), 20.5),
    ((118, 38, 70), (-60, 132, 38), (176, 530, 106), (-22, 518, 60), 15.5),
]

# =====================================================================
# 1. PERSISTENT SCULPTED ROOT MOUNDS & SHEARED STUMPS ("RootBase")
# =====================================================================
root_builder = SculptBuilder("RootBase", Vector((0.0, 0.0, 0.0)))

for idx, (g_foot, g_h1, g_h2, g_tip, radius) in enumerate(CANE_PATHS):
    foot = godot_to_blender(*g_foot)
    h1 = godot_to_blender(*g_h1)
    side = 1.0 if foot.x >= 0.0 else -1.0
    tan = (h1 - foot).normalized()

    # Organic buttressed root crown hugging the exact meadow turf line (Z >= -1.5, never poking into cliff vines!)
    base = Vector((foot.x - tan.x * 24.0 + side * 8.0, foot.y - tan.y * 10.0, -1.5))
    b1 = base + Vector((-side * 5.0, 0.0, 22.0))
    b2 = foot - tan * 16.0
    foot_lifted = foot + Vector((0.0, 0.0, 8.0))
    stump_pts = [bezier_pt(base, b1, b2, foot_lifted, j / 10.0) for j in range(11)]
    stump_rads = [radius * (1.58 * exp(-3.1 * (j / 10.0)) + 0.96 - 0.05 * (j / 10.0)) for j in range(11)]
    slant = Vector((side * 0.72, -0.35, 0.0)).normalized()
    root_builder.build_tube(
        stump_pts, stump_rads, sides=14,
        base_col=C_BARK_DEEP, tip_col=C_BARK_WARM,
        mat_id=MAT_BARK, flute_amp=0.14, flute_freq=6, twist=2.2,
        ao_base=0.48, ao_tip=0.92, cap_end=True, cap_slant=slant, cap_mat=MAT_PITH,
        uv_scale=0.011,
    )

    # Primary gnarled creeping surface root hugging the flat turf (tapers cleanly at Z=+1.5!)
    r_len = rng.uniform(120.0, 162.0)
    r_out = Vector((foot.x + side * r_len, foot.y + rng.uniform(-32.0, 18.0), 1.5))
    r_p0 = base + Vector((side * 6.0, 0.0, 16.0))
    r_p1 = r_p0.lerp(r_out, 0.34) + Vector((0.0, rng.uniform(-14.0, 10.0), rng.uniform(11.0, 19.0)))
    r_p2 = r_p0.lerp(r_out, 0.70) + Vector((0.0, rng.uniform(-10.0, 10.0), rng.uniform(4.0, 9.0)))
    r_pts = [bezier_pt(r_p0, r_p1, r_p2, r_out, j / 12.0) for j in range(13)]
    for rp in r_pts:
        rp.z = max(rp.z, 1.0)
    r_rads = [lerp(radius * 0.72, 1.2, (j / 12.0) ** 0.85) for j in range(13)]
    root_builder.build_tube(
        r_pts, r_rads, sides=10,
        base_col=C_BARK_DEEP, tip_col=C_BARK_MOSSY,
        mat_id=MAT_BARK, flute_amp=0.13, flute_freq=5, twist=1.9,
        ao_base=0.50, ao_tip=0.76, uv_scale=0.012,
    )

    # Secondary smaller gripping rootlet curving gently across the grass (never dipping below turf!)
    s_in = Vector((foot.x - side * rng.uniform(28.0, 52.0), foot.y - rng.uniform(10.0, 26.0), 1.5))
    sp0 = base + Vector((-side * 4.0, -4.0, 13.0))
    sp1 = sp0.lerp(s_in, 0.45) + Vector((0.0, -5.0, rng.uniform(6.0, 11.0)))
    sp2 = sp0.lerp(s_in, 0.80) + Vector((0.0, -2.0, 3.0))
    s_pts = [bezier_pt(sp0, sp1, sp2, s_in, j / 8.0) for j in range(9)]
    for sp in s_pts:
        sp.z = max(sp.z, 1.2)
    s_rads = [lerp(radius * 0.44, 1.0, j / 8.0) for j in range(9)]
    root_builder.build_tube(
        s_pts, s_rads, sides=8,
        base_col=C_BARK_DEEP, tip_col=C_BARK_MOSSY,
        mat_id=MAT_BARK, flute_amp=0.10, flute_freq=4, twist=1.4,
        ao_base=0.48, ao_tip=0.72,
    )

    # One or two short weathered stub thorns on the stump collar
    th_p = bezier_pt(base, b1, b2, foot, 0.65)
    root_builder.add_curved_thorn(
        th_p + Vector((side * radius * 0.75, -radius * 0.4, 0.0)),
        Vector((side * 0.85, -0.45, 0.25)),
        tan, rng.uniform(11.0, 17.0), rng.uniform(3.2, 4.6), 0.0,
    )

# Velvety organic moss cushions tucked around both gnarled root crowns (clamped above turf!)
MOSS_MOUNDS = [
    # Left root mound
    ((-166, 26, 5), 32, 22, 16, 0.08),
    ((-126, 20, 6), 28, 20, 15, -0.06),
    ((-198, 14, 4), 24, 16, 11, 0.08),
    ((-148, -16, 6), 28, 20, 14, 0.04),
    ((-104, 12, 5), 22, 16, 11, -0.08),
    # Right root mound
    ((146, 28, 6), 34, 22, 16, -0.08),
    ((108, 18, 5), 26, 18, 14, 0.08),
    ((186, 16, 4), 26, 18, 12, -0.08),
    ((136, -22, 5), 30, 22, 13, -0.04),
    ((166, -38, 5), 22, 17, 11, -0.06),
]
for (mx, my, mz), rx, ry, rz, tilt in MOSS_MOUNDS:
    root_builder.add_moss_cushion(Vector((mx, -my, mz)), rx, ry, rz, tilt)

# Low delicate botanical briar shoots sprouting naturally from the two root crowns
LOW_SPRAYS = [
    # Left mound trailing shoots
    ((-186, 26, 18), (-0.86, 0.50, 0.20), 0.92, 0.18, True),
    ((-152, 38, 38), (-0.48, 0.78, 0.28), 0.84, 0.24, True),
    ((-218, 18, 10), (-0.94, 0.34, 0.16), 0.82, 0.12, True),
    ((-112, 28, 32), (-0.28, 0.86, 0.34), 0.76, 0.20, False),
    ((-164, 18, -14), (-0.72, 0.62, -0.18), 0.80, 0.28, True),
    # Right mound trailing shoots
    ((178, 26, 22), (0.86, 0.52, 0.22), 0.94, 0.18, True),
    ((138, 36, 46), (0.45, 0.78, 0.28), 0.82, 0.25, True),
    ((214, 18, 8), (0.94, 0.32, 0.16), 0.82, 0.14, True),
    ((104, 26, 28), (0.34, 0.84, 0.32), 0.74, 0.20, False),
    ((154, 20, -20), (0.70, 0.66, -0.16), 0.80, 0.30, True),
]
for (gx, gy, gz), (dx, dy, dz), sc, aut, hips in LOW_SPRAYS:
    p = godot_to_blender(gx, gy, gz)
    d = godot_to_blender(dx, dy, dz).normalized()
    root_builder.add_rose_spray(p, d, sc, wind_base=0.18, autumn_bias=aut, allow_hips=hips)

# Ground every root & moss vertex cleanly to the meadow turf line (never poke down into cliff vines!)
for v in root_builder.bm.verts:
    if v.co.z < -1.5:
        v.co.z = -1.5

root_obj = root_builder.commit(shared_mat)

# =====================================================================
# 2. SEVEN INDEPENDENT SEVERABLE 3D THORNY CANES ("Cane_0" .. "Cane_6")
# =====================================================================
cane_objs = []
for idx, (g_foot, g_h1, g_h2, g_tip, radius) in enumerate(CANE_PATHS):
    foot = godot_to_blender(*g_foot)
    h1 = godot_to_blender(*g_h1)
    h2 = godot_to_blender(*g_h2)
    tip = godot_to_blender(*g_tip)

    cb = SculptBuilder(f"Cane_{idx}", origin=foot)
    # Main arching woody cane (40 smooth segments, 12-sided fluted bark!)
    steps = 40
    pts = [bezier_pt(foot, h1, h2, tip, j / steps) for j in range(steps + 1)]
    # Add natural organic gnarl along spine (zero shift at j=0 so cut joins cleanly!)
    n_ph = rng.uniform(0.0, tau)
    for j in range(1, steps + 1):
        t = j / steps
        w = sin(pi * t)
        pts[j] = pts[j] + Vector((sin(t * 11.0 + n_ph) * 6.5 * w, cos(t * 9.0 - n_ph) * 8.0 * w, sin(t * 13.0) * 3.5 * w))
    rads = [lerp(radius, 1.0, (j / steps) ** 1.08) for j in range(steps + 1)]
    is_rear = g_foot[2] < 0
    b_col = darken(C_BARK_MID, 0.16 if is_rear else 0.0)
    t_col = darken(C_BARK_WARM, 0.14 if is_rear else 0.0)
    cb.build_tube(
        pts, rads, sides=12,
        base_col=b_col, tip_col=t_col,
        mat_id=MAT_BARK, flute_amp=0.11, flute_freq=5, twist=2.4,
        wind_start=0.02, wind_end=0.52,
        ao_base=0.62 if is_rear else 0.74, ao_tip=0.98,
        uv_scale=0.011, ground_ao=False,
    )

    # Thorns, secondary arching whips, compound rose sprays & wild rosehips along each cane
    for j in range(16):
        t = 0.06 + 0.058 * j + rng.uniform(-0.012, 0.012)
        t = clamp(t, 0.05, 0.96)
        si = min(steps - 1, int(t * steps))
        p = pts[si].lerp(pts[si + 1], t * steps - si)
        along = (pts[si + 1] - pts[si]).normalized()
        # Outward radial direction alternating around the cane
        cam_ref = Vector((0.0, -1.0, 0.0))
        out = along.cross(cam_ref)
        if out.length < 1e-4:
            out = Vector((1.0, 0.0, 0.0))
        out.normalize()
        rot_ang = rng.uniform(-0.75, 0.75) + (pi if j % 2 else 0.0)
        out = (Matrix.Rotation(rot_ang, 3, along) @ out).normalized()
        w_cur = lerp(radius, 1.2, t)
        wind_here = lerp(0.06, 0.50, t)

        if j in (3, 9):
            # Secondary arching thorny whip branching off the main cane
            whip_len = rng.uniform(55.0, 95.0) * (1.12 - 0.45 * t)
            wp0 = p
            wp1 = p + out * (whip_len * 0.48) + along * (whip_len * 0.35)
            wp2 = p + out * (whip_len * 0.92) + along * (whip_len * 0.55) + Vector((0.0, rng.uniform(-16, 16), -14.0))
            wp3 = wp2 + out * (whip_len * 0.32) + Vector((0.0, 0.0, -20.0))
            w_pts = [bezier_pt(wp0, wp1, wp2, wp3, k / 10.0) for k in range(11)]
            w_rads = [lerp(w_cur * 0.56, 0.7, k / 10.0) for k in range(11)]
            cb.build_tube(
                w_pts, w_rads, sides=8,
                base_col=b_col, tip_col=t_col,
                mat_id=MAT_BARK, flute_amp=0.08, flute_freq=4, twist=1.5,
                wind_start=wind_here, wind_end=clamp(wind_here + 0.35),
                ao_base=0.72, ao_tip=0.96, ground_ao=False,
            )
            # Tiny thorns & terminal foliage spray on whip
            cb.add_curved_thorn(w_pts[4], (out + Vector((0, -0.3, 0.3))).normalized(), (w_pts[5] - w_pts[3]).normalized(), 14.0, 3.2, wind_here + 0.12)
            cb.add_rose_spray(w_pts[-2], (w_pts[-1] - w_pts[-3]).normalized(), rng.uniform(0.75, 0.98), clamp(wind_here + 0.25), autumn_bias=0.45 if p.z > 320 else 0.18, allow_hips=True)
        elif j in (1, 4, 6, 10, 12, 14):
            # Compound rose leaf spray + occasional rosehip cluster
            sp_dir = (out * 0.78 + along * 0.48 + Vector((0.0, -0.25, 0.10))).normalized()
            cb.add_rose_spray(
                p + out * (w_cur * 0.65), sp_dir,
                rng.uniform(0.74, 1.12), wind_here,
                autumn_bias=0.62 if p.z > 360 else 0.18,
                allow_hips=True,
            )
        else:
            # Wicked hooked rose prickle
            t_len = rng.uniform(17.0, 31.0) * (1.12 - 0.50 * t)
            cb.add_curved_thorn(p + out * (w_cur * 0.72), out, along, t_len, max(2.8, t_len * 0.21), wind_here)

    # Crown terminal spray at cane tip
    cb.add_rose_spray(pts[-2], (pts[-1] - pts[-3]).normalized(), rng.uniform(0.78, 1.04), 0.55, autumn_bias=0.65, allow_hips=False)
    cane_objs.append(cb.commit(shared_mat))

# =====================================================================
# 3. EIGHTEEN SCULPTED SEVERING CHIPS ("Chip_0" .. "Chip_17")
# =====================================================================
chip_objs = []
for i in range(18):
    cb = SculptBuilder(f"Chip_{i}", Vector((0.0, 0.0, 0.0)))
    if i % 3 != 0:
        # Severed sculpted dog-rose leaflet
        l_col = lerp3(C_LEAF_MID, C_LEAF_AUTUMN, rng.random() * 0.55)
        l_len = rng.uniform(18.0, 30.0)
        cb.add_leaflet(Vector((-l_len * 0.4, 0.0, 0.0)), Vector((1.0, -0.1, 0.25)), Vector((0.0, -1.0, 0.2)), l_len, l_len * 0.48, l_col, 0.0, 0.0)
    else:
        # Splintered bark & heartwood wedge
        s_len = rng.uniform(16.0, 28.0)
        cb.build_tube(
            [Vector((-s_len * 0.5, 0.0, 0.0)), Vector((0.0, -1.0, 1.2)), Vector((s_len * 0.5, 0.0, 0.0))],
            [1.0, 3.8, 0.6], sides=6,
            base_col=C_BARK_MID, tip_col=C_PITH_CORE,
            mat_id=MAT_PITH if i % 6 == 0 else MAT_BARK,
            flute_amp=0.12, ao_base=0.75, ao_tip=0.95, ground_ao=False,
        )
    chip_objs.append(cb.commit(shared_mat))

# Save editable .blend source and export GLB
bpy.context.scene.unit_settings.system = "METRIC"
bpy.ops.wm.save_as_mainfile(filepath=str(SCENE))

total_tris = sum(len(f.vertices) - 2 for ob in bpy.context.scene.objects if ob.type == "MESH" for f in ob.data.polygons)
root_tris = sum(len(f.vertices) - 2 for f in root_obj.data.polygons)
print(f"Portal briar 3D: total_tris={total_tris}, root_tris={root_tris}")
for co in cane_objs:
    ys = [v.co.y for v in co.data.vertices]
    zs = [v.co.z for v in co.data.vertices]
    print(f"  {co.name}: tris={sum(len(f.vertices)-2 for f in co.data.polygons)}, depth_y(Godot_z)={max(ys)-min(ys):.1f}, height_z={max(zs)-min(zs):.1f}")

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
print("Briar written to", GAME)
