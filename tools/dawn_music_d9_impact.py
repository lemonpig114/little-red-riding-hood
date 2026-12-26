"""D9 rhythm variation. Preserve the steady piano and sustained guitar opening."""
import re, subprocess
import numpy as np, soundfile as sf
import dawn_music_reaper_mix as m
source=next(m.out.glob('D9*吉他长音.rpp'))
head,*tracks=source.read_text(encoding='utf8').rsplit('\n>',1)[0].split('  <TRACK\n')
def drums(track,key):
 prefix,data=track.split('        HASDATA 1 960 QN\n')
 pos=0
 hits={}
 for dt,cmd,n,v in re.findall(r' E (\d+) (..) (..) (..)',data):
  pos+=int(dt)
  if cmd=='99':
   assert int(n,16)==key and pos%240==0
   hits[pos//240]=int(v,16)
  if cmd=='89':assert int(dt)==96
 for tick,v in list(hits.items()):
  b,j=divmod(tick,16)
  if b<20 or 36<=b<46:continue
  if key==35:
   if b<46: v+=14 if j in (0,6,12) else 3
   elif j==0:v=124 if b in [46,50,54,58,62] else min(119,v+14)
   elif j in (6,12):v+=24
   elif j in (3,8,14):v+=10
   else:v-=4
  elif key==38:
   if j in (4,12):v+=12 if j==12 else 6
  elif key==45:v+=7 if j in (7,9,15) else 1
  hits[tick]=min(v,127)
 def phrase(b,start,pattern):
  for j in range(start,16):hits.pop(b*16+j,None)
  for j,v in pattern.items():hits[b*16+j]=v
 if key==35:
  # Answer the guitar's stabs, then pull back to make room for the fills.
  for b in [47,51,59,63]:
   phrase(b,0,{0:122,2:94,4:85,6:114,8:99,12:116,14:85})
  for b in [49,55]:phrase(b,7,{8:106,11:79,12:111,14:90})
  for b in [57,61]:phrase(b,8,{8:110,12:115})
  phrase(64,8,{8:107,13:124})
  phrase(65,0,{0:127})
 if key==38:
  for b in [27,31,49,55,63]:hits[16*b+11]=49
  phrase(64,11,{})
 if key==45:
  for b in [31,49,55]:phrase(b,13,{13:71,15:94})
  phrase(64,10,{10:80,11:99,13:91})
  phrase(65,0,{0:110})
 if key==42:phrase(64,12,{})
 result=prefix+'        HASDATA 1 960 QN\n'
 last=0
 for tick,v in sorted(hits.items()):
  assert 0<v<=127 and tick*240>=last
  result+=f'        E {tick*240-last} 99 {key:02x} {v:02x}\n        E 96 89 {key:02x} 00\n'
  last=tick*240+96
 assert pos>=last
 return result+f'        E {pos-last} b0 7b 00\n      >\n    >\n  >\n'
def bass(track):
 pos=0
 def gain(event):
  nonlocal pos
  dt,cmd,n,v=event.groups()
  pos+=int(dt)
  b=pos//3840
  if cmd!='90' or b<20 or 36<=b<46:return event[0]
  vel=int(v,16)
  # Preserve the original picked sample on softer passing notes.
  level=1.10 if b<46 else 1.15
  vel=min(127 if vel>=79 else 78,round(vel*level))
  return f' E {dt} {cmd} {n} {vel:02x}'
 return re.sub(r' E (\d+) (..) (..) (..)',gain,track)
for i,key in enumerate([35,38,45,42],6):tracks[i]=drums(tracks[i],key)
tracks[11]=bass(tracks[11])
target=m.out/'D9 灰狼战斗曲 · 鼓组重音.rpp'
text=head+''.join('  <TRACK\n'+t.rstrip()+'\n' for t in tracks)+'>\n'
assert text.count('\n  <TRACK\n')==text.count('<SOURCE MIDI')==14
assert sum(1 for line in text.splitlines() if line.strip().startswith('<'))==sum(1 for line in text.splitlines() if line.strip()=='>')
target.write_text(text,encoding='utf8')
m.render(target,'impact')
def encode(p,name):
 subprocess.run(['ffmpeg','-v','error','-y','-i',str(p),'-b:a','256k',str(m.out/name)],check=True)
if not (m.tmp/'swell.wav').exists():m.render(source,'swell')
old,s=sf.read(m.tmp/'swell.wav')
new,s=sf.read(m.tmp/'impact.wav')
assert old.shape==new.shape and abs(new[:35*s]-old[:35*s]).max()<1e-5
assert abs(new).max()<.96
clips=[]
for a in [old,new]:
 for lo,hi in [(82.59,89.75),(104.06,116.85)]:
  x=a[round(lo*s):round(hi*s)]
  z=abs(np.fft.rfft(x[:int(hi-lo)*s].reshape(-1,s,2),axis=1)/s)**2
  print(lo,'40-120 Hz',10*np.log10(2*z[:,40:120].sum(axis=1).mean()))
 y=a[round(104*s):round(118.75*s)].copy()
 y[:800]*=np.linspace(0,1,800)[:,None]
 y[-4800:]*=np.linspace(1,0,4800)[:,None]
 clips.append(np.pad(y,((0,s//4),(0,0))))
q=m.tmp/'impactCompare.wav'
sf.write(q,np.concatenate(clips),s,subtype='PCM_24')
encode(q,'D9-Impact-AB.mp3')
encode(m.tmp/'impact.wav','D9-Impact.mp3')
