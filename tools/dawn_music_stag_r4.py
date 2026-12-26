"""Round 4 (Final Polish): Three 16-bar 'Giant Stag' Phase I themes + Piano & Orchestral demos.
Reuses local REAPER banks (StagA11Piano + existing A2 orchestral ensemble) at 150 BPM 6/8.
Run: py -X utf8 tools/dawn_music_stag_r4.py
"""
from dawn_music_stag import m, np, sf, levels, subprocess, mido, midi_track, line, mix, extend, build, credit
from dawn_music_stag_r1 import BASS

out = m.base / 'stag' / 'R4-Final'
out.mkdir(parents=True, exist_ok=True)

# Chord tones for orchestral accompaniment: (root, fifth, third)
ORCH_CH = {
    'e': (40, 47, 55),
    'b': (35, 42, 50),
    'B': (35, 42, 51),
    'C': (36, 43, 52),
    'D': (38, 45, 54),
    'a': (45, 52, 60),
    'F': (41, 48, 57),
    'G': (43, 50, 59),
}

# Final polished 16-bar themes after R1 -> R2 -> R3 audition critiques
THEMES = [
    (
        '01-ToweringAntlers',
        [
            # A: low ominous coil -> razor leading-tone launch -> octave surge -> half cadence
            '64/2 66 67/2 64',
            '66/2 63 59/3',
            '64/2 66 67/2 69',
            '71/3 - 71 75',
            '76/3 79/2 78',
            '79/2 76/2 72/2',
            '76/2 74 72/2 71',
            '75/3 78/2 -',
            # A': high-register charge -> cold majestic G->C crest (C6-G5-E5!) -> heavy steps -> deadly cut
            '76/2 78 79/2 76',
            '78/2 75 71/3',
            '76/2 78 79/2 81',
            '83/3 79/2 78',
            '84/3 79/2 76',
            '81/2 79/2 76/2',
            '78/2 76 75/2 78',
            '76/2 - - - -',
        ],
        'eBCBeCaBeBCGCaBe',
        {5, 13},
        {0, 1, 2, 8, 9, 10},
    ),
    (
        '02-IronTide',
        [
            # A: ruthless Phrygian crush -> C/D grandeur lift -> downward head-drop plunge into low register
            '76/2 77 76/2 71',
            '77/2 76 74/2 72',
            '76/2 77 79/2 77',
            '76/2 75 71/3',
            '72/3 79/2 78',
            '74/3 81/2 79',
            '76/2 79 78/2 76',
            '75/3 71/2 66',
            # A': thunderous low-register rumble -> full-octave launch -> 3-tier climb + tritone slash
            '64/2 65 64/2 59',
            '65/2 64 62/2 60',
            '64/2 67 71/2 76',
            '77/3 76/2 72',
            '72/3 79/2 78',
            '74/3 81/2 79',
            '83/2 81/2 75/2',
            '76/2 - - - -',
        ],
        'eFeBCDeBeFeFCDBe',
        {14},
        {0, 1, 2, 3, 8, 9, 10, 11},
    ),
    (
        '03-BasinMonarch',
        [
            # A: towering low fifth/sixth call -> octave eruption -> clean heavy C steps -> half cadence
            '64/3 71/2 69',
            '67/2 66 64/2 -',
            '64/3 72/2 71',
            '69/2 67 66/2 71',
            '76/3 83/2 81',
            '79/2 76/2 72/2',
            '76/2 74 72/2 71',
            '75/3 71/2 -',
            # B: massive surging arpeggio strides (not small light notes!) -> soaring sixth majesty -> triple horn strike
            '64 67 71/2 76/2',
            '74/2 72 71/2 69',
            '67 72 76/2 79/2',
            '78/2 76 75/2 71',
            '76/3 84/2 83',
            '81/2 79/2 78/2',
            '78/2 75/2 78/2',
            '76/3 - - -',
        ],
        'eCaBeCaBeDCBCDBe',
        {5, 13, 14},
        {8, 9, 10, 11},
    ),
]


def validate():
    for name, bars, chords, _, _ in THEMES:
        assert len(bars) == 16 and len(chords) == 16, name
        for bar in bars:
            list(line(bar))


def build_piano_midi(bars, chords, hemiola_bars, stomp_bars, bpm=150):
    mf = mido.MidiFile(ticks_per_beat=480)
    conductor = mf.add_track('Tempo')
    conductor.append(mido.MetaMessage('time_signature', numerator=6, denominator=8, clocks_per_click=36))
    conductor.append(mido.MetaMessage('set_tempo', tempo=mido.bpm2tempo(bpm), time=0))

    tr = mf.add_track('Solo Piano')
    tr.append(mido.Message('program_change', channel=0, program=0, time=0))

    raw_notes = []

    def add_note(q, k, d, vel, gate=0.86):
        s = round(q * 240)
        e = round((q + d * gate) * 240)
        if e <= s:
            return
        raw_notes.append((s, e, k, max(35, min(114, round(vel)))))

    for b, bar in enumerate(bars):
        is_hemi = b in hemiola_bars
        for t, k, d in line(bar):
            q = b * 6 + t
            gate = 0.84 if is_hemi else (0.91 if d >= 3 else (0.86 if d == 2 else 0.78))
            vel = 85 if t == 0 else (79 if (t == 3 or (is_hemi and t in (2, 4))) else 70)
            if d >= 2:
                vel += 5
            if b in (4, 5, 11, 12, 13, 14):
                vel += 6
            if b == 15 and t == 0:
                vel = 100
            add_note(q, k, d, vel, gate)

    for b, ch_sym in enumerate(chords):
        root, fifth = BASS[ch_sym]
        q0 = b * 6
        if b == 15:
            add_note(q0, root, 2.2, 86, 0.84)
            add_note(q0, root + 12, 2.2, 74, 0.84)
            add_note(q0 + 3, root, 1.3, 94, 0.70)
            add_note(q0 + 3, fifth, 1.3, 78, 0.70)
            continue

        if b == 7:
            add_note(q0, root, 3.0, 82, 0.85)
            add_note(q0, fifth, 3.0, 70, 0.85)
            continue

        if b in hemiola_bars:
            for idx, t in enumerate((0, 2, 4)):
                v = 84 if idx == 0 else 78
                add_note(q0 + t, root, 1.65, v, 0.78)
                add_note(q0 + t, fifth, 1.65, v - 10, 0.78)
        else:
            high_energy = b in (4, 5, 11, 12, 13, 14)
            v1 = 86 if high_energy else (78 if b >= 8 else 74)
            add_note(q0, root, 2.6, v1, 0.86)
            add_note(q0, fifth, 2.6, v1 - 12, 0.86)
            if high_energy:
                add_note(q0, root + 12, 2.4, v1 - 16, 0.82)
            if b in stomp_bars:
                add_note(q0 + 3, root, 1.6, v1 - 4, 0.76)
                add_note(q0 + 3, fifth, 1.6, v1 - 14, 0.76)
            else:
                add_note(q0 + 3, fifth, 2.1, v1 - 12, 0.80)
                if b >= 4:
                    add_note(q0 + 3, root, 2.1, v1 - 8, 0.80)

    raw_notes.sort(key=lambda x: (x[2], x[0]))
    final_events = []
    for idx, (s, e, k, v) in enumerate(raw_notes):
        if idx + 1 < len(raw_notes) and raw_notes[idx + 1][2] == k:
            next_s = raw_notes[idx + 1][0]
            if next_s == s:
                continue
            e = min(e, next_s - 4)
        if e <= s:
            continue
        final_events.append((s, 1, k, v))
        final_events.append((e, 0, k, 0))

    final_events.sort(key=lambda x: (x[0], x[1]))
    last = 0
    for tick, is_on, k, v in final_events:
        tr.append(
            mido.Message('note_on' if is_on else 'note_off', channel=0, note=k, velocity=v, time=tick - last)
        )
        last = tick
    tr.append(mido.MetaMessage('end_of_track', time=max(0, len(bars) * 1440 - last)))
    return mf, tr


def render_piano(name, bars, chords, hemiola_bars, stomp_bars, bpm=150):
    mf, tr = build_piano_midi(bars, chords, hemiola_bars, stomp_bars, bpm=bpm)
    mid_path = out / f'{name}-Piano.mid'
    rpp_path = out / f'{name}-Piano.rpp'
    mp3_path = out / f'{name}-Piano.mp3'

    mf.save(mid_path)
    total_len = len(bars) * 1.2 + 1.8
    item = midi_track(tr, 480, 0, total_len).replace('      MUTE 1 0\n', '').replace('MIDI · ', '')
    project = f'''<REAPER_PROJECT 0.1 "7.86/win64" 0
  TEMPO {bpm} 6 8
  ZOOM 18 0 0
  MASTER_VOLUME 1 0 -1 -1 1
  SAMPLERATE 32000 1 0
  <TEMPOENVEX
    ACT 1 -1
    PT 0.00000000 {bpm} 1 524294 0 1
  >
''' + item.replace(
        '    <ITEM',
        '''    VOLPAN 1 0 -1 -1 1
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/StagA11Piano" ""
      >
      WAK 0 0
    >
    <ITEM''',
    ) + '\n>\n'
    rpp_path.write_text(project, encoding='utf8')

    render_id = f'stagR4P_{name}'
    m.render(rpp_path, render_id)
    wav = m.tmp / f'{render_id}.wav'
    lu, pk, _ = levels(wav)
    gain = min(-18.0 - lu, -1.6 - pk)
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(wav), '-af', f'volume={gain}dB', '-b:a', '320k', str(mp3_path)],
        check=True,
    )
    print(f'{name}-Piano: {levels(mp3_path)}', flush=True)
    return wav, gain


def build_orch_tracks(bars, chords, hemiola_bars):
    """Arrange the 16-bar theme on the existing A2 orchestral ensemble (12 tracks) to test Phase I battle impact."""
    tr = [[] for _ in mix]
    # Track indices in mix:
    # 0:Flute, 1:Harp, 2:Celli(Roots), 3:Viola(Bowing), 4:First(Antlers), 5:Second(Petals),
    # 6:Horn(Call), 7:Timpani, 8:Hooves(Kick/Tom), 9:Snare, 10:Air(Cymbal/Hat), 11:Pizzicato
    for b in range(16):
        def add(i, t, k, d, v):
            tr[i].append((b * 6 + t, k, d, round(v)))

        root, fifth, third = ORCH_CH[chords[b]]
        bass = root if root >= 36 else root + 12
        is_hemi = b in hemiola_bars
        accents = [0, 2, 4] if is_hemi else [0, 3]
        crest = b in (4, 5, 11, 12, 13, 14)

        # Lead melody: low-register bars doubled by Horn + Celli/Viola; high-register by First + Second + Horn majesty
        for t, k, d in line(bars[b]):
            v = (56 if d >= 2 else 47) * (1.08 if b >= 8 else 1.0)
            gate = 0.92 if d >= 2 else 0.78
            if k < 71:
                add(6, t, k, d * 0.93, v * 0.98)
                add(5, t + 0.015, k, d * gate, v * 0.90)
                if b >= 8:
                    add(4, t, k + 12, d * gate, v * 0.74)
            else:
                add(4, t, k, d * gate, v)
                if d >= 2 or crest:
                    add(5, t + 0.018, k - 12, d * 0.88, 36 if not crest else 44)
                if crest and d >= 2:
                    add(6, t + 0.02, k - 12, d * 0.92, 44)
                if b in (11, 12, 13) and d >= 2:
                    add(0, t + 0.03, k, d * 0.85, 22)

        # Bar 15: decisive giant-hoof final strike & abrupt ring-out
        if b == 15:
            add(2, 0, bass, 2.2, 58)
            add(6, 0, third, 2.2, 50)
            add(10, 0, 49, 0.65, 36)
            for t, v in [(0, 84), (3, 98)]:
                add(8, t, 35, 0.2, v)
                add(7, t, root + 12 if root < 45 else root, 0.55, v * 0.84)
                add(3, t, root + 12, 0.62, v * 0.85)
                if t == 3:
                    add(2, t, bass, 1.3, 60)
                    add(6, t, root + 12, 1.4, 56)
                    add(9, t, 38, 0.24, 54)
            continue

        # Bar 7: tension half-cadence catch with warning tom build
        if b == 7:
            add(2, 0, bass, 3.2, 54)
            add(6, 0, third, 3.0, 46)
            add(8, 0, 35, 0.2, 80)
            add(7, 0, root + 12 if root < 45 else root, 0.55, 62)
            for j, t in enumerate([3.5, 4.0, 4.5, 5.0, 5.5]):
                add(8, t, 45, 0.18, 30 + j * 7)
            continue

        # Driving low strings (Celli) + Viola spiccato ostinato
        if is_hemi:
            for t in (0, 2, 4):
                add(2, t, bass, 1.7, 56 if t == 0 else 50)
        else:
            add(2, 0, bass, 2.7, 52 if b < 8 else 56)
            add(2, 3, fifth, 2.5, 42 if b < 8 else 46)

        for t in range(6):
            k = [root, fifth, third, fifth, third, fifth][t] + 12
            add(3, t, k, 0.66, 60 if t in accents else 36)
            if crest and t % 2 == 0:
                add(10, t, 42, 0.15, 22)

        # Horn weight on non-low-lead bars
        if not crest and b not in (0, 1, 2, 3, 8, 9):
            add(6, 0, third, 2.0, 38)

        # Percussion: Hooves (kick/toms), Timpani, Snare, Crash on landmarks
        for t in accents:
            add(8, t, 35, 0.18, (88 if b >= 8 else 82) if t == 0 else (68 if is_hemi else 62))
            add(7, t, root + 12 if root < 45 else root, 0.52, 64 if t == 0 else 46)

        if b >= 2:
            add(9, 4 if is_hemi else 3, 38, 0.18, 52 if b >= 8 else 44)
        if b in (3, 6, 11, 14):
            for t in ([2, 5] if b in (3, 11) else [2, 4, 5, 5.5]):
                add(8, t, 45, 0.18, 42 if t < 5 else 54)
        if b in (0, 4, 8, 12):
            add(10, 0, 49, 0.6, 36 if b in (4, 12) else 26)

    return tr


def render_orch(idx, name, tracks, patches, bpm=150):
    render_id = f'stagR4O_{name}'
    rel_title = f'R4-Final/{name}-Orch'
    build(idx, tracks, patches, bars=16, tempo_map={0: bpm}, title=rel_title, render_id=render_id)
    wav = m.tmp / f'{render_id}.wav'
    lu, pk, _ = levels(wav)
    gain = min(-18.0 - lu, -1.6 - pk)
    mp3_path = out / f'{name}-Orch.mp3'
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(wav), '-af', f'volume={gain}dB', '-metadata', 'comment=' + credit, '-b:a', '320k', str(mp3_path)],
        check=True,
    )
    print(f'{name}-Orch: {levels(mp3_path)}', flush=True)
    return wav, gain


def join_compare(items, out_name, seg_sec=20.0):
    sr = 32000
    seg_frames = round(seg_sec * sr)
    fade_frames = round(0.2 * sr)
    gap = np.zeros((round(0.6 * sr), 2), dtype=np.float64)
    joined = []
    for idx, (wav, gain) in enumerate(items):
        x, s = sf.read(wav)
        assert s == sr
        x = x * (10 ** (gain / 20.0))
        if len(x) < seg_frames:
            x = np.pad(x, ((0, seg_frames - len(x)), (0, 0)))
        else:
            x = x[:seg_frames].copy()
        x[-fade_frames:] *= np.linspace(1.0, 0.0, fade_frames)[:, None]
        if idx > 0:
            joined.append(gap)
        joined.append(x)
    full = np.vstack(joined)
    tmp_wav = m.tmp / f'stagR4_{out_name}.wav'
    sf.write(tmp_wav, full, sr, subtype='PCM_24')
    mp3_path = out / f'{out_name}.mp3'
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(tmp_wav), '-metadata', 'comment=' + credit, '-b:a', '320k', str(mp3_path)],
        check=True,
    )
    print(f'{out_name}.mp3: {levels(mp3_path)} duration={len(full)/sr:.2f}s', flush=True)


def main():
    validate()
    all_orch = [build_orch_tracks(bars, chords, hemiola_bars) for _, bars, chords, hemiola_bars, _ in THEMES]
    patches = {
        info[0]: extend(info[0], {k for tr in all_orch for _, k, _, _ in tr[j]}, 'StagR4')
        for j, info in enumerate(mix)
    }
    piano_items = []
    orch_items = []
    for idx, (name, bars, chords, hemiola_bars, stomp_bars) in enumerate(THEMES):
        piano_items.append(render_piano(name, bars, chords, hemiola_bars, stomp_bars))
        orch_items.append(render_orch(idx, name, all_orch[idx], patches))
    join_compare(piano_items, 'Compare-Piano', seg_sec=20.0)
    join_compare(orch_items, 'Compare-Orch', seg_sec=20.6)


if __name__ == '__main__':
    main()
