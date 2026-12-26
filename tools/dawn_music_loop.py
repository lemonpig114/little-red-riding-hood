"""Turn the second morning sketch into six aligned PCM loops for Godot."""
from pathlib import Path
import numpy as np
import soundfile as sf
import dawn_music_morning as m

m.second_draft()
dest=Path(__file__).resolve().parents[1]/'godot_project/opening/morning'
dest.mkdir(exist_ok=True)
# Leave the last four notes of the title as a question over D7.
for name,notes in m.score.items():
    notes[:]=[n for n in notes if n[0]<57]
m.add('Piano R',19,.02,78,1.58,.184)
for t,k,d,v in [(0,38,1.64,.185),(1,54,.53,.104),(1.02,60,.52,.092),
                (2,54,.54,.084),(2.02,57,.51,.08)]:
    m.add('Piano L',19,t,k,d,v)

sr=m.sr
length=round(60*m.beat*sr)
m.engine.beats=.32+np.arange(150)*m.beat
m.engine.N=length+6*sr
m.engine.parts=m.score
stems=[]
for name in m.layers:
    dry=m.engine.voice(name)
    wet=dry+m.engine.room(dry)*m.engine.settings[name][3]*.85
    # Fold both pre-attack and the release across the boundary.
    loop=wet[:length].copy()
    loop[:len(wet)-length]+=wet[length:]
    stems.append(loop)
gain=.79/np.max(abs(sum(stems)))
for name,stem in zip(('pulse','melody','pizz','harp','flute','strings'),stems):
    sf.write(dest/(name+'.wav'),stem*gain,sr,subtype='PCM_16')
print(length,'frames, seam step',np.max(abs(sum(stems)[0]-sum(stems)[-1]))*gain)
