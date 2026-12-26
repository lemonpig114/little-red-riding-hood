"""Game cues from the approved First_meeting render. Run after dawn_music_wolf_meeting.py."""
import numpy as np
import soundfile as sf
import dawn_music_wolf_meeting as m

out=m.Path(__file__).resolve().parents[1]/'godot_project/opening/morning'
sr=m.sr
demo,rate=sf.read(m.dest/'First_meeting.wav',dtype='float32')
assert rate==sr
# Six introductory beats, then sixteen bars. Leave headroom for the first attack.
head=round(.16*sr)
start=m.at(30)-head
loop=m.at(36)-head
end=loop+round(64*m.beat*sr)
# The hill shares the visit's clock. Render it without either harp source
# before adding any room sound, so no harp tails remain during picking.
meadow,base,wind=m.render(harp=False)
clean=meadow*.76+base*.54+wind*.54
clean[-sr:]*=np.linspace(1,0,sr)[:,None]
def visit(song,with_harp):
 cue=song[start:end].copy()
 dry=sum(m.e.voice(name) for name in m.e.parts if with_harp or name!='Harp')
 wolf=(dry+.29*m.e.room(dry)+m.wind+.31*m.e.room(m.wind))*.54
 ref=slice(m.at(40),m.at(92))
 if with_harp:
  scale=np.sum(np.arctanh(demo[ref]/.9)*wolf[ref])/np.sum(wolf[ref]**2)
  cue=demo[start:end].copy()
 else:
  scale=master
  cue=.9*np.tanh(cue*scale)
 n=2*sr
 cue[-n:]=.9*np.tanh(wolf[end-n:end]*scale)
 idx=loop-start
 cue[idx-head:idx]*=np.linspace(1,0,head)[:,None]
 cue[idx:idx+head//2]*=np.linspace(0,1,head//2)[:,None]
 cue[idx:idx+n]+=.9*np.tanh(wolf[end:end+n]*scale)
 cue[idx-head:idx]+=.9*np.tanh(wolf[end-head:end]*scale)*np.linspace(0,1,head)[:,None]
 cue[:head]*=np.linspace(0,1,head)[:,None]
 return cue,scale
for events in m.e.parts.values():
 events[:]=[ev for ev in events if ev[0]<100]
m.wind[m.at(100):]=0
original,master=visit(demo,True)
hill,_=visit(clean,False)
leave=.9*np.tanh(clean[m.at(100)-head:]*master)
leave[:head]*=np.linspace(0,1,head)[:,None]
leave=np.pad(leave,((round(4*m.beat*sr),0),(0,0)))
for name,x in [('wolf_visit',original),('wolf_hill',hill),('wolf_farewell',leave)]:
 path=out/(name+'.wav')
 if name=='wolf_visit' and path.exists():
  prev,r=sf.read(path)
  assert r==sr and prev.shape==x.shape and np.max(abs(prev-x))<.0001
  continue
 sf.write(path,x,sr,subtype='PCM_16')
 print(name,len(x)/sr,abs(x).max())
