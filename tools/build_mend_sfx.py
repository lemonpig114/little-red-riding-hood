"""Rebuild just the two Q effects from the project's watch, cloth and metal foley."""
from pathlib import Path
import wave
import numpy as np

PROJECT = Path(__file__).resolve().parents[1] / "godot_project"
RATE = 44100
BED = "opening/bed_audio/"


def sound(path, t, speed=1.0, offset=0.0):
    with wave.open(str(PROJECT / (path + ".wav")), "rb") as src:
        assert src.getsampwidth() == 2
        pcm = np.frombuffer(src.readframes(src.getnframes()), "<i2")
        mono = pcm.reshape(-1, src.getnchannels()).mean(axis=1) / 32768
        return np.interp((t * speed + offset) * src.getframerate(), np.arange(len(mono)), mono, left=0, right=0)


def peak(x):
    return x / max(1e-9, np.max(np.abs(x)))


def write(name, x):
    pcm = (27000 * peak(x)).astype("<i2")
    with wave.open(str(PROJECT / "valley" / "sfx" / (name + ".wav")), "wb") as dest:
        dest.setparams((2, 2, RATE, 0, "NONE", ""))
        dest.writeframes(pcm.tobytes())


def ease(t, start, end):
    u = np.clip((t - start) / (end - start), 0, 1)
    return u * u * (3 - 2 * u)


def band(x, low, high):
    """Broad, soft cuts, zero-padded to keep the tail out of the attack."""
    n = 2 * len(x)
    f = np.fft.rfftfreq(n, 1 / RATE)
    gain = (1 - np.exp(-(f / low)**2)) / np.sqrt(1 + (f / high)**6)
    return np.fft.irfft(np.fft.rfft(x, n) * gain, n)[:len(x)]


def room(x, wet, decay, *, original_bell=False):
    # Leave the strike in the centre. Only the soft reflections spread.
    rng = np.random.default_rng(791)
    t = np.arange(len(x)) / RATE
    n = len(x) * 2
    src = np.fft.rfft(x, n)
    channels = []
    for _ in range(2):
        noise = rng.normal(size=len(x))
        if original_bell:
            # Keep the original reflections on the bright metal strike.
            ir = np.convolve(noise, np.hanning(9), "same")
            ir *= np.exp(-decay * t) * np.clip((t - .039) * 12, 0, 1)
        else:
            ir = band(noise, 160, 1750)
            ir *= ease(t, .019, .069) * np.exp(-decay * t)
        tail = np.fft.irfft(src * np.fft.rfft(ir, n), n)[:len(t)]
        channels.append(x + wet * peak(tail))
    return np.stack(channels, axis=1)


def air(t, center, width):
    # Spread individual fabric crackles into one soft gust.
    cloth = sound(BED + "real_drape", t, .8, .22)
    rng = np.random.default_rng(904)
    noise = rng.normal(size=len(t))
    n = 2 * len(t)
    gust = np.fft.irfft(np.fft.rfft(noise, n) * np.fft.rfft(cloth, n), n)
    gust = gust[round(.68 * RATE):round(.68 * RATE) + len(t)]
    return peak(band(gust, 215, 1740) * np.exp(-((t - center) / width)**2))


def hum(t):
    """Soft case vibration below the clock. Keep the bass centred in mono."""
    # A slow beat in the casing, with a quiet overtone for smaller speakers.
    phase = 2 * np.pi * 106.1 * t
    drift = .23 * np.sin(2 * np.pi * 1.32 * t)
    low = np.sin(phase + drift) + .16 * np.sin(phase + 2 * np.pi * 1.65 * t)
    low += .39 * np.sin(2 * phase + .6 * drift) + .13 * np.sin(3 * phase - .7)
    return peak(low)


def rewind_layers():
    # Author at the runtime length, including a brief hush before the chime.
    t = np.arange(round(RATE * 1.20)) / RATE
    latch = band(sound(BED + "real_latch", t, .79), 86, 1900)
    # The escapement accelerates as she cups her hands. Keep the teeth
    # behind the case rather than repeating the same sharp click.
    travel = .69 * t + .14 * t**3
    motion = band(sound(BED + "real_clock", travel, 1, 2.8), 190, 1740)
    teeth = band(sound(BED + "ratchet", travel, .87, 2.19), 240, 1950)
    gears = (.325 * peak(motion) + .122 * peak(teeth)) * ease(t, .045, .22)
    gears *= (.68 + .32 * ease(t, .27, .86)) * (1 - ease(t, .70, 1.00))
    # A little of the actual cloak noise drawn in towards the palms.
    intake = air(t, .868, .318)
    dry = .61 * peak(latch) + gears + .081 * intake
    dry *= ease(t, 0, .005)
    clock = room(peak(dry), .117, 8.) * (1 - ease(t, .89, 1.097))[:, None]
    charge = hum(t) * ease(t, .055, .68) * (1 - ease(t, 1.13, 1.198))
    return clock, .179 * charge[:, None]


def original_chime(t):
    # Same metal, pitch and envelope as the initial Q sound. Mix this layer
    # down independently, so the lower resonance never shifts its pitch.
    bell = sound("assets/audio/candidates/parry/08_metal_ring", t, .507)
    snap = sound(BED + "real_latch", t, 1.62, .036)
    strike = (bell * np.exp(-t * 3.25) + snap * .29) * np.clip(t * 510, 0, 1)
    return peak(room(strike, .103, 3.68, original_bell=True) * np.clip((2.1 - t) * 6, 0, 1)[:, None])


def release_layers():
    t = np.arange(round(RATE * 2.1)) / RATE
    click = band(sound(BED + "watch", t, .84, .038), 155, 2400)
    # The latch lands first, then the middle of the case rings through it.
    body = np.zeros_like(t)
    for hz, gain, decay in [(318.4, .24, 4.7), (477.6, .45, 3.8), (479, .12, 4.8),
                            (636.8, .47, 3.4), (808, .13, 6.2)]:
        body += gain * np.sin(2 * np.pi * hz * t) * np.exp(-decay * t)
    body *= ease(t, 0, .036)
    bloom = air(t, .21, .29) * ease(t, 0, .13)
    case = .58 * peak(click) * ease(t, 0, .002) + .39 * peak(body) + .088 * bloom
    case = room(case, .132, 3.38) * (1 - ease(t, 1.78, 2.1))[:, None]
    # Let the hum bloom underneath the ringing and outlast the bright attack.
    resonance = hum(t) * ease(t, 0, .072) * np.exp(-1.43 * t) * (1 - ease(t, 1.40, 2.07))
    return case, .385 * original_chime(t), .217 * resonance[:, None]


if __name__ == "__main__":
    write("mend_clock", sum(rewind_layers()))
    write("mend_chime", sum(release_layers()))
