"""Wind-shaped trees along the high route. None of these branches are footholds."""
from math import cos, sin, tau
from random import Random

from mathutils import Vector

import dawn_midground_forest as f
import root_crown_profile as rc
import whiteflower_pass as wf


class _Oak:
    def __init__(self, bg, footprints, x, y, scale, direction, palette):
        self.bg = bg
        self.base = Vector((x, y, rc.mountain_terrain_z(x, y)))
        self.s = scale
        self.sign = direction
        self.rng = Random(round(x * 1027))
        self.yaw = self.rng.uniform(-.32, .32)
        self.lean = self.rng.uniform(-.29, -.14)
        self.spread = self.rng.uniform(.92, 1.12)
        self.green = [f.hex_rgb(c) for c in palette]
        self.wood = f.hex_rgb(self.rng.choice(("735440", "876442", "684936")))
        footprints.append((self.base.copy(), scale * 1.7))

    def _shoot(self, pts, radii, sides):
        f.add_organic_tube(self.bg["Oak"], pts, radii, sides, self.wood,
                           .43, .94, self.rng, bark_twist=.19, ridge_amp=.1)

    def roots(self):
        # Ground contacts are sampled in world space, including on steep flanks.
        u = self.rng.uniform
        for i in range(6):
            a = tau * i / 6 + u(-.36, .36)
            length = u(1.12, 1.94) * self.s
            pts = [self.base + Vector((self.lean*.58, 0, .57))*self.s]
            for k, lift in enumerate((.23, .092, .043, -.024, -.13, -.26, -.48), start=1):
                az = a + .12*sin(k*.92 + i)
                p = self.base + Vector((cos(az), .72*sin(az), 0)) * (length*k/7)
                p.z = min(rc.mountain_terrain_z(p.x, p.y) + self.s * lift,
                          pts[-1].z + .023*self.s)
                pts.append(p)
            self._shoot(pts, [self.s*r for r in (.28, .27, .226, .153, .12, .085, .05, .018)], 7)
            if i in (3, 5):
                p = pts[4].copy()
                p.z = rc.mountain_terrain_z(p.x, p.y)-.043
                wf.add_fern_tuft(self.bg["Fern"], p, self.s*u(.69, .98), self.rng)
                f.add_storybook_shrub(self.bg["Hazel"], p, self.s*.92, self.s*.57, self.s*.48,
                                      self.green[0], self.rng, lobes=2)

    def arm(self, start, controls):
        """Controls in local x, height, depth and radius. Forks share actual knots."""
        pts = []
        widths = []
        for x, h, d, r in controls:
            run = self.spread*x*self.sign
            pts.append(self.base + Vector((run*cos(self.yaw)-d*sin(self.yaw)+h*self.lean,
                                           d*cos(self.yaw)+run*sin(self.yaw), h))*self.s)
            widths.append(r*self.s*(.77 if start is not None else 1.))
        if start is not None:
            pts.insert(0, start)
            widths.insert(0, widths[0]*1.23)
        samples, radii = [], []
        for i in range(len(pts)-1):
            a, b = pts[i:i+2]
            left = (b - pts[max(0, i-1)])*.39
            right = (pts[min(i+2, len(pts)-1)] - a)*.39
            for k in range(3):
                t = k/3
                samples.append(a.lerp(b, t*t*(3-2*t)) + (left*(1-t)-right*t)*t*(1-t))
                radii.append(widths[i]*(1-t) + widths[i+1]*t)
        self._shoot(samples+[pts[-1]], radii+[widths[-1]], 11 if start is None else 8)
        return pts

    def _spray(self, center, width, colour):
        # Overlapping, flattened sprays with the largest leaves near the
        # attachment. Support each exposed outer card by a fine bent stem.
        leaves = self.bg["Crown"]
        count = 15 if width > .62 else 9
        f.add_foliage_dome(leaves, center, width*1.17, width*.83, width*self.rng.uniform(.29,.57),
                           count, width*.94, colour, self.rng)
        for i in range(len(leaves.verts)-6*count, len(leaves.verts), 6):
            end = (Vector(leaves.verts[i+1])+Vector(leaves.verts[i+4]))*.5
            if (end-center).length < .63*width:
                continue
            joint = center.lerp(end, .58) - Vector((0, 0, width*.095))
            self._shoot([center, joint, end], [width*.037, width*.021, .006], 3)

    def fan(self, arm, radius, side, shade=0):
        """A fork of this year's growth spreading out from an old branch elbow."""
        u = self.rng.uniform
        s = radius*self.s
        forward = side*self.sign
        # The broad dark leaf mass lies below the light-catching outer tips.
        for i, (src, dx, dy, dz, size) in enumerate((
            (-2, -.22, .07, .28, .92), (-1, .2, -.53, .24, .72),
            (-1, .83, .14, .67, .77), (-2, -.48, .45, .91, .59)
        )):
            p = arm[src]
            v = Vector((forward*dx*u(.83, 1.35)-.23, dy, dz*u(.61, 1.28)))*s
            knee = p + v*.44 + Vector((u(-.15, .15)*s, .05*s, -.04*s))
            end = p+v
            self._shoot([p, knee, end], [.086*s, .047*s, .014*s], 5)
            self._spray(end, s*size*u(.82,1.22), self.green[max(0, min(2, i//2+shade))])
        # A long fine windward tip breaks up each silhouette in the same direction.
        self.twig(arm[-1], s*u(.73,1.27), u(-.24,.92))

    def twig(self, base, size, lift):
        a = base + Vector((-.67, .04, lift*.32)) * size
        b = a + Vector((-.63, -.13, lift*.64)) * size
        c = b + Vector((-.44, .11, .16)) * size
        self._shoot([base, a, b, c], [.066*size, .041*size, .022*size, .008], 4)
        tip = a + Vector((-.39, -.4, .42)) * size
        self._shoot([a, tip], [.031*size, .008], 4)
        self._spray(tip, size*.32, self.green[1])
        self._spray(c, size*.29, self.green[2])


_FERN = ("57723d", "88a344", "b2be58")
_LICHEN = ("506839", "788950", "97ae60")
_GOLD = ("627336", "97a646", "b2be61")


def _wind_oak(t):
    """A low split facing the valley and a long uphill limb swept to the east."""
    summit = t.base.x > 270.
    if summit:
        t.lean = -.31
        t.yaw = -.13
        t.spread = .91
    t.roots()
    spine = t.arm(None, [
        (0, -.73, 0, .65), (0, .18, 0, .59), (.21, 1.13, -.08, .41),
        (.79, 2.06, -.09, .39), (.9, 2.86, .1, .43), (.72, 3.29, .21, .34),
        (1.48, 4.35, .44, .27), (1.56, 5.15, .51, .23), (2.4, 5.85, .62, .14),
        (2.74, 6.62, .52, .071)])
    low = t.arm(spine[3], [(1.75, 2.95, -.49, .23), (2.8, 3.11, -.85, .18),
                           (3.57, 3.84, -.92, .13), (4.55, 4.01, -.68, .062)])
    lee = t.arm(spine[4], [(.03, 3.83, -.37, .27), (-.74, 4.15, -.3, .21),
                           (-1.98, 4.03, -.1, .13), (-2.74, 4.57, -.22, .058)])
    high = t.arm(lee[1], [(-.34, 4.97, .13, .17), (-.07, 5.77, .23, .12),
                          (-.51, 6.29, .21, .082)])
    sail = t.arm(spine[6], [(2.52, 4.95, .76, .18), (3.47, 5.04, 1.02, .15),
                            (4.05, 5.66, 1.37, .12), (4.87, 5.92, 1.26, .068)])
    inner = t.arm(lee[2], [(-1.41, 4.96, -.91, .12), (-1.45, 5.48, -1.2, .05)])
    fan = t.arm(spine[7], [(1.02, 5.47, -.58, .14), (1.43, 6.08, -.84, .06)])
    t.fan(low, .87, 1)
    t.fan(lee, .94, -1)
    t.fan(inner, .85, -1)
    t.fan(sail, 1.19, 1, 1)
    t.fan(high, 1.13, 1, 1)
    t.fan(spine, 1.29, 1, 1)
    t.fan(fan, 1.18, 1)
    if summit:
        # The far crown rises above the old, storm-bowed limb. The front
        # shoots droop into its lee in layers, leaving a window below.
        high_tip = t.arm(high[2], [(.57, 6.73, -.12, .116), (1.72, 7.01, -.31, .084),
                                   (2.42, 7.41, -.17, .04)])
        t.fan(high_tip, 1.07, 1, 1)
        spill = t.arm(lee[1], [(-1.22, 3.69, .35, .151), (-2.11, 3.29, .54, .103),
                               (-2.96, 3.66, .28, .052)])
        t.fan(spill, 1.31, -1)
        split = t.arm(spine[3], [(.86, 2.61, -.71, .121), (1.33, 2.98, -1., .07),
                                 (2.53, 2.65, -1.08, .034)])
        t.fan(split, .62, 1)
        t.twig(sail[2], 1.58, .63)
        t.twig(low[3], .73, -.34)
        t.twig(lee[2], .77, -.31)
        t.twig(spine[5], .91, .62)


def _upland(t):
    """A younger tree with a long leader and a secondary crown behind the fork."""
    t.roots()
    spine = t.arm(None, [(0, -.72, 0, .49), (0, .29, 0, .45), (-.17, 1.4, .1, .33),
                         (.16, 2.44, .35, .31), (.33, 3.72, .36, .28),
                         (.01, 4.81, .21, .21), (.44, 5.48, -.06, .16),
                         (.54, 6.32, .08, .13), (1.31, 7.39, .38, .057)])
    low = t.arm(spine[3], [(.89, 3.16, .62, .2), (1.91, 3.49, .54, .14),
                           (2.59, 4.26, .37, .063)])
    back = t.arm(spine[4], [(-.58, 4.66, 1.1, .19), (-1.25, 5.08, 1.42, .13),
                            (-1.66, 5.89, 1.52, .061)])
    mid = t.arm(spine[6], [(1.4, 5.95, -.58, .14), (2.24, 5.91, -.69, .11),
                           (2.59, 6.32, -.94, .052)])
    west = t.arm(spine[5], [(-.74, 5.31, -.24, .12), (-1.58, 5.33, -.42, .07)])
    t.fan(low, 1.18, 1)
    t.fan(back, 1.29, -1)
    t.fan(mid, 1.13, 1, 1)
    t.fan(west, .92, -1)
    t.fan(spine, 1.28, 1, 1)


def _scrub(t):
    """A short, bent pair below the ridgeline, with leaves along the whole stem."""
    t.lean = -.23
    t.roots()
    leader = t.arm(None, [(0., -.65, 0., .46), (0., .36, 0., .39),
                          (.48, 1.43, .07, .3), (.25, 2.52, .42, .24),
                          (1.07, 3.26, .22, .18), (2.09, 3.57, .28, .12),
                          (2.83, 4.24, .74, .044)])
    back = t.arm(leader[1], [(-.84, 1.36, .55, .209), (-1.41, 2.6, .63, .14),
                             (-1.07, 3.38, .49, .091), (-1.49, 4.69, .87, .054)])
    skirt = t.arm(leader[2], [(1.23, 1.86, -.57, .175), (2.24, 1.82, -.61, .11),
                              (3.14, 2.41, -.53, .054)])
    t.fan(back, 1.14, 1)
    t.fan(leader, 1.44, 1, 1)
    t.fan(skirt, .87, 1)
    t.twig(back[2], t.s*.96, -.23)
    t.twig(leader[3], t.s, .64)
    lee = t.arm(back[1], [(-1.35,1.76,-.29,.109),(-1.84,1.79,-.41,.063),
                          (-2.41,2.18,-.38,.032)])
    t.fan(lee, .91, -1)


def dress(bg, footprints):
    # Independent seeds keep tree changes from shifting the traversal curves.
    for grow, x, y, scale, direction, palette in [
        (_upland, 201.7, 37.6, 1.12, 1, _LICHEN),
        (_scrub, 209.45, 38.1, .75, -1, _GOLD),
        (_upland, 227.2, 36.6, 1.13, -1, _FERN),
        (_scrub, 243.8, 37., .71, -1, _LICHEN),
        (_upland, 251.7, 37.8, .88, 1, _FERN),
        (_scrub, 263.4, 36.7, .66, -1, _LICHEN),
        (_wind_oak, 278.3, 35.8, .99, -1, _GOLD),
    ]:
        grow(_Oak(bg, footprints, x, y, scale, direction, palette))
