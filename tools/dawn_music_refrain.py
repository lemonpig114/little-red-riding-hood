"""Third draft. Shared build and two alternative eight-bar refrains."""
from dawn_music_score import parts,put,line,Em,C,G,D,Am,B7
import numpy as np

def reed(k,sr):
    """Dry double reeds plus a quieter low register, modelled in unison."""
    t=np.arange(4*sr)/sr
    f=440*2**((k-69)/12)
    phase=2*np.pi*(f*t-.03*np.exp(-28*t)+.010*np.sin(2*np.pi*4.9*t))
    voices=[]
    for side in [-1,1]:
        x=np.zeros_like(t)
        for detune,amp in [(0,1),(1.27+.18*side,.59),(-.84,.21)]:
            for h,a in enumerate([1,.57,.43,.21,.22,.14,.095,.054,.044],1):
                x+=np.sin(h*(phase+2*np.pi*detune*t)+.2*h*h)*a*amp/(1+(h*f/3150)**2)
        x+=.40*np.sin(.5*phase)+.16*np.sin(1.5*phase)
        voices.append(x)
    a=np.column_stack(voices)
    return (a/np.std(a)).astype('f')

def arrange(alt):
    for name,ns in parts.items():
        ns[:]=[(q+24 if q>=156 else q,k,d,v) for q,k,d,v in ns
               if not (132<=q<156 or (name=='Cymbal' and 126<=q<156)
                       or (q>=126 and q<132 and name in ['Piano R','Violas','Flute']))]
    # Tighten the pulse, ending on three accented pickups and a brief rest.
    for i in range(4):
        b=40+i
        for t in ([1.5] if i<2 else [1,2,2.5]):
            if i==3 and t>2:continue
            put('Bass drum',b,t,36,.4,.085+.02*i)
    for i,k in enumerate([62,66,69,74,76,78,75,78,83]):
        t=[0,.5,1,1.5,2,2.5,3,3.85,4.65][i]
        put('Piano R',42,t,k,.33 if i<6 else .48,.21+.025*i)
        put('Violas',42,t,k-12,.30,.105+.016*i)
        if i>=6:
            put('Piano R',42,t,k-12,.38,.216)
            put('Piano L',42,t,47,.34,.284)
    line('Flute',42,[(0,74,1.45),(1.52,76,.46),(2,78,.88)],.20)
    for n,ns in parts.items():
        if n in ['Cellos','Horn','Inner strings','Violins','Harp','Pizzicato','Timpani']:
            ns[:]=[(q,k,min(d,131.32-q) if 129<=q<131.32 else d,v)
                    for q,k,d,v in ns if not 131.32<=q<132]
    # Keep the original repeated note. The alternative starts directly on a
    # high, sustained call over the same harmony and the same accompaniment.
    head=[(0,71,.77),(1,76,1.25),(2.5,76,.4),(3,79,1.75),
          (5,81,.46),(5.5,79,.4),(6,83,2.06),(8.23,81,.57),(9,78,1.42),
          (10.53,74,.46),(11,76,.78)]
    other=[(0,83,1.63),(1.75,81,.33),(2.13,79,.76),(3,76,1.82),
           (5,79,.87),(6,74,1.36),(7.5,79,.43),(8,83,.93),(9,81,2.42)]
    question=[(12,81,1.38),(13.5,79,.39),(14,76,.92),(15,79,1.87),
              (17,76,.91),(18,72,1.32),(19.5,74,.4),(20,76,.85),
              (21,78,1.3),(22.5,75,.47),(23,71,.68)]
    answer=[(12,81,1.36),(13.5,83,.44),(14,84,2.65),(17,83,.95),
            (18,81,1.46),(19.5,79,.4),(20,78,.94),(21,79,2.83)]
    for turn in range(2):
        b=44+turn*8
        tune=(other if alt else head)+(answer if turn else question)
        harmony=[Em,C,G,D,Am,C if turn else Em,D if turn else C,G if turn else B7]
        for t,k,d in tune:
            v=(.34 if not turn else .365)*(.79 if d<.7 else 1)
            put('Accordion',b,t,k-12,d,v)
            if turn or t<4 or 12<=t<16:
                put('Violins',b,t,k,d,.282 if turn else .184)
            if turn and t>=12:put('Flute',b,t,k,d,.188)
            if d>1:
                put('Piano R',b,t,k,d*.67,.24)
        # Tail figures start inside held notes, then pass to upper woodwind.
        reply=[(4.53,76,.38),(5,79,.46),(5.5,81,.4),(6,83,1.44),
               (7.52,81,.4),(8,79,.89),(9,78,1.9),(11,74,.82),
               (16.52,71,.4),(17,74,.47),(17.5,76,.41),(18,79,1.45),
               (19.5,76,.46),(20,72,.91),(21,75,2.4)]
        if not turn:line('Violins',b,reply,.24)
        else:line('Flute',b,reply[:8],.164)
        line('Clarinet',b,[(0,59,.85),(1,64,1.34),(2.5,64,.41),(3,67,2.79),
                           (6,62,2.82),(9,66,2.84)],.195)
        for j,(bass,lo,hi) in enumerate(harmony):
            bar=b+j
            p=1 if turn else .86
            put('Horn',bar,0, [55,60,59,57,57,60,62,59][j] if turn else [55,60,59,57,57,55,52,54][j],2.87,.214*p)
            put('Cellos',bar,0,bass,2.83,.265*p)
            put('Inner strings',bar,0,hi+12,2.88,.132*p)
            put('Piano L',bar,0,bass,2.29,.316*p)
            put('Pizzicato',bar,0,bass+12,1,.25*p)
            for t,k,w in [(0,lo,.21),(.5,hi,.102),(1.5,lo,.205),(2,hi,.18),(2.5,lo,.116)]:
                put('Violas',bar,t,k,.35,w*p)
            for t in [1.51,2.06]:
                put('Piano L',bar,t,lo,.32,.154*p)
                put('Piano L',bar,t+.012,hi,.30,.131*p)
            for t,k in enumerate([bass+12,lo,hi,lo+12,hi+12,lo+12]):
                put('Harp',bar,t/2,k,1.15,.123*p)
            k=bass-12 if bass>=45 else bass
            put('Bass drum',bar,0,36,1.93,.222*p)
            put('Timpani',bar,0,k,1.25,.235*p)
            put('Timpani',bar,1.5,k,.45,.145*p)
            put('Bass drum',bar,2,36,.69,.139*p)
            if j%2:put('Timpani',bar,2.53,k,.36,.145*p)
        put('Cymbal',b,-5.45,49,10,.102)
        put('Cymbal',b,0,51,6,.129)
    put('Cymbal',60,-5.43,49,11,.126)

def keyboard():
    parts['Piano R'][:]=[n for n in parts['Piano R'] if not 132<=n[0]<180]
    for q,k,d,v in parts.pop('Accordion'):
        parts['Piano R'].append((q,k+12,d,v*1.23))
        if d>1 or q>=168:
            parts['Piano R'].append((q+.018,k,d*.88,v*.62))
    # Let the piano speak through the held strings before their final swell.
    for name in ('Clarinet','Inner strings','Violins','Horn'):
        parts[name][:]=[(q,k,d,v*(.80 if 132<=q<156 else 1)) for q,k,d,v in parts[name]]

def concert():
    # Two broad B7 accents. Leave the last beat to the cymbal and room.
    for name in ('Piano R','Piano L','Violas','Timpani','Bass drum','Pizzicato'):
        parts[name][:]=[n for n in parts[name] if not 129<=n[0]<132]
    for t,top,v in [(0,78,.32),(1.25,83,.395)]:
        for k,w in [(35,.78),(47,.65)]:
            put('Piano L',43,t,k,.86,v*w)
        for k,w in [(63,.53),(69,.45),(71,.48),(top,1)]:
            put('Piano R',43,t+.013,k,.78,v*w)
        put('Violas',43,t,59,.58,v*.50)
        put('Timpani',43,t,35,.95,v*.43)
    put('Bass drum',43,0,36,1.22,.169)
    for i in range(16):
        b=44+i
        bass=[40,36,43,38,45,40,36,47,40,36,43,38,45,36,38,43][i]
        put('Piano L',b,.012,bass-12,1.87,.218 if i<8 else .248)
    # Open octaves on the outer voices. Add one inner note on sustained
    # melody notes, leaving the quick passing notes single.
    for start in [44,52]:
        for t,k in [(1,67),(3,72),(6,74),(9,69),(12,72)]:
            put('Piano R',start,t+.009,k,1.17,.193 if start==44 else .212)
    for t,k,d in [(15,71,1.55),(18,67,1.17),(21,71,1.05)]:
        put('Piano R',44,t+.01,k,d,.198)
    for t,k,d in [(14,76,2.46),(18,74,1.31),(21,71,2.55)]:
        put('Piano R',52,t+.01,k,d,.237)


def three_accents():
    # Let the descending violin answer alone at 11.04 s in the crest excerpt.
    parts['Piano R'][:]=[n for n in parts['Piano R']
                          if not (abs(n[0]-140.23)<.001 and n[1]==81)]
    for name,events in parts.items():
        if name=='Cymbal':
            events[:]=[(q,k,d,v*.56 if abs(q-126.55)<.001 else v) for q,k,d,v in events]
        else:
            events[:]=[(q,k,min(d,128.76-q) if 126<=q<128.76 else d,v)
                       for q,k,d,v in events if not 128.76<=q<132]
    for t,v in enumerate((.365,.39,.425)):
        for k,w in [(35,.70),(47,.60)]:
            put('Piano L',43,t,k,.48,v*w)
        for k,w in [(63,.53),(69,.46),(71,.49),(83,1)]:
            put('Piano R',43,t+.009,k,.45,v*w)
        put('Violas',43,t,59,.34,v*.52)
        put('Timpani',43,t,35,.48,v*.42)


def two_accents():
    for name in ('Piano L','Piano R','Violas','Timpani'):
        parts[name][:]=[n for n in parts[name] if not 129<=n[0]<132]
    for t,root,keys in [(0,38,[62,66,69,78]),(1.5,35,[63,69,71,83])]:
        for k,v in [(root,.29),(root+12,.235)]:
            put('Piano L',43,t,k,.66,v)
        for k,v in zip(keys,[.19,.17,.21,.415]):
            put('Piano R',43,t+.01,k,.62,v)
        put('Violas',43,t,keys[0],.44,.215)
        put('Timpani',43,t,root,.68,.26)
    parts['Cymbal'][:]=[n for n in parts['Cymbal'] if n[0]!=126.55]
    put('Cymbal',43,1.54,49,1.46,.24)
    parts['Piano R'][:]=[(q,k,2.94 if q==162 else d,v*1.205 if 132<=q<180 else v)
                         for q,k,d,v in parts['Piano R'] if q!=164.23]
    # One beat of bowed triplets suspended above the held piano note.
    for name in ('Violins','Flute'):
        parts[name][:]=[n for n in parts[name] if not 162<=n[0]<165]
    put('Flute',54,0,83,1.58,.138)
    put('Violins',54,0,83,1.74,.246)
    for i,k in enumerate([83,81,79]):
        put('Violins',54,2+i/3,k,.296,.28-.017*i)
    for name in ('Bass drum','Timpani'):
        parts[name][:]=[n for n in parts[name] if not 132<=n[0]<180]
    for i,root in enumerate([40,36,43,38,45,40,36,47,40,36,43,38,45,36,38,43]):
        b=44+i
        strength=.89 if i<8 else 1
        pitch=root-12 if root>=45 else root
        put('Bass drum',b,0,36,1.4,.36*strength)
        put('Timpani',b,0,pitch,.93,.245*strength)
        put('Timpani',b,1,pitch,.54,.22*strength)
        put('Bass drum',b,2,36,.68,.167*strength)
        if i%2 or i>=12:
            put('Timpani',b,2.51,pitch,.41,.19*strength)
