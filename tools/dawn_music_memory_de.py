"""Memory sketches D and E. Let each theme finish its sentence."""
from dawn_music_memory import *
from dawn_music_memory import C as Cmaj
names=['D - Your Turn','E - Apricot Light']
kit=[('MemoryClap','Handclaps',0,.08,'-6.8 175 .03 .03 0',.24),
     ('KitMix','Steps drum',0,0,'-4.5 52 0 .02 0',.075)]
def compose(e):
    parts=[[] for _ in range(6)]
    def add(i,q,k,d,v):parts[i].append((q,k,d,round(v)))
    # Preserve the pickup, long note and delayed repeated note. Let the high G ring.
    red=[(0,71), (1.01,76),(2.52,76),(3.04,79)]
    sun=red+[(4.54,81),(4.8,79),(5.05,76),(6.03,74),(7.55,71),
             (8.02,72),(9.54,71),(10.04,69),(11.05,67),(12.03,69),(14.04,74)]
    high=red+[(4.53,78),(5.04,79),(5.54,81),(6.04,83),(7.54,81),
              (8.02,79),(9.52,76),(10.02,74),(11.03,71),(12.03,74),(14.55,69),(15.03,74)]
    land=red+[(4.51,76),(5.05,74),(6.03,72),(7.55,71),(8.02,69),
              (9.55,66),(10.04,69),(11.05,74),(12.03,67)]
    grandma=[(0,67),(.54,71),(1.03,74),(2.53,71),(3.02,69),(4.05,67),(5.04,64)]
    first=grandma+[(6.04,67),(7.53,69),(8.05,72),(9.05,71),(10.03,69),(11.53,67),(12.04,71)]
    second=grandma+[(6.04,67),(7.53,64),(8.04,60),(9.54,64),(10.04,69),(11.04,67),(12.03,66),(13.04,69),(14.02,74)]
    tunes=[sun,high,sun,land] if e else [first,second,high,land]
    chords=([G,Em,Cmaj,D,G,Em,Cmaj,D] if e else [G,Em,Cmaj,G,G,Em,Am,D7])+[G,Em,Cmaj,D,G,Cmaj,D7,G]
    # E moves G major down to C. Revoice the piano separately to keep the bass clear.
    cvoicings={G:(48,55,64),Em:(45,52,60),Cmaj:(41,57,60),D:(43,55,59),D7:(43,53,59)}
    for j,phrase in enumerate(tunes):
        for a,(t,key) in enumerate(phrase):
            gap=(phrase[a+1][0] if a+1<len(phrase) else 16)-t
            v=65 if t<.1 or abs(t-1)<.1 else 58 if gap>.8 else 44 if gap<.38 else 50
            if abs(t-2.52)<.05:v=46
            length=gap*(.54 if gap<.7 else .93)
            if j<3:length=min(length,2.28 if j==0 else 1.76)
            add(0,16*j+t+.014,key-(7 if e else 0),length,v*[.96,1,1.03,.94][j])
    for b,h in enumerate(chords):
        q=4*b
        bass,lo,hi=cvoicings[h] if e else h
        if b==15:
            for r,k in enumerate([bass,lo,hi]):add(1,q+.047*r,k,3.5,32-r*6)
            break
        add(1,q,bass,1.84,33)
        add(1,q+2.02,bass+7 if bass<46 else bass-5,1.21,24)
        for t in [1.03,3.025]:
            add(1,q+t,lo,.58,18)
            add(1,q+t+.023,hi,.54,16)
        if b>=4:add(2,q+.02,bass if bass<48 else bass-12,3.65,13 if b<8 else 16)
        if b<14:
            for t in [1,3]:
                if t==3 and b in (3,7,11):continue
                add(4,q+t+.014+.009*np.sin(q+t),39,.14,(36 if t==1 else 31)*(.78 if b<2 else 1))
            if b>=2:add(5,q,35,.12,25)
            if b in (4,6,8,9,10,12,13):add(5,q+2,35,.12,17)
    # Short answers in the gaps. The turn between themes has a full breath.
    for b,seq in [(3,[(1.18,67,.63),(2.04,69,.47),(2.58,71,.41),(3.07,74,.57)] if not e else [(1.04,66,.77),(2,69,1.1)]),
                  (5,[(0,71,1.9),(2,67,1.48)]),(6,[(0,64,1.75),(2,67,1.39)]),
                  (7,[(0,69,1.72)]),(8,[(0,67,1.97),(2.03,71,1.49)]),
                  (9,[(0,67,1.9),(2,71,1.52)]),(10,[(0,64,1.81),(2,67,1.64)]),
                  (11,[(0,66,1.55),(2,69,.45),(2.53,71,.4),(3,74,.58)]),
                  (12,[(0,67,2.77)]),(13,[(0,64,1.62),(2,67,1.7)])]:
        for t,k,d in seq:add(3,b*4+t+.025,k+(5 if e else 0),d,16 if e else 19)
    tempo=[104,105,106,104,106,106,106,101,107,108,108,105,105,104,99,88]
    return parts,tempo,np.cumsum([.28]+[240/b for b in tempo])

def build(i):
    title=names[i]
    tag='MemoryDE'+str(i)
    data=compose(i)
    render_score(*data,title,tag,4,kit)
    target=out/(title+'.rpp')
    if i:
        fx=(m.fx/'Piano').read_text().replace('desc:Redhood sampled Piano','desc:Redhood Memory Piano')
        for k in (41,53,65,77):
            for layer in (0,128,256):
                base=k-1+layer
                if f'mapped[{base+1}]=' not in fx:
                    n=re.search(r'mapped\['+str(base)+r'\]=(\d+);',fx)[1]
                    fx=fx.replace('f=file_open(0);',f'mapped[{base+1}]={n};\nf=file_open(0);')
        (m.fx/'MemoryPiano').write_text(fx)
        target.write_text(target.read_text(encoding='utf8').replace('Instruments/Piano"','Instruments/MemoryPiano"'),encoding='utf8')
        m.render(target,tag)
    else:fx=(m.fx/'Piano').read_text()
    for track in data[0][:2]:
        for _,k,_,v in track:assert f'mapped[{k+(128 if v>=48 else 0)}]=' in fx,k
    wav=m.tmp/(tag+'.wav')
    credit=(out/'C - Two Hands Credits.txt').read_text(encoding='utf8')
    mp3=target.with_suffix('.mp3')
    lu,pk,_=levels(wav)
    subprocess.run(['ffmpeg','-y','-loglevel','error','-i',str(wav),'-af',f'volume={min(-19-lu,-2-pk)}dB','-metadata','comment='+credit,'-b:a','320k',str(mp3)],check=True)
    print(title,levels(mp3))
if __name__=='__main__':
    with m.ThreadPoolExecutor(2) as pool:list(pool.map(build,[0,1]))
