"""Whiteflower Valley V2 — Ender Lilies-style Pause Arrangement (phase-locked 24-bar stem).
Synced sample-for-sample with explore.wav & skirmish.wav (84 BPM, 6/8, 24 bars = 51.42857s @ 32 kHz).
When the player pauses (ESC or M map):
  - Fast skirmish strings fade completely out.
  - Explore's soaring violin, wide string chords, heavy cello & flute crossfade seamlessly into:
    * Intimate felt-toned Piano (soft touch, sparser breathing accompaniment, mellow warm tone)
    * Delicate Concert Harp (replacing string chords + echoing the C-section Stag ghost)
    * Fragile Music-Box / Celesta reflections (gently voicing the B-section melody in place of soaring violin)
    * Whisper-soft misty sub-pad (~32% of explore's pad for unbroken Valley room continuity)
  - Calibrated ~3.3 dB quieter than explore.wav (~5.7 dB quieter than full skirmish).

Run: py -X utf8 tools/dawn_music_valley_pause.py
"""
from pathlib import Path
from dawn_music_stag import m, np, sf, levels, subprocess, line, extend, credit
from dawn_music_valley_ideas import VAL_CH, midi_to_hz, SR, BPM, BAR_SEC
from dawn_music_valley_v2 import (
    PROG_24,
    LEAD_24,
    CELLO_GHOST_C,
    GAME_MUSIC_DIR,
    out,
    render_stem,
    wrap_seamless_loop,
)

# Intimate pause instrumentation: Felt Piano + Delicate Concert Harp (stereo pair feel via wide room)
PAUSE_MIX = [
    ('StagA11Piano', 'FeltPiano',  0,  -.06, -1.2,  35, -.08, .18, .38),  # 0: Soft warm felt piano
    ('Harp',         'PauseHarp', 46,   .22, -1.0,  75,  .00, .20, .44),  # 1: Delicate harp arpeggios & ghost
]


def build_pause_tracks():
    """24-bar intimate piano + harp pause arrangement on the exact PROG_24 / LEAD_24 grid."""
    tr = [[] for _ in PAUSE_MIX]
    for b in range(24):
        def add(i, t, k, d, v):
            tr[i].append((b * 6 + t, k, d, max(14, min(88, round(v)))))

        ch_key = PROG_24[b]
        bass_k, pad_l, pad_r, arp = VAL_CH[ch_key]
        sec = 0 if b < 8 else (1 if b < 16 else 2)  # 0=A, 1=B, 2=C

        # 1. Soft breathing Felt Piano left-hand harmony (much sparser & gentler than explore)
        p_bass = bass_k if bass_k <= 42 else bass_k - 12
        if sec == 0:
            add(0, 0.00, p_bass, 5.6, 38)
            add(0, 0.04, arp[1], 4.8, 30)
            add(0, 3.00, arp[2], 2.8, 32)
        elif sec == 1:
            # Gentle rolling lullaby pulse replacing full orchestral drive
            add(0, 0.00, p_bass, 5.6, 42)
            add(0, 0.05, arp[1], 3.2, 34)
            add(0, 2.00, arp[2], 2.4, 30)
            add(0, 3.00, arp[3], 2.8, 36)
            add(0, 5.00, arp[2], 1.4, 26)
        else:
            # Whisper-quiet C glade chords
            add(0, 0.00, p_bass, 5.7, 34)
            add(0, 3.00, arp[2], 2.8, 28)

        # 2. Delicate Concert Harp replacing wide string chords & heavy cello
        if sec == 0:
            # Soft open harp shimmer on beats 1 and 4
            add(1, 0.02, arp[0], 3.6, 36)
            add(1, 1.50, arp[2], 2.8, 28)
            add(1, 3.02, arp[3], 3.2, 34)
            if b >= 4:
                add(1, 4.50, pad_r[1], 2.2, 26)
        elif sec == 1:
            # Flowing harp broken arpeggios under the music-box/piano melody
            harp_pat = [
                (0.00, arp[0], 3.4, 42),
                (1.00, arp[1], 2.6, 32),
                (2.00, arp[2], 2.6, 34),
                (3.00, arp[3], 3.2, 40),
                (4.00, pad_r[0], 2.4, 30),
                (5.00, pad_r[1], 2.2, 28),
            ]
            for t, k, d, v in harp_pat:
                add(1, t, k, d, v)
        else:
            if b < 20:
                # C bars 16-19: Harp gently echoes the 4-note Stag ghost an octave above the cello!
                for t, k, d in line(CELLO_GHOST_C[b - 16]):
                    add(1, t + 0.02, k + 12, max(2.2, d * 1.15), 44 if t in (0, 3) else 36)
                add(1, 0.00, arp[0], 4.2, 26)
            else:
                # C bars 20-23: Gentle harp breath leading back to bar 0
                add(1, 0.02, arp[0], 3.6, 32)
                add(1, 2.00, arp[2], 2.8, 26)
                add(1, 3.02, arp[3], 3.2, 30)

        # 3. Intimate Melody (Felt Piano + delicate Harp touches; NO violin, NO flute!)
        if not (sec == 2 and b < 20):
            for t, k, d in line(LEAD_24[b]):
                gate = 1.05 if d >= 3 else 0.96
                if sec == 0:
                    # A: Tender solo felt piano carrying the Stag motif
                    v_m = 52 if t in (0, 3) else 44
                    add(0, t, k, d * gate, v_m)
                elif sec == 1:
                    # B: Instead of soaring orchestral violin, Felt Piano (one octave warmer on peaks)
                    # + delicate Harp harmonic bell-tone carry the sunlit melody gently!
                    v_m = 48 if t in (0, 3) else 40
                    p_note = k - 12 if k >= 83 else k
                    add(0, t, p_note, d * gate, v_m)
                    if t in (0, 3) or d >= 2:
                        add(1, t + 0.015, k, max(2.0, d * 1.05), v_m - 2)
                else:
                    # C Bars 20-23: Sparse fragile piano whisper
                    v_m = 46 if t in (0, 3) else 38
                    add(0, t, k, d * gate * 1.1, v_m)

    return tr


def _music_box_tine(key, vel, rng):
    """Soft, glassy music-box / celesta tine (gentle attack, mellow harmonics, zero harshness)."""
    f = midi_to_hz(key)
    dur = 2.6
    t = np.arange(round(dur * SR)) / SR
    phase = 2.0 * np.pi * f * t
    decay = 0.72 * (520.0 / max(180.0, f)) ** 0.42
    # Warm celesta-music-box blend: strong pure fundamental + soft 2nd & subtle 3rd partial
    tone = (
        np.sin(phase) * np.exp(-t / decay)
        + 0.24 * np.sin(2.0015 * phase) * np.exp(-t / (decay * 0.42))
        + 0.06 * np.sin(3.005 * phase) * np.exp(-t / (decay * 0.20))
        + 0.04 * np.sin(6.18 * phase) * np.exp(-t / 0.045)
    )
    # Soft felt-pin onset (3.5 ms ramp) + tiny organic touch noise
    atk = min(len(t), round(0.0045 * SR))
    env = np.ones_like(t)
    env[:atk] = np.linspace(0.0, 1.0, atk)
    click = 0.035 * rng.normal(size=t.size) * np.exp(-t / 0.0025)
    return (tone + click) * env * vel


def synth_pause_halo(prog, wav_path):
    """Whisper-soft misty sub-pad + fragile music-box/celesta melody reflections (24-bar loop)."""
    num_bars = len(prog)
    total_sec = num_bars * BAR_SEC + 3.0
    n_samples = round(total_sec * SR)
    stereo = np.zeros((n_samples, 2), dtype=np.float64)

    # 1. Ultra-soft warm misty sub-pad (~32% of explore's pad, silky breathing floor)
    t_all = np.arange(n_samples) / SR
    breath_l = 0.86 + 0.14 * np.sin(2 * np.pi * 0.12 * t_all)
    breath_r = 0.86 + 0.14 * np.sin(2 * np.pi * 0.12 * t_all + 1.3)
    for b, ch_key in enumerate(prog):
        bass_k, pad_l, pad_r, _ = VAL_CH[ch_key]
        sub_k = bass_k - 12 if bass_k >= 40 else bass_k
        fl = [midi_to_hz(sub_k), midi_to_hz(sub_k + 12) * 1.0012]
        fr = [midi_to_hz(sub_k), midi_to_hz(sub_k + 12) * 0.9988]
        s0 = round(b * BAR_SEC * SR)
        s1 = min(n_samples, s0 + round((BAR_SEC + 0.85) * SR))
        seg_n = s1 - s0
        tt = np.arange(seg_n) / SR
        atk = min(seg_n, round(0.65 * SR))
        rel = min(seg_n, round(0.85 * SR))
        env = np.ones(seg_n)
        env[:atk] = 0.5 - 0.5 * np.cos(np.pi * np.linspace(0, 1, atk))
        env[-rel:] = 0.5 + 0.5 * np.cos(np.pi * np.linspace(0, 1, rel))
        sl = 0.65 * np.sin(2 * np.pi * fl[0] * tt) + 0.20 * np.sin(2 * np.pi * fl[1] * tt)
        sr_ = 0.65 * np.sin(2 * np.pi * fr[0] * tt) + 0.20 * np.sin(2 * np.pi * fr[1] * tt)
        g = 0.032 if 8 <= b < 16 else 0.026
        stereo[s0:s1, 0] += sl * env * g
        stereo[s0:s1, 1] += sr_ * env * g
    stereo[:, 0] *= breath_l
    stereo[:, 1] *= breath_r

    # 2. Fragile Music-Box / Celesta layer:
    #    - B-section (Bars 8-15): Gently carries the full sunlit LEAD_24 melody (replacing soaring Violin!)
    #    - A-section (Bars 0-7): Delicate echo accents on long notes (d >= 2)
    #    - C-section (Bars 16-23): Tender high sparkle on bars 20-23 + quiet ghost touch
    rng = np.random.default_rng(77)
    e_sec = BAR_SEC / 6.0
    box = np.zeros((n_samples, 2), dtype=np.float64)

    for b in range(num_bars):
        if 8 <= b < 16:
            for idx, (t, k, d) in enumerate(line(LEAD_24[b])):
                start = round((b * 6 + t) * e_sec * SR)
                amp = (0.044 if t in (0, 3) else 0.034) * (1.0 if d >= 2 else 0.88)
                tine = _music_box_tine(k, amp, rng)
                n = min(len(tine), n_samples - start)
                if n > 0:
                    pan = 0.42 if idx % 2 == 0 else 0.58
                    box[start:start + n, 0] += tine[:n] * (1.0 - pan) * 1.4
                    box[start:start + n, 1] += tine[:n] * pan * 1.4
        elif b < 8:
            for idx, (t, k, d) in enumerate(line(LEAD_24[b])):
                if d >= 2 and (b % 2 == 1 or t == 0):
                    start = round((b * 6 + t) * e_sec * SR)
                    tine = _music_box_tine(k, 0.024, rng)
                    n = min(len(tine), n_samples - start)
                    if n > 0:
                        pan = 0.34 if (b + idx) % 2 == 0 else 0.66
                        box[start:start + n, 0] += tine[:n] * (1.0 - pan) * 1.4
                        box[start:start + n, 1] += tine[:n] * pan * 1.4
        elif b >= 20:
            for idx, (t, k, d) in enumerate(line(LEAD_24[b])):
                start = round((b * 6 + t) * e_sec * SR)
                tine = _music_box_tine(k, 0.028, rng)
                n = min(len(tine), n_samples - start)
                if n > 0:
                    pan = 0.38 if idx % 2 == 0 else 0.62
                    box[start:start + n, 0] += tine[:n] * (1.0 - pan) * 1.4
                    box[start:start + n, 1] += tine[:n] * pan * 1.4

    # Soft dreamy ping-pong room echo on the music-box tines
    d_samp = round(1.5 * e_sec * SR)
    for tap, dec in [(1, 0.34), (2, 0.14)]:
        sh = d_samp * tap
        if sh < n_samples:
            if tap % 2 == 1:
                box[sh:, 0] += box[:-sh, 1] * dec
                box[sh:, 1] += box[:-sh, 0] * dec
            else:
                box[sh:, 0] += box[:-sh, 0] * dec
                box[sh:, 1] += box[:-sh, 1] * dec

    stereo += box
    pk = np.max(np.abs(stereo)) + 1e-9
    if pk > 0.70:
        stereo *= 0.70 / pk
    sf.write(wav_path, stereo, SR, subtype='PCM_24')
    (m.tmp / wav_path.name).write_bytes(wav_path.read_bytes())
    return wav_path


def main():
    tr_pause = build_pause_tracks()
    keys_by_inst = {}
    for j, info in enumerate(PAUSE_MIX):
        keys_by_inst.setdefault(info[0], set()).update(k for _, k, _, _ in tr_pause[j])
    patches = {inst: extend(inst, keys, 'ValPause') for inst, keys in keys_by_inst.items()}

    # Render Felt Piano + Delicate Harp in REAPER
    wav_reaper = render_stem(
        PAUSE_MIX,
        tr_pause,
        patches,
        'Valley-Pause',
        'valV2_pause',
        elec_wav=None,
        room_decay=2.05,
    )

    # Apply intimate felt-piano warmth EQ to REAPER stem (softens hammer sheen without muddying)
    felt_wav = m.tmp / 'valV2_pause_felt.wav'
    subprocess.run(
        [
            'ffmpeg', '-loglevel', 'error', '-y', '-i', str(wav_reaper),
            '-af', 'highpass=f=45,highshelf=f=1500:width_type=q:w=0.65:g=-4.5,highshelf=f=3800:width_type=q:w=0.7:g=-4.0',
            '-c:a', 'pcm_s24le', str(felt_wav),
        ],
        check=True,
    )

    # Synthesize whisper sub-pad + crystal music-box halo (kept un-muffled for clarity!)
    halo_wav = synth_pause_halo(PROG_24, out / 'v2_pause_halo.wav')

    loop_sec = 24 * BAR_SEC  # 51.4285714s
    reaper_loop = wrap_seamless_loop(felt_wav, loop_sec)
    halo_loop = wrap_seamless_loop(halo_wav, loop_sec)

    # Match halo level delicately underneath the felt piano & harp
    tmp_r = m.tmp / 'valV2_pause_r.wav'
    sf.write(tmp_r, reaper_loop, SR, subtype='PCM_24')
    lu_r, _, _ = levels(tmp_r)
    reaper_norm = reaper_loop * (10 ** ((-24.2 - lu_r) / 20.0))

    tmp_h = m.tmp / 'valV2_pause_h.wav'
    sf.write(tmp_h, halo_loop, SR, subtype='PCM_24')
    lu_h, _, _ = levels(tmp_h)
    halo_norm = halo_loop * (10 ** ((-29.8 - lu_h) / 20.0))

    pause_mix = reaper_norm + halo_norm

    # Calibrate combined pause stem to -23.3 LUFS (~3.3 dB quieter than explore -20.0, ~5.7 dB quieter than full skirmish!)
    tmp_p = m.tmp / 'valV2_pause_loop.wav'
    sf.write(tmp_p, pause_mix, SR, subtype='PCM_24')
    lu_p, pk_p, _ = levels(tmp_p)
    gain_p = min(-23.3 - lu_p, -6.0 - pk_p)
    pause_cal = pause_mix * (10 ** (gain_p / 20.0))

    # Verify exact sample alignment with existing explore.wav and skirmish.wav!
    exp_existing, r_e = sf.read(GAME_MUSIC_DIR / 'explore.wav')
    skr_existing, r_s = sf.read(GAME_MUSIC_DIR / 'skirmish.wav')
    assert r_e == SR and r_s == SR
    assert len(pause_cal) == len(exp_existing) == len(skr_existing), (
        f'Length mismatch: pause={len(pause_cal)} vs explore={len(exp_existing)}'
    )

    sf.write(out / 'Valley-Pause-Loop.wav', pause_cal, SR, subtype='PCM_24')
    sf.write(GAME_MUSIC_DIR / 'pause.wav', pause_cal, SR, subtype='PCM_16')
    print(f'Exported {GAME_MUSIC_DIR / "pause.wav"} ({len(pause_cal)/SR:.3f}s, exact match)', flush=True)

    def save_mp3(arr, mp3_name):
        tw = m.tmp / f'valV2_{mp3_name}.wav'
        sf.write(tw, arr, SR, subtype='PCM_24')
        mp3 = out / f'{mp3_name}.mp3'
        subprocess.run(
            ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(tw), '-metadata', 'comment=' + credit, '-b:a', '320k', str(mp3)],
            check=True,
        )
        print(f'{mp3_name}.mp3: {levels(mp3)} dur={len(arr)/SR:.2f}s', flush=True)

    # 1. Standalone Valley-Pause preview
    pause_listen = np.vstack([pause_cal, pause_cal[:round(4.0 * SR)] * np.linspace(1, 0, round(4.0 * SR))[:, None]])
    save_mp3(pause_listen, 'Valley-Pause')

    # 2. Live Pause Transition Demo (~52s):
    #    0:00 - 0:10 : Calm Explore (A section)
    #    0:10 - 0:12 : Encounter! Fast skirmish strings surge in
    #    0:12 - 0:20 : Full Skirmish + B-section soaring Violin
    #    0:20 - 0:20.5: ★ PLAYER PRESSES ESC (PAUSE)! Skirmish vanishes, Violin/Strings swap to Felt Piano + Harp + Music Box!
    #    0:20.5 - 0:31: Paused (intimate, calm, continuous, phase-locked through B peak!)
    #    0:31 - 0:31.6: ★ PLAYER RESUMES! Orchestra + fast skirmish strings bloom right back on exact beat!
    #    0:31.6 - 0:38: Skirmish finishes -> calm C section
    #    0:38 - 0:45 : ★ PLAYER PRESSES ESC during calm exploration -> gentle soften into Harp Stag ghost + Felt Piano
    #    0:45 - 0:51 : ★ RESUME -> smooth return to Explore
    n_demo = len(exp_existing)
    t_arr = np.arange(n_demo) / SR

    def ramp(t0, t1):
        u = np.clip((t_arr - t0) / max(1e-6, t1 - t0), 0.0, 1.0)
        return u * u * (3.0 - 2.0 * u)

    skirm = ramp(10.0, 12.0) * (1.0 - ramp(34.0, 37.5))
    pause1 = ramp(20.0, 20.48) * (1.0 - ramp(31.0, 31.55))
    pause2 = ramp(39.0, 39.48) * (1.0 - ramp(45.5, 46.05))
    p_env = np.clip(pause1 + pause2, 0.0, 1.0)

    explore_g = np.cos(p_env * np.pi * 0.5)
    skirm_g = skirm * ((1.0 - p_env) ** 1.5)
    pause_g = np.sin(p_env * np.pi * 0.5)

    demo = (
        exp_existing * explore_g[:, None]
        + skr_existing * skirm_g[:, None]
        + pause_cal * pause_g[:, None]
    )
    fd = round(2.5 * SR)
    demo[-fd:] *= np.linspace(1.0, 0.0, fd)[:, None]
    save_mp3(demo, 'Valley-Pause-Transition-Demo')


if __name__ == '__main__':
    main()
