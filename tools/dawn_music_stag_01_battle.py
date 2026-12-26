"""01-ToweringAntlers: High-accent, high-combat-energy Phase I upgrades.
Unlocks JSFX layer-2 accents (vel >= 79) vs tight layer-0 offbeats (vel < 48) for real punch.
Produces 150 BPM HeavyAccent + 158 BPM FierceCharge + A/B/C comparison against R4-01.
Run: py -X utf8 tools/dawn_music_stag_01_battle.py
"""
from dawn_music_stag import m, np, sf, levels, subprocess, mido, midi_track, line, extend, credit
from dawn_music_stag_r4 import THEMES, ORCH_CH

out = m.base / 'stag' / '01-Battle'
out.mkdir(parents=True, exist_ok=True)

# Grab the exact approved 01-ToweringAntlers melody & harmony
_, BARS_01, CHORDS_01, HEMI_01, _ = THEMES[0]

# Tighter, punchier combat mix (clear lead & roaring horns, crisp dry spiccato, slamming drums)
BATTLE_MIX = [
    ('LR3Flute',  'Wind',    73,  .15, -5.5, 180, .28),
    ('Harp',      'Brook',   46, -.23, -3.5,  85, .24),
    ('LR3Celli',  'Roots',   42,  .16, -0.8,  40, .15),
    ('Viola',     'Bowing',  41,  .10, -2.5, 130, .14),
    ('LR3First',  'Antlers', 48, -.18,  2.2, 134, .22),
    ('LR3Second', 'Petals',  48,  .18,  0.2, 105, .22),
    ('LR2Horn',   'Call',    60,  .10,  0.2,  75, .20),
    ('Timpani',   'Timpani', 47,  .00,  0.2,  35, .17),
    ('KitMix',    'Hooves',   0,  .00,  0.4,  30, .08),
    ('KitMix',    'Snare',    0,  .07, -1.2, 105, .16),
    ('KitMix',    'Air',      0, -.18, -5.2, 380, .22),
    ('Pizzicato', 'Seeds',   45, -.15, -1.2,  80, .13),
]


def build_battle_tracks(fierce=False):
    """Build 12 orchestral tracks for 01-ToweringAntlers with unmistakable accents & combat drive."""
    tr = [[] for _ in BATTLE_MIX]
    # Indices: 0:Flute, 1:Harp, 2:Celli, 3:Viola, 4:First, 5:Second,
    #          6:Horn, 7:Timpani, 8:Hooves(35/36 kick,45 tom), 9:Snare(38), 10:Air(42/49/51/57), 11:Pizz

    for b in range(16):
        def add(i, t, k, d, v):
            tr[i].append((b * 6 + t, k, d, max(18, min(122, round(v)))))

        root, fifth, third = ORCH_CH[CHORDS_01[b]]
        bass = root if root >= 36 else root + 12
        timp = root + 12 if root < 45 else root
        is_hemi = b in HEMI_01
        accents = [0, 2, 4] if is_hemi else [0, 3]
        crest = b in (4, 5, 11, 12, 13, 14)

        # ---- 1. MELODY WITH RAZOR ACCENT ARTICULATION ----
        bar_notes = list(line(BARS_01[b]))
        for idx, (t, k, d) in enumerate(bar_notes):
            is_acc = (t in accents) or (b == 3 and t == 5)  # leading-tone pickup D#5 gets fierce bite
            # Shorten the note right BEFORE an accent to carve a clean attack breath
            next_t = bar_notes[idx + 1][0] if idx + 1 < len(bar_notes) else 6
            before_acc = (next_t in accents) or (next_t == 6)
            gate = 0.70 if (before_acc and d == 1) else (0.80 if before_acc else (0.90 if d >= 3 else 0.84))
            if is_hemi:
                gate = 0.74  # detached thunderous steps

            # Cross velocity layers: layer 2 (>=79) on accents, clear layer 1 (58-68) on passing notes
            if is_acc:
                v_lead = 102 if (b in (4, 8, 11, 12, 13) and t == 0) else (96 if (b >= 8 or crest or t == 0) else 90)
            else:
                v_lead = 64 if b < 4 else (62 if b >= 8 else 56)

            if k < 71:
                # Low ominous giant register: clear Horn + Second Violin lead cutting right through drums
                add(6, t, k, d * gate, v_lead + 6)
                add(5, t + 0.010, k, d * gate, v_lead + 2)
                # Subtle upper-octave violin shadow on passing notes, sharp bite on accents
                add(4, t, k + 12, min(d * 0.72, 1.3) if is_acc else d * 0.65, (84 if b >= 8 else 72) if is_acc else 42)
            else:
                add(4, t, k, d * gate, v_lead + (4 if fierce else 0))
                if is_acc or d >= 2 or crest:
                    add(5, t + 0.014, k - 12, d * gate, (86 if is_acc else 48) if crest else (78 if is_acc else 42))
                if (crest or (b >= 8 and is_acc)) and (d >= 2 or is_acc):
                    add(6, t + 0.016, k - 12, min(d * gate, 2.2), 96 if is_acc else 56)
                if b in (11, 12, 13) and d >= 2:
                    add(0, t + 0.025, k, d * 0.80, 56 if is_acc else 36)

        # ---- 2. BAR 15: MASSIVE DOUBLE-HOOF SLAM & DEAD STOP ----
        if b == 15:
            # Beat 1 & Beat 4: full ensemble impact + sharp cut
            for t, v_drum, v_str in [(0, 108, 96), (3, 118, 108)]:
                add(8, t, 35, 0.22, v_drum)
                add(8, t, 36, 0.22, v_drum - 4)
                add(7, t, timp, 0.55, v_drum - 6)
                add(9, t, 38, 0.20, v_drum - 8)
                add(2, t, bass, 1.2 if t == 0 else 1.4, v_str)
                add(3, t, root + 12, 0.55, v_str)
                add(6, t, third if t == 0 else root + 12, 1.1 if t == 0 else 1.4, v_str - 4)
            add(10, 0, 57, 0.70, 88)
            add(10, 3, 49, 0.75, 96)
            continue

        # ---- 3. BAR 7: TENSION CATCH + ESCALATING WAR-DRUM ROLL INTO BAR 8 ----
        if b == 7:
            add(2, 0, bass, 2.4, 96)
            add(3, 0, root + 12, 0.50, 94)
            add(6, 0, third, 2.2, 90)
            add(8, 0, 35, 0.22, 108)
            add(8, 0, 36, 0.22, 100)
            add(7, 0, timp, 0.60, 98)
            add(9, 0, 38, 0.20, 88)
            add(10, 0, 57, 0.65, 82)
            # Silence gap at beat 2-3, then savage crescendo roll 3.5..5.5
            roll_pts = [3.0, 3.5, 4.0, 4.5, 5.0, 5.5] if fierce else [3.5, 4.0, 4.5, 5.0, 5.5]
            for j, t in enumerate(roll_pts):
                frac = j / max(1, len(roll_pts) - 1)
                add(8, t, 45, 0.18, 44 + 62 * frac)
                add(7, t, timp, 0.24, 42 + 64 * frac)
                if t >= 4.5:
                    add(9, t, 38, 0.16, 56 + 48 * frac)
            continue

        # ---- 4. LOW STRINGS (CELLI): PUNCHY ACCENTED STABS, NOT MUDDY DRONES ----
        if is_hemi:
            for idx, t in enumerate((0, 2, 4)):
                add(2, t, bass, 1.35, 102 if idx == 0 else 94)
                add(6, t, third if idx < 2 else fifth + 12, 0.95, 92 if idx == 0 else 86)
        else:
            # Beat 1: heavy layer-2 attack, clean decay; Beat 4: crisp layer-2 punch
            add(2, 0, bass, 2.05, 94 if b < 8 else 102)
            add(2, 3, fifth, 1.85, 84 if b < 8 else 92)
            # Short aggressive pickup bow on beat 5.5 or 5 in fierce / second half
            if b >= 8 or fierce:
                add(2, 5, root, 0.55, 62)

        # ---- 5. VIOLA SPICCATO OSTINATO: EXTREME LAYER-0 vs LAYER-2 CONTRAST ----
        for t in range(6):
            k = [root, fifth, third, fifth, third, fifth][t] + 12
            if t in accents:
                # Layer 2 sharp bite
                add(3, t, k, 0.44, (96 if b >= 8 else 88) if t == 0 else (88 if is_hemi else 82))
            else:
                # Layer 0 whisper-tight pulse so accents explode out of the pocket
                add(3, t, k, 0.36, 34 if b >= 8 else 28)

        # Pizzicato snap on accents during low opening to sharpen attack transient
        if b < 4 or b in (8, 9):
            for t in accents:
                add(11, t, root + 12, 0.35, 84 if t == 0 else 72)

        # ---- 6. HORN BRASS STABS ON ACCENTS (NOT SWAMPING MELODY) ----
        if not is_hemi and b in (4, 6, 8, 9, 10, 14):
            add(6, 0, third, 1.05, 88 if b >= 8 else 82)
            if b >= 8 or b == 4:
                add(6, 3, fifth + 12, 0.85, 84)

        # ---- 7. DRUMS & TIMPANI: LAYER-2 WAR-BEAST IMPACT ----
        for t in accents:
            is_down = (t == 0)
            # Double kick (35 + 36) on beat 1 and hemiola hits!
            v_kick = (112 if b >= 8 else 104) if is_down else (96 if is_hemi else 86)
            add(8, t, 35, 0.20, v_kick)
            if is_down or is_hemi or fierce:
                add(8, t, 36, 0.20, v_kick - 6)
            # Layer-2 Timpani strike on every main accent
            v_timp = (102 if b >= 8 else 94) if is_down else (90 if is_hemi else 82)
            add(7, t, timp, 0.46, v_timp)

        # Snare: crisp backbeat crack on beat 4 (or beat 3/5 in hemiola) from Bar 0!
        if is_hemi:
            add(9, 2, 38, 0.18, 90)
            add(9, 4, 38, 0.18, 102)
        else:
            v_sn = 96 if b >= 8 else (88 if b >= 4 else 80)
            add(9, 3, 38, 0.18, v_sn)
            # Subtle ghost/pickup snare before beat 1 on driving bars
            if (b >= 8 or fierce) and b not in (3, 7, 15):
                add(9, 5.5 if fierce else 5, 38, 0.14, 44)

        # Driving tom pre-accent pickups ("ta-BOOM!" hoof stagger)
        if b in (1, 3, 6, 9, 11, 14):
            if b in (3, 11):
                # Urgent double-tom lead-in to next crest
                for t, v_tom in [(2, 72), (4.5, 76), (5.0, 86), (5.5, 96)]:
                    add(8, t, 45, 0.18, v_tom)
            elif b in (6, 14):
                for t, v_tom in [(2, 78), (4, 86), (5, 94), (5.5, 104)]:
                    add(8, t, 45, 0.18, v_tom)
            else:
                add(8, 2, 45, 0.18, 66)
                add(8, 5, 45, 0.18, 82)
        elif fierce and b in (0, 2, 8, 10):
            add(8, 5, 45, 0.16, 72)

        # Cymbals & Hats: restrained Ride/Hat drive (never overpowering strings), fierce Crash on entrances
        if b in (0, 4, 8, 12):
            cym = 57 if b in (4, 8, 12) else 49
            add(10, 0, cym, 0.65, 92 if b in (8, 12) else 74)
        if b >= 8 or (fierce and b >= 4):
            hat_note = 51 if b >= 11 else 42
            for t in (0, 3) if not fierce else (0, 2, 3, 5):
                add(10, t, hat_note, 0.14, 46 if t in (0, 3) else 26)

    return tr


def build_custom_rpp(tracks, patches, bpm, title, render_id):
    mf = mido.MidiFile(ticks_per_beat=480)
    conductor = mf.add_track('Tempo')
    conductor.append(mido.MetaMessage('time_signature', numerator=6, denominator=8, clocks_per_click=36))
    conductor.append(mido.MetaMessage('set_tempo', tempo=mido.bpm2tempo(bpm), time=0))

    bars = 16
    length = bars * (180.0 / bpm)
    # Looser attack (44 ms) and cleaner presence (0.35 dB) so drum & bow transients slam through
    project = f'''<REAPER_PROJECT 0.1 "7.86/win64" 0
  TEMPO {bpm} 6 8
  ZOOM 18 0 0
  MASTER_VOLUME 1 0 -1 -1 1
  SAMPLERATE 32000 1 0
  <TEMPOENVEX
    ACT 1 -1
    PT 0.00000000 {bpm} 1 524294 0 1
  >
  <MASTERFXLIST
    SHOW 0
    BYPASS 0 0 0
    <JS "RedhoodInstruments/D9Ensemble" ""
      -17 1.35 44 130 5.4 0.35
    >
  >
'''
    sends = []
    for i, (inst, label, prog, pan, trim, hp, send) in enumerate(BATTLE_MIX):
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
        tr.append(mido.MetaMessage('end_of_track', time=max(0, bars * 1440 - last)))
        item = midi_track(tr, 480, 0, length + 2.2).replace('      MUTE 1 0\n', '').replace('MIDI · ', '')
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

    project += (
        '  <TRACK\n    NAME "Valley"\n    VOLPAN 1 0 -1 -1 1\n'
        + '\n'.join(sends)
        + '''
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/D9Chamber" ""
        0 1.32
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
    return wav, gain, length


def main():
    tr_heavy = build_battle_tracks(fierce=False)
    tr_fierce = build_battle_tracks(fierce=True)
    all_tr = [tr_heavy, tr_fierce]
    patches = {
        info[0]: extend(info[0], {k for tr in all_tr for _, k, _, _ in tr[j]}, 'StagB1')
        for j, info in enumerate(BATTLE_MIX)
    }

    wav_h, gain_h, _ = build_custom_rpp(tr_heavy, patches, 150, '01-Battle-Heavy-150', 'stag01B_heavy')
    wav_f, gain_f, _ = build_custom_rpp(tr_fierce, patches, 158, '01-Battle-Fierce-158', 'stag01B_fierce')

    # Build A/B/C loudness-matched comparison: R4-01 (old) -> 01-Heavy (150) -> 01-Fierce (158)
    sr = 32000
    old_wav = m.tmp / 'stagR4O_01-ToweringAntlers.wav'
    lu_o, pk_o, _ = levels(old_wav)
    gain_o = min(-18.0 - lu_o, -1.6 - pk_o)

    fade_frames = round(0.18 * sr)
    gap = np.zeros((round(0.6 * sr), 2), dtype=np.float64)
    joined = []
    for idx, (w, g, dur) in enumerate([
        (old_wav, gain_o, 20.4),
        (wav_h, gain_h, 20.4),
        (wav_f, gain_f, 19.6),
    ]):
        x, s = sf.read(w)
        assert s == sr
        x = x * (10 ** (g / 20.0))
        frames = round(dur * sr)
        if len(x) < frames:
            x = np.pad(x, ((0, frames - len(x)), (0, 0)))
        else:
            x = x[:frames].copy()
        x[-fade_frames:] *= np.linspace(1.0, 0.0, fade_frames)[:, None]
        if idx > 0:
            joined.append(gap)
        joined.append(x)

    full = np.vstack(joined)
    cmp_wav = m.tmp / 'stag01B_Compare.wav'
    sf.write(cmp_wav, full, sr, subtype='PCM_24')
    cmp_mp3 = out / 'Compare-01-Battle.mp3'
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(cmp_wav), '-metadata', 'comment=' + credit, '-b:a', '320k', str(cmp_mp3)],
        check=True,
    )
    print(f'Compare-01-Battle.mp3: {levels(cmp_mp3)} duration={len(full)/sr:.2f}s', flush=True)


if __name__ == '__main__':
    main()
