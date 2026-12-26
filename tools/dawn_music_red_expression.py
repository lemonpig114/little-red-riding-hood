"""Perform the Sonatina climax using note envelopes, phrase dynamics and bow changes."""
from dawn_music_red_sonatina import *
folder=dest/'Expression'
folder.mkdir(exist_ok=True)
original=(dest/'Little Red Sonatina.rpp').read_text(encoding='utf8')
bars=[float(t) for t in re.findall(r'    PT ([.\d]+) ',original)]
def sec(q):return float(np.interp(q,np.arange(len(bars))*3,bars))
# Hand drawn phrase levels in dB. Stagger high points, releases and breaths.
curves={
7:[(132,-1.6),(133,.4),(134.5,-1.9),(135,.7),(136.5,-2),(138,1.7),(141,-.7),(143,-3.4),(144,1),(147,.15),(148.5,-2.2),(150,1.3),(153,-.4),(156,-.6),(159,.9),(162,1.5),(164,-1.8),(165,.15),(167,-1.8),(168,.35),(170,1.9),(173,-.6),(174,.45),(176,-1.4),(177,.8)],
6:[(132,-1.8),(135,-.6),(138,1),(141,-1.5),(144,.3),(147,-1),(150,.8),(153,-2),(156,-.6),(162,1.2),(165,-1.1),(171,1.4),(177,-.9)],
3:[(132,.9),(135,-1.1),(138,.3),(141,-1.4),(144,.9),(150,1.2),(153,-.7),(156,1),(159,-.45),(162,1.1),(165,-.6),(168,1.3),(174,.6),(177,.1)],
9:[(132,-1.8),(133,-.3),(134.5,-3),(135,.2),(138,-1.1),(141,-2.4),(156,-1),(157,.4),(158.5,-2.7),(159,-.5),(162,-1.4),(165,-3.2)],
8:[(160.5,-2.6),(162,.6),(165,-1.8),(167,-3.2),(168,-.7),(170,.2),(173,-1.8),(174,-.3),(176,-2.4),(177,-1.8)]}
def score(t):
    q=0;playing={};events=[]
    for d,e,n,v in re.findall(r' E (\d+) (..) (..) (..)',t):
        q+=int(d); k=int(n,16)
        if e[0]=='9':playing[k]=q/480
        if e[0]=='8':
            a=playing.pop(k)
            if 132<=a<180:events.append((a,k,q/480))
    return sorted(events)
def patch(t,i):
    old=re.search(r'Instruments/(LR3\w+)',t)[1]
    tag=old.replace('LR3','LR4')
    code=(m.fx/old).read_text().replace('desc:Redhood '+old,'desc:Redhood '+tag)
    events=score(t);winds=i in (8,9)
    rows=[]
    for j,(q,k,end) in enumerate(events):
        dur=sec(end)-sec(q)
        gap=sec(q)-sec(events[j-1][2]) if j else 1.
        fresh=gap>.21 or q in (132,135,138,144,150,153,156,159,162,165,168,174,177)
        repeated=j and events[j-1][1]==k
        db=np.interp(q,*zip(*curves[i]))
        turn= q in (143,153,167,177) or (winds and q in (141,162,165,170))
        # Lighter bow on passing notes. Use distinct portions of the same real take.
        offset=(.006 if fresh else .086+.029*(j%4)) if not repeated else .205
        attack=min(dur*.29,(.062 if winds else .103) if fresh else (.045 if repeated else .055))
        release=(.05 if winds else .075) if turn or dur<.34 else (.082 if winds else .128)
        swell=(.23 if winds else .29) if dur>.52 else .12
        if i==3:swell=.18
        # Dip briefly at a virtual re-bow, with a second pressure peak on the high note.
        dip=.25 if q==170 and i==7 else (.14 if i==6 and q in (138,150,162,171) else 0)
        fall=.70 if turn else (.24 if winds else .16)
        vals=[dur,attack,release,swell,dip,fall,.49 if winds else (.38 if i==3 else .59)]
        assignments=' '.join(f'row[{n}]={v:.6f};' for n,v in enumerate(vals))
        rows.append(f'note=={k} && abs(now-{sec(q):.6f})<.065 ? (voice[6]*={10**(db/20):.7f}; voice[2]={offset:.6f}*sample_rate; {assignments});')
    code=code.replace('played=1; since=0;', 'played=1; since=0; row=1100+(voice-voices); row[0]=0; now=play_position+clock/srate;\n'+'\n'.join(rows))
    code=re.sub(r'v\[7\] \? v\[6\]\*=exp\(-1/\(srate\*([.\d]+)\)\);',r'row=1100+(v-voices); rel=row[0]>0 ? row[2] : \1; v[7] ? v[6]*=exp(-1/(srate*rel));',code)
    code=code.replace('    g=v[6]*attack',"""    row[0]>0 ? (
      u=min(1,age/row[0]);
      attack=min(1,age/row[1]);
      phase=u<row[6] ? u/row[6] : (1-u)/(1-row[6]);
      phr=(1-row[3]*.69+row[3]*sin(phase*$pi*.5));
      phr*=1-row[4]*exp(-((u-.57)^2)/.0028);
      phr*=1-row[5]*max(0,(u-.76)/.24)^2;
    );
    g=v[6]*attack""")
    assert 'rel=row' in code and 'phase=u' in code and len(events)>10
    (m.fx/tag).write_text(code)
    return t.replace('/'+old+'"','/'+tag+'"')

def build():
    h,*ts=original.rsplit('\n>',1)[0].split('  <TRACK\n')
    for i in curves:ts[i]=patch(ts[i],i)
    def project(tracks,p):
        text=h+''.join('  <TRACK\n'+t.rstrip()+'\n' for t in tracks)+'>\n'
        items=lambda x:re.findall(r'    <ITEM\n.*?\n    >',x,re.S)
        assert items(original)==items(text) and len(items(text))==18
        p.write_text(text,encoding='utf8')
        return p
    plain=project(ts,m.tmp/'lrTouchSource.rpp')
    for i,db in [(11,.9),(12,.65),(14,2.45),(15,1.15),(16,2.4),(17,.35)]:
        ts[i]=re.sub(r'(Instruments/Stage" ""\n        )([-\d.]+)',lambda a:a[1]+str(round(float(a[2])+db,2)),ts[i])
    kit=project(ts,folder/'Little Red Expression.rpp')
    (folder/'Credits.txt').write_text(credit,encoding='utf8')
    with m.ThreadPoolExecutor(2) as pool:list(pool.map(m.render,[plain,kit],['lrTouch','lrPunch']))

def listen():
    h,*ts=(folder/'Little Red Expression.rpp').read_text(encoding='utf8').rsplit('\n>',1)[0].split('  <TRACK\n')
    solo=m.tmp/'lrBowSource.rpp'
    solo.write_text(h+''.join('  <TRACK\n'+(t if i in (3,6,7,8,9,18) else t.replace('VOLPAN 1 ','VOLPAN 0 ')).rstrip()+'\n' for i,t in enumerate(ts))+'>\n',encoding='utf8')
    m.render(solo,'lrBow')
    def export(title,clips):
        pieces=[]
        for tag,start,dur in clips:
            x,s=sf.read(m.tmp/(tag+'.wav'),start=round(start*sr),frames=round(dur*sr))
            assert s==sr
            x[:1280]*=np.linspace(0,1,1280)[:,None]
            x[-9600:]*=np.linspace(1,0,9600)[:,None]
            tmp=m.tmp/'lrTouchPreview.wav'
            sf.write(tmp,x,s,'PCM_24')
            lu,pk,_=levels(tmp)
            db=-19-lu
            assert pk+db < -1
            pieces.append(np.pad(x*10**(db/20),((0,s//2),(0,0))))
        sf.write(tmp,np.vstack(pieces),s,'PCM_24')
        path=folder/(title+'.mp3')
        subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(tmp),'-metadata','comment='+credit,'-b:a','320k',str(path)],check=True)
        print(title,levels(path),sf.info(path).duration,flush=True)
    export('Crest Drums',[('lrPunch',87.85,36.5)])
    export('Crest Expression',[('lrTouch',87.85,36.5)])
    export('Compare ABC',[(k,t,9.5) for t in (89.4,108.4) for k in ['lrSonatina','lrTouch','lrPunch']])
    export('Bows AB',[(k,107.85,11.5) for k in ['lrSSOsolo','lrBow']])

if __name__=='__main__':
    build()
    listen()
