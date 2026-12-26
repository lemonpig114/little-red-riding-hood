"""Level matched listening copies, without modifying any REAPER tracks."""
import re,subprocess,zipfile
from concurrent.futures import ThreadPoolExecutor
import numpy as np,soundfile as sf
import dawn_music_reaper_mix as m
def measure(p):
 data=subprocess.run(['ffmpeg','-hide_banner','-nostats','-i',str(p),'-af','ebur128=peak=true','-f','null','-'],stderr=subprocess.PIPE,check=True).stderr
 return [float(re.findall(k+rb'\s+(-?[\d.]+)',data)[-1]) for k in (b'I:',b'Peak:',b'LRA:')]
def encode(p,dst,db=0):
 subprocess.run(['ffmpeg','-v','error','-y','-i',str(p),'-map_metadata','-1','-af',f'volume={db}dB','-b:a','256k',str(dst)],check=True)
sources=[m.base/'wolf_band/Wolf_D9_v2.wav',m.tmp/'impact.wav',m.tmp/'ensemble.wav']
if not sources[1].exists():m.render(next(m.out.glob('D9*鼓组重音.rpp')),'impact')
def matched(args):
 n,start=args
 a,s=sf.read(sources[n],start=round(32000*start),frames=round(32000*7.32))
 assert s==32000
 a[:640]*=np.linspace(0,1,640)[:,None]
 a[-6400:]*=np.linspace(1,0,6400)[:,None]
 p=m.tmp/f'd9cmp-{n}-{start}.wav'
 sf.write(p,a,s,subtype='PCM_24')
 lu=measure(p)[0]
 a*=10**((-18-lu)/20)
 assert abs(a).max()<.96
 sf.write(p,a,s,subtype='PCM_24')
 assert abs(measure(p)[0]+18)<.2
 return np.pad(a,((0,8*s-len(a)),(0,0)))
def full(i):
 p=sources[i]
 lu,peak,lra=measure(p)
 print(p.stem,lu,peak,lra,flush=True)
 name=['B','C','A'][i]
 dest=m.tmp/(name+'.mp3')
 encode(p,dest,-16-lu)
 verify=measure(dest)
 print(name,verify,flush=True)
 assert abs(verify[0]+16)<.45 and verify[1]<0
 return dest
with ThreadPoolExecutor(4) as pool:
 copies=list(pool.map(full,range(3)))
 cuts=list(pool.map(matched,[(i,t) for t in [7.31,50.30,104.03] for i in range(3)]))
with zipfile.ZipFile(m.out/'D9-Blind.zip','w') as z:
 for p in sorted(copies):z.write(p,p.name)
for name,seq in [('D9-Ensemble-ABC',cuts),('D9-Mix-AB',[cuts[i] for i in (1,2,4,5,7,8)])]:
 p=m.tmp/(name+'.wav')
 sf.write(p,np.concatenate(seq),32000,subtype='PCM_24')
 encode(p,m.out/(name+'.mp3'))
encode(sources[2],m.out/'D9-Ensemble.mp3')
print(measure(m.out/'D9-Ensemble.mp3'))
