"""Blender 5.2 Full Art Scene Builder for Old Post Bridge East Abutment -> Whiteflower Pass.
Run:
  & 'D:\\Install\\blender\\blender.exe' -b --factory-startup --python-exit-code 17 -P tools/whiteflower_pass.py

Produces:
  - art/whiteflower_pass.blend (editable Blender 5.2 scene with named collections)
  - godot_project/valley/grove/whiteflower_pass_bg.glb (Layer 1: Y >= -0.35m, spatially chunked)
  - godot_project/valley/grove/whiteflower_pass_fg.glb (Layer 2: Y <= -0.35m, spatially chunked)

Photography references implemented:
  - ref02/ref03 (Hisley Bridge, Derek Harper): 1:3.2 stone abutment burial into mossy boulders & footpath
  - ref01 (Hisley Bridge roadway, Paul Dickson): scattered cobbles fading into woodland humus
  - ref06/ref07 (Sanzzu / Marathon): sloped backlit Anemone nemorosa drifts with dark leaf-litter & log breaks
  - ref13/ref12 (Malc McDonald / Graham Horn): cool shadowed framing trunks + diagonal morning canopy sunbeam
  - ref10/ref09/ref05 (Peter Barr / Louise Price / David Ayres): undercut rooted stream bank & mossy Wistman oaks
"""
import json
import math
from bisect import bisect_right
from functools import lru_cache
from math import cos, exp, pi, sin, sqrt, tau
from pathlib import Path
import random
import sys

import bpy
import bmesh
from mathutils import Euler, Vector, kdtree

sys.path.insert(0, str(Path(__file__).resolve().parent))
import dawn_midground_forest as f
import whiteflower_profile as wp
import ancient_oak_botany as oak_bot

ROOT = f.ROOT
OUT_GLB = ROOT / "godot_project/valley/grove"
OUT_GLB.mkdir(parents=True, exist_ok=True)
CUT_MASK_WIDTH = 512


class InteractRegistry:
    """Tracks play-plane cuttable 3D flora tufts and solid interactive props for Godot."""

    def __init__(self):
        self.buckets = {}
        self.tufts = []   # list of dicts indexed by slot_id - 1
        self.props = []   # list of solid play-plane prop descriptors
        self.east_limb_curves = []

    def reset(self):
        self.buckets.clear()
        self.tufts.clear()
        self.props.clear()
        self.east_limb_curves.clear()

    def register_flora(self, x, y, z, kind, scale=1.0, hex_col="f4f2ea"):
        """Assign a UV2 cut-slot if this stem/fern sits near the playable lane."""
        if not (62.3 <= x <= 161.9 and -1.08 <= y <= 1.38):
            return 0.0
        # Keep slot count well within 511 by grouping stems into ~0.68m tufts.
        side = 0 if y < 0.0 else 1
        key = (int(math.floor((x - 62.0) / 0.68)), int(round(z * 1.1)), side, kind)
        slot = self.buckets.get(key)
        if slot is None:
            if len(self.tufts) >= CUT_MASK_WIDTH - 1:
                return 0.0
            slot = len(self.tufts) + 1
            self.buckets[key] = slot
            self.tufts.append({
                "slot": slot,
                "kind": kind,
                "x_sum": x,
                "y_sum": y,
                "z_sum": z,
                "x_min": x,
                "x_max": x,
                "count": 1,
                "scale": scale,
                "col": hex_col,
                "fg": y < 0.0,
            })
        else:
            t = self.tufts[slot - 1]
            t["x_sum"] += x
            t["y_sum"] += y
            t["z_sum"] += z
            t["x_min"] = min(t["x_min"], x)
            t["x_max"] = max(t["x_max"], x)
            t["count"] += 1
            t["scale"] = max(t["scale"], scale)
        return (slot + 0.5) / float(CUT_MASK_WIDTH)

    def add_prop(self, name, material, x_m, z_base_m, half_w_m, height_m,
                 solid_face=True, wobble=True, y_m=0.40, style="prop"):
        self.props.append({
            "id": name,
            "material": material,
            "x": round(x_m * 100.0, 1),
            "y": round(-z_base_m * 100.0, 1),
            "half_w": round(half_w_m * 100.0, 1),
            "height": round(height_m * 100.0, 1),
            "solid_face": solid_face,
            "wobble": wobble,
            "depth_m": round(y_m, 2),
            "style": style,
        })

    def export_json(self, path):
        tufts_out = []
        for t in self.tufts:
            cnt = max(1, t["count"])
            cx = t["x_sum"] / cnt
            cz = t["z_sum"] / cnt
            rad = max(0.28, 0.5 * (t["x_max"] - t["x_min"]) + 0.22)
            tufts_out.append({
                "slot": t["slot"],
                "kind": t["kind"],
                "x": round(cx * 100.0, 1),
                "y": round(-cz * 100.0, 1),
                "r": round(rad * 100.0, 1),
                "count": cnt,
                "col": t["col"],
                "fg": t["fg"],
            })
        payload = {
            "cut_mask_width": CUT_MASK_WIDTH,
            "tufts": tufts_out,
            "props": self.props,
            "east_ledges": [
                {"x0": round(l[0] * 100.0, 1), "x1": round(l[1] * 100.0, 1),
                 "y": round(-l[2] * 100.0, 1), "material": mat}
                for l, mat in zip(wp.EAST_LEDGES, ("stone", "wood", "wood", "stone"))
            ],
            "east_limb_curves": [
                {
                    "id": c["id"],
                    "material": c["material"],
                    "points": [[round(px * 100.0, 1), round(-pz * 100.0, 1)] for px, pz in c["points"]],
                }
                for c in self.east_limb_curves
            ],
            "shoulder_boulders": [
                {"x0": round(b[0] * 100.0, 1), "x1": round(b[1] * 100.0, 1),
                 "y": round(-b[2] * 100.0, 1), "material": "stone"}
                for b in wp.SHOULDER_BOULDERS
            ],
        }
        path.write_text(json.dumps(payload, indent=2), encoding="utf-8")
        print(f"exported {path.name} (tufts={len(tufts_out)} props={len(self.props)})", flush=True)


INTERACT = InteractRegistry()


def make_parts(suffix=""):
    specs = dict(
        Earth="terrain_forest_meadow",
        Stone="terrain_forest_meadow",
        Track="terrain_forest_meadow",
        Oak="bark_oak",
        Birch="bark_birch_mid",
        Crown="foliage_cluster_oak",
        Hazel="foliage_cluster_shrub",
        Fern="foliage_cluster_shrub",
        Flower="terrain_forest_meadow",
    )
    out = {}
    for k, tex in specs.items():
        mat = f.make_preview_material(k + suffix, tex + ".png", alpha_clip=k in ("Crown", "Hazel", "Fern"))
        out[k] = f.MeshAccumulator(k, mat)
    return out


# ---------------------------------------------------------------------------
# Ecological Masks (Sun-shaft, Wolf Trail Scar, Flower Drift Density)
# ---------------------------------------------------------------------------
def wolf_fresh_y(x):
    """Y position (m) of the fresh wolf trail carving from bridge exit -> rock shoulder -> sunlit flower sea -> root hollow."""
    if x < 74.0:
        return 0.18 + 0.22 * sin((x - 63.0) * 0.4)
    if x < 86.0:
        return wp.lerp(0.22, 0.72, wp.smoothstep(74.0, 86.0, x))
    # Curves visibly up across the sunlit whiteflower amphitheater slope (y = 0.85..2.85 m) so side-view reads the dark scar!
    if x < 101.5:
        return 0.85 + 2.05 * sin(wp.clamp((x - 86.0) / 15.5) * pi)
    if x > 111.5:
        # Paws cut through the light above the path, then sink into the damp
        # lower of the two routes passing under the split oak.
        return (1.45 + 3.32 * exp(-((x - 129.5) / 5.5) ** 2)
                - 1.04 * wp.smoothstep(133.0, 142.0, x) + 0.14 * sin((x - 111.5) * 0.86))
    return wp.lerp(0.85, 1.45, wp.smoothstep(101.5, 111.5, x))


def wolf_scar_weight(x, y):
    """1.0 right on the fresh wolf trail cutting across the whiteflower slope (x=86.2..101.5 m), plus faint path prints."""
    wy = wolf_fresh_y(x)
    d = abs(y - wy)
    if 86.0 <= x <= 101.8:
        return (1.0 - wp.smoothstep(0.32, 0.92, d)) * wp.smoothstep(86.0, 87.6, x) * (1.0 - wp.smoothstep(99.8, 101.8, x))
    if 65.0 <= x <= 111.5:
        return 0.45 * (1.0 - wp.smoothstep(0.18, 0.50, d))
    if x > 111.5:
        across = exp(-((x - 129.5) / 6.5) ** 2)
        return (0.27 + .73 * across) * (1.0 - wp.smoothstep(.29, .68 + .53 * across, d))
    return 0.0


def wolf_old_track_weight(x, y):
    """Older, fainter wolf paw-prints in Stage 1 wet hollow veering toward the loose-barked mossy root shelf (x=70..73.5 m)."""
    if not (69.0 <= x <= 74.0):
        return 0.0
    t = wp.clamp((x - 69.2) / 4.2)
    oy = wp.lerp(0.35, 1.55, t)
    d = abs(y - oy)
    return (1.0 - wp.smoothstep(0.15, 0.45, d)) * wp.smoothstep(69.0, 70.0, x) * (1.0 - wp.smoothstep(73.0, 74.0, x))


def sun_glade_weight(x, y):
    """Matches riverwood.gdshader's diagonal morning sunbeams (East Abutment tease + Stage 2 & expanded Eastern Whiteflower glade)."""
    tease = exp(-((x - 64.6 - 0.14 * y) / 2.4) ** 2) * wp.smoothstep(0.4, 1.5, y) * (1.0 - wp.smoothstep(4.8, 8.5, y))
    main = exp(-((x - 93.4 - 0.18 * y) / 8.8) ** 2) * (1.0 - wp.smoothstep(13.5, 22.0, y))
    east = exp(-((x - 129.0 - .15 * y) / 8.1) ** 2) * (1.0 - wp.smoothstep(13.5, 24.0, y))
    apron = exp(-((x - 157.5 - .14 * y) / 9.2) ** 2) * (1.0 - wp.smoothstep(15.0, 25.0, y))
    return wp.clamp(tease * 0.92 + main * 1.05 + .98 * east + .96 * apron, 0.0, 1.0)


def anemone_density(x, y):
    """Natural woodland anemone distribution (ref06/ref07):
    - Tease cluster on East Abutment shoulder (x=62.8..66.9 m, visible from Bridge middle!)
    - Quiet sparse hints in Stage 1 damp hollow & rock shoulder (builds anticipation!)
    - Lush rolling drifts across Stage 2 amphitheater (x=83.8..108.5 m), avoiding compacted road center & deep rock faces!
    """
    # Keep compacted road center strictly clear of flowers so walkable tread reads unmistakably
    if -0.32 <= y <= 0.74:
        return 0.0
    # Clear upright blooms right inside the fresh wolf scar so dark earth + crushed stems cut sharply through the white drift!
    if 86.5 <= x <= 101.0 and wolf_scar_weight(x, y) > 0.42:
        return 0.0
    # Keep rock shoulder bedrock clear
    if 75.0 <= x <= 81.2 and 0.6 <= y <= 4.6:
        return 0.04
    # Bridge-east backlit teaser cluster!
    tease = exp(-((x - 64.7) / 1.9) ** 2) * exp(-((y - 2.3) / 1.7) ** 2) * 0.96
    # Stage 1 sparse damp stray blooms
    stage1 = 0.07 * wp.smoothstep(66.5, 69.0, x) * (1.0 - wp.smoothstep(74.0, 76.0, x)) * exp(-((y - 2.4) / 2.0) ** 2)
    # Stage 2 grand amphitheater drifts (distinct organic ribbons with dark-green moss & humus gaps, ref06/07!)
    patch = 0.46 + 0.54 * sin(x * 0.48 + y * 0.42) * cos(x * 0.29 - y * 0.57)
    patch = wp.smoothstep(0.28, 0.84, patch)
    s2_x = wp.smoothstep(83.6, 86.5, x) * (1.0 - wp.smoothstep(106.2, 110.5, x))
    s2_back = s2_x * wp.smoothstep(0.74, 1.35, y) * (1.0 - wp.smoothstep(12.2, 17.0, y)) * (0.18 + 0.85 * patch)
    s2_fg = s2_x * wp.smoothstep(-1.25, -0.74, y) * (1.0 - wp.smoothstep(-0.46, -0.32, y)) * (0.35 + 0.65 * patch) * 0.58
    sun_boost = 0.68 + 0.52 * sun_glade_weight(x, y)
    return wp.clamp((tease + stage1 + (s2_back + s2_fg) * sun_boost), 0.0, 1.0)


# ---------------------------------------------------------------------------
# Procedural Sculpting Helpers
# ---------------------------------------------------------------------------
def build_terrain_mesh(acc, xs, ys, z_fn, col_fn, undercut=False):
    nx, ny = len(xs), len(ys)
    grid = []
    for x in xs:
        row = []
        for y in ys:
            z = z_fn(x, y)
            ox, oy = x, y
            if undercut:
                oy = wp.foreground_y(x, y)
            idx = acc.add_vert((ox, oy, z))
            row.append((idx, ox, oy, z, col_fn(x, y, z)))
        grid.append(row)

    # Precompute smooth vertex normals
    vnorms = [[Vector((0, 0, 1)) for _ in range(ny)] for _ in range(nx)]
    for ix in range(nx):
        for iy in range(ny):
            xm = grid[max(0, ix - 1)][iy]
            xp = grid[min(nx - 1, ix + 1)][iy]
            ym = grid[ix][max(0, iy - 1)]
            yp = grid[ix][min(ny - 1, iy + 1)]
            tx = Vector(xp[1:4]) - Vector(xm[1:4])
            ty = Vector(yp[1:4]) - Vector(ym[1:4])
            n = tx.cross(ty)
            vnorms[ix][iy] = n.normalized() if n.length > 1e-6 else Vector((0, 0, 1))

    for ix in range(nx - 1):
        for iy in range(ny - 1):
            p00, p10 = grid[ix][iy], grid[ix + 1][iy]
            p11, p01 = grid[ix + 1][iy + 1], grid[ix][iy + 1]
            acc.add_face(
                [p00[0], p10[0], p11[0], p01[0]],
                [(p00[1] * 0.25, p00[2] * 0.25), (p10[1] * 0.25, p10[2] * 0.25),
                 (p11[1] * 0.25, p11[2] * 0.25), (p01[1] * 0.25, p01[2] * 0.25)],
                [p00[4], p10[4], p11[4], p01[4]],
                [vnorms[ix][iy], vnorms[ix + 1][iy], vnorms[ix + 1][iy + 1], vnorms[ix][iy + 1]],
            )


def make_rock_cores():
    out = []
    for level in (1, 2, 3):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=level, radius=1.0)
        bm.verts.index_update()
        out.append(([v.co.copy() for v in bm.verts], [tuple(v.index for v in fc.verts) for fc in bm.faces]))
        bm.free()
    return out


ROCK_CORES = make_rock_cores()


def add_granite(acc, origin, size, rot_euler, rng, footprints, subdiv=2, tint=(0.40, 0.36, 0.33), wet=False):
    planes = []
    for axis in range(3):
        for sign in (-1, 1):
            n = Vector([rng.uniform(-0.22, 0.22) for _ in range(3)])
            n[axis] = sign
            planes.append(n.normalized() / rng.uniform(0.76, 1.05))
    for _ in range(5):
        planes.append(Vector([rng.uniform(-1, 1) for _ in range(3)]).normalized() / rng.uniform(0.94, 1.25))

    rot = Euler(rot_euler).to_matrix()
    dirs, faces = ROCK_CORES[subdiv - 1]
    offset = len(acc.verts)
    shade = rng.uniform(0.80, 1.12)
    exp_p = 7 if wet else 22
    norms, cols = [], []
    for d in dirs:
        w = [max(0.0, d.dot(p)) ** exp_p for p in planes]
        dist = sum(w) ** (-1.0 / exp_p)
        n = sum((p * wi for p, wi in zip(planes, w)), Vector()).normalized()
        local = Vector((d.x * dist * size.x, d.y * dist * size.y, d.z * dist * size.z)) * rng.uniform(0.97, 1.03)
        p = origin + rot @ local
        acc.add_vert(p)
        nn = (rot @ Vector((n.x / max(0.05, size.x), n.y / max(0.05, size.y), n.z / max(0.05, size.z)))).normalized()
        norms.append(tuple(nn))
        cols.append((shade * tint[0], shade * tint[1], shade * tint[2], wp.clamp(0.5 + 0.56 * d.z)))
    for fc in faces:
        a, b, c = (Vector(acc.verts[offset + i]) for i in fc)
        flat = (b - a).cross(c - a).normalized()
        bevel = [Vector(norms[i]).lerp(flat, 0.22 if wet else 0.44).normalized() for i in fc]
        acc.add_face([offset + i for i in fc], [(0, 0)] * 3, [cols[i] for i in fc], bevel)
    footprints.append((origin, max(size.x, size.y) * 1.1))


def add_walkable_boulder(acc, x0, x1, z_top, y_front, y_back, rng, footprints, tint=(0.33, 0.31, 0.28)):
    """Sculpt a solid, architectural flat-topped mossy Dartmoor granite monolith whose
    walkable top table sits at exact z_top & play-plane y_front for pixel-locked boot contact!
    """
    cx = 0.5 * (x0 + x1)
    cy = 0.5 * (y_front + y_back)
    rx = 0.5 * (x1 - x0)
    ry = 0.5 * (y_back - y_front)
    z_base = min(wp.road_z(x0), wp.road_z(x1), wp.valley_terrain_z(cx, cy)) - 0.95
    cz = 0.5 * (z_top + z_base)
    rz = 0.5 * (z_top - z_base)

    # High-res subdiv=3 icosphere deformed into a grounded, crisp-ledged mossy granite block
    dirs, faces = ROCK_CORES[2]
    offset = len(acc.verts)
    shade = rng.uniform(0.88, 1.04)
    p1 = rng.uniform(0, tau)
    p2 = rng.uniform(0, tau)

    # Local fracture planes strictly on sides so the top landing plateau stays crisp & flat!
    side_planes = []
    for k in range(7):
        ang = k * tau / 7.0 + rng.uniform(-0.22, 0.22)
        tilt = rng.uniform(-0.18, 0.14)
        n = Vector((cos(ang), sin(ang), tilt)).normalized()
        side_planes.append(n / rng.uniform(0.92, 1.08))

    pts = []
    cols = []
    for d in dirs:
        # Superellipsoid-like boxy granite profile: flat walkable top, broad solid waist, flared grounded base
        ax = abs(d.x)
        ay = abs(d.y)
        az = abs(d.z)
        # Flatten top cleanly (z_n -> 1.0 across top cap) and broaden slightly toward base
        p_exp = 5.0
        r_box = (ax ** p_exp + ay ** p_exp + az ** p_exp) ** (-1.0 / p_exp)
        loc = Vector((d.x * r_box, d.y * r_box, d.z * r_box))

        # Slight side-wall rock fractures & stepped granite ledges (suppressed on top plateau!)
        top_mask = wp.smoothstep(0.72, 0.90, loc.z)
        side_mask = 1.0 - top_mask
        crag = (
            0.068 * sin(loc.x * 5.2 + loc.z * 4.1 + p1)
            + 0.048 * cos(loc.y * 4.8 - loc.z * 5.6 + p2)
            + 0.032 * sin((loc.x - loc.y) * 9.5 + loc.z * 6.0)
        ) * side_mask
        base_flare = 1.0 + 0.14 * wp.smoothstep(0.25, -0.85, loc.z)
        edge_trim = 1.0 - 0.025 * top_mask

        wx = cx + loc.x * rx * base_flare * edge_trim * (1.0 + crag)
        wy = cy + loc.y * ry * base_flare * edge_trim * (1.0 + crag * 0.8)
        if loc.z > 0.74:
            flat_t = wp.smoothstep(0.74, 0.90, loc.z)
            z_raw = cz + loc.z * rz
            moss_ripple = 0.012 * sin(wx * 3.1 + wy * 2.7 + p1)
            wz = wp.lerp(z_raw, z_top + moss_ripple, flat_t)
        else:
            wz = cz + loc.z * rz + 0.05 * crag * rz

        pts.append(Vector((wx, wy, wz)))
        acc.add_vert((wx, wy, wz))
        # Darken base for grounded contact weight, brighten top rim for mossy sunlit ledge readability
        h_norm = wp.clamp((wz - z_base) / max(0.3, z_top - z_base))
        col_a = wp.clamp(0.38 + 0.66 * h_norm)
        cols.append((shade * tint[0], shade * tint[1], shade * tint[2], col_a))

    # Compute smooth normals per vertex then blend lightly with faceted face normal for crisp granite arris!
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
        # Keep top landing plateau normals crisp upward (+Z) so moss shader blankets the walkable surface clearly!
        bevel = []
        for i in fc:
            ni = v_norms[i].lerp(fn, 0.36).normalized()
            if pts[i].z > z_top - 0.14 and ni.z > 0.45:
                ni = ni.lerp(Vector((0, -0.08, 0.996)), 0.55).normalized()
            bevel.append(ni)
        acc.add_face([offset + i for i in fc], [(0, 0)] * 3, [cols[i] for i in fc], bevel)

    footprints.append((Vector((cx, cy, z_base + 0.85)), max(rx, ry) * 1.35))


def add_fern_tuft(acc, origin, scale, rng, lean_bias=0.0):
    """3D arching woodland fern rosette (bracken/lady fern) using tapered multi-segment curved fronds."""
    slot_u = INTERACT.register_flora(origin.x, origin.y, origin.z, "fern", scale, "6f8c3d")
    n_fronds = rng.randint(5, 8)
    base_col = f.hex_rgb(rng.choice(["3b5629", "4b6731", "2f4a24", "5c7336"]))
    tip_col = f.hex_rgb(rng.choice(["7a9442", "8da44b", "6b873a"]))
    for j in range(n_fronds):
        az = j * tau / n_fronds + rng.uniform(-0.35, 0.35)
        length = scale * rng.uniform(0.68, 1.15)
        arch_h = length * rng.uniform(0.45, 0.78)
        dir_xy = Vector((cos(az) + lean_bias * 0.35, sin(az) * 0.72, 0.0)).normalized()
        side = Vector((-dir_xy.y, dir_xy.x, 0.0))
        prev_l = prev_r = None
        segs = 5
        for i in range(segs + 1):
            t = i / segs
            p = origin + dir_xy * (length * t) + Vector((0, 0, arch_h * sin(t * pi * 0.72) - 0.14 * length * t * t))
            w = scale * 0.21 * sin(wp.clamp(t * 0.92 + 0.08) * pi)
            il = acc.add_vert(p - side * w)
            ir = acc.add_vert(p + side * w)
            c = f.lerp3(base_col, tip_col, t)
            col_a = (c[0], c[1], c[2], t)
            nm = Vector((0, -0.25, 0.96)).normalized()
            if prev_l is not None:
                prev_t = (i - 1) / segs
                uv2s = [(slot_u, prev_t), (slot_u, prev_t), (slot_u, t), (slot_u, t)] if slot_u > 0.0 else None
                acc.add_face([prev_l, prev_r, ir, il],
                             [(0.15, prev_t), (0.85, prev_t), (0.85, t), (0.15, t)],
                             [prev_c, prev_c, col_a, col_a],
                             [nm, nm, nm, nm],
                             uv2s=uv2s)
            prev_l, prev_r, prev_c = il, ir, col_a


def add_anemone_stem(acc, origin, height, scale, rng, crushed=0.0, hero=True):
    """True 3D Wood Anemone (Anemone nemorosa):
    - Slender curved stem + mid-stem 3-lobed palmate leaf whorl
    - 5-6 angled cupped petals facing upward/slightly toward camera with golden-amber stamen center
    - Vertex alpha = 0 at root, 1 at flower head for unified wind sway in riverwood.gdshader!
    - When crushed > 0 (wolf trail!), stem bends flat eastward (+X) with muddy base!
    """
    slot_u = 0.0 if crushed > 0.35 else INTERACT.register_flora(origin.x, origin.y, origin.z, "anemone", scale, "f3f1e8")
    u = rng.uniform
    # Stem direction: naturally tilted slightly toward morning light, or bent flat eastward if crushed by wolf!
    if crushed > 0.2:
        lean_x = wp.lerp(u(-0.18, 0.18), u(0.78, 0.96), crushed)
        lean_y = u(-0.22, 0.22)
        h_eff = height * wp.lerp(1.0, 0.34, crushed)
    else:
        lean_x = u(-0.24, 0.28)
        lean_y = u(-0.22, 0.18)
        h_eff = height

    stem_col = f.hex_rgb("2d4222") if crushed < 0.3 else f.hex_rgb("3a3322")
    leaf_col = f.hex_rgb(rng.choice(["2e4923", "395729", "273f20"]))
    # Slight warm/cool natural variation on white petals (keep below 0.95 so specular/sunbeam owns brightest highlights!)
    petal_rgb = rng.choice([(0.89, 0.91, 0.94), (0.93, 0.92, 0.90), (0.86, 0.89, 0.94), (0.94, 0.93, 0.88)])
    if crushed > 0.4:
        petal_rgb = (petal_rgb[0] * 0.72, petal_rgb[1] * 0.70, petal_rgb[2] * 0.66)
    stamen_rgb = (0.92, 0.72, 0.24)

    top = origin + Vector((lean_x * height, lean_y * height, h_eff))
    mid = origin.lerp(top, 0.54) + Vector((0, 0, 0.04 * height * (1.0 - crushed)))

    # 1. Stem (clean 2-segment cross-ribbon so visible from any angle, zero overdraw)
    if hero:
        sw = 0.011 * scale
        for ax in (Vector((sw, 0, 0)), Vector((0, sw, 0))):
            v0 = acc.add_vert(origin - ax)
            v1 = acc.add_vert(origin + ax)
            v2 = acc.add_vert(mid + ax * 0.8)
            v3 = acc.add_vert(mid - ax * 0.8)
            v4 = acc.add_vert(top + ax * 0.55)
            v5 = acc.add_vert(top - ax * 0.55)
            c0 = (stem_col[0], stem_col[1], stem_col[2], 0.0)
            c1 = (stem_col[0], stem_col[1], stem_col[2], 0.5)
            c2 = (stem_col[0], stem_col[1], stem_col[2], 1.0)
            nm = Vector((0, -0.5, 0.86)).normalized()
            u_lo = [(slot_u, 0.0), (slot_u, 0.0), (slot_u, 0.54), (slot_u, 0.54)] if slot_u > 0.0 else None
            u_hi = [(slot_u, 0.54), (slot_u, 0.54), (slot_u, 1.0), (slot_u, 1.0)] if slot_u > 0.0 else None
            acc.add_face([v0, v1, v2, v3], [(0, 0)] * 4, [c0, c0, c1, c1], [nm] * 4, uv2s=u_lo)
            acc.add_face([v3, v2, v4, v5], [(0, 0)] * 4, [c1, c1, c2, c2], [nm] * 4, uv2s=u_hi)
    elif origin.x > 114.:
        # A single folded stem is still visible against the sunlit east slope.
        sw = Vector((.014 * scale, 0, 0))
        ids = [acc.add_vert(p) for p in (origin - sw, origin + sw, top + sw * .45, top - sw * .45)]
        c0, c1 = (*stem_col, 0.), (*stem_col, 1.)
        u_st = [(slot_u, 0.0), (slot_u, 0.0), (slot_u, 1.0), (slot_u, 1.0)] if slot_u > 0.0 else None
        acc.add_face(ids, [(0, 0)] * 4, [c0, c0, c1, c1], [(0., -.62, .78)] * 4, uv2s=u_st)

    # 2. Three-lobed palmate leaf collar mid-stem (gives unmistakable wood-anemone silhouette!)
    n_leaves = 3 if hero else 2
    leaf_spin = u(0, tau)
    for k in range(n_leaves):
        a = leaf_spin + k * tau / n_leaves + u(-0.25, 0.25)
        l_len = (0.14 if hero else 0.17) * scale
        l_w = 0.055 * scale
        dvec = Vector((cos(a), sin(a), -0.22)).normalized()
        svec = Vector((-sin(a), cos(a), 0.0))
        p_base = mid
        p_mid = mid + dvec * (l_len * 0.55) + Vector((0, 0, 0.02 * scale))
        p_tip = mid + dvec * l_len - Vector((0, 0, 0.03 * scale))
        i0 = acc.add_vert(p_base)
        i1 = acc.add_vert(p_mid - svec * l_w)
        i2 = acc.add_vert(p_tip)
        i3 = acc.add_vert(p_mid + svec * l_w)
        lc = (leaf_col[0], leaf_col[1], leaf_col[2], 0.55)
        nm = Vector((cos(a) * 0.2, sin(a) * 0.2 - 0.2, 0.95)).normalized()
        u_lf = [(slot_u, 0.56)] * 4 if slot_u > 0.0 else None
        acc.add_face([i0, i1, i2, i3], [(0, 0)] * 4, [lc] * 4, [nm] * 4, uv2s=u_lf)

    # 3. 5 or 6 cupped star petals facing slightly toward camera (-Y) and up (+Z) so side view reads beautifully!
    n_petals = 6 if hero else 5
    # Basis tilted slightly toward camera (-Y) so flower faces show gracefully in side view!
    tilt_y = -0.58 if crushed < 0.3 else -0.25
    tilt_x = u(-0.28, 0.32) if crushed < 0.3 else 0.72
    up_n = Vector((tilt_x, tilt_y, 0.85)).normalized()
    ref_t = Vector((1, 0, 0)) if abs(up_n.x) < 0.9 else Vector((0, 1, 0))
    u_ax = up_n.cross(ref_t).normalized()
    v_ax = up_n.cross(u_ax).normalized()

    p_len = (0.068 if hero else 0.086) * scale * u(0.84, 1.16)
    p_wid = p_len * 0.43
    cup = p_len * 0.30
    spin = u(0, tau)
    c_ctr = acc.add_vert(top)
    c_col = (stamen_rgb[0], stamen_rgb[1], stamen_rgb[2], 1.0)
    p_col_in = (petal_rgb[0] * 0.94, petal_rgb[1] * 0.94, petal_rgb[2] * 0.92, 1.0)
    p_col_out = (petal_rgb[0], petal_rgb[1], petal_rgb[2], 1.0)
    u_pt = [(slot_u, 1.0)] * 4 if slot_u > 0.0 else None

    for k in range(n_petals):
        a = spin + k * tau / n_petals + u(-0.12, 0.12)
        radial = (u_ax * cos(a) + v_ax * sin(a)).normalized()
        tang = (u_ax * (-sin(a)) + v_ax * cos(a)).normalized()
        p1 = top + radial * (p_len * 0.52) - tang * p_wid + up_n * (cup * 0.55)
        p2 = top + radial * p_len + up_n * cup
        p3 = top + radial * (p_len * 0.52) + tang * p_wid + up_n * (cup * 0.55)
        i1 = acc.add_vert(p1)
        i2 = acc.add_vert(p2)
        i3 = acc.add_vert(p3)
        # Cupped normal gives genuine cool-shadow vs sunlit-tip petal shading!
        n_pet = (up_n * 0.75 + radial * 0.45).normalized()
        acc.add_face([c_ctr, i1, i2, i3], [(0, 0)] * 4, [p_col_in, p_col_out, p_col_out, p_col_out], [up_n, n_pet, n_pet, n_pet], uv2s=u_pt)

    # Tiny warm golden stamen dot at center (hero blooms)
    if hero:
        sr = p_len * 0.18
        s0 = acc.add_vert(top + up_n * 0.012 + u_ax * sr)
        s1 = acc.add_vert(top + up_n * 0.012 - u_ax * sr * 0.5 + v_ax * sr * 0.86)
        s2 = acc.add_vert(top + up_n * 0.012 - u_ax * sr * 0.5 - v_ax * sr * 0.86)
        u_sm = [(slot_u, 1.0)] * 3 if slot_u > 0.0 else None
        acc.add_face([s0, s1, s2], [(0, 0)] * 3, [c_col] * 3, [up_n] * 3, uv2s=u_sm)


def grow_full_tree(parts, x, y, z, h, r, lean_x, lean_y, rng, footprints,
                   pale=False, close=True, custom_boughs=None, canopy_bias=0.0):
    """Multi-level curved Dartmoor oak/birch matching post_forest.py + Wistman's Wood ref05."""
    u = rng.uniform
    trunk = parts["Birch" if pale else "Oak"]
    bark = f.hex_rgb("9b836f" if pale else "7d5846")
    green = f.hex_rgb(rng.choice(["9ab05a", "a8be6a", "6f8745", "768d4a", "889f52"]))
    phase = u(0, tau)
    sweep = u(0.22, 0.52) if pale else u(0.32, 0.82)
    up = Vector((0, 0, 1))

    def radial(a):
        return Vector((cos(a), sin(a), 0.0))

    def spine(t):
        w = t * (2.0 - t)
        p = Vector((x + lean_x * w, y + lean_y * w, z - 0.34 + h * t))
        p += radial(phase) * sweep * sin(t * 6.5) * min(t * 5.0, 1.0)
        p += radial(phase + 1.7) * sweep * 0.38 * sin(t * 10.5) * w
        return p

    def girth(t):
        return r * (1.03 - (t ** 1.55) + 0.78 * exp(-t * 20.0) + 0.05 * sin(16.0 * t))

    def tube(pts, rads, n):
        f.add_organic_tube(trunk, pts, rads, n, bark, 0.50, 0.98, rng, ridge_amp=0.095)

    def bloom(p, k, n):
        f.add_foliage_dome(parts["Crown"], p, k, k * u(0.66, 1.05), k * u(0.46, 0.80), n, k * 0.82, green, rng)

    steps = 22 if close else 14
    samples = [j / steps for j in range(steps + 1)]
    tube([spine(t) for t in samples], [max(r * 0.045, girth(t)) for t in samples], 10 if close else 7)
    footprints.append((Vector((x, y, z)), r * 3.4))

    # Ground-hugging buttress root claws!
    if close:
        n_roots = 7 if r > 0.55 else 5
        for j in range(n_roots):
            a = j * tau / n_roots + u(-0.35, 0.35)
            run = radial(a) * r * u(2.4, 4.6)
            root_pts = [spine(0.03)]
            for t in (0.28, 0.56, 0.80, 1.0):
                p = spine(0.0) + run * t + radial(a + 1.57) * r * 0.25 * sin(t * 5.5)
                # Keep roots cleanly behind FG split unless explicitly hero FG roots
                if y > 0.2 and p.y < 0.05:
                    p.y = 0.05 + 0.15 * t
                p.z = wp.valley_terrain_z(p.x, p.y) + r * (0.86 - 1.18 * t)
                root_pts.append(p)
            tube(root_pts, [r * s for s in (0.72, 0.45, 0.24, 0.13, 0.035)], 6)

    # Custom authored hero boughs (e.g. leaning veteran oak overhanging Stage 2!)
    if custom_boughs:
        for t_s, dx, dy, dz, r_mul, dome_k in custom_boughs:
            base = spine(t_s)
            rad0 = girth(t_s) * r_mul
            bpts = []
            for i in range(13):
                s = i / 12.0
                p = base + Vector((
                    dx * s,
                    dy * s + 0.22 * sin(pi * s),
                    dz * s + 0.55 * sin(pi * s) + 0.14 * sin(3.0 * pi * s),
                ))
                bpts.append(p)
            tube(bpts, [max(0.04, rad0 * (1.12 - 0.90 * s)) for s in (i / 12.0 for i in range(13))], 8)
            # Layered foliage along outer half of hero bough (draped like Wistman's Wood ref05!)
            for idx_b in (7, 9, 11, 12):
                p_b = bpts[idx_b]
                k_d = dome_k * (0.75 + 0.35 * (idx_b / 12.0))
                bloom(p_b + Vector((0, 0, k_d * 0.35)), k_d, 17)
            # 3 gnarly sub-twigs off hero bough
            for m in range(3):
                idx_t = 4 + m * 3
                p0 = bpts[idx_t]
                td = Vector((dx * 0.26 * (0.6 if m == 1 else 1.0), dy * 0.4 + (-1.1 if m % 2 else 1.2), u(0.9, 2.1)))
                tpts = [p0 + td * (q / 5.0) + Vector((0, 0, 0.18 * sin(pi * q / 5.0))) for q in range(6)]
                tube(tpts, [max(0.025, rad0 * 0.36 * (1.0 - 0.8 * q / 5.0)) for q in range(6)], 5)
                bloom(tpts[-1], dome_k * 0.68, 12)

    # Standard natural spiral branches
    count = rng.randint(5, 7) if close else 4
    start = u(0.30, 0.48) if not pale else u(0.40, 0.60)
    for j in range(count):
        t = start + (0.88 - start) * (j + u(0.05, 0.88)) / count
        a = phase + j * 2.39996 + u(-0.45, 0.45) + canopy_bias
        length = h * (1.0 - 0.65 * t) * u(0.26, 0.44)
        base = spine(t)
        rad = girth(t) * u(0.46, 0.72)
        lat = radial(a)
        side = radial(a + pi * 0.5)
        bend = u(-0.32, 0.32)
        lift = u(0.06, 0.38) + t * 0.60
        curl = u(0.04, 0.13)

        def arm(s):
            run = lat * (0.79 * s + 0.14 * sin(pi * s))
            rise = up * (lift * s + 0.24 * s * s + curl * sin(2 * pi * s))
            crook = side * (bend * sin(pi * s) + 0.05 * sin(3 * pi * s))
            return base + length * (run + rise + crook)

        ts = [i / 10.0 for i in range(11)] if close else [i / 5.0 for i in range(6)]
        tube([arm(s) for s in ts], [max(0.025, rad * (1.14 - 0.94 * s)) for s in ts], 7 if close else 5)
        bloom(arm(1.0), max(0.76, length * 0.48), 16 if close else 11)
        if close:
            s_sub = u(0.32, 0.56)
            p_sub = arm(s_sub)
            v_sub = radial(a + rng.choice([-1, 1]) * u(0.65, 1.55))
            reach = length * u(0.36, 0.58)
            twig = [p_sub + reach * (v_sub * (q / 5.0) + up * (0.28 * (q / 5.0) + 0.55 * ((q / 5.0) ** 2))) for q in range(6)]
            tube(twig, [max(0.02, rad * (1.0 - s_sub) * (0.60 - 0.54 * q / 5.0)) for q in range(6)], 5)
            bloom(twig[-1], reach * 0.64, 9)
    bloom(spine(1.0), h * 0.16, 20 if close else 14)


def add_wolf_paw_print(acc, x, y, yaw, fresh=True, surface=wp.valley_terrain_z):
    """Subtle 3D pressed-mud wolf paw impression + rim ridge along path/slope."""
    col_in = (0.14, 0.10, 0.075, 1.0) if fresh else (0.26, 0.22, 0.17, 0.85)
    col_rim = (0.28, 0.21, 0.15, 1.0) if fresh else (0.34, 0.29, 0.22, 0.85)
    c, s = cos(yaw), sin(yaw)
    nm = Vector((0, -0.15, 0.98)).normalized()

    def pad(lx, ly, rx, ry):
        cx = x + c * lx - s * ly
        cy = y + s * lx + c * ly
        ctr = acc.add_vert((cx, cy, surface(cx, cy) + .023))
        ring = []
        for k in range(6):
            a = k * tau / 6.0
            px = cx + c * (rx * cos(a)) - s * (ry * sin(a))
            py = cy + s * (rx * cos(a)) + c * (ry * sin(a))
            ring.append(acc.add_vert((px, py, surface(px, py) + .031)))
        for k in range(6):
            acc.add_face([ctr, ring[k], ring[(k + 1) % 6]], [(0, 0)] * 3, [col_in, col_rim, col_rim], [nm] * 3)

    # Heel pad + 4 forward claw-toes (scaled subtly readable at 1280x720!)
    sc = 1.0 if fresh else 0.78
    pad(-0.04 * sc, 0.0, 0.075 * sc, 0.055 * sc)
    for tx, ty in [(0.08, -0.055), (0.115, -0.018), (0.115, 0.018), (0.08, 0.055)]:
        pad(tx * sc, ty * sc, 0.036 * sc, 0.024 * sc)


def chunk_parts(parts, col, prefix):
    """Split meshes into spatial cells for Godot frustum & shadow culling (matching post_forest.py)."""
    objs = []
    for name, src in parts.items():
        if not src.faces:
            continue
        has_uv2 = bool(src.loop_uv2s)
        tiles = {}
        offset = 0
        for face in src.faces:
            x, y, z = src.verts[face[0]]
            key = (int((x - 58) // 13), int((y + 6) // 14), int((z + 5) // 13))
            if key not in tiles:
                tiles[key] = (f.MeshAccumulator(f"{name}_{prefix}{len(tiles)}", src.material), {})
            dst, remap = tiles[key]
            for i in face:
                if i not in remap:
                    remap[i] = dst.add_vert(src.verts[i])
            sec = slice(offset, offset + len(face))
            uv2s = src.loop_uv2s[sec] if has_uv2 else None
            dst.add_face([remap[i] for i in face], src.loop_uvs[sec], src.loop_cols[sec], src.loop_norms[sec], uv2s=uv2s)
            offset += len(face)
        for chunk, _ in tiles.values():
            objs.append(chunk.to_blender_object(col))
    return objs


def build_interactive_props(col_bg, bg, fg, bg_footprints):
    """Sculpt modest, painterly Dartmoor roadside wooden wayposts/stumps, mossy cairn stones,
    and dedicated sliceable verge flora along the play-plane edge (Y ~ -0.48..+0.88m).

    Uses isolated RNG streams so existing terrain/tree/flower placement stays 100% identical!
    """
    prop_objs = []
    ground = make_ground_sampler()

    # 1. Play-plane weathered wooden wayposts & gnarled oak stumps (base-pivoted so Godot can rock them on hit!)
    rng_w = random.Random(901226)
    u = rng_w.uniform
    oak_mat = bg["Oak"].material
    bark_col = f.hex_rgb("6d4c37")
    wood_props = [
        # (name, x_m, y_m, height_m, rad_m, style, lean_x)
        ("Oak_Prop00", 65.50, 0.44, 1.42, 0.115, "waypost", -0.10),
        ("Oak_Prop01", 85.65, 0.46, 0.86, 0.245, "stump",    0.05),
        ("Oak_Prop02", 104.25, 0.48, 0.94, 0.210, "stump",  -0.14),
        ("Oak_Prop03", 112.75, 0.44, 1.48, 0.110, "waypost", 0.12),
        ("Oak_Prop04", 122.65, 0.45, 0.74, 0.230, "stump",  -0.06),
        ("Oak_Prop05", 138.15, 0.44, 1.44, 0.115, "waypost", 0.08),
    ]
    for name, px, py, h, r, style, lean in wood_props:
        pz = ground(px, py) - 0.06
        acc = f.MeshAccumulator(name, oak_mat)
        pts = []
        rads = []
        n_seg = 9 if style == "waypost" else 7
        for i in range(n_seg):
            t = i / float(n_seg - 1)
            wx = px + lean * t + (0.028 * sin(t * 5.2) if style == "waypost" else 0.0)
            wy = py + 0.02 * sin(t * 4.0)
            wz = pz + h * t
            if style == "stump":
                rad = r * (1.26 * (1.0 - t) ** 2.4 + 0.76 * (1.0 - 0.18 * t))
            else:
                rad = r * (1.22 * (1.0 - t) ** 3.2 + 0.82 * (1.0 - 0.20 * t))
            pts.append(Vector((wx, wy, wz)))
            rads.append(max(0.04, rad))
        f.add_organic_tube(acc, pts, rads, 9, bark_col, 0.36, 0.94, rng_w, ridge_amp=0.11)
        # Bevelled top cap (exposed weathered heartwood)
        top = pts[-1]
        top_r = rads[-1] * 0.94
        heart = f.hex_rgb("8c6d4e")
        ic = acc.add_vert(top + Vector((0, 0, 0.035 if style == "waypost" else -0.015)))
        ring = []
        for k in range(9):
            a = k * tau / 9.0
            ring.append(acc.add_vert(top + Vector((cos(a) * top_r, sin(a) * top_r, 0.01 * sin(a * 2.0)))))
        for k in range(9):
            kn = (k + 1) % 9
            c_h = (*heart, 0.92)
            acc.add_face([ic, ring[k], ring[kn]], [(0.5, 0.5), (0.2, 0.2), (0.8, 0.2)], [c_h] * 3, [(0, 0, 1)] * 3)
        # Waypost small wooden cross-arm notch / stump exposed root toes
        if style == "waypost":
            arm_z = pz + h * 0.74
            arm_pts = [
                Vector((px + lean * 0.74 - 0.24, py - 0.02, arm_z + 0.02)),
                Vector((px + lean * 0.74 + 0.32, py - 0.02, arm_z - 0.04)),
            ]
            f.add_organic_tube(acc, arm_pts, [0.052, 0.036], 6, f.hex_rgb("75543c"), 0.45, 0.95, rng_w, ridge_amp=0.07)
        else:
            for k in range(3):
                a = -0.6 + k * 1.15 + u(-0.2, 0.2)
                toe = [
                    Vector((px + cos(a) * r * 0.65, py + sin(a) * r * 0.65, pz + 0.22)),
                    Vector((px + cos(a) * r * 1.45, py + sin(a) * r * 1.45, pz + 0.06)),
                    Vector((px + cos(a) * r * 2.05, py + sin(a) * r * 2.05, pz - 0.10)),
                ]
                f.add_organic_tube(acc, toe, [r * 0.36, r * 0.24, r * 0.09], 6, bark_col, 0.32, 0.88, rng_w, ridge_amp=0.09)
        obj = acc.to_blender_object(col_bg, origin=(px, py, pz))
        if obj is not None:
            prop_objs.append(obj)
        bg_footprints.append((Vector((px, py, pz + 0.1)), r * 2.4))
        # Tiny mossy fern / grass collar at the base
        add_fern_tuft(bg["Fern"], Vector((px - r * 0.9, py + 0.12, pz + 0.02)), 0.42, rng_w, -0.25)
        INTERACT.add_prop(name, "wood", px, pz + 0.06, max(0.28, r * 1.35), h,
                          solid_face=True, wobble=True, y_m=py, style=style)

    # 2. Play-plane mossy Dartmoor granite cairn / boundary stones (base-pivoted, proud enough to read crisply)
    rng_s = random.Random(901227)
    stone_mat = bg["Stone"].material
    stone_props = [
        ("Stone_Prop00", 72.15, 0.40, 0.44, 0.36, 0.64),
        ("Stone_Prop01", 97.45, 0.44, 0.40, 0.34, 0.72),
        ("Stone_Prop02", 132.40, 0.45, 0.46, 0.36, 0.70),
        ("Stone_Prop03", 152.20, 0.44, 0.48, 0.38, 0.66),
    ]
    for name, px, py, sx, sy, sz in stone_props:
        pz = ground(px, py) - 0.04
        acc = f.MeshAccumulator(name, stone_mat)
        add_granite(acc, Vector((px, py, pz + sz * 0.72)), Vector((sx, sy, sz)),
                    (rng_s.uniform(-0.07, 0.07), rng_s.uniform(-0.15, 0.15), rng_s.uniform(-0.30, 0.30)),
                    rng_s, bg_footprints, subdiv=2, tint=(0.36, 0.34, 0.31))
        obj = acc.to_blender_object(col_bg, origin=(px, py, pz))
        if obj is not None:
            prop_objs.append(obj)
        INTERACT.add_prop(name, "stone", px, pz + 0.04, sx * 1.12, sz * 1.48,
                          solid_face=True, wobble=False, y_m=py, style="cairn")

    # 3. Record existing walkable boulder side/front faces so slashing right into them clangs crisply!
    for idx, (x0, x1, z_top, y_front, _y_back) in enumerate(wp.SHOULDER_BOULDERS):
        cx = 0.5 * (x0 + x1)
        z_road = wp.road_z(cx)
        INTERACT.add_prop(f"BoulderFace_{idx}", "stone", cx, z_road, 0.5 * (x1 - x0) - 0.12,
                          max(0.45, z_top - z_road), solid_face=True, wobble=False, y_m=y_front, style="boulder")

    # 4. Delicate Hollow-Knight-style sliceable verge tufts right along the walkable path margins!
    # Placed at y in [-0.52..-0.36] (FG lip) and [+0.48..+0.88] (BG verge) so boots stay clear
    # while running & swinging slices flowers & ferns smoothly all the way across the pass.
    rng_f = random.Random(901225)
    uf = rng_f.uniform
    verge_x = 63.4
    while verge_x < 160.8:
        # Avoid direct overlap with boulder front walls & props
        skip = (74.3 <= verge_x <= 81.8)
        if not skip:
            is_hollow = (67.2 <= verge_x <= 74.2) or (147.0 <= verge_x <= 156.0)
            front = (rng_f.random() < 0.38)
            vy = uf(-0.50, -0.37) if front else uf(0.56, 0.92)
            vz = ground(verge_x, vy) - 0.02
            target = fg if front else bg
            if is_hollow or rng_f.random() < 0.36:
                add_fern_tuft(target["Fern"], Vector((verge_x, vy, vz)), uf(0.36, 0.56), rng_f, uf(-0.2, 0.25))
            else:
                for _k in range(rng_f.randint(3, 5)):
                    fx = verge_x + uf(-0.24, 0.24)
                    fy = vy + uf(-0.08, 0.08)
                    fz = ground(fx, fy) - 0.018
                    add_anemone_stem(target["Flower"], Vector((fx, fy, fz)),
                                     uf(0.22, 0.34), uf(0.90, 1.16), rng_f, crushed=0.0, hero=True)
        verge_x += uf(1.85, 3.15)

    return prop_objs


def bake_contact_ao(ground, footprints):
    if not footprints or not ground.faces:
        return
    tree = kdtree.KDTree(len(footprints))
    for i, (p, _k) in enumerate(footprints):
        tree.insert(p, i)
    tree.balance()
    occ = {}
    idx = 0
    for face in ground.faces:
        for v_idx in face:
            if v_idx not in occ:
                p = Vector(ground.verts[v_idx])
                ao = 1.0
                for center, i, d in tree.find_range(p, 3.8):
                    k = footprints[i][1]
                    dist = (d + 0.30 * max(0.0, p.z - center.z)) / max(0.25, k)
                    ao = min(ao, 0.30 + 0.70 * wp.smoothstep(0.45, 1.45, dist))
                occ[v_idx] = ao
            r, g, b, a = ground.loop_cols[idx]
            ao = occ[v_idx]
            ground.loop_cols[idx] = (r * ao, g * ao, b * ao, a)
            idx += 1


def fallen_limb(parts, ledge, side, support, rng):
    """An old storm fracture. The living end curves back into its parent tree.

    Moss covers an irregular ring of bark and fills the boot line at y=0.
    Exposed heartwood and jagged fibres cap the broken end. Keep both ends
    physically attached to the scene instead of dangling a platform in air.
    """
    x0, x1, top = ledge
    old, broken = (x0, x1) if side > 0 else (x1, x0)
    radius = .48 if side > 0 else .41
    u = rng.uniform
    wood = parts["Oak"]
    moss = parts["Earth"]
    bark_rgb = f.hex_rgb("614632")
    moss_rgb = f.hex_rgb("6b8031")
    # Cross-section z offsets from the walk plane, in radii. Make the top
    # wider than the boot area so camera parallax doesn't expose its back.
    sections = (
        (-.04, -.02), (-.24, -.13), (-.33, -.38), (-.34, -.84),
        (-.26, -1.50), (-.03, -1.81), (.25, -1.92), (.53, -1.73),
        (.80, -1.24), (.93, -.62), (.82, -.17), (.47, -.03), (.15, -.01),
    )
    n = len(sections)
    # One sweep from inside the parent to the splinters. Continuing the same
    # bark UVs around this bend avoids a hard vertical seam at the junction.
    rings = []
    origin = Vector(support) + Vector((-.30 * side, -.06, -.76))
    end = Vector((old, .31, top - radius))
    c1 = origin + Vector((.15 * side, -.15, .89))
    c2 = end - Vector((.69 * side, 0, 0))
    for i in range(8):
        t = i / 8.
        s = 1. - t
        centre = origin * s ** 3 + 3 * t * s * (c1 * s + c2 * t) + end * t ** 3
        tangent = ((c1 - origin) * s * s + (c2 - c1) * (2 * s * t) + (end - c2) * t * t).normalized()
        across = (Vector((0, 1, 0)) - tangent * tangent.y).normalized()
        up = tangent.cross(across) * side
        w = 1. + .22 * s - .53 * s ** 5
        rings.append([centre + across * (w * (y - .31)) + up * (w * radius * (z + 1))
                      for y, z in sections])
    teeth = [u(-.13, .14) for _ in range(n)]
    steps = [0., .025, .07, .16, .25, .33, .42, .53, .63, .71, .81, .89, .96, 1.]
    for t in steps:
        x = wp.lerp(old, broken, t)
        w = 1. - .29 * t + .055 * sin(11. * t + (1. - side) * .82)
        ring = []
        for j, (y, z) in enumerate(sections):
            arc = sin(j * 1.3 + 10. * t)
            exposed = wp.smoothstep(.93, 1., t)
            height = top + radius * z * w + (.012 if z > -.15 else .052) * arc
            yy = y * w + .085 * sin(5.7 * t) + .026 * arc
            ring.append(Vector((x + teeth[j] * exposed, yy, height)))
        rings.append(ring)
    arc_length = [0.]
    for a, b in zip(rings, rings[1:]):
        arc_length.append(arc_length[-1] + .38 * (a[3] - b[3]).length)
    # A continuous cushion of moss on top, damp fluted bark underneath.
    for j in range(n):
        cap = j in [0, 1, 10, 11, 12]
        for i, (a, b) in enumerate(zip(rings, rings[1:])):
            overgrown = cap and i >= (5 if j in (0, 11, 12) else 7)
            acc = moss if overgrown else wood
            k = (j + 1) % n
            ids = [acc.add_vert(p) for p in (a[j], a[k], b[k], b[j])]
            if side < 0:
                ids = ids[::-1]
            shade = (u(.52, .94) if overgrown else .41 + .46 * abs(5 - j) / 5)
            base = moss_rgb if overgrown else bark_rgb
            ink = (*[v * shade for v in base], 1.)
            uv = [(j * .096, arc_length[i]), ((j + 1) * .096, arc_length[i]),
                  ((j + 1) * .096, arc_length[i + 1]), (j * .096, arc_length[i + 1])]
            acc.add_face(ids, uv if side > 0 else uv[::-1], [ink] * 4)
    core = parts["Track"]
    heart = Vector((broken - side * .08, .19, top - radius * .76))
    ic = core.add_vert(heart)
    tips = [core.add_vert(p) for p in rings[-1]]
    for i, p in enumerate(rings[-1]):
        col = (*f.hex_rgb(rng.choice(["9d7851", "a48952", "836043"])), 1.)
        ids = [ic, tips[i], tips[(i + 1) % n]]
        core.add_face(ids if side > 0 else ids[::-1], [(0, 0)] * 3, [col] * 3)
        if i in (2, 4, 5, 7, 9):
            f.add_organic_tube(core, (p.lerp(heart, .65), p, p + Vector((side * u(.09, .36), 0, u(-.16, -.02)))),
                               (.07, .068, .003), 5, f.hex_rgb("a88a5e"), .52, 1., rng)
    # Tapered burls on the underside follow the grain. Leaves grow in seams.
    for j in (3, 6):
        path = [r[j] + Vector((.0, .022, .02)) for r in rings[1:17]]
        f.add_organic_tube(wood, path, [.10 - i * .006 for i in range(len(path))], 5,
                           bark_rgb, .4, 1., rng, ridge_amp=.14)
    for i in range(12 if side > 0 else 8):
        x = u(x0 + .14, x1 - .16)
        r = u(.05, .16)
        f.add_foliage_dome(parts["Hazel"], (x, u(.23, .42), top - .016),
                           r * 1.52, r, r * .49, 8, r * 1.35, f.hex_rgb("72853f"), rng, is_shrub=True)
    for x in (old + .34 * side, broken - .36 * side):
        add_fern_tuft(parts["Fern"], Vector((x, .29, top - .05)), .54, rng, side * .45)
    # Torn shoots and a few small ochre brackets where damp bark peels away.
    for j in ([8, 9, 16] if side > 0 else [5, 6, 11, 12]):
        p = rings[j][3]
        k = u(.11, .21)
        add_granite(parts["Track"], p + Vector((0, -.03, -.05)), Vector((k, .84 * k, .20 * k)),
                    (.23, u(-.28, .17), 0.), rng, [], 1, f.hex_rgb("a87445"))
    for j in ([11, 12, 18] if side > 0 else [7, 8, 15]):
        p = rings[j][2]
        k = u(.79, 1.33)
        stem = [p + Vector((.074 * sin(i * 1.3), -.15 * sin(i * .6), -.16 * k * i)) for i in range(7)]
        f.add_organic_tube(wood, stem, [.029, .024, .021, .017, .014, .011, .003], 4,
                           bark_rgb, .4, .8, rng)
        for t in range(1, 6):
            w = .125 - .012 * t
            f.add_foliage_dome(parts["Hazel"], stem[t], w, w, w * 1.42,
                               5, w * 1.66, f.hex_rgb("637936"), rng, is_shrub=True)


def high_trail(bg, footprints, rng):
    """Natural woodland canopy passage above the eastern whiteflower lane (139..159 m).
    Replaces the old flat broken-plank shelves with two 100% botanically real, stately
    Dartmoor oaks whose natural diagonally-ascending limbs arch above the path, flanked
    by grounded mossy granite outcrops. Walkable collisions are extracted directly from
    the real 3D upper bark curves into INTERACT.east_limb_curves!
    """
    u = rng.uniform
    start, _old_w, _old_e, last = wp.EAST_LEDGES
    for x0, x1, z in (start, last):
        add_walkable_boulder(bg["Stone"], x0, x1, z, -.05, 2.2, rng, footprints, (.29, .28, .27))
        for i, end in enumerate((x0, x1)):
            sign = -1 if i == 0 else 1
            for j in range(3):
                x = end + sign * (.16 + .36 * j)
                y = .84 + j * .39
                radius = .84 - j * .21
                add_granite(bg["Stone"], Vector((x, y, wp.road_z(x) + (.39 if j == 0 else -.03))),
                            Vector((radius * 1.4, radius, radius * .98)), (.14, sign * .14, -.26),
                            rng, footprints, 2, (.29, .28, .26))
            add_fern_tuft(bg["Fern"], Vector((end - sign * .36, .56, z - .09)), .64, rng, sign * .36)
        for i in range(9):
            x = u(x0 + .38, x1 - .26)
            add_anemone_stem(bg["Flower"], Vector((x, u(.38, .92), z - .05)), u(.15, .26), u(.74, 1.02), rng)

    # Two stately, completely normal woodland oaks whose natural ascending primary limbs
    # sweep upward & outward over the trail (ZERO sawed-off flat planks or grass strips!)
    oak_bot.build_stately_woodland_oak(
        bg, 143.30, 2.15, wp.valley_terrain_z, height=17.8, trunk_r=0.84, lean_x=-1.35,
        rng=rng, footprints=footprints, out_curves=INTERACT.east_limb_curves, crown_scale=3.2,
        limbs=[
            # Natural sweeping eastern limb rising organically from crotch (~20 deg slope!)
            {"id": "WF_EastOakW_Limb", "t": 0.25, "side": 1.0, "dx": 6.4, "dz": 2.45,
             "y_target": 0.35, "r_ratio": 0.56, "r_end": 0.14, "start_pitch": 0.36,
             "arch_elbow": -0.20, "end_lift": 0.55, "sub_branches": 3, "walkable": True,
             "walk_min_t": 0.14, "walk_max_t": 0.78},
            # Balancing opposite western limb high into canopy
            {"t": 0.44, "side": -1.0, "dx": 5.4, "dz": 2.8, "y_target": 2.6,
             "r_ratio": 0.48, "r_end": 0.10, "start_pitch": 0.48, "sub_branches": 2, "walkable": False},
        ],
    )
    oak_bot.build_stately_woodland_oak(
        bg, 154.25, 2.05, wp.valley_terrain_z, height=17.2, trunk_r=0.80, lean_x=1.25,
        rng=rng, footprints=footprints, out_curves=INTERACT.east_limb_curves, crown_scale=3.1,
        limbs=[
            # Natural sweeping western limb rising organically from crotch (~22 deg slope!)
            {"id": "WF_EastOakE_Limb", "t": 0.23, "side": -1.0, "dx": 5.8, "dz": 2.35,
             "y_target": 0.35, "r_ratio": 0.56, "r_end": 0.14, "start_pitch": 0.38,
             "arch_elbow": -0.18, "end_lift": 0.55, "sub_branches": 3, "walkable": True,
             "walk_min_t": 0.14, "walk_max_t": 0.76},
            # Balancing eastern canopy limb
            {"t": 0.42, "side": 1.0, "dx": 5.2, "dz": 2.7, "y_target": 2.5,
             "r_ratio": 0.48, "r_end": 0.10, "start_pitch": 0.48, "sub_branches": 2, "walkable": False},
        ],
    )


def distant_bloom(acc, point, rng):
    """A six-sided cupped flower for the far swaths. Six triangles instead
    of a complete stem, leaf whorl and stamen at sub-pixel scale."""
    u = rng.uniform
    radius = u(.054, .114)
    normal = Vector((u(-.42, .42), u(-.93, -.22), .82)).normalized()
    axis = normal.cross(Vector((1, 0, 0))).normalized()
    other = normal.cross(axis)
    spin = u(0., tau)
    centre = acc.add_vert(point)
    ring = []
    for i in range(6):
        a = spin + i * tau / 6
        ring.append(acc.add_vert(point + (axis * cos(a) + other * sin(a)) * radius + normal * .023))
    colour = (*rng.choice([(.88, .90, .94), (.96, .95, .89), (.79, .81, .88)]), 1.)
    for i in range(6):
        acc.add_face([centre, ring[i], ring[(i + 1) % 6]], [(0, 0)] * 3,
                     [(.84, .77, .63, 1.), colour, colour], [normal] * 3)


def ground_columns(start):
    return [start + i * .42 for i in range(math.ceil((wp.PASS_END_M - start) / .42))] + [wp.PASS_END_M]


def gate_earth(x, y, z):
    """Damp, deeper dirt at the boundary, shared with the root gate model."""
    patch = .5 + .34 * sin(x * .63 - y * .43) * cos(y * 1.77 + x * .34) + .16 * sin(x * 2.78 + y * 5.)
    walk = 1 - wp.smoothstep(.23, .88 + .22 * sin(x * 1.26), abs(y - .08))
    if y < -.56:
        edge = wp.smoothstep(-.6, -1.94, y)
        color = f.lerp3((.17, .20, .07), (.055, .035, .026), edge)
    else:
        color = f.lerp3((.064, .089, .042), (.29, .37, .104), patch)
    dirt = f.lerp3((.24, .15, .092), (.57, .412, .245), patch)
    color = f.lerp3(color, dirt, walk)
    return (*[c * f.lerp(.64, 1., wp.smoothstep(-4.7, .81, z)) for c in color], 1.)


def make_ground_sampler():
    # Plants in the far field sit on the exported mesh. The analytic field
    # between coarse depth rings can otherwise differ by a whole stem length.
    cols = [ground_columns(61.4), ground_columns(62.55)]

    @lru_cache(None)
    def grid(x, y):
        return wp.valley_terrain_z(x, y)

    def sample(x, y):
        fore = y < -.35
        xs = cols[fore]
        ys = wp.FG_DEPTHS if fore else wp.BG_DEPTHS
        i = min(len(xs) - 2, max(0, bisect_right(xs, x) - 1))
        j = min(len(ys) - 2, max(0, bisect_right(ys, y) - 1))
        x0, x1 = xs[i:i + 2]
        y0, y1 = ys[j:j + 2]
        tx, ty = (x - x0) / (x1 - x0), (y - y0) / (y1 - y0)
        lo = wp.lerp(grid(x0, y0), grid(x1, y0), tx)
        hi = wp.lerp(grid(x0, y1), grid(x1, y1), tx)
        return wp.lerp(lo, hi, ty)
    return sample


def meadow_verges(bg, fg, ground, fore_footprints):
    """Woodrush, dry oak litter, buried rocks and exposed roots (refs 6/10)."""
    rng = random.Random(541917)
    u = rng.uniform

    def front_point(x, over):
        y = wp.near_lip_y(x) - over
        return Vector((x, wp.foreground_y(x, y), ground(x, y)))

    # Dark inclusions buried in the bank use the same diffuse fill as the
    # cut soil. Deliberately no light-catching walkable tops at this depth.
    for x, k, angle in [(117.6, .78, -.4), (133.35, .46, .3), (141.4, .86, .5),
                        (151.2, .45, -.1), (157.8, .73, -.51)]:
        for i in range(10):
            size = k if i == 0 else k * u(.095, .55)
            px = x if i == 0 else x + u(-1.56, 1.56) * k
            over = .41 if i == 0 else u(.11, .97) + .10 * sin(px)
            p = front_point(px, over)
            p.y += size * u(.29, .52)
            rgb = f.hex_rgb(rng.choice(["66513d", "514337", "5b5443", "51473d"]))
            add_granite(fg["Earth"], p, Vector((size, size * .64, size * .78)),
                        (u(-.19, .45), angle, u(-.51, .48)), rng, fore_footprints,
                        2 if size > .26 else 1, rgb)
        for i in range(6):
            p = front_point(x + u(-.84, .84) * k, u(-.28, .21))
            r = k * u(.13, .42)
            f.add_storybook_shrub(fg["Hazel"], p, r, r * .87, r * .56,
                                  f.hex_rgb("53602b"), rng, lobes=1)
    # Root fans point down and away at varying angles, following the cut
    # surface before fading back into the loam. Leave gaps along the sward.
    for x, dx, dy, girth in [(116.5, 2.74, .85, .14), (118.0, -1.36, 1.4, .06),
                             (134.36, -1.71, .76, .13), (141.95, -3.44, 1.25, .20),
                             (142.35, 1.25, .95, .13), (157.53, 1.98, 1.26, .19),
                             (159.88, -4.25, .87, .16), (160.2, -.52, 1.6, .095)]:
        curve = []
        phase = u(0., tau)
        for i in range(18):
            t = i / 17.
            px = x + dx * t + .17 * sin(2. * pi * t)
            over = -.22 + (dy + .22) * t + .10 * sin(t * 9. + phase)
            p = front_point(px, over)
            p.y += .04 + .12 * cos(t * 6.5) - .015 * sin(t * 13.)
            p.z += .05 * cos(t * 15. + phase)
            curve.append(p)
        f.add_organic_tube(fg["Oak"], curve, [girth * (1. - j / 18.) for j in range(18)],
                           7, f.hex_rgb("583f29"), .34, .86, rng)
        for i in [6, 10]:
            p = curve[i]
            sign = -1 if dx < 0 else 1
            end = p + Vector((sign * u(.39, .90), -.22, u(-1.36, -.79)))
            pts = [p.lerp(end, j / 7.) + Vector((.10 * sin(j * 1.4), -.15 * sin(j * .51), 0)) for j in range(8)]
            f.add_organic_tube(fg["Oak"], pts, [girth * .43 * (1. - j / 8.) for j in range(8)],
                               5, f.hex_rgb("48362a"), .26, .78, rng)

    # Small ochre and copper shapes break up the shadowed mat between drifts.
    # Keep a pale thin edge in the grass, with the centres of clumps cooler.
    for band, count in (("lip", 208), ("path", 196), ("bank", 540)):
        fg_band = band == "lip"
        parts = fg if fg_band else bg
        for i in range(count):
            x = u(114.6, 161.3)
            if fg_band:
                y = u(wp.near_lip_y(x) + .035, -.52)
            elif band == "path":
                y = u(.76, 2.25)
            else:
                x, y = u(116., 141.), u(1.5, 11.6)
            if wolf_scar_weight(x, y) > .46:
                continue
            p = Vector((x, y, ground(x, y)))
            h = u(.09, .23) if fg_band else u(.18, .43)
            k = u(.018, .045)
            tip_rgb = f.hex_rgb(rng.choice(["6e832d", "768439", "66803a", "898634", "4c7130"]))
            for blade in range(rng.randint(4, 9)):
                acc = parts["Earth"]
                angle = u(0., tau)
                d = Vector((cos(angle), sin(angle), 0))
                width = Vector((-d.y, d.x, 0)) * k
                base = p + d * u(.015, .18)
                if fg_band:
                    base.y = min(base.y, -.44)
                base.z = ground(base.x, base.y) - .042
                tip = base + d * u(.015, .24) + Vector((0., 0., h * u(.59, 1.18)))
                ids = [acc.add_vert(pt) for pt in (base - width, base + width, tip)]
                c0 = (.045, .085, .025, 1.)
                acc.add_face(ids, [(0, 0)] * 3, [c0, c0, (*tip_rgb, 1.)], [(0, -.4, .92)] * 3)
            if i % 3:
                continue
            acc = parts["Earth"]
            for leaf in range(rng.randint(3, 9)):
                ox, oy = x + u(-.42, .42), y + u(-.28, .28)
                if fg_band and oy > -.38:
                    continue
                angle = u(0., tau)
                d = Vector((cos(angle), sin(angle), 0))
                w = Vector((-d.y, d.x, 0))
                rgb = f.hex_rgb(rng.choice(["946532", "8d5021", "503723", "69502a", "9a763e"]))
                centre = Vector((ox, oy, 0))
                r = u(.055, .13)
                ids = []
                for lx, ly, rise in [(-1, 0, .021), (.22, -.49, .037), (1, 0, .066), (.06, .46, .025)]:
                    q = centre + (d * lx + w * ly) * r
                    q.z = ground(q.x, q.y) + rise
                    if fg_band:
                        q.y = wp.foreground_y(q.x, q.y)
                    ids.append(acc.add_vert(q))
                acc.add_face(ids, [(0, 0)] * 4, [(*rgb, 1.)] * 4)


def eastern_meadow(bg, fg, footprints, fore_footprints):
    """From the first saddle to the sheltered lane, 114..162m.

    Separate random streams keep flower clumps fixed during tree and platform
    revisions, so visual comparisons have identical reference points.
    """
    rng = random.Random(35221)
    u = rng.uniform
    ground = make_ground_sampler()
    # Dark verticals frame the bowl. Thin birches follow the far edge of
    # the glade, then disappear behind the oak on the east rim (refs 07/13).
    placements = [
        (116.8, 3.55, 14.6, .46, 1.36, False),
        (119.6, 5.86, 15.6, .23, -.64, True),
        (123.2, 15.7, 13.6, .24, .75, True),
        (125.7, 19.3, 16.2, .45, -1.6, False),
        (128.5, 17.3, 15.8, .23, .66, True),
        (130.6, 14.4, 14.7, .22, .72, True),
        (133.6, 10.8, 15.4, .33, -.96, False),
        (135.9, 5.75, 16.2, .42, -.72, False),
        (138.6, 8.32, 17.8, .32, 1.32, True),
        (141.2, 10.4, 15.5, .34, -.58, True),
        (145.5, 13.4, 17.5, .38, 1.86, True),
        (148.8, 16.8, 16.9, .44, -.66, False),
        (151.7, 9.3, 18.8, .22, .76, True),
        (157.5, 6.93, 17.5, .78, .86, False),
        (159.9, 2.85, 14.6, .84, -1.32, False),
        (161.5, 12.9, 18.2, .36, -.76, True),
    ]
    for x, y, h, r, lean, pale in placements:
        arch = None
        if x == 116.8:
            arch = [(.43, 5.1, .42, 1.15, .56, 1.58)]
        elif x == 135.9:
            arch = [(.39, -6.3, -.6, 1.34, .66, 1.64)]
        elif x == 159.9:
            arch = [(.45, 4.3, 1.1, .84, .64, 1.22), (.52, -5., 1.1, .72, .56, 1.34)]
        grow_full_tree(bg, x, y, ground(x, y), h, r, lean, u(-.27, .37), rng, footprints,
                       pale=pale, close=(y < 9.), custom_boughs=arch)
        # Short understorey collars at the tree feet interrupt flat, cut-out
        # trunk bottoms on the uphill side without filling the open meadow.
        collar = random.Random(int(x * 931))
        for i in range(4):
            px, py = x + collar.uniform(-2.3, 2.5) * r, y - collar.uniform(.64, 2.5) * r
            k = r * collar.uniform(.55, 1.86)
            f.add_storybook_shrub(bg["Hazel"], (px, py, ground(px, py) + .14 * k), k, k * .76,
                                  k * .63, f.hex_rgb("637836"), collar, lobes=2)
    for i in range(24):
        x, y = u(123., 162.), u(18.7, 34.)
        grow_full_tree(bg, x, y, ground(x, y), u(12.5, 19.5), u(.17, .46), u(-1.72, 1.72),
                       u(-.8, .8), rng, footprints, pale=rng.random() < .47, close=False)
    # An old, moss-covered trunk cuts diagonally across the white bank, its
    # exposed wood catching the light (ref06). Nest it into the slope.
    for x, y, span, slope, r in [(120.2, 5.88, 5.68, .34, .31), (131.3, 8.76, 4.68, -.39, .23)]:
        path = []
        for i in range(14):
            t = i / 13.
            px = x + t * span
            py = y + slope * t * span + .22 * sin(t * 5.2)
            path.append(Vector((px, py, ground(px, py) + r * (.74 - .56 * t))))
        f.add_organic_tube(bg["Oak"], path, [r * (1. - i * .042) for i in range(14)], 9,
                           f.hex_rgb("59422e"), .42, .92, rng, ridge_amp=.11)
        for i in range(2, 12, 2):
            s = u(.22, .48)
            f.add_storybook_shrub(bg["Hazel"], path[i] + Vector((0, 0, .64 * r)),
                                  s, .28, .14, f.hex_rgb("708339"), rng, lobes=2)
    # Eroded toes of the granite and scree at the inside of the bend.
    for x, y, k in [(114.4, 3.1, .84), (118.8, 1.65, .53), (124.5, 3.1, .44), (136.6, 3.42, .94),
                    (138.8, 4.2, .76), (145.3, 5., 1.15), (149.4, 3.54, .62), (152.8, 4.4, 1.0),
                    (158.9, 1.5, .77), (161.36, 3.9, .94)]:
        for _ in range(5):
            px, py = x + u(-1.2, 1.1) * k, max(.55, y + u(-.88, .52))
            r = u(.23, 1.13) * k
            add_granite(bg["Stone"], Vector((px, py, ground(px, py) - .02)),
                        Vector((r * 1.22, r, r * .68)), (u(-.18, .12), u(-.2, .15), u(-.42, .38)),
                        rng, footprints, 2 if r > .62 else 1, (.31, .29, .27))
    meadow_verges(bg, fg, ground, fore_footprints)
    high_trail(bg, footprints, random.Random(5191))

    # Ferns and woodrush: clusters at the ends of the glade. Keep the centre
    # clear so the flowers themselves describe the undulations in the slope.
    rng = random.Random(72268)
    u = rng.uniform
    for _ in range(82):
        x, y = u(115.3, 161.7), u(1.9, 19.7)
        if 120.1 < x < 136.2 and y < 12.:
            continue
        r = u(.38, 1.35)
        f.add_storybook_shrub(bg["Hazel"], (x, y, ground(x, y) + r * .16),
                              r, r * .86, r * .63, f.hex_rgb(rng.choice(["5f7139", "4c6332", "7e8e46"])),
                              rng, lobes=2)
    for i in range(125):
        x = u(113.58, 161.75)
        front = i % 3 == 0
        y = u(wp.near_lip_y(x) - .18, -.53) if front else u(.82, 6.4)
        if 119. < x < 134. and i % 4 != 0:
            continue
        r = u(.48, .78 if front else 1.18)
        add_fern_tuft((fg if front else bg)["Fern"], Vector((x, y, ground(x, y) - .06)), r, rng, .23)

    # White wood anemones on the uphill face. Use the same clonal clusters
    # in the three bands, dropping the stem and cup detail as depth increases.
    rng = random.Random(10387)
    u = rng.uniform
    def bloom_at(x, y, crushed=0.):
        fore = y < 0.
        acc = (fg if fore else bg)["Flower"]
        h = u(.19, .30) if fore else u(.22, .41)
        p = Vector((x, y, ground(x, y) - .018))
        if y > 7.3:
            distant_bloom(acc, p + Vector((0., 0., h * .59)), rng)
        else:
            add_anemone_stem(acc, p, h, u(.83, 1.18), rng, crushed, hero=(y < 3.25 or crushed > .1))

    n_flower = 0
    for i in range(680):
        x, y = u(114.8, 139.2), u(.87, 17.7)
        shape = exp(-((x - 126.45 + y * .06) / 9.95) ** 2)
        roll = sin(x * .69 - y * .62 + .83 * sin(x * .28)) * .34 + .41
        roll += .21 * cos(x * 1.68 + y * .41)
        if rng.random() > shape * (.16 + wp.smoothstep(.23, .69, roll)):
            continue
        for _ in range(rng.randint(6, 11)):
            fx = x + u(-.66, .66)
            fy = max(.81, y + u(-.65, .65))
            if wolf_scar_weight(fx, fy) > .49:
                continue
            bloom_at(fx, fy)
            n_flower += 1
    # Seamless sunlit whiteflower expansion across the eastern meadow tail (x = 139.2..161.9 m)
    # bridging brightly into Root Crown's expanded sunlit whiteflower foreground!
    rng_ext = random.Random(20261226)
    ue = rng_ext.uniform
    for _ in range(360):
        x, y = ue(139.4, 161.85), ue(0.84, 15.8)
        roll = 0.50 + 0.50 * sin(x * 0.54 - y * 0.48 + 0.65 * sin(x * 0.25)) * cos(x * 0.31 + y * 0.38)
        east_ramp = wp.smoothstep(139.4, 145.5, x)
        if rng_ext.random() > (0.28 + 0.68 * east_ramp) * (0.24 + 0.76 * wp.smoothstep(0.24, 0.80, roll)):
            continue
        for _k in range(rng_ext.randint(6, 10)):
            fx = wp.clamp(x + ue(-0.62, 0.62), 139.2, 161.92)
            fy = max(0.78, y + ue(-0.56, 0.56))
            if wolf_scar_weight(fx, fy) > 0.48:
                continue
            bloom_at(fx, fy)
            n_flower += 1
    for i in range(28):
        x = 140.2 + i * 0.77 + ue(-0.24, 0.24)
        if i % 6 == 0:
            continue
        for _k in range(rng_ext.randint(3, 6)):
            fx = wp.clamp(x + ue(-0.38, 0.38), 139.6, 161.88)
            bloom_at(fx, ue(max(-1.14, wp.near_lip_y(fx) + 0.11), -0.43))
            n_flower += 1
    for i in range(32):
        x = 114.8 + i * .71 + u(-.32, .32)
        if i % 7 in (0, 1):
            continue
        for _ in range(rng.randint(3, 8)):
            fx = x + u(-.44, .44)
            bloom_at(fx, u(max(-1.18, wp.near_lip_y(fx) + .11), -.43))
    for i in range(45):
        x = 123.6 + .26 * i + u(-.06, .06)
        bloom_at(x, wolf_fresh_y(x) + u(-.32, .32), u(.73, .96))
    # Disturbed humus between the flattened stems. The crest of each pad
    # raises just a little above the actual exported triangle.
    acc = bg["Track"]
    for i in range(112):
        x = 122.75 + i * .108 + u(-.05, .05)
        y = wolf_fresh_y(x) + u(-.29, .29)
        a = math.atan2(wolf_fresh_y(x + .3) - wolf_fresh_y(x - .3), .6)
        d = Vector((cos(a), sin(a), 0.))
        cross = Vector((-d.y, d.x, 0.))
        k = u(.10, .25) * (.4 + .6 * exp(-((x - 129.) / 4.5) ** 2))
        shade = f.hex_rgb(rng.choice(["3b2d1d", "312719", "49341f", "513921"]))
        ids = []
        for t, s in [(-1., 0.), (-.36, -.61), (.84, -.39), (1.1, .27), (.24, .68)]:
            p = Vector((x, y, 0)) + k * (t * d + s * cross)
            p.z = ground(p.x, p.y) + u(.013, .022)
            ids.append(acc.add_vert(p))
        acc.add_face(ids, [(0, 0)] * 5, [(*shade, 1.)] * 5)
    for i in range(46):
        x = 111.6 + 1.08 * i + u(-.12, .12)
        y = wolf_fresh_y(x) + (-.09 if i % 2 else .09)
        yaw = math.atan2(wolf_fresh_y(x + .3) - wolf_fresh_y(x - .3), .6)
        add_wolf_paw_print(bg["Track"], x, y, yaw, surface=ground)
    print(f"EAST_MEADOW blooms={n_flower} ledges={len(wp.EAST_LEDGES)}")


# ---------------------------------------------------------------------------
# Main Build
# ---------------------------------------------------------------------------
def build_scene():
    f.clear_scene()
    INTERACT.reset()
    rng = random.Random(202612242)
    u = rng.uniform

    col_bg = f.get_or_create_collection("WhiteflowerPass_BG")
    col_fg = f.get_or_create_collection("WhiteflowerPass_FG")
    bg = make_parts("_BG")
    fg = make_parts("_FG")
    bg_footprints = []
    fg_footprints = []

    # 1. Terrain ends at the exact same cross-section as Root Gate.
    xs_bg = ground_columns(61.4)
    ys_bg = wp.BG_DEPTHS

    def earth_bg_col(x, y, z):
        n1 = 0.5 + 0.5 * sin(x * 0.74 + y * 0.43) * cos(y * 1.45 - x * 0.52)
        n2 = 0.5 + 0.5 * sin(x * 1.9 - y * 1.3)
        # Base woodland moss-green vs warm autumn-oak humus
        moss_dark = f.hex_rgb("354c29")
        moss_sun = f.hex_rgb("647b3a")
        humus = f.hex_rgb("4c3a28")
        soil_path = f.hex_rgb("8c7451")
        soil_wet = f.hex_rgb("4d402f")
        soil_sun = f.hex_rgb("ad9567")

        col = f.lerp3(moss_dark, moss_sun, wp.clamp(0.32 + 0.55 * n1 + 0.20 * sun_glade_weight(x, y)))
        # Leaf-litter pockets & pine/oak root collars
        col = f.lerp3(col, humus, wp.clamp(0.38 * n2 * (1.0 - 0.5 * sun_glade_weight(x, y)), 0.0, 0.55))
        if x > 114.:
            # Under the rhizome mat, bright spring moss cushions transition cleanly
            # into the expanded sunlit whiteflower approach to Root Crown (146..162 m).
            green = wp.smoothstep(114., 119., x) * (1. - 0.35 * wp.smoothstep(138., 146., x) * (1. - wp.smoothstep(148., 156., x)))
            col = f.lerp3(col, f.hex_rgb("628034"), green * .54 * (.46 + .54 * n2))
            # Keep only a gentle shaded pocket around the middle gully, opening bright again toward x=162!
            low = wp.smoothstep(139., 145., x) * (1. - wp.smoothstep(149., 156., x))
            col = f.lerp3(col, f.hex_rgb("31462e"), low * .34)
            apron_bright = wp.smoothstep(148., 158., x)
            col = f.lerp3(col, f.hex_rgb("66823b"), apron_bright * .38 * (.45 + .55 * n1))
            waste = wp.smoothstep(.66, .92, n1 * .70 + n2 * .30)
            col = f.lerp3(col, f.hex_rgb("5a3d28"), waste * (.42 * (1. - 0.45 * apron_bright)))

        # Walkable compacted road strip (-0.35 <= y <= 0.92, x >= 62.5): unmistakably trodden ochre-brown earth!
        if x >= 62.35:
            road_m = (1.0 - wp.smoothstep(0.30, 0.92, abs(y - 0.18))) * wp.smoothstep(62.35, 63.4, x)
            wet_hollow = exp(-((x - 71.2) / 4.2) ** 2) + .26 * exp(-((x - 147.0) / 5.5) ** 2)
            tread = f.lerp3(soil_path, soil_wet, 0.68 * wet_hollow)
            tread = f.lerp3(tread, soil_sun, 0.56 * sun_glade_weight(x, y))
            col = f.lerp3(col, tread, road_m * 0.88)

        # Damp creek depression behind hollow/bridge: cool dark moss & silt
        if z < -1.1 and y > 2.2:
            wet_t = wp.smoothstep(-0.9, -2.5, z)
            col = f.lerp3(col, f.hex_rgb("2c3c2f"), wet_t * 0.72)

        # Fresh wolf trail scar cutting through Stage 2 grass/flowers -> dark disturbed mud!
        w_fresh = wolf_scar_weight(x, y)
        if w_fresh > 0.02:
            strength = .78 + .20 * wp.smoothstep(114., 121., x)
            col = f.lerp3(col, f.hex_rgb("2d2218"), w_fresh * strength)
        w_old = wolf_old_track_weight(x, y)
        if w_old > 0.02:
            col = f.lerp3(col, f.hex_rgb("372c22"), w_old * 0.55)

        return (col[0], col[1], col[2], 1.0)

    build_terrain_mesh(bg["Earth"], xs_bg, ys_bg, wp.valley_terrain_z, earth_bg_col, undercut=False)

    # Foreground undercut bank (starts cleanly at x=62.55 so bridge arch & deck stay 100% clean!)
    xs_fg = ground_columns(62.55)
    ys_fg = wp.FG_DEPTHS

    def earth_fg_col(x, y, z):
        lip = wp.near_lip_y(x)
        n1 = 0.5 + 0.5 * sin(x * 1.15 + y * 2.1)
        sod = f.lerp3(f.hex_rgb("3a4d28"), f.hex_rgb("596a35"), n1)
        loam = f.lerp3(f.hex_rgb("3a2c20"), f.hex_rgb("251e18"), wp.clamp((lip - y) / 2.2))
        deep = f.hex_rgb("141718")
        # Grassy mossy rim right above lip, stratified dark umber loam below!
        if y >= lip - 0.12:
            t = wp.smoothstep(lip - 0.12, -0.35, y)
            col = f.lerp3(loam, sod, 0.25 + 0.75 * t)
        else:
            d_t = wp.clamp((lip - 0.12 - y) / 2.8)
            # Subtle geological root-erosion strata bands
            strata = 0.5 + 0.5 * sin(z * 5.2 + x * 0.45)
            col = f.lerp3(loam, deep, d_t * 0.78)
            col = f.lerp3(col, f.hex_rgb("473626"), 0.18 * strata * (1.0 - d_t))
        return (col[0], col[1], col[2], 1.0)

    build_terrain_mesh(fg["Earth"], xs_fg, ys_fg, wp.valley_terrain_z, earth_fg_col, undercut=True)

    # 2. EAST BRIDGE ABUTMENT BURIAL (x = 62.35 .. 66.8 m, matching ref02/ref03/ref01 — deeply embedded & warm dark granite!)
    abut_tint = (0.29, 0.25, 0.22)
    # Back stepped wing-wall courses tapering down into the mossy earth bank (1 : 3.2 run!)
    for i in range(8):
        t = i / 7.0
        sx = 62.40 + t * 4.2
        sz = wp.road_z(sx) - 0.14 - 0.30 * t
        add_granite(bg["Stone"], Vector((sx, 1.16 + 0.32 * t, sz)),
                    Vector((0.58, 0.46, 0.34 - 0.09 * t)), (0.03, -0.10 * t, 0.12 * t), rng, bg_footprints, 2, abut_tint)
        add_granite(bg["Stone"], Vector((sx - 0.1, 2.65 + 0.65 * t, sz - 0.85 - 0.30 * t)),
                    Vector((0.78, 0.66, 0.52)), (0.08, 0.12, u(-0.4, 0.4)), rng, bg_footprints, 2, (0.30, 0.28, 0.24))

    # Camera-facing abutment stones deeply tucked into damp earth & ferns EAST of x=62.55 (never pale/floating!)
    for bx, by, bz, bsx, bsy, bsz in [
        (62.88, -0.62, 1.34, 0.64, 0.54, 0.44),
        (63.48, -0.78, 0.88, 0.76, 0.60, 0.50),
        (64.25, -0.92, 0.52, 0.84, 0.64, 0.48),
        (65.15, -1.04, 0.22, 0.76, 0.58, 0.44),
        (63.15, -1.16, 0.05, 0.92, 0.68, 0.58),
    ]:
        add_granite(fg["Stone"], Vector((bx, by, bz)), Vector((bsx, bsy, bsz)),
                    (0.05, -0.12, u(-0.3, 0.3)), rng, fg_footprints, 2, abut_tint)

    # Half-buried flat bridge flagstones tapering out into dirt road (ref01!)
    for cx, cy, cw in [(62.75, 0.12, 0.46), (63.30, -0.08, 0.42), (63.88, 0.24, 0.38),
                       (64.52, -0.04, 0.34), (65.18, 0.20, 0.30), (65.85, 0.05, 0.24)]:
        add_granite(bg["Stone"], Vector((cx, cy, wp.road_z(cx) - 0.09)),
                    Vector((cw, cw * 0.78, 0.10)), (0.0, -0.09, u(-0.3, 0.3)), rng, bg_footprints, 1, abut_tint)

    # 3. SOLID PLAYABLE DARTMOOR GRANITE BOULDERS (x=74.95..81.15 m) — brought forward to Y=0.0m & walkable!
    shoulder_tint = (0.33, 0.31, 0.28)
    for x0, x1, z_top, y_front, y_back in wp.SHOULDER_BOULDERS:
        add_walkable_boulder(bg["Stone"], x0, x1, z_top, y_front, y_back, rng, bg_footprints, shoulder_tint)

    # Stage 2 slope granite ledges (no taller non-walkable backing blocks behind the 3 climbable monoliths!)
    for rx, ry, rsx, rsy, rsz, ryaw in [
        (86.2, 5.2, 1.45, 1.05, 0.65, -0.14),
        (98.4, 4.6, 1.65, 1.15, 0.76, -0.18),
        (102.2, 2.7, 1.55, 1.05, 0.72, -0.22),
        (108.4, 3.8, 1.75, 1.15, 0.82, 0.15),
    ]:
        rz = wp.valley_terrain_z(rx, ry)
        add_granite(bg["Stone"], Vector((rx, ry, rz + rsz * 0.10)),
                    Vector((rsx, rsy, rsz)), (0.05, -ryaw, u(-0.22, 0.22)), rng, bg_footprints, 2, (0.30, 0.28, 0.26))
        for _ in range(4):
            px = rx + u(-rsx * 1.0, rsx * 1.0)
            py = max(1.65, ry - u(0.3, 1.1))
            add_granite(bg["Stone"], Vector((px, py, wp.valley_terrain_z(px, py) - 0.06)),
                        Vector((u(0.22, 0.50), u(0.18, 0.42), u(0.14, 0.32))),
                        (u(-0.2, 0.2), u(-0.2, 0.2), u(-0.6, 0.6)), rng, bg_footprints, 1, (0.30, 0.28, 0.26))

    # Grounded granite rubble wedges anchoring the front base of the climbable monoliths
    for rx, ry, rsx, rsy, rsz in [
        (74.85, 0.72, 0.58, 0.42, 0.34),
        (76.45, 0.62, 0.64, 0.45, 0.38),
        (78.55, 0.68, 0.72, 0.48, 0.42),
        (81.25, 0.88, 0.62, 0.45, 0.34),
    ]:
        add_granite(bg["Stone"], Vector((rx, ry, wp.valley_terrain_z(rx, ry) - 0.04)),
                    Vector((rsx, rsy, rsz)), (0.04, -0.14, u(-0.3, 0.3)), rng, bg_footprints, 1, (0.31, 0.29, 0.26))

    # Foreground bedrock ribs deeply embedded (kept clear of rock-shoulder path base at x=75..81m!)
    for rx, ry, rsx, rsy, rsz in [
        (91.2, -0.95, 1.15, 0.65, 0.46),
        (103.6, -0.88, 1.25, 0.68, 0.48),
    ]:
        add_granite(fg["Stone"], Vector((rx, ry, wp.road_z(rx) - 0.78)),
                    Vector((rsx, rsy, rsz)), (0.06, -0.20, u(-0.25, 0.25)), rng, fg_footprints, 2, (0.28, 0.26, 0.23))

    # 4. HERO TREES & FOREST CANOPY (Multi-level gnarled Dartmoor oaks & pale birches!)
    # A) Bridge east abutment shoulder tree (ref02 Hisley Bridge — graceful lean over bridge apron, open below for whiteflower tease!)
    grow_full_tree(bg, 66.2, 2.75, wp.valley_terrain_z(66.2, 2.75), 13.8, 0.44, -1.4, 0.4, rng, bg_footprints,
                   pale=False, close=True,
                   custom_boughs=[(0.46, -4.4, -0.5, 1.2, 0.52, 1.55), (0.62, 3.2, 0.8, 1.5, 0.44, 1.45)])
    # B) Stage 1 wet hollow arching mossy oak (behind path at y=3.2 m — creates intimate shade & canopy compression!)
    grow_full_tree(bg, 70.6, 3.45, wp.valley_terrain_z(70.6, 3.45), 13.4, 0.52, 1.1, -0.3, rng, bg_footprints,
                   pale=False, close=True,
                   custom_boughs=[(0.38, -3.6, -0.4, 0.8, 0.50, 1.50), (0.48, 4.2, 0.5, 1.1, 0.48, 1.55)])
    # C) Rock shoulder guardian oak (set slightly back at y=4.35m with high boughs for clean standing headroom atop Stone 2!)
    grow_full_tree(bg, 77.8, 4.35, wp.valley_terrain_z(77.8, 4.35), 15.8, 0.58, -0.8, 0.4, rng, bg_footprints,
                   pale=False, close=True,
                   custom_boughs=[(0.48, 4.2, -0.4, 1.1, 0.52, 1.65), (0.58, -3.6, 0.4, 1.3, 0.48, 1.50)])
    # D) SIGNATURE LEANING VETERAN OAK framing top of Stage 2 Whiteflower Amphitheater!
    # Rooted at X=102.6, Y=3.3; leans strongly leftward (-5.0 m) with gnarled overhanging mossy bough framing X=88..102 m!
    grow_full_tree(bg, 102.6, 3.3, wp.valley_terrain_z(102.6, 3.3), 13.8, 0.78, -5.0, -0.4, rng, bg_footprints,
                   pale=False, close=True,
                   custom_boughs=[
                       (0.36, -11.4, -0.6, 1.1, 0.60, 1.85),   # Iconic upper-frame sweeping mossy bough!
                       (0.52, -7.8, 1.1, 2.2, 0.48, 1.65),
                       (0.58, 5.2, 0.7, 2.4, 0.46, 1.60),
                   ])
    # E) Saddle oak at the entrance to the eastern glade
    grow_full_tree(bg, 112.6, 2.65, wp.valley_terrain_z(112.6, 2.65), 14.5, 0.64, -2.1, -0.2, rng, bg_footprints,
                   pale=False, close=True,
                   custom_boughs=[(0.42, -4.8, -0.4, 1.2, 0.52, 1.65), (0.55, 3.6, 0.6, 1.6, 0.45, 1.50)])

    # F) Midground & distant woodland trunks (mix of pale spring birches & mature oaks, leaving a clear
    #    diagonal canopy sun-gap above X=88..97 m so morning light floods the whiteflower amphitheater!)
    grove_trees = [
        (63.4, 7.6, 14.5, 0.25, 1.0, True),
        (68.2, 8.8, 15.6, 0.46, -1.2, False),
        (73.2, 9.5, 16.0, 0.28, 0.8, True),
        (75.5, 12.2, 17.0, 0.52, -1.4, False),
        (82.4, 8.5, 15.2, 0.27, 0.9, True),
        (84.6, 11.4, 16.5, 0.48, -0.8, False),
        (87.2, 14.2, 17.5, 0.30, 1.1, True),
        # Deliberate sunlit glade window across X=89..97 at close/mid Y (only distant airy birches!)
        (91.4, 17.5, 16.5, 0.28, -0.7, True),
        (95.8, 18.8, 17.2, 0.31, 0.9, True),
        (98.2, 13.5, 16.8, 0.50, -1.1, False),
        (106.5, 8.4, 15.8, 0.46, 0.8, False),
        (109.2, 11.8, 16.4, 0.29, -0.9, True),
        (115.5, 6.5, 15.2, 0.52, -1.2, False),
        (118.8, 10.5, 16.5, 0.44, 0.6, False),
        (122.4, 7.5, 15.0, 0.30, -0.8, True),
    ] + [
        (u(63.0, 125.0), u(16.0, 34.0), u(13.0, 21.0), u(0.20, 0.56), u(-2.2, 2.2), rng.random() < 0.38)
        for _ in range(36)
    ]
    for tx, ty, th, tr, tl, is_birch in grove_trees:
        tz = wp.valley_terrain_z(tx, ty)
        if tz < -1.8:
            continue
        grow_full_tree(bg, tx, ty, tz, th, tr, tl, u(-0.4, 0.4), rng, bg_footprints,
                       pale=is_birch, close=(ty < 14.0))

    # 5. STORYTELLING WOODLAND FEATURES:
    # A) Mossy fallen log on Stage 2 flower slope (directly inspired by ref06_anemone_slope_backlight.jpg!)
    log_pts = []
    for i in range(11):
        lx = 89.8 + i * 0.66
        ly = 3.85 - 0.14 * i + 0.08 * sin(i * 0.9)
        lz = wp.valley_terrain_z(lx, ly) + 0.22
        log_pts.append(Vector((lx, ly, lz)))
    f.add_organic_tube(bg["Oak"], log_pts, [0.34 - 0.018 * i for i in range(11)], 9,
                       f.hex_rgb("654c38"), 0.45, 0.95, rng, ridge_amp=0.08)
    bg_footprints.append((log_pts[5], 2.2))
    # Moss cushion tufts along top of fallen log
    for idx_m in (2, 4, 6, 8):
        p = log_pts[idx_m] + Vector((0, 0, 0.24))
        f.add_storybook_shrub(bg["Hazel"], p, 0.42, 0.32, 0.20, f.hex_rgb("688639"), rng, lobes=2)

    # B) Loose pine-bark / exposed root shelf in Stage 1 hollow (x=72.0..73.6, y=1.3..2.0 — where OLD wolf tracks vanish!)
    bark_pts = [Vector((71.9 + i * 0.34, 1.55 + 0.18 * sin(i * 0.8), wp.valley_terrain_z(71.9 + i * 0.34, 1.55) + 0.14)) for i in range(6)]
    f.add_organic_tube(bg["Oak"], bark_pts, [0.22, 0.24, 0.20, 0.16, 0.12, 0.06], 7,
                       f.hex_rgb("7a573e"), 0.45, 0.95, rng, ridge_amp=0.11)
    # Upturned dark roots arching over the saddle between the two glades
    for k in range(4):
        rx0 = 110.8 + k * 0.68
        rpts = [Vector((rx0 + 0.35 * i, 1.45 + 0.42 * sin(i * 0.7), wp.valley_terrain_z(rx0 + 0.35 * i, 1.5) + 0.15 + 0.55 * sin(pi * i / 6.0))) for i in range(7)]
        f.add_organic_tube(bg["Oak"], rpts, [0.19 - 0.025 * i for i in range(7)], 7,
                           f.hex_rgb("563e2e"), 0.45, 0.95, rng, ridge_amp=0.09)

    # C) Foreground Undercut Horizontal Snaking Root Webs (ref10 River Wharfe — organic hugging curves, ZERO straight spikes!)
    def add_snaking_root_web(cx, span_x, rad0, n_strands):
        for s_idx in range(n_strands):
            side = -1.0 if s_idx % 2 == 0 else 1.0
            pts, rads = [], []
            length = span_x * u(0.65, 1.15)
            phase = u(0, tau)
            drop = u(0.45, 0.95)
            for i in range(13):
                t = i / 12.0
                px = cx + side * length * t
                lip_here = wp.near_lip_y(px)
                # Snake horizontally right along the undercut sod lip, dipping gently down & tucking back into loam!
                py = wp.lerp(-0.46, lip_here - 0.18, sin(t * pi * 0.78)) - 0.14 * sin(t * pi * 2.2 + phase)
                surf_z = wp.valley_terrain_z(px, py)
                arch = 0.20 * sin(t * pi) * (1.0 - 0.5 * t) + 0.08 * sin(t * 9.0 + phase)
                pz = surf_z + arch - drop * (t ** 1.9) * 0.35
                pts.append(Vector((px, py, pz)))
                rads.append(max(0.025, rad0 * (1.08 - 0.86 * t) * (0.85 + 0.25 * sin(t * 8.0))))
            f.add_organic_tube(fg["Oak"], pts, rads, 7, f.hex_rgb("594230"), 0.45, 0.95, rng, ridge_amp=0.11)
            # Daughter rootlet forking horizontally off mid-root
            p_mid = pts[5]
            sub_pts = []
            for j in range(7):
                u2 = j / 6.0
                sx = p_mid.x + side * length * 0.38 * u2
                sy = p_mid.y - 0.22 * sin(u2 * pi * 0.8)
                sz = wp.valley_terrain_z(sx, sy) + 0.06 * sin(u2 * pi) - 0.38 * (u2 ** 1.4)
                sub_pts.append(Vector((sx, sy, sz)))
            f.add_organic_tube(fg["Oak"], sub_pts, [max(0.018, rad0 * 0.42 * (1.0 - 0.8 * j / 6.0)) for j in range(7)],
                               5, f.hex_rgb("4f3b2c"), 0.45, 0.95, rng, ridge_amp=0.09)
            # Graceful low fern sprig tucked beneath root arch (replaces uniform round moss puffs; keeps boots 100% clear!)
            if s_idx == 0 and abs(cx - 95.4) > 1.0:
                add_fern_tuft(fg["Fern"], pts[5] + Vector((0, -0.06, -0.06)), u(0.42, 0.64), rng, lean_bias=side * 0.3)

    for rx, span, rad, ns in [
        (67.8, 2.8, 0.19, 3),
        (71.2, 2.6, 0.17, 3),
        (77.4, 2.2, 0.16, 2),
        (89.6, 3.2, 0.21, 3),
        (95.4, 2.4, 0.15, 2),
        (100.8, 3.5, 0.24, 4),
        (107.6, 2.5, 0.17, 2),
    ]:
        add_snaking_root_web(rx, span, rad, ns)

    # Graceful draping ferns knitting the East Bridge Abutment stone-to-soil seam (x=62.6..65.5 m)
    for mx, my, mk in [(62.85, -0.64, 0.54), (63.55, -0.78, 0.62), (64.45, -0.90, 0.56), (65.25, -0.98, 0.48)]:
        mz = wp.valley_terrain_z(mx, my) - 0.04
        add_fern_tuft(fg["Fern"], Vector((mx, my, mz)), mk * 1.35, rng, lean_bias=0.35)

    # 6. LUSH SHRUBS, FERNS & GRASS BLADES (ecological zoning: damp hollow = thick moss/ferns; rock crevices = ferns!)
    # Low woodland shrubs (Hazel) tucked around rocks, back slope, and east bridge flank (NEVER blocking path!)
    for i in range(105):
        tx = u(63.2, 122.0)
        ty = u(1.6, 22.0)
        # Keep bridge-east whiteflower tease & Stage 2 main sunlit flower carpet open!
        if 63.0 <= tx <= 66.8 and ty < 4.5:
            continue
        if 86.0 <= tx <= 101.0 and ty < 5.5 and rng.random() < 0.72:
            continue
        tz = wp.valley_terrain_z(tx, ty)
        if tz < -2.0:
            continue
        k = u(0.35, 1.05)
        f.add_storybook_shrub(bg["Hazel"], (tx, ty, tz + 0.14 * k), k, k * 0.76, k * u(0.45, 0.84),
                              f.hex_rgb(rng.choice(["6a8240", "556e38", "84984e"])), rng, lobes=2)

    # 3D Woodland Ferns: concentrated at east bridge boulders, Stage 1 damp hollow, rock crevices, fallen log & FG lip!
    fern_spots = []
    # Bridge abutment boulders & hollow wet verge
    for _ in range(42):
        fx = u(62.8, 76.2)
        fy = u(0.85, 5.2)
        fern_spots.append((bg["Fern"], fx, fy, u(0.55, 1.05)))
    # Granite shoulder & fallen log crevices
    for _ in range(34):
        fx = u(75.5, 108.5)
        fy = u(1.1, 6.8)
        if 86.5 <= fx <= 99.5 and fy < 3.2 and rng.random() < 0.65:
            continue
        fern_spots.append((bg["Fern"], fx, fy, u(0.50, 0.95)))
    # Foreground undercut bank lip ferns (Layer 2 — lush draping damp overhang!)
    for _ in range(74):
        fx = u(62.8, 113.8)
        lip = wp.near_lip_y(fx)
        fy = u(lip - 0.28, -0.44)
        fern_spots.append((fg["Fern"], fx, fy, u(0.54, 1.02)))
    for acc_f, fx, fy, fsc in fern_spots:
        fz = wp.valley_terrain_z(fx, fy) - 0.04
        add_fern_tuft(acc_f, Vector((fx, fy, fz)), fsc, rng, lean_bias=0.25 if acc_f is fg["Fern"] else 0.0)

    # Fine grass / woodrush blades edging the compacted road & moss slopes (matching post_forest.py!)
    for acc_g, y_lo, y_hi, count in [(bg["Earth"], 0.65, 14.5, 620), (fg["Earth"], -1.35, -0.36, 260)]:
        for _ in range(count):
            gx = u(62.8, 116.0)
            gy = u(y_lo, y_hi)
            if acc_g is fg["Earth"] and gy < wp.near_lip_y(gx) - 0.15:
                continue
            gz = wp.valley_terrain_z(gx, gy) - 0.04
            for _b in range(4):
                bx, by = gx + u(-0.35, 0.35), gy + u(-0.28, 0.28)
                bz = wp.valley_terrain_z(bx, by) - 0.04
                bh = u(0.14, 0.42)
                a = u(0, tau)
                bw = u(0.018, 0.042)
                dx, dy = cos(a) * bw, sin(a) * bw
                c_lo = (0.10, 0.16, 0.07, 0.55)
                c_hi = rng.choice([(0.34, 0.44, 0.15, 0.95), (0.48, 0.49, 0.21, 1.0), (0.24, 0.36, 0.11, 0.90)])
                l_v = acc_g.add_vert((bx - dx, by - dy, bz))
                r_v = acc_g.add_vert((bx + dx, by + dy, bz))
                t_v = acc_g.add_vert((bx + dy * bh * 14.0, by - dx * bh * 14.0, bz + bh * u(0.5, 1.0)))
                acc_g.add_face([l_v, r_v, t_v], [(0, 0)] * 3, [c_lo, c_lo, c_hi], [(0, -0.2, 0.98)] * 3)

    # 7. WHITE WOOD ANEMONES (Delicate 3-LOD Sculpted Colonies + Bridge-East Tease + Unmistakable Crushed Wolf Scar!)
    # A) Hero East-Abutment Backlit Tease Cluster (x = 62.9..66.7 m, y = 0.78..4.3 m — inviting sparkle from Bridge middle!)
    for _ in range(20):
        cx = u(63.0, 66.4)
        cy = u(0.95, 3.85)
        if rng.random() > anemone_density(cx, cy) * 1.25:
            continue
        for _k in range(rng.randint(6, 9)):
            fx = cx + u(-0.42, 0.42)
            fy = max(0.76, cy + u(-0.36, 0.36))
            fz = wp.valley_terrain_z(fx, fy) - 0.02
            add_anemone_stem(bg["Flower"], Vector((fx, fy, fz)), u(0.26, 0.40), u(1.02, 1.34), rng, crushed=0.0, hero=True)

    # B) Stage 1 Damp Hollow Sparse Hints (quiet ~18 delicate blooms before the reveal!)
    for _ in range(18):
        fx = u(67.8, 74.8)
        fy = u(1.05, 4.2)
        fz = wp.valley_terrain_z(fx, fy) - 0.02
        add_anemone_stem(bg["Flower"], Vector((fx, fy, fz)), u(0.22, 0.32), u(0.88, 1.12), rng, crushed=0.0, hero=True)

    # C) Stage 2 Grand Whiteflower Amphitheater (Delicate tight rhizome colonies, leaving mossy gaps & clean wolf scar!)
    # 1) Near-verge & mid-slope hero colonies (Y = 0.78 .. 6.2 m)
    for _ in range(205):
        cx = u(83.5, 109.2)
        cy = u(0.84, 6.2)
        dens = anemone_density(cx, cy)
        if rng.random() > dens:
            continue
        n_clump = rng.randint(6, 12)
        for _k in range(n_clump):
            fx = cx + u(-0.56, 0.56)
            fy = max(0.76, cy + u(-0.48, 0.48))
            if wolf_scar_weight(fx, fy) > 0.38:
                continue
            fz = wp.valley_terrain_z(fx, fy) - 0.02
            add_anemone_stem(bg["Flower"], Vector((fx, fy, fz)),
                             u(0.22, 0.40), u(0.96, 1.32), rng, crushed=0.0, hero=(fy < 3.8))

    # 2) Explicit crushed-flower ribbon along the fresh wolf trail cutting visibly across Stage 2 (x = 86.5..100.8 m)!
    for i in range(58):
        fx = 86.5 + i * 0.245 + u(-0.10, 0.10)
        fy = max(0.76, wolf_fresh_y(fx) + u(-0.48, 0.48))
        fz = wp.valley_terrain_z(fx, fy) - 0.02
        add_anemone_stem(bg["Flower"], Vector((fx, fy, fz)), u(0.24, 0.36), u(0.95, 1.20), rng, crushed=u(0.78, 1.0), hero=True)

    # 3) Mid-to-Far Amphitheater Rising Terraces (Y = 6.2 .. 15.8 m — delicate sunlit drifts, NOT giant squares!)
    for _ in range(155):
        cx = u(82.8, 111.5)
        cy = u(6.0, 15.8)
        dens = anemone_density(cx, cy)
        if rng.random() > dens * 1.1:
            continue
        n_clump = rng.randint(5, 9)
        for _k in range(n_clump):
            fx = cx + u(-0.78, 0.78)
            fy = cy + u(-0.72, 0.72)
            fz = wp.valley_terrain_z(fx, fy) - 0.02
            add_anemone_stem(bg["Flower"], Vector((fx, fy, fz)),
                             u(0.24, 0.40), u(1.02, 1.38), rng, crushed=0.0, hero=False)

    # 4) Foreground Path-Lip Hero Anemones (Layer 2, Y = -1.08 .. -0.44 m — delicate nodding stars!)
    for _ in range(42):
        cx = u(84.2, 106.5)
        cy = u(-1.00, -0.46)
        if cy < wp.near_lip_y(cx) + 0.12:
            continue
        if rng.random() > anemone_density(cx, cy) * 1.35:
            continue
        for _k in range(rng.randint(3, 5)):
            fx = cx + u(-0.36, 0.36)
            fy = wp.clamp(cy + u(-0.18, 0.18), wp.near_lip_y(fx) + 0.10, -0.44)
            fz = wp.valley_terrain_z(fx, fy) - 0.02
            add_anemone_stem(fg["Flower"], Vector((fx, fy, fz)), u(0.20, 0.30), u(0.86, 1.12), rng, crushed=0.0, hero=True)

    # 8. WOLF PAW-PRINT TRAILS (Fresh rightward into Stage 2 + Older faded trail ending at hollow root/bark!)
    # Fresh tracks (stride ~1.15 m, slight alternating left/right gait)
    wx = 66.2
    step_i = 0
    while wx < 110.8:
        wy = wolf_fresh_y(wx) + (0.11 if step_i % 2 == 0 else -0.11)
        dy = wolf_fresh_y(wx + 0.4) - wolf_fresh_y(wx - 0.4)
        yaw = math.atan2(dy, 0.8)
        add_wolf_paw_print(bg["Track"], wx, wy, yaw, fresh=True)
        wx += u(0.95, 1.35)
        step_i += 1
    # Older faded tracks branching into Stage 1 hollow root/pine-bark shelf (x = 69.5..73.2 m)
    for k in range(5):
        t = k / 4.0
        ox = wp.lerp(69.5, 73.1, t)
        oy = wp.lerp(0.32, 1.48, t) + (0.08 if k % 2 else -0.08)
        add_wolf_paw_print(bg["Track"], ox, oy, 0.32, fresh=False)

    eastern_meadow(bg, fg, bg_footprints, fg_footprints)
    prop_objs = build_interactive_props(col_bg, bg, fg, bg_footprints)

    # 9. BAKE CONTACT AMBIENT OCCLUSION ONTO BOTH TERRAIN LAYERS
    bake_contact_ao(bg["Earth"], bg_footprints)
    bake_contact_ao(fg["Earth"], fg_footprints)

    # 10. SPATIALLY CHUNK & EXPORT GLBs + EDITABLE .BLEND + INTERACT METADATA
    bg_objs = chunk_parts(bg, col_bg, "bg") + prop_objs
    fg_objs = chunk_parts(fg, col_fg, "fg")

    f.export_objects(bg_objs, OUT_GLB / "whiteflower_pass_bg.glb")
    f.export_objects(fg_objs, OUT_GLB / "whiteflower_pass_fg.glb")
    INTERACT.export_json(OUT_GLB / "whiteflower_interact.json")

    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "art/whiteflower_pass.blend"), compress=True)
    print(f"WHITEFLOWER_PASS_BUILD_OK bg_chunks={len(bg_objs)} fg_chunks={len(fg_objs)} props={len(prop_objs)}")


if __name__ == "__main__":
    build_scene()
