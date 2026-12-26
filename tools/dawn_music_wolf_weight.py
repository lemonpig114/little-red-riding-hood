"""D7: low piano response, three accents per bar. py tools/dawn_music_wolf_weight.py"""
import numpy as np
from dawn_music_wolf_drive import Session,w

# Signed pitches mark strong attacks. Durations in eighths.
call=(-57,2,58,1,-57,2,53,1,-62,2)
answer=(-65,3,-62,2,60,1,-58,2)
turn=(-65,2,64,1,-62,2,58,1,-57,2)
raise_call=(-62,2,64,1,-65,2,62,1,-69,2)
hold=(-64,3,-61,2,57,1,0,2)
score=[
    call,answer,call,turn,
    call,answer,(-57,2,58,1,-57,2,62,1,-65,2),hold,
    raise_call,(-70,3,-69,2,65,1,-62,2),
    (-67,2,65,1,-62,2,58,1,-60,2),(-61,3,-64,2,0,3),
    call,turn,(-60,2,62,1,-60,2,57,1,-65,2),(-64,3,-61,2,57,1,-57,2),
    raise_call,(-70,3,-69,1,67,1,65,1,-62,2),
    (-64,2,65,1,-64,2,61,1,-57,2),(-62,8)]
dm=(26,38,45,50,53)
bb=(34,41,46,50,53)
a=(33,40,45,49,52)
gm=(31,38,43,46,50)
f=(29,36,41,45,48)
road=[dm,bb,dm,bb,dm,bb,dm,a,dm,bb,gm,a,dm,bb,f,a,dm,bb,a,dm]

def climbing():
    from dawn_music_wolf_lines import d4
    def lower(i):
        return tuple(v if j%2 or v==0 else v+14 if v<0 else v-14
                     for j,v in enumerate(d4[i]))
    # D4's rising pickup in the same low register as the new theme.
    climb=lower(0)
    bridge=(-62,2,64,1,-62,1,57,1,53,1,-57,1,60,1)
    return [
        climb,answer,climb,lower(3),
        call,turn,climb,hold,
        bridge,lower(9),(-55,2,57,1,-58,1,55,1,53,1,-55,1,58,1),
        (-61,2,62,1,-64,2,-57,1,0,2),
        climb,answer,lower(14),(-64,3,-61,2,57,1,57,1,61,1),
        raise_call,lower(17),lower(18),(-62,8)]

def render(lines):
    lead=Session(134,20)
    backing=Session(134,20)
    for i,(line,keys) in enumerate(zip(lines,road,strict=True)):
        base=i*16
        p=0
        for k,n in zip(line[::2],line[1::2]):
            if k:
                v=(.525 if p==0 else .465 if k<0 else .21)
                lead.note(base+p,abs(k),n*(1.79 if n>=2 else 1.51),v*(.92+.011*i))
            p+=2*n
        assert p==16
        if i==19:
            for k,v in zip(keys,[.44,.37,.21,.17,.13]):backing.note(base,k,13,v)
            break
        root=keys[0]
        gain=np.interp(i,[0,3,7,11,16,18],[.56,.68,.82,.91,1.06,1.12])
        stop=10 if i==11 else 12 if i==7 else 16
        # Lower octaves land with the lead, even as the spaces fill in.
        for j in (0,6,12):
            if j>=stop:continue
            v=(.414 if not j else .318)*gain
            backing.note(base+j,root,3.55 if not j else 2.4,v)
            backing.note(base+j,root+12,2.26,v*.79)
            if i>=2:backing.note(base+j,root+7,1.64,v*.45)
            if i>=12:
                k=abs(line[0]) if not j else None
                if k and k>=60:backing.note(base,k-12,2.41,.165)
                backing.note(base+j,keys[4],1.49,.137*gain)
        # First fill the spaces with eighths, then sixteenths.
        pattern=[1,2,3,2,4,3,1,2,3,4,2,3,1,2,4,2]
        for j in range(1,stop):
            if j in [6,12] or i<2:continue
            if i<4 and j not in (4,10):continue
            if i<6 and j%2:continue
            if i<8 and j%2 and j<8:continue
            backing.note(base+j,keys[pattern[j]],.83 if i>=6 else 1.23,
                         (.122 if j%2==0 else .095)*gain,pan=-.15)
            if i>=16 and j in (4,10,14):
                backing.note(base+j,keys[1],.72,.11)
    solo=lead.finish()
    for bar in range(0,20,4):
        x=backing.x[int(backing.time(bar*16)*w.sr):int(backing.time((bar+4)*16)*w.sr)]
        print(bar,round(float(np.mean(x*x)**.5),3))
    backing.x+=lead.x
    return backing.finish(),solo

if __name__=='__main__':
    for name,lines in [('D7',score),('D8',climbing())]:
        main,solo=render(lines)
        w.save(name,main)
        w.save(name+'_solo',solo)
