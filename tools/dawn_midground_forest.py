"""Blender 5.2 generator for the Act I 3D Midground Forest (Flower Hill -> Birch Woods -> River Edge -> East Woods).
Run:
  & 'D:\\Install\\blender\\blender.exe' -b --factory-startup --python-exit-code 17 -P tools/dawn_midground_forest.py

Produces:
  - art/dawn_midground_forest.blend (editable Blender 5.2 source with named collections)
  - godot_project/opening/midground/assets/forest_*.glb (chunked meshes with dome-transferred normals & vertex colors)
  - godot_project/opening/midground/assets/grass_tuft_3d.glb
  - godot_project/opening/midground/assets/forest_flora_scatter.json

Coordinate convention (matches Godot 3D after glTF Y-up export!):
  Blender X -> Godot X (1 BU = 1 m = 100 Godot 2D world units)
  Blender Y -> Godot -Z (so deeper into the forest/valley is +Y in Blender = -Z in Godot!)
  Blender Z -> Godot +Y (vertical height up!)
"""
import json
import math
from math import cos, exp, pi, sin, sqrt, tau
from pathlib import Path
import random
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from dawn_fluvial import MEAN, survey, limits, bed

BRIDGE_AXIS_X = 216.0
ROOT = Path(__file__).resolve().parents[1]
OUT_BLEND = ROOT / "art/dawn_midground_forest.blend"
OUT_ASSETS = ROOT / "godot_project/opening/midground/assets"
TEX_DIR = ROOT / "godot_project/opening/midground/textures"
OUT_ASSETS.mkdir(parents=True, exist_ok=True)
OUT_BLEND.parent.mkdir(parents=True, exist_ok=True)


# ---------------------------------------------------------------------------
# Coordinate & Heightfield Math (registered directly to Act I camera & profiles)
# ---------------------------------------------------------------------------
ROAD_KNOTS = [
    (13800, 14), (14390, 14), (14730, 60), (15040, 60), (15420, 5),
    (15820, -66), (16240, -66), (16680, 15), (17100, 76), (17450, 76),
    (17890, -14), (18230, -51), (18630, -51), (19160, 41), (19500, 41),
    (19850, -26), (20120, -26), (20560, 14), (21200, 14), (22600, 14),
    (22900, 14), (23350, 92), (23700, 101), (24100, 60), (25500, 60),
]


def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else (hi if v > hi else v)


def smoothstep(a, b, x):
    t = clamp((x - a) / (b - a))
    return t * t * (3.0 - 2.0 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def lerp3(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def hex_rgb(h):
    b = bytes.fromhex(h)
    return (b[0] / 255.0, b[1] / 255.0, b[2] / 255.0)


def road_y3(x_m):
    """Walkable road elevation in 3D meters (+Z up in Blender = +Y up in Godot)."""
    x2 = x_m * 100.0
    if x2 <= ROAD_KNOTS[0][0]:
        return -ROAD_KNOTS[0][1] / 100.0
    for i in range(1, len(ROAD_KNOTS)):
        x0, y0 = ROAD_KNOTS[i - 1]
        x1, y1 = ROAD_KNOTS[i]
        if x2 <= x1:
            t = (x2 - x0) / max(1.0, (x1 - x0))
            return -(y0 + (y1 - y0) * t) / 100.0
    return -ROAD_KNOTS[-1][1] / 100.0


def bank_tx_from_x(x_m):
    """Exact inverse of X_3d(tx) = (12912 + tx*1.47)/86.0."""
    return (x_m * 86.0 - 12912.0) / 1.47


def nearbank_crest_z(x_m):
    """Exact 3D elevation (+Z up in Blender) of the ford_bank ridge crest at depth d=4.52 m."""
    tx = bank_tx_from_x(x_m)
    # Matches dawn_riverside.py::nearbank() ground(tx)
    g = (
        509.0
        + 38.0 * cos(0.0052 * tx)
        - 21.0 * sin(0.009 * tx)
        + 11.0 * cos(0.012 * tx)
        + 425.0 * exp(-((max(0.0, tx) / 193.0) ** 2)) if tx > 0 else 509.0 + 425.0
    )
    if tx <= 0:
        g = 509.0 + 38.0 * cos(0.0052 * tx) - 21.0 * sin(0.009 * tx) + 11.0 * cos(0.012 * tx) + 425.0
    g += (
        -93.0 * exp(-(((tx - 1970.0) / 375.0) ** 2))
        + 208.0 * exp(-(((tx - 3958.0) / 445.0) ** 4))
        - 87.0 * exp(-(((tx - 4870.0) / 505.0) ** 2))
        + 42.0 * exp(-(((tx - 3210.0) / 183.0) ** 2))
    )
    # Calibrated against ref01_only_bank.png & east_no_fg_trees.png
    return 10.431 - g * 0.017093


def fluvial_bank_info(x_m, depth_y):
    """Exact read-only query against tools/dawn_fluvial.py.
    Bridge axis is X=216.00 m; survey (u, d, h) -> Blender (216+u, d, h).
    gap > 0 on dry/bank land; gap <= 0 inside the surveyed river channel.
    """
    d = max(0.0, float(depth_y))
    u = float(x_m) - BRIDGE_AXIS_X
    l_loc, r_loc = limits(d)
    left_x = BRIDGE_AXIS_X + l_loc
    right_x = BRIDGE_AXIS_X + r_loc
    gap = max(left_x - x_m, x_m - right_x)
    bed_h = bed(u, d)
    return gap, bed_h, left_x, right_x, u


def apply_fluvial_bank_z(x_m, depth_y, z_meadow):
    """Carve and smoothly join any midground terrain (d >= 0) to dawn_fluvial.py:
    - gap <= 0:     sunk strictly below min(MEAN - 0.22, bed(u,d) - 0.08) (never cuts water!)
    - 0 < gap <=1.2: smooth vertical overlap hugging bed(u,d) - 0.06
    - 1.2..3.8 m:   smooth blend from bed(u,d) - 0.06 back to z_meadow
    """
    if depth_y < 0.0:
        return z_meadow
    gap, bed_h, _, _, _ = fluvial_bank_info(x_m, depth_y)
    if gap >= 3.8:
        return z_meadow
    z_sub = min(MEAN - 0.26, bed_h - 0.14)
    if gap <= 0.0:
        # Step gently deeper toward mid-channel while guaranteeing strict clearance at gap=0
        return z_sub - 0.04 * smoothstep(0.0, -1.2, gap)
    z_bank = bed_h - 0.06
    if gap <= 1.2:
        # Tiny 0..0.28 m smooth fillet at gap=0 so mesh stays watertight with real vertical overlap
        return lerp(z_sub, z_bank, smoothstep(0.0, 0.28, gap))
    return lerp(z_bank, z_meadow, smoothstep(1.2, 3.8, gap))


def apply_fluvial_bank_color(x_m, depth_y, col_meadow):
    """Natural wet-bank transition near the surveyed waterline: mud -> pale river gravel -> damp moss-sedge -> meadow."""
    if depth_y < 0.0:
        return col_meadow
    gap, _, _, _, _ = fluvial_bank_info(x_m, depth_y)
    if gap >= 4.4:
        return col_meadow
    wet_mud = hex_rgb("6c5845")
    pale_gravel = hex_rgb("a48f69")
    damp_sedge = hex_rgb("828a4d")
    grit = 0.5 + 0.5 * sin(x_m * 2.1 + depth_y * 1.7) * cos(x_m * 1.3 - depth_y * 2.3)
    gravel_col = lerp3(pale_gravel, hex_rgb("8f7b58"), grit * 0.42)
    if gap <= 0.35:
        return wet_mud
    if gap <= 1.45:
        return lerp3(wet_mud, gravel_col, smoothstep(0.35, 1.35, gap))
    if gap <= 3.1:
        return lerp3(gravel_col, damp_sedge, smoothstep(1.45, 2.95, gap))
    return lerp3(damp_sedge, col_meadow, smoothstep(3.1, 4.4, gap))


def make_nonuniform_axis(a, b, fine_spans, coarse_step=0.65, fine_step=0.18):
    """Build sorted 1D grid positions from a to b with fine spacing (0.12-0.25 m) inside fine_spans."""
    pts = [float(a)]
    cur = float(a)
    while cur < b - 1e-4:
        in_fine = any((lo - 0.3 <= cur <= hi + 0.3) for lo, hi in fine_spans)
        step = fine_step if in_fine else coarse_step
        nxt = min(float(b), cur + step)
        if b - nxt < step * 0.35:
            nxt = float(b)
        pts.append(nxt)
        cur = nxt
    return pts


def tree_root_field(x_m, depth_y, trees):
    """Return (dz_mound, contact_weight) for subtle root-mound/recess and mossy ground contact AO."""
    dz = 0.0
    contact = 0.0
    for tx, ty, r_t in trees:
        dx = x_m - tx
        dy = depth_y - ty
        d2 = dx * dx + dy * dy
        rad = max(0.75, r_t * 4.4)
        if d2 < rad * rad * 3.2:
            dist = sqrt(d2)
            # Subtle root rise right at trunk + gentle collar depression around drip ring
            mound = exp(-((dist / (r_t * 2.3)) ** 2)) * (0.12 + 0.16 * r_t)
            collar = -0.055 * exp(-(((dist - r_t * 3.2) / (r_t * 1.45)) ** 2))
            dz += mound + collar
            w = exp(-((dist / (r_t * 3.4)) ** 2))
            if w > contact:
                contact = w
    return dz, clamp(contact, 0.0, 1.0)


def near_terrain_z(x_m, depth_y, root_trees=None):
    """3D height (+Z up in Blender) of NearBank continuous terrain.
    depth_y is Blender +Y (= Godot -Z depth behind the walkable road, 0.85 m .. 10.6 m).
    """
    r_z = road_y3(x_m) - 0.18
    crest = nearbank_crest_z(x_m)

    # Gentle rolling slope on east bank (X > 224 m): lower crest slightly so it rolls gently like 05_east.png & 16_east_end.png!
    east_gentle = smoothstep(223.0, 232.0, x_m)
    crest = lerp(crest, crest - 1.05, east_gentle)

    # Flower Hill (X=164..177 m): gently fill the overly-deep bowl so the olive-gold flower slope reads warm & rolling like 10_flower_hill.png!
    flower_lift = 0.42 * exp(-(((x_m - 170.2) / 5.4) ** 2)) * smoothstep(1.2, 4.6, depth_y)

    # Front meadow rises gently from behind the walkable road up to the crest around depth=5.2 m
    rise_t = smoothstep(1.0, 5.2, depth_y)
    # Gentle secondary rise or shallow terrace further back into the woods (depth 5.2..10.6 m)
    back_roll = (depth_y - 5.2) * 0.08 * (1.0 - 0.65 * smoothstep(191.0, 199.0, x_m))
    back_roll = max(-0.35, back_roll) if depth_y > 5.2 else 0.0

    # Organic micro-undulation (soft painterly hillocks and glade hollows)
    undul = (
        0.20 * sin(x_m * 0.34 + depth_y * 0.48)
        + 0.12 * cos(x_m * 0.61 - depth_y * 0.72)
        + 0.06 * sin(x_m * 1.15 + depth_y * 1.05)
    ) * smoothstep(1.2, 3.0, depth_y)

    # Right-side woodland in 01_forest.png has a soft, gently sweeping ochre-green forest floor
    glade_lift = 0.52 * exp(-(((x_m - 193.0) / 4.8) ** 2)) * smoothstep(1.5, 4.2, depth_y)

    z = lerp(r_z, crest, rise_t) + back_roll + undul + glade_lift + flower_lift

    if root_trees:
        dz_r, _ = tree_root_field(x_m, depth_y, root_trees)
        z += dz_r

    # Front skirt tucks gently below the 2D road verge AWAY from the surveyed river channel!
    gap, _, _, _, _ = fluvial_bank_info(x_m, depth_y)
    # West river-window & bridgehead approach (X=198.5..212.5 m): gently descend toward the river
    # so 12_first_river (x=19240) reveals the gleaming blue 3D river between the birch trunks AND
    # the x19100-20900 west shore foot meets river.gd's wet bank smoothly without hard edges!
    if 198.5 < x_m < 212.5:
        wb_taper = smoothstep(198.5, 203.2, x_m) * (1.0 - smoothstep(210.5, 212.5, x_m))
        z = lerp(z, min(z, -0.62 + 0.14 * smoothstep(3.5, 8.5, depth_y)), wb_taper * 0.88)

    if depth_y < 1.35:
        skirt_w = smoothstep(1.8, 4.2, gap)
        z -= (1.35 - depth_y) * 2.20 * skirt_w

    # Flower-hill left edge gently descends near broken fence spur (X < 151 m)
    if x_m < 151.0:
        z -= smoothstep(151.0, 144.0, x_m) * 2.4 * smoothstep(1.5, 5.0, depth_y)

    # Exact fluvial survey carving & bank integration (replaces old flat -2.95 river cut!)
    z = apply_fluvial_bank_z(x_m, depth_y, z)
    return z


def near_terrain_color(x_m, depth_y, root_trees=None):
    """Rich storybook gouache biome vertex colors (sRGB 0..1) matching 01_forest.png, 10_flower_hill.png & 05_east.png."""
    warm_t = smoothstep(187.5, 199.0, x_m)
    east_t = smoothstep(220.0, 232.0, x_m)
    ochre_mix = clamp(warm_t * 0.90 + east_t * 0.25, 0.0, 1.0)

    # Flower Hill (X=146..182 m): warm olive-gold-green matching sunlit verge at Red Riding Hood's feet,
    # keeping cool sage-moss shadows strictly in upper shaded canopy hollows!
    flower_zone = smoothstep(146.0, 154.0, x_m) * (1.0 - smoothstep(180.0, 187.0, x_m))

    meadow_green = lerp3(hex_rgb("96a43e"), hex_rgb("9aa642"), flower_zone)
    meadow_sun = lerp3(hex_rgb("b3b444"), hex_rgb("b9ba4a"), flower_zone)
    wood_moss = lerp3(hex_rgb("5f7638"), hex_rgb("557042"), flower_zone)
    ochre_grass = hex_rgb("b88b3a")
    bare_earth = hex_rgb("946c3a")

    patch = 0.5 + 0.5 * sin(x_m * 0.42 + depth_y * 0.65) * cos(x_m * 0.27 - depth_y * 0.51)
    base_g = lerp3(meadow_green, meadow_sun, patch * 0.72)
    base_w = lerp3(ochre_grass, bare_earth, smoothstep(0.68, 0.96, patch) * 0.50)
    col = lerp3(base_g, base_w, ochre_mix)

    # Warm olive-gold sunlit verge strip along front of Flower Hill seamlessly connecting to road verge grass!
    verge_w = flower_zone * (1.0 - smoothstep(2.2, 4.4, depth_y))
    col = lerp3(col, hex_rgb("adb649"), verge_w * 0.42)

    # Under deeper woodland canopy (depth > 4.6 m), cooler mossy understory tint (warm/cool partition!)
    canopy_shade = smoothstep(4.5, 7.8, depth_y) * (1.0 - smoothstep(199.0, 204.0, x_m))
    col = lerp3(col, lerp3(wood_moss, bare_earth, ochre_mix * 0.55), canopy_shade * 0.50)

    # Warm golden-ochre sunlit forest floor sloping toward river (X=191..203, depth 1.5..5.8)
    river_glade = smoothstep(190.5, 195.5, x_m) * (1.0 - smoothstep(201.0, 205.5, x_m)) * (1.0 - smoothstep(4.5, 7.5, depth_y))
    col = lerp3(col, hex_rgb("c29742"), river_glade * 0.52)

    ao = clamp(0.84 + 0.16 * smoothstep(0.85, 2.85, depth_y), 0.72, 1.0)
    if root_trees:
        _, cw = tree_root_field(x_m, depth_y, root_trees)
        if cw > 0.01:
            root_soil = lerp3(hex_rgb("566238"), hex_rgb("6f5a38"), ochre_mix)
            col = lerp3(col, root_soil, cw * 0.58)
            ao = min(ao, lerp(ao, 0.56, cw))

    col = apply_fluvial_bank_color(x_m, depth_y, col)
    return (col[0], col[1], col[2], ao)


def downs_tx_from_x(x_m):
    return (x_m * 69.0 - 7869.0) / 1.65


def far_woods_terrain_z(x_m, depth_y):
    """Layer 2 deep woodland slope behind Flower Hill & Birch Woods (X=144..201 m, depth 11..19 m)."""
    tx = downs_tx_from_x(x_m)
    ridge = (
        495.0
        + 17.0 * sin(0.007 * tx)
        + 7.0 * cos(0.022 * tx)
        + 27.0 * sin(tx * 0.012)
        - 115.0 * exp(-(((tx - 2195.0) / 375.0) ** 2))
        + 147.0 * exp(-(((tx - 4180.0) / 326.0) ** 2))
        - 68.0 * exp(-(((tx - 4540.0) / 215.0) ** 2))
    )
    if tx < 2170.0:
        ridge += ((2170.0 - tx) ** 1.52) * 0.025
    base_z = 15.003 - ridge * 0.023913
    # Gently slope down smoothly toward the front (depth 7.5..14.0 m) — NO steep vertical green cliff wall!
    front_slope = lerp(-1.85, base_z, smoothstep(7.5, 13.6, depth_y))
    back_roll = 0.14 * max(0.0, depth_y - 14.0)
    undul = 0.25 * sin(x_m * 0.25 + depth_y * 0.35) + 0.14 * cos(x_m * 0.5 - depth_y * 0.45)
    z = front_slope + back_roll + undul
    # Taper down smoothly into river valley east of X=195 m & honor dawn_fluvial bank carving!
    river_taper = smoothstep(193.0, 202.0, x_m)
    z = lerp(z, lerp(-1.85, 1.45, smoothstep(7.5, 13.6, depth_y)), river_taper)
    return apply_fluvial_bank_z(x_m, depth_y, z)


# ---------------------------------------------------------------------------
# Blender Mesh & Custom Dome-Normal Builders
# ---------------------------------------------------------------------------
def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def get_or_create_collection(name):
    if name in bpy.data.collections:
        return bpy.data.collections[name]
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def make_preview_material(name, tex_file=None, base_rgba=(0.5, 0.6, 0.35, 1.0), alpha_clip=False):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 1.0
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.0
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    if tex_file and (TEX_DIR / tex_file).exists():
        img = bpy.data.images.load(str(TEX_DIR / tex_file), check_existing=True)
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = img
        vcol = nodes.new("ShaderNodeVertexColor")
        vcol.layer_name = "Col"
        mult = nodes.new("ShaderNodeMix")
        mult.data_type = "RGBA"
        mult.blend_type = "MULTIPLY"
        mult.inputs["Factor"].default_value = 1.0
        links.new(tex.outputs["Color"], mult.inputs[6])
        links.new(vcol.outputs["Color"], mult.inputs[7])
        links.new(mult.outputs[2], bsdf.inputs["Base Color"])
        if alpha_clip:
            links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    else:
        bsdf.inputs["Base Color"].default_value = base_rgba
    return mat


class MeshAccumulator:
    """Fast pure-Python mesh builder supporting custom split normals, UVs, optional UV2s, and RGBA vertex colors."""

    def __init__(self, name, material):
        self.name = name
        self.material = material
        self.verts = []       # list of (x, y, z)
        self.faces = []       # list of tuple(v_idx, ...)
        self.loop_uvs = []    # per face-corner (u, v)
        self.loop_uv2s = []   # optional per face-corner (u2, v2) when interactive metadata is attached
        self.loop_cols = []   # per face-corner (r, g, b, a) in sRGB 0..1
        self.loop_norms = []  # per face-corner (nx, ny, nz) or None

    def add_vert(self, p):
        idx = len(self.verts)
        self.verts.append((float(p[0]), float(p[1]), float(p[2])))
        return idx

    def add_face(self, v_indices, uvs, cols, norms=None, uv2s=None):
        n_v = len(v_indices)
        if uv2s is not None and not self.loop_uv2s and self.loop_uvs:
            self.loop_uv2s.extend([(0.0, 0.0)] * len(self.loop_uvs))
        self.faces.append(tuple(v_indices))
        self.loop_uvs.extend(uvs)
        if self.loop_uv2s or uv2s is not None:
            self.loop_uv2s.extend(uv2s if uv2s is not None else [(0.0, 0.0)] * n_v)
        self.loop_cols.extend(cols)
        if norms is not None:
            self.loop_norms.extend(norms)
        else:
            # Compute flat/geometric face normal fallback
            p0 = Vector(self.verts[v_indices[0]])
            p1 = Vector(self.verts[v_indices[1]])
            p2 = Vector(self.verts[v_indices[2]])
            n = (p1 - p0).cross(p2 - p0)
            if n.length > 1e-6:
                n.normalize()
            else:
                n = Vector((0.0, 0.0, 1.0))
            t = (n.x, n.y, n.z)
            self.loop_norms.extend([t] * n_v)

    def to_blender_object(self, collection, use_custom_normals=True, origin=None):
        if not self.faces:
            return None
        mesh = bpy.data.meshes.new(self.name)
        if origin is not None:
            ox, oy, oz = float(origin[0]), float(origin[1]), float(origin[2])
            verts = [(v[0] - ox, v[1] - oy, v[2] - oz) for v in self.verts]
        else:
            verts = self.verts
        mesh.from_pydata(verts, [], self.faces)
        mesh.materials.append(self.material)

        uv_layer = mesh.uv_layers.new(name="UVMap")
        for li, uv in enumerate(self.loop_uvs):
            uv_layer.data[li].uv = uv

        if self.loop_uv2s and len(self.loop_uv2s) == len(mesh.loops):
            uv2_layer = mesh.uv_layers.new(name="UV2")
            for li, uv2 in enumerate(self.loop_uv2s):
                uv2_layer.data[li].uv = uv2

        col_attr = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
        for li, c in enumerate(self.loop_cols):
            col_attr.data[li].color = c

        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
        mesh.update()
        if use_custom_normals and len(self.loop_norms) == len(mesh.loops):
            mesh.normals_split_custom_set(self.loop_norms)

        obj = bpy.data.objects.new(self.name, mesh)
        if origin is not None:
            obj.location = (float(origin[0]), float(origin[1]), float(origin[2]))
        collection.objects.link(obj)
        return obj


def add_organic_tube(acc, points, radii, sides, base_col, ao_lo, ao_hi, rng, bark_twist=0.15, ridge_amp=0.07):
    """Build an organic gnarled bark tube with longitudinal ridges, root taper, and vertex AO."""
    n_pts = len(points)
    if n_pts < 2:
        return
    rings = []
    ring_norms = []
    ring_v = []
    dist_acc = 0.0
    prev_t = None
    prev_n = Vector((1.0, 0.0, 0.0))

    for i, pt in enumerate(points):
        p = Vector(pt)
        if i > 0:
            dist_acc += (p - Vector(points[i - 1])).length
        if i == 0:
            tang = (Vector(points[1]) - p).normalized()
        elif i == n_pts - 1:
            tang = (p - Vector(points[i - 1])).normalized()
        else:
            tang = (Vector(points[i + 1]) - Vector(points[i - 1])).normalized()
        if tang.length < 1e-5:
            tang = Vector((0.0, 0.0, 1.0))

        # Parallel transport frame to prevent twisting artifacts
        if prev_t is None:
            ref = Vector((0.0, 1.0, 0.0)) if abs(tang.y) < 0.85 else Vector((1.0, 0.0, 0.0))
            n_vec = tang.cross(ref).normalized()
        else:
            axis = prev_t.cross(tang)
            if axis.length > 1e-5:
                ang = prev_t.angle(tang)
                n_vec = Matrix.Rotation(ang, 3, axis.normalized()) @ prev_n
            else:
                n_vec = prev_n
            n_vec = (n_vec - tang * n_vec.dot(tang)).normalized()
        b_vec = tang.cross(n_vec).normalized()
        prev_t, prev_n = tang, n_vec

        r = radii[i]
        ring_idx = []
        r_ns = []
        twist = dist_acc * bark_twist
        for s in range(sides):
            ang = (s / sides) * tau + twist
            # Subtle organic trunk fluting (stronger at flared base!)
            flute = 1.0 + ridge_amp * (1.8 if i == 0 else 1.0) * (
                sin(3.0 * ang + i * 0.4) * 0.65 + cos(5.0 * ang - i * 0.3) * 0.35
            )
            radial = (n_vec * cos(ang) + b_vec * sin(ang))
            vp = p + radial * (r * flute)
            ring_idx.append(acc.add_vert(vp))
            rn = radial.normalized()
            r_ns.append((rn.x, rn.y, rn.z))
        rings.append(ring_idx)
        ring_norms.append(r_ns)
        ring_v.append(dist_acc * 0.38)

    for i in range(n_pts - 1):
        t0 = i / max(1, n_pts - 1)
        t1 = (i + 1) / max(1, n_pts - 1)
        a0 = lerp(ao_lo, ao_hi, smoothstep(0.0, 0.42, t0))
        a1 = lerp(ao_lo, ao_hi, smoothstep(0.0, 0.42, t1))
        c0 = (base_col[0], base_col[1], base_col[2], a0)
        c1 = (base_col[0], base_col[1], base_col[2], a1)
        for s in range(sides):
            sn = (s + 1) % sides
            u0 = s / sides
            u1 = (s + 1) / sides
            v0, v1 = ring_v[i], ring_v[i + 1]
            acc.add_face(
                (rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s]),
                [(u0, v0), (u1, v0), (u1, v1), (u0, v1)],
                [c0, c0, c1, c1],
                [ring_norms[i][s], ring_norms[i][sn], ring_norms[i + 1][sn], ring_norms[i + 1][s]],
            )

    # Cap tip
    tip_center = acc.add_vert(points[-1])
    tc = (base_col[0], base_col[1], base_col[2], ao_hi)
    tn = (0.0, 0.0, 1.0)
    for s in range(sides):
        sn = (s + 1) % sides
        acc.add_face(
            (rings[-1][s], rings[-1][sn], tip_center),
            [(0.5, 0.5), (0.6, 0.5), (0.55, 0.6)],
            [tc, tc, tc],
            [ring_norms[-1][s], ring_norms[-1][sn], tn],
        )


def add_foliage_dome(acc, center, rx, ry, rz, card_count, card_size, base_col, rng, is_shrub=False):
    """Build a genuine 3D painterly foliage mass with:
    1. Curved multi-oriented 3D leaf-cluster cards arranged on an organic ellipsoid shell,
    2. Dome-transferred smooth outward normals (biased up for big gouache light planes!),
    3. Vertex color AO (darker inside/bottom, sunlit outer/top)!
    """
    c = Vector(center)
    # Optional small shaded inner heart (curved 3-plane cross inside core so zero see-through holes!)
    core_col = (base_col[0] * 0.72, base_col[1] * 0.74, base_col[2] * 0.76, 0.28)
    for k in range(3):
        ang = k * pi / 3.0 + rng.uniform(-0.2, 0.2)
        cr = Vector((cos(ang), sin(ang), 0.0)) * (rx * 0.52)
        cu = Vector((0.0, 0.0, rz * 0.48))
        p0 = c - cr - cu * 0.7
        p1 = c + cr - cu * 0.7
        p2 = c + cr + cu * 0.85
        p3 = c - cr + cu * 0.85
        cell = rng.randint(0, 3)
        u0, v0 = (cell % 2) * 0.5, (cell // 2) * 0.5
        vs = [acc.add_vert(p) for p in (p0, p1, p2, p3)]
        n_up = (0.0, -0.35, 0.94)
        acc.add_face(
            vs,
            [(u0 + 0.06, v0 + 0.06), (u0 + 0.44, v0 + 0.06), (u0 + 0.44, v0 + 0.44), (u0 + 0.06, v0 + 0.44)],
            [core_col] * 4,
            [n_up] * 4,
        )

    # Golden-angle Fibonacci distribution over the 3D ellipsoid shell for rich, non-repeating coverage!
    golden = pi * (3.0 - sqrt(5.0))
    for i in range(card_count):
        frac = (i + 0.5) / card_count
        # For shrubs, bias slightly more cards onto upper & camera-facing hemisphere
        if is_shrub:
            z_u = lerp(-0.32, 0.96, frac)
        else:
            z_u = lerp(-0.78, 0.98, frac)
        ring_r = sqrt(max(0.0, 1.0 - z_u * z_u))
        theta = i * golden + rng.uniform(-0.28, 0.28)

        # Organic silhouette asymmetry (never a clean sphere!)
        wob = 1.0 + 0.16 * sin(3.0 * theta + z_u * 2.5) + 0.10 * cos(5.0 * theta - z_u * 3.1)
        radial_shell = rng.uniform(0.68, 1.06) * wob
        dir_local = Vector((cos(theta) * ring_r, sin(theta) * ring_r, z_u))
        pos = Vector((
            c.x + dir_local.x * rx * radial_shell,
            c.y + dir_local.y * ry * radial_shell,
            c.z + dir_local.z * rz * radial_shell,
        ))

        # Build a curved 2x2 quad card oriented tangentially + tilted slightly toward viewer/sky
        # so it looks full from front AND from +-20 deg orbit AND from side!
        out_n = Vector((
            (pos.x - c.x) / max(0.15, rx),
            (pos.y - c.y) / max(0.15, ry),
            (pos.z - c.z) / max(0.15, rz) + 0.26,
        )).normalized()

        # Card orientation: blend outward tangent with slight camera-facing bias (-Y in Blender = +Z in Godot)
        card_fwd = (out_n * 0.55 + Vector((rng.uniform(-0.25, 0.25), -0.68, rng.uniform(-0.18, 0.28)))).normalized()
        up_ref = Vector((0.0, 0.0, 1.0)) if abs(card_fwd.z) < 0.88 else Vector((1.0, 0.0, 0.0))
        right = up_ref.cross(card_fwd).normalized()
        up = card_fwd.cross(right).normalized()
        roll = rng.uniform(-0.52, 0.52)
        cr_a, sr_a = cos(roll), sin(roll)
        r_vec = right * cr_a + up * sr_a
        u_vec = -right * sr_a + up * cr_a

        sz = card_size * rng.uniform(0.76, 1.24)
        hw = sz * 0.58
        hh = sz * 0.50
        bow = sz * 0.14  # gentle 3D cup curvature!

        # 3x2 curved patch (6 vertices, 2 quads)
        p_bl = pos - r_vec * hw - u_vec * hh - card_fwd * bow
        p_bm = pos - u_vec * hh + card_fwd * bow * 0.4
        p_br = pos + r_vec * hw - u_vec * hh - card_fwd * bow
        p_tl = pos - r_vec * hw + u_vec * hh - card_fwd * bow * 0.6
        p_tm = pos + u_vec * hh + card_fwd * bow * 0.6
        p_tr = pos + r_vec * hw + u_vec * hh - card_fwd * bow * 0.6

        v_bl = acc.add_vert(p_bl)
        v_bm = acc.add_vert(p_bm)
        v_br = acc.add_vert(p_br)
        v_tl = acc.add_vert(p_tl)
        v_tm = acc.add_vert(p_tm)
        v_tr = acc.add_vert(p_tr)

        cell = rng.randint(0, 3)
        cu0 = (cell % 2) * 0.5 + 0.015
        cv0 = (cell // 2) * 0.5 + 0.015
        cu1 = cu0 + 0.47
        cv1 = cv0 + 0.47
        cum = (cu0 + cu1) * 0.5

        # Subtle botanical pigment variation per card + smooth radial AO
        ao = clamp(0.32 + 0.46 * ((z_u + 1.0) * 0.5) + 0.24 * clamp((radial_shell - 0.65) / 0.45, 0.0, 1.0), 0.25, 1.0)
        tint_j = rng.uniform(0.92, 1.08)
        warm_j = rng.uniform(-0.04, 0.05)
        vc = (
            clamp(base_col[0] * tint_j + warm_j, 0.05, 1.0),
            clamp(base_col[1] * tint_j, 0.05, 1.0),
            clamp(base_col[2] * tint_j - warm_j * 0.5, 0.05, 1.0),
            ao,
        )

        # Dome-transferred normal per vertex (key to painterly cohesive light/shadow planes!)
        def dome_n(vp):
            dn = Vector((
                (vp.x - c.x) / max(0.2, rx),
                (vp.y - c.y) / max(0.2, ry),
                (vp.z - c.z) / max(0.2, rz) + 0.28,
            ))
            if dn.length < 1e-5:
                return (0.0, 0.0, 1.0)
            dn.normalize()
            return (dn.x, dn.y, dn.z)

        n_bl, n_bm, n_br = dome_n(p_bl), dome_n(p_bm), dome_n(p_br)
        n_tl, n_tm, n_tr = dome_n(p_tl), dome_n(p_tm), dome_n(p_tr)

        # Note Blender UV v=0 is bottom of image, v=1 is top
        acc.add_face(
            (v_bl, v_bm, v_tm, v_tl),
            [(cu0, cv0), (cum, cv0), (cum, cv1), (cu0, cv1)],
            [vc] * 4,
            [n_bl, n_bm, n_tm, n_tl],
        )
        acc.add_face(
            (v_bm, v_br, v_tr, v_tm),
            [(cum, cv0), (cu1, cv0), (cu1, cv1), (cum, cv1)],
            [vc] * 4,
            [n_bm, n_br, n_tr, n_tm],
        )


def add_storybook_tree(trunk_acc, canopy_acc, base_pos, height, radius, bark_col, leaf_col, rng,
                       lean_x=0.0, lean_y=0.0, canopy_scale=1.0, branch_count=5, crown_low_ratio=0.48,
                       skip_crown=False):
    """Build a sculpted ancient woodland tree with flared roots, organic curved trunk,
    3D asymmetric forked limbs, and layered dome-normal gouache canopy boughs.
    """
    bx, by, bz = base_pos
    # Sink base -0.35 m below terrain surface so roots NEVER float on slopes!
    z0 = bz - 0.35

    # 1. Curved organic main trunk spline
    trunk_pts = []
    trunk_r = []
    segs = 9
    wob_phase = rng.uniform(0, tau)
    for i in range(segs):
        t = i / (segs - 1)
        px = bx + lean_x * (t ** 1.25) + sin(t * pi * 1.8 + wob_phase) * radius * 0.45
        py = by + lean_y * (t ** 1.25) + cos(t * pi * 1.4 + wob_phase) * radius * 0.35
        pz = z0 + t * (height + 0.35)
        # Flared buttress base tapering naturally into crown
        if t < 0.14:
            r_k = lerp(1.62, 1.0, t / 0.14)
        else:
            r_k = lerp(1.0, 0.24, (t - 0.14) / 0.86)
        trunk_pts.append((px, py, pz))
        trunk_r.append(radius * r_k)

    add_organic_tube(trunk_acc, trunk_pts, trunk_r, 8, bark_col, 0.48, 0.96, rng, bark_twist=0.14, ridge_amp=0.085)

    # 2. Flared 3D buttress roots gripping the hillside around base
    root_n = 4 if radius < 0.25 else 5
    for ri in range(root_n):
        ang = (ri / root_n) * tau + rng.uniform(-0.35, 0.35)
        r_len = radius * rng.uniform(2.3, 3.8)
        r_pts = [
            (bx + cos(ang) * radius * 0.45, by + sin(ang) * radius * 0.45, bz + radius * 1.15),
            (bx + cos(ang) * r_len * 0.42, by + sin(ang) * r_len * 0.42, bz + radius * 0.22),
            (bx + cos(ang) * r_len * 0.78, by + sin(ang) * r_len * 0.78, bz - 0.12),
            (bx + cos(ang) * r_len, by + sin(ang) * r_len, bz - 0.48),
        ]
        add_organic_tube(
            trunk_acc, r_pts,
            [radius * 0.56, radius * 0.38, radius * 0.22, radius * 0.08],
            5, bark_col, 0.45, 0.75, rng, ridge_amp=0.05,
        )

    # 3. Asymmetric 3D forked main limbs & secondary boughs (graceful upward oak curves, NOT straight X-sticks!)
    bough_tips = []
    for bi in range(branch_count):
        frac = lerp(max(0.50, crown_low_ratio), 0.90, bi / max(1, branch_count - 1)) + rng.uniform(-0.03, 0.03)
        frac = clamp(frac, 0.48, 0.93)
        idx_f = frac * (segs - 1)
        i0 = min(segs - 2, int(idx_f))
        ft = idx_f - i0
        anchor = lerp3(trunk_pts[i0], trunk_pts[i0 + 1], ft)
        base_r = lerp(trunk_r[i0], trunk_r[i0 + 1], ft) * rng.uniform(0.46, 0.64)

        # Alternate left/right strongly for rich storybook silhouette while varying 3D Y depth!
        side = -1.0 if (bi % 2 == 0) else 1.0
        az = (0.0 if side > 0 else pi) + rng.uniform(-0.62, 0.62)
        span = height * rng.uniform(0.22, 0.36) * canopy_scale
        rise = height * rng.uniform(0.22, 0.36) * canopy_scale

        dx, dy = cos(az) * span, sin(az) * span * 0.72
        # Graceful upward-sweeping S-curve bough!
        arm = [
            anchor,
            (anchor[0] + dx * 0.36, anchor[1] + dy * 0.36, anchor[2] + rise * 0.16),
            (anchor[0] + dx * 0.72, anchor[1] + dy * 0.72, anchor[2] + rise * 0.56),
            (anchor[0] + dx, anchor[1] + dy, anchor[2] + rise),
        ]
        add_organic_tube(trunk_acc, arm, [base_r, base_r * 0.72, base_r * 0.42, base_r * 0.14], 6, bark_col, 0.68, 0.98, rng)
        bough_tips.append((arm[-1], span * 0.66))

        # Secondary upward fork off mid-limb
        mid = arm[1]
        sub_dx = dx * 0.48 + rng.uniform(-0.38, 0.38)
        sub_dy = dy * 0.48 + rng.uniform(-0.35, 0.35)
        sub_rise = rise * rng.uniform(0.62, 0.95)
        sub = [
            mid,
            (mid[0] + sub_dx * 0.50, mid[1] + sub_dy * 0.50, mid[2] + sub_rise * 0.46),
            (mid[0] + sub_dx, mid[1] + sub_dy, mid[2] + sub_rise),
        ]
        add_organic_tube(trunk_acc, sub, [base_r * 0.54, base_r * 0.32, base_r * 0.11], 5, bark_col, 0.74, 1.0, rng)
        bough_tips.append((sub[-1], span * 0.54))

    if skip_crown:
        return

    # 4. Multi-cluster 3D gouache canopy domes (irregular breathable silhouette!)
    top = trunk_pts[-1]
    crown_rad = max(1.15, height * 0.24 * canopy_scale)
    add_foliage_dome(
        canopy_acc,
        (top[0], top[1], top[2] + crown_rad * 0.18),
        crown_rad * 1.18, crown_rad * 0.92, crown_rad * 0.78,
        card_count=26, card_size=crown_rad * 0.72, base_col=leaf_col, rng=rng,
    )
    for tip, t_rad in bough_tips:
        r_cl = clamp(t_rad, 0.85, 2.35) * rng.uniform(0.85, 1.18)
        # Vary color slightly between lower shaded boughs and upper sunlit boughs
        h_frac = clamp((tip[2] - bz) / max(1.0, height), 0.3, 1.0)
        b_col = (
            clamp(leaf_col[0] * lerp(0.88, 1.08, h_frac), 0.05, 1.0),
            clamp(leaf_col[1] * lerp(0.90, 1.06, h_frac), 0.05, 1.0),
            clamp(leaf_col[2] * lerp(0.94, 1.02, h_frac), 0.05, 1.0),
        )
        add_foliage_dome(
            canopy_acc,
            (tip[0], tip[1], tip[2] + r_cl * 0.12),
            r_cl * 1.15, r_cl * 0.88, r_cl * 0.74,
            card_count=16, card_size=r_cl * 0.78, base_col=b_col, rng=rng,
        )


def add_storybook_shrub(shrub_acc, center, rx, ry, rz, base_col, rng, lobes=3):
    """Multi-lobed organic 3D undergrowth bush/hedge sitting firmly in the slope."""
    cx, cy, cz = center
    for li in range(lobes):
        if li == 0:
            ox, oy, oz, k = 0.0, 0.0, 0.0, 1.0
        else:
            ang = (li / max(1, lobes - 1)) * tau + rng.uniform(-0.5, 0.5)
            ox = cos(ang) * rx * rng.uniform(0.32, 0.62)
            oy = sin(ang) * ry * rng.uniform(0.28, 0.55)
            oz = rng.uniform(-0.12, 0.16) * rz
            k = rng.uniform(0.66, 0.88)
        add_foliage_dome(
            shrub_acc,
            (cx + ox, cy + oy, cz + rz * 0.38 * k + oz),
            rx * k, ry * k, rz * k,
            card_count=14 if li == 0 else 10,
            card_size=max(0.55, rx * k * 0.76),
            base_col=base_col,
            rng=rng,
            is_shrub=True,
        )


def build_terrain_strip(acc, x0, x1, y0, y1, nx, ny, z_fn, col_fn):
    """Build a continuous 3D sculpted terrain quad grid with smooth vertex normals & biome colors.
    nx/ny may be ints (uniform grid) OR explicit sorted coordinate lists (e.g. fine 0.16-0.22 m bank corridors).
    col_fn may return (r,g,b) or (r,g,b,ao).
    """
    xs = list(nx) if isinstance(nx, (list, tuple)) else [lerp(x0, x1, i / nx) for i in range(nx + 1)]
    ys = list(ny) if isinstance(ny, (list, tuple)) else [lerp(y0, y1, j / ny) for j in range(ny + 1)]
    n_x = len(xs) - 1
    n_y = len(ys) - 1
    grid_v = []
    grid_p = []
    grid_c = []
    for j, y in enumerate(ys):
        row_v, row_p, row_c = [], [], []
        for i, x in enumerate(xs):
            z = z_fn(x, y)
            p = Vector((x, y, z))
            row_v.append(acc.add_vert(p))
            row_p.append(p)
            c = col_fn(x, y)
            if len(c) == 4:
                row_c.append(c)
            else:
                ao = clamp(0.84 + 0.16 * smoothstep(ys[0], ys[0] + 2.0, y), 0.72, 1.0)
                row_c.append((c[0], c[1], c[2], ao))
        grid_v.append(row_v)
        grid_p.append(row_p)
        grid_c.append(row_c)

    # Smooth grid normals via finite differences
    grid_n = []
    for j in range(n_y + 1):
        row_n = []
        for i in range(n_x + 1):
            p_l = grid_p[j][max(0, i - 1)]
            p_r = grid_p[j][min(n_x, i + 1)]
            p_d = grid_p[max(0, j - 1)][i]
            p_u = grid_p[min(n_y, j + 1)][i]
            n = (p_r - p_l).cross(p_u - p_d)
            if n.length > 1e-6:
                n.normalize()
            else:
                n = Vector((0.0, 0.0, 1.0))
            if n.z < 0:
                n = -n
            row_n.append((n.x, n.y, n.z))
        grid_n.append(row_n)

    for j in range(n_y):
        for i in range(n_x):
            v00 = grid_v[j][i]
            v10 = grid_v[j][i + 1]
            v11 = grid_v[j + 1][i + 1]
            v01 = grid_v[j + 1][i]
            u0, u1 = xs[i] * 0.08, xs[i + 1] * 0.08
            w0, w1 = ys[j] * 0.10, ys[j + 1] * 0.10
            acc.add_face(
                (v00, v10, v11, v01),
                [(u0, w0), (u1, w0), (u1, w1), (u0, w1)],
                [grid_c[j][i], grid_c[j][i + 1], grid_c[j + 1][i + 1], grid_c[j + 1][i]],
                [grid_n[j][i], grid_n[j][i + 1], grid_n[j + 1][i + 1], grid_n[j + 1][i]],
            )


def build_grass_tuft_asset():
    """Export a clean 3D volumetric 3-blade crossed tuft mesh for Godot MultiMeshInstance3D."""
    col = get_or_create_collection("99_GrassTuftAsset")
    mat = make_preview_material("GrassTuftPreview", "grass_tuft_atlas.png", alpha_clip=True)
    acc = MeshAccumulator("GrassTuft3D", mat)

    # 3 intersecting curved quads rotated at 0, 60, 120 deg -> rich 3D volume from EVERY orbit angle!
    for k in range(3):
        ang = k * pi / 3.0
        ca, sa = cos(ang), sin(ang)
        w = 0.34
        h = 0.44
        bend = 0.06
        p_bl = Vector((-w * ca, -w * sa, -0.04))
        p_br = Vector((w * ca, w * sa, -0.04))
        p_ml = Vector((-w * 0.92 * ca - bend * sa, -w * 0.92 * sa + bend * ca, h * 0.48))
        p_mr = Vector((w * 0.92 * ca - bend * sa, w * 0.92 * sa + bend * ca, h * 0.48))
        p_tl = Vector((-w * 0.85 * ca - bend * 1.9 * sa, -w * 0.85 * sa + bend * 1.9 * ca, h))
        p_tr = Vector((w * 0.85 * ca - bend * 1.9 * sa, w * 0.85 * sa + bend * 1.9 * ca, h))
        vs = [acc.add_vert(p) for p in (p_bl, p_br, p_mr, p_ml, p_tr, p_tl)]
        n = (0.0, -0.25, 0.97)
        c_b = (1.0, 1.0, 1.0, 0.72)
        c_m = (1.0, 1.0, 1.0, 0.88)
        c_t = (1.0, 1.0, 1.0, 1.0)
        # Note Blender UV v=0 is bottom (image v=1 in Godot -> UV.y=1 at root in shader!)
        acc.add_face((vs[0], vs[1], vs[2], vs[3]), [(0, 0), (1, 0), (1, 0.5), (0, 0.5)], [c_b, c_b, c_m, c_m], [n] * 4)
        acc.add_face((vs[3], vs[2], vs[4], vs[5]), [(0, 0.5), (1, 0.5), (1, 1), (0, 1)], [c_m, c_m, c_t, c_t], [n] * 4)

    obj = acc.to_blender_object(col, use_custom_normals=True)
    export_objects([obj], OUT_ASSETS / "grass_tuft_3d.glb")
    return obj


def export_objects(objs, filepath):
    objs = [o for o in objs if o is not None]
    if not objs:
        return
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(
        filepath=str(filepath),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_normals=True,
        export_texcoords=True,
        export_vertex_color="MATERIAL",
        export_all_vertex_colors=True,
        export_materials="PLACEHOLDER",
    )
    print(f"exported {filepath.name} ({len(objs)} objs)", flush=True)


# ---------------------------------------------------------------------------
# Assemble the Full Continuous Act I Midground Forest!
# ---------------------------------------------------------------------------
def build_forest():
    clear_scene()
    rng = random.Random(20261217)

    mat_terrain = make_preview_material("MidTerrain", "terrain_forest_meadow.png")
    mat_bark = make_preview_material("MidBarkOak", "bark_oak.png")
    mat_canopy = make_preview_material("MidCanopyOak", "foliage_cluster_oak.png", alpha_clip=True)
    mat_shrub = make_preview_material("MidShrub", "foliage_cluster_shrub.png", alpha_clip=True)

    # Pre-declare near tree stands so terrain bakes subtle root mounds + mossy contact color under every trunk!
    copse_trees = [
        (155.1, 2.55, 6.4, 0.24, -0.35),
        (156.4, 3.05, 7.6, 0.34, 0.28),
        (157.8, 2.75, 6.9, 0.27, -0.25),
        (160.1, 3.30, 8.0, 0.38, 0.42),
        (161.6, 2.95, 7.2, 0.31, -0.28),
        (163.8, 5.10, 7.2, 0.26, 0.35),
        (172.6, 6.90, 7.6, 0.26, -0.30),
        (175.4, 6.80, 7.8, 0.28, 0.26),
        (177.2, 6.50, 7.5, 0.25, -0.22),
    ]
    left_back_trees = [
        (180.4, 7.6, 8.2, 0.23, -0.22),
        (182.6, 6.9, 8.6, 0.26, 0.18),
        (184.4, 8.2, 8.4, 0.24, -0.15),
        (186.1, 6.7, 8.8, 0.29, 0.24),
        (187.4, 8.5, 8.3, 0.25, -0.20),
        (188.6, 6.8, 9.0, 0.31, 0.26),
    ]
    center_trees = [
        (189.8, 7.5, 8.8, 0.28, -0.30),
        (191.5, 8.4, 8.2, 0.24, 0.22),
        (192.6, 6.4, 8.9, 0.29, -0.18),
    ]
    hero_oaks = [
        (193.4, 5.1, 8.6, 0.34, -0.35, 1.10),
        (194.6, 7.6, 8.5, 0.32, 0.30, 1.05),
        (195.4, 4.3, 8.8, 0.44, -0.22, 1.18),
        (196.5, 5.8, 8.7, 0.39, 0.28, 1.14),
        (197.7, 8.0, 8.4, 0.33, -0.26, 1.08),
        (198.6, 4.9, 8.6, 0.38, 0.34, 1.10),
        (200.2, 6.4, 8.1, 0.28, 0.30, 0.96),
    ]
    east_trees = [
        (229.4, 6.2, 9.2, 0.30, -0.35),
        (231.8, 5.4, 9.6, 0.34, 0.28),
        (234.0, 7.6, 9.0, 0.29, -0.22),
        (236.6, 5.8, 9.8, 0.36, 0.32),
        (238.9, 7.9, 9.2, 0.31, -0.28),
        (241.5, 5.5, 9.5, 0.35, 0.25),
        (244.4, 7.2, 9.3, 0.33, -0.32),
        (247.2, 5.9, 9.6, 0.36, 0.30),
        (250.4, 7.4, 9.1, 0.31, -0.24),
        (253.8, 6.0, 9.4, 0.34, 0.28),
    ]

    all_root_trees = (
        [(t[0], t[1], t[3]) for t in copse_trees]
        + [(t[0], t[1], t[3]) for t in left_back_trees]
        + [(t[0], t[1], t[3]) for t in center_trees]
        + [(t[0], t[1], t[3]) for t in hero_oaks]
        + [(t[0], t[1], t[3]) for t in east_trees]
    )

    def near_z(x, y):
        return near_terrain_z(x, y, all_root_trees)

    def near_col(x, y):
        return near_terrain_color(x, y, all_root_trees)

    # Chunk ranges: extend woods & east across surveyed riverbanks (fine 0.18 m shore step!)
    chunks = [
        ("west", 144.0, 178.5, make_nonuniform_axis(144.0, 178.5, [], coarse_step=0.65, fine_step=0.22), make_nonuniform_axis(0.85, 10.6, [], coarse_step=0.45, fine_step=0.24)),
        ("woods", 178.0, 213.5, make_nonuniform_axis(178.0, 213.5, [(206.0, 213.5)], coarse_step=0.60, fine_step=0.18), make_nonuniform_axis(0.85, 10.6, [(0.85, 10.6)], coarse_step=0.36, fine_step=0.24)),
        ("east", 218.5, 258.0, make_nonuniform_axis(218.5, 258.0, [(218.5, 226.2)], coarse_step=0.65, fine_step=0.18), make_nonuniform_axis(0.85, 10.6, [(0.85, 10.6)], coarse_step=0.36, fine_step=0.24)),
    ]

    flora_instances = []

    for cname, x0, x1, xs_axis, ys_axis in chunks:
        col = get_or_create_collection(f"01_Near_{cname}")
        t_acc = MeshAccumulator(f"Terrain_Near_{cname}", mat_terrain)
        b_acc = MeshAccumulator(f"Trunks_Near_{cname}", mat_bark)
        c_acc = MeshAccumulator(f"Canopy_Near_{cname}", mat_canopy)
        s_acc = MeshAccumulator(f"Shrubs_Near_{cname}", mat_shrub)

        build_terrain_strip(t_acc, x0, x1, 0.85, 10.6, xs_axis, ys_axis, near_z, near_col)

        # ---- CHUNK 0: FLOWER HILL & COPSE (X=144..178.5 m) ----
        if cname == "west":
            for tx, ty, h, r_t, lean in copse_trees:
                tz = near_z(tx, ty)
                bcol = lerp3(hex_rgb("8c9274"), hex_rgb("a49c78"), rng.random())
                lcol = lerp3(hex_rgb("96ad66"), hex_rgb("b0bc6e"), rng.random())
                add_storybook_tree(b_acc, c_acc, (tx, ty, tz), h, r_t, bcol, lcol, rng, lean_x=lean, lean_y=rng.uniform(-0.3, 0.3), crown_low_ratio=0.54)

            for sx in [153.4, 155.0, 156.8, 158.8, 160.6, 162.6, 164.8, 173.4, 175.6, 177.6]:
                sy = rng.uniform(4.8, 6.0) if sx > 163.0 else rng.uniform(2.8, 4.4)
                sz = near_z(sx, sy)
                scol = lerp3(hex_rgb("869c5b"), hex_rgb("9eae62"), rng.random())
                add_storybook_shrub(s_acc, (sx, sy, sz), rng.uniform(1.15, 1.85), rng.uniform(0.95, 1.45), rng.uniform(0.75, 1.25), scol, rng, lobes=3)

        # ---- CHUNK 1: BIRCH WOODS & 01_FOREST.PNG HERO SECTION + WEST BANK (X=178..213.5 m) ----
        elif cname == "woods":
            left_crest_shrubs = [
                (179.2, 5.1, 1.55, 1.15, 0.95),
                (181.0, 5.0, 1.70, 1.20, 1.05),
                (182.9, 5.1, 1.65, 1.25, 1.08),
                (184.7, 5.2, 1.75, 1.25, 1.10),
                (186.5, 5.1, 1.68, 1.20, 1.02),
                (188.2, 5.3, 1.55, 1.15, 0.96),
                (189.7, 5.6, 1.50, 1.15, 0.88),
            ]
            for sx, sy, rx, ry, rz in left_crest_shrubs:
                sz = near_z(sx, sy)
                scol = lerp3(hex_rgb("768e4d"), hex_rgb("90a156"), rng.random())
                add_storybook_shrub(s_acc, (sx, sy, sz), rx, ry, rz, scol, rng, lobes=4)

            for tx, ty, h, r_t, lean in left_back_trees:
                tz = near_z(tx, ty)
                bcol = lerp3(hex_rgb("7e8666"), hex_rgb("94906a"), rng.random())
                lcol = lerp3(hex_rgb("8ca05a"), hex_rgb("a4ae62"), rng.random())
                add_storybook_tree(b_acc, c_acc, (tx, ty, tz), h, r_t, bcol, lcol, rng,
                                   lean_x=lean, lean_y=rng.uniform(-0.25, 0.25), canopy_scale=0.92, branch_count=4, crown_low_ratio=0.54)

            for tx, ty, h, r_t, lean in center_trees:
                tz = near_z(tx, ty)
                bcol = lerp3(hex_rgb("8a8261"), hex_rgb("988860"), rng.random())
                lcol = lerp3(hex_rgb("919e57"), hex_rgb("aaa85e"), rng.random())
                add_storybook_tree(b_acc, c_acc, (tx, ty, tz), h, r_t, bcol, lcol, rng,
                                   lean_x=lean, lean_y=rng.uniform(-0.25, 0.25), canopy_scale=0.95, branch_count=4, crown_low_ratio=0.52)

            for sx, sy, r_s in [(190.8, 5.5, 1.35), (192.2, 5.8, 1.45), (193.6, 5.2, 1.55)]:
                sz = near_z(sx, sy)
                scol = lerp3(hex_rgb("80924f"), hex_rgb("989f54"), rng.random())
                add_storybook_shrub(s_acc, (sx, sy, sz), r_s, r_s * 0.78, r_s * 0.62, scol, rng, lobes=3)

            for tx, ty, h, r_t, lean, csc in hero_oaks:
                gap, _, _, _, _ = fluvial_bank_info(tx, ty)
                if gap < 3.6:
                    continue
                tz = near_z(tx, ty)
                bcol = lerp3(hex_rgb("9e8c6a"), hex_rgb("b59b6d"), rng.random())
                lcol = lerp3(hex_rgb("96a056"), hex_rgb("b3ad5e"), rng.random())
                add_storybook_tree(b_acc, c_acc, (tx, ty, tz), h, r_t, bcol, lcol, rng,
                                   lean_x=lean, lean_y=rng.uniform(-0.35, 0.35), canopy_scale=csc, branch_count=5, crown_low_ratio=0.52)

            root_shrubs = [
                (194.2, 4.3, 1.45, 0.95, 0.72),
                (195.7, 3.6, 1.72, 1.10, 0.85),
                (197.1, 4.5, 1.55, 1.00, 0.76),
                (198.8, 4.1, 1.32, 0.90, 0.62),
                # Low warm golden-ochre shore bushes sloping gently down without blocking First River Window (x=19240)!
                (201.4, 4.8, 1.15, 0.85, 0.46),
                (203.2, 4.6, 1.12, 0.85, 0.44),
            ]
            for sx, sy, rx, ry, rz in root_shrubs:
                gap, _, _, _, _ = fluvial_bank_info(sx, sy)
                if gap < 2.6:
                    continue
                sz = near_z(sx, sy)
                warm_sh = smoothstep(194.0, 203.0, sx)
                scol = lerp3(hex_rgb("86944e"), hex_rgb("b59652"), warm_sh)
                add_storybook_shrub(s_acc, (sx, sy, sz), rx, ry, rz, scol, rng, lobes=3)

        # ---- CHUNK 2: EAST RIVERBANK & SUNSET WOODS (X=218.5..258 m) ----
        elif cname == "east":
            east_shoulder_shrubs = [
                (225.4, 4.1, 1.18, 0.92, 0.52),
                (226.8, 4.3, 1.65, 1.25, 0.95),
                (228.6, 4.6, 1.85, 1.35, 1.15),
                (230.8, 4.8, 1.75, 1.30, 1.05),
                (233.2, 4.6, 1.90, 1.35, 1.10),
                (235.6, 5.0, 1.85, 1.30, 1.08),
                (238.4, 4.7, 1.95, 1.38, 1.14),
                (241.2, 5.1, 1.85, 1.32, 1.06),
                (244.5, 4.9, 1.90, 1.35, 1.12),
                (247.8, 5.2, 1.80, 1.30, 1.05),
                (251.5, 5.3, 1.95, 1.35, 1.12),
                (234.4, 3.0, 1.25, 0.90, 0.65),
                (237.2, 3.2, 1.35, 0.95, 0.72),
                (240.4, 3.1, 1.28, 0.92, 0.68),
                (243.5, 3.3, 1.40, 0.95, 0.74),
            ]
            for sx, sy, rx, ry, rz in east_shoulder_shrubs:
                gap, _, _, _, _ = fluvial_bank_info(sx, sy)
                if gap < 2.8:
                    continue
                sz = near_z(sx, sy)
                # Slightly deeper warm olive-umber near bridgehead (X=225..231) so sunlit far cottage & meadow shine!
                bridge_frame = 1.0 - smoothstep(225.0, 232.0, sx)
                base_sh = lerp3(hex_rgb("a48c4d"), hex_rgb("b89852"), rng.random())
                scol = lerp3(base_sh, hex_rgb("867642"), bridge_frame * 0.62)
                add_storybook_shrub(s_acc, (sx, sy, sz), rx, ry, rz, scol, rng, lobes=4)

            for tx, ty, h, r_t, lean in east_trees:
                gap, _, _, _, _ = fluvial_bank_info(tx, ty)
                if gap < 3.8:
                    continue
                tz = near_z(tx, ty)
                bcol = lerp3(hex_rgb("967a59"), hex_rgb("aa895f"), rng.random())
                lcol = lerp3(hex_rgb("9e9c50"), hex_rgb("b8a856"), rng.random())
                add_storybook_tree(b_acc, c_acc, (tx, ty, tz), h, r_t, bcol, lcol, rng,
                                   lean_x=lean, lean_y=rng.uniform(-0.3, 0.3), canopy_scale=1.02, branch_count=5, crown_low_ratio=0.48)

        # ---- CLUSTERED 3D MEADOW GRASS ISLANDS & WILDFLOWER DRIFTS ----
        # Clustered around organic island centers (avoids uniform grid/queuing!) and strictly dry above waterline!
        span_m = x1 - x0
        n_islands = int(span_m * (2.35 if cname == "west" else (1.85 if cname == "woods" else 1.25)))
        for _ in range(n_islands):
            ix = rng.uniform(x0 + 0.8, x1 - 0.8)
            iy = lerp(1.35, 6.2, rng.random() ** 1.30)
            igap, _, _, _, _ = fluvial_bank_info(ix, iy)
            if igap < 1.8:
                continue
            is_flower_island = (
                ((148.5 < ix < 189.2 and iy < 4.7) and rng.random() < 0.52)
                or ((225.5 < ix < 248.0 and iy < 4.6) and rng.random() < 0.34)
                or (rng.random() < 0.12)
            )
            clump_r = rng.uniform(0.55, 1.45)
            clump_n = rng.randint(8, 17) if cname != "east" else rng.randint(6, 13)
            # Island scale character (alternating tall grass islands & short clover/tuft islands!)
            is_tall = rng.random() < 0.42
            for _ in range(clump_n):
                ang = rng.uniform(0, tau)
                rr = (rng.random() ** 0.65) * clump_r
                gx = clamp(ix + cos(ang) * rr, x0 + 0.4, x1 - 0.4)
                gy = clamp(iy + sin(ang) * rr * 0.72, 1.32, 6.45)
                gap, _, _, _, _ = fluvial_bank_info(gx, gy)
                if gap < 1.45:
                    continue
                gz = near_z(gx, gy)
                if gz < MEAN + 0.38:
                    continue
                eps = 0.22
                dzx = (near_z(gx + eps, gy) - near_z(gx - eps, gy)) / (2 * eps)
                dzy = (near_z(gx, gy + eps) - near_z(gx, gy - eps)) / (2 * eps)
                tc = near_col(gx, gy)

                if is_flower_island and rng.random() < 0.72:
                    row_i = 1
                    if gx < 190.0:
                        col_i = rng.choices([0, 1, 2], weights=[0.46, 0.38, 0.16])[0]
                    else:
                        col_i = rng.choices([0, 2, 3], weights=[0.32, 0.30, 0.38])[0]
                    tint = (1.0, 1.0, 1.0)
                    sc = rng.uniform(0.50, 0.94) * lerp(1.04, 0.72, (gy - 1.3) / 5.4)
                else:
                    row_i = 0
                    col_i = rng.randint(0, 3)
                    tint = (
                        clamp(tc[0] * 1.28, 0.44, 1.20),
                        clamp(tc[1] * 1.24, 0.44, 1.18),
                        clamp(tc[2] * 1.28, 0.34, 1.14),
                    )
                    base_sc = rng.uniform(0.72, 1.06) if is_tall else rng.uniform(0.38, 0.68)
                    sc = base_sc * lerp(1.06, 0.72, (gy - 1.3) / 5.4)

                flora_instances.append({
                    "chunk": cname,
                    "layer": 1,
                    "pos": [round(gx, 3), round(gz - 0.05, 3), round(-gy, 3)],
                    "slope": [round(dzx, 3), round(dzy, 3)],
                    "scale": round(sc, 3),
                    "yaw": round(rng.uniform(0, tau), 3),
                    "cell": [col_i, row_i],
                    "tint": [round(tint[0], 3), round(tint[1], 3), round(tint[2], 3)],
                    "phase": round(rng.random(), 3),
                })

        # Add low damp moss/sedge grass ribbons along upper dry riverbanks (gap = 1.4..3.6 m)
        if cname in ("woods", "east"):
            for _ in range(42):
                gy = rng.uniform(1.8, 9.2)
                _, _, lx, rx, _ = fluvial_bank_info(216.0, gy)
                edge_gap = rng.uniform(1.45, 3.65)
                gx = (lx - edge_gap) if cname == "woods" else (rx + edge_gap)
                if not (x0 + 0.3 <= gx <= x1 - 0.3):
                    continue
                gz = near_z(gx, gy)
                if gz < MEAN + 0.35:
                    continue
                eps = 0.20
                dzx = (near_z(gx + eps, gy) - near_z(gx - eps, gy)) / (2 * eps)
                dzy = (near_z(gx, gy + eps) - near_z(gx, gy - eps)) / (2 * eps)
                tc = near_col(gx, gy)
                flora_instances.append({
                    "chunk": cname,
                    "layer": 1,
                    "pos": [round(gx, 3), round(gz - 0.05, 3), round(-gy, 3)],
                    "slope": [round(dzx, 3), round(dzy, 3)],
                    "scale": round(rng.uniform(0.38, 0.72), 3),
                    "yaw": round(rng.uniform(0, tau), 3),
                    "cell": [rng.choice([0, 1, 3]), 0],
                    "tint": [round(clamp(tc[0] * 1.15, 0.40, 1.05), 3), round(clamp(tc[1] * 1.15, 0.42, 1.05), 3), round(clamp(tc[2] * 1.15, 0.34, 0.95), 3)],
                    "phase": round(rng.random(), 3),
                })

        o_t = t_acc.to_blender_object(col)
        o_b = b_acc.to_blender_object(col)
        o_c = c_acc.to_blender_object(col)
        o_s = s_acc.to_blender_object(col)
        export_objects([o_t], OUT_ASSETS / f"forest_near_{cname}_terrain.glb")
        export_objects([o_b], OUT_ASSETS / f"forest_near_{cname}_trunks.glb")
        export_objects([o_c], OUT_ASSETS / f"forest_near_{cname}_canopy.glb")
        export_objects([o_s], OUT_ASSETS / f"forest_near_{cname}_shrubs.glb")

    # ---- LAYER 2 DEEP WOODLAND BEHIND FLOWER HILL & 01_FOREST.PNG (X=146..204 m, depth 7.5..22.0 m) ----
    col_far = get_or_create_collection("02_Far_Woods")
    ft_acc = MeshAccumulator("Terrain_Far_Woods", mat_terrain)
    fb_acc = MeshAccumulator("Trunks_Far_Woods", mat_bark)
    fc_acc = MeshAccumulator("Canopy_Far_Woods", mat_canopy)
    fs_acc = MeshAccumulator("Shrubs_Far_Woods", mat_shrub)

    def far_woods_col(x_m, depth_y):
        t = smoothstep(185.0, 198.0, x_m)
        c = lerp3(hex_rgb("8da04c"), hex_rgb("b58c48"), t)
        return apply_fluvial_bank_color(x_m, depth_y, c)

    fx_axis = make_nonuniform_axis(146.0, 204.0, [(197.0, 204.0)], coarse_step=1.10, fine_step=0.24)
    fy_axis = make_nonuniform_axis(7.5, 22.0, [(12.0, 22.0)], coarse_step=0.75, fine_step=0.55)
    build_terrain_strip(ft_acc, 146.0, 204.0, 7.5, 22.0, fx_axis, fy_axis, far_woods_terrain_z, far_woods_col)

    x_cur = 152.0
    while x_cur < 194.5:
        for row_i, d_rng in enumerate([(12.2, 14.0), (14.8, 17.4)]):
            if row_i == 1 and x_cur > 191.5:
                continue
            tx = x_cur + rng.uniform(-0.8, 0.8)
            ty = rng.uniform(*d_rng)
            gap, _, _, _, _ = fluvial_bank_info(tx, ty)
            if gap < 4.5:
                continue
            tz = far_woods_terrain_z(tx, ty)
            h = rng.uniform(7.6, 10.6)
            r_t = rng.uniform(0.24, 0.39)
            bcol = lerp3(hex_rgb("70826b"), hex_rgb("888565"), smoothstep(172.0, 194.0, tx))
            lcol = lerp3(hex_rgb("839a5d"), hex_rgb("9ea25b"), smoothstep(172.0, 194.0, tx))
            add_storybook_tree(fb_acc, fc_acc, (tx, ty, tz), h, r_t, bcol, lcol, rng,
                               lean_x=rng.uniform(-0.4, 0.4), lean_y=rng.uniform(-0.3, 0.3),
                               canopy_scale=1.08, branch_count=4, crown_low_ratio=0.50)
        x_cur += rng.uniform(2.5, 3.6)

    sx = 150.0
    while sx < 195.5:
        sy = rng.uniform(11.8, 14.2)
        gap, _, _, _, _ = fluvial_bank_info(sx, sy)
        if gap >= 3.5:
            sz = far_woods_terrain_z(sx, sy)
            scol = lerp3(hex_rgb("7a9456"), hex_rgb("a49052"), smoothstep(184.0, 195.5, sx))
            add_storybook_shrub(fs_acc, (sx, sy, sz), rng.uniform(1.5, 2.5), rng.uniform(1.1, 1.7), rng.uniform(1.0, 1.7), scol, rng, lobes=3)
        sx += rng.uniform(2.2, 3.4)

    of_t = ft_acc.to_blender_object(col_far)
    of_b = fb_acc.to_blender_object(col_far)
    of_c = fc_acc.to_blender_object(col_far)
    of_s = fs_acc.to_blender_object(col_far)
    export_objects([of_t], OUT_ASSETS / "forest_far_woods_terrain.glb")
    export_objects([of_b], OUT_ASSETS / "forest_far_woods_trunks.glb")
    export_objects([of_c], OUT_ASSETS / "forest_far_woods_canopy.glb")
    export_objects([of_s], OUT_ASSETS / "forest_far_woods_shrubs.glb")

    # Export grass tuft 3D mesh + scatter JSON
    build_grass_tuft_asset()
    (OUT_ASSETS / "forest_flora_scatter.json").write_text(json.dumps(flora_instances), encoding="utf-8")
    print(f"wrote {len(flora_instances)} 3D grass/wildflower scatter instances", flush=True)

    # Read-only fluvial audit across Layer 1 near banks (d=2, 5, 8, 10)
    max_water_err = -999.0
    max_bank_err = 0.0
    for d in (2.0, 5.0, 8.0, 10.0):
        _, _, lx, rx, _ = fluvial_bank_info(216.0, d)
        for bx in (lx + 0.5, rx - 0.5):
            gap, bh, _, _, _ = fluvial_bank_info(bx, d)
            z = near_z(bx, d)
            lim = min(MEAN - 0.22, bh - 0.08)
            max_water_err = max(max_water_err, z - lim)
        for bx in (lx - 0.75, rx + 0.75):
            gap, bh, _, _, _ = fluvial_bank_info(bx, d)
            z = near_z(bx, d)
            max_bank_err = max(max_bank_err, abs(z - (bh - 0.06)))
    print(f"FOREST_FLUVIAL_AUDIT max_subwater_margin={max_water_err:+.4f}m (<=0 OK) max_shore_fit_err={max_bank_err:.4f}m", flush=True)

    cam_data = bpy.data.cameras.new("Ref01_Camera")
    cam_data.lens_unit = "FOV"
    cam_data.angle_y = math.radians(22.0 / 1.2535)
    cam_obj = bpy.data.objects.new("Ref01_Camera", cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)
    cam_obj.location = (190.39, -27.78, 2.73)
    cam_obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    bpy.context.scene.camera = cam_obj

    bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND))
    print(f"SAVED {OUT_BLEND}", flush=True)


if __name__ == "__main__":
    build_forest()
