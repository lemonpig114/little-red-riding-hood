"""Build delit, zero-halo RGBA Japanese watercolor title layers and lighting maps.

Inputs (preserved in art/title/layers_raw/):
  - table_albedo_raw.jpg
  - candle_saucer_raw.jpg
  - wicker_basket_raw.jpg

Outputs (godot_project/title/art/):
  - table_albedo.png   (1920x640, flat delit horizontal watercolor walnut planks)
  - table_grain.png    (1920x640, R/G=wood-grain normal, B=grain ridge height)
  - paper_grain.png    (512x512 seamless cold-pressed watercolor paper grain)
  - saucer_albedo.png  (clean RGBA ceramic saucer only, zero white fringe)
  - saucer_maps.png    (R=normal X, G=normal Y, B=inner-bowl/rim catch mask, A=alpha)
  - candle_albedo.png  (clean RGBA unlit ivory candle + wax drips + charred wick)
  - candle_maps.png    (R=cylinder+drip normal X, G=wax SSS depth, B=wick ember tip mask, A=alpha)
  - basket_albedo.png  (clean RGBA wicker basket + red bow + lace cloth + white flowers)
  - basket_maps.png    (R=3D oval+weave normal X, G=normal Y, B=AO/weave catch, A=alpha)
  - layout_meta.json   (exact pixel anchor & wick coordinates for Godot scene)
"""
from __future__ import annotations

import json
import shutil
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
RAW_DIR = ROOT / "art" / "title" / "layers_raw"
OUT_DIR = ROOT / "godot_project" / "title" / "art"
FONT_DIR = ROOT / "godot_project" / "title" / "fonts"


def gaussian_blur_f(arr: np.ndarray, radius: float) -> np.ndarray:
    """Fast separable Gaussian blur on float32 2D array via PIL."""
    if radius <= 0.1:
        return arr.copy()
    lo = float(arr.min())
    hi = float(arr.max())
    if hi - lo < 1e-6:
        return arr.copy()
    u8 = np.clip((arr - lo) / (hi - lo) * 255.0, 0, 255).astype(np.uint8)
    blurred = np.asarray(Image.fromarray(u8, mode="L").filter(ImageFilter.GaussianBlur(radius)), dtype=np.float32)
    return lo + (blurred / 255.0) * (hi - lo)


def sobel_grad(gray: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    p = np.pad(gray, 1, mode="edge")
    gx = (
        -p[:-2, :-2] + p[:-2, 2:]
        - 2.0 * p[1:-1, :-2] + 2.0 * p[1:-1, 2:]
        - p[2:, :-2] + p[2:, 2:]
    ) * 0.125
    gy = (
        -p[:-2, :-2] - 2.0 * p[:-2, 1:-1] - p[:-2, 2:]
        + p[2:, :-2] + 2.0 * p[2:, 1:-1] + p[2:, 2:]
    ) * 0.125
    return gx, gy


def extract_on_white(rgb_u8: np.ndarray, seeds: list[tuple[int, int]], white_thresh: float = 242.0, soft_band: float = 26.0, erode_px: float = 0.0) -> tuple[np.ndarray, np.ndarray]:
    """Flood-fill background from seed points + exact white-background color decontamination.

    Eliminates white fringes when composited over near-black (#050410) backgrounds,
    while preserving cream/white foreground areas (ivory wax, white lace, white petals)
    that are enclosed inside ink outlines!
    """
    h, w, _ = rgb_u8.shape
    rgb = rgb_u8.astype(np.float32)
    # Distance from pure white (255, 255, 255)
    dist_white = np.sqrt(np.mean((255.0 - rgb) ** 2, axis=2))
    # A pixel is flood-fillable background if it is very close to neutral white
    min_c = rgb.min(axis=2)
    sat = rgb.max(axis=2) - min_c
    is_bg_cand = (min_c >= white_thresh) & (sat <= 16.0)

    bg = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for sx, sy in seeds:
        sx = int(np.clip(sx, 0, w - 1))
        sy = int(np.clip(sy, 0, h - 1))
        if is_bg_cand[sy, sx] and not bg[sy, sx]:
            bg[sy, sx] = True
            q.append((sx, sy))
    # Also seed entire border
    for x in range(w):
        for y in (0, h - 1):
            if is_bg_cand[y, x] and not bg[y, x]:
                bg[y, x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg_cand[y, x] and not bg[y, x]:
                bg[y, x] = True
                q.append((x, y))

    while q:
        x, y = q.popleft()
        if x > 0 and not bg[y, x - 1] and is_bg_cand[y, x - 1]:
            bg[y, x - 1] = True
            q.append((x - 1, y))
        if x + 1 < w and not bg[y, x + 1] and is_bg_cand[y, x + 1]:
            bg[y, x + 1] = True
            q.append((x + 1, y))
        if y > 0 and not bg[y - 1, x] and is_bg_cand[y - 1, x]:
            bg[y - 1, x] = True
            q.append((x, y - 1))
        if y + 1 < h and not bg[y + 1, x] and is_bg_cand[y + 1, x]:
            bg[y + 1, x] = True
            q.append((x, y + 1))

    # Soft alpha transition ONLY on the 2-pixel boundary adjacent to flood-filled bg
    bg_f = bg.astype(np.float32)
    near_bg = gaussian_blur_f(bg_f, 1.8) > 0.02
    alpha = np.where(bg, 0.0, 1.0).astype(np.float32)

    # On pixels adjacent to background, estimate partial coverage from distance to white
    edge_zone = (~bg) & near_bg
    edge_cov = np.clip((dist_white - 4.0) / soft_band, 0.0, 1.0)
    alpha = np.where(edge_zone, np.minimum(alpha, edge_cov), alpha)

    if erode_px > 0.0:
        a_blur = gaussian_blur_f(alpha, erode_px)
        alpha = np.clip((alpha - 0.12) / 0.88, 0.0, 1.0)
        alpha = np.where(edge_zone, np.minimum(alpha, a_blur), alpha)

    # Color decontamination (unmix white background from semi-transparent edge pixels!)
    # rgb_observed = alpha * fg + (1 - alpha) * 255 => fg = (rgb - (1 - alpha) * 255) / alpha
    fg = rgb.copy()
    decontam_mask = (alpha > 0.02) & (alpha < 0.995) & near_bg
    a_safe = np.maximum(alpha, 0.18)[..., None]
    unmixed = (rgb - (1.0 - alpha[..., None]) * 255.0) / a_safe
    # Also softly darken extreme outer hairline pixels toward neighbor interior color to kill any remaining white fringe
    fg = np.where(decontam_mask[..., None], np.clip(unmixed, 0.0, 255.0), fg)

    # Fill completely transparent pixels with nearest valid interior color via small blur so bilinear GPU sampling NEVER pulls white!
    solid_mask = (alpha > 0.55).astype(np.float32)
    for _ in range(4):
        num = np.stack([gaussian_blur_f(fg[..., c] * solid_mask, 2.0) for c in range(3)], axis=2)
        den = gaussian_blur_f(solid_mask, 2.0)[..., None]
        filled = np.where(den > 1e-4, num / np.maximum(den, 1e-4), fg)
        fg = np.where((alpha < 0.35)[..., None], filled, fg)
        solid_mask = np.where(den[..., 0] > 0.05, 1.0, solid_mask)

    rgba = np.concatenate([np.clip(fg, 0, 255), np.clip(alpha * 255.0, 0, 255)[..., None]], axis=2).astype(np.uint8)
    return rgba, alpha


def build_table() -> None:
    src = Image.open(RAW_DIR / "table_albedo_raw.jpg").convert("RGB")
    arr = np.asarray(src, dtype=np.float32)
    h, w, _ = arr.shape
    # Crop 3.5% left/right and 2% top/bottom to eliminate paper margin
    x0, x1 = int(w * 0.035), int(w * 0.965)
    y0, y1 = int(h * 0.02), int(h * 0.98)
    cropped = arr[y0:y1, x0:x1]

    # Use the richer lower 62% plank region (slightly denser grain matching little_red_candle_05.png)
    # and resize smoothly to 1920x640
    ch, cw, _ = cropped.shape
    band = cropped[int(ch * 0.28):, :]
    img_resized = Image.fromarray(band.astype(np.uint8)).resize((1920, 640), Image.Resampling.LANCZOS)
    rgb = np.asarray(img_resized, dtype=np.float32)

    # Homomorphic illumination flattening: remove ANY large-scale brightness gradient so ZERO baked spotlight/vignette exists!
    lum = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]
    low_freq = gaussian_blur_f(lum, 95.0)
    target_mean = float(np.median(low_freq))
    gain = np.clip(target_mean / np.maximum(low_freq, 15.0), 0.72, 1.38)
    delit = rgb * gain[..., None]

    # Normalize overall albedo to rich medium walnut tone (mean ~112/255) so dynamic candlelight
    # gives crisp contrast without crushing or blowing out
    cur_mean = float(np.mean(delit))
    delit = np.clip(delit * (114.0 / max(cur_mean, 1.0)), 0.0, 255.0)
    Image.fromarray(delit.astype(np.uint8), mode="RGB").save(OUT_DIR / "table_albedo.png")

    # Derive wood-grain tangent normal + ridge height map
    gray = (0.299 * delit[..., 0] + 0.587 * delit[..., 1] + 0.114 * delit[..., 2]) / 255.0
    gx, gy = sobel_grad(gray)
    # Emphasize wood plank horizontal ridges (gy stronger than gx)
    nx = np.clip(-gx * 2.8, -1.0, 1.0)
    ny = np.clip(-gy * 4.2, -1.0, 1.0)
    height = np.clip((gray - gaussian_blur_f(gray, 12.0)) * 2.6 + 0.5, 0.0, 1.0)
    grain_rgb = np.stack([
        (nx * 0.5 + 0.5) * 255.0,
        (ny * 0.5 + 0.5) * 255.0,
        height * 255.0,
    ], axis=2).astype(np.uint8)
    Image.fromarray(grain_rgb, mode="RGB").save(OUT_DIR / "table_grain.png")
    print("Built table_albedo.png and table_grain.png")


def build_paper_grain() -> None:
    """Create a seamless 512x512 cold-pressed Japanese watercolor paper grain texture."""
    rng = np.random.default_rng(1223)
    size = 512
    # Tileable multi-octave value/Fourier noise for authentic cold-pressed paper tooth
    freqs_x = np.fft.fftfreq(size)[:, None]
    freqs_y = np.fft.fftfreq(size)[None, :]
    r = np.sqrt(freqs_x ** 2 + freqs_y ** 2)
    r[0, 0] = 1.0

    def band_noise(slope: float, f_min: float, f_max: float) -> np.ndarray:
        phase = rng.uniform(0, 2 * np.pi, (size, size))
        mag = (r ** (-slope)) * ((r >= f_min) & (r <= f_max)).astype(np.float64)
        spec = mag * np.exp(1j * phase)
        img = np.fft.ifft2(spec).real
        img = (img - img.mean()) / (img.std() + 1e-8)
        return img

    # Coarse watercolor mottling (granulation), medium cold-press pits, fine cotton fibers
    coarse = band_noise(1.1, 0.008, 0.06)
    tooth = band_noise(0.55, 0.05, 0.24)
    fiber = band_noise(0.25, 0.18, 0.48)
    # Slight directional horizontal cotton weave
    weave_spec = np.zeros((size, size), dtype=np.complex128)
    phase_w = rng.uniform(0, 2 * np.pi, (size, size))
    w_mask = (np.abs(freqs_x) < 0.08) & (np.abs(freqs_y) > 0.06) & (np.abs(freqs_y) < 0.25)
    weave_spec[w_mask] = np.exp(1j * phase_w[w_mask])
    weave = np.fft.ifft2(weave_spec).real
    weave = (weave - weave.mean()) / (weave.std() + 1e-8)

    ch_r = np.clip(0.5 + 0.14 * tooth + 0.07 * fiber + 0.04 * weave, 0.0, 1.0)
    ch_g = np.clip(0.5 + 0.17 * coarse + 0.08 * tooth, 0.0, 1.0)
    ch_b = np.clip(0.5 + 0.15 * fiber + 0.08 * tooth, 0.0, 1.0)
    paper = np.stack([ch_r * 255.0, ch_g * 255.0, ch_b * 255.0], axis=2).astype(np.uint8)
    Image.fromarray(paper, mode="RGB").save(OUT_DIR / "paper_grain.png")
    print("Built paper_grain.png")


def build_candle_and_saucer() -> dict:
    src = Image.open(RAW_DIR / "candle_saucer_raw.jpg").convert("RGB")
    rgb = np.asarray(src)
    h, w, _ = rgb.shape

    rgba, alpha = extract_on_white(rgb, seeds=[(10, 10), (w - 10, 10), (10, h - 10)], white_thresh=240.0, soft_band=24.0)

    # Locate bounding box of the whole candle+saucer assembly
    ys, xs = np.where(alpha > 0.2)
    y_top, y_bot = int(ys.min()), int(ys.max())
    x_left, x_right = int(xs.min()), int(xs.max())
    print(f"Candle+Saucer raw bbox: x={x_left}..{x_right} ({x_right-x_left}), y={y_top}..{y_bot} ({y_bot-y_top})")

    # Find saucer top Y by looking for where width widens sharply beyond candle shaft width
    widths = []
    for y in range(y_top, y_bot + 1):
        row_x = np.where(alpha[y] > 0.3)[0]
        widths.append((y, int(row_x.max() - row_x.min()) if len(row_x) else 0, int(row_x.min()) if len(row_x) else 0, int(row_x.max()) if len(row_x) else 0))

    # Middle of candle shaft is around y = y_top + 45% of height
    mid_y = y_top + int((y_bot - y_top) * 0.45)
    shaft_row = np.where(alpha[mid_y] > 0.3)[0]
    shaft_x0, shaft_x1 = int(shaft_row.min()), int(shaft_row.max())
    shaft_cx = 0.5 * (shaft_x0 + shaft_x1)
    shaft_w = shaft_x1 - shaft_x0
    print(f"Candle shaft at y={mid_y}: x={shaft_x0}..{shaft_x1} (w={shaft_w}, cx={shaft_cx:.1f})")

    # Find saucer top Y (first y below mid_y where horizontal span > shaft_w * 1.45)
    saucer_y0 = y_bot
    for y, span, rx0, rx1 in widths:
        if y > mid_y and span > shaft_w * 1.45:
            saucer_y0 = y
            break

    # Find wick tip (topmost dark pixels near shaft_cx) and wax top rim (where shaft widens > 0.65 * shaft_w)
    wax_top_y = y_top
    for y, span, rx0, rx1 in widths:
        if span >= shaft_w * 0.65:
            wax_top_y = y
            break
    wick_rows = np.where(alpha[y_top:wax_top_y + 4, int(shaft_cx - 30):int(shaft_cx + 30)] > 0.35)
    wick_tip_y = y_top + int(wick_rows[0].min()) if len(wick_rows[0]) else y_top
    wick_tip_x = int(shaft_cx - 30) + float(np.mean(wick_rows[1][wick_rows[0] <= wick_rows[0].min() + 3])) if len(wick_rows[0]) else shaft_cx
    print(f"Wick tip: ({wick_tip_x:.1f}, {wick_tip_y}), wax_top_y={wax_top_y}, saucer_y0={saucer_y0}, y_bot={y_bot}")

    # Find exact candle base contact line inside the saucer bowl:
    # Look for the horizontal ink seam at the bottom of the candle shaft (around saucer_y0 + 35..58% of saucer height)
    saucer_h = y_bot - saucer_y0
    # Scan inside candle shaft x range for dark horizontal base seam
    search_y0 = saucer_y0 + int(saucer_h * 0.30)
    search_y1 = saucer_y0 + int(saucer_h * 0.72)
    sub_lum = rgba[search_y0:search_y1, shaft_x0 + 8:shaft_x1 - 8, :3].mean(axis=2)
    row_means = sub_lum.mean(axis=1)
    candle_base_y = search_y0 + int(np.argmin(row_means))
    print(f"Detected candle base seam inside saucer at y={candle_base_y} (saucer y={saucer_y0}..{y_bot})")

    # --- Separate CANDLE plate (with slight curved base following candle_base_y) ---
    yy, xx = np.mgrid[0:h, 0:w]
    # Curved candle bottom ellipse; strictly clip shaft width below saucer_y0 so zero saucer corners leak into candle!
    u_shaft = (xx - shaft_cx) / max(shaft_w * 0.50, 1.0)
    base_curve = candle_base_y + 3.0 * np.sqrt(np.maximum(0.0, 1.0 - np.clip(u_shaft, -1.0, 1.0) ** 2))
    # Inside shaft column (allow small margin for wax drips near top, tighten strictly at saucer join)
    drip_margin = np.where(
        yy < wax_top_y + int((candle_base_y - wax_top_y) * 0.32),
        shaft_w * 0.72,
        np.where(yy >= saucer_y0 - 4, shaft_w * 0.505, shaft_w * 0.54),
    )
    candle_mask = (np.abs(xx - shaft_cx) <= drip_margin) & (yy <= base_curve)
    candle_alpha = np.where(candle_mask, alpha, 0.0)
    # Softly feather right along the bottom seam where candle sits in saucer
    bottom_feather = np.clip((base_curve - yy) / 2.5, 0.0, 1.0)
    candle_alpha = np.where(yy > saucer_y0, candle_alpha * bottom_feather, candle_alpha)

    # Neutralize mild baked left-to-right shading on the wax shaft so runtime dynamic lighting controls 100% of left/right shading!
    candle_rgb = rgba[..., :3].astype(np.float32).copy()
    shaft_only = (candle_alpha > 0.5) & (yy > wax_top_y + 15) & (yy < candle_base_y - 4)
    if shaft_only.any():
        # Average brightness across left vs right side of shaft
        left_lum = candle_rgb[shaft_only & (xx < shaft_cx)].mean()
        right_lum = candle_rgb[shaft_only & (xx >= shaft_cx)].mean()
        # Gently balance horizontal gradient (keep fine watercolor brushstrokes untouched!)
        x_norm = np.clip((xx - shaft_cx) / max(shaft_w * 0.5, 1.0), -1.0, 1.0)
        balance = 1.0 + x_norm * ((left_lum - right_lum) / max(left_lum + right_lum, 1.0)) * 0.62
        wax_zone = (yy >= wax_top_y - 2)
        candle_rgb = np.where(wax_zone[..., None], np.clip(candle_rgb * balance[..., None], 0.0, 255.0), candle_rgb)

    candle_rgba = np.concatenate([candle_rgb, np.clip(candle_alpha * 255.0, 0, 255)[..., None]], axis=2).astype(np.uint8)

    # Build candle lighting maps:
    # R: cylinder normal X + drip micro-bump (0.5=front, 1.0=right, 0.0=left)
    # G: wax SSS penetration mask (strong near top wax rim, fading down shaft, 0 on wick)
    # B: wick tip ember mask (bright dot right at top of charred wick)
    c_gray = candle_rgb.mean(axis=2) / 255.0
    cgx, _ = sobel_grad(c_gray)
    cyl_nx = np.clip((xx - shaft_cx) / max(shaft_w * 0.52, 1.0), -0.92, 0.92)
    c_nx = np.clip(cyl_nx - cgx * 1.4, -1.0, 1.0)

    # Identify dark charred wick pixels (above wax_top_y + 18 and dark)
    is_wick = (candle_alpha > 0.25) & (yy < wax_top_y + 24) & (c_gray < 0.45)
    sss_depth = np.clip(1.0 - (yy - wax_top_y) / max((candle_base_y - wax_top_y) * 0.52, 1.0), 0.0, 1.0)
    sss_depth = np.where(yy < wax_top_y - 2, 0.0, sss_depth ** 1.45)
    sss_depth = np.where(is_wick, 0.0, sss_depth)
    # Rim lip glow highlight slightly stronger at wax top edge
    sss_depth = np.clip(sss_depth, 0.0, 1.0)

    ember_d = np.sqrt((xx - wick_tip_x) ** 2 + (yy - (wick_tip_y + 4.0)) ** 2)
    ember_mask = np.clip(1.0 - ember_d / 12.0, 0.0, 1.0) ** 1.6
    ember_mask = np.where(yy < wax_top_y + 6, ember_mask, 0.0)

    candle_maps = np.stack([
        (c_nx * 0.5 + 0.5) * 255.0,
        sss_depth * 255.0,
        ember_mask * 255.0,
        np.clip(candle_alpha * 255.0, 0, 255),
    ], axis=2).astype(np.uint8)

    # --- Separate SAUCER plate (inpaint the narrow vertical strip behind the candle shaft!) ---
    saucer_mask = (yy >= saucer_y0 - 4) & (alpha > 0.01) & (~(candle_alpha > 0.85))
    saucer_rgb = rgba[..., :3].astype(np.float32).copy()
    saucer_alpha = np.where(yy >= saucer_y0 + 1, alpha, 0.0)
    # Across the candle column inside the saucer vertical span (saucer_y0+2..candle_base_y), linearly interpolate
    # horizontally from the saucer pixels just left & right of the candle shaft so saucer is complete behind candle!
    for y in range(saucer_y0 + 2, min(candle_base_y + 3, h)):
        lx = max(0, shaft_x0 - 8)
        rx = min(w - 1, shaft_x1 + 8)
        if alpha[y, lx] > 0.4 and alpha[y, rx] > 0.4:
            col_l = saucer_rgb[y, lx]
            col_r = saucer_rgb[y, rx]
            xs_fill = np.arange(lx, rx + 1)
            t = (xs_fill - lx) / max(float(rx - lx), 1.0)
            saucer_rgb[y, lx:rx + 1] = col_l[None, :] * (1.0 - t[:, None]) + col_r[None, :] * t[:, None]
            saucer_alpha[y, lx:rx + 1] = 1.0
    # Clear any stray pixel above saucer back rim inside candle column
    saucer_alpha = np.where((yy <= saucer_y0 + 2) & (np.abs(xx - shaft_cx) <= shaft_w * 0.62), 0.0, saucer_alpha)

    # Neutralize any mild baked left-right shading on saucer
    saucer_cx = 0.5 * (x_left + x_right)
    saucer_w = float(x_right - x_left)
    s_solid = saucer_alpha > 0.5
    if s_solid.any():
        sl = saucer_rgb[s_solid & (xx < saucer_cx)].mean()
        sr = saucer_rgb[s_solid & (xx >= saucer_cx)].mean()
        sxn = np.clip((xx - saucer_cx) / max(saucer_w * 0.5, 1.0), -1.0, 1.0)
        sbal = 1.0 + sxn * ((sl - sr) / max(sl + sr, 1.0)) * 0.45
        saucer_rgb = np.clip(saucer_rgb * sbal[..., None], 0.0, 255.0)

    saucer_rgba = np.concatenate([saucer_rgb, np.clip(saucer_alpha * 255.0, 0, 255)[..., None]], axis=2).astype(np.uint8)

    # Saucer lighting maps:
    # R: concave bowl / rim normal X
    # G: inner-bowl vs outer-underside normal Y (+1 = upper concave basin catching overhead candlelight, -1 = underside in shadow!)
    # B: ceramic rim specular catch mask
    saucer_cy = saucer_y0 + saucer_h * 0.38
    s_u = (xx - saucer_cx) / max(saucer_w * 0.5, 1.0)
    s_v = (yy - saucer_cy) / max(saucer_h * 0.55, 1.0)
    s_gray = saucer_rgb.mean(axis=2) / 255.0
    sgx, sgy = sobel_grad(s_gray)
    # Upper rim & inner bowl (y < saucer_y0 + 0.55*saucer_h) faces UP toward flame; lower belly faces DOWN/OUT
    inner_bowl = np.clip(1.0 - np.maximum(0.0, (yy - (saucer_y0 + saucer_h * 0.44)) / (saucer_h * 0.24)), 0.0, 1.0)
    # Thin rim ellipse highlight right around the saucer lip
    ell_r = np.sqrt(s_u ** 2 + ((yy - (saucer_y0 + saucer_h * 0.34)) / max(saucer_h * 0.34, 1.0)) ** 2)
    rim_ring = np.exp(-((ell_r - 0.94) / 0.14) ** 2) * (yy <= saucer_y0 + saucer_h * 0.62)
    # Concave interior has inward-facing normal X (-s_u), underside has outward normal X (+s_u)
    s_nx = np.clip(np.where(inner_bowl > 0.5, -s_u * 0.65, s_u * 0.75) - sgx * 1.2, -1.0, 1.0)
    s_ny = np.clip(inner_bowl * 1.5 - 0.55 - sgy * 1.2, -1.0, 1.0)
    saucer_maps = np.stack([
        (s_nx * 0.5 + 0.5) * 255.0,
        (s_ny * 0.5 + 0.5) * 255.0,
        np.clip(rim_ring * 0.85 + inner_bowl * 0.35, 0.0, 1.0) * 255.0,
        np.clip(saucer_alpha * 255.0, 0, 255),
    ], axis=2).astype(np.uint8)

    # Crop both plates cleanly with small padding and record exact anchor metadata!
    pad = 16
    c_ys, c_xs = np.where(candle_alpha > 0.05)
    cx0, cx1 = max(0, int(c_xs.min()) - pad), min(w, int(c_xs.max()) + pad + 1)
    cy0, cy1 = max(0, int(c_ys.min()) - pad), min(h, int(c_ys.max()) + pad + 1)

    s_ys, s_xs = np.where(saucer_alpha > 0.05)
    sx0, sx1 = max(0, int(s_xs.min()) - pad), min(w, int(s_xs.max()) + pad + 1)
    sy0, sy1 = max(0, int(s_ys.min()) - pad), min(h, int(s_ys.max()) + pad + 1)

    # Scale factor to match reference little_red_candle_05.png at 1920x1080:
    # In reference at 1920x1080: candle wax top is y=607, saucer bottom is y=778 -> delta = 171 px!
    # Saucer width in reference is ~166 px!
    raw_wax_to_bot = float(y_bot - wax_top_y)
    scale_to_stage = 172.0 / raw_wax_to_bot
    print(f"Candle/Saucer stage scale: {scale_to_stage:.4f} (saucer width on 1080p = {saucer_w * scale_to_stage:.1f}px, shaft width = {shaft_w * scale_to_stage:.1f}px)")

    Image.fromarray(candle_rgba[cy0:cy1, cx0:cx1], mode="RGBA").save(OUT_DIR / "candle_albedo.png")
    Image.fromarray(candle_maps[cy0:cy1, cx0:cx1], mode="RGBA").save(OUT_DIR / "candle_maps.png")
    Image.fromarray(saucer_rgba[sy0:sy1, sx0:sx1], mode="RGBA").save(OUT_DIR / "saucer_albedo.png")
    Image.fromarray(saucer_maps[sy0:sy1, sx0:sx1], mode="RGBA").save(OUT_DIR / "saucer_maps.png")
    print("Built candle_albedo.png, candle_maps.png, saucer_albedo.png, saucer_maps.png")

    return {
        "scale_to_stage": scale_to_stage,
        "candle_crop": [cx0, cy0, cx1 - cx0, cy1 - cy0],
        "saucer_crop": [sx0, sy0, sx1 - sx0, sy1 - sy0],
        "wick_in_candle_px": [float(wick_tip_x - cx0), float(wick_tip_y - cy0)],
        "wax_top_in_candle_px": [float(shaft_cx - cx0), float(wax_top_y - cy0)],
        "saucer_offset_from_wick_raw": [float(sx0 - wick_tip_x), float(sy0 - wick_tip_y)],
        "saucer_bottom_from_wick_raw": float(y_bot - wick_tip_y),
        "saucer_center_x_in_saucer_px": float(saucer_cx - sx0),
        "saucer_bottom_y_in_saucer_px": float(y_bot - sy0),
    }


def build_basket() -> dict:
    src = Image.open(RAW_DIR / "wicker_basket_raw.jpg").convert("RGB")
    rgb = np.asarray(src)
    h, w, _ = rgb.shape

    # Seed outside corners PLUS the open arch under the handle (center-upper region around x=52%, y=32%)
    # and check for any large pure-white holes inside the handle arch!
    seeds = [(10, 10), (w - 10, 10), (10, h - 10), (w - 10, h - 10)]
    # Scan inside upper handle arch region for pure white pixels to seed cleanly
    for fx in (0.42, 0.50, 0.58, 0.64):
        for fy in (0.26, 0.30, 0.34, 0.38):
            px, py = int(w * fx), int(h * fy)
            if rgb[py, px].min() >= 245:
                seeds.append((px, py))

    rgba, alpha = extract_on_white(rgb, seeds=seeds, white_thresh=238.0, soft_band=26.0, erode_px=0.5)

    # Also clear tiny enclosed pure-white lace eyelet cutouts ONLY on the lace cloth area?
    # Keep cream lace intact (warm ivory), only clear pure white >= 249 if larger than 4px inside handle arch.
    ys, xs = np.where(alpha > 0.08)
    pad = 16
    bx0, bx1 = max(0, int(xs.min()) - pad), min(w, int(xs.max()) + pad + 1)
    by0, by1 = max(0, int(ys.min()) - pad), min(h, int(ys.max()) + pad + 1)
    bw, bh = bx1 - bx0, by1 - by0
    print(f"Basket raw bbox: x={bx0}..{bx1} ({bw}), y={by0}..{by1} ({bh})")

    sub_rgba = rgba[by0:by1, bx0:bx1]
    sub_rgb = sub_rgba[..., :3].astype(np.float32)
    sub_a = sub_rgba[..., 3].astype(np.float32) / 255.0

    # Build 3D-like directional normal + AO + weave-rim map for dynamic candlelight from RIGHT (+X)!
    yy, xx = np.mgrid[0:bh, 0:bw]
    # Basket body center (excluding bow protruding left and handle arching high)
    body_cx = bw * 0.56
    body_cy = bh * 0.72
    body_rx = bw * 0.36
    body_ry = bh * 0.25

    u = (xx - body_cx) / max(body_rx, 1.0)
    v = (yy - body_cy) / max(body_ry, 1.0)

    # Woven reed fine relief from grayscale luminance gradient
    gray = (0.299 * sub_rgb[..., 0] + 0.587 * sub_rgb[..., 1] + 0.114 * sub_rgb[..., 2]) / 255.0
    gx, gy = sobel_grad(gray)

    # Macro 3D normal X: right side of basket faces candle (+1), left side faces away (-1),
    # handle inner-right edge faces candle, left bow faces away!
    macro_nx = np.clip(u * 0.92, -0.98, 0.98)
    # For handle arch (above rim, y < 0.52*bh): right leg faces left/right, inner curve catches candle!
    is_handle = yy < bh * 0.48
    # Approximate handle arch center at (bw*0.54, bh*0.48)
    hx = (xx - bw * 0.54) / max(bw * 0.28, 1.0)
    hy = (yy - bh * 0.48) / max(bh * 0.38, 1.0)
    handle_nx = np.clip(hx * 0.85, -0.9, 0.9)
    macro_nx = np.where(is_handle, handle_nx, macro_nx)

    nx = np.clip(macro_nx - gx * 2.2, -1.0, 1.0)
    ny = np.clip(np.where(is_handle, -hy * 0.65, -v * 0.55) - gy * 2.2, -1.0, 1.0)

    # Detect cream lace cloth region on the right front (high brightness, low saturation, x > 0.52*bw, y > 0.50*bh)
    sat = (sub_rgb.max(axis=2) - sub_rgb.min(axis=2)) / np.maximum(sub_rgb.max(axis=2), 1.0)
    is_lace = (gray > 0.68) & (sat < 0.26) & (xx > bw * 0.46) & (yy > bh * 0.48) & (sub_a > 0.4)
    # Detect interior dark cavity (upper inside behind front rim, where white flowers sit)
    # AO: base contact underside darkens smoothly; interior cavity slightly occluded; right rim & lace catch warm rim glow!
    bottom_contact = np.clip((yy - bh * 0.86) / (bh * 0.14), 0.0, 1.0)
    weave_high = np.clip((gray - gaussian_blur_f(gray, 5.0)) * 3.0 + 0.5, 0.0, 1.0)
    ao_rim = np.clip(
        0.58
        - bottom_contact * 0.34
        + np.where(is_lace, 0.22, 0.0)
        + (weave_high - 0.5) * 0.28,
        0.05,
        1.0,
    )

    basket_maps = np.stack([
        (nx * 0.5 + 0.5) * 255.0,
        (ny * 0.5 + 0.5) * 255.0,
        ao_rim * 255.0,
        sub_rgba[..., 3].astype(np.float32),
    ], axis=2).astype(np.uint8)

    # Resize basket cleanly to crisp ~720px max dim so GPU sampling & import are super fast yet razor sharp
    target_w = 640
    target_h = int(round(bh * (target_w / float(bw))))
    Image.fromarray(sub_rgba, mode="RGBA").resize((target_w, target_h), Image.Resampling.LANCZOS).save(OUT_DIR / "basket_albedo.png")
    Image.fromarray(basket_maps, mode="RGBA").resize((target_w, target_h), Image.Resampling.LANCZOS).save(OUT_DIR / "basket_maps.png")
    print(f"Built basket_albedo.png & basket_maps.png ({target_w}x{target_h})")

    # In reference little_red_candle_05_late.png at 1920x1080:
    # Basket spans x ~ 748..1152 (width ~ 404 px), y ~ 432..790 (height ~ 358 px)
    return {
        "basket_size": [target_w, target_h],
        "stage_width": 412.0,
        "stage_center_x": 946.0,
        "stage_bottom_y": 776.0,
    }


def copy_fonts() -> None:
    FONT_DIR.mkdir(parents=True, exist_ok=True)
    src_font = Path(r"C:\Windows\Fonts\NotoSerifSC-VF.ttf")
    dst_font = FONT_DIR / "NotoSerifSC-VF.ttf"
    if src_font.exists() and not dst_font.exists():
        shutil.copy2(src_font, dst_font)
        print("Copied NotoSerifSC-VF.ttf into godot_project/title/fonts/")
    lic_src = ROOT / "TOOL" / "RedHood-Music-Studio" / "NOTO-LICENSE.txt"
    lic_dst = FONT_DIR / "NOTO-LICENSE.txt"
    if lic_src.exists() and not lic_dst.exists():
        shutil.copy2(lic_src, lic_dst)


def main() -> None:
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    # Preserve raw generated sources inside repo
    brain = Path(r"C:\Users\11257\.gemini\antigravity\brain\b31e9530-3ad5-482e-b96f-0062f7540d59")
    raw_copies = {
        "table_albedo_raw.jpg": brain / "table_albedo_raw_1798038274213.jpg",
        "candle_saucer_raw.jpg": brain / "candle_saucer_raw_1798038274213.jpg",
        "wicker_basket_raw.jpg": brain / "wicker_basket_sprite_plate_1798038643197.jpg",
    }
    for name, src in raw_copies.items():
        dst = RAW_DIR / name
        if src.exists():
            shutil.copy2(src, dst)
        elif not dst.exists():
            raise FileNotFoundError(f"Missing raw asset {src}")

    build_table()
    build_paper_grain()
    cs_meta = build_candle_and_saucer()
    b_meta = build_basket()
    copy_fonts()

    meta = {"candle_saucer": cs_meta, "basket": b_meta}
    (OUT_DIR / "layout_meta.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
    print("Wrote layout_meta.json:", json.dumps(meta, indent=2))


if __name__ == "__main__":
    main()
