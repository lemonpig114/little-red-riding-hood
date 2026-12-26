"""Bake occlusion strokes offline, keeping the original transparent sprites.

From repo root, PowerShell:
  New-Item -Force -ItemType Directory exports/stitch_structure
  gcc -O3 -shared tools/stitch_depth.c -o exports/stitch_structure/depth.dll
  foreach ($s in 'frames','reactions') {
    & D:/Install/blender/blender.exe -b art/enemies/stitch/Stitch_rig.blend --python-exit-code 17 -P "tools/stitch_$s.py" -- --structure
  }
  py tools/stitch_ink.py                     # preview under exports
  py tools/stitch_ink.py --deploy            # verify before replacing frames
Reruns read unlined originals. For newly rendered poses, update the clean
sources and regenerate their structure buffers before re-baking.
"""
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import argparse, shutil
import numpy as np
from PIL import Image,ImageFilter

root=Path(__file__).resolve().parents[1]
maps=root/'exports/stitch_structure'
out=maps/'ink'
live=root/'godot_project/valley/stitch'
clean=root/'art/enemies/stitch/unlined'

def ramp(a,b,x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)

def bake(name):
    src=clean/name if (clean/name).exists() else live/name
    rgba=np.array(Image.open(src).convert('RGBA'))
    assert rgba.shape==(352,448,4)
    a=np.load(maps/(src.stem+'.npz'))['data']
    ys,xs=np.nonzero(a[:,:,1])
    left,top=max(0,xs.min()-7),max(0,ys.min()-7)
    zone=np.s_[top:ys.max()+8,left:xs.max()+8]
    z,part,x,h,normal=a[zone][:,:,:5].astype('f').transpose(2,0,1)
    # Bind-space guides survive turns and changes of camera-facing side.
    thigh=(part==6)|(part==7)
    paw=(part==8)|(part==9)
    ear=(part==4)|(part==5)
    pressure=np.zeros_like(x)
    near=np.zeros_like(x)
    for shift in [(1,0),(-1,0),(0,1),(0,-1)]:
        other=np.roll(part,shift,(0,1))
        depth=z-np.roll(z,shift,(0,1))
        boundary=(part!=other)&(part>0)&(other>0)
        near=np.maximum(near,(other==0).astype('f'))
        # Follow the knee into the belly, lifting the pen over the rump.
        leg=ramp(.56,.21,x)*ramp(.10,.36,h)
        arm=ramp(.80,.49,h)*ramp(-.06,-.25,x)
        tip=np.where(thigh,leg,np.where(paw,arm,0.))
        tip=np.where(ear,.67*ramp(.0,.12,h),tip)
        tip=np.where(part==3,.70,tip)
        tip=np.where(part==2,.8*ramp(1.55,1.22,h),tip)
        # At deep overlaps ink the visible side even when a foot crosses
        # its own hock. Suppress grazing contacts and back-facing strokes.
        turn=ramp(.88,.24,normal)
        strength=np.maximum(tip*(.87+.13*turn),.75*ramp(.065,.31,depth))
        # Let the jaw disappear before the eye during a front-facing turn.
        strength=np.where(part==2,strength*ramp(1.31,1.07,h)*.87,strength)
        strength=np.where(paw & (other==1),strength*ramp(.79,.49,h),strength)
        pressure=np.maximum(pressure,boundary*strength*ramp(-.035,.005,depth))
    # A short tapered cartilage stroke on the sculpted shell itself.
    cartilage=ear*ramp(.10,.33,h)*ramp(.87,.53,h)
    cartilage*=ramp(.125,.024,abs(x+.41+.31*h))*.66
    # Supersampled pen width + a softer pool of brown at the crease.
    line=Image.fromarray((pressure*255).astype('uint8')).filter(ImageFilter.MaxFilter(3))
    pool=np.asarray(line.filter(ImageFilter.GaussianBlur(2.35)))/255.
    stroke=np.maximum(np.asarray(line.filter(ImageFilter.GaussianBlur(.82)))/255.,cartilage)
    fade=np.asarray(Image.fromarray((near*255).astype('uint8')).filter(ImageFilter.MaxFilter(5)))
    mask=np.zeros(a.shape[:2],np.uint8)
    mask[zone]=(np.clip(.59*stroke+.28*pool,0,.79)*(255-fade)).astype('uint8')
    opacity=np.asarray(Image.fromarray(mask).resize((448,352),Image.Resampling.LANCZOS))/255.
    opacity*=ramp(100,230,rgba[:,:,3].astype('f'))
    rgb=rgba[:,:,:3].astype('f')
    ink=np.minimum(rgb*.67,[63,32,35])
    rgba[:,:,:3]=np.rint(rgb+(ink-rgb)*opacity[:,:,None]).astype('uint8')
    Image.fromarray(rgba).save(out/name)
    result=np.array(Image.open(out/name))
    assert np.array_equal(result[:,:,3],np.asarray(Image.open(src).convert('RGBA'))[:,:,3])
    assert opacity.max()>.15,name
    return int((opacity>.15).sum())

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--deploy',action='store_true')
    parser.add_argument('names',nargs='*')
    args=parser.parse_args()
    names=args.names or sorted(p.name for p in live.glob('*.png'))
    out.mkdir(exist_ok=True,parents=True)
    with ProcessPoolExecutor(max_workers=4) as pool:
        sizes=list(pool.map(bake,names))
    print(len(names),'alpha verified, ink pixels',min(sizes),max(sizes))
    if args.deploy:
        assert not args.names and len(names)==165
        clean.mkdir(exist_ok=True,parents=True)
        for name in names:
            if not (clean/name).exists():shutil.copy2(live/name,clean/name)
        for name in names:
            if (live/name).read_bytes()!=(out/name).read_bytes():
                shutil.copyfile(out/name,live/name)
