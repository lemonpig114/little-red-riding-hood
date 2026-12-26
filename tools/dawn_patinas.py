"""Tileable dry-brush pigments for the upper ford. Pure Pillow / NumPy."""
from pathlib import Path
from math import pi
import random
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
PAINT = ROOT / 'art/dawn_crossing'
PROOF = ROOT / 'exports/dawn/upper_ford'
ART = ROOT / 'godot_project/opening/art'


def field(rng, size, x, y):
    w,h=size
    a=rng.standard_normal((max(2,h//y),max(2,w//x)),dtype=np.float32)
    return np.asarray(Image.fromarray(a).resize(size,Image.Resampling.BICUBIC))


def paints():
    PAINT.mkdir(parents=True,exist_ok=True)
    size=768
    # One projected brush direction for masonry courses, two UV axes for oak.
    brushes={
      'limestone':[(350,16,99,7,35),(1800,5,36,3,17),(1900,2,14,2,5)],
      'umber':[(420,11,82,4,19),(2350,4,30,2,7),(3900,2,8,1,4)],
      'oak':[(120,64,220,5,35),(1400,19,132,1,5),(850,5,51,1,3)],
      'heath':[(390,16,52,8,29),(1150,8,23,5,14),(2300,2,10,2,8)]}
    for j,(name,layers) in enumerate(brushes.items()):
        R=random.Random(572+j)
        u=R.uniform
        plate=Image.new('RGBA',(size,size),(152,147,144,255))
        for i,(n,lo,hi,low,high) in enumerate(layers):
            layer=Image.new('RGBA',plate.size)
            d=ImageDraw.Draw(layer)
            for _ in range(n):
                x,y=u(0,size),u(0,size)
                w,h=u(lo,hi),u(low,high)
                slope=u(-.08,.08) if name=='oak' else u(-.26,.13)
                tint=R.choice([(107,97,106),(160,139,116),(94,100,111),(201,189,158),(185,183,170)])
                ink=tint+(int(u(35,105)),)
                tail=u(.55,1.4)
                outline=[(0,.42),(.08,0),(.39,.14),(.67,.05),(.96,.27),(1,.67),(.75,.81),
                         (.71,.65),(.27,tail),(.13,.77),(.07,.87)]
                poly=[(x+a*w,y+b*h+w*a*slope+u(-.65,.65)) for a,b in outline]
                for dx in (0,-size):
                    for dy in (-size,0,size):
                        if min(y,y+slope*w)+dy>size or max(y,y+slope*w)+dy+h*1.5<0:continue
                        d.polygon([(X+dx,Y+dy) for X,Y in poly],fill=ink)
                if i<2 and R.random()<.26:
                    a=u(.2,.7)
                    d.line((x+a*w,y+a*w*slope,x+w*(a+.18),y+(a+.18)*w*slope),fill=tint+(126,),width=1)
            plate=Image.alpha_composite(plate,layer)
        rng=np.random.default_rng(729+j)
        raw=np.array(plate.convert('RGB'),np.float32)
        # Warp by a continuous periodic hand motion rather than embossing the paper.
        yy,xx=np.indices((size,size),dtype=np.float32)
        X=(xx+1.3*np.sin(2*pi*yy/32)+1.1*np.sin(2*pi*xx/64)).astype(int)%size
        Y=(yy+2.7*np.sin(2*pi*xx/192)+1.1*np.sin(2*pi*yy/48)+.7*np.cos(2*pi*xx/24)).astype(int)%size
        paper=rng.normal(0,2.7,xx.shape)
        raw=raw[Y,X]+paper[:,:,None]
        Image.fromarray(raw.clip(0,255).astype('uint8')).save(PAINT/(name+'.png'))


if __name__=='__main__':paints()
