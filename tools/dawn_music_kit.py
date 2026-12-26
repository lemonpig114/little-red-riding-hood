"""Triple-meter kit. Sampled snare/toms with a synthesised kick and closed hats."""
from dawn_music_samples import root
from dawn_music_phrases import sr
import numpy as np
import soundfile as sf
from functools import lru_cache

def kit_score(parts):
    def hit(bar,t,key,v):
        parts['Drum kit'].append((3*bar+t,key,.095,v))
    for b in range(40,43):
        hit(b,0,35,.15+.042*(b-40))
        for j in range((1,2,4)[b-40]):
            hit(b,1+2*j/(1,2,4)[b-40],45 if j%2==0 else 38,.084+.032*(b-40))
    for t in (0,1.5):
        hit(43,t,35,.30)
        hit(43,t,45,.18)
    for j,t in enumerate([.5,1,1.75,2,2.25,2.42,2.59,2.76]):
        hit(43,t,38 if j<6 else 45,.10+.022*j)
    for i in range(16):
        b=44+i
        p=.86 if i<8 else 1
        hit(b,0,35,.40*p)
        hit(b,1,38,.23*p)
        hit(b,2,35,.227*p)
        for j in range(6):
            hit(b,j*.5,42,p*(.067 if j%2==0 else .042))
        if i%4==3:
            for j in range(4):
                hit(b,2+j*.25,38 if j<2 else 45,p*(.131+.039*j))
        elif i>=8 or i%2:
            hit(b,2.5,45,.16*p)

@lru_cache(None)
def drum(k,alternate):
    rng=np.random.default_rng(344+k+alternate)
    t=np.arange(sr)/sr
    if k==35:
        x=np.sin(2*np.pi*(53*t+2.25*(1-np.exp(-67*t))))*np.exp(-10*t)
        x+=.26*rng.normal(size=len(t))*np.exp(-270*t)
    elif k==42:
        x=np.diff(rng.normal(size=len(t)),prepend=0)*np.exp(-42*t)
    else:
        prefix='snare1_mp_' if k==38 else 'tenor_mf_'
        raw,rate=sf.read(next(root.rglob(prefix+str(1+alternate)+'.wav')),always_2d=True)
        raw=raw.mean(axis=1)
        raw=raw[max(0,np.argmax(abs(raw)>.09*max(abs(raw)))-60):]
        x=np.interp(t*rate*(.95 if k==38 else .83),np.arange(len(raw)),raw,right=0)
        x*=np.exp(-5*t)
    return x/max(.01,np.sqrt(np.mean(x[:2400]**2)))

def kit_sound(notes,sec,N):
    data=np.zeros((N,2),'f')
    rng=np.random.default_rng(228)
    count={}
    for q,k,_,v in notes:
        count[k]=1-count.get(k,0)
        start=round((sec(q)+rng.normal(0,.003))*sr)
        x=drum(k,count[k])
        pan={38:-.09,42:-.21,45:.18,35:0}[k]
        data[start:start+sr]+=x[:,None]*v*np.sqrt([1-pan,1+pan])
    return data
