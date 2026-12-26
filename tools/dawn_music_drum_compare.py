"""py tools/dawn_music_drum_compare.py --v6. Keep the reverse cymbal in both takes."""
from dawn_music_full import dest,cache,voice,settings,room,sf,sr,np,subprocess,credit,sixth,sec,fifth_notes,parts
assert sixth
start=round(84.42*sr)
end=start+38*sr
def write(name,x):
    clip=x.copy()
    for side in (clip,clip[::-1]):
        side[:sr//2]*=np.linspace(0,1,sr//2)[:,None]
    subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(sr),'-ac','2',
                    '-i','-','-metadata','comment='+credit,'-b:a','256k',str(dest/(name+'.mp3'))],
                   input=clip.astype('<f4').tobytes(),check=True)

raw=sf.read(cache/'01_piano.wav',start=start,stop=end)[0]
piano=sf.read(cache/'01_piano.flac',start=start,stop=end)[0]
gain=np.max(abs(piano))/np.max(abs(raw))
dry=voice('Bass drum')+voice('Timpani')
drums=(dry+room(dry*settings['Timpani'][3]))[start:end]*gain*.94
drums+=sf.read(cache/'08_kit.flac',start=start,stop=end)[0]
full=sf.read(dest/'Half_an_Hour.wav',start=start,stop=end)[0]
light=full-.62*drums
light*=np.linalg.norm(full)/np.linalg.norm(light)
scale=.84/max(abs(full).max(),abs(light).max())
write('Crest',full*scale)
write('Light',light*scale)
write('Piano',piano*.79/np.max(abs(piano)))
write('Drums',drums*.79/np.max(abs(drums)))

import sys
if '--audit' in sys.argv:
    control=full.copy()
    for name,mult in [('Violins',.87),('Flute',1),('Piano R',1)]:
        actual=parts[name]
        delta=-voice(name)
        parts[name]=[n for n in actual if not 162<=n[0]<165]
        parts[name].extend((q,k,d,v*1.205 if name=='Piano R' else v)
                           for q,k,d,v in fifth_notes[name] if 162<=q<165)
        delta+=voice(name)
        parts[name]=actual
        control+=(delta+room(delta*settings[name][3]))[start:end]*gain*mult
    a=round((sec(159)-84.42)*sr)
    b=round((sec(169)-84.42)*sr)
    write('Variation_AB',np.vstack([control[a:b],np.zeros((sr//2,2)),full[a:b]])*scale)
