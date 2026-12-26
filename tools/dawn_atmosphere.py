"""Separate the valley skyline and two repeatable gouache cloud banks.
Bake the bridge's geometry-only reflection; its open sky is shaded in Godot.
"""
import numpy as np
from PIL import Image, ImageFilter
import dawn_fork as fork
import dawn_grove as g
from dawn_patinas import ART, ROOT
from dawn_riverside import ramp, rough

def hills():
    source=np.asarray(fork.vista(terrain_only=True))
    wide=np.concatenate((source,source[:,-2:-1022:-1]),axis=1)
    x=np.arange(5000,dtype='f')[None,:]
    amount=ramp(2030,3020,x)
    value=sum(wide[:,:,i]*k for i,k in enumerate([.21,.68,.11]))
    low=[(24,'51475c'),(81,'805967'),(124,'ae6f67'),(161,'da8e71'),(195,'efa97e'),(230,'ffc78e'),(255,'f6bd8d')]
    for i in range(3):
        c=np.interp(value,[k for k,_ in low],[g.rgb(s)[i] for _,s in low])
        c-=ramp(3670,4750,x)*[38,35,21][i]
        wide[:,:,i]=np.clip(wide[:,:,i]*(1-amount)+amount*c,0,255)
    Image.fromarray(wide).save(ART/'ford_hills.png')

def clouds():
    fork.start(2048,640,8342)
    for x,y,w in [(330,245,251),(845,168,159),(1526,198,352),(1770,278,113)]:
        fork.cloud(x,y,w)
    for x,y,w in [(288,505,139),(1155,492,214),(1645,583,170)]:
        fork.cloud(x,y,w)
    for x,y,w in [(115,545,214),(464,570,331),(780,482,195),(1078,591,120),(1265,555,355),(1712,514,163)]:
        for j in range(19):
            u=x+g.r(-.08,.92)*w
            v=y+g.r(-4,5)
            g.oval(u,v,g.r(5,.24*w),g.r(.45,2.1),'ffedc1')
    rough(.84).save(ART/'ford_clouds.png')

def bridge():
    # Same ray registration as dawn_span_grade.hydraulic, retaining coverage.
    raw=ROOT/'exports/dawn/ford_rework/bake/mirror_flipped.png'
    mirror=Image.open(raw).transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    mirror=mirror.resize((3200,1120),Image.Resampling.LANCZOS).crop((820,527,2508,1120))
    mirror=mirror.resize((844,297),Image.Resampling.LANCZOS)
    mirror.convert('RGBa').filter(ImageFilter.GaussianBlur(2.4)).convert('RGBA').save(ART/'ford_arch.png')

if __name__=='__main__':
    hills()
    clouds()
    bridge()
