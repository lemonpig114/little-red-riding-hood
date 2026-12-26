"""Bake numeric shading fields for the cutout rig. Source art and FBX are read only.
Run from repo root: blender -b --factory-startup -P tools/hood_relief.py
then py tools/hood_relief.py and Godot --headless --path godot_project -s ../tools/pack_hood_relief.gd.
"""
from pathlib import Path
import json
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "exports/relief"
OUT.mkdir(exist_ok=True, parents=True)
ART = ROOT / "godot_project/assets/character/red_riding_hood"


def measure():
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(ROOT / "小红帽素材/hunyun试做.fbx"))
    mesh = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    v = np.array([mesh.matrix_world @ p.co for p in mesh.data.vertices])
    v = (v - v.min(0)) / np.ptp(v[:, 2])
    # Trim loose hair and outlying cape tips. Only fit coarse cross-sections:
    # a direct UV transfer from this frontal, untextured model would move the eyes.
    rows = []
    for z in np.arange(.025,1.,.05):
        pts = v[np.abs(v[:, 2]-z)<.025,:2]
        x,y = np.ptp(np.percentile(pts,[2,98],axis=0),axis=0)
        rows.append([z,x,y])
    np.save(OUT/'profile.npy',rows)


def blur(a,s):
    # Separable Gaussian in frequency space, padded to avoid wrap at the crop.
    for axis in (0,1):
        pad = int(3*s)+1
        b = np.pad(a.swapaxes(0,axis),((pad,pad),(0,0)))
        k = np.exp(-2*(np.pi*s*np.fft.rfftfreq(len(b)))**2)
        a = np.fft.irfft(np.fft.rfft(b,axis=0)*k[:,None],n=len(b),axis=0)[pad:-pad].swapaxes(0,axis)
    return a


def field(item,profile):
    from PIL import Image
    name = item['name']
    ox,oy,w,h = item['rect']
    rgba = np.asarray(Image.open(ART/item['file']).convert('RGBA'),float)/255.
    alpha = rgba[:,:,3]
    y,x = np.indices((h,w),dtype=float)
    X,Y = x+ox,y+oy
    # Broad surfaces from the silhouettes, medium-scale creases from pigment.
    # Normalized convolution prevents dark halos at transparent texels.
    lum = rgba[:,:,:3] @ [.30,.59,.11]
    def local(r):
        return blur(lum*alpha,r)/np.maximum(.0001,blur(alpha,r))
    def spot(cx,cy,rx,ry):
        return np.exp(-((X-cx)/rx)**2-((Y-cy)/ry)**2)
    hair = '发' in name or name=='刘海'
    face = name=='头' or '眼' in name
    r = min(33.,w*.16,h*.16)
    height = blur(alpha,r)*r*.88 + blur(alpha,6.)*3.2
    occlusion = np.ones_like(x)
    z,span,depth = profile.T
    aspect = np.clip(depth/span,.48,1.15)
    curvature = np.interp(1-Y/1254,z,aspect)
    if face:
        # The blink overlays sample exactly the same face field (cropped below).
        # The painted profile already defines the nose. Keep only a soft plane.
        height = 48*spot(686,200,88,101)+1.2*spot(723,234,15,17)+6*spot(686,232,29,22)
        height -= 3*spot(681,208,21,10)+2*spot(732,213,17,12)
        occlusion = np.clip((Y-149)/52,.25,1.)*(1-.45*spot(663,299,55,23))
    elif name in ('兜帽','后兜帽'):
        height = height*.6+curvature*69*spot(620,149,147,142)
    elif name.startswith('裙子') or name=='裙底':
        radius = np.clip(107+.42*(Y-490),110,290)
        dx = (X-654+.11*(Y-680))/radius
        height = .34*height+radius*curvature*.85*(np.sqrt(np.maximum(.08,1-.82*dx**2))-.83)
        if name=='裙底':occlusion *= .28
    elif '披风' in name:
        height += 25*spot(627,364,110,84)
        if name=='后披风':occlusion *= .66
    elif hair:
        height = .5*height+8*blur(alpha,9.)+4*blur(alpha,3.)
    elif name=='正面':
        height += 57*spot(628,182,140,155)+95*spot(628,800,323,413)
    if not face:
        # Band-limit folds: do not turn ink contours and watercolor grain into bumps.
        small = local(3.2 if hair else 5.2)
        broad = local(16.)
        height += np.tanh((small-broad)*6.)*(2.7 if hair else 5.7)
    dy,dx = np.gradient(height)
    scale = np.sqrt(1+dx*dx+dy*dy)
    nx,ny = -dx/scale,-dy/scale
    # Fit only the broad directional component of baked light, never erase ink.
    valid = (alpha>.85)&(lum>.16)&(lum<.94)
    corr = np.zeros_like(x)
    if not face and valid.sum()>100:
        n = np.stack((nx[valid],ny[valid]),1)
        l = broad[valid]
        n -= n.mean(axis=0)
        a,b = np.linalg.solve(n.T@n+np.eye(2)*len(n)*.045,n.T@(l-l.mean()))
        corr = np.clip((a*nx+b*ny)*.55,-.05,.05)
    return np.stack((.5+.5*nx,.5+.5*ny,.5+corr*8,occlusion),2)


def bake():
    profile = np.load(OUT/'profile.npy')
    rows = json.loads((ART/'layers_meta.json').read_text(encoding='utf8'))['layers']
    head = next(i for i in rows if i['name']=='头')
    face = field(head,profile)
    for item in rows:
        name = item['name']
        x,y,w,h = item['rect']
        if '眼' in name or name=='头':
            x -= head['rect'][0]
            y -= head['rect'][1]
            data = face[y:y+h,x:x+w]
        else:
            data = field(item,profile)
        assert data.shape==(h,w,4) and np.isfinite(data).all()
        np.rint(np.clip(data,0,1)*255).astype('uint8').tofile(OUT/(name+'.rgba'))
    print('Baked',len(rows),'surface fields')


if __name__=='__main__':
    import sys
    if 'bpy' in sys.modules: measure()
    else: bake()
