"""V8 model reference. Run with py tools/dawn_music_reference.py (numpy, mido, ffmpeg)."""
import subprocess
import mido
import numpy as np
from dawn_music_phrases import Em, Bm, Am, B7, beat, out, sample, sr, title_phrases
from dawn_music_piano_solo import left_hand

base = out/'half_hour_08_reference'
melody, backing = [], []
for i,(bass,lo,hi) in enumerate([Em,Bm,Am,B7]):
    backing.append((3*i,bass,2.78,.36))
    for t,v in [(1.025,.145),(2.015,.11)]:
        backing.extend([(3*i+t,lo,.77,v),(3*i+t+.016,hi,.78,.92*v)])
for start in [12,36]:
    backing.extend((start+t,k,d,v) for t,k,d,v in left_hand())
    for i,line in enumerate(title_phrases(8)):
        melody.extend((start+12*i+t,k,d,v) for t,k,d,v in line)
# Resolve the last D to the opening B over a warm G chord.
melody.append((60.04,71,3.5,.28))
backing.extend([(60,43,3.6,.31),(60.02,55,3.55,.14),(60.03,62,3.5,.12)])

midi = mido.MidiFile(ticks_per_beat=480)
audio = np.zeros((46*sr,2))
for channel,(name,notes) in enumerate([('Melody',melody),('Waltz',backing)]):
    tr = midi.add_track(name)
    if not channel:
        tr.append(mido.MetaMessage('time_signature',numerator=3,denominator=4))
        tr.append(mido.MetaMessage('set_tempo',tempo=mido.bpm2tempo(88)))
    tr.append(mido.Message('program_change',program=0,channel=channel))
    events = []
    for t,k,d,v in notes:
        events += [(round(t*480),round(v*200),k),(round((t+d)*480),0,k)]
        start = round((.18+t*beat)*sr)
        x = sample(k)[:round((d*beat+1.5)*sr)]
        release = np.maximum(0,np.arange(len(x))/sr-d*beat)
        audio[start:start+len(x)] += x*(v*np.exp(-release*(11 if d<.5 else 6)))[:,None]
    prev = 0
    for tick,vel,k in sorted(events):
        tr.append(mido.Message('note_on' if vel else 'note_off',note=k,velocity=vel,
                               time=tick-prev,channel=channel))
        prev = tick
midi.save(base.with_suffix('.mid'))
assert len(mido.MidiFile(base.with_suffix('.mid')).tracks)==2 and len(melody)==53
rng = np.random.default_rng(1729)
t = np.arange(2*sr)/sr
for ch in range(2):
    ir = rng.normal(size=len(t))*np.exp(-3.4*t)*(t>.03)
    ir /= np.linalg.norm(ir)
    audio[:,ch] += .32*np.fft.irfft(np.fft.rfft(audio[:,ch],2**21)*np.fft.rfft(ir,2**21))[:len(audio)]
audio[-sr:] *= np.linspace(1,0,sr)[:,None]
credit = 'Salamander Grand Piano by Alexander Holm (CC BY 3.0 https://creativecommons.org/licenses/by/3.0/), via Tone.js, retuned, filtered and mixed'
subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(sr),'-ac','2','-i','-',
                '-ar','44100','-metadata','comment='+credit,str(base.with_suffix('.wav')),
                '-ar','44100','-metadata','comment='+credit,'-b:a','256k',str(base.with_suffix('.mp3'))],
               input=(audio*.78/np.max(abs(audio))).astype('<f4').tobytes(),check=True)
