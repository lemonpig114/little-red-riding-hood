"""Run with py tools/dawn_music_phrases.py (numpy, ffmpeg, curl)."""
import numpy as np
import tempfile, subprocess as sp
from pathlib import Path
from functools import cache

out=Path(__file__).resolve().parents[1]/'exports/dawn/music'
out.mkdir(parents=True,exist_ok=True)
folder=Path(tempfile.gettempdir())/'redhood-piano'
folder.mkdir(exist_ok=True)
sr=32000
beat=60/88
rng=np.random.default_rng(1729)

@cache
def sample(k,concert=False):
    root=3*round(k/3)
    file=folder/(['C','Ds','Fs','A'][root%12//3]+str(root//12-1)+'.mp3')
    if not file.exists():
        sp.run(['curl.exe','-fsSL','https://tonejs.github.io/audio/salamander/'+file.name,'-o',str(file)],check=True)
    filters=f'asetrate={round(44100*2**((k-root)/12))}'
    if concert:
        if k>=80:
            filters+=',highpass=f=580,highpass=f=580'
        filters+=f',lowpass=f={2300 if k<60 else 5200}'
    else:
        filters+=f',lowpass=f={1250 if k<64 else 2350}'
    raw=sp.check_output(['ffmpeg','-loglevel','error','-i',str(file),'-af',filters,'-ar',str(sr),'-f','f32le','-'])
    x=np.frombuffer(raw,'<f4').reshape(-1,2)
    x=x[max(0,np.argmax(abs(x).max(axis=1)>x.max()*.035)-180):]
    return x/np.sqrt(np.mean(x[:sr//3]**2))

def play(t,k,d,v):
    start=round((.32+t*beat+rng.normal(0,.008))*sr)
    x=sample(k)[:min(int((d*beat+1.6)*sr),len(mix)-start)]
    env=np.exp(-np.maximum(0,np.arange(len(x))/sr-d*beat)*5)
    mix[start:start+len(x)]+=x*env[:,None]*v*rng.uniform(.96,1.04)


G=(43,55,59)
C=(36,52,55)
GB=(47,55,59)
Am=(45,52,60)
D=(38,54,57)
D7=(38,54,60)
Em=(40,55,59)
Bm=(47,54,59)
B7=(47,51,57)

# Each note is (beat, key, held beats, touch). Leave room after each answer.
opening=[(-1,71,.42,.32),(-.5,74,.45,.40),(0,76,1.94,.50),
         (2,74,.87,.34),(3,71,2.46,.41)]
question=opening+[(6,72,1.5,.41),(7.55,71,.42,.31),(8,69,2.32,.35)]
answer=opening+[(6,69,1.78,.38),(8,66,.91,.29),(9,67,2.38,.36)]
sigh=[(-1,71,.87,.32),(0,79,1.56,.46),(1.58,78,.43,.34),
      (2,76,1.27,.38),(3.5,71,1.96,.33)]
woods=sigh+[(6,72,1.4,.40),(7.5,71,.47,.32),(8,69,.94,.30),(9,66,1.88,.32)]
home=sigh+[(6,69,1.45,.37),(7.5,67,.46,.30),(8,66,.91,.27),(9,64,2.34,.36)]

def render(filename,intro,chords,first,second,repeats=2):
    global mix
    bars=intro+chords*repeats+[chords[-1]]
    mix=np.zeros((int(np.ceil(len(bars)*3*beat+2))*sr,2))
    for i,(b,a,c) in enumerate(bars):
        t=3*i
        play(t,b,2.82,.56 if i<len(bars)-1 else .34)
        if i==len(bars)-1:
            for k in (a,c):play(t+.1,k,2.9,.14)
            continue
        for j,v in [(1.03,.225),(2.01,.168)]:
            play(t+j,a,.81,v)
            play(t+j+.016,c,.84,v*.93)
    for index,touch in enumerate([1,.96,.91,1][:2*repeats]):
        bar=len(intro)+4*index
        for t,k,d,v in (first,second)[index%2]:
            play(bar*3+t+.03,k,d,v*touch)
    for ch in range(2):
        t=np.arange(2*sr)/sr
        ir=rng.normal(size=len(t))*np.exp(-3.4*t)*(t>.03)
        ir/=np.linalg.norm(ir)
        mix[:,ch]+=.39*np.fft.irfft(np.fft.rfft(mix[:,ch],2**21)*np.fft.rfft(ir,2**21))[:len(mix)]
    mix[-sr:]*=np.linspace(1,0,sr)[:,None]
    credit='Salamander Grand Piano by Alexander Holm (CC BY 3.0 https://creativecommons.org/licenses/by/3.0/), via Tone.js, retuned, filtered and mixed'
    sp.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(sr),'-ac','2','-i','-','-metadata','comment='+credit,'-b:a','192k',str(out/filename)],input=(mix*.81/abs(mix).max()).astype('<f4').tobytes(),check=True)
    

def title_phrases(version):
    if version == 9:
        # Same pitches and touch as 8. Anticipate the second downbeat,
        # then stretch the two halves differently over the left hand.
        timings = [
            [(.50,.37),(1,1.06),(2.24,.21),(2.54,1.72),
             (4.52,.2),(4.78,.2),(5.04,.67),(5.8,.18),(6.06,1.02),
             (7.51,.65),(8.26,.2),(8.53,.78),(9.51,1.71)],
            [(0,.4),(.52,1.19),(2.03,.41),(2.56,1.26),
             (4.03,.68),(4.8,.19),(5.06,.4),(5.56,1.63),
             (7.54,.2),(7.8,.2),(8.07,1.24),(9.54,1.18),(11.27,.52)]
        ]
        return tuple([(t,k,d,v) for (_,k,_,v),(t,d) in zip(line, rhythm, strict=True)]
                     for line,rhythm in zip(title_phrases(8),timings))
    elif version == 8:
        call = title_phrases(7)[0][:3] + [(3.04,79,1.22,.39)]
        lost = call + [(4.50,81,.21,.24),(4.76,79,.22,.22),(5.04,78,.43,.28),
                       (5.56,74,.38,.22),(6.04,76,1.36,.34),(7.54,71,.38,.23),
                       (8.02,74,.42,.28),(8.52,78,.40,.26),(9.05,76,1.82,.34)]
        found = call + [(4.52,78,.40,.23),(5.03,79,.40,.28),(5.54,81,.39,.30),
                        (6.06,83,1.32,.245),(7.54,81,.22,.24),(7.81,79,.19,.22),
                        (8.06,78,.91,.30),(9.06,76,1.65,.34),(11.04,74,.60,.23)]
    elif version == 7:
        call = title_phrases(5)[0][:4]
        lost = call + [(5.55,78,.48,.26),(6.06,76,1.93,.34),
                       (8.05,74,.92,.26),(9.05,76,2.9,.32)]
        found = call + [(5.05,83,1.86,.29),(7.05,79,1.42,.29),
                        (8.55,78,.47,.24),(9.06,76,1.89,.31),
                        (11.04,74,.91,.21)]
    elif version == 6:
        call = title_phrases(5)[0][:5]
        lost = call + [(6,74,1.43,.36),(7.5,71,.47,.28),(8,69,.95,.27),
                       (9,67,1.93,.32),(11,69,.98,.27)]
        found = call + [(6,81,1.43,.38),(7.5,79,.49,.31),(8,76,.95,.30),
                        (9,74,1.95,.34),(11,72,.97,.26)]
    elif version == 5:
        # Repeat the arrival note softly. Both endings start from the same call.
        call=[(0,71,.93,.30),(1,76,1.40,.43),(2.52,76,.43,.24),
              (3.04,79,1.92,.41),(5.03,76,.89,.31)]
        lost=call+[(6.03,72,1.48,.36),(7.56,71,.44,.28),(8.05,69,1.99,.30)]
        found=call+[(6.05,78,1.88,.37),(8.03,75,.96,.28),(9.10,76,3.55,.32)]
    elif version == 4:
        # The quiet first note belongs to bar five, with no pickup in bar four.
        call=[(0,71,.94,.30),(1.04,79,1.47,.43),(2.55,78,.50,.30),
              (3.08,76,1.86,.37),(5,71,.94,.26)]
        lost=call+[(6.06,72,1.47,.39),(7.6,71,.42,.28),(8.04,69,.96,.30),
                   (9.08,66,1.95,.26)]
        found=call+[(6.02,69,1.78,.36),(8,66,1.92,.30),(10.06,64,3.15,.31)]
    else:
        raise ValueError(version)
    return lost,found


if __name__ == '__main__':
    import sys
    if '--echo' in sys.argv or '--title' in sys.argv:
        version = 5 if '--echo' in sys.argv else 4
        render(f'half_hour_{version:02d}.mp3',[Em,Bm,Am,B7],[Em,C,Am,B7,Em,C,B7,Em],
               *title_phrases(version),repeats=1)
    else:
        render('half_hour_03a.mp3',[G,G],[C,GB,Am,D,C,GB,D7,G],question,answer)
        render('half_hour_03b.mp3',[Em,Bm],[Em,C,Am,B7,Em,C,B7,Em],woods,home)
