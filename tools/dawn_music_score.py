"""Half an Hour: complete orchestral title, 64 bars. Times in quarter notes."""
from dawn_music_phrases import title_phrases, Em, Bm, Am, B7
from collections import defaultdict

parts=defaultdict(list)
def put(part,b,t,k,d,v):
    parts[part].append((3*b+t,k,d,v))
def line(part,b,notes,v,shift=0):
    for t,k,d,*weight in notes:
        put(part,b,t,k+shift,d,v*(weight[0] if weight else 1))

# Voicings keep the inner lines close while the roots descend.
A=[(40,55,59),(38,55,59),(36,52,59),(45,55,60),
   (40,55,59),(38,54,57),(47,54,57),(36,52,55)]
G=(43,55,59); C=(36,52,55); D=(38,54,57); GB=(47,55,62)
B=[C,G,Am,D,C,GB,Am,B7]
dark=[Em,(38,55,59),C,Bm,Am,Em,(36,52,57),B7]
rise=[C,D,Em,GB,Am,C,(38,55,57),D]
light=[G,D,Em,Bm,C,GB,Am,D]
bars=[Em,Bm,Am,B7]+A*2+B+dark+rise+light+A+[G,C,D,G]
assert len(bars)==64
theme=title_phrases(8)
for b,(bass,lo,hi) in enumerate(bars):
    if b<20 or 28<=b<36 or 52<=b<63:
        vol=1 if b<12 else .80 if b<20 else .64 if b<36 else .84 if b<60 else .63
        put('Piano L',b,0,bass,2.78,.36*vol)
        for t,v in [(1.025,.145),(2.015,.11)]:
            put('Piano L',b,t,lo,.77,v*vol)
            put('Piano L',b,t+.016,hi,.78,v*.92*vol)
    if 12<=b<28 or 32<=b<60:
        strength=.11 if b<20 else .17 if b<28 else .10 if b<36 else .19
        if b in [15,19,23,27,35,39,43,47,51,55,59]:strength*=1.25
        for t,k in [(0,bass+12),(.5,lo),(1,hi),(1.5,lo+12),(2,hi+12),(2.5,lo+12)]:
            if b<20 and t not in (0,1.5,2.5):continue
            if 28<=b<40 and b%2==0:continue
            put('Harp',b,t,k,1.75,strength*(1 if t in (0,1.5) else .73))
    if 12<=b<60:
        level=.105 if b<20 else .17 if b<28 else .20 if b<36 else .23 if b<44 else .27 if b<52 else .18
        put('Cellos',b,0,bass,2.94,level)
        if b>=36:
            put('Pizzicato',b,0,bass+12,1.3,.24)
            if b<44:put('Pizzicato',b,2.50,lo,.44,.12)
        if b>=36 and b<56:
            for t,k,v in [(1,lo,.17),(1.5,hi,.10),(2,lo,.15),(2.5,hi,.085)]:
                if b>=44 and t%1:continue
                put('Violas',b,t,k,.45,v*(.74 if b<40 else 1))
                if not t%1:put('Violas',b,t+.016,hi,.46,v*.72)
    if b in range(16,28) or 30<=b<60:
        put('Inner strings',b,0,hi+12,2.97,.069 if b<24 else .10 if b<40 else .14)
    if b in [28,32,34,36,38,40,41,42,43,44,46,48,50,51,52,56]:
        put('Bass drum',b,0,36,3.5,.16 if b<36 else .25 if b in (44,52) else .195)
    if 36<=b<52:
        k=bass if bass<45 else bass-12
        put('Timpani',b,0,k,2.4,.19 if b<40 else .235)
        if b in (39,41,43,47,51):
            put('Timpani',b,2,k,.78,.125)
            put('Timpani',b,2.55,k,.4,.105)
for b in (36,44,52):
    put('Cymbal',b,-5.5,49,11,.087 if b==36 else .14)
    put('Cymbal',b,0,51,6,.08 if b==36 else .115)

# Piano, then woodwind relay, then the same 26 notes in full colour.
for b in (4,12,52):
    for i,phrase in enumerate(theme):
        for t,k,d,v in phrase:
            bar=b+i*4
            put('Piano R',bar,t,k,d,v*(1 if b==4 else .80 if b==12 else .90))
            if b==12:
                if i or d>.4:
                    put('Clarinet' if not i else 'Flute',bar,t,k-12 if not i else k,d,v*(.90 if i else .77))
            if b==52:
                put('Flute',bar,t,k,d,v*.69)
                if d>1:put('Violins',bar,t,k,d+.14,v*.39)
# One longer answering melody; only the last three notes change direction.
verse=[(0,79,2.45),(2.5,81,.46,.73),(3,83,2.14),(5.22,79,.7,.79),
       (6,76,1.52),(7.54,74,.44,.74),(8,72,.93,.79),(9,74,2.45)]
line('Flute',20,verse,.30)
line('Clarinet',24,verse[:4]+[(6,81,1.9),(8,79,.94,.85),(9,78,2.7)],.35,-12)
line('Violins',20,[(0,76,2.95),(3,74,2.89),(6,72,2.9),(9,69,2.42),
                   (12,76,2.84),(15,74,2.94),(18,72,2.8),(21,75,2.95)],.092)
for b in (21,25,29,33):
    line('Piano R',b,[(1.5,71,.44,.7),(2,74,.45,.76),(2.5,76,1.18)],.19)
# Low register statement and one held breath.
line('Clarinet',28,[(0,59,1),(1,64,1.5),(2.53,64,.4,.7),(3,67,2.93),
                    (6,64,2),(8,62,1),(9,59,2.22),(12,60,2.0),(14,64,.96),
                    (15,67,2.9),(18,69,1.94),(20,67,.9),(21,66,2.56)],.305)
line('Horn',30,[(0,55,2.85),(3,54,2.63),(6,52,2.85),(9,55,2.91),
                (12,57,2.96),(15,54,2.85)],.14)
# Overlapping calls climb the hill.
for i,k in enumerate([64,66,67,71,69,72,74,78]):
    b=36+i
    upper=[67,67,69,74,72,74,76,79][i]
    line('Piano R',b,[(0,k,1.27),(1.5,upper,.38,.64),(2,k,.70,.8)],.245)
    put('Violins',b,0,k,2.91,.125+.016*i)
    if i>=4:put('Horn',b,0,bars[b][1],2.85,.12+.018*i)
line('Flute',42,[(1,69,.95),(2,71,.9),(3,74,1.5),(4.53,76,.44),(5,78,.92)],.24)
# The broad return stretches the first leap out over a horn chorale.
crest=[(0,79,2.5),(2.5,81,.46,.83),(3,81,1.48),(4.5,78,.48,.85),(5,74,.94,.79),
       (6,83,2.97),(9,78,1.96),(11,79,.96,.9),(12,81,1.49),(13.5,79,.47,.83),
       (14,76,.94),(15,74,2.25),(17.5,71,.46,.77),(18,72,1.93),(20,76,.95),(21,74,2.75)]
line('Violins',44,crest,.32)
line('Clarinet',44,crest,.22,-12)
line('Flute',44,crest[:10],.17)
line('Horn',44,[(0,59,2.96),(3,62,2.95),(6,64,2.94),(9,59,2.86),
                (12,60,2.98),(15,59,2.93),(18,57,2.95),(21,54,2.92)],.245)
for b in range(44,52):
    bass,lo,hi=bars[b]
    put('Piano L',b,0,bass,2.82,.28)
    put('Piano R',b,1,lo+12,.8,.145)
    put('Piano R',b,2,hi+12,.85,.14)
line('Clarinet',52,[(0,67,2.91),(3,62,2.89),(6,64,2.9),(9,60,2.37),
                    (12,59,2.77),(15,62,2.94),(18,66,2.95),(21,64,2.6)],.153)
# A quiet answer, only the first four notes, then home.
line('Piano R',60,[(0,71,.93),(1,76,1.4),(2.51,76,.43,.62),(3.06,79,2.4,.9),
                   (6,78,1.52,.77),(7.55,74,1.39,.68),(9.06,71,4.7,.73)],.276)
line('Piano L',63,[(0,43,4.77),(.02,55,4.65,.48),(.043,62,4.65,.45)],.254)
line('Harp',61,[(0,48,3),(.13,55,3),(.28,64,3),(.48,71,3),(.74,76,3)],.105)


def reprise():
    """Second orchestration. Preserve all bars outside the two requested passages."""
    for name,events in parts.items():
        events[:]=[(t,k,d,v) for t,k,d,v in events
                   if not (60<=t<84 and name in ('Piano R','Harp'))
                   and not (132<=t<156 and name!='Cymbal')]
    # The left hand walks under the longer wind phrase. The four opening
    # notes are detached, in the space between the harp and the flute.
    for i,(bass,lo,hi) in enumerate(B):
        b=20+i
        put('Piano L',b,0,bass,2.64,.235)
        for t,v in [(1.025,.102),(2.015,.079)]:
            put('Piano L',b,t,lo,.62,v)
            put('Piano L',b,t+.016,hi,.63,v*.92)
        if i%4>=2:
            for t,k in [(0,bass+12),(.51,lo),(1,hi),(1.54,lo+12),(2,hi+12)]:
                put('Harp',b,t,k,1.25,.117)
    for b in (20,24):
        for t,k,d,v in theme[0][:4]:
            put('Piano R',b,t,k,.28 if d<.6 else .46,v*.67)
        line('Piano R',b,[(4.52,74,.31,.74),(5.06,71,.36,.61)],.16)

    # A broad four-note call over a low minor cadence. The inner strings
    # carry the thirds while short bows lean into the off-beat.
    change=[Em,C,G,D,Am,(47,52,55),C,B7]
    for i,(bass,lo,hi) in enumerate(change):
        b=44+i
        put('Cellos',b,0,bass,2.87,.282)
        if i in (1,3,5):
            put('Pizzicato',b,1.51,lo,.42,.18)
            put('Piano L',b,1.5,lo,.40,.205)
            put('Piano L',b,1.52,hi,.36,.173)
        put('Inner strings',b,0,[67,72,71,69,72,71,72,69][i],2.90,.145)
        put('Piano L',b,0,bass,2.5,.30)
        put('Pizzicato',b,0,bass+12,1.1,.224)
        for t,k,v in [(0,lo,.215),(1.49,hi,.198),(2,lo,.145),(2.54,hi,.116)]:
            if i==7 and t>=2:continue
            put('Violas',b,t,k,.34,v)
        for t,k in [(0,bass+12),(.51,lo),(1,hi),(1.51,lo+12),(2,hi+12),(2.5,lo+12)]:
            if i==7 and t>1:continue
            put('Harp',b,t,k,1.38,.135 if t%1 else .175)
        if i in (0,2,4,6,7):
            put('Bass drum',b,0,36,2.65,.27 if i in (0,4) else .19)
        put('Timpani',b,0,bass-12 if bass>=45 else bass,1.75,.23)
        if i in (1,3,5,6):
            put('Timpani',b,1.52,bass-12 if bass>=45 else bass,.64,.135)
    # Stretch the original opening leap and its repeated note across two bars.
    call=[(0,59,1.86),(2,64,2.42),(4.53,64,.46,.76),(5.05,67,2.92),
          (8,62,.94,.86),(9,57,1.94),(11,54,.93,.83)]
    line('Horn',44,call,.392)
    line('Clarinet',44,call,.201)
    # High strings hold across barlines, then take the call from the horn.
    song=[(0,83,3.43),(3.5,81,.49,.86),(4,79,1.94),(6,74,1.48,.84),
          (7.5,79,1.45),(9,78,1.52),(10.54,74,1.30,.83),
          (12,71,.92,.78),(13,76,1.38),(14.51,76,.43,.73),(15.02,79,1.46),
          (16.52,81,.46,.93),(17,83,.9),(18,84,1.94),(20,83,.95,.87),
          (21,81,1.42),(22.5,78,.46,.83),(23,75,.79,.84)]
    line('Violins',44,song[:7],.251)
    line('Violins',44,song[7:],.318)
    line('Flute',44,song[2:7],.126)
    line('Flute',48,theme[0][:4],.53)
    line('Horn',48,[(0,57,2.92),(3,59,2.92),(6,60,2.87),(9,59,2.52)],.29)
    line('Clarinet',48,[(0,64,2.85),(3,67,2.91),(6,64,2.95),(9,63,2.72)],.196)
    for b in (44,48):
        for t,k,d,v in theme[0][:4]:
            put('Piano R',b,t,k,d,v*.70)
