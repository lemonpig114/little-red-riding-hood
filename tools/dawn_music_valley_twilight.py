"""Whiteflower Valley Option B — Twilight (HP == 1) Stems & Game Export.
84 BPM, 6/8, E minor / G major. Synced sample-for-sample to the 24-bar (51.429s) Valley-V2 loops!

Architecture (2 new phase-locked WAVs for Godot):
1. godot_project/valley/music/twilight.wav:
   - Dimmed dusk Explore bed (1950 Hz soft low-pass, -1.6 dB)
   - Lonely singing Lament Cello + cold Dusk Pedal + fragile Dusk Violin Veil + dark Dusk Breath
   - Sparse, gentle out-of-combat pocketwatch pulse (ONLY bar downbeats every 2.14s, ~8.5 dB softer!)
2. godot_project/valley/music/twilight_watch.wav:
   - Extra combat pocketwatch ticks (reinforces beat 0 up to crisp combat presence + adds beat 3 tock
     every 1.07s + subtle beat 4.5 mechanical catches), driven by twilight_blend * skirmish_blend.

Result in game:
- Twilight COMBAT (twilight + skirmish + twilight_watch): crisp unfiltered fast strings racing
  against the full 1.07s antique pocketwatch tick-tock & dark cello anchor.
- Post-combat Twilight EXPLORE (twilight alone): fast strings AND extra combat ticks fade away
  together, leaving dimmed lantern piano, lonely cello lament, and a faint, sparse 2.14s tick.
- F-Heal back to daylight: twilight crossfades cleanly back to bright explore.wav.
- ESC Pause / M Map: seamlessly crossfades into pause.wav (Ender Lilies style).

Run: py -X utf8 tools/dawn_music_valley_twilight.py
"""
from pathlib import Path
from dawn_music_stag import m, np, sf, levels, subprocess, mido, midi_track, extend, credit
from dawn_music_valley_ideas import VAL_CH, midi_to_hz, SR, BPM, BAR_SEC
from dawn_music_valley_v2 import PROG_24, wrap_seamless_loop

ROOT = Path(__file__).resolve().parent.parent
V2_DIR = m.base / 'stag' / 'Valley-V2'
CLOCK_DIR = ROOT / 'sfx_library_raw' / 'bed_clock'
OUT = m.base / 'stag' / 'Valley-Twilight'
OUT.mkdir(parents=True, exist_ok=True)
GAME_MUSIC_DIR = ROOT / 'godot_project' / 'valley' / 'music'
GAME_MUSIC_DIR.mkdir(parents=True, exist_ok=True)

# Acoustic tracks for the Twilight layer (rendered in REAPER)
TWILIGHT_MIX = [
    ('LR3Celli',  'LamentCello', 42, -.16, -0.2,  60, .02, .16, .38),  # 0: Singing mournful low-mid cello lament
    ('LR3Celli',  'DuskPedal',   42,  .12, -2.2,  35, .00, .18, .36),  # 1: Deep cold twilight bass drone
    ('LR3First',  'DuskVeil',    48,  .24, -2.6, 240, .00, .24, .52),  # 2: Fragile high weeping harmonic sighs
]


def load_ogg_at_sr(path: Path, sr: int) -> np.ndarray:
    raw = subprocess.check_output([
        'ffmpeg', '-nostdin', '-loglevel', 'error', '-i', str(path),
        '-f', 'f32le', '-ar', str(sr), '-ac', '2', '-',
    ])
    return np.frombuffer(raw, dtype='<f4').reshape(-1, 2).astype(np.float64)


def cut_transient(src: np.ndarray, lo: float, hi: float, lead: float, tail: float):
    a, b = round(lo * SR), round(hi * SR)
    peak = a + int(np.argmax(np.abs(src[a:b]).max(axis=1)))
    left = min(peak, round(lead * SR))
    x = src[peak - left:peak + round(tail * SR)].copy()
    x -= x.mean(axis=0)
    edge = min(left // 2, 48)
    if edge > 1:
        x[:edge] *= np.linspace(0.0, 1.0, edge)[:, None]
    rel = min(round(0.028 * SR), len(x) // 3)
    if rel > 1:
        x[-rel:] *= np.linspace(1.0, 0.0, rel)[:, None]
    x /= (np.abs(x).max() + 1e-9)
    return x, left


def filter_watch_audio(buf: np.ndarray, tag: str) -> np.ndarray:
    raw_w = m.tmp / f'twilight_watch_{tag}_raw.wav'
    filt_w = m.tmp / f'twilight_watch_{tag}_filt.wav'
    sf.write(raw_w, buf, SR, subtype='PCM_24')
    subprocess.run([
        'ffmpeg', '-loglevel', 'error', '-y', '-i', str(raw_w),
        '-af', 'highpass=f=280,lowpass=f=4800,equalizer=f=2300:width_type=q:w=1.3:g=3.0,equalizer=f=3900:width_type=q:w=1.2:g=-1.5',
        '-c:a', 'pcm_s24le', str(filt_w),
    ], check=True)
    out_arr, _ = sf.read(filt_w)
    if len(out_arr) < len(buf):
        out_arr = np.pad(out_arr, ((0, len(buf) - len(out_arr)), (0, 0)))
    return out_arr[:len(buf)]


def synth_watch_and_dusk(prog):
    """Build split pocketwatch tracks (sparse soft calm vs extra combat ticks) + dark dusk sub-breath."""
    num_bars = len(prog)
    total_sec = num_bars * BAR_SEC + 3.0
    n_samples = round(total_sec * SR)
    e_sec = BAR_SEC / 6.0  # 0.357143s per eighth; 3 eighths = 1.071429s; 1 bar = 2.142857s

    clock_src = load_ogg_at_sr(CLOCK_DIR / 'Clock_ticking.ogg', SR)
    watch_src = load_ogg_at_sr(CLOCK_DIR / 'Watch_tick.ogg', SR)
    watch_glint = cut_transient(watch_src, 0.0, 0.045, 0.010, 0.075)
    teeth = [cut_transient(clock_src, i + 0.104, i + 0.154, 0.008, 0.062) for i in range(18)]
    catches = [cut_transient(clock_src, i + 0.075, i + 0.104, 0.005, 0.018) for i in range(18)]

    calm_watch = np.zeros((n_samples, 2), dtype=np.float64)
    combat_watch = np.zeros((n_samples, 2), dtype=np.float64)

    def place_hit(target, sample_pair, sec, gain, pan):
        x, piv = sample_pair
        st = round(sec * SR) - piv
        if st < 0 or st + len(x) > n_samples:
            return
        mono = x.mean(axis=1)
        lg = np.cos((pan + 1.0) * np.pi * 0.25)
        rg = np.sin((pan + 1.0) * np.pi * 0.25)
        target[st:st + len(x), 0] += mono * gain * lg
        target[st:st + len(x), 1] += mono * gain * rg

    # Split ratio on beat 0: 0.36 stays gently in calm twilight (once every 2.14s, ~-8.8 dB quieter!),
    # while 0.64 + all beat-3 tocks + subtle beat-4.5 catches live in combat_watch (so sum = 100% approved combat mix!).
    CALM_SHARE = 0.36
    COMBAT_SHARE = 1.0 - CALM_SHARE

    for b in range(num_bars):
        j1 = (b * 5 + 2) % 18
        j2 = (b * 7 + 9) % 18
        t_tick = (b * 6 + 0.0) * e_sec
        t_tock = (b * 6 + 3.0) * e_sec

        # Beat 0 TICK: gentle share stays in calm twilight (sparse 2.14s pulse), crisp share enters during combat
        place_hit(calm_watch, teeth[j1], t_tick, 0.31 * CALM_SHARE, -0.14)
        place_hit(calm_watch, watch_glint, t_tick + 0.002, 0.16 * CALM_SHARE * 0.85, -0.09)

        place_hit(combat_watch, teeth[j1], t_tick, 0.31 * COMBAT_SHARE, -0.16)
        place_hit(combat_watch, watch_glint, t_tick + 0.002, 0.16 * (1.0 - CALM_SHARE * 0.85), -0.10)

        # Beat 3 TOCK (1.071s): combat-only so out-of-combat ticking is half as frequent AND much calmer!
        place_hit(combat_watch, teeth[j2], t_tock, 0.22, 0.16)
        place_hit(combat_watch, catches[j2], t_tock - 0.014, 0.068, 0.14)

        # Beat 4.5 subtle escapement catch in B & C: combat-only
        if b >= 8 and b % 2 == 1:
            place_hit(combat_watch, catches[(j1 + 4) % 18], (b * 6 + 4.5) * e_sec, 0.058, -0.08)

    calm_filt = filter_watch_audio(calm_watch, 'calm')
    combat_filt = filter_watch_audio(combat_watch, 'combat')

    # Dark, cold twilight sub-breath
    dusk = np.zeros((n_samples, 2), dtype=np.float64)
    t_all = np.arange(n_samples) / SR
    slow_l = 0.80 + 0.20 * np.sin(2 * np.pi * 0.11 * t_all)
    slow_r = 0.80 + 0.20 * np.sin(2 * np.pi * 0.11 * t_all + 1.4)
    for b, ch_key in enumerate(prog):
        bass_k, _, _, _ = VAL_CH[ch_key]
        sub_k = bass_k - 12 if bass_k >= 40 else bass_k
        f_root = midi_to_hz(sub_k)
        f_fifth = midi_to_hz(sub_k + 7)
        f_oct = midi_to_hz(sub_k + 12)
        s0 = round(b * BAR_SEC * SR)
        s1 = min(n_samples, s0 + round((BAR_SEC + 0.90) * SR))
        seg_n = s1 - s0
        tt = np.arange(seg_n) / SR
        atk = min(seg_n, round(0.70 * SR))
        rel = min(seg_n, round(0.90 * SR))
        env = np.ones(seg_n)
        env[:atk] = 0.5 - 0.5 * np.cos(np.pi * np.linspace(0, 1, atk))
        env[-rel:] = 0.5 + 0.5 * np.cos(np.pi * np.linspace(0, 1, rel))

        sl = 0.58 * np.sin(2 * np.pi * f_root * tt) + 0.22 * np.sin(2 * np.pi * f_fifth * 0.9988 * tt) + 0.12 * np.sin(2 * np.pi * f_oct * 1.0014 * tt)
        sr_ = 0.58 * np.sin(2 * np.pi * f_root * tt) + 0.22 * np.sin(2 * np.pi * f_fifth * 1.0012 * tt) + 0.12 * np.sin(2 * np.pi * f_oct * 0.9986 * tt)
        dusk[s0:s1, 0] += sl * env * 0.088
        dusk[s0:s1, 1] += sr_ * env * 0.088
    dusk[:, 0] *= slow_l
    dusk[:, 1] *= slow_r

    calm_out = OUT / 'twilight_watch_calm.wav'
    combat_out = OUT / 'twilight_watch_combat.wav'
    dusk_out = OUT / 'twilight_dusk_pad.wav'
    for p, arr in [(calm_out, calm_filt), (combat_out, combat_filt), (dusk_out, dusk)]:
        sf.write(p, arr, SR, subtype='PCM_24')
        (m.tmp / p.name).write_bytes(p.read_bytes())
    return calm_out, combat_out, dusk_out


def build_twilight_tracks():
    """24-bar lonely elegiac low-mid cello lament + cold low pedal + fragile dusk violin sighs."""
    tr = [[] for _ in TWILIGHT_MIX]

    LAMENT = {
        0:  [(0.0, 59, 3.0, 60), (3.0, 55, 2.8, 52)],
        1:  [(0.0, 54, 3.0, 58), (3.0, 57, 1.5, 52), (4.5, 54, 1.4, 48)],
        2:  [(0.0, 55, 2.8, 56), (3.0, 59, 2.8, 62)],
        3:  [(0.0, 55, 3.0, 58), (3.0, 50, 2.8, 50)],
        4:  [(0.0, 52, 2.0, 56), (2.0, 55, 2.0, 58), (4.0, 59, 1.9, 64)],
        5:  [(0.0, 54, 3.0, 62), (3.0, 50, 2.8, 52)],
        6:  [(0.0, 52, 2.8, 58), (3.0, 48, 2.8, 52)],
        7:  [(0.0, 54, 2.8, 60), (3.0, 52, 2.9, 50)],
        8:  [(0.0, 52, 2.0, 60), (2.0, 55, 2.0, 64), (4.0, 59, 1.9, 68)],
        9:  [(0.0, 57, 3.0, 66), (3.0, 54, 2.8, 58)],
        10: [(0.0, 50, 2.0, 56), (2.0, 54, 2.0, 62), (4.0, 55, 1.9, 66)],
        11: [(0.0, 59, 2.8, 68), (3.0, 54, 1.5, 58), (4.5, 52, 1.4, 52)],
        12: [(0.0, 55, 2.0, 62), (2.0, 52, 1.5, 56), (3.5, 60, 2.4, 70)],
        13: [(0.0, 59, 2.0, 68), (2.0, 57, 1.5, 62), (3.5, 54, 2.4, 58)],
        14: [(0.0, 54, 3.0, 64), (3.0, 50, 1.5, 56), (4.5, 54, 1.4, 58)],
        15: [(0.0, 55, 1.8, 62), (1.8, 54, 1.4, 56), (3.2, 52, 2.7, 52)],
        20: [(0.0, 52, 3.0, 56), (3.0, 55, 2.8, 52)],
        21: [(0.0, 55, 3.0, 58), (3.0, 59, 2.8, 54)],
        22: [(0.0, 57, 3.0, 60), (3.0, 52, 2.8, 52)],
        23: [(0.0, 54, 2.8, 58), (3.0, 50, 1.6, 52), (4.6, 47, 1.3, 48)],
    }

    VEIL = {
        2:  [(0.5, 83, 5.2, 42)],
        5:  [(0.5, 78, 5.2, 40)],
        7:  [(0.5, 79, 2.5, 38), (3.0, 78, 2.7, 34)],
        11: [(0.5, 83, 2.8, 46), (3.5, 79, 2.3, 40)],
        15: [(0.5, 83, 2.5, 44), (3.0, 78, 2.8, 38)],
        16: [(0.2, 83, 2.8, 48), (3.0, 79, 2.8, 44)],
        17: [(0.2, 78, 3.0, 46), (3.2, 74, 2.6, 40)],
        18: [(0.2, 79, 2.8, 46), (3.0, 83, 2.8, 50)],
        19: [(0.2, 81, 1.8, 46), (2.0, 79, 1.8, 42), (3.8, 74, 2.1, 38)],
        23: [(0.5, 78, 5.0, 42)],
    }

    for b in range(24):
        def add(i, t, k, d, v):
            tr[i].append((b * 6 + t, k, d, max(14, min(100, round(v)))))

        ch_key = PROG_24[b]
        bass_k, _, _, _ = VAL_CH[ch_key]

        for t, k, d, v in LAMENT.get(b, []):
            add(0, t + 0.02, k, d * 0.96, v)

        pedal_k = bass_k if bass_k <= 43 else bass_k - 12
        add(1, 0.0, pedal_k, 5.85, 52 if 8 <= b < 16 else 44)

        for t, k, d, v in VEIL.get(b, []):
            add(2, t, k, d * 0.96, v)

    return tr


def render_twilight_core(tracks, patches, calm_watch_wav: Path, dusk_wav: Path):
    """Render Twilight acoustic strings + dusk pad + sparse soft calm watch in REAPER."""
    num_bars = 24
    length = num_bars * BAR_SEC
    mf = mido.MidiFile(ticks_per_beat=480)
    conductor = mf.add_track('Tempo')
    conductor.append(mido.MetaMessage('time_signature', numerator=6, denominator=8, clocks_per_click=36))
    conductor.append(mido.MetaMessage('set_tempo', tempo=mido.bpm2tempo(BPM), time=0))

    project = f'''<REAPER_PROJECT 0.1 "7.86/win64" 0
  TEMPO {BPM} 6 8
  ZOOM 14 0 0
  MASTER_VOLUME 1 0 -1 -1 1
  SAMPLERATE 32000 1 0
  <TEMPOENVEX
    ACT 1 -1
    PT 0.00000000 {BPM} 1 524294 0 1
  >
  <MASTERFXLIST
    SHOW 0
    BYPASS 0 0 0
    <JS "RedhoodInstruments/D9Ensemble" ""
      -20 1.15 40 165 3.8 0.80
    >
  >
'''
    sends = []
    for i, (inst, label, prog, pan, trim, hp, pres, room, send) in enumerate(TWILIGHT_MIX):
        ch = i
        track = mf.add_track(label)
        track.append(mido.Message('program_change', channel=ch, program=prog))
        events = []
        ends = {}
        for q, k, d, v in sorted(tracks[i], reverse=True):
            start = round(q * 240)
            end = min(round((q + d) * 240), ends.get(k, 999999))
            if end <= start:
                continue
            ends[k] = start
            events.extend([(start, k, v), (end, k, 0)])
        last = 0
        for tick, k, v in sorted(events):
            track.append(mido.Message('note_on' if v else 'note_off', channel=ch, note=k, velocity=v, time=tick - last))
            last = tick
        track.append(mido.MetaMessage('end_of_track', time=max(0, num_bars * 1440 - last)))
        item = midi_track(track, 480, 0, length + 2.8).replace('      MUTE 1 0\n', '').replace('MIDI · ', '')
        project += item.replace(
            '    <ITEM',
            f'''    VOLPAN 1 {pan} -1 -1 1
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/{patches[inst]}" ""
      >
      WAK 0 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/Stage" ""
        {trim} {hp} {pres} {room} 0
      >
      WAK 0 0
    >
    <ITEM''',
        ) + '\n'
        sends.append(f"    AUXRECV {i} 0 {send} 0 0 0 0 0 0 -1:U 0 -1 ''")

    total_wav_len = length + 2.6
    project += f'''  <TRACK
    NAME "CalmWatch"
    VOLPAN 0.90 0 -1 -1 1
    <ITEM
      POSITION 0.000000
      LENGTH {total_wav_len:.6f}
      LOOP 0
      NAME "CalmWatch"
      <SOURCE WAVE
        FILE "{calm_watch_wav.name}"
      >
    >
  >
'''
    sends.append(f"    AUXRECV {len(TWILIGHT_MIX)} 0 0.28 0 0 0 0 0 0 -1:U 0 -1 ''")

    project += f'''  <TRACK
    NAME "DuskBreath"
    VOLPAN 0.74 0 -1 -1 1
    <ITEM
      POSITION 0.000000
      LENGTH {total_wav_len:.6f}
      LOOP 0
      NAME "DuskBreath"
      <SOURCE WAVE
        FILE "{dusk_wav.name}"
      >
    >
  >
'''
    sends.append(f"    AUXRECV {len(TWILIGHT_MIX) + 1} 0 0.24 0 0 0 0 0 0 -1:U 0 -1 ''")

    project += (
        '  <TRACK\n    NAME "TwilightAir"\n    VOLPAN 1 0 -1 -1 1\n'
        + '\n'.join(sends)
        + '''
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/D9Chamber" ""
        0 1.98
      >
      WAK 0 0
    >
  >
>
'''
    )
    rpp_path = OUT / 'Valley-Twilight-Layer.rpp'
    rpp_path.write_text(project, encoding='utf8')
    mf.save(rpp_path.with_suffix('.mid'))
    m.render(rpp_path, 'valV2_twilight_core')
    wav = m.tmp / 'valV2_twilight_core.wav'
    toned = m.tmp / 'valV2_twilight_core_toned.wav'
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(wav), '-af', 'highshelf=f=3800:width_type=q:w=0.7:g=-2.4', '-c:a', 'pcm_s24le', str(toned)],
        check=True,
    )
    return toned


def render_combat_watch_stem(combat_watch_wav: Path):
    """Render the extra combat-only pocketwatch layer through the exact same REAPER chamber reverb!"""
    num_bars = 24
    length = num_bars * BAR_SEC
    total_wav_len = length + 2.6
    project = f'''<REAPER_PROJECT 0.1 "7.86/win64" 0
  TEMPO {BPM} 6 8
  ZOOM 14 0 0
  MASTER_VOLUME 1 0 -1 -1 1
  SAMPLERATE 32000 1 0
  <TEMPOENVEX
    ACT 1 -1
    PT 0.00000000 {BPM} 1 524294 0 1
  >
  <TRACK
    NAME "CombatWatch"
    VOLPAN 0.90 0 -1 -1 1
    <ITEM
      POSITION 0.000000
      LENGTH {total_wav_len:.6f}
      LOOP 0
      NAME "CombatWatch"
      <SOURCE WAVE
        FILE "{combat_watch_wav.name}"
      >
    >
  >
  <TRACK
    NAME "TwilightWatchAir"
    VOLPAN 1 0 -1 -1 1
    AUXRECV 0 0 0.28 0 0 0 0 0 0 -1:U 0 -1 ''
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/D9Chamber" ""
        0 1.98
      >
      WAK 0 0
    >
  >
>
'''
    rpp_path = OUT / 'Valley-Twilight-Watch.rpp'
    rpp_path.write_text(project, encoding='utf8')
    m.render(rpp_path, 'valV2_twilight_watch')
    wav = m.tmp / 'valV2_twilight_watch.wav'
    toned = m.tmp / 'valV2_twilight_watch_toned.wav'
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(wav), '-af', 'highshelf=f=3800:width_type=q:w=0.7:g=-2.4', '-c:a', 'pcm_s24le', str(toned)],
        check=True,
    )
    return toned


def make_dimmed_explore(exp_arr: np.ndarray) -> np.ndarray:
    """Create the subtly dusk-dimmed Explore bed (keeps piano Stag motif clear while softening bright shimmer)."""
    src = m.tmp / 'valV2_exp_for_dim.wav'
    dst = m.tmp / 'valV2_exp_dimmed.wav'
    sf.write(src, exp_arr, SR, subtype='PCM_24')
    subprocess.run([
        'ffmpeg', '-loglevel', 'error', '-y', '-i', str(src),
        '-af', 'lowpass=f=1950:poles=1,highshelf=f=2500:width_type=q:w=0.7:g=-4.5',
        '-c:a', 'pcm_s24le', str(dst),
    ], check=True)
    dimmed, _ = sf.read(dst)
    return dimmed[:len(exp_arr)] * (10 ** (-1.6 / 20.0))


def smooth_ramp(n: int, t0: float, t1: float, up: bool = True) -> np.ndarray:
    env = np.zeros(n, dtype=np.float64)
    i0, i1 = round(t0 * SR), round(t1 * SR)
    if up:
        env[i0:i1] = 0.5 - 0.5 * np.cos(np.pi * np.linspace(0.0, 1.0, max(1, i1 - i0)))
        env[i1:] = 1.0
    else:
        env[:i0] = 1.0
        env[i0:i1] = 0.5 + 0.5 * np.cos(np.pi * np.linspace(0.0, 1.0, max(1, i1 - i0)))
    return env


def main():
    exp_cal, sr_e = sf.read(V2_DIR / 'Valley-Explore-Loop.wav')
    skr_cal, sr_s = sf.read(V2_DIR / 'Valley-Skirmish-Layer-Loop.wav')
    assert sr_e == SR and sr_s == SR and len(exp_cal) == len(skr_cal)

    tr_twi = build_twilight_tracks()
    keys_by_inst = {}
    for j, info in enumerate(TWILIGHT_MIX):
        keys_by_inst.setdefault(info[0], set()).update(k for _, k, _, _ in tr_twi[j])
    patches = {inst: extend(inst, keys, 'ValTwi') for inst, keys in keys_by_inst.items()}

    calm_watch_wav, combat_watch_wav, dusk_wav = synth_watch_and_dusk(PROG_24)
    wav_core = render_twilight_core(tr_twi, patches, calm_watch_wav, dusk_wav)
    wav_cwatch = render_combat_watch_stem(combat_watch_wav)

    loop_sec = 24 * BAR_SEC
    core_loop = wrap_seamless_loop(wav_core, loop_sec)
    cwatch_loop = wrap_seamless_loop(wav_cwatch, loop_sec)
    assert len(core_loop) == len(exp_cal) and len(cwatch_loop) == len(exp_cal)

    # Calibrate twilight core to -21.7 LUFS (matching the approved pass 2 demo!)
    # and apply the exact same linear gain factor to combat_watch so their sum is bit-consistent!
    tmp_t = m.tmp / 'valV2_twi_core_loop.wav'
    sf.write(tmp_t, core_loop, SR, subtype='PCM_24')
    lu_t, pk_t, _ = levels(tmp_t)
    gain_t_db = min(-21.7 - lu_t, -4.5 - pk_t)
    scale_t = 10 ** (gain_t_db / 20.0)
    core_cal = core_loop * scale_t
    cwatch_cal = cwatch_loop * scale_t

    exp_dim = make_dimmed_explore(exp_cal)

    # ★ Game-ready Twilight stems (phase-locked 16-bit 32kHz stereo, 51.429s seamless loops!):
    #   twilight.wav       = dimmed Explore + Lament Cello + Dusk Pedal/Veil/Pad + sparse soft 2.14s tick
    #   twilight_watch.wav = extra combat ticking (re-adds crisp beat-0 + beat-3 tock + subtle catches)
    twilight_full_bed = exp_dim + core_cal
    pk_bed = float(np.max(np.abs(twilight_full_bed)))
    if pk_bed > 0.89:
        twilight_full_bed *= 0.89 / pk_bed
    sf.write(OUT / 'Valley-Twilight-Bed-Loop.wav', twilight_full_bed, SR, subtype='PCM_24')
    sf.write(OUT / 'Valley-Twilight-Watch-Loop.wav', cwatch_cal, SR, subtype='PCM_24')
    sf.write(GAME_MUSIC_DIR / 'twilight.wav', twilight_full_bed, SR, subtype='PCM_16')
    sf.write(GAME_MUSIC_DIR / 'twilight_watch.wav', cwatch_cal, SR, subtype='PCM_16')
    print(f'Exported Godot WAVs: twilight.wav ({levels(GAME_MUSIC_DIR / "twilight.wav")}), '
          f'twilight_watch.wav ({levels(GAME_MUSIC_DIR / "twilight_watch.wav")})', flush=True)

    def save_mp3(arr, name):
        tw = m.tmp / f'valTwi_{name}.wav'
        sf.write(tw, arr, SR, subtype='PCM_24')
        mp3 = OUT / f'{name}.mp3'
        subprocess.run(
            ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(tw), '-metadata', 'comment=' + credit, '-b:a', '320k', str(mp3)],
            check=True,
        )
        print(f'{name}.mp3: {levels(mp3)} dur={len(arr)/SR:.2f}s', flush=True)

    # Updated 60s gameplay demo reflecting the exact Godot mix:
    # 0:00-0:08 Morning -> 0:08-0:16.5 Normal Combat -> 0:16.5-0:31.5 Twilight Combat (full 1.07s watch!)
    # -> 0:31.5-0:48.0 Post-combat Twilight Explore (extra ticks fade away -> sparse soft 2.14s tick!)
    # -> 0:48.0-1:00 F-Heal Daylight!
    offset_bars = 4
    off_s = round(offset_bars * BAR_SEC * SR)
    demo_len = round(60.0 * SR)

    exp_2x = np.vstack([exp_cal, exp_cal, exp_cal])[off_s:off_s + demo_len]
    twi_2x = np.vstack([twilight_full_bed, twilight_full_bed, twilight_full_bed])[off_s:off_s + demo_len]
    skr_2x = np.vstack([skr_cal, skr_cal, skr_cal])[off_s:off_s + demo_len]
    cw_2x = np.vstack([cwatch_cal, cwatch_cal, cwatch_cal])[off_s:off_s + demo_len]

    env_skr = smooth_ramp(demo_len, 8.0, 10.0, up=True) * smooth_ramp(demo_len, 31.5, 35.0, up=False)
    env_twi = smooth_ramp(demo_len, 16.5, 18.5, up=True) * smooth_ramp(demo_len, 48.0, 50.6, up=False)

    demo = (
        exp_2x * (1.0 - env_twi[:, None])
        + twi_2x * env_twi[:, None]
        + skr_2x * env_skr[:, None]
        + cw_2x * (env_twi * env_skr)[:, None]
    )
    fd = round(2.5 * SR)
    demo[-fd:] *= np.linspace(1.0, 0.0, fd)[:, None]
    save_mp3(demo, 'Valley-Twilight-Demo')

    # Updated A/B Morning vs Post-Combat Twilight Explore Compare (showing the gentler, sparser ticking!)
    seg_n = round(8 * BAR_SEC * SR)
    gap_n = round(0.8 * SR)
    morn_seg = exp_cal[:seg_n].copy()
    twi_seg = twilight_full_bed[:seg_n].copy()
    ef = round(0.5 * SR)
    morn_seg[-ef:] *= np.linspace(1.0, 0.0, ef)[:, None]
    twi_seg[:ef] *= np.linspace(0.0, 1.0, ef)[:, None]
    twi_seg[-ef:] *= np.linspace(1.0, 0.0, ef)[:, None]
    cmp = np.vstack([morn_seg, np.zeros((gap_n, 2)), twi_seg])
    save_mp3(cmp, 'Valley-Twilight-Explore-Compare')


if __name__ == '__main__':
    main()
