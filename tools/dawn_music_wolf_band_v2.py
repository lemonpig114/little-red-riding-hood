"""py tools/dawn_music_wolf_band_v2.py. Separate stems and exports from the first mix."""
import subprocess,sys
import numpy as np
import soundfile as sf
import dawn_music_wolf_band as b
from dawn_music_wolf_drive import Session
from dawn_music_wolf_band import sr,at,bars,roots,dest,N,e

cache=b.cache.parent/'wolf_band_2'
cache.mkdir(exist_ok=True)
def curve(points):
    return np.interp(np.arange(N),[at(4*i) for i,v in points],[v for i,v in points]).astype('f')[:,None]

def cascade():
    # A moving inner part. In the bridge, the violin carries the top line.
    keys={40:[52,59,64,67,71,76],36:[48,55,60,64,67,72],33:[45,52,57,60,64,69],
          35:[47,54,59,63,66,71],43:[55,59,62,67,71,74]}
    s=Session(134,len(bars))
    for i,k in enumerate(bars):
        if i not in [*range(28,32),*range(36,46),*range(54,65)]:continue
        tones=keys[roots[k]]
        seq=[0,1,2,3,4,3,2,1,2,3,4,5,4,3,2,1] if i%2==0 else [4,3,2,1,2,3,4,2,3,2,1,0,1,2,3,4]
        if i>=54:seq=[2,3,4,3,5,4,3,2,4,3,2,1,2,3,4,5]
        for j,degree in enumerate(seq):
            if (k==11 and j>=10) or (k==18 and j>=12):break
            gain=.21 if j in (0,6,12) else .13 if j%2==0 else .111
            s.note(i*16+j,tones[degree],.88,gain,pan=.15)
    return np.pad(s.x,((0,N-s.n),(0,0)))*curve([(28,.27),(31,.41),(36,.21),(39,.41),(44,.55),(54,.39),(60,.5),(64,.56)])

def print_stem(name,z):
    sf.write(cache/(name+'.wav'),z,sr,subtype='FLOAT')

def prepare():
    p=b.piano()
    print_stem('piano',p)
    print_stem('cascade',cascade())
    print_stem('wet',e.room(p+sf.read(cache/'cascade.wav',dtype='float32')[0]))
    print_stem('strings',b.strings())
    print_stem('kit',b.rhythm(True))
    print_stem('bass',b.electric_bass(True))
    print_stem('guitar',b.guitars(True))
def export(name,x):
    sf.write(dest/(name+'.wav'),x,sr,subtype='PCM_24')
    subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(dest/(name+'.wav')),
        '-metadata','title=Wolf D9 - '+name,'-metadata','comment='+e.credit+' Synthesized bass, electric guitar and drum layers.',
        '-b:a','256k',str(dest/(name+'.mp3'))],check=True)
def mix():
    def read(key):return sf.read(cache/(key+'.wav'),dtype='float32')[0]
    y=read('piano')+read('cascade')
    y+=read('wet')*curve([(0,.52),(3,.5),(5,.32),(8,.19),(28,.16),(36,.36),(40,.31),(46,.15),(64,.14),(65,.42)])
    y+=read('kit')*.96
    y+=read('strings')*.73
    y+=read('bass')*.97
    y+=read('guitar')*1.47
    y[-sr:]*=np.linspace(1,0,sr)[:,None]
    y=np.tanh(y*1.22)
    y*=.855/abs(y).max()
    export('Wolf_D9_v2',y)
    old=sf.read(dest/'Wolf_D9_live.wav',dtype='float32')[0]
    pair=[]
    for first,end in [(0,9),(36,41),(58,64)]:
        for z in (old,y):
            clip=z[max(0,at(4*first)-2100):at(4*end)-560].copy()
            clip[:512]*=np.linspace(0,1,512)[:,None]
            clip[-5200:]*=np.linspace(1,0,5200)[:,None]
            print('compare',first,round(sum(map(len,pair))/sr,2),round(float(np.mean(clip**2)**.5),3))
            pair.extend([clip,np.zeros((int(.41*sr),2),'f')])
    export('Wolf_D9_v1_vs_v2',np.concatenate(pair))
if __name__=='__main__':
    if 'mix' not in sys.argv:prepare()
    mix()
