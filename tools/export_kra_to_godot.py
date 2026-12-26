"""
一键将 小红帽.kra 中的图层裁切透明边并导出到新的待审目录，
同时生成 layers_meta.json（记录每层相对角色脚底中心的坐标与 Z-Index），方便自动拼装。
"""
import zipfile, os, struct, zlib, json, re
import xml.etree.ElementTree as ET

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KRA_PATH = os.path.join(ROOT_DIR, "小红帽.kra")

# 忽略的参考/留档/临时粘贴图层关键词
IGNORE_KEYWORDS = ("参考", "背景", "留档", "已使用", "副本", "无披风", "无裙子", "颜料图层")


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
    with open(path, "xb") as f:
        f.write(png)


def lzf_decompress(data):
    out = bytearray()
    i, n = 0, len(data)
    while i < n:
        ctrl = data[i]
        i += 1
        if ctrl < 32:
            length = ctrl + 1
            out.extend(data[i : i + length])
            i += length
        else:
            length = ctrl >> 5
            ref = len(out) - ((ctrl & 0x1F) << 8) - 1
            if length == 7:
                length += data[i]
                i += 1
            ref -= data[i]
            i += 1
            length += 2
            for _ in range(length):
                out.append(out[ref])
                ref += 1
    return bytes(out)


def decode_krita_layer(raw_bytes, canvas_w, canvas_h, ox=0, oy=0):
    pos = 0
    headers = {}
    for _ in range(5):
        nl = raw_bytes.index(b"\n", pos)
        k, v = raw_bytes[pos:nl].decode("ascii").split(" ", 1)
        headers[k] = v
        pos = nl + 1
    tw, th, ntiles = int(headers["TILEWIDTH"]), int(headers["TILEHEIGHT"]), int(headers["DATA"])
    buf = bytearray(canvas_w * canvas_h * 4)
    minx, miny, maxx, maxy = canvas_w, canvas_h, -1, -1
    for _ in range(ntiles):
        nl = raw_bytes.index(b"\n", pos)
        parts = raw_bytes[pos:nl].decode("ascii").split(",")
        pos = nl + 1
        tx, ty, comp, csize = int(parts[0]), int(parts[1]), parts[2], int(parts[3])
        chunk = raw_bytes[pos : pos + csize]
        pos += csize
        tile_data = (lzf_decompress(chunk[1:]) if chunk[0] == 1 else chunk[1:]) if comp == "LZF" else chunk
        npix = tw * th
        b_ch, g_ch, r_ch, a_ch = tile_data[0:npix], tile_data[npix : 2 * npix], tile_data[2 * npix : 3 * npix], tile_data[3 * npix : 4 * npix]
        for y in range(th):
            gy = ty + y + oy
            if not (0 <= gy < canvas_h):
                continue
            row_off = y * tw
            g_row = gy * canvas_w * 4
            for x in range(tw):
                gx = tx + x + ox
                if not (0 <= gx < canvas_w):
                    continue
                idx = row_off + x
                a = a_ch[idx]
                if a > 12:
                    off = g_row + gx * 4
                    buf[off], buf[off + 1], buf[off + 2], buf[off + 3] = r_ch[idx], g_ch[idx], b_ch[idx], a
                    if gx < minx: minx = gx
                    if gy < miny: miny = gy
                    if gx > maxx: maxx = gx
                    if gy > maxy: maxy = gy
    if maxx < minx or maxy < miny:
        return None, None
    cw, ch = maxx - minx + 1, maxy - miny + 1
    cropped = bytearray(cw * ch * 4)
    for y in range(ch):
        src_start = ((miny + y) * canvas_w + minx) * 4
        dst_start = y * cw * 4
        cropped[dst_start : dst_start + cw * 4] = buf[src_start : src_start + cw * 4]
    return cropped, (minx, miny, cw, ch)


def strip_tiny_islands(rgba, rect, min_area=25):
    """移除面部补丁等小图层边缘残留的孤立噪点/误触像素，并重新紧致裁切。"""
    rx, ry, w, h = rect
    visited = bytearray(w * h)
    to_clear = []
    for y in range(h):
        row = y * w
        for x in range(w):
            idx = row + x
            if visited[idx] or rgba[idx * 4 + 3] <= 12:
                continue
            stack = [idx]
            visited[idx] = 1
            comp = []
            while stack:
                cur = stack.pop()
                comp.append(cur)
                cx, cy = cur % w, cur // w
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        nidx = ny * w + nx
                        if not visited[nidx] and rgba[nidx * 4 + 3] > 12:
                            visited[nidx] = 1
                            stack.append(nidx)
            if len(comp) < min_area:
                to_clear.extend(comp)
    if not to_clear:
        return rgba, rect
    for idx in to_clear:
        off = idx * 4
        rgba[off] = rgba[off + 1] = rgba[off + 2] = rgba[off + 3] = 0
    minx, miny, maxx, maxy = w, h, -1, -1
    for y in range(h):
        row = y * w
        for x in range(w):
            if rgba[(row + x) * 4 + 3] > 12:
                if x < minx: minx = x
                if y < miny: miny = y
                if x > maxx: maxx = x
                if y > maxy: maxy = y
    if maxx < minx or maxy < miny:
        return rgba, rect
    nw, nh = maxx - minx + 1, maxy - miny + 1
    out = bytearray(nw * nh * 4)
    for y in range(nh):
        s = ((miny + y) * w + minx) * 4
        d = y * nw * 4
        out[d : d + nw * 4] = rgba[s : s + nw * 4]
    return out, (rx + minx, ry + miny, nw, nh)


def _smoothstep(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


def harmonize_blink_patch(prgba, prect, hrgba, hrect):
    """将眨眼/闭眼补丁与基础头部肤色自动对齐，并用双椭圆柔羽化蒙版只保留眼部变化，彻底消除整张脸闪色！"""
    px, py, pw, ph = prect
    hx, hy, hw, hh = hrect
    # 1. 仅采样眼周重叠皮肤区域计算精确 RGB 亮度/色温增益（排除深色睫毛/瞳孔与额头头发阴影）
    hsum = [0.0, 0.0, 0.0]
    psum = [0.0, 0.0, 0.0]
    cnt = 0
    for y in range(ph):
        gy = py + y
        if not (190 <= gy <= 238):
            continue
        ry = gy - hy
        if not (0 <= ry < hh):
            continue
        for x in range(pw):
            gx = px + x
            rx = gx - hx
            if not (0 <= rx < hw):
                continue
            po = (y * pw + x) * 4
            ho = (ry * hw + rx) * 4
            if prgba[po + 3] > 220 and hrgba[ho + 3] > 220:
                pr, pg, pb = prgba[po], prgba[po + 1], prgba[po + 2]
                hr, hg, hb = hrgba[ho], hrgba[ho + 1], hrgba[ho + 2]
                if pr > 180 and pg > 160 and pb > 150 and hr > 180 and hg > 160 and hb > 150:
                    hsum[0] += hr
                    hsum[1] += hg
                    hsum[2] += hb
                    psum[0] += pr
                    psum[1] += pg
                    psum[2] += pb
                    cnt += 1
    gains = [hsum[i] / psum[i] for i in range(3)] if cnt > 50 else [1.0, 1.0, 1.0]

    # 2. 亮度加权肤色校准（高光/皮肤100%对齐头图，深色睫毛保持浓黑）+ 双眼柔和椭圆蒙版 + 头部轮廓裁切
    out = bytearray(pw * ph * 4)
    minx, miny, maxx, maxy = pw, ph, -1, -1
    for y in range(ph):
        gy = py + y
        ry = gy - hy
        if not (0 <= ry < hh):
            continue
        for x in range(pw):
            gx = px + x
            rx = gx - hx
            if not (0 <= rx < hw):
                continue
            po = (y * pw + x) * 4
            pa = prgba[po + 3]
            if pa == 0:
                continue
            ho = (ry * hw + rx) * 4
            ha = hrgba[ho + 3]
            if ha == 0:
                continue
            # 左眼与右眼双软羽化椭圆蒙版（鼻梁、额头、脸颊、嘴唇100%保持原头图零浮动！）
            dl = (((gx - 679.0) / 33.5) ** 2 + ((gy - 208.5) / 18.5) ** 2) ** 0.5
            ml = 1.0 - _smoothstep(0.76, 1.04, dl)
            dr = (((gx - 734.5) / 18.0) ** 2 + ((gy - 210.5) / 20.0) ** 2) ** 0.5
            mr = 1.0 - _smoothstep(0.76, 1.04, dr)
            mask = max(ml, mr)
            if x < 3:
                mask *= _smoothstep(0.0, 3.0, float(x))
            na = int(round(min(pa, ha) * mask))
            if na <= 2:
                continue
            r, g, b = prgba[po], prgba[po + 1], prgba[po + 2]
            lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
            w_skin = _smoothstep(0.38, 0.70, lum)
            nr = min(255, int(round(r * (1.0 + (gains[0] - 1.0) * w_skin))))
            ng = min(255, int(round(g * (1.0 + (gains[1] - 1.0) * w_skin))))
            nb = min(255, int(round(b * (1.0 + (gains[2] - 1.0) * w_skin))))
            out[po], out[po + 1], out[po + 2], out[po + 3] = nr, ng, nb, na
            if x < minx: minx = x
            if y < miny: miny = y
            if x > maxx: maxx = x
            if y > maxy: maxy = y

    if maxx < minx or maxy < miny:
        return prgba, prect
    nw, nh = maxx - minx + 1, maxy - miny + 1
    tight = bytearray(nw * nh * 4)
    for y in range(nh):
        s = ((miny + y) * pw + minx) * 4
        d = y * nw * 4
        tight[d : d + nw * 4] = out[s : s + nw * 4]
    return tight, (px + minx, py + miny, nw, nh)


def safe_filename(name):
    cleaned = re.sub(r'[\\/:*?"<>|\s]+', "_", name.strip())
    return f"{cleaned}.png"


def export_layers(out_dir):
    os.makedirs(out_dir, exist_ok=False)
    meta = {"canvas": {}, "layers": []}
    with zipfile.ZipFile(KRA_PATH) as z:
        root = ET.fromstring(z.read("maindoc.xml"))
        img_el = next(el for el in root.iter() if el.tag.endswith("IMAGE"))
        cw, ch = int(img_el.attrib["width"]), int(img_el.attrib["height"])
        meta["canvas"] = {"width": cw, "height": ch, "foot_anchor": [cw // 2, int(ch * 0.96)]}
        namelist = z.namelist()
        paint_layers = [el for el in root.iter() if el.tag.endswith("layer") and el.attrib.get("nodetype") == "paintlayer"]
        # The artist's painted lining is still named like other Krita paste layers.
        # Keep the original rig slot even when Krita renumbers the layer files.
        by_id = {el.get("uuid"): el for el in paint_layers}
        lining = by_id.get("{a77426fd-4995-4936-b8c6-21f79320cf7f}")
        old_lining = by_id.get("{d88c55ed-f3a2-4fe5-8764-2a60fa122c7d}")
        # 预解码基础「头」图层，用于给眨眼/闭眼补丁做自动肤色对齐与眼部柔和羽化
        head_ref = None
        for el in paint_layers:
            if el.attrib.get("name", "").strip() == "头":
                h_fname = el.attrib.get("filename", "")
                h_ox, h_oy = int(el.attrib.get("x", "0")), int(el.attrib.get("y", "0"))
                h_match = next((n for n in namelist if n.endswith(f"/layers/{h_fname}")), None)
                if h_match:
                    head_ref = decode_krita_layer(z.read(h_match), cw, ch, h_ox, h_oy)
                break

        # Krita XML 中前面的图层在上方，Z-Index 越高
        total = len(paint_layers)
        exported = 0
        for i, el in enumerate(paint_layers):
            name = el.attrib.get("name", "")
            if lining is not None and el is old_lining:
                el = lining
                name = "裙底"
            elif el is lining:
                if old_lining is not None:
                    continue
                name = "裙底"
            if any(kw in name for kw in IGNORE_KEYWORDS):
                continue
            fname = el.attrib.get("filename", "")
            ox, oy = int(el.attrib.get("x", "0")), int(el.attrib.get("y", "0"))
            match = next((n for n in namelist if n.endswith(f"/layers/{fname}")), None)
            if not match:
                continue
            cropped, rect = decode_krita_layer(z.read(match), cw, ch, ox, oy)
            if not cropped:
                continue
            if "眨眼" in name or "闭眼" in name:
                cropped, rect = strip_tiny_islands(cropped, rect, min_area=25)
                if head_ref and head_ref[0] is not None:
                    cropped, rect = harmonize_blink_patch(cropped, rect, head_ref[0], head_ref[1])
            x, y, w, h = rect
            # 忽略满画布整图参考层（如 1254x1254 的握拳参考底图）
            if w >= cw - 10 and h >= ch - 10:
                print(f"Skipped full-canvas ref layer: {name} ({fname}, {w}x{h})")
                continue
            # 自动给同名左右部件区分编号（近/左=1，远/右=2，按 X 坐标相对画布中心判定）
            cx_canvas = x + w / 2.0
            resolved_name = name.strip()
            if resolved_name in ("握拳", "小腿", "足"):
                side_id = "1" if cx_canvas < meta["canvas"]["foot_anchor"][0] else "2"
                resolved_name = f"{resolved_name}{side_id}"
            out_name = safe_filename(resolved_name)
            write_png(os.path.join(out_dir, out_name), w, h, cropped)
            # 计算相对脚底中心点的中心坐标
            cx = (x + w / 2.0) - meta["canvas"]["foot_anchor"][0]
            cy = (y + h / 2.0) - meta["canvas"]["foot_anchor"][1]
            meta["layers"].append({
                "name": resolved_name,
                "orig_name": name,
                "kra_layer": fname,
                "file": out_name,
                "z_index": total - i,
                "center_offset": [round(cx, 1), round(cy, 1)],
                "size": [w, h],
                "rect": [x, y, w, h],
            })
            print(f"Exported [{total - i:02d}] {resolved_name} ({fname}) -> {out_name} ({w}x{h}) offset=({round(cx,1)}, {round(cy,1)})")
            exported += 1
    if not exported:
        raise ValueError("未导出任何图层，检查 KRA 文件或图层命名。")
    with open(os.path.join(out_dir, "layers_meta.json"), "x", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=2)
    print(f"Done! Exported {exported} layers to {out_dir}")


if __name__ == "__main__":
    from kra_review import prepare
    prepare(export_layers)
