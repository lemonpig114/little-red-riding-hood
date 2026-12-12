"""
将纯白底 4 帧爆血序列图自动执行：
1. 边界泛洪区分外部纯白背景与血滴内部高光（绝不在血滴内部抠出破洞！）
2. 无白边反预乘 Alpha 抠图（暗色背景 0 白边！）
3. 柔和压暗血滴内部过曝 3D 摄影高光，融入暗黑童话手绘质感
4. 自动按水平间隙切出 4 帧，统一对齐左侧受击原点与垂直中心，导出到 Godot 工程目录。
"""
import os, struct, zlib
from collections import deque

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT_DIR, "godot_project", "assets", "vfx", "blood")
DEFAULT_SRC = r"C:\Users\11257\.gemini\antigravity-cli\brain\91711037-6a6a-4112-acf0-1a01ee351b39\scratch\blood_raw.png"
PREVIEW_OUT = r"C:\Users\11257\.gemini\antigravity-cli\brain\91711037-6a6a-4112-acf0-1a01ee351b39\scratch\blood_frames_preview.png"


def paeth(a, b, c):
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    return b if pb <= pc else c


def read_png_rgb(path):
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
    for idx in range(w * h):
        so = idx * bpp
        do = idx * 4
        if bpp == 4:
            rgba[do : do + 4] = recon[so : so + 4]
        elif bpp == 3:
            rgba[do], rgba[do + 1], rgba[do + 2], rgba[do + 3] = recon[so], recon[so + 1], recon[so + 2], 255
        else:
            v = recon[so]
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


def key_white_blood(w, h, rgba):
    # 1. 从四边泛洪标记所有连通的外部纯白/近白背景像素（阈值 min_rgb >= 218）
    bg = bytearray(w * h)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            idx = y * w + x
            o = idx * 4
            if min(rgba[o], rgba[o + 1], rgba[o + 2]) >= 218 and not bg[idx]:
                bg[idx] = 1
                q.append(idx)
    for y in range(h):
        for x in (0, w - 1):
            idx = y * w + x
            o = idx * 4
            if min(rgba[o], rgba[o + 1], rgba[o + 2]) >= 218 and not bg[idx]:
                bg[idx] = 1
                q.append(idx)
    while q:
        cur = q.popleft()
        cx, cy = cur % w, cur // w
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                nidx = ny * w + nx
                if not bg[nidx]:
                    o = nidx * 4
                    if min(rgba[o], rgba[o + 1], rgba[o + 2]) >= 216:
                        bg[nidx] = 1
                        q.append(nidx)

    # 2. 对接触背景的半透明边缘做白纸反预乘抠图；血滴内部受困亮白高光保留满不透明并压柔成暗红手绘高光！
    out = bytearray(w * h * 4)
    for idx in range(w * h):
        o = idx * 4
        r, g, b = rgba[o] / 255.0, rgba[o + 1] / 255.0, rgba[o + 2] / 255.0
        min_c = min(r, g, b)
        if bg[idx]:
            # 外部白色背景与极微弱边缘抗锯齿（消除白噪点）
            dens = max(0.0, (0.94 - min_c) / 0.22)
            a = min(1.0, dens)
            if a <= 0.04:
                continue
        else:
            # 位于血滴内部：检查是否为血滴边缘抗锯齿（周围有 bg）还是内部高光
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

        # 反预乘去掉白底渗色（彻底消除暗色背景下的白边！）
        if a < 0.99:
            eff_a = max(a, 0.14)
            ur = max(0.0, min(1.0, (r - (1.0 - a)) / eff_a))
            ug = max(0.0, min(1.0, (g - (1.0 - a)) / eff_a))
            ub = max(0.0, min(1.0, (b - (1.0 - a)) / eff_a))
        else:
            ur, ug, ub = r, g, b

        # 柔和压制摄影感刺眼白高光：若绿蓝通道过高（亮白反光点），柔化成手绘水墨暗猩红高光
        if ug > 0.22 or ub > 0.22:
            gloss = min(1.0, max(ug, ub))
            ur = min(1.0, ur * 0.88 + 0.10)
            ug = ug * 0.34
            ub = ub * 0.36
            if gloss > 0.55:
                ur = min(0.86, ur)

        # 微调暗黑童话深酒红质感（保留浓黑芯部与饱满暗猩红）
        out[o] = int(round(max(0.0, min(1.0, ur * 1.05)) * 255))
        out[o + 1] = int(round(max(0.0, min(1.0, ug * 0.78)) * 255))
        out[o + 2] = int(round(max(0.0, min(1.0, ub * 0.80)) * 255))
        out[o + 3] = int(round(a * 255))
    return out


def find_four_frames(w, h, rgba):
    # 按列统计非透明像素数，找到宽间隙切分成 4 帧
    col_counts = [0] * w
    for y in range(h):
        row = y * w * 4
        for x in range(w):
            if rgba[row + x * 4 + 3] > 28:
                col_counts[x] += 1
    # 合并小于 18px 的微小内部断隙，得到 4 个主体帧区间
    raw_spans = []
    in_span = False
    s = 0
    for x in range(w):
        if col_counts[x] > 0 and not in_span:
            in_span = True
            s = x
        elif col_counts[x] == 0 and in_span:
            in_span = False
            raw_spans.append([s, x - 1])
    if in_span:
        raw_spans.append([s, w - 1])

    # 动态调大合并间隙阈值直到恰好剩下 4 帧
    merged = raw_spans
    for gap_thr in range(6, 120, 4):
        tmp = []
        for sp in raw_spans:
            if not tmp or sp[0] - tmp[-1][1] > gap_thr:
                tmp.append([sp[0], sp[1]])
            else:
                tmp[-1][1] = sp[1]
        if len(tmp) == 4:
            merged = tmp
            break
    if len(merged) != 4:
        # 兜底均匀四分
        step = w // 4
        merged = [[i * step, (i + 1) * step - 1] for i in range(4)]

    boxes = []
    for x0, x1 in merged:
        miny, maxy = h, -1
        for y in range(h):
            row = y * w * 4
            for x in range(x0, x1 + 1):
                if rgba[row + x * 4 + 3] > 24:
                    if y < miny: miny = y
                    if y > maxy: maxy = y
        boxes.append((x0, miny, x1, maxy))
    return boxes


def resize_nearest_or_bilinear(src, sw, sh, dw, dh):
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
            # 预乘 Alpha 双线性缩放避免黑边/白边
            a00, a10, a01, a11 = src[o00 + 3], src[o10 + 3], src[o01 + 3], src[o11 + 3]
            w00 = (1 - fx) * (1 - fy)
            w10 = fx * (1 - fy)
            w01 = (1 - fx) * fy
            w11 = fx * fy
            a = w00 * a00 + w10 * a10 + w01 * a01 + w11 * a11
            if a <= 1.0:
                continue
            for c in range(3):
                v = (w00 * src[o00 + c] * a00 + w10 * src[o10 + c] * a10 + w01 * src[o01 + c] * a01 + w11 * src[o11 + c] * a11) / a
                out[do + c] = min(255, int(round(v)))
            out[do + 3] = min(255, int(round(a)))
    return out


def main():
    w, h, rgba = read_png_rgb(DEFAULT_SRC)
    print(f"Loaded {w}x{h} raw image")
    keyed = key_white_blood(w, h, rgba)
    boxes = find_four_frames(w, h, keyed)
    print("Detected 4 frame boxes:", boxes)

    # 计算统一的垂直中心与最大单帧宽高，确保 4 帧左侧喷射原点完全对齐！
    all_cy = [(b[1] + b[3]) * 0.5 for b in boxes]
    ref_cy = sum(all_cy) / len(all_cy)
    max_w = max(b[2] - b[0] + 1 for b in boxes)
    max_half_h = max(max(abs(b[1] - ref_cy), abs(b[3] - ref_cy)) for b in boxes)
    pad = 12
    fw = max_w + pad * 2
    fh = int(round(max_half_h * 2)) + pad * 2
    # 导出为清爽高效的 384x384 规范单帧（保持原始比例）
    scale = min(384.0 / fw, 384.0 / fh)
    out_w = max(64, int(round(fw * scale)))
    out_h = max(64, int(round(fh * scale)))
    print(f"Unified frame canvas: {fw}x{fh} -> exported {out_w}x{out_h}")

    os.makedirs(OUT_DIR, exist_ok=True)
    exported_frames = []
    # 每帧略微向右推进起点（0, 4, 24, 56px）模拟真实动脉喷射离开伤口的惯性飞出！
    x_advances = [0, 4, 26, 60]
    for idx, (x0, y0, x1, y1) in enumerate(boxes):
        canvas = bytearray(fw * fh * 4)
        bw, bh = x1 - x0 + 1, y1 - y0 + 1
        dst_x0 = pad + x_advances[idx]
        dst_y0 = int(round(fh * 0.5 + (y0 - ref_cy)))
        for y in range(bh):
            dy = dst_y0 + y
            if not (0 <= dy < fh):
                continue
            for x in range(bw):
                dx = dst_x0 + x
                if not (0 <= dx < fw):
                    continue
                so = ((y0 + y) * w + (x0 + x)) * 4
                do = (dy * fw + dx) * 4
                canvas[do : do + 4] = keyed[so : so + 4]
        resized = resize_nearest_or_bilinear(canvas, fw, fh, out_w, out_h)
        out_path = os.path.join(OUT_DIR, f"blood_impact_{idx}.png")
        write_png(out_path, out_w, out_h, resized)
        exported_frames.append(resized)
        print(f"Saved {out_path}")

    # 生成深色哥特石板底色 4 帧实机预览图方便肉眼检查零白边！
    gap = 8
    pw = out_w * 4 + gap * 3
    ph = out_h
    prev = bytearray(pw * ph * 4)
    for i in range(0, len(prev), 4):
        prev[i], prev[i + 1], prev[i + 2], prev[i + 3] = 22, 26, 36, 255
    for idx, fr in enumerate(exported_frames):
        ox = idx * (out_w + gap)
        for y in range(out_h):
            for x in range(out_w):
                so = (y * out_w + x) * 4
                a = fr[so + 3] / 255.0
                if a <= 0:
                    continue
                do = (y * pw + ox + x) * 4
                for c in range(3):
                    prev[do + c] = int(round(fr[so + c] * a + prev[do + c] * (1.0 - a)))
    write_png(PREVIEW_OUT, pw, ph, prev)
    print("Saved dark-bg preview to", PREVIEW_OUT)


if __name__ == "__main__":
    main()
