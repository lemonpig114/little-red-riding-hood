"""First meeting. py tools/dawn_music_bassoon.py then py tools/dawn_music_wolf_meeting.py"""
import numpy as np
import soundfile as sf
import re,subprocess
from functools import cache
from dawn_music_bassoon import folder
from dawn_music_wolf_ninth import ninth
import dawn_music_full as e
from pathlib import Path

dest=e.out/'wolf_meeting'
dest.mkdir(exist_ok=True)
sr=e.sr
beat=60/108
e.beats=.32+beat*np.arange(160)
e.N=N=round((.32+beat*130+2.1)*sr)
def at(q):return round((.32+q*beat)*sr)
def blank():return np.zeros((N,2),'f')
bank={'stac':{},'sus':{}}
for path in folder.rglob('*.wav'):
    name,sharp,octave=re.search(r'_([A-G])(#?)([0-9])_',path.name).groups()
    key=12*(2+int(octave))+'C D EF G A B'.index(name)+bool(sharp)
    bank[path.parent.name][key]=path
@cache
def source(k,short):
    samples=bank['stac' if short else 'sus']
    base=min(samples,key=lambda n:abs(k-n))
    x,r=sf.read(samples[base],always_2d=True)
    x=x.mean(1)
    start=max(0,np.argmax(abs(x)>.083*max(abs(x)))-int(.017*r))
    x=x[start:]
    z=np.interp(np.arange(0,len(x)-1,r/sr*2**((k-base)/12)),np.arange(len(x)),x)
    return z/np.sqrt(np.mean(z[:int(.24*sr)]**2))
wind=blank()
bassoon_notes=[]
def reed(q,k,d,v):
    bassoon_notes.append((q,k,d,v))
    short=d<=.56
    start=at(q)-int(sr*(.026 if short else .061))
    x=source(k,short)[:round((d*beat+.14)*sr)]
    t=np.arange(len(x))/sr
    env=np.minimum(1,t/(.009 if short else .076))*np.cos(np.clip((t-d*beat)/.13,0,1)*np.pi/2)**2
    env[-240:]*=np.linspace(1,0,240)
    wind[start:start+len(x)]+=(x*env*v)[:,None]*[1.07,.91]
e.parts={n:[] for n in ('Piano L','Piano R','Pizzicato','Cellos','Flute','Harp')}
def note(n,q,k,d,v):e.parts[n].append((q,k,d,v))
def phrase(n,q,events,v):
    for t,k,d in events:note(n,q+t,k,d,v*(.78 if d<.46 else 1))
# Three groups of four beats drift underneath four meadow bars.
for j,k in enumerate([45,50,43]):
    note('Pizzicato',24+4*j,k,.73,.073+.03*j)
    note('Pizzicato',26+4*j,k+12,.54,.06)
reed(30,59,.34,.072)
reed(31,60,.29,.074)
reed(31.5,59,.72,.091)
reed(34.5,55,.28,.095)
reed(35,54,.35,.096)
note('Piano L',34.02,55,.63,.072)
note('Piano L',34.04,59,.63,.062)
note('Harp',35.02,59,1.64,.047)
note('Harp',35.53,62,1.16,.034)
em=(40,55,59); c=(36,55,60); am=(45,57,60); b=(35,54,63)
g=(43,55,59); d=(38,54,57)
road=[em,c,em,c,g,d,am,b,em,c,am,b,em,c,g,d]
for i,(bass,lo,hi) in enumerate(road):
    q=36+4*i
    note('Piano L',q,bass,1.32,.148)
    note('Pizzicato',q,bass+12,.68,.142)
    if i!=11:note('Pizzicato',q+2,bass+19,.48,.099)
    if i in (1,5,9,13):note('Pizzicato',q+3.55,bass+12,.39,.064)
    for off in ([1] if i in (3,7,11,15) else [1.02,3.02]):
        for n,p in enumerate((lo,hi)):
            note('Piano L',q+off+n*.024,p,.46,.084 if off<2 else .066)
    if i%2==1 and i!=11:
        for j,p in enumerate((lo+12,hi+12)):
            note('Harp',q+1.52+j*.47,p,1.16,.043)
# D9 opens with the original upward flick; leave space for a polite pause.
def hello(q,v):
    for dt,k,dur,gain in [(0,59,.55,1),(1,60,.26,.76),(1.5,59,.25,.85),
                          (2,55,.28,.8),(2.5,52,.30,.76),(3,55,.32,.88),(3.53,57,.32,.74)]:
        reed(q+dt,k,dur,gain*v)
def reply(q,v):
    for dt,k,dur in [(0,55,.78),(1,52,.37),(1.5,48,.69),(2.5,47,.34),(3,48,.69)]:
        reed(q+dt,k,dur,v)
hello(36,.158)
reply(40,.128)
hello(44,.15)
reed(48,60,.82,.14)
reed(49,59,.32,.12)
reed(49.5,55,.41,.116)
phrase('Flute',48,[(2.02,67,.44),(2.5,69,.39),(3,71,.75)],.134)
# Little Red hears a conversation, the lower voice keeps a different answer.
phrase('Flute',52,[(0,71,.78),(1,76,1.34),(2.5,76,.32),(3,79,1.61),
                  (4.68,78,.52),(5.5,74,.39),(6,69,1.22)],.173)
for dt,k,dur in [(1.5,50,.37),(2,54,.33),(3,57,.69),(4,60,.41),(4.5,59,.41),(5,57,.94)]:
    reed(56+dt,k,dur,.116)
phrase('Piano R',60,[(2,69,.4),(2.5,71,.42),(3,72,.89),(4,71,1.1),(5.5,66,.4),(6,63,.83)],.157)
phrase('Cellos',63,[(0,45,.85),(1,47,2.7)],.103)
reed(67,51,.43,.102)
hello(68,.146)
reply(72,.129)
# D9's descent under a carefree flute; leave the last beat hanging.
for i in [10,11]:
    q=68+4*(i-8)
    for k,n in zip(ninth()[i][::2],ninth()[i][1::2]):
        if k:note('Cellos',q,abs(k)-12,n*.49,.114 if k<0 else .084)
        q+=n*.5
phrase('Flute',74,[(0,71,.39),(.5,72,.41),(1,76,1.33),(2.5,72,.39),(3,69,1.21),
                   (5,66,.83),(6,63,1.17)],.146)
hello(84,.15)
reply(88,.117)
for dt,k,dur in [(0,55,.36),(.5,57,.32),(1,59,.85),(2.5,62,.39),(3,59,.7),
                 (4,57,.55),(5,54,.45),(6,50,1.1)]:
    reed(92+dt,k,dur,.14-.006*dt)
phrase('Piano R',92,[(1.5,71,.39),(2,74,1.08),(3.5,71,.38),(4,69,1.3),(6,66,1.37)],.141)
# Meadow returns at bar 11. Cello walks in four for three more measures.
for i,k in enumerate([48,43,45]):
    note('Pizzicato',100+4*i,k,.65,.144-.031*i)
    note('Pizzicato',102+4*i,k+7,.53,.087-.02*i)
phrase('Cellos',100,[(0,55,.85),(1,52,.42),(1.5,48,.87),(2.5,47,.4),(3,48,.82)],.078)
reed(104,55,.52,.074)
reed(105.5,50,.38,.056)
note('Piano L',124,43,4.4,.15)
note('Piano L',124.06,55,4.1,.084)
note('Piano L',124.09,59,4.1,.069)
phrase('Piano R',124,[(0,71,.81),(1,76,1.28),(2.5,76,.39),(3,79,2.39)],.188)
note('Harp',127,67,2.14,.064)
def render(harp=True):
    meadow=blank()
    folder=Path(__file__).resolve().parents[1]/'godot_project/opening/morning'
    for name,end in [('pulse',36),('melody',30),('harp',36),('pizz',28),('flute',30),('strings',35)]:
        if not harp and name=='harp':continue
        x,r=sf.read(folder/(name+'.wav'),dtype='float32')
        assert r==sr
        length=at(end)
        meadow[:length]+=x[:length]*np.interp(np.arange(length),[0,at(end-6),length-1],[1,1,0])[:,None]
        start=at(100)-at(30)
        n=at(54)
        meadow[start:start+n]+=x[:n]*np.interp(np.arange(n),[0,at(27),at(30),at(32),at(52),n-1],[0,0,.78,1,1,0])[:,None]
    base=blank()
    for name in e.parts:
        if not harp and name=='Harp':continue
        dry=e.voice(name)
        base+=dry
    for key,x in [('meadow',meadow),('base',base),('wind',wind)]:
        print(key,round(float(np.mean(x*x)**.5),4))
    return meadow,base+.29*e.room(base),wind+.31*e.room(wind)
if __name__=='__main__':
    m,b,v=render()
    x=m*.76+b*.54+v*.54
    x[:at(0)]*=np.linspace(0,1,at(0))[:,None]
    x[-sr:]*=np.linspace(1,0,sr)[:,None]
    y=.9*np.tanh(x*(.119/np.mean(x*x)**.5))
    print('peak',abs(y).max(),'seconds',N/sr,'rms', [round(float(np.mean(y[at(q):at(q+8)]**2)**.5),3) for q in range(0,125,8)])
    sf.write(dest/'First_meeting.wav',y,sr,subtype='PCM_24')
    subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(dest/'First_meeting.wav'),'-metadata','title=A Very Polite Wolf','-metadata','comment='+e.credit,'-b:a','256k',str(dest/'First_meeting.mp3')],check=True)
