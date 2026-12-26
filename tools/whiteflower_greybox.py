"""Blender 5.2 Greybox Builder & Three-View Clay Renderer for Old Post Bridge -> Whiteflower Pass.
Run:
  & 'D:\\Install\\blender\\blender.exe' -b --factory-startup --python-exit-code 17 -P tools/whiteflower_greybox.py
"""
import math
from math import cos, exp, pi, sin
from pathlib import Path
import random
import sys

import bpy
import bmesh
from mathutils import Euler, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import dawn_midground_forest as f
import whiteflower_profile as wp

ROOT = f.ROOT
OUT_GLB = ROOT / "godot_project/valley/grove"
OUT_RENDERS = ROOT / "exports/valley/whiteflower_pass/greybox"
OUT_RENDERS.mkdir(parents=True, exist_ok=True)
OUT_GLB.mkdir(parents=True, exist_ok=True)


def make_clay_mat(name, rgba, rough=0.88):
    mat = bpy.data.materials.new(name=name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF") if mat.node_tree else None
    if not bsdf:
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = rough
    return mat


def add_faceted_rock(acc, origin, size, rot_euler, rng, subdiv=2, col=(0.56, 0.54, 0.51, 1.0)):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    bm.verts.index_update()
    dirs = [v.co.copy() for v in bm.verts]
    faces = [tuple(v.index for v in fc.verts) for fc in bm.faces]
    bm.free()

    planes = []
    for axis in range(3):
        for sign in (-1, 1):
            n = Vector([rng.uniform(-0.24, 0.24) for _ in range(3)])
            n[axis] = sign
            planes.append(n.normalized() / rng.uniform(0.76, 1.05))
    for _ in range(4):
        planes.append(Vector([rng.uniform(-1, 1) for _ in range(3)]).normalized() / rng.uniform(0.92, 1.24))

    rot = Euler(rot_euler).to_matrix()
    offset = len(acc.verts)
    norms = []
    cols = []
    for d in dirs:
        w = [max(0.0, d.dot(p)) ** 20 for p in planes]
        dist = sum(w) ** (-1.0 / 20.0)
        n = sum((p * wi for p, wi in zip(planes, w)), Vector()).normalized()
        local = Vector((d.x * dist * size.x, d.y * dist * size.y, d.z * dist * size.z))
        p = origin + rot @ local
        acc.add_vert(p)
        nn = (rot @ Vector((n.x / size.x, n.y / size.y, n.z / size.z))).normalized()
        norms.append(tuple(nn))
        shade = 0.78 + 0.25 * wp.clamp(0.5 + 0.5 * nn.z)
        cols.append((col[0] * shade, col[1] * shade, col[2] * shade, col[3]))
    for fc in faces:
        a, b, c = (Vector(acc.verts[offset + i]) for i in fc)
        flat = (b - a).cross(c - a).normalized()
        bevel = [Vector(norms[i]).lerp(flat, 0.44).normalized() for i in fc]
        acc.add_face([offset + i for i in fc], [(0, 0)] * 3, [cols[i] for i in fc], bevel)


def build_grid_strip(acc, xs, ys, z_fn, col_fn):
    nx, ny = len(xs), len(ys)
    grid = []
    for x in xs:
        row = []
        for y in ys:
            z = z_fn(x, y)
            ox, oy = x, y
            if y < -0.55:
                lip = wp.near_lip_y(x)
                if y < lip:
                    under = wp.clamp((lip - y) / 1.5)
                    oy = y + 0.30 * sin(under * pi)
            idx = acc.add_vert((ox, oy, z))
            row.append((idx, ox, oy, z, col_fn(x, y, z)))
        grid.append(row)

    for ix in range(nx - 1):
        for iy in range(ny - 1):
            p00, p10 = grid[ix][iy], grid[ix + 1][iy]
            p11, p01 = grid[ix + 1][iy + 1], grid[ix][iy + 1]
            v00, v10, v11, v01 = Vector(p00[1:4]), Vector(p10[1:4]), Vector(p11[1:4]), Vector(p01[1:4])
            n1 = (v10 - v00).cross(v11 - v00)
            n1 = n1.normalized() if n1.length > 1e-6 else Vector((0, 0, 1))
            n2 = (v11 - v00).cross(v01 - v00)
            n2 = n2.normalized() if n2.length > 1e-6 else Vector((0, 0, 1))
            nm = (n1 + n2).normalized()
            acc.add_face([p00[0], p10[0], p11[0], p01[0]],
                         [(p00[1] * 0.2, p00[2] * 0.2), (p10[1] * 0.2, p10[2] * 0.2),
                          (p11[1] * 0.2, p11[2] * 0.2), (p01[1] * 0.2, p01[2] * 0.2)],
                         [p00[4], p10[4], p11[4], p01[4]],
                         [nm, nm, nm, nm])


def add_greybox_tree(acc, base, height, r_base, lean_x, lean_y, rng, boughs=None, col=(0.40, 0.36, 0.33)):
    pts, rads = [], []
    steps = 14
    for i in range(steps + 1):
        t = i / steps
        w = t * (2.0 - t)
        p = Vector((
            base.x + lean_x * w + 0.16 * sin(t * 5.0),
            base.y + lean_y * w + 0.12 * cos(t * 4.0),
            base.z - 0.35 + height * t,
        ))
        r = max(0.05, r_base * (1.02 - 0.85 * (t ** 1.3) + 0.55 * exp(-t * 14.0)))
        pts.append(p)
        rads.append(r)
    f.add_organic_tube(acc, pts, rads, 8, col, 0.45, 0.9, rng, ridge_amp=0.06)
    if boughs:
        for t_start, dx, dy, dz, r_mul in boughs:
            idx = int(t_start * steps)
            p0, r0 = pts[idx], rads[idx] * r_mul
            bpts, brads = [], []
            for j in range(11):
                s = j / 10.0
                bpts.append(p0 + Vector((dx * s, dy * s, dz * s + 0.35 * sin(pi * s))))
                brads.append(max(0.04, r0 * (1.0 - 0.82 * s)))
            f.add_organic_tube(acc, bpts, brads, 6, col, 0.45, 0.9, rng, ridge_amp=0.05)


def build_greybox():
    f.clear_scene()
    rng = random.Random(20261224)

    col_bg = f.get_or_create_collection("Pass_BG_Greybox")
    col_fg = f.get_or_create_collection("Pass_FG_Greybox")
    col_ref = f.get_or_create_collection("Clay_Render_Only")

    mat_earth = make_clay_mat("Clay_Earth", (0.58, 0.57, 0.54, 1.0))
    mat_stone = make_clay_mat("Clay_Stone", (0.48, 0.49, 0.51, 1.0))
    mat_wood = make_clay_mat("Clay_Wood", (0.36, 0.33, 0.31, 1.0))
    mat_fg = make_clay_mat("Clay_FG_Bank", (0.44, 0.41, 0.38, 1.0))
    mat_bridge = make_clay_mat("Clay_BridgeRef", (0.42, 0.43, 0.46, 1.0))

    bg_earth = f.MeshAccumulator("Earth_Pass", mat_earth)
    bg_stone = f.MeshAccumulator("Stone_Pass", mat_stone)
    bg_wood = f.MeshAccumulator("Oak_Pass", mat_wood)
    fg_earth = f.MeshAccumulator("Earth_FG", mat_fg)
    fg_wood = f.MeshAccumulator("Oak_FG", mat_wood)
    fg_stone = f.MeshAccumulator("Stone_FG", mat_stone)

    # 1. BG + Walkable terrain (Y in [-0.35 .. +36.0], X in [61.2 .. 118.0])
    xs_bg = [61.2 + i * 0.45 for i in range(127)]
    ys_bg = [-0.35, -0.10, 0.15, 0.45, 0.80, 1.25, 1.80, 2.50, 3.40, 4.50,
             5.80, 7.40, 9.40, 11.8, 14.6, 18.0, 22.0, 27.0, 32.0, 37.0]

    def bg_color(x, y, z):
        if -0.35 <= y <= 1.05 and x >= 62.2:
            return (0.76, 0.72, 0.65, 1.0)
        t = wp.clamp((y - 1.05) / 14.0)
        return (wp.lerp(0.54, 0.45, t), wp.lerp(0.56, 0.50, t), wp.lerp(0.51, 0.49, t), 1.0)

    build_grid_strip(bg_earth, xs_bg, ys_bg, wp.valley_terrain_z, bg_color)

    # 2. FG Undercut Bank (Y in [-4.8 .. -0.35], X in [61.8 .. 117.5])
    xs_fg = [61.8 + i * 0.45 for i in range(125)]
    ys_fg = [-4.80, -3.90, -3.10, -2.45, -1.95, -1.55, -1.20, -0.92, -0.68, -0.50, -0.35]

    def fg_color(x, y, z):
        lip = wp.near_lip_y(x)
        return (0.52, 0.49, 0.45, 1.0) if y >= lip else (0.30, 0.27, 0.25, 1.0)

    build_grid_strip(fg_earth, xs_fg, ys_fg, wp.valley_terrain_z, fg_color)

    # 3. East Bridge Abutment Stepped Wing-Wall & Buried Boulder Bank (ref02/ref03 1:3.2 ratio!)
    # Front/camera-side stepped stone courses & mossy boulders burying the east arch springpoint
    for i in range(7):
        t = i / 6.0
        sx = 61.9 + t * 4.4
        sz = wp.road_z(sx) - 0.14 - 0.28 * t
        # Back wing wall stones stepping down into soil
        add_faceted_rock(bg_stone, Vector((sx, 1.25 + 0.35 * t, sz)),
                         Vector((0.62, 0.50, 0.36 - 0.10 * t)), (0.04, -0.10 * t, 0.14 * t), rng)
        # Water-side lower boulder armor
        add_faceted_rock(bg_stone, Vector((sx - 0.15, 2.7 + 0.7 * t, sz - 0.85 - 0.32 * t)),
                         Vector((0.82, 0.70, 0.56)), (0.10, 0.14, rng.uniform(-0.4, 0.4)), rng)
    # Camera-facing abutment boulders wrapping down under bridge east end (fixes sharp vertical dirt edge!)
    for bx, by, bz, bsx, bsy, bsz in [
        (62.2, -0.85, 1.45, 0.85, 0.65, 0.62),
        (62.8, -1.05, 0.85, 0.95, 0.72, 0.72),
        (63.6, -1.15, 0.55, 1.05, 0.75, 0.68),
        (64.5, -1.25, 0.25, 0.92, 0.68, 0.58),
        (62.5, -1.45, -0.35, 1.15, 0.82, 0.85),
    ]:
        add_faceted_rock(fg_stone, Vector((bx, by, bz)), Vector((bsx, bsy, bsz)),
                         (0.06, -0.12, rng.uniform(-0.3, 0.3)), rng)

    # Scattered flat cobblestones tapering onto soil path (ref01 Hisley Bridge roadway!)
    for cx, cy, cw in [(62.8, 0.1, 0.48), (63.4, -0.1, 0.42), (64.0, 0.22, 0.38),
                       (64.7, -0.05, 0.32), (65.4, 0.18, 0.26)]:
        add_faceted_rock(bg_stone, Vector((cx, cy, wp.road_z(cx) - 0.11)),
                         Vector((cw, cw * 0.8, 0.13)), (0.0, -0.08, rng.uniform(-0.3, 0.3)), rng, subdiv=1)

    # 4. Layered Dartmoor Granite Rock Shoulder (x=75.2 .. 81.2 m) — broad tilted rock strata, NOT stacked balls!
    for rx, ry, rsx, rsy, rsz, ryaw in [
        (75.8, 1.95, 1.75, 1.05, 0.85, 0.18),
        (77.3, 1.65, 2.20, 1.15, 1.05, 0.24),
        (78.9, 1.85, 2.05, 1.10, 0.92, 0.16),
        (80.5, 2.40, 1.65, 1.05, 0.72, 0.08),
        (76.8, 3.15, 2.40, 1.35, 1.25, 0.20),
        (79.0, 3.55, 2.30, 1.30, 1.15, 0.12),
    ]:
        rz = wp.valley_terrain_z(rx, ry)
        add_faceted_rock(bg_stone, Vector((rx, ry, rz + rsz * 0.15)),
                         Vector((rsx, rsy, rsz)), (0.05, -ryaw, rng.uniform(-0.25, 0.25)), rng)
    # Camera-near bedrock lip protruding under path at granite shoulder
    add_faceted_rock(fg_stone, Vector((77.9, -1.15, wp.road_z(77.9) - 0.72)),
                     Vector((1.65, 0.78, 0.68)), (0.06, -0.24, 0.14), rng)

    # 5. Foreground Undercut Exposed Root Claws (Layer 2: sweep past camera!)
    for rx, r_len, rad in [(69.6, 2.6, 0.21), (71.6, 2.4, 0.18), (90.1, 3.1, 0.24), (100.8, 3.4, 0.26)]:
        lip_y = wp.near_lip_y(rx)
        rz = wp.road_z(rx) - 0.12
        for side in (-1.0, 1.0):
            pts, rads = [], []
            for i in range(9):
                t = i / 8.0
                pts.append(Vector((
                    rx + side * r_len * 0.55 * t + 0.14 * sin(t * 4.5),
                    wp.lerp(-0.42, lip_y - 0.45, wp.smoothstep(0.0, 0.85, t)),
                    rz - 0.10 - 1.35 * (t ** 1.6) + 0.16 * sin(pi * t),
                )))
                rads.append(max(0.035, rad * (1.0 - 0.82 * t)))
            f.add_organic_tube(fg_wood, pts, rads, 6, (0.35, 0.31, 0.28), 0.4, 0.9, rng, ridge_amp=0.07)

    # 6. Hero Architectural Trees (kept clear of key pause silhouettes!)
    # A) Bridge abutment shoulder tree (ref02 Hisley Bridge!)
    add_greybox_tree(bg_wood, Vector((65.6, 2.4, wp.valley_terrain_z(65.6, 2.4))),
                     12.4, 0.42, -1.35, 0.4, rng,
                     boughs=[(0.48, -3.6, -0.4, 1.2, 0.52), (0.62, 2.8, 0.6, 1.4, 0.48)])
    # B) Stage 1 hollow entry framing trunk (offset at x=68.2 so hollow center x=71.2 is clean!)
    add_greybox_tree(fg_wood, Vector((68.2, -1.95, wp.valley_terrain_z(68.2, -1.95))),
                     10.4, 0.30, 0.75, -0.2, rng,
                     boughs=[(0.56, 3.4, 0.1, 0.9, 0.45)])
    # C) Rock shoulder upper framing oak (screens Stage 2 flower sea until lookout clearing!)
    add_greybox_tree(bg_wood, Vector((77.2, 2.9, wp.valley_terrain_z(77.2, 2.9))),
                     14.2, 0.54, -0.8, 0.3, rng,
                     boughs=[(0.42, 3.8, -0.6, 0.7, 0.55), (0.58, -3.2, 0.4, 1.1, 0.48)])
    # D) HERO LEANING VETERAN OAK framing top of Stage 2 Whiteflower Amphitheater!
    add_greybox_tree(bg_wood, Vector((102.8, 3.2, wp.valley_terrain_z(102.8, 3.2))),
                     12.0, 0.76, -4.8, -0.5, rng,
                     boughs=[
                         (0.42, -11.2, -0.8, 0.65, 0.58),
                         (0.56, -7.2, 1.2, 1.9, 0.46),
                         (0.62, 4.8, 0.8, 2.2, 0.44),
                     ])
    # E) Fallen moss log diagonal on Stage 2 slope (directly inspired by ref06!)
    log_pts = [Vector((90.5 + i * 0.9, 4.4 - 0.12 * i, wp.valley_terrain_z(90.5 + i * 0.9, 4.4 - 0.12 * i) + 0.24)) for i in range(8)]
    f.add_organic_tube(bg_wood, log_pts, [0.34 - 0.025 * i for i in range(8)], 8, (0.34, 0.31, 0.28), 0.4, 0.9, rng, ridge_amp=0.06)

    # F) Background rhythm trunks on the receding woodland amphitheater
    for tx, ty, th, tr, tl in [
        (69.5, 9.5, 15.0, 0.42, 1.2), (74.5, 11.0, 16.0, 0.48, -1.0),
        (84.5, 9.8, 15.5, 0.44, 0.8), (88.5, 12.5, 16.5, 0.50, -1.2),
        (94.0, 14.5, 17.0, 0.52, 0.6), (98.5, 11.0, 15.5, 0.46, -0.8),
        (108.5, 6.2, 15.0, 0.54, -1.4), (112.5, 2.9, 13.5, 0.58, -1.8),
    ]:
        add_greybox_tree(bg_wood, Vector((tx, ty, wp.valley_terrain_z(tx, ty))), th, tr, tl, 0.0, rng)

    bg_objs = [acc.to_blender_object(col_bg) for acc in (bg_earth, bg_stone, bg_wood)]
    fg_objs = [acc.to_blender_object(col_fg) for acc in (fg_earth, fg_wood, fg_stone)]

    f.export_objects(bg_objs, OUT_GLB / "whiteflower_pass_bg.glb")
    f.export_objects(fg_objs, OUT_GLB / "whiteflower_pass_fg.glb")

    # Diagnostic reference bridge, water & hero markers (NOT exported to GLB)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    me = bpy.data.meshes.new("BridgeDeckRef")
    bm.to_mesh(me)
    bm.free()
    br = bpy.data.objects.new("BridgeDeckRef", me)
    br.scale = (18.0, 2.8, 0.55)
    br.location = (53.6, 0.2, wp.BRIDGE_DECK_Z - 0.28)
    br.data.materials.append(mat_bridge)
    col_ref.objects.link(br)

    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=1.0)
    wme = bpy.data.meshes.new("WaterRef")
    bm.to_mesh(wme)
    bm.free()
    water = bpy.data.objects.new("WaterRef", wme)
    water.scale = (58.0, 32.0, 1.0)
    water.location = (82.0, 14.0, -2.73)
    water.data.materials.append(make_clay_mat("Clay_Water", (0.28, 0.36, 0.39, 1.0), rough=0.35))
    col_ref.objects.link(water)

    mat_hero = make_clay_mat("Clay_HeroMarker", (0.76, 0.16, 0.16, 1.0), rough=0.6)
    for hx in (58.0, 71.2, 83.2, 95.8, 111.2):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.32, radius2=0.18, depth=2.50)
        hme = bpy.data.meshes.new(f"Hero_{hx}")
        bm.to_mesh(hme)
        bm.free()
        ho = bpy.data.objects.new(f"Hero_{hx}", hme)
        ho.location = (hx, 0.0, wp.road_z(hx) + 1.25)
        ho.data.materials.append(mat_hero)
        col_ref.objects.link(ho)

    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "art/whiteflower_pass_greybox.blend"), compress=True)

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1440
    scene.render.resolution_y = 810
    scene.render.image_settings.file_format = "PNG"
    scene.world = bpy.data.worlds.new("ClayWorld")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.16, 0.19, 0.21, 1.0)
        bg.inputs["Strength"].default_value = 0.7

    sun_data = bpy.data.lights.new("SunKey", type="SUN")
    sun_data.energy = 3.2
    sun = bpy.data.objects.new("SunKey", sun_data)
    sun.rotation_euler = (math.radians(48), math.radians(-18), math.radians(-135))
    scene.collection.objects.link(sun)

    fill_data = bpy.data.lights.new("SunFill", type="SUN")
    fill_data.energy = 0.85
    fill = bpy.data.objects.new("SunFill", fill_data)
    fill.rotation_euler = (math.radians(65), 0.0, math.radians(45))
    scene.collection.objects.link(fill)

    cam_data = bpy.data.cameras.new("ClayCam")
    cam = bpy.data.objects.new("ClayCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam

    def look_at(loc, target, ortho=False, ortho_scale=62.0, lens=38.0):
        cam.location = Vector(loc)
        direction = Vector(target) - Vector(loc)
        cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        cam_data.type = "ORTHO" if ortho else "PERSP"
        cam_data.ortho_scale = ortho_scale
        cam_data.lens = lens
        cam_data.clip_end = 300.0

    look_at((86.0, -45.0, 5.2), (86.0, 2.0, 4.8), ortho=True, ortho_scale=64.0)
    scene.render.filepath = str(OUT_RENDERS / "01_clay_side.png")
    bpy.ops.render.render(write_still=True)

    look_at((86.5, 7.5, 58.0), (86.5, 7.5, 0.0), ortho=True, ortho_scale=62.0)
    cam.rotation_euler = (0.0, 0.0, 0.0)
    scene.render.filepath = str(OUT_RENDERS / "02_clay_top.png")
    bpy.ops.render.render(write_still=True)

    look_at((53.0, -24.0, 22.0), (86.0, 5.5, 3.2), ortho=False, lens=34.0)
    scene.render.filepath = str(OUT_RENDERS / "03_clay_oblique.png")
    bpy.ops.render.render(write_still=True)

    look_at((54.5, -10.5, 3.4), (67.5, 1.5, 2.1), ortho=False, lens=35.0)
    scene.render.filepath = str(OUT_RENDERS / "04_clay_photo_match.png")
    bpy.ops.render.render(write_still=True)

    print("GREYBOX_V2_OK", len(bg_objs), len(fg_objs))


if __name__ == "__main__":
    build_greybox()
