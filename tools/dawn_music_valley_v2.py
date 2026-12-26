"""Whiteflower Valley V2 (Sylvan Mist Upgraded) — Adaptive Exploration + Skirmish Layer.
84 BPM, 6/8, E minor / G major. 24-bar seamless loop structure (51.43s per cycle):
- Explore Base (quiet, luminous, spacious):
  * A (Bars 0-7):  Clear Undertale-style Stag motif on crystalline piano + warm sub-pad + crystal echoes, cleanly resolved
  * B (Bars 8-15): Fresh soaring Valley melody climbing to a decisive D6 peak and gently landing home (fixes "neither up nor down")
  * C (Bars 16-23): Quiet breathing glade (piano ripples + sub-pad + warm low cello echoing the 4-note stag silhouette)
- Skirmish Layer (synced to the exact same grid & harmony, fades in smoothly on enemy encounter):
  * Fast 16th-note Viola & Violin spiccato ostinato (5.6 strokes/sec) + urgent Cello 8th-note drive + subtle tense pizzicato/toms
  * Fades out gently after combat back into pure serene exploration!
Outputs:
  - Valley-Explore.mp3 / .mid / .rpp (quiet exploration base)
  - Valley-Skirmish-Full.mp3 / .mid / .rpp (base + skirmish layer together)
  - Valley-Adaptive-Demo.mp3 (~77s simulated gameplay: Quiet -> Encounter fade-in -> Skirmish -> Calm fade-out -> Quiet)
Run: py -X utf8 tools/dawn_music_valley_v2.py
"""
from pathlib import Path
from dawn_music_stag import m, np, sf, levels, subprocess, mido, midi_track, line, extend, credit
from dawn_music_valley_ideas import VAL_CH, midi_to_hz, SR, BPM, BAR_SEC

out = m.base / 'stag' / 'Valley-V2'
out.mkdir(parents=True, exist_ok=True)
GAME_MUSIC_DIR = Path(__file__).resolve().parent.parent / 'godot_project' / 'valley' / 'music'
GAME_MUSIC_DIR.mkdir(parents=True, exist_ok=True)

# 24-bar cohesive harmonic journey (loops cleanly from Bar 23 back to Bar 0!)
PROG_24 = [
    # A (0-7): Serene Stag Motif in mist -> clean gentle cadence home to Em9
    'Em9', 'Bm7', 'Cmaj7', 'G/B',     'Cmaj7', 'Gmaj7', 'Am9', 'Em9',
    # B (8-15): Decisive emotional lift ("Sunlight across the Whiteflower Pass") -> soaring D6 peak -> warm resolution
    'Cmaj7', 'D6', 'Gmaj7', 'Em9',    'Cmaj7', 'D6', 'Bm7', 'Em9',
    # C (16-23): Ultra-quiet breathing glade (space for wind/footsteps, gentle low cello stag ghost, loops back to Bar 0!)
    'Em9', 'Em/D', 'Cmaj7', 'G/B',    'Am9', 'Cmaj7', 'Dsus2', 'Bm7',
]

# Rewritten decisive 24-bar melody:
# Fixes V2's "neither up nor down" by giving A a clear grounded landing, B a true high soaring peak (D6 = 86)
# with a memorable lyrical fall, and C spacious quiet breathing!
LEAD_24 = [
    # A (0-7): Clear Stag motif (E-F#-G-E | F#-D-B | E-F#-G-A | B-G) -> graceful answer (C-B-G | F#-D-B | E home!)
    '76/2 78 79/2 76',
    '78/3 74/2 71',
    '76/2 78 79/2 81',
    '83/3 79/3',
    '84/3 83/2 79',
    '78/3 74/2 71',
    '72/2 74 76/2 74',
    '76/5 -',
    # B (8-15): Fresh unforgettable Valley melody — lifts cleanly up to D6(86), glides down like backlit petals, resolves warmly!
    '79/2 83 86/3',         # G5 -> B5 -> D6! (true open sunlit height!)
    '84/2 83 81/2 79',      # C6 -> B5 -> A5 -> G5 (graceful floating descent)
    '78/2 79 81/2 83',      # F#5 -> G5 -> A5 -> B5 (gentle upward swell)
    '79/4 - -',             # G5 open breath!
    '76/2 79 84/2 83',      # E5 -> G5 -> C6 -> B5 (warm emotional second crest)
    '81/3 78/2 74',         # A5 -> F#5 -> D5 (broad golden arc)
    '76/2 74 71/2 74',      # E5 -> D5 -> B4 -> D5 (tender sigh)
    '76/5 -',               # E5 (firm, deeply satisfying landing!)
    # C (16-23): Quiet glade — high lead rests (Bars 16-19) while warm low cello echoes the 4-note stag ghost,
    # then a tender sparse piano reflection (Bars 20-23) leads seamlessly back to Bar 0!
    '- - - - - -',
    '- - - - - -',
    '- - - - - -',
    '- - - - - -',
    '72/3 76/2 74',
    '71/4 - -',
    '74/3 76/2 78',
    '74/4 - -',
]

# Low cello ghost motif in quiet section C (Bars 16-19)
CELLO_GHOST_C = [
    '52/2 54 55/2 52',  # quiet low stag echo in the mist!
    '54/3 50/3',
    '52/2 54 55/2 57',
    '59/4 - -',
]

# Base Explore tracks (ultra-clean, quiet, airy, zero clutter)
EXPLORE_MIX = [
    ('StagA11Piano', 'Piano',      0,  -.08,  0.8,  30, .06, .12, .28),  # 0: Quiet crystalline piano
    ('LR3Second',    'ChordsL',   48,  -.48, -3.6, 145, .00, .20, .44),  # 1: Subtle silky Left chords
    ('LR3Second',    'ChordsR',   48,   .48, -3.6, 145, .00, .20, .44),  # 2: Subtle silky Right chords
    ('LR3Celli',     'Cello',     42,   .10,  0.4,  45, .00, .14, .30),  # 3: Warm gentle low cello & C-section ghost
    ('LR3Flute',     'Flute',     73,   .18, -2.6, 220, .02, .18, .40),  # 4: Distant airy forest breath
    ('LR3First',     'Violin',    48,  -.12, -1.4, 210, .06, .14, .34),  # 5: Delicate singing violin only on B peak
]

# Adaptive Skirmish Layer tracks (fast urgent strings that quietly weave underneath during enemy encounters!)
SKIRMISH_MIX = [
    ('Viola',        'FastViola',  41, -.26, -1.6, 145, .08, .08, .20),  # 0: Urgent 16th-note spiccato ostinato!
    ('LR3Second',    'FastString', 48,  .28, -2.2, 180, .10, .08, .22),  # 1: Syncopated upper tension pulse
    ('LR3Celli',     'FastCello',  42,  .06,  0.2,  55, .04, .07, .18),  # 2: Driving rhythmic low cello pulse
    ('Pizzicato',    'TensionPizz',45, -.14, -1.8,  95, .08, .06, .16),  # 3: Crisp nervous pluck accents
    ('LR3First',     'SkirmEdge',  48,  .18, -2.4, 220, .12, .08, .22),  # 4: Subtle high tension counter-bow on peaks
]


def synth_sylvan_electronic(prog, wav_path):
    """Quiet, velvety organic Sub-Pad + sparse glistening crystalline plucks for the 24-bar loop."""
    num_bars = len(prog)
    total_sec = num_bars * BAR_SEC + 3.0
    n_samples = round(total_sec * SR)
    stereo = np.zeros((n_samples, 2), dtype=np.float64)

    t_all = np.arange(n_samples) / SR
    breath_l = 0.84 + 0.16 * np.sin(2 * np.pi * 0.14 * t_all)
    breath_r = 0.84 + 0.16 * np.sin(2 * np.pi * 0.14 * t_all + 1.2)

    for b, ch_key in enumerate(prog):
        bass_k, pad_l, pad_r, _ = VAL_CH[ch_key]
        sub_k = bass_k - 12 if bass_k >= 40 else bass_k
        fl = [midi_to_hz(sub_k), midi_to_hz(sub_k + 12) * 1.0016, midi_to_hz(pad_l[0]) * 0.9986]
        fr = [midi_to_hz(sub_k), midi_to_hz(sub_k + 12) * 0.9984, midi_to_hz(pad_r[1]) * 1.0014]
        weights = [0.56, 0.24, 0.12]

        s0 = round(b * BAR_SEC * SR)
        dur_s = round((BAR_SEC + 0.80) * SR)
        s1 = min(n_samples, s0 + dur_s)
        seg_n = s1 - s0
        tt = np.arange(seg_n) / SR
        atk = min(seg_n, round(0.60 * SR))
        rel = min(seg_n, round(0.80 * SR))
        env = np.ones(seg_n)
        env[:atk] = 0.5 - 0.5 * np.cos(np.pi * np.linspace(0, 1, atk))
        env[-rel:] = 0.5 + 0.5 * np.cos(np.pi * np.linspace(0, 1, rel))

        sl = np.zeros(seg_n)
        sr_ = np.zeros(seg_n)
        for f1, f2, w in zip(fl, fr, weights):
            sl += w * (np.sin(2 * np.pi * f1 * tt) + 0.12 * np.sin(4 * np.pi * f1 * tt))
            sr_ += w * (np.sin(2 * np.pi * f2 * tt) + 0.12 * np.sin(4 * np.pi * f2 * tt))
        # Quieter in C section for true stillness, warmer in B section
        g = 0.105 if 8 <= b < 16 else (0.082 if b >= 16 else 0.092)
        stereo[s0:s1, 0] += sl * env * g
        stereo[s0:s1, 1] += sr_ * env * g

    stereo[:, 0] *= breath_l
    stereo[:, 1] *= breath_r

    # Delicate sparse sun-mote crystalline plucks (more restrained so base feels calm & luminous)
    e_sec = BAR_SEC / 6.0
    pluck = np.zeros((n_samples, 2), dtype=np.float64)
    for b, ch_key in enumerate(prog):
        _, _, pad_r, arp = VAL_CH[ch_key]
        # Sparingly placed offbeat sparkles
        pts = [(2.0, arp[2] + 12, 0.65), (5.0, arp[3] + 12, 0.78)]
        if 8 <= b < 16:
            pts.append((4.0, pad_r[1] + 12, 0.62))
        for idx, (te, k, amp) in enumerate(pts):
            if b >= 16 and idx == 1 and b % 2 == 1:
                continue  # extra air in quiet glade C
            start = round((b * 6 + te) * e_sec * SR)
            plen = min(n_samples - start, round(1.9 * SR))
            if plen <= 0:
                continue
            tt = np.arange(plen) / SR
            f = midi_to_hz(k)
            an = min(plen, round(0.016 * SR))
            env = np.exp(-tt * 3.2)
            env[:an] *= np.linspace(0.0, 1.0, an)
            tone = np.sin(2 * np.pi * f * tt) + 0.18 * np.sin(4 * np.pi * f * tt) * np.exp(-tt * 6.5)
            pan = 0.24 if (b + idx) % 2 == 0 else 0.76
            pluck[start:start + plen, 0] += tone * env * amp * (1.0 - pan) * 0.055
            pluck[start:start + plen, 1] += tone * env * amp * pan * 0.055

    d_samp = round(1.5 * e_sec * SR)
    for tap, dec in [(1, 0.40), (2, 0.16)]:
        sh = d_samp * tap
        if sh < n_samples:
            if tap % 2 == 1:
                pluck[sh:, 0] += pluck[:-sh, 1] * dec
                pluck[sh:, 1] += pluck[:-sh, 0] * dec
            else:
                pluck[sh:, 0] += pluck[:-sh, 0] * dec
                pluck[sh:, 1] += pluck[:-sh, 1] * dec
    stereo += pluck

    pk = np.max(np.abs(stereo)) + 1e-9
    if pk > 0.75:
        stereo *= 0.75 / pk
    sf.write(wav_path, stereo, SR, subtype='PCM_24')
    (m.tmp / wav_path.name).write_bytes(wav_path.read_bytes())
    return wav_path


def build_explore_tracks():
    """24-bar serene, quiet exploration base (A: Stag motif -> B: Soaring valley melody -> C: Quiet glade)."""
    tr = [[] for _ in EXPLORE_MIX]
    for b in range(24):
        def add(i, t, k, d, v):
            tr[i].append((b * 6 + t, k, d, max(14, min(105, round(v)))))

        ch_key = PROG_24[b]
        bass_k, pad_l, pad_r, arp = VAL_CH[ch_key]
        sec = 0 if b < 8 else (1 if b < 16 else 2)  # 0=A, 1=B, 2=C

        # 1. Very quiet, silky wide string chords (breathe gently in the back; almost whisper in C)
        if b >= 2:
            pv = 44 if sec == 1 else (34 if sec == 0 else 30)
            for idx, k in enumerate(pad_l):
                add(1, 0.02 * idx, k, 5.85, pv)
            for idx, k in enumerate(pad_r):
                add(2, 0.03 + 0.02 * idx, k, 5.85, pv + 2)

        # 2. Warm gentle Cello bass (only enters softly in A Bar 4, blooms in B, plays ghost in C)
        if sec == 0 and b >= 4:
            add(3, 0, bass_k, 5.75, 46)
        elif sec == 1:
            add(3, 0, bass_k, 5.75, 58)
        elif sec == 2 and b >= 20:
            add(3, 0, bass_k, 5.75, 42)

        # 3. Quiet, luminous Piano accompaniment (plenty of air!)
        p_bass = bass_k if bass_k <= 42 else bass_k - 12
        if sec == 0:
            # Sparse breathing piano under A stag motif
            add(0, 0, p_bass, 5.5, 52)
            add(0, 0, arp[1], 2.5, 44)
            add(0, 3, arp[3], 2.5, 46)
            if b >= 4:
                add(0, 2, arp[2], 1.6, 38)
                add(0, 5, arp[2], 1.2, 36)
        elif sec == 1:
            # Gently flowing sunlit arpeggio under soaring B melody
            add(0, 0, p_bass, 5.5, 58)
            for t, k, v in [(0, arp[0], 50), (1, arp[1], 40), (2, arp[2], 44), (3, arp[3], 54), (4, arp[2], 42), (5, arp[1], 38)]:
                add(0, t, k, 1.4, v)
        else:
            # Ultra-quiet C section water-drop ripples
            add(0, 0, p_bass, 5.6, 46)
            add(0, 1, arp[1], 2.2, 36)
            add(0, 3, arp[3], 2.6, 42)
            add(0, 5, arp[2], 1.6, 34)

        # 4. Lead Melody
        if sec == 2 and b < 20:
            # Quiet Cello ghost of the 4-note stag motif drifting from the valley floor!
            for t, k, d in line(CELLO_GHOST_C[b - 16]):
                add(3, t + 0.015, k, d * 0.94, 60 if t in (0, 3) else 50)
        else:
            for t, k, d in line(LEAD_24[b]):
                gate = 0.94 if d >= 3 else 0.88
                v_m = (72 if t in (0, 3) else 60) if sec == 1 else (66 if t in (0, 3) else 56)
                if sec == 0:
                    # A: Crystal clear solo Piano carrying the Stag motif + airy Flute breath on long notes
                    add(0, t, k, d * gate * 1.06, v_m + 6)
                    if d >= 2 and b >= 4:
                        add(4, t + 0.03, k, d * gate, v_m - 16)
                elif sec == 1:
                    # B: Singing Violin + clear Piano + warm Cello harmony on the sunlit D6 ascent!
                    add(5, t + 0.015, k, d * gate, v_m + 4)
                    add(0, t, k, d * gate, v_m - 2)
                    if d >= 2:
                        add(4, t + 0.03, k, d * gate, v_m - 20)
                else:
                    # C Bars 20-23: Tender sparse high Piano reflection leading gently back into Bar 0
                    add(0, t, k, d * gate * 1.1, v_m - 4)

    return tr


def build_skirmish_tracks():
    """24-bar fast, urgent string skirmish layer synced strictly to PROG_24 @ 84 BPM 6/8.
    Uses crisp 16th-note spiccato strings (2 strokes per eighth = 12 strokes/bar, ~5.6 strokes/sec)
    plus unmistakable double-time 01-ToweringAntlers Stag motif cells woven cleanly into the counter-strings!
    """
    tr = [[] for _ in SKIRMISH_MIX]

    # Double-time Stag motif cells (16th-note / 8th-note brisk spiccato figures) tuned to PROG_24
    # Each entry: list of (beat_in_eighths, midi_pitch, dur_in_eighths, vel)
    STAG_ECHOES = {
        # A-section: quick echoing stag darts in the quiet tail gaps of the calm melody
        1:  [(3.0, 66, 0.36, 72), (4.0, 62, 0.30, 58), (4.5, 59, 0.42, 74)],                      # F#-D-B echo
        3:  [(3.0, 64, 0.34, 70), (3.5, 66, 0.28, 60), (4.0, 67, 0.36, 74), (5.0, 64, 0.34, 66)], # E-F#-G-E dart
        5:  [(3.5, 71, 0.32, 68), (4.0, 67, 0.32, 66), (4.5, 66, 0.30, 60), (5.0, 64, 0.38, 72)], # B-G-F#-E echo
        7:  [(3.0, 64, 0.34, 72), (3.5, 66, 0.28, 62), (4.0, 67, 0.34, 76), (4.5, 69, 0.30, 68), (5.0, 71, 0.40, 80)],
        # B-section: clear mid-register Stag motif counter-line dancing underneath the sunlit D6 Violin peak!
        8:  [(0.0, 64, 0.36, 76), (1.0, 66, 0.28, 62), (1.5, 67, 0.36, 78), (2.5, 64, 0.34, 68),
             (3.0, 67, 0.36, 78), (4.0, 64, 0.32, 66), (4.5, 60, 0.40, 74)],                      # E-F#-G-E | G-E-C!
        9:  [(0.0, 66, 0.36, 76), (1.0, 62, 0.30, 64), (1.5, 59, 0.40, 78),
             (3.0, 66, 0.34, 74), (3.5, 69, 0.30, 66), (4.0, 66, 0.34, 72), (5.0, 62, 0.36, 68)], # F#-D-B stag drop
        10: [(0.0, 64, 0.36, 76), (1.0, 66, 0.28, 64), (1.5, 67, 0.36, 80), (2.5, 69, 0.34, 72),
             (3.0, 71, 0.42, 84), (4.5, 67, 0.34, 72), (5.0, 66, 0.34, 68)],                      # E-F#-G-A | B-G-F#!
        11: [(0.0, 64, 0.36, 78), (1.0, 66, 0.28, 66), (1.5, 67, 0.36, 80), (2.5, 64, 0.34, 70),
             (3.5, 67, 0.32, 72), (4.0, 66, 0.30, 66), (4.5, 64, 0.32, 70), (5.0, 59, 0.40, 76)],
        12: [(0.0, 72, 0.38, 82), (1.5, 67, 0.34, 76), (2.5, 64, 0.34, 72),
             (3.0, 64, 0.34, 76), (3.5, 66, 0.28, 66), (4.0, 67, 0.36, 80), (5.0, 64, 0.34, 70)], # C-G-E | E-F#-G-E!
        13: [(0.0, 66, 0.36, 78), (1.0, 62, 0.30, 66), (1.5, 69, 0.38, 82),
             (3.0, 66, 0.36, 76), (4.0, 62, 0.30, 66), (4.5, 59, 0.40, 78)],
        14: [(0.0, 66, 0.36, 78), (1.0, 63, 0.32, 74), (1.5, 59, 0.42, 82),  # subtle sharp D# (63) chill of the stag!
             (3.0, 66, 0.34, 76), (4.0, 63, 0.32, 74), (4.5, 66, 0.38, 82)],
        15: [(0.0, 64, 0.40, 82), (1.5, 67, 0.34, 74), (3.0, 64, 0.36, 78), (4.5, 66, 0.32, 70), (5.0, 67, 0.34, 76)],
        # C-section (bars 16-23): When in combat during the calm C glade, upper fast strings carry an agile
        # double-time Stag motif sequence (E-F#-G-E -> F#-D-B -> E-F#-G-A -> B-G-E -> C-G-E)!
        16: [(0.0, 76, 0.34, 76), (1.0, 78, 0.28, 64), (1.5, 79, 0.36, 80), (2.5, 76, 0.32, 68),
             (3.0, 78, 0.36, 76), (4.0, 74, 0.30, 64), (4.5, 71, 0.40, 78)],
        17: [(0.0, 76, 0.34, 76), (1.0, 78, 0.28, 64), (1.5, 79, 0.36, 80), (2.5, 81, 0.32, 72),
             (3.0, 79, 0.36, 78), (4.0, 78, 0.30, 66), (4.5, 74, 0.40, 76)],
        18: [(0.0, 76, 0.34, 78), (1.0, 78, 0.28, 66), (1.5, 79, 0.36, 82), (2.5, 76, 0.32, 70),
             (3.0, 79, 0.36, 80), (4.0, 76, 0.30, 68), (4.5, 72, 0.40, 78)],
        19: [(0.0, 74, 0.36, 76), (1.0, 71, 0.30, 66), (1.5, 79, 0.38, 82),
             (3.0, 78, 0.34, 76), (4.0, 74, 0.30, 66), (4.5, 71, 0.40, 78)],
        20: [(0.0, 72, 0.34, 74), (1.0, 76, 0.30, 66), (1.5, 79, 0.36, 78), (3.0, 76, 0.34, 74), (4.5, 72, 0.36, 70)],
        21: [(0.0, 76, 0.34, 76), (1.0, 78, 0.28, 64), (1.5, 79, 0.36, 80), (3.0, 76, 0.34, 74), (4.5, 72, 0.36, 72)],
        22: [(0.0, 74, 0.34, 76), (1.0, 76, 0.28, 66), (1.5, 78, 0.36, 80), (3.0, 81, 0.36, 82), (4.5, 78, 0.36, 76)],
        23: [(0.0, 78, 0.34, 78), (1.0, 74, 0.30, 68), (1.5, 71, 0.38, 80),
             (3.5, 71, 0.28, 70), (4.5, 74, 0.28, 76), (5.0, 76, 0.28, 80), (5.5, 78, 0.28, 84)],
    }

    for b in range(24):
        def add(i, t, k, d, v):
            tr[i].append((b * 6 + t, k, d, max(16, min(105, round(v)))))

        ch_key = PROG_24[b]
        bass_k, pad_l, pad_r, arp = VAL_CH[ch_key]
        v_lo, v_m1, v_m2, v_hi = arp[0], arp[1], arp[2], arp[3]
        b_pulse = bass_k if bass_k >= 36 else bass_k + 12

        # 1. Fast 16th-note Viola spiccato motor (12 crisp short strokes per bar!)
        # Subtle stag contour accent (E-F#-G-E rise inside the ostinato!)
        viola_notes = [v_lo, v_m1, v_m2, v_m1, v_hi, v_m2, v_m1, v_m2, v_hi, v_m2, v_m1, v_m2]
        for step in range(12):
            t = step * 0.5
            k = viola_notes[step]
            v = 84 if step in (0, 6) else (60 if step in (3, 9) else 36)
            add(0, t, k, 0.28, v)

        # 2. Second Violin / SkirmEdge: Stag motif double-time counter-strings!
        if b in STAG_ECHOES:
            for t, k, d, v in STAG_ECHOES[b]:
                if b >= 16:
                    # High agile Violin1 + Violin2 octave/unison carrying the stag chase in C-section
                    add(4, t, k, d, v)
                    add(1, t + 0.01, k - 12, d, v - 12)
                else:
                    # Mid-register crisp Violin2 stag motif counter-line underneath the main theme
                    add(1, t, k, d, v)
                    if t in (0.0, 1.5, 3.0):
                        add(4, t + 0.01, k + 12, d * 0.85, v - 22)
        else:
            s_pat = [
                (0.0, pad_r[0], 0.32, 62), (1.0, pad_r[1], 0.28, 44), (1.5, pad_r[0], 0.28, 52),
                (3.0, pad_r[1], 0.34, 72), (4.0, pad_r[0], 0.28, 44), (4.5, pad_r[1], 0.28, 56), (5.5, pad_r[0], 0.26, 48),
            ]
            for t, k, d, v in s_pat:
                add(1, t, k, d, v)

        # 3. Urgent rhythmic Cello low 8th-note pulse (with subtle stag bass turns on bar ends)
        for t in range(6):
            k = b_pulse if t in (0, 2, 3, 5) else b_pulse + 7
            v = 82 if t == 0 else (72 if t == 3 else 42)
            add(2, t, k, 0.52 if t in (0, 3) else 0.38, v)

        # 4. Crisp Pizzicato nervous pluck on 0, 1.5, 3, 4.5
        for t, k, v in [(0.0, v_lo, 74), (1.5, v_m2, 48), (3.0, v_m1, 68), (4.5, v_hi, 52)]:
            add(3, t, k, 0.35, v)

    return tr


def render_stem(mix_spec, tracks, patches, title, render_id, elec_wav=None, room_decay=1.58):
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
      -20 1.18 45 170 4.2 0.85
    >
  >
'''
    sends = []
    for i, (inst, label, prog, pan, trim, hp, pres, room, send) in enumerate(mix_spec):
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

    if elec_wav is not None:
        total_wav_len = length + 2.6
        project += f'''  <TRACK
    NAME "OrganicSynth"
    VOLPAN 0.82 0 -1 -1 1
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
        sends.append(f"    AUXRECV {len(mix_spec)} 0 0.22 0 0 0 0 0 0 -1:U 0 -1 ''")

    project += (
        '  <TRACK\n    NAME "ValleyAir"\n    VOLPAN 1 0 -1 -1 1\n'
        + '\n'.join(sends)
        + f'''
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/D9Chamber" ""
        0 {room_decay}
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
    m.render(rpp_path, render_id)
    wav = m.tmp / f'{render_id}.wav'
    toned = m.tmp / f'{render_id}_toned.wav'
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(wav), '-af', 'highshelf=f=4400:width_type=q:w=0.7:g=-2.0', '-c:a', 'pcm_s24le', str(toned)],
        check=True,
    )
    return toned


def wrap_seamless_loop(wav_path, loop_sec):
    """Fold tail ring-out back onto bar 0 so two consecutive cycles loop seamlessly with zero pop."""
    x, s = sf.read(wav_path)
    assert s == SR
    n_loop = round(loop_sec * SR)
    base = x[:n_loop].copy()
    tail = x[n_loop:]
    m_len = min(len(tail), n_loop)
    if m_len > 0:
        fade = np.linspace(1.0, 0.0, m_len)[:, None]
        base[:m_len] += tail[:m_len] * fade
    return base


def main():
    tr_exp = build_explore_tracks()
    tr_skr = build_skirmish_tracks()

    keys_by_inst = {}
    for spec, tr in [(EXPLORE_MIX, tr_exp), (SKIRMISH_MIX, tr_skr)]:
        for j, info in enumerate(spec):
            keys_by_inst.setdefault(info[0], set()).update(k for _, k, _, _ in tr[j])
    patches = {inst: extend(inst, keys, 'ValV2') for inst, keys in keys_by_inst.items()}

    elec_wav = synth_sylvan_electronic(PROG_24, out / 'v2_sylvan_synth.wav')

    # Render Explore Base & Skirmish Layer separately (ready for Godot synced AudioStreamPlayers!)
    wav_exp = render_stem(EXPLORE_MIX, tr_exp, patches, 'Valley-Explore', 'valV2_explore', elec_wav=elec_wav, room_decay=1.68)
    wav_skr = render_stem(SKIRMISH_MIX, tr_skr, patches, 'Valley-Skirmish-Layer', 'valV2_skirmish', elec_wav=None, room_decay=1.22)

    loop_sec = 24 * BAR_SEC  # 51.42857s
    exp_loop = wrap_seamless_loop(wav_exp, loop_sec)
    skr_loop = wrap_seamless_loop(wav_skr, loop_sec)

    # Calibrate explore base to comfortable -20 LUFS (quiet, calm, spacious),
    # and match skirmish layer weight so fading it in adds vivid combat urgency without drowning the melody!
    tmp_e = m.tmp / 'valV2_exp_loop.wav'
    sf.write(tmp_e, exp_loop, SR, subtype='PCM_24')
    lu_e, pk_e, _ = levels(tmp_e)
    gain_e = min(-20.0 - lu_e, -3.5 - pk_e)
    exp_cal = exp_loop * (10 ** (gain_e / 20.0))

    tmp_s = m.tmp / 'valV2_skr_loop.wav'
    sf.write(tmp_s, skr_loop, SR, subtype='PCM_24')
    lu_s, pk_s, _ = levels(tmp_s)
    # Skirmish layer calibrated ~2.5 dB below explore base RMS so when added together,
    # total energy rises naturally by ~2.5-3.0 dB and fast strings weave seamlessly around the piano/violin!
    gain_s = min(-21.2 - lu_s, -4.0 - pk_s)
    skr_cal = skr_loop * (10 ** (gain_s / 20.0))

    # Save standalone seamless 24-bit archive WAVs + 16-bit 32kHz Godot-ready loop WAVs
    exp_wav_out = out / 'Valley-Explore-Loop.wav'
    skr_wav_out = out / 'Valley-Skirmish-Layer-Loop.wav'
    sf.write(exp_wav_out, exp_cal, SR, subtype='PCM_24')
    sf.write(skr_wav_out, skr_cal, SR, subtype='PCM_24')
    sf.write(GAME_MUSIC_DIR / 'explore.wav', exp_cal, SR, subtype='PCM_16')
    sf.write(GAME_MUSIC_DIR / 'skirmish.wav', skr_cal, SR, subtype='PCM_16')
    print(f'Exported Godot WAVs to {GAME_MUSIC_DIR} (16-bit 32kHz stereo, {len(exp_cal)/SR:.3f}s)', flush=True)

    def save_mp3(arr, mp3_name):
        tw = m.tmp / f'valV2_{mp3_name}.wav'
        sf.write(tw, arr, SR, subtype='PCM_24')
        mp3 = out / f'{mp3_name}.mp3'
        subprocess.run(
            ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(tw), '-metadata', 'comment=' + credit, '-b:a', '320k', str(mp3)],
            check=True,
        )
        print(f'{mp3_name}.mp3: {levels(mp3)} dur={len(arr)/SR:.2f}s', flush=True)

    # 1. Pure Quiet Explore (1 full cycle + gentle tail fade)
    exp_listen = np.vstack([exp_cal, exp_cal[:round(4.0 * SR)] * np.linspace(1, 0, round(4.0 * SR))[:, None]])
    save_mp3(exp_listen, 'Valley-Explore')

    # 2. Full Skirmish (Explore + Fast Strings active throughout)
    both_cal = exp_cal + skr_cal
    both_listen = np.vstack([both_cal, both_cal[:round(4.0 * SR)] * np.linspace(1, 0, round(4.0 * SR))[:, None]])
    save_mp3(both_listen, 'Valley-Skirmish-Full')

    # 3. ★ LIVE ADAPTIVE GAMEPLAY DEMO (~74s = 1.45 cycles):
    #    0:00 - 0:18.5 : Pure quiet exploration (A Stag motif -> start of B sunlit melody)
    #    0:18.5 - 0:21.5: Enemy spotted! Fast strings quietly sneak in over 3.0s
    #    0:21.5 - 0:46.5: Active skirmish across B peak & C glade (fast strings pulsing underneath!)
    #    0:46.5 - 0:51.0: Enemy defeated! Fast strings slowly retreat over 4.5s
    #    0:51.0 - 1:12.0: Seamless loop back to Bar 0 — calm serene exploration returns!
    demo_len = round(74.0 * SR)
    exp_2x = np.vstack([exp_cal, exp_cal])[:demo_len]
    skr_2x = np.vstack([skr_cal, skr_cal])[:demo_len]

    env_skr = np.zeros(demo_len, dtype=np.float64)
    t_in0, t_in1 = round(18.5 * SR), round(21.5 * SR)
    t_out0, t_out1 = round(46.5 * SR), round(51.0 * SR)
    env_skr[t_in0:t_in1] = 0.5 - 0.5 * np.cos(np.pi * np.linspace(0, 1, t_in1 - t_in0))
    env_skr[t_in1:t_out0] = 1.0
    env_skr[t_out0:t_out1] = 0.5 + 0.5 * np.cos(np.pi * np.linspace(0, 1, t_out1 - t_out0))

    demo = exp_2x + skr_2x * env_skr[:, None]
    # Gentle 3s outro fade at the end of demo
    fd = round(3.0 * SR)
    demo[-fd:] *= np.linspace(1.0, 0.0, fd)[:, None]
    save_mp3(demo, 'Valley-Adaptive-Demo')


if __name__ == '__main__':
    main()
