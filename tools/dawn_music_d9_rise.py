"""Opening arpeggio lift for D9. Keep the rhythm section and lead on their original grid."""
import dawn_music_reaper_mix as m
import numpy as np, re, soundfile as sf, subprocess
from concurrent.futures import ThreadPoolExecutor
p=next(m.out.glob('D9*双轨吉他.rpp'))
h,*tracks=p.read_text(encoding='utf8').rsplit('\n>',1)[0].split('  <TRACK\n')
piano=tracks[0]
prefix,events=piano.split('        E 0 c0 00\n')
prefix+='        E 0 c0 00\n'
q=0
held={}; keep=[]; fast=[]
for line in events.splitlines():
 if not line.strip().startswith('E '):continue
 _,dt,cmd,k,v=line.split()
 q+=int(dt); k=int(k,16)
 if cmd=='90':held[k]=q,int(v,16)
 if cmd!='80':continue
 t,vel=held.pop(k)
 b=t//3840
 if 4<=b<12 and q-t in (173,278):continue
 # Back off the repeated sub-bass strokes while the electric bass sustains.
 if 4<=b<12 and q-t==636:vel-=10
 if b<4 and q-t==415:vel+=4+b*4
 if b==11 and q-t==226:vel+=17
 keep.append((t,k,vel,q-t))
assert not held
end=q
# Four related chord shapes. The second half of each figure answers the first.
chords=[[47,52,55,59,64,67,71],[43,48,52,55,60,64,67],
        [40,45,48,52,57,60,64],[42,47,51,54,59,63,66]]
for b,c in enumerate([0,1,0,3,0,1,2,3],4):
 tones=chords[c]
 # Accelerate over two bars, arriving exactly on the first full drum downbeat.
 if b==7:continue
 if b==6:
  r=np.arange(40)/40
  starts=np.rint(7680*(1.25*r-.25*r*r)).astype(int)
 elif b==11:starts=np.arange(15)*160
 elif b==10:starts=np.arange(20)*192
 else:starts=np.arange(16)*240
 seq=[0,1,2,3,4,3,2,1] if b<6 else [1,2,3,4,5,4,3,2]
 if b==11:seq=[1,2,3,4,3,2,1,2,3,4,5,4,3,4,5]
 for j,u in enumerate(starts):
  bar=b+u//3840
  notes=chords[3 if bar==7 else c]
  key=notes[seq[j%len(seq)]]
  pos=bar+(u%3840)/3840
  base=np.interp(pos,[4,5,6,7,8,8.01,10,11.625],[44,50,57,65,76,54,62,73])
  vel=round(base+(17 if j%8 in (0,4) else 4 if j%2==0 else -4))
  step=starts[j+1]-u if j+1<len(starts) else (7680 if b==6 else 2400 if b==11 else 3840)-u
  fast.append((int(b*3840+u),key,vel,round(step*.76)))
def track(notes):
 rows=[]
 for t,k,v,d in notes:rows.extend([(t,k,v),(t+d,k,0)])
 result=prefix
 last=0
 for t,k,v in sorted(rows):
  result+=f'        E {t-last} {90 if v else 80} {k:02x} {v:02x}\n'
  last=t
 return result+f'        E {end-last} b0 7b 00\n      >\n    >\n  >\n'
tracks[0]=track(keep)
run=track(fast).replace('"钢琴"','"渐强分解和弦"').replace('VOLPAN 1 0 ','VOLPAN 1 -0.16 ').replace('0 46 0.19 0.14 1','2.7 105 0.26 0.09 0').replace('/Piano"','/D9Run"')
fx=(m.fx/'Piano').read_text(encoding='utf8')
assert all(f'mapped[{k}]=' in fx for t,k,v,d in fast)
assert 'srate*0.24' in fx
(m.fx/'D9Run').write_text(fx.replace('srate*0.24','srate*0.069').replace('sampled Piano','D9 short piano'),encoding='utf8')
tracks.insert(1,run)
target=m.out/'D9 灰狼战斗曲 · 钢琴渐强.rpp'
target.write_text(h+''.join('  <TRACK\n'+t for t in tracks).rstrip()+'\n>\n',encoding='utf8')
stem=m.tmp/'arp.rpp'
stem.write_text(h.split('  <MASTERFXLIST')[0]+'  <TRACK\n'+run.rstrip()+'\n>\n',encoding='utf8')
with ThreadPoolExecutor(2) as pool:
 jobs=[pool.submit(m.render,a,b) for a,b in [(target,'rise'),(stem,'riseSolo')]]
 for j in jobs:j.result()
x,s=sf.read(m.tmp/'riseSolo.wav')
for i in range(4,12):
 a,b=[round((.21+240*j/134)*s) for j in (i,i+1)]
 print(i,round(10*np.log10(np.mean(x[a:b]**2)),1))

def encode(q,name):
 subprocess.run(['ffmpeg','-v','error','-y','-i',str(q),'-b:a','256k',str(m.out/name)],check=True)
encode(m.tmp/'rise.wav','D9-Rise.mp3')
clips=[]
for name in ['twin','rise']:
 a,s=sf.read(m.tmp/(name+'.wav'))
 if name=='twin':old=a
 else:assert abs(a[25*s:]-old[25*s:]).max()<1e-5
 y=a[round(5.5*s):round(23.1*s)].copy()
 y[:1000]*=np.linspace(0,1,1000)[:,None]
 y[-8000:]*=np.linspace(1,0,8000)[:,None]
 clips.append(np.pad(y,((0,round(.4*s)),(0,0))))
q=m.tmp/'risePair.wav'
sf.write(q,np.concatenate(clips),s,subtype='PCM_24')
encode(q,'D9-Rise-AB.mp3')
