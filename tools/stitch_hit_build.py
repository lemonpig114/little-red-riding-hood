"""Build Little Red Old Post Bridge Stitch Rabbit sword-hit SFX (V4 Reference-Calibrated Dense Texture).

Directly calibrated against isolated reference hits/slashes exported in exports/stitch_hit_v4/ref_extract/:
  - Real Hollow Knight hits (Ref_HK_Hit_1 @ 571 Hz, Ref_HK_Hit_4 @ 656 Hz):
      0-20ms crisp dense organic contact -> 20-50ms warm continuous solid 80-320 Hz body -> 50-100ms clean living release
  - Real Ender Lilies sword slashes (Ref_EL_Slash_4 @ 877 Hz):
      plush 160-640 Hz dark velvety sweeping blade weight + restrained dark silver-air sheen

Fixes V3's too-high centroid (~2000 Hz) and over-scooped 320-640 Hz hollow gap:
  - Lowers spectral centroid by >1 full octave (~580-720 Hz light, ~440-540 Hz heavy)
  - Restores continuous physical material density (80-640 Hz) without hollow wood resonance
  - Controls heavy sub-bass (40-80 Hz ~14-24%) so charged slash feels muscular and richly textured, never muddy

Styles supported via --style:
  - hk_dense (default): Hollow Knight-calibrated lower-pitched, dense, textured soft-tissue impact
  - el_slash:           Ender Lilies-inspired dark velvety sweeping blade-cut fused with grounded solid impact

Outputs (when --deploy is passed, writes to godot_project/valley/stitch/):
  - soft_cut.wav     Light hit variant 1 (slash_1 / dash_thrust / combo A)
  - soft_cut_b.wav   Light hit variant 2 (natural consecutive-slash variation)
  - deep_cut.wav     Heavy charged-slash cut (deeper muscular weight, thick textured cleave, clean tail)
"""
from __future__ import annotations

import argparse
import pathlib
import subprocess
import tempfile
import numpy as np
import soundfile as sf

ROOT = pathlib.Path(__file__).resolve().parents[1]
RAW = ROOT / 'sfx_library_raw' / 'stitch_hit_recordings'
OGA_MEAT = ROOT / 'sfx_library_raw' / 'oga_impact' / 'qubodupImpact'
OGA_MELEE = ROOT / 'sfx_library_raw' / 'oga_3_melee_sounds' / 'melee sounds'
OGA_SWISH = ROOT / 'sfx_library_raw' / 'oga_swishes-sound-pack' / 'swishes'
PREVIEW_DIR = ROOT / 'exports' / 'stitch_hit_final'
V4_DIR = ROOT / 'exports' / 'stitch_hit_v4'
REF_DIR = V4_DIR / 'ref_extract'
V3_DIR = ROOT / 'exports' / 'stitch_hit_v3'
GAME_STITCH_DIR = ROOT / 'godot_project' / 'valley' / 'stitch'
LEGACY_DIR = ROOT / 'exports' / 'stitch_hit_legacy'
SR = 44100

_CACHE: dict[pathlib.Path, np.ndarray] = {}


def load_mono(path: pathlib.Path) -> np.ndarray:
    if path in _CACHE:
        return _CACHE[path]
    with tempfile.NamedTemporaryFile(suffix='.wav', delete=False) as tf:
        tmp = pathlib.Path(tf.name)
    try:
        subprocess.run(
            [
                'ffmpeg', '-y', '-hide_banner', '-loglevel', 'error',
                '-i', str(path), '-ac', '1', '-ar', str(SR), '-c:a', 'pcm_s16le', str(tmp),
            ],
            check=True,
        )
        y, _ = sf.read(tmp, dtype='float32')
        y = y - float(np.mean(y))
        _CACHE[path] = y
        return y
    finally:
        tmp.unlink(missing_ok=True)


def resample_rate(x: np.ndarray, rate: float) -> np.ndarray:
    if abs(rate - 1.0) < 1e-4:
        return x.copy()
    n_out = max(16, int(round(len(x) / rate)))
    idx = np.linspace(0.0, len(x) - 1, n_out, dtype=np.float64)
    return np.interp(idx, np.arange(len(x), dtype=np.float64), x).astype(np.float32)


def active_rms(x: np.ndarray) -> float:
    pk = float(np.max(np.abs(x))) + 1e-9
    mask = np.abs(x) > pk * 0.045
    if np.any(mask):
        return float(np.sqrt(np.mean(x[mask] ** 2)))
    return float(np.sqrt(np.mean(x ** 2)))


def norm_act(x: np.ndarray, ref_rms: float = 0.22) -> np.ndarray:
    r = active_rms(x)
    return (x * (ref_rms / max(r, 1e-9))).astype(np.float32)


def clip_path(
    path: pathlib.Path,
    start_s: float,
    end_s: float,
    rate: float = 1.0,
    fade_in_ms: float = 0.4,
    fade_out_ms: float = 24.0,
) -> np.ndarray:
    y = load_mono(path)
    s0 = max(0, int(round(start_s * SR)))
    s1 = min(len(y), int(round(end_s * SR)))
    seg = y[s0:s1].copy()
    if len(seg) < 32:
        raise ValueError(f'Segment too short for {path.name} [{start_s}, {end_s}]')
    seg = seg - float(np.mean(seg))
    seg = resample_rate(seg, rate)
    n = len(seg)
    fi = min(n // 3, max(1, int(round(fade_in_ms * 0.001 * SR))))
    fo = min(n // 2, max(1, int(round(fade_out_ms * 0.001 * SR))))
    seg[:fi] *= np.sin(np.linspace(0.0, 1.0, fi, dtype=np.float32) * np.pi * 0.5)
    seg[-fo:] *= np.maximum(np.cos(np.linspace(0.0, 1.0, fo, dtype=np.float32) * np.pi * 0.5), 0.0) ** 1.4
    pk = float(np.max(np.abs(seg)))
    if pk > 1e-7:
        seg = seg / pk
    return seg


def fft_eq(
    x: np.ndarray,
    hp: float | None = None,
    lp: float | None = None,
    hp_order: int = 2,
    lp_order: int = 2,
    bells: list[tuple[float, float, float]] | None = None,
) -> np.ndarray:
    n = len(x)
    nfft = 1 << int(np.ceil(np.log2(max(n * 2, 2048))))
    spec = np.fft.rfft(x.astype(np.float64), n=nfft)
    freqs = np.fft.rfftfreq(nfft, d=1.0 / SR)
    f_safe = np.maximum(freqs, 1e-3)
    mag = np.ones_like(freqs, dtype=np.float64)
    if hp is not None and hp > 0:
        mag *= 1.0 / np.sqrt(1.0 + (hp / f_safe) ** (2 * hp_order))
        mag[0] = 0.0
    if lp is not None and lp > 0:
        mag *= 1.0 / np.sqrt(1.0 + (f_safe / lp) ** (2 * lp_order))
    if bells:
        for f0, q, gain_db in bells:
            bw_oct = 1.0 / max(q, 0.25)
            dist = np.log2(f_safe / f0) / (bw_oct * 0.65)
            mag *= 10.0 ** ((gain_db * np.exp(-0.5 * dist * dist)) / 20.0)
    return np.fft.irfft(spec * mag, n=nfft)[:n].astype(np.float32)


def shape_env(x: np.ndarray, tau_ms: float, floor: float = 0.0) -> np.ndarray:
    t = np.arange(len(x), dtype=np.float64) / SR
    env = floor + (1.0 - floor) * np.exp(-t / (tau_ms * 0.001))
    return (x * env).astype(np.float32)


def elastic_body(
    f_start: float,
    f_end: float,
    pitch_tau_ms: float,
    amp_tau_ms: float,
    dur_s: float = 0.14,
    warm_drive: float = 1.45,
) -> np.ndarray:
    n = int(round(dur_s * SR))
    t = np.arange(n, dtype=np.float64) / SR
    f_t = f_end + (f_start - f_end) * np.exp(-t / (pitch_tau_ms * 0.001))
    phase = 2.0 * np.pi * np.cumsum(f_t) / SR
    atk = 1.0 - np.exp(-t / 0.0009)
    env = atk * np.exp(-t / (amp_tau_ms * 0.001))
    sig = np.sin(phase) * env
    sig = np.tanh((sig + 0.12 * sig * sig) * warm_drive) / np.tanh(warm_drive)
    sig -= float(np.mean(sig))
    fo = min(n // 3, int(0.024 * SR))
    sig[-fo:] *= np.linspace(1.0, 0.0, fo)
    return norm_act(sig.astype(np.float32))


def micro_room(
    x: np.ndarray,
    wet_db: float = -13.8,
    decay_ms: float = 56.0,
    lp_hz: float = 3100.0,
    seed: int = 17,
) -> np.ndarray:
    rng = np.random.default_rng(seed)
    ir_len = int(round((decay_ms * 3.0) * 0.001 * SR))
    t = np.arange(ir_len, dtype=np.float64) / SR
    ir = np.zeros(ir_len, dtype=np.float64)
    for k, ms in enumerate([6.5, 11.4, 17.2, 24.5, 33.0, 44.0, 56.0]):
        idx = int(round(ms * 0.001 * SR))
        if idx < ir_len:
            ir[idx] += (0.70 ** k) * (1.0 if k % 2 == 0 else -0.88)
    diff = rng.standard_normal(ir_len) * np.exp(-t / (decay_ms * 0.001)) * 0.24
    diff[: int(0.005 * SR)] = 0.0
    ir += diff
    ir = fft_eq(ir.astype(np.float32), hp=180, lp=lp_hz, lp_order=2)
    ir /= np.sqrt(np.sum(ir.astype(np.float64) ** 2)) + 1e-9
    wet = np.convolve(x.astype(np.float64), ir.astype(np.float64))[: len(x)]
    return (x + wet.astype(np.float32) * (10.0 ** (wet_db / 20.0))).astype(np.float32)


def mix_layers(layers: list[tuple[float, float, np.ndarray]], total_s: float, tail_fade_ms: float = 38.0) -> np.ndarray:
    n = int(round(total_s * SR))
    buf = np.zeros(n, dtype=np.float64)
    for offset_ms, gain_db, audio in layers:
        i0 = int(round(offset_ms * 0.001 * SR))
        gain = 10.0 ** (gain_db / 20.0)
        if i0 >= n:
            continue
        end = min(n, i0 + len(audio))
        buf[i0:end] += audio[: end - i0].astype(np.float64) * gain
    out = buf.astype(np.float32)
    fo = min(n // 2, int(round(tail_fade_ms * 0.001 * SR)))
    if fo > 1:
        t = np.linspace(0.0, 1.0, fo, dtype=np.float32)
        out[-fo:] *= np.maximum(np.cos(t * np.pi * 0.5), 0.0) ** 1.5
    out -= float(np.mean(out))
    fi = min(n // 8, max(1, int(round(0.0005 * SR))))
    if fi > 1:
        out[:fi] *= np.linspace(0.0, 1.0, fi, dtype=np.float32)
    return out


def master_sfx(
    x: np.ndarray,
    target_rms_db: float = -12.6,
    ceiling_db: float = -1.5,
    sat_drive: float = 1.28,
) -> np.ndarray:
    target_rms = 10.0 ** (target_rms_db / 20.0)
    ceil = 10.0 ** (ceiling_db / 20.0)
    y = x * (target_rms / max(active_rms(x), 1e-9))
    if sat_drive > 1.0:
        y = np.tanh(y * sat_drive) / np.tanh(sat_drive)
    for _ in range(3):
        y = y * (target_rms / max(active_rms(y), 1e-9))
        pk = float(np.max(np.abs(y))) + 1e-9
        if pk > ceil:
            y = np.tanh(y / ceil) * ceil
    pk = float(np.max(np.abs(y))) + 1e-9
    if pk > ceil:
        y = y * (ceil / pk)
    return y.astype(np.float32)


def stats(name: str, y: np.ndarray) -> str:
    dur = len(y) / SR
    pk_db = 20.0 * np.log10(float(np.max(np.abs(y))) + 1e-9)
    rms_act = 20.0 * np.log10(active_rms(y) + 1e-9)
    y64 = y.astype(np.float64)
    nfft = 1 << int(np.ceil(np.log2(max(len(y64), 4096))))
    sp = np.abs(np.fft.rfft(y64 * np.hanning(len(y64)), n=nfft)) ** 2
    fr = np.fft.rfftfreq(nfft, 1.0 / SR)
    tot = float(np.sum(sp) + 1e-12)
    cent = float(np.sum(fr * sp) / tot)
    b = lambda lo, hi: float(np.sum(sp[(fr >= lo) & (fr < hi)]) / tot) * 100.0
    return (
        f'{name:20s} | dur={dur:.3f}s | pk={pk_db:5.1f}dB | actRMS={rms_act:5.1f}dB | cent={cent:4.0f}Hz | '
        f'40-80:{b(40,80):4.1f}% 80-160:{b(80,160):4.1f}% 160-320:{b(160,320):4.1f}% '
        f'320-640:{b(320,640):4.1f}% 640-2.5k:{b(640,2560):4.1f}% 2.5-10k:{b(2560,10240):4.1f}%'
    )


# Strictly verified CC0 1.0 / Public Domain sources
P_ANIMAL = OGA_MELEE / 'animal melee sound.wav'
P_MELEE = OGA_MELEE / 'melee sound.wav'
P_QMEAT1 = OGA_MEAT / 'qubodupImpactMeat01.flac'
P_QMEAT2 = OGA_MEAT / 'qubodupImpactMeat02.flac'
P_SOFTHIT = RAW / 'soft_hit_wav_653910.mp3'
P_BODYHIT = RAW / 'body_hit_wav_276600.mp3'
P_BOXING = RAW / 'punch_boxing_03_wav_348242.mp3'
P_PHARD = RAW / 'punch_hard_1_524950.mp3'
P_HSLAM = RAW / 'heavy_slam_impact_879268.mp3'
P_POUND = RAW / 'pound_of_flesh_1_522091.mp3'
P_ARMBLK = RAW / 'blocking_arm_with_hand_321810.mp3'
P_SLASH2 = RAW / 'slash2_ogg_574820.mp3'
P_HITSW3 = RAW / 'hit_impact_sword_3_547042.mp3'
P_CLOTH = RAW / 'ripping_a_cloth_757519.mp3'
P_SWISH7 = OGA_SWISH / 'swish-7.wav'
P_SWISH9 = OGA_SWISH / 'swish-9.wav'
P_SWISH1 = OGA_SWISH / 'swish-1.wav'


def build_hk_dense() -> dict[str, np.ndarray]:
    """Primary style (hk_dense): Hollow Knight-calibrated deep, solid bass-forward soft-tissue impact.
    Low-end (55-165 Hz) firmly leads and covers the subtle moist flesh texture (no splashy/watery tail)."""

    # --- Light 1: Deep solid bass weight covering a crisp, subtly moist organic bite ---
    l1_body_a = norm_act(fft_eq(
        clip_path(P_ANIMAL, 0.074, 0.245, rate=0.92, fade_in_ms=2.0, fade_out_ms=34.0),
        hp=62, lp=580, lp_order=2, bells=[(118, 1.0, +3.0), (220, 1.0, +0.5)],
    ))
    l1_body_b = norm_act(fft_eq(
        clip_path(P_BODYHIT, 0.219, 0.390, rate=0.88, fade_in_ms=2.0, fade_out_ms=34.0),
        hp=48, lp=360, lp_order=2, bells=[(95, 1.0, +3.2)],
    ))
    l1_sub_punch = norm_act(fft_eq(
        clip_path(P_PHARD, 0.024, 0.205, rate=0.96, fade_in_ms=1.8, fade_out_ms=36.0),
        hp=46, lp=185, lp_order=3, bells=[(86, 1.0, +2.5)],
    ))
    l1_el = elastic_body(178, 76, pitch_tau_ms=24.0, amp_tau_ms=38.0, dur_s=0.145, warm_drive=1.48)
    # Tamed organic moist bite (short 15ms decay & -3dB tucked under bass -> organic flesh without watery splash!)
    l1_tex_pound = norm_act(shape_env(
        fft_eq(
            clip_path(P_POUND, 0.036, 0.160, rate=0.88, fade_in_ms=0.2, fade_out_ms=22.0),
            hp=320, lp=6400, lp_order=2, bells=[(540, 2.8, -2.2), (1550, 0.9, +1.8), (4000, 1.0, +0.8)],
        ),
        tau_ms=15.0, floor=0.04,
    ))
    # Clean dry-taut leather/body impact texture (gives crisp tactile substance with ZERO water sound!)
    l1_tex_box = norm_act(shape_env(
        fft_eq(
            clip_path(P_BOXING, 0.006, 0.145, rate=0.90, fade_in_ms=0.2, fade_out_ms=24.0),
            hp=220, lp=4800, lp_order=2, bells=[(380, 1.0, +2.0), (1150, 1.0, +2.2)],
        ),
        tau_ms=22.0, floor=0.06,
    ))
    l1_snap = norm_act(shape_env(
        fft_eq(
            clip_path(P_SLASH2, 0.091, 0.210, rate=0.92, fade_in_ms=0.2, fade_out_ms=22.0),
            hp=1150, lp=7800, lp_order=2, bells=[(2300, 1.0, +1.5), (5600, 1.0, +1.2)],
        ),
        tau_ms=14.0, floor=0.03,
    ))
    # Subtle dark fiber release instead of splashy meat tail
    l1_tail = norm_act(fft_eq(
        clip_path(P_CLOTH, 0.042, 0.175, rate=0.88, fade_in_ms=8.0, fade_out_ms=34.0),
        hp=950, lp=5200, lp_order=2, bells=[(2100, 1.0, +1.0)],
    ))

    l1 = mix_layers(
        [
            (4.5, -0.6, l1_body_a),
            (3.5, -2.6, l1_body_b),
            (3.0, -5.4, l1_sub_punch),
            (3.0, -4.8, l1_el),
            (0.0, -2.6, l1_tex_pound),
            (0.0, +0.4, l1_tex_box),
            (0.0, -1.6, l1_snap),
            (32.0, -11.0, l1_tail),
        ],
        total_s=0.215,
        tail_fade_ms=38.0,
    )
    l1 = micro_room(l1, wet_db=-14.0, decay_ms=54.0, lp_hz=2800.0, seed=1001)
    l1 = fft_eq(l1, hp=44, lp=8600, bells=[(92, 1.0, +1.2), (145, 1.0, +1.0), (530, 3.0, -1.5)])

    # --- Light 2: Sibling deep bass-forward HK hit (tamed QMEAT2 moisture, boosted 65-160 Hz solid weight!) ---
    l2_body_a = norm_act(fft_eq(
        clip_path(P_MELEE, 0.088, 0.260, rate=0.96, fade_in_ms=2.0, fade_out_ms=34.0),
        hp=62, lp=600, lp_order=2, bells=[(125, 1.0, +3.0), (235, 1.0, +0.6)],
    ))
    l2_body_b = norm_act(fft_eq(
        clip_path(P_SOFTHIT, 0.008, 0.175, rate=0.88, fade_in_ms=2.0, fade_out_ms=32.0),
        hp=48, lp=360, lp_order=2, bells=[(100, 1.0, +3.2)],
    ))
    l2_sub_punch = norm_act(fft_eq(
        clip_path(P_PHARD, 0.024, 0.205, rate=1.02, fade_in_ms=1.8, fade_out_ms=36.0),
        hp=48, lp=195, lp_order=3, bells=[(92, 1.0, +2.5)],
    ))
    l2_el = elastic_body(188, 82, pitch_tau_ms=23.0, amp_tau_ms=36.0, dur_s=0.145, warm_drive=1.48)
    # Tightened moist meat bite tucked cleanly under bass (still feels organic, never watery!)
    l2_tex_meat = norm_act(shape_env(
        fft_eq(
            clip_path(P_QMEAT2, 0.002, 0.140, rate=0.92, fade_in_ms=0.2, fade_out_ms=22.0),
            hp=360, lp=6200, lp_order=2, bells=[(540, 2.8, -2.2), (1650, 0.9, +2.0), (4200, 1.0, +0.8)],
        ),
        tau_ms=15.0, floor=0.04,
    ))
    l2_tex_arm = norm_act(shape_env(
        fft_eq(
            clip_path(P_ARMBLK, 0.097, 0.215, rate=0.88, fade_in_ms=0.2, fade_out_ms=24.0),
            hp=240, lp=4800, lp_order=2, bells=[(380, 1.0, +2.0), (1350, 1.0, +2.2)],
        ),
        tau_ms=22.0, floor=0.06,
    ))
    l2_snap = norm_act(shape_env(
        fft_eq(
            clip_path(P_SLASH2, 0.091, 0.210, rate=0.98, fade_in_ms=0.2, fade_out_ms=22.0),
            hp=1200, lp=8000, lp_order=2, bells=[(2450, 1.0, +1.5), (5800, 1.0, +1.2)],
        ),
        tau_ms=14.0, floor=0.03,
    ))
    l2_tail = norm_act(fft_eq(
        clip_path(P_CLOTH, 0.042, 0.175, rate=0.94, fade_in_ms=8.0, fade_out_ms=34.0),
        hp=1000, lp=5400, lp_order=2, bells=[(2250, 1.0, +1.0)],
    ))

    l2 = mix_layers(
        [
            (4.5, -0.6, l2_body_a),
            (3.5, -2.6, l2_body_b),
            (3.0, -5.6, l2_sub_punch),
            (3.0, -4.8, l2_el),
            (0.0, -2.8, l2_tex_meat),
            (0.0, +0.4, l2_tex_arm),
            (0.0, -1.4, l2_snap),
            (32.0, -11.0, l2_tail),
        ],
        total_s=0.215,
        tail_fade_ms=38.0,
    )
    l2 = micro_room(l2, wet_db=-14.0, decay_ms=54.0, lp_hz=2800.0, seed=1002)
    l2 = fft_eq(l2, hp=44, lp=8600, bells=[(98, 1.0, +1.2), (152, 1.0, +1.0), (530, 3.0, -1.5)])

    # --- Heavy: Deep, chesty, bass-commanding charged cleave covering the subtle organic moist bite ---
    h_slam = norm_act(fft_eq(
        clip_path(P_HSLAM, 0.011, 0.295, rate=0.96, fade_in_ms=2.0, fade_out_ms=54.0),
        hp=44, lp=220, lp_order=2, bells=[(74, 1.0, +1.5), (130, 1.0, +1.5)],
    ))
    h_punch = norm_act(fft_eq(
        clip_path(P_PHARD, 0.024, 0.295, rate=0.88, fade_in_ms=2.0, fade_out_ms=54.0),
        hp=65, lp=640, lp_order=2, bells=[(118, 1.0, +2.5), (225, 1.0, +1.5)],
    ))
    h_melee = norm_act(fft_eq(
        clip_path(P_ANIMAL, 0.072, 0.285, rate=0.80, fade_in_ms=1.8, fade_out_ms=48.0),
        hp=76, lp=1080, lp_order=2, bells=[(195, 1.0, +2.0), (520, 2.5, -1.8)],
    ))
    h_el = elastic_body(154, 60, pitch_tau_ms=28.0, amp_tau_ms=56.0, dur_s=0.24, warm_drive=1.48)
    h_cleave = norm_act(shape_env(
        fft_eq(
            clip_path(P_HITSW3, 0.095, 0.350, rate=0.84, fade_in_ms=0.2, fade_out_ms=56.0),
            hp=280, lp=6800, lp_order=2, bells=[(520, 2.6, -2.0), (1650, 0.9, +2.6), (4200, 1.0, +1.5)],
        ),
        tau_ms=44.0, floor=0.12,
    ))
    # Subtly moist heavy flesh bite — shortened & pulled back so bass leads decisively
    h_flesh = norm_act(shape_env(
        fft_eq(
            clip_path(P_POUND, 0.036, 0.220, rate=0.78, fade_in_ms=0.2, fade_out_ms=42.0),
            hp=260, lp=5400, lp_order=2, bells=[(520, 2.6, -2.2), (1400, 0.9, +1.8)],
        ),
        tau_ms=24.0, floor=0.05,
    ))
    h_edge = norm_act(shape_env(
        fft_eq(
            clip_path(P_SLASH2, 0.091, 0.310, rate=0.82, fade_in_ms=0.2, fade_out_ms=52.0),
            hp=1000, lp=7600, lp_order=2, bells=[(2100, 1.0, +2.0), (5000, 1.0, +1.5)],
        ),
        tau_ms=24.0, floor=0.06,
    ))
    h_tail = norm_act(fft_eq(
        clip_path(P_CLOTH, 0.042, 0.300, rate=0.80, fade_in_ms=14.0, fade_out_ms=66.0),
        hp=750, lp=5400, lp_order=2, bells=[(1850, 1.0, +1.5)],
    ))

    hv = mix_layers(
        [
            (4.5, -5.2, h_slam),
            (4.0, +0.8, h_punch),
            (3.5, +0.6, h_melee),
            (4.0, -4.8, h_el),
            (0.0, +1.2, h_cleave),
            (0.0, -3.4, h_flesh),
            (0.0, -1.6, h_edge),
            (40.0, -8.5, h_tail),
        ],
        total_s=0.345,
        tail_fade_ms=58.0,
    )
    hv = micro_room(hv, wet_db=-13.2, decay_ms=76.0, lp_hz=2500.0, seed=1003)
    hv = fft_eq(hv, hp=44, lp=8000, bells=[(65, 1.2, -1.8), (118, 1.0, +2.2), (520, 3.0, -1.5)])

    return {
        'soft_cut': master_sfx(l1, target_rms_db=-12.6, ceiling_db=-1.5, sat_drive=1.28),
        'soft_cut_b': master_sfx(l2, target_rms_db=-12.6, ceiling_db=-1.5, sat_drive=1.28),
        'deep_cut': master_sfx(hv, target_rms_db=-12.1, ceiling_db=-1.5, sat_drive=1.26),
    }


def build_el_slash() -> dict[str, np.ndarray]:
    """Alternate style (el_slash): Ender Lilies dark velvety sweeping blade-cut fused with grounded solid impact."""

    # --- Light 1 (warmed & balanced with Light 2 around ~800-880 Hz centroid) ---
    l1_sweep = norm_act(fft_eq(
        clip_path(P_SWISH7, 0.025, 0.265, rate=0.94, fade_in_ms=0.5, fade_out_ms=42.0),
        hp=165, lp=6200, lp_order=2, bells=[(260, 0.9, +1.8), (460, 1.0, +1.8), (2700, 1.0, +0.6)],
    ))
    l1_velvet = norm_act(fft_eq(
        clip_path(P_SLASH2, 0.088, 0.295, rate=0.86, fade_in_ms=0.3, fade_out_ms=46.0),
        hp=320, lp=7400, lp_order=2, bells=[(420, 1.0, +1.5), (2100, 0.9, +1.4), (4800, 1.0, -0.8)],
    ))
    l1_body = norm_act(fft_eq(
        clip_path(P_ANIMAL, 0.074, 0.245, rate=0.95, fade_in_ms=2.5, fade_out_ms=34.0),
        hp=68, lp=600, lp_order=2, bells=[(132, 1.0, +2.2), (250, 1.0, +1.2)],
    ))
    l1_el = elastic_body(186, 86, pitch_tau_ms=22.0, amp_tau_ms=35.0, dur_s=0.14, warm_drive=1.40)
    l1_flesh = norm_act(shape_env(
        fft_eq(
            clip_path(P_POUND, 0.036, 0.180, rate=0.86, fade_in_ms=0.2, fade_out_ms=26.0),
            hp=300, lp=6000, lp_order=2, bells=[(520, 2.8, -1.8), (1650, 0.9, +1.8)],
        ),
        tau_ms=22.0, floor=0.10,
    ))
    l1 = mix_layers(
        [
            (0.0, -0.4, l1_sweep),
            (0.0, -1.4, l1_velvet),
            (6.0, +0.4, l1_body),
            (5.5, -4.2, l1_el),
            (0.0, -1.8, l1_flesh),
        ],
        total_s=0.225,
        tail_fade_ms=42.0,
    )
    l1 = micro_room(l1, wet_db=-12.4, decay_ms=66.0, lp_hz=2800.0, seed=1011)
    l1 = fft_eq(l1, hp=50, lp=8400, bells=[(130, 1.0, +1.6), (280, 1.0, +1.2), (3400, 0.85, -1.8)])

    # --- Light 2 ---
    l2_sweep = norm_act(fft_eq(
        clip_path(P_SWISH9, 0.035, 0.275, rate=1.02, fade_in_ms=0.5, fade_out_ms=42.0),
        hp=170, lp=6800, lp_order=2, bells=[(280, 0.9, +1.5), (480, 1.0, +1.5), (2900, 1.0, +1.8)],
    ))
    l2_velvet = norm_act(fft_eq(
        clip_path(P_SLASH2, 0.088, 0.295, rate=0.94, fade_in_ms=0.3, fade_out_ms=46.0),
        hp=360, lp=8400, lp_order=2, bells=[(440, 1.0, +1.2), (2400, 0.9, +2.0), (5800, 1.0, +2.0)],
    ))
    l2_body = norm_act(fft_eq(
        clip_path(P_MELEE, 0.088, 0.260, rate=0.98, fade_in_ms=2.5, fade_out_ms=34.0),
        hp=68, lp=600, lp_order=2, bells=[(138, 1.0, +2.2), (260, 1.0, +1.0)],
    ))
    l2_el = elastic_body(198, 92, pitch_tau_ms=21.0, amp_tau_ms=33.0, dur_s=0.14, warm_drive=1.40)
    l2_flesh = norm_act(shape_env(
        fft_eq(
            clip_path(P_QMEAT2, 0.002, 0.165, rate=0.92, fade_in_ms=0.2, fade_out_ms=26.0),
            hp=300, lp=6200, lp_order=2, bells=[(520, 2.8, -2.0), (1650, 0.9, +2.2)],
        ),
        tau_ms=22.0, floor=0.10,
    ))
    l2 = mix_layers(
        [
            (0.0, -0.8, l2_sweep),
            (0.0, -0.8, l2_velvet),
            (6.0, +0.2, l2_body),
            (5.5, -4.2, l2_el),
            (0.0, -1.6, l2_flesh),
        ],
        total_s=0.225,
        tail_fade_ms=42.0,
    )
    l2 = micro_room(l2, wet_db=-12.4, decay_ms=66.0, lp_hz=2900.0, seed=1012)
    l2 = fft_eq(l2, hp=50, lp=8800, bells=[(136, 1.0, +1.6), (285, 1.0, +1.0)])

    # --- Heavy: Deep gothic sweeping dark-velvet cleave ---
    h_sweep = norm_act(fft_eq(
        clip_path(P_SWISH1, 0.025, 0.360, rate=0.78, fade_in_ms=0.5, fade_out_ms=66.0),
        hp=135, lp=6000, lp_order=2, bells=[(235, 0.9, +2.0), (430, 1.0, +1.5), (2400, 1.0, +1.8)],
    ))
    h_velvet = norm_act(fft_eq(
        clip_path(P_SLASH2, 0.088, 0.365, rate=0.76, fade_in_ms=0.3, fade_out_ms=68.0),
        hp=260, lp=7400, lp_order=2, bells=[(360, 1.0, +1.6), (1950, 0.9, +2.4), (5000, 1.0, +2.0)],
    ))
    h_cleave = norm_act(shape_env(
        fft_eq(
            clip_path(P_HITSW3, 0.095, 0.350, rate=0.84, fade_in_ms=0.2, fade_out_ms=58.0),
            hp=280, lp=6800, lp_order=2, bells=[(520, 2.6, -2.0), (1750, 0.9, +2.4)],
        ),
        tau_ms=52.0, floor=0.14,
    ))
    h_slam = norm_act(fft_eq(
        clip_path(P_HSLAM, 0.011, 0.285, rate=1.02, fade_in_ms=2.5, fade_out_ms=52.0),
        hp=54, lp=220, lp_order=2, bells=[(86, 1.1, +1.0), (145, 1.0, +1.5)],
    ))
    h_punch = norm_act(fft_eq(
        clip_path(P_PHARD, 0.024, 0.295, rate=0.90, fade_in_ms=2.5, fade_out_ms=52.0),
        hp=80, lp=720, lp_order=2, bells=[(138, 1.0, +2.2), (260, 1.0, +2.0)],
    ))
    h_el = elastic_body(158, 64, pitch_tau_ms=28.0, amp_tau_ms=56.0, dur_s=0.24, warm_drive=1.42)
    hv = mix_layers(
        [
            (0.0, -0.4, h_sweep),
            (0.0, -0.2, h_velvet),
            (0.0, -0.6, h_cleave),
            (7.0, -6.0, h_slam),
            (6.0, +0.4, h_punch),
            (6.0, -5.5, h_el),
        ],
        total_s=0.355,
        tail_fade_ms=62.0,
    )
    hv = micro_room(hv, wet_db=-11.8, decay_ms=82.0, lp_hz=2700.0, seed=1013)
    hv = fft_eq(hv, hp=48, lp=8200, bells=[(65, 1.2, -3.5), (130, 1.0, +1.8), (240, 1.0, +1.6)])

    return {
        'soft_cut': master_sfx(l1, target_rms_db=-12.6, ceiling_db=-1.5, sat_drive=1.26),
        'soft_cut_b': master_sfx(l2, target_rms_db=-12.6, ceiling_db=-1.5, sat_drive=1.26),
        'deep_cut': master_sfx(hv, target_rms_db=-12.1, ceiling_db=-1.5, sat_drive=1.24),
    }


def place(buf: np.ndarray, sig: np.ndarray, t_s: float, db: float = 0.0, rate: float = 1.0) -> None:
    s = resample_rate(sig, rate)
    i0 = int(round(t_s * SR))
    if i0 < 0 or i0 >= len(buf):
        return
    end = min(len(buf), i0 + len(s))
    buf[i0:end] += s[: end - i0] * (10.0 ** (db / 20.0))


def make_standalone_audition(sfx: dict[str, np.ndarray], dest: pathlib.Path) -> None:
    dry = np.zeros(int(2.45 * SR), dtype=np.float32)
    place(dry, sfx['soft_cut'], 0.18, 0.0)
    place(dry, sfx['soft_cut_b'], 0.52, 0.0)
    place(dry, sfx['deep_cut'], 1.25, -0.5)

    ctx = np.zeros(int(5.4 * SR), dtype=np.float32)
    explore = load_mono(ROOT / 'godot_project' / 'valley' / 'music' / 'explore.wav')
    skirmish = load_mono(ROOT / 'godot_project' / 'valley' / 'music' / 'skirmish.wav')
    finch = load_mono(ROOT / 'godot_project' / 'opening' / 'finch.wav')
    whoosh_dark = fft_eq(
        load_mono(ROOT / 'godot_project' / 'assets' / 'audio' / 'candidates' / 'whoosh' / '05_swish9_long.wav'),
        lp=4200, lp_order=2,
    )
    scrape = load_mono(ROOT / 'godot_project' / 'valley' / 'stitch' / 'scrape.wav')
    stomp = load_mono(ROOT / 'godot_project' / 'valley' / 'stitch' / 'stomp.wav')

    n = len(ctx)
    m0 = int(2.5 * SR)
    ctx += explore[m0 : m0 + n] * (10.0 ** (-3.5 / 20.0))
    ctx += skirmish[m0 : m0 + n] * (10.0 ** (-3.5 / 20.0))
    ctx += np.tile(finch, int(np.ceil(n / len(finch))))[:n] * (10.0 ** (-20.0 / 20.0))
    fi = int(0.35 * SR)
    ctx[:fi] *= np.linspace(0.0, 1.0, fi, dtype=np.float32)
    ctx[-fi:] *= np.linspace(1.0, 0.0, fi, dtype=np.float32)

    place(ctx, whoosh_dark, 0.40, -4.5, 0.96)
    place(ctx, sfx['soft_cut'], 0.435, -2.2, 1.00)
    place(ctx, whoosh_dark, 0.74, -4.5, 1.01)
    place(ctx, sfx['soft_cut_b'], 0.775, -2.2, 1.01)
    place(ctx, scrape, 1.45, 0.0, 1.00)
    place(ctx, whoosh_dark, 2.15, -2.5, 0.78)
    place(ctx, sfx['deep_cut'], 2.19, -1.6, 0.99)
    place(ctx, stomp, 2.78, 0.0, 1.00)
    place(ctx, whoosh_dark, 3.60, -4.5, 0.98)
    place(ctx, sfx['soft_cut_b'], 3.635, -2.2, 0.89)

    pk = float(np.max(np.abs(ctx)))
    if pk > 0.89:
        ctx = ctx * (0.89 / pk)
    out = np.concatenate([np.clip(dry, -0.98, 0.98), np.zeros(int(0.45 * SR), dtype=np.float32), ctx])
    sf.write(dest, out, SR, subtype='PCM_16')


def build_verifications(hk_d: dict[str, np.ndarray], el_d: dict[str, np.ndarray], selected: dict[str, np.ndarray], other: dict[str, np.ndarray]) -> None:
    # 1) Direct A/B against real exported Hollow Knight & Ender Lilies references (equal RMS!)
    if (REF_DIR / 'Ref_HK_Hit_1.wav').exists() and (REF_DIR / 'Ref_EL_Slash_4.wav').exists():
        hk_ref1 = load_mono(REF_DIR / 'Ref_HK_Hit_1.wav')
        hk_ref4 = load_mono(REF_DIR / 'Ref_HK_Hit_4.wav')
        el_ref2 = load_mono(REF_DIR / 'Ref_EL_Slash_2.wav')
        el_ref4 = load_mono(REF_DIR / 'Ref_EL_Slash_4.wav')

        ab = np.zeros(int(10.8 * SR), dtype=np.float32)
        place(ab, master_sfx(hk_ref1, -12.6, -1.5, 1.0), 0.20, 0.0)
        place(ab, master_sfx(hk_ref4, -12.6, -1.5, 1.0), 0.72, 0.0)
        place(ab, hk_d['soft_cut'], 1.65, 0.0)
        place(ab, hk_d['soft_cut_b'], 1.99, 0.0)
        place(ab, hk_d['deep_cut'], 2.72, -0.5)
        place(ab, master_sfx(el_ref2, -12.6, -1.5, 1.0), 4.00, 0.0)
        place(ab, master_sfx(el_ref4, -12.6, -1.5, 1.0), 4.62, 0.0)
        place(ab, el_d['soft_cut'], 5.65, 0.0)
        place(ab, el_d['soft_cut_b'], 5.99, 0.0)
        place(ab, el_d['deep_cut'], 6.72, -0.5)
        if (V3_DIR / 'SweetHK_soft_cut.wav').exists():
            place(ab, load_mono(V3_DIR / 'SweetHK_soft_cut.wav'), 8.05, 0.0)
            place(ab, load_mono(V3_DIR / 'SweetHK_soft_cut_b.wav'), 8.39, 0.0)
            place(ab, load_mono(V3_DIR / 'SweetHK_deep_cut.wav'), 9.12, -0.5)
        sf.write(V4_DIR / 'Compare_1_Direct_vs_HK_and_EL.wav', np.clip(ab, -0.98, 0.98), SR, subtype='PCM_16')

    # 2) Dry equal-loudness blind test: Selected -> Alternate -> Legacy
    dry = np.zeros(int(7.9 * SR), dtype=np.float32)
    for st, d in [(0.25, selected), (2.80, other)]:
        place(dry, d['soft_cut'], st, 0.0)
        place(dry, d['soft_cut_b'], st + 0.34, 0.0)
        place(dry, d['deep_cut'], st + 1.08, -0.5)
    leg_l = load_mono(LEGACY_DIR / 'soft_cut.wav')
    leg_h = load_mono(LEGACY_DIR / 'deep_cut.wav')
    place(dry, master_sfx(leg_l, -12.6, -1.5, 1.0), 5.35, 0.0)
    place(dry, master_sfx(leg_l, -12.6, -1.5, 1.0), 5.69, 0.0, rate=1.02)
    place(dry, master_sfx(leg_h, -12.6, -1.5, 1.0), 6.43, 0.0)
    sf.write(PREVIEW_DIR / 'Verify_1_Dry_EqualLoudness.wav', np.clip(dry, -0.98, 0.98), SR, subtype='PCM_16')

    # 3) Real Old Post Bridge Full Combat Context Mix: Selected -> Alternate -> Legacy
    total_ctx = 15.6
    ctx = np.zeros(int(total_ctx * SR), dtype=np.float32)
    explore = load_mono(ROOT / 'godot_project' / 'valley' / 'music' / 'explore.wav')
    skirmish = load_mono(ROOT / 'godot_project' / 'valley' / 'music' / 'skirmish.wav')
    finch = load_mono(ROOT / 'godot_project' / 'opening' / 'finch.wav')
    whoosh_dark = fft_eq(
        load_mono(ROOT / 'godot_project' / 'assets' / 'audio' / 'candidates' / 'whoosh' / '05_swish9_long.wav'),
        lp=4200, lp_order=2,
    )
    scrape = load_mono(ROOT / 'godot_project' / 'valley' / 'stitch' / 'scrape.wav')
    stomp = load_mono(ROOT / 'godot_project' / 'valley' / 'stitch' / 'stomp.wav')

    n_ctx = len(ctx)
    m0 = int(2.5 * SR)
    ctx += explore[m0 : m0 + n_ctx] * (10.0 ** (-3.5 / 20.0))
    ctx += skirmish[m0 : m0 + n_ctx] * (10.0 ** (-3.5 / 20.0))
    ctx += np.tile(finch, int(np.ceil(n_ctx / len(finch))))[:n_ctx] * (10.0 ** (-20.0 / 20.0))
    fi = int(0.4 * SR)
    ctx[:fi] *= np.linspace(0.0, 1.0, fi, dtype=np.float32)
    ctx[-fi:] *= np.linspace(1.0, 0.0, fi, dtype=np.float32)
    place(ctx, whoosh_dark, 0.45, -4.5, rate=0.96)  # empty whiff

    for base, l1, l2, hv in [
        (1.10, selected['soft_cut'], selected['soft_cut_b'], selected['deep_cut']),
        (6.00, other['soft_cut'], other['soft_cut_b'], other['deep_cut']),
        (10.90, leg_l, leg_l, leg_h),
    ]:
        place(ctx, whoosh_dark, base + 0.00, -4.5, rate=0.96)
        place(ctx, l1,          base + 0.035, -2.2, rate=1.00)
        place(ctx, whoosh_dark, base + 0.34, -4.5, rate=1.01)
        place(ctx, l2,          base + 0.375, -2.2, rate=1.01)
        place(ctx, scrape,      base + 1.05, 0.0, rate=1.00)
        place(ctx, whoosh_dark, base + 1.75, -2.5, rate=0.78)
        place(ctx, hv,          base + 1.79, -1.6, rate=0.99)
        place(ctx, stomp,       base + 2.38, 0.0, rate=1.00)
        place(ctx, whoosh_dark, base + 3.20, -4.5, rate=0.98)
        place(ctx, l2,          base + 3.235, -2.2, rate=0.89)

    pk = float(np.max(np.abs(ctx)))
    if pk > 0.89:
        ctx = ctx * (0.89 / pk)
    sf.write(PREVIEW_DIR / 'Verify_2_Bridge_FullCombat.wav', ctx, SR, subtype='PCM_16')
    sf.write(V4_DIR / 'Compare_2_BridgeCtx_V4HK_vs_V4EL_vs_Legacy.wav', ctx, SR, subtype='PCM_16')

    make_standalone_audition(hk_d, V4_DIR / 'Audition_V4_HK_Dense.wav')
    make_standalone_audition(el_d, V4_DIR / 'Audition_V4_EL_Slash.wav')


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--style', choices=['hk_dense', 'el_slash'], default='hk_dense')
    parser.add_argument('--deploy', action='store_true', help='Also write final WAVs into godot_project/valley/stitch/')
    args = parser.parse_args()

    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    V4_DIR.mkdir(parents=True, exist_ok=True)

    hk_d = build_hk_dense()
    el_d = build_el_slash()
    selected = hk_d if args.style == 'hk_dense' else el_d
    other = el_d if args.style == 'hk_dense' else hk_d

    for k, wav in hk_d.items():
        sf.write(V4_DIR / f'V4_HK_{k}.wav', wav, SR, subtype='PCM_16')
    for k, wav in el_d.items():
        sf.write(V4_DIR / f'V4_EL_{k}.wav', wav, SR, subtype='PCM_16')

    for name, wav in selected.items():
        sf.write(PREVIEW_DIR / f'{name}.wav', wav, SR, subtype='PCM_16')
        print(stats(f'{args.style}:{name}', wav))
        if args.deploy:
            sf.write(GAME_STITCH_DIR / f'{name}.wav', wav, SR, subtype='PCM_16')

    for name, wav in other.items():
        print(stats(f'alt:{name}', wav))

    build_verifications(hk_d, el_d, selected, other)
    if args.deploy:
        print(f'Deployed ({args.style}) soft_cut.wav, soft_cut_b.wav, deep_cut.wav to {GAME_STITCH_DIR}')


if __name__ == '__main__':
    main()
