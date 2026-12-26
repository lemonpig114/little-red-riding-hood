"""Build independent REAPER mix editions after dawn_music_reaper_instruments.py."""
from pathlib import Path
import re,os,subprocess,sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
import soundfile as sf
base=Path(__file__).resolve().parents[1]/'exports/dawn/music'
fx=Path(os.environ['APPDATA'])/'REAPER/Effects/RedhoodInstruments'
data=fx.parents[1]/'Data/RedhoodInstruments'
out=base/'REAPER_Mix'
out.mkdir(exist_ok=True)
tmp=Path(os.environ['TEMP'])/'RedhoodMidiChecks'
tmp.mkdir(exist_ok=True)
# Trim, pan, low cut Hz, presence, room
mix={
'钢琴':(0,0,46,.19,.14),'高速钢琴':(-1,.21,155,.24,.13),
'小提琴':(-3,-.36,165,0,.26),'大提琴':(-4,.32,83,0,.22),'中提琴':(-4,.13,145,0,.19),
'电吉他':(-1.6,-.24,112,.18,.09),'电贝斯':(3.6,0,30,.24,0),
'底鼓':(3.3,0,28,.46,.022),'军鼓':(4.6,.04,94,.32,.13),'通鼓':(1.9,.21,47,.13,.16),
'踩镲':(-5.4,-.31,510,0,.09),'吊镲':(-4,.29,400,0,.22),
'钢琴左手':(-2,-.1,44,.06,.21),'钢琴右手':(0,.1,78,.12,.23),
'大鼓':(0,0,31,.12,.12),'定音鼓':(-3,0,40,0,.21),'镲':(-3,.23,440,0,.24),
'竖琴':(-3,-.33,102,.12,.26),'长笛':(-4,.22,210,0,.29),'圆号':(-3,.28,92,0,.25)}
# Reuse samples. Preserve rapid attacks, restore the original 1.22s reverse swell.
def kit():
 x,s=sf.read(data/'Drums.wav')
 t=(fx/'Drums').read_text(encoding='utf8')
 regs=re.findall(r'lengths\[\d+\]=(\d+); starts\[\d+\]=(\d+); roots\[\d+\]=(\d+);',t)
 for size,pos,key in regs:
  if int(key)==57:
   k=next(int(p) for _,p,n in regs if int(n)==49)
   a=x[int(pos):int(pos)+int(size)]
   a[:]=0
   a[:round(1.22*s)]=x[k:k+round(1.22*s)][::-1]
   a[:1200]*=np.linspace(0,1,1200)[:,None]
   a[round(1.22*s)-240:round(1.22*s)]*=np.linspace(1,0,240)[:,None]
 sf.write(data/'KitMix.wav',x,s,subtype='PCM_24')
 (fx/'KitMix').write_text(t.replace('Drums.wav','KitMix.wav').replace('sampled Drums','Stage Kit').replace('srate*.004','srate*.00025').replace('loop(48,','loop(20,').replace('%48','%20'),encoding='utf8')

room="""desc:Redhood Stage
slider1:0<-12,12,.1>Gain (dB)
slider2:50<15,600,1>Low cut (Hz)
slider3:0<0,1,.01>Presence
slider4:0.2<0,0.6,.01>Room
slider5:0<0,1,1>Solo piano ride
@init
a=floor(.0311*srate); b=floor(.0389*srate); c=floor(.0437*srate); d=floor(.0531*srate);
@slider
gain=10^(slider1/20);
hp=1-exp(-2*$pi*slider2/srate);
br=1-exp(-2*$pi*2400/srate);
@block
t=play_position;
ride=slider5*(.24*max(0,min(1,(15-t)/8))+.14*max(0,min(1,(t-63)/2,(74-t)/3)));
@sample
l0+=hp*(spl0-l0); r0+=hp*(spl1-r0);
l=spl0-l0; r=spl1-r0;
l1+=br*(l-l1); r1+=br*(r-r1);
l+=slider3*(l-l1); r+=slider3*(r-r1);
u+=.57*(ia[0]-u); v+=.57*(ib[16384]-v);
w+=.57*(ic[32768]-w); z+=.57*(id[49152]-z);
ia[0]=l+.379*(u+v+w+z);
ib[16384]=r+.379*(u-v+w-z);
ic[32768]=l+.379*(u+v-w-z);
id[49152]=-r+.379*(u-v-w+z);
ia=(ia+1)%a; ib=(ib+1)%b; ic=(ic+1)%c; id=(id+1)%d;
wet=(slider4+ride)*.56;
spl0=gain*(l+wet*(u+w+v)); spl1=gain*(r+wet*(v-z+w));
""".replace('min(1,(t-63)/2,(74-t)/3)','min(1,min((t-63)/2,(74-t)/3))')
master="""desc:Redhood Soft Ceiling
slider1:5<0,12,.1>Drive (dB)
@slider
amp=10^(slider1/20);
@sample
function limit(x) local(y) (
 y=max(0,abs(x)-.56);
 sign(x)*(min(.56,abs(x))+.29*(1-exp(-y/.29)));
);
spl0=limit(spl0*amp);
spl1=limit(spl1*amp);
"""
def part(t,keys):
 delay=0; lines=[]
 for line in t.splitlines():
  if line.startswith('        E '):
   _,delta,msg,*args=line.split()
   delay+=int(delta)
   if msg[0] in '89':
    n,v=map(lambda k:int(k,16),args)
    if n not in keys:continue
    if msg[0]=='9' and v:
     scale,power={35:(110,.65),38:(49,.72),45:(51,.8),42:(13,.75),49:(34,.85),57:(34,.85)}[n]
     args[1]=f'{min(121,round((65 if n in (42,49,57) else 111)*(v/scale)**power)):02x}'
   line='        E '+str(delay)+' '+' '.join([msg,*args])
   delay=0
  lines.append(line)
 return '\n'.join(lines)+'\n'
def build(p):
 import dawn_music_reaper_instruments as inst
 wolf='D9' in p.name
 h,*tracks=p.read_text(encoding='utf8').rsplit('\n>',1)[0].split('  <TRACK\n')
 h+='  <MASTERFXLIST\n    SHOW 0\n    BYPASS 0 0 0\n    <JS "RedhoodInstruments/Ceiling" ""\n      '+('5.9' if wolf else '5.4')+'\n    >\n  >\n'
 original=0
 for t in tracks:
  if '<SOURCE MIDI' not in t:continue
  original+=len(re.findall(r' E \d+ 9.',t))
  name=re.search('NAME "MIDI · (.+)"',t)[1]
  kind=inst.mapping[name]
  t=t.replace('      MUTE 1 0\n','').replace('MIDI · ','')
  groups={'底鼓':[35],'军鼓':[38],'通鼓':[45],'踩镲':[42],'吊镲':[49,57]} if name=='架子鼓' else {name:None}
  for label,keys in groups.items():
   item=part(t,keys).replace(name,label) if keys else t
   if not re.search(r' E \d+ 9.',item):continue
   trim,pan,hp,bright,wet=mix.get(label,(-3,-.14,100,.06,.22))
   if not wolf and keys:trim-=3.8
   if wolf:
    trim+=dict(zip(['底鼓','军鼓','通鼓','踩镲','吊镲','电贝斯'],[2.7,1.6,1,2,.5,1.8])).get(label,0)
   # Leave space after the last release for the room to decay.
   item=re.sub(r'LENGTH ([0-9.]+)',lambda m:'LENGTH '+str(float(m[1])+2.4),item)
   item=re.sub(r'E (\d+) b0 7b 00',lambda m:'E '+str(int(m[1])+2100)+' b0 7b 00',item)
   if not wolf and label=='大鼓':trim-=2
   synth='KitMix' if keys else kind
   h+='  <TRACK\n'+item.replace('    <ITEM',f'''    VOLPAN 1 {pan} -1 -1 1
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/{synth}" ""
      >
      WAK 0 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/Stage" ""
        {trim} {hp} {bright} {wet} {int(label=="钢琴")}
      >
      WAK 0 0
    >
    <ITEM''')
 assert len(re.findall(r' E \d+ 9.',h))==original and 'SOURCE WAVE' not in h
 target=out/(p.stem+' · 混音版.rpp')
 target.write_text(h.rstrip()+'\n>\n',encoding='utf8')
 print(target,original,flush=True)
 return target
def render(p,name=None):
 if not name:name='mixD9' if 'D9' in p.name else 'mixRed'
 s=p.read_text(encoding='utf8').replace('  ZOOM',f'''  RENDER_FILE "{tmp}"
  RENDER_PATTERN {name}
  RENDER_RANGE 1 0 0 0 1000
  <RENDER_CFG
    ZXZhdxgAAA==
  >
  ZOOM''')
 q=tmp/(name+'.rpp')
 q.write_text(s,encoding='utf8')
 subprocess.run([r'D:\Install\reaper\reaper.exe','-newinst','-nosplash','-renderproject',str(q)],check=True,creationflags=0x08000000)
 x,s=sf.read(q.with_suffix('.wav'))
 print(name,len(x)/s,abs(x).max(),np.mean(x**2)**.5,flush=True)
if __name__=='__main__':
 kit()
 (fx/'Stage').write_text(room,encoding='utf8')
 (fx/'Ceiling').write_text(master,encoding='utf8')
 paths=[build(p) for p in (base/'REAPER').glob('*/*.rpp') if p.stem.startswith(('Little','D9'))]
 if '--render' in sys.argv:
  with ThreadPoolExecutor(2) as pool:list(pool.map(render,paths))

def previews():
 # Always create both control renders from the same source score.
 import dawn_music_reaper_instruments as inst
 inst.out=tmp/'baseline'
 src=next((base/'REAPER').glob('*/D9*.rpp'))
 inst.render_project(src)
 render(inst.out/src.relative_to(inst.projects),'baseline')
 project=next(out.glob('D9*.rpp'))
 h,*tracks=project.read_text(encoding='utf8').rsplit('\n>',1)[0].split('  <TRACK\n')
 mute=tmp/'without-kit.rpp'
 mute.write_text(h+''.join('  <TRACK\n'+t for t in tracks if '/KitMix"' not in t).rstrip()+'\n>\n',encoding='utf8')
 render(mute,'mute')
 def encode(p,title):
  subprocess.run(['ffmpeg','-v','error','-y','-i',str(p),'-b:a','256k',str(out/(title+'.mp3'))],check=True)
 def measure(p):
  report=subprocess.run(['ffmpeg','-hide_banner','-i',str(p),'-af','ebur128=peak=true','-f','null','-'],stderr=subprocess.PIPE).stderr
  lu=float(re.findall(rb'I:\s+(-?[0-9.]+) LUFS',report)[-1])
  print(p.name,lu,re.findall(rb'Peak:\s+(-?[0-9.]+) dBFS',report)[-1])
  return lu
 for p,name in [(tmp/'mixD9.wav','D9'),(tmp/'mixRed.wav','Little Red')]:
  measure(p)
  print('end',abs(sf.read(p,start=-320)[0]).max())
  encode(p,name)
 def compare(title,sources,n,match):
  clips=[]
  for i,p in enumerate(sources):
   x,s=sf.read(p)
   assert s==32000
   a=round((104.0906-.04)*s)
   y=x[a:a+round(n*s)].copy()
   y[:640]*=np.linspace(0,1,640)[:,None]
   y[-4800:]*=np.linspace(1,0,4800)[:,None]
   if match:
    q=tmp/f'clip{i}.wav'
    sf.write(q,y,s)
    y*=10**((-18-measure(q))/20)
    sf.write(q,y,s)
    assert abs(measure(q)+18)<.2
   assert abs(y).max()<.99
   clips.append(np.pad(y,((0,round((np.ceil(n)-n)*s)),(0,0))))
  q=tmp/(title+'.wav')
  sf.write(q,np.concatenate(clips),s,subtype='PCM_24')
  encode(q,title)
 compare('D9-ABC',[tmp/'baseline.wav',base/'wolf_band/Wolf_D9_v2.wav',tmp/'mixD9.wav'],10.75,True)
 compare('D9-Drums',[tmp/'mute.wav',tmp/'mixD9.wav'],7.17,False)
if __name__=='__main__' and '--render' in sys.argv and '--preview' in sys.argv:
 previews()
