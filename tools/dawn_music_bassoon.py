"""Separate cache so the bassoon sustain bank cannot replace the horn."""
import json,tempfile,re
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import dawn_music_samples as lib
folder=lib.root.parent/'bassoon'
def install():
    tree=Path(tempfile.gettempdir())/'rh_tree.json'
    if not tree.exists():assert lib.curl('https://api.github.com/repos/sgossner/VSCO-2-CE/git/trees/'+lib.revision+'?recursive=1',tree)
    manifest=json.loads(tree.read_bytes())
    assert manifest['sha']==lib.revision
    items=[i for i in manifest['tree'] if re.match(r'Woodwinds/Bassoon/(sus|stac)/PSBassoon_(A1|C2|E2|G2|A2|C3|D#3|E3|G3)_v1_(rr1|1).wav',i['path'])]
    old=lib.root
    try:
        lib.root=folder
        with ThreadPoolExecutor(8) as pool:print(sum(pool.map(lib.fetch,items)),len(items))
    finally:lib.root=old
if __name__=='__main__':install()
