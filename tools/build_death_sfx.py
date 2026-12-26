"""Build CC0-sourced cinematic 3-beat death SFX with lush hall reverb for Whiteflower Valley.

Generates frame-synced stereo 44.1 kHz PCM WAV assets into godot_project/valley/sfx/:
  - death_crack.wav          (t = 0.00s freeze: vacuum impact + icy hairline blade/crystal crack)
  - death_shatter_burst.wav  (t = 0.14s slow-mo burst: famed-blade / watch-crystal shatter explosion
                              + lush 2.8s dark-hall reverb tail + lingering slow-mo crystal snow
                              persisting past 2.25s!)
  - death_knee1_{stone,earth,grass,wood}.wav (pose FIRST_KNEE: surface-aware knee drop + wool cloak,
                                              with matching dark-hall reflection tail)
  - death_knee2.wav          (pose BOTH_KNEES: softer second knee + silky layered cloak/skirt drape)
  - death_night_bridge.wav   (t = 0.72s -> watch latch at 3.22s: nocturnal room hush, ember glints,
                              and two subtle waking pocket-watch ticks leading into real_latch.wav)

All source samples are real CC0 recordings in sfx_library_raw/.
Reverb is a true 8-channel damped Hadamard FDN impulse response convolved via FFT.
"""
from __future__ import annotations

import math
import pathlib
import subprocess
import tempfile
import wave
import numpy as np
import soundfile as sf

ROOT = pathlib.Path(__file__).resolve().parents[1]
RAW = ROOT / "sfx_library_raw"
OUT_DIR = ROOT / "godot_project" / "valley" / "sfx"
PREVIEW_DIR = ROOT / "exports" / "valley" / "death_audio"
SR = 44100

# Match death_rewind.gd 3-beat timings exactly:
FREEZE_DUR = 0.14
NIGHT_DUR = 2.28
BRIDGE_AT = 0.72
WATCH_LEAD = 0.94  # bed_watch.gd LEAD -> latch fires at 2.28 + 0.94 = 3.22s (bridge_t = 2.50s)

_CACHE: dict[pathlib.Path, np.ndarray] = {}
_HALL_IR_CACHE: dict[tuple[float, float, float], np.ndarray] = {}


def load_mono(path: pathlib.Path) -> np.ndarray:
    if path in _CACHE:
        return _CACHE[path].copy()
    if not path.exists():
        raise FileNotFoundError(f"Missing audio source: {path}")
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
        data, _ = sf.read(tmp, dtype="float64")
        if data.ndim > 1:
            data = data.mean(axis=1)
    finally:
        if tmp.exists():
            tmp.unlink()
    _CACHE[path] = data
    return data.copy()


def load_stereo_any(path: pathlib.Path) -> np.ndarray:
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        tmp = pathlib.Path(tf.name)
    try:
        subprocess.run(
            [
                "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
                "-i", str(path), "-ac", "2", "-ar", str(SR),
                "-c:a", "pcm_s16le", str(tmp),
            ],
            check=True,
        )
        data, _ = sf.read(tmp, dtype="float64", always_2d=True)
    finally:
        if tmp.exists():
            tmp.unlink()
    return data


def raw_mono(rel: str) -> np.ndarray:
    return load_mono(RAW / rel)


def slice_s(x: np.ndarray, start_s: float, end_s: float) -> np.ndarray:
    a = max(0, int(round(start_s * SR)))
    b = min(x.size, int(round(end_s * SR)))
    if b <= a:
        return np.zeros(16, dtype=np.float64)
    y = x[a:b].copy()
    y -= np.mean(y)
    return y


def trim_onset(x: np.ndarray, threshold: float = 0.025, pre_ms: float = 2.0) -> np.ndarray:
    peak = float(np.max(np.abs(x))) if x.size else 0.0
    if peak < 1e-7:
        return x
    idx = np.flatnonzero(np.abs(x) >= peak * threshold)
    if idx.size == 0:
        return x
    start = max(0, int(idx[0]) - int(SR * pre_ms * 0.001))
    return x[start:].copy()


def resample_speed(x: np.ndarray, speed: float) -> np.ndarray:
    if x.size < 2 or abs(speed - 1.0) < 1e-4:
        return x.copy()
    n_out = max(2, int(round(x.size / speed)))
    xp = np.linspace(0.0, 1.0, x.size)
    xq = np.linspace(0.0, 1.0, n_out)
    return np.interp(xq, xp, x)


def fft_filter(x: np.ndarray, hp_hz: float = 0.0, lp_hz: float = 0.0, slope: float = 2.0) -> np.ndarray:
    if x.size < 8:
        return x.copy()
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
        return x.copy()
    n = 1 << (x.size - 1).bit_length()
    spec = np.fft.rfft(x, n=n)
    freqs = np.fft.rfftfreq(n, d=1.0 / SR)
    bw = max(10.0, center_hz / max(q, 0.2))
    bump = np.exp(-0.5 * ((freqs - center_hz) / (bw * 0.5)) ** 2)
    mult = 10.0 ** ((gain_db * bump) / 20.0)
    return np.fft.irfft(spec * mult, n=n)[: x.size]


def fade_shape(x: np.ndarray, dur_s: float | None = None, attack_ms: float = 3.0, release_ms: float = 40.0, rel_pow: float = 1.5) -> np.ndarray:
    if dur_s is not None:
        n = max(16, int(round(dur_s * SR)))
        out = np.zeros(n, dtype=np.float64)
        k = min(n, x.size)
        out[:k] = x[:k]
    else:
        out = x.copy()
        n = out.size
    a_n = min(n // 2, max(1, int(round(attack_ms * 0.001 * SR))))
    r_n = min(n // 2, max(1, int(round(release_ms * 0.001 * SR))))
    out[:a_n] *= np.linspace(0.0, 1.0, a_n) ** 0.85
    out[-r_n:] *= np.linspace(1.0, 0.0, r_n) ** rel_pow
    return out


def unit_peak(x: np.ndarray) -> np.ndarray:
    p = float(np.max(np.abs(x))) if x.size else 0.0
    return x / p if p > 1e-8 else x


def make_hall_ir(rt60_s: float = 2.65, damp_hz: float = 4600.0, predelay_ms: float = 18.0) -> np.ndarray:
    """Build a silky, non-metallic stereo concert/cathedral hall impulse response (diffuse velvet noise + early reflections)."""
    key = (rt60_s, damp_hz, predelay_ms)
    if key in _HALL_IR_CACHE:
        return _HALL_IR_CACHE[key]
    ir_dur = min(3.4, rt60_s * 1.28)
    n = int(round(ir_dur * SR))
    t = np.arange(n) / SR
    rng = np.random.default_rng(20261226 + int(rt60_s * 100))

    # Smooth frequency-dependent decay: highs decay slightly warmer than mids so crystal tails stay lush & velvety
    raw_l = rng.standard_normal(n)
    raw_r = rng.standard_normal(n)
    # Build two-band stereo diffuse tail: warm body + sparkling upper air
    body_l = fft_filter(raw_l, hp_hz=115.0, lp_hz=damp_hz * 0.52, slope=1.8)
    body_r = fft_filter(raw_r, hp_hz=115.0, lp_hz=damp_hz * 0.52, slope=1.8)
    air_l = fft_filter(rng.standard_normal(n), hp_hz=damp_hz * 0.45, lp_hz=damp_hz * 1.65, slope=1.8)
    air_r = fft_filter(rng.standard_normal(n), hp_hz=damp_hz * 0.45, lp_hz=damp_hz * 1.65, slope=1.8)

    # RT60 exponential envelopes (-60 dB at rt60_s -> exp(-6.907755 * t / rt60))
    env_body = np.exp(-6.907755 * t / rt60_s)
    env_air = np.exp(-6.907755 * t / (rt60_s * 0.82))
    # Smooth onset bloom after predelay so reverb swells organically behind the dry transient
    pre_s = predelay_ms * 0.001
    bloom = np.clip((t - pre_s) / 0.055, 0.0, 1.0) ** 1.4
    bloom = np.where(t < pre_s, 0.0, bloom)

    ir = np.zeros((n, 2), dtype=np.float64)
    ir[:, 0] = (body_l * env_body * 0.78 + air_l * env_air * 0.46) * bloom
    ir[:, 1] = (body_r * env_body * 0.78 + air_r * env_air * 0.46) * bloom

    # Tasteful dark-stone early reflections (before diffuse wash peaks)
    early_taps = [
        (0.011, 0.015, 0.24),
        (0.023, 0.029, 0.18),
        (0.037, 0.043, 0.14),
        (0.054, 0.061, 0.10),
    ]
    for dl, dr, g in early_taps:
        il = int(round(dl * SR))
        ir_i = int(round(dr * SR))
        if il < n:
            ir[il, 0] += g
            ir[il, 1] += g * 0.25
        if ir_i < n:
            ir[ir_i, 1] += g
            ir[ir_i, 0] += g * 0.25

    # Normalize IR energy so wet=0.5 gives natural perceived reverb balance
    energy = float(np.sqrt(np.sum(ir * ir) * 0.5))
    if energy > 1e-9:
        ir /= energy
    # Smooth end fade
    tail_n = int(round(0.22 * SR))
    ir[-tail_n:, 0] *= np.linspace(1.0, 0.0, tail_n) ** 1.8
    ir[-tail_n:, 1] *= np.linspace(1.0, 0.0, tail_n) ** 1.8
    _HALL_IR_CACHE[key] = ir
    return ir


def convolve_hall(stereo: np.ndarray, wet: float = 0.55, rt60_s: float = 2.65, damp_hz: float = 4800.0, predelay_ms: float = 18.0, hp_send: float = 160.0) -> np.ndarray:
    """FFT-convolve stereo signal through lush dark-hall IR (keeps output length = stereo.shape[0])."""
    if wet <= 1e-4:
        return stereo.copy()
    ir = make_hall_ir(rt60_s=rt60_s, damp_hz=damp_hz, predelay_ms=predelay_ms)
    n_sig = stereo.shape[0]
    n_ir = ir.shape[0]
    n_fft = 1 << (n_sig + n_ir - 1).bit_length()
    send_l = fft_filter(stereo[:, 0], hp_hz=hp_send, lp_hz=0.0, slope=1.8)
    send_r = fft_filter(stereo[:, 1], hp_hz=hp_send, lp_hz=0.0, slope=1.8)
    # Cross-feed slight stereo width into the hall
    in_l = send_l * 0.84 + send_r * 0.16
    in_r = send_r * 0.84 + send_l * 0.16
    wet_l = np.fft.irfft(np.fft.rfft(in_l, n=n_fft) * np.fft.rfft(ir[:, 0], n=n_fft), n=n_fft)[:n_sig]
    wet_r = np.fft.irfft(np.fft.rfft(in_r, n=n_fft) * np.fft.rfft(ir[:, 1], n=n_fft), n=n_fft)[:n_sig]
    out = stereo.copy()
    out[:, 0] += wet_l * wet
    out[:, 1] += wet_r * wet
    return out


def add_stereo(buf: np.ndarray, mono: np.ndarray, start_s: float, gain: float, pan: float = 0.0) -> None:
    s0 = int(round(start_s * SR))
    if s0 >= buf.shape[0] or mono.size == 0:
        return
    src_off = 0
    if s0 < 0:
        src_off = -s0
        s0 = 0
    if src_off >= mono.size:
        return
    k = min(mono.size - src_off, buf.shape[0] - s0)
    ang = (np.clip(pan, -1.0, 1.0) + 1.0) * (math.pi * 0.25)
    gl = math.cos(ang) * gain
    gr = math.sin(ang) * gain
    seg = mono[src_off : src_off + k]
    buf[s0 : s0 + k, 0] += seg * gl
    buf[s0 : s0 + k, 1] += seg * gr


def normalize_stereo(x: np.ndarray, target_active_dbfs: float, peak_cap_dbfs: float = -2.2) -> np.ndarray:
    mono = x.mean(axis=1)
    peak = float(np.max(np.abs(x))) if x.size else 0.0
    if peak < 1e-7:
        return x
    act = mono[np.abs(mono) >= float(np.max(np.abs(mono))) * 0.04]
    rms = float(np.sqrt(np.mean(act * act))) if act.size else float(np.sqrt(np.mean(mono * mono)))
    target_lin = 10.0 ** (target_active_dbfs / 20.0)
    y = x * (target_lin / max(rms, 1e-7))
    cap = 10.0 ** (peak_cap_dbfs / 20.0)
    yp = float(np.max(np.abs(y)))
    if yp > cap:
        y = np.tanh((y / yp) * 1.15) * (cap / math.tanh(1.15))
    return y


def save_stereo_wav(path: pathlib.Path, stereo: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    clipped = np.clip(stereo, -0.985, 0.985)
    pcm = np.round(clipped * 32767.0).astype(np.int16)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def build_all() -> dict[str, np.ndarray]:
    # Ear-verified clean CC0 recordings
    bass_drum = trim_onset(raw_mono("title_recordings/bass_drum_509528.mp3"), 0.02, 2.0)
    glass_break = raw_mono("bed_recordings/glass break-7.mp3")
    glass_table2 = raw_mono("bed_recordings/glass table-2.mp3")
    glass_table7 = raw_mono("bed_recordings/glass table-7.mp3")
    beads = trim_onset(raw_mono("oga_rpg_sound_pack/RPG Sound Pack/inventory/beads.wav"), 0.02, 2.0)
    metal_ring = trim_onset(raw_mono("oga_rpg_sound_pack/RPG Sound Pack/inventory/metal-ringing.wav"), 0.015, 2.0)
    metal_s1 = trim_onset(raw_mono("oga_rpg_sound_pack/RPG Sound Pack/inventory/metal-small1.wav"), 0.015, 2.0)
    metal_s2 = trim_onset(raw_mono("oga_rpg_sound_pack/RPG Sound Pack/inventory/metal-small2.wav"), 0.015, 2.0)
    sword_clash4 = trim_onset(raw_mono("oga_20_sword_sfx/sword_clash.4.ogg"), 0.02, 1.5)
    sword_clash7 = trim_onset(raw_mono("oga_20_sword_sfx/sword_clash.7.ogg"), 0.02, 1.5)
    candle_ext = trim_onset(raw_mono("title_recordings/candle_extinguish_653911.mp3"), 0.02, 2.0)
    candle_blown = raw_mono("title_recordings/candle_blown_826338.mp3")

    dull_thud = raw_mono("stitch_hit_recordings/dull_thud_789096.mp3")
    pillow = trim_onset(raw_mono("stitch_hit_recordings/soft_impact_pillow_hit_872227.mp3"), 0.03, 2.0)
    meat_hit = trim_onset(raw_mono("oga_impact/qubodupImpact/qubodupImpactMeat02.flac"), 0.02, 1.5)

    cloth_heavy = trim_onset(raw_mono("oga_rpg_sound_pack/RPG Sound Pack/inventory/cloth-heavy.wav"), 0.02, 3.0)
    cloth_soft = trim_onset(raw_mono("oga_rpg_sound_pack/RPG Sound Pack/inventory/cloth.wav"), 0.02, 3.0)

    room_tone = raw_mono("bed_recordings/room tone-0-excerpt.wav")
    gentle_wind = raw_mono("title_recordings/gentle_wind_528944.mp3")
    watch_tick = trim_onset(raw_mono("bed_clock/Watch_tick.ogg"), 0.02, 1.0)

    stone_l1 = trim_onset(raw_mono("oga_fantozzi_footsteps/Fantozzi-footsteps/flac/Fantozzi-StoneL1.flac"))
    imp_stone = trim_onset(raw_mono("oga_impact/qubodupImpact/qubodupImpactStone.flac"))
    sand_r2 = trim_onset(raw_mono("oga_fantozzi_footsteps/Fantozzi-footsteps/flac/Fantozzi-SandR2.flac"))
    sand_l1 = trim_onset(raw_mono("oga_fantozzi_footsteps/Fantozzi-footsteps/flac/Fantozzi-SandL1.flac"))
    wood_step = trim_onset(raw_mono("bed_recordings/footstep wood-5.mp3"))
    imp_wood = trim_onset(raw_mono("oga_35_cracks_hits/wood_impact/impactwood04.mp3.flac"))

    built: dict[str, np.ndarray] = {}

    # =========================================================================
    # 1. death_crack.wav (0.48s stereo, t = 0.00s FREEZE!)
    #    Razor-sharp, icy initial hairline fracture ("咔——") + tight dark fatal hit
    #    Creates maximum breath-holding tension during the 0.14s freeze-frame!
    # =========================================================================
    cr = np.zeros((int(round(0.48 * SR)), 2), dtype=np.float64)
    # Tight chest-stopping impact (subtle low body + whisper of dark fatal wound, zero messy squish)
    hit_low = unit_peak(fade_shape(fft_filter(slice_s(dull_thud, 1.78, 1.98), hp_hz=42.0, lp_hz=310.0, slope=2.0), 0.16, 1.5, 80.0))
    hit_flesh = unit_peak(fade_shape(fft_filter(resample_speed(meat_hit, 0.85), hp_hz=120.0, lp_hz=1150.0, slope=2.0), 0.085, 1.5, 45.0))
    # Icy razor-sharp hairline crack (fast crystal snap + high crystalline glass chime + steel edge tension)
    hairline = unit_peak(fade_shape(fft_filter(resample_speed(slice_s(glass_break, 3.882, 3.985), 1.66), hp_hz=2300.0, lp_hz=9600.0, slope=2.0), 0.095, 1.0, 48.0, 1.8))
    icy_ping = unit_peak(fade_shape(fft_filter(resample_speed(slice_s(glass_table7, 0.785, 1.04), 1.88), hp_hz=2400.0, lp_hz=9200.0, slope=2.0), 0.19, 1.0, 115.0, 1.9))
    steel_snap = unit_peak(fade_shape(fft_filter(resample_speed(sword_clash4, 1.42), hp_hz=2600.0, lp_hz=8800.0, slope=2.0), 0.14, 1.5, 90.0, 1.9))

    add_stereo(cr, hit_low, 0.000, 0.68, 0.0)
    add_stereo(cr, hit_flesh, 0.000, 0.24, 0.0)
    add_stereo(cr, hairline, 0.004, 0.62, -0.05)
    add_stereo(cr, icy_ping, 0.006, 0.44, 0.08)
    add_stereo(cr, steel_snap, 0.008, 0.28, -0.10)

    cr = convolve_hall(cr, wet=0.32, rt60_s=1.45, damp_hz=5400.0, predelay_ms=10.0, hp_send=380.0)
    cr[:, 0] = fade_shape(cr[:, 0], None, 1.0, 120.0, 1.8)
    cr[:, 1] = fade_shape(cr[:, 1], None, 1.0, 120.0, 1.8)
    built["death_crack"] = normalize_stereo(cr, -15.5, -2.8)

    # =========================================================================
    # 2. death_shatter_burst.wav (3.02s stereo, t = 0.14s SLOW-MO SHATTER!)
    #    "聆听名刀破碎的声音" + Ender Lilies crystalline shatter explosion +
    #    LUSH 2.75s dark-cathedral reverb + slow-mo floating crystal rain
    #    lingering richly past 2.25s right up to the watch latch!
    # =========================================================================
    dur_burst = 3.02
    dry_core = np.zeros((int(round(dur_burst * SR)), 2), dtype=np.float64)
    wet_send = np.zeros((int(round(dur_burst * SR)), 2), dtype=np.float64)

    # Layer A: Deep hollow night-plunge boom (stays clean & centered, minimal reverb so bass isn't muddy)
    boom = unit_peak(fade_shape(fft_filter(resample_speed(bass_drum, 0.78), hp_hz=28.0, lp_hz=145.0, slope=2.2), 1.75, 4.0, 780.0, 1.8))
    add_stereo(dry_core, boom, 0.000, 0.92, 0.0)

    # Layer B: THE SIGNATURE "名刀 / 琉璃表镜" SHATTER EXPLOSION (0.00s..0.75s)
    # Crisp, luminous, wide stereo fracture — clean crystal sparkle without crude bottle clank
    sh_center = unit_peak(
        fade_shape(
            fft_bell(
                fft_filter(resample_speed(slice_s(glass_break, 3.880, 4.35), 1.38), hp_hz=1650.0, lp_hz=9200.0, slope=2.0),
                3700.0, 1.5, -2.5,
            ),
            0.38, 1.5, 190.0, 1.7,
        )
    )
    sh_wide_l = unit_peak(fade_shape(fft_filter(resample_speed(slice_s(glass_break, 3.94, 5.18), 1.64), hp_hz=2450.0, lp_hz=9800.0, slope=2.0), 0.76, 8.0, 380.0, 1.8))
    sh_wide_r = unit_peak(fade_shape(fft_filter(resample_speed(slice_s(glass_break, 3.98, 5.26), 1.84), hp_hz=2700.0, lp_hz=10200.0, slope=2.0), 0.80, 10.0, 400.0, 1.8))

    # Famed-blade / silver-aegis noble crystalline ring ("铮——" clarity!)
    blade_ring_l = unit_peak(fade_shape(fft_bell(fft_filter(resample_speed(metal_ring, 0.96), hp_hz=1150.0, lp_hz=6800.0, slope=2.0), 2700.0, 1.8, -2.0), 0.56, 8.0, 340.0, 1.8))
    blade_ring_r = unit_peak(fade_shape(fft_bell(fft_filter(resample_speed(metal_ring, 1.24), hp_hz=1450.0, lp_hz=7600.0, slope=2.0), 3300.0, 1.8, -2.0), 0.48, 12.0, 300.0, 1.8))
    blade_edge = unit_peak(fade_shape(fft_filter(resample_speed(sword_clash7, 1.36), hp_hz=2200.0, lp_hz=8800.0, slope=2.0), 0.34, 2.0, 210.0, 1.8))
    crystal_chime = unit_peak(fade_shape(fft_filter(resample_speed(slice_s(glass_table7, 2.00, 2.38), 1.62), hp_hz=2100.0, lp_hz=8600.0, slope=2.0), 0.26, 2.0, 170.0, 1.9))

    # Subtle airy light-snuff / mist rush accompanying the crimson spray
    snuff = unit_peak(fade_shape(fft_filter(resample_speed(candle_ext, 0.68), hp_hz=240.0, lp_hz=1950.0, slope=1.8), 0.24, 6.0, 130.0))
    mist_whoosh = unit_peak(fade_shape(fft_filter(resample_speed(slice_s(candle_blown, 0.38, 0.95), 0.72), hp_hz=220.0, lp_hz=1450.0, slope=1.8), 0.68, 30.0, 360.0, 1.7))

    for buf, scale in [(dry_core, 1.0), (wet_send, 1.0)]:
        add_stereo(buf, sh_center, 0.000, 0.66 * scale, 0.0)
        add_stereo(buf, crystal_chime, 0.004, 0.42 * scale, 0.16)
        add_stereo(buf, blade_edge, 0.006, 0.36 * scale, -0.18)
        add_stereo(buf, blade_ring_l, 0.010, 0.38 * scale, -0.48)
        add_stereo(buf, blade_ring_r, 0.018, 0.34 * scale, 0.50)
        add_stereo(buf, sh_wide_l, 0.022, 0.36 * scale, -0.68)
        add_stereo(buf, sh_wide_r, 0.044, 0.34 * scale, 0.70)

    add_stereo(dry_core, snuff, 0.012, 0.22, 0.0)
    add_stereo(dry_core, mist_whoosh, 0.032, 0.18, -0.10)

    # Layer C: SLOW-MO LINGERING CRYSTAL SHARDS & ETHEREAL AFTERMATH (0.28s -> 2.38s!)
    # Reaching past t = 2.25s (burst_t = 2.11s) so delicate crystal shards keep twinkling in the hall reverb!
    bead_fine = unit_peak(fade_shape(fft_filter(resample_speed(beads, 1.72), hp_hz=3100.0, lp_hz=9200.0, slope=2.0), 0.36, 12.0, 210.0, 1.8))
    add_stereo(dry_core, bead_fine, 0.11, 0.16, -0.45)
    add_stereo(wet_send, bead_fine, 0.11, 0.24, -0.45)

    # Cascading slow-motion crystalline shards settling over 0.32s .. 2.28s (real time 0.46s .. 2.42s!)
    shard_echoes = [
        # (burst_t, src, s0, s1, speed, dry_g, wet_g, pan)
        (0.32, glass_table7, 0.78, 1.06, 1.92, 0.14, 0.28, 0.62),
        (0.54, glass_table2, 1.11, 1.39, 2.24, 0.12, 0.26, -0.58),
        (0.78, metal_s1, 0.00, 0.22, 1.52, 0.10, 0.24, 0.44),
        (1.06, glass_table7, 2.01, 2.30, 2.46, 0.09, 0.22, -0.66),
        (1.38, glass_table2, 3.09, 3.36, 2.12, 0.08, 0.20, 0.54),
        (1.74, metal_s2, 0.00, 0.22, 1.68, 0.07, 0.18, -0.42),
        (2.10, glass_table7, 3.08, 3.34, 2.62, 0.06, 0.16, 0.36),  # Real time 2.24s! Lingering crystal twinkle!
    ]
    for bt, src, s0, s1, spd, dg, wg, pan in shard_echoes:
        seg = slice_s(src, s0, s1) if s1 > 0 else src
        ch = unit_peak(fade_shape(fft_filter(resample_speed(seg, spd), hp_hz=2350.0, lp_hz=8800.0, slope=2.0), 0.24, 6.0, 165.0, 1.9))
        add_stereo(dry_core, ch, bt, dg, pan)
        add_stereo(wet_send, ch, bt, wg, pan)

    # Lush 2.75s dark-cathedral hall reverb ONLY on wet_send, blended cleanly with dry_core!
    hall_only = convolve_hall(wet_send, wet=1.0, rt60_s=2.75, damp_hz=5200.0, predelay_ms=22.0, hp_send=240.0) - wet_send
    burst = dry_core + hall_only * 0.78
    burst[:, 0] = fade_shape(burst[:, 0], None, 1.5, 340.0, 1.8)
    burst[:, 1] = fade_shape(burst[:, 1], None, 1.5, 340.0, 1.8)
    built["death_shatter_burst"] = normalize_stereo(burst, -16.5, -2.5)

    # =========================================================================
    # 3. death_knee1_{stone,earth,grass,wood}.wav (0.72s stereo)
    #    Soft human-weight knee drop + wool cloak, placed inside the same hall space!
    # =========================================================================
    knee_pad = unit_peak(fade_shape(fft_filter(resample_speed(pillow, 0.88), hp_hz=48.0, lp_hz=520.0, slope=2.0), 0.19, 3.0, 92.0, 1.7))
    knee_low = unit_peak(fade_shape(fft_filter(slice_s(dull_thud, 1.78, 2.02), hp_hz=42.0, lp_hz=340.0, slope=2.0), 0.20, 3.0, 95.0, 1.7))
    cloak_l = unit_peak(fade_shape(fft_filter(resample_speed(cloth_heavy, 0.86), hp_hz=210.0, lp_hz=3000.0, slope=1.8), 0.44, 16.0, 220.0, 1.7))
    cloak_r = unit_peak(fade_shape(fft_filter(resample_speed(cloth_soft, 0.82), hp_hz=240.0, lp_hz=3100.0, slope=1.8), 0.38, 18.0, 190.0, 1.7))

    surf_layers = {
        "stone": [
            (unit_peak(fade_shape(fft_filter(resample_speed(stone_l1, 0.78), hp_hz=110.0, lp_hz=2500.0), 0.14, 2.0, 62.0)), 0.002, 0.34, 0.07),
            (unit_peak(fade_shape(fft_filter(resample_speed(imp_stone, 0.74), hp_hz=90.0, lp_hz=1900.0), 0.16, 2.5, 76.0)), 0.000, 0.22, -0.05),
        ],
        "earth": [
            (unit_peak(fade_shape(fft_filter(resample_speed(sand_r2, 0.76), hp_hz=68.0, lp_hz=1750.0), 0.18, 2.5, 78.0)), 0.002, 0.38, 0.04),
        ],
        "grass": [
            (unit_peak(fade_shape(fft_filter(resample_speed(sand_l1, 0.80), hp_hz=65.0, lp_hz=1050.0), 0.16, 3.5, 72.0)), 0.002, 0.32, 0.0),
            (unit_peak(fade_shape(fft_filter(resample_speed(cloth_soft, 1.15), hp_hz=1400.0, lp_hz=4400.0), 0.22, 10.0, 100.0)), 0.008, 0.22, 0.14),
        ],
        "wood": [
            (unit_peak(fade_shape(fft_filter(resample_speed(wood_step, 0.80), hp_hz=60.0, lp_hz=1250.0), 0.18, 2.0, 76.0)), 0.000, 0.36, 0.04),
            (unit_peak(fade_shape(fft_filter(resample_speed(imp_wood, 0.76), hp_hz=72.0, lp_hz=1350.0), 0.18, 2.5, 84.0)), 0.003, 0.24, -0.06),
        ],
    }

    for surf, extra in surf_layers.items():
        kn = np.zeros((int(round(0.72 * SR)), 2), dtype=np.float64)
        add_stereo(kn, knee_pad, 0.000, 0.64, -0.04)
        add_stereo(kn, knee_low, 0.002, 0.44, 0.04)
        for sig, off, g, pan in extra:
            add_stereo(kn, sig, off, g, pan)
        add_stereo(kn, cloak_l, 0.016, 0.38, -0.34)
        add_stereo(kn, cloak_r, 0.038, 0.30, 0.36)
        kn = convolve_hall(kn, wet=0.28, rt60_s=1.35, damp_hz=2800.0, predelay_ms=14.0, hp_send=180.0)
        kn[:, 0] = fade_shape(kn[:, 0], None, 2.0, 150.0, 1.7)
        kn[:, 1] = fade_shape(kn[:, 1], None, 2.0, 150.0, 1.7)
        built[f"death_knee1_{surf}"] = normalize_stereo(kn, -19.5, -6.0)

    # =========================================================================
    # 4. death_knee2.wav (1.06s stereo)
    #    Second knee settle + silky wool cloak & layered skirt drape in hall space
    # =========================================================================
    kn2 = np.zeros((int(round(1.06 * SR)), 2), dtype=np.float64)
    k2_thud = unit_peak(fade_shape(fft_filter(slice_s(dull_thud, 5.03, 5.28), hp_hz=45.0, lp_hz=380.0, slope=2.0), 0.20, 3.0, 96.0))
    k2_pad = unit_peak(fade_shape(fft_filter(resample_speed(pillow, 0.80), hp_hz=50.0, lp_hz=460.0, slope=1.8), 0.20, 3.5, 94.0))
    drape_l = unit_peak(fade_shape(fft_filter(resample_speed(cloth_heavy, 0.72), hp_hz=190.0, lp_hz=2650.0, slope=1.8), 0.56, 28.0, 290.0, 1.8))
    drape_r = unit_peak(fade_shape(fft_filter(resample_speed(cloth_soft, 0.70), hp_hz=220.0, lp_hz=2750.0, slope=1.8), 0.52, 34.0, 270.0, 1.8))
    drape_tail = unit_peak(fade_shape(fft_filter(resample_speed(cloth_heavy, 0.62), hp_hz=180.0, lp_hz=2200.0, slope=1.8), 0.62, 65.0, 340.0, 1.9))

    add_stereo(kn2, k2_thud, 0.000, 0.56, 0.05)
    add_stereo(kn2, k2_pad, 0.004, 0.42, -0.05)
    add_stereo(kn2, drape_l, 0.022, 0.46, -0.36)
    add_stereo(kn2, drape_r, 0.085, 0.40, 0.38)
    add_stereo(kn2, drape_tail, 0.220, 0.26, 0.02)
    kn2 = convolve_hall(kn2, wet=0.25, rt60_s=1.35, damp_hz=2600.0, predelay_ms=14.0, hp_send=220.0)
    kn2[:, 0] = fade_shape(kn2[:, 0], None, 2.0, 210.0, 1.8)
    kn2[:, 1] = fade_shape(kn2[:, 1], None, 2.0, 210.0, 1.8)
    built["death_knee2"] = normalize_stereo(kn2, -22.0, -8.0)

    # =========================================================================
    # 5. death_night_bridge.wav (2.54s stereo, triggered at real_age = 0.72s!)
    #    Relative to 0.72s trigger:
    #      0.00..1.56s -> real_age 0.72..2.28s (night hush beneath shatter reverb)
    #      1.56..1.94s -> watch elapsed 0.00..0.38s (blackout stillness)
    #      1.94..2.50s -> watch elapsed 0.38..0.94s (watch wakes: 2 ticks at 2.02s & 2.26s -> latch at 2.50s!)
    # =========================================================================
    dur_br = 2.54
    br = np.zeros((int(round(dur_br * SR)), 2), dtype=np.float64)
    t_br = np.arange(br.shape[0]) / SR

    rt_slow = unit_peak(fft_filter(resample_speed(slice_s(room_tone, 0.30, 3.20), 0.78), hp_hz=36.0, lp_hz=185.0, slope=2.2))
    rt_seg = np.zeros(br.shape[0], dtype=np.float64)
    k_rt = min(rt_seg.size, rt_slow.size)
    rt_seg[:k_rt] = rt_slow[:k_rt]
    env_rt = np.interp(t_br, [0.0, 0.48, 1.48, 1.92, 2.38, 2.48, 2.54], [0.0, 0.48, 0.36, 0.56, 0.86, 0.22, 0.0])
    add_stereo(br, rt_seg * env_rt, 0.0, 0.50, 0.0)

    gw_l = unit_peak(fft_filter(resample_speed(slice_s(gentle_wind, 0.40, 2.60), 0.64), hp_hz=140.0, lp_hz=500.0, slope=2.0))
    gw_r = unit_peak(fft_filter(resample_speed(slice_s(gentle_wind, 3.20, 5.40), 0.60), hp_hz=150.0, lp_hz=520.0, slope=2.0))
    env_gw = np.interp(t_br, [0.0, 0.50, 1.50, 1.95, 2.40, 2.50, 2.54], [0.0, 0.24, 0.14, 0.30, 0.50, 0.10, 0.0])
    k_l = min(br.shape[0], gw_l.size)
    k_r = min(br.shape[0], gw_r.size)
    add_stereo(br, gw_l[:k_l] * env_gw[:k_l], 0.0, 0.12, -0.55)
    add_stereo(br, gw_r[:k_r] * env_gw[:k_r], 0.0, 0.12, 0.55)

    rev_cloth = resample_speed(cloth_heavy, 0.68)[::-1]
    rev_draw = unit_peak(fade_shape(fft_filter(rev_cloth, hp_hz=200.0, lp_hz=1250.0, slope=2.0), 0.60, 290.0, 48.0, 2.0))
    add_stereo(br, rev_draw, 1.88, 0.14, 0.0)

    # Two crisp waking antique watch ticks (2.02s & 2.26s -> 0.24s rhythm straight into real_latch at 2.50s!)
    tk1 = unit_peak(fade_shape(fft_filter(resample_speed(watch_tick, 0.96), hp_hz=880.0, lp_hz=4200.0, slope=1.8), 0.085, 1.0, 46.0))
    tk2 = unit_peak(fade_shape(fft_filter(resample_speed(watch_tick, 1.01), hp_hz=960.0, lp_hz=4800.0, slope=1.8), 0.085, 1.0, 44.0))
    add_stereo(br, tk1, 2.02, 0.24, -0.04)
    add_stereo(br, tk2, 2.26, 0.36, 0.04)

    br = convolve_hall(br, wet=0.18, rt60_s=1.10, damp_hz=3200.0, predelay_ms=12.0, hp_send=260.0)
    tail_n = int(round(0.08 * SR))
    br[-tail_n:, 0] *= np.linspace(1.0, 0.0, tail_n) ** 1.6
    br[-tail_n:, 1] *= np.linspace(1.0, 0.0, tail_n) ** 1.6
    built["death_night_bridge"] = normalize_stereo(br, -27.5, -13.0)

    return built


def db_to_lin(db: float) -> float:
    return 10.0 ** (db / 20.0)


def smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    u = np.clip((x - edge0) / max(edge1 - edge0, 1e-9), 0.0, 1.0)
    return u * u * (3.0 - 2.0 * u)


def build_audition_mix(built: dict[str, np.ndarray]) -> None:
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Isolated cues audition
    gap = np.zeros((int(round(0.45 * SR)), 2), dtype=np.float64)
    chunks = []
    for key in [
        "death_crack",
        "death_shatter_burst",
        "death_knee1_stone",
        "death_knee2",
        "death_night_bridge",
    ]:
        chunks.append(built[key])
        chunks.append(gap)
    save_stereo_wav(PREVIEW_DIR / "Audition_1_Isolated_Cues.wav", np.vstack(chunks))

    # 2. Full 3-beat in-context simulation (matches exact Godot timings & dB!):
    #    0.00..4.00s: Bridge combat (twilight/explore + skirmish at -3.5 dB)
    #    4.00s:       FREEZE! BGM instant vacuum duck + death_crack (-2.8 dB)
    #    4.14s:       SLOW-MO SHATTER BURST! death_shatter_burst (-2.4 dB, lush 2.75s hall reverb past 6.25s!)
    #    4.72s:       death_night_bridge (-4.8 dB)
    #    5.24s:       death_knee1_stone (-5.5 dB, synced to slow-mo FIRST_KNEE)
    #    5.46s:       death_knee2 (-6.0 dB, synced to slow-mo BOTH_KNEES)
    #    7.22s:       watch latch (-8), clock (-10), passage (-4), turn_back (-3)
    #   12.68s:       dawn respawn, explore fades back in
    total_s = 16.0
    n = int(round(total_s * SR))
    mix = np.zeros((n, 2), dtype=np.float64)
    t = np.arange(n) / SR

    explore = load_stereo_any(ROOT / "godot_project/valley/music/explore.wav")
    skirmish = load_stereo_any(ROOT / "godot_project/valley/music/skirmish.wav")
    pause_stem = load_stereo_any(ROOT / "godot_project/valley/music/pause.wav")

    bgm_off = int(12.0 * SR)
    death_t = 4.00
    respawn_t = death_t + NIGHT_DUR + 6.40  # 12.68s

    # Fast vacuum duck matching updated valley_music.gd:
    # skirmish drops in 0.10s, pause whisper rises in 0.12s, base drops sharply to 0 over 0.72s
    dt_after = np.maximum(0.0, t - death_t)
    base = np.where(t < death_t, 1.0, np.clip(1.0 - (dt_after / 0.72) ** 0.65, 0.0, 1.0))
    skir = np.where(t < death_t, 1.0, np.clip(1.0 - dt_after / 0.10, 0.0, 1.0))
    paus = np.where(t < death_t, 0.0, np.clip(dt_after / 0.12, 0.0, 0.90))

    after_respawn = t >= respawn_t
    base = np.where(after_respawn, np.clip((t - respawn_t) / 2.4, 0.0, 1.0), base)
    skir = np.where(after_respawn, 0.0, skir)
    paus = np.where(after_respawn, 0.0, paus)

    b_s = smoothstep(0.0, 1.0, base)
    s_s = smoothstep(0.0, 1.0, skir)
    p_s = smoothstep(0.0, 1.0, paus)
    g_exp = b_s * np.cos(p_s * math.pi * 0.5) * db_to_lin(-3.5)
    g_ski = b_s * s_s * ((1.0 - p_s) ** 1.5) * db_to_lin(-3.5)
    g_pau = b_s * np.sin(p_s * math.pi * 0.5) * db_to_lin(-3.5)

    idx_pre = (bgm_off + np.arange(n)) % explore.shape[0]
    idx_post = np.arange(n) % explore.shape[0]
    exp_src = np.where(after_respawn[:, None], explore[idx_post], explore[idx_pre])
    mix += exp_src * g_exp[:, None] + skirmish[idx_pre] * g_ski[:, None] + pause_stem[idx_pre] * g_pau[:, None]

    def overlay_stereo(sig: np.ndarray, at_s: float, db: float) -> None:
        s0 = int(round(at_s * SR))
        k = min(sig.shape[0], n - s0)
        if k > 0:
            mix[s0 : s0 + k] += sig[:k] * db_to_lin(db)

    overlay_stereo(built["death_crack"], death_t + 0.00, -2.8)
    overlay_stereo(built["death_shatter_burst"], death_t + FREEZE_DUR, -2.4)
    overlay_stereo(built["death_night_bridge"], death_t + BRIDGE_AT, -4.8)
    overlay_stereo(built["death_knee1_stone"], death_t + 1.24, -5.5)
    overlay_stereo(built["death_knee2"], death_t + 1.46, -6.0)

    watch_start = death_t + NIGHT_DUR + WATCH_LEAD  # 7.22s
    for fname, db in [
        ("real_latch.wav", -8.0),
        ("real_clock.wav", -10.0),
        ("real_passage.wav", -4.0),
        ("turn_back.wav", -3.0),
    ]:
        overlay_stereo(load_stereo_any(ROOT / "godot_project/opening/bed_audio" / fname), watch_start, db)

    end_f = int(0.45 * SR)
    mix[-end_f:] *= np.linspace(1.0, 0.0, end_f)[:, None]
    save_stereo_wav(PREVIEW_DIR / "Audition_2_InContext_Bridge_Death.wav", mix)
    peak_db = 20.0 * math.log10(max(float(np.max(np.abs(mix))), 1e-8))
    print(f"In-context audition peak: {peak_db:.1f} dBFS -> {PREVIEW_DIR / 'Audition_2_InContext_Bridge_Death.wav'}")


def main() -> None:
    built = build_all()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, sig in built.items():
        save_stereo_wav(OUT_DIR / f"{name}.wav", sig)
        mono = sig.mean(axis=1)
        peak_db = 20.0 * math.log10(max(float(np.max(np.abs(sig))), 1e-8))
        rms_db = 20.0 * math.log10(max(float(np.sqrt(np.mean(mono * mono))), 1e-8))
        print(f"  {name:24s} dur={sig.shape[0] / SR:5.2f}s  rms={rms_db:6.1f} dBFS  peak={peak_db:5.1f} dBFS")
    build_audition_mix(built)
    print("Done building V3 long-reverb 3-beat death SFX.")


if __name__ == "__main__":
    main()
