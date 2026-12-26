"""Bake projected gravel and optical transmission for the downstream painting."""
from pathlib import Path
from random import Random
from math import exp, sin
from PIL import Image, ImageDraw, ImageFilter
from dawn_fluvial import landscape, bed, survey, MEAN, step

def bake():
    rng=Random(813)
    image=Image.new('RGBA',(3200,589))
    paint=ImageDraw.Draw(image)
    def point(x,y):
        u,v,_=landscape(x,y)
        return u,v-179
    def cross(row,t):
        mid,l,r=row
        return mid+t*(l if t<0 else r)
    # Paint the bed through the water surface, with faster extinction at grazing angles.
    for i in range(900):
        y=104-i*.11
        a,b=survey(y),survey(y-.11)
        for j in range(-28,28):
            l,r=j/28,(j+1)/28
            x=cross(a,(l+r)*.5)
            depth=max(0,MEAN-bed(x,y))
            strength=(.13+.54*exp(-depth*1.78))*(1-step(52,99,y))
            light=int(28*sin(x*.79+y*.53)+13*sin(y*1.47-x)+rng.uniform(-8,8))
            base=(69,117,119) if depth>.68 else (139,150,119)
            color=tuple(c+light for c in base)+(int(255*strength),)
            paint.polygon([point(cross(row,t),z) for row,z,t in
                [(a,y,l),(a,y,r),(b,y-.11,r),(b,y-.11,l)]],color)
    for i in range(3900):
        y=rng.uniform(6,51)
        x=cross(survey(y),rng.choice((-1,1))*rng.uniform(.49,.994))
        u,v=map(int,point(x,y))
        if not (0<u<3200 and 0<v<589):continue
        alpha=image.getpixel((u,v))[3]
        if alpha<44:continue
        w=rng.uniform(2,15)*(1-landscape(x,y)[2])
        h=.26*w
        paint.ellipse((u-w,v-h,u+w,v+h),(62,79,75,alpha))
        paint.ellipse((u-w*.8,v-h,u+w*.64,v+h*.28),rng.choice([(183,165,122),(134,153,137),(106,129,122)])+(alpha,))
    art=Path(__file__).resolve().parents[1]/'godot_project/opening/art'
    image.convert('RGBa').filter(ImageFilter.GaussianBlur(.85)).convert('RGBA').save(art/'ford2_gravel.png')

if __name__=='__main__':
    bake()
