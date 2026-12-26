"""Stag Phase I — Threat-Horizon-Calibrated Extended Multi-Variation Arrangement
86 bars (~103.2s) @ 150 BPM, 6/8, E minor.
Key upgrades from Threat Horizon acoustic analysis & user feedback:
1. Rich, melodic, warm low-end (moving slash-chord basslines: E->D#->C->B, C->D->E->D->C->B->A->B)
   combining D9Bass + warm LowCello (140-300 Hz meat) + solid Piano left-hand octaves.
2. Ultra-clear foreground lead separation (centered focused Violin/Cello/Horn, zero muddy overlap,
   wide L/R stereo velvet StringChords sitting cleanly behind crystalline piano).
3. Extended structure with a whole extra 16-bar Bass-Variation + Emotional Bridge between main themes,
   high-energy Variation II reprise, and the requested climactic Finale:
   repeating the climax and turning the final two notes (D#5 -> E5) into fierce accented staccato hits
   played TWICE with thunderous drum slams & dead-air cuts!
Run: py -X utf8 tools/dawn_music_stag_horizon_v3.py
"""
from dawn_music_stag import m, np, sf, levels, subprocess, mido, midi_track, line, extend, credit
from dawn_music_stag_band import ensure_reverse_cymbal, BARS_REFINED, HEMI_REFINED

out = m.base / 'stag' / '01-Horizon-V3'
out.mkdir(parents=True, exist_ok=True)

BPM = 150
BAR_SEC = 180.0 / BPM  # 1.2s per bar

# Slash-chord harmonic palette: (chord_pad_key, bass_midi_note_E1_to_D2, low_cello_note_E2_to_D3, timpani_note)
# Moving basslines (like B/D#, e/D, G/B, G/D) make the low end sing and feel deeply emotional & weighty!
HARM = {
    'e':    ('e',  28, 40, 40),  # E1 / E2
    'e/D':  ('e',  38, 38, 50),  # D2 / D2 (emotional downward step!)
    'B/D#': ('B',  39, 39, 47),  # D#2 / D#2 (razor leading-tone slash bass E -> D# -> C -> B!)
    'B':    ('B',  35, 35, 47),  # B1 / B1
    'C':    ('C',  36, 36, 48),  # C2 / C2
    'D':    ('D',  38, 38, 50),  # D2 / D2
    'G':    ('G',  31, 43, 43),  # G1 / G2
    'G/B':  ('G',  35, 35, 47),  # B1 / B1 (silky descending C -> G/B -> a -> B!)
    'G/D':  ('G',  38, 38, 50),  # D2 / D2
    'a':    ('a',  33, 45, 45),  # A1 / A2
    'a/C':  ('a',  36, 36, 48),  # C2 / C2
}
TIMP_ROOT = {k: v[3] for k, v in HARM.items()}

# Wide stereo lush pad voicings (split across ChordsL and ChordsR for Threat-Horizon-like clarity & width)
PAD_L = {
    'e':  (59, 64),  'eH': (64, 67),
    'B':  (59, 63),  'BH': (63, 66),
    'C':  (60, 64),  'CH': (64, 67),
    'D':  (62, 66),  'DH': (66, 69),
    'G':  (59, 62),  'GH': (62, 67),
    'a':  (60, 64),  'aH': (64, 69),
}
PAD_R = {
    'e':  (64, 67),  'eH': (67, 71),
    'B':  (63, 66),  'BH': (66, 71),
    'C':  (64, 67),  'CH': (67, 72),
    'D':  (66, 69),  'DH': (69, 74),
    'G':  (62, 67),  'GH': (67, 71),
    'a':  (64, 69),  'aH': (69, 72),
}

# Moving slash-chord progression for 16-bar Main Theme (gives gorgeous descending/rising low end!)
PROG_MAIN = [
    'e', 'B/D#', 'C', 'B',   'e', 'C', 'a', 'B',
    'e', 'B/D#', 'C', 'G',   'C', 'a', 'B', 'e',
]

# 16-bar Emotional Chorus with singing bassline: C->D->e->B/D# | C->D->B->e | C->D->G/B->e | a->C->B->B
BARS_CHORUS_16 = [
    '79/3 84/2 83',
    '81/3 78/2 74',
    '76/2 79 83/2 81',
    '79/2 78 75/3',
    '79/3 84/2 83',
    '86/3 81/2 78',
    '83/2 78/2 75/2',
    '76/3 79/2 78',
    '84/3 83/2 79',
    '86/3 81/2 78',
    '83/3 79/2 76',
    '79/3 76/2 71',
    '81/3 79/2 76',
    '84/2 83 79/2 76',
    '78/2 76 75/2 78',
    '75/3 - - -',
]
PROG_CHORUS_16 = [
    'C', 'D', 'e', 'B/D#',   'C', 'D', 'B', 'e',
    'C', 'D', 'G/B', 'e',    'a', 'C', 'B', 'B',
]

# ★ EXTRA MIDDLE SECTION (16 bars between Chorus & Variation II Reprise):
# Part A (Bars 40-47): Low-register Bass/Cello Undercurrent Variation (showcases the gorgeous low end!)
BARS_INTERLUDE_LOW = [
    '52/2 54 55/2 59',
    '57/2 55 54/3',
    '52/2 55 60/2 59',
    '57/2 55 54/2 51',
    '52/3 59/2 57',
    '55/2 54 52/2 48',
    '57/2 55 54/2 51',
    '52/3 59/2 -',
]
PROG_INTERLUDE_LOW = ['e', 'e/D', 'C', 'B', 'e', 'C', 'a', 'B']

# Part B (Bars 48-55): Transparent Piano + Velvet Chords Breath -> Rising Dialogue -> Reverse Cymbal #2
BARS_BRIDGE = [
    '- - - - - -',
    '- - - - - -',
    '64/3 67/2 66',
    '64/3 59/3',
    '72/3 76/2 74',
    '74/3 78/2 76',
    '79/3 83/2 81',
    '78/3 - 71 75',
]
PROG_BRIDGE = ['e', 'C', 'e/D', 'B', 'C', 'D', 'a', 'B']

# Variation II Main Theme (Bars 56-71): Urgent syncopated high-register variation + surging runs!
BARS_VAR2 = [
    # High urgent re-imagining of A (0-7) with fierce syncopation & dramatic jumps
    '76 - 78 79/2 76',
    '78/2 75 71/2 75',
    '76 - 78 79/2 81',
    '83/3 - 79 83',
    '88/3 86/2 83',
    '84/2 83/2 79/2',
    '81/2 79 76/2 72',
    '75/3 78/2 -',
    # Blazing A' (8-15) driving directly into the Finale Repeat!
    '76 - 78 79/2 76',
    '78/2 75 71/3',
    '76 - 78 79/2 81',
    '83/3 79/2 78',
    '84/3 79/2 76',
    '81/2 79/2 76/2',
    '83/2 78/2 75/2',
    '76/3 79/2 78',  # doesn't stop yet — launches right into the Finale Repeat!
]
HEMI_VAR2 = {5, 13, 14}

# Threat-Horizon-calibrated mix:
# - Rich warm low-mid (140-300 Hz) from LowCelloPad + D9Bass + solid Piano low octaves
# - Wide velvet stereo ChordsL / ChordsR behind piano (Room=0.14, Presence=0)
# - Razor-clear centered ViolinLead (Presence=0.18, dry Room=0.04)
# - Warmed top end (taming harsh 3-8kHz cymbal/bow glare while keeping snare/kick huge!)
# Tuple: (inst, label, prog, pan, trim_dB, hp_Hz, presence, room, rev_send)
V3_MIX = [
    ('StagA11Piano', 'Piano',      0,  -.06,  1.8,  28, .08, .05, .17),  # 0: Warm rich low solo -> clear foreground piano
    ('LR3Second',    'ChordsL',   48,  -.44, -1.6, 135, .00, .14, .34),  # 1: Wide Left velvet string chord bed
    ('LR3Second',    'ChordsR',   48,   .44, -1.6, 135, .00, .14, .34),  # 2: Wide Right velvet string chord bed
    ('D9Bass',       'Bass',      33,   .00,  2.2,  30, .06, .02, .04),  # 3: Deep, singing, comfortable electric bass
    ('LR3Celli',     'LowCello',  42,   .04,  1.8,  42, .00, .08, .18),  # 4: Warm 140-300Hz cello bass body & low melody!
    ('LR3First',     'ViolinLead',48,  -.04,  2.4, 185, .16, .04, .19),  # 5: Ultra-clear centered main Violin lead
    ('LR3Celli',     'CelloLead', 42,   .10,  1.8,  80, .08, .05, .18),  # 6: Dedicated Cello lead & Violin+Cello octave unison
    ('LR2Horn',      'Horn',      60,   .14, -0.8,  90, .00, .09, .22),  # 7: Ancient giant brass majesty on crests & stabs
    ('Timpani',      'Timpani',   47,   .00, -0.6,  35, .00, .06, .15),  # 8: Deep orchestral sub-impact
    ('KitMix',       'KickTom',    0,   .00,  2.0,  28, .04, .02, .06),  # 9: Huge punchy kick & thunderous war toms
    ('KitMix',       'Snare',      0,   .05,  1.6, 115, .08, .04, .13),  # 10: Crisp authoritative battle snare
    ('KitMix',       'Cymbals',    0,  -.16, -6.2, 420, .00, .08, .20),  # 11: Tamed smooth cymbals (no harsh air glare!)
]


def add_velvet_chords(add, h_sym, vel, *, high=False, hemiola=False, dur=5.75):
    """Wide L/R stereo string chord bed clearly audible behind piano, zero mud."""
    pad_key = HARM[h_sym][0] + ('H' if high else '')
    l_notes = PAD_L[pad_key]
    r_notes = PAD_R[pad_key]
    if hemiola:
        for idx, t in enumerate((0, 2, 4)):
            v = vel + (8 if idx == 0 else 2)
            for k in l_notes:
                add(1, t + 0.012, k, 1.60, v)
            for k in r_notes:
                add(2, t + 0.022, k, 1.60, v)
    else:
        for idx, k in enumerate(l_notes):
            add(1, 0.012 * idx, k, dur, vel)
        for idx, k in enumerate(r_notes):
            add(2, 0.020 + 0.014 * idx, k, dur, vel + (3 if idx == 1 else 0))


def add_warm_low_end(add, h_sym, *, mode='drive', vel_boost=0):
    """Singing, warm, comfortable low end combining D9Bass + LowCello (140-300 Hz warmth)."""
    _, b_note, lc_note, _ = HARM[h_sym]
    b_fifth = b_note + 7 if b_note + 7 <= 43 else b_note - 5

    if mode == 'hemiola':
        for idx, t in enumerate((0, 2, 4)):
            vb = (108 if idx == 0 else 98) + vel_boost
            add(3, t, b_note, 1.55, vb)
            add(4, t, lc_note, 1.50, vb - 18)
    elif mode == 'chorus':
        add(3, 0, b_note, 2.55, 106 + vel_boost)
        add(3, 3, b_note, 1.85, 94 + vel_boost)
        add(3, 5, b_fifth, 0.85, 84 + vel_boost)
        # Silky sustained LowCello fills 140-300 Hz warmth just like Threat Horizon!
        add(4, 0, lc_note, 5.70, 80 + vel_boost // 2)
    elif mode == 'sustain':
        add(3, 0, b_note, 5.40, 82 + vel_boost)
        add(4, 0, lc_note, 5.70, 74 + vel_boost // 2)
    elif mode == 'drive_low':
        add(3, 0, b_note, 2.45, 102 + vel_boost)
        add(3, 3, b_note, 2.00, 90 + vel_boost)
        add(4, 0, lc_note, 5.65, 76 + vel_boost // 2)
    else:  # 'drive_high'
        add(3, 0, b_note, 2.40, 108 + vel_boost)
        add(3, 3, b_fifth, 1.80, 96 + vel_boost)
        add(3, 5, b_note, 0.80, 82 + vel_boost)
        add(4, 0, lc_note, 2.80, 84 + vel_boost // 2)
        add(4, 3, lc_note, 2.70, 76 + vel_boost // 2)


def add_piano_layer(add, h_sym, *, mode='crisp', high=False):
    """Crystal-clear piano that complements (never masks!) the centered lead and lets rear chords shine."""
    pad_key, b_note, _, _ = HARM[h_sym]
    l0, l1 = PAD_L[pad_key + ('H' if high else '')]
    _, r1 = PAD_R[pad_key + ('H' if high else '')]
    p_lo = b_note + 12 if b_note < 35 else b_note  # warm E2(40)..D#3(51) piano low anchor

    if mode == 'sparse':
        add(0, 0, p_lo, 2.3, 82)
        add(0, 0, l1, 1.4, 68)
        add(0, 3, p_lo, 1.8, 76)
        add(0, 3, r1, 1.2, 68)
        add(0, 5, l1, 0.72, 54)
    elif mode == 'crisp':
        add(0, 0, p_lo, 2.2, 86)
        add(0, 0, l0, 1.2, 74)
        add(0, 1, l1, 0.72, 56)
        add(0, 2, r1, 0.72, 62)
        add(0, 3, p_lo + 12 if p_lo <= 43 else p_lo, 1.7, 80)
        add(0, 3, l0 + 12 if l0 <= 62 else r1, 1.1, 74)
        add(0, 4, r1, 0.72, 56)
        add(0, 5, l1, 0.72, 58)
    elif mode == 'chorus':
        add(0, 0, p_lo, 2.8, 88)
        add(0, 0, l0, 0.88, 78)
        add(0, 1, l1, 0.88, 66)
        add(0, 2, r1, 0.88, 74)
        add(0, 3, l0 + 12, 1.5, 86)
        add(0, 4, r1, 0.88, 68)
        add(0, 5, l1, 0.88, 64)
    elif mode == 'bare':
        add(0, 0, p_lo, 2.9, 82)
        add(0, 0, l0, 0.92, 72)
        add(0, 1, l1, 0.92, 60)
        add(0, 2, r1, 0.92, 66)
        add(0, 3, p_lo + 12 if p_lo <= 43 else p_lo, 2.5, 76)
        add(0, 3, l0 + 12, 1.2, 74)
        add(0, 4, r1, 0.92, 60)
        add(0, 5, l1, 0.92, 58)
    elif mode == 'hemiola':
        for idx, t in enumerate((0, 2, 4)):
            v = 96 if idx == 0 else 88
            add(0, t, p_lo, 1.45, v)
            add(0, t, l0, 1.35, v - 8)
            add(0, t, r1, 1.35, v - 10)


def build_v3_tracks():
    """86 bars (~103.2s) total:
    0-7   (9.6s):  Rich, solid Low Piano Intro (E->D#->C->B moving bass!) + emerging velvet chords + RevCym #1
    8-23  (19.2s): Section 1 — First Battle Explosion (Main Theme A & A', ultra-clear lead & singing low end)
    24-39 (19.2s): Section 2 — 16-bar Emotional & Majestic Chorus (B1 & B2)
    40-55 (19.2s): Section 3 — ★ EXTRA MIDDLE SECTION:
                   * 40-47: Low-Register Cello/Bass Undercurrent Variation (deep emotional low end showcase)
                   * 48-55: Bare Piano + Clear Velvet Chords Bridge -> Rising Dialogue -> Vacuum + RevCym #2
    56-71 (19.2s): Section 4 — Variation II Blazing Reprise (syncopated high-register variation + surging runs)
    72-80 (10.8s): Section 5 — ★ FINALE REPEAT + STACCATO DOUBLE-HIT ENDING:
                   * 72-78: Repeat climax high-register phrase with full Piano octave doubling + max drums
                   * 79:    1st Staccato Accent Double-Hit (D#5! [air] E5! [air]) + thunderous drums
                   * 80:    2nd Staccato Accent Double-Hit (D#5! [air] E5! [air]) + thunderous drums!
    81-85 (6.0s):  Section 6 — Final Impact Ring-out (Bar 81) + Warm Velvet Chord & Low Piano Echo Outro
    """
    tr = [[] for _ in V3_MIX]

    def make_add(b):
        def add(i, t, k, d, v):
            tr[i].append((b * 6 + t, k, d, max(16, min(124, round(v)))))
        return add

    # =========================================================================
    # 0. INTRO (Bars 0-7): Solid, Warm Low Solo Piano (matches Threat Horizon intro presence!)
    # =========================================================================
    for b in range(8):
        add = make_add(b)
        h = PROG_MAIN[b]
        _, b_note, lc_note, _ = HARM[h]
        low_r = b_note + 12 if b_note < 35 else b_note  # E2(40), D#2(39), C2(36), B1(35), A1(33)
        is_hemi = (b == 5)

        for t, k, d in line(BARS_REFINED[b]):
            k_low = k - 12  # rich E3-E4 low piano melody
            gate = 0.80 if is_hemi else (0.93 if d >= 3 else 0.86)
            # Strong confident solo presence (no weak quiet intro!)
            v = (84 if t == 0 else 78 if t == 3 else 68) + b * 2.2
            add(0, t, k_low, d * gate, v)

        # Warm resonant left-hand bassline moving E2 -> D#2 -> C2 -> B1!
        vb = 78 + b * 2.2
        if b == 7:
            add(0, 0, low_r, 4.2, vb + 6)
            add(0, 0, low_r - 12 if low_r >= 36 else low_r + 7, 4.2, vb - 4)
        elif is_hemi:
            for idx, t in enumerate((0, 2, 4)):
                add(0, t, low_r, 1.6, vb + (6 if idx == 0 else 0))
                add(0, t, low_r + 7, 1.6, vb - 8)
        else:
            add(0, 0, low_r, 2.8, vb)
            add(0, 0, low_r + 7, 2.8, vb - 10)
            if b >= 4:
                add(0, 3, low_r + 7, 2.2, vb - 8)

        # Clearly audible velvet string chords + warm LowCello swell behind piano from Bar 4-7!
        if b >= 4:
            add_velvet_chords(add, h, 42 + (b - 4) * 8, high=False, dur=5.6 if b < 7 else 3.8)
            add(4, 0, lc_note, 5.6 if b < 7 else 3.8, 52 + (b - 4) * 8)

    # Helper for 16-bar Main Battle Sections (Section 1 Original-Refined & Section 4 Variation II)
    def write_main_section(start_bar, bars_16, hemi_set, *, var2=False):
        for j in range(16):
            b = start_bar + j
            add = make_add(b)
            h = PROG_MAIN[j]
            _, b_note, lc_note, timp = HARM[h]
            is_hemi = j in hemi_set
            accents = [0, 2, 4] if is_hemi else [0, 3]
            high_half = (j >= 8)

            # --- RAZOR-CLEAR CENTERED LEAD MELODY ---
            bar_notes = list(line(bars_16[j]))
            for idx, (t, k, d) in enumerate(bar_notes):
                is_acc = (t in accents) or (t == 5 and d == 1 and k in (75, 83))
                next_t = bar_notes[idx + 1][0] if idx + 1 < len(bar_notes) else 6
                before_acc = (next_t in accents) or (next_t == 6)
                gate = 0.72 if (before_acc and d == 1) else (0.82 if before_acc else (0.92 if d >= 3 else 0.85))
                if is_hemi:
                    gate = 0.76
                v_lead = (106 if var2 else 98 if high_half else 92) if is_acc else (76 if var2 else 68 if high_half else 64)

                if k < 71:
                    # Low ominous giant register: CelloLead + Horn + clear octave Violin edge
                    add(6, t, k - 12, d * gate, v_lead + 8)
                    add(7, t + 0.010, k, d * gate, v_lead + 4)
                    add(5, t, k + 12, min(d * 0.72, 1.2) if is_acc else d * 0.65, 82 if is_acc else 54)
                else:
                    # High focused ViolinLead + CelloLead octave unison on crests & Variation II!
                    add(5, t, k, d * gate, v_lead + 4)
                    if var2 or high_half or is_acc or d >= 2:
                        ck = k - 24 if k >= 81 else k - 12
                        add(6, t + 0.012, ck, d * gate, (92 if is_acc else 72) if var2 else (84 if is_acc else 58))
                    if (var2 or j in (4, 5, 11, 12, 13, 14)) and (d >= 2 or is_acc):
                        hk = k - 24 if k >= 81 else k - 12
                        add(7, t + 0.016, hk, min(d * gate, 2.4), (94 if var2 else 86) if is_acc else 60)

            # --- BAR 15 OF BLOCK: TURNAROUND INTO CHORUS (Sec 1) OR FINALE REPEAT (Sec 4) ---
            if j == 15:
                add(3, 0, b_note, 3.2, 106)
                add(4, 0, lc_note, 3.6, 82)
                if not var2:
                    # Walk bass G1 -> B1 into Chorus C2!
                    add(3, 4.5, 31, 0.45, 86)
                    add(3, 5.0, 35, 0.90, 96)
                else:
                    # Walk bass B1 -> D#2 into Finale Repeat E1!
                    add(3, 4.5, 35, 0.45, 92)
                    add(3, 5.0, 39, 0.90, 102)
                add_velvet_chords(add, h, 62, high=var2, dur=4.5)
                add_piano_layer(add, h, mode='crisp', high=var2)
                add(9, 0, 35, 0.22, 112)
                add(9, 0, 36, 0.22, 104)
                add(8, 0, timp, 0.55, 98)
                add(11, 0, 57, 0.75, 92)
                for t, vt in [(4.0, 76), (4.5, 84), (5.0, 94), (5.5, 106)]:
                    add(9, t, 45, 0.18, vt)
                add(10, 5.0, 38, 0.16, 86)
                add(10, 5.5, 38, 0.16, 102)
                continue

            # --- BAR 7: HALF CADENCE TENSION + WAR-DRUM ROLL ---
            if j == 7:
                add(3, 0, b_note, 2.6, 102)
                add(3, 5.0, b_note, 0.90, 92)
                add(4, 0, lc_note, 3.2, 80)
                add_velvet_chords(add, h, 62 if var2 else 56, high=var2, dur=3.4)
                add(0, 0, b_note + 12, 2.4, 88)
                for k in PAD_L['B']:
                    add(0, 0, k, 2.2, 74)
                add(9, 0, 35, 0.22, 112)
                add(9, 0, 36, 0.22, 104)
                add(8, 0, timp, 0.55, 98)
                add(10, 0, 38, 0.20, 94)
                add(11, 0, 57, 0.65, 86)
                for k_i, t in enumerate([3.5, 4.0, 4.5, 5.0, 5.5]):
                    frac = k_i / 4.0
                    add(9, t, 45, 0.18, 52 + 60 * frac)
                    add(8, t, timp, 0.24, 48 + 60 * frac)
                    if t >= 4.5:
                        add(10, t, 38, 0.16, 66 + 46 * frac)
                continue

            # --- WIDE VELVET CHORDS + CRISP PIANO + SINGING WARM LOW END ---
            add_velvet_chords(add, h, 62 if var2 else (56 if high_half else 52), high=(var2 or j in (11, 12)), hemiola=is_hemi)
            p_mode = 'hemiola' if is_hemi else ('sparse' if (not var2 and j < 4) else 'crisp')
            add_piano_layer(add, h, mode=p_mode, high=(var2 and high_half))
            add_warm_low_end(add, h, mode='hemiola' if is_hemi else ('drive_high' if (high_half or var2) else 'drive_low'), vel_boost=4 if var2 else 0)

            # --- POWERFUL AUTHORITATIVE DRUMS ---
            for t in accents:
                is_down = (t == 0)
                vk = (116 if var2 else 110 if high_half else 104) if is_down else (100 if is_hemi else 92)
                add(9, t, 35, 0.20, vk)
                if is_down or is_hemi or var2:
                    add(9, t, 36, 0.20, vk - 6)
                add(8, t, timp, 0.44, (100 if var2 else 94 if high_half else 86) if is_down else (88 if is_hemi else 78))

            if is_hemi:
                add(10, 2, 38, 0.18, 98)
                add(10, 4, 38, 0.18, 110)
            else:
                add(10, 3, 38, 0.18, 106 if var2 else (98 if high_half else 90))
                if high_half or var2:
                    add(9, 5, 35, 0.18, 78 if var2 else 70)

            if j in (3, 11):
                for t, vt in [(4.5, 76), (5.0, 88), (5.5, 98)]:
                    add(9, t, 45, 0.18, vt)
            elif j in (6, 14):
                for t, vt in [(2, 76), (4, 86), (5, 96), (5.5, 106)]:
                    add(9, t, 45, 0.18, vt)

            if j in (0, 4, 8, 12):
                add(11, 0, 57 if j in (0, 8, 12) else 49, 0.72, 92 if (var2 or j in (0, 8)) else 78)
            hat = 51 if (var2 or j >= 11) else 42
            for t in (0, 2, 3, 5) if (var2 or high_half) else (0, 3):
                add(11, t, hat, 0.14, 48 if t in (0, 3) else 26)

    # =========================================================================
    # 1. SECTION 1 (Bars 8-23): First Explosive Battle Entry
    # =========================================================================
    write_main_section(8, BARS_REFINED, HEMI_REFINED, var2=False)

    # =========================================================================
    # 2. SECTION 2 (Bars 24-39): 16-Bar Emotional & Majestic Chorus
    # =========================================================================
    for j in range(16):
        b = 24 + j
        add = make_add(b)
        h = PROG_CHORUS_16[j]
        _, b_note, lc_note, timp = HARM[h]
        is_hemi = (j == 6)
        accents = [0, 2, 4] if is_hemi else [0, 3]
        b2 = (j >= 8)

        for idx, (t, k, d) in enumerate(line(BARS_CHORUS_16[j])):
            is_acc = (t in accents)
            gate = 0.78 if is_hemi else (0.94 if d >= 3 else 0.88)
            v_lead = (104 if b2 else 98) if is_acc else (78 if b2 else 72)
            add(5, t, k, d * gate, v_lead)
            ck = k - 24 if k >= 83 else k - 12
            add(6, t + 0.012, ck, d * gate, (92 if b2 else 86) if is_acc else 68)
            if d >= 2 or is_acc:
                hk = k - 24 if k >= 81 else k - 12
                add(7, t + 0.018, hk, min(d * gate, 2.7), (88 if b2 else 82) if is_acc else 58)

        if j == 15:
            add(3, 0, b_note, 3.6, 102)
            add(4, 0, lc_note, 4.4, 82)
            add_velvet_chords(add, h, 60, high=True, dur=4.5)
            add(0, 0, b_note + 12, 3.4, 84)
            for k in PAD_L['BH']:
                add(0, 0, k, 3.2, 72)
            add(9, 0, 35, 0.24, 114)
            add(9, 0, 36, 0.24, 106)
            add(8, 0, timp, 0.65, 98)
            add(11, 0, 57, 0.85, 90)
            continue

        add_velvet_chords(add, h, 58 if b2 else 54, high=True, hemiola=is_hemi)
        add_piano_layer(add, h, mode='hemiola' if is_hemi else 'chorus', high=b2)
        add_warm_low_end(add, h, mode='hemiola' if is_hemi else 'chorus')

        for t in accents:
            is_down = (t == 0)
            vk = 114 if is_down else (102 if is_hemi else 92)
            add(9, t, 35, 0.22, vk)
            add(9, t, 36, 0.22, vk - 6)
            add(8, t, timp, 0.48, 96 if is_down else 84)

        if is_hemi:
            add(10, 2, 38, 0.18, 98)
            add(10, 4, 38, 0.18, 110)
        else:
            add(10, 3, 38, 0.20, 106 if b2 else 100)
            add(9, 2, 35, 0.16, 68)
            if b2:
                add(9, 5, 35, 0.18, 78)

        if j in (3, 7, 11, 14):
            for t, vt in [(4.5, 76), (5.0, 88), (5.5, 98)]:
                add(9, t, 45, 0.18, vt)
        if j in (0, 4, 8, 12):
            add(11, 0, 57 if j in (0, 8) else 49, 0.75, 90 if j in (0, 8) else 78)
        for t in (0, 2, 3, 5):
            add(11, t, 51, 0.15, 50 if t in (0, 3) else 28)

    # =========================================================================
    # 3A. ★ EXTRA MIDDLE SECTION PART 1 (Bars 40-47): Low-End Dark Undercurrent Variation
    #     Showcases rich CelloLead + singing Bassline + crisp Piano + heavy Half-Time War Drums!
    # =========================================================================
    for j in range(8):
        b = 40 + j
        add = make_add(b)
        h = PROG_INTERLUDE_LOW[j]
        _, b_note, lc_note, timp = HARM[h]

        # Gorgeous low-register CelloLead melody (E3-C4) doubled subtly by Horn on bars 4-7!
        for t, k, d in line(BARS_INTERLUDE_LOW[j]):
            is_acc = t in (0, 3)
            gate = 0.93 if d >= 3 else 0.86
            v = (98 if is_acc else 74) + j * 1.2
            add(6, t, k, d * gate, v)
            if j >= 4 and (is_acc or d >= 2):
                add(7, t + 0.015, k + 12, d * 0.90, v - 10)

        # Clean velvet chords wide in the back + bright sparse piano punctuating above the low cello!
        add_velvet_chords(add, h, 50 + j * 2, high=False)
        add_piano_layer(add, h, mode='sparse', high=True)
        add_warm_low_end(add, h, mode='drive_low', vel_boost=-4)

        # Heavy, spacious giant-footstep war drums (leaves huge air for the rich low end to breathe!)
        add(9, 0, 35, 0.24, 108)
        add(9, 0, 36, 0.24, 98)
        add(8, 0, timp, 0.55, 92)
        if j % 2 == 1:
            add(10, 3, 38, 0.20, 96)  # Half-time massive snare crack every 2nd bar!
        else:
            add(9, 3, 35, 0.20, 84)
        if j in (3, 7):
            for t, vt in [(4.5, 72), (5.0, 84), (5.5, 96)]:
                add(9, t, 45, 0.18, vt)
        if j in (0, 4):
            add(11, 0, 49, 0.72, 76)

    # =========================================================================
    # 3B. ★ EXTRA MIDDLE SECTION PART 2 (Bars 48-55): Bare Piano + Clear Chords Breath -> RevCym #2
    # =========================================================================
    for j in range(8):
        b = 48 + j
        add = make_add(b)
        h = PROG_BRIDGE[j]
        _, b_note, lc_note, timp = HARM[h]
        ramp = j / 7.0

        if j < 7:
            add_piano_layer(add, h, mode='bare', high=(j >= 4))
            add_velvet_chords(add, h, 48 + 24 * ramp, high=(j >= 4), dur=5.7)
            add_warm_low_end(add, h, mode='sustain', vel_boost=round(-10 + 20 * ramp))
        else:
            # Bar 55: Hold dominant chord -> 0.5-bar vacuum cut for Reverse Cymbal #2 & roll!
            add(0, 0, b_note + 12, 3.2, 88)
            for k in PAD_L['BH']:
                add(0, 0, k, 3.0, 76)
            add_velvet_chords(add, h, 68, high=True, dur=3.4)
            add(3, 0, b_note, 3.2, 98)
            add(4, 0, lc_note, 3.2, 84)

        for t, k, d in line(BARS_BRIDGE[j]):
            gate = 0.93 if d >= 3 else 0.86
            v = 72 + 30 * ramp
            if j < 4:
                add(6, t, k - 12, d * gate, v)
            else:
                add(5, t, k, d * gate, v + 4)
                add(6, t + 0.012, k - 12, d * gate, v - 6)
                if j >= 6:
                    add(7, t + 0.016, k - 12, d * 0.90, v - 4)

        if j < 6:
            add(9, 0, 35, 0.22, 76 + 26 * ramp)
            if j >= 2:
                add(9, 3, 35, 0.20, 64 + 24 * ramp)
            if j >= 4:
                add(8, 0, timp, 0.48, 72 + 20 * ramp)
                add(10, 3, 38, 0.18, 68 + 24 * ramp)
        elif j == 6:
            for t in (0, 3):
                add(9, t, 35, 0.22, 110)
                add(9, t, 36, 0.22, 102)
                add(8, t, timp, 0.48, 96)
            add(10, 3, 38, 0.18, 100)
            for t, vt in [(4, 80), (5, 92), (5.5, 102)]:
                add(9, t, 45, 0.18, vt)
        else:
            add(9, 0, 35, 0.24, 116)
            add(9, 0, 36, 0.24, 108)
            add(8, 0, timp, 0.60, 104)
            add(11, 0, 57, 0.70, 88)
            for k_i, t in enumerate([3.0, 3.5, 4.0, 4.5, 5.0, 5.5]):
                frac = k_i / 5.0
                add(9, t, 45, 0.18, 54 + 62 * frac)
                add(8, t, timp, 0.24, 50 + 64 * frac)
                add(10, t, 38, 0.16, 54 + 62 * frac)

    # =========================================================================
    # 4. SECTION 4 (Bars 56-71): Variation II Blazing Reprise (after RevCym #2!)
    # =========================================================================
    write_main_section(56, BARS_VAR2, HEMI_VAR2, var2=True)

    # =========================================================================
    # 5. ★ SECTION 5 (Bars 72-80): FINALE REPEAT + AA -> BB -> CC HEAVY DETACHED VARIATION!
    #    Bars 72-77: Repeat blazing A' climax through C6-G5-E5 & A5-G5-E5
    #    Bar  78:    AA — F#5! [cut] F#5! (B dominant heavy marcato)
    #    Bar  79:    BB — D#5! [cut] D#5! (B/D# leading-tone heavy marcato)
    #    Bar  80:    CC — E5!  [cut] E5!  (E minor tonic heavy marcato)
    # =========================================================================
    for j in range(6):
        b = 72 + j
        add = make_add(b)
        m_idx = 8 + j
        h = PROG_MAIN[m_idx]
        _, b_note, lc_note, timp = HARM[h]
        is_hemi = m_idx in HEMI_REFINED
        accents = [0, 2, 4] if is_hemi else [0, 3]

        bar_notes = list(line(BARS_REFINED[m_idx]))
        for idx, (t, k, d) in enumerate(bar_notes):
            is_acc = (t in accents)
            next_t = bar_notes[idx + 1][0] if idx + 1 < len(bar_notes) else 6
            before_acc = (next_t in accents) or (next_t == 6)
            gate = 0.72 if (before_acc and d == 1) else (0.82 if before_acc else (0.92 if d >= 3 else 0.85))
            if is_hemi:
                gate = 0.76
            v = 110 if is_acc else 82
            add(5, t, k, d * gate, v)                                 # ViolinLead max burn
            add(6, t + 0.010, k - 24 if k >= 81 else k - 12, d * gate, v - 8)  # Cello octave roar
            add(7, t + 0.015, k - 24 if k >= 81 else k - 12, min(d * gate, 2.4), v - 10)  # Horn brass power
            # Piano doubles the climax melody in bright ringing octaves on accents!
            if is_acc or d >= 2:
                add(0, t, k, d * gate * 0.90, v - 14)

        add_velvet_chords(add, h, 64, high=True, hemiola=is_hemi)
        add_piano_layer(add, h, mode='hemiola' if is_hemi else 'crisp', high=True)
        add_warm_low_end(add, h, mode='hemiola' if is_hemi else 'drive_high', vel_boost=6)

        for t in accents:
            is_down = (t == 0)
            vk = 118 if is_down else (106 if is_hemi else 96)
            add(9, t, 35, 0.22, vk)
            add(9, t, 36, 0.22, vk - 4)
            add(8, t, timp, 0.48, 104 if is_down else 92)

        if is_hemi:
            add(10, 2, 38, 0.18, 104)
            add(10, 4, 38, 0.18, 114)
        else:
            add(10, 3, 38, 0.18, 110)
            add(9, 5, 35, 0.18, 82)
        if j == 3:
            for t, vt in [(4.5, 84), (5.0, 96), (5.5, 108)]:
                add(9, t, 45, 0.18, vt)
        if j in (0, 4):
            add(11, 0, 57, 0.78, 96)
        for t in (0, 2, 3, 5):
            add(11, t, 51, 0.15, 54 if t in (0, 3) else 30)

    # ★ BARS 78, 79 & 80: THE REQUESTED AA -> BB -> CC HEAVY DETACHED ACCENT (MARCATO) VARIATION!
    # Final three closing notes: F#5(78) -> D#5(75) -> E5(76), each hit twice full-bodied (~0.43s) with crisp ~0.17s break!
    finale_bars = [
        # Bar 78: AA — F#5! [cut] F#5! (B dominant heavy marcato)
        (78, 78, 35, 54, 66, 'B'),
        # Bar 79: BB — D#5! [cut] D#5! (B/D# rising slash-bass leading-tone heavy marcato!)
        (79, 75, 39, 51, 63, 'B'),
        # Bar 80: CC — E5!  [cut] E5!  (E minor tonic heavy marcato!)
        (80, 76, 28, 52, 64, 'e'),
    ]
    for b_idx, (b, k_lead, k_bass, k_cel, k_hrn, h_sym) in enumerate(finale_bars):
        add = make_add(b)
        for hit_i, (t, cym) in enumerate([(0.0, 57), (3.0, 49)]):
            boost = (3 if hit_i == 1 else 0) + b_idx * 3
            marc = 2.15  # full heavy tone (~0.43s) followed by a clean ~0.17s detached break before next hit!
            v_max = min(124, 114 + boost)
            add(5, t, k_lead, marc, v_max)               # ViolinLead full heavy detached accent!
            add(6, t, k_cel,  marc, v_max - 4)           # CelloLead octave below!
            add(7, t, k_hrn,  marc, v_max - 6)           # Horn brass full punch!
            add(0, t, k_lead, marc, v_max - 4)           # Piano right hand heavy octave!
            add(0, t, k_lead - 12, marc, v_max - 8)
            add(0, t, k_bass + 12 if k_bass < 35 else k_bass, marc, v_max - 4)
            add(3, t, k_bass, marc + 0.05, v_max)        # Electric bass full weight with clean stop!
            add(4, t, k_bass + 12 if k_bass < 35 else k_bass, marc, v_max - 10)
            for ck in PAD_L[h_sym + 'H']:
                add(1, t, ck, marc, 90 + boost)
            for ck in PAD_R[h_sym + 'H']:
                add(2, t, ck, marc, 90 + boost)
            # MASSIVE DRUM SLAM: Double Kick + Hard Snare + Timpani + Crash!
            add(9, t, 35, 0.22, v_max)
            add(9, t, 36, 0.22, v_max - 2)
            add(10, t, 38, 0.18, v_max)
            add(8, t, TIMP_ROOT[h_sym], 0.52, v_max - 2)
            add(11, t, cym, 0.58, 94 + boost)

        # Clean detached breath between hits; tight twin-drum fill after 2nd E5! into Bar 81 finale.
        if b_idx == 2:
            add(9, 5.25, 45, 0.14, 98)
            add(9, 5.60, 35, 0.14, 112)
            add(10, 5.25, 38, 0.12, 96)
            add(10, 5.60, 38, 0.12, 116)

    # =========================================================================
    # 6. FINAL IMPACT & LINGERING OUTRO (Bars 81-85)
    # =========================================================================
    # Bar 81: Giant final landing chord ringing out into calm
    add81 = make_add(81)
    add81(5, 0, 76, 4.8, 108)
    add81(6, 0, 52, 5.2, 98)
    add81(7, 0, 64, 4.8, 96)
    add81(3, 0, 28, 5.4, 110)
    add81(4, 0, 40, 11.0, 82)
    add81(0, 0, 40, 5.4, 94)
    add81(0, 0, 52, 5.4, 86)
    add81(0, 0, 64, 5.0, 78)
    add_velvet_chords(add81, 'e', 74, high=True, dur=5.6)
    add81(9, 0, 35, 0.25, 122)
    add81(9, 0, 36, 0.25, 118)
    add81(8, 0, 40, 0.70, 112)
    add81(10, 0, 38, 0.22, 110)
    add81(11, 0, 57, 1.0, 104)

    # Bars 82-85: Warm velvet E-minor bed + tender low piano ghost echo
    add82 = make_add(82)
    add_velvet_chords(add82, 'e', 50, high=False, dur=11.5)
    add83 = make_add(83)
    for t, k, d in line('52/2 54 55/2 52'):
        add83(0, t, k, d * 0.93, 66 if t in (0, 3) else 54)
    add84 = make_add(84)
    add84(0, 0, 54, 2.2, 60)
    add84(0, 2, 51, 1.4, 52)
    add84(0, 3, 47, 4.5, 58)
    add85 = make_add(85)
    add85(0, 0, 40, 5.5, 62)
    add85(0, 0, 52, 5.5, 56)

    return tr


def render_v3(tracks, patches, rev_path, rev_dur, title='01-ToweringAntlers-HorizonV3', render_id='stagHorizon_v3'):
    num_bars = 86
    length = num_bars * BAR_SEC
    mf = mido.MidiFile(ticks_per_beat=480)
    conductor = mf.add_track('Tempo')
    conductor.append(mido.MetaMessage('time_signature', numerator=6, denominator=8, clocks_per_click=36))
    conductor.append(mido.MetaMessage('set_tempo', tempo=mido.bpm2tempo(BPM), time=0))

    # Calibrated toward Threat Horizon's smooth, warm, non-fatiguing master curve
    # (1.0 dB presence reduction tames harsh 3-6kHz glare while 44ms attack keeps drum & staccato punches explosive!)
    project = f'''<REAPER_PROJECT 0.1 "7.86/win64" 0
  TEMPO {BPM} 6 8
  ZOOM 12 0 0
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
      -17 1.32 44 125 5.0 0.95
    >
  >
'''
    sends = []
    for i, (inst, label, prog, pan, trim, hp, pres, room, send) in enumerate(V3_MIX):
        ch = 9 if inst == 'KitMix' else (i if i < 9 else 10)
        tr = mf.add_track(label)
        if ch != 9:
            tr.append(mido.Message('program_change', channel=ch, program=prog))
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
            tr.append(mido.Message('note_on' if v else 'note_off', channel=ch, note=k, velocity=v, time=tick - last))
            last = tick
        tr.append(mido.MetaMessage('end_of_track', time=max(0, num_bars * 1440 - last)))
        item = midi_track(tr, 480, 0, length + 2.8).replace('      MUTE 1 0\n', '').replace('MIDI · ', '')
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

    # Self-contained reverse cymbal in both out/ and m.tmp/ (pure ASCII relative path, zero REAPER prompts)
    local_rev = out / rev_path.name
    rev_bytes = rev_path.read_bytes()
    local_rev.write_bytes(rev_bytes)
    (m.tmp / rev_path.name).write_bytes(rev_bytes)

    rev_items = ''
    for hit_bar, label in [(8, 'RevCym Intro->Battle'), (56, 'RevCym Bridge->Var2')]:
        start_pos = hit_bar * BAR_SEC - rev_dur
        rev_items += f'''    <ITEM
      POSITION {start_pos:.6f}
      LENGTH {rev_dur:.6f}
      LOOP 0
      NAME "{label}"
      <SOURCE WAVE
        FILE "{local_rev.name}"
      >
    >
'''
    project += f'''  <TRACK
    NAME "Reverse Cymbal"
    VOLPAN 0.84 0 -1 -1 1
{rev_items}  >
'''
    sends.append(f"    AUXRECV {len(V3_MIX)} 0 0.25 0 0 0 0 0 0 -1:U 0 -1 ''")

    project += (
        '  <TRACK\n    NAME "Valley"\n    VOLPAN 1 0 -1 -1 1\n'
        + '\n'.join(sends)
        + '''
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/D9Chamber" ""
        0 1.36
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
    # Gentle Threat-Horizon-matched tonal polish: +1.1 dB warm body @ 420Hz, -2.2 dB smooth air shelf >= 4.2kHz
    toned_wav = m.tmp / f'{render_id}_toned.wav'
    tone_af = 'equalizer=f=420:width_type=q:w=0.8:g=1.1,highshelf=f=4200:width_type=q:w=0.7:g=-2.2'
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(wav), '-af', tone_af, '-c:a', 'pcm_s24le', str(toned_wav)],
        check=True,
    )
    lu, pk, _ = levels(toned_wav)
    gain = min(-18.0 - lu, -1.6 - pk)
    mp3_path = out / f'{title}.mp3'
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(toned_wav), '-af', f'volume={gain}dB', '-metadata', 'comment=' + credit, '-b:a', '320k', str(mp3_path)],
        check=True,
    )
    print(f'{title}: {levels(mp3_path)} (len={length:.2f}s)', flush=True)
    return mp3_path


def main():
    rev_path, rev_dur = ensure_reverse_cymbal()
    tr = build_v3_tracks()
    keys_by_inst = {}
    for j, info in enumerate(V3_MIX):
        keys_by_inst.setdefault(info[0], set()).update(k for _, k, _, _ in tr[j])
    patches = {inst: extend(inst, keys, 'StagHV3') for inst, keys in keys_by_inst.items()}
    render_v3(tr, patches, rev_path, rev_dur)


if __name__ == '__main__':
    main()
