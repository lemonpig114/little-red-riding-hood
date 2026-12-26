"""Act I, Morning Errand. Run py tools/dawn_music_morning.py."""
from pathlib import Path
from zipfile import ZipFile
import subprocess
import numpy as np
import soundfile as sf
import mido
import dawn_music_full as engine
from dawn_music_phrases import title_phrases

out=engine.out/'morning'
out.mkdir(exist_ok=True)
sr=engine.sr
tempo=108
beat=60/tempo
layers=['Piano L','Piano R','Pizzicato','Harp','Flute','Violas','Violins']
score={n:[] for n in layers}
def add(n,b,t,k,d,v):
    score[n].append((b*3+t,k,d,v))

def phrase(n,b,notes,v):
    for t,k,d in notes:
        add(n,b,t,k,d,v*(.75 if d<.48 else 1))

G=(43,55,59); D=(38,54,57); C=(36,55,64); E=(40,55,59)
GB=(47,55,62); A=(45,55,60); DF=(42,57,62); D7=(38,54,60)
walk=[G,DF,E,GB,C,GB,A,D7]
meadow=[G,DF,E,GB,C,D7,G,G]
wind=[C,GB,A,D,E,GB,A,D7]
bars=[G,G,C,D]+walk+meadow+wind+meadow
for b,(bass,lo,hi) in enumerate(bars):
    w=.244 if b<6 else .192 if b<28 else .209
    if b==35:
        for j,k in enumerate([43,55,59,62]):add('Piano L',b,j*.04,k,3.4,.21 if not j else .115)
        break
    add('Piano L',b,0,bass,1.64,w)
    for t,v in [(1.02,.133),(2.02,.103)]:
        if b in (3,11,19,27) and t>2:continue
        for j,k in enumerate([lo,hi]):
            add('Piano L',b,t+.017*j,k,.49,v*(.84 if b>=12 else 1))
    if 4<=b<34:
        add('Pizzicato',b,0,bass+12,.86,min(.218,.09+.027*(b-4)))
        if b%2==1:
            add('Pizzicato',b,2.51,lo,.44,.115)
    if 8<=b<34 and b%2==0:
        for j,k in enumerate([bass+12,lo,hi,lo+12,hi+12]):
            add('Harp',b,1.5+j*.5,k,1.37,.099 if b<12 else .128)
    if 15<=b<33 and b not in (19,22,26,27):
        for t,k in [(1,lo),(1.5,hi),(2,lo)]:
            add('Violas',b,t,k,.27,(.046 if t==1.5 else .069)*min(1,.42+.18*(b-15)))
    if 20<=b<34:
        k=[76,74,72,69,71,67,69,66,67,69,71,74,76,74][b-20]
        add('Violins',b,0,k,2.83,.034 if b in (20,33) else .056)

# The opening call leaves the third beat free for the reply.
call=[(-1,62,.4),(-.49,67,.38),(0,71,1.24),(1.5,69,.39),(2,67,.72),
      (3,69,1.52),(5,62,.47),(5.51,66,.39),(6,67,.92),(7,71,.42),
      (7.5,74,.44),(8,76,.74),(9,74,1.92)]
question=[(12,72,1.36),(13.51,71,.43),(14,67,.79),(15,71,1.82),
          (17,67,.54),(18,64,1.36),(19.5,67,.44),(20,72,.86),(21,69,1.53)]
answer=[(12,72,1.38),(13.51,71,.42),(14,67,.83),(15,69,.92),(16,66,.46),
        (16.5,64,.37),(17,62,.89),(18,67,2.4)]
phrase('Piano R',4,call+question,.28)
phrase('Flute',12,call+answer,.292)
# A four-note glimpse of Little Red below the flute.
for q,k,d,v in title_phrases(8)[0][:4]:
    add('Piano R',14,q,k-12,d,v*.46)
phrase('Piano R',18,[(1.52,71,.34),(2,74,.4),(2.5,79,.85),(4,74,.41),(5,71,.51)],.205)
# A gust through the sheets. The melody passes between players.
phrase('Piano R',20,[(0,76,1.55),(1.54,74,.42),(2,72,.73),(3,71,.85),
         (4,67,1.57),(6,69,.47),(6.51,71,.4),(7,72,.9),(8,76,.86),(9,74,1.82)],.263)
phrase('Flute',24,[(-1,71,.41),(-.5,74,.41),(0,76,1.41),(1.5,74,.44),
        (2,71,.87),(3,67,1.47),(4.5,69,.47),(5,71,.87),(6,72,1.44),
        (7.52,71,.47),(8,67,.85),(9,69,1.59)],.248)
phrase('Piano R',28,call,.276)
phrase('Flute',32,[(0,79,1.42),(1.5,76,.39),(2,72,.81),(3,74,1.36),
                   (4.5,72,.43),(5,69,.86),(6,67,2.33)],.246)
phrase('Piano R',34,[(0,71,1.34),(1.5,69,.45),(2,67,.82),(3,74,2.88)],.209)
for j,k in enumerate([55,59,62,67,71,74,79]):
    add('Harp',35,j*.16,k,2.8,.113-j*.006)

def second_draft():
    global out, layers, score
    out=out.parent/'morning_v2'
    out.mkdir(exist_ok=True)
    layers=['Piano L','Piano R','Pizzicato','Harp','Flute','Violins']
    score={n:[] for n in layers}
    # The entire path shares a single pulse. Let the melody drive the handoffs.
    road=[G,D,C,G,A,D,C,GB,A,D,C,G,A,D,E,C,D,G,C,G]
    for b,(bass,lo,hi) in enumerate(road):
        if b==19:
            for i,k in enumerate([43,55,59,62]):
                add('Piano L',b,.024*i,k,3.35,.167 if not i else .095)
            break
        add('Piano L',b,0,bass,1.53,.216 if b<4 else .184)
        for t,v in [(1.02,.118),(2.015,.085)]:
            if b in (1,5,9,13,17) and t>2:continue
            for j,k in enumerate([lo,hi]):
                add('Piano L',b,t+.015*j,k,.52,v)
        if 1<=b<18:
            add('Pizzicato',b,0,bass+12,.8,min(.15,.044+b*.018))
            if b in (3,7,11,15):add('Pizzicato',b,2.52,lo,.36,.092)
        if 2<=b<18:
            # Soft unisons on the piano chords, opening up only at breaths.
            add('Harp',b,1.06,hi,1.48,min(.07,.016+.005*b))
            if b in (5,9,13,17):
                for j,k in enumerate([lo+12,hi+12,lo+12]):
                    add('Harp',b,1.52+.45*j,k,.98,.067-.009*j)
        if 8<=b<18:
            add('Violins',b,0,[69,66,67,71,72,69,71,67,66,67][b-8],
                2.84,[.025,.034,.042,.052,.048,.045,.048,.043,.032,.022][b-8])
    # Little Red's leap, echo and quick turn now answer in a major cadence.
    hook=[(q,k,d) for q,k,d,v in title_phrases(8)[0][:8]]
    skip=[(6,76,.83),(7,72,.43),(7.5,71,.36),(8,69,.66),(9,74,1.55)]
    home=[(6,69,.82),(7,74,.47),(7.52,72,.42),(8,69,.75),(9,67,1.88)]
    phrase('Piano R',2,hook+skip,.314)
    phrase('Piano R',6,hook[:4]+[(4.5,76,.37),(5,74,.44),(5.5,71,.38)]+skip,.30)
    # The flute first answers the piano, then sings the same call.
    phrase('Flute',5,[(1.54,69,.39),(2,71,.86),(3,67,1.84),(5,71,.88),
                      (6,67,1.8)],.151)
    phrase('Flute',10,hook[:4]+[(4.55,81,.38),(5,83,.93),(6,81,1.36),
                               (7.51,79,.38),(8,76,.91),(9,78,1.3),
                               (10.52,74,.39),(11,69,.81)],.244)
    phrase('Piano R',10,[(0,67,.72),(1,72,1.36),(3,71,1.06),
                        (6,72,1.2),(8,64,.73),(9,66,1.46)],.155)
    phrase('Piano R',14,hook[:4]+[(4.53,76,.43),(5.03,74,.37),(5.52,72,.38)]+home,.322)
    phrase('Flute',15,[(0,72,1.35),(1.55,67,.4),(2,64,.81),(3,66,1.8),
                       (5,69,.68),(6,71,1.65)],.169)
    phrase('Piano R',18,[(0,71,.68),(1,76,1.13),(2.46,76,.41),(3.02,79,3.13)],.21)

def export():
    engine.beats=.32+np.arange(150)*beat
    engine.N=(37 if out.name=='morning_v2' else 64)*sr
    engine.parts=score
    midi=mido.MidiFile(ticks_per_beat=480)
    stems={}
    for i,n in enumerate(layers):
        prog,pan,_,send,_=engine.settings[n]
        track=midi.add_track(n)
        if not i:
            track.append(mido.MetaMessage('set_tempo',tempo=mido.bpm2tempo(tempo)))
            track.append(mido.MetaMessage('time_signature',numerator=3,denominator=4))
        track.append(mido.Message('program_change',program=prog,channel=i))
        events=[]
        next_on={}
        for q,k,d,v in sorted(score[n],reverse=True):
            stop=min(round(480*(q+d)),next_on.get(k,10**8)-1)
            events.extend([(round(480*q),k,round(205*v)),(stop,k,0)])
            next_on[k]=round(480*q)
        prev=0
        for tick,k,v in sorted(events):
            track.append(mido.Message('note_on' if v else 'note_off',channel=i,note=k,velocity=v,time=tick-prev))
            prev=tick
        dry=engine.voice(n)
        if n in ('Flute','Harp','Pizzicato','Violins'):
            onset=round((.32+min(x[0] for x in score[n])*beat-.10)*sr)
            dry[onset:onset+2*sr]*=np.linspace(.55,1,2*sr)[:,None]
        stems[n]=dry+engine.room(dry)*send*.85
    midi.save(out/'Morning.mid')
    mix=sum(stems.values())
    gain=.79/np.max(abs(mix))
    with ZipFile(out/'Morning_stems.zip','w') as z:
        for i,(n,x) in enumerate(stems.items()):
            path=out/(str(i+1)+'_'+n.replace(' ','_')+'.flac')
            sf.write(path,x*gain,sr,subtype='PCM_24')
            z.write(path,path.name)
        z.write(out/'Morning.mid','Morning.mid')
        for module in ('morning','full','score','phrases','samples'):
            path=Path(__file__).with_name('dawn_music_'+module+'.py')
            z.write(path,'tools/'+path.name)
        z.writestr('CREDITS.txt',engine.credit)
    subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(sr),'-ac','2','-i','-',
                    '-metadata','title=Morning Errand','-metadata','comment='+engine.credit,'-c:a','pcm_s24le',str(out/'Morning.wav'),
                    '-metadata','title=Morning Errand','-metadata','comment='+engine.credit,'-b:a','256k',str(out/'Morning.mp3')],
                   input=(mix*gain).astype('<f4').tobytes(),check=True)

if __name__=='__main__':
    import sys
    if '--v2' in sys.argv:second_draft()
    export()
