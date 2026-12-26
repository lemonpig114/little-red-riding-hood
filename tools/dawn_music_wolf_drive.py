"""py tools/dawn_music_wolf_drive.py. Reuse the wolf piano themes without rewriting the originals."""
import numpy as np
from functools import lru_cache
import dawn_music_wolf_battle as w
from dawn_music_kit import kit_sound
from dawn_music_phrases import sr,sample

class Session:
    def __init__(self,bpm,bars,swing=0):
        self.unit=15/bpm
        self.swing=swing
        self.n=round((self.time(bars*16)+1.65)*sr)
        self.x=np.zeros((self.n,2),'f')
        self.hits=[]
        self.rng=np.random.default_rng(912)
    def time(self,q):
        return .21+self.unit*(q+self.swing*(q%2==1))
    def note(self,q,k,d,v,kind='p',pan=0):
        start=round((self.time(q)+self.rng.normal(0,.002))*sr)
        dur=d*self.unit
        size=min(self.n-start,round((dur+(.85 if kind=='p' else .12))*sr))
        t=np.arange(size)/sr
        if kind=='p':
            a=sample(k,True)[:size]
            env=np.minimum(1,t/.003)*np.exp(-np.maximum(0,t-dur)*(28 if d<1 else 10))
            pan+=np.clip((k-60)*.004,-.12,.12)
        else:
            a=pluck(k,kind)[:size,None]
            env=np.minimum(1,t/.0017)*np.exp(-np.maximum(0,t-dur)*63)
        env[-90:]*=np.linspace(1,0,90)
        self.x[start:start+size]+=a*(v*env[:,None])*np.sqrt([1-pan,1+pan])
    def hit(self,q,k,v):
        self.hits.append((q,k,0,v))
    def finish(self):
        y=self.x.copy()
        for ms in (27,43,69,94,124,156,217,283,341):
            n=round(ms*.001*sr)
            y[n:]+=self.x[:-n,::-1]*.086*np.exp(-ms/198)
        if self.hits:y+=kit_sound(self.hits,self.time,self.n)
        y[-sr:]*=np.linspace(1,0,sr)[:,None]
        y=.91*np.tanh(y*(.119/np.mean(y*y)**.5))
        return y

@lru_cache(None)
def pluck(k,kind):
    t=np.arange(2*sr)/sr
    f=440*2**((k-69)/12)
    if kind=='bass':
        phase=2*np.pi*f*(t+.00092*(1-np.exp(-132*t)))
        x=sum(a*np.sin(h*phase)*np.exp(-h*2.65*t) for h,a in enumerate([0,1,.66,.24,.17,.11,.05,.08]))
        x+=.19*np.sin(phase*14)*np.exp(-75*t)
        return np.tanh(1.48*x)*1.36
    # Moving band of upper harmonics on a muted, plucked keyboard.
    phase=2*np.pi*f*t
    center=680+1640*np.exp(-t*19)
    x=sum((.42/h+np.exp(-((h*f-center)/510)**2)*.52)*np.sin(phase*h) for h in range(1,13))
    return np.tanh(x*1.5)*np.exp(-t*6.5)

def drive(heavy=False,melody=None,solo=False):
    s=Session(134,20)
    lead=Session(134,20) if melody is not None else s
    # Repeat the first two bars twice, then run underneath the same two bars.
    order=[0,1,0,1]+list(range(16))
    patterns={43:[31,38,43,47,50,47,43,38],40:[40,47,52,55,59,55,52,47],36:[36,43,48,52,55,52,48,43],
              35:[35,42,47,51,57,51,47,42],33:[33,40,45,48,52,48,45,40]}
    for i,index in enumerate(order):
        t=i*16
        bass,lo,hi=w.data['D'][1][index]
        line=w.D[index]
        if i in (12,13):line=w.D[i-12]
        level=[.88,.97,1.03,1.09,1.14][i//4]
        if melody is not None:
            # Preserve every timing offset of the original backing.
            for pitch in line[::2]:
                if pitch:s.rng.normal(0,.002)
                if pitch<0 and i>=12:s.rng.normal(0,.002)
            line=melody[i]
            assert len(line)%2==0 and sum(line[1::2])==8,(i,line)
        q=0
        for k,n in zip(line[::2],line[1::2]):
            if k:
                lead.note(t+q,abs(k),1.85*n,(.39 if k<0 else .26)*level)
                if i>=12 and k<0 and not solo:lead.note(t+q,abs(k)+12,n*1.57,.145*level,pan=.12)
            q+=2*n
        if solo:continue
        if i==19:
            for k in [28,40,47,52,55,59]:s.note(t,k,14,.16)
            continue
        if i<4:
            s.note(t,bass,4,.25)
            for p in [6,12]:
                for k in [lo,hi]:s.note(t+p,k,1.73,.132)
            continue
        pattern=patterns[bass]
        for j in range(16):
            if i==11 and j>=10:continue
            if i==18 and j>=12:continue
            k=pattern[j%8]
            if j>=8 and i>=8:k=pattern[[0,2,1,3,2,4,3,1][j-8]]
            accent=j in (0,6,12)
            if heavy and i>=12:
                # Alternate the pedal and chord tones under the high-octave return.
                k=[bass,bass+12,pattern[1],lo,bass+12,hi,bass,lo,
                   pattern[1],hi,bass+12,lo,bass,hi,lo,pattern[1]][j]
            s.note(t+j,k,.72,(.194 if accent else .111 if j%2==0 else .087)*level*(1.44 if heavy else 1),pan=-.16)
            if accent:
                s.note(t+j,bass-12,2.65 if heavy else 1.96,(.325 if heavy else .203)*level)
                if heavy:
                    s.note(t+j,bass-5,1.12,.149*level)
                    if i>=12:s.note(t+j,hi+12,1.24,.096*level,pan=.2)
                if i>=8:s.note(t+j,bass+12,1.16,.152)
            if i>=12 and j in (2,5,9,13,15):
                s.note(t+j,hi,.63,.092,pan=.21)
        if i in (11,18):
            for p in ([10] if i==11 else [12,14]):
                for k in [bass-12,bass,lo,hi]:s.note(t+p,k,.94,.18)
    if lead is not s:s.x+=lead.x
    return s.finish()

def funk():
    s=Session(116,16,.085)
    for i,line in enumerate(w.E):
        t=i*16
        root=w.data['E'][1][i][0]
        chord={40:(55,62,66),36:(52,59,62),35:(51,57,60),33:(48,55,59)}[root]
        limit=10 if i==7 else 16
        q=0
        for k,n in zip(line[::2],line[1::2]):
            if k:
                key=abs(k)-(12 if i>=8 else 0)
                dur=1.13 if n==1 else n*1.54
                s.note(t+q,key,dur,.31 if k<0 else .211)
                s.note(t+q,key,dur,.16,'clav',.13)
                if i>=8 and k<0:s.note(t+q,key+12,dur,.112)
            q+=n*2
        if i==15:
            s.hit(t,35,.41)
            s.note(t,28,7,.41,'bass')
            for k in [40,47,55,59]:s.note(t,k,9,.142)
            break
        riff=[(0,0,2.3),(3,12,.52),(6,7,1),(7,10,.63),(9,12,1.3),(12,0,1),(14,7,.65)]
        if i%2:riff=[(0,0,2.7),(5,7,.67),(6,12,1.45),(10,0,1.5),(13,12,.7),(15,0,.65)]
        for j,k,d in riff:
            if j>=limit:continue
            pitch=root+k if j!=15 else w.data['E'][1][i+1][0]-1
            if k==10 and root==36:pitch+=1
            s.note(t+j,pitch,d,.399 if not k else .32,'bass')
        for j in ([3,7,10,15] if i%2==0 else [2,5,9,14]):
            if j>=limit:continue
            for k in chord:s.note(t+j,k,.44,.112,'clav',-.3)
        for j in range(limit):
            if i>=8 or j%2==0:s.hit(t+j,42,.055 if j%4==2 else .031 if j%2==0 else .016)
        for j in ([0,6,9,14] if i%2==0 else [0,3,6,10]):
            if j<limit:s.hit(t+j,35,.31 if j==0 else .237)
        for j in [4,12,7,15]:
            if j<limit:s.hit(t+j,38,.182 if j%4==0 else .037)
        if i in (3,11,14):
            for j in [13,14,15]:s.hit(t+j,45,.082+(j-13)*.039)
        if i==7:s.hit(t+8,45,.21)
    return s.finish()

if __name__=='__main__':
    w.save('D3',drive(True))
    d=drive()
    w.save('D2',d)
    e=funk()
    w.save('E2_Funk',e)
    w.save('D2_E2',np.concatenate([d,e]))
