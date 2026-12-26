"""Render the bedroom props and room responses. Python 3 + NumPy only.

No input recordings. The coordinates for pan run from -1 (door) to +1 (bed).
The bottle travels across the boards from the bedside towards the doorway.
"""
import wave
from pathlib import Path
import numpy as np

OUT = Path(__file__).resolve().parents[1] / "godot_project/opening/bed_audio"
SR = 44100
rand = np.random.default_rng(71239)
u = rand.uniform
pi = np.pi


def clock(d):
    return np.arange(round(d * SR)) / SR


def spectrum(t, lo, hi, slope=3):
    f = np.fft.rfftfreq(len(t), 1 / SR)
    # Butterworth shoulders. Circular filtering also keeps the room loop periodic.
    weight = (1 + (lo / np.maximum(f, .01)) ** (2*slope)) ** -.5
    weight /= np.sqrt(1 + (f / hi) ** (2*slope))
    y = np.fft.irfft(np.fft.rfft(rand.normal(size=len(t))) * weight, n=len(t))
    return y / (y.std() + 1.e-10)


def room_response(reflections):
    t = clock(.33)
    tail = (.0034 * spectrum(t, 140, 5600) + .0025 * spectrum(t, 75, 1400)) * np.exp(-t/.052)
    tail[t < .012] = 0
    for delay, a in reflections:
        start = int(delay * SR / 1000)
        tail[start:start+5] += a * np.array([.09, .24, .32, .25, .10])
    return tail


IR = [room_response([(6.1,.19), (10.2,-.11), (13.6,.13), (21.5,.09), (31.3,-.058)]),
      room_response([(5.6,.13), (8.9,.17), (15.1,-.095), (25.2,-.11), (29.4,.063)])]


class Prop:
    def __init__(self, duration, pan=0):
        self.t = clock(duration)
        self.stereo = np.zeros((2, len(self.t)))
        self.pan = pan

    def put(self, at, mono, pan=None):
        p = self.pan if pan is None else pan
        a = round(at * SR)
        n = min(self.stereo.shape[1] - a, len(mono))
        if n > 0:
            gain = np.sqrt(np.array([1-p,1+p])).reshape(2,-1)
            self.stereo[:, a:a+n] += mono[None, :n] * gain[:, :n]

    def tap(self, at, level, modes, attack=.0004, noise=0.22, pan=None):
        # Each mode is a separately damped bending mode of the struck object.
        t = clock(min(.68, max(decay for _, _, decay in modes)*6))
        y = sum(a*np.sin(2*pi*f*t)*np.exp(-t/tau) for f, a, tau in modes)
        y += noise*spectrum(t, 310, 8000)*np.exp(-t/.003)
        self.put(at, y*level*(1-np.exp(-t/attack)), pan)

    def swish(self, at, d, level, lo, hi, peak=.35, grain=0., pan=None):
        t = clock(d)
        curve = np.interp(t/d, [0, peak, 1], [0, .5, 1])
        env = np.sin(pi*curve)**2
        rubbing = np.maximum(.04, 1 + grain*spectrum(t, 32, 140, 2))
        self.put(at, spectrum(t, lo, hi)*env*rubbing*level, pan)

    def cloth(self, at, d, level, pan=None):
        self.swish(at, d, level, 300, 1450, .51, .47, pan)
        self.swish(at, d, level*.46, 1650, 5400, .4, .55, pan)
        self.swish(at, d, level*.24, 5200, 9900, .58, .3, pan)
        for _ in range(int(52*d)):
            x = u(.04,.94)
            self.swish(at+d*x, u(.009,.033), level*u(.1, .56)*np.sin(pi*x), 900, 4900, .33, .22, pan)

    def creak(self, at, d, f, level, pan=None):
        # Friction noise, irregular stick-slip and the secondary squeal of a hinge.
        t = clock(d)
        curve = np.interp(t/d, [0,.28,.43,.72,1], [.84,1.19,.97,1.06,.79])
        freq = f * curve * (1 + .057*spectrum(t, 4, 29) + .084*spectrum(t, 73, 270))
        rot = 2*pi*np.cumsum(freq) / SR
        y = .31*np.sin(rot) + .24*np.sin(2*rot) + .18*np.sin(3*rot) + .08*np.sin(6*rot)
        y += .14*spectrum(t, f, 7*f)
        env = np.sin(pi*t/d)**.8 * np.clip(.84+.45*spectrum(t, 7, 58), .03, 1.2)
        self.put(at, level*y*env, pan)

    def save(self, name, reflections=1., loop=False):
        n = len(self.t)
        length = n if loop else n+len(IR[0])
        reflected = np.fft.rfft(self.stereo.mean(axis=0), n=length)
        for ch in range(2):
            self.stereo[ch] += reflections*np.fft.irfft(reflected*np.fft.rfft(IR[ch],n=length), n=length)[:n]
        self.stereo -= self.stereo.mean(axis=1, keepdims=True)
        if not loop:
            self.stereo *= np.clip((self.t[-1]-self.t)/.038, 0, 1)*np.clip(self.t/.001, 0, 1)
        # Preserve transient shape; intensity relative to other props is mixed in engine.
        self.stereo = np.tanh(self.stereo / abs(self.stereo).max()*1.04)
        y = (self.stereo * (10**(-4/20) / abs(self.stereo).max()))
        with wave.open(str(OUT / (name+'.wav')), 'wb') as file:
            file.setparams((2,2,SR,n,'NONE','not compressed'))
            file.writeframes(np.rint(y.T*32767).astype('<i2').tobytes())
        with wave.open(str(OUT / (name+'.wav')), 'rb') as file:
            assert file.getnchannels()==2 and file.getframerate()==SR and file.getsampwidth()==2
            x = np.frombuffer(file.readframes(n), '<i2').astype(float).reshape(-1,2)/32768
            assert len(x)==n and abs(x).max() < .64 and np.all(x.std(axis=0)>.001)
            assert np.max(abs(x[-1]-x[0])) < (.15 if loop else .002)
            print(f'{name:8} {n/SR:5.2f}s peak {20*np.log10(abs(x).max()):5.1f} RMS {20*np.log10(x.std()):5.1f} dBFS')


OAK = [(119,.82,.042), (216,.55,.034), (347,.39,.020), (518,.19,.013), (771,.18,.008)]
PLANK = [(69,.88,.067), (131,.59,.049), (198,.46,.03), (281,.36,.025), (506,.14,.012)]
RIM = [(1124,.45,.083), (1883,.55,.12), (2967,.23,.048), (4987,.15,.039)]
GLASS = [(659,.47,.034), (1543,.41,.053), (2611,.23,.038), (4691,.14,.015)]
SPRING = [(884,.41,.007), (2118,.23,.018), (3923,.38,.012), (6122,.28,.009)]


def render():
    OUT.mkdir(parents=True, exist_ok=True)
    door = Prop(1.75, -.41)
    door.tap(.012,.36,OAK)
    door.tap(.039,.13,SPRING)
    door.swish(.038,1.34,.061,50,295,.42,.14)
    door.creak(.079,.34,236,.15)
    door.creak(.228,.87,128,.135)
    door.creak(.79,.43,253,.093)
    t = clock(1.1)
    hinge = 503 + np.interp(t,[0,.14,.29,.62,.78,.99,1.1],[-51,20,12,66,55,-5,-91])
    phase = 2*pi*np.cumsum(hinge+7*spectrum(t,12,61)+13*spectrum(t,124,480))/SR
    y = np.sin(phase)+.4*np.sin(2*phase)+.2*np.sin(4*phase)
    env = np.interp(t,[0,.12,.25,.44,.63,.7,.88,1.1],[0,.57,.2,.86,.67,.07,.25,0])
    door.put(.118,y*env*.091*np.clip(.82+.37*spectrum(t,6,25),.05,1))
    for x in [.31,.41,.493,.571,.797,.88,1.05]:
        door.tap(x,u(.026,.079),OAK)
    door.tap(1.21,.24,PLANK,.0019)
    door.save('door')

    room = Prop(10.)
    t = room.t
    breeze = (1+.29*spectrum(t,.18,.47))*spectrum(t,69,216)
    room.put(0,breeze*.21 + spectrum(t,152,455)*.11,-.32)
    room.put(0,spectrum(t,235,950)*.073 + spectrum(t,72,128)*.085,.62)
    for start in [.73,4.1,7.2,8.6]:
        for _ in range(7):
            room.tap(start+u(0,.32),u(.06,.26),SPRING,noise=1.6,pan=-.42)
        room.swish(start,.53,.066,520,4100,.23,.37,-.4)
    room.save('room',loop=True)

    step = Prop(.47)
    step.tap(.008,.63,PLANK,.0019,.073)
    step.swish(.002,.062,.097,184,1250,.22,.38)
    step.tap(.087,.23,OAK,.0014,.064)
    step.swish(.058,.165,.035,500,3350,.19,.64)
    step.creak(.09,.143,172,.087)
    step.save('step')

    china = Prop(1.,-.18)
    china.swish(.0,.22,.097,148,1171,.21,.71)
    china.tap(.025,.49,OAK,.0017)
    for x,a in [(.06,.45),(.098,.23),(.171,.18),(.195,.071)]:
        china.tap(x,a,RIM)
        china.tap(x+.009,a*.52,GLASS)
    china.cloth(.156,.39,.021)
    china.save('china')

    ear = Prop(.56,.43)
    ear.cloth(.007,.257,.23)
    ear.creak(.08,.108,213,.15)
    ear.cloth(.211,.16,.074)
    ear.save('ear')

    drape = Prop(1.15,.32)
    drape.cloth(.0,.31,.055)
    drape.cloth(.133,.82,.146)
    for i,x in enumerate([.17,.281,.361,.425,.484,.538,.59,.648,.735,.8]):
        pan = .24+.035*i
        drape.tap(x,u(.1,.3),OAK,pan=pan)
        drape.tap(x+.008,u(.035,.125),SPRING,pan=pan)
        drape.creak(x,.063,331,.091,pan)
    drape.save('drape')

    breath = Prop(2.2,.36)
    t = breath.t
    rough = np.sin(2*pi*np.cumsum(41+3*spectrum(t,1,19)+6*np.sin(3*t))/SR)
    exhale = np.interp(t,[0,.15,.42,.64,.92,1.35,1.9,2.2],[0,.56,.92,.17,.94,.62,.09,0])
    mouth = .3*spectrum(t,90,263)+.23*spectrum(t,325,592)+.075*spectrum(t,830,1452)
    breath.put(0, mouth*exhale*(1+.42*rough+.12*spectrum(t,2,14)))
    growl = 2*pi*np.cumsum(69+np.interp(t,[0,.8,1.1,1.67,2.2],[0,-1,6,-12,-15])+6*spectrum(t,1,29))/SR
    throat = np.sin(growl)+.63*np.sin(2*growl)+.43*np.sin(4*growl)+.21*np.sin(7*growl)
    breath.put(0,throat*.24*exhale**2*np.clip((t-.71)*3,0,1))
    breath.swish(.02,.61,.096,636,2920,.58)
    breath.swish(.68,1.21,.145,56,150,.26)
    breath.save('breath',.72)

    claw = Prop(.74,.3)
    claw.cloth(0,.59,.059)
    for x in [.058,.117,.151]:
        claw.tap(x,.29,OAK)
        claw.tap(x+.003,.109,SPRING)
        claw.creak(x+.084,.23,390,.084)
    claw.swish(.134,.33,.071,802,4114,.63,.81)
    claw.tap(.493,.32,PLANK,.001)
    claw.save('claw')

    pocket = Prop(.78,-.19)
    pocket.cloth(.0,.37,.11)
    pocket.cloth(.271,.254,.17)
    pocket.cloth(.454,.223,.07)
    pocket.tap(.454,.09,SPRING)
    pocket.save('pocket',.57)

    lunge = Prop(1.05)
    lunge.tap(.013,.6,PLANK,.0012,.18,.34)
    lunge.creak(.012,.228,142,.53,.41)
    lunge.tap(.093,.27,OAK,pan=.4)
    lunge.tap(.125,.39,PLANK,pan=.4)
    lunge.swish(.077,.486,.26,36,217,.41,.14,.13)
    lunge.swish(.088,.449,.16,161,1016,.45,.21,-.1)
    lunge.cloth(.12,.514,.087,-.31)
    lunge.swish(.189,.6,.17,36,90,.24,.09,-.17)
    lunge.save('lunge',1.36)

    fall = Prop(.85,-.19)
    fall.tap(.013,.69,PLANK,.001)
    fall.tap(.04,.53,OAK)
    fall.tap(.071,.23,GLASS)
    fall.cloth(.012,.284,.076)
    for at,a in [(.168,.42),(.267,.23),(.327,.11),(.38,.04)]:
        fall.tap(at,a,OAK)
        fall.tap(at+.023,a*.68,GLASS)
        fall.swish(at,.087,a*.13,376,3246,.19,.66)
    fall.save('fall')

    roll = Prop(2.08)
    t = roll.t
    pan = .22-.87*(1-(1-np.minimum(t/1.74,1))**2)
    speed = np.maximum(0,1-t/1.74)
    theta = 2*pi*5.38*(t-t**2/(2*1.74))
    friction = (.039*spectrum(t,90,295)+.026*spectrum(t,477,1151)+.016*spectrum(t,1390,1650))
    roll.put(0,friction*1.34*np.minimum(1,t/.031)*speed**.57*(.8+.45*np.cos(theta)+.12*np.cos(2*theta)),pan)
    for _ in range(111):
        at=u(.012,1.72)
        p=pan[round(at*SR)]
        level=u(.006,.063)*(1-at/1.74)**.7
        roll.tap(at,level,OAK,noise=.42,pan=p)
        roll.tap(at+.002,level*.62,GLASS,pan=p)
    for at,a in [(.005,.72),(.081,.36),(.123,.24),(.286,.19),(.496,.165),(.753,.128),
                 (1.073,.112),(1.493,.081),(1.631,.06),(1.71,.035)]:
        p = pan[round(at*SR)]
        roll.tap(at,a,GLASS,pan=p)
        roll.tap(at+.002,a*.64,OAK,.0013,.094,p)
    roll.save('roll')

    knock = Prop(.64)
    knock.tap(.007,.87,OAK,.0018,.065)
    knock.tap(.014,.65,PLANK,.002,.02)
    knock.swish(.001,.139,.067,92,502,.16)
    knock.save('knock',1.83)

    watch = Prop(.58)
    watch.tap(.002,.34,SPRING)
    watch.swish(.011,.066,.043,1602,6213,.63)
    watch.tap(.043,.51,OAK,.00042,.34)
    watch.tap(.046,.51,SPRING,noise=.8)
    watch.tap(.054,.2,[(2181,.34,.047),(4712,.32,.031)])
    watch.tap(.088,.29,SPRING,noise=1.1)
    watch.save('watch',.64)

    rewind = Prop(3.)
    rewind.swish(.01,2.83,.034,60,254,.76)
    rewind.swish(.3,2.32,.013,810,3200,.87)
    at = .027
    while at < 2.6:
        p = .29*np.sin(at*4)
        rewind.swish(at,.053,.038,652,5800,.91,.3,p)
        rewind.tap(at+.045,u(.18,.28),SPRING,noise=.85,pan=p)
        rewind.tap(at+.052,u(.067,.12),OAK,pan=p)
        at += (.034+.42*np.exp(-at*1.81))*u(.94,1.06)
    rewind.tap(2.64,.47,SPRING)
    rewind.tap(2.661,.33,PLANK)
    rewind.save('rewind')


if __name__ == '__main__':
    render()
