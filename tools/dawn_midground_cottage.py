"""Blender 5.2 generator for the Act I Far-Bank 3D Midground:
Grandma's Distant Cottage, the Three Old Oaks, Low Hazel Hedge, Paddock Fence,
Surveyed Fluvial Riverbanks (tools/dawn_fluvial.py), and Wide Staggered Golden Meadow
(X = 194..268 m, depth d = 4.5..34.0 m, Layer 2).

Run:
  & 'D:\\Install\\blender\\blender.exe' -b --factory-startup --python-exit-code 17 -P tools/dawn_midground_cottage.py

Produces:
  - art/dawn_midground_cottage.blend (editable Blender 5.2 source)
  - godot_project/opening/midground/assets/cottage_*.glb
  - godot_project/opening/midground/assets/cottage_flora_scatter.json
"""
import json
import math
from math import cos, exp, pi, sin, sqrt, tau
from pathlib import Path
import random
import sys
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from dawn_fluvial import MEAN, survey, limits, bed
from dawn_midground_forest import (
    MeshAccumulator,
    OUT_ASSETS,
    ROOT,
    TEX_DIR,
    add_foliage_dome,
    add_organic_tube,
    add_storybook_shrub,
    add_storybook_tree,
    apply_fluvial_bank_color,
    apply_fluvial_bank_z,
    build_terrain_strip,
    clamp,
    clear_scene,
    downs_tx_from_x,
    export_objects,
    fluvial_bank_info,
    get_or_create_collection,
    hex_rgb,
    lerp,
    lerp3,
    make_nonuniform_axis,
    make_preview_material,
    smoothstep,
    tree_root_field,
)

OUT_BLEND = ROOT / "art/dawn_midground_cottage.blend"

# Retreated distant Grandma's cottage world anchor:
# - Deeper in valley (d = 22.80 m -> parallax drops from 0.688 to 0.549, -20.2% lateral shift!)
# - Safely +5.44 m east of surveyed river east bank R(22.80) = 217.96 m
# - Inside DirectionalLight3D 56 m shadow range (27.78 + 24.15 = 51.93 m) & rich warm sunset aerial haze!
COTTAGE_X = 223.90
COTTAGE_Y = 23.20   # Blender +Y (= Godot -Z depth behind bridge axis!)
COTTAGE_Z = 3.62    # Blender +Z (= Godot +Y height up!)

# The Three Old Oaks (all gap >= 3.5 m dry gentle meadow, inside 56 m shadow distance, wide gap beside sun!)
OAK_SPECS = [
    # (dx, depth_y, height, trunk_r, lean_x, canopy_scale, branches)
    (-3.00, 24.20, 3.38, 0.20, -0.15, 0.90, 5),  # Left oak: X=220.90, R(24.2)=217.34 -> gap=+3.56 m!
    (-0.95, 24.85, 4.18, 0.24, -0.10, 0.96, 5),  # Tall center-back oak: frames left/top of red roof with sunlit gap!
    (2.15,  23.85, 3.58, 0.21,  0.18, 0.90, 5),  # Right oak: X=226.05, R(23.85)=217.50 -> gap=+8.55 m!
]

ROOT_TREES = [(COTTAGE_X + dx, dy, r_t) for dx, dy, _, r_t, _, _, _ in OAK_SPECS]

# Subtle short side-track curving softly sideways from Grandma's door toward the eastern paddock (NOT straight to bridge!)
SIDE_TRACK_PTS = [
    (COTTAGE_X + 1.05, COTTAGE_Y - 0.15),
    (COTTAGE_X + 1.85, COTTAGE_Y - 0.35),
    (COTTAGE_X + 2.95, COTTAGE_Y - 0.10),
    (COTTAGE_X + 4.10, COTTAGE_Y + 0.35),
]


def side_track_dist(x_m, depth_y):
    best = 999.0
    for a, b in zip(SIDE_TRACK_PTS, SIDE_TRACK_PTS[1:]):
        ax, ay = a
        bx, by = b
        dx, dy = bx - ax, by - ay
        l2 = dx * dx + dy * dy
        t = clamp(((x_m - ax) * dx + (depth_y - ay) * dy) / max(1e-5, l2))
        px, py = ax + dx * t, ay + dy * t
        d = math.hypot(x_m - px, (depth_y - py) * 1.35)
        if d < best:
            best = d
    return best


def far_hill_z(x_m, depth_y):
    """Wide, gentle golden river-valley meadow extending along the curving river bend (d = 4.5..52 m)
    with at least two staggered golden slope lines and NO steep riverbank cliffs.
    Strictly carved & smoothly joined to tools/dawn_fluvial.py along both surveyed riverbanks.
    """
    gap, _, left_x, right_x, _ = fluvial_bank_info(x_m, depth_y)
    is_west_bank = x_m < (left_x + right_x) * 0.5

    # Low waterside meadow height at gap = 3.8 m (natural gentle continuity above bed(gap=3.8) ~ -0.35 m -> ZERO cliff!)
    shore_meadow_z = 0.25 + 0.35 * smoothstep(10.0, 26.0, depth_y)

    if is_west_bank:
        # Wide, calm, sunlit golden far levee curving along the western shore (matches 13_west_bridge & 14_bridge_center left!)
        # Ridge 1 (front-mid golden levee, d = 14..30 m): rises gently to Z ~ 2.4..2.9 m (y ~ 315..335 px!)
        levee1 = 2.55 + 0.30 * sin(x_m * 0.14 + 0.5) + 0.18 * cos(x_m * 0.27)
        # Soft swale around d = 32 m + gentle second distant golden crest (d = 35..52 m, Z ~ 3.2..3.6 m)
        swale_w = -0.34 * exp(-(((depth_y - 31.5) / 3.0) ** 2))
        levee2 = levee1 + 0.85 * smoothstep(32.5, 46.0, depth_y) * (0.85 + 0.15 * sin(x_m * 0.18))
        # Smooth join into forest_far_woods on far left
        wood_join = 0.40 * smoothstep(198.0, 188.0, x_m) * smoothstep(10.0, 20.0, depth_y)
        undul = 0.12 * sin(x_m * 0.24 + depth_y * 0.30) + 0.06 * cos(x_m * 0.45 - depth_y * 0.40)
        high_z = lerp(0.55, levee2, smoothstep(9.0, 24.0, depth_y)) + swale_w + wood_join + undul
        # Gradual broad bank rise over gap = 3.8..10.5 m (NO steep bank edge!)
        z_meadow = lerp(shore_meadow_z, high_z, smoothstep(3.6, 10.5, gap))
    else:
        # Wide, gentle golden east meadow wrapping smoothly around the curving river bend in TWO+ staggered ridges!
        # Ridge 1 (front-mid wide golden terrace, d = 9..20 m)
        ridge1_h = 1.85 + 0.32 * sin((x_m - 222.0) * 0.15) + 0.18 * smoothstep(226.0, 246.0, x_m)
        ridge1 = lerp(0.30, ridge1_h, smoothstep(8.0, 18.0, depth_y))

        # Staggered sunlit/shaded valley swale (d ~ 20 m) separating Ridge 1 from Ridge 2
        swale_d = 19.8 + 1.4 * sin((x_m - 220.0) * 0.12)
        swale = -0.40 * exp(-(((depth_y - swale_d) / 2.2) ** 2))

        # Ridge 2 (Grandma's gentle knoll & wide distant golden meadow sweeping west behind the river bend!)
        # As d reaches 30..52 m, R(d) curves west to X = 215..200 m so this broad golden meadow fills the left-center horizon!
        east_crest = 3.20 + 0.34 * cos((x_m - 226.0) * 0.10) + 0.24 * smoothstep(236.0, 258.0, x_m)
        bend_meadow = lerp(2.75, east_crest, smoothstep(206.0, 222.0, x_m))
        ridge2_blend = smoothstep(18.5, 25.0, depth_y)
        high_z = lerp(ridge1, bend_meadow, ridge2_blend) + swale

        # Third gentle distant meadow wave behind the cottage (d = 32..52 m)
        high_z += 0.48 * smoothstep(31.0, 48.0, depth_y) * (0.75 + 0.25 * sin(x_m * 0.14))

        # Broad gentle knoll pad pinning Grandma's Cottage flush at COTTAGE_Z = 3.62 m
        knoll_w = exp(-(((x_m - COTTAGE_X) / 5.2) ** 2)) * exp(-(((depth_y - COTTAGE_Y) / 3.2) ** 2))
        high_z = lerp(high_z, COTTAGE_Z, knoll_w * 0.88)

        undul = (
            0.11 * sin(x_m * 0.22 + depth_y * 0.32)
            + 0.06 * cos(x_m * 0.44 - depth_y * 0.46)
        ) * (1.0 - knoll_w * 0.78)
        high_z += undul

        # Gradual broad bank-to-knoll rise over gap = 3.6..9.5 m (eliminates the steep left cliff shoulder at x=600px!)
        # Keep Grandma's knoll & oak footings gently lifted near gap = 3.5..6.5 so oaks sit squarely on level meadow!
        oak_knoll_support = exp(-(((x_m - (COTTAGE_X - 1.5)) / 4.2) ** 2)) * exp(-(((depth_y - 24.0) / 3.4) ** 2))
        climb_t = clamp(smoothstep(3.4, 9.2, gap) + oak_knoll_support * 0.55 * smoothstep(2.4, 4.0, gap), 0.0, 1.0)
        z_meadow = lerp(shore_meadow_z, high_z, climb_t)

        # Subtle grounded root mounds under the Three Old Oaks
        dz_r, _ = tree_root_field(x_m, depth_y, ROOT_TREES)
        z_meadow += dz_r * 0.72

    # Exact fluvial survey carving & wet-bank integration (d >= 0)!
    return apply_fluvial_bank_z(x_m, depth_y, z_meadow)


def far_hill_color(x_m, depth_y):
    """Luminous warm golden-ochre meadow with two-ridge warm/cool depth separation,
    soft warm dusty-pink distant haze harmony, oak root contact color, and wet-bank transition.
    """
    west_mix = smoothstep(194.5, 202.0, x_m)
    meadow_west = hex_rgb("a4a65a")
    meadow_gold = hex_rgb("cfb060")
    meadow_warm = hex_rgb("c49b57")
    swale_shade = hex_rgb("b18a52")
    dusty_pink_mist = hex_rgb("d8ac8c")
    track_cream = hex_rgb("e2c48c")

    patch = 0.5 + 0.5 * sin(x_m * 0.30 + depth_y * 0.42) * cos(x_m * 0.19 - depth_y * 0.34)
    hill_col = lerp3(meadow_west, lerp3(meadow_gold, meadow_warm, patch * 0.48), west_mix)

    # Gentle tonal separation along the swale between Ridge 1 & Ridge 2 so the staggered slope lines read cleanly!
    swale_d = 19.5 + 1.15 * sin((x_m - 220.0) * 0.14)
    swale_w = exp(-(((depth_y - swale_d) / 1.85) ** 2))
    hill_col = lerp3(hill_col, swale_shade, swale_w * 0.34)

    # Soft sunlit lift along Ridge 1 crest & Grandma's knoll
    knoll_sun = exp(-(((x_m - COTTAGE_X) / 5.5) ** 2)) * exp(-(((depth_y - COTTAGE_Y) / 3.5) ** 2))
    hill_col = lerp3(hill_col, hex_rgb("dcc072"), knoll_sun * 0.24)

    # Subtle side track fading sideways from Grandma's door (NOT a hard line toward bridge!)
    td = side_track_dist(x_m, depth_y)
    track_w = (1.0 - smoothstep(0.14, 0.46, td)) * (1.0 - smoothstep(COTTAGE_X + 3.2, COTTAGE_X + 4.3, x_m))
    hill_col = lerp3(hill_col, track_cream, track_w * 0.42)

    # Soft warm dusty-pink/peach atmospheric harmony on the distant ridge (depth > 21 m)
    far_mist = smoothstep(20.5, 33.5, depth_y)
    hill_col = lerp3(hill_col, dusty_pink_mist, far_mist * 0.30)

    ao = clamp(0.86 + 0.14 * smoothstep(5.0, 12.0, depth_y), 0.78, 1.0)
    # Soft contact shade under the Three Old Oaks & cottage plinth
    _, cw = tree_root_field(x_m, depth_y, ROOT_TREES)
    cottage_d = math.hypot((x_m - COTTAGE_X) * 0.85, (depth_y - COTTAGE_Y) * 1.1)
    cottage_ao = 1.0 - smoothstep(0.9, 1.65, cottage_d)
    contact = max(cw * 0.72, cottage_ao * 0.55)
    if contact > 0.01:
        hill_col = lerp3(hill_col, hex_rgb("967a54"), contact * 0.45)
        ao = min(ao, lerp(ao, 0.68, contact))

    hill_col = apply_fluvial_bank_color(x_m, depth_y, hill_col)
    return (hill_col[0], hill_col[1], hill_col[2], ao)


# ---------------------------------------------------------------------------
# Sculpted 3D Grandma's Distant Cottage (softer contrast, readable pale front wall & windows!)
# ---------------------------------------------------------------------------
def add_quad_box(acc, x0, x1, y0, y1, z0, z1, xform, uv_rect, col_rgb=(1, 1, 1), ao_bot=0.78, ao_top=1.0, skip_bottom=True):
    u0, v0, u1, v1 = uv_rect
    corners = [
        xform @ Vector((x0, y0, z0)),
        xform @ Vector((x1, y0, z0)),
        xform @ Vector((x1, y1, z0)),
        xform @ Vector((x0, y1, z0)),
        xform @ Vector((x0, y0, z1)),
        xform @ Vector((x1, y0, z1)),
        xform @ Vector((x1, y1, z1)),
        xform @ Vector((x0, y1, z1)),
    ]
    faces = [
        (0, 1, 5, 4),
        (1, 2, 6, 5),
        (2, 3, 7, 6),
        (3, 0, 4, 7),
        (4, 5, 6, 7),
    ]
    if not skip_bottom:
        faces.append((3, 2, 1, 0))
    cb = (col_rgb[0], col_rgb[1], col_rgb[2], ao_bot)
    ct = (col_rgb[0], col_rgb[1], col_rgb[2], ao_top)
    uvs = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
    for fi, (a, b, c, d) in enumerate(faces):
        pa, pb, pc, pd = corners[a], corners[b], corners[c], corners[d]
        n = (pb - pa).cross(pc - pa)
        n = n.normalized() if n.length > 1e-6 else Vector((0, 0, 1))
        nt = (n.x, n.y, n.z)
        vs = [acc.add_vert(p) for p in (pa, pb, pc, pd)]
        cols = [ct] * 4 if fi == 4 else [cb, cb, ct, ct]
        acc.add_face(vs, uvs, cols, [nt] * 4)


def build_grandmas_cottage(acc, center, yaw_deg=-16.0):
    """Build Grandma's distant storybook cottage in real 3D:
    - Scaled & oriented (-16 deg) so bridge-center projected width is ~22% narrower than previous
      while the sunlit pale cream front wall, two soft muted-brown windows, gable door, and soft
      terracotta-red roof ridge read clearly from the bridge!
    - Softer, lower-contrast chimney, trim, and warm dusty-pink atmospheric harmony.
    """
    UV_ROOF = (0.03, 0.53, 0.47, 0.97)
    UV_PLASTER = (0.53, 0.53, 0.97, 0.97)
    UV_TIMBER = (0.03, 0.03, 0.22, 0.47)
    UV_GLASS = (0.28, 0.03, 0.47, 0.47)
    UV_STONE = (0.53, 0.03, 0.97, 0.47)

    xform = Matrix.Translation(Vector(center)) @ Matrix.Rotation(math.radians(yaw_deg), 4, "Z")

    # Compact storybook proportions (projected width ~100 px at bridge center, -23% vs previous 130 px!)
    wx = 1.13
    wy = 0.83
    wall_h = 0.98
    ridge_h = 1.70

    # 1. Grounded soft stone foundation plinth dipping cleanly -0.50 m into the knoll (zero floating!)
    add_quad_box(acc, -wx - 0.04, wx + 0.04, -wy - 0.04, wy + 0.04, -0.50, 0.14, xform, UV_STONE, (0.98, 0.93, 0.90), 0.72, 0.92)

    # 2. Luminous pale cream-apricot front & side plaster walls (clearly readable against meadow & red roof!)
    add_quad_box(acc, -wx, wx, -wy, wy, 0.12, wall_h, xform, UV_PLASTER, (1.06, 1.02, 0.97), 0.86, 0.98)

    # 3. Left & Right Gable Triangles (+X right gable catches warm angled light)
    for side_x in (-wx, wx):
        p0 = xform @ Vector((side_x, -wy, wall_h))
        p1 = xform @ Vector((side_x, wy, wall_h))
        p2 = xform @ Vector((side_x, 0.0, ridge_h))
        if side_x < 0:
            p0, p1 = p1, p0
        n = (p1 - p0).cross(p2 - p0).normalized()
        nt = (n.x, n.y, n.z)
        vs = [acc.add_vert(p) for p in (p0, p1, p2)]
        u0, v0, u1, v1 = UV_PLASTER
        acc.add_face(
            vs,
            [(u0, v0), (u1, v0), ((u0 + u1) * 0.5, v1)],
            [(1.05, 1.00, 0.95, 0.92), (1.05, 1.00, 0.95, 0.92), (1.04, 0.99, 0.94, 0.82)],
            [nt] * 3,
        )

    # 4. Subtle light corner posts (softened so they frame without dark busy lines!)
    post_t = 0.042
    for px in (-wx, wx):
        for py in (-wy, wy):
            add_quad_box(acc, px - post_t, px + post_t, py - post_t, py + post_t, 0.12, wall_h + 0.01,
                         xform, UV_TIMBER, (1.00, 0.95, 0.92), 0.82, 0.95)

    # 5. Soft Terracotta Red Pitched Roof (solid thick slabs + readable warm ridge!)
    over_x = 0.22
    over_y = 0.21
    roof_thick = 0.11
    eave_y = wy + over_y
    slope_dy = wy
    slope_dz = ridge_h - wall_h
    eave_z = ridge_h - (eave_y / slope_dy) * slope_dz

    for sy_sign in (-1.0, 1.0):
        ry_top = 0.0
        ry_bot = sy_sign * eave_y
        s_vec = Vector((0.0, ry_bot - ry_top, eave_z - ridge_h)).normalized()
        n_loc = Vector((0.0, -s_vec.z, s_vec.y)) if sy_sign < 0 else Vector((0.0, s_vec.z, -s_vec.y))
        if n_loc.z < 0:
            n_loc = -n_loc
        off_n = n_loc * roof_thick

        x_lo, x_hi = -wx - over_x, wx + over_x
        t0 = Vector((x_lo, ry_bot, eave_z)) + off_n
        t1 = Vector((x_hi, ry_bot, eave_z)) + off_n
        t2 = Vector((x_hi, ry_top, ridge_h)) + off_n
        t3 = Vector((x_lo, ry_top, ridge_h)) + off_n
        b0 = Vector((x_lo, ry_bot, eave_z))
        b1 = Vector((x_hi, ry_bot, eave_z))
        b2 = Vector((x_hi, ry_top, ridge_h))
        b3 = Vector((x_lo, ry_top, ridge_h))

        def add_slab_quad(pts_loc, uv_r, col_r, ao_val=0.95):
            pts_w = [xform @ p for p in pts_loc]
            n = (pts_w[1] - pts_w[0]).cross(pts_w[2] - pts_w[0])
            n = n.normalized() if n.length > 1e-6 else Vector((0, 0, 1))
            nt = (n.x, n.y, n.z)
            vs = [acc.add_vert(p) for p in pts_w]
            u0, v0, u1, v1 = uv_r
            c = (col_r[0], col_r[1], col_r[2], ao_val)
            acc.add_face(vs, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], [c] * 4, [nt] * 4)

        if sy_sign < 0:
            add_slab_quad([t0, t1, t2, t3], UV_ROOF, (1.06, 0.98, 0.94), 1.0)
            add_slab_quad([b3, b2, b1, b0], UV_TIMBER, (0.86, 0.80, 0.78), 0.72)
            add_slab_quad([b0, b1, t1, t0], UV_TIMBER, (0.94, 0.87, 0.84), 0.88)
            add_slab_quad([b1, b2, t2, t1], UV_TIMBER, (0.94, 0.87, 0.84), 0.88)
            add_slab_quad([b3, b0, t0, t3], UV_TIMBER, (0.94, 0.87, 0.84), 0.88)
        else:
            add_slab_quad([t1, t0, t3, t2], UV_ROOF, (1.02, 0.95, 0.92), 0.96)
            add_slab_quad([b0, b1, b2, b3], UV_TIMBER, (0.86, 0.80, 0.78), 0.72)
            add_slab_quad([b1, b0, t0, t1], UV_TIMBER, (0.94, 0.87, 0.84), 0.88)
            add_slab_quad([b2, b1, t1, t2], UV_TIMBER, (0.94, 0.87, 0.84), 0.88)
            add_slab_quad([b0, b3, t3, t0], UV_TIMBER, (0.94, 0.87, 0.84), 0.88)

    # Readable luminous red-terracotta roof ridge cap
    add_quad_box(acc, -wx - over_x - 0.01, wx + over_x + 0.01, -0.075, 0.075, ridge_h + 0.03, ridge_h + 0.14,
                 xform, UV_ROOF, (1.12, 1.02, 0.94), 0.94, 1.0)

    # 6. Modest, low-contrast warm stone/plaster chimney on the left slope (gentle silhouette!)
    add_quad_box(acc, -0.74, -0.49, -0.28, -0.04, ridge_h - 0.36, ridge_h + 0.24,
                 xform, UV_STONE, (1.02, 0.94, 0.90), 0.86, 1.0)
    add_quad_box(acc, -0.77, -0.46, -0.31, -0.01, ridge_h + 0.23, ridge_h + 0.30,
                 xform, UV_TIMBER, (0.98, 0.90, 0.86), 0.88, 1.0)

    # 7. Softly framed readable front windows (muted dusty plum-brown panes, NO black cutouts!)
    def add_window_front(cx_loc, cz_loc, w=0.22, h=0.25):
        add_quad_box(acc, cx_loc - w * 0.58, cx_loc + w * 0.58, -wy - 0.04, -wy + 0.02,
                     cz_loc - h * 0.54, cz_loc + h * 0.54, xform, UV_TIMBER, (0.98, 0.92, 0.88), 0.84, 0.96)
        add_quad_box(acc, cx_loc - w * 0.42, cx_loc + w * 0.42, -wy - 0.052, -wy - 0.025,
                     cz_loc - h * 0.40, cz_loc + h * 0.40, xform, UV_GLASS, (0.98, 0.94, 0.92), 0.80, 0.90)
        add_quad_box(acc, cx_loc - w * 0.66, cx_loc + w * 0.66, -wy - 0.08, -wy + 0.02,
                     cz_loc - h * 0.64, cz_loc - h * 0.48, xform, UV_PLASTER, (1.08, 1.03, 0.96), 0.90, 1.0)

    add_window_front(-0.54, 0.50, 0.23, 0.26)
    add_window_front(0.24, 0.50, 0.23, 0.26)

    # Right gable wall (+X): cozy wooden door + soft gable window + tiny attic window
    door_y = -0.22
    add_quad_box(acc, wx - 0.02, wx + 0.048, door_y - 0.17, door_y + 0.17, 0.10, 0.64,
                 xform, UV_TIMBER, (0.94, 0.87, 0.82), 0.80, 0.94)
    wy_win = 0.26
    add_quad_box(acc, wx - 0.02, wx + 0.042, wy_win - 0.13, wy_win + 0.13, 0.38, 0.63,
                 xform, UV_TIMBER, (0.98, 0.92, 0.88), 0.84, 0.96)
    add_quad_box(acc, wx + 0.025, wx + 0.052, wy_win - 0.09, wy_win + 0.09, 0.42, 0.59,
                 xform, UV_GLASS, (0.98, 0.94, 0.92), 0.80, 0.90)
    add_quad_box(acc, wx - 0.02, wx + 0.048, -0.085, 0.085, 1.04, 1.20,
                 xform, UV_GLASS, (0.96, 0.92, 0.90), 0.82, 0.90)


def build_paddock_fence(bark_acc, x0, x1, depth_y, z_fn, rng):
    """Delicate low storybook wooden fence running right from Grandma's cottage along the distant ridge."""
    x = x0
    posts = []
    while x <= x1 + 0.01:
        y = depth_y + 0.28 * sin(x * 0.42)
        gap, _, _, _, _ = fluvial_bank_info(x, y)
        if gap < 3.5:
            x += 0.68
            continue
        z = z_fn(x, y)
        posts.append((x, y, z))
        lean = rng.uniform(-0.03, 0.03)
        add_organic_tube(
            bark_acc,
            [(x, y, z - 0.20), (x + lean * 0.5, y, z + 0.20), (x + lean, y, z + 0.40)],
            [0.048, 0.042, 0.036], 5, hex_rgb("a48970"), 0.72, 0.96, rng, ridge_amp=0.03,
        )
        x += 0.68
    for a, b in zip(posts, posts[1:]):
        for rail_h in (0.17, 0.31):
            add_organic_tube(
                bark_acc,
                [(a[0], a[1], a[2] + rail_h), (b[0], b[1], b[2] + rail_h)],
                [0.028, 0.026], 4, hex_rgb("ae9278"), 0.78, 0.96, rng, ridge_amp=0.02,
            )


def build_cottage_scene():
    clear_scene()
    rng = random.Random(20261218)

    mat_terrain = make_preview_material("FarHillTerrain", "terrain_forest_meadow.png")
    mat_cottage = make_preview_material("GrandmaCottageMat", "cottage_atlas.png")
    mat_bark = make_preview_material("FarOakBark", "bark_oak.png")
    mat_canopy = make_preview_material("FarOakCanopy", "foliage_cluster_oak.png", alpha_clip=True)
    mat_shrub = make_preview_material("FarHillShrub", "foliage_cluster_shrub.png", alpha_clip=True)

    col_land = get_or_create_collection("01_Valley_FarHill")
    col_home = get_or_create_collection("02_Grandma_Cottage_And_Oaks")

    t_acc = MeshAccumulator("Terrain_Far_Valley", mat_terrain)
    h_acc = MeshAccumulator("Grandma_Cottage_3D", mat_cottage)
    b_acc = MeshAccumulator("Trunks_Far_Valley", mat_bark)
    c_acc = MeshAccumulator("Canopy_Far_Valley", mat_canopy)
    s_acc = MeshAccumulator("Shrubs_Far_Valley", mat_shrub)

    # 1. Wide gentle golden meadow terrain extending around the river bend (X=182..268 m, d=4.5..52 m)
    #    with fine 0.20 m riverbank resolution across BOTH surveyed shores!
    xs_axis = make_nonuniform_axis(182.0, 268.0, [(199.0, 226.5)], coarse_step=1.10, fine_step=0.20)
    ys_axis = make_nonuniform_axis(4.5, 52.0, [(4.5, 24.0)], coarse_step=0.95, fine_step=0.24)
    build_terrain_strip(t_acc, 182.0, 268.0, 4.5, 52.0, xs_axis, ys_axis, far_hill_z, far_hill_color)

    # 2. Grandma's distant cottage grounded firmly on the knoll (gap = +5.44 m dry east meadow!)
    cottage_ground_z = far_hill_z(COTTAGE_X, COTTAGE_Y)
    build_grandmas_cottage(h_acc, (COTTAGE_X, COTTAGE_Y, cottage_ground_z), yaw_deg=-16.0)

    # 3. THE THREE OLD OAK TREES (reduced ~25% in projected height, clear sunlit gap beside sun, misty soft edges!)
    for dx, dy, h, r_t, lean, csc, br_n in OAK_SPECS:
        ox = COTTAGE_X + dx
        gap, _, _, _, _ = fluvial_bank_info(ox, dy)
        assert gap >= 2.2, f"Oak at ({ox:.2f}, {dy:.2f}) too close to river! gap={gap:.2f}"
        oz = far_hill_z(ox, dy)
        # Soft warm dusty-olive/peach-mist pigments blending with distant pink-gold haze
        bcol = hex_rgb("a4937c")
        lcol = hex_rgb("afb270")
        add_storybook_tree(
            b_acc, c_acc, (ox, dy, oz), h, r_t, bcol, lcol, rng,
            lean_x=lean, lean_y=rng.uniform(-0.15, 0.15),
            canopy_scale=csc, branch_count=br_n, crown_low_ratio=0.46,
        )

    # 4. Delicate LOW broken Hazel Hedge framing Grandma's cottage (leaves front pale wall & windows 100% readable!)
    hedge_pts = [
        (-1.95, COTTAGE_Y - 0.45, 0.36), (-1.52, COTTAGE_Y - 0.65, 0.38), (-1.12, COTTAGE_Y - 0.78, 0.30),
        (-0.58, COTTAGE_Y - 0.92, 0.24),
        (1.48, COTTAGE_Y - 0.65, 0.34), (1.88, COTTAGE_Y - 0.48, 0.38), (2.28, COTTAGE_Y - 0.25, 0.36),
    ]
    for hdx, hdy, hrad in hedge_pts:
        hx = COTTAGE_X + hdx
        gap, _, _, _, _ = fluvial_bank_info(hx, hdy)
        if gap < 2.2:
            continue
        hz = far_hill_z(hx, hdy)
        add_storybook_shrub(s_acc, (hx, hdy, hz), hrad * 1.25, hrad * 0.85, hrad * 0.56, hex_rgb("9ca162"), rng, lobes=3)

    # 5. Low wooden paddock fence extending softly right from Grandma's cottage along the distant ridge
    build_paddock_fence(b_acc, COTTAGE_X + 2.4, COTTAGE_X + 9.4, COTTAGE_Y + 0.5, far_hill_z, rng)

    # 6. Sparse, LOW, airy warm-russet hedgerow clusters along the curving far golden levee (NO giant dense shrub walls!)
    west_hedgerows = [
        (189.0, 29.0, 0.85, 0.46), (192.2, 28.0, 0.78, 0.42),
        (195.8, 26.5, 0.76, 0.44), (198.4, 25.0, 0.68, 0.38),
        # Soft low hedgerow accents on the far golden east-bend crest (d = 34..42 m, left-center horizon!)
        (206.5, 44.5, 0.95, 0.48), (209.8, 42.0, 0.88, 0.44),
        (213.2, 38.5, 0.85, 0.42), (216.2, 35.0, 0.78, 0.40),
    ]
    for bx, by, rad, rzh in west_hedgerows:
        gap, _, _, _, _ = fluvial_bank_info(bx, by)
        if gap < 3.0:
            continue
        bz = far_hill_z(bx, by)
        scol = lerp3(hex_rgb("b59d65"), hex_rgb("c4a16c"), rng.random())
        add_storybook_shrub(s_acc, (bx, by, bz), rad * 1.55, rad * 0.90, rzh, scol, rng, lobes=3)

    # Intermittent low sunlit shrub accents along east meadow ridge edge (preserving open golden grass!)
    east_ridge_bushes = [
        (229.2, 22.8, 0.76, 0.46), (231.5, 23.4, 0.84, 0.52),
        (235.8, 22.6, 0.88, 0.55), (239.2, 23.8, 0.92, 0.58),
        (244.0, 23.2, 0.96, 0.60), (249.5, 24.0, 1.00, 0.62),
        (255.2, 23.5, 0.98, 0.60), (260.5, 24.2, 1.05, 0.64),
    ]
    for bx, by, rad, rzh in east_ridge_bushes:
        gap, _, _, _, _ = fluvial_bank_info(bx, by)
        if gap < 3.5:
            continue
        bz = far_hill_z(bx, by)
        add_storybook_shrub(s_acc, (bx, by, bz), rad * 1.30, rad * 0.90, rzh, hex_rgb("b29d60"), rng, lobes=3)

    # 7. Far eastern hillside trees retreated to harmonize with Grandma's distant valley scale (d = 24..28 m)
    for tx, ty, h, r_t in [
        (231.8, 25.4, 4.4, 0.19), (236.5, 26.2, 4.8, 0.21), (241.8, 25.8, 5.1, 0.22),
        (247.4, 26.8, 4.9, 0.21), (253.2, 26.0, 5.2, 0.22), (259.4, 26.6, 5.0, 0.21),
    ]:
        gap, _, _, _, _ = fluvial_bank_info(tx, ty)
        if gap < 4.5:
            continue
        tz = far_hill_z(tx, ty)
        add_storybook_tree(
            b_acc, c_acc, (tx, ty, tz), h, r_t, hex_rgb("9c8974"), hex_rgb("acb06d"), rng,
            lean_x=rng.uniform(-0.22, 0.22), lean_y=rng.uniform(-0.15, 0.15),
            canopy_scale=0.90, branch_count=4, crown_low_ratio=0.48,
        )

    # 8. Restrained distant meadow scale flora (shore sedge bands + intermittent ridge wildflower/grass drifts;
    #    NEVER carpeting the whole hill with shrunken foreground tufts, and strictly dry/grounded!)
    flora = []

    def try_add_tuft(gx, gy, is_flw, sc_lo, sc_hi, cell_choices=None):
        gap, _, _, _, _ = fluvial_bank_info(gx, gy)
        if gap < 1.55:
            return
        if math.hypot(gx - COTTAGE_X, gy - COTTAGE_Y) < 1.55:
            return
        gz = far_hill_z(gx, gy)
        if gz < MEAN + 0.42:
            return
        eps = 0.22
        dzx = (far_hill_z(gx + eps, gy) - far_hill_z(gx - eps, gy)) / (2 * eps)
        dzy = (far_hill_z(gx, gy + eps) - far_hill_z(gx, gy - eps)) / (2 * eps)
        tc = far_hill_color(gx, gy)
        row_i = 1 if is_flw else 0
        if cell_choices is not None:
            col_i = rng.choice(cell_choices)
        else:
            col_i = rng.choices([0, 2, 3], weights=[0.26, 0.34, 0.40])[0] if is_flw else rng.randint(0, 3)
        tint = (1.0, 0.96, 0.90) if is_flw else (
            clamp(tc[0] * 1.16, 0.48, 1.16),
            clamp(tc[1] * 1.14, 0.46, 1.14),
            clamp(tc[2] * 1.14, 0.36, 1.06),
        )
        flora.append({
            "chunk": "cottage",
            "layer": 2,
            "pos": [round(gx, 3), round(gz - 0.04, 3), round(-gy, 3)],
            "slope": [round(dzx, 3), round(dzy, 3)],
            "scale": round(rng.uniform(sc_lo, sc_hi), 3),
            "yaw": round(rng.uniform(0, tau), 3),
            "cell": [col_i, row_i],
            "tint": [round(tint[0], 3), round(tint[1], 3), round(tint[2], 3)],
            "phase": round(rng.random(), 3),
        })

    # A) Low shore sedge/grass ribbons along the dry upper riverbanks (d = 9..22 m, gap = 1.6..4.0 m)
    for _ in range(95):
        gy = rng.uniform(9.5, 21.5)
        _, _, lx, rx, _ = fluvial_bank_info(216.0, gy)
        if rng.random() < 0.35:
            gx = lx - rng.uniform(1.65, 4.2)
        else:
            gx = rx + rng.uniform(1.65, 4.4)
        if 196.0 <= gx <= 242.0:
            try_add_tuft(gx, gy, is_flw=False, sc_lo=0.34, sc_hi=0.58, cell_choices=[0, 1, 3])

    # B) Intermittent low grass & wildflower drifts along Ridge 1 lip & near Grandma's hazel hedge (scale cues!)
    drift_centers = [
        (200.5, 16.5, False), (204.0, 15.8, True), (222.8, 14.5, False),
        (225.2, 16.2, True), (228.5, 17.0, False), (232.0, 16.5, True),
        (220.4, 21.2, True), (222.6, 20.8, True), (225.5, 21.4, False),
        (228.4, 21.8, True), (233.5, 21.5, False),
    ]
    for cx, cy, has_flw in drift_centers:
        for _ in range(rng.randint(10, 16)):
            ang = rng.uniform(0, tau)
            rr = (rng.random() ** 0.7) * rng.uniform(0.7, 1.8)
            gx = cx + cos(ang) * rr * 1.4
            gy = cy + sin(ang) * rr * 0.65
            try_add_tuft(gx, gy, is_flw=(has_flw and rng.random() < 0.55), sc_lo=0.30, sc_hi=0.52)

    (OUT_ASSETS / "cottage_flora_scatter.json").write_text(json.dumps(flora), encoding="utf-8")

    # Read-only fluvial survey compliance audit across Layer 2 river corridor (d = 6, 12, 18, 24, 30)
    max_water_err = -999.0
    max_bank_err = 0.0
    for d in (6.0, 12.0, 18.0, 24.0, 30.0):
        _, _, lx, rx, _ = fluvial_bank_info(216.0, d)
        for bx in (lx + 0.5, (lx + rx) * 0.5, rx - 0.5):
            _, bh, _, _, _ = fluvial_bank_info(bx, d)
            z = far_hill_z(bx, d)
            lim = min(MEAN - 0.22, bh - 0.08)
            max_water_err = max(max_water_err, z - lim)
        for bx in (lx - 0.75, rx + 0.75):
            _, bh, _, _, _ = fluvial_bank_info(bx, d)
            z = far_hill_z(bx, d)
            max_bank_err = max(max_bank_err, abs(z - (bh - 0.06)))
    print(f"COTTAGE_FLUVIAL_AUDIT max_subwater_margin={max_water_err:+.4f}m (<=0 OK) max_shore_fit_err={max_bank_err:.4f}m", flush=True)

    o_t = t_acc.to_blender_object(col_land)
    o_h = h_acc.to_blender_object(col_home)
    o_b = b_acc.to_blender_object(col_home)
    o_c = c_acc.to_blender_object(col_home)
    o_s = s_acc.to_blender_object(col_home)

    export_objects([o_t], OUT_ASSETS / "cottage_far_terrain.glb")
    export_objects([o_h], OUT_ASSETS / "cottage_far_house.glb")
    export_objects([o_b], OUT_ASSETS / "cottage_far_trunks.glb")
    export_objects([o_c], OUT_ASSETS / "cottage_far_canopy.glb")
    export_objects([o_s], OUT_ASSETS / "cottage_far_shrubs.glb")

    cam_data = bpy.data.cameras.new("BridgeCenter_Camera")
    cam_data.lens_unit = "FOV"
    cam_data.angle_y = math.radians(22.0 / 0.9072)
    cam_obj = bpy.data.objects.new("BridgeCenter_Camera", cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)
    cam_obj.location = (217.63, -27.78, 1.39)
    cam_obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    bpy.context.scene.camera = cam_obj

    bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND))
    print(f"SAVED {OUT_BLEND} with {len(flora)} flora tufts", flush=True)


if __name__ == "__main__":
    build_cottage_scene()
