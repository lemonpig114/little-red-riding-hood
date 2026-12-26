"""D9 full-band sketch. py tools/dawn_music_wolf_band.py (requires D9.wav and VSCO cache)."""
import sys
from functools import lru_cache
import subprocess
import numpy as np
import soundfile as sf
import dawn_music_full as e
from dawn_music_wolf_ninth import ninth
from dawn_music_kit import kit_sound
sr=e.sr
dest=e.out/'wolf_band'
dest.mkdir(exist_ok=True)
cache=e.cache.parent/'wolf_band_1'
cache.mkdir(exist_ok=True)
bpm=134
beat=60/bpm
def sec(q):return .21+beat*q
def at(q):return round(sec(q)*sr)
bars=list(range(20))+list(range(4,20))+[0,1,2,3,0,1,8,9,10,11]+list(range(4,12))+list(range(12,16))+list(range(12,20))
assert len(bars)==66
N=at(264)+round(2.25*sr)
e.N=N
e.beats=.21+np.arange(280)*beat
roots=[40,36,40,36,40,36,40,35,40,36,33,35,40,36,43,35,40,36,35,40]
line=ninth()
def blank():return np.zeros((N,2),'f')
def piano():
    y=blank()
    x,rate=sf.read(e.out/'wolf_battle/D9.wav',dtype='float32')
    assert rate==sr
    start=0
    for j,k in enumerate(bars):
        if j<65 and bars[j+1]==k+1:continue
        a=at(4*start)
        b=at(4*(j+1))
        offset=at(4*bars[start])-a
        left=0 if not start else a-4100
        right=b-320 if j<65 else len(x)-offset
        z=x[left+offset:right+offset].copy()
        if start:z[:3780]*=np.linspace(0,1,3780)[:,None]
        if j<65:z[-3780:]*=np.linspace(1,0,3780)[:,None]
        y[left:right]+=z
        start=j+1
    return y*np.interp(np.arange(N),[at(i*4) for i in [0,12,20,28,36,41,46,58]],[.86,1,1,.87,.77,.83,1,1.08])[:,None]

def strings():
    e.parts={k:[] for k in ['Violins','Cellos','Violas']}
    def add(k,q,p,d,v):e.parts[k].append((q,p,d,v))
    top={40:71,36:72,33:69,35:75,43:74}
    for i,k in enumerate(bars):
        q=i*4
        root=roots[k]
        if i<12:continue
        if i<20:
            add('Cellos',q,root+12,3.65,.014+.005*(i-12))
            if i>=16:add('Violins',q,[71,72,75,76][i-16],3.83,.019+.008*(i-16))
            continue
        if 36<=i<42:
            add('Cellos',q,root+12,3.95,.052)
            for p,n in zip(line[k][::2],line[k][1::2]):
                if p:add('Violins',q,abs(p),n*.49,.098 if p<0 else .070)
                q+=n/2
            continue
        stop=2.6 if k==11 else 4
        add('Cellos',q,root+12,stop-.06,.07)
        if i in [19,35,65]:
            add('Violins',q,76,4.1,.093)
            continue
        if i<28 or 42<=i<46 or i>=58:
            t=0
            for p,n in zip(line[k][::2],line[k][1::2]):
                if p and t<stop:
                    key=abs(p)
                    if i>=58 and key<=67:key+=12
                    add('Violins',q+t,key,n*.5,.124 if p<0 else .088)
                t+=n*.5
        else:
            # Sustained answer above the distorted rhythm guitar.
            note=top[root]
            add('Violins',q,note,2.36,.082)
            if stop==4:
                for j,p in enumerate({40:[76,78,79],36:[76,74,72],35:[78,76,75],33:[72,71,69],43:[79,78,74]}[root]):
                    add('Violins',q+2.5+j*.5,p,.495,.078+j*.012)
        if i>=24:
            for j in range(8):
                if j*.5<stop:add('Violas',q+j*.5,root+12+[0,7,12,7][j%4],.31,.061 if j in (0,3,6) else .032)
    z=sum(e.voice(k) for k in e.parts)
    return z+.28*e.room(z)

def rhythm(reprise=False, events=None):
    notes=[]
    crash=blank()
    def hit(q,k,v):notes.append((q,k,.1,v))
    cym=e.source('susp',51)
    def splash(t,v,reverse=False):
        if events is not None:
            events.append((t if not reverse else t-1.22/beat,49 if not reverse else 57,.25,v))
            return
        z=cym[:int(sr*(1.22 if reverse else 2.3))].copy()
        z[-1800:]*=np.linspace(1,0,1800)[:,None]
        start=at(t)
        if reverse:
            z=z[::-1].copy()
            start-=len(z)
            z[-240:]*=np.linspace(1,0,240)[:,None]
        crash[start:start+len(z)]+=z*v
    for i in [8,20,28,46,54,58,65]:
        splash(4*i,.084 if i<46 else .109)
        if i in [8,20,58]:splash(4*i,.071,True)
    for i,k in enumerate(bars):
        q=i*4
        if i<6 or 36<=i<40:continue
        if i==65:
            hit(q,35,.24);hit(q,45,.1)
            break
        amp=np.interp(i,[6,8,12,20,35,40,46,58],[.32,.74,.89,1,1,.52,1.01,1.14])
        if i<8 or 40<=i<42:
            for j in range(4 if i%2==0 else 8):
                hit(q+j*(1 if i%2==0 else .5),45 if j%3!=1 else 38,amp*(.067+j*.009))
            continue
        stop=2.6 if k==11 else 4
        for j in range(8):
            if j/2<stop:hit(q+j/2,42,amp*(.032 if j%2==0 else .018))
        kicks=[0,1.5,2,3.5] if i%2 else [0,.75,1.5,3]
        if i>=46:kicks=[0,.5,1.5,2,2.75,3.5] if i%2 else [0,.75,1.5,2.5,3,3.5]
        for t in kicks:
            if t<stop:hit(q+t,35,amp*(.20 if t==0 else .147))
        for t in ([2] if i<12 else [1,3]):
            if t<stop:hit(q+t,38,.125*amp)
        if k==11 or i in [15,19,27,35,57,61,64]:
            start=1 if k==11 else 2
            count=6 if k==11 else 8
            for j in range(count):
                hit(q+start+j*.25,38 if j<3 else 45,amp*(.052+j*.011))
    if reprise:
        notes=[(q,k,d,v*(1.33 if k==35 else 1)*(1.09 if q>=216 else 1)) for q,k,d,v in notes]
        for i in [47,49,51,55,57,59,61,63]:
            q=i*4
            hit(q+1.75,35,.146)
            hit(q+3.25,35,.153)
        for i in [53,57,64]:
            q=i*4
            for j in range(4):hit(q+1+j*.25,45 if j>1 else 38,.074+j*.01)
        for i in [50,60,62,64]:splash(i*4,.074)
    if events is not None:
        events.extend(notes)
        return
    z=kit_sound(notes,sec,N)+crash
    return z+.105*e.room(z)

@lru_cache(None)
def chord(root,side,mute):
    # Two detuned takes, pick transients and shared amp distortion per power chord.
    rate=sr*2
    rng=np.random.default_rng(root*10+side+3*mute)
    t=np.arange(int(rate*(.56 if mute else 2.35)))/rate
    x=0*t
    for j,interval in enumerate([0,7,12]):
        f=440*2**((root+interval-69+(side-.5)*.102)/12)
        u=np.maximum(0,t-j*.006)
        ph=2*np.pi*f*(u+.00048*(1-np.exp(-95*u))+.00011*np.sin(30*u))
        s=np.zeros_like(t)
        for h in range(1,15):
            s+=np.sin(ph*h*(1+.000013*h*h))*np.sin(h*.66)*np.cos(.26*h)*np.exp(-u*(.67+h*.55))/h
        x+=s*(1-j*.19)*np.minimum(1,u*1100)
    x+=rng.normal(0,.106,len(t))*np.exp(-90*t)
    x=np.tanh(x*5.4*np.exp(-t*(16 if mute else .26)))
    f=np.fft.rfftfreq(len(t),1/rate)
    cab=(1-np.exp(-(f/105)**2))*(.69+.49*np.exp(-((f-1550)/850)**2))/(1+(f/4100)**6)
    x=np.fft.irfft(np.fft.rfft(x)*cab,len(t))[::2]
    return x/np.sqrt(np.mean(x[:3000]**2))

def electric_bass(reprise=False, events=None):
    y=blank()
    for i,k in enumerate(bars):
        if i<(4 if reprise else 8) or 36<=i<40:continue
        root=roots[k]-12
        gain=np.interp(i,[8,14,20,28,35,40,42,46,58],[.55,.76,.82,.93,1,.32,.64,1,1.06])
        if i<8:
            gain=.69+.052*(i-4)
            riff=[(0,0,3.96)]
        elif i==65:riff=[(0,0,4.55)]
        elif i<12 or 40<=i<42:riff=[(0,0,1.88),(2,0,1.79)]
        elif k==11:riff=[(0,0,1.38),(1.5,7,.45),(2,12,.51)]
        elif i<26:riff=[(0,0,1.44),(1.5,0,1.42),(3,7,.82)]
        elif i%2:riff=[(0,0,1.42),(1.5,12,.39),(2,0,1.32),(3.5,7,.38)]
        else:riff=[(0,0,.63),(.75,0,.66),(1.5,0,.94),(2.5,7,.36),(3,0,.88)]
        for j,interval,d in riff:
            if events is not None:
                events.append((4*i+j,root+interval,d,gain*(.134 if not interval else .096)))
                continue
            a=at(4*i+j)
            f=440*2**((root+interval-69)/12)
            t=np.arange(round(sr*d*beat))/sr
            ph=2*np.pi*f*(t+.00077*(1-np.exp(-85*t)))
            x=sum(v*np.sin(h*ph)*np.exp(-h*1.73*t) for h,v in enumerate([0,.86,.64,.39,.21,.12,.095,.042,.08,.055]))
            x=np.tanh(x*1.72)*.81+.49*np.sin(ph)*np.exp(-.73*t)
            x*=np.minimum(t/.005,1)*np.minimum((t[-1]-t)/.048,1)
            # Leave space for the kick attack. Preserve the rounded low note after it.
            x*=1-.43*np.exp(-t*24)
            y[a:a+len(t)]+=x[:,None]*gain*(.134 if not interval else .096)
    return y

def guitars(reprise=False, events=None):
    y=blank()
    for i,k in enumerate(bars):
        if i<8 or 36<=i<42:continue
        q=i*4
        root=roots[k]
        stop=2.65 if k==11 else 4
        if i<22:continue
        gain=np.interp(i,[22,26,30,35,42,46,54,58],[.013,.043,.062,.064,.022,.074,.061,.083])
        if i==65:riff=[(0,4.15)]
        elif i<26 or 42<=i<46:riff=[(0,.55),(1.5,.55),(3,.8)]
        elif i%4==0 or i in (46,54,58):riff=[(0,2.86),(3,.76)]
        elif i%2:riff=[(0,1.31),(1.5,1.36),(3,.39),(3.5,.4)]
        else:riff=[(0,.46),(.75,.46),(1.5,1.36),(3,.86)]
        if reprise and 46<=i<65:
            gain*=1.21 if i<54 else 1.36
            if i in (47,51,55,59,63):
                riff=[(0,.4),(.5,.41),(1,.39),(1.5,1.36),(3,.9)]
            if i in (54,58,62):riff=[(0,1.39),(1.5,1.39),(3,.94)]
        for j,d in riff:
            if j>=stop:continue
            if events is not None:
                key=root if root>=40 else root+12
                events.extend((q+j,key+n,min(d,stop-j),gain) for n in (0,7,12))
                continue
            for side in [0,1]:
                a=at(q+j)+side*365
                x=chord(root if root>=40 else root+12,side,d<.65)
                z=x[:int(sr*beat*min(d,stop-j))].copy()
                z[:100]*=np.linspace(0,1,100)
                z[-1000:]*=np.linspace(1,0,1000)
                y[a:a+len(z),side]+=z*gain
    return y+.113*e.room(y)

def mix():
    y=blank()
    for name,v in [('piano',1),('strings',.73),('kit',.99),('guitar',1.44),('bass',1)]:
        z=sf.read(cache/(name+'.wav'),dtype='float32')[0]
        if name=='bass':without=y.copy()
        y+=z*v
        print(name,[round(float(np.mean(z[at(i*4):at((i+4)*4)]**2)**.5),3) for i in [0,8,16,24,30,36,42,46,58]])
    y[-sr:]*=np.linspace(1,0,sr)[:,None]
    y=np.tanh(y*1.29)
    gain=.875/abs(y).max()
    y*=gain
    parts=[]
    for mixdown in [np.tanh(without*1.29)*gain,y]:
        clip=mixdown[at(58*4)-500:at(64*4)-500].copy()
        clip[:160]*=np.linspace(0,1,160)[:,None]
        clip[-4800:]*=np.linspace(1,0,4800)[:,None]
        parts.extend([clip,np.zeros((int(.51*sr),2),'f')])
    subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(sr),'-ac','2','-i','-','-metadata','comment='+e.credit,'-b:a','256k',str(dest/'Bass_AB.mp3')],input=np.concatenate(parts).astype('<f4').tobytes(),check=True)
    sf.write(dest/'Wolf_D9_live.wav',y,sr,subtype='PCM_24')
    subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(dest/'Wolf_D9_live.wav'),'-metadata','title=Wolf D9 - Battle Study 1','-metadata','comment='+e.credit+' Synthesized bass, electric guitar and drum layers.','-b:a','256k',str(dest/'Wolf_D9_live.mp3')],check=True)
    print('seconds',N/sr)
if __name__=='__main__':
    if 'mix' not in sys.argv:
        for name,fn in [('piano',piano),('kit',rhythm),('strings',strings),('guitar',guitars)]:
            print(name,flush=True)
            z=fn()
            sf.write(cache/(name+'.wav'),z,sr,subtype='FLOAT')
    sf.write(cache/'bass.wav',electric_bass(),sr,subtype='FLOAT')
    mix()
