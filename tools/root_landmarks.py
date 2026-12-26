"""Two small old-growth vignettes along the east road. Blender coordinates are in metres."""
from math import sin, cos, pi, tau
import random

from mathutils import Vector

import ancient_oak_botany as oak
import dawn_midground_forest as f
import root_crown_profile as rc
import whiteflower_pass as wf


def _sweep(controls):
    """Interpolate position and taper together through the hand-placed knuckles."""
    knots = [Vector(c) for c in controls]
    for i in range(len(knots) - 1):
        a, b = knots[i:i + 2]
        da = (b - knots[max(0, i - 1)]) * .5
        db = (knots[min(i + 2, len(knots) - 1)] - a) * .5
        for k in range(4):
            t = k / 4
            yield a.lerp(b, t*t*(3 - 2*t)) + (da*(1 - t) - db*t) * (t*(1 - t))
    yield knots[-1]


class _Grove:
    """Local x is relative to the landmark. Heights use the road as a common datum."""

    def __init__(self, bg, rng, footprints, x):
        self.parts = bg
        self.rng = random.Random(rng.getrandbits(64))
        self.shadows = footprints
        self.base = Vector((x, 0, rc.road_z(x)))

    def soil(self, x, depth):
        p = self.base + Vector((x, depth, 0))
        p.z = rc.mountain_terrain_z(p.x, p.y)
        return p

    def wood(self, controls, tint="634630", moss=False, sides=10):
        rows = list(_sweep(controls))
        centers = [self.base + p.xyz for p in rows]
        radii = [max(.009, p.w) for p in rows]
        f.add_organic_tube(self.parts["Oak"], centers, radii, sides, f.hex_rgb(tint),
                           .42, .95, self.rng, bark_twist=.22, ridge_amp=.115)
        if moss:
            self._moss(centers, radii)

    def _moss(self, centers, radii):
        # The velvet mantle wraps only the outside of a root. The ragged front
        # selvage dips back into the bark, giving it weight even in silhouette.
        mesh = self.parts["Moss"]
        phase = self.rng.uniform(0, tau)
        last = None
        for i, (p, r) in enumerate(zip(centers, radii)):
            tangent = (centers[min(i+1, len(centers)-1)] - centers[max(i-1, 0)]).normalized()
            top = tangent.cross(Vector((0, 1, 0))).normalized()
            if centers[-1].x < centers[0].x:
                top.negate()
            face = tangent.cross(top).normalized()
            if face.y > 0:
                face.negate()
            t = i / (len(centers)-1)
            span = (.80 + .23*sin(phase+13*t) + .14*cos(i*2.4)) * max(.12, sin(pi*t)**.45)
            row = []
            for k in range(7):
                a = .5 + (k-3)*span*.4
                radial = top*cos(a) + face*sin(a)
                crest = sin(pi*k/6)**.55 * sin(pi*t)**.22
                h = .84 + crest*(.44 + .07*sin(k*1.65+i*2.2) + .06*cos(18*t))
                v = mesh.add_vert(p + radial*(r*h))
                pigment = .25 + .5*crest + .14*sin(phase + i*.64 + k*.8)
                col = f.lerp3((.077, .14, .055), (.57, .71, .18), pigment)
                row.append((v, (*col, 1.), tuple(radial)))
                if last and k:
                    quad = (last[k-1], last[k], row[k], row[k-1])
                    mesh.add_face([q[0] for q in quad], [(0, 0)]*4,
                                  [q[1] for q in quad], [q[2] for q in quad])
            last = row

    def rock(self, x, y, scale, tilt):
        origin = self.soil(x, y) + Vector((0, 0, scale[2]*.1))
        wf.add_granite(self.parts["Stone"], origin, Vector(scale), (.07, tilt, -.25),
                       self.rng, self.shadows, 2, (.26, .29, .28), wet=True)

    def fern(self, x, y, z, size):
        wf.add_fern_tuft(self.parts["Fern"], self.base + Vector((x, y, z)), size, self.rng)

    def flowers(self, x, y, count):
        u = self.rng.uniform
        for _ in range(count):
            p = self.soil(x + u(-.55, .55), y + u(-.22, .22))
            p.z -= .025
            wf.add_anemone_stem(self.parts["Flower"], p, u(.19, .36), u(.82, 1.14), self.rng)


def build_woodland_root_arch(bg, rng, footprints):
    """A lateral root of RightOakA, lifted by a boulder, split where the soil washed out."""
    g = _Grove(bg, rng, footprints, rc.ROOT_ARCH_X)
    g.rock(-2.98, 2.1, (1.42, 1.1, 1.54), -.31)
    g.rock(-2.12, 1.45, (.73, .53, .71), .24)
    g.rock(2.31, 2.25, (.92, .72, .78), -.18)
    g.wood([(-4.36, 2.36, 2.56, .71), (-3.34, 2.23, 2.25, .72),
            (-2.32, 1.81, 2.82, .54), (-1.4, 1.69, 3.08, .5),
            (-.24, 1.62, 2.98, .46), (.86, 1.82, 2.68, .32),
            (1.57, 1.97, 2.23, .35), (1.93, 1.88, 1.29, .29),
            (2.74, 1.43, .53, .21), (3.52, 1.7, -.28, .088)], moss=True)
    # A dark undercut and two thin sections of root crossing the granite.
    g.wood([(-3.9, 2.2, 2.09, .41), (-3.15, 1.36, 1.99, .37),
            (-2.49, 1.08, 1.2, .22), (-2.51, .87, .6, .17),
            (-1.74, .96, .31, .11), (-.5, 1.55, -.19, .04)], "735035", True)
    g.wood([(-3.03, 1.41, 2.02, .18), (-2.09, 1.17, 2.48, .14),
            (-1.26, 1.29, 2.87, .15), (.08, 1.66, 2.92, .08)], "775239")
    g.wood([(.83, 1.79, 2.67, .24), (1.77, 2.12, 2.47, .19),
            (2.55, 2.38, 1.56, .16), (3.47, 2.72, .74, .1),
            (3.88, 2.99, -.1, .04)], "483525")
    g.wood([(1.97, 1.78, 1.47, .17), (1.84, 1.63, .81, .13),
            (1.35, 1.49, .29, .083), (1.05, 1.57, -.12, .03)])
    for x, z, length in [(-1.28, 2.77, .42), (-1.14, 2.78, .72),
                         (-1.03, 2.71, .3), (.76, 2.49, .32)]:
        g.wood([(x, 1.61, z, .045), (x+.038, 1.62, z-length*.62, .025),
                (x-.04, 1.56, z-length, .009)], "493625", sides=5)
    g.fern(-2.65, 1.67, 3.14, .76)
    g.fern(-1.75, 1.65, 3.39, .47)
    g.fern(1.55, 1.9, 2.54, .43)
    g.fern(2.35, 1.39, -.12, .81)
    g.fern(-2.57, 1.13, .27, .69)
    g.flowers(-1.35, .96, 7)
    g.flowers(2.96, 1.08, 5)


def _hollow(g):
    """A winding wound in the trunk. The exposed rim rolls in toward a recessed back."""
    # Outline clockwise, viewed from the path. The seam runs below the soil.
    shape = [(-1.09, -.41), (-1.12, .3), (-.85, .83), (-.96, 1.39),
             (-.79, 2.13), (-.45, 2.47), (-.32, 2.91), (.16, 3.23),
             (.44, 3.67), (.53, 3.19), (.91, 2.9), (1.15, 2.24),
             (1.08, 1.9), (1.4, 1.47), (1.46, .64), (1.29, -.42)]
    previous = None
    shell = g.parts["Moss"]
    for k, (size, depth, shift, tint) in enumerate([
        (1.57, 1.91, 0, (.065, .039, .022)), (1.29, 1.17, 0, (.122, .071, .037)),
        (1.09, 1.04, 0, (.235, .129, .059)), (1.01, 1.19, 0, (.149, .078, .041)),
        (.88, 1.58, .03, (.063, .037, .028)), (.78, 2.44, .17, (.019, .019, .024)),
        (.61, 3.52, .44, (.012, .014, .017))
    ]):
        row = []
        for i, (x, z) in enumerate(shape):
            r = size + .033*sin(i*3.47+k*1.7)
            d = depth + .14*sin(i*1.57) + .08*cos(i*2.47+k)
            pos = g.base + Vector((x*r+shift, d, 1.25+(z-1.25)*r))
            gain = 1 + .22*sin(2.3*i+k*.31)
            n = Vector((-x*(k-2)*.2, -1, (1.25-z)*(k-2)*.15)).normalized()
            row.append((shell.add_vert(pos), (*(c*gain for c in tint), 1.), n, pos))
        if previous:
            for i in range(len(row)):
                face = [previous[i-1], previous[i], row[i], row[i-1]]
                shell.add_face([q[0] for q in face], [(0, 0)]*4,
                               [q[1] for q in face], [q[2] for q in face])
        previous = row
    core = g.parts["Hollow"]
    end = core.add_vert(g.base + Vector((.49, 4.33, 1.23)))
    loop = [core.add_vert(q[3]) for q in previous]
    for i in range(len(loop)):
        core.add_face([loop[i-1], loop[i], end], [(0, 0)]*3,
                      [(.01, .01, .01, 1.)]*3, [(0, -1, 0)]*3)


def build_hollow_ancient_tree(bg, rng, footprints):
    """The eastern landmark is only scenery. Its opening is set back from the walking lane."""
    g = _Grove(bg, rng, footprints, rc.HOLLOW_TREE_X)
    footprints.append((g.soil(0, rc.HOLLOW_TREE_Y), 3.84))
    _hollow(g)
    g.wood([(-.12, 2.62, 3.41, 1.35), (-.46, 2.58, 4.93, 1.7),
            (-1.13, 2.66, 6.24, 1.31), (-1.14, 2.85, 7.28, 1.03),
            (-.61, 2.88, 8.45, 1.02), (-.94, 3.28, 10.63, .7),
            (-2.01, 3.39, 13.04, .42), (-1.93, 3.58, 15.48, .13)], sides=15)
    # Two unequal buttresses settle into the outer edge of the callus.
    g.wood([(-1.07, 2.46, 7.18, .77), (-1.56, 1.91, 5.22, .89),
            (-1.31, 1.73, 3.36, .85), (-1.91, 1.66, 1.67, .84),
            (-2.38, 1.94, 1.08, .67), (-3.74, 2.27, .42, .41),
            (-6.53, 3.21, -.63, .09)], "513c2b", sides=13)
    g.wood([(-.34, 2.23, 6.64, .81), (.56, 1.88, 5.09, .91),
            (1.55, 1.81, 3.71, .71), (1.78, 1.82, 2.58, .55),
            (2.12, 2.21, 1.04, .82), (3.93, 2.45, .41, .46),
            (5.67, 3.25, -.8, .12)], "74563c", sides=13)
    g.wood([(-.91, 1.61, 5.47, .43), (-.42, .97, 4.27, .31),
            (.02, 1.12, 3.69, .23), (-.68, 1, 2.96, .16),
            (-1.14, 1.13, 2.17, .18), (-1.26, 1.27, 1.12, .08)], "846245")
    g.wood([(1.43, 1.57, 3.54, .21), (1.36, 1.08, 2.94, .18),
            (1.56, 1.26, 1.81, .16), (1.86, 1.29, .92, .22),
            (2.49, 1.28, .26, .19), (3.74, 1.88, -.5, .05)])
    g.rock(-3.27, 1.84, (1.19, .81, .84), -.16)
    g.rock(3.29, 2.25, (1.32, .88, .72), .32)
    g.wood([(-1.45, 1.53, 2.93, .46), (-1.75, 1.14, 1.64, .42),
            (-2.52, 1.24, 1.02, .34), (-3.47, 1.13, .83, .28),
            (-4.19, 1.29, .33, .22), (-5.18, 1.31, .22, .12),
            (-6.25, 1.49, -.27, .04)], "745033", True)
    g.wood([(1.92, 1.47, 2.21, .41), (2.51, 1.37, 1.17, .3),
            (3.12, 1.6, .84, .28), (3.91, 1.68, .65, .23),
            (4.62, 1.98, .02, .14), (5.33, 1.81, -.45, .05)], "5e4833", True)
    g.wood([(-2.23, 1.09, 1.13, .16), (-2.46, .88, .65, .14),
            (-2.89, .81, .35, .09), (-3.96, .73, -.23, .04)], "583d29")
    for x, y, z, side, span, rise, thick, elbow in [
        (-1.25, 2.49, 5.64, -1, 5.2, 2.3, .65, -.72),
        (-.72, 2.81, 6.14, 1, 6.7, 4.5, .79, .34),
        (-.8, 2.93, 8.49, -1, 3.76, 4.26, .53, .27),
        (-1.2, 3.42, 11.7, 1, 4.2, 2.81, .37, -.61),
    ]:
        oak.grow_botanical_limb(bg, g.base+Vector((x, y, z)), side, span, rise, .94,
                                thick, .08, g.rng, arch_elbow=elbow, start_pitch=.52,
                                sub_branches=3, crown_scale=3.6, bark_hex="604634")
    # A snapped branch collar and a few torn, pale fibres against the light.
    g.wood([(.47, 1.94, 4.64, .54), (1.69, 2.15, 5.2, .36),
            (2.47, 1.85, 5.19, .24)], "503322")
    for i, tip in enumerate((2.66, 2.94, 2.73)):
        g.wood([(2.16, 1.84, 5.04+i*.14, .16), (2.48, 1.84, 5.06+i*.13, .09),
                (tip, 1.76, 5.04+i*.16, .019)], "b48753", sides=6)
    g.fern(1.75, 1.97, 5.4, .76)
    g.fern(-2.6, 1.28, 1.27, .68)
    g.fern(3.74, 1.7, .87, .61)
    g.fern(-1.67, 1.26, .02, .93)
    g.fern(1.65, 1.22, .03, .72)
    g.flowers(2.46, .84, 9)
    g.flowers(-4.19, .83, 5)
