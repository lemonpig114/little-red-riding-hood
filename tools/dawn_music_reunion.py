"""Second morning. Keep the six-beat pickup and sixteen-bar D9 harmonic map."""
import subprocess
import numpy as np
import soundfile as sf
import dawn_music_wolf_meeting as m

folder=m.Path(__file__).resolve().parents[1]/'godot_project/opening/morning'
ref,s=sf.read(folder/'wolf_visit.wav',dtype='float32')
assert s==m.sr
# Keep the pitch of every sample. Re-time notes, not the recorded mix.
m.beat=60/116
m.e.beats=.32+m.beat*np.arange(160)
start=m.at(30)-round(.16*s)
loop=round(6*m.beat*s)
end=start+loop+round(64*m.beat*s)
# Keep the old accompaniment and greeting, let the piano finish the answer.
for name,notes in m.e.parts.items():
    notes[:]=[ev for ev in notes if 30<=ev[0]<100 and name in ('Piano L','Pizzicato')]
m.wind.fill(0)
for q,k,d,v in m.bassoon_notes.copy():
    if 30<=q<40 or 44<=q<50 or 68<=q<74 or 84<=q<88 or 92<=q<99:
        m.reed(q,k,d,v)
def piano(q,events,v=.173):
    m.phrase('Piano R',q,events,v)
def bow(q,events,v=.075):
    m.phrase('Cellos',q,events,v)

# A question interrupted, then the same figure extended by one note.
red=[(0,71,.45),(.5,76,1.32),(2,76,.47),(2.5,79,1.21)]
piano(39.5,red[:3])
bow(40,[(0,48,2.83)])
piano(47.5,red)
piano(52,[(0,79,1.32),(1.5,78,.44),(2,74,1.42),(4,69,.72),(5,74,1.75)])
bow(51.5,[(0,47,.48),(.5,48,.43),(1,47,.92),(2,43,1.78),(4.5,38,2.85)])
# The wolf quietly completes the phrase she held back.
m.reply(60,.119)
bow(63,[(0,45,.83),(1,47,3.28)],.10)
piano(63.5,[(0,72,.41),(.5,71,1.32),(2,66,.58),(3,63,.87)],.149)
m.reed(67,51,.42,.105)
piano(71.5,red,.159)
for i in (10,11):
    q=68+4*(i-8)
    for k,n in zip(m.ninth()[i][::2],m.ninth()[i][1::2]):
        if k:m.note('Cellos',q,abs(k)-12,n*.49,.112 if k<0 else .082)
        q+=n*.5
m.phrase('Flute',76,[(0,76,1.22),(1.5,72,.41),(2,69,1.53),(4,71,1.14),(5.5,66,.38),(6,63,1.23)],.119)
piano(87.5,red)
bow(88,[(0,48,2.84),(4,43,3.4),(8,38,2.8)])
piano(93.5,[(0,71,.4),(.5,74,1.05),(2,71,.39),(2.5,69,1.32),(4.5,66,1.4)],.134)

def short_bows(road,q0,racing):
    m.e.parts['Violas']=[]
    for i,(root,lo,hi) in enumerate(road):
        strength=.108 if racing else .079*min(1.,(i+1)/5)
        for j,k in enumerate([lo,hi,lo,hi,lo,hi,lo,hi]):
            if not racing and (i==0 or j in (2,6) or (i%4==3 and j>=5)):continue
            v=strength*[1,.57,.68,.88,.79,.51,.86,.56][j]
            m.note('Violas',q0+4*i+j*.5,k,.25 if j%2 else .32,v)
short_bows(m.road,36,False)
m.e.parts['Inner strings']=[]
for i,k in enumerate([67,64,67,67,71,69,64,66,67,64,69,66,67,64,62,66]):
    if i>=2:m.note('Inner strings',36+i*4,k,3.88,.046 if i<6 else .068)
dry=sum(m.e.voice(n) for n in m.e.parts)
mix=dry+.29*m.e.room(dry)+m.wind+.31*m.e.room(m.wind)
cue=mix[start:end].copy()
cue[:round(.16*s)]*=np.linspace(0,1,round(.16*s))[:,None]
# Wrap releases across the seam, matching the same downbeat as the first encounter.
n=2*s
cue[loop:loop+n]+=mix[end:end+n]*np.linspace(1,0,n)[:,None]
fade=round(.16*s)
w=np.linspace(0,1,fade)[:,None]
cue[loop-fade:loop]=cue[loop-fade:loop]*(1-w)+cue[-fade:]*w
gain=np.sqrt(np.mean(ref**2)/np.mean(cue**2))
cue=.9*np.tanh(cue*gain/.85)
sf.write(folder/'wolf_reunion.wav',cue,s,subtype='PCM_16')
print(len(cue)/s,abs(cue).max(),np.std(cue),np.std(ref),max(abs(cue[-1]-cue[loop])))
def preview(name,data):
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(s),'-ac','2','-i','-','-b:a','256k',str(m.dest/name)],input=data.astype('<f4').tobytes(),check=True)
preview('Second_morning.mp3',np.concatenate([cue,cue[loop:loop+4*s]*np.linspace(1,0,4*s)[:,None]]))
def clip(x):
    y=x[:18*s].copy()
    y[-s:]*=np.linspace(1,0,s)[:,None]
    return y
preview('Meeting_AB.mp3',np.concatenate([clip(ref),np.zeros((s,2)),clip(cue)]))

# Reproduce the in-game crossfade for a direct walk from the windmill.
entry=.32-.16+8*3*60/108
t=np.arange(round((entry+23)*s))/s
pos=t-entry
def smooth(x):
    u=np.clip(x,0,1)
    return u*u*(3-2*u)
bed=np.zeros((len(t),2))
for stem,beats in zip(('pulse','melody','pizz','harp','flute','strings'),(6,3,4,5,3,6)):
    x,r=sf.read(folder/(stem+'.wav'))
    assert r==s
    bed+=x[np.arange(len(t))%len(x)]*((1-np.exp(-1.8*t))*(1-smooth(pos/(beats*60/108))))[:,None]
i=round(entry*s)
bed[i:]+=cue[:len(t)-i]*(.04+.96*smooth(pos[i:]/(4*m.beat)))[:,None]
bed*=((1-smooth((t-t[-1]+1.35)/1.35))*.8)[:,None]
assert abs(bed).max()<1
preview('Windmill_to_wolf.mp3',bed)

# The wolf takes long strides. Let the strings carry the motion under half-phrases of D9.
m.beat=60/132
m.e.beats=.32+m.beat*np.arange(160)
m.wind.fill(0)
for name in ['Violins','Bass drum','Timpani']:m.e.parts[name]=[]
for notes in m.e.parts.values():notes.clear()
road=[m.em,m.c,m.em,m.c,m.g,m.d,m.am,m.b,m.em,m.c,m.am,m.b,m.em,m.c,m.am,m.b]
for i,(root,lo,hi) in enumerate(road):
    q=8+i*4
    m.note('Pizzicato',q,root+12,.58,.093)
    m.note('Pizzicato',q+2.5,root+19,.36,.056)
    bow(q,[(0,root,2.34),(2.5,root+12,1.28)],.106)
    # A soft skin pulse and occasional pitched response under the bow changes.
    m.note('Bass drum',q,36,.57,.081 if i%2==0 else .055)
    if i%4!=3:m.note('Timpani',q+2.5,root,.42,.057)
    if i%4==1:m.note('Bass drum',q+3.5,36,.23,.035)
    if i in (0,4,8,12):
        m.reed(q,59,.94,.137)
        m.reed(q+1,60,.32,.094)
        m.reed(q+1.5,59,.88,.111)
        m.reed(q+2.5,55,1.22,.105)
    if i in (1,9,13):
        m.reed(q,52,1.36,.092)
        m.reed(q+1.5,55,.46,.074)
        m.reed(q+2,60,1.62,.095)
    if i in (3,7,11,15):
        m.reed(q+2,55 if i==3 else 54,.72,.074)
        m.reed(q+3,52 if i==3 else 51,.86,.091)
    m.note('Inner strings',q,[64,64,67,64,62,62,64,63,64,64,64,66,67,64,64,63][i],3.96,.079)
short_bows(road,8,True)
# Space between strokes so the wolf sounds unhurried.
m.e.parts['Violas']=[ev for ev in m.e.parts['Violas'] if round(ev[0]*2)%8 not in (2,7)]
for i,keys in enumerate([(71,72,71,67),(71,69,67,64),(71,72,71,67),(69,66,63,66)]):
    q=8+16*i
    m.phrase('Violins',q,[(0,keys[0],3.84),(4,keys[1],3.66),(8,keys[2],1.52),
        (9.5,keys[3],2.38),(12,64 if i==0 else 63,3.42)],.093 if i<2 else .119)
# Preserve the last release and the first attack when the pursuit loops.
def circle(x):
    begin=m.at(8)
    size=round(64*m.beat*s)
    # Include the bow attacks preceding the downbeat in the end of the loop.
    y=x[begin:begin+size].copy()
    y[:s*2]+=x[begin+size:begin+size+s*2]*np.linspace(1,0,s*2)[:,None]
    y[-s:]+=x[begin-s:begin]
    return y
dry=sum(m.e.voice(n) for n in m.e.parts)
run=circle(dry+.27*m.e.room(dry)+m.wind+.29*m.e.room(m.wind))
run=.89*np.tanh(run*.145/np.std(run))
sf.write(folder/'wolf_run.wav',run,s,subtype='PCM_16')
# At the rail the wolf glances back. One last downward turn, no piano.
for notes in m.e.parts.values():notes.clear()
m.wind.fill(0)
m.phrase('Violins',8,[(0,71,1.5),(1.5,72,.49),(2,71,2.95),(5,67,2.85),(8,64,5.35)],.128)
m.phrase('Inner strings',8,[(0,67,3.88),(4,64,3.91),(8,59,5.31)],.086)
bow(8,[(0,40,3.97),(4,36,3.83),(8,40,5.5)],.096)
m.note('Bass drum',8,36,.81,.072)
m.note('Timpani',10.5,40,.57,.058)
for dt,k,dur in [(0,59,1.39),(1.5,60,.38),(2,59,1.91),(4,55,1.43),(6,52,2.28)]:
    m.reed(8+dt,k,dur,.106)
dry=sum(m.e.voice(n) for n in m.e.parts)+m.wind
answer=(dry+.35*m.e.room(dry))[m.at(8)-round(.12*s):m.at(24)].copy()
answer=.87*np.tanh(answer*.105/np.std(answer))
answer[-s:]*=np.linspace(1,0,s)[:,None]
sf.write(folder/'wolf_rail.wav',answer,s,subtype='PCM_16')
def join(a,b,seconds):
    n=round(seconds*s)
    f=np.linspace(0,1,n)[:,None]
    return np.concatenate([a[:-n],a[-n:]*(1-f)+b[:n]*f,b[n:]])
preview('Chase_strings.mp3',join(join(cue[:round(21.2*s)],run,.62),answer,.55))
print('run',len(run)/s,np.std(run),'answer',len(answer)/s)

import dawn_music_accel
dawn_music_accel.build()
