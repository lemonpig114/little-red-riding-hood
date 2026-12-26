"""Run with py tools/dawn_music_theme.py (numpy, ffmpeg, curl)."""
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
mix=np.zeros((int(41*sr),2))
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
# Two stable introductory bars, then the same four-bar cradle each time.
bars=bars[:2]+[bars[8],bars[9],bars[10],bars[1]]*4+[bars[1]]
for i,(b,a,c) in enumerate(bars):
    t=3*i
    play(t,b,2.82,.56)
    for j,v in [(1.03,.225),(2.01,.168)]:
        if i==18: continue
        play(t+j,a,.81,v)
        play(t+j+.016,c,.84,v*.93)
# Two short pickup notes, two long arches and a soft landing.
theme=[
    (-1,71,.46,.41),(-.5,74,.46,.48),
    (0,76,1.95,.59),(2,74,.92,.42),
    (3,71,1.96,.52),(5,69,.96,.38),
    (6,72,1.95,.52),(8,71,.47,.39),(8.5,69,.46,.34),
    (9,67,1.67,.45)]
for bar in (2,6,10,14):
    for t,k,d,v in theme:
        play(bar*3+t,k,d,v)
for k in [55,59,62]:play(54.08,k,3,.19)
for ch in range(2):
    t=np.arange(2*sr)/sr
    ir=rng.normal(size=len(t))*np.exp(-3.4*t)*(t>.03)
    ir/=np.linalg.norm(ir)
    mix[:,ch]+=.39*np.fft.irfft(np.fft.rfft(mix[:,ch],2**21)*np.fft.rfft(ir,2**21))[:len(mix)]
mix[-sr:]*=np.linspace(1,0,sr)[:,None]
credit='Salamander Grand Piano by Alexander Holm (CC BY 3.0 https://creativecommons.org/licenses/by/3.0/), via Tone.js, retuned, filtered and mixed'
sp.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(sr),'-ac','2','-i','-','-metadata','comment='+credit,'-b:a','192k',str(out/'half_hour_02.mp3')],input=(mix*.81/abs(mix).max()).astype('<f4').tobytes(),check=True)

