"""Bake high-craft hand-painted 3D botanical debris & sculpted stone/wood slash scar atlases.

Run in Blender 5.2:
  & 'D:\\Install\\blender\\blender.exe' -b --factory-startup --python-exit-code 17 -P tools/bake_interact_assets.py

Produces:
  - godot_project/valley/vfx/debris_atlas.png   (1024x768, 4x3 RGBA painterly botanical/wood/stone sprites)
  - godot_project/valley/vfx/scars_atlas.png    (1024x512, 4x2 RGBA packed groove/bevel/crack/alpha scar masks)
"""
from __future__ import annotations

import math
from math import cos, exp, pi, sin, sqrt, tau
from pathlib import Path
import random
import sys

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import dawn_midground_forest as f

ROOT = f.ROOT
OUT_VFX = ROOT / "godot_project" / "valley" / "vfx"
OUT_VFX.mkdir(parents=True, exist_ok=True)
SCRATCH = Path(
    r"C:\Users\11257\.gemini\antigravity\brain\4eb24760-a5f9-4096-9852-93ffdda4f5a8\scratch"
)
SCRATCH.mkdir(parents=True, exist_ok=True)


# ---------------------------------------------------------------------------
# Part 1: Blender 5.2 Sculpted 3D Painterly Botanical & Material Debris Atlas
# ---------------------------------------------------------------------------
def make_painterly_mat(name: str) -> bpy.types.Material:
    """Vertex-color driven soft painterly gouache shader with gentle rim & backlit warmth."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    vcol = nt.nodes.new("ShaderNodeVertexColor")
    vcol.layer_name = "Col"
    bsdf.inputs["Roughness"].default_value = 0.78
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.14
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = 0.22
    # Gentle self-emission so petals stay crisp without blowing out highlights
    if "Emission Strength" in bsdf.inputs:
        bsdf.inputs["Emission Strength"].default_value = 0.08
        nt.links.new(vcol.outputs["Color"], bsdf.inputs["Emission Color"])
    nt.links.new(vcol.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def add_cupped_petal(acc: f.MeshAccumulator, origin: Vector, length: float, width: float,
                     cup: float, curl: float, rot: Euler,
                     col_base, col_mid, col_tip, vein_tint=(0.82, 0.85, 0.90)):
    """Sculpt a true botanical 3D cupped teardrop petal with subtle midrib crease & curled edges."""
    rot_m = rot.to_matrix()
    nu, nv = 10, 8  # along length, across width
    grid = []
    for iu in range(nu + 1):
        u = iu / nu  # 0 at base claw, 1 at rounded-pointed tip
        # Authentic Anemone nemorosa teardrop width profile: narrow base, broad rounded shoulder at u=0.62, soft point at u=1
        w_prof = sin(pow(u, 0.72) * pi) * (0.86 + 0.26 * sin(u * pi * 1.4))
        w_prof = max(0.0, w_prof)
        row = []
        for iv in range(nv + 1):
            v = (iv / nv) * 2.0 - 1.0  # -1..+1 across petal
            px = (u - 0.45) * length
            py = v * width * 0.5 * w_prof
            # Cupping across width + gentle longitudinal arch + subtle tip curl + midrib valley
            z_cup = cup * (v * v) * sin(u * pi)
            z_arch = curl * sin(u * pi * 0.85) - curl * 0.45 * (u ** 2.4)
            z_vein = -0.025 * length * exp(-((v * 5.2) ** 2)) * sin(u * pi)
            local = Vector((px, py, z_cup + z_arch + z_vein))
            world = origin + rot_m @ local
            idx = acc.add_vert(world)
            # Subtle watercolor pigment gradient: cool base -> ivory body -> warm edge + fine veins
            c = f.lerp3(col_base, col_mid, min(1.0, u * 1.65))
            c = f.lerp3(c, col_tip, max(0.0, (u - 0.45) / 0.55))
            # Soft delicate vein lines radiating from base
            vein = 0.0
            for vk in (-0.42, 0.0, 0.42):
                vein = max(vein, exp(-(((v - vk * (0.55 + 0.45 * u)) * 9.5) ** 2)) * (1.0 - 0.55 * u))
            c = f.lerp3(c, vein_tint, vein * 0.34)
            # Crisp subtle painterly dark rim at very outer edge for silhouette readability
            edge = f.smoothstep(0.76, 1.0, abs(v)) * (1.0 - 0.3 * u)
            c = tuple(ch * (1.0 - 0.10 * edge) for ch in c)
            row.append((idx, world, (*c, 1.0)))
        grid.append(row)

    for iu in range(nu):
        for iv in range(nv):
            a, b, c, d = grid[iu][iv], grid[iu + 1][iv], grid[iu + 1][iv + 1], grid[iu][iv + 1]
            acc.add_face([a[0], b[0], c[0], d[0]], [(0, 0)] * 4, [a[2], b[2], c[2], d[2]])


def build_anemone_blossom(acc: f.MeshAccumulator, origin: Vector, rng: random.Random):
    """Severed 6-petal cupped wood-anemone blossom head with warm golden-amber stamen cluster."""
    col_base = (0.56, 0.63, 0.74)
    col_mid = (0.86, 0.87, 0.86)
    col_tip = (0.95, 0.93, 0.87)
    # 6 broad, rounded, overlapping Anemone nemorosa petals facing camera cleanly
    tilt_root = Euler((0.20, -0.14, 0.10)).to_matrix()
    for k in range(6):
        az = k * tau / 6.0 + rng.uniform(-0.11, 0.11)
        p_len = rng.uniform(0.38, 0.44)
        p_wid = p_len * rng.uniform(0.64, 0.72)
        local_rot = Euler((rng.uniform(-0.08, 0.08), -0.13 + rng.uniform(-0.05, 0.05), az))
        full_eul = (tilt_root @ local_rot.to_matrix()).to_euler()
        dir_xy = tilt_root @ Vector((cos(az), sin(az), 0.02))
        p_orig = origin + dir_xy * (p_len * 0.44) + Vector((0, 0, k * 0.005))
        add_cupped_petal(acc, p_orig, p_len, p_wid, 0.032, 0.025, full_eul, col_base, col_mid, col_tip, (0.64, 0.70, 0.80))

    # Textured warm golden-amber stamen dome + tiny anthers
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    bm.verts.index_update()
    s_verts = [v.co.copy() for v in bm.verts]
    s_faces = [tuple(v.index for v in fc.verts) for fc in bm.faces]
    bm.free()

    # Central green-gold carpel cushion
    c_off = len(acc.verts)
    for v in s_verts:
        p = origin + tilt_root @ Vector((v.x * 0.068, v.y * 0.068, v.z * 0.045 + 0.05))
        acc.add_vert(p)
    for fc in s_faces:
        acc.add_face([c_off + i for i in fc], [(0, 0)] * 3, [(0.56, 0.62, 0.22, 1.0)] * 3)

    # Ring of 16 tiny warm golden stamen tips
    for j in range(16):
        a = j * tau / 16.0 + rng.uniform(-0.1, 0.1)
        rr = rng.uniform(0.075, 0.13)
        st_pos = origin + tilt_root @ Vector((cos(a) * rr, sin(a) * rr, rng.uniform(0.06, 0.11)))
        sr = rng.uniform(0.018, 0.026)
        s_off = len(acc.verts)
        for v in s_verts:
            acc.add_vert(st_pos + v * sr)
        col = (0.94, 0.74, 0.20, 1.0) if j % 2 == 0 else (0.85, 0.60, 0.15, 1.0)
        for fc in s_faces:
            acc.add_face([s_off + i for i in fc], [(0, 0)] * 3, [col] * 3)


def build_bell_corolla(acc: f.MeshAccumulator, origin: Vector):
    """Neutral luminous scalloped 5-petal wildflower blossom (tinted in Godot for cream/blue/honey flowers)."""
    col_base = (0.58, 0.62, 0.74)
    col_mid = (0.86, 0.87, 0.88)
    col_tip = (0.96, 0.95, 0.92)
    for k in range(5):
        az = k * tau / 5.0 + 0.22
        rot = Euler((0.08, -0.14, az))
        p_orig = origin + Vector((cos(az) * 0.19, sin(az) * 0.19, k * 0.004))
        add_cupped_petal(acc, p_orig, 0.36, 0.24, 0.032, 0.022, rot, col_base, col_mid, col_tip, (0.68, 0.72, 0.82))
    # Tiny center knot
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.055)
    bm.verts.index_update()
    off = len(acc.verts)
    for v in bm.verts:
        acc.add_vert(origin + v.co + Vector((0, 0, 0.05)))
    for fc in bm.faces:
        acc.add_face([off + v.index for v in fc.verts], [(0, 0)] * 3, [(0.92, 0.80, 0.42, 1.0)] * 3)
    bm.free()


def build_fern_frond(acc: f.MeshAccumulator, origin: Vector):
    """Authentic compound feathered woodland fern frond tip with central rachis & 9 pairs of pinnae."""
    stem_col = f.hex_rgb("355024")
    base_col = f.hex_rgb("3c5e27")
    tip_col = f.hex_rgb("89a544")
    # Curved central stem
    pts = [origin + Vector((-0.44 + 0.88 * (i / 10.0), 0.08 * sin(i / 10.0 * pi), 0.02 * sin(i / 10.0 * pi))) for i in range(11)]
    rads = [0.018 * (1.0 - 0.78 * (i / 10.0)) for i in range(11)]
    f.add_organic_tube(acc, pts, rads, 5, stem_col, 0.55, 0.95, random.Random(11), ridge_amp=0.02)
    # 9 pairs of serrated tapering pinnae leaflets
    for i in range(1, 10):
        t = i / 10.0
        p = pts[i]
        plen = 0.29 * sin(pow(t, 0.65) * pi * 0.94) + 0.04
        pwid = plen * 0.34
        c_lo = f.lerp3(base_col, tip_col, t * 0.65)
        c_hi = f.lerp3(base_col, tip_col, min(1.0, t * 0.75 + 0.35))
        for side in (-1.0, 1.0):
            ang = side * (1.08 - 0.32 * t)
            rot = Euler((side * 0.16, -0.06, ang))
            p0 = p + Vector((cos(ang) * plen * 0.44, sin(ang) * plen * 0.44, 0.0))
            add_cupped_petal(acc, p0, plen, pwid, 0.018, 0.022, rot, c_lo, c_lo, c_hi, stem_col)


def build_anemone_leaf(acc: f.MeshAccumulator, origin: Vector):
    """Three-lobed deeply notched palmate wood-anemone leaf."""
    col_lo = f.hex_rgb("264220")
    col_mid = f.hex_rgb("3d622b")
    col_hi = f.hex_rgb("648738")
    vein = f.hex_rgb("22381c")
    # Short petiole stem
    f.add_organic_tube(acc, [origin + Vector((-0.34, 0, -0.01)), origin + Vector((-0.08, 0, 0))],
                       [0.016, 0.012], 5, vein, 0.6, 0.9, random.Random(12), ridge_amp=0.02)
    for ang, l_len, l_wid in [(0.0, 0.48, 0.20), (0.86, 0.40, 0.18), (-0.86, 0.40, 0.18),
                              (1.42, 0.25, 0.12), (-1.42, 0.25, 0.12)]:
        rot = Euler((0.08 if ang > 0 else -0.08, -0.08, ang))
        p0 = origin + Vector((-0.06, 0, 0)) + Vector((cos(ang) * l_len * 0.45, sin(ang) * l_len * 0.45, 0.01))
        add_cupped_petal(acc, p0, l_len, l_wid, 0.032, 0.028, rot, col_lo, col_mid, col_hi, vein)


def build_oak_leaf(acc: f.MeshAccumulator, origin: Vector):
    """Classic undulating 5-lobed Dartmoor oak leaf silhouette."""
    col_lo = f.hex_rgb("4f6428")
    col_mid = f.hex_rgb("788a35")
    col_hi = f.hex_rgb("9e9c40")
    vein_c = f.hex_rgb("3a471f")
    nu, nv = 18, 10
    grid = []
    length = 0.80
    for iu in range(nu + 1):
        u = iu / nu
        # Wavy 5-lobe oak profile
        base_env = sin(pow(u, 0.78) * pi)
        lobes = 0.74 + 0.28 * sin(u * pi * 5.0 - 0.5)
        w = max(0.0, 0.38 * base_env * lobes)
        row = []
        for iv in range(nv + 1):
            v = (iv / nv) * 2.0 - 1.0
            px = (u - 0.48) * length
            py = v * w + 0.035 * sin(u * pi)
            pz = 0.045 * (v * v) * sin(u * pi) + 0.04 * sin(u * pi * 1.4) - 0.018 * exp(-((v * 8.0) ** 2))
            p = origin + Vector((px, py, pz))
            idx = acc.add_vert(p)
            c = f.lerp3(col_lo, col_mid, u)
            c = f.lerp3(c, col_hi, max(0.0, (u - 0.35) / 0.65) * (0.4 + 0.6 * abs(v)))
            # Midrib + side veins
            mid_v = exp(-((v * 11.0) ** 2))
            c = f.lerp3(c, vein_c, mid_v * 0.42)
            row.append((idx, (*c, 1.0)))
        grid.append(row)
    for iu in range(nu):
        for iv in range(nv):
            a, b, c, d = grid[iu][iv], grid[iu + 1][iv], grid[iu + 1][iv + 1], grid[iu][iv + 1]
            acc.add_face([a[0], b[0], c[0], d[0]], [(0, 0)] * 4, [a[1], b[1], c[1], d[1]])
    f.add_organic_tube(acc, [origin + Vector((-0.46, 0, 0)), origin + Vector((-0.34, 0, 0))],
                       [0.016, 0.014], 5, vein_c, 0.6, 0.9, random.Random(13), ridge_amp=0.01)


def build_grass_blade(acc: f.MeshAccumulator, origin: Vector):
    """Curved, slender, slightly twisted grass blade tip."""
    c_lo = f.hex_rgb("3c5924")
    c_hi = f.hex_rgb("8ba33c")
    rot = Euler((0.22, 0.08, 0.18))
    add_cupped_petal(acc, origin, 0.84, 0.135, 0.035, 0.09, rot, c_lo, f.lerp3(c_lo, c_hi, 0.55), c_hi, f.hex_rgb("2d421b"))


def build_wood_splinter(acc: f.MeshAccumulator, origin: Vector, bark_only: bool):
    """Jagged fibrous oak splinter wedge or rough dark bark chip."""
    rng = random.Random(42 if not bark_only else 43)
    if not bark_only:
        # Tapered sharp splinter: dark bark on one edge, pale fresh heartwood on split face!
        pts = [
            Vector((-0.42, -0.02, 0.0)),
            Vector((-0.18, -0.10, 0.03)),
            Vector((0.12, -0.08, 0.04)),
            Vector((0.36, -0.03, 0.01)),
            Vector((0.46, 0.02, 0.0)),
            Vector((0.24, 0.09, 0.02)),
            Vector((-0.06, 0.11, -0.02)),
            Vector((-0.30, 0.07, -0.01)),
        ]
        heart = f.hex_rgb("d6b27e")
        mid = f.hex_rgb("a97d4d")
        bark = f.hex_rgb("523826")
        ctr_top = acc.add_vert(origin + Vector((0.02, 0.01, 0.06)))
        ctr_bot = acc.add_vert(origin + Vector((0.02, 0.01, -0.04)))
        ring = [acc.add_vert(origin + p) for p in pts]
        cols = [mid, bark, bark, mid, heart, heart, mid, bark]
        n = len(pts)
        for i in range(n):
            j = (i + 1) % n
            acc.add_face([ctr_top, ring[i], ring[j]], [(0, 0)] * 3, [(*heart, 1.0), (*cols[i], 1.0), (*cols[j], 1.0)])
            acc.add_face([ctr_bot, ring[j], ring[i]], [(0, 0)] * 3, [(*bark, 1.0), (*cols[j], 1.0), (*cols[i], 1.0)])
    else:
        # Irregular rough dark bark flake
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
        bm.verts.index_update()
        off = len(acc.verts)
        bark_a = f.hex_rgb("5d412d")
        bark_b = f.hex_rgb("39271b")
        moss = f.hex_rgb("5b7031")
        vcols = []
        for v in bm.verts:
            co = v.co
            r = 1.0 + 0.18 * sin(co.x * 7.0) * cos(co.y * 5.0)
            p = origin + Vector((co.x * 0.36 * r, co.y * 0.24 * r, co.z * 0.09))
            acc.add_vert(p)
            c = f.lerp3(bark_b, bark_a, 0.5 + 0.5 * sin(co.x * 11.0 + co.y * 4.0))
            if co.y > 0.35 and co.z > 0.1:
                c = f.lerp3(c, moss, 0.55)
            vcols.append((*c, 1.0))
        for fc in bm.faces:
            ids = [v.index for v in fc.verts]
            acc.add_face([off + i for i in ids], [(0, 0)] * 3, [vcols[i] for i in ids])
        bm.free()


def build_stone_chip(acc: f.MeshAccumulator, origin: Vector, mossy: bool):
    """Faceted angular Dartmoor granite shard."""
    rng = random.Random(61 if not mossy else 62)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    bm.verts.index_update()
    planes = []
    for k in range(7):
        n = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))).normalized()
        planes.append(n / rng.uniform(0.75, 1.15))
    off = len(acc.verts)
    vcols = []
    sz = Vector((0.30, 0.22, 0.16)) if not mossy else Vector((0.25, 0.23, 0.17))
    for v in bm.verts:
        d = v.co.normalized()
        w = [max(0.0, d.dot(pl)) ** 18 for pl in planes]
        dist = sum(w) ** (-1.0 / 18.0) if sum(w) > 1e-8 else 1.0
        p = origin + Vector((d.x * dist * sz.x, d.y * dist * sz.y, d.z * dist * sz.z))
        acc.add_vert(p)
        shade = 0.52 + 0.36 * max(0.0, d.z * 0.7 + d.y * 0.3) + 0.12 * sin(d.x * 13.0 + d.y * 9.0)
        c = (0.64 * shade, 0.62 * shade, 0.58 * shade)
        if mossy and d.y > 0.18 and d.z > 0.0:
            c = f.lerp3(c, f.hex_rgb("657a34"), 0.72)
        vcols.append((*c, 1.0))
    for fc in bm.faces:
        ids = [v.index for v in fc.verts]
        acc.add_face([off + i for i in ids], [(0, 0)] * 3, [vcols[i] for i in ids])
    bm.free()


def bake_debris_atlas() -> None:
    f.clear_scene()
    col = f.get_or_create_collection("DebrisBake")
    mat = make_painterly_mat("DebrisPainterly")
    acc = f.MeshAccumulator("DebrisGrid", mat)
    rng = random.Random(20261225)

    # 4 columns x 3 rows, each cell centered at (col_i - 1.5, 1.0 - row_i, 0.0) with spacing 1.25 m
    spacing = 1.25
    def cell(c: int, r: int) -> Vector:
        return Vector(((c - 1.5) * spacing, (1.0 - r) * spacing, 0.0))

    # Row 0: Delicate flowers & petals (rich cool-slate base -> creamy luminous tip, clear 3D form!)
    add_cupped_petal(acc, cell(0, 0), 0.78, 0.46, 0.055, 0.04, Euler((0.12, -0.10, 0.22)),
                     (0.56, 0.64, 0.76), (0.87, 0.88, 0.87), (0.96, 0.94, 0.88), (0.66, 0.72, 0.82))
    add_cupped_petal(acc, cell(1, 0), 0.74, 0.40, 0.075, 0.07, Euler((0.28, 0.14, -0.30)),
                     (0.60, 0.66, 0.76), (0.88, 0.87, 0.84), (0.97, 0.93, 0.85), (0.68, 0.72, 0.80))
    build_anemone_blossom(acc, cell(2, 0), rng)
    build_bell_corolla(acc, cell(3, 0))

    # Row 1: Botanical foliage
    build_fern_frond(acc, cell(0, 1))
    build_anemone_leaf(acc, cell(1, 1))
    build_oak_leaf(acc, cell(2, 1))
    build_grass_blade(acc, cell(3, 1))

    # Row 2: Wood splinters & granite chips
    build_wood_splinter(acc, cell(0, 2), bark_only=False)
    build_wood_splinter(acc, cell(1, 2), bark_only=True)
    build_stone_chip(acc, cell(2, 2), mossy=False)
    build_stone_chip(acc, cell(3, 2), mossy=True)

    acc.to_blender_object(col, use_custom_normals=False)

    # Orthographic top-down camera framing exact 4x3 cells (width = 4 * spacing = 5.0m, height = 3 * spacing = 3.75m)
    cam_data = bpy.data.cameras.new("OrthoCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 4.0 * spacing
    cam_obj = bpy.data.objects.new("OrthoCam", cam_data)
    cam_obj.location = (0.0, 0.0, 5.0)
    cam_obj.rotation_euler = (0.0, 0.0, 0.0)
    col.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj

    # Soft morning directional key + gentle cool sky fill (calibrated to preserve petal shading!)
    key_data = bpy.data.lights.new("Key", type="SUN")
    key_data.energy = 1.45
    key_data.color = (1.0, 0.95, 0.86)
    key_obj = bpy.data.objects.new("Key", key_data)
    key_obj.rotation_euler = (0.58, -0.35, 0.42)
    col.objects.link(key_obj)

    fill_data = bpy.data.lights.new("Fill", type="SUN")
    fill_data.energy = 0.55
    fill_data.color = (0.72, 0.82, 0.96)
    fill_obj = bpy.data.objects.new("Fill", fill_data)
    fill_obj.rotation_euler = (-0.65, 0.45, -0.4)
    col.objects.link(fill_obj)

    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new("DebrisWorld")
    scene.world.use_nodes = True
    bg_node = scene.world.node_tree.nodes.get("Background")
    if bg_node:
        bg_node.inputs[0].default_value = (0.50, 0.55, 0.62, 1.0)
        bg_node.inputs[1].default_value = 0.45

    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1024
    scene.render.resolution_y = 768
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    scene.render.filepath = str(OUT_VFX / "debris_atlas.png")
    bpy.ops.render.render(write_still=True)
    # Also save a dark-forest backdrop preview so petals can be visually inspected clearly
    img_d = bpy.data.images.load(str(OUT_VFX / "debris_atlas.png"))
    arr = np.array(img_d.pixels[:], dtype=np.float64).reshape(768, 1024, 4)
    arr = np.flipud(arr)
    bpy.data.images.remove(img_d)
    dark_bg = np.array([0.14, 0.19, 0.14])
    comp = np.ones((768, 1024, 4), dtype=np.float64)
    a = arr[..., 3:4]
    comp[..., :3] = dark_bg * (1.0 - a) + arr[..., :3] * a
    save_rgba_png(SCRATCH / "debris_preview_dark.png", comp)
    print(f"baked {OUT_VFX / 'debris_atlas.png'} and dark preview", flush=True)


# ---------------------------------------------------------------------------
# Part 2: Sculpted Multi-Channel Stone & Wood Slash Scar Atlas (1024x512, 4x2)
# ---------------------------------------------------------------------------
def value_noise_2d(x: np.ndarray, y: np.ndarray, seed: int) -> np.ndarray:
    ix = np.floor(x).astype(np.int64)
    iy = np.floor(y).astype(np.int64)
    fx = x - ix
    fy = y - iy
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)

    def h(a, b):
        n = (a * 374761393 + b * 668265263 + seed * 1442695041) & 0xFFFFFFFF
        n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
        n = n ^ (n >> 16)
        return (n & 0xFFFFFF).astype(np.float64) / float(0xFFFFFF)

    n00 = h(ix, iy)
    n10 = h(ix + 1, iy)
    n01 = h(ix, iy + 1)
    n11 = h(ix + 1, iy + 1)
    return (n00 * (1 - ux) + n10 * ux) * (1 - uy) + (n01 * (1 - ux) + n11 * ux) * uy


def fbm(x: np.ndarray, y: np.ndarray, seed: int, octaves: int = 4) -> np.ndarray:
    acc = np.zeros_like(x, dtype=np.float64)
    amp = 0.5
    freq = 1.0
    norm = 0.0
    for k in range(octaves):
        acc += amp * value_noise_2d(x * freq, y * freq, seed + k * 79)
        norm += amp
        amp *= 0.5
        freq *= 2.07
    return acc / max(norm, 1e-6)


def smoothstep_np(a, b, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - a) / np.maximum(b - a, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def make_scar_tile(size: int, kind: str, variant: int) -> np.ndarray:
    """Sculpt a realistic organic carved slash decal tile:
      R = deep dark recessed groove core (0..1)
      G = exposed bright chalk / fresh-heartwood beveled lip (0..1)
      B = outer dark fracture/bark-bruise & branching cracks (0..1)
      A = crisp organic coverage alpha (0..1)
    """
    yy, xx = np.mgrid[0:size, 0:size]
    u = (xx + 0.5) / size * 2.0 - 1.0  # -1..+1 horizontal along slash
    v = (yy + 0.5) / size * 2.0 - 1.0  # -1..+1 perpendicular to slash
    seed = 7100 + variant * 131 + (0 if kind == "stone" else 500)
    rng = random.Random(seed)

    # Slight organic arc & natural hand-struck bend along the slash axis
    arc = rng.uniform(-0.07, 0.07) * (1.0 - u * u)
    wobble = (fbm(u * 4.5 + 3.0, v * 2.5 + 1.0, seed + 1, 4) - 0.5) * (0.075 if kind == "stone" else 0.055)
    vc = v - arc - wobble

    # Length envelope: sharp needle-tapered ends, never touching cell border (stays strictly inside |u| < 0.88)
    half_len = 0.84 if variant == 3 else (0.78 if variant >= 1 else 0.72)
    t_len = np.clip(1.0 - np.abs(u) / half_len, 0.0, 1.0)
    taper = np.power(t_len, 0.62 if kind == "stone" else 0.52)

    # Bold, razor-tapered carved blade gouge width (survives 0.22-0.35x world scaling crisply!)
    base_w = (0.072 if variant == 0 else (0.095 if variant == 1 else (0.080 if variant == 2 else 0.118)))
    if kind == "wood":
        base_w *= 1.15

    # Asymmetric directional lighting bias (lower bevel catches sky/sunlight, upper lip casts shadow!)
    sun_side = 0.42 + 0.58 * smoothstep_np(-0.06, 0.07, vc)
    shadow_side = 0.42 + 0.58 * smoothstep_np(0.06, -0.07, vc)

    # High-frequency jagged spalling (stone) or fibrous grain tear (wood)
    if kind == "stone":
        n_edge = fbm(u * 15.0, v * 15.0, seed + 17, 4)
        n_fine = fbm(u * 36.0, v * 36.0, seed + 31, 3)
        chip = np.maximum(0.0, n_edge - 0.48) * 0.125 * taper
        w_eff = base_w * taper * (0.64 + 0.58 * n_edge) + chip
        d = np.abs(vc)
        groove = (1.0 - smoothstep_np(0.20, 0.86, d / np.maximum(w_eff, 1e-4))) * smoothstep_np(0.0, 0.08, t_len)
        groove *= 0.80 + 0.28 * n_fine
        # Crisp crushed-chalk mineral bevel catching light primarily on the sun-facing lower lip!
        rim_outer = w_eff * (1.52 + 0.62 * n_edge)
        bevel = (1.0 - smoothstep_np(0.55, 1.0, d / np.maximum(rim_outer, 1e-4))) * smoothstep_np(0.26, 0.78, d / np.maximum(w_eff, 1e-4))
        bevel *= (0.62 + 0.56 * n_fine) * sun_side * smoothstep_np(0.0, 0.10, t_len)
        # Variant 2: crisp grazing double-edge blade scrape!
        if variant == 2:
            d2 = np.abs(vc - 0.155 - 0.022 * np.sin(u * 7.0))
            t2 = np.clip(1.0 - np.abs(u - 0.08) / 0.58, 0.0, 1.0)
            g2 = (1.0 - smoothstep_np(0.012, 0.038 * np.power(t2, 0.6) + 0.006, d2)) * smoothstep_np(0.0, 0.12, t2)
            groove = np.maximum(groove, g2 * 0.84)
            bevel = np.maximum(bevel, (1.0 - smoothstep_np(0.020, 0.062 * np.power(t2, 0.6) + 0.008, d2)) * smoothstep_np(0.0, 0.12, t2) * 0.70)
        # Sharp, distinct branching hairline granite fractures extending outward from the gouge!
        cracks = np.zeros_like(u)
        n_cracks = 5 if variant == 3 else (3 if variant == 1 else 2)
        for ck in range(n_cracks):
            u0 = rng.uniform(-0.34, 0.34)
            v0 = 0.0
            ang = (1.0 if ck % 2 == 0 else -1.0) * rng.uniform(0.45, 1.28)
            clen = rng.uniform(0.32, 0.62) if variant == 3 else rng.uniform(0.20, 0.42)
            ca, sa = cos(ang), sin(ang)
            du, dv = u - u0, vc - v0
            along = du * ca + dv * sa
            jagged = (fbm(u * 20.0 + ck * 7.0, v * 20.0, seed + 90 + ck, 3) - 0.5) * 0.082
            perp = np.abs(-du * sa + dv * ca + jagged)
            ct = np.clip(1.0 - along / clen, 0.0, 1.0)
            in_seg = (along > 0.015) & (along < clen)
            cr = (1.0 - smoothstep_np(0.006, 0.024 * ct + 0.005, perp)) * np.where(in_seg, np.power(ct, 0.65), 0.0)
            cracks = np.maximum(cracks, cr * 0.96)
        groove = np.maximum(groove, cracks * 0.85)
        bruise = np.clip(cracks + (1.0 - smoothstep_np(0.55, 1.38, d / np.maximum(rim_outer, 1e-4))) * 0.42 * shadow_side * taper, 0.0, 1.0)
    else:
        # Wood / oak chop cleft: crisp V-cut with splintered grain & directional pale fresh heartwood!
        n_grain = fbm(u * 26.0, v * 8.0, seed + 23, 4)
        n_bark = fbm(u * 13.0, v * 18.0, seed + 41, 4)
        splinter_fray = np.maximum(0.0, n_grain - 0.46) * 0.115 * taper
        w_eff = base_w * taper * (0.68 + 0.52 * n_bark) + splinter_fray
        d = np.abs(vc)
        # Deep dark inner V-cleft
        groove = (1.0 - smoothstep_np(0.12, 0.60, d / np.maximum(w_eff, 1e-4))) * smoothstep_np(0.0, 0.07, t_len)
        groove *= 0.84 + 0.22 * n_grain
        # Exposed fresh pale heartwood beveled edge (brighter on sunlit lower edge of cut!)
        heart_w = w_eff * (1.58 + 0.52 * n_grain)
        bevel = (1.0 - smoothstep_np(0.50, 0.98, d / np.maximum(heart_w, 1e-4))) * smoothstep_np(0.20, 0.58, d / np.maximum(w_eff, 1e-4))
        bevel *= (0.72 + 0.42 * n_grain) * (0.58 + 0.54 * sun_side) * smoothstep_np(0.0, 0.09, t_len)
        # Torn outer dark bark lip & subtle shadow shoulder
        bark_lip = (1.0 - smoothstep_np(0.78, 1.35, d / np.maximum(heart_w, 1e-4))) * smoothstep_np(0.60, 1.0, d / np.maximum(heart_w, 1e-4))
        bruise = np.clip(bark_lip * (0.62 + 0.50 * n_bark) * shadow_side * taper, 0.0, 1.0)

    # Guarantee zero pixel bleed near tile borders
    border = (1.0 - smoothstep_np(0.86, 0.96, np.abs(u))) * (1.0 - smoothstep_np(0.82, 0.95, np.abs(v)))
    groove = np.clip(groove * border, 0.0, 1.0)
    bevel = np.clip(bevel * border, 0.0, 1.0)
    bruise = np.clip(bruise * border, 0.0, 1.0)
    alpha = np.clip(np.maximum(np.maximum(groove * 1.35, bevel * 1.20), bruise * 1.05), 0.0, 1.0)
    return np.stack([groove, bevel, bruise, alpha], axis=-1)


def save_rgba_png(path: Path, rgba_float: np.ndarray) -> None:
    h, w, _ = rgba_float.shape
    img = bpy.data.images.new(path.stem, width=w, height=h, alpha=True)
    # Blender image buffer is bottom-to-top
    flipped = np.flipud(np.clip(rgba_float, 0.0, 1.0)).astype(np.float32)
    img.pixels.foreach_set(flipped.ravel())
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def bake_scars_atlas() -> None:
    tile = 256
    atlas = np.zeros((tile * 2, tile * 4, 4), dtype=np.float64)
    preview = np.zeros((tile * 2, tile * 4, 4), dtype=np.float64)
    preview[..., 3] = 1.0

    for col_i in range(4):
        st = make_scar_tile(tile, "stone", col_i)
        wd = make_scar_tile(tile, "wood", col_i)
        atlas[0:tile, col_i * tile : (col_i + 1) * tile] = st
        atlas[tile : tile * 2, col_i * tile : (col_i + 1) * tile] = wd

        # Render human-readable preview over stone (top) and oak bark (bottom)
        s_bg = np.array([0.42, 0.41, 0.38])
        g, b, cr, a = st[..., 0:1], st[..., 1:2], st[..., 2:3], st[..., 3:4]
        s_col = s_bg * (1.0 - 0.35 * cr)
        s_col = s_col * (1.0 - 0.72 * b) + np.array([0.88, 0.86, 0.81]) * (0.72 * b)
        s_col = s_col * (1.0 - 0.88 * g) + np.array([0.09, 0.10, 0.12]) * (0.88 * g)
        preview[0:tile, col_i * tile : (col_i + 1) * tile, :3] = np.clip(s_col, 0.0, 1.0)

        w_bg = np.array([0.33, 0.23, 0.16])
        g, b, br, a = wd[..., 0:1], wd[..., 1:2], wd[..., 2:3], wd[..., 3:4]
        w_col = w_bg * (1.0 - 0.45 * br)
        w_col = w_col * (1.0 - 0.82 * b) + np.array([0.78, 0.60, 0.39]) * (0.82 * b)
        w_col = w_col * (1.0 - 0.90 * g) + np.array([0.11, 0.07, 0.04]) * (0.90 * g)
        preview[tile : tile * 2, col_i * tile : (col_i + 1) * tile, :3] = np.clip(w_col, 0.0, 1.0)

    save_rgba_png(OUT_VFX / "scars_atlas.png", atlas)
    save_rgba_png(SCRATCH / "scars_preview.png", preview)
    print(f"baked {OUT_VFX / 'scars_atlas.png'} and preview", flush=True)


if __name__ == "__main__":
    bake_debris_atlas()
    bake_scars_atlas()
    print("INTERACT_ASSETS_BAKE_OK")
