from pathlib import Path
import os,json,hashlib,subprocess,concurrent.futures,urllib.parse
dst=Path(os.environ['LOCALAPPDATA'])/'RedhoodMusic/SSO'
dst.mkdir(exist_ok=True)
rev='825e240ee518103e11903c49f42983914ed713cc'
j=json.loads(subprocess.check_output(['curl.exe','-fsSL','https://api.github.com/repos/peastman/sso/git/trees/'+rev+'?recursive=1']))
assert j['sha']==rev
def fetch(i):
 p=i['path']
 if not (p in ('LICENSE','README.md') or ('/Samples/' in p and any(k in p for k in ['violins-sus-','celli-sus-','/Clarinet/','/Flute/']))):return
 f=dst/Path(p).name
 for base in ['https://raw.githubusercontent.com/peastman/sso/'+j['sha']+'/','https://cdn.jsdelivr.net/gh/peastman/sso@master/','https://raw.githubusercontent.com/peastman/sso/master/']:
  if f.exists() and f.stat().st_size==i['size']:break
  subprocess.run(['curl.exe','-fsSL','--max-time','20',base+urllib.parse.quote(p),'-o',str(f)],capture_output=True)
 if not f.exists() or hashlib.sha1(('blob %s\0'%i['size']).encode()+f.read_bytes()).hexdigest()!=i['sha']:raise ValueError(p)
with concurrent.futures.ThreadPoolExecutor(10) as pool:list(pool.map(fetch,j['tree']))
print(len(list(dst.iterdir())))
