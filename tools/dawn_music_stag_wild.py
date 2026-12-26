"""Flowering Stag: first phase alone. Six eighth notes per bar, 1.2 seconds."""
from dawn_music_stag import *
name='A2 - Wildwood'
answer=['81/3 79 78 76','83/3 81/2 79','78 74 71 75/2 78','76/2 - - - -']
chase=['71 76/2 76 78 79','78/2 74 71/2 74','72 76/2 76 79 81','79/2 76 74/2 71',
       '72 76/2 76 78 79','74 78/2 78 79 81','83/2 81 79 78 76','75/2 - - - -']
shadow=['- - - 71 76/2','- - - 74 71/2','- - - 71 76/2','79/2 78 74/3',
        '76/2 72 69/3','78/2 74 71/3','79/2 78 76 75 76','78/2 - - - -']
summit=['83 88/2 88 86 83','81/2 78 74/3','79 83/2 83 81 79','78/3 76 74 71',
        '72 76/2 76 78 79','81/2 79 78/2 74','71 74 76 75/2 78','76/2 - - - -']
def write():
    tr=[[] for _ in mix]
    # Copy the first four bars of phase I directly from the approved candidate.
    for i,part in enumerate(score(0)):
        tr[i]=[(q-48,k,d,v) for q,k,d,v in part if 48<=q<72]
    for b in range(4,41):
        def add(i,t,k,d,v):tr[i].append((b*6+t,k,d,round(v)))
        if b==40:
            for i,k,d,v in [(2,40,4.8,54),(4,76,4.6,52),(5,67,4.7,40),(6,52,4.3,50),(7,52,.64,65),(8,35,.2,85),(10,49,.4,29)]:add(i,0,k,d,v)
            break
        r=b//8;j=b%8
        lyric=[themes[0][:4]+answer,chase,shadow,themes[0][:4]+answer,summit][r][j]
        root,fifth,third=ch[['ebCeaGBe','ebCeCDCB','ebeCaBCB','ebCeaGBe','eDGbaDBe'][r][j]]
        bass=root if root>=36 else root+12
        brake=j==7 and b not in (15,31)
        if b==15:lyric='75/2 71 66/2 71'
        if b==31:lyric='76/3 78 79 81'
        for t,k,d in line(lyric):
            v=(52 if d>1 else 44)*(1.09 if r>=3 else 1)
            add(4,t,k,d*(.93 if d>1 else .76),v)
            if r in (1,3,4) and (d>=2 or r==4):add(5,t+.02,k-12,d*.88,34 if r<4 else 40)
            if r>=3 and d>=2:add(0,t+.032,k,d*.83,20)
        if brake:
            # A double hoofbeat, a full eighth of silence, then a single impact.
            for t,v in [(0,73),(1,58),(3,92)]:
                add(8,t,35,.16,v);add(7,t,root+12,.44,v*.8)
                add(3,t,root+12,.6,v*.83);add(2,t,bass,.79,v*.68)
            add(6,3,third,1.15,51)
            if b==39:add(9,3,38,.24,49)
            continue
        if r==2 and j<4:
            for t,k,d in line(['59 64/2 64 66 67','66/2 62 59/3'][j%2]):
                add(6,t,k,d*.92,54)
                add(2,t,k-12,d*.87,55)
            add(11,0,root+12,.82,51);add(11,3,third,.65,42)
            add(8,0,35,.18,61);add(8,2,45,.24,40)
            continue
        add(2,0,bass,2.67,51);add(2,3,fifth,2.53,41)
        add(6,0,third,2.46 if r>=3 or j==4 else 1.3,42)
        if j%2 or j>=4:add(6,3,fifth+12,1.66,35)
        for t in range(6):
            k=[root,fifth,third,fifth,third,fifth][t]+12
            add(3,t,k,.66,58 if t%3==0 else 37)
            if r>=3 or j==6:
                add(1,t+.035,k+12 if k<60 else k,1.25,29 if t%3==0 else 20)
            if (r in (1,4) or j>=5) and t%2==0:add(10,t,42,.15,20)
        for t in [0,3]:
            add(8,t,35,.15,82 if t==0 else 63);add(7,t,root+12,.51,60 if not t else 41)
        if r!=2:add(9,3,38,.18,45 if r<3 else 52)
        if j in (1,3,5):add(8,2,45,.18,39);add(8,5,45,.18,46)
        if j==6 and r not in (1,3):
            for t in [2,4,4.5,5,5.5]:add(8,t,45,.18,31+4*t)
        if b==31:
            for t in [3.5,4,4.5,5,5.5]:add(8,t,45,.18,24+5*t)
        if b in (8,24,32):add(10,0,49,.6,36)
    return tr

def export():
    for tag,title,begin,length in [('stag0','A - Phase I',16,19.2),('stagWild',name,0,None)]:
        x,s=sf.read(m.tmp/(tag+'.wav'),start=int(begin*32000),frames=-1 if length is None else round(length*32000))
        if length:x[-4800:]*=np.linspace(1,0,4800)[:,None]
        f=m.tmp/'stagCompare.wav'
        sf.write(f,x,s,subtype='PCM_24')
        lu,pk,_=levels(f)
        mp3=out/(title+'.mp3')
        subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(f),'-af',f'volume={min(-18-lu,-1.6-pk)}dB','-metadata','comment='+credit,'-b:a','320k',str(mp3)],check=True)
        print(title,levels(mp3))
if __name__=='__main__':
    tr=write()
    patches={i[0]:extend(i[0],{k for q,k,d,v in tr[j]},'Wild') for j,i in enumerate(mix)}
    build(0,tr,patches,bars=41,tempo_map={0:150},title=name,render_id='stagWild')
    export()
