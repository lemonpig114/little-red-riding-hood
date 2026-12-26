"""Separate bowed-string edition of the Little Red REAPER mix. No MIDI edits."""
import re, shutil, subprocess
import numpy as np
import soundfile as sf
from dawn_music_samples import root as samples
from dawn_music_red_remaster import m, root, levels

orig=root/'Little Red Remastered.rpp'
out=root/'Strings'
out.mkdir(exist_ok=True)
name='Little Red Strings'
rate=32000
# New banks retain more of the recorded attack and the slow changes in bow pressure.
def bank(kind,family,attack,release):
    tag='LR2'+kind
    template=(m.fx/kind).read_text()
    wave,sr=sf.read(m.data/(kind+'.wav'))
    assert sr==rate
    files={}
    for f in sorted(samples.rglob('*.wav')):
        if f.parent.name!=family:continue
        a,b,c=re.search(r'_([A-G])(#?)([0-9])_',f.name).groups()
        files[12*(int(c)+2)+'C D EF G A B'.index(a)+bool(b)]=f
    chunks=[]
    for length,start,key in re.findall(r'lengths\[\d+\]=(\d+); starts\[\d+\]=(\d+); roots\[\d+\]=(\d+);',template):
        length,start,key=map(int,[length,start,key])
        reference=wave[start:start+length]
        x,s=sf.read(files[key],always_2d=True)
        x-=x.mean(0)
        if x.shape[1]==1:x=np.repeat(x,2,axis=1)
        t=np.arange(length+rate)*s/rate
        x=np.stack([np.interp(t,np.arange(len(ch)),ch) for ch in x.T],1)
        window=640
        def curve(x):
            e=np.mean(x[:len(x)//window*window].reshape(-1,window*2)**2,1)**.5
            return np.interp(np.arange(len(x)),np.arange(len(e))*window+window/2,e)
        env=curve(x)
        start=int(np.argmax(env>np.percentile(env[:2*rate],90)*.13))
        x=x[start:start+length]
        env=env[start:start+length]
        assert len(x)==length
        x/=np.maximum(env,np.percentile(env,90)*.19)[:,None]**.74
        rms=lambda a: np.mean(a[3200:22400]**2)**.5
        x*=rms(reference)/rms(x)
        x[-960:]*=np.linspace(1,0,960)[:,None]
        chunks.append(x)
    y=np.vstack(chunks)
    scale=min(1,.94/abs(y).max())
    sf.write(m.data/(tag+'.wav'),y*scale,rate,subtype='PCM_24')
    code=template.replace('sampled '+kind,tag).replace('/'+kind+'.wav','/'+tag+'.wav')
    code=re.sub(r'v\[7\] \? v\[6\]\*=exp\([^;]+;',f'v[7] ? v[6]*=exp(-1/(srate*{release}));',code)
    code=code.replace('g=v[6]*min(1,v[8]/(srate*.004));',f"""age=v[8]/srate;
    rise=min(1,age/{attack});
    g=v[6]*rise*(2-rise)/{scale:.9f};
    g*=1-.12*min(1,max(0,age-.45));""")
    assert 'rise=' in code and tag+'.wav' in code
    (m.fx/tag).write_text(code)
    return tag

def build():
    src=orig.read_text(encoding='utf8')
    h,*tracks=src.rsplit('\n>',1)[0].split('  <TRACK\n')
    # Short-bow viola remains on the rhythmic figure alone.
    patches={'Violin':('susVib',.115,.109),'Cello':('susvib',.12,.13),
             'Clarinet':('susLong',.065,.072),'Flute':('susNV',.067,.075),'Horn':('sus',.093,.10)}
    ids={k:bank(k,*v) for k,v in patches.items()}
    for i,k,trim in [(3,'Cello',-1.7),(6,'Violin',-3.1),(7,'Violin',-.45),
                     (8,'Flute',-7.1),(9,'Clarinet',-8.1),(10,'Horn',-5.0)]:
        t=tracks[i]
        old='Viola' if i==6 else k
        t=t.replace('Instruments/'+old+'"','Instruments/'+ids[k]+'"')
        assert ids[k] in t
        tracks[i]=re.sub(r'(Instruments/Stage" ""\n        )[^ ]+',lambda g:g[1]+str(trim),t)
        mapped=set(map(int,re.findall(r'mapped\[(\d+)\]',(m.fx/ids[k]).read_text())))
        assert all(int(n,16) in mapped for n in re.findall(r' E \d+ 9. (..) ',t))
    result=h+''.join('  <TRACK\n'+t.rstrip()+'\n' for t in tracks)+'>\n'
    items=lambda x:re.findall(r'    <ITEM\n.*?\n    >',x,re.S)
    assert items(src)==items(result) and len(items(src))==18
    assert src.split('  <TRACK\n')[0:3]==result.split('  <TRACK\n')[0:3]
    project=out/(name+'.rpp')
    project.write_text(result,encoding='utf8')
    m.render(project,'lrStrings')
    shutil.copyfile(m.tmp/'lrStrings.wav',out/(name+'.wav'))



def compare(render_checks=True):
    if render_checks:
        src=orig.read_text(encoding='utf8')
        h,*ts=src.rsplit('\n>',1)[0].split('  <TRACK\n')
        def render(pair):
            n,solo=pair
            if solo is None:
                parts=[t.replace('VOLPAN 1 ','VOLPAN 0 ') if i in (8,9) else t for i,t in enumerate(ts)]
            else:parts=[ts[solo]]
            p=m.tmp/(n+'Src.rpp')
            p.write_text(h+''.join('  <TRACK\n'+t.rstrip()+'\n' for t in parts)+'>\n',encoding='utf8')
            m.render(p,n)
        with m.ThreadPoolExecutor(2) as pool:
            list(pool.map(render,[('lrV',7),('lrC',9),('lrF',8),('lrH',10),('lrNoWood',None)]))
    old=orig.with_suffix('.wav')
    new=out/(name+'.wav')
    def encode(wav,title):
        dest=out/(title+'.mp3')
        subprocess.run(['ffmpeg','-v','error','-y','-i',str(wav),'-b:a','320k',str(dest)],check=True)
        print(title,levels(dest),flush=True)
    def sequence(title,clips):
        result=[]
        for i,(path,start,duration) in enumerate(clips):
            x,s=sf.read(path,start=round(rate*start),frames=rate*duration-rate//2)
            assert s==rate
            x[:640]*=np.linspace(0,1,640)[:,None]
            x[-6400:]*=np.linspace(1,0,6400)[:,None]
            tmp=m.tmp/'lr2Clip.wav'
            sf.write(tmp,x,s,subtype='PCM_24')
            lu,pk,_=levels(tmp)
            db=min(-19-lu,-2-pk)
            print(title,i,round(lu+db,2))
            result.append(np.pad(x*10**(db/20),((0,s//2),(0,0))))
        sf.write(tmp,np.vstack(result),rate,subtype='PCM_24')
        encode(tmp,title)
    encode(new,name)
    sequence('Strings Compare',[(p,t,8) for t in (41.25,90.36,109.4) for p in [old,m.tmp/'lrNoWood.wav',new]])
    sequence('Lead Solo',[(m.tmp/(k+'.wav'),t,6) for k,t in [('lrC',90.4),('lrV',90.4),('lrH',90.4),('lrF',107.8)]])

if __name__=='__main__':
    build()
    compare()
