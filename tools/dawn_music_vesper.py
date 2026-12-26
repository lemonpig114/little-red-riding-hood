"""Before the Sun Sleeps. Four 3/4 cues for Act I, with editable MIDI and a continuous audition."""
from pathlib import Path
import subprocess,io,zipfile
import mido
import numpy as np
import soundfile as sf
import dawn_music_full as e
from dawn_music_phrases import title_phrases
from dawn_music_wolf_ninth import ninth
root=Path(__file__).resolve().parents[1]
game=root/'godot_project/opening/morning'
out=root/'exports/dawn/music/vesper'
out.mkdir(exist_ok=True)
sr=e.sr
tempi=[100,96,86,76]
titles=['afterglow','sunset','blue_hour','porch']
lengths=[8,16,8,16]
G=(43,55,59); C=(36,55,64); D=(38,54,57); B=(47,55,62)
E=(40,55,59); A=(45,55,60); CM=(36,55,63); F=(41,53,57)
# A shared G in the left hand is retained through the move to C minor.
roads=[[G,D,C,B,A,E,C,D],
 [C,B,A,D,E,B,C,D,C,G,A,E,C,B,A,D],
 [E,C,CM,(46,55,62),(43,55,58),(41,53,57),(38,53,57),(40,55,60)],
 [F,(45,53,60),(46,53,58),(36,52,58),(38,53,57),(45,52,60),(43,53,58),(36,52,58),
  (46,53,58),(45,53,60),(43,55,58),(38,53,57),(46,53,58),(45,53,60),(43,53,58),(36,52,58)]]
hook=[(q,k,d) for q,k,d,v in title_phrases(8)[0]]
p='Piano R'; l='Piano L'; vn='Violins'; vc='Cellos'; fl='Flute'
scores=[]
def note(n,b,t,k,d,v):
 score.setdefault(n,[]).append((3*b+t,k,d,v))
def sing(n,b,notes,v,shift=0):
 for q,k,d in notes:
  note(n,b,q,k+shift,d,v*(.69 if d<.5 else .89 if d<1 else 1))
def strings(n,b,keys,v):
 for i,k in enumerate(keys):
  if k:note(n,b+i,0,k,2.86,v*(.88 if i%2 else 1))
# A falling answer to the title's ascending fourth.
reply=[(0,76,1.32),(1.52,74,.41),(2,71,.85),(3,69,1.42),(4.53,71,.39),
       (5,74,.87),(6,72,1.44),(7.5,71,.45),(8,67,.78),(9,69,2.14)]
for i,road in enumerate(roads):
 score={}
 for b,(bass,lo,hi) in enumerate(road):
  strength=[.177,.184,.152,.123][i]
  if i==3:strength*=[1,.93,.96,.89,.95,.91,.86,.82][b%8]
  note(l,b,0,bass,[1.62,1.87,2.33,2.55][i],strength)
  for j,k in enumerate([lo,hi]):
   if i<3 or b%4!=3:
    note(l,b,1.01+.023*j,k,.62 if i<2 else .79 if i==3 else 1.48,.60*strength)
   if i==3:
    if b%4==3:note(l,b,1.02+j*.025,k,1.32,.56*strength)
    elif j==0:note(l,b,2.02,hi,.56,.44*strength)
   if (i<2 and b%4!=3) or (i==2 and b in (0,1,3)):
    note(l,b,2.02+.022*j,k,.53,.425*strength)
 if i==0:
  sing(p,0,[(0,71,1.2),(1.5,69,.44),(2,67,.8),(3,69,1.7),(5,62,.79),
             (6,64,1.44),(7.5,67,.4),(8,72,.82),(9,71,2.16)],.268)
  sing(fl,4,[(0,72,1.32),(1.5,71,.44),(2,69,.88),(3,67,2.34),(6,64,1.37),
             (7.5,67,.45),(8,72,.8),(9,69,1.4),(10.54,66,.82)],.202)
  for b in [0,1,2,4,6]:note('Pizzicato',b,0,road[b][0]+12,.73,.092-.008*b)
  strings(vc,4,[48,47,48,50],.069)
 elif i==1:
  sing(p,0,hook[:8]+[(6,76,1.23),(7.5,72,.4),(8,69,.84),(9,74,2.08)],.277)
  strings(vc,0,[48,47,45,50,52,50,48,50,48,47,45,47,48,47,45,50],.094)
  strings(vn,0,[67,67,69,66],.054)
  sing(vn,4,reply,.155)
  sing(p,4,[(0,64,1.65),(2,67,.86),(3,62,1.3),(5,67,.69),(6,64,1.65),
             (8,67,.7),(9,66,1.31),(10.55,62,.44),(11,67,.78)],.176)
  # The second call is carried by the violin, the piano keeps the quick turn.
  sing(vn,8,[(0,71,.91),(1,76,1.91),(3,79,1.44),(4.55,78,.4),(5,74,.84),
             (6,76,2.15),(8.5,74,.43),(9,71,2.34)],.173)
  sing(p,8,[(0,67,1.43),(1.52,72,.92),(3,71,1.35),(4.5,81,.23),(4.76,79,.21),
            (5,78,.42),(5.53,74,.41),(6,72,1.5),(8,69,.82),(9,67,1.92)],.211)
  sing(p,12,[(0,76,1.28),(1.5,74,.41),(2,72,.82),(3,71,1.62),(5,67,.79),
             (6,69,1.28),(7.5,71,.45),(8,72,.77),(9,69,1.58),(11,66,.71)],.26)
  strings(vn,12,[67,67,64,62],.075)
 elif i==2:
  sing(p,0,[(0,71,.95),(1,76,1.65),(3,76,1.24),(4.5,74,.48),(5,72,.76),
            (6,75,1.85),(8,72,.67),(9,70,2.16)],.244)
  sing(p,4,[(0,70,1.46),(1.5,69,.42),(2,67,.8),(3,69,1.75),(5,65,.8),
            (6,62,1.56),(8,65,.8),(9,64,2.3)],.21)
  strings(vn,0,[67,67,67,65],.059)
  # D9's semitone turn, stretched out under the piano.
  for t,k,d in zip([0,2,3,4.5],ninth()[0][::2][:4],[1.87,.92,1.34,1.37]):
   note(vc,0,t,abs(k)-24,d,.103)
  strings(vc,2,[48,46,43,45,41,43],.082)
 else:
  # Keep Little Red's fourth and the turn, down a whole tone from the meadow.
  sing(p,0,hook[:8]+[(6,74,1.32),(7.51,72,.44),(8,71,.76),(9,69,1.41),
                    (10.5,71,.4),(11,74,.72)],.206,-2)
  sing(p,4,[(0,69,1.33),(1.52,67,.39),(2,65,.78),(3,64,1.38),(4.5,65,.44),
            (5,69,.8),(6,70,1.14),(7.5,69,.38),(8,65,.85),(9,67,1.7),(11,64,.69)],.191)
  sing(p,8,[(0,69,.92),(1,74,1.48),(2.56,74,.38),(3,77,1.39),(4.5,76,.45),
            (5,72,.8),(6,70,1.4),(7.5,69,.39),(8,67,.79),(9,69,1.64),(11,65,.74)],.214)
  sing(p,12,[(0,74,1.39),(1.54,72,.38),(2,70,.8),(3,69,1.44),(4.5,67,.4),
             (5,65,.81),(6,62,.85),(7,65,.88),(8,70,.83),(9,67,1.49),
             (10.56,64,.4),(11,67,.71)],.179)
  strings(vc,0,[41,45,46,48],.047)
 scores.append(score)
def midi():
 mf=mido.MidiFile(ticks_per_beat=960)
 meta=mf.add_track('Tempo')
 meta.append(mido.MetaMessage('time_signature',numerator=3,denominator=4))
 start=0; offsets=[]
 for name,bars,bpm in zip(titles,lengths,tempi):
  offsets.append(start)
  meta.append(mido.MetaMessage('set_tempo',tempo=mido.bpm2tempo(bpm),time=(start-offsets[-2])*960 if len(offsets)>1 else 0))
  meta.append(mido.MetaMessage('marker',text=name))
  start+=bars*3
 meta.append(mido.MetaMessage('end_of_track',time=lengths[-1]*3*960))
 for ch,name in enumerate([l,p,'Pizzicato',fl,vc,vn]):
  tr=mf.add_track(name)
  tr.append(mido.Message('program_change',program=e.settings[name][0],channel=ch))
  events=[]
  for at,part in zip(offsets,scores):
   for q,k,d,v in part.get(name,[]):
    events.extend([(round(960*(at+q)),k,round(v*290)),(round(960*(at+q+d)),k,0)])
  last=0
  for t,k,v in sorted(events):
   tr.append(mido.Message('note_on' if v else 'note_off',time=t-last,note=k,channel=ch,velocity=v))
   last=t
 mf.save(out/'Before the Sun Sleeps.mid')
def render(i,archive):
 bpm=tempi[i]; count=3*lengths[i]
 e.parts=scores[i]
 e.beats=.24+np.arange(count+15)*60/bpm
 n=round(count*60/bpm*sr)
 e.N=n+4*sr
 dry=np.zeros((e.N,2),'f'); bus=dry.copy()
 for name in e.parts:
  a=e.voice(name)
  stream=io.BytesIO()
  assert abs(a).max()<4, name
  sf.write(stream,a*.25,sr,format='FLAC',subtype='PCM_24')
  archive.writestr(titles[i]+'/'+name+'.flac',stream.getvalue())
  dry+=a
  bus+=a*e.settings[name][3]
 x=dry+e.room(bus)*1.06
 # Fold room tails into the head at an exact bar boundary, including the porch.
 tail=x[n:].copy()
 tail[-sr:]*=np.linspace(1,0,sr)[:,None]
 x=x[:n].copy()
 x[:len(tail)]+=tail
 goal=[.112,.116,.094,.071][i]
 y=.86*np.tanh(x*goal/(.86*np.mean(x[:n]**2)**.5))
 print(titles[i],len(y)/sr,abs(y).max(),np.mean(y**2)**.5,'seam',max(abs(y[0]-y[-1])),flush=True)
 sf.write(game/(titles[i]+'.wav'),y,sr,subtype='PCM_16')
 return y
if __name__=='__main__':
 midi()
 with zipfile.ZipFile(out/'Vesper-Tracks.zip','w') as archive:
  cues=[render(i,archive) for i in range(4)]
  archive.write(out/'Before the Sun Sleeps.mid','Before the Sun Sleeps.mid')
  archive.writestr('README.txt',e.credit+'\nDry stems, 32 kHz. Uniform -12.04 dB headroom. Start 0.24 seconds before beat one. Four seconds of tail per section.\n3/4, BPM 100, 96, 86, 76. Bars 8, 16, 8, 16.\n')
 # Keep a little of the farewell at the start of the listening copy.
 prev,s=sf.read(game/'wolf_farewell.wav')
 start=round((.16+31*60/108-.24)*sr)
 song=prev[:start].copy()
 # In game the outgoing conversation overlaps the first bar of the farewell.
 hill,_=sf.read(game/'wolf_hill.wav')
 bar=round(4*60/108*sr)
 t=np.arange(bar)/bar
 song[:bar]+=hill[-bar:]*(1-t*t*(3-2*t))[:,None]
 rem=prev[start:]
 for i,y in enumerate(cues):
  y=y.copy()
  y[:round(.22*s)]*=np.linspace(0,1,round(.22*s))[:,None]
  if i==0:
   y[:len(rem)]+=rem
  if i<3:y[-round(.54*s):]*=np.linspace(1,0,round(.54*s))[:,None]
  else:y[-round(.65*s):]*=np.linspace(1,0,round(.65*s))[:,None]
  song=np.concatenate([song,y])
 song[:1920]*=np.linspace(0,1,1920)[:,None]
 assert abs(song).max()<1
 sf.write(out/'Before the Sun Sleeps.wav',song,s,subtype='PCM_24')
 subprocess.run(['ffmpeg','-v','error','-y','-i',str(out/'Before the Sun Sleeps.wav'),'-b:a','256k',str(out/'Before the Sun Sleeps.mp3')],check=True)


if __name__=='__main__':
 pair=np.concatenate([cues[-1],cues[-1]])
 pair[:6400]*=np.linspace(0,1,6400)[:,None]
 pair[-sr:]*=np.linspace(1,0,sr)[:,None]
 subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(sr),'-ac','2','-i','-','-b:a','256k',str(out/'Porch-Loop.mp3')],input=pair.astype('<f4').tobytes(),check=True)
