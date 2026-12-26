"""Stag Phase I Band Arrangement (150 BPM, 6/8, E minor):
- Intro (Bars 0-7, 9.6s): Low-register solo piano playing the 01 motif -> Reverse Cymbal swell
- Full Band Explosion (Bars 8-39, 38.4s): Drums + D9Bass + Supporting Piano + Violin/Cello unison & Horn lead
  * Bars 8-23: Refined 01 main theme (low Cello/Horn -> Violin/Cello octave unison + sharper accents)
  * Bars 24-31: Majestic yet dangerous Chorus (B section)
  * Bars 32-39: Final Violin+Cello octave surge -> double-hoof dead stop
Also renders a 16-bar 150 BPM Melody A/B (original 01 vs refined 01) on the exact same band arrangement.
Run: py -X utf8 tools/dawn_music_stag_band.py
"""
from pathlib import Path
from dawn_music_stag import m, np, sf, levels, subprocess, mido, midi_track, line, extend, credit
from dawn_music_stag_r4 import THEMES, ORCH_CH

out = m.base / 'stag' / '01-StagBand'
out.mkdir(parents=True, exist_ok=True)

BPM = 150
BAR_SEC = 180.0 / BPM  # 1.2s per 6/8 bar

# Original R4 01 melody (16 bars)
_, BARS_ORIG, CHORDS_ORIG, HEMI_ORIG, _ = THEMES[0]

# Refined 01 melody (3 surgical upgrades: Bar 6 angular leap, Bar 8/10 razor breath cut, Bar 14 triple antler slash)
BARS_REFINED = [
    # A (0-7)
    '64/2 66 67/2 64',
    '66/2 63 59/3',
    '64/2 66 67/2 69',
    '71/3 - 71 75',
    '76/3 79/2 78',
    '79/2 76/2 72/2',
    '76/2 72 79/2 76',   # upgraded from flat descending scale -> jagged giant head-whip
    '75/3 78/2 -',
    # A' (8-15)
    '76 - 78 79/2 76',   # upgraded: razor beat-1 slam + breath cut -> fierce charge
    '78/2 75 71/3',
    '76 - 78 79/2 81',   # upgraded: matching razor charge climbing to A5
    '83/3 79/2 78',
    '84/3 79/2 76',
    '81/2 79/2 76/2',
    '83/2 78/2 75/2',    # upgraded: massive B5->F#5->D#5 triple antler slash into E5
    '76/2 - - - -',
]
CHORDS_REFINED = 'eBCBeCaBeBCGCaBe'
HEMI_REFINED = {5, 13, 14}

# 8-bar Chorus (B section): soaring yet deadly, designed for Violin + Cello octave unison + Horn
BARS_CHORUS = [
    '79/3 84/2 83',
    '81/3 78/2 74',
    '76/2 79 83/2 81',
    '79/2 78 75/3',
    '79/3 84/2 83',
    '86/3 81/2 78',
    '83/2 78/2 75/2',
    '78/3 - 71 75',
]
CHORDS_CHORUS = 'CDeBCDBB'
HEMI_CHORUS = {6}

# Bass pitch map (tight, deep, comfortable E1-D2 pocket for D9Bass)
BASS_ROOT = {
    'e': 28,  # E1
    'G': 31,  # G1
    'a': 33,  # A1
    'B': 35,  # B1
    'b': 35,  # B1
    'C': 36,  # C2
    'D': 38,  # D2
}

# Band + Orchestra hybrid mix:
# (inst, label, prog, pan, trim_dB, hp_Hz, reverb_send)
BAND_MIX = [
    ('StagA11Piano', 'Piano',   0,  -.08,  0.2,  32, .18),  # 0: Low intro solo -> driving support piano
    ('D9Bass',       'Bass',    33,  .00,  0.5,  34, .05),  # 1: Punchy, comfortable electric bass
    ('LR3Celli',     'Cello',   42,  .18,  0.8,  75, .18),  # 2: Low lead & Violin+Cello octave unison!
    ('Viola',        'Bowing',  41,  .12, -3.2, 150, .14),  # 3: Crisp spiccato rhythmic glue
    ('LR3First',     'Violin',  48, -.16,  1.8, 170, .21),  # 4: Main sharp Violin lead
    ('LR3Second',    'Violin2', 48,  .16, -0.8, 150, .20),  # 5: Harmonic thickness & unison grit
    ('LR2Horn',      'Horn',    60,  .08, -0.8,  90, .22),  # 6: Ancient giant brass weight & crests
    ('Timpani',      'Timpani', 47,  .00, -1.2,  40, .16),  # 7: Orchestral sub-impact accents
    ('KitMix',       'KickTom',  0,  .00,  0.6,  32, .07),  # 8: Modern punchy kick + driving toms
    ('KitMix',       'Snare',    0,  .06, -0.6, 110, .15),  # 9: Crisp battle snare backbeat
    ('KitMix',       'Cymbals',  0, -.16, -4.8, 380, .22),  # 10: Crash / Ride / Hat drive
]


def ensure_reverse_cymbal():
    """Render a real KitMix 57 crash hit via REAPER and reverse it into a tight 1.50s swell WAV."""
    rev_path = out / 'stag_rev_cymbal.wav'
    sr = 32000
    mf = mido.MidiFile(ticks_per_beat=480)
    tr = mf.add_track('Cym')
    tr.append(mido.Message('note_on', channel=9, note=57, velocity=108, time=0))
    tr.append(mido.Message('note_off', channel=9, note=57, velocity=0, time=960))
    tr.append(mido.MetaMessage('end_of_track', time=480))
    item = midi_track(tr, 480, 0, 3.2).replace('      MUTE 1 0\n', '').replace('MIDI · ', '')
    rpp = m.tmp / 'stag_cym_src.rpp'
    proj = '''<REAPER_PROJECT 0.1 "7.86/win64" 0
  TEMPO 150 6 8
  MASTER_VOLUME 1 0 -1 -1 1
  SAMPLERATE 32000 1 0
''' + item.replace(
        '    <ITEM',
        '''    VOLPAN 1 0 -1 -1 1
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/KitMix" ""
      >
      WAK 0 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/Stage" ""
        0 320 0 .06 0
      >
      WAK 0 0
    >
    <ITEM''',
    ) + '\n>\n'
    rpp.write_text(proj, encoding='utf8')
    m.render(rpp, 'stag_cym_src')
    x, s = sf.read(m.tmp / 'stag_cym_src.wav')
    assert s == sr
    # Take first 1.55s of natural crash decay, reverse it, and shape an exponential vacuum swell
    dur = 1.55
    n = min(len(x), round(dur * sr))
    seg = x[:n][::-1].copy()
    t = np.linspace(0.0, 1.0, n)[:, None]
    env = (t ** 2.3) * np.minimum(1.0, t / 0.04)
    # Tiny 8 ms de-click at the very peak right as beat 1 hits
    tail = round(0.008 * sr)
    env[-tail:] *= np.linspace(1.0, 0.0, tail)[:, None]
    seg *= env
    peak = np.max(np.abs(seg)) + 1e-9
    seg = seg * (0.68 / peak)
    sf.write(rev_path, seg, sr, subtype='PCM_24')
    return rev_path, dur


def add_battle_bar(tr, b, melody_bar, ch_sym, is_hemi, *, energy=1, is_chorus=False, is_half_cadence=False, is_final_stop=False):
    """Populate one 6/8 bar (index b) of the full band+orchestra arrangement.
    energy: 0 = first low-register battle half, 1 = high-register battle half, 2 = chorus / final surge.
    """
    def add(i, t, k, d, v):
        tr[i].append((b * 6 + t, k, d, max(18, min(122, round(v)))))

    root, fifth, third = ORCH_CH[ch_sym]
    b_root = BASS_ROOT[ch_sym]
    b_fifth = b_root + 7 if b_root + 7 <= 43 else b_root - 5
    timp = root + 12 if root < 45 else root
    accents = [0, 2, 4] if is_hemi else [0, 3]

    # ---- 1. MELODY: VIOLIN LEAD + CELLO OCTAVE UNISON + HORN WEIGHT ----
    bar_notes = list(line(melody_bar))
    for idx, (t, k, d) in enumerate(bar_notes):
        is_acc = (t in accents) or (t == 5 and d == 1 and k == 75)
        next_t = bar_notes[idx + 1][0] if idx + 1 < len(bar_notes) else 6
        before_acc = (next_t in accents) or (next_t == 6)
        gate = 0.72 if (before_acc and d == 1) else (0.82 if before_acc else (0.91 if d >= 3 else 0.85))
        if is_hemi:
            gate = 0.76

        v_lead = (102 if energy >= 2 else 95 if energy == 1 else 90) if is_acc else (68 if energy >= 1 else 62)

        if k < 71:
            # Low ominous battle register: Cello + Horn carry the giant body; Violin2 shadows; Violin1 bites accents
            add(2, t, k - 12, d * gate, v_lead + 4)          # Deep Cello roar (E3-B3)
            add(6, t, k, d * gate, v_lead + 2)               # Horn body (E4-B4)
            add(5, t + 0.010, k, d * gate, v_lead - 4)       # Violin2 grit
            if is_acc:
                add(4, t, k + 12, min(d * 0.72, 1.3), 78)    # High Violin1 accent flash
        else:
            # High battle register / Chorus: Violin1 sharp lead + Cello octave below unison!
            add(4, t, k, d * gate, v_lead + (4 if is_chorus else 0))
            # Violin + Cello octave unison on Chorus, high crests, and main accents!
            if is_chorus or energy >= 2 or is_acc or d >= 2:
                cello_k = k - 24 if k >= 81 else k - 12
                add(2, t + 0.012, cello_k, d * gate, (92 if is_acc else 68) if (is_chorus or energy >= 2) else (84 if is_acc else 54))
            if is_chorus or energy >= 1 or is_acc:
                add(5, t + 0.014, k - 12, d * gate, 82 if is_acc else 48)
            if (is_chorus or energy >= 2 or (energy == 1 and d >= 2)) and (d >= 2 or is_acc):
                horn_k = k - 12 if k <= 79 else k - 24
                add(6, t + 0.018, horn_k, min(d * gate, 2.5), 94 if (is_chorus or is_acc) else 62)

    # ---- 2. FINAL DEAD STOP BAR ----
    if is_final_stop:
        for t, v_d, v_b in [(0, 110, 102), (3, 120, 112)]:
            add(8, t, 35, 0.22, v_d)
            add(8, t, 36, 0.22, v_d - 4)
            add(7, t, timp, 0.55, v_d - 8)
            add(9, t, 38, 0.20, v_d - 6)
            add(1, t, b_root, 1.3 if t == 0 else 1.5, v_b)
            add(0, t, root, 1.2, v_b - 10)
            add(0, t, root + 12, 1.2, v_b - 14)
            add(0, t, fifth + 12, 1.2, v_b - 18)
            add(2, t, root + 12, 1.3, v_b - 6)
            add(6, t, third if t == 0 else root + 12, 1.3, v_b - 8)
        add(10, 0, 57, 0.75, 92)
        add(10, 3, 49, 0.85, 100)
        return

    # ---- 3. HALF-CADENCE TENSION BAR WITH WAR-DRUM ROLL ----
    if is_half_cadence:
        add(1, 0, b_root, 2.4, 98)
        add(0, 0, root, 2.2, 84)
        add(0, 0, fifth + 12, 2.2, 74)
        add(0, 0, third + 12, 2.2, 72)
        add(6, 0, third, 2.2, 90)
        add(8, 0, 35, 0.22, 108)
        add(8, 0, 36, 0.22, 100)
        add(7, 0, timp, 0.55, 96)
        add(9, 0, 38, 0.20, 88)
        add(10, 0, 57, 0.65, 84)
        for j, t in enumerate([3.5, 4.0, 4.5, 5.0, 5.5]):
            frac = j / 4.0
            add(8, t, 45, 0.18, 48 + 60 * frac)
            add(7, t, timp, 0.24, 44 + 62 * frac)
            if t >= 4.5:
                add(9, t, 38, 0.16, 58 + 48 * frac)
            if t == 5.0:
                add(1, t, b_root, 0.85, 82)
        return

    # ---- 4. ELECTRIC BASS (D9Bass): DEEP, PUNCHY, COMFORTABLE GROOVE ----
    if is_hemi:
        for idx, t in enumerate((0, 2, 4)):
            add(1, t, b_root, 1.55, 106 if idx == 0 else 96)
    elif is_chorus:
        # Driving chorus bass: heavy beat 1, elastic octave/fifth push on 2.5/3/5
        add(1, 0, b_root, 2.3, 104)
        add(1, 3, b_root, 1.7, 94)
        add(1, 5, b_fifth, 0.85, 84)
    else:
        add(1, 0, b_root, 2.35, 102 if energy >= 1 else 96)
        add(1, 3, b_root if energy == 0 else b_fifth, 1.85, 90 if energy >= 1 else 84)
        if energy >= 1:
            add(1, 5, b_root, 0.80, 74)

    # ---- 5. SUPPORTING PIANO: CRISP RHYTHMIC CHORDS & OCTAVE ANCHORS ----
    p_lo = root + 12 if root < 40 else root  # keep above Bass sub-60Hz pocket!
    p_mid = [p_lo, fifth + 12, third + 12]
    if is_hemi:
        for idx, t in enumerate((0, 2, 4)):
            v = 86 if idx == 0 else 78
            for k in p_mid:
                add(0, t, k, 1.35, v)
    else:
        v1 = 84 if energy >= 1 else 76
        # Beat 1 solid chord + Beat 4 crisp chord stab + subtle offbeat 2/5 pulse
        for k in p_mid:
            add(0, 0, k, 1.9, v1)
            add(0, 3, k, 1.4, v1 - 6)
        if is_chorus or energy >= 1:
            add(0, 2, fifth + 12, 0.55, 52)
            add(0, 5, third + 12, 0.55, 56)

    # ---- 6. VIOLA SPICCATO GLUE (EXTREME LAYER-0 vs LAYER-2 CONTRAST) ----
    for t in range(6):
        k = [root, fifth, third, fifth, third, fifth][t] + 12
        if t in accents:
            add(3, t, k, 0.42, 90 if t == 0 else 82)
        else:
            add(3, t, k, 0.34, 32 if energy >= 1 else 26)

    # ---- 7. DRUMS & TIMPANI: MODERN ROCK-ORCHESTRAL BATTLE KIT ----
    for t in accents:
        is_down = (t == 0)
        vk = (112 if energy >= 1 else 104) if is_down else (98 if is_hemi else 88)
        add(8, t, 35, 0.20, vk)
        if is_down or is_hemi or is_chorus:
            add(8, t, 36, 0.20, vk - 6)
        add(7, t, timp, 0.44, (98 if energy >= 1 else 88) if is_down else (86 if is_hemi else 76))

    if is_hemi:
        add(9, 2, 38, 0.18, 92)
        add(9, 4, 38, 0.18, 104)
    else:
        add(9, 3, 38, 0.18, 98 if energy >= 1 else 86)
        # Modern kick-snare drive: subtle beat 2.5 or 5 kick pickup on high-energy bars
        if energy >= 1:
            add(8, 5, 35, 0.18, 72)

    # Tom pickups on turnarounds
    if b in (11, 14, 19, 22, 27, 30, 35, 38):
        if b in (11, 19, 27, 35):
            for t, vt in [(4.5, 74), (5.0, 86), (5.5, 96)]:
                add(8, t, 45, 0.18, vt)
        else:
            for t, vt in [(2, 74), (4, 84), (5, 94), (5.5, 102)]:
                add(8, t, 45, 0.18, vt)

    # Cymbals: Crash on section slams, steady modern Hat/Ride groove
    if b in (8, 12, 16, 20, 24, 28, 32, 36):
        cym = 57 if b in (8, 16, 24, 32) else 49
        add(10, 0, cym, 0.70, 96 if b in (8, 24, 32) else 78)
    hat = 51 if (is_chorus or energy >= 2) else 42
    for t in (0, 2, 3, 5) if (is_chorus or energy >= 1) else (0, 3):
        add(10, t, hat, 0.14, 52 if t in (0, 3) else 30)


def build_full_song_tracks():
    """40 bars total:
    0-7:   Low-register solo piano intro (+ reverse cymbal in Bar 7)
    8-23:  Refined 01 Main Theme (A low Cello/Horn -> A' Violin+Cello surge)
    24-31: Chorus B (Violin+Cello octave unison + Horn majesty)
    32-39: Final A' Surge -> dead stop
    """
    tr = [[] for _ in BAND_MIX]

    # ---- INTRO: BARS 0-7 LOW SOLO PIANO (transposed -12 down into deep ominous E3-E4 register!) ----
    for b in range(8):
        def add_p(t, k, d, v):
            tr[0].append((b * 6 + t, k, d, max(28, min(110, round(v)))))

        ch_sym = CHORDS_REFINED[b]
        root, fifth, _ = ORCH_CH[ch_sym]
        low_root = root if root <= 40 else root - 12  # E2(40), B1(35), C2(36), A1(33)
        low_fifth = low_root + 7

        # Right hand plays 01 A-section an octave LOWER (E3-E4) for deep ancient weight
        is_hemi = (b == 5)
        for t, k, d in line(BARS_REFINED[b]):
            k_low = k - 12
            gate = 0.80 if is_hemi else (0.92 if d >= 3 else 0.86)
            swell = b * 2.2  # gradual tension build from Bar 0 -> Bar 7
            v = (72 if t == 0 else 66 if t == 3 else 58) + swell
            add_p(t, k_low, d * gate, v)

        # Left hand: deep resonant piano bass anchors
        v_bass = 66 + b * 2.5
        if b == 7:
            # Bar 7: hold deep ominous B1+F#2 while reverse cymbal sucks all air out of the room!
            add_p(0, low_root, 4.2, v_bass + 6)
            add_p(0, low_fifth, 4.2, v_bass - 4)
        elif is_hemi:
            for idx, t in enumerate((0, 2, 4)):
                add_p(t, low_root, 1.6, v_bass + (6 if idx == 0 else 0))
                add_p(t, low_fifth, 1.6, v_bass - 8)
        else:
            add_p(0, low_root, 2.7, v_bass)
            add_p(0, low_fifth, 2.7, v_bass - 10)
            if b >= 4:
                add_p(3, low_fifth, 2.1, v_bass - 8)

    # ---- BARS 8-23: FULL BAND EXPLOSION (MAIN THEME A + A') ----
    for j in range(16):
        b = 8 + j
        add_battle_bar(
            tr, b, BARS_REFINED[j], CHORDS_REFINED[j], j in HEMI_REFINED,
            energy=0 if j < 8 else 1,
            is_chorus=False,
            is_half_cadence=(j == 7),
            is_final_stop=False,
        )
        # In bar 23 (j==15), instead of stopping dead, keep bass & tom turnaround launching into Chorus!
        if j == 15:
            # Replace empty beat 4-5 with surging pickup into Chorus (Bar 24)
            tr[8].append((b * 6 + 4.5, 45, 0.18, 76))
            tr[8].append((b * 6 + 5.0, 45, 0.18, 88))
            tr[8].append((b * 6 + 5.5, 45, 0.18, 100))
            tr[9].append((b * 6 + 5.0, 38, 0.16, 78))
            tr[9].append((b * 6 + 5.5, 38, 0.16, 94))
            tr[1].append((b * 6 + 4.5, 31, 0.45, 84))  # G1 -> B1 walk into C2!
            tr[1].append((b * 6 + 5.0, 35, 0.85, 92))

    # ---- BARS 24-31: CHORUS B (SOARING VIOLIN + CELLO OCTAVE UNISON + HORN) ----
    for j in range(8):
        b = 24 + j
        add_battle_bar(
            tr, b, BARS_CHORUS[j], CHORDS_CHORUS[j], j in HEMI_CHORUS,
            energy=2,
            is_chorus=True,
            is_half_cadence=(j == 7),
            is_final_stop=False,
        )

    # ---- BARS 32-39: FINAL A' SURGE -> DOUBLE-HOOF DEAD STOP ----
    for j in range(8):
        b = 32 + j
        k_idx = 8 + j
        add_battle_bar(
            tr, b, BARS_REFINED[k_idx], CHORDS_REFINED[k_idx], k_idx in HEMI_REFINED,
            energy=2,
            is_chorus=False,
            is_half_cadence=False,
            is_final_stop=(j == 7),
        )

    return tr


def build_ab_tracks(use_refined):
    """16-bar battle-only tracks for clean Melody A/B comparison."""
    tr = [[] for _ in BAND_MIX]
    bars = BARS_REFINED if use_refined else BARS_ORIG
    chords = CHORDS_REFINED if use_refined else CHORDS_ORIG
    hemi = HEMI_REFINED if use_refined else HEMI_ORIG
    for j in range(16):
        add_battle_bar(
            tr, j, bars[j], chords[j], j in hemi,
            energy=0 if j < 8 else 1,
            is_chorus=False,
            is_half_cadence=(j == 7),
            is_final_stop=(j == 15),
        )
    return tr


def render_project(tracks, patches, num_bars, title, render_id, rev_cym_info=None):
    mf = mido.MidiFile(ticks_per_beat=480)
    conductor = mf.add_track('Tempo')
    conductor.append(mido.MetaMessage('time_signature', numerator=6, denominator=8, clocks_per_click=36))
    conductor.append(mido.MetaMessage('set_tempo', tempo=mido.bpm2tempo(BPM), time=0))

    length = num_bars * BAR_SEC
    project = f'''<REAPER_PROJECT 0.1 "7.86/win64" 0
  TEMPO {BPM} 6 8
  ZOOM 18 0 0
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
      -17 1.35 42 130 5.2 0.35
    >
  >
'''
    sends = []
    for i, (inst, label, prog, pan, trim, hp, send) in enumerate(BAND_MIX):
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
        item = midi_track(tr, 480, 0, length + 2.4).replace('      MUTE 1 0\n', '').replace('MIDI · ', '')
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

    # Optional Reverse Cymbal audio track directly embedded in the REAPER project!
    if rev_cym_info is not None:
        rev_path, rev_dur, hit_sec = rev_cym_info
        start_pos = max(0.0, hit_sec - rev_dur)
        rel_name = rev_path.name
        project += f'''  <TRACK
    NAME "Reverse Cymbal"
    VOLPAN 0.78 0 -1 -1 1
    <ITEM
      POSITION {start_pos:.6f}
      LENGTH {rev_dur:.6f}
      LOOP 0
      NAME "Reverse Cymbal"
      <SOURCE WAVE
        FILE "{rel_name}"
      >
    >
  >
'''
        sends.append(f"    AUXRECV {len(BAND_MIX)} 0 0.25 0 0 0 0 0 0 -1:U 0 -1 ''")

    project += (
        '  <TRACK\n    NAME "Valley"\n    VOLPAN 1 0 -1 -1 1\n'
        + '\n'.join(sends)
        + '''
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/D9Chamber" ""
        0 1.28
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
    return wav, gain


def main():
    rev_path, rev_dur = ensure_reverse_cymbal()
    tr_full = build_full_song_tracks()
    tr_orig = build_ab_tracks(use_refined=False)
    tr_ref = build_ab_tracks(use_refined=True)

    all_tr = [tr_full, tr_orig, tr_ref]
    patches = {
        info[0]: extend(info[0], {k for tr in all_tr for _, k, _, _ in tr[j]}, 'StagBand')
        for j, info in enumerate(BAND_MIX)
    }

    # 1. Full 40-bar piece: Low Piano Intro (0-9.6s) -> Reverse Cymbal -> Full Band + Chorus + Final Surge
    render_project(tr_full, patches, 40, '01-StagBand-Full', 'stagBand_Full', rev_cym_info=(rev_path, rev_dur, 8 * BAR_SEC))

    # 2. 16-bar Melody A/B on the exact same band arrangement
    wav_o, gain_o = render_project(tr_orig, patches, 16, '01-Band-OrigMelody', 'stagBand_Orig')
    wav_r, gain_r = render_project(tr_ref, patches, 16, '01-Band-RefinedMelody', 'stagBand_Ref')

    sr = 32000
    seg_frames = round(20.2 * sr)
    fade_frames = round(0.18 * sr)
    gap = np.zeros((round(0.6 * sr), 2), dtype=np.float64)
    joined = []
    for idx, (w, g) in enumerate([(wav_o, gain_o), (wav_r, gain_r)]):
        x, s = sf.read(w)
        assert s == sr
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
    cmp_wav = m.tmp / 'stagBand_MelodyAB.wav'
    sf.write(cmp_wav, full, sr, subtype='PCM_24')
    cmp_mp3 = out / '01-Melody-AB.mp3'
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(cmp_wav), '-metadata', 'comment=' + credit, '-b:a', '320k', str(cmp_mp3)],
        check=True,
    )
    print(f'01-Melody-AB.mp3: {levels(cmp_mp3)} duration={len(full)/sr:.2f}s', flush=True)


if __name__ == '__main__':
    main()
