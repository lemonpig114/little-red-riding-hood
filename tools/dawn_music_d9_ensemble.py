"""Mix-only revision of D9. The Impact project remains the MIDI source of truth."""
import re,subprocess
from concurrent.futures import ThreadPoolExecutor
import numpy as np,soundfile as sf
import dawn_music_reaper_mix as m
source=next(m.out.glob('D9*鼓组重音.rpp'))
original=source.read_text(encoding='utf8')
head,*tracks=original.rsplit('\n>',1)[0].split('  <TRACK\n')
# Stereo early reflections into four damped feedback delays, wet only.
room="""desc:Redhood D9 Shared Chamber
slider1:0<-20,6,.1>Return dB
slider2:0.86<0.4,1.6,.01>Decay seconds
@init
a=floor(.0313*srate); b=floor(.0379*srate);
c=floor(.0431*srate); d=floor(.0509*srate);
cut=1-exp(-2*$pi*205/srate);
damp=1-exp(-2*$pi*4100/srate);
j1=floor(.0173*srate); j2=floor(.0237*srate); j3=floor(.0299*srate);
@slider
gain=10^(slider1/20);
fb=.5*10^(-.1224/slider2);
@sample
ll+=cut*(spl0-ll); rr+=cut*(spl1-rr);
p[0]=spl0-ll; p[16384]=spl1-rr;
m1=(p+16384-j1)%16384; m2=(p+16384-j2)%16384; m3=(p+16384-j3)%16384;
l=m1[0]+.52*m2[16384]-.37*m3[0];
r=m2[16384]+.57*m1[0]-.41*m3[16384];
p=(p+1)%16384;
u+=damp*(ia[32768]-u); v+=damp*(ib[49152]-v);
w+=damp*(ic[65536]-w); z+=damp*(id[81920]-z);
ia[32768]=l+fb*(u+v+w+z);
ib[49152]=r+fb*(u-v+w-z);
ic[65536]=r+fb*(u+v-w-z);
id[81920]=-l+fb*(u-v-w+z);
ia=(ia+1)%a; ib=(ib+1)%b; ic=(ic+1)%c; id=(id+1)%d;
spl0=gain*(.32*l+.31*(u+w-z)); spl1=gain*(.32*r+.31*(v-z+w));
"""
bus="""desc:Redhood D9 Ensemble
slider1:-21<-36,-10,.1>Threshold dB
slider2:1.4<1,4,.05>Ratio
slider3:26<4,60,1>Attack ms
slider4:145<60,400,1>Release ms
slider5:6.65<0,12,.1>Makeup dB
slider6:1.5<0,4,.1>Presence reduction dB
@init
side=1-exp(-2*$pi*88/srate);
rms=1-exp(-1/(.012*srate));
mid=1-exp(-2*$pi*1250/srate);
top=1-exp(-2*$pi*5250/srate);
@slider
att=1-exp(-1000/(slider3*srate));
rel=1-exp(-1000/(slider4*srate));
depth=(1-10^(-slider6/20))*1.6;
@sample
function tone(x) instance(a,b) (
 a+=mid*(x-a); b+=top*(x-b);
 x-depth*(b-a);
);
function sat(x) ( .885*(2/(1+exp(-2*x/.885))-1); );
l=Lch.tone(spl0); r=Rch.tone(spl1);
dl+=side*(l-dl); dr+=side*(r-dr);
env+=rms*(.5*((l-dl)*(l-dl)+(r-dr)*(r-dr))-env);
over=10*log10(max(.000000000001,env))-slider1;
knee=over < -3 ? 0 : over>3 ? over : (over+3)*(over+3)/12;
target=knee*(1-1/slider2);
gr+=(target>gr ? att : rel)*(target-gr);
gain=10^((slider5-gr)/20);
spl0=sat(l*gain); spl1=sat(r*gain);
"""
for tag,code in [('D9Chamber',room),('D9Ensemble',bus)]:
 (m.fx/tag).write_text(code,encoding='utf8')
head=head.replace('RedhoodInstruments/Ceiling','RedhoodInstruments/D9Ensemble').replace('      5.9\n','      -21 1.4 26 145 6.65 1.5\n')
# Track name, trim delta, local ambience, presence, post-fader send.
settings=[
 ('钢琴',0,.07,.15,.165),('渐强分解和弦',.45,.045,.32,.036),('高速钢琴',.85,.05,.35,.045),
 ('小提琴',-.55,.07,0,.35),('大提琴',-.35,.065,0,.28),('中提琴',-.4,.065,0,.32),
 ('底鼓',0,.01,.32,.047),('军鼓',-.35,.035,.2,.26),('通鼓',-.25,.04,.1,.235),
 ('踩镲',.4,.03,.18,.13),('吊镲',.1,.06,.05,.24),('电贝斯',.3,0,.04,.045),
 ('电吉他',-.75,.04,.025,.265),('低音吉他长音',0,.06,0,.22)]
returns=[]
assert len(tracks)==len(settings)
for i,(name,delta,wet,bright,send) in enumerate(settings):
 assert f'NAME "{name}"' in tracks[i]
 def stage(match):
  trim,hp,_,_,ride=match[2].split()
  return match[1]+f'{float(trim)+delta:.3f} {hp} {bright} {wet} {ride}'
 tracks[i],count=re.subn(r'(<JS "RedhoodInstruments/Stage" ""\n        )([^\n]+)',stage,tracks[i])
 assert count==1
 returns.append(f'    AUXRECV {i} 0 {send} 0 0 0 0 0 0 -1:U 0 -1 \'\'')
chamber='    NAME "共享空间"\n    VOLPAN 1 0 -1 -1 1\n'+'\n'.join(returns)+'''
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/D9Chamber" ""
        0 0.86
      >
      WAK 0 0
    >
  >
'''
def project(path,parts):
 text=head+''.join('  <TRACK\n'+t.rstrip()+'\n' for t in parts)+'>\n'
 assert text.count('\n  <TRACK\n')==len(parts)
 assert text.count('<SOURCE MIDI')==14 and '<SOURCE WAVE' not in text
 items=lambda x:re.findall(r'    <ITEM\n.*?\n    >',x,re.S)
 assert len(items(text))==14 and items(text)==items(original)
 assert text.split('  <MASTERFXLIST')[0]==original.split('  <MASTERFXLIST')[0]
 path.write_text(text,encoding='utf8')
 return path
target=project(m.out/'D9 灰狼战斗曲 · 融合混音.rpp',tracks+[chamber])
if __name__=='__main__':
 dry=project(m.tmp/'dryControl.rpp',tracks)
 with ThreadPoolExecutor(2) as pool:
  tasks=[pool.submit(m.render,p,n) for p,n in [(target,'ensemble'),(dry,'noChamber')]]
  for task in tasks:task.result()
 a,s=sf.read(m.tmp/'ensemble.wav')
 b,_=sf.read(m.tmp/'noChamber.wav')
 for start in (8,50,84,104):
  sl=slice(start*s,(start+7)*s)
  print(start,'room delta dB',10*np.log10(np.mean((a[sl]-b[sl])**2)/np.mean(a[sl]**2)))
 assert np.mean((a-b)**2)>1e-7 and abs(a).max()<.91


