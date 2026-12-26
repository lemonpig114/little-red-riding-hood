"""Two open-grown oaks on the west side of the high meadow."""
from math import cos, sin, tau

from mathutils import Vector

import dawn_midground_forest as f
import root_crown_profile as rc
from root_hill_trees import _Oak, _GOLD, _FERN
from root_oak_base import _path, _join, UP
import whiteflower_pass as wf


def _wood(tree, controls, sides=9, steps=4):
    samples, radii = zip(*_path(controls, steps))
    tree._shoot(samples, radii, sides)
    return [Vector(pt[:3]) for pt in controls]


def _crown_arm(tree, root, dx, dy, lift, width, leaves):
    """An uneven fork with a long outward shoot, a rising shoot and a short spur."""
    u = tree.rng.uniform
    reach = Vector((dx, dy, lift))
    side = 1 if dx > 0 else -1
    a = root+reach*.25+Vector((-.12*side, .08, u(-.23,.27)))
    b = root+reach*.55+Vector((.31*side, -.18, -.29))
    c = root+reach*.79+Vector((-.14*side, .09, .1))
    tip = root+reach
    _wood(tree, [(*root,width), (*a,width*.81), (*b,width*.62),
                 (*c,width*.39), (*tip,width*.18)], 8, 3)
    tree.fan([b,c,tip],leaves,side, 1 if tip.z>32 else 0)
    second = b+Vector((-.28*side, u(-.7,.7), u(.31,.72)))*leaves
    end = second+Vector((-.51*side,.35,.67))*leaves
    _wood(tree, [(*b,width*.42),(*second,width*.23),(*end,.03)],6,3)
    tree.fan([b,second,end],leaves*.71,-side)
    # The outer twigs sit in smaller fans in the lee of the branch.
    tree.twig(c,leaves*.55, u(-.18,.27))


def _stem(tree, root_dx, elbow, rings):
    """Continuous main stem, with the large lateral attached at 'elbow'."""
    tree.roots()
    p = tree.base
    h = elbow[2]-p.z
    knots = [(*p.xy,p.z-.82,1.35),(*p.xy,p.z+.1,1.19),
             (p.x+.2*root_dx,p.y+.12,p.z+.13*h,.96),
             (p.x+root_dx,p.y+.33,p.z+.37*h,.85),
             (p.x+root_dx*.64,p.y+.12,p.z+.65*h,.75),
             (elbow[0]-.3*root_dx,elbow[1]+.23,p.z+.85*h,.68),
             (*elbow,.7),*rings]
    points = _wood(tree,knots,16,6)
    tree.fan(points[-3:],1.39,-1,1)
    return points[6:]


def _lateral(tree, root, marks):
    """Trace the top of each ring directly into the collision curve."""
    sign = 1 if marks[-1][0]>marks[0][0] else -1
    oak = tree.bg["Oak"]
    first_x,first_z,first_radius = marks[0]
    first = Vector((first_x,rc.SUMMIT_DEPTH_Y,first_z-first_radius))
    # The limb bends toward the viewer as it emerges from the trunk.
    _wood(tree, [(*root,.565),
                 (*root.lerp(first,.5)-UP*.05,.53),(*first,.478),
                 (*(first+Vector((.54*sign,0,.014))),.378)], 13,4)
    stations = list(_path([(x,rc.SUMMIT_DEPTH_Y,z,r) for x,z,r in marks],6))
    rings, steps, centres = [], [], []
    sides = 16
    for i,(p,r) in enumerate(stations):
        phase = i/(len(stations)-1)
        # The rough belly thickens at the secondary fork, while the top
        # follows the gentle rise and dip of the old oak throughout.
        r *= 1+.095*sin(phase*13.2)+.026*cos(phase*22)
        centre = p-UP*r
        centres.append(centre)
        ring = []
        for j in range(sides):
            a = tau*j/sides
            lobe = sin(4*a+phase*4.8) + .42*cos(7*a+phase*6.3)
            radial = Vector((0.,-sign*sin(a),cos(a)))
            q = centre+radial*r*(1.+.073*lobe*(1.-cos(a)))
            # Broad shadow on the underside, warm bark on the rolling edge.
            tone = .43+.14*lobe+.21*cos(a)+.064*sin(19*phase+3*a)
            rgb = f.lerp3((.127,.075,.061),(.59,.409,.245),tone)
            normal = (radial+Vector((.14*sign*sin(phase*9.3),0,.04*lobe))).normalized()
            ring.append((oak.add_vert(q),abs(q.x-first_x)*.49,(*rgb,.18),normal))
        rings.append(ring)
        steps.append((p.x,p.z))
    _join(oak,rings,True,2)
    # Side shoots at a crossing turn away into depth then back under the
    # bearing limb. No pointing twigs or extra leaves across the jump.
    end = centres[-1]
    a = end+Vector((.18*sign,.25,-.11))
    b = end+Vector((.07*sign,.84,-.43))
    c = end+Vector((-.41*sign,1.31,-.71))
    _wood(tree, [(*centres[-4],.17),(*end,.163),(*a,.128),(*b,.078),(*c,.023)],8)
    tree.fan([a,b,c],.39,-sign)
    for k in (.23,.31,.64) if len(marks)>5 else (.57,):
        p,r = stations[int(k*len(stations))]
        wf.add_fern_tuft(tree.bg["Fern"],p+Vector((0,.1,-.067)),tree.rng.uniform(.21,.41),
                         tree.rng, lean_bias=-.2)
    return centres, steps


def build(bg, footprints, out_curves):
    # Wind-bent, high, spreading to the west. Only the low east limb
    # reaches across the route. The space above this bough stays open.
    w = _Oak(bg,footprints,176.17,33.56,1.,1,_GOLD)
    west = _stem(w,-1.04,(175.46,32.91,29.67),[
        (174.46,33.17,31.37,.56),(174.33,33.43,33.29,.51),
        (174.65,33.12,34.98,.42),(173.68,33.37,36.23,.32),
        (172.52,33.19,36.74,.21),(171.94,33.8,37.84,.127),
        (171.19,33.73,38.32,.044)])
    _crown_arm(w,west[1],-4.16,1.42,2.52,.34,1.72)
    _crown_arm(w,west[3],4.69,1.27,1.36,.31,1.74)
    _crown_arm(w,west[4],1.98,.13,2.83,.253,1.91)
    _crown_arm(w,west[5],-3.96,-.28,.91,.187,1.54)
    west_limb,west_steps = _lateral(w,west[0],[
        (175.8,30.4,.488),(176.66,30.51,.438),(177.63,30.38,.383),
        (178.85,29.98,.348),(180.14,29.65,.276),(181.13,29.56,.217),
        (182.1,29.75,.157)])
    _crown_arm(w,west_limb[19],1.38,1.71,-1.46,.185,.88)
    w.twig(west_limb[27],.72,-1.42)
    out_curves.append(dict(id="Giant_ZenithWest",kind="bough",
                           material="wood",points=west_steps))

    # The eastern tree is shorter and grows uphill. Two staggered arms
    # meet in front of the trunk, with one continuous supported footpath.
    e = _Oak(bg,footprints,188.69,34.13,1.,1,_FERN)
    east = _stem(e,1.32,(189.59,33.07,27.33),[
        (189.37,33.32,28.77,.586),(189.93,33.62,30.65,.538),
        (190.72,34.28,32.84,.428),(190.55,34.16,34.15,.336),
        (191.11,34.53,35.04,.219),(192.08,34.9,35.64,.13),
        (192.99,34.59,35.92,.059)])
    _crown_arm(e,east[3],-3.39,.36,2.29,.349,1.41)
    _crown_arm(e,east[3],3.72,1.18,1.14,.286,1.38)
    _crown_arm(e,east[4],-.67,-1.16,2.51,.204,1.69)
    _crown_arm(e,east[5],-2.19,.87,1.13,.173,1.35)
    collar = (189.47,28.09,.471)
    left,left_steps = _lateral(e,east[0],[
        collar,(188.85,28.01,.417),(188.04,27.94,.352),
        (187.33,28.12,.277),(186.44,28.31,.22),(185.8,28.4,.163)])
    right,right_steps = _lateral(e,east[0].lerp(east[1],.20),[
        collar,(190.22,28.03,.367),(191.16,27.76,.237),(191.95,27.8,.149)])
    _crown_arm(e,left[15],-.89,1.27,-1.37,.149,.67)
    e.twig(right[12],.68,-1.41)
    out_curves.append(dict(id="Giant_ZenithEast",kind="bough",material="wood",
                           points=left_steps[::-1]+right_steps[1:]))
