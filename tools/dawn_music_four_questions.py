"""Four Questions. Seconds are relative to the candle and the second knock."""
from pathlib import Path
import subprocess
import numpy as np
import soundfile as sf
import mido
import dawn_music_full as e
from dawn_music_phrases import title_phrases
from dawn_music_wolf_ninth import ninth

root=Path(__file__).resolve().parents[1]
dest=root/'exports/dawn/music/four_questions'
dest.mkdir(exist_ok=True)
game=root/'godot_project/opening/bed_audio'
s=e.sr
red=[k for _,k,_,_ in title_phrases(8)[0][:8]]
wolf=[abs(k)-24 for k in ninth()[0][::2]]
families={'cello':('susvib',.23,42),'violin':('susVib',-.32,40),
          'desk':('susVib',.24,48),'viola':('spic',-.12,41),
          'horn':('sus',-.18,60),'skin':('bass',0,116),'keys':('',.07,0)}
def begin(seconds):
 global music,notes,rng
 e.N=round(seconds*s)
 music=np.zeros((e.N,2),'f')
 notes={}
 rng=np.random.default_rng(508)
def play(name,at,key,dur,level,attack=.085,release=.12,trem=0):
 family,pan,_=families[name]
 notes.setdefault(name,[]).append((at,key,dur,level))
 src=grand(key) if name=="keys" else e.source(family,key)
 sustain=family in ('susvib','susVib','sus')
 offset=round(rng.uniform(.08,.49)*s) if sustain else 0
 first=round(at*s)
 n=min(e.N-first,round((dur+release)*s),len(src)-offset)
 t=np.arange(n)/s
 x=src[offset:offset+n].copy()
 env=np.sin(np.clip(t/attack,0,1)*np.pi/2)**2
 env*=np.cos(np.clip((t-dur)/release,0,1)*np.pi/2)**2
 if sustain:env*=.81+.19*np.sin(np.pi*t/(dur+release))
 if trem:env*=1-.58*np.sin(np.pi*(t*trem+.38*t*t))**2
 env[-100:]*=np.linspace(1,0,100)
 music[first:first+n]+=x*env[:,None]*np.sqrt([1-pan,1+pan])*level
def line(name,onsets,keys,level):
 for i,(a,b,k) in enumerate(zip(onsets,onsets[1:],keys)):
  play(name,a,k,b-a,level*(1 if i in (0,2,3) else .84),min(.13,(b-a)*.3),.14)
def finish(tag,fade,markers):
 y=music+.38*e.room(music)
 t=np.arange(len(y))/s
 y*=np.interp(t,*zip(*fade))[:,None]
 y=.76*np.tanh(y/.76)
 sf.write(game/(tag+'.wav'),y,s,subtype='PCM_16')
 print(tag,abs(y).max(),[round(10*np.log10(1e-12+np.mean(y[i:i+s]**2))) for i in range(0,len(y),s)])
 mf=mido.MidiFile(ticks_per_beat=1000)
 meta=mf.add_track('Picture')
 meta.append(mido.MetaMessage('set_tempo',tempo=1000000))
 last=0
 for at,label in markers:
  meta.append(mido.MetaMessage('marker',text=label,time=round(at*1000)-last))
  last=round(at*1000)
 for i,(name,rows) in enumerate(notes.items()):
  tr=mf.add_track(name)
  tr.append(mido.Message('program_change',channel=i,program=families[name][2]))
  events=[]
  for at,k,d,v in rows:
   events.extend([(round(1000*at),k,max(1,min(120,round(390*v**.7)))),(round(1000*(at+d)),k,0)])
  last=0
  for tick,k,v in sorted(events):
   tr.append(mido.Message('note_on' if v else 'note_off',channel=i,note=k,velocity=v,time=tick-last))
   last=tick
 mf.save(dest/(tag+'.mid'))
 return y

begin(24.46)
# Two breaths per exchange. The same three notes belong to the girl,
# and the same four-note turn to the wolf. Let the final note ring out.
play('cello',.35,40,4.64,.017,.76,.73)
line('violin',[1.48,2.04,2.94,3.65],[red[0],red[1],67],.021)
line('cello',[4.02,4.56,4.85,5.12,5.67],wolf[:4],.030)
# Leave a common tone across the curtain sound rather than starting another tune.
play('desk',4.87,67,2.38,.012,.63,.66)
play('cello',5.35,36,4.78,.021,.67,.53)
line('violin',[6.32,6.89,7.77,8.56],[red[0],red[1],red[3]],.028)
line('cello',[9.06,9.60,9.89,10.16,10.69],wolf[:4],.036)
# One bow carries the shadow from the eye to the fingers. The turn migrates
# from cello to viola under the girl's altered third note.
play('desk',8.16,67,3.65,.016,.51,.58,4.3)
play('cello',10.4,40,3.87,.028,.42,.46)
line('violin',[11.36,11.92,12.80,13.48],[71,76,74],.034)
for a,k,v in [(10.56,59,.024),(11.36,59,.03),(12.16,60,.032),(12.96,59,.035)]:
 play('viola',a,k,.22,v,.004,.14)
line('cello',[14.,14.52,14.78,15.04,15.61],wolf[:4],.052)
for a,k in zip([14.,14.52,14.78,15.04],wolf[:4]):
 play('viola',a,k+12,.17,.048,.005,.086)
# The last answer grows straight into the fourth question, then releases
# before the caption changes. Only the room tail crosses the rest.
play('desk',13.13,71,5.32,.025,.62,.39,5.7)
play('horn',15.28,47,3.26,.061,1.36,.27)
play('cello',15.43,35,3.17,.066,.51,.18)
for a,b,k,v in [(16.03,16.59,71,.044),(16.59,17.45,76,.056),(17.45,18.5,79,.078)]:
 play('violin',a,k,b-a,v,.13,.22,6.1)
for j,a in enumerate([15.57,16.07,16.57,17.,17.39,17.71,18.,18.24,18.44]):
 play('viola',a,[59,60,59,55,59,60,59,55,59][j],.13,.044+.005*j,.003,.085)
# The air under the falling wick, followed by the rush.
play('desk',20.24,71,1.12,.014,.54,.20)
play('violin',20.51,76,.94,.012,.53,.16)
for n,k,v in [('cello',40,.078),('cello',47,.044),('horn',52,.067),('horn',59,.048),
              ('violin',83,.036),('desk',79,.028),('viola',71,.057)]:
 play(n,21.72,k,.46,v,.014,.38)
questions=finish('four_questions',[(0,1),(15.6,1),(18.4,1.18),(18.68,.86),(19.045,0),
 (20.22,0),(20.78,1),(21.61,0),(21.72,1),(22.06,1),(22.42,.48),(23.01,.17),(24.24,0)],
 [(0,'Light'),(1.56,'Ears'),(6.35,'Eyes'),(11.42,'Hands'),(16.13,'Mouth'),(19.04,'Rest'),(20.29,'Wick'),(21.72,'Leap'),(22.36,'Black')])

def grand(k):

 base=min((n for n,l in piano if l==4),key=lambda n:abs(k-n))
 x,sr=sf.read(piano[base,4],dtype='float32',always_2d=True)
 x=x[:sr*3]
 x=x[max(0,np.argmax(abs(x).max(axis=1)>.035*abs(x).max())-110):]
 idx=np.arange(0,len(x)-1,sr*2**((k-base)/12)/s)
 y=np.column_stack([np.interp(idx,np.arange(len(v)),v) for v in x.T])
 return y/np.sqrt(np.mean(y[:s//5]**2))

from dawn_music_reaper_instruments import piano
begin(5.36)
# A passing of the same B from the wolf to the child. Longer beats as the teeth accelerate.
print(wolf,red)
line('cello',[.30,.62,.84403,1.02028,1.48],wolf[:4],.047)
for at,k,d,v in [(1.02028,red[0],.45,.084),(1.50788,red[1],.70,.117),
 (2.21619,red[2],.56,.079),(2.89806,red[3],.50,.101),
 (3.26376,81,.24,.066),(3.59574,79,.33,.092),(3.93763,78,.52,.065),(4.52408,74,.46,.073)]:
 play('keys',at,k,d,v,.001,.42)
for at,k,v in [(1.50788,48,.053),(2.21619,55,.043),(2.89806,59,.036),
               (3.59574,50,.044),(4.52408,43,.053),(4.548,59,.040)]:
 play('keys',at,k,.74 if at<4 else .4,v,.002,.49)
play('desk',1.58,67,1.85,.023,.64,.29)
play('cello',3.52,50,.84,.028,.23,.22)
turn=finish('turn_back',[(0,0),(.26,1),(4.84,1),(5.35,0)],[(0,'Second knock'),(1.02028,'Handoff'),(4.52408,'Return')])
def preview(name,y):
 subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(s),'-ac','2','-i','-','-b:a','256k',str(dest/(name+'.mp3'))],input=(y*.82/abs(y).max()).astype('<f4').tobytes(),check=True)
preview('Four Questions',np.concatenate([questions,np.zeros((round(.68*s),2)),turn]))
mix=turn*10**(-3/20)
for stem,level in [('clock',-10),('latch',-8)]:
 audio,rate=sf.read(game/('real_'+stem+'.wav'),always_2d=True)
 pos=np.arange(0,len(audio)-1,rate/s)[:len(mix)]
 mix[:len(pos)]+=np.column_stack([np.interp(pos,np.arange(len(v)),v) for v in audio.T])*10**(level/20)
preview('Back to Morning',mix)

