"""D9 alternate mix. Keep v1 projects and JSFX intact."""
import dawn_music_reaper_mix as m
import dawn_music_reaper_instruments as inst
import numpy as np, soundfile as sf,re,subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
rate=32000
def bank(kind,notes,tag):
 bass=kind=='Bass'
 paths=inst.plucked[kind]
 roots=sorted(set(n for n,l in paths))
 at={n:min(roots,key=lambda k:abs(k-n-12*bass)) for n in notes}
 lookup={}
 waves=[]; lines=[]; pos=0
 for layer in range(3):
  for k in sorted(set(at.values())):
   path=paths[k,layer]
   def read(p):
    x,s=sf.read(p,always_2d=True)
    return inst.resample(x[:s*3],s).mean(axis=1)
   left=read(path)
   root=k-12*bass
   if bass:
    # Estimate tuning from the first four partials of the sustained note.
    y=left[3200:35200]
    z=abs(np.fft.rfft(y*np.hanning(len(y)),rate*8))
    f=440*2**((root-69)/12)
    hz=[]
    for h in range(1,5):
     lo=round(f*h*7.65)
     hz.append((lo+np.argmax(z[lo:round(f*h*8.35)]))/(8*h))
    root+=12*np.log2(np.median(hz)/f)
    right=left
   else:
    right=np.pad(read(Path(str(path).replace('_rr1','_rr2'))),(365,0))
   x=np.column_stack([a[:min(len(left),len(right))] for a in (left,right)])
   x*=.78/np.max(abs(x),axis=0)
   if bass:
    # Blend a rounded, phase-stable fundamental under the picked string.
    t=np.arange(len(x))/rate
    f=440*2**((root-69)/12)
    ph=2*np.pi*f*t
    x=.82*x+(((.085 if f<35 else .205)*np.sin(ph)+.085*np.sin(2*ph))*np.exp(-.92*t)*np.minimum(1,t/.055))[:,None]
   x[-640:]*=np.linspace(1,0,640)[:,None]
   i=len(waves)+1
   lookup[k,layer]=i
   lines.append(f'lengths[{i}]={len(x)}; starts[{i}]={pos}; roots[{i}]={root:.6f};')
   waves.append(x); pos+=len(x)
 for layer in range(3):
  for n,k in at.items():lines.append(f'mapped[{n+layer*128}]={lookup[k,layer]};')
 sf.write(m.data/(tag+'.wav'),np.concatenate(waves),rate,subtype='PCM_24')
 code=inst.engine.replace('<MAP>','\n'.join(lines)).replace('<GATED>','1').replace('<RELEASE>','.034' if bass else '.029')
 code=code.replace('srate*.004','srate*.013' if bass else 'srate*.001')
 (m.fx/tag).write_text(f'desc:Redhood {tag}\noptions:maxmem=33554432\nfilename:0,RedhoodInstruments/{tag}.wav\n'+code,encoding='utf8')

amp="""desc:Redhood Twin Cabinet
slider1:25<1,40,.1>Drive
slider2:-15<-36,0,.1>Output dB
@slider
gain=10^(slider2/20);
hi=1-exp(-2*$pi*115/srate);
mid=1-exp(-2*$pi*830/srate);
upper=1-exp(-2*$pi*2220/srate);
lp=1-exp(-2*$pi*3670/srate);
@sample
function shape(x) (2/(1+exp(-2*x))-1);
function cab(x) instance(low,last,a,b,c,d,e,f,g) local(y) (
 low+=hi*(x-low);
 x=(x-low)*slider1;
 y=.5*shape((last+x)*.5)+.5*shape(x);
 last=x;
 a+=hi*(y-a);
 y-=a;
 b+=mid*(y-b); c+=upper*(y-c);
 y+=1.35*(c-b);
 d+=lp*(y-d); e+=lp*(d-e);
 f+=lp*(e-f);
 g+=.004*(abs(x)-g);
 f*gain*min(1,.35+g);
);
spl0=L.cab(spl0); spl1=R.cab(spl1);
"""
def build():
 p=next(m.out.glob('D9*混音版.rpp'))
 h,*ts=p.read_text(encoding='utf8').rsplit('\n>',1)[0].split('  <TRACK\n')
 (m.fx/'TwinCab').write_text(amp,encoding='utf8')
 for i,t in enumerate(ts):
  for kind,tag in [('Bass','D9Bass'),('Guitar','D9Twin')]:
   if '/'+kind+'"' not in t:continue
   notes=sorted(set(int(n,16) for n in re.findall(r'E \d+ 9. (..) ',t)))
   bank(kind,notes,tag)
   t=t.replace('/'+kind+'"','/'+tag+'"')
   if kind=='Bass':
    t=re.sub('        [^\n]+ 30 0.24 0 0','        2.4 33 0.08 0 0',t)
   else:
    t=t.replace('VOLPAN 1 -0.24','VOLPAN 1 0').replace('-1.6 112 0.18 0.09','0 94 0.12 0.075')
    t=t.replace('      <JS "RedhoodInstruments/Stage"', '''      <JS "RedhoodInstruments/TwinCab" ""
        25 -15
      >
      WAK 0 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/Stage"''')
   ts[i]=t
 target=m.out/'D9 灰狼战斗曲 · 双轨吉他.rpp'
 target.write_text(h+''.join('  <TRACK\n'+t for t in ts).rstrip()+'\n>\n',encoding='utf8')
 def stem(i):
  q=m.tmp/f'stem{i}.rpp'
  q.write_text(h.split('  <MASTERFXLIST')[0]+'  <TRACK\n'+ts[i].rstrip()+'\n>\n',encoding='utf8')
  m.render(q,f'twin{i}')
 with ThreadPoolExecutor(3) as pool:
  tasks=[pool.submit(stem,i) for i in (10,11)]+[pool.submit(m.render,target,'twin')]
  for task in tasks:task.result()
if __name__=='__main__':build()

