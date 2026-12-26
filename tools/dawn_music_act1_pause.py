"""Build phase-locked, Ender Lilies-style pause stems for Act 1 music cues.
Reuses the exact note scores, harmonic grids, tempo curves, and sample lengths of:
  - First Meeting:  wolf_visit_pause.wav (shared by wolf_visit.wav & wolf_hill.wav), wolf_farewell_pause.wav
  - Second Morning: wolf_reunion_pause.wav, wolf_accel_pause.wav, wolf_landing_pause.wav
  - Vesper:         afterglow_pause.wav, sunset_pause.wav, blue_hour_pause.wav, porch_pause.wav
(Morning Meadow's 6 tracks are already live-mixed as separate stems in morning_music.gd.)

Musical design:
  - Strips overly intense / driving / tense layers (Bass drum, Timpani, spiccato Violas,
    prowling Bassoon, tense D9 Cellos, soaring Violins, Pizzicato, bright Flute).
  - Replaces them with warm, intimate felt-toned Piano + delicate Concert Harp (and whisper
    music-box shimmer on melodic peaks), keeping exact tempo, harmony, and sample length
    so Godot can crossfade seamlessly without ever breaking beat sync.
  - Calibrated ~3.8 to 4.8 dB quieter than normal gameplay tracks.

Run: py -X utf8 tools/dawn_music_act1_pause.py
"""
from pathlib import Path
import subprocess
import numpy as np
import soundfile as sf

import dawn_music_full as e
from dawn_music_phrases import title_phrases

ROOT = Path(__file__).resolve().parents[1]
GAME_DIR = ROOT / 'godot_project' / 'opening' / 'morning'
PREVIEW_DIR = ROOT / 'exports' / 'dawn' / 'music' / 'pause_previews'
PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
SR = e.sr  # 32000 Hz


def felt_warmth(audio: np.ndarray, cutoff_hz: float = 2200.0, shelf_db: float = -5.5) -> np.ndarray:
    """Apply gentle felt-piano warmth via ffmpeg (softens hammer sheen while staying clear, never muddy)."""
    raw = audio.astype('<f4')
    proc = subprocess.run(
        [
            'ffmpeg', '-loglevel', 'error', '-y',
            '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', 'pipe:0',
            '-af', f'highpass=f=42,highshelf=f={cutoff_hz:.0f}:width_type=q:w=0.65:g={shelf_db:.1f},highshelf=f=4800:width_type=q:w=0.7:g=-4.5',
            '-f', 'f32le', '-ar', str(SR), '-ac', '2', 'pipe:1',
        ],
        input=raw.tobytes(),
        capture_output=True,
        check=True,
    )
    out = np.frombuffer(proc.stdout, dtype='<f4').reshape(-1, 2).copy()
    if len(out) > len(audio):
        out = out[:len(audio)]
    elif len(out) < len(audio):
        out = np.pad(out, ((0, len(audio) - len(out)), (0, 0)))
    return out


def music_box_layer(events, beat_sec_fn, n_samples: int, seed: int = 19, gain: float = 0.030) -> np.ndarray:
    """Render delicate music-box / celesta echoes aligned to e.sec(q) timestamps."""
    rng = np.random.default_rng(seed)
    out = np.zeros((n_samples, 2), dtype=np.float64)
    for idx, (q, k, _d, v) in enumerate(events):
        t0 = beat_sec_fn(q)
        start = round(t0 * SR)
        if start < 0 or start >= n_samples:
            continue
        f = 440.0 * (2.0 ** ((k - 69) / 12.0))
        dur = min(2.2, (n_samples - start) / SR)
        t = np.arange(round(dur * SR)) / SR
        if len(t) == 0:
            continue
        phase = 2.0 * np.pi * f * t
        decay = 0.65 * (520.0 / max(180.0, f)) ** 0.42
        tone = (
            np.sin(phase) * np.exp(-t / decay)
            + 0.22 * np.sin(2.0015 * phase) * np.exp(-t / (decay * 0.40))
            + 0.05 * np.sin(3.004 * phase) * np.exp(-t / (decay * 0.18))
        )
        atk = min(len(t), round(0.005 * SR))
        tone[:atk] *= np.linspace(0.0, 1.0, atk)
        tone += 0.02 * rng.normal(size=t.size) * np.exp(-t / 0.0025)
        pan = 0.38 if idx % 2 == 0 else 0.62
        amp = gain * (v / 0.16)
        out[start:start + len(t), 0] += tone * amp * (1.0 - pan) * 1.35
        out[start:start + len(t), 1] += tone * amp * pan * 1.35
    return out.astype(np.float32)


def rms(x: np.ndarray) -> float:
    return float(np.sqrt(np.mean(np.square(x, dtype=np.float64))) + 1e-12)


def calibrate_to_ref(audio: np.ndarray, ref_path: Path, db_offset: float) -> np.ndarray:
    """Match length strictly to ref_path and calibrate RMS to ref RMS + db_offset (dB)."""
    ref, r = sf.read(ref_path, dtype='float32')
    assert r == SR, f'Sample rate mismatch for {ref_path}'
    assert len(audio) == len(ref), f'Length mismatch for {ref_path.name}: got {len(audio)}, expected {len(ref)}'
    target_rms = rms(ref) * (10.0 ** (db_offset / 20.0))
    scale = target_rms / rms(audio)
    y = audio * scale
    pk = float(np.max(np.abs(y)))
    if pk > 0.72:
        y = 0.72 * np.tanh(y / 0.72)
    return y.astype(np.float32)


def save_preview_transition(normal_path: Path, pause_arr: np.ndarray, out_name: str, pause_start: float, pause_end: float):
    """Save an MP3 preview demonstrating normal -> ESC pause -> resume on the exact beat."""
    norm, r = sf.read(normal_path, dtype='float32')
    assert r == SR and len(norm) == len(pause_arr)
    t = np.arange(len(norm)) / SR

    def ramp(t0, t1):
        u = np.clip((t - t0) / max(1e-6, t1 - t0), 0.0, 1.0)
        return u * u * (3.0 - 2.0 * u)

    p = ramp(pause_start, pause_start + 0.45) * (1.0 - ramp(pause_end, pause_end + 0.55))
    mix = norm * np.cos(p * np.pi * 0.5)[:, None] + pause_arr * np.sin(p * np.pi * 0.5)[:, None]
    fd = min(len(mix), round(1.5 * SR))
    mix[-fd:] *= np.linspace(1.0, 0.0, fd)[:, None]
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', 'pipe:0', '-b:a', '256k', str(PREVIEW_DIR / out_name)],
        input=mix.astype('<f4').tobytes(),
        check=True,
    )


def build_first_meeting_pause():
    """Build wolf_visit_pause.wav (shared by wolf_visit & wolf_hill) and wolf_farewell_pause.wav."""
    beat = 60.0 / 108.0
    e.beats = 0.32 + beat * np.arange(160)
    e.N = round((0.32 + beat * 130 + 2.1) * SR)

    def at(q):
        return round((0.32 + q * beat) * SR)

    e.parts = {n: [] for n in ('Piano L', 'Piano R', 'Harp')}

    def note(n, q, k, d, v):
        e.parts[n].append((q, k, d, v))

    def phrase(n, q, events, v):
        for t, k, d in events:
            note(n, q + t, k, d, v * (0.78 if d < 0.46 else 1.0))

    # Gentle intro shimmer (beats 30..35) replacing bassoon opening with soft Harp + Piano
    note('Piano L', 30.0, 40, 2.8, 0.075)
    note('Harp', 30.0, 59, 1.8, 0.055)
    note('Harp', 31.5, 64, 1.6, 0.052)
    note('Harp', 33.0, 67, 1.8, 0.048)
    note('Piano L', 34.02, 55, 0.9, 0.068)
    note('Piano L', 34.04, 59, 0.9, 0.058)
    note('Harp', 35.02, 59, 1.8, 0.055)
    note('Harp', 35.53, 62, 1.4, 0.042)

    em = (40, 55, 59)
    c = (36, 55, 60)
    am = (45, 57, 60)
    b_ch = (35, 54, 63)
    g = (43, 55, 59)
    d_ch = (38, 54, 57)
    road = [em, c, em, c, g, d_ch, am, b_ch, em, c, am, b_ch, em, c, g, d_ch]

    for i, (bass, lo, hi) in enumerate(road):
        q = 36 + 4 * i
        # Softer, warmer breathing Piano left hand (no pizzicato!)
        note('Piano L', q, bass, 2.4, 0.118)
        note('Piano L', q + 1.03, lo, 0.85, 0.062)
        note('Piano L', q + 1.06, hi, 0.85, 0.052)
        if i not in (3, 7, 11, 15):
            note('Piano L', q + 3.03, lo, 0.65, 0.046)
        # Delicate Harp arpeggio replacing Bassoon & Pizzicato pulse
        note('Harp', q + 0.02, bass + 12, 2.2, 0.054)
        note('Harp', q + 1.50, lo, 1.8, 0.046)
        note('Harp', q + 2.50, hi, 1.8, 0.050)
        if i % 2 == 1 and i != 11:
            note('Harp', q + 3.50, lo + 12, 1.5, 0.040)

    # Gentle Harp reflection of wolf's polite greeting (bars 36, 44, 68, 84) so no hollow silence
    for q0 in (36, 44, 68, 84):
        for dt_q, k, dur in [(0, 71, 1.2), (1.0, 72, 0.6), (1.5, 71, 0.8), (2.5, 67, 1.2), (3.5, 69, 0.9)]:
            note('Harp', q0 + dt_q, k, dur, 0.068)

    # Little Red's Flute conversation gently re-voiced onto Piano R + Harp!
    red_flute_1 = [(2.02, 67, 0.6), (2.5, 69, 0.55), (3.0, 71, 0.95)]
    red_flute_2 = [
        (0, 71, 0.9), (1, 76, 1.45), (2.5, 76, 0.45), (3, 79, 1.7),
        (4.68, 78, 0.65), (5.5, 74, 0.55), (6, 69, 1.35),
    ]
    red_flute_3 = [
        (0, 71, 0.5), (0.5, 72, 0.55), (1, 76, 1.45), (2.5, 72, 0.5),
        (3, 69, 1.3), (5, 66, 0.95), (6, 63, 1.3),
    ]
    phrase('Piano R', 48, red_flute_1, 0.115)
    phrase('Piano R', 52, red_flute_2, 0.128)
    phrase('Harp', 52, red_flute_2, 0.055)
    phrase('Piano R', 60, [(2, 69, 0.5), (2.5, 71, 0.5), (3, 72, 1.0), (4, 71, 1.2), (5.5, 66, 0.5), (6, 63, 1.0)], 0.122)
    phrase('Piano R', 74, red_flute_3, 0.118)
    phrase('Harp', 74, red_flute_3, 0.050)
    phrase('Piano R', 92, [(1.5, 71, 0.5), (2, 74, 1.2), (3.5, 71, 0.5), (4, 69, 1.4), (6, 66, 1.5)], 0.115)

    # Keep the farewell tail (beats 100..130) soft Piano + Harp only
    for i, k in enumerate([48, 43, 45]):
        note('Harp', 100 + 4 * i, k + 12, 2.2, 0.068 - 0.012 * i)
        note('Harp', 102 + 4 * i, k + 19, 1.8, 0.052 - 0.008 * i)
    note('Piano L', 124, 43, 4.4, 0.115)
    note('Piano L', 124.06, 55, 4.1, 0.065)
    note('Piano L', 124.09, 59, 4.1, 0.055)
    phrase('Piano R', 124, [(0, 71, 0.9), (1, 76, 1.4), (2.5, 76, 0.5), (3, 79, 2.5)], 0.135)
    note('Harp', 127, 67, 2.4, 0.064)

    # Render Visit/Hill pause (strictly cut to < 100 beats before reverb, matching dawn_music_meeting_cues.py!)
    saved_parts = {k: v.copy() for k, v in e.parts.items()}
    for events in e.parts.values():
        events[:] = [ev for ev in events if ev[0] < 100]

    dry = sum(e.voice(n) for n in e.parts)
    wet = felt_warmth(dry + 0.36 * e.room(dry), cutoff_hz=2100.0, shelf_db=-5.0)
    # Subtle celesta/music-box sparkle on Red's Piano R lines
    wet = wet + music_box_layer(e.parts['Piano R'], e.sec, len(wet), seed=31, gain=0.022)

    head = round(0.16 * SR)
    start = at(30) - head
    loop = at(36) - head
    end = loop + round(64 * beat * SR)
    cue = wet[start:end].copy()
    n = 2 * SR
    idx = loop - start
    cue[idx - head:idx] *= np.linspace(1, 0, head)[:, None]
    cue[idx:idx + head // 2] *= np.linspace(0, 1, head // 2)[:, None]
    cue[idx:idx + n] += wet[end:end + n] * np.linspace(1, 0, n)[:, None]
    cue[idx - head:idx] += wet[end - head:end] * np.linspace(0, 1, head)[:, None]
    cue[:head] *= np.linspace(0, 1, head)[:, None]

    visit_pause = calibrate_to_ref(cue, GAME_DIR / 'wolf_visit.wav', db_offset=-4.0)
    sf.write(GAME_DIR / 'wolf_visit_pause.wav', visit_pause, SR, subtype='PCM_16')
    print(f'wolf_visit_pause.wav: {len(visit_pause)/SR:.3f}s rms={rms(visit_pause):.4f} (ref={rms(sf.read(GAME_DIR / "wolf_visit.wav")[0]):.4f})', flush=True)

    # Render Farewell pause (soft meadow piano+harp + soft farewell bars 100..130)
    e.parts = saved_parts
    dry_f = sum(e.voice(n) for n in e.parts)
    wet_f = felt_warmth(dry_f + 0.36 * e.room(dry_f), cutoff_hz=2100.0, shelf_db=-5.0)
    # Add soft meadow piano+harp return just like dawn_music_wolf_meeting.py (no flute/strings/pizz!)
    meadow_soft = np.zeros((e.N, 2), dtype=np.float32)
    for stem_name, g_s in [('pulse', 0.65), ('melody', 0.68), ('harp', 0.55)]:
        sx, r = sf.read(GAME_DIR / f'{stem_name}.wav', dtype='float32')
        assert r == SR
        st = at(100) - at(30)
        ln = at(54)
        env_m = np.interp(np.arange(ln), [0, at(27), at(30), at(32), at(52), ln - 1], [0, 0, 0.78, 1, 1, 0])[:, None]
        meadow_soft[st:st + ln] += sx[:ln] * env_m * g_s
    farewell_full = wet_f * 0.56 + felt_warmth(meadow_soft, cutoff_hz=2300.0, shelf_db=-4.5) * 0.72
    farewell_full[-SR:] *= np.linspace(1, 0, SR)[:, None]
    leave = farewell_full[at(100) - head:].copy()
    leave[:head] *= np.linspace(0, 1, head)[:, None]
    leave = np.pad(leave, ((round(4 * beat * SR), 0), (0, 0)))

    # Match exact length of wolf_farewell.wav
    ref_fw, _ = sf.read(GAME_DIR / 'wolf_farewell.wav', dtype='float32')
    if len(leave) > len(ref_fw):
        leave = leave[:len(ref_fw)]
    elif len(leave) < len(ref_fw):
        leave = np.pad(leave, ((0, len(ref_fw) - len(leave)), (0, 0)))
    farewell_pause = calibrate_to_ref(leave, GAME_DIR / 'wolf_farewell.wav', db_offset=-4.2)
    sf.write(GAME_DIR / 'wolf_farewell_pause.wav', farewell_pause, SR, subtype='PCM_16')
    print(f'wolf_farewell_pause.wav: {len(farewell_pause)/SR:.3f}s rms={rms(farewell_pause):.4f}', flush=True)

    save_preview_transition(GAME_DIR / 'wolf_visit.wav', visit_pause, 'Preview_FirstMeeting_Pause.mp3', 10.0, 22.0)


def build_second_morning_and_chase_pause():
    """Build wolf_reunion_pause.wav, wolf_accel_pause.wav (chase!), and wolf_landing_pause.wav."""
    em = (40, 55, 59)
    c = (36, 55, 60)
    am = (45, 57, 60)
    b_ch = (35, 54, 63)
    g = (43, 55, 59)
    d_ch = (38, 54, 57)

    # --- 1. WOLF REUNION PAUSE (116 BPM) ---
    beat = 60.0 / 116.0
    e.beats = 0.32 + beat * np.arange(160)
    e.N = round((0.32 + beat * 116 + 2.5) * SR)

    def at(q):
        return round((0.32 + q * beat) * SR)

    e.parts = {n: [] for n in ('Piano L', 'Piano R', 'Harp')}

    def note(n, q, k, d, v):
        e.parts[n].append((q, k, d, v))

    def phrase(n, q, events, v):
        for t, k, d in events:
            note(n, q + t, k, d, v * (0.78 if d < 0.46 else 1.0))

    # Gentle pickup (beats 30..35)
    note('Piano L', 30.0, 40, 2.8, 0.075)
    note('Harp', 30.0, 59, 1.8, 0.056)
    note('Harp', 31.5, 64, 1.6, 0.050)
    note('Piano L', 34.02, 55, 0.9, 0.068)
    note('Piano L', 34.04, 59, 0.9, 0.058)
    note('Harp', 35.02, 59, 1.6, 0.052)

    road_reunion = [em, c, em, c, g, d_ch, am, b_ch, em, c, am, b_ch, em, c, g, d_ch]
    for i, (bass, lo, hi) in enumerate(road_reunion):
        q = 36 + 4 * i
        note('Piano L', q, bass, 2.3, 0.115)
        note('Piano L', q + 1.03, lo, 0.85, 0.060)
        note('Piano L', q + 1.06, hi, 0.85, 0.050)
        if i not in (3, 7, 11, 15):
            note('Piano L', q + 3.03, lo, 0.65, 0.044)
        # Delicate Harp arpeggio replacing spiccato Violas, Inner strings & Pizzicato!
        note('Harp', q + 0.02, bass + 12, 2.0, 0.050)
        note('Harp', q + 1.50, lo, 1.6, 0.044)
        note('Harp', q + 2.50, hi, 1.6, 0.048)

    # Preserve Little Red's piano themes & gently hand flute/wolf gaps to Piano R + Harp
    red = [(0, 71, 0.55), (0.5, 76, 1.4), (2, 76, 0.55), (2.5, 79, 1.3)]
    phrase('Piano R', 39.5, red[:3], 0.132)
    phrase('Piano R', 47.5, red, 0.132)
    phrase('Piano R', 52.0, [(0, 79, 1.4), (1.5, 78, 0.5), (2, 74, 1.5), (4, 69, 0.8), (5, 74, 1.85)], 0.132)
    # Wolf reply softly echoed on Harp
    phrase('Harp', 60.0, [(0, 67, 1.1), (1, 64, 0.7), (1.5, 60, 1.1), (2.5, 59, 0.7), (3, 60, 1.1)], 0.064)
    phrase('Piano R', 63.5, [(0, 72, 0.5), (0.5, 71, 1.4), (2, 66, 0.68), (3, 63, 1.0)], 0.118)
    phrase('Piano R', 71.5, red, 0.125)
    # Flute bars 76-83 gently voiced on Piano R + Harp
    fl_reunion = [(0, 76, 1.3), (1.5, 72, 0.5), (2, 69, 1.6), (4, 71, 1.25), (5.5, 66, 0.5), (6, 63, 1.35)]
    phrase('Piano R', 76.0, fl_reunion, 0.112)
    phrase('Harp', 76.0, fl_reunion, 0.052)
    phrase('Piano R', 87.5, red, 0.130)
    phrase('Piano R', 93.5, [(0, 71, 0.5), (0.5, 74, 1.15), (2, 71, 0.5), (2.5, 69, 1.4), (4.5, 66, 1.5)], 0.110)

    dry = sum(e.voice(n) for n in e.parts)
    mix = felt_warmth(dry + 0.36 * e.room(dry), cutoff_hz=2100.0, shelf_db=-5.2)
    mix = mix + music_box_layer(e.parts['Piano R'], e.sec, len(mix), seed=43, gain=0.020)

    start = at(30) - round(0.16 * SR)
    loop = round(6 * beat * SR)
    end = start + loop + round(64 * beat * SR)
    cue = mix[start:end].copy()
    cue[:round(0.16 * SR)] *= np.linspace(0, 1, round(0.16 * SR))[:, None]
    n = 2 * SR
    cue[loop:loop + n] += mix[end:end + n] * np.linspace(1, 0, n)[:, None]
    fade = round(0.16 * SR)
    w = np.linspace(0, 1, fade)[:, None]
    cue[loop - fade:loop] = cue[loop - fade:loop] * (1 - w) + cue[-fade:] * w

    reunion_pause = calibrate_to_ref(cue, GAME_DIR / 'wolf_reunion.wav', db_offset=-4.0)
    sf.write(GAME_DIR / 'wolf_reunion_pause.wav', reunion_pause, SR, subtype='PCM_16')
    print(f'wolf_reunion_pause.wav: {len(reunion_pause)/SR:.3f}s rms={rms(reunion_pause):.4f}', flush=True)

    # --- 2. WOLF CHASE LOOP (132 BPM) — FULL INSTRUMENT SWAP: Drums/Strings/Bassoon -> Felt Piano + Harp + Music Box! ---
    beat1 = 60.0 / 132.0
    e.beats = 0.32 + beat1 * np.arange(160)
    e.N = round((0.32 + beat1 * 100 + 3.0) * SR)
    e.parts = {n: [] for n in ('Piano L', 'Piano R', 'Harp')}

    road_run = [em, c, em, c, g, d_ch, am, b_ch, em, c, am, b_ch, em, c, am, b_ch]
    for i, (root, lo, hi) in enumerate(road_run):
        q = 8 + i * 4
        # Calm breathing Felt Piano bass & open chord (replaces Bass drum, Timpani, Cellos, Pizzicato!)
        note('Piano L', q, root, 3.6, 0.112)
        note('Piano L', q + 1.02, lo, 2.2, 0.058)
        note('Piano L', q + 2.50, hi, 1.4, 0.052)
        # Flowing Harp arpeggio (replaces rushing Violas spiccato!)
        note('Harp', q + 0.00, root + 12, 2.4, 0.058)
        note('Harp', q + 1.00, lo, 2.0, 0.048)
        note('Harp', q + 2.00, hi, 2.0, 0.052)
        note('Harp', q + 3.00, root + 24 if root <= 43 else lo + 12, 1.6, 0.042)
        # Quiet Harp echo of the Bassoon D9 chase motif (one octave up, fragile & haunting)
        if i in (0, 4, 8, 12):
            for dt_q, k, dur in [(0, 71, 1.0), (1, 72, 0.5), (1.5, 71, 0.95), (2.5, 67, 1.3)]:
                note('Harp', q + dt_q, k, dur, 0.072)
        if i in (1, 9, 13):
            for dt_q, k, dur in [(0, 64, 1.4), (1.5, 67, 0.6), (2, 72, 1.6)]:
                note('Harp', q + dt_q, k, dur, 0.062)
        if i in (3, 7, 11, 15):
            note('Harp', q + 2, 67 if i == 3 else 66, 0.9, 0.058)
            note('Harp', q + 3, 64 if i == 3 else 63, 1.0, 0.064)

    # Re-voice the urgent chase Violins onto intimate Felt Piano R (+ subtle Music Box halo!)
    for i, keys in enumerate([(71, 72, 71, 67), (71, 69, 67, 64), (71, 72, 71, 67), (69, 66, 63, 66)]):
        q = 8 + 16 * i
        phrase('Piano R', q, [
            (0, keys[0], 3.7), (4, keys[1], 3.5), (8, keys[2], 1.6),
            (9.5, keys[3], 2.4), (12, 64 if i == 0 else 63, 3.4),
        ], 0.118 if i < 2 else 0.130)

    def circle_run(x):
        begin = round((0.32 + 8 * beat1) * SR)
        size = round(64 * beat1 * SR)
        y = x[begin:begin + size].copy()
        y[:SR * 2] += x[begin + size:begin + size + SR * 2] * np.linspace(1, 0, SR * 2)[:, None]
        y[-SR:] += x[begin - SR:begin]
        return y

    dry_r = sum(e.voice(n) for n in e.parts)
    wet_r = felt_warmth(dry_r + 0.36 * e.room(dry_r), cutoff_hz=2050.0, shelf_db=-5.5)
    wet_r = wet_r + music_box_layer(e.parts['Piano R'], e.sec, len(wet_r), seed=59, gain=0.028)
    run_pause = circle_run(wet_r)

    # --- 3. WOLF ACCEL BRIDGE (4 beats 116 -> 132 BPM, exact same math as dawn_music_accel.py!) ---
    pre = 0.72
    duration = 480.0 / (116.0 + 132.0)
    slope = 16.0 / duration

    def at_accel(q):
        return 120.0 * q / (116.0 + np.sqrt(116.0 ** 2 + 120.0 * slope * q))

    beat0 = 60.0 / 116.0
    grid = np.arange(160) - 8
    e.beats = np.array([
        0.32 + 8 * beat0 + (i * beat0 if i < 0 else at_accel(i) if i <= 4 else duration + (i - 4) * beat1)
        for i in grid
    ])
    e.N = round((e.sec(24) + 3.0) * SR)
    e.parts = {n: [] for n in ('Piano L', 'Piano R', 'Harp')}
    note('Piano L', 8, 47, 3.86, 0.105)
    note('Piano L', 8.05, 59, 3.70, 0.062)
    note('Piano R', 8, 66, 1.90, 0.088)
    note('Piano R', 10, 67, 1.38, 0.102)
    note('Piano R', 11.45, 66, 0.65, 0.090)
    for j, k in enumerate([54, 59, 62, 66]):
        note('Harp', 8 + j, k, 1.8, 0.055 + 0.006 * j)

    dry_a = sum(e.voice(n) for n in e.parts)
    wet_a = felt_warmth(dry_a + 0.36 * e.room(dry_a), cutoff_hz=2050.0, shelf_db=-5.5)
    start_a = round((e.sec(8) - pre) * SR)
    edge = round((pre + duration) * SR)
    layer = wet_a[start_a:start_a + edge + SR].copy()
    t_a = np.arange(len(layer)) / SR - pre
    # Match bridge gain to run_pause smoothly
    layer *= (rms(run_pause) * 0.88) / rms(layer[(t_a > 0) & (t_a < duration)])
    layer *= np.interp(t_a, [-0.11, 0, 0.42, 1.45, duration, duration + 0.36, duration + 0.97], [0, 0.46, 0.70, 1.0, 0.88, 0.32, 0])[:, None]

    n_splice = round(0.10 * SR)
    accel_raw = np.concatenate([layer[:edge], run_pause.copy(), run_pause])
    accel_raw[edge - n_splice:edge] += run_pause[-n_splice:] * np.linspace(0, 1, n_splice)[:, None]
    accel_raw[edge:edge + SR] += layer[edge:]

    accel_pause = calibrate_to_ref(accel_raw, GAME_DIR / 'wolf_accel.wav', db_offset=-4.8)
    sf.write(GAME_DIR / 'wolf_accel_pause.wav', accel_pause, SR, subtype='PCM_16')
    print(f'wolf_accel_pause.wav: {len(accel_pause)/SR:.3f}s rms={rms(accel_pause):.4f} (ref={rms(sf.read(GAME_DIR / "wolf_accel.wav")[0]):.4f})', flush=True)

    # --- 4. WOLF LANDING PAUSE (rail turn) ---
    e.beats = 0.32 + beat1 * np.arange(160)
    e.N = round((0.32 + beat1 * 32 + 3.0) * SR)
    e.parts = {n: [] for n in ('Piano L', 'Piano R', 'Harp')}
    phrase('Piano R', 8, [(0, 71, 1.6), (1.5, 72, 0.55), (2, 71, 3.0), (5, 67, 2.9), (8, 64, 5.4)], 0.122)
    note('Piano L', 8, 40, 3.9, 0.105)
    note('Piano L', 12, 36, 3.8, 0.098)
    note('Piano L', 16, 40, 5.5, 0.095)
    for dt_q, k, dur in [(0, 67, 2.2), (1.5, 60, 1.6), (2.0, 64, 2.2), (4.0, 67, 2.2), (6.0, 64, 2.8), (8.0, 59, 4.5)]:
        note('Harp', 8 + dt_q, k, dur, 0.062)
    dry_l = sum(e.voice(n) for n in e.parts)
    wet_l = felt_warmth(dry_l + 0.38 * e.room(dry_l), cutoff_hz=2050.0, shelf_db=-5.5)
    wet_l = wet_l + music_box_layer(e.parts['Piano R'], e.sec, len(wet_l), seed=71, gain=0.025)
    at8 = round((0.32 + 8 * beat1) * SR)
    at24 = round((0.32 + 24 * beat1) * SR)
    rail_p = wet_l[at8 - round(0.12 * SR):at24].copy()
    rail_p[-SR:] *= np.linspace(1, 0, SR)[:, None]
    ending_p = np.pad(rail_p, ((round((pre - 0.12) * SR), 0), (0, 0)))

    landing_pause = calibrate_to_ref(ending_p, GAME_DIR / 'wolf_landing.wav', db_offset=-4.5)
    sf.write(GAME_DIR / 'wolf_landing_pause.wav', landing_pause, SR, subtype='PCM_16')
    print(f'wolf_landing_pause.wav: {len(landing_pause)/SR:.3f}s rms={rms(landing_pause):.4f}', flush=True)

    save_preview_transition(GAME_DIR / 'wolf_accel.wav', accel_pause, 'Preview_WolfChase_Pause.mp3', 10.0, 22.0)


def build_vesper_pause():
    """Build afterglow_pause.wav, sunset_pause.wav, blue_hour_pause.wav, porch_pause.wav."""
    tempi = [100, 96, 86, 76]
    titles = ['afterglow', 'sunset', 'blue_hour', 'porch']
    lengths = [8, 16, 8, 16]
    G = (43, 55, 59)
    C = (36, 55, 64)
    D = (38, 54, 57)
    B = (47, 55, 62)
    E = (40, 55, 59)
    A = (45, 55, 60)
    CM = (36, 55, 63)
    F = (41, 53, 57)
    roads = [
        [G, D, C, B, A, E, C, D],
        [C, B, A, D, E, B, C, D, C, G, A, E, C, B, A, D],
        [E, C, CM, (46, 55, 62), (43, 55, 58), (41, 53, 57), (38, 53, 57), (40, 55, 60)],
        [
            F, (45, 53, 60), (46, 53, 58), (36, 52, 58), (38, 53, 57), (45, 52, 60), (43, 53, 58), (36, 52, 58),
            (46, 53, 58), (45, 53, 60), (43, 55, 58), (38, 53, 57), (46, 53, 58), (45, 53, 60), (43, 53, 58), (36, 52, 58),
        ],
    ]
    hook = [(q, k, d) for q, k, d, _v in title_phrases(8)[0]]
    reply = [
        (0, 76, 1.32), (1.52, 74, 0.41), (2, 71, 0.85), (3, 69, 1.42), (4.53, 71, 0.39),
        (5, 74, 0.87), (6, 72, 1.44), (7.5, 71, 0.45), (8, 67, 0.78), (9, 69, 2.14),
    ]

    p = 'Piano R'
    l = 'Piano L'
    hp = 'Harp'

    for i, road in enumerate(roads):
        score = {}

        def note(n, b, t, k, d, v):
            score.setdefault(n, []).append((3 * b + t, k, d, v))

        def sing(n, b, notes, v, shift=0):
            for q, k, d in notes:
                note(n, b, q, k + shift, d, v * (0.69 if d < 0.5 else 0.89 if d < 1 else 1.0))

        # Intimate left-hand Piano (gentler, sparser) + whisper Harp harmony on bars 0..len
        for b, (bass, lo, hi) in enumerate(road):
            strength = [0.132, 0.136, 0.118, 0.105][i]
            if i == 3:
                strength *= [1, 0.93, 0.96, 0.89, 0.95, 0.91, 0.86, 0.82][b % 8]
            note(l, b, 0, bass, [1.85, 2.05, 2.45, 2.60][i], strength)
            for j, k in enumerate([lo, hi]):
                if i < 3 or b % 4 != 3:
                    note(l, b, 1.02 + 0.025 * j, k, 0.82 if i < 2 else 0.95 if i == 3 else 1.55, 0.54 * strength)
                if i == 3 and b % 4 == 3:
                    note(l, b, 1.02 + j * 0.025, k, 1.38, 0.50 * strength)
            if i < 3:
                # Subtle harp chord color replacing cellos/strings/pizzicato
                note(hp, b, 0.02, lo, 2.1, 0.042 if i == 1 else 0.036)
                if b % 2 == 0:
                    note(hp, b, 2.00, hi, 1.6, 0.032)

        if i == 0:  # afterglow: Flute -> Harp + soft Piano whisper
            sing(p, 0, [
                (0, 71, 1.25), (1.5, 69, 0.48), (2, 67, 0.85), (3, 69, 1.75), (5, 62, 0.82),
                (6, 64, 1.48), (7.5, 67, 0.44), (8, 72, 0.85), (9, 71, 2.2),
            ], 0.205)
            fl_notes = [
                (0, 72, 1.38), (1.5, 71, 0.48), (2, 69, 0.92), (3, 67, 2.4), (6, 64, 1.42),
                (7.5, 67, 0.48), (8, 72, 0.85), (9, 69, 1.45), (10.54, 66, 0.88),
            ]
            sing(hp, 4, fl_notes, 0.095)
            sing(p, 4, fl_notes, 0.145)
        elif i == 1:  # sunset: Soaring Violins -> Delicate Harp + Felt Piano!
            sing(p, 0, hook[:8] + [(6, 76, 1.28), (7.5, 72, 0.44), (8, 69, 0.88), (9, 74, 2.15)], 0.208)
            sing(hp, 4, reply, 0.092)
            sing(p, 4, [
                (0, 64, 1.65), (2, 67, 0.86), (3, 62, 1.3), (5, 67, 0.69), (6, 64, 1.65),
                (8, 67, 0.7), (9, 66, 1.31), (10.55, 62, 0.44), (11, 67, 0.78),
            ], 0.140)
            vn_call = [
                (0, 71, 0.95), (1, 76, 1.95), (3, 79, 1.48), (4.55, 78, 0.45), (5, 74, 0.88),
                (6, 76, 2.2), (8.5, 74, 0.48), (9, 71, 2.4),
            ]
            sing(hp, 8, vn_call, 0.095)
            sing(p, 8, [
                (0, 67, 1.43), (1.52, 72, 0.92), (3, 71, 1.35), (4.5, 81, 0.25), (4.76, 79, 0.23),
                (5, 78, 0.44), (5.53, 74, 0.43), (6, 72, 1.5), (8, 69, 0.82), (9, 67, 1.92),
            ], 0.160)
            sing(p, 12, [
                (0, 76, 1.3), (1.5, 74, 0.44), (2, 72, 0.85), (3, 71, 1.65), (5, 67, 0.82),
                (6, 69, 1.32), (7.5, 71, 0.48), (8, 72, 0.80), (9, 69, 1.62), (11, 66, 0.75),
            ], 0.195)
        elif i == 2:  # blue_hour: Strip dark D9 Cellos & Violins -> pure Felt Piano + whisper Harp
            sing(p, 0, [
                (0, 71, 0.98), (1, 76, 1.7), (3, 76, 1.28), (4.5, 74, 0.50), (5, 72, 0.80),
                (6, 75, 1.9), (8, 72, 0.70), (9, 70, 2.2),
            ], 0.190)
            sing(p, 4, [
                (0, 70, 1.5), (1.5, 69, 0.45), (2, 67, 0.85), (3, 69, 1.8), (5, 65, 0.82),
                (6, 62, 1.6), (8, 65, 0.82), (9, 64, 2.35),
            ], 0.168)
        else:  # porch: Strip Cellos -> ultra-intimate felt solo Piano
            sing(p, 0, hook[:8] + [
                (6, 74, 1.35), (7.51, 72, 0.46), (8, 71, 0.78), (9, 69, 1.44), (10.5, 71, 0.42), (11, 74, 0.76),
            ], 0.175, -2)
            sing(p, 4, [
                (0, 69, 1.36), (1.52, 67, 0.42), (2, 65, 0.80), (3, 64, 1.42), (4.5, 65, 0.46),
                (5, 69, 0.84), (6, 70, 1.18), (7.5, 69, 0.40), (8, 65, 0.88), (9, 67, 1.75), (11, 64, 0.72),
            ], 0.165)
            sing(p, 8, [
                (0, 69, 0.95), (1, 74, 1.52), (2.56, 74, 0.40), (3, 77, 1.42), (4.5, 76, 0.46),
                (5, 72, 0.84), (6, 70, 1.44), (7.5, 69, 0.42), (8, 67, 0.82), (9, 69, 1.68), (11, 65, 0.76),
            ], 0.180)
            sing(p, 12, [
                (0, 74, 1.42), (1.54, 72, 0.40), (2, 70, 0.84), (3, 69, 1.48), (4.5, 67, 0.42),
                (5, 65, 0.84), (6, 62, 0.88), (7, 65, 0.90), (8, 70, 0.86), (9, 67, 1.52),
                (10.56, 64, 0.42), (11, 67, 0.74),
            ], 0.155)

        bpm = tempi[i]
        count = 3 * lengths[i]
        e.parts = score
        e.beats = 0.24 + np.arange(count + 15) * 60.0 / bpm
        n = round(count * 60.0 / bpm * SR)
        e.N = n + 4 * SR
        dry = np.zeros((e.N, 2), 'f')
        bus = dry.copy()
        for name in e.parts:
            a = e.voice(name)
            dry += a
            bus += a * e.settings[name][3]
        x = felt_warmth(dry + e.room(bus) * 1.18, cutoff_hz=2100.0, shelf_db=-5.0)
        if i == 1:
            # Tiny crystal shimmer on sunset's harp violin-replacement phrases
            x = x + music_box_layer(score.get(hp, []), e.sec, len(x), seed=83, gain=0.018)
        tail = x[n:].copy()
        tail[-SR:] *= np.linspace(1, 0, SR)[:, None]
        x = x[:n].copy()
        x[:len(tail)] += tail

        db_drop = [-4.0, -4.2, -3.8, -3.6][i]
        y = calibrate_to_ref(x, GAME_DIR / f'{titles[i]}.wav', db_offset=db_drop)
        out_wav = GAME_DIR / f'{titles[i]}_pause.wav'
        sf.write(out_wav, y, SR, subtype='PCM_16')
        print(f'{out_wav.name}: {len(y)/SR:.3f}s rms={rms(y):.4f} seam={float(np.max(np.abs(y[0]-y[-1]))):.5f}', flush=True)
        if titles[i] == 'sunset':
            save_preview_transition(GAME_DIR / 'sunset.wav', y, 'Preview_Sunset_Pause.mp3', 8.0, 20.0)


def main():
    build_first_meeting_pause()
    build_second_morning_and_chase_pause()
    build_vesper_pause()
    print('ALL ACT 1 PAUSE STEMS BUILT SUCCESSFULLY', flush=True)


if __name__ == '__main__':
    main()
