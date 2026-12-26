"""Watch passage. Filter and stretch field recordings, keeping low end mono."""
from pathlib import Path
import soundfile as sf
import numpy as np

folder=Path(__file__).resolve().parents[1]/'godot_project/opening/bed_audio'
sr=44100
t=np.arange(round(5.36*sr))/sr
out=np.zeros((len(t),2))

def layer(name, start, end, offset, speed, lo, hi, level, pan, envelope):
    x,rate=sf.read(folder/('real_'+name+'.wav'),always_2d=True)
    u=t[(t>=start)&(t<end)]-start
    pos=offset+u*speed if np.isscalar(speed) else offset+np.cumsum(np.interp(u,*zip(*speed)))/sr
    y=np.interp(pos*rate,np.arange(len(x)),x.mean(1),left=0,right=0)
    f=np.fft.rfftfreq(len(y),1/sr)
    filt=(1-np.exp(-(f/lo)**4))*np.exp(-(f/hi)**4)
    y=np.fft.irfft(np.fft.rfft(y)*filt,n=len(y))
    y=np.tanh(y/(np.std(y)*2.6+1e-9))*np.interp(u,*zip(*envelope))*level
    side=np.linspace(*pan,len(y))
    out[(t>=start)&(t<end)]+=y[:,None]*np.sqrt(np.stack((1-side,1+side),1))

# The room draws in, the two sides pass at different speeds, then the mechanism catches.
layer('room',0,4.53,1.4,[(0,.53),(3,.79),(4.53,1.52)],32,114,.31,(0,0),
      [(0,0),(.19,.32),(.78,.15),(2,.39),(3.65,.76),(4.29,1),(4.49,0)])
for j,(a,b) in enumerate([(1.08,2.38),(2.17,3.53),(3.16,4.48)]):
    side=.76 if j%2 else -.76
    d=b-a
    layer('drape',a,b,1.20,[(0,-.21),(.76*d,-.82),(d,-1.16)],155,1180+j*380,.064+j*.018,(side,-side),
          [(0,0),(.49*d,.26),(.78*d,1),(d,0)])
layer('collapse',1.38,4.51,2.65,-.466,37,153,.17,(0,0),[(0,0),(1.1,.26),(2.67,.64),(3.,1),(3.12,0)])
layer('fall',3.56,4.53,.384,-.394,138,1170,.15,(-.5,.5),[(0,0),(.68,.4),(.91,1),(.965,0)])
layer('far_shot',4.52,5.36,0,[(0,.57),(.25,.34),(.84,.18)],29,167,.69,(0,0),
      [(0,0),(.023,1),(.23,.8),(.55,.35),(.839,0)])
layer('room',4.53,5.36,4.32,.7,32,89,.44,(0,0),[(0,0),(.047,1),(.29,.73),(.82,0)])
for j,side in enumerate([-.8,.8]):
    layer('room',.42,4.54,.12+3.2*j,[(0,.44),(2.14,.72),(4.12,1.58)],98,493+140*j,.16,(side,-side*.4),
          [(0,0),(1.1,.19),(2.4,.35),(3.89,1),(4.1,0)])
out*=.83/abs(out).max()
sf.write(folder/'real_passage.wav',out,sr,subtype='PCM_16')
for a,b in [(0,1),(1,3),(3,4.5),(4.52,5.36)]:
    x=out[(t>=a)&(t<b)].mean(1)
    power=abs(np.fft.rfft(x))**2
    hz=np.fft.rfftfreq(len(x),1/sr)
    print(a,b,round(10*np.log10(np.mean(x*x)),1),'dBFS',round(100*power[(hz>30)&(hz<120)].sum()/power.sum()),'% bass')
