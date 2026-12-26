"""Four stag battle melody sketches rendered as solo piano via REAPER.
Run: py -X utf8 tools/dawn_music_stag_ideas.py
"""
from dawn_music_stag import m, np, sf, levels, subprocess, mido, midi_track, line, extend

out = m.base / 'stag' / 'Melody-Ideas'
out.mkdir(parents=True, exist_ok=True)

# 8 bars each, 6/8 at 150 BPM (1.2 s/bar, 9.6 s per sketch).
# Key: E minor. Each bar sums to 6 eighth notes; '-' is rest.
IDEAS = [
    (
        '01-LowCoil',
        [
            '76/2 78 79/2 76',
            '78/3 71/3',
            '76/2 78 79/2 81',
            '83/3 79/2 76',
            '84/2 83 81/2 79',
            '83/3 79/2 78',
            '79 78 76 75/2 78',
            '76/3 - - -',
        ],
    ),
    (
        '02-AntlerLeap',
        [
            '76/2 83 81/2 79',
            '78/3 74/2 71',
            '76/2 84 83/2 81',
            '83/3 79 78 76',
            '81/2 79 78/2 76',
            '79/2 81 83/3',
            '81/2 79 78/2 75',
            '76/3 - - -',
        ],
    ),
    (
        '03-HoofSync',
        [
            '71 76 79/2 78 76',
            '78/2 74 71/3',
            '72 76 81/2 79 78',
            '79/2 78 76/3',
            '81/2 84/2 83/2',
            '79/2 83/2 81/2',
            '78/2 75/2 78/2',
            '76/3 - - -',
        ],
    ),
    (
        '04-A2Trimmed',
        [
            '71 76/3 79/2',
            '78/2 74 71/2 -',
            '71 76/3 83/2',
            '81/2 79 78/3',
            '81/3 79 78 76',
            '83/3 81/2 79',
            '78 74 71 75/2 78',
            '76/3 - - -',
        ],
    ),
]


def build_midi(bars):
    mf = mido.MidiFile(ticks_per_beat=480)
    conductor = mf.add_track('Tempo')
    conductor.append(mido.MetaMessage('time_signature', numerator=6, denominator=8, clocks_per_click=36))
    conductor.append(mido.MetaMessage('set_tempo', tempo=mido.bpm2tempo(150), time=0))

    tr = mf.add_track('Solo Piano')
    tr.append(mido.Message('program_change', channel=0, program=0, time=0))

    events = []
    for b, bar in enumerate(bars):
        for t, k, d in line(bar):
            q = b * 6 + t
            start = round(q * 240)
            gate = 0.90 if d >= 3 else (0.86 if d == 2 else 0.78)
            end = round((q + d * gate) * 240)
            # Natural phrasing: accent downbeats (0, 3) and held notes.
            vel = 74 if t == 0 else (68 if t == 3 else 60)
            if d >= 2:
                vel += 5
            if b in (4, 5):
                vel += 4
            vel = max(45, min(92, vel))
            events.append((start, 1, k, vel))
            events.append((end, 0, k, 0))

    events.sort(key=lambda x: (x[0], x[1]))
    last = 0
    for tick, is_on, k, v in events:
        tr.append(
            mido.Message('note_on' if is_on else 'note_off', channel=0, note=k, velocity=v, time=tick - last)
        )
        last = tick
    tr.append(mido.MetaMessage('end_of_track', time=max(0, len(bars) * 1440 - last)))
    return mf, tr


def render_idea(name, bars, patch):
    mf, tr = build_midi(bars)
    mid_path = out / f'{name}.mid'
    rpp_path = out / f'{name}.rpp'
    mp3_path = out / f'{name}.mp3'

    mf.save(mid_path)
    item = midi_track(tr, 480, 0, 11.1).replace('      MUTE 1 0\n', '').replace('MIDI · ', '')
    project = f'''<REAPER_PROJECT 0.1 "7.86/win64" 0
  TEMPO 150 6 8
  ZOOM 18 0 0
  MASTER_VOLUME 1 0 -1 -1 1
  SAMPLERATE 32000 1 0
  <TEMPOENVEX
    ACT 1 -1
    PT 0.00000000 150 1 524294 0 1
  >
''' + item.replace(
        '    <ITEM',
        f'''    VOLPAN 1 0 -1 -1 1
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/{patch}" ""
      >
      WAK 0 0
    >
    <ITEM''',
    ) + '\n>\n'
    rpp_path.write_text(project, encoding='utf8')

    render_id = f'stagIdea_{name}'
    m.render(rpp_path, render_id)
    wav = m.tmp / f'{render_id}.wav'
    lu, pk, _ = levels(wav)
    gain = min(-18.0 - lu, -1.6 - pk)
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(wav), '-af', f'volume={gain}dB', '-b:a', '320k', str(mp3_path)],
        check=True,
    )
    print(f'{name}: LUFS/pk after -> {levels(mp3_path)}', flush=True)
    return wav, gain


def main():
    all_keys = {k for _, bars in IDEAS for bar in bars for _, k, _ in line(bar)}
    patch = extend('StagA11Piano', all_keys, prefix='StagIdea')
    print('Using patch:', patch, 'keys:', sorted(all_keys), flush=True)

    segments = []
    sr = 32000
    seg_frames = round(10.0 * sr)
    fade_frames = round(0.15 * sr)
    for name, bars in IDEAS:
        wav, gain = render_idea(name, bars, patch)
        x, s = sf.read(wav)
        assert s == sr
        x = x * (10 ** (gain / 20.0))
        if len(x) < seg_frames:
            x = np.pad(x, ((0, seg_frames - len(x)), (0, 0)))
        else:
            x = x[:seg_frames].copy()
        x[-fade_frames:] *= np.linspace(1.0, 0.0, fade_frames)[:, None]
        segments.append(x)

    gap = np.zeros((round(0.4 * sr), 2), dtype=np.float64)
    joined = []
    for idx, seg in enumerate(segments):
        if idx > 0:
            joined.append(gap)
        joined.append(seg)
    full = np.vstack(joined)
    cmp_wav = m.tmp / 'stagIdea_Compare.wav'
    sf.write(cmp_wav, full, sr, subtype='PCM_24')
    cmp_mp3 = out / 'Compare.mp3'
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', str(cmp_wav), '-b:a', '320k', str(cmp_mp3)],
        check=True,
    )
    print('Compare.mp3:', levels(cmp_mp3), f'duration={len(full)/sr:.2f}s', flush=True)


if __name__ == '__main__':
    main()
