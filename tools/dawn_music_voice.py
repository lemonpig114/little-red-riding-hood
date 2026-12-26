"""Wordless vocal sketch, synthetic source + moving vowel resonances, no voice recordings."""
from dawn_music_full import sr, sec, credit, out, room
import numpy as np
import soundfile as sf
import subprocess
dest=out/'full_v2'
x,rate=sf.read(dest/'Half_an_Hour.wav',dtype='float32')
assert rate==sr
rng=np.random.default_rng(2026)
vocal=np.zeros_like(x)
def sing(bar,notes,stop,level,openness):
    offset=sec(bar*3)+.073
    length=sec(bar*3+stop)-sec(bar*3)
    t=np.arange(round(sr*length))/sr
    start=round(offset*sr)
    def ease(u):
        u=np.clip(u,0,1)
        return u*u*(3-2*u)
    pitch=notes[0][1]-.62+.62*ease(t/.18)
    envelope=ease(t/.25)*ease((length-t)/.37)
    mouth=.5*ease((t-.05)/.32)
    last=notes[0][1]
    for q,k in notes:
        at=sec(bar*3+q)-sec(bar*3)
        dt=t-at
        pitch=pitch+(k-last+.025*rng.normal())*ease((dt+.078)/.148)
        last=k
        envelope*=1-.13*np.exp(-(dt/.068)**2)
        mouth+=.49*np.exp(-((dt-.4)/.52)**2)
    vib=np.sin(2*np.pi*(5.23*t+.065*np.sin(3.3*t)))
    pitch+=.12*vib*ease((t-.24)/.65)+.032*np.sin(10*t)-.24*ease((t-length+.24)/.24)
    f=440*2**((pitch-69)/12)
    phase=np.cumsum(f)*2*np.pi/sr
    mouth=openness*np.minimum(1,mouth)*ease((length-t)/.3)
    y=np.zeros_like(t)
    for j in range(1,16):
        h=f*j
        def peak(center,width):
            return 1/(1+((h-center)/width)**2)
        a=(.22+peak(310,120)+2.6*peak(450+mouth*325,116)+
           1.35*peak(1040+mouth*192,132)+1.25*peak(2800,235)+.76*peak(3500,290))/j**1.22
        y+=a*np.exp(-.27*(j-1))*np.sin(j*phase-.24*j)
    noise=rng.normal(size=len(t))
    breath=np.diff(noise,prepend=0)
    y+=.006*breath+.058*np.convolve(noise,np.ones(5)/3,mode='same')
    y*=envelope*(.83+.13*np.sin(2.32*t)+.05*vib)
    y*=level/np.sqrt(np.mean(y*y))
    vocal[start:start+len(y)]+=y[:,None]
for b,vol in [(52,.029)]:
    sing(b,[(0,59),(1,64),(2.52,64),(3,67),(5,66),(6,64),(8,62),(9,64)],11.33,vol,.36)
    sing(b+4,[(0,59),(1,64),(3,67),(5.5,69),(6,71),(7.8,67),(8.08,66),(9,64)],11.35,vol,.47)
sing(60,[(0,59),(1,64),(3,67),(6,66),(7.55,62),(9,59)],12.6,.023,.29)
vocal+=room(vocal)*.78
sf.write(dest/'Wordless.flac',vocal,sr,subtype='PCM_24')
y=x+vocal
assert abs(y).max()<.95
for name,signal in [('Wordless_preview',y[int(104*sr):].copy()),('Half_an_Hour_voice',y)]:
    if 'preview' in name:
        signal[:sr]*=np.linspace(0,1,sr)[:,None]
        signal[-sr:]*=np.linspace(1,0,sr)[:,None]
    subprocess.run(['ffmpeg','-y','-loglevel','error','-f','f32le','-ar',str(sr),'-ac','2','-i','-','-metadata','comment='+credit,'-b:a','256k',str(dest/(name+'.mp3'))],input=signal.astype('<f4').tobytes(),check=True)

