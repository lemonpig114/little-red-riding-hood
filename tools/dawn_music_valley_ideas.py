"""Three Whiteflower Valley exploration scene music sketches (84 BPM, 6/8, E minor / G major).
Applies the Undertale leitmotif philosophy: weaves the approved 01-ToweringAntlers stag motif
clearly and unmistakably into serene, atmospheric exploration music via reharmonization,
tempo relaxation, and fresh valley melodies.
1. V1-WhiteflowerDew : Pure fairytale valley (Piano + Wide Velvet Strings + Distant Flute + Harp)
2. V2-SylvanMist     : Modern organic hybrid (Piano + Warm Cello + Wide Strings + Warm Analog Sub-Pad + Crystalline Plucks)
3. V3-MossWolfprint  : Deep exploration & subtle mystery (Sparse Low Piano + Pizzicato pulse + Singing Cello + Subtle Sub-Pad)
Run: py -X utf8 tools/dawn_music_valley_ideas.py
"""
from dawn_music_stag import m, np, sf, levels, subprocess, mido, midi_track, line, extend, credit

out = m.base / 'stag' / 'Valley-Ideas'
out.mkdir(parents=True, exist_ok=True)

BPM = 84
BAR_SEC = 180.0 / BPM  # ~2.142857s per 6/8 bar -> 16 bars = 34.29s
SR = 32000

# Rich, breathing 7th/9th exploration harmony palette:
# key -> (bass_midi, pad_L_2notes, pad_R_2notes, arp_4notes)
VAL_CH = {
    'Em9':   (40, (55, 59), (62, 66), (52, 55, 59, 66)),  # E G B D F# (cool misty forest!)
    'Cmaj7': (36, (55, 59), (60, 64), (48, 55, 59, 64)),  # C E G B    (warm morning sunlight on white flowers!)
    'G/B':   (35, (55, 59), (62, 67), (47, 55, 59, 62)),  # B D G      (silky descending bass!)
    'Gmaj7': (43, (55, 59), (62, 66), (50, 55, 59, 66)),  # G B D F#   (open glade light!)
    'D6':    (38, (54, 57), (59, 62), (50, 54, 57, 62)),  # D F# A B   (pastoral warmth)
    'Dsus2': (38, (52, 57), (62, 64), (50, 57, 62, 64)),  # D A E      (open wind & space)
    'Am9':   (45, (55, 60), (64, 67), (52, 55, 60, 64)),  # A C E G B  (gentle melancholy)
    'Bm7':   (35, (54, 59), (62, 66), (47, 54, 59, 62)),  # B D F# A   (soft natural-minor stag echo, no sharp D# yet)
    'B7alt': (35, (54, 59), (63, 66), (47, 54, 63, 66)),  # B D# F#    (subtle hint of the sleeping beast in V3!)
    'Em/D':  (38, (55, 59), (64, 67), (50, 55, 59, 64)),  # D bass under Em (gorgeous downward pull!)
}

# =============================================================================
# 1. V1 - Whiteflower Dew (Fairytale Acoustic: Valley Melody A + Clear Stag Motif B in Morning Light)
# =============================================================================
V1_PROG = [
    # A (0-7): Fresh airy Whiteflower Valley theme (bright morning light + gentle loneliness)
    'Em9', 'Cmaj7', 'Gmaj7', 'D6',   'Em9', 'Cmaj7', 'Am9', 'Bm7',
    # B (8-15): CLEAR Stag Motif reharmonized in warm Cmaj7 -> Bm7 -> Am9 -> Em9 morning sunlight!
    'Cmaj7', 'Bm7', 'Am9', 'Gmaj7',  'Cmaj7', 'D6', 'Am9', 'Em9',
]
V1_LEAD = [
    # A: Fresh valley flute/piano song with generous air & long notes
    '79/3 78/2 76',
    '71/4 - -',
    '74/2 76 79/3',
    '78/4 - -',
    '79/3 81/2 79',
    '76/3 71/2 -',
    '72/2 74 76/2 79',
    '78/5 -',
    # B: Unmistakably the 01-ToweringAntlers Stag motif (E-F#-G-E | F#-D-B | E-F#-G-A | B-G-E | C-G-E)!
    # Reharmonized over Cmaj7->Bm7->Am9->Gmaj7 with soft natural D (74) instead of combat D# (75)!
    '76/2 78 79/2 76',
    '78/2 74 71/3',
    '76/2 78 79/2 81',
    '83/3 79/2 76',
    '84/3 79/2 76',
    '78/3 74/2 -',
    '76/2 74 72/2 71',
    '76/5 -',
]

# =============================================================================
# 2. V2 - Sylvan Mist (Modern Organic Hybrid: Piano + Cello + Strings + Warm Analog Sub-Pad + Crystal Plucks)
# =============================================================================
V2_PROG = [
    # A (0-7): Stag motif right up front, stretched & bathed in dreamy Em9 -> Cmaj7 -> G/B -> Am9 mist!
    'Em9', 'Bm7', 'Cmaj7', 'G/B',    'Am9', 'Cmaj7', 'Dsus2', 'Em9',
    # B (8-15): Fresh soaring emotional valley counter-melody (warm cello + piano + crystal echoes)
    'Cmaj7', 'D6', 'Em9', 'Em/D',    'Cmaj7', 'G/B', 'Am9', 'Em9',
]
V2_LEAD = [
    # A: Clear Stag motif slowed & spacious — feels ancient, serene, wondrous (not angry!)
    '76/2 78 79/2 76',
    '78/3 74/2 71',
    '76/2 78 79/2 81',
    '83/4 - -',
    '84/3 79/2 76',
    '79/2 76 72/3',
    '74/3 76/2 78',
    '76/5 -',
    # B: New lyrical valley theme answering the stag motif with bittersweet warmth
    '71/2 76 79/3',
    '78/2 76 74/3',
    '76/3 83/2 81',
    '79/4 - -',
    '76/2 79 84/2 83',
    '79/3 74/2 -',
    '72/2 76 74/2 71',
    '76/5 -',
]

# =============================================================================
# 3. V3 - Moss & Wolfprint (Deep Valley & Subtle Mystery: Low Piano + Pizz Pulse + Singing Cello + Dark Sub-Pad)
# =============================================================================
V3_PROG = [
    # A (0-7): Deep valley tracking melody (moving bass Em -> Em/D -> Cmaj7 -> Bm7)
    'Em9', 'Em/D', 'Cmaj7', 'Bm7',   'Am9', 'G/B', 'Cmaj7', 'B7alt',
    # B (8-15): Low ominous yet beautiful Stag motif glowing from the depths of the flooded basin!
    'Em9', 'B7alt', 'Cmaj7', 'Bm7',  'Em9', 'Cmaj7', 'Am9', 'Em9',
]
V3_LEAD = [
    # A: New mysterious tracking melody in rich middle-low register (Cello / Piano)
    '64/3 67/2 66',
    '64/3 59/3',
    '60/2 64 67/2 66',
    '64/4 - -',
    '69/3 67/2 64',
    '62/3 59/2 -',
    '60/2 64 67/2 71',
    '66/4 - -',
    # B: Clear Stag motif in low-mid register (even sneaking one soft D# = 63 in Bar 9 as a chill!)
    '64/2 66 67/2 64',
    '66/2 63 59/3',
    '64/2 66 67/2 69',
    '71/3 67/2 64',
    '76/3 79/2 78',
    '79/2 76 72/3',
    '69/2 67 66/2 64',
    '64/5 -',
]

# Exploration mix (clean, ultra-spacious, zero harshness, lush stereo string bed + clear piano)
# (inst, label, prog, pan, trim_dB, hp_Hz, pres, room, rev_send)
VAL_MIX = [
    ('StagA11Piano', 'Piano',      0,  -.08,  1.2,  30, .06, .10, .26),  # 0: Crystal clear foreground piano
    ('LR3Second',    'ChordsL',   48,  -.46, -2.0, 140, .00, .18, .42),  # 1: Wide silky Left string chords
    ('LR3Second',    'ChordsR',   48,   .46, -2.0, 140, .00, .18, .42),  # 2: Wide silky Right string chords
    ('LR3Celli',     'Cello',     42,   .10,  1.4,  45, .00, .12, .28),  # 3: Warm low bass & singing cello lead
    ('LR3Flute',     'Flute',     73,   .18, -1.6, 220, .04, .16, .38),  # 4: Distant airy forest flute
    ('LR3First',     'Violin',    48,  -.12, -0.4, 200, .08, .12, .30),  # 5: Tender emotional high violin
    ('Harp',         'Harp',      46,  -.26, -2.2, 110, .04, .14, .34),  # 6: Delicate water-drop harp ripples
    ('Pizzicato',    'Pizz',      45,   .22, -1.2,  95, .06, .08, .22),  # 7: Subtle footsteps / tracking pulse
]


def midi_to_hz(k):
    return 440.0 * (2.0 ** ((k - 69.0) / 12.0))


def synth_electronic_stem(prog, mode, wav_path):
    """Synthesize high-taste organic electronic layers (24-bit stereo WAV @ 32 kHz):
    - Warm Analog Sub-Pad (50-420 Hz silky fog, slow breathing filter, zero harsh buzz)
    - Optional Crystalline Ambient Plucks (mode='sylvan': delicate sun-mote echoes in upper register)
    """
    num_bars = len(prog)
    total_sec = num_bars * BAR_SEC + 3.0
    n_samples = round(total_sec * SR)
    stereo = np.zeros((n_samples, 2), dtype=np.float64)

    # 1. Warm Analog Sub-Pad (very soft, velvety low-frequency breathing mist)
    t_all = np.arange(n_samples) / SR
    breath_l = 0.82 + 0.18 * np.sin(2 * np.pi * 0.16 * t_all)
    breath_r = 0.82 + 0.18 * np.sin(2 * np.pi * 0.16 * t_all + 1.1)

    for b, ch_key in enumerate(prog):
        bass_k, pad_l, pad_r, _ = VAL_CH[ch_key]
        # Sub octave + warm fifth/pad tone (pure sine + subtle warm 2nd harmonic + gentle detune)
        sub_k = bass_k - 12 if bass_k >= 40 else bass_k
        pad_freqs_l = [midi_to_hz(sub_k), midi_to_hz(sub_k + 12) * 1.0018, midi_to_hz(pad_l[0]) * 0.9985]
        pad_freqs_r = [midi_to_hz(sub_k), midi_to_hz(sub_k + 12) * 0.9982, midi_to_hz(pad_r[1]) * 1.0015]
        weights = [0.55, 0.25, 0.14] if mode == 'sylvan' else [0.62, 0.22, 0.08]

        s0 = round(b * BAR_SEC * SR)
        dur_s = round((BAR_SEC + 0.75) * SR)
        s1 = min(n_samples, s0 + dur_s)
        seg_n = s1 - s0
        tt = np.arange(seg_n) / SR
        # Ultra-smooth fade-in / fade-out crossfade across bar boundaries
        atk = min(seg_n, round(0.55 * SR))
        rel = min(seg_n, round(0.75 * SR))
        env = np.ones(seg_n, dtype=np.float64)
        env[:atk] = 0.5 - 0.5 * np.cos(np.pi * np.linspace(0, 1, atk))
        env[-rel:] = 0.5 + 0.5 * np.cos(np.pi * np.linspace(0, 1, rel))

        sig_l = np.zeros(seg_n)
        sig_r = np.zeros(seg_n)
        for f_l, f_r, w in zip(pad_freqs_l, pad_freqs_r, weights):
            sig_l += w * (np.sin(2 * np.pi * f_l * tt) + 0.14 * np.sin(4 * np.pi * f_l * tt))
            sig_r += w * (np.sin(2 * np.pi * f_r * tt) + 0.14 * np.sin(4 * np.pi * f_r * tt))
        gain_pad = 0.11 if mode == 'sylvan' else 0.095
        stereo[s0:s1, 0] += sig_l * env * gain_pad
        stereo[s0:s1, 1] += sig_r * env * gain_pad

    stereo[:, 0] *= breath_l
    stereo[:, 1] *= breath_r

    # 2. Crystalline Ambient Plucks (only in V2 'sylvan' — sparkling sun-motes / modern indie magic!)
    if mode == 'sylvan':
        e_sec = BAR_SEC / 6.0  # eighth note duration (~0.357s)
        pluck_buf = np.zeros((n_samples, 2), dtype=np.float64)
        for b, ch_key in enumerate(prog):
            _, _, pad_r, arp = VAL_CH[ch_key]
            # Sparse, shimmering high bell-grain notes on offbeats (t=2, 4, 5) so they dance around piano
            notes_t = [(2.0, arp[2] + 12, 0.7), (4.0, arp[3] + 12, 0.85), (5.0, pad_r[1] + 12, 0.55)]
            for idx, (t_e, k, amp) in enumerate(notes_t):
                if b % 2 == 0 and idx == 1:
                    continue  # leave generous breathing space!
                start = round((b * 6 + t_e) * e_sec * SR)
                plen = min(n_samples - start, round(1.8 * SR))
                if plen <= 0:
                    continue
                tt = np.arange(plen) / SR
                f = midi_to_hz(k)
                # Glassy organic pluck: soft attack (14ms), pure sine + gentle 2nd & 3rd shimmer
                a_n = min(plen, round(0.014 * SR))
                env = np.exp(-tt * 3.4)
                env[:a_n] *= np.linspace(0.0, 1.0, a_n)
                tone = np.sin(2 * np.pi * f * tt) + 0.22 * np.sin(4 * np.pi * f * tt) * np.exp(-tt * 6.0) + 0.08 * np.sin(6 * np.pi * f * tt) * np.exp(-tt * 10.0)
                pan = 0.25 if (b + idx) % 2 == 0 else 0.75
                pluck_buf[start:start + plen, 0] += tone * env * amp * (1.0 - pan) * 0.065
                pluck_buf[start:start + plen, 1] += tone * env * amp * pan * 0.065

        # Gentle stereo ping-pong echo (dotted eighth delay = 1.5 eighths) for dreamy depth
        d_samp = round(1.5 * e_sec * SR)
        for tap, decay in [(1, 0.42), (2, 0.18)]:
            shift = d_samp * tap
            if shift < n_samples:
                if tap % 2 == 1:
                    pluck_buf[shift:, 0] += pluck_buf[:-shift, 1] * decay
                    pluck_buf[shift:, 1] += pluck_buf[:-shift, 0] * decay
                else:
                    pluck_buf[shift:, 0] += pluck_buf[:-shift, 0] * decay
                    pluck_buf[shift:, 1] += pluck_buf[:-shift, 1] * decay
        stereo += pluck_buf

    # Soft safety normalize
    pk = np.max(np.abs(stereo)) + 1e-9
    if pk > 0.75:
        stereo *= 0.75 / pk
    sf.write(wav_path, stereo, SR, subtype='PCM_24')
    (m.tmp / wav_path.name).write_bytes(wav_path.read_bytes())
    return wav_path


def build_valley_tracks(variant):
    """Build 8 acoustic tracks for V1, V2, or V3 (16 bars @ 84 BPM 6/8)."""
    tr = [[] for _ in VAL_MIX]
    prog = [V1_PROG, V2_PROG, V3_PROG][variant]
    lead = [V1_LEAD, V2_LEAD, V3_LEAD][variant]

    for b in range(16):
        def add(i, t, k, d, v):
            tr[i].append((b * 6 + t, k, d, max(16, min(110, round(v)))))

        ch_key = prog[b]
        bass_k, pad_l, pad_r, arp = VAL_CH[ch_key]
        is_b = (b >= 8)

        # ---- 1. WIDE VELVET STRING CHORDS (behind piano, serene & clear!) ----
        if variant == 0:
            pad_v = 50 if is_b else 40
        elif variant == 1:
            pad_v = 54 if is_b else 42
        else:
            pad_v = 52 if is_b else 40

        if b >= 2 or variant != 0:
            for idx, k in enumerate(pad_l):
                add(1, 0.02 * idx, k, 5.85, pad_v)
            for idx, k in enumerate(pad_r):
                add(2, 0.03 + 0.02 * idx, k, 5.85, pad_v + 2)

        # ---- 2. WARM SINGING CELLO BASS LINE ----
        if variant == 0:
            if b >= 4:
                add(3, 0, bass_k, 5.75, 58 if is_b else 48)
        elif variant == 1:
            add(3, 0, bass_k, 5.75, 66 if is_b else 54)
        else:
            # V3: Cello sings the A melody in middle register, and drops to deep rich bass in B!
            if is_b:
                add(3, 0, bass_k, 5.75, 70)
            else:
                add(3, 0, bass_k, 2.8, 52)

        # ---- 3. PIANO ACCOMPANIMENT (clean, breathing 6/8 water/light ripples) ----
        p_bass = bass_k if bass_k <= 42 else bass_k - 12
        if variant == 0:
            # V1: Crystalline gentle piano arpeggios throughout, slightly fuller in B
            add(0, 0, p_bass, 5.4, 58 if is_b else 52)
            for t, k, v in [(0, arp[0], 54), (1, arp[1], 44), (2, arp[2], 48), (3, arp[3], 56), (4, arp[2], 44), (5, arp[1], 42)]:
                add(0, t, k, 1.35, v + (6 if is_b else 0))
            # Delicate harp echoes on beats 0 & 3
            add(6, 0, arp[1] + 12, 2.6, 52 if is_b else 46)
            add(6, 3, arp[3] + 12, 2.4, 48 if is_b else 42)
        elif variant == 1:
            # V2: Spacious crystalline piano chords + rising pulse letting Sub-Pad & crystal plucks breathe!
            add(0, 0, p_bass, 5.5, 62)
            add(0, 0, arp[1], 2.6, 56)
            add(0, 2, arp[2], 1.8, 48)
            add(0, 3, arp[3], 2.5, 58)
            add(0, 5, arp[2], 1.2, 46)
        else:
            # V3: Sparse low-register piano anchors + subtle Pizzicato tracking steps!
            add(0, 0, p_bass, 5.2, 66 if is_b else 60)
            add(0, 0, arp[0], 2.4, 56)
            add(0, 3, arp[2], 2.0, 52)
            # Quiet rhythmic Pizzicato steps (0, 2, 3, 5) — gives a gentle "following wolfprints" momentum without drums!
            pizz_pattern = [(0, arp[0], 56), (2, arp[1], 38), (3, arp[2], 50), (5, arp[1], 36)]
            for t, k, v in pizz_pattern:
                add(7, t, k, 0.65, v + (6 if is_b else 0))

        # ---- 4. LEAD MELODY (Valley theme + CLEAR Undertale-style Stag Motif!) ----
        for t, k, d in line(lead[b]):
            gate = 0.94 if d >= 3 else 0.88
            v_m = (72 if t in (0, 3) else 60) + (6 if is_b else 0)
            if variant == 0:
                # V1: A = airy distant Flute; B (Stag motif in morning light!) = crystal Piano + gentle Violin shimmer!
                if not is_b:
                    add(4, t + 0.02, k, d * gate, v_m)
                else:
                    add(0, t, k, d * gate * 1.05, v_m + 6)
                    add(5, t + 0.025, k, d * gate, v_m - 8)
                    if d >= 2:
                        add(4, t + 0.03, k, d * gate, v_m - 18)
            elif variant == 1:
                # V2: A (Stag motif in dreamy mist) = crystal Piano + delicate Flute whisper;
                #     B (New lyrical valley answer) = singing Violin + warm Cello octave below!
                if not is_b:
                    add(0, t, k, d * gate * 1.08, v_m + 8)
                    if d >= 2:
                        add(4, t + 0.03, k, d * gate, v_m - 14)
                else:
                    add(5, t + 0.015, k, d * gate, v_m + 2)
                    add(3, t + 0.020, k - 12, d * gate, v_m - 4)
                    add(0, t, k, d * gate, v_m - 8)
            else:
                # V3: A (Mysterious tracking melody) = rich solo Cello + subtle low Piano;
                #     B (Deep Stag motif glowing from flooded basin) = warm Piano + singing Cello + Violin whisper on peak!
                if not is_b:
                    add(3, t + 0.015, k, d * gate, v_m + 10)
                    add(0, t, k, d * gate, v_m - 8)
                else:
                    add(0, t, k, d * gate * 1.05, v_m + 8)
                    if k < 72:
                        add(3, t + 0.015, k, d * gate, v_m + 4)
                    else:
                        add(5, t + 0.020, k, d * gate, v_m - 2)
                        add(3, t + 0.020, k - 12, d * gate, v_m - 4)

    return tr


def render_valley(variant, title, tr, patches, elec_wav=None):
    num_bars = 16
    length = num_bars * BAR_SEC
    mf = mido.MidiFile(ticks_per_beat=480)
    conductor = mf.add_track('Tempo')
    conductor.append(mido.MetaMessage('time_signature', numerator=6, denominator=8, clocks_per_click=36))
    conductor.append(mido.MetaMessage('set_tempo', tempo=mido.bpm2tempo(BPM), time=0))

    # Gentle, ultra-smooth master dynamics for serene atmospheric listening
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
      -20 1.20 45 180 4.5 0.90
    >
  >
'''
    sends = []
    for i, (inst, label, prog, pan, trim, hp, pres, room, send) in enumerate(VAL_MIX):
        ch = i
        track = mf.add_track(label)
        track.append(mido.Message('program_change', channel=ch, program=prog))
        events = []
        ends = {}
        for q, k, d, v in sorted(tr[i], reverse=True):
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
        item = midi_track(track, 480, 0, length + 3.0).replace('      MUTE 1 0\n', '').replace('MIDI · ', '')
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

    if elec_wav is not None:
        total_wav_len = length + 2.8
        project += f'''  <TRACK
    NAME "OrganicSynth"
    VOLPAN 0.85 0 -1 -1 1
    <ITEM
      POSITION 0.000000
      LENGTH {total_wav_len:.6f}
      LOOP 0
      NAME "OrganicSynth"
      <SOURCE WAVE
        FILE "{elec_wav.name}"
      >
    >
  >
'''
        sends.append(f"    AUXRECV {len(VAL_MIX)} 0 0.22 0 0 0 0 0 0 -1:U 0 -1 ''")

    project += (
        '  <TRACK\n    NAME "ValleyAir"\n    VOLPAN 1 0 -1 -1 1\n'
        + '\n'.join(sends)
        + '''
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/D9Chamber" ""
        0 1.65
      >
      WAK 0 0
    >
  >
>
'''
    )
    rpp_path = out / f'{title}.rpp'
    rpp_path.write_text(project, encoding='utf8')
    mf.save(rpp_path.with_suffix('.mid'))
    render_id = f'valley_{title}'
    m.render(rpp_path, render_id)
    wav = m.tmp / f'{render_id}.wav'
    # Gentle warm tonal polish so acoustic + synth blend smoothly
    toned = m.tmp / f'{render_id}_toned.wav'
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(wav), '-af', 'highshelf=f=4500:width_type=q:w=0.7:g=-2.0', '-c:a', 'pcm_s24le', str(toned)],
        check=True,
    )
    lu, pk, _ = levels(toned)
    gain = min(-19.0 - lu, -1.6 - pk)
    mp3_path = out / f'{title}.mp3'
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(toned), '-af', f'volume={gain}dB', '-metadata', 'comment=' + credit, '-b:a', '320k', str(mp3_path)],
        check=True,
    )
    print(f'{title}: {levels(mp3_path)} (len={length:.2f}s)', flush=True)
    return toned, gain


def main():
    all_tr = [build_valley_tracks(i) for i in range(3)]
    keys_by_inst = {}
    for tr in all_tr:
        for j, info in enumerate(VAL_MIX):
            keys_by_inst.setdefault(info[0], set()).update(k for _, k, _, _ in tr[j])
    patches = {inst: extend(inst, keys, 'ValIdea') for inst, keys in keys_by_inst.items()}

    # Generate organic electronic stems for V2 (SylvanMist) and V3 (MossWolfprint)
    elec_v2 = synth_electronic_stem(V2_PROG, 'sylvan', out / 'v2_organic_synth.wav')
    elec_v3 = synth_electronic_stem(V3_PROG, 'moss', out / 'v3_sub_mist.wav')

    specs = [
        (0, 'V1-WhiteflowerDew', None),
        (1, 'V2-SylvanMist',     elec_v2),
        (2, 'V3-MossWolfprint',  elec_v3),
    ]
    rendered = []
    for v_idx, title, e_wav in specs:
        rendered.append(render_valley(v_idx, title, all_tr[v_idx], patches, elec_wav=e_wav))

    # Join into a loudness-matched comparison track (~1:48)
    seg_frames = round(35.8 * SR)
    fade_frames = round(0.45 * SR)
    gap = np.zeros((round(0.8 * SR), 2), dtype=np.float64)
    joined = []
    for idx, (w, g) in enumerate(rendered):
        x, s = sf.read(w)
        assert s == SR
        x = x * (10 ** (g / 20.0))
        if len(x) < seg_frames:
            x = np.pad(x, ((0, seg_frames - len(x)), (0, 0)))
        else:
            x = x[:seg_frames].copy()
        x[-fade_frames:] *= np.linspace(1.0, 0.0, fade_frames)[:, None]
        if idx > 0:
            joined.append(gap)
        joined.append(x)
    full = np.vstack(joined)
    cmp_wav = m.tmp / 'valley_Compare.wav'
    sf.write(cmp_wav, full, SR, subtype='PCM_24')
    cmp_mp3 = out / 'Compare-Valley.mp3'
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(cmp_wav), '-metadata', 'comment=' + credit, '-b:a', '320k', str(cmp_mp3)],
        check=True,
    )
    print(f'Compare-Valley.mp3: {levels(cmp_mp3)} duration={len(full)/SR:.2f}s', flush=True)


if __name__ == '__main__':
    main()
