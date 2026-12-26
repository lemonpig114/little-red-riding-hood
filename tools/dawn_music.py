"""Run with py tools/dawn_music.py (numpy, ffmpeg, curl)."""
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
mix=np.zeros((int(52*sr),2))
@cache
def sample(k):
    root=3*round(k/3)
    file=folder/(['C','Ds','Fs','A'][root%12//3]+str(root//12-1)+'.mp3')
    if not file.exists():
        sp.run(['curl.exe','-fsSL','https://tonejs.github.io/audio/salamander/'+file.name,'-o',str(file)],check=True)
    raw=sp.check_output(['ffmpeg','-loglevel','error','-i',str(file),'-af',f'asetrate={round(44100*2**((k-root)/12))},lowpass=f={1250 if k<64 else 2350}','-ar',str(sr),'-f','f32le','-'])
    x=np.frombuffer(raw,'<f4').reshape(-1,2)
    x=x[max(0,np.argmax(abs(x).max(axis=1)>x.max()*.035)-180):]
    return x/np.sqrt(np.mean(x[:sr//3]**2))

def play(t,k,d,v):
    start=round((.32+t*beat+rng.normal(0,.008))*sr)
    x=sample(k)[:min(int((d*beat+1.6)*sr),len(mix)-start)]
    env=np.exp(-np.maximum(0,np.arange(len(x))/sr-d*beat)*5)
    mix[start:start+len(x)]+=x*env[:,None]*v*rng.uniform(.96,1.04)

# Each row gives bass and two inner voices. Keep both offbeats quiet.
bars=[
(43,54,59),(43,55,59),(40,55,59),(38,54,57),
(43,55,59),(42,54,57),(40,55,59),(38,54,59),
(36,52,55),(47,55,59),(45,55,60),(38,54,60),
(43,54,59),(43,55,59),(40,55,59),(47,54,57),
(36,52,55),(36,51,55),(47,55,59),(40,55,59),
(45,52,60),(38,54,57),(43,55,59),(43,55,59)]
for i,(b,a,c) in enumerate(bars):
    t=3*i
    play(t,b,2.82,.56)
    for j,v in [(1.03,.225),(2.01,.168)]:
        if i==23: continue
        play(t+j,a,.81,v)
        play(t+j+.016,c,.84,v*.93)
# Delayed phrases float over the pulse.
for bar,phrase in [
(4,[(1.52,62,.46),(2,67,1.6),(4,69,.93),(5,71,2.38),(7.55,69,.4),(8,67,1.15),(9.2,66,1.75)]),
(8,[(.55,64,.42),(1,67,1.3),(2.52,74,1.82),(4.56,71,.45),(5,69,.9),(6,67,1.52),(7.55,64,.46),(8,62,2.5)]),
(13,[(1.5,62,.48),(2,67,1.6),(4,69,.91),(5,71,1.9),(7,74,.93),(8,76,2.8)]),
(17,[(.18,75,1.6),(2,72,.9),(3,71,2.25),(5.5,67,.46),(6,69,1.6),(8,71,.87),(9,72,1.94),(11,64,.96),(12,66,1.45),(13.55,69,.39),(14,67,4.1)])]:
    for t,k,d in phrase:
        play(bar*3+t,k,d,(.395 if d>1 else .28)*(.85 if k>=72 else 1))
for k in [55,59,62]:play(69.08,k,3,.19)
for ch in range(2):
    t=np.arange(2*sr)/sr
    ir=rng.normal(size=len(t))*np.exp(-3.4*t)*(t>.03)
    ir/=np.linalg.norm(ir)
    mix[:,ch]+=.39*np.fft.irfft(np.fft.rfft(mix[:,ch],2**21)*np.fft.rfft(ir,2**21))[:len(mix)]
mix[-sr:]*=np.linspace(1,0,sr)[:,None]
credit='Salamander Grand Piano by Alexander Holm (CC BY 3.0 https://creativecommons.org/licenses/by/3.0/), via Tone.js, retuned, filtered and mixed'
sp.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(sr),'-ac','2','-i','-','-metadata','comment='+credit,'-b:a','192k',str(out/'half_hour_01.mp3')],input=(mix*.81/abs(mix).max()).astype('<f4').tobytes(),check=True)

