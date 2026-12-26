"""Blender 5.2 generator for the Earlier Act I 3D Midground:
- Pasture & Cottage Yard Hedgerow Copses (X = 18..66 m, keeping sheep & windmill unobstructed!)
- Forest Entry & Wolf Encounter Morning Woodland (X = 64..128 m, replacing grove_entry1/2 & grove1/2!)
  with natural micro-undulation, tree-root mounds/recesses + mossy contact color, calm sage-olive
  tonality (no fluorescent flat planes), quiet character breathing clearings, and organic clustered
  long/short grass islands, fallen-leaf dabs & sparse wildflowers!
- Fork Overlook Valley-Edge Shrubs (X = 126..147 m, keeping Grandma's overlook vista 100% open!)

Run:
  & 'D:\\Install\\blender\\blender.exe' -b --factory-startup --python-exit-code 17 -P tools/dawn_midground_early.py

Produces:
  - art/dawn_midground_early.blend (editable Blender 5.2 source)
  - godot_project/opening/midground/assets/early_*.glb
  - godot_project/opening/midground/assets/early_flora_scatter.json
"""
import json
import math
from math import cos, exp, pi, sin, sqrt, tau
from pathlib import Path
import random
import sys
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from dawn_midground_forest import (
    MeshAccumulator,
    OUT_ASSETS,
    ROOT,
    add_storybook_shrub,
    add_storybook_tree,
    build_terrain_strip,
    clamp,
    clear_scene,
    export_objects,
    get_or_create_collection,
    hex_rgb,
    lerp,
    lerp3,
    make_preview_material,
    smoothstep,
    tree_root_field,
)

OUT_BLEND = ROOT / "art/dawn_midground_early.blend"

EARLY_ROAD = [
    (-1200, 0), (175, 0), (355, 80), (690, 80), (1040, 110), (1350, 110),
    (1660, 42), (1980, 12), (2220, 12), (2550, 100), (2880, 100), (3240, -16),
    (3550, -70), (3950, -70), (4260, 24), (4740, 87), (4930, 87), (5180, 190),
    (5410, 190), (5620, 90), (5890, 43), (6220, -70), (6410, -95), (6570, -88),
    (6750, -142), (6850, -149), (6980, -115), (7180, -42), (7370, -23), (7520, 26),
    (7620, 30), (7810, -29), (8010, -48), (8210, -27), (8440, 22), (8620, 30),
    (8900, -23), (9030, -22), (9250, 40), (10200, 40), (10410, 40), (10760, 94),
    (10940, 94), (11240, 38), (11690, 38), (12050, -38), (12410, -38),
    (12750, 14), (14000, 14), (14390, 14), (14730, 60),
]


def early_road_z(x_m):
    x2 = x_m * 100.0
    if x2 <= EARLY_ROAD[0][0]:
        return -EARLY_ROAD[0][1] / 100.0
    for i in range(1, len(EARLY_ROAD)):
        x0, y0 = EARLY_ROAD[i - 1]
        x1, y1 = EARLY_ROAD[i]
        if x2 <= x1:
            t = (x2 - x0) / max(1.0, (x1 - x0))
            return -(y0 + (y1 - y0) * t) / 100.0
    return -EARLY_ROAD[-1][1] / 100.0


def early_near_z(x_m, depth_y, root_trees=None, shrub_spots=None):
    """Layer 1 morning woodland & valley-edge terrain (X = 64..147 m, depth 1.15..9.8 m)
    with organic woodland micro-undulation, quiet breathing hollows, and tree-root recesses/mounds.
    """
    r_z = early_road_z(x_m) - 0.16
    entry_w = smoothstep(64.5, 71.5, x_m)
    overlook_dip = smoothstep(123.5, 130.5, x_m) * (1.0 - smoothstep(143.5, 147.0, x_m))

    crest = 1.65 + 0.36 * sin(x_m * 0.11) + 0.22 * cos(x_m * 0.23)
    # Soft sunken mossy woodland glade behind Forest Entry (x=72..77 m) & Wolf Watchstone (x=81..88 m)
    # so there is NEVER a steep bright ramp staring straight into the camera behind the characters!
    entry_hollow = -0.72 * exp(-(((x_m - 74.6) / 3.9) ** 2))
    wolf_hollow = -0.52 * exp(-(((x_m - 84.5) / 4.4) ** 2))
    crest += entry_hollow + wolf_hollow
    crest = lerp(crest, -0.58, overlook_dip)
    crest = lerp(-2.6, crest, entry_w)

    rise_t = smoothstep(1.25, 5.4, depth_y)
    # Multi-frequency organic micro-undulation (gentle woodland bowls, moss hillocks, root swells)
    micro = (
        0.18 * sin(x_m * 0.34 + depth_y * 0.48)
        + 0.11 * cos(x_m * 0.62 - depth_y * 0.68)
        + 0.065 * sin(x_m * 1.18 + depth_y * 1.12)
        + 0.04 * cos(x_m * 1.95 - depth_y * 1.65)
    ) * smoothstep(1.35, 3.0, depth_y)

    z = lerp(r_z, crest, rise_t) + micro

    # Subtle root mounds + shallow collar recesses around every near tree so roots grip soil naturally!
    if root_trees:
        dz_r, _ = tree_root_field(x_m, depth_y, root_trees)
        z += dz_r
    if shrub_spots:
        for sx, sy, srad in shrub_spots:
            dx, dy = x_m - sx, depth_y - sy
            d2 = dx * dx + dy * dy
            r2 = (srad * 1.45) ** 2
            if d2 < r2 * 2.5:
                z += 0.07 * exp(-d2 / max(0.25, r2))

    if depth_y < 1.8:
        z = lerp(z, -2.9, smoothstep(1.8, 1.15, depth_y))
    return z


def early_near_col(x_m, depth_y, root_trees=None, shrub_spots=None):
    """Calm, natural morning woodland sage-olive & shaded moss colors (NO fluorescent lime-green planes!).
    Includes dappled canopy shade, subtle fallen-leaf earth patches, and local root/shrub contact AO.
    """
    p1 = 0.5 + 0.5 * sin(x_m * 0.32 + depth_y * 0.46) * cos(x_m * 0.19 - depth_y * 0.38)
    p2 = 0.5 + 0.5 * sin(x_m * 0.85 - depth_y * 0.72) * cos(x_m * 0.54 + depth_y * 0.91)

    sage_mid = hex_rgb("5f7647")
    olive_soft = hex_rgb("71834c")
    pine_moss = hex_rgb("4c633e")
    leaf_litter = hex_rgb("726844")
    canopy_cool = hex_rgb("465e40")

    base = lerp3(sage_mid, olive_soft, p1 * 0.55)
    # Soft dappled shade patches breaking up any uniform green surface
    dapple = smoothstep(0.32, 0.78, p2)
    base = lerp3(base, pine_moss, dapple * 0.38)

    # Subtle warm fallen-leaf / mossy earth dabs in lower woodland hollows
    litter_w = smoothstep(0.66, 0.94, 0.5 + 0.5 * sin(x_m * 0.58 + depth_y * 0.82)) * smoothstep(1.8, 4.5, depth_y)
    base = lerp3(base, leaf_litter, litter_w * 0.28)

    # Deeper cool forest understory shade
    shade = smoothstep(3.6, 7.6, depth_y)
    col = lerp3(base, canopy_cool, shade * 0.52)

    # Quiet, softly shaded breathing tone right behind Forest Entry & Wolf Watchstone silhouettes
    quiet_entry = exp(-(((x_m - 74.4) / 4.2) ** 2)) * (1.0 - smoothstep(4.2, 7.2, depth_y))
    quiet_wolf = exp(-(((x_m - 84.5) / 4.8) ** 2)) * (1.0 - smoothstep(4.5, 7.5, depth_y))
    quiet_w = clamp(quiet_entry + quiet_wolf, 0.0, 1.0)
    col = lerp3(col, hex_rgb("596f46"), quiet_w * 0.40)

    ao = clamp(0.80 + 0.18 * smoothstep(1.2, 3.2, depth_y) - 0.12 * dapple, 0.62, 0.96)

    # Rich local mossy-earth contact color & AO around tree roots and shrubs!
    if root_trees:
        _, cw = tree_root_field(x_m, depth_y, root_trees)
        if cw > 0.01:
            col = lerp3(col, hex_rgb("485235"), cw * 0.66)
            ao = min(ao, lerp(ao, 0.48, cw))
    if shrub_spots:
        best_sw = 0.0
        for sx, sy, srad in shrub_spots:
            d2 = (x_m - sx) ** 2 + (depth_y - sy) ** 2
            r2 = (srad * 1.15) ** 2
            if d2 < r2 * 2.2:
                sw = exp(-d2 / max(0.2, r2))
                if sw > best_sw:
                    best_sw = sw
        if best_sw > 0.01:
            col = lerp3(col, hex_rgb("445638"), best_sw * 0.45)
            ao = min(ao, lerp(ao, 0.58, best_sw))

    return (col[0], col[1], col[2], ao)


def early_far_z(x_m, depth_y):
    """Layer 2 softer deeper morning forest slope (X = 68..128 m, depth 7.8..18.2 m)."""
    entry_w = smoothstep(67.5, 76.0, x_m)
    exit_w = 1.0 - smoothstep(120.0, 127.5, x_m)
    crest = 3.05 + 0.52 * sin(x_m * 0.085) + 0.28 * cos(x_m * 0.19)
    # Keep soft calm glades behind both Forest Entry and the Grey Wolf!
    crest -= 0.40 * exp(-(((x_m - 74.5) / 4.2) ** 2))
    crest -= 0.48 * exp(-(((x_m - 84.8) / 4.8) ** 2))
    target = lerp(-2.6, crest, entry_w * exit_w)
    z = lerp(-2.2, target, smoothstep(7.8, 13.4, depth_y)) + 0.18 * sin(x_m * 0.25 + depth_y * 0.4)
    return z


def early_far_col(x_m, depth_y):
    patch = 0.5 + 0.5 * sin(x_m * 0.28 + depth_y * 0.45)
    return lerp3(hex_rgb("7f9660"), hex_rgb("96a66a"), patch * 0.50)


def build_early():
    clear_scene()
    rng = random.Random(20261219)

    mat_terrain = make_preview_material("EarlyTerrain", "terrain_forest_meadow.png")
    mat_bark = make_preview_material("EarlyBarkBirch", "bark_birch_mid.png")
    mat_canopy = make_preview_material("EarlyCanopyBirch", "foliage_cluster_birch.png", alpha_clip=True)
    mat_shrub = make_preview_material("EarlyShrub", "foliage_cluster_shrub.png", alpha_clip=True)

    col_near = get_or_create_collection("01_Early_Near")
    col_far = get_or_create_collection("02_Early_Far")

    nt_acc = MeshAccumulator("Terrain_Early_Near", mat_terrain)
    nb_acc = MeshAccumulator("Trunks_Early_Near", mat_bark)
    nc_acc = MeshAccumulator("Canopy_Early_Near", mat_canopy)
    ns_acc = MeshAccumulator("Shrubs_Early_Near", mat_shrub)

    ft_acc = MeshAccumulator("Terrain_Early_Far", mat_terrain)
    fb_acc = MeshAccumulator("Trunks_Early_Far", mat_bark)
    fc_acc = MeshAccumulator("Canopy_Early_Far", mat_canopy)
    fs_acc = MeshAccumulator("Shrubs_Early_Far", mat_shrub)

    # Pre-plan near tree & shrub placements so Terrain_Early_Near sculpts grounded root mounds,
    # shallow root collars, and mossy contact color directly under EVERY trunk & bush!
    # Keep quiet breathing zones around Forest Entry (72..77 m) & Wolf Watchstone (80.5..88.8 m)!
    near_tree_specs = []
    near_tree_xs = [
        68.4, 70.9, 77.6, 79.6,
        # <-- Wolf watchstone open breathing clearing (80.5..88.8 m) -->
        89.5, 92.3, 95.1, 97.7, 100.6, 103.5, 106.3, 109.2,
        112.1, 114.9, 117.7, 120.5, 123.3, 125.6,
    ]
    for tx in near_tree_xs:
        # Stagger depths organically (bringing some trunks gently closer with clear visible roots & some deeper)
        ty = rng.uniform(4.8, 8.0) if not (70.0 < tx < 80.5) else rng.uniform(5.6, 8.2)
        h = rng.uniform(7.2, 9.5)
        r_t = rng.uniform(0.18, 0.29)
        lean_x = rng.uniform(-0.34, 0.34)
        lean_y = rng.uniform(-0.22, 0.22)
        near_tree_specs.append((tx, ty, h, r_t, lean_x, lean_y))

    near_shrub_specs = []
    sx = 67.4
    while sx < 145.5:
        if 72.2 < sx < 76.6:
            # Quiet breathing zone at Forest Entry: push low soft shrub slightly back so Red Riding Hood reads cleanly!
            sy = rng.uniform(5.8, 7.0)
            rad = rng.uniform(0.95, 1.25)
            h_k = 0.56
        elif 81.2 < sx < 88.0:
            # Quiet breathing zone behind Grey Wolf!
            sy = rng.uniform(6.4, 7.4)
            rad = rng.uniform(0.90, 1.15)
            h_k = 0.52
        elif sx >= 127.0:
            sy = rng.uniform(4.2, 7.2)
            rad = rng.uniform(1.30, 1.95)
            h_k = 0.60
        else:
            sy = rng.uniform(4.3, 6.4)
            rad = rng.uniform(1.10, 1.65)
            h_k = 0.68
        near_shrub_specs.append((sx, sy, rad, h_k))
        sx += rng.uniform(2.3, 3.5)

    root_trees = [(t[0], t[1], t[3]) for t in near_tree_specs]
    shrub_spots = [(s[0], s[1], s[2]) for s in near_shrub_specs]

    def e_near_z(x, y):
        return early_near_z(x, y, root_trees, shrub_spots)

    def e_near_col(x, y):
        return early_near_col(x, y, root_trees, shrub_spots)

    # 1. Higher-resolution sculpted morning forest terrain (X = 64..147 m) with root mounds & micro-undulation!
    build_terrain_strip(nt_acc, 64.0, 147.0, 1.15, 9.8, 152, 28, e_near_z, e_near_col)

    # 2. Pasture & Cottage Yard framing hedgerow copses (X = 20..36 m and 59..66 m; leaves windmill & sheep 100% open!)
    pasture_shrubs = [
        (20.5, 4.8, 1.4, 1.1, 0.9), (23.0, 5.2, 1.6, 1.2, 1.05), (25.8, 5.0, 1.5, 1.15, 0.95),
        (33.2, 5.1, 1.45, 1.1, 0.92), (35.8, 5.4, 1.7, 1.25, 1.10),
        (60.2, 4.9, 1.65, 1.2, 1.05), (62.8, 4.6, 1.85, 1.35, 1.20), (65.0, 4.4, 1.75, 1.3, 1.15),
    ]
    for psx, psy, rx, ry, rz in pasture_shrubs:
        psz = early_road_z(psx) + 0.25
        add_storybook_shrub(ns_acc, (psx, psy, psz), rx, ry, rz, hex_rgb("7a9452"), rng, lobes=3)

    # 3. Morning Forest Entry & Hollow Woods Near Trunks (firmly rooted into sculpted root-mounds!)
    for tx, ty, h, r_t, lean_x, lean_y in near_tree_specs:
        tz = e_near_z(tx, ty)
        bcol = lerp3(hex_rgb("8c967e"), hex_rgb("a4a68b"), rng.random())
        lcol = lerp3(hex_rgb("7f9956"), hex_rgb("9cb062"), rng.random())
        add_storybook_tree(
            nb_acc, nc_acc, (tx, ty, tz), h, r_t, bcol, lcol, rng,
            lean_x=lean_x, lean_y=lean_y,
            canopy_scale=0.95, branch_count=4, crown_low_ratio=0.52,
        )

    # Near undergrowth shrubs (grounded slightly -0.08 m into slope so zero hover edges!)
    for sx_i, sy_i, rad, h_k in near_shrub_specs:
        sz_i = e_near_z(sx_i, sy_i) - 0.08
        scol = lerp3(hex_rgb("69854a"), hex_rgb("849b56"), rng.random())
        add_storybook_shrub(ns_acc, (sx_i, sy_i, sz_i), rad * 1.15, rad * 0.85, rad * h_k, scol, rng, lobes=3)

    # 4. Layer 2 deeper morning woodland (X = 67.5..127.5 m, depth 7.8..18.2 m)
    build_terrain_strip(ft_acc, 67.5, 127.5, 7.8, 18.2, 64, 18, early_far_z, early_far_col)

    # Extra misty soft Layer 2 birches deep behind Forest Entry clearing (gives vertical depth like 03_forest_entry!)
    for tx, ty, h, r_t in [(72.6, 13.8, 7.6, 0.21), (75.4, 14.8, 8.2, 0.22)]:
        tz = early_far_z(tx, ty)
        add_storybook_tree(
            fb_acc, fc_acc, (tx, ty, tz), h, r_t, hex_rgb("91a08c"), hex_rgb("88a064"), rng,
            lean_x=rng.uniform(-0.2, 0.2), lean_y=0.0,
            canopy_scale=0.92, branch_count=4, crown_low_ratio=0.55,
        )

    fx = 71.0
    while fx < 124.0:
        if 81.5 < fx < 88.0:
            fx += 3.2
            continue
        fy = rng.uniform(12.2, 16.0)
        fz = early_far_z(fx, fy)
        h = rng.uniform(6.6, 9.2)
        r_t = rng.uniform(0.18, 0.28)
        bcol = hex_rgb("91a08c")
        lcol = hex_rgb("88a064")
        add_storybook_tree(
            fb_acc, fc_acc, (fx, fy, fz), h, r_t, bcol, lcol, rng,
            lean_x=rng.uniform(-0.35, 0.35), lean_y=rng.uniform(-0.2, 0.2),
            canopy_scale=1.00, branch_count=4, crown_low_ratio=0.52,
        )
        fx += rng.uniform(2.9, 4.3)

    sx = 70.0
    while sx < 125.0:
        sy = rng.uniform(11.8, 14.5)
        sz = early_far_z(sx, sy) - 0.08
        rad = rng.uniform(1.25, 2.05)
        add_storybook_shrub(fs_acc, (sx, sy, sz), rad * 1.2, rad * 0.9, rad * 0.72, hex_rgb("7e985d"), rng, lobes=3)
        sx += rng.uniform(2.5, 3.8)

    # 5. Organic Clustered Grass Islands (tall + short clumps), Root Leaf-Litter Dabs & Sparse Wildflowers!
    #    Eliminates uniform grid/queuing and keeps calm breathing glades natural & grounded.
    flora = []

    def append_tuft(gx, gy, row_i, col_i, sc, tint_override=None):
        if not (65.8 <= gx <= 144.8 and 1.55 <= gy <= 6.2):
            return
        gz = e_near_z(gx, gy)
        eps = 0.22
        dzx = (e_near_z(gx + eps, gy) - e_near_z(gx - eps, gy)) / (2 * eps)
        dzy = (e_near_z(gx, gy + eps) - e_near_z(gx, gy - eps)) / (2 * eps)
        tc = e_near_col(gx, gy)
        if tint_override is not None:
            tint = tint_override
        elif row_i == 1 and col_i in (0, 1, 2):
            tint = (0.98, 0.98, 0.96)
        else:
            tint = (
                clamp(tc[0] * 1.22, 0.36, 1.05),
                clamp(tc[1] * 1.20, 0.38, 1.04),
                clamp(tc[2] * 1.22, 0.32, 0.98),
            )
        flora.append({
            "chunk": "early_near",
            "layer": 1,
            "pos": [round(gx, 3), round(gz - 0.05, 3), round(-gy, 3)],
            "slope": [round(dzx, 3), round(dzy, 3)],
            "scale": round(sc, 3),
            "yaw": round(rng.uniform(0, tau), 3),
            "cell": [col_i, row_i],
            "tint": [round(tint[0], 3), round(tint[1], 3), round(tint[2], 3)],
            "phase": round(rng.random(), 3),
        })

    # A) Root-collar tall ferns/grasses + fallen-leaf ochre dabs around EVERY near tree base (hides any trunk seam!)
    for tx, ty, _, r_t, _, _ in near_tree_specs:
        if ty > 6.5:
            continue
        for _ in range(rng.randint(5, 9)):
            ang = rng.uniform(0, tau)
            rr = r_t * rng.uniform(1.6, 4.2)
            gx, gy = tx + cos(ang) * rr, ty + sin(ang) * rr * 0.75
            if rng.random() < 0.36:
                # Warm fallen-leaf / dry sedge litter tuft low against roots
                append_tuft(gx, gy, 1, 3, rng.uniform(0.28, 0.48), tint_override=(0.82, 0.74, 0.54))
            else:
                append_tuft(gx, gy, 0, rng.choice([1, 3]), rng.uniform(0.58, 0.92))

    # Subtle mossy grass/leaf-litter patches hugging the lower Forest Entry slope (no bare light wedge behind boots!)
    for cx, cy in [(72.8, 2.2), (74.3, 2.4), (75.6, 2.1), (76.7, 2.6)]:
        for _ in range(7):
            gx = cx + rng.uniform(-0.65, 0.65)
            gy = cy + rng.uniform(-0.35, 0.45)
            if rng.random() < 0.35:
                append_tuft(gx, gy, 1, 3, rng.uniform(0.28, 0.44), tint_override=(0.82, 0.75, 0.56))
            else:
                append_tuft(gx, gy, 0, rng.choice([0, 1, 3]), rng.uniform(0.36, 0.58))

    # B) Clustered organic grass islands across X = 66.5..144.0 m (alternating tall & short islands + open mossy gaps!)
    cx_cur = 66.8
    while cx_cur < 143.5:
        in_quiet = (72.0 < cx_cur < 77.0) or (81.0 < cx_cur < 88.2)
        # Fewer, softer short islands inside character quiet zones so silhouettes breathe cleanly!
        island_kind = rng.choices(
            ["short_moss", "tall_grass", "leaf_patch", "wildflower"],
            weights=[0.52, 0.14, 0.22, 0.12] if in_quiet else [0.34, 0.32, 0.16, 0.18],
        )[0]
        iy = lerp(1.65, 5.4, rng.random() ** 1.25)
        irad = rng.uniform(0.55, 1.35)
        cnt = rng.randint(4, 9) if in_quiet else rng.randint(7, 15)
        for _ in range(cnt):
            ang = rng.uniform(0, tau)
            rr = (rng.random() ** 0.65) * irad
            gx = cx_cur + cos(ang) * rr * 1.25
            gy = iy + sin(ang) * rr * 0.65
            if island_kind == "tall_grass":
                append_tuft(gx, gy, 0, rng.choice([0, 1, 2, 3]), rng.uniform(0.68, 1.04))
            elif island_kind == "short_moss":
                append_tuft(gx, gy, 0, rng.choice([0, 1, 3]), rng.uniform(0.32, 0.56))
            elif island_kind == "leaf_patch":
                # Subtle fallen-leaf & dry woodland litter clumps breaking up green floor
                append_tuft(gx, gy, 1, 3, rng.uniform(0.26, 0.46), tint_override=(0.84, 0.76, 0.56))
            else:
                # Sparse delicate wildflowers mixed with short grass
                if rng.random() < 0.55:
                    col_i = rng.choices([0, 1, 2], weights=[0.52, 0.36, 0.12])[0]
                    append_tuft(gx, gy, 1, col_i, rng.uniform(0.42, 0.72))
                else:
                    append_tuft(gx, gy, 0, rng.randint(0, 3), rng.uniform(0.36, 0.62))
        cx_cur += rng.uniform(0.85, 1.75) if not in_quiet else rng.uniform(1.15, 2.05)

    (OUT_ASSETS / "early_flora_scatter.json").write_text(json.dumps(flora), encoding="utf-8")

    export_objects([nt_acc.to_blender_object(col_near)], OUT_ASSETS / "early_near_terrain.glb")
    export_objects([nb_acc.to_blender_object(col_near)], OUT_ASSETS / "early_near_trunks.glb")
    export_objects([nc_acc.to_blender_object(col_near)], OUT_ASSETS / "early_near_canopy.glb")
    export_objects([ns_acc.to_blender_object(col_near)], OUT_ASSETS / "early_near_shrubs.glb")

    export_objects([ft_acc.to_blender_object(col_far)], OUT_ASSETS / "early_far_terrain.glb")
    export_objects([fb_acc.to_blender_object(col_far)], OUT_ASSETS / "early_far_trunks.glb")
    export_objects([fc_acc.to_blender_object(col_far)], OUT_ASSETS / "early_far_canopy.glb")
    export_objects([fs_acc.to_blender_object(col_far)], OUT_ASSETS / "early_far_shrubs.glb")

    cam_data = bpy.data.cameras.new("WolfMeet_Camera")
    cam_data.lens_unit = "FOV"
    cam_data.angle_y = math.radians(22.0 / 1.26)
    cam_obj = bpy.data.objects.new("WolfMeet_Camera", cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)
    cam_obj.location = (83.0, -27.78, 3.05)
    cam_obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    bpy.context.scene.camera = cam_obj

    bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND))
    print(f"SAVED {OUT_BLEND} with {len(flora)} flora tufts", flush=True)


if __name__ == "__main__":
    build_early()
