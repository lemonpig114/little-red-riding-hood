"""Match RMS across drafts, aligning the start of the first refrain."""
import numpy as np
import soundfile as sf
import subprocess
from dawn_music_phrases import out, sr
from dawn_music_samples import root

import sys
current='5' if '--v5' in sys.argv else '4'
dest=out/('full_v'+current)
clips=[]
for label,offset in ([('4',90.42),('5',90.42)] if current=='5' else [('3p',89.741),('4',90.42)]):
    f=out/('full_v'+label)/'Half_an_Hour.wav'
    clip,rate=sf.read(f,start=round((offset-6)*sr),frames=38*sr)
    assert rate==sr
    clips.append(clip/np.sqrt(np.mean(clip**2)))

def write(name,signal):
    for side in (signal,signal[::-1]):
        side[:sr//2]*=np.linspace(0,1,sr//2)[:,None]
    subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(sr),'-ac','2','-i','-',
                    '-metadata','comment=Salamander Grand Piano by Alexander Holm (CC BY 3.0 https://creativecommons.org/licenses/by/3.0/), via Tone.js, retuned and mixed. VSCO 2 CE (CC0).',
                    '-b:a','256k',str(dest/name)],input=signal.astype('<f4').tobytes(),check=True)
gain=.83/max(abs(c).max() for c in clips)
for label,c in zip(('Previous','Crest'),clips):
    write(label+'.mp3',c*gain)
solo,rate=sf.read(root.parent/('render_v'+current)/'01_piano.flac',start=round(84.42*sr),frames=38*sr)
write('Piano.mp3',solo*(.81/abs(solo).max()))
