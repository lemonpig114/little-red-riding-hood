"""Root Crown ground, ridgeline and collision paths. Blender coordinates in metres."""
from math import cos, exp, pi, sin, sqrt
import json
from pathlib import Path

import whiteflower_profile as wp
import root_spring

ROOT_START_M = wp.PASS_END_M  # 162.00 m — flush with Whiteflower Pass!
ROOT_END_M = 304.00           # 142.0 m total (~9.1 screens) stretched open-air forest mountain

# Playable mountainside scenic trail sits naturally MID-SLOPE at Y = +32.0 m on the deep real mountain!
SUMMIT_DEPTH_Y = 32.00

# Sample both climbing faces and the tread explicitly. Far ridges need much
# less detail along the view axis than the overhanging turf near the camera.
RC_BG_DEPTHS = (
    -0.35, -0.12, 0.12, 0.40, 0.75, 1.20, 1.80, 2.20, 2.60, 3.1, 3.65,
    4.30, 4.95, 5.7, 6.5, 7.3, 7.95, 8.3, 10.4, 12.7, 15.1, 17.5,
    19.6, 21.6, 23.6, 24.8, 25.6, 26.4, 27.1, 27.8, 28.45, 28.95,
    29.4, 29.8, 30.2, 30.55, 30.95, 31.35, 31.7, 32.0, 32.4,
    33.1, 34.0, 35.1, 36.2, 37.8, 39.7, 42.5, 46., 49., 52.,
    55., 57., 59., 61., 63., 66., 70., 74., 77., 80., 83., 86.,
    89., 92., 97., 103., 109., 114., 118., 122., 126., 131., 137., 145.,
)

# Landmarks (generously spaced!)
FIRST_TREE_X = 187.50         # Tall, completely normal stately oak ("配合石头加上树枝刚好能上去")
GIANT_OAK_X = 204.50          # Veteran oak above the spring.
GIANT_OAK_Y = 3.65            # Rooted beside the pool.
RIGHT_OAK_A_X = 221.50        # Pure normal climbable oak (NO vine!)
ROOT_ARCH_X = 225.80          # Natural mossy root arch framing combat glade entrance
RABBIT_GLADE = (229.00, 248.00, 3.60)  # 19 m wide natural combat clearing (Stitch Rabbit)
GLADE_OAK_X = 238.50          # Stately sentinel oak behind the sunlit combat glade
RIGHT_OAK_B_X = 256.80        # Pure normal climbable oak east of combat glade (NO vine!)
HOLLOW_TREE_X = 278.50        # Second, smaller hollow oak (~74 m / 4.7 screens east of Giant Tree!)
HOLLOW_TREE_Y = 2.40
EAST_EXIT_X = 300.00          # Continuing eastern woodland road -> Room 4 (空心橡树)

# Continuous Hermite mid-level main road (Y = 0.0 m): (x_m, z_m, slope_dz_dx)
ROAD_KNOTS = [
    (162.00, 5.28,  0.000),
    (167.00, 4.92, -0.105),
    (172.00, 4.68,  0.000),
    (176.80, 4.98,  0.092),
    (182.40, 5.24,  0.015),
    (187.80, 5.16, -0.055),
    (194.20, 4.82, -0.072),
    (201.00, 4.52, -0.015),
    (208.50, 4.58,  0.036),
    (215.00, 4.74,  0.000),
    (221.20, 4.30, -0.115),
    (226.20, 3.74, -0.055),
    (229.00, 3.60,  0.000),
    (248.00, 3.60,  0.000),
    (253.50, 3.92,  0.082),
    (260.00, 4.22,  0.000),
    (266.80, 3.74, -0.108),
    (274.00, 3.30, -0.025),
    (282.00, 3.26,  0.000),
    (290.50, 3.58,  0.062),
    (298.50, 3.90,  0.012),
    (304.00, 3.92,  0.000),
]

# Natural Mountainside Scenic Trail profile (mid-slope bench at Y = 32.0 m on the deep real mountain!)
RIDGE_START = 195.60
SUMMIT_WEST_KNOTS = [
    (RIDGE_START,26.50,.24),
    (198.65,27.39,.03),
    (201.90,27.16,-.22),
    (205.80,26.24,-.04),
    (208.75,26.71,.30),
    (212.80,28.21,.18),
    (215.90,28.45,-.05),
    (218.50,28.32,.045),
    (222.70,28.77,.03),
    (226.50,28.13,-.27),
    (229.40,27.19,-.13),
    (231.50, 27.15,  0.060),  # Sunlit mossy alpine mountainside overlook
    (238.50, 27.45, -0.020),  # Panoramic mountainside shoulder above the misty forest valley!
    (246.50, 26.75, -0.080),  # Gentle grassy mountainside saddle dip
    (252.50, 26.35, -0.010),  # Quiet alpine bench approaching upper rocky cliff band
    (257.30, 26.32,  0.000),  # Foot of upper cliff band step (Vine_MountainPeakCliff)
]

SUMMIT_PEAK_KNOTS = [
    (258.40, 31.15,  0.070),  # Top-out of Vine_MountainPeakCliff!
    (264.50, 31.85,  0.045),  # Windswept upper mountainside meadow
    (270.80, 32.02, -0.025),  # Scenic high shoulder overlook & windswept ancient mountain oak!
    (275.50, 31.40, -0.085),  # Eastern rocky shoulder
    (279.00, 30.85, -0.040),  # Eastern mountainside ridge trail overlooking Hollow Tree grove!
]


def _eval_hermite(knots, x):
    if x <= knots[0][0]:
        return knots[0][1]
    if x >= knots[-1][0]:
        return knots[-1][1]
    for i in range(1, len(knots)):
        x0, z0, m0 = knots[i - 1]
        x1, z1, m1 = knots[i]
        if x <= x1:
            dx = x1 - x0
            t = (x - x0) / dx
            t2 = t * t
            t3 = t2 * t
            return (
                (2 * t3 - 3 * t2 + 1) * z0
                + (t3 - 2 * t2 + t) * (m0 * dx)
                + (-2 * t3 + 3 * t2) * z1
                + (t3 - t2) * (m1 * dx)
            )
    return knots[-1][1]


def road_z(x):
    return _eval_hermite(ROAD_KNOTS, x)


def summit_west_z(x):
    return _eval_hermite(SUMMIT_WEST_KNOTS, x)


def summit_peak_z(x):
    return _eval_hermite(SUMMIT_PEAK_KNOTS, x)


_WEST_SPUR = [
    (168.,10.55,0.),(176.,13.48,.13),(182.4,13.91,-.16),
    (186.3,13.41,.1),(190.7,16.47,1.52),(193.6,20.35,1.8),
    (194.80,23.04,3.46), SUMMIT_WEST_KNOTS[0],
]


def summit_profile_z(x):
    if x < RIDGE_START:
        return _eval_hermite(_WEST_SPUR,x)
    step = wp.smoothstep(257.25, 258.45, x)
    core = wp.lerp(summit_west_z(x), summit_peak_z(x), step)
    return core - 10.6 * wp.smoothstep(279., 292., x) + 2.9 * wp.smoothstep(287., 298., x)


def near_lip_y(x):
    t_blend = wp.smoothstep(162.0, 166.5, x)
    base = -1.10
    adv = (
        -0.68 * exp(-((x - 170.5) / 3.4) ** 2)
        - 0.72 * exp(-((x - 183.0) / 3.2) ** 2)
        - 0.92 * exp(-((x - 204.5) / 5.4) ** 2)
        - 0.62 * exp(-((x - 221.5) / 3.2) ** 2)
        - 0.56 * exp(-((x - 238.0) / 4.4) ** 2)
        - 0.70 * exp(-((x - 256.5) / 3.6) ** 2)
        - 0.82 * exp(-((x - 278.5) / 4.5) ** 2)
        - 0.55 * exp(-((x - 294.0) / 3.6) ** 2)
    )
    rec = (
        0.46 * exp(-((x - 177.2) / 2.6) ** 2)
        + 0.44 * exp(-((x - 193.5) / 2.8) ** 2)
        + 0.48 * exp(-((x - 213.5) / 2.8) ** 2)
        + 0.42 * exp(-((x - 230.0) / 2.8) ** 2)
        + 0.45 * exp(-((x - 267.0) / 2.8) ** 2)
    )
    native = wp.clamp(base + adv + rec + 0.11 * sin(x * 0.41), -2.12, -0.50)
    return wp.lerp(wp.near_lip_y(162.0), native, t_blend)


def foreground_y(x, y):
    lip = near_lip_y(x)
    if y < -0.52 and y < lip:
        return y + 0.32 * sin(wp.clamp((lip - y) / 1.55) * pi)
    return y


def mountain_mass_mask(x):
    """Broad mountain massif presence across Room 3 (ramps gently from Whiteflower Pass border
    so the mountain range feels continuous across the entire valley horizon, never a cutout wedge!)."""
    return wp.smoothstep(166.0, 212.0, x)


def mountain_toe_y(x):
    """Foot of the near spur, grading back into the valley behind the trees."""
    base = 18.4 + 1.65 * sin(x * 0.082 + 0.4) - 1.25 * cos(x * 0.148 - 0.6)
    # Keep extra spacious depth right behind the Giant Tree & combat glade so mid-road feels super airy!
    glade_open = 1.45 * exp(-((x - 236.0) / 14.0) ** 2)
    # A long, receding foot below the whole meadow. The climber's position
    # is deliberately absent from the mountain's plan and cross sections.
    skirt = wp.smoothstep(189.,207.,x)*wp.smoothstep(246.,225.,x)
    front = 8.6 + 1.21*sin(.235*x-.41) + .62*sin(.64*x+.47)
    return wp.lerp(wp.clamp(base+glade_open,16.8,22.),front,skirt)


def _peak(x, centre, west, east):
    t = (x - centre) / (west if x < centre else east)
    return max(0., 1. - abs(t)) ** 0.88


# Unequal shoulders, wind gaps and saddles seen through the two meadow windows.
# Each tuple describes the crest's position, elevation and slope along strike.
_WOODS = [
    (160.,24.,0.), (191.,27.1,.38), (201.,30.4,0.), (212.,26.7,-.22),
    (219.,29.2,.50), (223.,30.2,0.), (233.,26.7,-.67), (240.,23.5,0.),
    (252.,26.1,.28), (263.,27.2,.35), (272.,32.1,0.), (284.,27.8,-.45),
    (295.,23.2,0.), (309.,26.,0.)]
_SPURS = [
    (160.,31.,0.), (192.,32.,.41), (201.,37.8,.33), (205.,38.,-.3),
    (208.,35.,-.48), (216.,33.8,-.24), (224.,29.1,0.), (232.,32.7,.18),
    (236.,32.1,-.21), (241.,31.,.03), (248.,34.,.32), (251.,34.2,.25),
    (255.4,38.3,.62), (257.,38.7,-.18), (261.,35.4,-.73),
    (263.5,35.1,-.04), (274.,28.8,-.13), (283.,32.8,.26), (287.,32.9,.29),
    (290.,36.2,.48), (297.,35.1,-.7), (307.,30.,0.)]
_DIVIDE = [
    (160.,36.,0.), (185.,41.1,0.), (194.,39.7,-.33), (210.,33.7,0.),
    (220.,37.6,.47), (226.,37.4,.15), (230.,39.4,0.), (238.,34.7,-.25), (245.,34.,0.),
    (258.,38.9,.29), (265.,40.6,.36), (268.,40.3,-.58), (272.,36.1,-.47),
    (276.,36.,-.19), (282.,33.7,0.),
    (291.,39.2,.58), (299.,40.4,0.), (309.,39.,0.)]
_SKYLINE = [
    (158.,39.,0.), (179.,44.,0.), (195.,40.7,0.), (203.,43.9,.42),
    (207.,47.,0.), (213.,45.5,-.32), (218.,44.9,-.4), (229.,38.,-.04),
    (234.,42.5,.21), (236.,42.4,.17), (240.,46.5,.72), (242.6,47.,.26),
    (246.2,52.3,.71), (247.6,52.6,-.37), (251.,48.5,-.83),
    (253.,48.2,.37), (255.,49.,-.18), (261.,43.4,-.48), (266.,42.7,-.46),
    (271.,40.5,0.), (276.,45.9,.57), (280.,46.1,.37), (284.,51.1,.05),
    (286.,50.2,-.83), (288.,47.,-.64), (293.,45.7,-.18),
    (296.,46.9,0.), (300.,43.2,-.42), (308.,40.1,0.)]


def horizon_z(x, y):
    """Four oblique ridges, gently scalloped by subsidiary drainages."""
    z = 12. + sin(.18*x + y*.1)
    for knots, axis, slant, width, phase in (
            (_WOODS, 59., .47, .088, .4),
            (_SPURS, 82., -.61, .078, 2.9),
            (_DIVIDE, 103., .49, .102, 5.7),
            (_SKYLINE, 127., -.19, .056, 8.3)):
        d = y - axis - 2.1*sin(.108*x + phase)
        if abs(d) > 25.:
            continue
        u = x + d*slant
        groove = u + 1.24*sin(.38*u + phase) + .6*cos(.74*u - .24*d)
        scallop = (.58*sin(.53*groove + phase) + .23*cos(1.16*u + .17*y)
                   + .12*sin(2.14*groove - .24*d) + .05*cos(4.8*x + .53*y))
        if knots is _SKYLINE:
            scallop += .34*sin(1.3*groove)+.25*cos(1.83*u-.1*d)
        z = max(z, _eval_hermite(knots, u) + scallop - width*d*d)
    return z


def shoulder_z(x, y, toe, floor):
    """Eroded foreground spur. Only the very narrow crown is constrained by the trail."""
    h = summit_profile_z(x)
    if y <= SUMMIT_DEPTH_Y:
        # The eastern scarp exposes the broken stone where the turf has fallen
        # away. Its rock ribs, rather than a green vertical plane, form the lip.
        cut = wp.smoothstep(257.25,258.45,x)*wp.smoothstep(265.2,260.,x)
        h -= 4.85*cut*wp.smoothstep(31.95,31.12,y)
        t = wp.clamp((y-toe)/(SUMMIT_DEPTH_Y-toe))
        # One oblique escarpment carries the meadow. Its base, steep central
        # beds and rounded lip vary continuously across the entire hillside.
        reach = wp.smoothstep(187.,196.,x)*wp.smoothstep(246.,230.,x)
        if reach:
            cross = x-.24*y
            crest = .56+.044*sin(.32*cross)+.023*cos(.67*cross)
            weight = .21*wp.smoothstep(0.,1.,t) + .79*_eval_hermite([
                (0.,0.,0.), (.135,.207,2.15), (.32,crest,1.03),
                (.57,.748,.61), (.84,.913,.62), (1.,1.,.10)],t)
            strata = (.49*sin(.75*cross+.34*y)+.26*cos(1.3*x-.6*y)
                      +.14*sin(2.16*x-.52*y)+.08*cos(3.42*x+.7*y))
            bank = wp.lerp(floor,h,weight) + strata*sin(pi*t)
            if reach>=.9999:
                return bank
        cross = x + .57*(y-32.)
        f = (.52 + .13*sin(.38*cross) - .11*cos(.65*cross)
             + .18*exp(-((x-238.)/5.)**2))
        ledge = exp(-((x-224.8)/3.8)**2)
        f = wp.lerp(f,.63,ledge)
        toe_rise = wp.smoothstep(0.,1., t)
        cliff = wp.smoothstep(f-.28, min(.986,f+.30), t)
        value = wp.lerp(floor,h, .32*toe_rise+.68*cliff)
        rib = (1.1*sin(.85*cross) + .62*sin(1.68*cross+1.7) + .28*cos(2.69*x-.93*y)
               + .21*sin(4.1*x+2.5*y) + .36*sin(2.4*y-.31*x))
        # Uneven turf follows the rock beds down the face. Keep a narrow lip
        # beside the walk line and break the planar edge below it.
        upper = wp.smoothstep(24., 29.4, y)*wp.smoothstep(31.97,30.33,y)
        folds = (.31*sin(1.57*x-.61*y) + .17*sin(3.67*x+1.4*y) + .1*cos(6.1*x-.76*y))
        old = (value + rib * (1.-.95*ledge)*sin(pi*t)*wp.smoothstep(31.8,30.,y)
                + upper*(folds - .23)*(1.-.90*ledge)*(1.-cut))
        return wp.lerp(old,bank,reach) if reach else old
    # Dips behind the trail reveal distant slopes through a saddle. Stagger the
    # back rim and push the rock step diagonally towards the rear.
    d = y-SUMMIT_DEPTH_Y
    # The lower spur wraps behind the trees instead of ending in a triangular wall.
    u = x+wp.lerp(.46,-.51,wp.smoothstep(218.,232.,x))*d*wp.smoothstep(.4,3.,d)
    lip = 5.4 + 2.25*sin(.30*u) + 1.04*cos(.58*u)
    knoll = (.5 + .57*sin(.44*u) + .31*cos(.75*u+d) + .17*sin(1.7*x+.65*y)
             + 2.1*_peak(u,254.,8.,6.) + 1.3*_peak(u,278.,6.,9.))
    shoulder = summit_profile_z(u) + knoll*wp.smoothstep(.38,4.,d)
    return wp.lerp(shoulder, 12. + sin(.18*x + y*.1), wp.smoothstep(lip, 18., d))


def mountain_terrain_z(x, y):
    rz = road_z(x)
    lip = near_lip_y(x)
    tread_mask = wp.smoothstep(0.38, 1.35, abs(y - 0.15))
    trail_x_w = wp.smoothstep(RIDGE_START-2., RIDGE_START, x) * (1.0 - wp.smoothstep(279.0, 282.5, x))
    summit_trail_mask = 1.0 - (1.0 - wp.smoothstep(0.32, 1.25, abs(y - SUMMIT_DEPTH_Y))) * trail_x_w
    micro = (
        0.15 * sin(x * 0.43 + y * 0.51)
        + 0.08 * cos(x * 0.89 - y * 0.67)
        + 0.04 * sin(x * 1.75 + y * 1.38)
    ) * tread_mask * summit_trail_mask

    if y <= 0.15:
        if y >= -0.35:
            t = wp.smoothstep(0.15, -0.35, y)
            z = rz - 0.05 * t
        else:
            rim_t = wp.clamp((-0.35 - y) / max(0.32, -0.35 - lip))
            if y >= lip:
                z = rz - 0.05 - 0.30 * (rim_t ** 1.8) + 0.06 * sin(x * 0.8 + y * 2.1) * rim_t
            else:
                over = lip - y
                z = rz - 0.35 - 1.85 * (over ** 1.18) - 0.14 * sin(x * 1.1 + y * 2.7)
        native = z + micro * 0.4
        if x < 166.5:
            return wp.lerp(wp.valley_terrain_z(162.0, y), native, wp.smoothstep(162.0, 166.5, x))
        return native

    d = y - 0.15
    verge = 0.06 * wp.smoothstep(0.0, 1.1, d)

    # 1) DEEP ROLLING WOODLAND VALLEY FLOOR (preserved cleanly across Y = 0.15 -> ~18.5 m!)
    wf_w = 1.0 - wp.smoothstep(182.0, 198.0, x)
    wf_slope = wf_w * (
        1.15 * wp.smoothstep(1.0, 5.5, d)
        + 2.10 * wp.smoothstep(5.0, 14.0, d)
        + 1.65 * wp.smoothstep(13.0, 22.0, d)
    )
    wood_roll = (
        0.58 * sin(x * 0.17 + y * 0.28)
        + 0.38 * cos(x * 0.39 - y * 0.25)
        + 0.20 * sin(x * 0.82 + y * 0.68)
    ) * wp.smoothstep(0.9, 4.8, d) * summit_trail_mask
    oak_mound = (
        1.05 * exp(-((x - GIANT_OAK_X) / 9.5) ** 2)
        * wp.smoothstep(1.8, 5.8, y)
        * (1.0 - 0.55 * wp.smoothstep(10.5, 18.0, y))
    )
    valley_hill = (1.0 - wf_w) * (
        0.85 * wp.smoothstep(1.5, 7.5, d)
        + 2.15 * wp.smoothstep(6.5, 16.5, d)
        + 2.10 * wp.smoothstep(15.5, 25.0, d)
    )
    z_valley = rz + verge + wf_slope + valley_hill + oak_mound + wood_roll + micro

    z_valley = root_spring.bed(x, y, z_valley)
    toe = mountain_toe_y(x)
    native = z_valley
    if y > toe:
        # Use the actual foot of the hill as the lower boundary of the spur.
        if y < 50.:
            floor = mountain_terrain_z(x, toe) if y < SUMMIT_DEPTH_Y else 0.
            high = shoulder_z(x, y, toe, floor) + micro * .45
        else:
            high = horizon_z(x, y)
        far_floor = z_valley + 4.*wp.smoothstep(toe, 52., y)
        weight = max(wp.smoothstep(182.,RIDGE_START,x),mountain_mass_mask(x), wp.smoothstep(36.,55.,y)*wp.smoothstep(167.,194.,x))
        native = wp.lerp(far_floor, high, weight)

    if x < 167.5:
        return wp.lerp(wp.valley_terrain_z(162.0, y), native, wp.smoothstep(162.0, 167.5, x))
    return native


def mountain_surface_y_for_z(x, target_z):
    """Solve for the exact front Y coordinate on the solid mountainside flank (y in [y_toe, SUMMIT_DEPTH_Y])
    where `mountain_terrain_z(x, y) == target_z`, so mountainside vines cling flush to the outer slope!"""
    lo = mountain_toe_y(x)
    hi = SUMMIT_DEPTH_Y
    if target_z <= mountain_terrain_z(x, lo):
        return lo
    if target_z >= mountain_terrain_z(x, hi):
        return hi
    for _ in range(24):
        mid = 0.5 * (lo + hi)
        if mountain_terrain_z(x, mid) < target_z:
            lo = mid
        else:
            hi = mid
    return 0.5 * (lo + hi)


# ---------------------------------------------------------------------------
# Natural Mossy Granite Boulders (Road Accents + Tree-Climb Stepping Stones!)
# ---------------------------------------------------------------------------
PLAY_BOULDERS = [
    ("Boulder_W1",     173.80, 176.10, 5.96, -0.04, 1.85, "moss_granite"),
    ("Boulder_Tree1",  181.20, 183.75, 6.72, -0.04, 2.15, "moss_granite"),
    ("Boulder_Mid1",   216.30, 218.60, 5.65, -0.04, 1.90, "moss_granite"),
    ("Boulder_Mid2",   218.00, 220.45, 6.52,  0.00, 2.25, "moss_granite"),
    ("Boulder_E1",     250.60, 252.85, 5.15, -0.04, 1.90, "moss_granite"),
    ("Boulder_E2",     252.20, 254.65, 6.08,  0.00, 2.25, "moss_granite"),
    ("Boulder_H1",     266.40, 268.75, 4.92, -0.04, 1.95, "wet_granite"),
    ("Boulder_H2",     268.25, 270.30, 5.56,  0.00, 2.20, "wet_granite"),
]


# ---------------------------------------------------------------------------
# HIGH-ALTITUDE MOUNTAINSIDE VINES ONLY!
# Clinging flush to the real mountainside cliff flank (`Y = mountain_surface_y_for_z - 0.42`),
# leading onto the scenic Y = 32.0 m mountainside viewpoint (`山腰景点`)!
# ---------------------------------------------------------------------------
CLIMB_VINES = [
    {
        "id": "Vine_MountainWestCliff",
        "label": "高山岩坡攀爬藤",
        "cling_mountain": True,
        "points": [
            (x, mountain_surface_y_for_z(x,z)-.51, z) for x,z in (
                (217.44,15.82),(217.55,16.71),(217.47,17.85),
                (217.25,18.64),(217.28,19.21),(217.55,20.20),
                (217.62,20.90),(217.54,21.68),(217.67,22.31),
                (217.95,22.98),(218.14,23.81),(218.08,24.76),
                (217.90,25.53),(217.96,26.20),(218.18,27.04),
                (218.34,27.73),(218.50,28.32))
        ],
        "radius": .190,
        "exit_top": (219.32,summit_west_z(219.32)),
    },
    {
        "id": "Vine_MountainPeakCliff",
        "label": "山腰峭壁攀爬藤",
        "points": [
            (257.30, 31.50, 26.35),
            (257.60, 31.46, 27.60),
            (257.35, 31.46, 28.85),
            (257.65, 31.50, 30.05),
            (258.05, 31.60, 31.15),
        ],
        "radius": 0.145,
        "exit_top": (259.05, 31.22),
    },
]


def export_uproot_json(out_path: Path, extracted_curves: list):
    bank = [[round(x * 100.0, 1), round(-z * 100.0, 1), round(-s, 4)] for x, z, s in ROAD_KNOTS]
    boulders = [
        {
            "id": bid,
            "x0": round(x0 * 100.0, 1),
            "x1": round(x1 * 100.0, 1),
            "y": round(-zt * 100.0, 1),
            "material": "stone",
        }
        for bid, x0, x1, zt, _yf, _yb, _st in PLAY_BOULDERS
    ]
    curves = [
        {
            "id": c["id"],
            "material": c["material"],
            "kind": c["kind"],
            "points": [[round(px * 100.0, 1), round(-pz * 100.0, 1)] for px, pz in c["points"]],
        }
        for c in extracted_curves
    ]
    vines = [
        {
            "id": v["id"],
            "label": v["label"],
            "points": [[round(px * 100.0, 1), round(-pz * 100.0, 1)] for px, _py, pz in v["points"]],
            "exit_top": [round(v["exit_top"][0] * 100.0, 1), round(-v["exit_top"][1] * 100.0, 1)],
        }
        for v in CLIMB_VINES
    ]
    payload = {
        "bank": bank,
        "boulders": boulders,
        "curves": curves,
        "vines": vines,
        "rabbit": [round(RABBIT_GLADE[0] * 100.0, 1), round(RABBIT_GLADE[1] * 100.0, 1), round(-RABBIT_GLADE[2] * 100.0, 1)],
        "east": [round(EAST_EXIT_X * 100.0, 1), round(-road_z(EAST_EXIT_X) * 100.0, 1)],
        "hollow_landmark": [round(HOLLOW_TREE_X * 100.0, 1), round(-road_z(HOLLOW_TREE_X) * 100.0, 1)],
        "giant_oak": [round(GIANT_OAK_X * 100.0, 1), round(-road_z(GIANT_OAK_X) * 100.0, 1)],
    }
    out_path.write_text(json.dumps(payload, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"EXPORTED {out_path} (bank={len(bank)} boulders={len(boulders)} extracted_curves={len(curves)} vines={len(vines)})")
