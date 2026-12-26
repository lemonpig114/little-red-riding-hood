"""Little Red v6. Rebuild the separate MIDI mix with the local Redhood REAPER banks."""
import re, subprocess, shutil
import soundfile as sf
import numpy as np
import dawn_music_reaper_mix as m

root=m.out/'Little Red Remastered'
root.mkdir(exist_ok=True)
ref=m.base/'full_v6/Little Red.wav'
src=(m.out/'Little Red · 混音版.rpp').read_text(encoding='utf8')
# Absolute trim dB, pan, HP, presence, early reflections, chamber send.
stage={
'钢琴左手':(-1.6,-.08,36,.035,.09,.225),
'钢琴右手':(.45,.045,63,.10,.085,.26),
'竖琴':(-4,-.29,115,.03,.08,.33),
'大提琴':(-3.2,.235,64,0,.06,.28),
'拨弦':(-4,-.19,115,.04,.05,.22),
'中提琴':(-3.7,.135,135,0,.07,.36),
'内声部弦乐':(-4.3,-.08,139,0,.075,.39),
'小提琴':(-3.25,-.26,163,.015,.08,.41),
'长笛':(-4.8,.185,200,0,.06,.39),
'单簧管':(-3.85,-.115,100,.025,.07,.34),
'圆号':(-3.4,.24,88,.015,.09,.39),
'大鼓':(-2.4,0,31,.08,.045,.14),
'定音鼓':(-3.2,.07,40,.02,.08,.29),
'镲':(-3,.20,390,0,.06,.30),
'底鼓':(-.25,0,31,.24,.022,.072),
'军鼓':(-2.55,.035,106,.06,.05,.32),
'通鼓':(-2,.18,55,.065,.065,.25),
'踩镲':(-9.75,-.26,485,.035,.045,.19)}
def build():
    # The original v6 score plays the suspended cymbal backwards on this pickup only.
    drums=(m.fx/'Drums').read_text()
    marker='voice[6]=.205*(vel/100)^1.15; voice[7]=0; voice[8]=0;'
    assert marker in drums
    drums=drums.replace('desc:Redhood sampled Drums','desc:Little Red Suspended Cymbal').replace(marker,marker+"""
      voice[9]=0;
      note==49 && play_position+clock/srate>89 && play_position+clock/srate<90 ? (
        voice[4]=starts[mapped[51+layer*128]];
        voice[9]=floor(1.0189*sample_rate);
        voice[5]=voice[9]-1;
        voice[6]*=1.55;
      );""").replace('pos=v[2];','pos=v[9] ? v[5]-v[2] : v[2];').replace('    spl0+=','    v[9] ? g*=(v[2]/v[9])^1.3*min(1,pos/(.01*sample_rate));\n    spl0+=')
    (m.fx/'LittleRedCymbal').write_text(drums)
    head,*tracks=src.rsplit('\n>',1)[0].split('  <TRACK\n')
    head=head.replace('Instruments/Ceiling','Instruments/D9Ensemble').replace('      5.4\n','      -20 1.35 34 195 6.25 0.85\n')
    sends=[]
    for i,t in enumerate(tracks):
        name=re.search('NAME "(.+)"',t)[1]
        trim,pan,hp,br,wet,send=stage[name]
        if name=='镲':t=t.replace('Instruments/Drums','Instruments/LittleRedCymbal')
        t=re.sub('VOLPAN 1 [^ ]+ ',f'VOLPAN 1 {pan} ',t)
        tracks[i],n=re.subn(r'(<JS "RedhoodInstruments/Stage" ""\n        )[^\n]+',lambda r:r[1]+f'{trim} {hp} {br} {wet} 0',t)
        assert n==1
        sends.append(f"    AUXRECV {i} 0 {send} 0 0 0 0 0 0 -1:U 0 -1 ''")
    room='    NAME "童话厅 · 共享混响"\n    VOLPAN 1 0 -1 -1 1\n'+'\n'.join(sends)+"""
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/D9Chamber" ""
        0 1.36
      >
      WAK 0 0
    >
  >
"""
    def write(p,parts):
        result=head+''.join('  <TRACK\n'+t.rstrip()+'\n' for t in parts)+'>\n'
        items=lambda x:re.findall(r'    <ITEM\n.*?\n    >',x,re.S)
        assert len(items(src))==18 and items(src)==items(result)
        assert src.split('<MASTERFXLIST')[0]==result.split('<MASTERFXLIST')[0]
        assert '<SOURCE WAVE' not in result
        for fx in re.findall(r'<JS "RedhoodInstruments/(.+?)"',result):assert (m.fx/fx).exists()
        p.write_text(result,encoding='utf8')
        return p
    master=write(root/'Little Red Remastered.rpp',tracks+[room])
    dry=write(m.tmp/'redDry.rpp',tracks)
    with m.ThreadPoolExecutor(2) as pool:
        list(pool.map(m.render,[master,dry],['redRemaster','redDry']))
    a,s=sf.read(m.tmp/'redRemaster.wav')
    b,_=sf.read(m.tmp/'redDry.wav')
    print('return relative level',10*np.log10(np.mean((a-b)**2)/np.mean(a**2)))
    assert np.mean((a-b)**2)>1e-7 and abs(a).max()<.91
    shutil.copyfile(m.tmp/'redRemaster.wav',root/'Little Red Remastered.wav')


def levels(path):
    log=subprocess.run(['ffmpeg','-hide_banner','-nostats','-i',str(path),'-af','ebur128=peak=true','-f','null','-'],stderr=subprocess.PIPE,check=True).stderr
    return [float(re.findall(key+rb'\s+(-?[\d.]+)',log)[-1]) for key in (b'I:',b'Peak:',b'LRA:')]

def preview():
    files=[ref,root/'Little Red Remastered.wav']
    target=root/'Little Red Remastered.mp3'
    def encode(path,dest):
        subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(path),'-map_metadata','-1','-b:a','320k',str(dest)],check=True)
    encode(files[1],target)
    for path in files+[target]:print(path.name,levels(path),flush=True)
    clips=[]
    for start in [8.2,41.25,87.9,109.9]:
        takes=[]
        for i,path in enumerate(files):
            x,s=sf.read(path,start=round(start*32000),frames=368000)
            assert s==32000
            x[:1280]*=np.linspace(0,1,1280)[:,None]
            x[-9600:]*=np.linspace(1,0,9600)[:,None]
            tmp=m.tmp/f'redAB{i}.wav'
            sf.write(tmp,x,s,'PCM_24')
            takes.append((x,levels(tmp)))
        goal=min(-18.,*(lu-pk-2 for _,(lu,pk,_) in takes))
        for x,(lu,pk,_) in takes:
            x*=10**((goal-lu)/20)
            assert abs(x).max()<.85
            clips.append(np.pad(x,((0,16000),(0,0))))
    tmp=m.tmp/'redCompare.wav'
    sf.write(tmp,np.vstack(clips),s,'PCM_24')
    dest=root/'Little Red AB.mp3'
    encode(tmp,dest)
    for j in range(8):
        x,s=sf.read(dest,start=32000*12*j,frames=32000*12)
        sf.write(tmp,x,s,'PCM_24')
        level=levels(tmp)
        print(j*12,level,flush=True)
        if j%2:assert abs(previous-level[0])<=.21
        previous=level[0]

if __name__=='__main__':
    build()
    preview()
