"""py tools/dawn_music_samples.py then py tools/dawn_music_full.py"""
from pathlib import Path
from functools import lru_cache
import re, subprocess, sys
import soundfile as sf
import numpy as np
import mido
from dawn_music_samples import root
from dawn_music_phrases import sample, sr, out
from dawn_music_score import parts, reprise

sixth='--v6' in sys.argv
fifth='--v5' in sys.argv or sixth
fourth='--v4' in sys.argv or fifth
piano='--piano' in sys.argv or fourth
third='--v3' in sys.argv or '--alt' in sys.argv or piano
revision='--v2' in sys.argv or third
if revision:
    original={name:events.copy() for name,events in parts.items()}
    reprise()
variant='_v4' if fourth else '_v3p' if piano else '_v3b' if '--alt' in sys.argv else '_v3a' if third else '_v2' if revision else ''
if fifth:variant='_v5'
if sixth:variant='_v6'
dest=out/('full'+variant)
dest.mkdir(exist_ok=True)
cache=root.parent/('render'+variant)
cache.mkdir(exist_ok=True)
# GM program, pan, direct gain, room send, VSCO subfolder
settings={
'Piano L':(0,-.09,1,.26,''),'Piano R':(0,.08,1,.28,''),
'Harp':(46,-.34,.94,.44,'Harp'),'Cellos':(48,.30,1.04,.36,'susvib'),
'Pizzicato':(45,.29,.92,.36,'pizzT'),'Violas':(41,.11,.90,.39,'spic'),
'Inner strings':(48,-.08,.89,.38,'susVib'),'Violins':(48,-.31,1.08,.40,'susVib'),
'Flute':(73,-.15,.97,.42,'susNV'),'Clarinet':(71,.16,1,.39,'susLong'),
'Horn':(60,-.14,.95,.48,'sus'),'Bass drum':(0,.03,1,.40,'bass'),
'Timpani':(47,.10,.94,.40,'Timpani'),'Cymbal':(0,.26,.74,.50,'susp')}
groups={'01_piano':['Piano L','Piano R'],'02_harp':['Harp'],'03_woodwinds':['Flute','Clarinet'],
'04_strings':['Cellos','Inner strings','Violins'],'05_short_strings':['Pizzicato','Violas'],
'06_horn':['Horn'],'07_percussion':['Bass drum','Cymbal','Timpani']}
if third:
    from dawn_music_refrain import arrange,reed
    arrange('--alt' in sys.argv)
    if piano:
        from dawn_music_refrain import keyboard
        keyboard()
        if fourth:
            from dawn_music_refrain import concert
            concert()
            if fifth:
                from dawn_music_refrain import three_accents
                fourth_notes={name:events.copy() for name,events in parts.items()}
                three_accents()
                if sixth:
                    from dawn_music_refrain import two_accents
                    fifth_notes={name:events.copy() for name,events in parts.items()}
                    two_accents()
    else:
        settings['Accordion']=(21,.03,1,.32,'reed')
        groups['08_accordion']=['Accordion']
if sixth:
    from dawn_music_kit import kit_score,kit_sound
    kit_score(parts)
    settings['Drum kit']=(0,.02,1,.21,'kit')
    groups['08_kit']=['Drum kit']
bank={}
for p in sorted(root.rglob('*.wav')):
    family=p.parent.name
    if family in ('drum1','tenor_lower'):continue
    if family=='susp':key=49 if 'roll' in p.name else 51
    elif family=='bass':key=36
    elif family=='Timpani':key=50.45
    else:
        n,sharp,octave=re.search(r'_([A-G])(#?)([0-9])_',p.name).groups()
        key=12*(int(octave)+(1 if family=='Harp' else 2))+'C D EF G A B'.index(n)+bool(sharp)
    bank.setdefault(family,{})[key]=p

# Tempo changes at phrase turns. The opening keeps the demo tempo.
def bpm(i):
    if fourth and 40<=i<44:return (91,93,93,86)[i-40]
    if third:
        if 40<=i<44:return (92,96,102,108)[i-40]
        if 44<=i<60:return 98 if i<52 else 102 if i<58 else 96 if i==58 else 88
        if i>=60:i-=8
    return {19:86,26:86,27:82,34:85,35:80,42:92,43:92,50:88,51:84,58:86,59:84,
            60:84,61:80,62:74,63:67}.get(i,90 if 36<=i<44 else 88)
beats=np.cumsum([.32]+[60/bpm(i//3) for i in range(240)])
def sec(q):
    i=int(q)
    return beats[i]+(q-i)*(beats[i+1]-beats[i])
N=int((sec(218 if third else 194)+3.4)*sr)
print('duration',N/sr,[(b,round(sec(3*b),2)) for b in [4,12,20,28,36,44,52,60,63]],flush=True)

@lru_cache(None)
def source(family,k):
    if family=='reed':return reed(k,sr)
    if not family:return sample(k).astype('f')
    notes=bank[family]
    base=min(notes,key=lambda n:abs(n-k))
    x,rate=sf.read(notes[base],always_2d=True,dtype='float32')
    x=x[:int(11*rate)]
    x-=x.mean(axis=0)
    f=2**((k-base)/12)
    idx=np.arange(0,min(len(x)-1,rate*10*f),rate*f/sr)
    x=np.column_stack([np.interp(idx,np.arange(len(y)),y) for y in x.T]).astype('f')
    if x.shape[1]==1:x=np.repeat(x,2,axis=1)
    if family in ('susLong','susNV','susvib','susVib','sus'):
        # Skip noisy key and bow attacks when binding consecutive notes.
        x=x[int(sr*(.82 if family=='susVib' else .38)):]
    elif family!='susp' or k!=49:
        peak=abs(x).max(axis=1)
        onset=np.argmax(peak>peak.max()*(.24 if family=='susVib' else .07))
        x=x[max(0,onset-160):]
    block=x[:len(x)//800*800].reshape(-1,1600)
    env=np.sqrt(np.mean(block**2,axis=1))
    norm=max(env[:70].max()*.62,env.max()*.36) if family!='susp' else env.max()*.7
    if family in ['sus','susVib','susvib','susLong','susNV']:
        # Long bows and breaths grow slowly in the original recordings.
        curve=np.interp(np.arange(len(x)),np.arange(len(env))*800+400,env)
        norm=np.maximum(curve,env.max()*.16)[:,None]
    return x/norm

def voice(name):
    _,pan,gain,send,family=settings[name]
    spread=np.sqrt([1-pan,1+pan])
    rng=np.random.default_rng(300+list(settings).index(name))
    if family=='kit':
        return kit_sound(parts[name],sec,N)
    # Match the original microtiming for all unchanged notes.
    timing={}
    if revision and name in original:
        timing={event:(rng.normal(0,.007),rng.uniform(.97,1.03)) for event in original[name]}
    if fifth:
        for event in fourth_notes[name]:
            timing.setdefault(event,(rng.normal(0,.007),rng.uniform(.97,1.03)))
    if sixth:
        for event in fifth_notes[name]:
            timing.setdefault(event,(rng.normal(0,.007),rng.uniform(.97,1.03)))
    track=np.zeros((N,2),'f')
    sustained=family in ['sus','susVib','susvib','susLong','susNV']
    for q,k,d,v in parts[name]:
        dur=sec(q+d)-sec(q)
        pitch=k+12 if name=='Timpani' else k
        concert_key=fourth and not family and 126<=q<180
        x=sample(pitch,True) if concert_key else source(family,pitch)
        if sixth and name=='Cymbal' and 130<q<132:
            hit=source('susp',51)
            end=round(sec(132)*sr)
            size=round(dur*sr)
            sweep=hit[:size][::-1].copy()
            sweep*=np.linspace(0,1,size)[:,None]**1.3
            sweep[-320:]*=np.linspace(1,0,320)[:,None]
            track[end-size:end]+=sweep*spread*v*gain
            continue
        advance=.10 if family in ('susVib','susvib') else .045 if sustained else .006
        shift,velocity=timing.get((q,k,d,v),(rng.normal(0,.007),rng.uniform(.97,1.03)))
        start=int(sr*(sec(q)-advance+shift*(.38 if concert_key else 1)))
        tail=.35 if sustained else 1.7
        x=x[:min(N-start,int(sr*(dur+tail)))]
        t=np.arange(len(x))/sr
        if family=='reed':
            a=np.minimum(1,t/.038)*np.exp(-np.maximum(0,t-dur)*21)
            a*=.75+.25*np.sin(np.pi*np.minimum(1,t/dur))+.21*np.exp(-t*14)
        elif sustained:
            attack=min(dur*.55,.247 if family in ['susVib','susvib'] else .092)
            a=np.sin(np.minimum(1,t/attack)*np.pi/2)**2
            a*=.68+.34*np.sin(np.pi*np.minimum(1,t/(dur+.08)))
            a*=np.cos(np.clip((t-dur-.013)/min(.28,dur*.55),0,1)*np.pi/2)**2
            if family in ['susvib','susVib']:a*=.91+.09*np.sin(t*4+q)
            if family=='susVib' and (q<84 or q>=156):
                a*=np.clip(.46+t*.56,.46,.94)
            if name=='Clarinet' and q<48 and d<.8:a*=.8
            if name=='Cellos' and q<60:a*=.80
        else:
            a=np.exp(-np.maximum(0,t-dur)*(11 if d<.5 else 5))
        if concert_key:
            a*=np.minimum(1,t/.003)
            if k>=80:
                # Control the brief hammer transient while keeping the ringing note.
                a*=1-(.41 if k>=83 else .20)*np.exp(-t/.043)
        if sixth and 132<=q<180 and name in ('Bass drum','Timpani'):
            a*=np.exp(-np.maximum(0,t-.12)*3.5)
        if sixth and name=='Violins' and 164<=q<165:
            a=np.sin(np.minimum(1,t/.06)*np.pi/2)**2*np.exp(-np.maximum(0,t-dur)*24)
            start+=round(.065*sr)
        a[-160:]*=np.linspace(1,0,160)
        track[start:start+len(x)]+=x*(a*v*gain*velocity)[:,None]*spread
    return track

def room(x):
    size=262144
    length=2*sr
    t=np.arange(length)/sr
    rng=np.random.default_rng(617)
    y=np.zeros_like(x)
    for side in range(2):
        ir=rng.normal(size=length)*np.exp(-3.48*t)*np.clip((t-.019)*40,0,1)
        ir/=np.linalg.norm(ir)
        for tm,level in [(.018,.24),(.039,.18),(.063,.12)]:ir[int((tm+.003*side)*sr)]+=level
        h=np.fft.rfft(ir,size)/(1+np.square(np.fft.rfftfreq(size,1/sr)/6600))
        step=size-length
        for i in range(0,N,step):
            p=x[i:i+step,side]*.83+x[i:i+step,1-side]*.17
            y[i:i+size,side]+=np.fft.irfft(np.fft.rfft(p,size)*h,size)[:N-i]
    return y

def midi():
    score=mido.MidiFile(ticks_per_beat=480)
    tempo=score.add_track('Tempo')
    tempo.append(mido.MetaMessage('time_signature',numerator=3,denominator=4))
    for b in range(72 if third else 64):
        tempo.append(mido.MetaMessage('set_tempo',tempo=mido.bpm2tempo(bpm(b)),time=1440 if b else 0))
        if b in [0,4,12,20,28,36,44,52,60,68]:
            tempo.append(mido.MetaMessage('marker',text=f'Bar {b+1}'))
    ids=iter(i for i in range(16) if i!=9)
    for name,(prog,pan,*_) in settings.items():
        tr=score.add_track(name)
        ch=9 if name in ['Bass drum','Cymbal','Drum kit'] else next(ids)
        if ch!=9:tr.append(mido.Message('program_change',program=prog,channel=ch))
        tr.append(mido.Message('control_change',control=10,value=int(64+pan*64),channel=ch))
        events=[]
        next_on={}
        for q,k,d,v in sorted(parts[name],reverse=True):
            if name=='Timpani':k+=12
            start=round(q*480)
            stop=min(round((q+d)*480),next_on.get(k,10**8)-1)
            events.extend([(start,round(v*205),k),(stop,0,k)])
            next_on[k]=start
        prev=0
        for tick,vel,k in sorted(events):
            tr.append(mido.Message('note_on' if vel else 'note_off',note=k,velocity=vel,time=tick-prev,channel=ch))
            prev=tick
    score.save(dest/'Half_an_Hour.mid')

credit='Piano: Salamander Grand Piano by Alexander Holm (CC BY 3.0 https://creativecommons.org/licenses/by/3.0/) via Tone.js, filtered and retuned. Orchestra: Versilian Studios VSCO 2 CE (CC0).'
def mix(levels):
    total=np.zeros((N,2),'f')
    for g,level in zip(groups,levels):
        total+=sf.read(cache/(g+'.wav'),dtype='float32')[0]*level
    gain=.81/abs(total).max()
    print('gain',gain,'section rms',[round(float(np.mean(total[i:i+sr*12]**2)**.5),3) for i in range(0,N,sr*12)])
    for g,level in zip(groups,levels):
        x=sf.read(cache/(g+'.wav'),dtype='float32')[0]
        sf.write(cache/(g+'.flac'),x*level*gain,sr,subtype='PCM_24')
    subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(sr),'-ac','2','-i','-',
        '-metadata','comment='+credit,'-metadata','title=Half an Hour','-c:a','pcm_s24le',str(dest/'Half_an_Hour.wav'),
        '-metadata','comment='+credit,'-metadata','title=Half an Hour','-b:a','256k',str(dest/'Half_an_Hour.mp3')],input=(total*gain).astype('<f4').tobytes(),check=True)
if __name__=='__main__':
    midi()
    selected=set(sys.argv[1:])-{'--v2','--v3','--alt','--piano','--v4','--v5','--v6'}
    for g,names in groups.items():
        if selected and g not in selected:continue
        dry=np.zeros((N,2),'f')
        wet=np.zeros_like(dry)
        for name in names:
            track=voice(name)
            dry+=track
            wet+=track*settings[name][3]
        dry+=room(wet)
        dry[-sr:]*=np.linspace(1,0,sr)[:,None]
        print(g,round(float(abs(dry).max()),3),flush=True)
        sf.write(cache/(g+'.wav'),dry,sr,subtype='FLOAT')
    mix([1,1.03,1,.87,.91,1.10,.94,.94])
