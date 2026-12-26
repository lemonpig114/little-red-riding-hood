"""Wolf alone, three short piano studies. py tools/dawn_music_wolf_battle.py"""
import subprocess
import numpy as np
import soundfile as sf
from dawn_music_phrases import sample,sr,out
from dawn_music_kit import kit_sound

dest=out/'wolf_battle'
dest.mkdir(exist_ok=True)
credit='Salamander Grand Piano by Alexander Holm (CC BY 3.0 https://creativecommons.org/licenses/by/3.0/), via Tone.js, filtered and retuned. Percussion VSCO 2 CE (CC0) and synthesis.'
# Eighth-note lengths. A negative pitch marks an accented attack; zero is a rest.
call=(-71,2,72,1,-71,2,67,1,-64,2)
reply=(-67,3,66,1,64,2,62,1,64,1)
turn=(-69,2,71,1,-69,2,66,1,-63,2)
D=[call,reply,call,turn,
   call,(-76,3,74,1,72,2,71,1,69,1),(-67,2,69,1,-71,2,66,1,-67,2),(-66,3,63,2,0,1,66,1,69,1),
   call,reply,(-74,2,76,1,-74,2,71,1,-67,2),(-69,3,66,1,63,2,66,1,69,1),
   call,(-76,3,78,1,-79,2,78,1,76,1),(-75,2,71,1,-72,2,69,1,-66,1,63,1),(-64,8)]
# E: two clipped blows and a delayed leap. Leave a hole just before the reprise.
bite=(-64,1,0,1,-64,1,67,1,-71,3,70,1)
snap=(-71,1,67,1,64,1,0,1,-67,2,66,1,64,1)
rise=(-76,1,0,1,-76,1,79,1,-83,3,82,1)
E=[bite,snap,bite,(-72,2,71,1,69,1,-66,2,63,1,0,1),
   bite,(-76,2,74,1,72,1,-71,2,67,1,64,1),
   (-69,1,0,1,-69,1,72,1,-76,2,72,1,69,1),(-71,2,-75,2,-78,1,0,3),
   rise,(-83,1,79,1,76,1,0,1,-79,2,78,1,76,1),rise,
   (-84,2,83,1,81,1,-78,2,75,1,71,1),
   (-76,1,0,1,-76,1,79,1,-83,2,81,1,79,1),
   (-81,2,79,1,76,1,-72,2,71,1,69,1),
   (-71,1,0,1,-71,1,75,1,-78,1,79,1,78,1,75,1),(-76,8)]
# F: paired calls in six, with three evenly spaced accents across the turnaround.
run=(-76,2,71,1,-72,1,71,1,67,1)
answer=(-69,2,67,1,-66,2,71,1)
chase=[run,answer,run,(-69,2,72,1,-71,3),
       (-79,2,76,1,-78,1,76,1,71,1),(-72,2,71,1,-69,2,67,1),
       (-66,2,-69,2,-72,2),(-71,3,0,1,71,1,75,1)]
F=chase+chase[:3]+[(-69,2,72,1,-75,2,78,1),
       (-79,2,76,1,-83,1,81,1,79,1),(-81,2,79,1,-78,2,76,1),
       (-75,2,-71,2,-78,2),(-76,6)]
# Root and upper chord tones for the left hand.
em=(40,55,59); c=(36,55,60); b=(35,54,63); am=(33,52,60)
g=(43,59,62); d=(38,54,57); f=(42,57,60); a=(45,60,64)
data={
'D':(D,[em,c,em,b,em,c,am,b,em,c,g,b,em,c,b,em],8,60/268),
'E':(E,[em,em,c,b,em,c,am,b,em,c,em,b,c,am,b,em],8,60/300),
'F':(F,[em,d,c,b,em,am,f,b,em,d,c,b,em,am,b,em],6,60/324)}
def render(tag):
    lines,chords,m,unit=data[tag]
    clock=np.cumsum([.19]+[unit*(1.08 if i==15 else 1.035 if i==7 else 1) for i in range(16) for _ in range(m)])
    sec=lambda n:np.interp(n,np.arange(len(clock)),clock)
    N=int((clock[-1]+1.6)*sr)
    lead=np.zeros((N,2),'f')
    left=np.zeros_like(lead)
    drums=[]
    rng=np.random.default_rng(651)
    def play(x,t,k,length,v,delay=0):
        start=round((sec(t)+delay+rng.normal(0,.003))*sr)
        dur=sec(t+length)-sec(t)
        raw=sample(k,True)[:min(N-start,int((dur+1.2)*sr))]
        tm=np.arange(len(raw))/sr
        env=np.minimum(1,tm/.002)*np.exp(-np.maximum(0,tm-dur)*(17 if length<1 else 8))
        env[-160:]*=np.linspace(1,0,160)
        pan=np.clip((k-60)*.006,-.18,.18)
        x[start:start+len(raw)]+=raw*(v*env[:,None])*np.sqrt([1-pan,1+pan])
    for i,(line,(bass,lo,hi)) in enumerate(zip(lines,chords,strict=True)):
        start=i*m
        q=0
        power=[.86,.93,1.07,1.14][i//4]
        for k,n in zip(line[::2],line[1::2]):
            if k:
                accent=k<0
                short=tag=='E' and n==1 and (q in [0,2] or i==7)
                dur=n*(.49 if short else .88 if n==1 else .96)
                v=(.39 if accent else .235 if n==1 else .276)*power
                if tag=='E' and i>=8:
                    play(lead,start+q,abs(k)-12,dur,v)
                    play(left,start+q,abs(k),dur,v*(.61 if accent else .37),.006)
                else:
                    play(lead,start+q,abs(k),dur,v)
                if tag!='E' and i>=8 and accent and abs(k)>=69:
                    play(left,start+q,abs(k)-12,dur*.91,.145*power,.007)
            q+=n
        assert q==m
        if i==15:
            for j,k in enumerate([bass,bass+12,lo,hi]):
                play(left,start,k,m-.2,.24 if j<2 else .155,.012*j)
            drums.append((start,35,0,.51))
            continue
        beats={'D':[0,3,6],'E':[0,2,4,7],'F':[0,3]}[tag]
        if tag=='F' and i in [6,14]:beats=[0,2,4]
        if tag=='E' and i==7:beats=[0,2,4]
        for j,t in enumerate(beats):
            if t==7 and i<4:continue
            if not j or tag=='E' and t in [2,7]:
                play(left,start+t,bass,1.48 if not j else .64,(.28 if not j else .17)*power)
                if tag=='E' and not j and bass>=35:
                    play(left,start+t,bass-12,2.45,.193*power)
                if i>=4 or tag=='E':play(left,start+t,bass+12,.72,.162*power)
            else:
                for k in (lo,hi):
                    play(left,start+t,k,.88 if tag=='E' else 1.18,.161*power,.009)
            if tag=='E' and t in [0,4,7]:
                drums.append((start+t,35,0,(.42 if not t else .30)*power))
        if i>=4 and not (tag=='E' and i==7):
            for t in {'D':[1.5,4.5],'E':[3,6],'F':[2,5]}[tag]:
                play(left,start+t,bass+12,.61,.125*power)
        if tag=='E':
            for t in ([4] if i<8 else [2,6]):
                drums.append((start+t,38,0,.173*power))
            if i>=8:
                drums.append((start+3,35,0,.24*power))
            for t in range(5 if i==7 else 8):
                drums.append((start+t,42,0,(.067 if t%2==0 else .042)*power))
            if i in [3,11,14]:
                for j in range(3):
                    drums.append((start+6.5+j*.5,45,0,.123+j*.047))
    def room(x):
        wet=x.copy()
        for ms in (31,49,72,91,128,163,205,249,303,370):
            n=round(ms*sr/1000)
            wet[n:]+=x[:-n,::-1]*(.088*np.exp(-ms/196))
        wet[-sr:]*=np.linspace(1,0,sr)[:,None]
        return wet
    piano=room(lead+left)
    yield tag,piano
    if tag=='E':
        yield 'E_melody',room(lead)
        yield 'E_kit',piano+kit_sound(drums,sec,N)*.62

def save(tag,x):
    print(tag,round(len(x)/sr,2),round(float(abs(x).max()),3),round(float(np.mean(x*x)**.5),3),flush=True)
    sf.write(dest/(tag+'.wav'),x,sr,subtype='PCM_24')
    subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(dest/(tag+'.wav')),
        '-metadata','comment='+credit,'-metadata','title=Wolf battle - '+tag,'-b:a','256k',str(dest/(tag+'.mp3'))],check=True)

if __name__=='__main__':
    tracks={}
    for tag in data:
        for name,x in render(tag):
            x*=min(.85/abs(x).max(),.095/np.mean(x*x)**.5)
            tracks[name]=x
            save(name,x)
    save('DEF',np.concatenate([tracks[k] for k in 'DEF']))
