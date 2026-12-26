"""Fetch selected CC0 VSCO 2 CE recordings, verify git blobs, cache outside the game."""
import json,hashlib,subprocess,tempfile,os,re
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
from urllib.parse import quote
root=Path(os.getenv('LOCALAPPDATA',str(Path.home())))/'RedhoodMusic'/'VSCO2'
revision='440300901dfe9275fd84e0b7763af1f8443ae62e'
def curl(url,dest):
    return subprocess.run(['curl.exe','-fsSL','--connect-timeout','10','--max-time','65',url,'-o',str(dest)],capture_output=True).returncode==0
def fetch(item):
    p=item['path']
    dest=root/p
    dest.parent.mkdir(parents=True,exist_ok=True)
    def valid():
        if not dest.exists() or dest.stat().st_size!=item['size']:return False
        data=dest.read_bytes()
        return hashlib.sha1(('blob %d\0'%len(data)).encode()+data).hexdigest()==item['sha']
    for base in ['https://raw.githubusercontent.com/sgossner/VSCO-2-CE/master/','https://cdn.jsdelivr.net/gh/sgossner/VSCO-2-CE@master/','https://raw.githubusercontent.com/sgossner/VSCO-2-CE/'+revision+'/']:
        if valid() or (curl(base+quote(p),dest) and valid()):return True
    print('Failed',p,flush=True)
    return False
def select(p):
    if not p.endswith('.wav'):return False
    if p.endswith(('snare1_mp_1.wav','snare1_mp_2.wav','tenor_mf_1.wav','tenor_mf_2.wav')):return True
    if p.endswith(('bdrum_mp_1.wav','susp_hit_softmall_roll2_cresc.wav','susp_hit_softmall_p.wav','Timpani3_Hit_v3_rr1_Sum.wav','Timpani2_Hit_v2_rr1_Sum.wav')):return True
    choices={'Strings/Harp/':'A2 C3 E3 G3 B3 D4 F4 A4 C5 E5 G5',
        'Woodwinds/Flute/susNV/':'E3 A3 C4 E4 A4 C5',
        'Woodwinds/Clarinet/susLong/':'F2 A#2 D3 F3 A#3 D4',
        'Strings/Cello Section/susvib/':'C1 E1 G1 B1 D2 F2 A2 C3 E3',
        'Strings/Violin Section/susVib/':'D3 F#3 A3 C4 E4 G4 B4',
        'Strings/Viola Section/spic/':'ALL','Strings/Cello Section/pizzT/':'ALL',
        'Brass/F Horn/sus/':'G1 A#1 D2 F2 A2 C3 D4'}
    for folder,keys in choices.items():
        if p.startswith(folder) and ('_v1' in p or 'Harp' in p) and not p.lower().endswith(('rr2.wav','_1_2.wav')):
            return keys=='ALL' or any('_'+k+'_' in p for k in keys.split())
    return False
if __name__=='__main__':
    root.mkdir(parents=True,exist_ok=True)
    tree=Path(tempfile.gettempdir())/'rh_tree.json'
    if not tree.exists():assert curl('https://api.github.com/repos/sgossner/VSCO-2-CE/git/trees/'+revision+'?recursive=1',tree)
    manifest=json.loads(tree.read_bytes())
    assert manifest['sha']==revision
    items=[x for x in manifest['tree'] if select(x['path'])]
    print(len(items),sum(i['size'] for i in items)//1000000,'MB',flush=True)
    with ThreadPoolExecutor(10) as pool:print(sum(pool.map(fetch,items)),'verified')
