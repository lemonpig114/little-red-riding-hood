"""Shared mathematical terrain, road elevation, planform shoreline, and camera-band definitions
for Old Post Bridge -> Whiteflower Pass (Rooms 0, 1, 2 continuous coordinate space).

Coordinate conventions (matches tools/post_forest.py & godot_project/valley/riverwood.gd):
  1.0 m (Blender unit) == 100.0 Godot 2D pixels
  Blender +X == Godot +X (eastward along bridge & Whiteflower Slope)
  Blender +Y == depth INTO screen behind play plane (Godot -Z); Y < 0 is FOREGROUND in front of hero
  Blender +Z == height UP (Godot -Y); so Godot y_px = -100.0 * z_m
"""
from math import cos, exp, pi, sin

BRIDGE_WEST_M = 38.80   # Portal.EDGE = 3880 px
BRIDGE_DECK_Z = 2.08    # Portal.DECK_Y = -208 px
BRIDGE_END_M = 62.60    # End of flat stone bridge deck (6260 px)
ROOM2_SWITCH_M = 64.00  # Seamless 1 <-> 2 room switch threshold (6400 px)
PASS_END_M = 162.00     # Whiteflower Pass meets the exposed root plate here
EXIT_ROOM3_M = PASS_END_M

# Walkable mossy Dartmoor granite boulders at Stage 1 rock shoulder (synced 1:1 with Godot portal.gd!)
# Tuple: (x0_m, x1_m, z_top_m, y_front_m, y_back_m)
# Front walkable lip sits directly on play-plane Y=0.0m for zero-parallax boot alignment!
SHOULDER_BOULDERS = [
    (74.65, 77.35, 3.32, -0.04, 1.85),  # Stone 1: Left mossy granite slab (easy hop from hollow exit)
    (76.70, 79.80, 4.88,  0.00, 2.35),  # Stone 2: Tallest central mossy monolith (true summit boulder!)
    (78.80, 81.55, 3.96, -0.04, 1.95),  # Stone 3: Broad right mossy granite terrace toward lookout clearing
]

# Upper route above the low, damp lane on the far side of the meadow.
# (west edge, east edge, height) metres along the road plane.
EAST_LEDGES = [
    (139.50, 142.75, 9.70),
    (144.55, 148.55, 10.85),
    (150.45, 153.65, 9.85),
    (155.35, 158.40, 7.45),
]

# Both rooms can sample the same rings at x=162 without duplicate faces.
BG_DEPTHS = (-0.35, -0.12, 0.12, 0.38, 0.68, 1.05, 1.50, 2.05, 2.75, 3.60,
             4.65, 6.00, 7.60, 9.60, 12.0, 14.8, 18.2, 22.5, 27.5, 33.0, 39.0)
FG_DEPTHS = (-4.80, -3.90, -3.10, -2.45, -1.95, -1.55, -1.20, -0.92, -0.68, -0.50, -0.35)


def foreground_y(x, y):
    """Give the sod lip an undercut; evaluate its height at the original y."""
    lip = near_lip_y(x)
    if y < -0.52 and y < lip:
        return y + .32 * sin(clamp((lip - y) / 1.55) * pi)
    return y

# Exact piecewise smooth Hermite knots: (x_m, z_m, slope_dz_dx)
# Max slope ~20 deg -> silky-smooth bidirectional running (< 40.1 deg floor_max_angle).
ROAD_KNOTS = [
    (62.60, 2.08,  0.000),  # Bridge deck east end
    (66.20, 1.76, -0.115),  # Cobble-to-soil apron descending gently off abutment
    (71.20, 1.22,  0.000),  # Stage 1 wet creekside hollow trough
    (74.60, 1.48,  0.175),  # Hollow exit approaching granite shoulder
    (77.80, 2.38,  0.282),  # Climbing around protruding granite rock shoulder
    (80.60, 3.18,  0.095),  # Cresting onto lookout shoulder
    (84.80, 3.32,  0.020),  # Flat 4.2m pause/observation clearing (THE BIG REVEAL)
    (88.20, 3.84,  0.170),  # Stage 2 climb into backlit anemone amphitheater
    (91.20, 4.26,  0.000),  # First flower swell crest
    (95.80, 3.92,  0.000),  # Sunlit flower swale (main diagonal sunbeam + wolf scar)
    (100.80, 4.58, 0.165),  # Rising past leaning veteran oak root buttress
    (105.20, 5.16, 0.055),  # Approaching upper oak crest
    (109.50, 5.26, 0.010),  # Quiet saddle
    (114.00, 5.28, 0.000),  # Gateway between the two meadows
    (117.50, 4.83, -0.210),
    (121.50, 4.12,  0.000),  # Green hollow and anemone swaths
    (125.00, 4.52,  0.190),
    (131.00, 6.37,  0.310),  # Long, backlit rising meadow
    (134.50, 7.30,  0.180),
    (138.00, 7.62,  0.000),  # Ridge, then the fork
    (141.50, 7.18, -0.245),
    (147.50, 5.32, -0.255),
    (151.00, 4.78,  0.000),  # Low path beneath the fractured oak
    (155.00, 5.05,  0.105),
    (159.00, 5.32,  0.000),
    (162.00, 5.28,  0.000),  # Flush with Room 3 on the shared play plane
]


def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else (hi if v > hi else v)


def smoothstep(a, b, x):
    t = clamp((x - a) / (b - a))
    return t * t * (3.0 - 2.0 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def road_z(x):
    """Exact walkable road height in Blender metres (+Z up) for any x in [38.8, 162.0]."""
    if x <= ROAD_KNOTS[0][0]:
        return BRIDGE_DECK_Z
    if x >= ROAD_KNOTS[-1][0]:
        return ROAD_KNOTS[-1][1]
    for i in range(1, len(ROAD_KNOTS)):
        x0, z0, m0 = ROAD_KNOTS[i - 1]
        x1, z1, m1 = ROAD_KNOTS[i]
        if x <= x1:
            dx = x1 - x0
            t = (x - x0) / dx
            t2 = t * t
            t3 = t2 * t
            h00 = 2 * t3 - 3 * t2 + 1
            h10 = t3 - 2 * t2 + t
            h01 = -2 * t3 + 3 * t2
            h11 = t3 - t2
            return h00 * z0 + h10 * (m0 * dx) + h01 * z1 + h11 * (m1 * dx)
    return ROAD_KNOTS[-1][1]


def road_slope(x):
    eps = 0.05
    return (road_z(x + eps) - road_z(x - eps)) / (2.0 * eps)


def near_lip_y(x):
    """Plan-view foreground bank lip depth (Blender Y < 0 = closer to camera!)."""
    base = -1.08
    adv = (
        -0.78 * exp(-((x - 70.2) / 3.2) ** 2)
        - 0.56 * exp(-((x - 78.0) / 2.5) ** 2)
        - 0.86 * exp(-((x - 90.2) / 3.3) ** 2)
        - 0.72 * exp(-((x - 101.0) / 3.3) ** 2)
        - 0.54 * exp(-((x - 117.5) / 2.7) ** 2)
        - 0.94 * exp(-((x - 128.6) / 4.4) ** 2)
        - 0.61 * exp(-((x - 139.2) / 2.4) ** 2)
        - 0.54 * exp(-((x - 151.3) / 2.8) ** 2)
    )
    rec = (
        0.52 * exp(-((x - 83.2) / 2.8) ** 2)
        + 0.46 * exp(-((x - 95.8) / 2.6) ** 2)
        + 0.48 * exp(-((x - 124.1) / 1.9) ** 2)
        + 0.42 * exp(-((x - 147.2) / 1.6) ** 2)
    )
    return clamp(base + adv + rec + 0.10 * sin(x * 0.43), -2.15, -0.48)


def back_foot_y(x):
    """Plan-view distance behind play plane (Blender +Y) where the inner woodland slope begins rising."""
    base = 3.1
    tight = -1.55 * exp(-((x - 77.6) / 4.0) ** 2) - 0.85 * exp(-((x - 68.5) / 3.5) ** 2)
    bowl = 3.60 * exp(-((x - 93.8) / 8.8) ** 2)
    saddle = -1.25 * exp(-((x - 110.5) / 4.5) ** 2)
    return clamp(base + tight + bowl + saddle + 0.22 * sin(x * 0.29), 1.45, 7.6)


def creek_channel_y(x):
    """Eastward continuation of the valley floor / creek ravine behind Whiteflower Slope."""
    t = clamp((x - 60.0) / 54.0)
    return 6.5 + 11.5 * t + 2.4 * sin(t * pi * 1.4)


def post_forest_height(x, y):
    """Exact copy of tools/post_forest.py height(x, y) for seamless west overlap at X=60..66m."""
    ax = 50.1 + 2.6 * sin(0.21 * y) - 0.21 * y
    wd = 10.6 - 6.9 * smoothstep(0.0, 17.0, y) + 0.75 * cos(0.72 * y)
    d = abs(x - ax) - wd
    step = smoothstep(-1.1, 1.3, d)
    high = smoothstep(-0.8, 9.0, d)
    ridge = 0.88 * sin(0.29 * x + 0.21 * y) + 0.69 * sin(0.67 * x - 0.31 * y) + 0.31 * sin(x * 0.8 + y * 1.14)
    base = 2.05 + ridge + 0.072 * y + 2.1 * exp(-((x - 21.0) / 6.0) ** 2) - 1.4 * exp(-((x - 28.0) / 4.0) ** 2 - ((y - 5.0) / 7.0) ** 2)
    return -4.8 * (1.0 - smoothstep(-1.0, 4.0, y)) - 3.75 + step * 1.57 + high * base + 0.14 * sin(x * 1.78 + y * 0.91) + 0.08 * sin(x * 4.3 - y * 2.1)


def valley_terrain_z(x, y):
    """Continuous 3D heightfield for Whiteflower Pass (x in [60.5, 162.0], y in [-4.8, +40.0]).
    Blends seamlessly into post_forest_height(x, y) at x=60.5..66.5 m AND caps the far ridge
    so misty morning sky and tall tree trunks always breathe above the whiteflower hillside!
    """
    rz = road_z(x)
    lip = near_lip_y(x)
    bf = back_foot_y(x)

    tread_mask = smoothstep(0.38, 1.35, abs(y - 0.15))
    micro = (
        0.15 * sin(x * 0.47 + y * 0.53)
        + 0.08 * cos(x * 0.93 - y * 0.71)
        + 0.04 * sin(x * 1.85 + y * 1.42)
    ) * tread_mask

    # Foreground side (y <= 0.15): road crown -> undercut lip -> deep slumped earth below screen
    if y <= 0.15:
        if y >= -0.35:
            t = smoothstep(0.15, -0.35, y)
            z = rz - 0.05 * t
        else:
            rim_t = clamp((-0.35 - y) / max(0.32, -0.35 - lip))
            if y >= lip:
                z = rz - 0.05 - 0.30 * (rim_t ** 1.8) + 0.06 * sin(x * 0.8 + y * 2.1) * rim_t
            else:
                over = lip - y
                # Deep solid earth skirt reaching at least 4.8 m below road_z so bottom edge NEVER floats!
                z = rz - 0.35 - 1.85 * (over ** 1.18) - 0.14 * sin(x * 1.1 + y * 2.7)
        # Under bridge east end (x < 63.4): slope abutment down toward creek instead of flat dirt cliff!
        if x < 64.2:
            abut = smoothstep(61.6, 64.2, x)
            z_abut = lerp(-3.1, rz - 0.15, smoothstep(61.5, 63.6, x))
            z = lerp(z_abut - 0.65 * max(0.0, -y), z, abut)
        return z + micro * 0.4

    # Back side (y > 0.15):
    # First compute Whiteflower Pass native back-slope height (capped gently so sky & canopy mist breathe!)
    shoulder_w = exp(-((x - 77.6) / 3.8) ** 2)
    hollow_w = exp(-((x - 68.5) / 4.8) ** 2)
    glade_w = smoothstep(80.2, 86.2, x) * (1.0 - 0.28 * smoothstep(106.0, 114.0, x))
    abut_flower_w = exp(-((x - 64.8) / 2.8) ** 2)

    # Gentle rolling flower amphitheater tiers behind path (rises +2.6..+4.2 m then crests softly!)
    d = y - 0.15
    verge = 0.06 * smoothstep(0.0, 1.1, d)
    # Bridge-east flower teaser knoll (x=63.2..66.8, y=1.2..5.5): rises gently +0.75 m so backlit white blooms catch the eye from bridge middle!
    tease_knoll = 0.72 * abut_flower_w * smoothstep(0.8, 3.0, y) * (1.0 - 0.45 * smoothstep(5.5, 11.0, y))
    # Stage 1 wet hollow: slopes down gently behind path toward creek valley before rising into distant bank
    hollow_dip = -1.65 * hollow_w * smoothstep(1.2, 4.8, y) * (1.0 - smoothstep(11.0, 21.0, y))
    # Stage 1 granite shoulder: rises sharply right behind path (+1.85 m rock wall)
    shoulder_rise = 1.85 * shoulder_w * smoothstep(0.5, 3.6, y) * (1.0 - 0.30 * smoothstep(7.5, 16.0, y))
    # Stage 2 whiteflower amphitheater: two readable rising sunlit terraces (+0.9 m at y=4 m, +2.6 m at y=11 m),
    # then cresting gently around y=16..24 m so upper trees & misty morning sky stay open!
    tier1 = 0.92 * smoothstep(1.2, 4.5, y) * glade_w
    tier2 = 1.75 * smoothstep(4.5, 12.5, y) * glade_w
    # Smoothly bounded upper woodland crest (asymptotes cleanly around +2.2 m above mid-slope, NEVER a vertical wall!)
    hill_d = max(0.0, y - bf)
    bounded_hill = 2.45 * smoothstep(0.0, 13.5, hill_d) + 0.55 * sin(x * 0.21 + y * 0.17) * smoothstep(1.5, 8.0, hill_d)
    # Soft roll-down on far back (y > 22 m) so distant woodland fades into mist naturally
    far_roll = -0.06 * max(0.0, y - 22.0)

    z_pass = rz + verge + tease_knoll + hollow_dip + shoulder_rise + tier1 + tier2 + bounded_hill + far_roll + micro

    # The meadow curves across a distant valley. The three oblique banks show
    # white flowers at different depths without stretching the walk surface.
    if x > 113.0:
        hollow = exp(-((x - 120.0 - y * 0.23) / 5.8) ** 2)
        field = exp(-((x - 126.8 + y * 0.16) / 10.3) ** 2)
        slot = exp(-((x - 138.5 - y * 0.20) / 5.6) ** 2)
        gully = smoothstep(141.5, 148.5, x)
        shoulder = 1.2 * exp(-((x - 141.4) / 2.5) ** 2)
        meadow = (
            1.60 * smoothstep(0.6, 5.5, d + 0.41 * sin(x * .57))
            + 2.68 * smoothstep(4.1, 11.2, d + 1.31 * sin(x * .31))
            + 2.13 * smoothstep(9.8, 17.8, d)
            - 0.14 * max(0.0, d - 19.0)
        )
        rolling = (
            0.19 * sin(x * 0.66 + y * 0.51)
            + 0.41 * cos(x * 0.38 - y * 0.63)
            + 0.31 * sin(x * 0.13 - y * 0.82)
        ) * smoothstep(0.5, 3.4, d)
        east = rz + verge + micro + rolling + (0.58 + 0.56 * field) * meadow
        east += (0.72 * hollow + shoulder) * smoothstep(0.8, 4.5, d)
        east -= (5.0 * slot + 2.95 * gully) * smoothstep(0.5, 8.0, d)
        east += 1.68 * gully * smoothstep(12.0, 21.0, d)
        z_pass = lerp(z_pass, east, smoothstep(113.0, 119.0, x))

    # Seamless blend into existing post_forest.py heightfield along X=60.5..68.0 (only behind road verge y > 1.8!)
    if x < 68.5 and y > 1.2:
        pf = post_forest_height(x, y)
        # Keep the abutment shoulder & teaser knoll solid near the road, blend smoothly into post_forest deeper & further west
        blend_x = smoothstep(61.5, 67.5, x)
        blend_y = smoothstep(1.4, 6.2, y)
        w_pf = (1.0 - blend_x) * blend_y
        z_pass = lerp(z_pass, pf, w_pf)

    # Under bridge east arch (x < 62.4, y < 2.2): stay below deck so arch stays clean
    if x < 62.4 and y < 2.2:
        z_pass = min(z_pass, BRIDGE_DECK_Z - 0.14)

    return z_pass


if __name__ == "__main__":
    print("const PASS_KNOTS := [")
    for x, z, m in ROAD_KNOTS:
        print(f"\tVector3({x * 100.0:.1f}, {-z * 100.0:.1f}, {-m:.4f}),")
    print("]")
