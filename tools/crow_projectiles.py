"""Generate the valley's standalone split raven vane and blued spine at 3x."""
from pathlib import Path
import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[1] / 'godot_project/valley/crow_fx'
OUT.mkdir(exist_ok=True)
rng = np.random.default_rng(571)


def sat(x):
    return np.clip(x, 0, 1)


def mix(a, b, factor):
    k = sat(factor)[..., None]
    return np.asarray(a) * (1 - k) + np.asarray(b) * k


def save(name, rgb, alpha):
    pixels = np.dstack([np.clip(rgb, 0, 255), sat(alpha) * 255])
    Image.fromarray(pixels.astype('uint8')).save(OUT / (name + '.png'))


def feather():
    y, x = np.mgrid[-90:90, 0:408] / 3.
    u = sat((x - 3) / 130)
    center = 9 - 17 * u - 7 * np.sin(np.pi * u)
    v = y - center
    upper = v < 0
    # Asymmetric webs with the barbs sweeping out from a curved central shaft.
    t = sat((u - .125) / .875)
    span = np.sin(t * np.pi) ** .62 * np.where(upper, 15., 22.) * (1.28 - .58*t)
    root = x - abs(v) * (.87 + .4*u) - .018 * v*v
    root += np.sin(x*.1 + v*.14)*.52
    fiber = np.interp(root, np.arange(-150, 160) * .96, rng.normal(size=310))
    span += .6*fiber + .43*np.sin(root*2.71)
    # Clusters of missing barbs leave tapered incisions on the trailing edge.
    for side, cuts in ((True, [(21,3,9),(26,1,5),(53,2,6),(96,2,3)]),
                       (False, [(16,3,12),(24,1,7),(32,3,9),(51,2,4),(65,3,9),(68,1,5),(90,2,4)])):
        for at, width, loss in cuts:
            span -= (upper == side)*loss*sat(1-abs(root-at)/width)
    edge = span - abs(v)
    alpha = sat(.5+edge*1.6)*sat(22*t)*sat((1-t)*95)
    value = (.22 + .18*np.sin(3*t) + .08*fiber + .10*np.sin(6.3*root)
             + .39*np.exp(-((root-72)/21)**2) + upper*.17)
    face = mix((19,15,29), (91,89,127), value)
    face = mix(face, (121,142,165), .28*upper*np.exp(-((root-71)/18)**2))
    face = mix(face, (20,18,32), sat((2.6-edge)/2.5)*.91)
    face = mix(face, (199,169,145), .47*upper*np.exp(-((edge-1.9)/.71)**2))
    rachis = 1.65*(1-u)**.65 + .13
    core = sat(.5+2*(rachis-abs(v)))*sat(x-3)*sat(131-x)
    shaft = mix((184,156,132), (71,60,86), 1.48*u)
    shaft = mix(shaft, (248,223,189), np.exp(-((v+.53*rachis)/.51)**2)*(1-u*.77))
    face = mix(face, (11,10,20), sat(rachis+1.7-abs(v))*.57)
    face = mix(face, shaft, core)
    save('flight_feather',face+rng.normal(0,5,x.shape)[...,None],np.maximum(alpha,core))


def spine():
    y, x = np.mgrid[-27:27, 0:450] / 3.
    u = sat((x-2)/146.)
    # Slightly bulbous root, tapered flutes and a changing reflection along the axis.
    radius = (4.9 - 2.2*u) * sat((1-u)*2.1)**.78 * (.68+.32*sat(u*12))
    v = (y + .45*np.sin(3.14*u))/np.maximum(.01, radius)
    alpha = sat(.5+(1-abs(v))*radius*2.7)*sat(x-2)*sat(148-x)
    face = mix((31,29,44), (116,132,150), .45+.33*np.sin(u*14+v*.76)-v*.41)
    light = np.exp(-((v+.38-.17*np.cos(5*u))/.23)**2)
    face = mix(face,(241,220,184),light*(.55+.4*np.cos(11*u)))
    face = mix(face,(193,201,221),np.exp(-((v-.35)/.14)**2)*.52)
    face = mix(face,(222,211,191),.78*np.exp(-((u+.019*v-.23)/.047)**2))
    face = mix(face,(30,24,37),sat((abs(v)-.61)*3.6))
    face = mix(face,(35,29,40),sat(.96-u*9)*.83)
    save('steel_spine',face+rng.normal(0,5,x.shape)[...,None],alpha)


if __name__ == '__main__':
    feather()
    spine()
