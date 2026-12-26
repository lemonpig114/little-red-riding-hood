"""Round 3: Three full 16-bar 'Giant Stag' Phase I themes (19.2s each, 6/8 at 150 BPM).
Refined from Round 1 & Round 2 auditions: Impact, Danger, Tension, and a touch of Grandeur.
Run: py -X utf8 tools/dawn_music_stag_r3.py
"""
from dawn_music_stag import m, np, sf, levels, subprocess, mido, midi_track, line
from dawn_music_stag_r1 import BASS

out = m.base / 'stag' / 'R3-FullPhrases'
out.mkdir(parents=True, exist_ok=True)

# Each entry: (name, lead_16bars, chords_16chars, hemiola_bars_set, stomp_bars_set)
IDEAS = [
    (
        'R3-1-ToweringAntlers',
        [
            # A (bars 0-7): low ominous coil -> leading-tone leap -> octave surge -> half cadence
            '64/2 66 67/2 64',
            '66/2 63 59/3',
            '64/2 66 67/2 69',
            '71/3 - 71 75',
            '76/3 79/2 78',
            '79/2 76/2 72/2',
            '76/2 74 72/2 71',
            '75/3 78/2 -',
            # A' (bars 8-15): high-register charge -> brief majestic crest (D -> C) -> deadly cut
            '76/2 78 79/2 76',
            '78/2 75 71/3',
            '76/2 78 79/2 81',
            '83/3 81/2 79',
            '84/3 83/2 79',
            '81/2 79/2 76/2',
            '78/2 76 75/2 78',
            '76/2 - - - -',
        ],
        'eBCBeCaBeBCDCaBe',
        {5, 13},
        {0, 1, 2, 8, 9, 10},
    ),
    (
        'R3-2-IronTide',
        [
            # A (bars 0-7): ruthless Phrygian crush -> C/D grandeur lift -> urgent pickup
            '76/2 77 76/2 71',
            '77/2 76 74/2 72',
            '76/2 77 79/2 77',
            '76/2 75 71/3',
            '72/3 79/2 78',
            '74/3 81/2 79',
            '76/2 79 78/2 76',
            '75/3 - 71 75',
            # A' (bars 8-15): drop to thunderous low register -> full-octave launch -> 3-tier peak + tritone slash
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
        'R3-3-BasinMonarch',
        [
            # A (bars 0-7): towering low fifth/sixth call -> octave eruption -> heavy steps -> half cadence
            '64/3 71/2 69',
            '67/2 66 64/2 -',
            '64/3 72/2 71',
            '69/2 67 66/2 71',
            '76/3 83/2 81',
            '79/2 76/2 72/2',
            '76/2 74 72/2 71',
            '75/3 71/2 -',
            # B (bars 8-15): sudden urgent hoof-charge -> soaring sixth majesty -> triple antler strike
            '71 76 79/2 78 76',
            '78/2 74 71/3',
            '72 76 81/2 79 78',
            '79/2 78 75/2 71',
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
    for name, bars, chords, _, _ in IDEAS:
        assert len(bars) == 16 and len(chords) == 16, name
        for bar in bars:
            list(line(bar))


def build_midi(bars, chords, hemiola_bars, stomp_bars, bpm=150):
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
        raw_notes.append((s, e, k, max(35, min(112, round(vel)))))

    # Lead melody
    for b, bar in enumerate(bars):
        is_hemi = b in hemiola_bars
        for t, k, d in line(bar):
            q = b * 6 + t
            gate = 0.84 if is_hemi else (0.91 if d >= 3 else (0.86 if d == 2 else 0.78))
            vel = 84 if t == 0 else (78 if (t == 3 or (is_hemi and t in (2, 4))) else 70)
            if d >= 2:
                vel += 5
            if b in (4, 5, 12, 13, 14):
                vel += 6
            if b == 15 and t == 0:
                vel = 98
            add_note(q, k, d, vel, gate)

    # Sparse giant-weight bass anchors
    for b, ch_sym in enumerate(chords):
        root, fifth = BASS[ch_sym]
        q0 = b * 6
        if b == 15:
            # Final double hoof slam + dead stop
            add_note(q0, root, 2.2, 84, 0.84)
            add_note(q0, root + 12, 2.2, 72, 0.84)
            add_note(q0 + 3, root, 1.3, 92, 0.70)
            add_note(q0 + 3, fifth, 1.3, 76, 0.70)
            continue

        if b == 7:
            # Half-cadence tension stop with single warning pulse
            add_note(q0, root, 3.0, 80, 0.85)
            add_note(q0, fifth, 3.0, 68, 0.85)
            continue

        if b in hemiola_bars:
            for idx, t in enumerate((0, 2, 4)):
                v = 82 if idx == 0 else 76
                add_note(q0 + t, root, 1.65, v, 0.78)
                add_note(q0 + t, fifth, 1.65, v - 10, 0.78)
        else:
            high_energy = b in (4, 5, 11, 12, 13, 14)
            v1 = 84 if high_energy else (78 if b >= 8 else 74)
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


def render_one(name, bars, chords, hemiola_bars, stomp_bars, bpm=150):
    mf, tr = build_midi(bars, chords, hemiola_bars, stomp_bars, bpm=bpm)
    mid_path = out / f'{name}.mid'
    rpp_path = out / f'{name}.rpp'
    mp3_path = out / f'{name}.mp3'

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

    render_id = f'stag_{name}'
    m.render(rpp_path, render_id)
    wav = m.tmp / f'{render_id}.wav'
    lu, pk, _ = levels(wav)
    gain = min(-18.0 - lu, -1.6 - pk)
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(wav), '-af', f'volume={gain}dB', '-b:a', '320k', str(mp3_path)],
        check=True,
    )
    print(f'{name}: {levels(mp3_path)}', flush=True)
    return wav, gain


def main():
    validate()
    sr = 32000
    seg_frames = round(20.0 * sr)
    fade_frames = round(0.2 * sr)
    segments = []
    for name, bars, chords, hemiola_bars, stomp_bars in IDEAS:
        wav, gain = render_one(name, bars, chords, hemiola_bars, stomp_bars)
        x, s = sf.read(wav)
        assert s == sr
        x = x * (10 ** (gain / 20.0))
        if len(x) < seg_frames:
            x = np.pad(x, ((0, seg_frames - len(x)), (0, 0)))
        else:
            x = x[:seg_frames].copy()
        x[-fade_frames:] *= np.linspace(1.0, 0.0, fade_frames)[:, None]
        segments.append(x)

    gap = np.zeros((round(0.6 * sr), 2), dtype=np.float64)
    joined = []
    for idx, seg in enumerate(segments):
        if idx > 0:
            joined.append(gap)
        joined.append(seg)
    full = np.vstack(joined)
    cmp_wav = m.tmp / 'stag_R3_Compare.wav'
    sf.write(cmp_wav, full, sr, subtype='PCM_24')
    cmp_mp3 = out / 'Compare-R3.mp3'
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(cmp_wav), '-b:a', '320k', str(cmp_mp3)],
        check=True,
    )
    print('Compare-R3.mp3:', levels(cmp_mp3), f'duration={len(full)/sr:.2f}s', flush=True)


if __name__ == '__main__':
    main()
