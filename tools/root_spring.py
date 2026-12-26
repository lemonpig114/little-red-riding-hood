"""A little spring under the eastern roots. Blender axes are X along the
trail, Y into the forest, Z up. The basin profile is also usable outside Blender.
"""
from bisect import bisect_right
from math import cos, sin, sqrt, tau
from random import Random

LEVEL = 4.94


def _ease(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def _shore(x, y):
    """Skewed hollow with two small bays on the shaded bank."""
    dx = x - 211.82
    dy = y - 4.13
    u = (dx - 0.20 * dy + 0.17 * sin(dy * 2.5)) / 3.79
    v = (dy - 0.27 * sin(dx * 1.32) + 0.12 * cos(dx * 2.9)) / 2.55
    v *= 1.0 - 0.09 * sin(dx * 1.83) * _ease(0.0, 1.8, dy)
    return sqrt(u * u + v * v)


def in_pool(x, y):
    """Keep the random woodland scatter out of the water and its flower banks."""
    return 207.0 < x < 217.0 and 0.7 < y < 8.5 and _shore(x, y) < 1.24


def bed(x, y, native_z):
    if x <= 207.0 or x >= 217.0 or y <= 0.7 or y >= 8.5:
        return native_z
    r = _shore(x, y)
    # A very low near lip is important from the side-on camera. The back bank
    # rises into the old hillside. Keep the embankment entirely behind the road.
    back = _ease(2.4, 6.8, y)
    ripple = 0.5 + 0.5 * sin(4.4 * x + 0.8 * y) * cos(2.3 * y - x)
    floor = LEVEL - 0.44 + 0.09 * ripple
    bank = LEVEL + 0.039 + 0.024 * ripple + back * (0.14 + 0.25 * ripple)
    shape = floor + (bank - floor) * _ease(0.56, 1.10, r)
    blend = (_ease(207.0, 207.90, x) * _ease(217.0, 216.0, x)
             * _ease(0.7, 1.18, y) * _ease(8.5, 7.0, y) * _ease(1.64, 1.33, r))
    return native_z + (shape - native_z) * blend


def _surface(earth, water):
    """Copy the local terrain grid at water level. The banks occlude its edges.
    Tint channels carry the water depth and the soft shadow of the bank.
    """
    by_index, ground = {}, {}
    for face in earth.faces:
        if len(face) != 4:
            continue
        x, y, _ = earth.verts[face[0]]
        if not (205.0 < x < 219.0 and 0.0 < y < 9.0):
            continue
        if earth.verts[face[1]][1] != y or earth.verts[face[3]][0] != x:
            continue
        for i in face:
            gx, gy, gz = earth.verts[i]
            ground[gx, gy] = gz
        if not any(z < LEVEL and _shore(x, y) < 1.03 for x, y, z in (earth.verts[i] for i in face)):
            continue
        for i in face:
            if i in by_index:
                continue
            x, y, z = earth.verts[i]
            depth = _ease(LEVEL + 0.045, LEVEL - 0.38, z)
            shade = _ease(0.45, 1.01, _shore(x, y))
            by_index[i] = (water.add_vert((x, y, LEVEL)),
                           ((x - 211.82) / 3.79, (y - 4.13) / 2.55),
                           (depth, shade, 0.0, 1.0))
        ids, uvs, cols = zip(*(by_index[i] for i in face))
        water.add_face(ids, uvs, cols, [(0.0, 0.0, 1.0)] * 4)

    # Plant stems on the actual grid. On the steeper rear bank, evaluating the
    # original profile between samples would leave flowers floating in the air.
    xs = sorted({x for x, y in ground})
    ys = sorted({y for x, y in ground})

    def sample(x, y):
        i, j = bisect_right(xs, x), bisect_right(ys, y)
        x0, x1, y0, y1 = xs[i - 1], xs[i], ys[j - 1], ys[j]
        u, v = (x - x0) / (x1 - x0), (y - y0) / (y1 - y0)
        near = (1 - u) * ground[x0, y0] + u * ground[x1, y0]
        far = (1 - u) * ground[x0, y1] + u * ground[x1, y1]
        return (1 - v) * near + v * far

    return sample


def dress(bg, footprints):
    """Damp stone shelves, wood anemones, rushes and a few fallen petals."""
    from mathutils import Vector
    import whiteflower_pass as wf

    rng = Random(24419)
    u = rng.uniform
    sample = _surface(bg["Earth"], bg["Spring"])

    # Leave a long central reflection between two offset groups, without
    # surrounding the whole spring in an even necklace of pebbles.
    for x, y, w, h, tilt in (
        (208.65, 5.39, 1.15, .77, -.22), (209.62, 5.62, .73, .41, .18),
        (209.89, 5.04, .42, .25, -.08), (210.39, 5.57, .27, .20, -.20),
        (211.40, 6.98, .64, .33, -.12), (213.73, 6.02, .83, .50, .16),
        (214.25, 5.27, .49, .28, .10), (214.98, 5.60, 1.08, .81, .22),
        (215.54, 4.24, .72, .38, -.14), (215.07, 3.94, .37, .23, .13),
        (214.79, 3.66, .24, .12, -.23), (208.24, 2.13, .61, .35, -.17),
        (208.92, 2.24, .36, .17, .12), (209.52, 2.36, .21, .11, -.14),
        (213.93, 1.76, .28, .13, -.09), (214.49, 1.66, .46, .19, .13),
    ):
        z = max(LEVEL - h * .37, sample(x, y) - h * .28)
        wf.add_granite(bg["Stone"], Vector((x, y, z)), Vector((w, w * .78, h)),
                       (u(-.19, .17), tilt, u(-.41, .38)), rng, footprints,
                       2 if w > .25 else 1, (.20, .25, .25), wet=True)

    for x, y, size in ((208.25, 3.19, .79), (208.07, 4.77, 1.10), (210.14, 6.35, .94),
                       (211.74, 7.16, .63), (213.40, 6.92, .87), (215.75, 4.56, .92),
                       (215.40, 2.77, .62), (209.09, 1.65, .40), (214.43, 1.28, .41)):
        wf.add_fern_tuft(bg["Fern"], Vector((x, y, sample(x, y) - .046)), size, rng)

    # The high bank carries the main white swath. Only a few points of white
    # on the near lip so the spring is still visible from the road.
    for cx, cy, width, count in ((207.83, 3.82, .47, 8), (209.68, 6.62, 1.06, 13),
                                 (211.38, 7.23, .63, 9), (212.92, 7.35, .59, 6),
                                 (214.56, 6.48, .72, 10), (215.93, 3.91, .44, 6),
                                 (209.39, 1.33, .53, 6), (213.84, 1.42, .29, 4)):
        for _ in range(count):
            x, y = cx + u(-width, width), cy + u(-.30, .36)
            z = sample(x, y)
            if z < LEVEL and _shore(x, y) < 1.04:
                continue
            stem = u(.22, .43) if cy > 2.0 else u(.16, .26)
            wf.add_anemone_stem(bg["Flower"], Vector((x, y, z - .052)), stem, u(.76, 1.16), rng)

    # Arching, linear rushes separate the stone edges from the water.
    leaves = bg["Flower"]
    for x, y, scale in ((209.73, 2.29, .29), (208.23, 3.68, .58), (210.56, 5.93, .44),
                        (214.56, 4.72, .54), (215.16, 2.87, .42), (214.87, 3.20, .31)):
        for _ in range(13):
            angle = u(0, tau)
            dx = x + u(-.13, .14)
            dy = y + u(-.10, .13)
            foot = Vector((dx, dy, min(LEVEL - .025, sample(dx, dy) - .04)))
            lean = Vector((cos(angle), sin(angle), 0)) * scale * u(.28, .95)
            mid = foot + lean * .27 + Vector((0, 0, scale * .68))
            tip = foot + lean + Vector((0, 0, scale * u(.45, 1.4)))
            half = Vector((.015, .003, 0))
            ids = [leaves.add_vert(p) for p in (foot - half, foot + half, mid + half, tip, mid - half)]
            low, green = (.025, .080, .039, 0.), (.126, .256, .067, .34)
            leaves.add_face(ids, [(0, 0)] * 5, [low, low, green, (.39, .49, .15, .75), green],
                            [(0., -.6, .8)] * 5)

    for x, y in ((209.50, 3.08), (209.78, 3.22), (210.64, 3.98), (212.16, 5.42),
                 (212.03, 5.28), (213.68, 4.15), (213.72, 4.38), (213.89, 4.09)):
        a = u(0, tau)
        d = Vector((cos(a), sin(a), 0)) * u(.049, .077)
        w = Vector((-d.y, d.x, 0)) * .61
        base = Vector((x, y, LEVEL + .012))
        ids = [leaves.add_vert(base + delta) for delta in
               (-d, -w, d * .8 - w * .5 + Vector((0, 0, .022)), d, w)]
        leaves.add_face(ids, [(0, 0)] * 5, [(.93, .91, .79, .53)] * 5, [(0., 0., 1.)] * 5)
