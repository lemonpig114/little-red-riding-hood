"""Build MIDI-only REAPER projects with local, polyphonic sampled instruments."""
from pathlib import Path
import ctypes as C
from functools import lru_cache
import os
import re
import numpy as np
import soundfile as sf
import dawn_music_full as orchestra
import dawn_music_wolf_meeting as meeting
from dawn_music_kit import drum

repo=Path(__file__).resolve().parents[1]
projects=repo/'exports/dawn/music/REAPER'
out=projects.parent/'REAPER_MIDI'
resource=Path(os.environ['APPDATA'])/'REAPER'
data=resource/'Data/RedhoodInstruments'
effects=resource/'Effects/RedhoodInstruments'
temp=Path(os.environ['TEMP'])
data.mkdir(parents=True,exist_ok=True)
effects.mkdir(parents=True,exist_ok=True)
rate=32000
libraries=Path(os.environ['LOCALAPPDATA'])/'RedhoodMusic/InstrumentLibraries'
mapping={
    '钢琴':'Piano','高速钢琴':'Piano','钢琴左手':'Piano','钢琴右手':'Piano',
    '弦乐':'Violin','小提琴':'Violin','中提琴':'Viola','内声部弦乐':'Viola',
    '大提琴':'Cello','拨弦':'Pizzicato','竖琴':'Harp','长笛':'Flute',
    '单簧管':'Clarinet','圆号':'Horn','大管':'Bassoon','定音鼓':'Timpani',
    '大鼓':'Drums','架子鼓':'Drums','镲':'Drums','电吉他':'Guitar','电贝斯':'Bass',
}
families={'Violin':'susVib','Viola':'spic','Cello':'susvib','Pizzicato':'pizzT',
          'Harp':'Harp','Flute':'susNV','Clarinet':'susLong','Horn':'sus','Timpani':'Timpani'}

def stereo(z):
    z=np.asarray(z,dtype='float32')
    if z.ndim==1:z=z[:,None]
    return np.repeat(z,2,axis=1) if z.shape[1]==1 else z[:,:2]

def resample(x,source_rate):
    if source_rate==rate:return x
    t=np.arange(0,len(x)-1,source_rate/rate)
    return np.column_stack([np.interp(t,np.arange(len(c)),c) for c in x.T])

@lru_cache(None)
def fluid():
    dll=next((temp/'rh-fluid264').rglob('libfluidsynth*.dll'))
    directory=os.add_dll_directory(str(dll.parent))
    api=C.CDLL(str(dll))
    def sig(name,restype,*arguments):
        f=getattr(api,name)
        f.restype=restype
        f.argtypes=arguments
        return f
    ptr=C.c_void_p
    settings=sig('new_fluid_settings',ptr)()
    sig('fluid_settings_setnum',C.c_int,ptr,C.c_char_p,C.c_double)(settings,b'synth.sample-rate',rate)
    for name in (b'synth.reverb.active',b'synth.chorus.active'):
        sig('fluid_settings_setint',C.c_int,ptr,C.c_char_p,C.c_int)(settings,name,0)
    synth=sig('new_fluid_synth',ptr,ptr)(settings)
    load=sig('fluid_synth_sfload',C.c_int,ptr,C.c_char_p,C.c_int)
    sfid=load(
        synth,os.fsencode(temp/'rh-generaluser/GeneralUser-GS.sf2'),0)
    assert sfid>=0
    avl=libraries/'Red_Zeppelin.sf2'
    kit=load(synth,os.fsencode(avl),0) if avl.exists() else -1
    return directory,synth,sfid,kit,sig

def soundfont(kind,k,v):
    _,synth,sfid,kit,sig=fluid()
    P=C.c_void_p
    I=C.c_int
    channel=9 if kind=='Drums' and kit<0 else 0
    sig('fluid_synth_all_sounds_off',I,P,I)(synth,channel)
    bank,program=(128 if channel==9 else 0,0) if kind=='Drums' else (0,30 if kind=='Guitar' else 33)
    program_select=sig('fluid_synth_program_select',I,P,I,I,I,I)
    if kind!='Drums' or kit<0 or program_select(synth,channel,kit,bank,program)!=0:
        if kind=='Drums':channel,bank=9,128
        assert program_select(synth,channel,sfid,bank,program)==0
    elif k==35:k=36
    sig('fluid_synth_noteon',I,P,I,I,I)(synth,channel,k,v)
    x=np.zeros((rate*3,2),dtype='float32')
    ptr=x.ctypes.data
    sig('fluid_synth_write_float',I,P,I,P,I,I,P,I,I)(synth,len(x),ptr,0,2,ptr,1,2)
    return x

piano={}
for p in (libraries/'Salamander-V3').glob('*.flac'):
    match=re.fullmatch(r'([A-G])(#?)(\d)v(4|8|12)',p.stem)
    if match:
        name,accidental,octave,layer=match.groups()
        key=12*(int(octave)+1)+'C D EF G A B'.index(name)+bool(accidental)
        piano[key,int(layer)]=p

plucked={}
for kind,folder,sub,dynamics in [
    ('Guitar','Emilyguitar/Emilyguitar','notes',('p','mf','f')),
    ('Bass','Growlybass/Growlybass','sustain',('p','f','ff'))]:
    regions={}
    for path in (libraries/folder/sub).glob('*.wav'):
        match=re.fullmatch(r'([a-g])([#sb]?)(\d)_([a-z]+)_rr1',path.stem)
        if match:
            note,sharp,octave,layer=match.groups()
            if layer in dynamics:
                key=12*(int(octave)+1)+'c d ef g a b'.index(note)+{'':0,'b':-1,'#':1,'s':1}[sharp]
                regions[key,dynamics.index(layer)]=path
    if regions:plucked[kind]=regions

def sample(kind,n,layer):
    if kind=='Piano':
        x,s=sf.read(piano[n,[4,8,12][layer]],dtype='float32',always_2d=True)
        return resample(x[:s*5],s)
    if kind=='Bassoon':
        return meeting.source(n,False)[:rate*4]
    if kind in plucked:
        x,s=sf.read(plucked[kind][n,layer],dtype='float32',always_2d=True)
        x=resample(x[:s*4],s)
        if kind=='Guitar':
            crest=np.max(np.abs(x))
            x=np.tanh(3.1*x/max(crest,1e-6))
            hz=np.fft.rfftfreq(len(x),1/rate)
            cabinet=(1-np.exp(-(hz/92)**2))/(1+(hz/4200)**4)
            x=np.fft.irfft(np.fft.rfft(x,axis=0)*cabinet[:,None],n=len(x),axis=0)
        return x
    if kind=='Drums' and not (libraries/'Red_Zeppelin.sf2').exists() and n in (38,45):
        return drum(n,layer%2)
    if kind=='Drums' and n in (49,51,57):
        return orchestra.source('susp',51 if n!=57 else 49)[:rate*3]
    if kind in ('Guitar','Bass','Drums'):
        return soundfont(kind,n,[52,81,111][layer])
    return orchestra.source(families[kind],n)[:rate*4]

engine="""
@init
ext_noinit=1;
lengths=0; starts=256; roots=512; mapped=768;
voices=2048; queue=4096; bank=8192;
<MAP>
f=file_open(0);
f>=0 ? (
  channels=0; sample_rate=0;
  file_riff(f,channels,sample_rate);
  file_mem(f,bank,file_avail(f));
  file_close(f);
);
@block
count=0; idx=0; clock=0;
while(midirecv(offset,msg,note,vel)) (
  type=msg & $xF0;
  (type==$x90 || type==$x80 || (type==$xB0 && note>=120)) && count<256 ? (
    evt=queue+count*4;
    evt[0]=offset; evt[1]=type; evt[2]=note; evt[3]=vel;
    count+=1;
  );
);
@sample
while(idx<count && queue[idx*4]<=clock) (
  evt=queue+idx*4; type=evt[1]; note=evt[2]; vel=evt[3];
  type==$x90 && vel>0 && channels==2 ? (
    layer=vel<48 ? 0 : vel<79 ? 1 : 2;
    reg=mapped[note+layer*128];
    lengths[reg]>1 ? (
      voice=voices+slot*10; slot=(slot+1)%48;
      voice[0]=1; voice[1]=note; voice[2]=0;
      voice[3]=sample_rate/srate*2^((note-roots[reg])/12);
      voice[4]=starts[reg]; voice[5]=lengths[reg]-1;
      voice[6]=.205*(vel/100)^1.15; voice[7]=0; voice[8]=0;
    );
  ) : (
    v=voices;
    loop(48,
      v[0] && (type==$xB0 || (v[1]==note && <GATED>)) ? v[7]=1;
      v+=10;
    );
  );
  idx+=1;
);
clock+=1;
spl0=0; spl1=0;
v=voices;
loop(48,
  v[0] ? (
    pos=v[2]; ix=floor(pos); frac=pos-ix; p=bank+2*(ix+v[4]);
    v[7] ? v[6]*=exp(-1/(srate*<RELEASE>));
    v[8]+=1;
    g=v[6]*min(1,v[8]/(srate*.004));
    spl0+=(p[0]+frac*(p[2]-p[0]))*g;
    spl1+=(p[1]+frac*(p[3]-p[1]))*g;
    v[2]+=v[3];
    v[2]>=v[5] || v[6]<.0001 ? v[0]=0;
  );
  v+=10;
);
"""

def build_instrument(kind,keys):
    drums=kind in ('Drums','Timpani')
    layered=kind in ('Piano','Guitar','Bass','Drums')
    if kind=='Piano':
        roots=sorted(n for n,layer in piano if layer==4 and (n,8) in piano and (n,12) in piano)
        assert len(roots)>=10,roots
    elif kind=='Bassoon':roots=sorted(meeting.bank['sus'])
    elif kind in plucked:
        regions=plucked[kind]
        roots=sorted(n for n,layer in regions if layer==0 and (n,1) in regions and (n,2) in regions)
        assert len(roots)>=4,(kind,roots)
    elif kind in families and not drums:roots=sorted(orchestra.bank[families[kind]])
    elif drums:roots=sorted(keys)
    else:roots=sorted(set(round(n/3)*3 for n in keys))
    def closest(n):
        target=n+12 if kind=='Bass' and n<min(roots) else n
        return min(roots,key=lambda r:abs(r-target))
    assignments={n:closest(n) for n in keys}
    roots=sorted(set(assignments.values()))
    chunks,lines,lookup=[],[],{}
    pos=0
    for layer in range(3 if layered else 1):
        for key in roots:
            x=stereo(sample(kind,key,layer))
            peak=np.max(abs(x))
            assert peak>1e-5,(kind,key)
            x*=.78/peak
            tail=min(len(x),640)
            x[-tail:]*=np.linspace(1,0,tail)[:,None]
            i=len(chunks)+1
            assert i<256
            lookup[key,layer]=i
            lines.append(f'lengths[{i}]={len(x)}; starts[{i}]={pos}; roots[{i}]={key};')
            chunks.append(x)
            pos+=len(x)
    for layer in range(3):
        for note in keys:
            k=assignments[note]
            lines.append(f'mapped[{note+128*layer}]={lookup[k,layer if layered else 0]};')
    relative=f'RedhoodInstruments/{kind}.wav'
    sf.write(resource/'Data'/relative,np.concatenate(chunks),rate,subtype='PCM_24')
    fx=engine.replace('<MAP>','\n'.join(lines)).replace('<GATED>','0' if drums else '1')
    fx=fx.replace('<RELEASE>',str(.24 if kind in ['Cello','Violin','Viola','Piano'] else .11))
    (effects/kind).write_text(f'desc:Redhood sampled {kind}\noptions:maxmem=33554432\nfilename:0,{relative}\n'+fx,encoding='utf-8')
    print(kind,len(chunks),round(pos/rate,1),flush=True)

def render_project(source):
    txt=source.read_text(encoding='utf-8')
    head,*tracks=txt.rsplit('\n>',1)[0].split('  <TRACK\n')
    tracks=[t for t in tracks if '<SOURCE MIDI' in t]
    output=[]
    for track in tracks:
        name=re.search(r'NAME "MIDI · (.+)"',track)[1]
        kind=mapping[name]
        lines=track.replace('      MUTE 1 0\n','').replace('NAME "MIDI · ','NAME "',1)
        fx=f'''    VOLPAN {0.68 if len(tracks)>10 else 0.78} 0 -1 -1 1
    <FXCHAIN
      SHOW 0
      LASTSEL 0
      DOCKED 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/{kind}" ""
      >
      WAK 0 0
    >
'''
        lines=lines.replace('    <ITEM',fx+'    <ITEM',1)
        output.append('  <TRACK\n'+lines)
    path=out/source.relative_to(projects)
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(head+''.join(output).rstrip()+'\n>\n',encoding='utf-8')
    assert '<SOURCE WAVE' not in path.read_text(encoding='utf-8')
    print(path.stem,len(output),'live instrument tracks',flush=True)

if __name__=='__main__':
    sources=sorted(projects.rglob('*.rpp'))
    needed={}
    for source in sources:
        for track in source.read_text(encoding='utf-8').split('  <TRACK\n')[1:]:
            name=re.search(r'NAME "MIDI · (.+)"',track)
            if not name:continue
            keys=needed.setdefault(mapping[name[1]],set())
            keys.update(int(k,16) for k in re.findall(r'(?m)^        E \d+ 9[0-9a-f] ([0-9a-f]{2}) [0-9a-f]{2}$',track))
    for kind,keys in needed.items():build_instrument(kind,keys)
    for source in sources:render_project(source)
