"""Normalize the two saved ImageGen albedos. Re-run only to remake UV sheets."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent
LUMA = np.array([.25, .60, .15])


def normalize(image, anchor, contrast, saturation):
    rgb = np.asarray(image, dtype=np.float32)
    levels = np.median(rgb.reshape(-1, 3), axis=0)
    light = rgb @ LUMA
    # Remove only any overall vertical light field, not the painted bands.
    profile = np.mean(light, axis=1)
    trend = np.linspace(profile[:40].mean(), profile[-40:].mean(), len(profile))
    light_shift = (trend - np.median(trend))[:,None,None] * .30
    delta = rgb - levels - light_shift
    value = (delta @ LUMA)[:,:,None]
    return np.array(anchor) + contrast*(value + (delta-value)*saturation)


def make_bark():
    path = ROOT/"bark_raw.png"
    image = Image.open(path).convert("RGB")
    ww, hh = 1152, 512
    prefiltered = image.resize((image.width,hh),Image.Resampling.LANCZOS)
    # Reverse the source, then register the painted branch eye to u=.60.
    # The wider quiet region falls to the left of the physical branch collar.
    key_out = [0, .18, .42, .53, .600, .67, .84, 1]
    key_in = [.98,.77,.43,.292,.214,.14,.065,.01]
    src = np.interp(np.linspace(0,1,ww),key_out,key_in)*(image.width-1)
    im = np.asarray(prefiltered,dtype=np.float32)
    lo=src.astype(int)
    f=(src-lo)[None,:,None]
    rgb=im[:,lo]*(1-f)+im[:,np.minimum(lo+1,image.width-1)]*f
    mapped = Image.fromarray(np.uint8(np.clip(rgb,0,255))).filter(ImageFilter.GaussianBlur(.67))
    base = (133,112,88)
    toned = normalize(mapped,base,.80,.73)
    # The front plate gives way to the neutral native bark at the far seam.
    v=np.linspace(0,1,hh)
    fade=np.minimum(1,np.minimum(v,1-v)/.10)[:,None,None]
    toned=np.array(base)+(toned-np.array(base))*fade
    Image.fromarray(np.uint8(np.clip(toned+.5,0,255))).save(ROOT/"bark_uv.png")


def make_fracture():
    im=Image.open(ROOT/"fracture_raw.png").convert("RGB")
    im=im.resize((672,672),Image.Resampling.LANCZOS).filter(ImageFilter.GaussianBlur(.64))
    toned=normalize(im,(167,139,103),.77,.72)
    Image.fromarray(np.uint8(np.clip(toned+.5,0,255))).save(ROOT/"fracture_uv.png")


if __name__ == "__main__":
    make_bark()
    make_fracture()

