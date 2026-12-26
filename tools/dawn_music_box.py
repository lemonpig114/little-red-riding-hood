"""Render title melodies as unaccompanied music-box tines."""
import subprocess
import numpy as np
from dawn_music_phrases import beat, out, title_phrases

rate = 44100


def tine(key, touch, rng):
    # A plucked steel tooth rings freely after the pin releases it.
    f = 440 * 2**((key-69)/12)
    t = np.arange(4*rate)/rate
    phase = 2*np.pi*f*t
    decay = .60*(600/f)**.45
    sound = np.sin(phase)*np.exp(-t/decay)
    for ratio, amp, life in [(2.002,.36,.26),(3.01,.10,.10),
                             (6.23,.16,.047),(10.4,.045,.018)]:
        sound += amp*np.sin(phase*ratio)*np.exp(-t/life)
    sound += .15*rng.normal(size=t.size)*np.exp(-t/.002)
    return sound*(1-np.exp(-t/.0011))*(touch/.35)**.63


def solo(version, loop=False):
    rng = np.random.default_rng(41)
    track = np.zeros(round(24*beat*rate) if loop else 20*rate)
    for i, phrase in enumerate(title_phrases(version)):
        for onset, key, _, touch in phrase:
            start = round(((0 if loop else .28)+(12*i+onset)*beat)*rate)
            note = tine(key, touch, rng)
            size = min(len(note),len(track)-start)
            track[start:start+size] += note[:size]
            if loop and size < len(note):
                track[:len(note)-size] += note[size:]
    # Short reflections only, no backing track or clockwork loop.
    stereo = np.column_stack([track, track])
    for side, delays in enumerate(((.014,.039,.071),(.018,.032,.063))):
        for delay, gain in zip(delays,(.085,.054,.033)):
            n = round(delay*rate)
            stereo[n:,side] += gain*track[:-n]
            if loop:
                stereo[:n,side] += gain*track[-n:]
    if not loop:
        stereo[-rate:] *= np.linspace(1,0,rate)[:,None]
    return stereo


if __name__ == '__main__':
    import sys
    if '--loop' in sys.argv:
        import wave
        version = int(sys.argv[sys.argv.index('--loop')+1]) if len(sys.argv)>2 else 6
        prefix = f'half_hour_{version:02d}'
        data = solo(version,loop=True)
        pcm = np.rint(data * (24000/np.max(abs(data)))).astype('<i2')
        with wave.open(str(out/f'{prefix}_loop.wav'),'wb') as f:
            f.setparams((2,2,rate,0,'NONE','not compressed'))
            f.writeframes(pcm.tobytes())
        preview = np.tile(pcm,(3,1))
        preview[-2*rate:] = preview[-2*rate:] * np.linspace(1,0,2*rate)[:,None]
        subprocess.run(['ffmpeg','-loglevel','error','-y','-f','s16le','-ar',str(rate),
                        '-ac','2','-i','-','-b:a','192k',str(out/f'{prefix}_3x.mp3')],
                       input=preview.tobytes(),check=True)
        sys.exit()
    tracks = {v:solo(v) for v in (4,5)}
    gain = .76/max(np.max(abs(x)) for x in tracks.values())
    for version, data in tracks.items():
        subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(rate),
                        '-ac','2','-i','-','-b:a','192k',
                        str(out/f'half_hour_{version:02d}_box.mp3')],
                       input=(data*gain).astype('<f4').tobytes(),check=True)
