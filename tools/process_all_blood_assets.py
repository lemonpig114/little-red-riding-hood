"""
一键批量处理 血迹/ 目录下的全套暗黑童话水彩血迹与柔边烟雾资产：
1. 墙面石柱泼溅血渍.png -> blood_splat_0..5.png (2x3 网格，墙面与石砖立面垂滴)
2. 地面血泊1.png + 地面血泊2.png -> blood_puddle_0..3.png (4 块 2.5D 透视地面血泊)
3. 水彩瞬发爆血4帧.png -> blood_impact_0..3.png (1x4 统一画布 + 对齐左侧伤口原点 + 保留真实大小递增 + 清理第0帧中心灰白点)
4. 水彩定向泼溅6张.png -> blood_spray_0..5.png (3x2 暗黑水彩单发定向泼溅变体)
5. 水墨飞射血珠血丝12张.png -> blood_drop_0..11.png (3x4：Row0 细长飞血丝 / Row1 饱满彗星血珠 / Row2 飞溅碎血滴)
6. 柔边丝缕烟雾6张.png -> blood_mist_0..5.png (3x2 纯黑底白烟亮度转纯白羽化 Alpha，零硬边零白边！)
并生成深色哥特石板底联系表方便肉眼逐张验货。
"""
import os, struct, zlib
from collections import deque

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_DIR = os.path.join(ROOT_DIR, "血迹")
OUT_DIR = os.path.join(ROOT_DIR, "godot_project", "assets", "vfx", "blood")
PREVIEW_PATH = r"C:\Users\11257\.gemini\antigravity-cli\brain\2721a7e8-91c2-49ba-8fca-bf0ae977e083\scratch\blood_vfx_contact_sheet.png"


def paeth(a, b, c):
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    return b if pb <= pc else c


def read_png_rgba(path):
    data = open(path, "rb").read()
    pos = 8
    idat = bytearray()
    w = h = bd = ct = 0
    while pos < len(data):
        ln = struct.unpack(">I", data[pos : pos + 4])[0]
        tag = data[pos + 4 : pos + 8]
        chunk = data[pos + 8 : pos + 8 + ln]
        pos += 12 + ln
        if tag == b"IHDR":
            w, h, bd, ct = struct.unpack(">IIBB", chunk[:10])
        elif tag == b"IDAT":
            idat.extend(chunk)
    bpp = 4 if ct == 6 else (3 if ct == 2 else 1)
    raw = zlib.decompress(bytes(idat))
    stride = w * bpp
    recon = bytearray(h * stride)
    for y in range(h):
        ftype = raw[y * (stride + 1)]
        row_in = raw[y * (stride + 1) + 1 : (y + 1) * (stride + 1)]
        row_off = y * stride
        prev_off = (y - 1) * stride
        for i in range(stride):
            val = row_in[i]
            a = recon[row_off + i - bpp] if i >= bpp else 0
            b = recon[prev_off + i] if y > 0 else 0
            c = recon[prev_off + i - bpp] if (y > 0 and i >= bpp) else 0
            if ftype == 1:
                val = (val + a) & 0xFF
            elif ftype == 2:
                val = (val + b) & 0xFF
            elif ftype == 3:
                val = (val + ((a + b) >> 1)) & 0xFF
            elif ftype == 4:
                val = (val + paeth(a, b, c)) & 0xFF
            recon[row_off + i] = val
    rgba = bytearray(w * h * 4)
    if bpp == 4:
        rgba[:] = recon
    elif bpp == 3:
        for idx in range(w * h):
            so = idx * 3
            do = idx * 4
            rgba[do], rgba[do + 1], rgba[do + 2], rgba[do + 3] = recon[so], recon[so + 1], recon[so + 2], 255
    else:
        for idx in range(w * h):
            v = recon[idx]
            do = idx * 4
            rgba[do] = rgba[do + 1] = rgba[do + 2] = v
            rgba[do + 3] = 255
    return w, h, rgba


def write_png(path, w, h, rgba_bytes):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    raw = bytearray()
    stride = w * 4
    for y in range(h):
        raw.append(0)
        raw.extend(rgba_bytes[y * stride : (y + 1) * stride])
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 6)) + chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)


def key_white_blood(w, h, rgba, hole_min_area=42, soft_gloss=True, watercolor_alpha=False, suppress_gray_core=False):
    """白底无白边反预乘抠图：
    - 四边泛洪标记外部白底
    - 内部面积 >= hole_min_area 的纯白区域标记为透明背景
    - watercolor_alpha=True 按白纸水彩反混合方程求解半透明水彩晕染，在暗夜背景上 0 白边 0 粉边
    - suppress_gray_core=True 压实被黑墨包裹的灰白中心杂点（解决爆血第0帧白心问题）
    """
    n = w * h
    bg = bytearray(n)
    q = deque()

    white_th = 228 if watercolor_alpha else 216

    def is_white(o):
        return rgba[o] >= white_th and rgba[o + 1] >= white_th and rgba[o + 2] >= white_th

    for x in range(w):
        for y in (0, h - 1):
            idx = y * w + x
            if not bg[idx] and is_white(idx * 4):
                bg[idx] = 1
                q.append(idx)
    for y in range(h):
        for x in (0, w - 1):
            idx = y * w + x
            if not bg[idx] and is_white(idx * 4):
                bg[idx] = 1
                q.append(idx)
    while q:
        cur = q.popleft()
        cx, cy = cur % w, cur // w
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                nidx = ny * w + nx
                if not bg[nidx] and is_white(nidx * 4):
                    bg[nidx] = 1
                    q.append(nidx)

    # 检测内部真实的大块纯白透空孔洞
    vis = bytearray(n)
    for idx in range(n):
        if bg[idx] or vis[idx]:
            continue
        o = idx * 4
        if rgba[o] >= 224 and rgba[o + 1] >= 224 and rgba[o + 2] >= 224:
            comp = []
            st = [idx]
            vis[idx] = 1
            while st:
                cur = st.pop()
                comp.append(cur)
                cx, cy = cur % w, cur // w
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        nidx = ny * w + nx
                        if not bg[nidx] and not vis[nidx]:
                            no = nidx * 4
                            if rgba[no] >= 220 and rgba[no + 1] >= 220 and rgba[no + 2] >= 220:
                                vis[nidx] = 1
                                st.append(nidx)
            if len(comp) >= hole_min_area:
                for cidx in comp:
                    bg[cidx] = 1

    out = bytearray(n * 4)
    for idx in range(n):
        o = idx * 4
        r, g, b = rgba[o] / 255.0, rgba[o + 1] / 255.0, rgba[o + 2] / 255.0
        min_c = min(r, g, b)
        max_c = max(r, g, b)
        if watercolor_alpha:
            if bg[idx]:
                a = max(0.0, min(1.0, (0.955 - min_c) / 0.30))
                if a <= 0.03:
                    continue
            else:
                a = max(0.0, min(1.0, (0.975 - min_c) / 0.44))
                if a <= 0.03:
                    continue
            eff_a = max(a, 0.14)
            ur = max(0.0, min(1.0, (r - (1.0 - a)) / eff_a))
            ug = max(0.0, min(1.0, (g - (1.0 - a)) / eff_a))
            ub = max(0.0, min(1.0, (b - (1.0 - a)) / eff_a))
            # 清理被黑墨围住的低饱和浅灰白点（如爆血第0帧中心白心），柔和压实为暗墨血芯
            if suppress_gray_core and (not bg[idx]):
                sat = max_c - min_c
                if min_c > 0.36 and sat < 0.14:
                    # 越亮越灰越压暗，转为深邃炭红墨芯
                    t = min(1.0, (min_c - 0.36) / 0.38)
                    ur = ur * (1.0 - t * 0.78) + 0.14 * t
                    ug = ug * (1.0 - t * 0.88) + 0.02 * t
                    ub = ub * (1.0 - t * 0.86) + 0.03 * t
                    a = max(a, 0.86)
            out[o] = int(round(max(0.0, min(1.0, ur * 1.03)) * 255))
            out[o + 1] = int(round(max(0.0, min(1.0, ug * 0.84)) * 255))
            out[o + 2] = int(round(max(0.0, min(1.0, ub * 0.86)) * 255))
            out[o + 3] = int(round(a * 255))
            continue

        if bg[idx]:
            dens = max(0.0, (0.94 - min_c) / 0.22)
            a = min(1.0, dens)
            if a <= 0.04:
                continue
        else:
            cx, cy = idx % w, idx // w
            near_bg = False
            for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                if 0 <= nx < w and 0 <= ny < h and bg[ny * w + nx]:
                    near_bg = True
                    break
            if near_bg and min_c > 0.45:
                a = max(0.0, min(1.0, (0.95 - min_c) / 0.55))
            else:
                a = 1.0

        if a <= 0.02:
            continue

        if a < 0.99:
            eff_a = max(a, 0.14)
            ur = max(0.0, min(1.0, (r - (1.0 - a)) / eff_a))
            ug = max(0.0, min(1.0, (g - (1.0 - a)) / eff_a))
            ub = max(0.0, min(1.0, (b - (1.0 - a)) / eff_a))
        else:
            ur, ug, ub = r, g, b

        if soft_gloss and (ug > 0.20 or ub > 0.20):
            gloss = min(1.0, max(ug, ub))
            ur = min(1.0, ur * 0.88 + 0.08)
            ug = ug * 0.30
            ub = ub * 0.32
            if gloss > 0.52:
                ur = min(0.84, ur)

        out[o] = int(round(max(0.0, min(1.0, ur * 1.04)) * 255))
        out[o + 1] = int(round(max(0.0, min(1.0, ug * 0.78)) * 255))
        out[o + 2] = int(round(max(0.0, min(1.0, ub * 0.80)) * 255))
        out[o + 3] = int(round(a * 255))
    return out


def key_black_smoke(w, h, rgba):
    """纯黑底柔边白烟抠图：用亮度直接生成丝滑 Alpha，RGB 保持纯白 (255,255,255)，
    方便 Godot Shader / modulate 无损染出暗绯红血雾、炭黑污秽烟雾或冷灰尘烟，0 白边 0 硬边！"""
    n = w * h
    out = bytearray(n * 4)
    # 估算全图最大亮度用于轻微归一化，避免偏灰暗
    max_l = 0.0
    for idx in range(n):
        o = idx * 4
        lum = (rgba[o] * 0.299 + rgba[o + 1] * 0.587 + rgba[o + 2] * 0.114) / 255.0
        if lum > max_l:
            max_l = lum
    norm = 1.0 / max(max_l, 0.55)
    for idx in range(n):
        o = idx * 4
        lum = (rgba[o] * 0.299 + rgba[o + 1] * 0.587 + rgba[o + 2] * 0.114) / 255.0
        v = max(0.0, (lum - 0.022) / 0.978) * norm
        v = min(1.0, v)
        if v <= 0.008:
            continue
        # 轻度伽马保留细腻外围烟丝层次
        a = min(1.0, pow(v, 0.86))
        out[o] = 255
        out[o + 1] = 255
        out[o + 2] = 255
        out[o + 3] = int(round(a * 255))
    return out


def tight_crop_region(w, h, rgba, x0, y0, x1, y1, pad=4, alpha_thr=18):
    minx, miny, maxx, maxy = x1, y1, x0 - 1, y0 - 1
    for y in range(y0, y1):
        row = y * w * 4
        for x in range(x0, x1):
            if rgba[row + x * 4 + 3] > alpha_thr:
                if x < minx: minx = x
                if y < miny: miny = y
                if x > maxx: maxx = x
                if y > maxy: maxy = y
    if maxx < minx or maxy < miny:
        return 0, 0, bytearray()
    minx = max(x0, minx - pad)
    miny = max(y0, miny - pad)
    maxx = min(x1 - 1, maxx + pad)
    maxy = min(y1 - 1, maxy + pad)
    cw, ch = maxx - minx + 1, maxy - miny + 1
    buf = bytearray(cw * ch * 4)
    for y in range(ch):
        s = ((miny + y) * w + minx) * 4
        d = y * cw * 4
        buf[d : d + cw * 4] = rgba[s : s + cw * 4]
    return cw, ch, buf


def resize_premul(src, sw, sh, max_dim):
    scale = min(1.0, float(max_dim) / max(sw, sh))
    dw = max(8, int(round(sw * scale)))
    dh = max(8, int(round(sh * scale)))
    if dw == sw and dh == sh:
        return sw, sh, src
    return resize_exact_premul(src, sw, sh, dw, dh)


def resize_exact_premul(src, sw, sh, dw, dh):
    out = bytearray(dw * dh * 4)
    for dy in range(dh):
        sy = (dy + 0.5) * sh / dh - 0.5
        y0 = max(0, min(sh - 1, int(sy)))
        y1 = min(sh - 1, y0 + 1)
        fy = max(0.0, min(1.0, sy - y0))
        for dx in range(dw):
            sx = (dx + 0.5) * sw / dw - 0.5
            x0 = max(0, min(sw - 1, int(sx)))
            x1 = min(sw - 1, x0 + 1)
            fx = max(0.0, min(1.0, sx - x0))
            o00 = (y0 * sw + x0) * 4
            o10 = (y0 * sw + x1) * 4
            o01 = (y1 * sw + x0) * 4
            o11 = (y1 * sw + x1) * 4
            do = (dy * dw + dx) * 4
            a00, a10, a01, a11 = src[o00 + 3], src[o10 + 3], src[o01 + 3], src[o11 + 3]
            w00, w10, w01, w11 = (1 - fx) * (1 - fy), fx * (1 - fy), (1 - fx) * fy, fx * fy
            a = w00 * a00 + w10 * a10 + w01 * a01 + w11 * a11
            if a <= 1.0:
                continue
            for c in range(3):
                v = (w00 * src[o00 + c] * a00 + w10 * src[o10 + c] * a10 + w01 * src[o01 + c] * a01 + w11 * src[o11 + c] * a11) / a
                out[do + c] = min(255, int(round(v)))
            out[do + 3] = min(255, int(round(a)))
    return dw, dh, out


def find_gaps(counts, expected_parts):
    """在每个理想等分点附近窗口内寻找最宽零值间隙（或最低密度谷底）。"""
    n = len(counts)
    cuts = []
    for k in range(1, expected_parts):
        center = int(round(k * n / expected_parts))
        half_win = int(round(n / expected_parts * 0.34))
        lo = max(1, center - half_win)
        hi = min(n - 2, center + half_win)
        best_gap = (-1, center)
        in_gap = False
        gs = lo
        for i in range(lo, hi + 1):
            if counts[i] == 0 and not in_gap:
                in_gap = True
                gs = i
            elif counts[i] > 0 and in_gap:
                in_gap = False
                if (i - gs) > best_gap[0]:
                    best_gap = (i - gs, (gs + i) // 2)
        if in_gap and (hi + 1 - gs) > best_gap[0]:
            best_gap = (hi + 1 - gs, (gs + hi + 1) // 2)
        if best_gap[0] >= 4:
            cuts.append(best_gap[1])
        else:
            best_i = min(range(lo, hi + 1), key=lambda idx: (counts[idx], abs(idx - center)))
            cuts.append(best_i)
    return [0] + cuts + [n]


def slice_grid(path, rows, cols, out_prefix, max_dim, skip_cells=(), soft_gloss=True, hole_min_area=42, start_index=0, watercolor_alpha=False):
    w, h, rgba = read_png_rgba(path)
    keyed = key_white_blood(w, h, rgba, hole_min_area=hole_min_area, soft_gloss=soft_gloss, watercolor_alpha=watercolor_alpha)

    row_counts = [0] * h
    for y in range(h):
        off = y * w * 4
        for x in range(w):
            if keyed[off + x * 4 + 3] > 24:
                row_counts[y] += 1
    y_cuts = find_gaps(row_counts, rows)

    saved = []
    idx = start_index
    for r in range(rows):
        ry0, ry1 = y_cuts[r], y_cuts[r + 1]
        col_counts = [0] * w
        for y in range(ry0, ry1):
            off = y * w * 4
            for x in range(w):
                if keyed[off + x * 4 + 3] > 24:
                    col_counts[x] += 1
        x_cuts = find_gaps(col_counts, cols)
        for c in range(cols):
            if (r, c) in skip_cells:
                continue
            cx0, cx1 = x_cuts[c], x_cuts[c + 1]
            cw, ch, buf = tight_crop_region(w, h, keyed, cx0, ry0, cx1, ry1, pad=4)
            if cw == 0 or ch == 0:
                continue
            dw, dh, resized = resize_premul(buf, cw, ch, max_dim)
            out_name = f"{out_prefix}_{idx}.png"
            out_path = os.path.join(OUT_DIR, out_name)
            write_png(out_path, dw, dh, resized)
            print(f"  Exported {out_name} ({cw}x{ch} -> {dw}x{dh})")
            saved.append((out_name, dw, dh, resized))
            idx += 1
    return saved


def slice_aligned_impact_4frames(path, out_prefix="blood_impact", max_dim=440):
    """专门处理 4 帧瞬发爆血动画：
    - 保留 4 帧在原图中的真实相对大小递增（不再把第0帧和第3帧拉满到和第1帧一样大！）
    - 寻找每帧左侧墨芯重心作为伤口原点，统一对齐到同一画布的 (pivot_x, fh*0.5)
    - 每帧轻微向右推进，模拟血花离开伤口的真实惯性飞出，彻底根治帧间跳动！
    """
    w, h, rgba = read_png_rgba(path)
    keyed = key_white_blood(
        w, h, rgba, hole_min_area=24, soft_gloss=False,
        watercolor_alpha=True, suppress_gray_core=True
    )

    col_counts = [0] * w
    for y in range(h):
        off = y * w * 4
        for x in range(w):
            if keyed[off + x * 4 + 3] > 20:
                col_counts[x] += 1
    x_cuts = find_gaps(col_counts, 4)

    frames_info = []
    for idx in range(4):
        cx0, cx1 = x_cuts[idx], x_cuts[idx + 1]
        minx, miny, maxx, maxy = cx1, h, cx0 - 1, -1
        for y in range(h):
            off = y * w * 4
            for x in range(cx0, cx1):
                if keyed[off + x * 4 + 3] > 18:
                    if x < minx: minx = x
                    if y < miny: miny = y
                    if x > maxx: maxx = x
                    if y > maxy: maxy = y
        bw = maxx - minx + 1
        bh = maxy - miny + 1
        # 在左半区计算暗墨核心重心作为伤口锚点
        core_xlim = minx + int(bw * (0.48 if idx == 0 else 0.36))
        wx_sum = wy_sum = w_sum = 0.0
        for y in range(miny, maxy + 1):
            off = y * w * 4
            for x in range(minx, core_xlim + 1):
                o = off + x * 4
                a = keyed[o + 3] / 255.0
                if a < 0.25:
                    continue
                lum = (keyed[o] * 0.299 + keyed[o + 1] * 0.587 + keyed[o + 2] * 0.114) / 255.0
                # 越浓越暗的墨芯权重越高
                wt = (a * a) * max(0.08, 1.0 - lum) ** 2
                wx_sum += x * wt
                wy_sum += y * wt
                w_sum += wt
        if w_sum > 0.001:
            core_x = wx_sum / w_sum
            core_y = wy_sum / w_sum
        else:
            core_x = minx + bw * 0.22
            core_y = (miny + maxy) * 0.5
        frames_info.append({
            "box": (minx, miny, maxx, maxy),
            "core_x": core_x,
            "core_y": core_y,
            "bw": bw,
            "bh": bh,
        })

    # 统一画布：让伤口原点对齐在统一位置，同时每帧略微向右推进（飞离伤口）
    x_advances = [0, 10, 26, 46]
    max_left = 0
    max_right = 0
    max_up = 0
    max_down = 0
    for idx, info in enumerate(frames_info):
        minx, miny, maxx, maxy = info["box"]
        cx = info["core_x"] - x_advances[idx]
        cy = info["core_y"]
        max_left = max(max_left, int(round(cx - minx)))
        max_right = max(max_right, int(round(maxx - cx)))
        max_up = max(max_up, int(round(cy - miny)))
        max_down = max(max_down, int(round(maxy - cy)))

    pad = 12
    pivot_x = max_left + pad
    half_h = max(max_up, max_down) + pad
    fw = pivot_x + max_right + pad
    fh = half_h * 2

    scale = min(1.0, float(max_dim) / max(fw, fh))
    out_w = max(64, int(round(fw * scale)))
    out_h = max(64, int(round(fh * scale)))
    pivot_norm_x = pivot_x / float(fw)
    print(f"  Aligned 4-frame unified canvas: {fw}x{fh} -> {out_w}x{out_h}, wound pivot_x={pivot_norm_x:.3f} ({pivot_norm_x * out_w:.1f}px)")

    saved = []
    for idx, info in enumerate(frames_info):
        minx, miny, maxx, maxy = info["box"]
        cx = info["core_x"] - x_advances[idx]
        cy = info["core_y"]
        dst_x0 = int(round(pivot_x - (cx - minx)))
        dst_y0 = int(round(half_h - (cy - miny)))
        canvas = bytearray(fw * fh * 4)
        for y in range(miny, maxy + 1):
            dy = dst_y0 + (y - miny)
            if not (0 <= dy < fh):
                continue
            for x in range(minx, maxx + 1):
                dx = dst_x0 + (x - minx)
                if not (0 <= dx < fw):
                    continue
                so = (y * w + x) * 4
                do = (dy * fw + dx) * 4
                canvas[do : do + 4] = keyed[so : so + 4]
        dw, dh, resized = resize_exact_premul(canvas, fw, fh, out_w, out_h)
        out_name = f"{out_prefix}_{idx}.png"
        out_path = os.path.join(OUT_DIR, out_name)
        write_png(out_path, dw, dh, resized)
        print(f"  Exported {out_name} (src {info['bw']}x{info['bh']} -> unified {dw}x{dh})")
        saved.append((out_name, dw, dh, resized))
    return saved


def slice_black_smoke_grid(path, rows, cols, out_prefix="blood_mist", max_dim=320):
    """切分纯黑底白烟图，转为纯白柔边 Alpha 贴图，并在外圈做极柔和边界保护防硬切。"""
    w, h, rgba = read_png_rgba(path)
    keyed = key_black_smoke(w, h, rgba)

    row_counts = [0] * h
    for y in range(h):
        off = y * w * 4
        for x in range(w):
            if keyed[off + x * 4 + 3] > 10:
                row_counts[y] += 1
    y_cuts = find_gaps(row_counts, rows)

    saved = []
    idx = 0
    for r in range(rows):
        ry0, ry1 = y_cuts[r], y_cuts[r + 1]
        col_counts = [0] * w
        for y in range(ry0, ry1):
            off = y * w * 4
            for x in range(w):
                if keyed[off + x * 4 + 3] > 10:
                    col_counts[x] += 1
        x_cuts = find_gaps(col_counts, cols)
        for c in range(cols):
            cx0, cx1 = x_cuts[c], x_cuts[c + 1]
            cw, ch, buf = tight_crop_region(w, h, keyed, cx0, ry0, cx1, ry1, pad=10, alpha_thr=6)
            if cw == 0 or ch == 0:
                continue
            # 极柔和外框 8px 羽化保护，确保 0 矩形硬边界
            margin = 8.0
            for y in range(ch):
                fy = min(1.0, min(y, ch - 1 - y) / margin)
                row = y * cw * 4
                for x in range(cw):
                    fx = min(1.0, min(x, cw - 1 - x) / margin)
                    f = fx * fy
                    if f < 1.0:
                        o = row + x * 4 + 3
                        buf[o] = int(round(buf[o] * f))
            dw, dh, resized = resize_premul(buf, cw, ch, max_dim)
            out_name = f"{out_prefix}_{idx}.png"
            out_path = os.path.join(OUT_DIR, out_name)
            write_png(out_path, dw, dh, resized)
            print(f"  Exported {out_name} ({cw}x{ch} -> {dw}x{dh})")
            saved.append((out_name, dw, dh, resized))
            idx += 1
    return saved


def build_contact_sheet(items):
    """把全部导出贴图拼到深哥特石板底色联系表，烟雾项染暗绯红预览方便验货。"""
    cell = 180
    cols = 6
    rows = (len(items) + cols - 1) // cols
    gap = 6
    pw = cols * cell + (cols + 1) * gap
    ph = rows * cell + (rows + 1) * gap
    out = bytearray(pw * ph * 4)
    for i in range(0, len(out), 4):
        out[i], out[i + 1], out[i + 2], out[i + 3] = 22, 26, 36, 255
    for idx, (name, sw, sh, buf) in enumerate(items):
        r, c = idx // cols, idx % cols
        bx = gap + c * (cell + gap)
        by = gap + r * (cell + gap)
        dw, dh, thumb = resize_premul(buf, sw, sh, cell - 12)
        ox = bx + (cell - dw) // 2
        oy = by + (cell - dh) // 2
        # 纯白烟雾贴图在预览图里一半染绯红、一半保持银白，方便肉眼检查丝缕细腻度
        is_mist = name.startswith("blood_mist_")
        tint = (0.78, 0.08, 0.11) if (is_mist and idx % 2 == 0) else (1.0, 1.0, 1.0)
        for y in range(dh):
            for x in range(dw):
                so = (y * dw + x) * 4
                a = thumb[so + 3] / 255.0
                if a <= 0:
                    continue
                do = ((oy + y) * pw + (ox + x)) * 4
                for ci in range(3):
                    src_c = thumb[so + ci] * tint[ci]
                    out[do + ci] = int(round(src_c * a + out[do + ci] * (1.0 - a)))
    write_png(PREVIEW_PATH, pw, ph, out)
    print(f"Saved contact sheet ({len(items)} items) -> {PREVIEW_PATH}")


def remove_obsolete_files():
    # 清理不再使用的旧 blood_mist_6..11 和旧 blood_streak_0..6
    obsolete = [f"blood_mist_{i}.png" for i in range(6, 12)] + [f"blood_streak_{i}.png" for i in range(0, 7)]
    for name in obsolete:
        p = os.path.join(OUT_DIR, name)
        for fp in (p, p + ".import"):
            if os.path.exists(fp):
                os.remove(fp)
                print(f"  Removed obsolete {os.path.basename(fp)}")


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    all_items = []

    print("1) Processing 墙面石柱泼溅血渍.png (2x3) -> blood_splat_0..5...")
    all_items += slice_grid(
        os.path.join(SRC_DIR, "墙面石柱泼溅血渍.png"),
        rows=2, cols=3, out_prefix="blood_splat", max_dim=320,
        soft_gloss=False, hole_min_area=32, start_index=0, watercolor_alpha=True,
    )

    print("2) Processing 地面血泊1.png + 地面血泊2.png -> blood_puddle_0..3...")
    all_items += slice_grid(
        os.path.join(SRC_DIR, "地面血泊1.png"),
        rows=2, cols=1, out_prefix="blood_puddle", max_dim=384,
        soft_gloss=True, hole_min_area=40, start_index=0,
    )
    all_items += slice_grid(
        os.path.join(SRC_DIR, "地面血泊2.png"),
        rows=2, cols=1, out_prefix="blood_puddle", max_dim=384,
        soft_gloss=True, hole_min_area=40, start_index=2,
    )

    print("3) Processing 水彩瞬发爆血4帧.png (aligned 1x4) -> blood_impact_0..3...")
    all_items += slice_aligned_impact_4frames(
        os.path.join(SRC_DIR, "水彩瞬发爆血4帧.png"),
        out_prefix="blood_impact", max_dim=440,
    )

    print("4) Processing 水彩定向泼溅6张.png (3x2) -> blood_spray_0..5...")
    all_items += slice_grid(
        os.path.join(SRC_DIR, "水彩定向泼溅6张.png"),
        rows=3, cols=2, out_prefix="blood_spray", max_dim=360,
        soft_gloss=False, hole_min_area=24, start_index=0, watercolor_alpha=True,
    )

    print("5) Processing 水墨飞射血珠血丝12张.png (3x4) -> blood_drop_0..11...")
    all_items += slice_grid(
        os.path.join(SRC_DIR, "水墨飞射血珠血丝12张.png"),
        rows=3, cols=4, out_prefix="blood_drop", max_dim=260,
        soft_gloss=False, hole_min_area=20, start_index=0, watercolor_alpha=True,
    )

    print("6) Processing 柔边丝缕烟雾6张.png (3x2 black-bg smoke) -> blood_mist_0..5...")
    all_items += slice_black_smoke_grid(
        os.path.join(SRC_DIR, "柔边丝缕烟雾6张.png"),
        rows=3, cols=2, out_prefix="blood_mist", max_dim=320,
    )

    remove_obsolete_files()
    build_contact_sheet(all_items)
    print(f"Done! Total {len(all_items)} refined blood & mist assets exported to {OUT_DIR}")


if __name__ == "__main__":
    main()
