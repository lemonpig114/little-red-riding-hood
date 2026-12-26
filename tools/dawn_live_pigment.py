"""Pack unlit Cycles pigment and short-range occlusion, never the old direct light."""
import numpy as np
from pathlib import Path
from PIL import Image, ImageFilter
root=Path(__file__).resolve().parents[1]
bake=root/'exports/dawn/ford_rework/bake'
out=root/'exports/dawn/live'
def read(key):
    data=np.load(bake/(key+'.npy'),mmap_mode='r')
    return data[150:1230,480:4320].astype('f')
size=(2560,720)
alpha=read('alpha')
base=np.clip(read('albedo')/np.maximum(.36,alpha[:,:,None]),0,1)
rgb=Image.fromarray((base**(1/2.2)*255).astype('uint8')).resize(size,Image.Resampling.BILINEAR)
ao=Image.fromarray((np.clip(read('occlusion'),0,1)*255).astype('uint8')).resize(size).filter(ImageFilter.GaussianBlur(1.04))
rgb.putalpha(ao)
out.mkdir(exist_ok=True,parents=True)
(out/'paint.bin').write_bytes(rgb.tobytes())
mask=np.isin(read('plate'),[1,2,3,6,9])
(out/'visible.bin').write_bytes(Image.fromarray(mask.astype('uint8')*255).resize(size,Image.Resampling.NEAREST).tobytes())

