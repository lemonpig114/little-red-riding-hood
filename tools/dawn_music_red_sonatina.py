"""Sonatina Symphonic Orchestra audition. Only locally generated banks are used."""
import os,re,subprocess,shutil
from pathlib import Path
import numpy as np
import soundfile as sf
from dawn_music_red_strings import out, name, m, levels
cache=Path(os.environ['LOCALAPPDATA'])/'RedhoodMusic/SSO'
src=out/(name+'.rpp')
dest=out/'Sonatina'
dest.mkdir(exist_ok=True)
credit='Sonatina Symphonic Orchestra by Mattias Westlund and contributors, https://github.com/peastman/sso (CC Sampling Plus 1.0 https://creativecommons.org/licenses/sampling+/1.0/). Excerpts resampled, shaped and mixed for Little Red.'
sr=32000
def bank(kind,pattern,tag,target,attack,release):
    table=[];waves=[];keys=[]
    for p in sorted(cache.glob(pattern)):
        a,b,c=re.search(r'-([a-g])(#?)(\d)\.',p.name).groups()
        k=12*(int(c)+1)+'c d ef g a b'.index(a)+bool(b)
        if kind=='Flute':k+=12  # SSO flute-c3.wav sounds at 262 Hz.
        if not 34<=k<=88:continue
        x,s=sf.read(p,always_2d=True)
        if x.shape[1]==1:x=np.repeat(x,2,axis=1)
        x-=x.mean(0)
        x=np.stack([np.interp(np.arange(0,len(ch)-1,s/sr),np.arange(len(ch)),ch) for ch in x.T],1)
        n=320
        env=np.sqrt(np.mean(x[:len(x)//n*n].reshape(-1,2*n)**2,1))
        onset=max(0,np.argmax(env>.14*np.percentile(env,90))-1)*n
        x=x[onset:onset+sr*5]
        x*=target/np.sqrt(np.mean(x[3200:30000]**2))
        x[-1600:]*=np.linspace(1,0,1600)[:,None]
        keys.append(k)
        i=len(keys)
        table.append(f'lengths[{i}]={len(x)}; starts[{i}]={sum(map(len,waves))}; roots[{i}]={k};')
        waves.append(x)
    for note in range(128):
        i=min(range(len(keys)),key=lambda i:abs(keys[i]-note))+1
        for layer in range(3):table.append(f'mapped[{note+128*layer}]={i};')
    data=np.vstack(waves)
    scale=.94/abs(data).max()
    sf.write(m.data/(tag+'.wav'),data*scale,sr,'PCM_24')
    fx=(m.fx/kind).read_text().replace('sampled '+kind,tag).replace('/'+kind+'.wav','/'+tag+'.wav')
    fx=fx[:fx.index('lengths[1]')]+'\n'.join(table)+'\n'+fx[fx.index('f=file_open'):]
    fx=fx.replace('voice[8]=0;', '''voice[8]=0;
      // Enter inside the bow or breath when a phrase continues.
      linked=played && since<.16*srate;
      voice[9]=linked ? .65 : 1;
      voice[2]=(linked ? .058 : .0)*sample_rate;
      played=1; since=0;''').replace('clock+=1;', 'clock+=1; since+=1;')
    fx=fx.replace('v[7]=1;', '(v[7]=1; since=0;);')
    fx=re.sub(r'v\[7\] \? v\[6\]\*=exp\([^;]+;',f'v[7] ? v[6]*=exp(-1/(srate*{release}));',fx)
    fx=fx.replace('g=v[6]*min(1,v[8]/(srate*.004));',f"""age=v[8]/srate;
    attack=min(1,age/({attack}*v[9]));
    phr=.85+.21*sin($pi*min(1,age/1.36));
    g=v[6]*attack*(2-attack)*phr/{scale:.9f};""")
    assert 'phr=' in fx
    (m.fx/tag).write_text(fx)

def build():
    original=src.read_text(encoding='utf8')
    h,*ts=original.rsplit('\n>',1)[0].split('  <TRACK\n')
    for i,kind,pattern,tag,rms,att,rel,trim in [
        (7,'Violin','1st-violins-sus*','LR3First',.255,.095,.125,.3),
        (6,'Violin','2nd-violins-sus*','LR3Second',.242,.15,.135,-2.8),
        (3,'Cello','celli-sus*','LR3Celli',.22,.105,.15,-1.1),
        (8,'Flute','flute-*','LR3Flute',.267,.065,.079,-7.7),
        (9,'Clarinet','clarinet-*','LR3Clarinet',.282,.074,.082,-8.8)]:
        bank(kind,pattern,tag,rms,att,rel)
        ts[i]=ts[i].replace('Instruments/LR2'+kind+'"','Instruments/'+tag+'"')
        assert tag in ts[i]
        ts[i]=re.sub(r'(Instruments/Stage" ""\n        )[^ ]+',lambda g:g[1]+str(trim),ts[i])
    result=h+''.join('  <TRACK\n'+t.rstrip()+'\n' for t in ts)+'>\n'
    items=lambda t:re.findall(r'    <ITEM\n.*?\n    >',t,re.S)
    assert items(original)==items(result) and len(items(result))==18
    p=dest/'Little Red Sonatina.rpp'
    p.write_text(result,encoding='utf8')
    (dest/'Credits.txt').write_text(credit,encoding='utf8')
    solo=m.tmp/'lrSSOOrchestra.rpp'
    solo.write_text(h+''.join('  <TRACK\n'+(t if i in (3,6,7,8,9,18) else t.replace('VOLPAN 1 ','VOLPAN 0 ')).rstrip()+'\n' for i,t in enumerate(ts))+'>\n',encoding='utf8')
    with m.ThreadPoolExecutor(2) as pool:list(pool.map(m.render,[p,solo],['lrSonatina','lrSSOsolo']))


def preview():
    def export(title,clips):
        chunks=[]
        for path,start,seconds in clips:
            x,s=sf.read(path,start=round(start*sr),frames=round(seconds*sr))
            assert s==sr
            x[:1280]*=np.linspace(0,1,1280)[:,None]
            x[-9600:]*=np.linspace(1,0,9600)[:,None]
            temp=m.tmp/'ssoListen.wav'
            sf.write(temp,x,s,'PCM_24')
            lu,pk,_=levels(temp)
            db=min(-19-lu,-2-pk)
            print(title,round(lu+db,1),flush=True)
            chunks.append(np.pad(x*10**(db/20),((0,s//2),(0,0))))
        sf.write(temp,np.vstack(chunks),s,'PCM_24')
        file=dest/(title+'.mp3')
        subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(temp),'-metadata','comment='+credit,'-b:a','320k',str(file)],check=True)
        print(file.stem,levels(file))
    new=m.tmp/'lrSonatina.wav'
    export('Crest',[(new,87.85,36.5)])
    export('Strings and Winds',[(m.tmp/'lrSSOsolo.wav',90.3,31.5)])
    export('Compare',[(p,t,9.5) for t in (90.27,108.0) for p in (src.with_suffix('.wav'),new)])

if __name__=='__main__':
    build()
    preview()
