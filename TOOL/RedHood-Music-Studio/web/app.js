'use strict';
const $=id=>document.getElementById(id), audio=$('mainAudio');
const colors=['#a64132','#356956','#75618d','#8b5722','#3a6881','#805f65','#414835','#52667a'];
const t=new Intl.NumberFormat('en-US',{maximumFractionDigits:2});
let score=null, url='', ready=false, busy=false, mp4=null, triggers=[];
function msg(id,text,bad=false){$(id).textContent=text;$(id).classList.toggle('error',bad)}
async function api(path,body){
  const r=await fetch('/api/'+path,body===undefined?{}:{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(body)});
  if(!r.ok){let note;try{note=(await r.json()).error}catch{}throw Error(note||('本地服务错误：'+r.status))}
  return r;
}
const wt=()=>60/score.eighthsPerMinute;
const full=()=>score.totalUnits*wt()+.6;
function time(n){n=Math.max(0,Math.floor(n||0));return Math.floor(n/60)+':'+String(n%60).padStart(2,'0')}
function elem(tag,txt,cls){const e=document.createElement(tag);if(txt!==undefined)e.textContent=txt;if(cls)e.className=cls;return e}
function svg(tag,attrs){const e=document.createElementNS('http://www.w3.org/2000/svg',tag);for(const [k,v]of Object.entries(attrs))e.setAttribute(k,v);return e}
function controls(){
  for(const id of ['playBtn','restartBtn','seek'])$(id).disabled=!ready;
  for(const id of ['midiBtn','saveScore','applyScore','saveReview','copyReview'])$(id).disabled=!score||busy;
  $('mp4Btn').disabled=!score||busy||mp4===false;
  for(const el of triggers)el.disabled=!ready;
}
function paint(){
  if(!score)return;
  const at=audio.currentTime||0, u=Math.min(score.totalUnits-.0001,at/wt()), active=score.sections.findIndex(s=>u>=s.start&&u<s.end);
  $('activeSection').textContent=active<0?'':score.sections[active].name;
  triggers.forEach((btn,i)=>btn.setAttribute('aria-current',String(active===i)));
  $('clock').textContent=time(at)+' / '+time(Number.isFinite(audio.duration)?audio.duration:full());
  $('seek').value=at;
  $('cursor').style.left=Math.min(100,at/(score.totalUnits*wt())*100)+'%';
  $('playBtn').textContent=audio.paused?'▶ 播放':'Ⅱ 暂停';
}
function draw(){
  $('title').textContent=score.title;$('subtitle').textContent=score.subtitle;
  $('meta').textContent='6/8 拍　·　♩. = '+t.format(score.eighthsPerMinute/3)+'　·　'+score.voices.length+' 个声部　·　约 '+Math.round(full())+' 秒';
  $('seek').max=full();
  const nav=$('sections');nav.replaceChildren();
  triggers=score.sections.map((s,i)=>{const b=elem('button',String(i+1).padStart(2,'0')+' · '+s.name);b.style.flexGrow=s.end-s.start;b.append(elem('small',time(s.start*wt())+' · '+s.english));b.addEventListener('click',()=>jump(s.start*wt()));nav.append(b);return b;});
  const lg=$('legend');lg.replaceChildren();const root=$('pianoRoll');root.replaceChildren();
  const x=u=>900*u/score.totalUnits;
  for(let u=0;u<=score.totalUnits;u+=6)root.append(svg('line',{x1:x(u),x2:x(u),y1:0,y2:160,stroke:'#d4ccbb','stroke-width':1}));
  score.sections.slice(1).forEach(s=>root.append(svg('line',{x1:x(s.start),x2:x(s.start),y1:0,y2:160,stroke:'#9a8c79','stroke-width':2})));
  let low=127,high=0;for(const v of score.voices)for(const n of v.notes){low=Math.min(low,n[2]);high=Math.max(high,n[2])}
  const y=p=>144-(p-low)*128/Math.max(1,high-low);
  score.voices.forEach((v,i)=>{
    const c=colors[i%colors.length], item=elem('span',v.name), sw=elem('i',undefined,'swatch');sw.style.setProperty('--swatch',c);item.prepend(sw);lg.append(item);
    for(const [a,l,p,vel,m]of v.notes){const rect=svg('rect',{x:x(a),y:y(p)-2,width:Math.max(2,x(l)-1),height:5,rx:1.3,fill:c,opacity:Math.min(1,.48+vel/230)});const title=svg('title',{});title.textContent=v.name+' · MIDI '+p+' · 力度 '+vel+' · '+t.format(a*wt())+' 秒'+(m?' · '+m:'');rect.append(title);root.append(rect);}
  });
  const ticks=$('ticks');ticks.replaceChildren();score.sections.forEach(s=>{const a=elem('span',time(s.start*wt()));a.style.left=x(s.start)/9+'%';ticks.append(a);});
  const review=$('review');review.replaceChildren();
  const cards=elem('div',undefined,'cards');
  for(const [i,s] of score.sections.entries()){const card=elem('div',undefined,'card');card.append(elem('h3',String(i+1).padStart(2,'0')+' · '+s.name),elem('p',s.note));cards.append(card)}review.append(cards);
  const motifs=elem('div',undefined,'motifs');
  for(const m of score.motifs){
    const p=elem('p');p.append(elem('strong',m.name+'（'+m.id+'）：'),document.createTextNode(m.description+' 出现于：'+(score.sections.filter(s=>score.voices.some(v=>v.notes.some(n=>n[4]===m.id&&n[0]>=s.start&&n[0]<s.end))).map(s=>s.name).join('、')||'未标注')));motifs.append(p);
  }
  review.append(motifs,elem('p',score.voices.map(v=>v.name+' '+v.notes.length+' 音').join('　/　'),'voicelist'));
  paint();controls();
}
function jump(s){if(ready){audio.currentTime=Math.max(0,Math.min(audio.duration,s));paint()}}
function waitForAudio(src){
  return new Promise((res,rej)=>{
    const cleanup=()=>{clearTimeout(timer);audio.removeEventListener('loadedmetadata',ok);audio.removeEventListener('error',fail)};
    const ok=()=>{cleanup();res()};const fail=()=>{cleanup();rej(Error('浏览器无法读取试听音频。'))};
    const timer=setTimeout(fail,15000);audio.addEventListener('loadedmetadata',ok);audio.addEventListener('error',fail);audio.src=src;
  });
}
async function setScore(next){
  msg('status','正在生成试听…');
  const wav=await (await api('wav',next)).blob(), nextUrl=URL.createObjectURL(wav);
  const was=audio.currentTime;
  ready=false;controls();audio.pause();
  try{await waitForAudio(nextUrl)}catch(e){URL.revokeObjectURL(nextUrl);if(url){try{await waitForAudio(url);ready=true;audio.currentTime=was}catch{}}throw e}
  if(url)URL.revokeObjectURL(url);url=nextUrl;score=next;ready=true;audio.currentTime=0;$('scoreEditor').value=JSON.stringify(score,null,2);
  draw();msg('status','');
}
function file(blob,name){const u=URL.createObjectURL(blob), a=elem('a');a.href=u;a.download=name;document.body.append(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(u),30000);}
function reviewText(){
  const out=['# '+score.title,'',score.subtitle,'','节拍：6/8；每分钟 '+score.eighthsPerMinute+' 个八分音符（附点四分音符约 '+t.format(score.eighthsPerMinute/3)+' BPM）；谱面长 '+t.format(score.totalUnits*wt())+' 秒（不含尾音）。','','## 曲段'];
  for(const s of score.sections)out.push('- '+s.name+' | '+s.english+' | '+t.format(s.start*wt())+'–'+t.format(s.end*wt())+' 秒 | '+s.note);
  out.push('','## 动机和复用');
  for(const m of score.motifs){
    out.push('- '+m.id+' · '+m.name+'：'+m.description);
    for(const s of score.sections){const rows=score.voices.map(v=>[v,v.notes.filter(n=>n[4]===m.id&&n[0]>=s.start&&n[0]<s.end)]).filter(r=>r[1].length);if(rows.length)out.push('  - '+s.name+'：'+rows.map(([v,ns])=>v.name+'（'+ns.map(n=>t.format(n[0])).join('、')+'）').join('；')+'（数字为八分音符单位）')}
  }
  out.push('','## 声部与音符','每行：起点 | 长度 | 音高名（MIDI 音高） | 力度 | 动机。起点和长度以八分音符为单位。');
  const pitches=['C','C♯','D','D♯','E','F','F♯','G','G♯','A','A♯','B'];
  for(const v of score.voices){out.push('','### '+v.name+'（GM '+v.program+'，从 0 起算；'+v.patch+'；声像 '+v.pan+'；增益 '+v.gain+'）');for(const [a,l,p,vel,m]of v.notes)out.push('- '+t.format(a)+' | '+t.format(l)+' | '+pitches[p%12]+(Math.floor(p/12)-1)+'（'+p+'） | '+vel+' | '+(m||'—'))}
  return out.join('\n')+'\n';
}
audio.addEventListener('timeupdate',paint);audio.addEventListener('seeked',paint);audio.addEventListener('pause',paint);audio.addEventListener('play',paint);audio.addEventListener('ended',paint);
$('playBtn').onclick=async()=>{try{if(audio.paused){if(audio.ended)audio.currentTime=0;await audio.play();msg('status','')}else audio.pause()}catch(e){msg('status','无法播放：'+e.message,true)}};
$('restartBtn').onclick=()=>jump(0);
$('repeatBox').onchange=e=>{audio.loop=e.currentTarget.checked};
$('seek').oninput=e=>jump(Number(e.currentTarget.value));
$('saveScore').onclick=()=>file(new Blob([JSON.stringify(score,null,2)+'\n'],{type:'application/json'}),'score.json');
$('saveReview').onclick=()=>file(new Blob([reviewText()],{type:'text/markdown;charset=utf-8'}),'score-review.md');
$('copyReview').onclick=async()=>{try{await navigator.clipboard.writeText(reviewText());msg('reviewStatus','审阅稿已复制。')}catch{msg('reviewStatus','无法访问剪贴板，可以用「下载 Markdown」。',true)}};
$('loadScore').onchange=async e=>{const f=e.target.files[0];if(!f)return;try{if(f.size>2*1024*1024)throw Error('乐谱文件太大。');$('scoreEditor').value=await f.text();msg('editorStatus','已读入「'+f.name+'」。点「应用并试听」提交。')}catch(err){msg('editorStatus',err.message,true)}e.target.value='';};
$('applyScore').onclick=async()=>{
  let next;try{next=JSON.parse($('scoreEditor').value.replace(/^\uFEFF/,''))}catch{msg('editorStatus','JSON 格式不正确。请检查引号、逗号和括号。',true);return}
  busy=true;controls();msg('editorStatus','正在检查并刷新试听…');
  try{await setScore(await (await api('validate',next)).json());msg('editorStatus','已应用。试听和导出都使用这版乐谱。')}
  catch(e){msg('editorStatus',e.message,true);msg('status',ready?'未更新，仍可试听上一版。':'试听暂不可用。',!ready)}
  finally{busy=false;controls()}
};
for(const [id,fmt,ext]of [['midiBtn','MIDI','mid'],['mp4Btn','MP4','mp4']])$(id).onclick=async()=>{
  busy=true;controls();msg('status','正在导出 '+fmt+'…'+(ext==='mp4'?' 视频编码可能需要片刻。':''));
  try{file(await (await api(ext,score)).blob(),'little-red-riding-hood.'+ext);msg('status',fmt+' 已交给浏览器下载。')}catch(e){msg('status',fmt+' 导出未完成：'+e.message,true)}finally{busy=false;controls()}
};
(async()=>{
  api('info').then(r=>r.json()).then(i=>{mp4=i.mp4;if(!mp4)msg('capability',i.mp4Detail||'缺少 FFmpeg，暂不能导出 MP4。');controls()}).catch(()=>{});
  try{await setScore(await (await api('score')).json())}catch(e){msg('status','加载失败：'+e.message,true)}
})();
