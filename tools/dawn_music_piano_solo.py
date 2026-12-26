"""Render matching solo piano loops and three-pass previews."""
import subprocess
import numpy as np
from dawn_music_phrases import sr, beat, sample, title_phrases, out


def left_hand():
    bars = [(40,55,59),(38,55,59),(36,52,59),(45,55,60),
            (40,55,59),(38,54,57),(47,54,57),(36,52,55)]
    for i,(bass,low,high) in enumerate(bars):
        t = 3*i
        yield t,bass,2.78,.36
        for offset,volume in [(1.025,.145),(2.015,.11)]:
            yield t+offset,low,.77,volume
            yield t+offset+.016,high,.78,volume*.92


def render(version, chords):
    length = round(24 * beat * sr)
    audio = np.zeros((length, 2))
    parts = [(12*i, line) for i, line in enumerate(title_phrases(version))]
    if chords:
        parts.append((0,left_hand()))
    for offset, phrase in parts:
        for onset, key, held, touch in phrase:
            start = round((offset + onset)*beat*sr)
            x = sample(key)[:round((held*beat + 1.5)*sr)]
            release = np.maximum(0, np.arange(len(x))/sr - held*beat)
            note = x * (touch*np.exp(-release*(11 if held < .5 else 6)))[:, None]
            audio[(start + np.arange(len(x))) % length] += note
    # Circular convolution keeps room reflections across the repeat.
    rng = np.random.default_rng(1729)
    t = np.arange(2*sr)/sr
    for ch in range(2):
        ir = rng.normal(size=len(t))*np.exp(-3.4*t)*(t>.03)
        ir /= np.linalg.norm(ir)
        audio[:,ch] += .32*np.fft.irfft(np.fft.rfft(audio[:,ch])*np.fft.rfft(ir,length),length)
    return audio


if __name__ == '__main__':
    import sys
    chords = '--chords' in sys.argv
    label = 'chords' if chords else 'piano'
    takes = {v: render(v,chords) for v in ((8,9) if chords else (7,8))}
    gain = .79/max(np.max(abs(t)) for t in takes.values())
    credit = 'Salamander Grand Piano by Alexander Holm (CC BY 3.0 https://creativecommons.org/licenses/by/3.0/), via Tone.js, retuned, filtered and mixed'
    for version, take in takes.items():
        for passes, suffix in [(1,'loop.wav'), (3,'3x.mp3')]:
            data = np.tile(take*gain,(passes,1))
            if passes > 1:
                data[-2*sr:] *= np.linspace(1,0,2*sr)[:,None]
            path = out/f'half_hour_{version:02d}_{label}_{suffix}'
            subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(sr),
                            '-ac','2','-i','-','-metadata','comment='+credit,'-b:a','192k',
                            str(path)],input=data.astype('<f4').tobytes(),check=True)
    if chords:
        comparison = np.concatenate([takes[8],takes[9]])*gain
        comparison[-sr:] *= np.linspace(1,0,sr)[:,None]
        subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(sr),
                        '-ac','2','-i','-','-metadata','comment='+credit,'-b:a','192k',
                        str(out/'half_hour_08_09_compare.mp3')],
                       input=comparison.astype('<f4').tobytes(),check=True)
