"""Cut and align two recorded mechanisms to the game's pocket-watch contacts."""
from pathlib import Path
import ast
import subprocess
import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / 'sfx_library_raw/bed_clock'
BED = ROOT / 'godot_project/opening/bed_audio'
RATE = 48000

def recording(name):
    audio = subprocess.check_output([
        'ffmpeg','-nostdin','-loglevel','error','-i',str(SRC/name),
        '-f','f32le','-ar',str(RATE),'-ac','2','-'])
    return np.frombuffer(audio,dtype='<f4').reshape(-1,2)

def cut_at(source, lo, hi, lead, tail):
    # Anchor each edit to a recorded transient and taper only the cut edges.
    a,b = round(lo*RATE),round(hi*RATE)
    peak = a + np.argmax(abs(source[a:b]).max(axis=1))
    left = min(peak,round(RATE*lead))
    x = source[peak-left:peak+round(RATE*tail)].astype('float64')
    x -= x.mean(axis=0)
    edge = min(left//2, 72)
    x[:edge] *= np.linspace(0,1,edge)[:,None]
    release = min(round(.032*RATE),len(x)//3)
    x[-release:] *= np.linspace(1,0,release)[:,None]
    return x / abs(x).max(),left

def place(output, sample, seconds, gain):
    x,pivot = sample
    start = round(seconds*RATE)-pivot
    assert start>=0 and start+len(x)<=len(output)
    output[start:start+len(x)] += gain*x

def save(name, mix, peak):
    mix *= peak/abs(mix).max()
    sf.write(BED/(name+'.wav'),mix,RATE,subtype='PCM_16')
    print(name,len(mix)/RATE,'peak',round(20*np.log10(abs(mix).max()),1),
          'rms',round(10*np.log10(np.mean(mix*mix)),1))

if __name__=='__main__':
    contacts = ast.literal_eval((BED.parent/'watch_teeth.gd').read_text(encoding='utf8').split('CONTACTS=')[1].strip())
    assert len(contacts)==84 and all(a<b for a,b in zip(contacts, contacts[1:]))
    clock = recording('Clock_ticking.ogg')
    watch = recording('Watch_tick.ogg')
    tick = cut_at(watch,0,.040,.012,.084)
    # Main strike, quieter escapement, and release of each of 18 recorded ticks.
    teeth = [cut_at(clock,i+.104,i+.154,.009,.065) for i in range(18)]
    catches = [cut_at(clock,i+.075,i+.104,.005,.015) for i in range(18)]
    releases = [cut_at(clock,i+.21,i+.26,.006,.045) for i in range(18)]
    out = np.zeros((round(5.36*RATE),2))
    for i,t in enumerate(contacts):
        strength = np.interp(t,[.3,.85,1.8,2.8,3.9,4.55],[.86,.71,.53,.44,.48,.59])
        accent = [1,.56,.7,.5,.82,.55,.67,.61][i%8]
        j=(i*7+3)%18
        hit=[teeth[j],tick,catches[j],releases[j]][i%4]
        place(out,hit,t,strength*accent)
    # The stop settles after the last contact. Leave silence for the returning melody.
    place(out,cut_at(clock,15.105,15.166,.022,.175),4.576,.88)
    place(out,tick,4.642,.24)
    latch = np.zeros((round(.38*RATE),2))
    place(latch,cut_at(clock,7.109,7.162,.042,.165),.048,.94)
    place(latch,tick,.119,.55)
    save('real_clock',out,.63)
    save('real_latch',latch,.6)
