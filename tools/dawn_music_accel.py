"""Run after dawn_music_reunion.py. The first four beats accelerate once, outside the loop."""
import numpy as np
import soundfile as sf
import subprocess
import dawn_music_wolf_meeting as m

def build():
    folder=m.Path(__file__).resolve().parents[1]/'godot_project/opening/morning'
    def read(name):
        x,r=sf.read(folder/(name+'.wav'),dtype='float32')
        assert r==m.sr
        return x
    cue,run,rail=map(read,('wolf_reunion','wolf_run','wolf_rail'))
    s=m.sr
    pre=.72
    # Integrate a linear BPM ramp in time and invert its beat count.
    duration=480/(116+132)
    slope=16/duration
    def at(q):
        return 120*q/(116+np.sqrt(116**2+120*slope*q))
    beat0=60/116
    beat1=60/132
    grid=np.arange(160)-8
    m.e.beats=np.array([.32+8*beat0+(i*beat0 if i<0 else at(i) if i<=4 else duration+(i-4)*beat1) for i in grid])
    m.e.parts={n:[] for n in ('Cellos','Inner strings','Violins','Violas','Pizzicato','Bass drum','Timpani')}
    m.note('Cellos',8,47,3.86,.111)
    m.note('Inner strings',8,59,3.82,.085)
    m.note('Violins',8,66,1.85,.063)
    m.note('Violins',10,67,1.32,.095)
    m.note('Violins',11.45,66,.49,.078)
    # Same offbeat gaps as the chase. Leave room for the low drum to arrive.
    for j,k in enumerate([54,59,0,54,59,60,59,0]):
        if k:m.note('Violas',8+.5*j,k,.31,.052+.006*j)
    for j,k in enumerate([47,54,47,54]):
        m.note('Pizzicato',8+j,k,.45,.061+.012*j)
    m.note('Bass drum',10,36,.50,.055)
    m.note('Timpani',10.5,35,.38,.041)
    dry=sum(m.e.voice(n) for n in m.e.parts)
    start=round((m.e.sec(8)-pre)*s)
    edge=round((pre+duration)*s)
    layer=(dry+.30*m.e.room(dry))[start:start+edge+s].copy()
    t=np.arange(len(layer))/s-pre
    layer=.88*np.tanh(layer*.112/np.std(layer[(t>0)&(t<duration)]))
    layer*=np.interp(t,[-.11,0,.42,1.45,duration,duration+.36,duration+.97],[0,.46,.70,1,.88,.32,0])[:,None]
    # Feed in the actual attack ahead of the downbeat. Keep the first pass
    # separate so the bridge release never comes back on subsequent laps.
    n=round(.10*s)
    x=np.concatenate([layer[:edge],run.copy(),run])
    x[edge-n:edge]+=run[-n:]*np.linspace(0,1,n)[:,None]
    x[edge:edge+s]+=layer[edge:]
    assert abs(x).max()<.99
    sf.write(folder/'wolf_accel.wav',x,s,subtype='PCM_16')
    # The rail phrase has its first downbeat at .12. Supply the same cueing headroom.
    ending=np.pad(rail,((round((pre-.12)*s),0),(0,0)))
    sf.write(folder/'wolf_landing.wav',ending,s,subtype='PCM_16')
    def splice(a,b,beat):
        p=round((beat-pre)*s)
        y=np.zeros((p+len(b),2))
        f=np.clip((np.arange(p+len(b))/s-beat+.145)/.20,0,1)
        y[:len(a)]=a[:len(y)]*(1-f[:len(a)]**2*(3-2*f[:len(a)]))[:,None]
        y[p:]+=b
        return y
    hit=.16+41*beat0
    demo=splice(cue,x[:edge+round(36*beat1*s)],hit)
    demo=splice(demo,ending,hit+duration+32*beat1)
    demo[:round(.45*s)]*=np.linspace(0,1,round(.45*s))[:,None]
    assert abs(demo).max()<1
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(s),'-ac','2','-i','-','-b:a','256k',str(m.dest/'Into_the_chase.mp3')],input=demo.astype('<f4').tobytes(),check=True)
    print('beats', [round(at(q),5) for q in range(5)],'edge',edge,'loop',edge+len(run),'peak',abs(demo).max(),'seam',max(abs(x[-1]-x[edge+len(run)])))
if __name__=='__main__':build()
