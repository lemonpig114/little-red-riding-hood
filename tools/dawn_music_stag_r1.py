"""Round 1: Four 'Giant Stag' Phase I sketches (Impact, Danger, Tension, touch of Grandeur).
6/8 at 150 BPM, E minor. Lead melody + sparse heavy bass anchors on solo piano via REAPER.
Run: py -X utf8 tools/dawn_music_stag_r1.py
"""
from dawn_music_stag import m, np, sf, levels, subprocess, mido, midi_track, line

out = m.base / 'stag' / 'R1-GiantStag'
out.mkdir(parents=True, exist_ok=True)

# Chord bass anchors: (low_root, fifth_or_oct)
BASS = {
    'e': (40, 47),
    'b': (35, 42),
    'B': (35, 42),
    'C': (36, 43),
    'D': (38, 45),
    'a': (45, 52),
    'F': (41, 48),
    'G': (43, 50),
}

# Each idea: (name, lead_8bars, chords_8chars, bass_pattern)
# bass_pattern: 'heavy' = hits on 0 and 3; 'stomp' = 0(2), 3(2) with bar 8 double-hoof 0, 3
IDEAS = [
    (
        'R1A-ToweringAntlers',
        [
            '64/2 66 67/2 64',
            '66/2 63 59/3',
            '64/2 66 67/2 69',
            '71/3 - 66 71',
            '76/3 79/2 78',
            '76/2 72 79/3',
            '78/2 76 75/2 71',
            '76/2 - - - -',
        ],
        'eBCBeCBe',
        'heavy',
    ),
    (
        'R1B-IronHooves',
        [
            '76 - 76 77/2 76',
            '74/2 72 71/3',
            '76 - 76 79/2 77',
            '76/2 75 71/3',
            '72/3 79/2 78',
            '74/3 81/2 79',
            '78/2 76 75/2 78',
            '76/3 - - -',
        ],
        'eFeBCDBe',
        'stomp',
    ),
    (
        'R1C-AntlerCharge',
        [
            '71 76 79/2 - 76',
            '78/2 75 71/3',
            '72 76 81/2 - 79',
            '78/3 71/2 -',
            '79/2 81/2 83/2',
            '81/2 79/2 78/2',
            '79 78 76 75/2 78',
            '76/2 - - - -',
        ],
        'eBCBCaBe',
        'hemiola',
    ),
    (
        'R1D-MonarchBasin',
        [
            '64/3 71/2 69',
            '67/2 66 64/2 -',
            '64/3 72/2 71',
            '69/2 67 66/3',
            '67/2 71 76/2 75',
            '76/2 79 78/2 76',
            '75/2 76 78/2 75',
            '76/3 - - -',
        ],
        'eCaBeCBe',
        'heavy',
    ),
]


def build_midi(bars, chords, style, bpm=150):
    mf = mido.MidiFile(ticks_per_beat=480)
    conductor = mf.add_track('Tempo')
    conductor.append(mido.MetaMessage('time_signature', numerator=6, denominator=8, clocks_per_click=36))
    conductor.append(mido.MetaMessage('set_tempo', tempo=mido.bpm2tempo(bpm), time=0))

    tr = mf.add_track('Solo Piano')
    tr.append(mido.Message('program_change', channel=0, program=0, time=0))

    events = []
    def add_note(q, k, d, vel, gate=0.86):
        start = round(q * 240)
        end = round((q + d * gate) * 240)
        if end <= start:
            return
        events.append((start, 1, k, max(35, min(105, round(vel)))))
        events.append((end, 0, k, 0))

    # Lead voice
    for b, bar in enumerate(bars):
        for t, k, d in line(bar):
            q = b * 6 + t
            gate = 0.90 if d >= 3 else (0.85 if d == 2 else 0.76)
            vel = 82 if t == 0 else (76 if t == 3 else 68)
            if d >= 2:
                vel += 5
            if b in (4, 5):
                vel += 5
            if b == 7 and t == 0:
                vel = 90
            add_note(q, k, d, vel, gate)

    # Sparse giant-weight bass anchors (kept strictly below lead)
    for b, ch_sym in enumerate(chords):
        root, fifth = BASS[ch_sym]
        q0 = b * 6
        if b == 7:
            # Final heavy hoof slam + abrupt stop
            add_note(q0, root, 2.2, 76, 0.85)
            add_note(q0, root + 12, 2.2, 66, 0.85)
            add_note(q0 + 3, root, 1.4, 82, 0.72)
            add_note(q0 + 3, fifth, 1.4, 68, 0.72)
            continue

        if style == 'hemiola' and b in (4, 5):
            # 2+2+2 stomps matching the melody hemiola
            for idx, t in enumerate((0, 2, 4)):
                v = 74 if idx == 0 else 68
                add_note(q0 + t, root, 1.7, v, 0.80)
                add_note(q0 + t, fifth, 1.7, v - 10, 0.80)
        else:
            # Strong beat 1 anchor + beat 4 pulse
            add_note(q0, root, 2.6, 72 if b < 4 else 78, 0.86)
            add_note(q0, fifth, 2.6, 60 if b < 4 else 66, 0.86)
            if style == 'stomp':
                add_note(q0 + 3, root, 1.5, 68, 0.75)
                add_note(q0 + 3, root + 12, 1.5, 58, 0.75)
            else:
                add_note(q0 + 3, fifth, 2.2, 60, 0.80)
                if b >= 4:
                    add_note(q0 + 3, root, 2.2, 64, 0.80)

    # Prevent same-pitch overlapping note_on/note_off issues
    by_pitch = {}
    cleaned = []
    # Pair notes cleanly by sorting start times per pitch
    raw_notes = []
    # Rebuild from events list directly (even/odd pairs)
    for i in range(0, len(events), 2):
        s, _, k, v = events[i]
        e, _, _, _ = events[i + 1]
        raw_notes.append((s, e, k, v))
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


def render_one(name, bars, chords, style, bpm=150):
    mf, tr = build_midi(bars, chords, style, bpm=bpm)
    mid_path = out / f'{name}.mid'
    rpp_path = out / f'{name}.rpp'
    mp3_path = out / f'{name}.mp3'

    mf.save(mid_path)
    item = midi_track(tr, 480, 0, 11.2).replace('      MUTE 1 0\n', '').replace('MIDI · ', '')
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
    sr = 32000
    seg_frames = round(10.2 * sr)
    fade_frames = round(0.15 * sr)
    segments = []
    for name, bars, chords, style in IDEAS:
        wav, gain = render_one(name, bars, chords, style)
        x, s = sf.read(wav)
        assert s == sr
        x = x * (10 ** (gain / 20.0))
        if len(x) < seg_frames:
            x = np.pad(x, ((0, seg_frames - len(x)), (0, 0)))
        else:
            x = x[:seg_frames].copy()
        x[-fade_frames:] *= np.linspace(1.0, 0.0, fade_frames)[:, None]
        segments.append(x)

    gap = np.zeros((round(0.45 * sr), 2), dtype=np.float64)
    joined = []
    for idx, seg in enumerate(segments):
        if idx > 0:
            joined.append(gap)
        joined.append(seg)
    full = np.vstack(joined)
    cmp_wav = m.tmp / 'stag_R1_Compare.wav'
    sf.write(cmp_wav, full, sr, subtype='PCM_24')
    cmp_mp3 = out / 'Compare-R1.mp3'
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(cmp_wav), '-b:a', '320k', str(cmp_mp3)],
        check=True,
    )
    print('Compare-R1.mp3:', levels(cmp_mp3), f'duration={len(full)/sr:.2f}s', flush=True)


if __name__ == '__main__':
    main()
