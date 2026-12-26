"""D9 steady sixteenths and a quiet sustained rhythm guitar under the opening."""
import dawn_music_reaper_mix as m
import numpy as np, re, soundfile as sf, subprocess
from concurrent.futures import ThreadPoolExecutor
p=next(m.out.glob('D9*钢琴渐强.rpp'))
h,*tracks=p.read_text(encoding='utf8').rsplit('\n>',1)[0].split('  <TRACK\n')
def replace_notes(t,notes):
 pre,events=t.split('        HASDATA 1 960 QN\n')
 end=sum(map(int,re.findall(r' E (\d+) ',events)))
 result=pre+'        HASDATA 1 960 QN\n'+events.splitlines()[0]+'\n'
 last=0
 for pos,k,v,d in notes:
  assert pos>=last
  result+=f'        E {pos-last} 90 {k:02x} {v:02x}\n        E {d} 80 {k:02x} 00\n'
  last=pos+d
 return result+f'        E {end-last} b0 7b 00\n      >\n    >\n  >\n'
shapes=[[47,52,55,59,64,67],[43,48,52,55,60,64],[40,45,48,52,57,60],[42,47,51,54,59,63]]
notes=[]
for b,c in enumerate([0,1,0,3,0,1,2,3],4):
 for j in range(10 if b==11 else 16):
  degree=[0,1,2,3,4,3,2,1][j%8]+int(b>=6)
  base=np.interp(b+j/16,[4,5,6,7,7.99,8,10,11.625],[44,50,57,65,76,54,62,73])
  vel=round(base+(17 if j%4==0 else 4 if j%2==0 else -4))
  notes.append((3840*b+240*j,shapes[c][degree],vel,182))
assert set(np.diff([n[0] for n in notes]))=={240}
tracks[1]=replace_notes(tracks[1],notes)
# The first three bars share a pedal tone. Move only a whole step for the dominant.
longs=[((4+i)*3840,k,v,3710) for i,(k,v) in enumerate([(40,72),(40,74),(40,76),(42,72)])]
g=next(t for t in tracks if '/D9Twin"' in t)
pad=replace_notes(g,longs).replace('"电吉他"','"低音吉他长音"').replace('/D9Twin"','/D9Swell"').replace('25 -15','21 -12.5').replace('0 94 0.12 0.075 0','0 70 0 0.18 0')
fx=(m.fx/'D9Twin').read_text(encoding='utf8')
fx=fx.replace("mapped[40]=1;", "mapped[42]=2; mapped[170]=10; mapped[298]=18; mapped[40]=1;")
assert all(f'mapped[{n}]=' in fx for n in (40,42))
fx=fx.replace('D9Twin','D9Swell',1).replace('srate*.029','srate*.105').replace('srate*.001','srate*.115')
assert 'D9Twin.wav' in fx
(m.fx/'D9Swell').write_text(fx,encoding='utf8')
def save(path,head,ts):
 path.write_text(head+''.join('  <TRACK\n'+t.rstrip()+'\n' for t in ts).rstrip()+'\n>\n',encoding='utf8')
 text=path.read_text(encoding='utf8')
 assert text.count('\n  <TRACK\n')==len(ts)==text.count('<SOURCE MIDI')
 depth=0
 for line in text.splitlines():
  if line.strip().startswith('<'):depth+=1
  if line.strip()=='>':depth-=1
  assert depth>=0
 assert depth==0
 return path
target=save(m.out/'D9 灰狼战斗曲 · 吉他长音.rpp',h,tracks+[pad])
dry=save(m.tmp/'steadyProject.rpp',h,tracks)
solo=save(m.tmp/'padProject.rpp',h.split('  <MASTERFXLIST')[0],[pad])
with ThreadPoolExecutor(3) as ex:
 jobs=[ex.submit(m.render,p,n) for p,n in [(target,'swell'),(dry,'steady'),(solo,'pad')]]
 for job in jobs:job.result()
x,s=sf.read(m.tmp/'pad.wav')
for b in range(4,8):
 a,z=[round((.21+240*j/134)*s) for j in (b,b+1)]
 print(b,round(10*np.log10(np.mean(x[a:z]**2)),1))

def encode(q,name):
 subprocess.run(['ffmpeg','-v','error','-y','-i',str(q),'-b:a','256k',str(m.out/name)],check=True)
clips=[]
for name in ['steady','swell']:
 a,s=sf.read(m.tmp/(name+'.wav'))
 if name=='steady':old=a
 else:
  assert abs(a[8*s:14*s]-old[8*s:14*s]).max()>.01
  assert abs(a[18*s:]-old[18*s:]).max()<1e-5
  prev,_=sf.read(m.tmp/'rise.wav')
  assert abs(a[25*s:]-prev[25*s:]).max()<1e-5
 y=a[round(5.5*s):round(17.1*s)].copy()
 y[:1000]*=np.linspace(0,1,1000)[:,None]
 y[-8000:]*=np.linspace(1,0,8000)[:,None]
 clips.append(np.pad(y,((0,round(.4*s)),(0,0))))
q=m.tmp/'swellPair.wav'
sf.write(q,np.concatenate(clips),s,subtype='PCM_24')
encode(q,'D9-Swell-AB.mp3')
encode(m.tmp/'swell.wav','D9-Swell.mp3')
