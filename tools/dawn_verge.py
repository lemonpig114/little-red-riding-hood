"""Small, embedded verge strokes below the animated grass.

This pass is deliberately flatter, lower and less saturated than the foliage
mesh. Its root color is picked from the already-painted shoulder. Dark gaps and
the sandy wheel track stay undisturbed.
"""
from math import cos, floor, ceil, sin
import random

def rooted_grass(canvas, draw, x, y, h, spread, rng, tone, n):
    if not (0 <= int(x) < canvas.width and 0 <= int(y) < canvas.height):
        return
    anchor=canvas.getpixel((int(x),int(y)))
    ground=anchor[:3] if anchor[3] else (84,102,54)
    def color(t):
        return tuple(round(a+(b-a)*t) for a,b in zip(ground,tone))
    draw.ellipse((x-spread*.56,y-1,x+spread*.56,y+2.7),color(.29))
    family=rng.randrange(3)
    for _ in range(n):
        u=rng.uniform(-1,1)
        rx=x+spread*u*.57
        ry=y+rng.uniform(-2.8,3.9)+abs(u)*2.5
        v=h*rng.uniform(.31,1.12)*(1-.24*abs(u))
        lean=u*rng.uniform(.65,1.51)*v
        width=rng.uniform(.7,1.65)
        if family==0:lean*=.52;width*=.74
        if family==2:lean*=1.53;v*=.66;width*=1.29
        mid=(rx+lean*.31,ry-v*.59)
        tip=(rx+lean,ry-v*.87)
        ink=color(rng.uniform(.39,.69))
        draw.polygon([(rx-width*.4,ry),(rx+width*.7,ry+1.4),
                      (mid[0]+width,mid[1]),tip,
                      (mid[0]-width*.64,mid[1]+.6)],ink)

def shoulder(canvas, draw, line, origin):
    # Sample in world space, with the same distribution across the two
    # adjoining fork textures rather than a restarted random UV pattern.
    for fore in (False,True):
        step=52 if fore else 60
        for i in range(floor((origin-55)/step),ceil((origin+canvas.width+55)/step)):
            rng=random.Random(3071+6271*i+30203*fore)
            at=(i+rng.uniform(.06,.94))*step
            if rng.random()>.74+.15*sin(at*.018):continue
            bend=5*sin(at*.027)+4*cos(at*.013)
            dy=rng.uniform(44,75) if fore else rng.uniform(-85,-55)
            tone=rng.choice([(117,123,62),(136,139,70),(102,119,63),(128,128,55)])
            for _ in range(rng.randint(2,5)):
                x=at+rng.uniform(-26,26)-origin
                depth=dy+bend+rng.uniform(-11,11)
                height, spread, blades = rng.uniform(6.8,17), rng.uniform(5,15), rng.randint(2,6)
                detail=random.Random(rng.getrandbits(32))
                if 0<=x<canvas.width:
                    if fore:depth=max(39,depth)
                    else:depth=max(-86,min(-43,depth))
                    rooted_grass(canvas,draw,x,line[int(x)]+depth,height,spread,detail,tone,blades)

