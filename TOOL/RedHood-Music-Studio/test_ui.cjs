// Dependency-free front-end integration harness (Node 18+). Uses the production
// HTML, client JS and real HTTP endpoints; DOM/media transport are test doubles.
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const base = process.argv[2] || 'http://127.0.0.1:8734/';
const blobs = new Map(), downloads = new Map();
let serial = 0;
const fakeURL = {
  createObjectURL(blob) { const key = 'blob:test/' + ++serial; blobs.set(key, blob); return key; },
  revokeObjectURL(key) { blobs.delete(key); }
};
class Element {
  constructor(tag='div') {
    this.tag = tag; this.events = new Map(); this.children = []; this.attrs = {};
    this.style = {setProperty(k,v){ this[k] = v; }};
    this.classList = {toggle() {}};
    this.disabled = false; this.value = '';
  }
  addEventListener(k, f) { this.events.set(k, [...(this.events.get(k) || []), f]); }
  removeEventListener(k, f) { this.events.set(k, (this.events.get(k) || []).filter(x => x !== f)); }
  dispatch(k) { for(const f of this.events.get(k) || []) f({target:this,currentTarget:this}); }
  append(...v) { this.children.push(...v); }
  prepend(...v) { this.children.unshift(...v); }
  replaceChildren(...v) { this.children = v; }
  remove() {}
  setAttribute(k,v){ this.attrs[k] = String(v); }
  click() {
    if(this.tag === 'a') { downloads.set(this.download,blobs.get(this.href)); return; }
    assert.ok(!this.disabled, 'attempted disabled control');
    this.dispatch('click');
    return this.onclick?.({target:this,currentTarget:this});
  }
}
class Media extends Element {
  constructor(){ super('audio'); this.paused=true; this.duration=NaN; this.currentTime=0; this.loop=false; }
  set src(key) { (async () => {
    const file = blobs.get(key), b = Buffer.from(await file.arrayBuffer());
    assert.equal(b.toString('ascii',0,4),'RIFF');
    this.duration = b.readUInt32LE(40)/b.readUInt32LE(28);
    queueMicrotask(()=>this.dispatch('loadedmetadata'));
  })().catch(()=>this.dispatch('error')); }
  async play(){ this.paused=false; this.dispatch('play'); }
  pause(){ this.paused=true; this.dispatch('pause'); }
}
async function run() {
  const response = await fetch(base);
  assert.equal(response.status,200);
  assert.match(response.headers.get('content-security-policy'),/connect-src 'self'/);
  const html = await response.text();
  const entries = [...html.matchAll(/ id="([^"]+)"/g)].map(([,id])=>[id,new Element()]);
  const els = new Map(entries);
  const el=id=>{assert.ok(els.has(id), 'id missing from production HTML: '+id);return els.get(id);};
  const player = new Media();
  els.set('mainAudio',player);
  const document = {getElementById:el,body:new Element('body'),createElement:t=>new Element(t),
    createElementNS:(_,t)=>new Element(t),createTextNode:x=>x};
  let copied = '';
  const ctx = {
    document, URL:fakeURL, Blob, Intl, fetch:(u,opts)=>fetch(new URL(u,base),opts),
    navigator:{clipboard:{async writeText(text){copied=text;}}},
    setTimeout:(fn,delay)=>{const t=setTimeout(fn,delay);t.unref();return t;},clearTimeout
  };
  vm.createContext(ctx);
  const js = await (await fetch(new URL('/app.js',base))).text();
  vm.runInContext(js,ctx);
  const deadline = Date.now()+60000;
  while(!el('title').textContent?.includes('门那边') || !Number.isFinite(player.duration)) {
    if(Date.now()>deadline) throw Error('UI load timeout: '+el('status').textContent);
    await new Promise(r=>setTimeout(r,30));
  }
  assert.ok(!el('playBtn').disabled);
  assert.ok(Math.abs(player.duration-36.6)<.001);
  assert.equal(el('pianoRoll').children.filter(n=>n.tag==='rect').length,109);
  await el('playBtn').click();
  assert.equal(player.paused,false);
  player.currentTime=.8;player.dispatch('timeupdate');
  assert.equal(el('seek').value,.8);
  await el('playBtn').click();
  assert.equal(player.paused,true);
  el('sections').children[1].click();
  assert.equal(el('activeSection').textContent,'林间小路');
  el('sections').children[2].click();
  assert.equal(el('activeSection').textContent,'门那边');
  assert.ok(Math.abs(player.currentTime-21.6)<.00002);
  el('seek').value=6;
  el('seek').oninput({currentTarget:el('seek')});
  assert.equal(el('activeSection').textContent,'外婆家');
  el('restartBtn').click();
  assert.equal(player.currentTime,0);
  el('repeatBox').checked=true;
  el('repeatBox').onchange({currentTarget:el('repeatBox')});
  assert.equal(player.loop,true);
  await el('copyReview').click();
  assert.match(copied,/动机和复用/);
  assert.match(copied,/声部与音符/);
  if(process.env.WRITE_SAMPLE_REVIEW) fs.writeFileSync('examples/score-review.md',copied);
  el('scoreEditor').value='{';
  await el('applyScore').click();
  assert.match(el('editorStatus').textContent,/JSON/);
  const original=await (await fetch(new URL('/api/score',base))).json();
  const renamed={...original,title:'小红帽：试音'};
  el('loadScore').files=[new Blob([JSON.stringify(renamed)])];
  Object.defineProperty(el('loadScore').files[0],'name',{value:'test.json'});
  await el('loadScore').onchange({target:el('loadScore')});
  assert.match(el('editorStatus').textContent,/已读入/);
  await el('applyScore').click();
  assert.equal(el('title').textContent,'小红帽：试音');
  assert.match(el('editorStatus').textContent,/已应用/);
  await el('midiBtn').click();
  const midi = Buffer.from(await downloads.get('little-red-riding-hood.mid').arrayBuffer());
  assert.equal(midi.toString('ascii',0,4),'MThd');
  await el('mp4Btn').click();
  const mp4 = Buffer.from(await downloads.get('little-red-riding-hood.mp4').arrayBuffer());
  assert.equal(mp4.toString('ascii',4,8),'ftyp');
  console.log('PASS: live HTTP + production JS: load, play/pause event wiring, seek, repeat, section jump, copy review, import, invalid/valid edits, MIDI and MP4 download; DOM/audio engine simulated.');
}
run().catch(e=>{console.error(e);process.exitCode=1;});
