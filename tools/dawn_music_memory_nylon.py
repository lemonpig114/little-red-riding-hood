"""Nylon-string performance of the accepted memory D. Keep the melody exactly intact."""
from dawn_music_memory_de import compose,names
from dawn_music_memory import out,m,midi_track,np,mido,sf,levels,subprocess,re
from dawn_music_reaper_instruments import fluid,C
title='D - Your Turn - Nylon'
source=out/(names[0]+'.rpp')
def instrument(keys):
    handle,synth,sfid,_,sig=fluid()
    I=C.c_int;P=C.c_void_p
    assert sig('fluid_synth_program_select',I,P,I,I,I,I)(synth,0,sfid,0,24)==0
    reset=sig('fluid_synth_all_sounds_off',I,P,I)
    start=sig('fluid_synth_noteon',I,P,I,I,I)
    read=sig('fluid_synth_write_float',I,P,I,P,I,I,P,I,I)
    data=[];mapping=[];pos=0
    for layer,v in enumerate([53,83,106]):
        for k in sorted(keys):
            reset(synth,0)
            assert start(synth,0,k,v)==0
            x=np.zeros((32000*3,2),dtype='float32')
            assert read(synth,len(x),x.ctypes.data,0,2,x.ctypes.data,1,2)==0
            peak=abs(x).max()
            assert peak>.0001
            x=x[max(0,np.argmax(abs(x).max(1)>.025*peak)-28):]
            x[-1600:]*=np.linspace(1,0,1600)[:,None]
            x*=min(.86/peak,.22/np.sqrt(np.mean(x[:4800]**2)))
            data.append(x)
            n=len(data)
            mapping.append(f'lengths[{n}]={len(x)}; starts[{n}]={pos}; roots[{n}]={k}; mapped[{128*layer+k}]={n};')
            pos+=len(x)
    sf.write(m.data/'MemoryNylon.wav',np.vstack(data),32000,'PCM_24')
    js=(m.fx/'Piano').read_text().replace('sampled Piano','Nylon - GeneralUser GS').replace('Piano.wav','MemoryNylon.wav')
    js=js[:js.index('lengths[1]')]+'\n'.join(mapping)+'\n'+js[js.index('f=file_open'):]
    js=js.replace('srate*.004','srate*.0015').replace('srate*0.24','srate*0.115').replace('vel<48 ? 0 : vel<79','vel<39 ? 0 : vel<63')
    # Soften the nail transient, especially above the twelfth fret.
    js=js.replace('g=v[6]*min(1,v[8]/(srate*.0015));','''g=v[6]*min(1,v[8]/(srate*.0038));
    g*=1-(.19+.11*(v[1]>=76))*exp(-v[8]/(srate*.026));''')
    js+="""
tone=1-exp(-2*$pi*2850/srate);
bodyL+=tone*(spl0-bodyL); bodyR+=tone*(spl1-bodyR);
spl0=.85*bodyL+.15*spl0; spl1=.85*bodyR+.15*spl1;
"""
    (m.fx/'MemoryNylon').write_text(js)
def build():
    parts,tempos,times=compose(0)
    mf=mido.MidiFile(out/(names[0]+'.mid'))
    for t in mf.tracks[1:3]:
        for event in t:
            if event.type=='program_change':event.program=24
    # Thumb alternates bass; finger notes fall either side of the claps.
    picking=[]
    for bar in range(16):
        q=4*bar
        notes=sorted((t,k) for t,k,d,v in parts[1] if q<=t<q+4)
        bass,lo,hi=[k for t,k in notes[:3]]
        if bar==15:
            line=[(0,bass,3.35,35),(.069,lo,3.28,28),(.145,hi,3.14,26)]
        else:
            fifth=notes[3][1]
            line=[(0,bass,1.89,37),(.54,lo,1.32,23),(1.047,hi,1.05,27),
                  (2.013,fifth,1.55,29),(2.55,lo,1.13,22),(3.04,hi,.78,24)]
            if bar in (1,5,9,13):line.append((1.59,lo,.69,18))
            if bar in (3,7,11,14):line=line[:-1]
            if bar in (1,5,9,13):line[1]=(.54,lo,.93,23)
        picking.extend((q+t,k,d,v) for t,k,d,v in line)
    instrument({k for t,k,d,v in parts[0]+picking})
    track=mf.tracks[2]
    track.clear()
    track.name='Nylon picking'
    track.append(mido.Message('program_change',channel=1,program=24))
    last=0
    for tick,k,v in sorted(ev for t,k,d,v in picking for ev in [(round(t*480),k,v),(round((t+d)*480),k,0)]):
        track.append(mido.Message('note_on' if v else 'note_off',channel=1,note=k,velocity=v,time=tick-last))
        last=tick
    track.append(mido.MetaMessage('end_of_track',time=17*1920-last))
    mf.save(out/(title+'.mid'))
    original=source.read_text(encoding='utf8')
    fields=original.split('  <TRACK\n')
    it=midi_track(track,480,.28,times[-1]+2.9).replace('      MUTE 1 0\n','').replace('MIDI · ','')
    fields[2]=fields[2].split('    <ITEM')[0].replace('NAME "Steps"','NAME "Nylon picking"')+'    <ITEM'+it.split('    <ITEM')[1]+'\n'
    fields[1]=fields[1].replace('E 0 c0 00','E 0 c0 18')
    for i in [1,2]:
        fields[i]=fields[i].replace('Instruments/Piano"','Instruments/MemoryNylon"')
    fields[1]=fields[1].replace('0 76 .035 .075 0','1.35 69 0 .062 0')
    fields[2]=fields[2].replace('-1 39 .015 .085 0','-1.6 47 0 .065 0')
    fields[-1]=fields[-1].replace('0 0 0.29 ','0 0 0.235 ').replace('1 0 0.24 ','1 0 0.195 ')
    text='  <TRACK\n'.join(fields)
    assert text.count('<SOURCE MIDI')==6 and text.count('Instruments/MemoryNylon')==2
    assert re.findall(' E .* 9. .*',fields[1])==re.findall(' E .* 9. .*',original.split('  <TRACK\n')[1])
    p=out/(title+'.rpp')
    p.write_text(text,encoding='utf8')
    m.render(p,'MemoryNylonD')


def deliver():
    wav=m.tmp/'MemoryNylonD.wav'
    meta=(out/'C - Two Hands Credits.txt').read_text(encoding='utf8').split('Sonatina Symphonic Orchestra')[-1]
    credit='Sonatina Symphonic Orchestra'+meta.replace('Hand clap','Nylon guitar and hand clap')
    (out/(title+' Credits.txt')).write_text(credit,encoding='utf8')
    mp3=out/(title+'.mp3')
    lu,pk,_=levels(wav)
    subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(wav),'-af',f'volume={min(-19-lu,-2-pk)}dB','-metadata','title=Your Turn - Nylon','-metadata','comment='+credit,'-b:a','320k',str(mp3)],check=True)
    print('piano / guitar',levels(out/(names[0]+'.mp3')),levels(mp3))
    assert abs(sf.info(mp3).duration-sf.info(out/(names[0]+'.mp3')).duration)<.02
    assert len(mido.MidiFile(out/(title+'.mid')).tracks)==7
if __name__=='__main__':
    build()
    deliver()
