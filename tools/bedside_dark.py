"""Non-musical props, blackout and muffled room. Run bedside_guide.ps1 first."""
from bedside_foley import OUT, SR, OAK, PLANK, RIM, GLASS, SPRING, Prop, clock, spectrum, u, pi
import numpy as np
import wave

def read(path):
    with wave.open(str(path),'rb') as f:
        assert f.getsampwidth()==2
        a=np.frombuffer(f.readframes(f.getnframes()),'<i2').reshape(-1,f.getnchannels())/32768.
        return a.mean(axis=1),f.getframerate()

def save(name,stereo,peak=.86):
    stereo=stereo-stereo.mean(axis=1,keepdims=True)
    stereo=np.tanh(stereo*(1.55/abs(stereo).max()))
    stereo*=peak/abs(stereo).max()
    n=stereo.shape[1]
    stereo*=np.clip(np.minimum(np.arange(n),np.arange(n)[::-1])/80.,0,1)
    with wave.open(str(OUT/(name+'.wav')),'wb') as w:
        w.setparams((2,2,SR,n,'NONE',''))
        w.writeframes((stereo.T*32767.).astype('<i2').tobytes())
    print(name,round(n/SR,3),round(20*np.log10(stereo.std()),1))

def filter_band(x,low,high):
    f=np.fft.rfftfreq(len(x),1/SR)
    return np.fft.irfft(np.fft.rfft(x)/np.sqrt((1+(f/high)**6)*(1+(low/(1+f))**4)),n=len(x))

def veiled(name,p,high,decay,dry,peak):
    # Attenuate the upper transients, diffuse the reflections independently per ear.
    out=[]
    for j,ch in enumerate(p.stereo):
        wet=filter_band(ch,31,high*.66)
        t=clock(decay*6)
        ir=spectrum(t,48,high)*np.exp(-t/decay)*np.minimum(1,t/.032)
        ir[:int(SR*.014)]=0
        n=len(ch)+len(ir)
        tail=np.fft.irfft(np.fft.rfft(wet,n)*np.fft.rfft(ir,n),n)[:len(ch)]
        tail*=wet.std()/max(tail.std(),1e-9)
        out.append(filter_band(ch,44,high)*dry+tail)
    save(name,np.array(out),peak)

def main():
    # Tinder scraping, catching, little bursts of hot wax.
    p=Prop(1.32,.17)
    p.tap(.04,.25,SPRING)
    p.swish(.07,.19,.22,1250,7530,.77,.44)
    p.tap(.205,.49,OAK,.0006,.62)
    p.swish(.203,.64,.22,115,1530,.11,.26)
    for _ in range(18):p.swish(u(.22,.95),u(.003,.027),u(.01,.09),1750,8000)
    save('kindle',p.stereo)
    p=Prop(.68,-.18)
    p.tap(.014,.58,OAK,.001)
    p.tap(.041,.21,RIM)
    p.cloth(.055,.36,.055)
    save('basket_set',p.stereo)
    # White hiss, air pressure and a widening band of abrasive noise, no pitched layers.
    p=Prop(4.56)
    t=p.t
    a=t/4.56
    p.put(0,spectrum(t,42,142)*(.035+.65*a**1.7))
    p.put(0,spectrum(t,175,1640)*a**2.8*.39)
    for i in range(2):
        p.stereo[i]+=spectrum(t,1000,10700)*(.035*a+.41*a**5)
        p.stereo[i]+=u(-1,1)*spectrum(t,140,650)*a**3*.29
        p.stereo[i]+=np.random.default_rng(81+i).normal(size=len(t))*(.008+.072*a**2)
    save('pressure',p.stereo)
    # Bed frame, body weight and the brass candlestick and ceramics hitting the floor.
    p=Prop(2.86,.22)
    p.swish(.0,.32,.26,240,2550,.58,.33)
    p.creak(.0,.172,105,.21)
    p.tap(.112,.93,OAK)
    p.tap(.135,1.28,PLANK,.0014,.45)
    q=clock(.46)
    y=np.sin(2*pi*(41*q+2.8*(1-np.exp(-32*q))))
    p.put(.141,(y*1.34+spectrum(q,37,148)*.62+spectrum(q,212,6100)*.26)*np.exp(-q/.164),.0)
    for when,level,pan in [(.186,1.2,.38),(.241,.73,-.31),(.317,.82,.13),(.43,.36,-.22)]:
        p.tap(when,level,PLANK,.001,.81,pan)
        p.tap(when+.003,.56*level,RIM,.0003,.32,pan)
    for _ in range(59):
        at=u(.244,.597)
        p.tap(at,u(.04,.35),[(u(654,6900),1.,u(.006,.073)) for j in range(3)],.00035,.42,u(-.85,.85))
    # The noise bed cuts to silence at .64. Debris continues bouncing in the dark.
    old_state=__import__('bedside_foley').rand.bit_generator.state
    for at,amp,pan in [(.59,.52,.17),(.81,.34,-.16),(1.17,.21,-.44),(1.45,.13,-.54)]:
        p.tap(at,amp,OAK,.0016,.48,pan)
        p.tap(at+.009,amp*.76,GLASS,.00045,.24,pan)
    for j in range(39):
        at=.55+min(1.73,u(0,1)**2*1.73)
        p.tap(at,.32*np.exp(-1.8*(at-.55))*u(.44,1.),[(u(1050,4200),1.,u(.009,.064)) for i in range(3)],pan=u(-.87,.62))
    for k in range(2):
        noise=spectrum(p.t,78,1300)
        p.stereo[k]+=.123*noise*np.exp(-np.maximum(0,p.t-.46)/.41)*np.clip((p.t-.46)*24,0,1)
    __import__('bedside_foley').rand.bit_generator.state=old_state
    save('collapse',p.stereo,.91)
    # A second visit to the room heard through an obstruction.
    p=Prop(3.2,-.52)
    d,_=read(OUT/'door.wav')
    p.put(.15,np.interp(np.arange(0,len(d),.79),np.arange(len(d)),d)*1.5)
    p.tap(.02,.35,OAK)
    p.tap(.23,.18,PLANK)
    p.tap(1.55,.63,PLANK)
    p.tap(1.58,.18,OAK)
    p.tap(2.23,.25,PLANK,pan=-.25)
    p.tap(2.68,.31,PLANK,pan=-.11)
    veiled('far_door',p,770,.23,1.55,.62)
    p=Prop(3.66)
    p.tap(.028,.25,SPRING)
    p.tap(.116,.13,OAK)
    for at,amp,pan in [(.314,1.,-.17),(.367,.54,.46),(.454,.23,-.56)]:
        q=clock(1.68)
        z=sum(spectrum(q,lo,hi)*np.exp(-q/span)*vol for lo,hi,span,vol in [
            (48,178,.29,.92),(170,677,.12,1.1),(700,8000,.021,2.1)])
        p.put(at,amp*z,pan)
    p.tap(.323,1.15,PLANK,.00034,1.9)
    p.swish(.57,1.9,.13,54,112,.14)
    veiled('far_shot',p,1080,.43,1.46,.85)
    p=Prop(12.85)
    t=p.t
    env=np.interp(t,[0.,1.,3.2,3.6,6.1,10.8,12.85],[0,.26,.19,.81,.38,.16,0])
    for j in range(2):
        p.stereo[j]+=(spectrum(t,46,106)+.21*spectrum(t,118,478)+.06*spectrum(t,410,1600))*env
    save('submerged',p.stereo,.39)
    for j in range(2):
        source,rate=read(OUT.parents[2]/'exports/dawn/live'/f'guide{j}.wav')
        voice=np.interp(np.arange(0,len(source),.916*rate/SR),np.arange(len(source)),source)
        p=Prop(len(voice)/SR+1.47,-.24+.16*j)
        p.put(.01,voice)
        veiled('hunter'+str(j),p,1290+j*630,.278,2.21+j*.76,.74)

if __name__=='__main__':main()
