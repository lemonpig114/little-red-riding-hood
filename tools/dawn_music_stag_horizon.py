"""Stag Phase I Extended Band + Orchestra Arrangement (68 bars, ~82s, 150 BPM, 6/8, E minor).
Draws structural clarity & lush chordal depth behind crisp piano from 'Threat Horizon.mp3',
while keeping strong modern drums, deep comfortable D9Bass, and Violin+Cello+Horn giant-stag lead.
Run: py -X utf8 tools/dawn_music_stag_horizon.py
"""
from pathlib import Path
from dawn_music_stag import m, np, sf, levels, subprocess, mido, midi_track, line, extend, credit
from dawn_music_stag_band import ensure_reverse_cymbal, BARS_REFINED, CHORDS_REFINED, HEMI_REFINED

out = m.base / 'stag' / '01-Horizon'
out.mkdir(parents=True, exist_ok=True)

BPM = 150
BAR_SEC = 180.0 / BPM  # 1.2s per 6/8 bar

# Lush, voice-led 3-note mid-register string pad voicings (sit right BEHIND the crisp piano!)
# Carefully voice-led in E4-E5 pocket so chord changes bloom clearly without muddying bass.
PAD_VOICING = {
    'e':  (59, 64, 67),  # B3, E4, G4
    'eH': (64, 67, 71),  # E4, G4, B4 (higher bloom for chorus/climax)
    'B':  (59, 63, 66),  # B3, D#4, F#4
    'BH': (63, 66, 71),  # D#4, F#4, B4
    'C':  (60, 64, 67),  # C4, E4, G4
    'CH': (64, 67, 72),  # E4, G4, C5
    'D':  (62, 66, 69),  # D4, F#4, A4
    'DH': (66, 69, 74),  # F#4, A4, D5
    'G':  (59, 62, 67),  # B3, D4, G4
    'GH': (62, 67, 71),  # D4, G4, B4
    'a':  (60, 64, 69),  # C4, E4, A4
    'aH': (64, 69, 72),  # E4, A4, C5
}

# Clean electric bass roots (D9Bass sweet spot: deep, punchy, comfortable E1-D2)
BASS_ROOT = {
    'e': 28,  # E1
    'G': 31,  # G1
    'a': 33,  # A1
    'B': 35,  # B1
    'C': 36,  # C2
    'D': 38,  # D2
}

# Timpani roots (resonant low-mid punch)
TIMP_ROOT = {
    'e': 40, 'G': 43, 'a': 45, 'B': 47, 'C': 48, 'D': 50,
}

# Extended 16-bar Chorus (B1: emotional surge + B2: brief G-major light -> tragic fate return)
BARS_CHORUS_16 = [
    # B1 (8 bars): soaring Violin+Cello octave unison over rich lush chords
    '79/3 84/2 83',
    '81/3 78/2 74',
    '76/2 79 83/2 81',
    '79/2 78 75/3',
    '79/3 84/2 83',
    '86/3 81/2 78',
    '83/2 78/2 75/2',
    '76/3 79/2 78',
    # B2 (8 bars): emotional crest through G major -> dark descent -> desperate tension
    '84/3 83/2 79',
    '86/3 81/2 78',
    '83/3 79/2 76',
    '79/3 76/2 71',
    '81/3 79/2 76',
    '84/2 83 79/2 76',
    '78/2 76 75/2 78',
    '75/3 - - -',
]
CHORDS_CHORUS_16 = 'CDeBCDBeCDGeaCBB'
HEMI_CHORUS_16 = {6}

# Bridge (8 bars): stripped-back emotional breath (crisp piano arpeggios + clear lush string chords + heartbeat kick)
# Melodic cello/violin dialogue emerging from Bars 4-7 to launch the Final Climax!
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
CHORDS_BRIDGE = 'eCeBCDGB'  # wait: last bar B for fierce dominant pull!
CHORDS_BRIDGE = 'eCeBCDaB'

# Clean, de-cluttered mix (no muddy viola sawing! Dedicated warm StringChords behind crisp piano + punchy drums!)
# (inst, label, prog, pan, trim_dB, hp_Hz, reverb_send)
HORIZON_MIX = [
    ('StagA11Piano', 'Piano',        0,  -.10,  1.6,  34, .17),  # 0: Crystal-clear foreground piano & rhythmic arps
    ('LR3Second',    'StringChords',48,   .08, -0.8, 130, .33),  # 1: Lush, clearly audible chord bed BEHIND the piano!
    ('D9Bass',       'Bass',        33,   .00,  1.5,  34, .04),  # 2: Deep, tight, comfortable electric bass
    ('LR3Celli',     'CelloLead',   42,   .18,  1.6,  70, .19),  # 3: Giant low lead + Violin/Cello octave unison
    ('LR3First',     'ViolinLead',  48,  -.16,  2.0, 180, .21),  # 4: Razor-sharp emotional Violin lead
    ('LR2Horn',      'Horn',        60,   .12, -0.4,  95, .22),  # 5: Ancient giant brass weight on low lead & crests
    ('Timpani',      'Timpani',     47,   .00, -1.0,  38, .15),  # 6: Deep orchestral sub-hits
    ('KitMix',       'KickTom',      0,   .00,  1.8,  30, .06),  # 7: Punchy modern kick & war toms
    ('KitMix',       'Snare',        0,   .05,  1.5, 115, .13),  # 8: Crisp, authoritative battle snare cutting through
    ('KitMix',       'Cymbals',      0,  -.16, -4.6, 400, .21),  # 9: Clean Ride / Hat / Crash punctuation
]


def add_piano_arp(add, ch_sym, mode='clean', high=False):
    """Crisp, musical 6/8 piano patterns (never muddy chords!) so the string chords shine right behind it."""
    r_mid, m3, m5 = PAD_VOICING[ch_sym + ('H' if high else '')]
    p_bass = BASS_ROOT[ch_sym] + 12  # E2(40)..D3(50)

    if mode == 'battle_sparse':
        # Clean beat-1 & beat-4 piano anchors during low Cello/Horn lead so melody cuts like an axe!
        add(0, 0, p_bass, 2.0, 76)
        add(0, 0, m5, 1.3, 66)
        add(0, 3, p_bass + 12 if p_bass <= 45 else p_bass, 1.6, 72)
        add(0, 3, r_mid + 12, 1.1, 68)
        add(0, 5, m5, 0.70, 52)
    elif mode == 'battle_crisp':
        # Threat-Horizon-inspired crisp rhythmic piano: firm beat-1/4 octave + sparkling 6/8 inner pulse
        add(0, 0, p_bass, 1.9, 82)
        add(0, 0, r_mid, 1.2, 74)
        add(0, 1, m3, 0.72, 54)
        add(0, 2, m5, 0.72, 60)
        add(0, 3, p_bass + 12 if p_bass <= 45 else p_bass, 1.5, 78)
        add(0, 3, r_mid + 12, 1.1, 76)
        add(0, 4, m5, 0.72, 56)
        add(0, 5, m3, 0.72, 58)
    elif mode == 'chorus_flow':
        # Bright crystalline piano arpeggio slicing clearly through soaring chorus strings!
        add(0, 0, p_bass, 2.7, 86)
        add(0, 0, r_mid, 0.85, 78)
        add(0, 1, m3, 0.85, 66)
        add(0, 2, m5, 0.85, 72)
        add(0, 3, r_mid + 12, 1.4, 88)
        add(0, 4, m5, 0.85, 68)
        add(0, 5, m3, 0.85, 64)
    elif mode == 'bridge_bare':
        # Pure crystalline piano arpeggio letting the warm string chords behind it breathe completely!
        add(0, 0, p_bass, 2.8, 74)
        add(0, 0, r_mid, 0.90, 68)
        add(0, 1, m3, 0.90, 56)
        add(0, 2, m5, 0.90, 62)
        add(0, 3, p_bass + 12 if p_bass <= 45 else p_bass, 2.4, 70)
        add(0, 3, r_mid + 12, 1.1, 70)
        add(0, 4, m5, 0.90, 56)
        add(0, 5, m3, 0.90, 54)
    elif mode == 'hemiola':
        # 2+2+2 slamming piano octaves/chords locking with triple hoof impacts
        for idx, t in enumerate((0, 2, 4)):
            v = 94 if idx == 0 else 86
            add(0, t, p_bass, 1.45, v)
            add(0, t, r_mid, 1.35, v - 6)
            add(0, t, m5, 1.35, v - 10)


def add_string_chords(add, ch_sym, vel, *, high=False, hemiola=False, dur=5.75):
    """Full, silky, clearly audible sustained string chords behind the piano (the Threat Horizon secret!)."""
    notes = PAD_VOICING[ch_sym + ('H' if high else '')]
    if hemiola:
        for idx, t in enumerate((0, 2, 4)):
            v = vel + (8 if idx == 0 else 2)
            for k in notes:
                add(1, t + 0.015, k, 1.65, v)
    else:
        for idx, k in enumerate(notes):
            # Tiny human stagger (10ms) makes chords bloom warmly and clearly
            add(1, 0.015 * idx, k, dur, vel + (4 if idx == 2 else 0))


def build_horizon_tracks():
    """68 bars (~81.6s) total:
    0-7   (9.6s):  Low-register solo piano intro + whisper chord bed from Bar 4 + Reverse Cymbal #1
    8-23  (19.2s): Verse A & A' — Clean explosive battle entry (Drums + Bass + Crisp Piano + Lush Chords + Lead)
    24-39 (19.2s): Chorus B1 & B2 — Emotional + Majestic giant stag soaring strings over clear chords & heavy drums
    40-47 (9.6s):  Bridge — Dynamic drop to bare crisp piano + breathing chords + heartbeat kick -> Reverse Cymbal #2
    48-63 (19.2s): Final Climax — Full 100% power reprise (Violin+Cello octave unison + roaring Horns + max drums)
    64-67 (4.8s):  Outro — Giant stag halt, resonant E minor chord + low piano echo
    """
    tr = [[] for _ in HORIZON_MIX]

    def make_add(b):
        def add(i, t, k, d, v):
            tr[i].append((b * 6 + t, k, d, max(16, min(122, round(v)))))
        return add

    # =========================================================================
    # 1. INTRO (Bars 0-7): Deep Low Solo Piano + Subtle Emerging String Chords
    # =========================================================================
    for b in range(8):
        add = make_add(b)
        ch = CHORDS_REFINED[b]
        low_r = BASS_ROOT[ch] + 12 if BASS_ROOT[ch] < 35 else BASS_ROOT[ch]  # E2(40), B1(35), C2(36), A1(33)
        low_5 = low_r + 7
        is_hemi = (b == 5)

        for t, k, d in line(BARS_REFINED[b]):
            k_low = k - 12  # E3-E4 ominous low solo piano
            gate = 0.80 if is_hemi else (0.93 if d >= 3 else 0.86)
            v = (70 if t == 0 else 64 if t == 3 else 56) + b * 2.2
            add(0, t, k_low, d * gate, v)

        vb = 64 + b * 2.5
        if b == 7:
            add(0, 0, low_r, 4.4, vb + 6)
            add(0, 0, low_5, 4.4, vb - 4)
        elif is_hemi:
            for idx, t in enumerate((0, 2, 4)):
                add(0, t, low_r, 1.6, vb + (6 if idx == 0 else 0))
                add(0, t, low_5, 1.6, vb - 8)
        else:
            add(0, 0, low_r, 2.8, vb)
            add(0, 0, low_5, 2.8, vb - 10)
            if b >= 4:
                add(0, 3, low_5, 2.2, vb - 8)

        # From Bar 4-7, bring in whisper-clear string chords behind the piano so harmony blooms before impact!
        if b >= 4:
            add_string_chords(add, ch, 34 + (b - 4) * 7, high=False, dur=5.6 if b < 7 else 4.2)

    # Helper for Verse / Climax 16-bar battle blocks
    def write_main_block(start_bar, climax=False):
        for j in range(16):
            b = start_bar + j
            add = make_add(b)
            ch = CHORDS_REFINED[j]
            b_root = BASS_ROOT[ch]
            b_fifth = b_root + 7 if b_root + 7 <= 43 else b_root - 5
            timp = TIMP_ROOT[ch]
            is_hemi = j in HEMI_REFINED
            accents = [0, 2, 4] if is_hemi else [0, 3]
            high_half = (j >= 8)

            # --- MELODY (Clean, unmistakable, never buried) ---
            bar_notes = list(line(BARS_REFINED[j]))
            for idx, (t, k, d) in enumerate(bar_notes):
                is_acc = (t in accents) or (t == 5 and d == 1 and k == 75)
                next_t = bar_notes[idx + 1][0] if idx + 1 < len(bar_notes) else 6
                before_acc = (next_t in accents) or (next_t == 6)
                gate = 0.72 if (before_acc and d == 1) else (0.82 if before_acc else (0.92 if d >= 3 else 0.85))
                if is_hemi:
                    gate = 0.76

                v_lead = (104 if climax else 96 if high_half else 90) if is_acc else (72 if climax else 66 if high_half else 60)

                if k < 71:
                    if climax:
                        # Final Climax: even the low phrase erupts with Violin+Cello octave unison + Horn!
                        add(4, t, k + 12, d * gate, v_lead)
                        add(3, t + 0.010, k - 12, d * gate, v_lead + 4)
                        add(5, t + 0.014, k, d * gate, v_lead - 4)
                    else:
                        # First Verse low phrase: strong Cello + roaring Horn lead + clean upper-octave Violin edge
                        add(3, t, k - 12, d * gate, v_lead + 8)
                        add(5, t + 0.010, k, d * gate, v_lead + 4)
                        add(4, t, k + 12, min(d * 0.72, 1.2) if is_acc else d * 0.65, 80 if is_acc else 50)
                else:
                    # High register: sharp emotional Violin lead + Cello octave unison on crests/accents/climax
                    add(4, t, k, d * gate, v_lead)
                    if climax or high_half or is_acc or d >= 2:
                        cello_k = k - 24 if k >= 81 else k - 12
                        add(3, t + 0.012, cello_k, d * gate, (92 if is_acc else 72) if climax else (82 if is_acc else 56))
                    if (climax or j in (4, 5, 11, 12, 13, 14)) and (d >= 2 or is_acc):
                        horn_k = k - 12 if k <= 79 else k - 24
                        add(5, t + 0.016, horn_k, min(d * gate, 2.4), (96 if climax else 86) if is_acc else 60)

            # --- BAR 15 (END OF BLOCK): TURNAROUND TO CHORUS OR FINAL DEAD STOP ---
            if j == 15:
                if climax:
                    # Massive final double-hoof dead stop!
                    for t, vd, vb in [(0, 114, 108), (3, 122, 116)]:
                        add(7, t, 35, 0.22, vd)
                        add(7, t, 36, 0.22, vd - 4)
                        add(6, t, timp, 0.58, vd - 6)
                        add(8, t, 38, 0.20, vd - 4)
                        add(2, t, b_root, 1.3 if t == 0 else 1.6, vb)
                        add(0, t, b_root + 12, 1.2, vb - 8)
                        add(0, t, b_root + 24, 1.2, vb - 12)
                        add(3, t, b_root + 12, 1.4, vb - 6)
                        add(5, t, 55 if t == 0 else 52, 1.4, vb - 8)
                    add(9, 0, 57, 0.80, 96)
                    add(9, 3, 49, 0.90, 104)
                    add_string_chords(add, 'e', 78, high=True, dur=2.2)
                    continue
                else:
                    # End of Verse A' (Bar 23): crisp landing + emotional fill surging into Chorus!
                    add(2, 0, b_root, 3.0, 102)
                    add(2, 4.5, 31, 0.45, 84)  # G1 -> B1 walking bass right into C2 Chorus!
                    add(2, 5.0, 35, 0.90, 94)
                    add_string_chords(add, 'e', 62, high=False, dur=4.5)
                    add_piano_arp(add, 'e', mode='battle_crisp', high=False)
                    add(7, 0, 35, 0.22, 110)
                    add(7, 0, 36, 0.22, 102)
                    add(6, 0, timp, 0.55, 96)
                    add(9, 0, 57, 0.75, 92)
                    for t, vt in [(4.0, 74), (4.5, 82), (5.0, 92), (5.5, 102)]:
                        add(7, t, 45, 0.18, vt)
                    add(8, 5.0, 38, 0.16, 82)
                    add(8, 5.5, 38, 0.16, 98)
                    continue

            # --- BAR 7 (HALF CADENCE CATCH + WAR-DRUM ROLL) ---
            if j == 7:
                add(2, 0, b_root, 2.5, 100)
                add(2, 5.0, b_root, 0.90, 88)
                add_string_chords(add, ch, 64 if climax else 56, high=climax, dur=3.4)
                add(0, 0, b_root + 12, 2.4, 86)
                for k in PAD_VOICING[ch]:
                    add(0, 0, k, 2.2, 74)
                add(7, 0, 35, 0.22, 110)
                add(7, 0, 36, 0.22, 102)
                add(6, 0, timp, 0.55, 96)
                add(8, 0, 38, 0.20, 90)
                add(9, 0, 57, 0.65, 86)
                for k_i, t in enumerate([3.5, 4.0, 4.5, 5.0, 5.5]):
                    frac = k_i / 4.0
                    add(7, t, 45, 0.18, 50 + 60 * frac)
                    add(6, t, timp, 0.24, 46 + 60 * frac)
                    if t >= 4.5:
                        add(8, t, 38, 0.16, 62 + 46 * frac)
                continue

            # --- CLEAR LUSH STRING CHORDS RIGHT BEHIND CRISP PIANO! ---
            pad_vel = 64 if climax else (58 if high_half else 52)
            add_string_chords(add, ch, pad_vel, high=(climax or j in (11, 12)), hemiola=is_hemi)
            p_mode = 'hemiola' if is_hemi else ('battle_sparse' if (not climax and j < 4) else 'battle_crisp')
            add_piano_arp(add, ch, mode=p_mode, high=(climax and high_half))

            # --- ELECTRIC BASS (DEEP, PUNCHY, COMFORTABLE GROOVE) ---
            if is_hemi:
                for idx, t in enumerate((0, 2, 4)):
                    add(2, t, b_root, 1.55, 108 if idx == 0 else 98)
            else:
                add(2, 0, b_root, 2.4, 106 if (climax or high_half) else 98)
                add(2, 3, b_root if not high_half else b_fifth, 1.8, 94 if (climax or high_half) else 86)
                if high_half or climax:
                    add(2, 5, b_root, 0.80, 78)

            # --- MODERN POWERFUL DRUMS & TIMPANI (STRONG ACCENTS, ZERO CLUTTER) ---
            for t in accents:
                is_down = (t == 0)
                vk = (116 if climax else 110 if high_half else 104) if is_down else (100 if is_hemi else 90)
                add(7, t, 35, 0.20, vk)
                if is_down or is_hemi or climax:
                    add(7, t, 36, 0.20, vk - 6)
                add(6, t, timp, 0.44, (100 if climax else 94 if high_half else 86) if is_down else (88 if is_hemi else 76))

            if is_hemi:
                add(8, 2, 38, 0.18, 96)
                add(8, 4, 38, 0.18, 108)
            else:
                add(8, 3, 38, 0.18, 104 if climax else (96 if high_half else 88))
                if high_half or climax:
                    add(7, 5, 35, 0.18, 76 if climax else 68)  # rock-style kick pickup into beat 1!

            # Clean tom fills at phrase landmarks
            if j in (3, 11):
                for t, vt in [(4.5, 76), (5.0, 88), (5.5, 98)]:
                    add(7, t, 45, 0.18, vt)
            elif j in (6, 14):
                for t, vt in [(2, 76), (4, 86), (5, 96), (5.5, 104)]:
                    add(7, t, 45, 0.18, vt)

            # Cymbals: big Crash on section hits, clean Hat/Ride pocket
            if j in (0, 4, 8, 12):
                cym = 57 if j in (0, 8, 12) else 49
                add(9, 0, cym, 0.72, 96 if (climax or j in (0, 8)) else 80)
            hat = 51 if (climax or j >= 11) else 42
            for t in (0, 2, 3, 5) if (climax or high_half) else (0, 3):
                add(9, t, hat, 0.14, 54 if t in (0, 3) else 30)

    # =========================================================================
    # 2. VERSE A & A' (Bars 8-23): First Explosive Battle Entry
    # =========================================================================
    write_main_block(8, climax=False)

    # =========================================================================
    # 3. CHORUS B1 & B2 (Bars 24-39): Emotional + Majestic Soaring Strings!
    # =========================================================================
    for j in range(16):
        b = 24 + j
        add = make_add(b)
        ch = CHORDS_CHORUS_16[j]
        b_root = BASS_ROOT[ch]
        b_fifth = b_root + 7 if b_root + 7 <= 43 else b_root - 5
        timp = TIMP_ROOT[ch]
        is_hemi = j in HEMI_CHORUS_16
        accents = [0, 2, 4] if is_hemi else [0, 3]
        b2 = (j >= 8)

        # --- SOARING VIOLIN + CELLO OCTAVE UNISON + HORN EMOTIONAL SWELL ---
        bar_notes = list(line(BARS_CHORUS_16[j]))
        for idx, (t, k, d) in enumerate(bar_notes):
            is_acc = (t in accents)
            gate = 0.78 if is_hemi else (0.94 if d >= 3 else 0.88)
            v_lead = (102 if b2 else 96) if is_acc else (76 if b2 else 70)
            add(4, t, k, d * gate, v_lead)
            # Rich Cello octave below singing right alongside Violin!
            cello_k = k - 24 if k >= 83 else k - 12
            add(3, t + 0.012, cello_k, d * gate, (92 if b2 else 86) if is_acc else 68)
            # Warm Horn majesty on sustained emotional peaks
            if d >= 2 or is_acc:
                horn_k = k - 24 if k >= 81 else k - 12
                add(5, t + 0.018, horn_k, min(d * gate, 2.7), (90 if b2 else 82) if is_acc else 60)

        # Last bar of Chorus (j==15): dramatic emotional hold fading into bare Bridge
        if j == 15:
            add(2, 0, b_root, 3.6, 98)
            add_string_chords(add, ch, 64, high=True, dur=4.5)
            add(0, 0, b_root + 12, 3.4, 82)
            for k in PAD_VOICING['BH']:
                add(0, 0, k, 3.2, 72)
            add(7, 0, 35, 0.24, 112)
            add(7, 0, 36, 0.24, 104)
            add(6, 0, timp, 0.65, 98)
            add(9, 0, 57, 0.90, 94)
            continue

        # --- LUSH CLEAR STRING CHORDS + FLOWING CRISP PIANO ARPEGGIOS ---
        add_string_chords(add, ch, 62 if b2 else 56, high=True, hemiola=is_hemi)
        add_piano_arp(add, ch, mode='hemiola' if is_hemi else 'chorus_flow', high=b2)

        # --- DEEP COMFORTABLE DRIVING BASS ---
        if is_hemi:
            for idx, t in enumerate((0, 2, 4)):
                add(2, t, b_root, 1.55, 108 if idx == 0 else 98)
        else:
            add(2, 0, b_root, 2.5, 106)
            add(2, 3, b_root, 1.8, 94)
            add(2, 5, b_fifth, 0.85, 84)

        # --- AUTHORITATIVE CHORUS DRUMS (WIDE, HEAVY, BURNING!) ---
        for t in accents:
            is_down = (t == 0)
            vk = 114 if is_down else (102 if is_hemi else 92)
            add(7, t, 35, 0.22, vk)
            add(7, t, 36, 0.22, vk - 6)
            add(6, t, timp, 0.48, 96 if is_down else 84)

        if is_hemi:
            add(8, 2, 38, 0.18, 96)
            add(8, 4, 38, 0.18, 108)
        else:
            add(8, 3, 38, 0.20, 102 if b2 else 96)
            add(7, 2, 35, 0.16, 66)  # subtle heartbeat double-kick feel before snare
            if b2:
                add(7, 5, 35, 0.18, 76)

        if j in (3, 7, 11, 14):
            for t, vt in [(4.5, 76), (5.0, 88), (5.5, 98)]:
                add(7, t, 45, 0.18, vt)

        if j in (0, 4, 8, 12):
            add(9, 0, 57 if j in (0, 8) else 49, 0.78, 94 if j in (0, 8) else 82)
        for t in (0, 2, 3, 5):
            add(9, t, 51, 0.15, 56 if t in (0, 3) else 32)

    # =========================================================================
    # 4. BRIDGE (Bars 40-47): Dynamic Drop! Bare Piano + Lush Chords + Heartbeat Kick
    #    Builds immense emotional tension -> Reverse Cymbal #2 -> Final Climax!
    # =========================================================================
    for j in range(8):
        b = 40 + j
        add = make_add(b)
        ch = CHORDS_BRIDGE[j]
        b_root = BASS_ROOT[ch]
        timp = TIMP_ROOT[ch]
        ramp = j / 7.0

        # Crystal-clear piano arpeggio + clearly audible warm string chords directly behind it!
        if j < 7:
            add_piano_arp(add, ch, mode='bridge_bare', high=(j >= 4))
            add_string_chords(add, ch, 48 + 24 * ramp, high=(j >= 4), dur=5.7)
        else:
            # Bar 47: sustain dominant chord through beat 3.5, then leave vacuum air for Reverse Cymbal #2 & roll!
            add(0, 0, BASS_ROOT[ch] + 12, 3.2, 86)
            for k in PAD_VOICING['BH']:
                add(0, 0, k, 3.0, 76)
            add_string_chords(add, ch, 70, high=True, dur=3.5)

        # Warm sustained electric bass enters softly and grows into a roar
        add(2, 0, b_root, 4.8 if j < 6 else 2.6, 66 + 34 * ramp)
        if j >= 6:
            add(2, 3, b_root, 2.2, 92)

        # Emotional Cello -> Violin rising dialogue from Bar 42 to Bar 47
        for t, k, d in line(BARS_BRIDGE[j]):
            gate = 0.93 if d >= 3 else 0.86
            v = 68 + 32 * ramp
            if j < 4:
                add(3, t, k - 12, d * gate, v)  # tender, dark solo Cello
            else:
                add(4, t, k, d * gate, v)       # Violin takes over and climbs!
                add(3, t + 0.012, k - 12, d * gate, v - 8)
                if j >= 6:
                    add(5, t + 0.016, k - 12, d * 0.90, v - 4)

        # Deep heartbeat kick (bars 40-45) -> savage escalating war-drum roll (bars 46-47)!
        if j < 6:
            add(7, 0, 35, 0.22, 74 + 26 * ramp)
            if j >= 2:
                add(7, 3, 35, 0.20, 62 + 24 * ramp)
            if j >= 4:
                add(6, 0, timp, 0.48, 72 + 20 * ramp)
                add(8, 3, 38, 0.18, 66 + 22 * ramp)
        elif j == 6:
            for t in (0, 3):
                add(7, t, 35, 0.22, 108)
                add(7, t, 36, 0.22, 100)
                add(6, t, timp, 0.48, 94)
            add(8, 3, 38, 0.18, 96)
            for t, vt in [(4, 78), (5, 90), (5.5, 100)]:
                add(7, t, 45, 0.18, vt)
        else:
            # Bar 47: Massive dominant catch + escalating snare/tom/timpani roll alongside Reverse Cymbal #2!
            add(7, 0, 35, 0.24, 114)
            add(7, 0, 36, 0.24, 106)
            add(6, 0, timp, 0.60, 102)
            add(9, 0, 57, 0.70, 88)
            for k_i, t in enumerate([3.0, 3.5, 4.0, 4.5, 5.0, 5.5]):
                frac = k_i / 5.0
                add(7, t, 45, 0.18, 52 + 62 * frac)
                add(6, t, timp, 0.24, 48 + 64 * frac)
                add(8, t, 38, 0.16, 50 + 62 * frac)

    # =========================================================================
    # 5. FINAL CLIMAX (Bars 48-63): 100% Full Power Reprise -> Double-Hoof Dead Stop
    # =========================================================================
    write_main_block(48, climax=True)

    # =========================================================================
    # 6. OUTRO ECHO (Bars 64-67): Lingering Giant Stag Breath
    # =========================================================================
    for j in range(4):
        b = 64 + j
        add = make_add(b)
        if j == 0:
            # Sustained dark E minor chord fading out after the stop
            add_string_chords(add, 'e', 52, high=False, dur=10.5)
            add(3, 0, 40, 10.5, 54)
            add(0, 0, 40, 5.5, 62)
        if j == 1:
            # Quiet low piano ghost of the 4-note 01 signature
            for t, k, d in line('52/2 54 55/2 52'):
                add(0, t, k, d * 0.92, 56 if t in (0, 3) else 46)
        if j == 2:
            add(0, 0, 54, 2.2, 52)
            add(0, 2, 51, 1.4, 46)
            add(0, 3, 47, 4.5, 50)
        if j == 3:
            add(0, 0, 40, 5.2, 54)
            add(0, 0, 52, 5.2, 50)

    return tr


def render_horizon(tracks, patches, rev_path, rev_dur, title='01-ToweringAntlers-Horizon', render_id='stagHorizon_v1'):
    num_bars = 68
    length = num_bars * BAR_SEC
    mf = mido.MidiFile(ticks_per_beat=480)
    conductor = mf.add_track('Tempo')
    conductor.append(mido.MetaMessage('time_signature', numerator=6, denominator=8, clocks_per_click=36))
    conductor.append(mido.MetaMessage('set_tempo', tempo=mido.bpm2tempo(BPM), time=0))

    # Open, dynamic master bus: preserve crisp piano transients & slamming drum punch!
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
      -16.5 1.30 45 125 4.8 0.25
    >
  >
'''
    sends = []
    for i, (inst, label, prog, pan, trim, hp, send) in enumerate(HORIZON_MIX):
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
        {trim} {hp} 0 .06 0
      >
      WAK 0 0
    >
    <ITEM''',
        ) + '\n'
        sends.append(f"    AUXRECV {i} 0 {send} 0 0 0 0 0 0 -1:U 0 -1 ''")

    # Copy reverse cymbal WAV into both out dir and m.tmp so relative FILE resolves cleanly with no Chinese path issues
    local_rev = out / rev_path.name
    rev_bytes = rev_path.read_bytes()
    local_rev.write_bytes(rev_bytes)
    (m.tmp / rev_path.name).write_bytes(rev_bytes)

    # Two Reverse Cymbal hits: #1 launching Verse (Bar 8 = 9.6s), #2 launching Final Climax (Bar 48 = 57.6s)!
    rev_items = ''
    for hit_bar, label in [(8, 'RevCym Intro->Battle'), (48, 'RevCym Bridge->Climax')]:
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
    VOLPAN 0.82 0 -1 -1 1
{rev_items}  >
'''
    sends.append(f"    AUXRECV {len(HORIZON_MIX)} 0 0.26 0 0 0 0 0 0 -1:U 0 -1 ''")

    project += (
        '  <TRACK\n    NAME "Valley"\n    VOLPAN 1 0 -1 -1 1\n'
        + '\n'.join(sends)
        + '''
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/D9Chamber" ""
        0 1.38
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
    lu, pk, _ = levels(wav)
    gain = min(-18.0 - lu, -1.6 - pk)
    mp3_path = out / f'{title}.mp3'
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(wav), '-af', f'volume={gain}dB', '-metadata', 'comment=' + credit, '-b:a', '320k', str(mp3_path)],
        check=True,
    )
    print(f'{title}: {levels(mp3_path)} (len={length:.2f}s)', flush=True)
    return wav, mp3_path


def main():
    rev_path, rev_dur = ensure_reverse_cymbal()
    tr = build_horizon_tracks()
    patches = {
        info[0]: extend(info[0], {k for _, k, _, _ in tr[j]}, 'StagHrz')
        for j, info in enumerate(HORIZON_MIX)
    }
    render_horizon(tr, patches, rev_path, rev_dur)


if __name__ == '__main__':
    main()
