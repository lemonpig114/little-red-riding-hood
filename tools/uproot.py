"""Build Root Crown, its traversable oak and the spurs above the woods.
blender -b --factory-startup --python-exit-code 17 -P tools/uproot.py
"""
import math
from math import cos, exp, pi, sin, sqrt, tau
from pathlib import Path
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import dawn_midground_forest as f
import whiteflower_profile as wp
import whiteflower_pass as wf
import root_crown_profile as rc
import ancient_oak_botany as oak_bot
import root_ridge
import root_upper_grove
import root_canopy
import root_hill_trees
import root_spring
from root_landmarks import build_woodland_root_arch, build_hollow_ancient_tree

ROOT = f.ROOT
OUT_GLB = wf.OUT_GLB
OUT_GLB.mkdir(parents=True, exist_ok=True)


def make_root_parts(suffix=""):
    specs = dict(
        Earth=("terrain_forest_meadow", False),
        Spring=("terrain_forest_meadow", False),
        Range=("terrain_forest_meadow", False),
        Moss=("terrain_forest_meadow", False),
        Cliff=("terrain_forest_meadow", False),
        Stone=("terrain_forest_meadow", False),
        Track=("terrain_forest_meadow", False),
        Oak=("bark_oak", False),
        Birch=("bark_birch_mid", False),
        Crown=("foliage_cluster_oak", True),
        Hazel=("foliage_cluster_shrub", True),
        Fern=("foliage_cluster_shrub", True),
        Flower=("terrain_forest_meadow", False),
        VineLeaf=("foliage_cluster_shrub", True),
        Hollow=("bark_oak", False),
    )
    out = {}
    for k, (tex, clip) in specs.items():
        mat = f.make_preview_material(k + suffix, tex + ".png", alpha_clip=clip)
        out[k] = f.MeshAccumulator(k, mat)
    return out


def sun_glade_weight(x, y):
    apron = exp(-((x - 171.0 - 0.14 * y) / 9.2) ** 2) * (1.0 - wp.smoothstep(16.0, 26.0, y))
    glade = exp(-((x - 238.0 - 0.14 * y) / 8.0) ** 2) * (1.0 - wp.smoothstep(14.0, 24.0, y))
    east = exp(-((x - 291.0 - 0.14 * y) / 7.5) ** 2) * (1.0 - wp.smoothstep(14.0, 24.0, y))
    return wp.clamp(apron * 1.05 + glade * 0.90 + east * 0.78, 0.0, 1.0)


def anemone_density(x, y):
    if -0.34 <= y <= 0.74 or x > 214.0:
        return 0.0
    patch = 0.48 + 0.52 * sin(x * 0.44 + y * 0.39) * cos(x * 0.27 - y * 0.51)
    patch = wp.smoothstep(0.24, 0.82, patch)
    fade_e = 1.0 - wp.smoothstep(185.0, 211.0, x)
    if y > 0.0:
        d_band = wp.smoothstep(0.74, 1.32, y) * (1.0 - wp.smoothstep(13.5, 19.5, y))
        return wp.clamp(fade_e * d_band * (0.28 + 0.78 * patch) * (0.76 + 0.38 * sun_glade_weight(x, y)), 0.0, 1.0)
    fg_band = wp.smoothstep(-1.25, -0.72, y) * (1.0 - wp.smoothstep(-0.46, -0.34, y))
    return wp.clamp(fade_e * fg_band * (0.42 + 0.58 * patch) * 0.65, 0.0, 1.0)


def root_columns(start=rc.ROOT_START_M, end=rc.ROOT_END_M, step=0.42):
    n = math.ceil((end - start) / step)
    return [start + i * step for i in range(n)] + [end]


def catmull_rom(pts, segs=6):
    vpts = [Vector(p) for p in pts]
    if len(vpts) < 2:
        return vpts
    out = []
    n = len(vpts)
    for i in range(n - 1):
        p0 = vpts[max(0, i - 1)]
        p1 = vpts[i]
        p2 = vpts[i + 1]
        p3 = vpts[min(n - 1, i + 2)]
        for k in range(segs):
            t = k / float(segs)
            t2, t3 = t * t, t * t * t
            p = 0.5 * (
                (2.0 * p1)
                + (-p0 + p2) * t
                + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
                + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
            )
            out.append(p)
    out.append(vpts[-1])
    return out


# ---------------------------------------------------------------------------
# 1. Weathered Grounded Mossy Granite Boulders (Natural Dartmoor Clitter!)
# ---------------------------------------------------------------------------
def add_root_boulder(acc, x0, x1, z_top, y_front, y_back, rng, footprints, tint=(0.33, 0.31, 0.28), wet=False):
    cx = 0.5 * (x0 + x1)
    cy = 0.5 * (y_front + y_back)
    rx = 0.5 * (x1 - x0)
    ry = 0.5 * (y_back - y_front)
    z_base = min(rc.road_z(x0), rc.road_z(x1), rc.mountain_terrain_z(cx, cy)) - 1.10
    cz = 0.5 * (z_top + z_base)
    rz = max(0.35, 0.5 * (z_top - z_base))

    dirs, faces = wf.ROCK_CORES[2]
    offset = len(acc.verts)
    shade = rng.uniform(0.86, 1.04) * (0.86 if wet else 1.0)
    p1, p2 = rng.uniform(0, tau), rng.uniform(0, tau)
    tilt_x = rng.uniform(-0.07, 0.07)

    pts, cols = [], []
    for d in dirs:
        p_exp = 3.3
        r_box = (abs(d.x) ** p_exp + abs(d.y) ** p_exp + abs(d.z) ** p_exp) ** (-1.0 / p_exp)
        loc = Vector((d.x * r_box, d.y * r_box, d.z * r_box))
        top_mask = wp.smoothstep(0.68, 0.92, loc.z)
        side_mask = 1.0 - top_mask
        crag = (
            0.082 * sin(loc.x * 4.8 + loc.z * 3.7 + p1)
            + 0.056 * cos(loc.y * 4.4 - loc.z * 5.0 + p2)
            + 0.036 * sin((loc.x - loc.y) * 8.2 + loc.z * 5.2)
        ) * side_mask
        base_flare = 1.0 + 0.20 * wp.smoothstep(0.25, -0.85, loc.z)
        wx = cx + loc.x * rx * base_flare * (1.0 + crag)
        wy = cy + loc.y * ry * base_flare * (1.0 + crag * 0.85)
        if loc.z > 0.70:
            flat_t = wp.smoothstep(0.70, 0.92, loc.z)
            z_raw = cz + loc.z * rz
            dome = -0.07 * (loc.x * loc.x) + tilt_x * loc.x + 0.025 * sin(wx * 2.5 + wy * 2.2 + p1)
            wz = wp.lerp(z_raw, z_top + dome, flat_t)
        else:
            wz = cz + loc.z * rz + 0.06 * crag * rz
        pts.append(Vector((wx, wy, wz)))
        acc.add_vert((wx, wy, wz))
        h_norm = wp.clamp((wz - z_base) / max(0.3, z_top - z_base))
        cols.append((shade * tint[0], shade * tint[1], shade * tint[2], wp.clamp(0.36 + 0.68 * h_norm)))

    v_norms = [Vector((0, 0, 0)) for _ in dirs]
    face_norms = []
    for fc in faces:
        a, b, c = (pts[i] for i in fc)
        fn = (b - a).cross(c - a)
        fn = fn.normalized() if fn.length > 1e-6 else Vector((0, 0, 1))
        face_norms.append(fn)
        for i in fc:
            v_norms[i] += fn
    v_norms = [n.normalized() if n.length > 1e-6 else Vector((0, 0, 1)) for n in v_norms]

    for fc, fn in zip(faces, face_norms):
        bevel = []
        for i in fc:
            ni = v_norms[i].lerp(fn, 0.34).normalized()
            if pts[i].z > z_top - 0.18 and ni.z > 0.45:
                ni = ni.lerp(Vector((0, -0.08, 0.996)), 0.45).normalized()
            bevel.append(ni)
        acc.add_face([offset + i for i in fc], [(0, 0)] * 3, [cols[i] for i in fc], bevel)

    footprints.append((Vector((cx, cy, z_base + 1.0)), max(rx, ry) * 1.45))


# ---------------------------------------------------------------------------
# 3. DRESSING THE DEEP REAL MULTI-RIDGED MOUNTAIN & SCENIC MOUNTAINSIDE (`山腰景点`, Y = 32.0 m)
#    Exports the walkable mountainside trail curves directly along Y = 32.0 m, embeds angled
#    geological granite cliff bands along the mid-slope & upper mountain massif, and plants
#    alpine wildflowers, boulders & windswept highland oaks across the mountainside & upper slopes!
# ---------------------------------------------------------------------------
def dress_continuous_mountain(bg, fg, rng, footprints, out_curves):
    u = rng.uniform

    # 1) Export exact solid walkable Mountainside Trail curves (kind="summit" -> NO S+Space drop-through!)
    for cid, x0, x1, fn_z in [
        ("MountainSummit_West", rc.RIDGE_START, 257.30, rc.summit_west_z),
        ("MountainSummit_Peak", 258.40, 279.00, rc.summit_peak_z),
    ]:
        pts_c = []
        n_c = max(14, int((x1 - x0) / 0.95))
        for i in range(n_c + 1):
            px = wp.lerp(x0, x1, i / float(n_c))
            pts_c.append((round(px, 3), round(fn_z(px), 3)))
        out_curves.append({
            "id": cid,
            "material": "grass",
            "kind": "summit",
            "points": pts_c,
        })

    root_ridge.outcrops(bg)
    root_ridge.turf(bg)
    root_ridge.treeline(bg)

    # 3) Sunlit Alpine Mountainside Viewpoint Dressing right ON the Y=32.0 m mountainside bench (`山腰景点`)!
    for _ in range(38):
        fx = u(rc.RIDGE_START+.6, 278.4)
        if 256.8 <= fx <= 259.0:
            continue
        fy = u(31.18, 31.55)
        fz = rc.mountain_terrain_z(fx, fy) - 0.04
        wf.add_fern_tuft(fg["Fern"], Vector((fx, fy, fz)), u(0.45, 0.78), rng, lean_bias=0.22)

    for x0, x1 in [(rc.RIDGE_START+.15, 256.8), (258.8, 278.4)]:
        for _ in range(int((x1 - x0) * 1.7)):
            cx = u(x0, x1)
            cy = u(32.75, 42.5)
            for _k in range(rng.randint(4, 8)):
                fx = wp.clamp(cx + u(-0.55, 0.55), x0, x1)
                fy = max(32.65, cy + u(-0.45, 0.45))
                wf.add_anemone_stem(bg["Flower"], Vector((fx, fy, rc.mountain_terrain_z(fx, fy) - 0.02)),
                                    u(0.20, 0.36), u(0.92, 1.25), rng, hero=(fy < 36.5))
        for _ in range(int((x1 - x0) * 0.80)):
            sx = u(x0, x1)
            sy = u(33.4, 48.0)
            sz = rc.mountain_terrain_z(sx, sy)
            k = u(0.48, 1.35)
            f.add_storybook_shrub(bg["Hazel"], (sx, sy, sz - 0.06 * k), k, k * 0.82, k * 0.58,
                                  f.hex_rgb(rng.choice(["65843c", "567536", "7ea048"])), rng, lobes=2)
        for _ in range(int((x1 - x0) * 0.95)):
            fx = u(x0, x1)
            fy = u(32.8, 38.5)
            wf.add_fern_tuft(bg["Fern"], Vector((fx, fy, rc.mountain_terrain_z(fx, fy) - 0.04)), u(0.50, 0.95), rng)
        # Mossy lookout boulders nestled cleanly & flush on the gentle mountainside meadow (Y = 34.2..37.8 m!)
        for k in range(4):
            bx = wp.lerp(x0 + 2.5, x1 - 2.5, k / 3.0)
            by = u(34.2, 36.2)
            bz = min(rc.mountain_terrain_z(bx+dx, by+dy)
                     for dx,dy in ((0.,0.),(-.46,-.53),(.46,-.53),(.34,.32)))
            wf.add_granite(bg["Stone"], Vector((bx, by, bz - 0.34)),
                           Vector((u(0.85, 1.4), u(0.68, 1.10), u(0.48, 0.78))),
                           (0.06, u(-0.15, 0.15), u(-0.35, 0.35)), rng, footprints, 2, (0.33, 0.34, 0.31))

    # Leave the two viewpoints open. The treeline falls away from the path.
    root_hill_trees.dress(bg, footprints)


# 4. High-Altitude Living Green Mountainside Vines (Clinging directly to the solid slope!)
# ---------------------------------------------------------------------------
def build_living_vine(bg, vine_spec, rng):
    u = rng.uniform
    spine = catmull_rom(vine_spec["points"], segs=6)
    if vine_spec.get("cling_mountain"):
        for p in spine:
            p.y = min(p.y, rc.mountain_surface_y_for_z(p.x, p.z) - 0.38)
    base_r = vine_spec["radius"]
    n = len(spine)

    stem_cols = [f.hex_rgb("2d4f22"), f.hex_rgb("3a6228"), f.hex_rgb("26441e")]
    for s_idx in range(3):
        phase = s_idx * tau / 3.0
        b_pts, b_rads = [], []
        for i, p in enumerate(spine):
            t = i / float(max(1, n - 1))
            ang = phase + t * 14.5
            off = Vector((cos(ang) * base_r * 1.05, sin(ang) * base_r * 0.55 - 0.08, 0.0))
            b_pts.append(p + off)
            b_rads.append(base_r * (0.48 if s_idx == 0 else 0.36) * (1.08 - 0.24 * t))
        f.add_organic_tube(bg["Oak"], b_pts, b_rads, 6, stem_cols[s_idx], 0.45, 0.95, rng, ridge_amp=0.06)

    leaf_acc = bg["VineLeaf"]
    leaf_pal = [f.hex_rgb(h) for h in ("86d852", "9cec52", "61c94c", "b9ef67", "82d34a")]
    for i in range(1, n - 1):
        p = spine[i]
        tang = (spine[min(n - 1, i + 1)] - spine[max(0, i - 1)]).normalized()
        side_ax = Vector((-tang.z, 0.0, tang.x)).normalized() if abs(tang.y) < 0.95 else Vector((1, 0, 0))
        for k in range(5):
            sgn = -1.0 if (i + k) % 2 == 0 else 1.0
            lat = sgn * u(0.08, 0.44)
            fwd = u(-0.26, 0.04)
            dz = u(-0.14, 0.16)
            origin = p + side_ax * lat + Vector((0.0, fwd, dz))
            l_w, l_h = u(0.36, 0.61), u(0.39, 0.62)
            tilt = u(-0.55, 0.55)
            d_u = (side_ax * cos(tilt) + Vector((0, 0, sin(tilt)))).normalized() * l_w
            d_v = Vector((0.0, u(-0.18, 0.18), -l_h)).normalized() * l_h
            c_rgb = rng.choice(leaf_pal)
            c0 = (c_rgb[0] * 0.78, c_rgb[1] * 0.84, c_rgb[2] * 0.76, 0.35)
            c1 = (c_rgb[0], c_rgb[1], c_rgb[2], 0.95)
            nm = Vector((sgn * 0.25, -0.78, 0.56)).normalized()
            v0 = leaf_acc.add_vert(origin - d_u * 0.55)
            v1 = leaf_acc.add_vert(origin + d_u * 0.55)
            v2 = leaf_acc.add_vert(origin + d_u * 0.52 + d_v + Vector((0, -0.06, 0)))
            v3 = leaf_acc.add_vert(origin - d_u * 0.52 + d_v + Vector((0, -0.06, 0)))
            leaf_acc.add_face([v0, v1, v2, v3], [(0.08, 0.08), (0.92, 0.08), (0.92, 0.92), (0.08, 0.92)],
                              [c0, c0, c1, c1], [nm] * 4)

    p_bot = spine[0]
    for r_i in range(3):
        rx_off = (r_i - 1) * 0.26
        drop = u(1.3, 2.2)
        t_pts = [
            p_bot + Vector((rx_off + 0.12 * sin(k * 1.4), -0.15 * (k / 5.0), -drop * (k / 5.0)))
            for k in range(6)
        ]
        f.add_organic_tube(bg["Oak"], t_pts, [max(0.015, base_r * 0.30 * (1.0 - 0.78 * k / 5.0)) for k in range(6)],
                           5, stem_cols[r_i], 0.48, 0.95, rng, ridge_amp=0.05)
        for pt in t_pts[1:]:
            c_rgb = rng.choice(leaf_pal)
            c_l = (c_rgb[0], c_rgb[1], c_rgb[2], 0.95)
            nm = Vector((0, -0.82, 0.57)).normalized()
            lw = u(0.16, 0.24)
            v0 = leaf_acc.add_vert(pt + Vector((-lw, 0, lw * 0.4)))
            v1 = leaf_acc.add_vert(pt + Vector(( lw, 0, lw * 0.4)))
            v2 = leaf_acc.add_vert(pt + Vector(( lw * 0.8, -0.04, -lw * 1.1)))
            v3 = leaf_acc.add_vert(pt + Vector((-lw * 0.8, -0.04, -lw * 1.1)))
            leaf_acc.add_face([v0, v1, v2, v3], [(0.1, 0.1), (0.9, 0.1), (0.9, 0.9), (0.1, 0.9)],
                              [c_l] * 4, [nm] * 4)

    p_top = spine[-1]
    for k in range(3):
        anch = [
            p_top + Vector(((k - 1) * 0.18, -0.06, -0.08)),
            p_top + Vector((0.45 + k * 0.28, 0.30 + k * 0.14, 0.10)),
            p_top + Vector((1.15 + k * 0.42, 0.72 + k * 0.22, -0.04)),
        ]
        f.add_organic_tube(bg["Oak"], anch, [0.06, 0.045, 0.018], 5, stem_cols[k], 0.48, 0.95, rng, ridge_amp=0.05)


# ---------------------------------------------------------------------------
# 5. Buried outcrops beside the lower trail.
# ---------------------------------------------------------------------------
def build_trailside_outcrops(bg, rng, footprints):
    u = rng.uniform
    for ox, oy, sx, sy, sz in [
        (169.5, 4.6, 1.4, 1.1, 0.68),
        (181.2, 5.2, 1.5, 1.1, 0.72),
        (194.5, 5.8, 1.7, 1.2, 0.82),
        (231.0, 2.7, 1.3, 1.0, 0.62),
        (242.5, 2.8, 1.4, 1.0, 0.64),
        (263.0, 2.9, 1.3, 1.0, 0.62),
        (286.5, 4.4, 1.6, 1.2, 0.76),
        (294.2, 5.2, 1.7, 1.3, 0.82),
    ]:
        oz_front = rc.mountain_terrain_z(ox, max(1.0, oy - sy))
        oz_mid = rc.mountain_terrain_z(ox, oy)
        z_ctr = min(oz_mid - sz * 0.42, oz_front + sz * 0.04)
        wf.add_granite(bg["Stone"], Vector((ox, oy, z_ctr)),
                       Vector((sx, sy * 1.25, sz * 1.45)), (0.14, u(-0.14, 0.14), u(-0.28, 0.28)),
                       rng, footprints, 2, (0.30, 0.30, 0.28))
        f.add_storybook_shrub(bg["Hazel"], (ox - sx * 0.55, max(1.4, oy - sy * 0.55), oz_front + 0.08),
                              u(0.48, 0.88), u(0.40, 0.68), u(0.32, 0.52), f.hex_rgb("557034"), rng, lobes=2)


def grow_root_tree(bg, x, y, z, h, r, lean_x, lean_y, rng, footprints, pale=False, close=True):
    u = rng.uniform
    trunk = bg["Birch" if pale else "Oak"]
    bark = f.hex_rgb("9b836f" if pale else "7a5644")
    green = f.hex_rgb(rng.choice(["96ac58", "a5bc66", "6f8745", "79904c", "889f52"]))
    phase = u(0, tau)
    sweep = u(0.22, 0.50) if pale else u(0.32, 0.78)

    def radial(a):
        return Vector((cos(a), sin(a), 0.0))

    z_foot = min(
        rc.mountain_terrain_z(x + dx, max(0.25, y + dy))
        for dx in (-r * 2.4, 0.0, r * 2.4)
        for dy in (-r * 2.8, -r * 1.4, 0.0)
    )
    z_sink = z_foot - 4.40
    h_eff = (z + h) - z_sink
    t_ground = wp.clamp((z_foot - z_sink) / max(1.0, h_eff), 0.05, 0.40)

    def spine(t):
        w = t * (2.0 - t)
        p = Vector((x + lean_x * w, y + lean_y * w, z_sink + h_eff * t))
        p += radial(phase) * sweep * sin(t * 6.2) * min(t * 5.0, 1.0)
        return p

    def girth(t):
        tg = max(0.0, (t - t_ground) / max(0.1, 1.0 - t_ground))
        return r * (1.03 - (tg ** 1.52) + 0.68 * exp(-abs(t - t_ground) * 18.0))

    steps = 18 if close else 12
    samples = [j / steps for j in range(steps + 1)]
    f.add_organic_tube(trunk, [spine(t) for t in samples], [max(r * 0.05, girth(t)) for t in samples],
                       9 if close else 6, bark, 0.48, 0.96, rng, ridge_amp=0.095)
    footprints.append((Vector((x, y, z_foot)), max(1.4, r * 4.2)))
    slope_y = abs(rc.mountain_terrain_z(x, y + 0.5) - rc.mountain_terrain_z(x, max(0.25, y - 0.5)))
    if slope_y > 0.32 or (not close and y >= 7.0):
        sk = max(0.65, r * u(2.4, 3.6))
        bx_s = x + u(-r * 0.6, r * 0.6)
        by_s = max(1.6, y - r * 1.10)
        bz_s = rc.mountain_terrain_z(bx_s, by_s) - sk * 0.06
        f.add_storybook_shrub(bg["Hazel"], (bx_s, by_s, bz_s), sk, sk * 0.82, sk * 0.58,
                              f.hex_rgb(rng.choice(["4d6531", "5b7438", "43592d"])), rng, lobes=2)
    if close and y < 12.0 and slope_y < 0.35:
        for j in range(4):
            a = j * tau / 4.0 + u(-0.35, 0.35)
            run = radial(a) * r * u(2.2, 3.8)
            rpts = [spine(t_ground + 0.02)]
            for t in (0.45, 1.0):
                p = spine(t_ground) + run * t
                if p.y < 0.25:
                    p.y = 0.25
                p.z = rc.mountain_terrain_z(p.x, p.y) + r * (0.65 - 1.05 * t)
                rpts.append(p)
            f.add_organic_tube(trunk, rpts, [r * 0.55, r * 0.28, 0.04], 5, bark, 0.48, 0.94, rng, ridge_amp=0.09)

    def spray(center, rx, ry, rz, count, size, pigment, stream):
        leaves = bg["Crown"]
        f.add_foliage_dome(leaves, center, rx, ry, rz, count, size, pigment, stream)
        if y < 32. or rx < .7:
            return
        # A free-standing tree silhouetted against the sky needs actual
        # twigs under its outermost sprays. Each bowed leaf cluster has
        # six vertices after the three inner crossed planes.
        twigs = random.Random(int((center.x+center.z)*100))
        for j in range(len(leaves.verts)-6*count,len(leaves.verts),6):
            end = (Vector(leaves.verts[j+1])+Vector(leaves.verts[j+4]))*.5
            if abs(end.x-center.x)<rx*.46 and abs(end.z-center.z)<rz*.61:
                continue
            stem = center-Vector((0.,0.,rz*.21))
            elbow = stem.lerp(end,.59)-Vector((0.,0.,rz*.13))
            gauge = min(.068,rx*.048)
            f.add_organic_tube(trunk,[stem,elbow,end],[gauge,gauge*.61,.009],4,
                               bark,.49,.95,twigs,ridge_amp=.05)

    n_b = 4 if close else 3
    for j in range(n_b):
        ts0 = u(0.52, 0.85)
        b0 = spine(ts0)
        a = j * tau / n_b + u(-0.4, 0.4)
        span = h * u(0.18, 0.32)
        b_end = b0 + Vector((cos(a) * span, sin(a) * span * 0.7, span * u(0.32, 0.72)))
        b_mid = b0.lerp(b_end, 0.52) + Vector((0, 0, span * 0.14))
        f.add_organic_tube(trunk, [b0, b_mid, b_end], [girth(ts0) * 0.52, girth(ts0) * 0.28, 0.04],
                           5, bark, 0.48, 0.94, rng, ridge_amp=0.08)
        dk = span * u(0.55, 0.88)
        if y>32.:
            dk *= 1.48
            under = b_mid.lerp(b_end,.51)
            spray(under,dk*.72,dk*.57,dk*.39,12,dk*.5,green,
                               random.Random(int(x*10)+j))
        spray(b_end + Vector((0, 0, dk * 0.25)), dk, dk * 0.78, dk * 0.54,
                           9 if close else 6, dk * 0.65, green, rng)
    top_k = h * u(0.16, 0.24) * (1.42 if y>32. else 1.)
    spray(spine(0.98), top_k, top_k * 0.82, top_k * 0.58,
                       10 if close else 7, top_k * 0.68, green, rng)


# ---------------------------------------------------------------------------
# 6. Main Scene Assembly & Automatic Collision Extraction
# ---------------------------------------------------------------------------
def build_scene():
    f.clear_scene()
    rng = random.Random(202612264)
    u = rng.uniform

    col_bg = f.get_or_create_collection("RootCrown_BG")
    col_fg = f.get_or_create_collection("RootCrown_FG")
    bg = make_root_parts("_RC_BG")
    fg = make_root_parts("_RC_FG")
    bg_footprints = []
    fg_footprints = []
    extracted_curves = []

    # 1. Ground, foreground bank and ridges. The two meshes share the 46 m seam.
    # Sample the ends of the walkable ledges so the small step is not interpolated away.
    xs_bg = sorted(set(root_columns() + [rc.RIDGE_START, 218.5, 219.32, 225.2, 257.25, 257.3, 257.68, 258.2, 258.4, 279.]))
    xs_fg = root_columns()

    def earth_bg_col(x, y, z):
        n1 = 0.5 + 0.5 * sin(x * 0.74 + y * 0.43) * cos(y * 1.45 - x * 0.52)
        n2 = 0.5 + 0.5 * sin(x * 1.9 - y * 1.3)
        moss_dark = f.hex_rgb("354c29")
        moss_sun = f.hex_rgb("647b3a")
        alpine_sun = f.hex_rgb("7ba043")
        rock_slope = f.hex_rgb("4c5349")
        humus = f.hex_rgb("4c3a28")
        soil_path = f.hex_rgb("8c7451")
        soil_wet = f.hex_rgb("4d402f")
        soil_sun = f.hex_rgb("ad9567")

        col = f.lerp3(moss_dark, moss_sun, wp.clamp(0.32 + 0.55 * n1 + 0.22 * sun_glade_weight(x, y)))
        col = f.lerp3(col, humus, wp.clamp(0.34 * n2 * (1.0 - 0.5 * sun_glade_weight(x, y)), 0.0, 0.52))
        wf_w = 1.0 - wp.smoothstep(184.0, 198.0, x)
        col = f.lerp3(col, f.hex_rgb("658239"), wf_w * 0.44 * (0.45 + 0.55 * n1))
        oak_shade = exp(-((x - rc.GIANT_OAK_X) / 11.5) ** 2) * (1.0 - wp.smoothstep(8.0, 15.0, y))
        hol_shade = exp(-((x - rc.HOLLOW_TREE_X) / 7.5) ** 2) * (1.0 - wp.smoothstep(7.0, 14.0, y))
        col = f.lerp3(col, f.hex_rgb("2d3e24"), wp.clamp(oak_shade * 0.34 + hol_shade * 0.46, 0.0, 0.55))

        # Real geological slope & elevation shading on the deep multi-ridged mountain (Y >= 17.5 m)!
        m_w = rc.mountain_mass_mask(x)
        if y >= 9.0 and m_w > 0.01:
            gx = (rc.mountain_terrain_z(x + 0.85, y) - rc.mountain_terrain_z(x - 0.85, y)) / 1.70
            gy = (rc.mountain_terrain_z(x, y + 0.85) - rc.mountain_terrain_z(x, max(0.5, y - 0.85))) / 1.70
            slope_m = sqrt(gx * gx + gy * gy)
            # Geological tilted cliff strata (15-22 deg dip) & fractured highland granite/slate bands
            strata = 0.5 + 0.5 * sin(z * 0.68 - x * 0.095 + y * 0.045)
            rock_slate = f.hex_rgb("4a534f")
            rock_ochre = f.hex_rgb("676354")
            gully_cool = f.hex_rgb("2d4239")
            alpine_heather = f.hex_rgb("4f643e")
            rock_w = wp.smoothstep(0.62, 1.35, slope_m) * (0.48 + 0.52 * strata) * wp.smoothstep(10., 16., y)
            rock_col = f.lerp3(rock_slate, rock_ochre, wp.clamp(0.25 + 0.55 * n2 - 0.35 * gx, 0.0, 1.0))
            col = f.lerp3(col, rock_col, rock_w * m_w * 0.88)
            # Shadowed drainage gullies (east-facing slopes away from morning sun) vs sunlit spurs
            gully_w = wp.smoothstep(0.18, 0.72, gx) * wp.smoothstep(18.0, 26.0, y)
            col = f.lerp3(col, gully_cool, gully_w * m_w * 0.45)
            # High-elevation windswept alpine heather & pale granite peaks (z > 35 m, Y > 40 m)
            hi_peak = wp.smoothstep(34.0, 50.0, z) * wp.smoothstep(38.0, 56.0, y)
            peak_col = f.lerp3(alpine_heather, f.hex_rgb("646d68"), wp.smoothstep(0.45, 1.15, slope_m))
            col = f.lerp3(col, peak_col, hi_peak * m_w * 0.76)

        # Sunlit alpine mountainside bench (Y = 31.2 -> 36.5 m) & natural winding trail along Y = 32.0 m!
        trail_x = wp.smoothstep(rc.RIDGE_START-2., rc.RIDGE_START, x) * (1.0 - wp.smoothstep(279.0, 283.0, x))
        summit_zone = trail_x * wp.smoothstep(30.8, 32.0, y) * (1.0 - wp.smoothstep(36.0, 44.0, y))
        col = f.lerp3(col, f.lerp3(moss_sun, alpine_sun, 0.45 + 0.50 * n1), summit_zone * 0.80)
        summit_trail = trail_x * (1.0 - wp.smoothstep(0.28, 0.96, abs(y - rc.SUMMIT_DEPTH_Y)))
        col = f.lerp3(col, soil_sun, summit_trail * 0.48)

        # Lower forest road tread right along Y = 0.18 m!
        road_m = 1.0 - wp.smoothstep(0.30, 0.92, abs(y - 0.18))
        wet_spot = 0.55 * exp(-((x - rc.HOLLOW_TREE_X) / 8.0) ** 2) + 0.24 * oak_shade
        tread = f.lerp3(soil_path, soil_wet, wet_spot)
        tread = f.lerp3(tread, soil_sun, 0.56 * sun_glade_weight(x, y))
        col = f.lerp3(col, tread, road_m * 0.88)
        return (col[0], col[1], col[2], 1.0)

    def earth_fg_col(x, y, z):
        lip = rc.near_lip_y(x)
        n1 = 0.5 + 0.5 * sin(x * 1.15 + y * 2.1)
        sod = f.lerp3(f.hex_rgb("3a4d28"), f.hex_rgb("596a35"), n1)
        loam = f.lerp3(f.hex_rgb("3a2c20"), f.hex_rgb("251e18"), wp.clamp((lip - y) / 2.2))
        deep = f.hex_rgb("141718")
        if y >= lip - 0.12:
            t = wp.smoothstep(lip - 0.12, -0.35, y)
            col = f.lerp3(loam, sod, 0.25 + 0.75 * t)
        else:
            d_t = wp.clamp((lip - 0.12 - y) / 2.8)
            strata = 0.5 + 0.5 * sin(z * 5.2 + x * 0.45)
            col = f.lerp3(loam, deep, d_t * 0.78)
            col = f.lerp3(col, f.hex_rgb("473626"), 0.18 * strata * (1.0 - d_t))
        return (col[0], col[1], col[2], 1.0)

    divide = rc.RC_BG_DEPTHS.index(46.)
    wf.build_terrain_mesh(bg["Earth"], xs_bg, rc.RC_BG_DEPTHS[:divide+1], rc.mountain_terrain_z, earth_bg_col)
    wf.build_terrain_mesh(bg["Range"], list(range(89,162)) + xs_bg + list(range(305, 390)), rc.RC_BG_DEPTHS[divide:],
                          lambda x,y: wp.lerp(rc.mountain_terrain_z(max(x,162.),y), rc.horizon_z(x,y),
                                              wp.smoothstep(46.,55.,y)) if x<196. else rc.mountain_terrain_z(x,y),
                          lambda x, y, z: (1., 1., 1., 1.))
    # A separate high sky keeps the lowland painted treetops below the horizon.
    far = bg["Range"]
    sky = [far.add_vert((x,150.,z)) for x,z in [(55.,6.),(410.,6.),(410.,116.),(55.,116.)]]
    far.add_face(sky,[(0.,0.)]*4,[(1.,1.,1.,1.)]*4,[(0.,-1.,0.)]*4)
    nx, ny = len(xs_fg), len(wp.FG_DEPTHS)
    grid_fg = []
    for x in xs_fg:
        row = []
        for y in wp.FG_DEPTHS:
            z = rc.mountain_terrain_z(x, y)
            oy = rc.foreground_y(x, y)
            idx = fg["Earth"].add_vert((x, oy, z))
            row.append((idx, x, oy, z, earth_fg_col(x, y, z)))
        grid_fg.append(row)
    vnorms = [[Vector((0, 0, 1)) for _ in range(ny)] for _ in range(nx)]
    for ix in range(nx):
        for iy in range(ny):
            xm = grid_fg[max(0, ix - 1)][iy]
            xp = grid_fg[min(nx - 1, ix + 1)][iy]
            ym = grid_fg[ix][max(0, iy - 1)]
            yp = grid_fg[ix][min(ny - 1, iy + 1)]
            n = (Vector(xp[1:4]) - Vector(xm[1:4])).cross(Vector(yp[1:4]) - Vector(ym[1:4]))
            vnorms[ix][iy] = n.normalized() if n.length > 1e-6 else Vector((0, 0, 1))
    for ix in range(nx - 1):
        for iy in range(ny - 1):
            p00, p10 = grid_fg[ix][iy], grid_fg[ix + 1][iy]
            p11, p01 = grid_fg[ix + 1][iy + 1], grid_fg[ix][iy + 1]
            fg["Earth"].add_face(
                [p00[0], p10[0], p11[0], p01[0]],
                [(p00[1] * 0.25, p00[2] * 0.25), (p10[1] * 0.25, p10[2] * 0.25),
                 (p11[1] * 0.25, p11[2] * 0.25), (p01[1] * 0.25, p01[2] * 0.25)],
                [p00[4], p10[4], p11[4], p01[4]],
                [vnorms[ix][iy], vnorms[ix + 1][iy], vnorms[ix + 1][iy + 1], vnorms[ix][iy + 1]],
            )

    root_spring.dress(bg, bg_footprints)

    # 2. WEATHERED MOSSY GRANITE BOULDERS (Road Accents & Stepping Stones!)
    for _bid, x0, x1, zt, yf, yb, st in rc.PLAY_BOULDERS:
        wet = st == "wet_granite"
        tint = (0.29, 0.29, 0.27) if wet else (0.33, 0.31, 0.28)
        add_root_boulder(bg["Stone"], x0, x1, zt, yf, yb, rng, bg_footprints, tint=tint, wet=wet)
        for side in (-1.0, 1.0):
            rx = (x0 - 0.30) if side < 0 else (x1 + 0.30)
            ry = u(0.55, 1.15)
            rz = rc.mountain_terrain_z(rx, ry)
            wf.add_granite(bg["Stone"], Vector((rx, ry, rz - 0.04)),
                           Vector((u(0.32, 0.56), u(0.26, 0.44), u(0.22, 0.36))),
                           (0.05, u(-0.2, 0.2), u(-0.4, 0.4)), rng, bg_footprints, 1, tint, wet=wet)
            wf.add_fern_tuft(bg["Fern"], Vector((rx + side * 0.22, ry - 0.15, rz - 0.04)), u(0.42, 0.74), rng)

    # 3. BOTANY-FIRST HERO TREES & CLEAN WOODLAND OAKS (ZERO low vines on side trees!)
    oak_bot.build_stately_woodland_oak(
        bg, 174.50, 3.10, rc.mountain_terrain_z, height=20.2, trunk_r=0.84, lean_x=1.20,
        rng=rng, footprints=bg_footprints, out_curves=None, crown_scale=3.6,
        limbs=[
            {"t": 0.44, "side": 1.0, "dx": 6.8, "dz": 3.4, "y_target": 2.9,
             "r_ratio": 0.50, "r_end": 0.12, "start_pitch": 0.48, "sub_branches": 2, "walkable": False},
            {"t": 0.36, "side": -1.0, "dx": 5.8, "dz": 2.8, "y_target": 3.3,
             "r_ratio": 0.46, "r_end": 0.10, "start_pitch": 0.48, "sub_branches": 2, "walkable": False},
        ],
    )

    oak_bot.build_stately_woodland_oak(
        bg, rc.FIRST_TREE_X, 2.05, rc.mountain_terrain_z, height=19.6, trunk_r=0.90, lean_x=1.15,
        rng=rng, footprints=bg_footprints, out_curves=extracted_curves, crown_scale=3.6,
        limbs=[
            {"id": "FirstOak_WestLimb", "t": 0.205, "side": -1.0, "dx": 6.4, "dz": 2.20,
             "y_target": 0.32, "r_ratio": 0.54, "r_end": 0.14, "start_pitch": 0.22,
             "arch_elbow": -0.42, "end_lift": 0.70, "sub_branches": 3, "walkable": True, "crown_scale": 1.02,
             "walk_min_t": 0.10, "walk_max_t": 0.76},
            {"id": "FirstOak_EastLimb", "t": 0.392, "side": 1.0, "dx": 6.6, "dz": 2.65,
             "y_target": 0.34, "r_ratio": 0.56, "r_end": 0.15, "start_pitch": 0.40,
             "arch_elbow": -0.18, "end_lift": 0.62, "sub_branches": 3, "walkable": True, "crown_scale": .87,
             "walk_min_t": 0.10, "walk_max_t": 0.78},
            {"t": 0.599, "side": -1.0, "dx": 6.0, "dz": 3.4, "y_target": 2.8,
             "r_ratio": 0.48, "r_end": 0.11, "start_pitch": 0.54, "sub_branches": 2, "walkable": False},
            {"t": 0.693, "side": 1.0, "dx": 5.4, "dz": 3.2, "y_target": 3.0,
             "r_ratio": 0.44, "r_end": 0.10, "start_pitch": 0.54, "sub_branches": 2, "walkable": False},
        ],
    )

    root_canopy.grow(bg, fg, bg_footprints, extracted_curves)
    root_upper_grove.build(bg, bg_footprints, extracted_curves)

    # Smaller oak beyond the climbing vine, beside the root arch.
    sapling_start = {k:len(bg[k].verts) for k in ("Oak","Crown")}
    oak_bot.build_stately_woodland_oak(
        bg, rc.RIGHT_OAK_A_X, 2.25, rc.mountain_terrain_z, height=11.8, trunk_r=0.80, lean_x=-0.85,
        rng=rng, footprints=bg_footprints, out_curves=extracted_curves, crown_scale=2.0,
        limbs=[
            {"id": "RightOakA_WestLow", "t": 0.360, "side": -1.0, "dx": 5.6, "dz": 1.95,
             "y_target": 0.32, "r_ratio": 0.52, "r_end": 0.13, "start_pitch": 0.24,
             "arch_elbow": -0.34, "end_lift": 0.60, "sub_branches": 2, "walkable": True,
             "walk_min_t": 0.10, "walk_max_t": 0.76},
            {"id": "RightOakA_EastMid", "t": 0.633, "side": 1.0, "dx": 5.8, "dz": 2.10,
             "y_target": 0.36, "r_ratio": 0.52, "r_end": 0.13, "start_pitch": 0.34,
             "arch_elbow": -0.18, "end_lift": 0.54, "sub_branches": 2, "walkable": True,
             "walk_min_t": 0.10, "walk_max_t": 0.78},
            {"t": 0.72, "side": -1.0, "dx": 4.0, "dz": 1.7, "y_target": 2.6,
             "r_ratio": 0.42, "r_end": 0.10, "start_pitch": 0.42, "sub_branches": 1, "walkable": False},
            {"t": 0.78, "side": 1.0, "dx": 4.0, "dz": 1.7, "y_target": 2.8,
             "r_ratio": 0.42, "r_end": 0.10, "start_pitch": 0.42, "sub_branches": 1, "walkable": False},
        ],
    )

    # This crown grows east into the clearing. Keep its western tips below
    # the entry to the ivy, without disturbing either lower playable branch.
    for key,start in sapling_start.items():
        vertices = bg[key].verts
        for i in range(start,len(vertices)):
            x,y,z = vertices[i]
            w = wp.smoothstep(13.12,17.7,z)
            vertices[i] = (x+w*(2.65+.39*(221.5-x)),y,z-w*1.34)

    oak_bot.build_stately_woodland_oak(
        bg, rc.GLADE_OAK_X, 3.60, rc.mountain_terrain_z, height=17.5, trunk_r=0.90, lean_x=0.75,
        rng=rng, footprints=bg_footprints, out_curves=None, crown_scale=3.6,
        limbs=[
            {"t": 0.46, "side": -1.0, "dx": 6.8, "dz": 3.4, "y_target": 3.6,
             "r_ratio": 0.52, "r_end": 0.13, "start_pitch": 0.46, "sub_branches": 3, "walkable": False},
            {"t": 0.50, "side": 1.0, "dx": 7.0, "dz": 3.5, "y_target": 3.8,
             "r_ratio": 0.52, "r_end": 0.13, "start_pitch": 0.48, "sub_branches": 3, "walkable": False},
        ],
    )

    # Pure normal climbable RightOakB (NO vine!)
    oak_bot.build_stately_woodland_oak(
        bg, rc.RIGHT_OAK_B_X, 2.15, rc.mountain_terrain_z, height=18.0, trunk_r=0.86, lean_x=-0.90,
        rng=rng, footprints=bg_footprints, out_curves=extracted_curves, crown_scale=3.4,
        limbs=[
            {"id": "RightOakB_WestLow", "t": 0.245, "side": -1.0, "dx": 5.6, "dz": 2.05,
             "y_target": 0.32, "r_ratio": 0.52, "r_end": 0.13, "start_pitch": 0.24,
             "arch_elbow": -0.34, "end_lift": 0.62, "sub_branches": 3, "walkable": True,
             "walk_min_t": 0.10, "walk_max_t": 0.76},
            {"id": "RightOakB_EastMid", "t": 0.461, "side": 1.0, "dx": 6.2, "dz": 2.45,
             "y_target": 0.36, "r_ratio": 0.52, "r_end": 0.13, "start_pitch": 0.38,
             "arch_elbow": -0.18, "end_lift": 0.60, "sub_branches": 3, "walkable": True,
             "walk_min_t": 0.10, "walk_max_t": 0.78},
            {"t": 0.58, "side": -1.0, "dx": 5.2, "dz": 3.0, "y_target": 2.8,
             "r_ratio": 0.46, "r_end": 0.11, "start_pitch": 0.54, "sub_branches": 2, "walkable": False},
            {"t": 0.64, "side": 1.0, "dx": 5.4, "dz": 3.1, "y_target": 3.0,
             "r_ratio": 0.46, "r_end": 0.11, "start_pitch": 0.54, "sub_branches": 2, "walkable": False},
        ],
    )

    build_woodland_root_arch(bg, rng, bg_footprints)
    root_canopy.woodland(bg, extracted_curves)
    build_trailside_outcrops(bg, rng, bg_footprints)

    # Separate RNG streams so that editing the hills does not change the woods.
    rng = random.Random(9281)
    u = rng.uniform
    dress_continuous_mountain(bg, fg, rng, bg_footprints, extracted_curves)
    for v_spec in rc.CLIMB_VINES:
        build_living_vine(bg, v_spec, rng)

    # 5. SECOND, SMALLER HOLLOW ANCIENT TREE LANDMARK (x = 278.5 m — Exterior Only!)
    build_hollow_ancient_tree(bg, rng, bg_footprints)

    rng = random.Random(71644)
    u = rng.uniform
    # 6. RICH, DEEP, MULTI-LAYERED MID-ROAD WOODLAND FOREST (Y = 3.5 -> 19.5 m — FULL VALLEY DEPTH PRESERVED!)
    mid_trees = [
        (165.5,  6.8, 16.5, 0.34, -0.8, True),
        (169.8, 11.2, 17.8, 0.44,  1.1, False),
        (178.5, 13.5, 18.2, 0.30, -0.7, True),
        (182.8,  9.5, 16.8, 0.28,  0.9, True),
        (190.6, 11.4,  9.3, 0.34, -1.5, False),
        (197.5, 10.8,  6.1, 0.28,  1.0, False),
        (209.7,  9.4,  6.5, 0.24,   .8, False),
        (212.3,  6.7,  4.1, 0.17, -0.7, True),
        (229.6,  5.8, 15.4, 0.42,  0.9, False),
        (234.4,  9.4, 15.8, 0.30, -0.8, True),
        (241.5, 12.6, 16.8, 0.36,  1.0, False),
        (245.2,  7.4, 15.2, 0.32, -0.9, True),
        (249.6,  5.6, 15.6, 0.42,  1.0, False),
        (262.8,  6.2, 16.2, 0.44, -0.9, False),
        (267.0, 10.4, 16.4, 0.30,  0.8, True),
        (272.2,  5.8, 15.8, 0.42, -1.0, False),
        (284.8,  6.2, 17.4, 0.54,  1.4, False),
        (289.8, 10.2, 17.2, 0.32, -0.9, True),
        (294.8,  7.0, 18.4, 0.58, -1.1, False),
        (300.5,  8.8, 17.8, 0.52,  0.9, False),
    ]
    for tx, ty, th, tr, tl, pale in mid_trees:
        tz = rc.mountain_terrain_z(tx, ty)
        grow_root_tree(bg, tx, ty, tz, th, tr, tl, u(-0.4, 0.4), rng, bg_footprints, pale=pale, close=True)

    # Deep layered valley woodland (Y = 7.5..19.5 m) creating rich sunlit forest depth in front of the distant mountain!
    for _ in range(96):
        tx = u(163.0, 303.0)
        ty = u(7.5, 19.6)
        if 185.0 <= tx <= 225.0:
            continue  # Preserve a band of light behind the low bough and climbing vine.
        if ty > rc.mountain_toe_y(tx) - 0.6:
            continue  # Keep all valley trees firmly on the gentle forest floor & foothills (zero steep cliff dowels!)
        tz = rc.mountain_terrain_z(tx, ty)
        th = u(12.5, 19.5)
        if 210.0 <= tx <= 232.0:
            th = min(th, 13.0)
        grow_root_tree(bg, tx, ty, tz, th, th * u(0.018, 0.032), u(-1.8, 1.8), u(-0.6, 0.6),
                       rng, bg_footprints, pale=rng.random() < 0.46, close=False)

    # A bank of younger trees closes the gap between the roots and the far
    # hills. Their crowns sit below the branch leading to the first vine.
    grove_rng = random.Random(1718)
    for x,y,h in [(198.,9.1,6.4),(205.6,8.1,6.5),
                  (225.3,8.6,6.8),
                  (230.2,18.,9.1),(235.,16.6,6.2),(243.,18.,7.6)]:
        grow_root_tree(bg,x,y,rc.mountain_terrain_z(x,y),h,h*.037,.9,.4,
                       grove_rng,bg_footprints,pale=True,close=False)

    # 7. WOODLAND DECORATION: MOSSY FALLEN LOGS, SHRUBS, FERNS, GRASS, FALLEN LEAVES & EXPANDED WHITEFLOWERS!
    for lx0, ly0, span, dy_s, r_log in [
        (166.4, 4.1, 5.2, -0.18, 0.30),
        (231.2, 2.1, 5.4,  0.04, 0.30),
        (261.2, 2.2, 4.6, -0.06, 0.28),
        (286.5, 3.6, 5.0,  0.16, 0.30),
    ]:
        lpts = []
        for i in range(11):
            t = i / 10.0
            px = lx0 + span * t
            py = ly0 + dy_s * span * t + 0.12 * sin(t * 5.0)
            lpts.append(Vector((px, py, rc.mountain_terrain_z(px, py) + r_log * (0.72 - 0.35 * t))))
        f.add_organic_tube(bg["Oak"], lpts, [r_log * (1.0 - 0.04 * i) for i in range(11)],
                           8, f.hex_rgb("604835"), 0.44, 0.94, rng, ridge_amp=0.10)
        for idx_m in (2, 5, 8):
            f.add_storybook_shrub(bg["Hazel"], lpts[idx_m] + Vector((0, 0, r_log * 0.65)),
                                  0.42, 0.30, 0.18, f.hex_rgb("688639"), rng, lobes=2)

    for _ in range(220):
        sx = u(163.0, 302.0)
        sy = u(1.85, 18.4)
        if root_spring.in_pool(sx, sy):
            continue
        if 164.0 <= sx <= 185.0 and sy < 6.0 and rng.random() < 0.72:
            continue
        if abs(sx - rc.HOLLOW_TREE_X) < 2.6 and sy < 4.2:
            continue
        sz = rc.mountain_terrain_z(sx, sy)
        if 193.6 < sx < 232.5 and sz > 11.:
            # Keep the handholds and the cast shadow on the rock uncovered.
            sy = 3.4+.135*(sy-8.)
            sz = rc.mountain_terrain_z(sx,sy)
        k = u(0.38, 1.18)
        steep_sink = -0.26 * k if sy > rc.mountain_toe_y(sx) else 0.14 * k
        f.add_storybook_shrub(bg["Hazel"], (sx, sy, sz + steep_sink), k, k * 0.78, k * u(0.46, 0.82),
                              f.hex_rgb(rng.choice(["657d3d", "526a35", "7d9248"])), rng, lobes=2)

    for _ in range(165):
        fx = u(162.5, 303.0)
        fy = u(0.88, 7.6)
        if root_spring.in_pool(fx, fy):
            continue
        if 165.0 <= fx <= 183.0 and fy < 3.6 and rng.random() < 0.68:
            continue
        if abs(fx - rc.HOLLOW_TREE_X) < 1.8 and fy < 3.6:
            continue
        wf.add_fern_tuft(bg["Fern"], Vector((fx, fy, rc.mountain_terrain_z(fx, fy) - 0.04)), u(0.50, 1.12), rng)
    for _ in range(115):
        fx = u(162.5, 303.0)
        lip = rc.near_lip_y(fx)
        fy = u(lip - 0.24, -0.46)
        wf.add_fern_tuft(fg["Fern"], Vector((fx, rc.foreground_y(fx, fy), rc.mountain_terrain_z(fx, fy) - 0.05)),
                         u(0.52, 0.96), rng, lean_bias=0.25)

    for _ in range(230):
        cx = u(162.1, 211.0)
        cy = u(0.84, 6.6)
        if rng.random() > anemone_density(cx, cy):
            continue
        for _k in range(rng.randint(6, 11)):
            fx = wp.clamp(cx + u(-0.56, 0.56), 162.05, 212.5)
            fy = max(0.76, cy + u(-0.48, 0.48))
            if root_spring.in_pool(fx, fy):
                continue
            fz = rc.mountain_terrain_z(fx, fy) - 0.02
            wf.add_anemone_stem(bg["Flower"], Vector((fx, fy, fz)), u(0.22, 0.40), u(0.96, 1.32), rng, hero=(fy < 3.6))
    for _ in range(145):
        cx = u(162.1, 196.0)
        cy = u(6.0, 16.8)
        if rng.random() > anemone_density(cx, cy) * 1.15:
            continue
        for _k in range(rng.randint(5, 9)):
            fx = wp.clamp(cx + u(-0.76, 0.76), 162.05, 198.0)
            fy = cy + u(-0.70, 0.70)
            if root_spring.in_pool(fx, fy):
                continue
            fz = rc.mountain_terrain_z(fx, fy) - 0.02
            wf.distant_bloom(bg["Flower"], Vector((fx, fy, fz + u(0.14, 0.24))), rng)
    for _ in range(52):
        cx = u(162.2, 190.0)
        cy = u(-1.02, -0.45)
        if cy < rc.near_lip_y(cx) + 0.12:
            continue
        if rng.random() > anemone_density(cx, cy) * 1.35:
            continue
        for _k in range(rng.randint(3, 6)):
            fx = wp.clamp(cx + u(-0.36, 0.36), 162.08, 192.0)
            fy = wp.clamp(cy + u(-0.18, 0.18), rc.near_lip_y(fx) + 0.10, -0.44)
            if root_spring.in_pool(fx, fy):
                continue
            fz = rc.mountain_terrain_z(fx, fy) - 0.02
            wf.add_anemone_stem(fg["Flower"], Vector((fx, rc.foreground_y(fx, fy), fz)),
                                u(0.20, 0.30), u(0.88, 1.14), rng, hero=True)
    for _ in range(44):
        fx = u(216.0, 296.0)
        fy = u(0.95, 5.2)
        for _k in range(rng.randint(3, 5)):
            px, py = fx + u(-0.35, 0.35), max(0.82, fy + u(-0.30, 0.30))
            wf.add_anemone_stem(bg["Flower"], Vector((px, py, rc.mountain_terrain_z(px, py) - 0.02)),
                                u(0.20, 0.34), u(0.88, 1.14), rng, hero=False)

    for acc_g, y_lo, y_hi, count in [(bg["Earth"], 0.68, 12.5, 680), (fg["Earth"], -1.32, -0.38, 320)]:
        fg_mode = acc_g is fg["Earth"]
        for i_g in range(count):
            gx = u(162.4, 303.2)
            gy = u(y_lo, y_hi)
            if not fg_mode and root_spring.in_pool(gx, gy):
                continue
            if fg_mode and gy < rc.near_lip_y(gx) - 0.12:
                continue
            for _b in range(4):
                bx, by = gx + u(-0.36, 0.36), gy + u(-0.26, 0.26)
                if fg_mode:
                    by = min(by, -0.40)
                bz = rc.mountain_terrain_z(bx, by) - 0.04
                bh = u(0.14, 0.40)
                a = u(0, tau)
                bw = u(0.018, 0.042)
                dx, dy = cos(a) * bw, sin(a) * bw
                c_lo = (0.08, 0.14, 0.06, 0.65)
                c_hi = rng.choice([(0.34, 0.44, 0.15, 0.95), (0.46, 0.48, 0.20, 1.0), (0.24, 0.36, 0.11, 0.90)])
                oy = rc.foreground_y(bx, by) if fg_mode else by
                lv = acc_g.add_vert((bx - dx, oy - dy, bz))
                rv = acc_g.add_vert((bx + dx, oy + dy, bz))
                tv = acc_g.add_vert((bx + dy * bh * 12.0, oy - dx * bh * 12.0, bz + bh * u(0.55, 1.05)))
                acc_g.add_face([lv, rv, tv], [(0, 0)] * 3, [c_lo, c_lo, c_hi], [(0, -0.25, 0.96)] * 3)
            if not fg_mode and i_g % 4 == 0 and gx > 186.0 and gy < 5.5:
                for _lf in range(rng.randint(3, 6)):
                    ox, oy = gx + u(-0.45, 0.45), gy + u(-0.32, 0.32)
                    a = u(0, tau)
                    d, w = Vector((cos(a), sin(a), 0.0)), Vector((-sin(a), cos(a), 0.0))
                    rgb = f.hex_rgb(rng.choice(["926230", "854c20", "523924", "6c512b", "96733b"]))
                    r_lf = u(0.055, 0.12)
                    ids = []
                    for lx, ly, rise in [(-1, 0, 0.02), (0.2, -0.5, 0.035), (1, 0, 0.06), (0.05, 0.46, 0.025)]:
                        q = Vector((ox, oy, 0.0)) + (d * lx + w * ly) * r_lf
                        q.z = rc.mountain_terrain_z(q.x, q.y) + rise
                        ids.append(acc_g.add_vert(q))
                    acc_g.add_face(ids, [(0, 0)] * 4, [(*rgb, 1.0)] * 4)

    def add_snaking_root_web(cx, span_x, rad0, n_strands):
        for s_idx in range(n_strands):
            side = -1.0 if s_idx % 2 == 0 else 1.0
            pts, rads = [], []
            length = span_x * u(0.68, 1.12)
            phase = u(0, tau)
            drop = u(0.45, 0.95)
            for i in range(13):
                t = i / 12.0
                px = wp.clamp(cx + side * length * t, rc.ROOT_START_M + 0.2, rc.ROOT_END_M - 0.2)
                lip_h = rc.near_lip_y(px)
                py = wp.lerp(-0.46, lip_h - 0.18, sin(t * pi * 0.78)) - 0.14 * sin(t * pi * 2.2 + phase)
                surf_z = rc.mountain_terrain_z(px, py)
                arch = 0.20 * sin(t * pi) * (1.0 - 0.5 * t) + 0.08 * sin(t * 9.0 + phase)
                pz = surf_z + arch - drop * (t ** 1.9) * 0.35
                pts.append(Vector((px, rc.foreground_y(px, py), pz)))
                rads.append(max(0.025, rad0 * (1.08 - 0.86 * t) * (0.85 + 0.25 * sin(t * 8.0))))
            f.add_organic_tube(fg["Oak"], pts, rads, 7, f.hex_rgb("594230"), 0.45, 0.95, rng, ridge_amp=0.11)
            pm = pts[5]
            sub_pts = []
            for j in range(7):
                u2 = j / 6.0
                sx = wp.clamp(pm.x + side * length * 0.36 * u2, rc.ROOT_START_M + 0.2, rc.ROOT_END_M - 0.2)
                sy = pm.y - 0.20 * sin(u2 * pi * 0.8)
                sz = rc.mountain_terrain_z(sx, sy) + 0.06 * sin(u2 * pi) - 0.36 * (u2 ** 1.4)
                sub_pts.append(Vector((sx, sy, sz)))
            f.add_organic_tube(fg["Oak"], sub_pts, [max(0.018, rad0 * 0.42 * (1.0 - 0.8 * j / 6.0)) for j in range(7)],
                               5, f.hex_rgb("4f3b2c"), 0.45, 0.95, rng, ridge_amp=0.09)

    for rx, span, rad, ns in [
        (168.5, 2.8, 0.18, 2), (178.0, 2.6, 0.17, 2), (187.5, 3.2, 0.21, 3),
        (197.5, 3.4, 0.24, 3), (211.0, 3.4, 0.24, 3), (221.5, 3.0, 0.20, 3),
        (235.5, 2.6, 0.17, 2), (247.0, 2.8, 0.18, 2), (256.8, 3.1, 0.20, 3),
        (268.5, 2.6, 0.18, 2), (278.5, 3.4, 0.23, 3), (292.0, 2.8, 0.18, 2),
    ]:
        add_snaking_root_web(rx, span, rad, ns)

    for bx in (172.0, 185.5, 204.5, 224.0, 241.0, 261.0, 276.0, 290.5):
        lip = rc.near_lip_y(bx)
        py = lip - u(0.28, 0.55)
        pz = rc.mountain_terrain_z(bx, py)
        wf.add_granite(fg["Earth"], Vector((bx, rc.foreground_y(bx, py) + 0.25, pz)),
                       Vector((u(0.55, 0.95), u(0.42, 0.65), u(0.45, 0.72))),
                       (0.12, u(-0.35, 0.35), u(-0.4, 0.4)), rng, fg_footprints, 2, f.hex_rgb("4c3f34"))

    # Avoid repeated bare, sawn-looking ground along the undercut.
    for x in [196.,197.6,202.,205.,209.,215.5,224.,228.,231.,246.,277.,281.]:
        for j in range(4):
            xx = x + u(-.89,.89)
            y = rc.near_lip_y(xx)+u(.02,.19)
            z = rc.mountain_terrain_z(xx,y)-.076
            k = u(.20,.47)
            f.add_storybook_shrub(fg["Hazel"],(xx,y,z),k,k*.69,k*.51,
                                  f.hex_rgb(rng.choice(["49632e","3f5c30","6a803c"])),rng,lobes=2)

    # White anemones favour the damp lower shoulders of the roots.
    for cx,cy,radius,num in [(197.,1.48,1.12,24),(199.9,1.,.84,15),(204.4,.78,.50,10),
                             (206.9,.83,.71,16),(208.4,1.41,.55,8),(216.2,2.1,.85,13)]:
        for _ in range(num):
            x,y = cx + u(-radius,radius),cy+u(-.36,.36)
            z = rc.mountain_terrain_z(x,y)
            wf.add_anemone_stem(bg["Flower"],Vector((x,y,z-.035)),u(.18,.37),u(.95,1.23),rng,hero=True)

    # 8. BAKE CONTACT AO ONTO TERRAIN LAYERS
    wf.bake_contact_ao(bg["Earth"], bg_footprints)
    wf.bake_contact_ao(fg["Earth"], fg_footprints)

    # 9. Export spatial chunks, editable Blender scene and traversal data.
    obj_bg = wf.chunk_parts(bg, col_bg, "RootBG")
    obj_fg = wf.chunk_parts(fg, col_fg, "RootFG")

    f.export_objects(obj_bg, OUT_GLB / "uproot_bg.glb")
    f.export_objects(obj_fg, OUT_GLB / "uproot_fg.glb")
    rc.export_uproot_json(OUT_GLB / "uproot.json", extracted_curves)

    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "art/uproot.blend"), compress=True)
    bg_polys = sum(len(o.data.polygons) for o in obj_bg)
    fg_polys = sum(len(o.data.polygons) for o in obj_fg)
    print(f"REAL_MOUNTAIN_OK bg_chunks={len(obj_bg)}({bg_polys}p) fg_chunks={len(obj_fg)}({fg_polys}p) curves={len(extracted_curves)}")
    for c in extracted_curves:
        p0, p1 = c["points"][0], c["points"][-1]
        print(f"  EXTRACTED {c['id']:24s} ({c['kind']:6s}) n={len(c['points']):2d} x={p0[0]:.1f}->{p1[0]:.1f} z={p0[1]:.2f}->{p1[1]:.2f}")


if __name__ == "__main__":
    build_scene()
