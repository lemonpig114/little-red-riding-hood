"""Check audio and MIDI, then package the synchronized stems and score."""
from zipfile import ZipFile
from dawn_music_full import dest, cache, groups, sf, np, mido, sr, revision
from pathlib import Path
base = Path(__file__).resolve().parents[1]
score = mido.MidiFile(dest/'Half_an_Hour.mid')
assert len(score.tracks) == 8+len(groups)
for tr in score.tracks:
    active = set()
    for e in tr:
        if e.type == 'note_on':
            assert e.note not in active
            active.add(e.note)
        if e.type == 'note_off':
            active.remove(e.note)
    assert not active
audio,rate = sf.read(dest/'Half_an_Hour.wav')
assert rate == sr
files = [cache/(g+'.flac') for g in groups]
for f in files:
    part,rate = sf.read(f)
    assert rate == sr and part.shape == audio.shape
    audio -= part
print('Residual',np.max(abs(audio)))
assert np.max(abs(audio)) < 1e-6
bundle = dest/'Half_an_Hour_session.zip'
with ZipFile(bundle,'w') as z:
    for f in files:
        z.write(f,'stems/'+f.name)
    z.write(dest/'Half_an_Hour.mid','Half_an_Hour.mid')
    z.write(base/'docs/music/orchestra.md','README.md')
    if revision:
        z.write(base/'tools/dawn_music_compare.py','tools/dawn_music_compare.py')
    if dest.name.startswith(('full_v3','full_v4','full_v5','full_v6')):
        z.write(base/'tools/dawn_music_refrain.py','tools/dawn_music_refrain.py')
        z.write(base/'tools/dawn_music_crest_compare.py','tools/dawn_music_crest_compare.py')
    if dest.name in ('full_v4','full_v5'):
        z.write(base/'tools/dawn_music_v4_compare.py','tools/dawn_music_v4_compare.py')
    if dest.name=='full_v6':
        z.write(base/'tools/dawn_music_drum_compare.py','tools/dawn_music_drum_compare.py')
        z.write(base/'tools/dawn_music_kit.py','tools/dawn_music_kit.py')
    for part in ['pack','score','full','samples','phrases']:
        name = 'tools/dawn_music_'+part+'.py'
        z.write(base/name,name)
with ZipFile(bundle) as z:
    assert z.testzip() is None
    print(len(z.namelist()),bundle.stat().st_size)
