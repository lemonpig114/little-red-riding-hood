"""A shared pickup joins the grandmother's lilt to Little Red's title call."""
from dawn_music_memory import *
from dawn_music_reaper_instruments import fluid,C as ct
title='C - Two Hands'
def claps():
    _,synth,sfid,_,sig=fluid()
    I=ct.c_int;P=ct.c_void_p
    assert sig('fluid_synth_program_select',I,P,I,I,I,I)(synth,9,sfid,128,0)==0
    sig('fluid_synth_noteon',I,P,I,I,I)(synth,9,39,87)
    x=np.zeros((32000,2),dtype='float32')
    sig('fluid_synth_write_float',I,P,I,P,I,I,P,I,I)(synth,len(x),x.ctypes.data,0,2,x.ctypes.data,1,2)
    assert abs(x).max()>.001
    x=x[max(0,np.argmax(abs(x).max(axis=1)>.05*abs(x).max())-16):]
    sf.write(m.data/'MemoryClap.wav',.77*x/abs(x).max(),32000,'PCM_24')
    fx=(m.fx/'KitMix').read_text().replace('KitMix.wav','MemoryClap.wav').replace('Stage Kit','Memory Clap')
    fx=fx[:fx.index('lengths[1]')]+f'lengths[1]={len(x)}; starts[1]=0; roots[1]=39; mapped[39]=1; mapped[167]=1; mapped[295]=1;\n'+fx[fx.index('f=file_open'):]
    fx=fx.replace('sample_rate/srate*2^','(1+.014*sin(slot*4.7))*sample_rate/srate*2^')
    (m.fx/'MemoryClap').write_text(fx)

def compose():
    notes=[[] for _ in range(6)]
    def put(i,q,k,d,v):notes[i].append((q,k,d,round(v)))
    # Two half-bar calls overlap on the last note of the first.
    hook=[(0,67),(.52,71),(1,74),(1.77,71),(2.52,76),(3.52,76)]
    up=[(0,79),(1.52,81),(1.77,79),(2,76),(2.53,74),(3,71),(3.53,67)]
    turn=[(0,72),(.53,71),(1,69),(1.78,67),(2.52,69),(3,71),(3.52,72)]
    skip=[(0,74),(.76,69),(1.53,71),(2,74),(3.04,69),(3.53,66)]
    reach=[(0,79),(1.53,78),(2,79),(2.54,81),(3,83)]
    reply=[(0,81),(.51,79),(1,76),(2,72),(2.76,71),(3.51,69)]
    openend=[(0,74),(1.52,69),(2,66),(3,62)]
    little=[(0,71),(1,76),(2.53,76),(3,79)]
    arc=[(0,81),(.26,79),(.53,78),(1,74),(2,76),(3.5,71)]
    hug=[(0,72),(.54,76),(1,79),(2,76),(2.52,74),(3,72)]
    answer=[(0,71),(.54,74),(1,79),(2,74),(2.77,71),(3.5,67)]
    step=[(0,69),(.54,72),(1,76),(1.76,74),(2.52,72),(3,69)]
    back=[(0,74),(1,69),(1.54,71),(2,74),(3.52,66)]
    cadence=[(0,69),(.54,67),(1,66),(1.75,62),(2.54,64),(3,66)]
    tune=[hook,up,turn,skip,hook,reach,reply,openend,little,arc,hug,answer,step,back,hook,up,turn,skip,cadence,[(0,67)]]
    chords=[G,Em,C,D,G,Em,Am,D,Em,D,C,GB,Am,D,G,Em,C,D,D7,G]
    for b,line in enumerate(tune):
        q=4*b
        for j,(t,k) in enumerate(line):
            span=(line[j+1][0] if j+1<len(line) else 4)-t
            short=span<.8 and (j==0 or t%1>.4 or b in (0,2,3,4,12,14,16,17))
            d=span*(.56 if short else .93)
            v=(64 if j==0 else 67 if t==1 else 45 if span<.4 else 52 if short else 57)
            if b in (1,5,15) and j==0:v=71
            put(0,q+t+.014,k,d,v*(.92 if b>=18 else .98 if b<8 else .93 if b<14 else 1.04))
        bass,lo,hi=chords[b]
        if b==19:
            for j,k in enumerate([bass,lo,hi,62]):put(1,q+.03*j,k,3.57,32-4*j)
            break
        put(1,q,bass,1.63,36)
        put(1,q+2,lo if bass==47 else bass+7 if bass!=50 else 45,.81,24)
        for t in (1.025,3.02):
            put(1,q+t,lo,.4,21 if t<2 else 18)
            put(1,q+t+.02,hi,.44,20 if t<2 else 17)
        if 4<=b<18:put(2,q+.012,bass if bass<48 else bass-12,3.7,14 if b<8 else 17)
        if b<18:
            for t,v in [(1,41),(3,36)]:
                if b in (7,13) and t==3:continue
                weight=.48 if 8<=b<12 else .82 if b<2 else 1.09 if b>=14 else 1
                put(4,q+t+.012+.009*np.sin(q+t),39,.18,v*weight)
            if b>=2:
                put(5,q,35,.13,24 if 8<=b<12 else 32)
                if b not in (7,13) and not 8<=b<12:put(5,q+2,35,.15,21)
                if b in (3,6,12,13,15,16,17):put(5,q+3.52,42,.12,16)
    for b,events in [(3,[(1,66,.48),(1.54,69,.45),(2,74,1.37)]),(5,[(0,67,1.8),(2,71,1.79)]),
        (6,[(0,72,1.7),(2,69,1.5)]),(7,[(0,66,1.16),(1.52,62,.44),(2,66,.76)]),
        (8,[(0,67,.5),(.52,71,.44),(1,74,.7),(1.76,71,1.69)]),(9,[(0,69,1.75),(2,66,1.4)]),
        (10,[(0,67,2.7)]),(11,[(0,67,1.98),(2.5,62,1)]),(12,[(0,64,1.9),(2,67,1.35)]),
        (13,[(0,66,1.9),(2,69,1.53)]),(14,[(0,71,1.83),(2,67,1.72)]),(15,[(0,71,2.7)]),
        (16,[(0,67,1.54),(2,64,1.5)]),(17,[(0,66,1.6),(2,69,1.52)])]:
        for t,k,d in events:put(3,b*4+t+.018,k,d,26 if b in (3,8) else 19)
    tempos=[108,108,110,110,110,110,110,106,104,104,106,106,108,110,112,112,112,110,102,90]
    return notes,tempos,np.cumsum([.28]+[240/b for b in tempos])
if __name__=='__main__':
    claps()
    render_score(*compose(),title,'MemoryC',4,[('MemoryClap','Handclaps',0,.08,'-5.6 175 .035 .03 0',.24),('KitMix','Footsteps',0,0,'-3 52 0 .02 0',.085)])


    wav=m.tmp/'MemoryC.wav'
    credit=(out/'Credits.txt').read_text(encoding='utf8')+' Hand clap from GeneralUser GS by S. Christian Collins, drum kit uses AVL Red Zeppelin by Glen MacArthur.'
    (out/(title+' Credits.txt')).write_text(credit,encoding='utf8')
    sound,sr=sf.read(wav)
    assert abs(sound[-1600:]).max()<.001
    assert len(mido.MidiFile(out/(title+'.mid')).tracks)==7
    lu,pk,_=levels(wav)
    mp3=out/(title+'.mp3')
    subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(wav),'-af',f'volume={min(-19-lu,-2-pk)}dB','-metadata','title=Two Hands','-metadata','comment='+credit,'-b:a','320k',str(mp3)],check=True)
    print(levels(mp3))
