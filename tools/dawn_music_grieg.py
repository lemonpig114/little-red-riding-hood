"""Grieg Op 46 IV, Peters plate 9563 p16, solo melody studies."""
import numpy as np
import soundfile as sf
import subprocess
from dawn_music_phrases import out,sr,sample
dest=out/'wolf_grieg'
dest.mkdir(exist_ok=True)
# Peters p16 mm 2-3 and 10-11, upper stave, normalized register.
opening=[59,61,62,64,66,62,66]
fall=[65,61,65,64,60,64]
rise=[54,56,58,59,61,58,61]
answer=[62,58,62,61,57,61]
close=opening[4:]+[opening[2],opening[0]]
# Group the three-note cells and rotate the four-note runs.
u=opening[4:]
v=fall[:3]
w=fall[3:]
r=rise[4:]
s=answer[:3]
z=answer[3:]
def rev(x):return x[::-1]
def rot(x):return x[2:]+x[:2]
def up(x):return [k+12 for k in x]
A=opening[:4]
B=rise[:4]
# One pitch stream in each bar. Negative lengths insert silence.
a=[u+w,rev(A)+u,u+v,rot(A)+w,
   u+w,rev(A)+u,s+r,rev(B)+z,
   up(r+s),up(rot(B)+r),up(s+z),up(rev(B)+z),
   u+v,w+rev(A),u+rev(A),close]
b=[w+u,rot(A)+v,w+u,rev(A)+w,
   v+u,rot(A)+v,s+r,rot(B)+z,
   up(z+r),up(rot(B)+s),up(z+r),up(rev(B)+r),
   w+u,v+rot(A),w+rev(A),close]
c=[u+rev(A),w+v,u+rev(A),v+u,
   r+rev(B),s+r,z+rot(B),r+z,
   up(r+rev(B)),up(s+r),up(s+rot(B)),up(z+r),
   u+rev(A),w+u,rot(A)+v,close]
rhythms=[
[[4,1,1,4,2,4],[2,2,1,1,4,2,4],[3,2,1,3,1,2,4]],
[[2,-1,2,1,3,-1,2,4],[3,1,2,1,-1,2,2,4],[2,1,2,-1,3,1,2,4]],
[[5,1,2,4,1,3],[3,1,5,1,2,2,2],[5,1,2,3,2,1,2]]]
def render(j,score):
    tick=15/134
    x=np.zeros((round((.19+256*tick+1.25)*sr),2),'f')
    for i,notes in enumerate(score):
        pattern=rhythms[j][0 if len(notes)==6 else 1 if i%2==(1 if j!=2 else 0) else 2]
        if i==15:pattern=[3,1,2,2,5,-3]
        assert sum(map(abs,pattern))==16 and sum(d>0 for d in pattern)==len(notes)
        pos=0
        it=iter(notes)
        for d in pattern:
            if d>0:
                k=next(it)+5
                t=round((.19+(i*16+pos)*tick)*sr)
                length=d*tick*(.94 if j==2 else .68 if j==1 else .84)
                raw=sample(k,True)[:round((length+.68)*sr)]
                ts=np.arange(len(raw))/sr
                env=np.minimum(1,ts/.002)*np.exp(-np.maximum(0,ts-length)*(24 if d<4 else 12))
                gain=(1 if not pos else .9 if d>=3 else .56 if d==1 else .73)*[.82,.91,1,.96][i//4]
                x[t:t+len(raw)]+=raw*(gain*env[:,None])
            pos+=abs(d)
    x[1600:]+=.064*x[:-1600,::-1].copy()
    return x*min(.8/abs(x).max(),.096/np.mean(x*x)**.5)
def save(name,x):
    sf.write(dest/(name+'.wav'),x,sr,subtype='PCM_24')
    subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(dest/(name+'.wav')),'-metadata','comment=Adaptation of Edvard Grieg Op 46 IV, Peters 9563 p16. Salamander Grand Piano by Alexander Holm (CC BY 3.0 https://creativecommons.org/licenses/by/3.0/) via Tone.js, retuned and filtered.','-b:a','256k',str(dest/(name+'.mp3'))],check=True)
    print(name,len(x)/sr,abs(x).max())
if __name__=='__main__':
    tracks=[render(i,m) for i,m in enumerate([a,b,c])]
    for name,x in zip(['G1','G2','G3','Grieg_compare'],tracks+[np.concatenate(tracks)]):save(name,x)
