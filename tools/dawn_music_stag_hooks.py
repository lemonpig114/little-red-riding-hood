"""Two lead rewrites over the same first-phase A2 arrangement."""
import dawn_music_stag_wild as wild
from dawn_music_stag import out, mix, line, m, extend, build, levels, credit, sf, np, subprocess
names=['A3 - Three Steps','A4 - The Leap']
# Six eighths per bar. Keep the answering cell constant across the first half.
steps='71 76 79/3 76'
leap='76/2 - 76 83/2'
a=[steps,'78/3 74/2 -',steps,'83/3 79/2 -',
   '72 76 81/3 76','71 74 79/3 74','75/2 76 78/2 75','76/2 - - - -']
b=[leap,'81 79 78/4',leap,'81 79 76/4',
   '81/2 - 81 84/2','83 81 79/4','78/2 76 75/2 71','76/2 - - - -']
versions=[
 [a,a[:4]+['72 76 79/3 76','74 78 81/3 78','83/3 81 79 76','75/3 71/2 -'],
  ['- - - 79/2 76','- - - 78/2 74','- - - 79/2 76','83/3 79/2 -',
   '69 72 76/3 72','71 75 78/3 75','72 76 79/2 78 76','75/2 - - - -'],
  a[:7]+['76/3 79/2 81'],
  ['76 79 83/3 79','81/3 78/2 -','79 83 86/3 83','78/3 74/2 -',
   '76 81 84/3 81','74 78 81/3 78','83/2 81 78/2 75','76/2 - - - -']],
 [b,b[:4]+['79/2 - 79 84/2','83 81 78/3 74','76/2 79 84/2 83','78/3 75/2 -'],
  ['- - - 76 83/2','- - - 81 79 78','- - - 76 83/2','81 79 76/4',
   '72/2 - 72 81/2','79 78 75/4','76/2 - 76 84/2','83/2 - - - -'],
  b[:7]+['76/2 78 79/2 81'],
  ['83/2 - 83 88/2','86 83 81/4','79/2 - 79 86/2','83 81 78/4',
   '81/2 - 81 84/2','83 81 78/4','78/2 76 75/2 71','76/2 - - - -']]]
def arrange(n):
    tr=wild.write()
    for i in (0,4,5):tr[i]=[event for event in tr[i] if event[0]>=240]
    for r,phrase in enumerate(versions[n]):
        assert len(phrase)==8
        for j,bar in enumerate(phrase):
            for t,k,d in line(bar):
                q=(r*8+j)*6+t
                v=(58 if d>=3 else 52 if d==2 else 46 if t==0 else 42)
                gate=.92 if d>=3 else .78
                if n==1 and t==0 and d==2:gate=.64
                tr[4].append((q,k,d*gate,round(v*(1.06 if r>=3 else 1))))
                if r in (1,3,4) and (d>=2 or r==4):tr[5].append((q+.02,k-12,d*gate,34 if r<4 else 40))
                if r>=3 and d>=2:tr[0].append((q+.032,k,d*gate*.96,20))
    return tr
def save(tag,file):
    wav=m.tmp/(tag+'.wav')
    lu,pk,_=levels(wav)
    subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(wav),'-af',f'volume={min(-18-lu,-1.6-pk)}dB','-metadata','comment='+credit,'-b:a','320k',str(file)],check=True)
    print(file.name,levels(file),flush=True)
def compare():
    parts=[]
    for tag in ['stagWild','stagHook0','stagHook1']:
        a,s=sf.read(m.tmp/(tag+'.wav'),frames=round(9.6*32000))
        a[-4800:]*=np.linspace(1,0,4800)[:,None]
        f=m.tmp/'introHook.wav'
        sf.write(f,a,s,subtype='PCM_24')
        lu,peak,_=levels(f)
        parts.append(np.pad(a*10**((-18-lu)/20),((0,12800),(0,0))))
    sf.write(m.tmp/'compareHook.wav',np.vstack(parts),s,subtype='PCM_24')
    save('compareHook',out/'A2 A3 A4.mp3')
if __name__=='__main__':
    scores=[arrange(i) for i in range(2)]
    for i in range(len(mix)):
        if i not in (0,4,5):assert scores[0][i]==scores[1][i]==wild.write()[i]
    patches={x[0]:extend(x[0],{k for tr in scores for q,k,d,v in tr[j]},'StagHook') for j,x in enumerate(mix)}
    def render(i):
        tag='stagHook'+str(i)
        build(i,scores[i],patches,bars=41,tempo_map={0:150},title=names[i],render_id=tag)
        save(tag,out/(names[i]+'.mp3'))
    with m.ThreadPoolExecutor(2) as pool:list(pool.map(render,[0,1]))
    compare()
