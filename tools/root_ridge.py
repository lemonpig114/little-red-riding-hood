"""Outcrops, windblown turf and the far tree line at Root Crown."""
from math import sin, cos, tau
from random import Random

from mathutils import Vector
import dawn_midground_forest as f
import whiteflower_pass as wf
import root_crown_profile as rc


def _stone_seam(parts, rng, left, right, z, rise, height, bulge, rake):
    """A weathered slab running into the face at all four edges."""
    acc = parts["Cliff"]
    u = rng.uniform
    core = f.hex_rgb(rng.choice(("675e56","656157","615e53","525552","696254")))
    green = f.hex_rgb(rng.choice(("78923d","5e7734","748638","8d9745")))
    xs = [0.,.07,.21,.42,.66,.83,.94,1.]
    # Cross section down through a grassy shelf and the cleft below it.
    section = [(0.,-.36,1.),(.072,.31,1.03),(.16,.92,.95),(.34,1.,.79),
               (.81,.68,.57),(.94,.48,.36),(1.,-.44,.29)]
    cols = []
    for i,t in enumerate(xs):
        x0 = left + (right-left)*t
        top = min(z+rise*t+u(-.12,.12),rc.summit_profile_z(x0)-.12)
        drop = height*(.83+.19*sin(t*3.9)+u(-.065,.065))
        edge = [-.42,.37,.87,1.,.94,.7,.29,-.44][i]
        patina = u(.85,1.07)
        column = []
        for j,(r, relief, shade) in enumerate(section):
            x = x0-rake*r+u(-.064,.064)
            h = min(top-r*drop+u(-.06,.06),rc.summit_profile_z(x)-.24)
            y = rc.mountain_surface_y_for_z(x,h)
            if x>257. and h>26.2:
                # This break turns into the depth axis. Wrap the lower lip
                # around the corner, bedding the back row in the upper turf.
                y = min(31.98, y + .82*min(1.,(h-26.2)*.63))
            # Leave a shallow recess for the living vine.
            scale = min(1.,.19+.57*abs(x-(217.79+.093*(h-22.))))
            y -= bulge*(min(relief,edge)*scale*.74+u(-.06,.06))
            tint = green if j<2 or (j==2 and rng.random()<.56) else core
            # Store the weathered upper edge in the unused opacity channel.
            moss = max(.05,1.-r*4.7) if left<240. else 1.
            color = tuple(shade*patina*c for c in tint)+(moss,)
            column.append((acc.add_vert((x,y,h)),color))
        cols.append(column)
    for i in range(1,len(cols)):
        for j in range(1,len(section)):
            quad = [cols[i-1][j],cols[i][j],cols[i][j-1],cols[i-1][j-1]]
            indices, colors = zip(*quad)
            a,b,c,d = (Vector(acc.verts[k]) for k in indices)
            normal = (c-a).cross(d-b).normalized()
            acc.add_face(list(indices),[(0.,0.)]*4,list(colors),[normal]*4)
    if bulge>.57:
        a = Vector(acc.verts[cols[rng.randrange(2,6)][1][0]])
        wf.add_fern_tuft(parts["Fern"],a-Vector((0,0,.07)),u(.32,.68),rng,lean_bias=-.22)


def _ivy(parts, rng, p, length, side):
    """Short trailing plants, rooted in pockets of turf. Smaller than the climbing vine."""
    u = rng.uniform
    count = max(4, int(length*6.))
    stem = []
    acc = parts["Hazel"]
    for i in range(count+1):
        t = i/count
        pos = p+Vector((side*(.13*sin(t*5.)+.29*t),-.19*t-.68*t**.55,-length*t))
        pos.y = min(pos.y,rc.mountain_surface_y_for_z(pos.x,pos.z)-.07)
        stem.append(pos)
        if not i:
            continue
        width = u(.14,.31)*(1.-.53*t)
        s = (-1. if i%2 else 1.)
        c = tuple(v*u(.82,1.12) for v in f.hex_rgb(rng.choice(("a5b63d","758930","829635","536c32"))))
        axis = Vector((width*s,0.,width*.23))
        down = Vector((width*s*.27,-.07,-width))
        a = pos - axis*.31 - down*.28
        ids = [acc.add_vert(v) for v in (a,a+axis,a+axis+down,a+down)]
        acc.add_face(ids,[(0.,0.),(1.,0.),(1.,1.),(0.,1.)],[c+(.61,)]*4,[(0.,-.91,.42)]*4)
    f.add_organic_tube(parts["Oak"],stem,[.022-.015*i/count for i in range(count+1)],
                       4,f.hex_rgb("6e6832"),.56,.85,rng)


def outcrops(parts):
    rng = Random(8012)
    u = rng.uniform
    # Follow long dipping beds across the entire hill. Ends overlap and
    # taper into the face at different heights on successive ledges.
    for bed in [
        (192.08,197.75,17.42,3.26,5.91,1.08,.98),
        (194.51,202.94,23.07,2.33,5.43,1.42,1.04),
        (194.81,198.22,25.62,.99,4.35,.87,.57),
        (197.64,203.37,26.43,.44,3.08,1.14,.87),
        (200.18,208.3,19.04,2.17,6.18,1.21,.76),
        (201.04,210.04,23.0,2.87,3.4,1.58,1.12),
        (203.21,211.74,13.21,3.58,5.35,.83,1.4),
        (203.02,210.46,15.47,2.55,4.21,.93,.83),
        (207.82,214.6,11.93,2.36,3.8,.82,.76),
        (207.46,216.86,17.63,3.71,5.8,.96,1.17),
        (206.83,212.49,20.96,2.26,3.97,.86,.92),
        (207.94,215.59,24.14,2.17,3.19,1.23,.86),
        (210.13,214.88,26.04,1.66,2.56,.71,.82),
        (211.4,219.64,12.43,3.73,5.55,1.41,1.38),
        (215.46,222.57,14.81,2.55,4.16,.83,.78),
        (213.52,221.42,16.78,2.09,4.97,1.12,1.37),
        (211.31,220.81,20.27,3.34,4.35,.76,1.24),
        (215.04,224.2,22.17,3.15,4.84,.92,.98),
        (212.15,218.08,23.98,1.51,3.38,1.27,.67),
        (212.77,220.93,25.31,2.22,3.12,.85,.74),
        (214.18,219.04,27.47,.53,2.29,.71,.42),
        (218.21,224.31,27.02,1.22,2.49,.82,.68),
        (219.26,229.27,14.31,4.29,5.52,1.57,1.52),
        (219.34,227.87,18.45,3.29,4.7,1.23,.99),
        (218.67,226.31,21.08,2.68,3.68,1.08,.93),
        (220.51,230.92,23.28,2.91,4.14,1.12,1.02),
        (222.19,226.01,25.26,1.32,2.47,.68,.52),
        (224.82,229.59,26.49,.87,2.36,.76,.95),
        (227.03,232.23,20.05,2.14,5.7,.95,.72),
        (229.03,235.36,23.88,2.52,3.65,.81,.58),
    ]:
        _stone_seam(parts,rng,*bed)
    # Isolated pockets along bedding planes, across the hill and away from
    # the climbing vine. A low tuft anchors each trailing stem to the rock.
    pockets = Random(8510)
    for x,z,width in [(196.8,24.6,.83),(200.3,18.27,1.73),(201.9,25.11,.95),
                      (204.9,14.42,.84),(206.3,20.84,1.45),(207.2,21.21,.59),
                      (210.24,24.66,1.19),(211.93,25.23,.61),(214.52,15.34,1.29),
                      (215.06,22.96,.91),(214.58,27.58,.65),(220.66,18.36,1.34),
                      (221.33,24.55,1.46),(222.6,25.02,.68),(224.12,14.99,1.18),
                      (226.05,19.41,.94),(230.49,24.23,1.55)]:
        for j in range(4):
            dx = pockets.uniform(-.73,.73)*width
            px,pz = x+dx,z+.29*dx+pockets.uniform(-.09,.08)
            py = rc.mountain_surface_y_for_z(px,pz)
            p = Vector((px,py-.29,pz-.15))
            k = width*pockets.uniform(.38,.69)
            f.add_storybook_shrub(parts["Hazel"],p,k,k*.83,k*.53,
                                  f.hex_rgb(pockets.choice(("5c792f","486637","829345"))),pockets,lobes=2)
            if j==1:
                _ivy(parts,pockets,p,pockets.uniform(.63,1.46),-1.)
    # Keep the second cleft independent of the western outcrops.
    layers = Random(58413)
    for bed in [
        (257.6,262.1,23.9,1.24,4.9,1.18,.73),
        (258.1,261.2,25.58,.85,2.91,1.51,.43),
        (259.62,263.81,25.67,1.54,3.63,1.42,.35),
        (258.14,260.91,26.51,.84,2.22,1.19,.61),
        (258.33,261.42,27.12,1.23,1.97,1.68,.34),
        (259.46,263.04,27.68,1.46,2.45,1.88,.58),
        (261.32,264.54,28.96,.31,2.88,1.14,.67),
        (258.06,260.28,28.47,1.12,2.14,.91,.34),
        (258.87,262.14,28.94,1.46,1.94,1.71,.37),
        (258.03,259.91,29.81,.68,1.38,1.03,.27),
        (260.46,263.74,29.78,1.25,1.89,1.55,.39),
        (259.71,261.28,30.45,.58,1.13,1.24,.28),
        (258.49,260.52,30.78,.24,1.23,.88,.47),
    ]:
        _stone_seam(parts,layers,*bed)
    for x,y,width in [(218.1,32.66,.57),(219.3,31.45,.68),(221.74,33.22,.88),(225.93,32.7,.63),(228.35,31.39,.81),(256.48,32.55,.41),
                      (258.7,32.54,.35),(261.14,32.59,1.07)]:
        for _ in range(10):
            a = x+layers.uniform(-width,width)
            b = y+layers.uniform(-.21,.44)
            p = Vector((a,b,rc.mountain_terrain_z(a,b)-.036))
            wf.add_anemone_stem(parts["Flower"],p,layers.uniform(.22,.53),layers.uniform(.98,1.37),
                                layers,hero=True)
    # Keep the grassy shoulders independent of the number of exposed beds.
    for cx,cy,radius,n in [(196.22,31.35,.64,7),(202.6,30.68,.83,7),(207.23,31.3,.96,9),
                           (211.72,30.32,1.31,11),(214.35,30.8,.82,7),(219.72,30.73,1.2,7),(222.26,31.21,.98,6),(223.54,31.37,.59,7),
                           (226.8,30.85,1.14,11),(229.45,30.47,1.02,8),(232.72,30.14,.87,6),
                           (238.6,29.48,.94,6),(247.1,29.83,1.71,7),(251.48,30.,1.23,5),
                           (260.17,31.89,1.48,9),(264.18,30.,.84,8),(270.9,29.8,1.2,7),
                           (275.,29.21,1.51,5)]:
        for i in range(n):
            x = cx+u(-radius,radius)
            y = cy+u(-.28,.32)
            a = Vector((x,y,rc.mountain_terrain_z(x,y)-.03))
            wf.add_fern_tuft(parts["Fern"],a,u(.32,.83),rng,lean_bias=-.34)
            if i%3==0:
                _ivy(parts,rng,a,u(.58,1.91),-1. if i%2 else 1.)


def treeline(bg):
    """Clumps of irregular, overlapping crowns along the wooded ridges."""
    acc = bg["Range"]
    rng = Random(5182)
    u = rng.uniform
    for band, count, phase in [(59.,105,.4),(55.,61,.4),(82.,98,2.9),(103.,43,5.7)]:
        for i in range(count):
            cx = 176.+i*127./count+u(-.64,.64)
            cy = band+2.1*sin(.108*cx+phase)+u(-1.25,.84)
            density = .74+.23*sin(.44*cx+phase)+.19*cos(.19*cx-.7*phase)
            scale = u(.76,1.03)*density*(.68 if band>70 else 1.)
            # Stay close to sampled terrain rows. A wide depth interval on a
            # distant col can put the analytic crest above its triangulation.
            for _ in range(rng.randint(4,8)):
                x = cx+u(-1.57,1.57)
                row = cy+u(-.82,.67)
                y = min(rc.RC_BG_DEPTHS, key=lambda v:abs(v-row))
                z = rc.mountain_terrain_z(x,y)-.11
                h = u(.42,.87)*scale
                w = u(.51,1.07)*(.72+.28*scale)
                gradient = (rc.mountain_terrain_z(x+.55,y)-rc.mountain_terrain_z(x-.55,y))/1.10
                gradient = max(-.84,min(.84,gradient))
                lean = u(-.33,.31)
                tint = u(.12,.67)
                base = acc.add_vert((x,y-.17,z-.69))
                edge = []
                for j in range(10):
                    a = -.45 + j*.445 + u(-.052,.052)
                    squash = u(.91,1.07)
                    rise = sin(a)*h*squash
                    dx = cos(a)*w*u(.97,1.03)+rise*lean
                    vertex = acc.add_vert((x+dx,y+u(-.08,.08),z+rise+dx*gradient*.82))
                    edge.append((vertex,(tint+.16*sin(a),.22,.15,1.)))
                for j in range(1,len(edge)):
                    a,b = edge[j-1],edge[j]
                    acc.add_face([base,a[0],b[0]],[(0.,0.)]*3,[(.07,.22,.15,1.),a[1],b[1]],
                                 [(0,-.88,.475)]*3)


def turf(bg):
    rng = Random(5288)
    u = rng.uniform
    acc = bg["Flower"]
    # Grass bends away from the hollow, leaving the soles and the vine visible.
    for k in range(1150):
        x = u(rc.RIDGE_START,279.2)
        if 256.7<x<258.6:
            continue
        y = u(30.55,31.55) if k%2 else u(32.7,36.2)
        height = u(.13,.43)*(.95+.44*sin(x*2.4+y))
        for i in range(6):
            px = x+u(-.19,.19)
            py = y+u(-.09,.09)
            z = rc.mountain_terrain_z(px,py)-.054
            lean = height*u(.06,.71)
            w = u(.012,.037)
            ids = [acc.add_vert((px-w,py,z)),acc.add_vert((px+w,py,z)),
                   acc.add_vert((px+lean,py,z+height*u(.57,1.14)))]
            low = (.073,.119,.057,0.)
            high = rng.choice([(.45,.61,.17,.85),(.66,.65,.24,.78),(.32,.51,.12,.66)])
            acc.add_face(ids,[(0.,0.)]*3,[low,low,high],[(0,-.38,.925)]*3)
    for x,y,count in [(198.31,34.1,25),(207.4,33.2,23),(211.9,35.4,16),
                      (215.36,33.1,21),(221.4,34.6,19),(227.,33.,14),(230.,35.,14),(236.,34.,36),(237.6,33.4,23),
                      (241.6,35.2,15),(245.,34.,12),(253.,33.,21),(261.5,34.,17),
                      (265.,32.9,16),(271.,33.8,42),(274.,34.,47),(277.,33.1,14)]:
        for _ in range(count):
            px = x+u(-1.7,1.7)
            py = y + u(-.52,.74) + .21*(px-x)
            p = Vector((px,py,rc.mountain_terrain_z(px,py)-.022))
            wf.add_anemone_stem(bg["Flower"], p, u(.28,.54), u(.94,1.35), rng, hero=True)
