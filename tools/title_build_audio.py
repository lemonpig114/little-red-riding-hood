"""Build Little Red title screen music and authentic CC0 foley assets.

All audio comes strictly from real CC0 field recordings and the selected v6 theme WAV.
Zero synthetic beeps, zero procedural white-noise sweeps, zero mouth-blowing recordings.

Outputs (godot_project/title/audio/):
  - little_red_theme.ogg     Full untouched v6 Little Red theme (150.41s, Vorbis q=9, loopable)
  - title_room_air.wav       Seamless 12s quiet indoor room tone loop (CC0 744447)
  - title_lighter_ignite.wav 0.45s crisp flint lighter strike + warm flame catch (CC0 787500)
  - title_candle_snuff.wav   Original 0.28s candle puff
  - title_ui_move.wav        0.11s subtle soft paper brush (CC0 63514)
  - title_ui_confirm.wav     0.18s subtle damped wood-table touch (CC0 551921)
  - title_ui_cancel.wav      0.13s lighter softer paper-wood back cue (CC0 63514)

Also writes docs/music/title_audio_sources.md with full attribution, license, and DSP notes.
"""
from __future__ import annotations

import subprocess
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
RAW_TITLE = ROOT / "sfx_library_raw" / "title_recordings"
RAW_BED = ROOT / "sfx_library_raw" / "bed_recordings"
THEME_SRC = ROOT / "exports" / "dawn" / "music" / "full_v6" / "Little Red.wav"
OUT_DIR = ROOT / "godot_project" / "title" / "audio"
DOC_OUT = ROOT / "docs" / "music" / "title_audio_sources.md"
SR = 44100


def load_audio_mono(path: Path) -> np.ndarray:
    """Decode any audio file via ffmpeg to clean float32 mono at 44100 Hz."""
    tmp = OUT_DIR / f"_tmp_{path.stem}.wav"
    subprocess.run(
        ["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", str(path), "-ac", "1", "-ar", str(SR), "-c:a", "pcm_s16le", str(tmp)],
        check=True,
    )
    data, _ = sf.read(tmp, dtype="float32")
    tmp.unlink(missing_ok=True)
    return data


def butter_filter(x: np.ndarray, kind: str, cutoff: float, order: int = 2) -> np.ndarray:
    """Zero-phase smooth Butterworth magnitude filter in pure numpy FFT (no scipy dependency)."""
    n = len(x)
    spec = np.fft.rfft(x.astype(np.float64))
    freqs = np.fft.rfftfreq(n, d=1.0 / SR)
    freqs_safe = np.maximum(freqs, 1e-6)
    if kind == "lowpass":
        mag = 1.0 / np.sqrt(1.0 + (freqs_safe / cutoff) ** (2 * order))
    else:
        mag = 1.0 / np.sqrt(1.0 + (cutoff / freqs_safe) ** (2 * order))
        mag[0] = 0.0
    return np.fft.irfft(spec * mag, n=n).astype(np.float32)


def smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / max(edge1 - edge0, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def save_wav(path: Path, samples: np.ndarray, peak_db: float = -3.0) -> tuple[float, float]:
    peak = float(np.max(np.abs(samples)))
    if peak > 1e-7:
        target = 10.0 ** (peak_db / 20.0)
        samples = samples * (target / peak)
    samples = np.clip(samples, -0.99, 0.99).astype(np.float32)
    sf.write(path, samples, SR, subtype="PCM_16")
    dur = len(samples) / float(SR)
    rms_db = 20.0 * np.log10(float(np.sqrt(np.mean(samples ** 2))) + 1e-9)
    print(f"  wrote {path.name}: {dur:.3f}s, rms={rms_db:.1f} dBFS, peak={peak_db:.1f} dBFS")
    return dur, rms_db


def build_theme() -> None:
    if not THEME_SRC.exists():
        raise FileNotFoundError(f"Missing theme source: {THEME_SRC}")
    dst = OUT_DIR / "little_red_theme.ogg"
    # Preserve the ENTIRE v6 Little Red track untouched (exact full length + natural reverb tail).
    subprocess.run(
        [
            "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
            "-i", str(THEME_SRC),
            "-c:a", "libvorbis", "-q:a", "9",
            str(dst),
        ],
        check=True,
    )
    print(f"  encoded {dst.name} ({dst.stat().st_size} bytes) directly from Little Red.wav (untouched full 150.41s)")


def build_room_air() -> None:
    # Soft Room Tone (Freesound 744447, callmethefoo, CC0) — super clean quiet indoor air
    x = load_audio_mono(RAW_BED / "room tone-3.mp3")
    # Take clean middle segment (8.0s .. 22.0s) and crossfade 2s overlap into seamless 12.0s loop
    seg = x[int(8.0 * SR):int(22.0 * SR)]
    seg = butter_filter(seg, "highpass", 42.0, order=2)
    seg = butter_filter(seg, "lowpass", 4800.0, order=2)
    loop_len = int(12.0 * SR)
    xf = int(2.0 * SR)
    w = np.linspace(0.0, 1.0, xf, dtype=np.float32)
    w_in = np.sin(w * np.pi * 0.5)
    w_out = np.cos(w * np.pi * 0.5)
    loop = seg[:loop_len].copy()
    loop[:xf] = seg[:xf] * w_in + seg[loop_len:loop_len + xf] * w_out
    save_wav(OUT_DIR / "title_room_air.wav", loop, peak_db=-12.0)


def build_lighter_ignite() -> None:
    # Lighter Ignite/Release (Freesound 787500, RealSquink, CC0 1.0)
    # Trim strictly to the single flint strike + flame catch (0.195s..0.645s), removing the trailing release click at 0.80s!
    x = load_audio_mono(RAW_TITLE / "lighter_ignite_787500.mp3")
    s0 = int(0.195 * SR)
    s1 = int(0.645 * SR)
    seg = x[s0:s1].copy()
    seg = butter_filter(seg, "highpass", 120.0, order=2)
    seg = butter_filter(seg, "lowpass", 10500.0, order=2)
    t = np.arange(len(seg), dtype=np.float32) / float(SR)
    # Clean 6ms onset fade & smooth natural decay tail
    seg *= smoothstep(0.0, 0.006, t) * (1.0 - smoothstep(0.30, 0.445, t)) ** 1.35
    save_wav(OUT_DIR / "title_lighter_ignite.wav", seg, peak_db=-2.5)


def build_ui_sfx() -> None:
    # 1. Menu Move: tiny delicate soft paper brush from paper5.wav (Freesound 63514, florian_reinke, CC0)
    paper = load_audio_mono(RAW_TITLE / "paper_63514.mp3")
    # Locate the soft initial paper touch onset
    abs_p = np.abs(paper)
    pk_idx = int(np.argmax(abs_p))
    start = max(0, pk_idx - int(0.018 * SR))
    n_move = int(0.115 * SR)
    move = paper[start:start + n_move].copy()
    if len(move) < n_move:
        move = np.pad(move, (0, n_move - len(move)))
    move = butter_filter(move, "highpass", 220.0, order=2)
    move = butter_filter(move, "lowpass", 3400.0, order=2)
    t_m = np.arange(n_move, dtype=np.float32) / float(SR)
    move *= smoothstep(0.0, 0.012, t_m) * (1.0 - smoothstep(0.035, 0.112, t_m)) ** 1.5
    save_wav(OUT_DIR / "title_ui_move.wav", move, peak_db=-7.0)

    # 2. Menu Confirm: warm damped wooden table touch (Freesound 551921, Joao_Janz, CC0)
    wood = load_audio_mono(RAW_TITLE / "wood_soft_551921.mp3")
    w_pk = int(np.argmax(np.abs(wood)))
    w_start = max(0, w_pk - int(0.012 * SR))
    n_conf = int(0.19 * SR)
    conf = wood[w_start:w_start + n_conf].copy()
    if len(conf) < n_conf:
        conf = np.pad(conf, (0, n_conf - len(conf)))
    conf = butter_filter(conf, "highpass", 85.0, order=2)
    conf = butter_filter(conf, "lowpass", 2600.0, order=2)
    t_c = np.arange(n_conf, dtype=np.float32) / float(SR)
    conf *= smoothstep(0.0, 0.008, t_c) * (1.0 - smoothstep(0.08, 0.185, t_c)) ** 1.4
    save_wav(OUT_DIR / "title_ui_confirm.wav", conf, peak_db=-5.0)

    # 3. Menu Cancel/Back: softer slightly lower-pitched paper touch
    n_back = int(0.125 * SR)
    idx_slow = np.linspace(0, min(len(move) - 1, n_move - 1), n_back)
    back = np.interp(idx_slow, np.arange(len(move)), move).astype(np.float32)
    back = butter_filter(back, "lowpass", 2400.0, order=2)
    t_b = np.arange(n_back, dtype=np.float32) / float(SR)
    back *= 1.0 - smoothstep(0.05, 0.12, t_b)
    save_wav(OUT_DIR / "title_ui_cancel.wav", back, peak_db=-8.5)


def write_docs() -> None:
    doc = """# 主界面音乐与真实拟音素材清单

本页记录 `godot_project/title/audio/` 全部音频的原始来源、授权协议与处理方式。所有拟音均采用 Creative Commons 0 (CC0 1.0) 真实录音，经耳机与扬声器听感检核，未使用电子哔声、程序白噪声扫频、廉价合成风声或人嘴吹气录音。

重建脚本：`py tools/title_build_audio.py`

| 游戏资源 | 用途与触发点 | 原始素材与作者 | 授权 | 处理说明 |
|---|---|---|---|---|
| `title/audio/little_red_theme.ogg` | 标题主题曲（完整循环，保留尾韵后平顺回开头；开场点火后轻柔起奏，确认进游戏时以原音量延续至黑屏加载结束，场景就绪后约 1.5 秒渐隐） | 项目选定第六稿 `exports/dawn/music/full_v6/Little Red.wav`（详见 `docs/music/README.md`） | 项目内部音源与授权同 `docs/music/README.md` | 完整 150.41 秒无裁剪转码 Vorbis `-q:a 9`，保留原曲前段安静微悲、后段命运感与完整收尾余韵 |
| `title/audio/title_room_air.wav` | 待机室内轻微空气底噪（极克制循环，烛火待机保持几乎无声，无壁炉噼啪） | [Soft Room Tone](https://freesound.org/people/callmethefoo/sounds/744447/) by `callmethefoo`（本地缓存 `sfx_library_raw/bed_recordings/room tone-3.mp3`） | CC0 1.0 | 节选 8–22 秒干净段，42 Hz 高通 + 4.8 kHz 低通，2 秒等功率正余弦交叉淡化制作为 12 秒无缝循环 |
| `title/audio/title_lighter_ignite.wav` | 启动黑屏后的打火机擦火与引燃声（对齐 0.36 秒火星迸出与 0.46 秒烛火自燃） | [Lighter Ignite/Release](https://freesound.org/people/RealSquink/sounds/787500/) by `RealSquink`（本地缓存 `sfx_library_raw/title_recordings/lighter_ignite_787500.mp3`） | CC0 1.0 | 精准截取 0.195–0.645 秒单次擦火与引燃段（切除尾端 0.80 秒松手按键声），120 Hz–10.5 kHz 清理底噪，总长 0.45 秒 |
| `title/audio/title_candle_snuff.wav` | 烛火熄灭时的短气声（约 1.38 秒触发） | Freesound 653911，尾韵混入 528944，见 `sfx_library_raw/title_recordings/manifest.json` | CC0 1.0 | 复用原版 0.28 秒混音，无独立树冠阵风 |
| `title/audio/title_ui_move.wav` | 菜单焦点移动（轻触纸面感，带节流防叠音） | [paper5.wav](https://freesound.org/people/florian_reinke/sounds/63514/) by `florian_reinke`（本地缓存 `sfx_library_raw/title_recordings/paper_63514.mp3`） | CC0 1.0 | 截取起音轻触段 0.115 秒，220 Hz–3.4 kHz 柔化包络，游戏内低音量播放 |
| `title/audio/title_ui_confirm.wav` | 菜单确认（轻触木桌钝响） | [Tiny_Soft_Lay_Down_Wood_Table_12.wav](https://freesound.org/people/Joao_Janz/sounds/551921/) by `Joao_Janz`（本地缓存 `sfx_library_raw/title_recordings/wood_soft_551921.mp3`） | CC0 1.0 | 截取轻放触桌 0.19 秒，85 Hz–2.6 kHz 暖化修尾 |
| `title/audio/title_ui_cancel.wav` | 菜单返回/取消（更轻更暗的纸页轻落） | [paper5.wav](https://freesound.org/people/florian_reinke/sounds/63514/) by `florian_reinke` | CC0 1.0 | 基于轻纸触音略降速（0.92×）并 2.4 kHz 低通柔化，总长 0.125 秒 |

## 废弃候选记录

- `Alfaia Hit` 黑场大鼓（Freesound 509528）：已按转场修订彻底移除，保留原录音库。
- `Candle flame flickers, blown out` (Freesound 826338)：含明显人嘴吹气感，已排除。
- `04_Extinguishing of candle.wav` (Freesound 499020)：含沾水滋啦声，不符合穿堂风自然熄灭，已排除。
- `Match Striking and Extinguishing (1).wav` (Freesound 385174)：熄灭前带人嘴吹气音，已排除。
- `Air Puff` (Freesound 817695)：爆破感过强，已排除。
"""
    DOC_OUT.write_text(doc, encoding="utf-8")
    print(f"Wrote {DOC_OUT}")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    print("Building Little Red title audio...")
    build_theme()
    build_room_air()
    build_lighter_ignite()
    (OUT_DIR / "title_candle_snuff.wav").write_bytes((RAW_TITLE / "title_candle_snuff.wav").read_bytes())
    build_ui_sfx()
    write_docs()
    print("All title audio built successfully.")


if __name__ == "__main__":
    main()
