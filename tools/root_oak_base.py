"""Sculpt the veteran oak below the first fork. Coordinates are Blender metres.

The root paths are laid out around the two rock outcrops and the west bank
of the spring. They stay behind the road except for fine roots in its cut.
"""
from math import pi, sin
from random import Random

from mathutils import Vector

import dawn_midground_forest as f
import root_crown_profile as rc
import whiteflower_pass as wf


UP = Vector((0, 0, 1))


def _path(controls, steps=4):
    """Catmull-Rom through the marked changes of direction and girth."""
    pts = [Vector(p) for p in controls]
    pts = [pts[0]] + pts + [pts[-1]]
    for a, b, c, d in zip(pts, pts[1:], pts[2:], pts[3:]):
        for j in range(steps):
            u = j / steps
            v = b + (c - a + (2*a - 5*b + 4*c - d + (3*(b-c) + d-a)*u)*u)*(.5*u)
            yield v.xyz, v.w
    yield pts[-1].xyz, pts[-1].w


def _join(acc, rows, wrap, repeat=1):
    """Connect consecutive rings or open bands, sharing seam normals."""
    last = len(rows[0])
    for a, b in zip(rows, rows[1:]):
        for k in range(last if wrap else last-1):
            m = (k+1) % last
            corners = (a[k], a[m], b[m], b[k])
            acc.add_face([v[0] for v in corners],
                         [(s * repeat / last, v[1]) for s, v in zip((k,k+1,k+1,k), corners)],
                         [v[2] for v in corners], [v[3] for v in corners])


def ground(bg, fg, footprints, oak):
    """Root flare, rock bank, fine roots and spring flowers."""
    rng = Random(693520)
    base = rc.mountain_terrain_z
    hx, hy = rc.GIANT_OAK_X, rc.GIANT_OAK_Y
    footprints.append((Vector((hx,hy,base(hx,hy))), 7.2))

    # A wide buttress breaks into two over the left boulder. On the right a
    # thinner, higher arch has been undercut by the spring. X, Y, Z, radius.
    roots = [
        [(203.5,2.98,10.94,.43),(203.,3.16,9.54,.81),(202.22,3.35,8.3,1.21),(201.2,3.29,7.05,1.01),
         (199.85,3.1,6.73,.76),(198.36,2.56,6.36,.58),(196.95,2.67,5.40,.42),
         (195.51,2.45,5.19,.30),(193.44,2.9,5.10,.19),(191.35,3.0,base(191.35,3)-.26,.07)],
        [(202.94,3.04,9.83,.74),(202.45,2.29,8.28,.93),(201.46,1.68,6.42,.82),
         (199.98,1.47,5.6,.59),(199.32,1.23,4.99,.47),(198.14,1.13,4.85,.35),
         (197.18,1.46,5.00,.19),(195.76,1.8,4.46,.07)],
        [(201.1,3.1,6.94,.42),(200.25,2.85,6.35,.46),(200.20,2.42,5.18,.33),
         (200.60,1.98,4.8,.24),(199.65,.78,4.35,.09)],
        [(198.82,2.52,6.44,.43),(198.28,1.80,6.17,.33),(197.52,1.22,5.79,.26),
         (197.01,.91,4.79,.13),(196.26,.89,4.45,.06)],
        [(203.2,2.6,9.70,.58),(203.77,1.98,7.87,.80),(203.11,1.48,6.54,.68),
         (202.93,1.17,5.49,.62),(202.0,1.05,4.96,.4),(201.33,.92,4.19,.14)],
        [(203.58,3.6,10.19,.81),(204.65,3.13,8.89,.94),(205.51,2.84,7.52,.89),
         (206.89,2.92,7.12,.56),(208.03,3.40,6.28,.39),
         (208.31,3.81,5.45,.28),(208.83,4.07,4.61,.12)],
        [(204.0,3.38,9.12,.75),(204.54,2.38,7.06,.94),(205.46,1.68,6.1,.81),
         (205.94,1.48,5.45,.52),(206.92,1.09,5.15,.34),(207.74,1.09,4.64,.19),
         (209.13,1.04,4.36,.07)],
        [(205.39,2.62,7.54,.47),(205.83,2.81,6.54,.47),(205.95,2.72,5.73,.3),
         (206.49,2.43,5.51,.17),(207.21,2.07,4.52,.07)],
        [(203.18,4.5,8.84,1.10),(204.47,5.40,7.39,.99),(205.72,6.3,6.78,.78),
         (206.69,7.28,5.99,.54),(207.87,8.41,base(207.87,8.41)-.32,.22)],
        [(203.47,4.92,8.54,1.05),(201.62,5.2,7.14,1.01),(199.65,6.98,6.78,.66),
         (198.28,8.00,base(198.28,8.00)-.24,.23)],
    ]
    for x,y,z,sx,sy,sz in [(198.70,2.61,5.13,1.45,1.20,1.04),
                           (196.52,2.91,5.02,.83,.73,.58),
                           (206.53,2.21,4.92,.83,.76,.56),
                           (207.86,3.88,4.95,.75,.66,.47)]:
        wf.add_granite(bg["Stone"],Vector((x,y,z)),Vector((sx,sy,sz)),
                       (.16,.25,rng.uniform(-.4,.4)),rng,footprints,2,(.28,.29,.27),wet=x>204)
    # Root index, ring and rosette size. Attach to the raised surface so the
    # fern follows changes in the bark relief instead of hovering over it.
    tufts = {0:(16,.52), 1:(9,.38), 3:(5,.31), 5:(13,.49), 6:(9,.51)}
    for i, knots in enumerate(roots):
        skin = oak.limb(knots, steps=4)
        if i in tufts:
            station, size = tufts[i]
            p,r = skin[station]
            wf.add_fern_tuft(bg["Fern"],p+UP*(r*.82),size,rng)
        x,y,z,r = knots[len(knots)//2]
        footprints.append((Vector((x,y,z)),r*1.65))

    # A few secondary feeder roots trail through the gaps between stones.
    for controls in [
        [(198.3,1.19,4.87,.14),(197.6,.86,4.8,.11),(196.9,.73,4.86,.074),
         (195.9,.87,4.66,.023)],
        [(201.47,1.69,6.44,.17),(200.63,1,5.58,.16),(200.6,.94,4.99,.12),
         (200.15,.72,4.72,.08),(199.36,.56,4.43,.035)],
        [(207.7,3.28,6.51,.12),(207.6,3.11,6.12,.095),(207.95,3.10,5.5,.06),
         (207.68,2.71,4.73,.018)],
        [(206.25,1.34,5.31,.18),(206.23,.87,4.98,.11),(206.69,.77,4.82,.07),
         (207.18,.63,4.6,.05),(208,.63,4.35,.02)],
    ]:
        pts, rads = zip(*_path(controls,3))
        f.add_organic_tube(bg["Oak"],pts,rads,6,f.hex_rgb("895838"),.5,.92,rng)
    for cx,cy,s in [(195.10,1.69,.85),(196.80,1.12,.43),(198.80,.76,.39),(200.89,.96,.56),
                    (201.07,1.94,.82),(204.64,1.15,.63),(206.06,.76,.41),(207.44,1.75,.73)]:
        wf.add_fern_tuft(bg["Fern"],Vector((cx,cy,base(cx,cy)-.055)),s,rng)
        for _ in range(rng.randint(3,7)):
            x,y = cx+rng.uniform(-.48,.48), max(.55,cy+rng.uniform(-.37,.29))
            wf.add_anemone_stem(bg["Flower"],Vector((x,y,base(x,y)-.025)),
                                rng.uniform(.23,.45),rng.uniform(.87,1.13),rng)

    # Thin exposed ends disappear back into the soil beneath the walkable edge.
    for start, span, depth, radius in [(201.9,-4.31,.74,.16),(200.8,-1.79,.97,.08),
                                      (206.12,3.41,.88,.19),(207.3,2.94,1.27,.1)]:
        pts, rads = [], []
        for j in range(17):
            u = j/16
            x = start + span*u + .19*sin(8*u)
            y = rc.near_lip_y(x) - depth*u - .08*sin(11*u)
            z = base(x,y) + .13*sin(pi*u) - .23*(2*u-1)**4
            pts.append(Vector((x,rc.foreground_y(x,y),z)))
            rads.append(radius*(1-.88*u))
        f.add_organic_tube(fg["Oak"],pts,rads,7,f.hex_rgb("765335"),.53,.91,rng)
