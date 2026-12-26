"""Build an editable D9 listening project without overwriting an existing session."""
from pathlib import Path
import os
import numpy as np
import soundfile as sf

base=Path(__file__).resolve().parents[1]/'exports/dawn/music/wolf_band'
cache=Path(os.environ['LOCALAPPDATA'])/'RedhoodMusic/wolf_band_2'
dest=base/'REAPER_D9'
project=dest/'D9 - 灰狼战斗曲.rpp'
if project.exists():raise SystemExit('Existing project preserved. Choose a new destination for a new revision.')
media=dest/'Media'
media.mkdir(parents=True,exist_ok=True)
ref,sr=sf.read(base/'Wolf_D9_v2.wav',dtype='float32')
n=len(ref)
def bar(i):return .21+240*i/134
def wet():
    points=[(0,.52),(3,.5),(5,.32),(8,.19),(28,.16),(36,.36),(40,.31),(46,.15),(64,.14),(65,.42)]
    return np.interp(np.arange(n),[round(bar(i)*sr) for i,v in points],[v for i,v in points]).astype('f')[:,None]
tracks=[
    ('piano','主钢琴',1,'f3b968'),('cascade','高速钢琴',1,'e69050'),
    ('wet','钢琴混响',1,'a98ade'),('strings','弦乐',.73,'72b7d6'),
    ('kit','架子鼓',.96,'de6860'),('bass','电贝斯',.97,'5dbc9a'),('guitar','电吉他',1.47,'dc82a5')]
def read(key):
    x,r=sf.read(cache/(key+'.wav'),dtype='float32')
    assert r==sr and x.shape==ref.shape
    if key=='wet':x*=wet()
    x[-sr:]*=np.linspace(1,0,sr)[:,None]
    return x
mix=sum(read(k)*v for k,_,v,_ in tracks)
# Preserve the approved soft-limited mix at unity using a common per-sample gain.
y=np.tanh(mix*1.22)
scale=.855/abs(y).max()
gain=np.divide(y,mix,out=np.full_like(y,1.22),where=mix!=0)*scale
assert abs(y*scale-ref).max()<1e-5
def color(rgb):return 0x1000000+int.from_bytes(bytes.fromhex(rgb),'little')
rpp=['<REAPER_PROJECT 0.1 "7.86/win64" 0','  RIPPLE 0','  TEMPO 134 4 4','  PROJOFFS 0.21 0 0','  CURSOR 0','  ZOOM 8 0 0','  MASTER_VOLUME 1 0 -1 -1 1','  SAMPLERATE 32000 1 0']
for i,(b,title) in enumerate([(0,'钢琴独奏'),(4,'快音与贝斯'),(8,'架子鼓'),(12,'低弦渐入'),(20,'弦乐接唱'),(22,'吉他加入'),(36,'弦乐与钢琴'),(46,'全乐队'),(58,'最后合奏'),(65,'收尾')],1):
    rpp.append(f'  MARKER {i} {bar(b):.10f} "{title}" 0 0 1 B')
summed=np.zeros_like(ref)
for i,(key,label,vol,rgb) in enumerate(tracks,1):
    filename=key+'.wav'
    sf.write(media/filename,read(key)*gain,sr,subtype='FLOAT')
    summed+=sf.read(media/filename,dtype='float32')[0]*vol
    rpp.extend([f'  <TRACK',f'    NAME "{i:02}  {label}"',f'    PEAKCOL {color(rgb)}',f'    VOLPAN {vol} 0 -1 -1 1','    TRACKHEIGHT 76 0 0 0 0 0','    MAINSEND 1 0','    <ITEM','      POSITION 0',f'      LENGTH {n/sr:.12f}','      LOOP 0','      FADEIN 1 0 0 1 0 0 0','      FADEOUT 1 0 0 1 0 0 0',f'      NAME "{label}"','      <SOURCE WAVE',f'        FILE "Media/{filename}"','      >','    >','  >'])
rpp.append('>')
err=abs(summed-ref).max()
assert err<1e-5
project.write_text('\n'.join(rpp)+'\n',encoding='utf-8')
print('verified',n,sr,'max error',err,'peak',abs(summed).max())
