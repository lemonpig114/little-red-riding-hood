"""Rebuild the three nonlethal valley hits from existing project foley.

Run with python tools/build_hurt_sfx.py. The break stem starts on the same
frame as the heavy hit and contains only the failed watch mechanism.
"""
import wave

import numpy as np

from build_mend_sfx import BED, PROJECT, RATE, band, ease, peak, room, sound


SFX = "valley/sfx/"
FOLEY = "assets/audio/candidates/"
GLASS = SFX + "death_shatter_burst"
CRACK = SFX + "death_crack"


class Hit:
    def __init__(self, duration):
        self.t = np.arange(round(duration * RATE)) / RATE
        self.mix = np.zeros((len(self.t), 2))

    def layer(self, path, start, length, gain, speed, low, high, offset=0., pan=0., attack=.002):
        # Filter each excerpt separately so the watch's low boom and long
        # reverb stay out of the small fragments. Pan only the lighter sounds.
        t = self.t - start
        src = sound(path, t, speed, offset)
        env = ease(t, 0., attack) * (1. - ease(t, length * .48, length))
        clip = peak(band(src * env, low, high) * env)
        self.mix += gain * clip[:, None] * np.sqrt([1. - pan, 1. + pan])

    def write(self, name, wet, decay, ceiling):
        centre = self.mix.mean(axis=1)
        stereo = room(centre, wet, decay) + (self.mix - centre[:, None])
        stereo *= (1. - ease(self.t, .78 * self.t[-1], self.t[-1]))[:, None]
        pcm = np.rint(32767 * 10**(ceiling / 20) * peak(np.tanh(stereo))).astype("<i2")
        with wave.open(str(PROJECT / SFX / f"hurt_{name}.wav"), "wb") as dest:
            dest.setparams((2, 2, RATE, 0, "NONE", ""))
            dest.writeframes(pcm.tobytes())


def light():
    hit = Hit(.35)
    hit.layer(FOLEY + "hit/01_meat02_deep", 0., .127, .60, 1.15, 83, 1160)
    hit.layer(FOLEY + "dash/02_cloth_light", 0., .208, .43, 1.21, 255, 3850, .029)
    hit.layer(FOLEY + "dash/01_cloth_heavy", .044, .183, .20, .94, 156, 2120, .036, -.14, .012)
    hit.layer(BED + "watch", .022, .112, .123, 1.28, 580, 3960, .032)
    for at, offset, speed, gain, pan in [(.063, .53, .97, .080, .45),
                                        (.122, 1.06, 1.1, .054, -.56),
                                        (.188, .78, .88, .043, .33)]:
        hit.layer(GLASS, at, .119, gain, speed, 1720, 5530, offset, pan, .006)
    hit.write("light", .050, 18., -3.0)


def heavy():
    hit = Hit(.70)
    hit.layer(FOLEY + "hit/03_melee_heavy", 0., .241, .68, .91, 45, 1490, .087)
    hit.layer(GLASS, .002, .365, .25, 1.21, 52, 133, .004)
    hit.layer(CRACK, 0., .250, .59, .87, 56, 590)
    hit.layer(FOLEY + "dash/01_cloth_heavy", .008, .274, .24, .91, 181, 2950, .024, .16)
    # A single fracture followed by a few small pieces in the bezel.
    hit.layer(CRACK, .023, .326, .35, .81, 740, 4890, .008, -.08)
    hit.layer(GLASS, .076, .186, .14, .79, 1070, 4210, .054, .35)
    hit.layer(GLASS, .194, .217, .061, .87, 1570, 4580, .524, -.48, .005)
    hit.layer(GLASS, .356, .212, .026, .72, 1390, 3740, .767, .21, .013)
    hit.write("heavy", .090, 8.2, -2.4)


def broken_spring():
    hit = Hit(.90)
    # Leave the heavy cue's first transient clear. The loose ratchet spins
    # down into the case, followed by two progressively softer glass tails.
    hit.layer(BED + "real_latch", .046, .156, .39, 1.23, 338, 3310, .025)
    hit.layer(FOLEY + "parry/05_impact_metal", .059, .206, .45, .69, 243, 3030, .015)
    hit.layer(BED + "ratchet", .073, .305, .28, 1.19, 413, 2810, 4.515, -.23)
    hit.layer(BED + "real_clock", .223, .291, .16, .76, 309, 2250, 3.90, .25)
    hit.layer(CRACK, .103, .264, .30, 1.05, 886, 5120, .004, .12)
    hit.layer(GLASS, .137, .337, .28, .88, 884, 4720, .006, -.38)
    hit.layer(GLASS, .221, .361, .18, .75, 1080, 5030, .321, .51, .013)
    hit.layer(GLASS, .403, .294, .093, .86, 1670, 5310, .764, -.52, .011)
    hit.layer(GLASS, .565, .236, .051, .79, 1310, 4120, 1.34, .39, .014)
    hit.write("break", .085, 8., -5.2)


if __name__ == "__main__":
    light()
    heavy()
    broken_spring()
