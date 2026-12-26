"""Full C take. Retain the exact approved climax and score, phrase the surrounding sections."""
from dawn_music_red_expression import *
project=folder/'Little Red Expression.rpp'
out=m.out/'Little Red C'
out.mkdir(exist_ok=True)
title='Little Red C'
# Each line follows one player. Leave the initial solo and the last piano alone.
shape={
3: [(36,-2.1),(42,.1),(45,-1.7),(48,-1),(54,.2),(57,-1.1),(60,.1),(69,-1.5),(75,.35),(81,-1.2),
    (84,-.4),(93,-1.7),(99,.3),(105,-.6),(108,-1.4),(117,.3),(120,-.4),(126,1.1),
    (180,-.2),(186,-1.5),(189,-2.2),(192,-1.6),(198,-.65),(201,-2.6)],
6: [(48,-2.4),(54,-.6),(57,-1.8),(63,.15),(69,-1.8),(75,.2),(81,-1.6),
    (90,-1.9),(96,-.8),(102,.4),(105,-1.4),(108,-2),(114,-.4),(117,.25),(120,-.4),(126,1.2),
    (180,-.9),(183,-1.4),(189,-2.7),(192,-2.3),(198,-1),(201,-3.2)],
7: [(60,-.4),(63,1.15),(69,-1.6),(72,-.2),(75,1.1),(78,-.1),(81,-1.1),
    (108,-1.8),(111,-.85),(117,.45),(120,-.25),(123,.85),(126,1.55),
    (181,-1.4),(183,.05),(189,-2),(193,-1.3),(195,-.25),(198,.1),(201,-2.8)],
8: [(48,-2.2),(49,-.65),(50.5,-2),(51,.15),(52.5,-1.4),(54,.65),(56,-.95),(59,-2.6),
    (60,-.2),(63,.6),(65,-1.5),(66,-.65),(69,-1.8),(126,-1.5),(128,.25),
    (180,-2),(181,-.9),(183,-.15),(185.5,-2.1),(186,-.85),(189,-2.2),
    (192,-2.6),(195,-1),(198,-.5),(201,-2.5),(203,-4.3)],
9: [(36,-2),(37,-.5),(38.5,-1.9),(39,.25),(41,-1.4),(42,-.55),(45,-2),
    (72,-1),(75,.4),(78,-.6),(81,-1.8),(84,-1.5),(87,.15),(93,-2.15),
    (96,-.65),(99,.15),(102,.5),(105,-1.6),(180,-1.5),(186,-.9),(189,-2.6),(192,-2),(198,-1.6),(201,-3.6)]}
def phrase(t,i):
    old=re.search(r'Instruments/(LR4\w+)',t)[1]
    tag=old.replace('LR4','LRC')
    code=(m.fx/old).read_text().replace('desc:Redhood '+old,'desc:Redhood '+tag)
    notes=[];on={};tick=0
    for delta,status,key,vel in re.findall(r' E (\d+) (..) (..) (..)',t):
        tick+=int(delta)
        if status.startswith('9'):on[key]=tick/480
        if status.startswith('8'):
            q=on.pop(key)
            if q<132 or q>=180:notes.append((q,int(key,16),tick/480))
    notes.sort()
    rows=[]
    wind=i in (8,9)
    for j,(q,k,end) in enumerate(notes):
        length=sec(end)-sec(q)
        assert length>0
        tail=q>=180
        breath=j+1==len(notes) or sec(notes[j+1][0])-sec(end)>.215
        fresh=j==0 or sec(q)-sec(notes[j-1][2])>.205 or q in (48,60,72,84,96,108,120,126,180,192)
        repeated=j and notes[j-1][1]==k
        db=np.interp(q,*zip(*shape[i]))-(1.35 if length<.23 else 0)
        offset=.009 if fresh else (.174 if repeated else .060+(j%4)*.029)
        attack=min(length*.35,(.078 if wind else .145) if fresh else (.048 if wind else .095))
        release=(.067 if wind else .119) if breath or length<.32 else (.083 if wind else .147)
        swell=(.29 if wind else .32) if length>.55 else .14
        dip=.13 if i in (6,7) and length>1.65 and not tail else 0
        fall=.69 if breath else (.43 if tail else .21)
        peak=.46 if wind else (.37 if i==3 else .58)
        params=[length,attack,release,swell,dip,fall,peak]
        state=' '.join(f'row[{n}]={v:.6f};' for n,v in enumerate(params))
        rows.append(f'note=={k} && abs(now-{sec(q):.6f})<.065 ? (voice[6]*={10**(db/20):.7f}; voice[2]={offset:.6f}*sample_rate; {state});')
    marker='now=play_position+clock/srate;'
    assert code.count(marker)==1
    (m.fx/tag).write_text(code.replace(marker,marker+'\n'+'\n'.join(rows)))
    print(tag,len(notes),flush=True)
    return t.replace('/'+old+'"','/'+tag+'"')

def build():
    base=project.read_text(encoding='utf8')
    parts=base.split('  <TRACK\n')
    for i in shape:parts[i+1]=phrase(parts[i+1],i)
    text='  <TRACK\n'.join(parts)
    items=lambda s:re.findall(r'    <ITEM\n.*?\n    >',s,re.S)
    assert len(items(text))==18 and items(text)==items(base)
    assert text.replace('Instruments/LRC','Instruments/LR4')==base
    p=out/(title+'.rpp')
    p.write_text(text,encoding='utf8')
    (out/'Credits.txt').write_text(credit,encoding='utf8')
    m.render(p,'redFullC')
    export()

def export():
    wav=m.tmp/'redFullC.wav'
    ref=m.tmp/'lrPunch.wav'
    if not ref.exists():m.render(project,'lrPunch')
    a,s=sf.read(wav);b,_=sf.read(ref)
    assert s==sr and a.shape==b.shape
    for start,end in [(0,24),(26,58),(61,83),(90,119),(121,138),(141,149)]:
        sl=slice(sr*start,sr*end)
        diff=np.max(abs(a[sl]-b[sl]))
        print(start,end,diff,flush=True)
        if start==90:
            # Allow residual tails and voice recycling only below -66 dB peak / -95 dB RMS.
            assert diff<.0005 and np.mean((a[sl]-b[sl])**2)<10**(-9.5)
            for instrument in ('First','Second','Celli','Clarinet','Flute'):
                rows=lambda tag:[line for line in (m.fx/(tag+instrument)).read_text().splitlines()
                    if 'abs(now-' in line and 90.4<=float(line.split('now-')[1].split(')')[0])<119.62]
                assert rows('LR4') and rows('LRC')==rows('LR4')
        elif start in (0,141):assert diff<.00001
        else:assert diff>.001
    assert np.max(abs(a[-3200:]))<.001
    shutil.copyfile(wav,out/(title+'.wav'))
    for ext in ['wav','mp3']:
        f=out/(title+'.'+ext)
        if ext=='mp3':
            subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(wav),'-metadata','title=Little Red','-metadata','comment='+credit,'-b:a','320k',str(f)],check=True)
        print(ext,levels(f))
if __name__=='__main__':build()
