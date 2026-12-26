"""Cut two level-matched first-draft / second-draft listening pairs."""
import numpy as np
import soundfile as sf
import subprocess
from dawn_music_phrases import out, sr

dest=out/'full_v2'
for label,start,end in [('woods',40.7,58.5),('crest',89.55,108.65)]:
    clips=[]
    for folder in (out/'full',dest):
        data,rate=sf.read(folder/'Half_an_Hour.wav',start=round(start*sr),stop=round(end*sr))
        assert rate==sr
        edge=round(.25*sr)
        data[:edge]*=np.linspace(0,1,edge)[:,None]
        data[-edge:]*=np.linspace(1,0,edge)[:,None]
        clips.append(data/np.sqrt(np.mean(data**2)))
    pair=np.vstack((clips[0],np.zeros((int(.65*sr),2)),clips[1]))
    subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(sr),'-ac','2',
                    '-i','-','-metadata','comment=Salamander Grand Piano by Alexander Holm (CC BY 3.0 https://creativecommons.org/licenses/by/3.0/), via Tone.js, retuned and mixed. VSCO 2 CE (CC0).',
                    '-b:a','256k',str(dest/f'{label}_compare.mp3')],
                   input=(pair*(.82/np.max(abs(pair)))).astype('<f4').tobytes(),check=True)
