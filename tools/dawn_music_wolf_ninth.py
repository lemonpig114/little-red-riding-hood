"""D9. Low replies in D4's solo voice, on D4's unchanged accompaniment."""
import numpy as np
import soundfile as sf
from dawn_music_wolf_lines import d4, drive, w

def ninth():
    line=d4.copy()
    # Keep the upward turn in the call. The reply falls a third, then a semitone.
    line[1]=(-67,2,64,1,-60,2,59,1,-60,2)
    line[3]=(-72,2,71,1,-67,1,64,1,60,1,-59,1,64,1)
    line[5]=(-76,2,74,1,-72,2,67,1,-64,2)
    line[7]=(-78,2,75,1,-71,2,66,1,-59,2)
    # Wind the answer down to the low A, and stop before the return.
    line[9]=(-79,3,78,1,-76,2,72,1,67,1)
    line[10]=(-69,2,67,1,-64,2,60,1,-57,2)
    line[11]=(-59,2,63,1,-66,2,-71,1,0,2)
    line[13]=line[1]
    line[15]=(-78,2,75,1,-71,1,66,1,63,1,-59,1,71,1)
    line[17]=(79,3,-76,1,72,1,67,1,-64,2)
    line[18]=(-59,2,66,1,-71,2,75,1,-78,2)
    line[19]=(-76,8)
    return line

if __name__=='__main__':
    score=ninth()
    for part in (d4,score):
        keys=[abs(k) for bar in part for k in bar[::2] if k]
        print('range, count below middle C:',min(keys),max(keys),sum(k<60 for k in keys))
    x=drive(True,score)
    w.save('D9',x)
    w.save('D9_solo',drive(True,score,solo=True))
    ref,rate=sf.read(w.dest/'D4.wav',dtype='float32')
    assert rate==w.sr and x.shape==ref.shape
    # Compare the same sections in pairs, including the break before the reprise.
    snippets=[]
    for start,bars in [(0,4),(8,6)]:
        for track in [ref,x]:
            n=round(rate*start*240/134)
            clip=track[n:n+round(rate*(.19+bars*240/134))].copy()
            clip[:960]*=np.linspace(0,1,960)[:,None]
            clip[-3200:]*=np.linspace(1,0,3200)[:,None]
            snippets.extend([clip,np.zeros((round(.45*rate),2),'f')])
    w.save('D4_vs_D9',np.concatenate(snippets))
