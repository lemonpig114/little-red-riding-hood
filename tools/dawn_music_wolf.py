"""Three 3/4 wolf sketches. Run py tools/dawn_music_wolf.py after dawn_music_samples.py."""
import subprocess
import numpy as np
import soundfile as sf
import dawn_music_full as e

folder=e.out/'wolf_motifs'
folder.mkdir(exist_ok=True)
sr=e.sr
P,L,V='Piano R','Piano L','Cellos'
em=(40,55,59); am=(45,57,60); c=(36,55,64); b7=(35,57,63); g=(43,59,62)
d=(38,54,60); f=(42,57,60); h=(35,54,63)

# Each pair is a note and its length in beats. Zero leaves a breath.
a1=[(79,.5,78,.5,76,1.5,71,.5),(74,1.5,72,.5,71,1),
    (72,.5,71,.5,69,1.5,64,.5),(67,2,71,.5,74,.5)]
a2=[(79,.5,78,.5,76,1.5,71,.5),(81,1.5,79,.5,78,.5,76,.5),
    (75,1,71,.5,72,.5,75,.5,78,.5),(76,2.5,0,.5)]
A=a1+a2+a1+[(79,.5,78,.5,76,1.5,79,.5),(84,1.5,83,.5,81,.5,79,.5),
            (78,1.5,75,.5,71,1),(76,3)]
ah=([em,g,am,em,c,f,b7,em]*2)
ah[13]=am

hunt=[(71,.5,71,.25,72,.25,71,.5,67,.5,64,1),
      (0,.5,71,.5,76,.75,78,.25,79,.5,76,.5),
      (74,.5,74,.25,76,.25,74,.5,71,.5,67,1),
      (69,1,72,.5,71,.5,66,.5,69,.5)]
charge=[(71,.5,71,.25,72,.25,71,.5,67,.5,64,.5,67,.5),
        (72,.75,76,.25,81,1,79,.5,76,.5),
        (78,.5,75,.5,71,.5,75,.5,78,.5,81,.5),(83,2,0,.5,71,.5)]
B=hunt+charge+hunt+[(83,.5,83,.25,84,.25,83,.5,79,.5,76,1),
    (81,1,84,.5,83,.5,81,.5,79,.5),(78,.75,75,.25,71,.5,72,.5,75,.5,78,.5),(76,3)]
bh=[em,c,g,d,em,am,b7,h,em,c,g,d,c,am,b7,em]

# A falling bass under the repeated call, then a held dominant.
bell=[(71,1.5,76,.5,78,1),(75,2,71,1)]
C=bell+[(71,1.5,76,.5,78,1),(79,2,76,1),
        (83,1.5,79,.5,76,1),(78,2,74,1),(76,1.5,72,.5,69,1),(71,3)]+bell+[
        (76,1.5,79,.5,83,1),(84,2,83,.5,81,.5),
        (79,1.5,76,.5,71,1),(72,1.5,69,.5,66,1),(71,1,75,1,78,1),(76,3)]
ch=[(40,55,59,64),(39,54,59,63),(38,55,59,64),(37,55,59,64),
    (36,55,59,64),(35,55,59,62),(33,52,57,60),(35,54,57,63),
    (40,55,59,64),(39,54,59,63),(38,55,59,64),(36,52,55,60),
    (35,52,55,59),(33,51,54,60),(35,54,57,63),(40,55,59,64)]

def sketch(tag,melody,chords,tempo):
    e.parts={P:[],L:[],V:[]}
    e.beats=np.cumsum([.24]+[60/v for v in tempo+[tempo[-1]]*2 for _ in range(3)])
    e.N=round(sr*(e.sec(48)+1.6))
    def put(part,t,k,d,v):
        e.parts[part].append((t,k,d,v))
    for i,(line,(bass,*keys)) in enumerate(zip(melody,chords,strict=True)):
        start=i*3
        end=i==15
        q=0
        sing=tag=='A' and i>=8
        for k,dur in zip(line[::2],line[1::2]):
            if k:
                stress=1 if q==0 else .95 if dur>=1 else .76 if dur>=.5 else .63
                if sing:
                    put(V,start+q,k-12,dur*.99,.244*stress)
                else:
                    if tag=='B' and dur<=.5:
                        stress=1.16 if q==0 else .92 if q==1 else .73
                        put(P,start+q,k,dur*.56,.35*stress)
                    else:
                        put(P,start+q,k,dur*.95,.33*stress)
            q+=dur
        assert q==3
        if tag=='A':
            put(L,start,bass,2.7 if end else 1.45,.17)
            for t,v in [(1,.105),(2,.072)] if not end else [(.06,.1)]:
                for j,k in enumerate(keys):
                    put(L,start+t+j*.023,k,2.6 if end else .52,v)
            if i<8:
                put(V,start,[52,50,48,47,48,45,47,52][i],2.53,.112)
            elif i in [9,11,13,15]:
                put(P,start+.04,line[0],1.6,.13)
        elif tag=='B':
            put(V,start,[40,48,43,50,52,48,47,51,52,48,55,50,48,45,47,40][i],2.74,.16)
            put(L,start,bass,2.8 if end else .87,.225)
            rhythm=[.05] if end else ([1,2] if i%2==0 else [.5,1.5,2.5])
            for t in rhythm:
                for k in keys:
                    put(L,start+t,k,2.8 if end else .32,.115 if t<2 else .086)
            if i>=8 and not end:
                put(L,start+1.5,bass+12,.46,.143)
        else:
            put(V,start,bass+12,2.96,.182)
            put(L,start,bass,2.9,.166)
            for j,k in enumerate(keys):
                put(L,start+.045*(j+1),k,2.72,.104)
            if i in [1,3,5,9,11,13]:
                put(L,start+2.04,keys[-1],.8,.081)
    x=sum(e.voice(part) for part in e.parts)
    x+=e.room(x)*.32
    x[-sr:]*=np.linspace(1,0,sr)[:,None]
    x*=min(.84/abs(x).max(),.092/np.mean(x*x)**.5)
    sf.write(folder/(tag+'.wav'),x,sr,subtype='PCM_24')
    return x

if __name__=='__main__':
    takes=[sketch('A',A,ah,[106,104,106,102,106,106,100,94,105,104,106,103,107,101,94,86]),
           sketch('B',B,bh,[144]*4+[150]*3+[138]+[155]*6+[148,122]),
           sketch('C',C,ch,[88]*3+[85]+[90]*3+[79]+[91]*4+[87,84,78,72])]
    for tag,x in zip(['A','B','C','ABC'],takes+[np.concatenate(takes)]):
        print(tag,round(len(x)/sr,2),round(float(np.mean(x*x)**.5),3),flush=True)
        subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(sr),'-ac','2','-i','-',
          '-metadata','comment='+e.credit,'-metadata','title=Wolf - '+tag,'-b:a','256k',str(folder/(tag+'.mp3'))],
          input=x.astype('<f4').tobytes(),check=True)
