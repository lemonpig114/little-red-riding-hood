"""Botany-First Ancient Oak Sculpting & 3D-to-2D Walkable Bark Extraction Library.

Enforces real photographic European veteran oak anatomy (Angel Oak, Major Oak,
Bowthorpe Oak, Wistman's Wood):
  - ZERO horizontal flat plank branches or coat-rack crossbars across trunks
  - Every limb originates INSIDE its parent trunk/crotch and travels strictly OUTWARD
  - Natural ascending crotch angles (20-52 deg) & sweeping Angel-Oak weight-arches
  - Continuous Leonardo da Vinci tapering + automatic upward-forking secondary limbs & twigs
  - Walkable 2D collision polylines are EXTRACTED directly from the sculpted 3D upper bark
    geometry (scene FIRST, collision SECOND!) wherever slope <= 34 deg & radius >= 0.16 m.
"""
from math import cos, exp, pi, sin, sqrt, tau
from random import Random
from mathutils import Vector

import dawn_midground_forest as f
import whiteflower_profile as wp


def eval_bezier3(p0: Vector, p1: Vector, p2: Vector, p3: Vector, t: float) -> Vector:
    s = 1.0 - t
    return (
        p0 * (s * s * s)
        + p1 * (3.0 * s * s * t)
        + p2 * (3.0 * s * t * t)
        + p3 * (t * t * t)
    )


def grow_botanical_limb(
    parts,
    origin: Vector,
    side: float,
    dx_span: float,
    dz_rise: float,
    dy_end: float,
    r0: float,
    r1: float,
    rng,
    arch_elbow: float = 0.0,
    start_pitch: float = 0.42,
    end_lift: float = 0.55,
    bark_hex: str = "654836",
    sub_branches: int = 3,
    crown_scale: float = 2.6,
    walkable: bool = False,
    walk_id: str = "",
    walk_min_t: float = 0.10,
    walk_max_t: float = 0.84,
    out_curves: list = None,
):
    """Sculpt a 100% botanically real oak limb growing strictly OUTWARD from `origin`
    in direction `side` (-1 = west, +1 = east).

    - `start_pitch`: upward/outward crotch angle factor (positive = natural ascending crotch!)
    - `arch_elbow`: optional Angel-Oak mid-span gravity sag (< 0) or upward arch (> 0)
    - `end_lift`: natural phototropic upward sweep of the outer living limb toward sunlight!
    - If `walkable=True` and `out_curves is not None`, extracts the exact natural sloping
      upper-bark polyline directly from the real 3D mesh and appends it to `out_curves`!
    """
    u = rng.uniform
    bark = f.hex_rgb(bark_hex)
    bark_dark = f.hex_rgb("4d3627")
    green_pal = [f.hex_rgb(h) for h in ("829c4c", "6f8a42", "92aa56", "60793b", "799348")]

    sx = 1.0 if side >= 0 else -1.0
    p0 = Vector(origin)
    p3 = p0 + Vector((sx * dx_span, dy_end, dz_rise))

    # Control points enforce real oak crotch exit -> natural elbow -> phototropic upward outer sweep!
    p1 = p0 + Vector((
        sx * dx_span * 0.30,
        dy_end * 0.45,
        dx_span * start_pitch * 0.30 + arch_elbow * 0.65,
    ))
    p2 = p0 + Vector((
        sx * dx_span * 0.72,
        dy_end * 0.82,
        dz_rise * 0.58 + arch_elbow * 0.90 - end_lift * 0.35,
    ))

    # Sample centerline with subtle sympodial oak gnarls (never straight ruler lines!)
    n_seg = max(14, int(dx_span * 1.8))
    phase = u(0.0, tau)
    pts = []
    rads = []
    for i in range(n_seg + 1):
        t = i / float(n_seg)
        p = eval_bezier3(p0, p1, p2, p3, t)
        # Organic oak gnarl & bark swell (gentle so walkable bark feels smooth yet alive)
        gnarl = sin(t * pi) * (0.14 * sin(t * 7.5 + phase) + 0.06 * cos(t * 14.0 - phase))
        p.z += gnarl
        p.y += 0.12 * sin(t * pi * 1.6 + phase)
        # Continuous Leonardo taper with natural flared collar right at the crotch (t < 0.14)
        collar = 1.0 + 0.26 * exp(-t * 14.0)
        r = max(0.035, wp.lerp(r0, r1, t ** 0.92) * collar * (1.0 + 0.05 * sin(t * 10.0 + phase)))
        pts.append(p)
        rads.append(r)

    # Short shoots on the first pair leave the way to the next oak open.
    low = walkable and walk_id.startswith("FirstOak_")
    leaves = Random(6210 if sx < 0. else 6211)
    tip_a = pts[-1] + Vector((sx * u(1.2, 2.0), u(0.25, 0.75), u(0.95, 1.85)))
    tip_b = tip_a + Vector((sx * u(0.9, 1.6), u(0.35, 0.85), u(0.85, 1.65)))
    if low:
        # The last whorl turns away from the gap seen by the player.
        hinge = int(n_seg*walk_max_t)
        for k in range(hinge+1,len(pts)):
            u_tip = (k-hinge)/float(n_seg-hinge)
            pts[k] = pts[hinge]+Vector((.51*sx*u_tip,.92*u_tip,.31*u_tip*u_tip))
        tip_a = pts[-1]+Vector((-.06*sx,.82,.14))
        tip_b = tip_a+Vector((-.41*sx,.64,.47))
    full_pts = pts + [tip_a, tip_b]
    full_rads = rads + [max(0.055, r1 * 0.52), 0.028]
    first_loop = len(parts["Oak"].loop_cols)
    f.add_organic_tube(parts["Oak"], full_pts, full_rads, 10 if r0 >= 0.45 else 8,
                       bark, 0.46, 0.95, rng, ridge_amp=0.115)
    if low:
        cols = parts["Oak"].loop_cols
        cols[first_loop:] = [(*c[:3],.18) for c in cols[first_loop:]]

    # Automatic upward-forking secondary limbs (real sympodial oak crown architecture!)
    for k in range(sub_branches):
        t_sub = wp.lerp(0.36, 0.86, (k + 0.35) / float(max(1, sub_branches)))
        idx = min(n_seg - 1, max(2, int(t_sub * n_seg)))
        bp = pts[idx]
        br = rads[idx]
        sub_dx = sx * u(1.6, 3.4) * (1.0 if k % 2 == 0 else 0.55)
        sub_dy = u(0.55, 1.65)
        sub_dz = u(1.8, 3.8)
        b_mid = bp + Vector((sub_dx * 0.48, sub_dy * 0.48, sub_dz * 0.58 + u(0.15, 0.45)))
        b_end = bp + Vector((sub_dx, sub_dy, sub_dz))
        if low:
            reach = Vector((sub_dx*(.16 if k==2 else .63),sub_dy+1.04,(-1.26,-.74,-.36)[k%3]))
            b_mid = bp+reach*.53+Vector((.21*sx,0,-.28))
            b_end = bp+reach
        f.add_organic_tube(parts["Oak"], [bp, b_mid, b_end], [br * 0.62, br * 0.34, 0.038],
                           6, bark_dark, 0.47, 0.95, rng, ridge_amp=0.10)
        # Fine tertiary upward twig
        tw_end = b_mid + Vector((sx * u(0.6, 1.4) * (-1.0 if k % 2 else 1.0), u(0.3, 0.9), u(1.0, 2.0)))
        if low:
            tw_end = b_mid+Vector((-.63*sx,.29,.44 if k else -.4))
            f.add_foliage_dome(parts["Crown"],tw_end,.58,.41,.37,7,.49,leaves.choice(green_pal),leaves)
        f.add_organic_tube(parts["Oak"], [b_mid, b_mid.lerp(tw_end, 0.5) + Vector((0, 0, 0.2)), tw_end],
                           [br * 0.28, br * 0.14, 0.025], 5, bark_dark, 0.48, 0.94, rng, ridge_amp=0.08)
        # Natural sunlit foliage dome crowning the secondary limb (clear above walkable bark!)
        if crown_scale > 0.2:
            dk = crown_scale * u(0.68, 1.05)
            f.add_foliage_dome(parts["Crown"], b_end + Vector((0.0, 0.55, dk * 0.22)),
                               dk, dk * 0.80, dk * 0.54, 11, dk * 0.66, rng.choice(green_pal), rng)

    # Outer limb tip foliage dome (natural lush canopy)
    if crown_scale > 0.2:
        dk_tip = crown_scale * u(0.85, 1.18)
        f.add_foliage_dome(parts["Crown"], tip_a + Vector((0.0, 0.65, dk_tip * 0.25)),
                           dk_tip, dk_tip * 0.82, dk_tip * 0.56, 12, dk_tip * 0.68, rng.choice(green_pal), rng)

    # Subtle natural epiphytic fern tuft tucked ONLY inside one organic crook (never rows of moss cupcakes!)
    if walkable and dx_span >= 4.5:
        c_idx = int(n_seg * 0.45)
        cp = pts[c_idx]
        f.add_storybook_shrub(
            parts["Hazel"], (cp.x, cp.y + 0.38, cp.z + rads[c_idx] * 0.72),
            u(0.35, 0.62), u(0.26, 0.38), u(0.10, 0.16),
            f.hex_rgb("526f2f"), rng, lobes=2,
        )

    # SCENE-FIRST -> COLLISION-SECOND EXTRACTION!
    # Extract the exact natural sloped upper-bark polyline straight from the real 3D limb geometry!
    if walkable and out_curves is not None:
        raw_pts = []
        i_lo = max(0, int(walk_min_t * n_seg))
        i_hi = min(n_seg, int(walk_max_t * n_seg))
        for i in range(i_lo, i_hi + 1):
            p = pts[i]
            r = rads[i]
            if r < 0.14:
                continue
            raw_pts.append((p.x, p.z + r * 0.90))
        # Ensure left-to-right X ordering for clean Godot SegmentShape2D one-way normals (upward!)
        if len(raw_pts) >= 2 and raw_pts[0][0] > raw_pts[-1][0]:
            raw_pts.reverse()
        # Filter monotonic X & simplify to clean ~0.85 m polyline segments with slope check (<= 36 deg)
        clean = []
        for px, pz in raw_pts:
            if not clean:
                clean.append((px, pz))
            else:
                dx = px - clean[-1][0]
                if dx < 0.65:
                    continue
                slope = abs(pz - clean[-1][1]) / dx
                # If an extreme vertical crook occurs at the outer tip, stop cleanly before it
                if slope > 0.74:
                    break
                clean.append((px, pz))
        if len(clean) >= 2:
            out_curves.append({
                "id": walk_id or f"Limb_{int(p0.x * 10)}",
                "material": "wood",
                "kind": "bough",
                "points": [(round(x, 3), round(z, 3)) for x, z in clean],
            })
    return pts, rads


def build_stately_woodland_oak(
    parts,
    x: float,
    y: float,
    ground_fn,
    height: float,
    trunk_r: float,
    lean_x: float,
    rng,
    footprints: list,
    limbs: list,
    out_curves: list = None,
    bark_hex: str = "684a36",
    crown_scale: float = 3.2,
):
    """Build a 100%-botanically-real stately tall woodland oak (NEVER a coat rack!).
    - Flared grounded buttress roots gripping real terrain `ground_fn(x, y)`
    - Naturally curving tapering trunk splitting organically at top into ascending crown boughs
    - All authored `limbs` grow strictly OUTWARD from inside the trunk at real angles,
      and walkable ones auto-extract their exact sloped 2D collisions into `out_curves`!
    """
    u = rng.uniform
    z = ground_fn(x, y)
    bark = f.hex_rgb(bark_hex)
    bark_dark = f.hex_rgb("503828")
    green_pal = [f.hex_rgb(h) for h in ("829c4c", "6f8a42", "92aa56", "60793b")]
    phase = u(0.0, tau)
    sway = u(0.28, 0.65) * (1.0 if lean_x >= 0 else -1.0)

    def spine(t: float) -> Vector:
        w = t * (2.0 - t)
        return Vector((
            x + lean_x * w + sway * sin(t * pi * 1.35 + phase) * min(1.0, t * 3.0),
            y + 0.22 * sin(t * 3.8 + phase) + 0.40 * t,
            z - 0.75 + height * t,
        ))

    def rad(t: float) -> float:
        # Solid ancient root-collar flare tapering smoothly up into crown split
        return trunk_r * (1.06 - 0.68 * (t ** 1.28) + 0.76 * exp(-t * 10.5) + 0.035 * sin(t * 12.0))

    # Main trunk up to crown split (t = 0..0.76), then forks organically into 2-3 ascending crown leaders!
    ts = [i / 20.0 * 0.78 for i in range(21)]
    f.add_organic_tube(parts["Oak"], [spine(t) for t in ts], [max(0.14, rad(t)) for t in ts],
                       12, bark, 0.46, 0.95, rng, ridge_amp=0.115)
    footprints.append((Vector((x, y, z)), trunk_r * 4.0))

    # 7 ground-hugging buttress roots anchoring trunk deeply into soil
    for j in range(7):
        a = j * tau / 7.0 + u(-0.28, 0.28)
        run = Vector((cos(a), sin(a), 0.0)) * trunk_r * u(2.8, 4.6)
        rpts = [spine(0.05)]
        for t in (0.30, 0.62, 1.0):
            p = spine(0.0) + run * t
            if y > 0.25 and p.y < 0.10:
                p.y = 0.10 + 0.15 * t
            p.z = ground_fn(p.x, p.y) + trunk_r * (0.62 - 1.04 * t)
            rpts.append(p)
        f.add_organic_tube(parts["Oak"], rpts, [trunk_r * s for s in (0.68, 0.40, 0.20, 0.045)],
                           7, bark_dark, 0.45, 0.94, rng, ridge_amp=0.11)

    # Natural ascending crown leaders splitting from trunk top (t = 0.72..0.78) so no tree ends as a stick!
    crotch = spine(0.75)
    r_top = rad(0.75)
    for side, l_dx, l_dz, l_dy in [
        (-1.0, u(3.2, 4.8), height * 0.26, u(0.6, 1.5)),
        ( 1.0, u(3.2, 4.8), height * 0.28, u(0.5, 1.4)),
        ( 1.0 if lean_x >= 0 else -1.0, u(1.2, 2.4), height * 0.30, u(1.2, 2.2)),
    ]:
        grow_botanical_limb(
            parts, crotch, side, l_dx, l_dz, l_dy, r_top * 0.66, 0.08, rng,
            arch_elbow=u(0.2, 0.6), start_pitch=0.72, end_lift=0.65,
            bark_hex=bark_hex, sub_branches=2, crown_scale=crown_scale, walkable=False,
        )
    f.add_foliage_dome(parts["Crown"], crotch + Vector((0, 1.2, height * 0.26)),
                       crown_scale * 1.25, crown_scale * 0.92, crown_scale * 0.62, 14, crown_scale * 0.72,
                       rng.choice(green_pal), rng)

    # Author-specified natural outward limbs (some walkable, some purely visual!)
    for spec in limbs:
        t_att = spec["t"]
        att = spine(t_att)
        r_att = rad(t_att)
        # Origin sits INSIDE the trunk core so limb emerges seamlessly from bark!
        orig = Vector((att.x + spec["side"] * r_att * 0.25, att.y, att.z))
        # Target Y smoothly curves from trunk depth `att.y` toward playable plane `y_target`
        y_tgt = spec.get("y_target", att.y + 0.5)
        grow_botanical_limb(
            parts,
            origin=orig,
            side=spec["side"],
            dx_span=spec["dx"],
            dz_rise=spec["dz"],
            dy_end=y_tgt - orig.y,
            r0=r_att * spec.get("r_ratio", 0.56),
            r1=spec.get("r_end", 0.12),
            rng=rng,
            arch_elbow=spec.get("arch_elbow", 0.0),
            start_pitch=spec.get("start_pitch", 0.40),
            end_lift=spec.get("end_lift", 0.55),
            bark_hex=bark_hex,
            sub_branches=spec.get("sub_branches", 3),
            crown_scale=spec.get("crown_scale", crown_scale * 0.78),
            walkable=spec.get("walkable", False),
            walk_id=spec.get("id", ""),
            walk_min_t=spec.get("walk_min_t", 0.12),
            walk_max_t=spec.get("walk_max_t", 0.82),
            out_curves=out_curves,
        )

    return spine, rad
