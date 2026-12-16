"""Portable, localhost-only music sketch player/exporter. Python 3.9+."""
import argparse
import functools
import io
import json
import math
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import threading
import wave
import webbrowser
from array import array
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parent
RATE = 44100
TAIL = 0.60
PPQ = 480
PATCHES = {"piano", "celesta", "strings", "bass", "wood"}
ASCII_PATCH = {"piano": "Felt piano", "celesta": "Celesta", "strings": "Strings", "bass": "Bass", "wood": "Wood"}
ID = re.compile(r"[A-Za-z0-9_-]{1,24}\Z")
MAX_BYTES = 2_000_000
BUSY = threading.BoundedSemaphore(2)


class ScoreError(ValueError):
    pass


def require(condition, label):
    if not condition:
        raise ScoreError(label)


def mapping(value, label):
    require(type(value) is dict, f"{label} 应该是对象。")
    return value


def string(value, label, max_len=600, optional=False):
    require(type(value) is str, f"{label} 应该是文字。")
    value = value.strip()
    require((optional or value) and len(value) <= max_len, f"{label} 过短或太长（最多 {max_len} 个字）。")
    require(not any(ord(x) < 32 and x not in "\r\n\t" or 0xd800 <= ord(x) <= 0xdfff for x in value),
            f"{label} 里有无效字符。")
    return value


def identifier(value, label):
    value = string(value, label, 24)
    require(ID.fullmatch(value), f"{label} 仅支持英文字母、数字、下划线或连字符。")
    return value


def number(value, label, lo, hi, integral=False, grid=False):
    require(type(value) in ((int,) if integral else (int, float)) and lo <= value <= hi,
            f"{label} 应在 {lo} 到 {hi} 之间" + ("，且为整数。" if integral else "。"))
    if grid:
        rounded = round(value * 24)
        require(abs(value * 24 - rounded) < 1e-6, f"{label} 应落在 1/24 个八分音符的网格上。")
        return rounded / 24
    return value


def listing(value, label, lo, hi):
    require(type(value) is list and lo <= len(value) <= hi, f"{label} 应该是含 {lo} 到 {hi} 项的数组。")
    return value


def validate(raw):
    raw = mapping(raw, "乐谱")
    require(type(raw.get("version")) is int and raw["version"] == 1, "乐谱只支持 version: 1。")
    tempo = number(raw.get("eighthsPerMinute"), "eighthsPerMinute", 48, 384)
    total = number(raw.get("totalUnits"), "totalUnits", 6, 576, True)
    require(total % 6 == 0, "totalUnits 应是 6 的倍数（完整的 6/8 小节）。")
    require(60 * total / tempo <= 150, "单份乐谱最长 150 秒。")
    out = {"version": 1, "title": string(raw.get("title"), "曲名", 72),
           "subtitle": string(raw.get("subtitle", ""), "英文副标题", 100, True),
           "eighthsPerMinute": tempo, "totalUnits": total,
           "sections": [], "motifs": [], "voices": []}
    previous = 0
    seen = set()
    for i, item in enumerate(listing(raw.get("sections"), "sections", 1, 16), 1):
        obj = mapping(item, f"段落 {i}")
        sid = identifier(obj.get("id"), f"段落 {i} ID")
        start = number(obj.get("start"), f"段落 {i} start", 0, total - 1, grid=True)
        end = number(obj.get("end"), f"段落 {i} end", 1 / 24, total, grid=True)
        require(sid not in seen, f"段落 ID 重复：{sid}。")
        seen.add(sid)
        require(start == previous and end > start, f"段落 {i} 要与上一段首尾相接，且 end > start。")
        previous = end
        out["sections"].append({"id": sid, "name": string(obj.get("name"), f"段落 {i} 名称", 52),
                                "english": string(obj.get("english", ""), f"段落 {i} 英文名", 70, True),
                                "start": start, "end": end, "note": string(obj.get("note", ""), f"段落 {i} 注释", 600, True)})
    require(previous == total, "最后一段必须覆盖到 totalUnits。")
    valid_motifs = {""}
    for i, item in enumerate(listing(raw.get("motifs", []), "motifs", 0, 32), 1):
        obj = mapping(item, f"动机 {i}")
        mid = identifier(obj.get("id"), f"动机 {i} ID")
        require(mid not in valid_motifs, f"动机 ID 重复：{mid}。")
        valid_motifs.add(mid)
        out["motifs"].append({"id": mid, "name": string(obj.get("name"), f"动机 {i} 名称", 48),
                              "description": string(obj.get("description", ""), f"动机 {i} 描述", 600, True)})
    seen = set()
    event_count = 0
    for i, item in enumerate(listing(raw.get("voices"), "voices", 1, 12), 1):
        obj = mapping(item, f"声部 {i}")
        vid = identifier(obj.get("id"), f"声部 {i} ID")
        name = string(obj.get("name"), f"声部 {i} 名称", 52)
        patch = string(obj.get("patch"), f"{name} 音色", 16)
        require(vid not in seen, f"声部 ID 重复：{vid}。")
        seen.add(vid)
        require(patch in PATCHES, f"{name} 音色应是 piano、celesta、strings、bass 或 wood。")
        program = number(obj.get("program"), f"{name} MIDI 音色号", 0, 127, True)
        pan = number(obj.get("pan"), f"{name} 声像", -1, 1)
        gain = number(obj.get("gain"), f"{name} 增益", 0, 1.5)
        voice = {"id": vid, "name": name, "patch": patch, "program": program,
                 "pan": pan, "gain": gain, "notes": []}
        for j, row in enumerate(listing(obj.get("notes"), f"{name} notes", 0, 800), 1):
            label = f"{name} 第 {j} 个音"
            require(type(row) is list and len(row) in (4, 5), f"{label} 应是 [起点,长度,音高,力度,动机ID]。")
            at = number(row[0], f"{label} 起点", 0, total - 1 / 24, grid=True)
            length = number(row[1], f"{label} 长度", 1 / 24, total, grid=True)
            pitch = number(row[2], f"{label} MIDI 音高", 0, 127, True)
            velo = number(row[3], f"{label} 力度", 1, 127, True)
            motif = row[4] if len(row) == 5 else ""
            require(type(motif) is str and motif in valid_motifs, f"{label} 用了未定义的动机 ID。")
            require((at + length) - total < 1e-8, f"{label} 超出了乐谱末尾。")
            voice["notes"].append([at, length, pitch, velo, motif])
        voice["notes"].sort(key=lambda x: (x[0], x[2]))
        ends = {}
        for at, length, pitch, *_ in voice["notes"]:
            require(at + 1e-8 >= ends.get(pitch, 0), f"{name} 的音高 {pitch} 在位置 {at:g} 有重叠。")
            ends[pitch] = at + length
        event_count += len(voice["notes"])
        out["voices"].append(voice)
    require(0 < event_count <= 1600, "一份乐谱需有 1–1600 个音符。")
    return out


def default_score():
    return validate(json.loads((ROOT / "score.json").read_text(encoding="utf-8")))


def sec_unit(score):
    return 60.0 / score["eighthsPerMinute"]


def seconds(score):
    return score["totalUnits"] * sec_unit(score) + TAIL


def vlq(value):
    parts = [value & 127]
    value >>= 7
    while value:
        parts.insert(0, (value & 127) | 128)
        value >>= 7
    return bytes(parts)


def meta(kind, payload):
    return b"\xff" + bytes([kind]) + vlq(len(payload)) + payload


def track(events, end):
    prior = 0
    body = bytearray()
    for tick, _, payload in sorted(events, key=lambda row: (row[0], row[1])):
        body += vlq(tick - prior) + payload
        prior = tick
    body += vlq(end - prior) + meta(0x2F, b"")
    return b"MTrk" + struct.pack(">I", len(body)) + body


def midi(score):
    to_tick = lambda value: round(value * PPQ / 2)
    end = to_tick(score["totalUnits"])
    us = round(120_000_000 / score["eighthsPerMinute"])
    conductor = [(0, 0, meta(3, (score["subtitle"] or score["title"]).encode())),
                 (0, 1, meta(0x51, us.to_bytes(3, "big"))),
                 (0, 2, meta(0x58, bytes([6, 3, 36, 8])))]
    for i, s in enumerate(score["sections"], 1):
        conductor.append((to_tick(s["start"]), 4, meta(6, f"{i:02d} {s['english'] or s['name']}".encode())))
    chunks = [track(conductor, end)]
    channels = [i for i in range(16) if i != 9]
    for i, (ch, v) in enumerate(zip(channels, score["voices"]), 1):
        events = [(0, 0, meta(3, f"{i:02d} {ASCII_PATCH[v['patch']]} ({v['id']})".encode())),
                  (0, 1, bytes([0xc0 | ch, v["program"]])),
                  (0, 2, bytes([0xb0 | ch, 10, round((v["pan"] + 1) * 63.5)])),
                  (0, 3, bytes([0xb0 | ch, 7, min(127, round(84 * v["gain"]))]))]
        for at, length, pitch, vel, _ in v["notes"]:
            events.append((to_tick(at), 5, bytes([0x90 | ch, pitch, vel])))
            events.append((to_tick(at + length), 4, bytes([0x80 | ch, pitch, 0])))
        chunks.append(track(events, end))
    return b"MThd" + struct.pack(">IHHH", 6, 1, len(chunks), PPQ) + b"".join(chunks)


# Amplitudes, frequency ratios and dampings for acoustic-ish, deterministic sounds.
# A small synthetic room makes the same sound in the player and MP4 on every OS.
PARTIALS = {
    "piano": ((.75, 1, .77), (.19, 2.001, .28), (.095, 3.006, .14), (.055, 4.014, .084),
              (.023, 5.028, .051), (.016, 7.07, .035)),
    "celesta": ((.74, 1, .54), (.165, 2.010, .22), (.13, 3.007, .11), (.045, 4.28, .085)),
    "strings": ((.65, 1, 20), (.20, 2, 12), (.105, 3, 8), (.05, 4, 7), (.018, 5, 5)),
    "bass": ((.62, 1, 2.5), (.30, 2.002, .63), (.072, 3.001, .24), (.04, 4.006, .17)),
    "wood": ((.72, 1, .23), (.205, 2.013, .09), (.057, 3.05, .06), (.032, 4.36, .045)),
}
ATTACK = {"piano": .008, "celesta": .008, "strings": .105, "bass": .038, "wood": .012}
RELEASE = {"piano": .22, "celesta": .26, "strings": .34, "bass": .30, "wood": .12}
PATCH_SCALE = {"piano": .43, "celesta": .33, "strings": .26, "bass": .44, "wood": .24}


def synth(patch, pitch, held, bright):
    freq = 440.0 * 2 ** ((pitch - 69) / 12)
    phase = math.tau * freq / RATE
    release = min(round(RELEASE[patch] * RATE), round((TAIL - .085) * RATE))
    attack = max(1, round(ATTACK[patch] * RATE))
    length = held + release
    result = array("f", [0.0]) * length
    exp, sin = math.exp, math.sin
    wobble = patch == "strings"
    for harmon, (amp, ratio, damp) in enumerate(PARTIALS[patch]):
        if freq * ratio >= RATE * .45:
            continue
        omega = phase * ratio
        decay = exp(-1 / (RATE * damp))
        envelope = amp * (1.0 if harmon == 0 else .7 + .55 * bright)
        if wobble:
            for j in range(length):
                result[j] += envelope * sin(omega * j + .075 * sin(j * .00079) + harmon * .27)
                envelope *= decay
        else:
            for j in range(length):
                result[j] += envelope * sin(omega * j + harmon * .22)
                envelope *= decay
    for j in range(min(attack, length)):
        x = j / attack
        result[j] *= x * x * (3 - 2 * x)
    for j in range(held, length):
        x = (length - j) / release
        result[j] *= x * x
    return result


def wav(score):
    frame_count = round(seconds(score) * RATE)
    dry_l = array("f", [0]) * frame_count
    dry_r = array("f", [0]) * frame_count
    unit = sec_unit(score)
    banks = {}
    for voice in score["voices"]:
        gain = voice["gain"] * PATCH_SCALE[voice["patch"]]
        if gain == 0:
            continue
        pan_angle = (voice["pan"] + 1) * math.pi / 4
        ml, mr = math.cos(pan_angle) * gain, math.sin(pan_angle) * gain
        for at, length, pitch, strength, _ in voice["notes"]:
            pos = round(at * unit * RATE)
            hold = max(1, round(length * unit * RATE))
            key = (voice["patch"], pitch, hold, strength // 24)
            samples = banks.get(key)
            if samples is None:
                samples = synth(*key[:3], key[3] / 5)
                if len(banks) < 64:
                    banks[key] = samples
            vel = (strength / 127) ** 1.38
            a, b = ml * vel, mr * vel
            max_len = min(len(samples), frame_count - pos)
            for j in range(max_len):
                sample = samples[j]
                dry_l[pos + j] += a * sample
                dry_r[pos + j] += b * sample
    a0, b0, c0 = (round(RATE * delay) for delay in (.031, .047, .073))
    mix = array("f", [0]) * (2 * frame_count)
    peak = power = 0.0
    for j in range(frame_count):
        left, right = dry_l[j], dry_r[j]
        if j >= a0:
            left += dry_r[j - a0] * .095
        if j >= b0:
            right += dry_l[j - b0] * .103
        if j >= c0:
            left += dry_l[j - c0] * .045
            right += dry_r[j - c0] * .042
        mix[2*j], mix[2*j + 1] = left, right
        peak = max(peak, abs(left), abs(right))
        power += left * left + right * right
    rms = math.sqrt(power / (2 * frame_count))
    scale = min(.83 / max(peak, 1e-12), .14 / max(rms, 1e-12), 2.15)
    pcm = array("h", (round(v * scale * 32767) for v in mix))
    if sys.byteorder != "little":
        pcm.byteswap()
    buf = io.BytesIO()
    with wave.open(buf, "wb") as stream:
        stream.setparams((2, 2, RATE, frame_count, "NONE", "not compressed"))
        stream.writeframes(pcm.tobytes())
    return buf.getvalue()


@functools.lru_cache(maxsize=2)
def cached_wav(key):
    return wav(json.loads(key))


def ffmpeg_binary():
    for fname in ("ffmpeg.exe", "ffmpeg") if os.name == "nt" else ("ffmpeg",):
        if (ROOT / fname).is_file():
            return str(ROOT / fname)
    return shutil.which("ffmpeg")


@functools.lru_cache(maxsize=4)
def inspect_ffmpeg(path):
    if not path:
        return (False, "导出 MP4 需要 FFmpeg。请把 ffmpeg.exe 放到启动文件旁，或把其目录加到 PATH，再点击导出。MIDI 和试听不受影响。")
    try:
        result = subprocess.run([path, "-hide_banner", "-encoders"], capture_output=True, timeout=10, check=False,
                                creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    except (OSError, subprocess.TimeoutExpired):
        return (False, "系统找到了 FFmpeg，但无法启动。请检查 ffmpeg.exe 能否正常运行。")
    text = result.stdout.decode("utf-8", "replace")
    if result.returncode != 0 or not re.search(r"\blibx264\b", text) or not re.search(r"\baac\b", text):
        return (False, "当前 FFmpeg 缺少 libx264 或 AAC 编码器，不能导出兼容的 MP4；MIDI 和试听仍可用。")
    return (True, "就绪，可导出 H.264/AAC MP4。")


def mp4(score, wave_bytes):
    from titlecard import card
    path = ffmpeg_binary()
    ok, detail = inspect_ffmpeg(path)
    if not ok:
        raise ScoreError(detail)
    with tempfile.TemporaryDirectory(prefix="redhood_export_") as folder:
        base = Path(folder)
        (base / "mix.wav").write_bytes(wave_bytes)
        units = sec_unit(score)
        entries = ["ffconcat version 1.0"]
        for i, section in enumerate(score["sections"]):
            name = f"card_{i+1}.png"
            (base / name).write_bytes(card(score, i))
            span = (section["end"] - section["start"]) * units
            if i == len(score["sections"]) - 1:
                span += TAIL
            entries.extend([f"file '{name}'", f"duration {span:.8f}"])
        entries.append(f"file '{name}'")
        (base / "scenes.ffconcat").write_text("\n".join(entries) + "\n", encoding="ascii")
        full = seconds(score)
        score_secs = score["totalUnits"] * units
        graph = (f"[0:v]fps=25[main];[main][2:v]overlay="
                 f"x='76+809*min(t/{score_secs:.8f},1)':y=474:shortest=1[outv]")
        cmd = [path, "-nostdin", "-hide_banner", "-loglevel", "error", "-y",
               "-f", "concat", "-safe", "1", "-i", "scenes.ffconcat", "-i", "mix.wav",
               "-f", "lavfi", "-i", "color=c=0xff886b:s=4x18:r=25",
               "-filter_complex", graph, "-map", "[outv]", "-map", "1:a:0",
               "-t", f"{full:.8f}", "-c:v", "libx264", "-preset", "veryfast", "-crf", "21",
               "-threads", "2", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k",
               "-movflags", "+faststart", "-metadata", f"title={score['title']}",
               "-metadata", f"comment={score['subtitle']}", "music.mp4"]
        try:
            result = subprocess.run(cmd, cwd=folder, capture_output=True, timeout=150, check=False,
                                    creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        except subprocess.TimeoutExpired as exc:
            raise ScoreError("MP4 编码超时。缩短乐谱或关闭其他占用性能的程序后再试。") from exc
        except OSError as exc:
            raise ScoreError(f"FFmpeg 无法启动：{exc.strerror or '未知错误'}。") from exc
        if result.returncode != 0:
            err = result.stderr.decode("utf-8", "replace").strip()
            raise ScoreError("FFmpeg 导出失败：" + err[-700:])
        return (base / "music.mp4").read_bytes()


class Handler(BaseHTTPRequestHandler):
    def server_identity(self):
        return f"127.0.0.1:{self.server.server_port}"

    def log_message(self, *unused):
        # Keep the launcher quiet; errors from the app are shown in its status bar.
        pass

    def reply(self, status, kind, data, download=None):
        self.send_response(status)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Cross-Origin-Resource-Policy", "same-origin")
        self.send_header("Content-Security-Policy", "default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; "
                         "media-src 'self' blob:; connect-src 'self'; img-src 'self' data: blob:; "
                         "object-src 'none'; base-uri 'none'; frame-ancestors 'none'")
        if download:
            self.send_header("Content-Disposition", f'attachment; filename="{download}"')
        self.end_headers()
        try:
            self.wfile.write(data)
        except (BrokenPipeError, ConnectionResetError):
            pass

    def json(self, payload, status=200):
        self.reply(status, "application/json; charset=utf-8", json.dumps(payload, ensure_ascii=False).encode())

    def allowed(self, post=False):
        origin = f"http://{self.server_identity()}"
        if self.headers.get("Host") != self.server_identity() or (post and
                (self.headers.get("Origin") not in (None, origin) or
                 self.headers.get("Sec-Fetch-Site") not in (None, "same-origin", "none"))):
            self.json({"error": "请使用启动器打开这个本机应用。"}, 403)
            return False
        return True

    def do_GET(self):
        if not self.allowed():
            return
        route = urlsplit(self.path).path
        if route == "/api/score":
            self.json(default_score())
        elif route == "/api/info":
            ok, detail = inspect_ffmpeg(ffmpeg_binary())
            self.json({"mp4": ok, "mp4Detail": detail})
        else:
            assets = {"/": ("index.html", "text/html; charset=utf-8"),
                      "/style.css": ("style.css", "text/css; charset=utf-8"),
                      "/app.js": ("app.js", "text/javascript; charset=utf-8")}
            if route in assets:
                name, content_type = assets[route]
                self.reply(200, content_type, (ROOT / "web" / name).read_bytes())
            elif route == "/favicon.ico":
                self.reply(204, "image/x-icon", b"")
            else:
                self.json({"error": "没有这个页面。"}, 404)

    def do_POST(self):
        if not self.allowed(True):
            return
        route = urlsplit(self.path).path
        if route not in ("/api/validate", "/api/wav", "/api/mid", "/api/mp4"):
            self.json({"error": "没有这个操作。"}, 404)
            return
        if self.headers.get_content_type() != "application/json":
            self.json({"error": "请提交 JSON 乐谱。"}, 415)
            return
        try:
            count = int(self.headers.get("Content-Length", "0"))
            if not 1 <= count <= MAX_BYTES:
                self.json({"error": "乐谱文件太大或为空。"}, 413)
                return
            score = validate(json.loads(self.rfile.read(count).decode("utf-8-sig")))
            if route == "/api/validate":
                self.json(score)
            elif route == "/api/mid":
                self.reply(200, "audio/midi", midi(score), "red-hood.mid")
            else:
                if not BUSY.acquire(blocking=False):
                    self.json({"error": "工具还在处理上一份渲染，请稍候再试。"}, 429)
                    return
                try:
                    if route == "/api/mp4":
                        ok, detail = inspect_ffmpeg(ffmpeg_binary())
                        if not ok:
                            raise ScoreError(detail)
                    key = json.dumps(score, ensure_ascii=False, sort_keys=True)
                    audio = cached_wav(key)
                    if route == "/api/wav":
                        self.reply(200, "audio/wav", audio)
                    else:
                        self.reply(200, "video/mp4", mp4(score, audio), "red-hood.mp4")
                finally:
                    BUSY.release()
        except json.JSONDecodeError as exc:
            self.json({"error": f"JSON 格式有误（第 {exc.lineno} 行，第 {exc.colno} 列）。"}, 400)
        except UnicodeError:
            self.json({"error": "乐谱需要用 UTF-8 文本编码。"}, 400)
        except (ScoreError, ValueError) as exc:
            self.json({"error": str(exc)}, 400)
        except (OSError, MemoryError, RecursionError):
            self.json({"error": "本机暂未完成处理。请检查磁盘空间或试用较短的乐谱。"}, 500)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--no-browser", action="store_true", help="start without opening a browser")
    parser.add_argument("--port", type=int, default=0, help="default: choose a free loopback port")
    args = parser.parse_args()
    with ThreadingHTTPServer(("127.0.0.1", args.port), Handler) as server:
        url = f"http://127.0.0.1:{server.server_port}/"
        print(f"小红帽 · 本机音乐室：{url}", flush=True)
        print("请保持此窗口打开。完成后按 Ctrl+C 或关闭本窗口。", flush=True)
        if not args.no_browser:
            threading.Timer(.20, lambda: webbrowser.open(url)).start()
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
