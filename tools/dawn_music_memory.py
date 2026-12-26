"""Two independent 16-bar memory sketches. Requires the existing local REAPER banks."""
from pathlib import Path
import re,subprocess,shutil
import mido
import numpy as np
import soundfile as sf
import dawn_music_reaper_mix as m
from dawn_music_reaper_collection import midi_track
from dawn_music_red_remaster import levels
from dawn_music_phrases import title_phrases
out=m.base/'memory'
out.mkdir(exist_ok=True)
labels=['A - In the Sunlight','B - Grandmas Lullaby']
G=(43,55,59); GB=(47,55,62); C=(48,55,64); D=(50,54,57)
Am=(45,55,60); Em=(40,55,59); DF=(42,57,62); D7=(38,54,60)
# Bar-relative time, key, touch. Duration is shaped by the next note.
call=[(t,k,v) for t,k,d,v in title_phrases(8)[0][:4]]
a1=call+[(4.53,81,.23),(4.79,79,.22),(5.06,76,.32),(6.03,74,.34),(7.04,69,.26),(7.53,71,.27),(8.02,74,.33),(9.04,71,.35),(11.47,69,.19)]
a2=call+[(4.52,78,.24),(5.03,76,.32),(5.55,71,.22),(6,72,.37),(7.54,71,.25),(8.04,69,.29),(9,74,.36),(10.57,71,.25),(11.05,69,.23)]
a3=call+[(4.52,78,.24),(5.05,79,.29),(5.54,81,.31),(6.06,83,.36),(7.54,81,.24),(7.81,79,.20),(8.06,76,.32),(9.04,74,.33),(10.54,69,.21),(11.06,74,.26)]
a4=[(0,76,.36),(1.52,74,.24),(2.03,72,.27),(3.02,71,.33),(4.04,67,.23),(5.02,71,.27),(6.05,69,.30),(7.55,66,.21),(8.05,69,.22),(9.04,67,.31)]
# The answering tune circles a held note, then falls back in two steps.
home=[(0,67,.33),(.54,71,.25),(1.03,74,.42),(2.53,71,.24),(3.02,69,.34),(4.05,67,.29),(5.04,64,.26)]
b1=home+[(6.03,67,.36),(7.05,64,.26),(7.57,67,.22),(8.04,69,.27),(9.04,71,.35)]
b2=home+[(6.04,67,.34),(7.05,64,.25),(8.03,60,.24),(9.01,62,.34),(10.57,66,.21),(11.05,69,.25)]
b3=home[:4]+[(3.03,76,.41),(4.52,74,.26),(5.02,71,.28),(6,72,.35),(7.05,71,.27),(7.57,69,.23),(8.06,67,.27),(9.04,69,.34),(11.03,62,.20)]
b4=home+[(6.04,62,.30),(7.55,64,.24),(8.03,66,.26),(9.04,67,.32)]
def score(n):
    chords=([G,C,D,GB,C,GB,Am,D7,G,C,Em,DF,C,GB,D7,G] if n==0 else
            [G,Em,C,GB,G,Em,Am,D7,G,Em,C,D,G,Em,D7,G])
    phrases=[a1,a2,a3,a4] if not n else [b1,b2,b3,b4]
    # Same pulse and slight cadential easing for a direct comparison.
    tempos=[76,77,77,74,76,78,77,72,77,79,78,74,76,74,70,64]
    times=np.cumsum([.28]+[180./v for v in tempos])
    def at(q):
        if q<0:return .28+q*60/76
        return np.interp(q,np.arange(17)*3,times)
    notes=[[],[],[],[]]
    def add(i,q,k,d,v):
        notes[i].append((q,k,d,round(v)))
    for j,phrase in enumerate(phrases):
        for z,(t,k,v) in enumerate(phrase):
            interval=phrase[z+1][0]-t if z+1<len(phrase) else 12-t
            length=min(interval*.98,2.14 if j<3 else 2.87)
            add(0,12*j+t+.018,k,length,(16+v*123)*[.97,.92,1,.86][j])
    for b,(bass,lo,hi) in enumerate(chords):
        q=b*3
        vol=[.90,.83,.99,.76][b//4]
        add(1,q,bass,2.81,35*vol)
        if b==15:
            add(1,q+.058,lo,2.75,19);add(1,q+.115,hi,2.67,17);continue
        if n==0:
            for t,u in [(1.045,19),(2.021,15)]:
                add(1,q+t,lo,.92,u*vol)
                if t<2 or b%4 not in (1,3):add(1,q+t+.027,hi,.87,(u-2)*vol)
        else:
            add(1,q+.965,lo,1.68,21*vol)
            add(1,q+1.51,hi,1.22,17*vol)
            if b%4 in (0,2):add(1,q+2.08,lo-12,.74,13*vol)
        if 7<b<15:
            add(2,q+.02,bass if bass<48 else bass-12,2.68,[14,17,18,13,15,12,11][b-8])
    echoes=([(9.64,67,1.26),(11,66,.79),(21,66,1.36),(22.55,69,1.19),(24,71,2.75),(27,67,2.6),(30,64,2.8),(33,66,1.94),(36,67,2.62),(39,62,2.23)] if not n else
            [(10.06,67,.78),(11,62,.83),(21,66,1.4),(22.54,69,1.13),(24,71,2.78),(27,67,2.74),(30,64,2.69),(33,66,1.85),(34.96,69,.84),(36,67,.49),(36.53,71,.47),(37.04,74,1.36),(38.55,71,.4),(39.03,69,.92),(40.04,67,.88),(41.02,64,.7)])
    for q,k,d in echoes:add(3,q,k,d,17 if q<24 or q>=36 else 20)
    return notes,tempos,times
def build(n):
    render_score(*score(n),labels[n],'Memory'+str(n))

def render_score(notes,tempos,times,title,render_id,meter=3,extra=()):
    endtick=round((len(tempos)+1)*meter*480)
    mf=mido.MidiFile(ticks_per_beat=480)
    meta=mf.add_track('Tempo')
    meta.append(mido.MetaMessage('time_signature',numerator=meter))
    for b,bpm in enumerate(tempos):
        meta.append(mido.MetaMessage('set_tempo',tempo=mido.bpm2tempo(bpm),time=meter*480 if b else 0))
    output=f'''<REAPER_PROJECT 0.1 "7.86/win64" 0
  TEMPO {tempos[0]} {meter} 4
  ZOOM 24 0 0
  MASTER_VOLUME 1 0 -1 -1 1
  SAMPLERATE 32000 1 0
  <TEMPOENVEX
    ACT 1 -1
    PT 0 {tempos[0]} 1 {262144+meter} 0 1
'''+''.join(f'    PT {times[i]:.10f} {b} 1\n' for i,b in enumerate(tempos) if i)+'''  >
  <MASTERFXLIST
    SHOW 0
    BYPASS 0 0 0
    <JS "RedhoodInstruments/Ceiling" ""
      6.6
    >
  >
'''
    returns=[]
    for i,(inst,label,program,pan,params,send) in enumerate([
        ('Piano','Melody',0,.035,'0 76 .035 .075 0',.29),
        ('Piano','Waltz' if meter==3 else 'Steps',0,-.09,'-1 39 .015 .085 0',.24),
        ('LR3Celli','Celli',42,.18,'-4.8 60 0 .07 0',.34),
        ('LR3Clarinet','Clarinet',71,-.18,'-5.5 110 0 .06 0',.37),*extra]):
        ch=9 if inst in ("KitMix","MemoryClap") else i
        track=mf.add_track(label)
        if ch!=9:track.append(mido.Message('program_change',program=program,channel=ch))
        events=[]
        for q,k,d,v in notes[i]:
            events.extend([(round(q*480),k,v),(round((q+d)*480),k,0)])
        last=0
        for tick,k,v in sorted(events):
            track.append(mido.Message('note_on' if v else 'note_off',channel=ch,note=k,velocity=v,time=tick-last))
            last=tick
        track.append(mido.MetaMessage('end_of_track',time=endtick-last))
        t=midi_track(track,480,.28,times[-1]+2.9).replace('      MUTE 1 0\n','').replace('MIDI · ','')
        t=t.replace('    <ITEM',f'''    VOLPAN 1 {pan} -1 -1 1
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/{inst}" ""
      >
      WAK 0 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/Stage" ""
        {params}
      >
      WAK 0 0
    >
    <ITEM''')
        output+=t+'\n'
        returns.append(f"    AUXRECV {i} 0 {send} 0 0 0 0 0 0 -1:U 0 -1 ''")
    output+='  <TRACK\n    NAME "Room"\n    VOLPAN 1 0 -1 -1 1\n'+'\n'.join(returns)+'''
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/D9Chamber" ""
        0 1.36
      >
      WAK 0 0
    >
  >
>
'''
    p=out/(title+'.rpp')
    p.write_text(output,encoding='utf8')
    mf.save(p.with_suffix('.mid'))
    m.render(p,render_id)
def deliver():
    credit=('Salamander Grand Piano by Alexander Holm (CC BY 3.0 https://creativecommons.org/licenses/by/3.0/), sampled and mixed. '
            'Sonatina Symphonic Orchestra by Mattias Westlund and contributors, https://github.com/peastman/sso '
            '(CC Sampling Plus 1.0 https://creativecommons.org/licenses/sampling+/1.0/). Resampled, shaped and mixed.')
    (out/'Credits.txt').write_text(credit,encoding='utf8')
    for i,label in enumerate(labels):
        p=m.tmp/f'Memory{i}.wav'
        lu,pk,_=levels(p)
        gain=min(-19-lu,-2-pk)
        mp3=out/(label+'.mp3')
        subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(p),'-af',f'volume={gain}dB','-metadata','comment='+credit,'-metadata','title='+label,'-b:a','320k',str(mp3)],check=True)
        print(label,levels(mp3))
        assert len(mido.MidiFile(out/(label+'.mid')).tracks)==5
        assert (out/(label+'.rpp')).read_text(encoding='utf8').count('<SOURCE MIDI')==4

if __name__=='__main__':
    with m.ThreadPoolExecutor(2) as pool:list(pool.map(build,[0,1]))
    deliver()
