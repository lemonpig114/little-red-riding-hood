"""Generate hand-painted storybook gouache textures for the Act I 3D midground.
Run: py tools/dawn_midground_textures.py

All palettes and brush techniques match docs/midground_refs/01_forest.png and
02_bridge_original.png (neutral morning-daylight base pigments so runtime 3D
lighting drives morning-to-sunset shifts naturally without double-tinting).
"""
from math import cos, pi, sin, sqrt, tau
from pathlib import Path
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "godot_project/opening/midground/textures"
OUT.mkdir(parents=True, exist_ok=True)


def rgb(hex_code):
    return tuple(bytes.fromhex(hex_code)) if isinstance(hex_code, str) else tuple(int(v) for v in hex_code)


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    ca, cb = rgb(a), rgb(b)
    return tuple(int(round(ca[i] + (cb[i] - ca[i]) * t)) for i in range(3))


def jitter(c, amt, rng):
    ca = rgb(c)
    k = rng.uniform(-amt, amt)
    return tuple(max(0, min(255, int(round(v + k)))) for v in ca)


def fbm_field(np_rng, w, h, scales):
    acc = np.zeros((h, w), dtype=np.float32)
    for sx, sy, weight in scales:
        gw = max(2, w // sx)
        gh = max(2, h // sy)
        grid = np_rng.standard_normal((gh, gw), dtype=np.float32)
        # Tileable pad wrap before bicubic resize
        pad = np.pad(grid, ((1, 1), (1, 1)), mode="wrap")
        up = np.array(
            Image.fromarray(pad).resize((w + 2 * sx, h + 2 * sy), Image.Resampling.BICUBIC),
            dtype=np.float32,
        )
        acc += up[sy : sy + h, sx : sx + w] * weight
    return acc


def apply_gouache_finish(im, seed, warp=1.35, grain=1.0, blur=0.35, tileable=False):
    w, h = im.size
    np_rng = np.random.default_rng(seed)
    dx = fbm_field(np_rng, w, h, [(12, 12, 0.7), (4, 4, 0.35)]) * warp
    dy = fbm_field(np_rng, w, h, [(10, 10, 0.7), (3, 3, 0.35)]) * warp
    yy, xx = np.ogrid[:h, :w]
    if tileable:
        ix = (np.round(xx + dx).astype(np.int32)) % w
        iy = (np.round(yy + dy).astype(np.int32)) % h
    else:
        ix = np.clip(np.round(xx + dx).astype(np.int32), 0, w - 1)
        iy = np.clip(np.round(yy + dy).astype(np.int32), 0, h - 1)
    arr = np.asarray(im)[iy, ix].astype(np.float32)
    paper = (
        fbm_field(np_rng, w, h, [(32, 24, 2.4), (10, 8, 1.8), (4, 4, 1.5), (2, 2, 1.6)]) * grain
    )
    arr[:, :, :3] = np.clip(arr[:, :, :3] + paper[:, :, None], 0, 255)
    out = Image.fromarray(arr.astype(np.uint8), mode=im.mode)
    if blur > 0.0:
        if im.mode == "RGBA":
            out = out.convert("RGBa").filter(ImageFilter.GaussianBlur(blur)).convert("RGBA")
        else:
            out = out.filter(ImageFilter.GaussianBlur(blur))
    return out


def brush_dab(draw, cx, cy, rx, ry, color, angle, rng, lobes=7):
    pts = []
    ca, sa = cos(angle), sin(angle)
    for i in range(lobes):
        a = i * tau / lobes
        r_mod = rng.uniform(0.74, 1.18)
        lx = cos(a) * rx * r_mod
        ly = sin(a) * ry * r_mod
        pts.append((cx + lx * ca - ly * sa, cy + lx * sa + ly * ca))
    draw.polygon(pts, fill=color)


def paint_leaf_clump(draw, ox, oy, size, pal, rng, dense=False, airy=False):
    """Paint one rich storybook gouache leaf-cluster cell (512x512).
    Uses big irregular silhouette lobes + medium layered brush clusters + crisp
    dry-brush edge strokes so 3D canopy cards read like painted foliage masses.
    """
    dark, mid, lit, accent = pal
    cx = ox + size * 0.5
    cy = oy + size * 0.52
    rad = size * (0.38 if dense else 0.36)

    # 1. Outer irregular scalloped shadow under-paint (gives bold readable silhouette)
    n_lobes = 16 if dense else (11 if airy else 14)
    for i in range(n_lobes):
        a = (i / n_lobes) * tau + rng.uniform(-0.22, 0.22)
        dist = rad * rng.uniform(0.28, 0.72 if airy else 0.62)
        lx = cx + cos(a) * dist * 1.10
        ly = cy + sin(a) * dist * 0.90
        lr = rad * rng.uniform(0.30, 0.50 if dense else 0.44)
        c = jitter(dark if sin(a) > 0.1 else mix(dark, mid, 0.45), 6, rng)
        brush_dab(draw, lx, ly, lr * 1.12, lr * 0.76, c + (255,), rng.uniform(-0.4, 0.4), rng, lobes=9)

    # 2. Central painterly foliage body (large overlapping brush dabs)
    count_mid = 68 if dense else (42 if airy else 56)
    for _ in range(count_mid):
        a = rng.uniform(0, tau)
        dist = sqrt(rng.random()) * rad * (0.86 if airy else 0.80)
        lx = cx + cos(a) * dist * 1.08
        ly = cy + sin(a) * dist * 0.88
        # Higher & left side catches slightly more warm pigment variation
        lift = max(0.0, min(1.0, 0.52 - (ly - cy) / (rad * 1.65) - (lx - cx) / (rad * 2.8)))
        if lift < 0.32:
            base = mix(dark, mid, lift / 0.32)
        elif lift < 0.72:
            base = mix(mid, lit, (lift - 0.32) / 0.40)
        else:
            base = mix(lit, accent, (lift - 0.72) / 0.28)
        lr = rad * rng.uniform(0.11, 0.25 if dense else 0.22)
        brush_dab(draw, lx, ly, lr * 1.24, lr * 0.68, jitter(base, 8, rng) + (255,), rng.uniform(-0.6, 0.6), rng, lobes=6)

    # 3. Distinct painted leaf-tip flicks breaking the silhouette (signature storybook look!)
    count_tips = 44 if airy else 32
    for _ in range(count_tips):
        a = rng.uniform(0, tau)
        dist = rad * rng.uniform(0.64, 0.98)
        lx = cx + cos(a) * dist * 1.06
        ly = cy + sin(a) * dist * 0.88
        tip_len = rad * rng.uniform(0.09, 0.19)
        tip_w = tip_len * rng.uniform(0.42, 0.65)
        lift = max(0.0, min(1.0, 0.55 - (ly - cy) / (rad * 1.5) - (lx - cx) / (rad * 2.6)))
        c = lit if lift > 0.58 else (mid if lift > 0.26 else dark)
        if lift > 0.78 and rng.random() < 0.45:
            c = accent
        ang = a + rng.uniform(-0.55, 0.55)
        ca, sa = cos(ang), sin(ang)
        pts = [
            (lx - ca * tip_len * 0.4, ly - sa * tip_len * 0.4),
            (lx + ca * tip_len * 0.25 - sa * tip_w, ly + sa * tip_len * 0.25 + ca * tip_w),
            (lx + ca * tip_len, ly + sa * tip_len),
            (lx + ca * tip_len * 0.3 + sa * tip_w * 0.85, ly + sa * tip_len * 0.3 - ca * tip_w * 0.85),
        ]
        draw.polygon(pts, fill=jitter(c, 9, rng) + (255,))

    # 4. Crisp small painterly highlight & dark-crevice dabs inside the cluster
    for _ in range(28):
        a = rng.uniform(0, tau)
        dist = sqrt(rng.random()) * rad * 0.68
        lx = cx + cos(a) * dist
        ly = cy + sin(a) * dist * 0.82
        lr = rad * rng.uniform(0.045, 0.10)
        is_dark = (ly > cy + rad * 0.05) and (rng.random() < 0.55)
        c = dark if is_dark else (accent if ly < cy - rad * 0.1 else lit)
        brush_dab(draw, lx, ly, lr * 1.3, lr * 0.62, jitter(c, 7, rng) + (255,), rng.uniform(-0.8, 0.8), rng, lobes=5)


def make_foliage_atlas(filename, pal, seed, dense=False, airy=False):
    im = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    draw = ImageDraw.Draw(im)
    rng = random.Random(seed)
    for row in range(2):
        for col_i in range(2):
            paint_leaf_clump(draw, col_i * 512, row * 512, 512, pal, rng, dense=dense, airy=airy)
    im = apply_gouache_finish(im, seed + 17, warp=2.1, grain=1.15, blur=0.4)
    # Dilate RGB color outward into transparent pixels so mipmaps NEVER bleed black fringes!
    arr = np.asarray(im).copy()
    alpha = arr[:, :, 3]
    rgb_buf = arr[:, :, :3].copy()
    mask = alpha > 8
    for _ in range(18):
        for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            shifted_m = np.roll(np.roll(mask, dy, axis=0), dx, axis=1)
            shifted_c = np.roll(np.roll(rgb_buf, dy, axis=0), dx, axis=1)
            fill = (~mask) & shifted_m
            rgb_buf[fill] = shifted_c[fill]
            mask = mask | fill
    arr[:, :, :3] = rgb_buf
    Image.fromarray(arr, mode="RGBA").save(OUT / filename, compress_level=4)
    print("saved", filename)


def make_bark(filename, base_hex, mid_hex, lit_hex, moss_hex, seed, birch_marks=False):
    """Tileable 1024x1024 hand-painted gouache bark with longitudinal dry-brush streaks."""
    w, h = 1024, 1024
    im = Image.new("RGB", (w, h), rgb(mid_hex))
    draw = ImageDraw.Draw(im)
    rng = random.Random(seed)

    # Broad vertical painterly tone bands (breaks cylindrical CG look!)
    for i in range(42):
        x0 = rng.uniform(0, w)
        bw = rng.uniform(14, 58)
        c = mix(base_hex, lit_hex, rng.uniform(0.10, 0.85))
        pts_l, pts_r = [], []
        for s in range(17):
            y = (s / 16.0) * h
            wob = 9.0 * sin(s * 0.78 + i) + 4.0 * cos(s * 1.5 + i * 2)
            pts_l.append((x0 - bw * 0.5 + wob, y))
            pts_r.append((x0 + bw * 0.5 + wob, y))
        for wrap_x in (-w, 0, w):
            poly = [(px + wrap_x, py) for px, py in pts_l + pts_r[::-1]]
            draw.polygon(poly, fill=jitter(c, 8, rng))

    # Longitudinal dry-brush bark fissures and highlight splinters
    for _ in range(380):
        x = rng.uniform(0, w)
        y = rng.uniform(0, h)
        seg_h = rng.uniform(45, 240)
        seg_w = rng.uniform(2.5, 11.0)
        is_dark = rng.random() < 0.56
        c = jitter(base_hex if is_dark else lit_hex, 10, rng)
        if not is_dark and rng.random() < 0.25:
            c = jitter(moss_hex, 8, rng)
        for wrap_x in (-w, 0, w):
            for wrap_y in (-h, 0, h):
                if -seg_h < y + wrap_y < h + seg_h and -seg_w < x + wrap_x < w + seg_w:
                    pts = [
                        (x + wrap_x, y + wrap_y),
                        (x + wrap_x + seg_w * 0.65, y + wrap_y + seg_h * 0.35),
                        (x + wrap_x + seg_w * 0.2, y + wrap_y + seg_h),
                        (x + wrap_x - seg_w * 0.45, y + wrap_y + seg_h * 0.55),
                    ]
                    draw.polygon(pts, fill=c)

    if birch_marks:
        # Subtle horizontal dark lenticels for distant woodland birches
        for _ in range(210):
            x = rng.uniform(0, w)
            y = rng.uniform(0, h)
            lw = rng.uniform(12, 46)
            lh = rng.uniform(2.5, 7.5)
            c = jitter("443c35", 8, rng)
            for wrap_x in (-w, 0, w):
                brush_dab(draw, x + wrap_x, y, lw * 0.5, lh * 0.5, c, rng.uniform(-0.1, 0.1), rng, lobes=5)

    im = apply_gouache_finish(im, seed + 31, warp=1.4, grain=1.25, blur=0.35, tileable=True)
    im.save(OUT / filename, compress_level=4)
    print("saved", filename)


def make_grass_and_flowers():
    """1024x512 RGBA atlas (4 cols x 2 rows):
    Row 0: 4 painterly grass & fern tuft varieties (neutral green-gold so terrain color tints them)
    Row 1: 4 wildflower clusters (white meadow daisies, pale-lavender bluebells, cream blossoms, warm golden-ochre grass)
    """
    w, h = 1024, 512
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(im)
    rng = random.Random(4211)

    # Row 0: 4 grass/fern tuft cells (256x256 each)
    grass_pals = [
        ("586e3b", "7f9145", "a9b456"),
        ("4e6437", "728742", "9eab50"),
        ("67783f", "909c49", "bbc060"),
        ("465e39", "667d41", "8e9e4c"),  # fern-like broad blades
    ]
    for ci, pal in enumerate(grass_pals):
        ox = ci * 256
        cx = ox + 128
        by = 246
        blades = 13 if ci < 3 else 9
        for b in range(blades):
            t = (b / max(1, blades - 1)) * 2.0 - 1.0
            bx = cx + t * 58 + rng.uniform(-8, 8)
            bh = rng.uniform(95, 195) * (1.0 - 0.34 * abs(t))
            lean = t * rng.uniform(32, 68) + rng.uniform(-14, 14)
            bw = rng.uniform(9, 17) if ci < 3 else rng.uniform(16, 26)
            col_c = jitter(pal[2] if b % 3 == 0 else (pal[1] if b % 2 == 0 else pal[0]), 7, rng) + (255,)
            pts = [
                (bx - bw * 0.5, by),
                (bx + lean * 0.35 - bw * 0.42, by - bh * 0.52),
                (bx + lean, by - bh),
                (bx + lean * 0.45 + bw * 0.45, by - bh * 0.44),
                (bx + bw * 0.5, by),
            ]
            draw.polygon(pts, fill=col_c)

    # Row 1: 4 wildflower / meadow accent cells (256x256 each, y=256..512)
    flower_specs = [
        # (stem_pal, petal_colors, center_color, style)
        (("576e3a", "7d8f44"), ("f7eed2", "fff6de", "ebe2be"), "dfb14b", "daisy"),
        (("556b3d", "768a46"), ("c2b6df", "d4caed", "a9a1cf"), "eee4c6", "bell"),
        (("62743e", "899848"), ("fae49c", "ffeeb5", "e2c26b"), "d48e3b", "buttercup"),
        (("7b6d3c", "a68e49"), ("c8a556", "dbb865", "b48e48"), "e8ca77", "seedhead"),
    ]
    for ci, (spal, ppal, center, style) in enumerate(flower_specs):
        ox = ci * 256
        cx = ox + 128
        by = 502
        # Leafy base tuft
        for b in range(11):
            t = (b / 10.0) * 2.0 - 1.0
            bx = cx + t * 62 + rng.uniform(-8, 8)
            bh = rng.uniform(55, 115) * (1.0 - 0.32 * abs(t))
            lean = t * rng.uniform(22, 48)
            bw = rng.uniform(9, 15)
            pts = [
                (bx - bw * 0.5, by),
                (bx + lean * 0.4 - bw * 0.35, by - bh * 0.5),
                (bx + lean, by - bh),
                (bx + lean * 0.5 + bw * 0.38, by - bh * 0.45),
                (bx + bw * 0.5, by),
            ]
            draw.polygon(pts, fill=jitter(spal[b % 2], 7, rng) + (255,))
        # Flower stems + painterly blossoms (3-5 heads per clump!)
        heads = 5 if style != "seedhead" else 6
        for hi in range(heads):
            t = (hi / max(1, heads - 1)) * 2.0 - 1.0
            sx = cx + t * 54 + rng.uniform(-10, 10)
            sh = rng.uniform(115, 195) * (1.0 - 0.25 * abs(t))
            tx = sx + t * rng.uniform(14, 34) + rng.uniform(-12, 12)
            ty = by - sh
            draw.line([(sx, by), ((sx + tx) * 0.5, (by + ty) * 0.5), (tx, ty)], fill=rgb(spal[0]) + (255,), width=5)
            if style == "bell":
                # Drooping lavender bell blossoms along upper stem
                for bi in range(4):
                    fx = tx + rng.uniform(-16, 16)
                    fy = ty + bi * 14 + rng.uniform(-5, 5)
                    c = jitter(rng.choice(ppal), 7, rng) + (255,)
                    brush_dab(draw, fx, fy, rng.uniform(11, 17), rng.uniform(9, 14), c, rng.uniform(-0.6, 0.6), rng, lobes=6)
            elif style == "seedhead":
                for bi in range(5):
                    fx = tx + rng.uniform(-12, 12)
                    fy = ty + bi * 12
                    c = jitter(rng.choice(ppal), 7, rng) + (255,)
                    brush_dab(draw, fx, fy, rng.uniform(7, 13), rng.uniform(4, 8), c, rng.uniform(-0.8, 0.8), rng, lobes=5)
            else:
                rad = rng.uniform(17, 25)
                for p in range(6):
                    pa = p * tau / 6.0 + rng.uniform(-0.2, 0.2)
                    px = tx + cos(pa) * rad * 0.65
                    py = ty + sin(pa) * rad * 0.56
                    c = jitter(rng.choice(ppal), 6, rng) + (255,)
                    brush_dab(draw, px, py, rad * 0.56, rad * 0.42, c, pa, rng, lobes=6)
                brush_dab(draw, tx, ty, rad * 0.34, rad * 0.30, rgb(center) + (255,), 0.0, rng, lobes=6)

    im = apply_gouache_finish(im, 4299, warp=1.25, grain=0.95, blur=0.32)
    # Dilate RGB into transparent border to avoid mipmap dark edges
    arr = np.asarray(im).copy()
    alpha = arr[:, :, 3]
    rgb_buf = arr[:, :, :3].copy()
    mask = alpha > 8
    for _ in range(14):
        for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            sm = np.roll(np.roll(mask, dy, axis=0), dx, axis=1)
            sc = np.roll(np.roll(rgb_buf, dy, axis=0), dx, axis=1)
            fill = (~mask) & sm
            rgb_buf[fill] = sc[fill]
            mask = mask | fill
    arr[:, :, :3] = rgb_buf
    Image.fromarray(arr, mode="RGBA").save(OUT / "grass_tuft_atlas.png", compress_level=4)
    print("saved grass_tuft_atlas.png")


def make_terrain_texture():
    """2048x1024 seamless horizontal-brush gouache meadow/woodland ground texture.
    Neutral brightness around mid-grey-green so vertex colors cleanly tint into
    lush meadow yellow-green, mossy forest floor, warm river ochre, or footpath!
    """
    w, h = 2048, 1024
    im = Image.new("RGB", (w, h), rgb("9ba35c"))
    draw = ImageDraw.Draw(im)
    rng = random.Random(6109)

    # Broad horizontal gouache washes
    for _ in range(620):
        x = rng.uniform(0, w)
        y = rng.uniform(0, h)
        rx = rng.uniform(45, 220)
        ry = rng.uniform(10, 42)
        c = jitter(rng.choice(["8e9854", "9fa75d", "aeb264", "828d4f", "a9a95b"]), 8, rng)
        for wx in (-w, 0, w):
            for wy in (-h, 0, h):
                if -rx < x + wx < w + rx and -ry < y + wy < h + ry:
                    brush_dab(draw, x + wx, y + wy, rx, ry, c, rng.uniform(-0.14, 0.14), rng, lobes=8)

    # Medium & fine horizontal grass/soil dry-brush dabs (matching meadow_brush in dawn_riverside.py!)
    for _ in range(3200):
        x = rng.uniform(0, w)
        y = rng.uniform(0, h)
        rx = rng.uniform(10, 56)
        ry = rng.uniform(2.5, 11.0)
        c = jitter(rng.choice(["7a8648", "959e56", "b5b868", "c0be6f", "6f7c43"]), 10, rng)
        for wx in (-w, 0, w):
            for wy in (-h, 0, h):
                if -rx < x + wx < w + rx and -ry < y + wy < h + ry:
                    brush_dab(draw, x + wx, y + wy, rx, ry, c, rng.uniform(-0.18, 0.18), rng, lobes=6)

    im = apply_gouache_finish(im, 6199, warp=1.6, grain=1.2, blur=0.35, tileable=True)
    im.save(OUT / "terrain_forest_meadow.png", compress_level=4)
    print("saved terrain_forest_meadow.png")


def make_cottage_atlas():
    """1024x1024 soft storybook gouache texture atlas for Grandma's distant cottage:
    - Top-left  (0..512,   0..512):   Soft dusty terracotta-red roof tiles (low-frequency painterly wash, no harsh grid!)
    - Top-right (512..1024,0..512):   Luminous warm cream-apricot lime plaster wall (clearly readable from bridge!)
    - Bot-left  (0..512,   512..1024): Soft weathered warm-walnut timber/door & muted plum-brown window panes (no harsh black!)
    - Bot-right (512..1024,512..1024): Soft warm stone plinth & dusty cream-terracotta chimney (low contrast!)
    """
    w, h = 1024, 1024
    im = Image.new("RGB", (w, h), rgb("d6b28a"))
    draw = ImageDraw.Draw(im)
    rng = random.Random(8841)

    # 1. Terracotta roof tiles (0..512, 0..512) - soft luminous storybook coral-terracotta washes
    draw.rectangle((0, 0, 512, 512), fill=rgb("c7664e"))
    rows = 12
    cols = 10
    rh = 512.0 / rows
    cw = 512.0 / cols
    for _ in range(180):
        x = rng.uniform(8, 504)
        y = rng.uniform(8, 504)
        c = jitter(rng.choice(["c9684f", "d4785b", "bc5e48", "db8564", "c2644e"]), 7, rng)
        brush_dab(draw, x, y, rng.uniform(26, 72), rng.uniform(14, 34), c, rng.uniform(-0.08, 0.08), rng, lobes=7)
    for r_i in range(rows):
        y0 = r_i * rh
        offset = (r_i % 2) * cw * 0.5
        for c_i in range(-1, cols + 1):
            x0 = c_i * cw + offset
            # Gentle low-contrast shadow under tile overlap (never harsh black/maroon grid!)
            draw.rectangle((x0, y0 + rh * 0.80, x0 + cw, y0 + rh + 1), fill=jitter("ae5544", 5, rng))
            tc = jitter(rng.choice(["c86950", "d27559", "bf614b", "d88161", "c56650"]), 6, rng)
            brush_dab(draw, x0 + cw * 0.5, y0 + rh * 0.44, cw * 0.56, rh * 0.44, tc, rng.uniform(-0.05, 0.05), rng, lobes=6)
            if rng.random() < 0.30:
                draw.line([(x0 + 5, y0 + 4), (x0 + cw - 5, y0 + 4)], fill=jitter("e39975", 6, rng), width=2)

    # 2. Luminous warm cream-apricot lime plaster wall (512..1024, 0..512)
    draw.rectangle((512, 0, 1024, 512), fill=rgb("e8cfa4"))
    for _ in range(380):
        x = rng.uniform(518, 1018)
        y = rng.uniform(6, 506)
        c = jitter(rng.choice(["e3c699", "eed7b0", "dcc094", "f2dfc0", "d6b88d"]), 6, rng)
        brush_dab(draw, x, y, rng.uniform(18, 56), rng.uniform(12, 38), c, rng.uniform(-0.4, 0.4), rng, lobes=7)

    # 3. Timber / Door / Windows (0..512, 512..1024)
    # Left half (0..256, 512..1024): soft warm weathered walnut timber & door planks (reduced contrast!)
    draw.rectangle((0, 512, 256, 1024), fill=rgb("9a735c"))
    for i in range(9):
        px = i * 29
        draw.rectangle((px, 512, px + 27, 1024), fill=jitter(rng.choice(["966f59", "a37a62", "8e6955", "aa8269"]), 6, rng))
        draw.line([(px, 512), (px, 1024)], fill=rgb("7e5c4d"), width=2)
    for _ in range(110):
        x = rng.uniform(4, 252)
        y = rng.uniform(518, 1018)
        draw.line([(x, y), (x + rng.uniform(-2, 2), y + rng.uniform(18, 65))], fill=jitter("b28b71", 7, rng), width=2)
    # Right half (256..512, 512..1024): cozy muted dusty plum-brown window pane (NO harsh black holes!)
    draw.rectangle((256, 512, 512, 1024), fill=rgb("7d605c"))
    for _ in range(75):
        x = rng.uniform(265, 502)
        y = rng.uniform(522, 1014)
        brush_dab(draw, x, y, rng.uniform(14, 36), rng.uniform(14, 36), jitter(rng.choice(["846661", "745957", "90726b"]), 5, rng), 0.0, rng, lobes=6)

    # 4. Soft stone foundation & chimney plaster (512..1024, 512..1024) - gentle low-frequency warmth!
    draw.rectangle((512, 512, 1024, 1024), fill=rgb("bea086"))
    for _ in range(220):
        x = rng.uniform(518, 1018)
        y = rng.uniform(518, 1018)
        c = jitter(rng.choice(["c5a78c", "b6967d", "cdb094", "ad8e78"]), 6, rng)
        brush_dab(draw, x, y, rng.uniform(18, 48), rng.uniform(12, 32), c, rng.uniform(-0.2, 0.2), rng, lobes=7)
    for r_i in range(8):
        y0 = 512 + r_i * 64.0
        off = (r_i % 2) * 38
        for c_i in range(-1, 8):
            x0 = 512 + c_i * 76 + off
            sc = jitter(rng.choice(["c2a489", "b4957e", "caa98e", "ac8d77"]), 6, rng)
            x_a = max(514, x0 + 4)
            x_b = min(1022, x0 + 72)
            if x_b > x_a + 8:
                draw.rounded_rectangle((x_a, y0 + 4, x_b, min(1022, y0 + 59)), radius=8, fill=sc, outline=rgb("9d806e"), width=2)

    im = apply_gouache_finish(im, 8899, warp=1.1, grain=0.95, blur=0.65)
    im.save(OUT / "cottage_atlas.png", compress_level=4)
    print("saved cottage_atlas.png")


def make_paper_grain():
    """512x512 seamless cold-press watercolor/gouache paper grain & dry-brush wash."""
    w, h = 512, 512
    np_rng = np.random.default_rng(1337)
    r_ch = fbm_field(np_rng, w, h, [(4, 4, 0.55), (2, 2, 0.45)])
    g_ch = fbm_field(np_rng, w, h, [(18, 10, 0.65), (8, 5, 0.35)])
    b_ch = fbm_field(np_rng, w, h, [(36, 36, 0.7), (12, 12, 0.3)])
    arr = np.stack([r_ch, g_ch, b_ch], axis=-1)
    arr = np.clip(arr * 0.22 + 0.5, 0.0, 1.0)
    Image.fromarray((arr * 255).astype(np.uint8), mode="RGB").save(OUT / "paper_grain.png", compress_level=4)
    print("saved paper_grain.png")


if __name__ == "__main__":
    # Neutral-daylight lush woodland palettes (evening warmth comes from unified 3D sun lighting!)
    make_foliage_atlas("foliage_cluster_oak.png", ("334b3c", "57713f", "889848", "adb256"), seed=101, dense=False)
    make_foliage_atlas("foliage_cluster_shrub.png", ("2d4638", "4d693a", "7d9042", "9ea84e"), seed=202, dense=True)
    make_foliage_atlas("foliage_cluster_birch.png", ("3e5a44", "678246", "98a750", "bdbe62"), seed=303, airy=True)
    make_bark("bark_oak.png", "3c4a3e", "5f5844", "95895e", "526841", seed=404, birch_marks=False)
    make_bark("bark_birch_mid.png", "4a574b", "767c62", "a8a97e", "62784f", seed=505, birch_marks=True)
    make_grass_and_flowers()
    make_terrain_texture()
    make_cottage_atlas()
    make_paper_grain()
    print("ALL MIDGROUND TEXTURES READY")
