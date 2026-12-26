"""Build real CC0-sourced scene interaction SFX for Whiteflower Valley.

Generates surface-specific footsteps, landings, sword-on-stone clang, sword-on-wood chop,
sword-on-iron lantern ring, and cut-flora / brush sounds into:
  godot_project/valley/sfx/*.wav

All source recordings come from existing CC0 assets in sfx_library_raw/.
Run with Blender's bundled Python (which includes numpy) or any Python 3 + numpy:
  D:\\Install\\blender\\5.2\\python\\bin\\python.exe tools/build_scene_sfx.py
"""
from __future__ import annotations

import math
import pathlib
import subprocess
import tempfile
import wave
import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[1]
RAW = ROOT / "sfx_library_raw"
OUT_DIR = ROOT / "godot_project" / "valley" / "sfx"
PREVIEW_PATH = (
    pathlib.Path(
        r"C:\Users\11257\.gemini\antigravity\brain\4eb24760-a5f9-4096-9852-93ffdda4f5a8\scratch"
    )
    / "scene_sfx_audition.wav"
)
SR = 44100

_CACHE: dict[pathlib.Path, np.ndarray] = {}


def load_mono(rel_path: str) -> np.ndarray:
    path = RAW / rel_path
    if path in _CACHE:
        return _CACHE[path].copy()
    if not path.exists():
        raise FileNotFoundError(f"Missing raw SFX: {path}")
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        tmp = pathlib.Path(tf.name)
    try:
        subprocess.run(
            [
                "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
                "-i", str(path), "-ac", "1", "-ar", str(SR),
                "-c:a", "pcm_s16le", str(tmp),
            ],
            check=True,
        )
        with wave.open(str(tmp), "rb") as wf:
            raw = wf.readframes(wf.getnframes())
        data = np.frombuffer(raw, dtype=np.int16).astype(np.float64) / 32768.0
    finally:
        if tmp.exists():
            tmp.unlink()
    _CACHE[path] = data
    return data.copy()


def save_wav(path: pathlib.Path, audio: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    clipped = np.clip(audio, -0.985, 0.985)
    pcm = np.round(clipped * 32767.0).astype(np.int16)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def trim_onset(x: np.ndarray, threshold: float = 0.02, pre_ms: float = 2.0) -> np.ndarray:
    peak = float(np.max(np.abs(x))) if x.size else 0.0
    if peak < 1e-6:
        return x
    idx = np.flatnonzero(np.abs(x) >= peak * threshold)
    if idx.size == 0:
        return x
    start = max(0, int(idx[0]) - int(SR * pre_ms * 0.001))
    return x[start:]


def resample_speed(x: np.ndarray, speed: float) -> np.ndarray:
    if x.size < 2 or abs(speed - 1.0) < 1e-4:
        return x
    n_out = max(2, int(round(x.size / speed)))
    xp = np.linspace(0.0, 1.0, x.size)
    xq = np.linspace(0.0, 1.0, n_out)
    return np.interp(xq, xp, x)


def fft_filter(x: np.ndarray, hp_hz: float = 0.0, lp_hz: float = 0.0, slope: float = 2.0) -> np.ndarray:
    if x.size < 8:
        return x
    n = 1 << (x.size - 1).bit_length()
    spec = np.fft.rfft(x, n=n)
    freqs = np.fft.rfftfreq(n, d=1.0 / SR)
    gain = np.ones_like(freqs)
    if hp_hz > 1.0:
        f_safe = np.maximum(freqs, 1e-3)
        gain *= 1.0 / np.sqrt(1.0 + (hp_hz / f_safe) ** (2.0 * slope))
    if lp_hz > 1.0:
        gain *= 1.0 / np.sqrt(1.0 + (freqs / lp_hz) ** (2.0 * slope))
    return np.fft.irfft(spec * gain, n=n)[: x.size]


def fft_bell(x: np.ndarray, center_hz: float, q: float, gain_db: float) -> np.ndarray:
    if x.size < 8 or abs(gain_db) < 0.05:
        return x
    n = 1 << (x.size - 1).bit_length()
    spec = np.fft.rfft(x, n=n)
    freqs = np.fft.rfftfreq(n, d=1.0 / SR)
    bw = max(10.0, center_hz / max(q, 0.2))
    bump = np.exp(-0.5 * ((freqs - center_hz) / (bw * 0.5)) ** 2)
    mult = 10.0 ** ((gain_db * bump) / 20.0)
    return np.fft.irfft(spec * mult, n=n)[: x.size]


def crop_fade(x: np.ndarray, dur_s: float, attack_ms: float = 2.0, release_ms: float = 28.0) -> np.ndarray:
    n = max(16, int(round(dur_s * SR)))
    out = np.zeros(n, dtype=np.float64)
    k = min(n, x.size)
    out[:k] = x[:k]
    a_n = min(n // 2, max(1, int(round(attack_ms * 0.001 * SR))))
    r_n = min(n // 2, max(1, int(round(release_ms * 0.001 * SR))))
    out[:a_n] *= np.linspace(0.0, 1.0, a_n)
    out[-r_n:] *= np.linspace(1.0, 0.0, r_n) ** 1.4
    return out


def mix_layers(dur_s: float, layers: list[tuple[np.ndarray, float, float]]) -> np.ndarray:
    """layers: list of (signal, offset_ms, linear_gain)."""
    n = max(16, int(round(dur_s * SR)))
    out = np.zeros(n, dtype=np.float64)
    for sig, off_ms, gain in layers:
        s0 = max(0, int(round(off_ms * 0.001 * SR)))
        if s0 >= n or sig.size == 0:
            continue
        k = min(sig.size, n - s0)
        out[s0 : s0 + k] += sig[:k] * gain
    return out


def normalize_rms(x: np.ndarray, target_dbfs: float, peak_cap_dbfs: float = -2.0) -> np.ndarray:
    # Compute active RMS over samples above 5% of peak so tails don't distort loudness.
    peak = float(np.max(np.abs(x))) if x.size else 0.0
    if peak < 1e-6:
        return x
    active = x[np.abs(x) >= peak * 0.05]
    rms = float(np.sqrt(np.mean(active * active))) if active.size else float(np.sqrt(np.mean(x * x)))
    target_lin = 10.0 ** (target_dbfs / 20.0)
    y = x * (target_lin / max(rms, 1e-6))
    cap = 10.0 ** (peak_cap_dbfs / 20.0)
    yp = float(np.max(np.abs(y)))
    if yp > cap:
        y = np.tanh((y / yp) * 1.18) * (cap / math.tanh(1.18))
    return y


def synth_spark_crackle(dur_s: float, seed: int, f_lo: float = 2800.0, f_hi: float = 6800.0) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n = int(round(dur_s * SR))
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    env = np.exp(-t * 36.0) * (1.0 - np.exp(-t * 600.0))
    # Add 4 tiny micro-sparks
    sparks = np.zeros(n)
    for k in range(4):
        idx = int(rng.uniform(0.004, min(dur_s * 0.65, 0.075)) * SR)
        m = min(int(0.012 * SR), n - idx)
        if m > 4:
            tt = np.arange(m) / SR
            sparks[idx : idx + m] += rng.standard_normal(m) * np.exp(-tt * 280.0) * rng.uniform(0.4, 0.9)
    sig = fft_filter(noise * env * 0.45 + sparks, hp_hz=f_lo, lp_hz=f_hi, slope=2.0)
    return sig


def build_all() -> dict[str, np.ndarray]:
    built: dict[str, np.ndarray] = {}

    # Load core CC0 sources once
    sand_l1 = trim_onset(load_mono("oga_fantozzi_footsteps/Fantozzi-footsteps/flac/Fantozzi-SandL1.flac"))
    sand_r1 = trim_onset(load_mono("oga_fantozzi_footsteps/Fantozzi-footsteps/flac/Fantozzi-SandR1.flac"))
    sand_l2 = trim_onset(load_mono("oga_fantozzi_footsteps/Fantozzi-footsteps/flac/Fantozzi-SandL2.flac"))
    sand_r2 = trim_onset(load_mono("oga_fantozzi_footsteps/Fantozzi-footsteps/flac/Fantozzi-SandR2.flac"))
    sand_l3 = trim_onset(load_mono("oga_fantozzi_footsteps/Fantozzi-footsteps/flac/Fantozzi-SandL3.flac"))
    sand_r3 = trim_onset(load_mono("oga_fantozzi_footsteps/Fantozzi-footsteps/flac/Fantozzi-SandR3.flac"))

    stone_l1 = trim_onset(load_mono("oga_fantozzi_footsteps/Fantozzi-footsteps/flac/Fantozzi-StoneL1.flac"))
    stone_r1 = trim_onset(load_mono("oga_fantozzi_footsteps/Fantozzi-footsteps/flac/Fantozzi-StoneR1.flac"))
    stone_l2 = trim_onset(load_mono("oga_fantozzi_footsteps/Fantozzi-footsteps/flac/Fantozzi-StoneL2.flac"))
    stone_r3 = trim_onset(load_mono("oga_fantozzi_footsteps/Fantozzi-footsteps/flac/Fantozzi-StoneR3.flac"))

    rustle_a = trim_onset(load_mono("bed_recordings/fabric rustle-0.mp3"))
    rustle_b = trim_onset(load_mono("bed_recordings/cloth-8.mp3"))
    wood_step_raw = trim_onset(load_mono("bed_recordings/footstep wood-5.mp3"))
    wood_small = trim_onset(load_mono("oga_rpg_sound_pack/RPG Sound Pack/inventory/wood-small.wav"))
    wood_creak = trim_onset(load_mono("bed_recordings/door creak-2.mp3"))

    imp_stone = trim_onset(load_mono("oga_impact/qubodupImpact/qubodupImpactStone.flac"))
    imp_wood = trim_onset(load_mono("oga_impact/qubodupImpact/qubodupImpactWood.flac"))
    imp_metal = trim_onset(load_mono("oga_impact/qubodupImpact/qubodupImpactMetal.flac"))

    w_imp_1 = trim_onset(load_mono("oga_35_cracks_hits/wood_impact/impactwood01.mp3.flac"))
    w_imp_4 = trim_onset(load_mono("oga_35_cracks_hits/wood_impact/impactwood04.mp3.flac"))
    w_imp_8 = trim_onset(load_mono("oga_35_cracks_hits/wood_impact/impactwood08.mp3.flac"))
    w_imp_14 = trim_onset(load_mono("oga_35_cracks_hits/wood_impact/impactwood14.mp3.flac"))
    w_crk_2 = trim_onset(load_mono("oga_35_cracks_hits/wood_impact/crack02.mp3.flac"))
    w_crk_5 = trim_onset(load_mono("oga_35_cracks_hits/wood_impact/crack05.mp3.flac"))
    w_crk_8 = trim_onset(load_mono("oga_35_cracks_hits/wood_impact/crack08.mp3.flac"))

    clash_1 = trim_onset(load_mono("oga_20_sword_sfx/sword_clash.1.ogg"))
    clash_4 = trim_onset(load_mono("oga_20_sword_sfx/sword_clash.4.ogg"))
    clash_7 = trim_onset(load_mono("oga_20_sword_sfx/sword_clash.7.ogg"))
    clash_9 = trim_onset(load_mono("oga_20_sword_sfx/sword_clash.9.ogg"))
    metal_ring = trim_onset(load_mono("oga_rpg_sound_pack/RPG Sound Pack/inventory/metal-ringing.wav"))
    metal_s1 = trim_onset(load_mono("oga_rpg_sound_pack/RPG Sound Pack/inventory/metal-small1.wav"))
    metal_s2 = trim_onset(load_mono("oga_rpg_sound_pack/RPG Sound Pack/inventory/metal-small2.wav"))

    swish_2 = trim_onset(load_mono("oga_swishes_sound_pack/swishes/swish-2.wav"))
    swish_4 = trim_onset(load_mono("oga_swishes_sound_pack/swishes/swish-4.wav"))
    swish_7 = trim_onset(load_mono("oga_swishes_sound_pack/swishes/swish-7.wav"))

    # ------------------------------------------------------------------
    # 1. FOOTSTEPS (Grass, Earth, Stone, Wood) — 3 variants each (warm, slightly deeper pitch & gentle volume)
    # ------------------------------------------------------------------
    # Grass: soft soil pad + delicate botanical brush
    for idx, (sand_s, rust_off, sp) in enumerate([(sand_l1, 0.06, 0.89), (sand_r1, 0.14, 0.84), (sand_l2, 0.22, 0.92)]):
        pad = crop_fade(fft_filter(resample_speed(sand_s, sp), hp_hz=72.0, lp_hz=1250.0), 0.125, 3.0, 46.0)
        r_slice = rustle_a[int(rust_off * SR) :] if rustle_a.size > int((rust_off + 0.09) * SR) else rustle_a
        brush = crop_fade(fft_filter(resample_speed(r_slice, 0.88), hp_hz=1750.0, lp_hz=5200.0), 0.10, 4.0, 42.0)
        mix = mix_layers(0.14, [(pad, 0.0, 0.90), (brush, 6.0, 0.36)])
        built[f"step_grass_{idx}"] = normalize_rms(mix, -22.5, -6.5)

    # Earth: slightly firmer damp woodland soil/gravel crunch, warm low-mid body
    for idx, (sand_s, sp) in enumerate([(sand_r2, 0.84), (sand_l3, 0.89), (sand_r3, 0.81)]):
        body = crop_fade(fft_filter(resample_speed(sand_s, sp), hp_hz=60.0, lp_hz=2100.0), 0.135, 2.0, 44.0)
        body = fft_bell(body, 230.0, 1.4, 3.2)
        built[f"step_earth_{idx}"] = normalize_rms(body, -21.5, -6.0)

    # Stone: grounded weathered granite heel (lower pitch, softened sharp click)
    for idx, (st_s, sp) in enumerate([(stone_l1, 0.87), (stone_r1, 0.83), (stone_l2, 0.90)]):
        body = crop_fade(fft_filter(resample_speed(st_s, sp), hp_hz=95.0, lp_hz=4200.0), 0.115, 1.5, 34.0)
        body = fft_bell(body, 1750.0, 1.8, 1.8)
        built[f"step_stone_{idx}"] = normalize_rms(body, -20.5, -5.5)

    # Wood: warm hollow oak branch / timber step (lower resonant knock)
    wood_bases = [
        (wood_step_raw, 0.90, w_imp_14, 1.08),
        (wood_step_raw[int(0.02 * SR) :] if wood_step_raw.size > int(0.16 * SR) else wood_step_raw, 0.83, wood_small, 0.72),
        (wood_step_raw, 0.95, w_imp_4, 1.15),
    ]
    for idx, (ws, sp1, tok, sp2) in enumerate(wood_bases):
        thud = crop_fade(fft_filter(resample_speed(ws, sp1), hp_hz=62.0, lp_hz=1380.0), 0.14, 2.0, 48.0)
        knock = crop_fade(fft_filter(resample_speed(tok, sp2), hp_hz=135.0, lp_hz=1950.0), 0.095, 1.5, 38.0)
        mix = mix_layers(0.15, [(thud, 0.0, 0.76), (knock, 2.0, 0.62)])
        mix = fft_bell(mix, 280.0, 1.5, 4.0)
        built[f"step_wood_{idx}"] = normalize_rms(mix, -20.5, -5.5)

    # ------------------------------------------------------------------
    # 2. LANDINGS (Grass, Earth, Stone, Wood)
    # ------------------------------------------------------------------
    # Grass landing: cushioned low thud + wide leafy swish
    g_thud = crop_fade(fft_filter(resample_speed(sand_r3, 0.78), hp_hz=55.0, lp_hz=1100.0), 0.21, 2.0, 65.0)
    g_leaf = crop_fade(fft_filter(rustle_b, hp_hz=1800.0, lp_hz=6200.0), 0.19, 6.0, 72.0)
    built["land_grass"] = normalize_rms(mix_layers(0.22, [(g_thud, 0.0, 1.0), (g_leaf, 8.0, 0.48)]), -14.5, -2.5)

    # Earth landing: dense damp dirt impact + grit scatter
    e_thud = crop_fade(fft_filter(resample_speed(sand_l3, 0.74), hp_hz=50.0, lp_hz=2200.0), 0.21, 2.0, 60.0)
    e_grit = crop_fade(fft_filter(sand_r2, hp_hz=900.0, lp_hz=4200.0), 0.16, 4.0, 55.0)
    built["land_earth"] = normalize_rms(mix_layers(0.22, [(e_thud, 0.0, 1.0), (e_grit, 10.0, 0.45)]), -14.0, -2.5)

    # Stone landing: crisp granite stomp + pebbles
    s_thud = crop_fade(fft_filter(resample_speed(imp_stone, 0.92), hp_hz=70.0, lp_hz=4600.0), 0.20, 1.5, 55.0)
    s_step = crop_fade(fft_filter(stone_r3, hp_hz=180.0, lp_hz=5200.0), 0.14, 1.5, 42.0)
    built["land_stone"] = normalize_rms(mix_layers(0.21, [(s_thud, 0.0, 0.75), (s_step, 4.0, 0.85)]), -13.5, -2.0)

    # Wood landing: heavy oak deck/limb thump + faint organic branch creak
    w_thud = crop_fade(fft_filter(resample_speed(w_imp_4, 0.78), hp_hz=60.0, lp_hz=1500.0), 0.23, 2.0, 72.0)
    w_crk_slice = wood_creak[int(0.08 * SR) :] if wood_creak.size > int(0.25 * SR) else wood_creak
    w_cr = crop_fade(fft_filter(w_crk_slice, hp_hz=320.0, lp_hz=2200.0), 0.15, 18.0, 58.0)
    w_mix = mix_layers(0.24, [(w_thud, 0.0, 1.0), (crop_fade(wood_step_raw, 0.15, 2.0, 45.0), 4.0, 0.55), (w_cr, 22.0, 0.22)])
    w_mix = fft_bell(w_mix, 260.0, 1.4, 3.5)
    built["land_wood"] = normalize_rms(w_mix, -13.5, -2.0)

    # ------------------------------------------------------------------
    # 3. SWORD × STONE (Restrained Hollow-Knight Clang & Granite Scrape)
    # ------------------------------------------------------------------
    stone_clashes = [(clash_1, 1.08, 1.04), (clash_4, 1.15, 0.96), (clash_7, 1.02, 1.10)]
    for idx, (cl, sp_cl, sp_st) in enumerate(stone_clashes):
        # Hard mineral crack & granite grit
        mineral = crop_fade(fft_filter(resample_speed(imp_stone, sp_st), hp_hz=140.0, lp_hz=5600.0), 0.145, 1.0, 48.0)
        mineral = fft_bell(mineral, 1350.0, 1.4, 4.5)
        grit = crop_fade(fft_filter(stone_r3, hp_hz=450.0, lp_hz=5800.0), 0.11, 1.0, 40.0)
        # Controlled cold-steel deflection (shorter 155ms tail so iron lantern remains uniquely bell-like)
        steel = crop_fade(fft_filter(resample_speed(cl, sp_cl), hp_hz=1350.0, lp_hz=6200.0), 0.155, 1.0, 74.0)
        steel = fft_bell(steel, 2750.0, 2.2, 2.0)
        # Crisp spark grit
        sparks = synth_spark_crackle(0.12, seed=500 + idx)
        mix = mix_layers(0.185, [(mineral, 0.0, 0.96), (grit, 2.0, 0.52), (steel, 1.5, 0.58), (sparks, 1.0, 0.28)])
        built[f"hit_stone_{idx}"] = normalize_rms(mix, -12.4, -1.8)

    # ------------------------------------------------------------------
    # 4. SWORD × WOOD (Warm, Dry, Fibrous Timber Chop & Bark Splinter)
    # ------------------------------------------------------------------
    wood_sets = [
        (w_imp_1, w_crk_2, 1.02, 1.05),
        (w_imp_4, w_crk_5, 0.94, 0.98),
        (w_imp_8, w_crk_8, 1.08, 1.02),
    ]
    for idx, (wi, wc, sp_i, sp_c) in enumerate(wood_sets):
        # Deep solid oak bite (zero metallic ring!)
        bite = crop_fade(fft_filter(resample_speed(wi, sp_i), hp_hz=65.0, lp_hz=2600.0), 0.19, 1.0, 62.0)
        body = crop_fade(fft_filter(resample_speed(imp_wood, sp_i * 0.96), hp_hz=80.0, lp_hz=1850.0), 0.17, 1.5, 58.0)
        # Dry bark/fiber splinter crack
        splinter = crop_fade(fft_filter(resample_speed(wc, sp_c), hp_hz=520.0, lp_hz=4400.0), 0.11, 1.0, 42.0)
        mix = mix_layers(0.21, [(bite, 0.0, 0.92), (body, 2.0, 0.52), (splinter, 3.0, 0.56)])
        mix = fft_bell(mix, 310.0, 1.3, 4.5)
        mix = fft_bell(mix, 3200.0, 1.5, -3.5)
        built[f"hit_wood_{idx}"] = normalize_rms(mix, -12.2, -1.8)

    # ------------------------------------------------------------------
    # 5. SWORD × IRON (Old Post Bridge Hanging Lantern / Wrought Iron)
    # ------------------------------------------------------------------
    iron_sets = [(clash_9, metal_s1, 1.00), (clash_4, metal_s2, 1.08)]
    for idx, (cl, ms, sp) in enumerate(iron_sets):
        hit = crop_fade(fft_filter(resample_speed(imp_metal, sp), hp_hz=220.0, lp_hz=6800.0), 0.24, 1.0, 80.0)
        ring = crop_fade(fft_filter(resample_speed(metal_ring, sp * 0.95), hp_hz=720.0, lp_hz=6200.0), 0.36, 2.0, 140.0)
        clink = crop_fade(fft_filter(resample_speed(ms, sp * 1.12), hp_hz=900.0, lp_hz=6800.0), 0.22, 1.0, 80.0)
        bite = crop_fade(fft_filter(resample_speed(cl, sp * 1.05), hp_hz=850.0, lp_hz=5800.0), 0.18, 1.0, 65.0)
        mix = mix_layers(0.38, [(hit, 0.0, 0.65), (bite, 0.0, 0.58), (clink, 4.0, 0.52), (ring, 6.0, 0.44)])
        built[f"hit_iron_{idx}"] = normalize_rms(mix, -11.8, -1.8)

    # ------------------------------------------------------------------
    # 6. FLORA CUT (Hollow Knight Greenpath-style crisp grass/flower snip)
    # ------------------------------------------------------------------
    flora_sets = [(swish_2, 0.04, 1.85), (swish_4, 0.12, 1.95), (swish_7, 0.20, 1.78)]
    for idx, (sw, r_off, sp) in enumerate(flora_sets):
        snip = crop_fade(fft_filter(resample_speed(sw, sp), hp_hz=1900.0, lp_hz=6800.0), 0.075, 1.0, 32.0)
        snip = fft_bell(snip, 3200.0, 1.5, 3.5)
        r_slice = rustle_a[int(r_off * SR) :] if rustle_a.size > int((r_off + 0.10) * SR) else rustle_a
        leaves = crop_fade(fft_filter(r_slice, hp_hz=2300.0, lp_hz=7200.0), 0.095, 2.0, 44.0)
        mix = mix_layers(0.11, [(snip, 0.0, 0.82), (leaves, 5.0, 0.56)])
        built[f"cut_flora_{idx}"] = normalize_rms(mix, -17.5, -4.0)

    # Soft botanical brush when running through dense flowers/ferns
    brush_s = crop_fade(fft_filter(rustle_b, hp_hz=1500.0, lp_hz=5600.0), 0.11, 8.0, 46.0)
    built["brush_flora"] = normalize_rms(brush_s, -22.5, -6.0)

    return built


def main() -> None:
    built = build_all()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    audition_chunks: list[np.ndarray] = []
    gap = np.zeros(int(0.28 * SR), dtype=np.float64)
    big_gap = np.zeros(int(0.55 * SR), dtype=np.float64)

    order = [
        "step_grass_0", "step_grass_1", "step_grass_2", "land_grass",
        "step_earth_0", "step_earth_1", "step_earth_2", "land_earth",
        "step_stone_0", "step_stone_1", "step_stone_2", "land_stone",
        "step_wood_0", "step_wood_1", "step_wood_2", "land_wood",
        "hit_stone_0", "hit_stone_1", "hit_stone_2",
        "hit_wood_0", "hit_wood_1", "hit_wood_2",
        "hit_iron_0", "hit_iron_1",
        "cut_flora_0", "cut_flora_1", "cut_flora_2", "brush_flora",
    ]
    for name in order:
        sig = built[name]
        save_wav(OUT_DIR / f"{name}.wav", sig)
        peak_db = 20.0 * math.log10(max(float(np.max(np.abs(sig))), 1e-6))
        rms_db = 20.0 * math.log10(max(float(np.sqrt(np.mean(sig * sig))), 1e-6))
        print(f"  {name:16s}  dur={sig.size / SR * 1000:5.1f}ms  rms={rms_db:6.1f} dBFS  peak={peak_db:5.1f} dBFS")
        audition_chunks.append(sig)
        audition_chunks.append(big_gap if name.startswith("land_") or name.endswith("_2") or name == "hit_iron_1" else gap)

    save_wav(PREVIEW_PATH, np.concatenate(audition_chunks))
    print(f"Built {len(order)} WAV files in {OUT_DIR} and audition track {PREVIEW_PATH}")


if __name__ == "__main__":
    main()
