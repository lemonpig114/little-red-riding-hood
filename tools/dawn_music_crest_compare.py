"""Short, level-matched previews with the approach and release intact."""
from dawn_music_phrases import out, sr
import numpy as np
import soundfile as sf
import subprocess

clips=[]
for suffix in 'pab':
    path=out/('full_v3'+suffix)
    data,rate=sf.read(path/'Half_an_Hour.wav',start=82*sr,stop=122*sr)
    assert rate==sr
    data[:sr//2]*=np.linspace(0,1,sr//2)[:,None]
    data[-sr:]*=np.linspace(1,0,sr)[:,None]
    clips.append((path,data/np.sqrt(np.mean(data**2))))
gain=.82/max(abs(x).max() for _,x in clips)
for path,data in clips:
    subprocess.run(['ffmpeg','-y','-loglevel','error','-f','f32le','-ar',str(sr),'-ac','2',
                    '-i','-','-metadata','comment=Salamander Grand Piano by Alexander Holm (CC BY 3.0 https://creativecommons.org/licenses/by/3.0/), via Tone.js, retuned and mixed. VSCO 2 CE (CC0).',
                    '-b:a','256k',str(path/'Crest.mp3')],
                   input=(data*gain).astype('<f4').tobytes(),check=True)
