"""Three playable 6/8 theme studies. py -X utf8 tools/dawn_music_stag.py"""
from dawn_music_memory import m, np, sf, levels, re, subprocess, mido, midi_track
import sys
out=m.base/'stag'
out.mkdir(exist_ok=True)
titles=['A - Branches','B - White Current','C - Between Hoofbeats']
credit='Sonatina Symphonic Orchestra by Mattias Westlund and contributors https://github.com/peastman/sso CC Sampling Plus 1.0 https://creativecommons.org/licenses/sampling+/1.0/ ; VSCO2 CE (CC0); AVL Red Zeppelin by Glen MacArthur. Adapted, resampled and mixed for Little Red.'
# One entry per bar. A digit after a slash gives the length in eighths. Minus is silence.
themes=[
['71 76/2 76 78 79','78/2 74 71/3','71 76/2 76 79 81','79/3 78 76 74',
 '72 76/2 76 78 79','81/2 79 78/2 74','71 74 76 78/2 74','76/5 -'],
['83/4 81 79','78/3 74/2 76','79/4 78 76','74/3 71/3',
 '72/2 74 76/2 79','78/2 76 74/2 71','69/3 71 72 74','71/5 -'],
['- 69 74 73/2 69','71 69/2 66/2 -','- 69 74 73/2 69','76/2 74 73/3',
 '- 71 76 74/2 71','73/2 71 69/2 66','67 69 71 76/2 73','74/5 -']]
crowns=[
['83/3 81 79 76','81/3 78/2 74','79/2 81 83/2 86','83/4 81 79',
 '81/3 79 78 76','79/3 74 76 79','81/2 79 78/2 74','79/5 -'],
['83/4 81 79','86/3 81/2 78','83/4 81 79','88/3 83/3',
 '84/2 83 81/2 79','83/2 81 79/2 76','78/3 74 76 78','79/5 -'],
['- 76 81 79/2 76','78/3 74/3','- 76 81 79/2 76','83/3 81/3',
 '79/2 78 76/2 74','78/3 76/2 73','74 76 78 81/2 79','78/5 -']]
# Root, fifth and third, ordered for open accompaniment.
ch={'G':(43,50,59),'C':(36,43,52),'D':(38,45,54),'e':(40,47,55),
    'b':(35,42,50),'a':(45,52,60),'A':(45,52,61),'f':(42,49,57),'B':(35,42,51)}
harmony=[
 ['eGeGCDee','ebCeaDee','CDeGCDee','eDGGCaDG'],
 ['GDGeCaDG','eDbCaDbB','GDeGCDDG','GDeeCeDG'],
 ['DbGAeDAD','bfGAebGA','DbDAeGAD','ADGbGbAD']]
# instrument, title, GM, pan, gain, rolloff, send
mix=[
('LR3Flute','Wind',73,.15,-5,180,.39),('Harp','Brook',46,-.23,-3,85,.29),
('LR3Celli','Roots',42,.19,-2,43,.23),('Viola','Bowing',41,.08,-2,115,.23),
('LR3First','Antlers',48,-.22,.5,134,.32),('LR3Second','Petals',48,.18,-2,105,.34),
('LR2Horn','Call',60,.13,-4,73,.39),('Timpani','Timpani',47,0,-3,37,.22),
('KitMix','Hooves',0,0,0,32,.1),('KitMix','Snare',0,.07,-3,100,.23),
('KitMix','Air',0,-.19,-5,380,.32),('Pizzicato','Seeds',45,-.15,-2,80,.19)]
def extend(inst,keys,prefix='Stag'):
    fx=(m.fx/inst).read_text()
    roots={int(i):float(k) for i,k in re.findall(r'roots\[(\d+)\]=([\d.]+)',fx)}
    missing=set(keys)-set(map(int,re.findall(r'mapped\[(\d+)\]',fx)))
    if not missing:return inst
    assert inst!='KitMix'
    tag=prefix+inst
    rows=[]
    for k in sorted(keys):
        r=min(roots,key=lambda i:abs(k-roots[i]))
        for layer in [0,128,256]:rows.append(f'mapped[{k+layer}]={r};')
    fx=fx.replace('f=file_open(0);','\n'.join(rows)+'\nf=file_open(0);')
    (m.fx/tag).write_text(fx.replace('desc:Redhood','desc:Redhood Stag'))
    return tag

def line(s):
    t=0
    for token in s.split():
        k,_,l=token.partition('/');d=int(l or 1)
        if k!='-':yield t,int(k),d
        t+=d
    assert t==6,s

def score(n):
    tracks=[[] for _ in mix]
    for bar in range(43):
        def hit(i,t,k,d,v):
            tracks[i].append((bar*6+t,k,d,round(v)))
        if bar==42:
            key=[67,67,74][n]
            hit(4,0,key,5,41);hit(6,.03,key-12,4.7,38)
            hit(2,0,[43,43,38][n],5,45);hit(7,0,[55,55,50][n],.43,51);hit(8,0,35,.24,74)
            hit(10,0,49,.6,32)
            continue
        if bar in [24,25]:
            # Hold one open horn call while the first petals lift. Rest before impact.
            a,b,c=[(59,64,67),(59,62,66),(57,62,64)][n]
            if bar==24:
                hit(6,.12,a,5.72,41)
                hit(5,3,a+12,2.92,18)
            else:
                hit(6,0,b,4.36,44)
                hit(5,0,b+12,4.44,26)
                hit(4,1.52,c+12,2.92,32)
            if bar==24:hit(8,0,35,.2,68);hit(8,3,45,.3,55)
            else:
                for j in range(8):hit(7,.5*j,[52,50,50][n],.33,16+j*5)
                hit(10,1.1,57,.7,44)
            continue
        valley=bar<8
        bloom=bar>=26
        b=bar if valley else bar-(26 if bloom else 8)
        j=b%8
        root,fifth,third=ch[harmony[n][0 if valley else 1 if not bloom else 2 if b<8 else 3][j]]
        motif=themes[n][j] if not bloom or b<8 else crowns[n][j]
        if not valley and not bloom and j==7:motif=['76/3 74 71 74','71/3 74 76 78','73/3 69 71 73'][n]
        for t,k,d in line(motif):
            v=(1 if t==0 or t==3 else .87)*(.90 if d==1 else 1)
            if valley:
                hit(0,t+.025,k,d*.90,54*v)
            else:
                hit(4,t,k,d*(.95 if bloom else .83),v*(55 if bloom else 49))
                if bloom and d>=2:hit(6,t+.02,k-(24 if n==1 or b>=8 else 12),d*.91,32*v)
                if bloom and b>=8:hit(0,t+.05,k,d*.87,23*v)
                elif b>=8 and d>=2:hit(5,t+.018,k-12,d*.92,35*v)
        if valley:
            for t,k in [(0,root+12),(2,fifth+12),(3,third+12),(5,fifth+12)]:
                hit(1,t,k,2.65,44 if t==0 else 30)
            if j>=2:hit(2,0,max(root,36),5.7,24)
            if j in (1,3,5,7):hit(11,3,third,.8,30)
            if j==7:
                for t in [4,5,5.5]:hit(8,t,45,.3,22+9*(t-4))
            continue
        triple=bloom and b in (4,5,6,12,13,14)
        accents=[0,2,4] if triple else [0,3]
        bass=root if root>=36 else root+12
        hit(2,0,bass,5.7 if bloom else 2.54,45 if bloom else 48)
        if not bloom:hit(2,3,fifth,2.65,35)
        else:hit(5,.025,third+12,5.7,32 if b<8 else 39)
        for t in range(6):
            r,f,h=root+12,fifth+12,third+12
            k=[[r,f,h,f,h,f],[r,h,f,r,f,h],[r,f,r,h,f,h]][n][t]
            hit(3,t,k,.71,54 if t in accents else 34)
            if bloom or b%4==3:
                hit(1,t+.034,k+12 if k<62 else k,1.2,26 if t in accents else 18)
            if (b>=8 or bloom) and t%2==0:hit(10,t,42,.18,23 if t==0 else 16)
        if not bloom:
            hit(6,0,third,2.4 if b%4==0 else 1.12,41)
            if b%2:hit(6,3,fifth+12,1.4,31)
        for t in accents:
            hit(8,t,35,.2,(86 if bloom else 77) if not t else (50 if n==1 else 60))
            hit(7,t,root+12 if root<45 else root,.55,57 if not t else 41)
        if bloom or b>=4:hit(9,3 if not triple else 4,38,.18,53 if bloom else 41)
        if b%4==3 or (n==0 and b%4==1) or n==2:
            for t in ([2,5] if b%4!=3 else [1.5,2,4,5,5.5]):
                hit(8,t,45,.24,40 if t<5 else 50)
        if b in [0,8] or (bloom and b==12):hit(10,0,49,.55,38 if bloom else 22)
    return tracks
changes={0:90,8:150,24:120,26:150,42:90}
def build(n,tracks,patches,*,bars=43,tempo_map=changes,title=None,render_id=None):
    mf=mido.MidiFile(ticks_per_beat=480)
    conductor=mf.add_track('Tempo')
    conductor.append(mido.MetaMessage('time_signature',numerator=6,denominator=8,clocks_per_click=36))
    length=0;prev=0
    project='''<REAPER_PROJECT 0.1 "7.86/win64" 0
  TEMPO 90 6 8
  ZOOM 18 0 0
  MASTER_VOLUME 1 0 -1 -1 1
  SAMPLERATE 32000 1 0
  <TEMPOENVEX
    ACT 1 -1
'''
    project=project.replace('TEMPO 90 ',f'TEMPO {tempo_map[0]} ')
    for b in range(bars):
        if b in tempo_map:
            bpm=tempo_map[b]
            conductor.append(mido.MetaMessage('set_tempo',tempo=mido.bpm2tempo(bpm),time=(b-prev)*1440))
            prev=b
            project+=f'    PT {length:.8f} {bpm} 1'+(' 524294 0 1' if b==0 else '')+'\n'
        length+=180/bpm
    project+='''  >
  <MASTERFXLIST
    SHOW 0
    BYPASS 0 0 0
    <JS "RedhoodInstruments/D9Ensemble" ""
      -19 1.4 29 160 5.9 0.95
    >
  >
'''
    sends=[]
    for i,(inst,label,prog,pan,trim,hp,send) in enumerate(mix):
        ch=9 if inst=='KitMix' else (i if i<9 else 10)
        tr=mf.add_track(label)
        if ch!=9:tr.append(mido.Message('program_change',channel=ch,program=prog))
        events=[]
        ends={}
        for q,k,d,v in sorted(tracks[i],reverse=True):
            start=round(q*240)
            end=min(round((q+d)*240),ends.get(k,999999))
            if end<=start:continue
            ends[k]=start
            events.extend([(start,k,v),(end,k,0)])
        last=0
        for tick,k,v in sorted(events):
            tr.append(mido.Message('note_on' if v else 'note_off',channel=ch,note=k,velocity=v,time=tick-last))
            last=tick
        tr.append(mido.MetaMessage('end_of_track',time=bars*1440-last))
        item=midi_track(tr,480,0,length+2.3).replace('      MUTE 1 0\n','').replace('MIDI · ','')
        project+=item.replace('    <ITEM',f'''    VOLPAN 1 {pan} -1 -1 1
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/{patches[inst]}" ""
      >
      WAK 0 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/Stage" ""
        {trim} {hp} 0 .06 0
      >
      WAK 0 0
    >
    <ITEM''')+'\n'
        sends.append(f"    AUXRECV {i} 0 {send} 0 0 0 0 0 0 -1:U 0 -1 ''")
    project+='  <TRACK\n    NAME "Valley"\n    VOLPAN 1 0 -1 -1 1\n'+'\n'.join(sends)+'''
    <FXCHAIN
      SHOW 0
      BYPASS 0 0 0
      <JS "RedhoodInstruments/D9Chamber" ""
        0 1.49
      >
      WAK 0 0
    >
  >
>
'''
    file=out/((title or titles[n])+'.rpp')
    file.write_text(project,encoding='utf8')
    mf.save(file.with_suffix('.mid'))
    assert abs(mf.length-length)<.001
    m.render(file,render_id or 'stag'+str(n))
def deliver(n):
    wav=m.tmp/f'stag{n}.wav'
    x,s=sf.read(wav)
    lu,pk,_=levels(wav)
    gain=min(-18-lu,-1.6-pk)
    mp3=out/(titles[n]+'.mp3')
    subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(wav),'-af',f'volume={gain}dB','-metadata','comment='+credit,'-b:a','320k',str(mp3)],check=True)
    print(n,levels(mp3),[round(float(10*np.log10(np.mean(x[a*s:b*s]**2))),1) for a,b in [(1,15),(16,35),(39,57)]],flush=True)
if __name__=='__main__':
    allnotes=[score(n) for n in range(3)]
    patches={i[0]:extend(i[0],{k for tr in allnotes for q,k,d,v in tr[j]}) for j,i in enumerate(mix)}
    (out/'Credits.txt').write_text(credit,encoding='utf8')
    with m.ThreadPoolExecutor(2) as pool:
        if '--listen' not in sys.argv:
            list(pool.map(lambda i:build(i,allnotes[i],patches),range(3)))
        list(pool.map(deliver,range(3)))


