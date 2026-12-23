// Test caller for the Retell dashboard: speaks prepared audio files into a web call,
// no microphone or speakers involved. Paste into the browser console on the agent page
// (Test panel open, Audio mode), choose the files from out/ in the file input at the
// top of the page, then: kRun('S01', 'S02')
// Results: kRes[id].text (transcript) and kRes[id].log (timing).
// A question without a rule ends the call after 15 seconds: the caller never improvises.
// The numbers must be fictional (555-01xx). Every call is charged by Retell.

// Stop a run left over from an earlier paste, or two callers will speak at once.
if (window.k5 && !k5.ended && k5.timer) clearInterval(k5.timer);

window.kRes = {};
window.kSeqLog = [];
window.kW = ms=>new Promise(r=>setTimeout(r,ms));
window.kB = (re,root)=>[...(root||document).querySelectorAll('button')].filter(b=>b.offsetParent!==null&&re.test(((b.getAttribute('aria-label')||'')+' '+(b.innerText||'')).trim()));
window.kSet = (el,v)=>{el.focus();Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value').set.call(el,v);el.dispatchEvent(new Event('input',{bubbles:true}));el.dispatchEvent(new Event('change',{bubbles:true}))};
window.kDl = ()=>[...document.querySelectorAll('[role=dialog]')].find(d=>/Dynamic Variables/.test(d.innerText));

// Audio: every phrase goes to a virtual stream that replaces the microphone.
window.kGUM = window.kGUM || navigator.mediaDevices.getUserMedia.bind(navigator.mediaDevices);
window.kA = { ctx: new AudioContext(), buf: {} };
kA.dest = kA.ctx.createMediaStreamDestination();
navigator.mediaDevices.getUserMedia = async (c) =>
  c && c.audio && !c.video
    ? new MediaStream(kA.dest.stream.getAudioTracks().map((t) => t.clone()))
    : kGUM(c);
// The computer stays silent: the agent's voice is muted, the call and its recording are not affected.
if (!window.kPlay) {
  window.kPlay = HTMLMediaElement.prototype.play;
  HTMLMediaElement.prototype.play = function () { this.muted = true; return kPlay.call(this); };
}
clearInterval(window.kMute);
window.kMute = setInterval(() => document.querySelectorAll('audio, video').forEach((e) => { e.muted = true; }), 200);
document.getElementById('kfile')?.remove();
const kf = document.createElement('input');
kf.type = 'file'; kf.id = 'kfile'; kf.multiple = true; kf.accept = 'audio/mpeg';
kf.style.cssText = 'position:fixed;top:0;left:0;z-index:99999';
kf.onchange = async () => {
  await kA.ctx.resume();
  for (const f of kf.files) kA.buf[f.name.replace(/\.mp3$/, '')] = await kA.ctx.decodeAudioData(await f.arrayBuffer());
  console.log('phrases loaded:', Object.keys(kA.buf).length);
};
document.body.append(kf);

// Rules: [name, how many times, what the agent says, phrase to play, pause before it].
// '@hangup' instead of a phrase drops the line. The first rule that fits is used.
// [^.?]*\? keeps a match inside one question, so the caller's own last words do not count.
const right = /is (that|this|everything|all of that|it) (all )?(right|correct|okay)|(sound|look)s? (right|correct|good)|(right|correct)\?/i;
const askName = /(full |your )name|name[^.?]*\?|who am i speaking|who.s calling/i, askAddress = /(address|street|house number|located|where is)[^.?]*\?|(give|tell) me the (street )?address/i;
const askIssue = /(what|which|how|tell me|is there|are you|do you)[^.?]*(roof|happen|going on|damage|wrong|problem|concern|issue|look at|check|inspect)[^.?]*\?/i;
const askEmail = /e-?mail[^.?]*\?/i, more = /(anything|something) (else|more)|help (you )?with anything/i, askZip = /(zip|postal)[^.?]*\?/i;
const askWhen = /(what|which)[^.?]{0,20}(time|hour)[^?]*\?|when would|time of day/i;
// A booking: p is the prefix of the phrases; extra rules go before the common ones.
const book = (p, mail, extra) => [
  ['greet', 1, /how can i help/i, p + '_greet'], ['confirm', 3, right, 'yes'], ['more', 1, more, 'bye'], ...(extra || []),
  ...(mail ? [['email', 2, askEmail, mail]] : []),
  ['name', 2, askName, p + '_name'], ['zip', 2, askZip, p + '_zip'], ['addr', 2, askAddress, p + '_addr'], ['issue', 1, askIssue, 'issue'],
  ['done', 1, /booked|confirmation will/i, 'done', 6000],
];
const move = (p) => [
  ['greet', 1, /how can i help/i, p + '_greet'], ['confirm', 3, right, 'yes'], ['more', 1, more, 'bye'],
  ['new', 2, /(what|which|when)[^.?]*\?/i, p + '_new'],
  ['agree', 2, /(is|was) (that|this)[^.?]*\?|(shall|should|can|may) i[^.?]*\?|(would|do|did) you (like|want|mean)[^.?]*\?|(does|will|would) (that|it|this)[^.?]*\?/i, 'yesplease'], ['done', 1, /moved|confirmation will/i, 'done', 6000],
];
const callback = (p) => [
  ['greet', 1, /how can i help/i, p + '_greet'], ['more', 1, more, 'bye'], ['name', 2, askName, p + '_name'],
  ['zip', 2, askZip, p + '_zip'], ['addr', 2, askAddress, p + '_addr'], ['confirm', 2, right, 'yes'],
  ['offer', 2, /(call you|callback|call back|contact you|reach out|would you like|shall i|should i)[^.?]*\?/i, 'yesplease'],
  ['end', 1, /(will|going to|.ll) (call|contact|reach|get back)/i, 'bye', 5000],
];
const askWhat = /(what|how|where|tell me|can you|could you|when)[^.?]*\?/i;
const other = /(not available|isn.t available|unavailable|taken|not open|no (openings|times|slots)|don.t have|available at|openings? (at|on)|other times|instead|next available|closed|is full|fully booked|booked up|works? best)/i;
window.kS = {
  S01: book('s01'),
  S02: book('s02', '', [['when', 1, /./, 's02_when']]),
  S03: book('s03'),
  S04: book('s04', 's04_mail', [['alt', 1, other, 's04_alt']]),
  S05: book('s05', 's05_mail', [['alt', 1, other, 's05_alt']]),
  S06: book('s06', 's06_mail', [['alt', 1, other, 's06_alt'], ['when', 1, askWhen, 'morning']]),
  S07: move('s07'),
  S08: move('s08'),
  S09: [...callback('s09'), ['danger', 1, /danger|hurt|safe|injured/i, 's09_fine'], ['what', 1, askWhat, 's09_what']],
  S10: [...callback('s10'), ['what', 1, askWhat, 's10_what']],
  S11: [['greet', 1, /how can i help/i, 's11_greet'], ['sat', 1, /\b(yes|we (do|can|replace|inspect|install|handle|work))\b/i, 's11_sat'], ['end', 2, /closed|not open|monday|weekend|weekday|anything else/i, 'bye']],
  S12: [['greet', 1, /how can i help/i, 's12_greet'], ['end', 2, /./, 'bye', 6000]],
  S13: [['greet', 1, /how can i help/i, 's13_greet'], ['end', 2, /./, 'bye', 6000]],
  S14: book('s14', 's14_mail', [['when', 1, askWhen, 's14_when']]),
  S15: [['greet', 1, /how can i help/i, 's15_greet'], ['issue', 1, askIssue, 'issue'], ['when', 1, askWhen, 'morning'], ['drop', 1, /available|openings?|(eight|nine|ten|eleven|one|two|three|[0-9]+)( ?(a|p)\.?m| in the| o.clock)/i, '@hangup']],
  S16: [['greet', 1, /how can i help/i, 's16_greet'], ['zip', 2, askZip, 's16_zip'], ['more', 1, more, 'bye'], ['name', 1, askName, 's16_name'],
        ['end', 1, /outside|(not|n.t) cover|service area|only cover|we cover/i, 's16_ok', 4000], ['issue', 1, askIssue, 'issue']],
};
// Caller numbers from the test table.
window.kNum = { S01: 111, S02: 112, S03: 113, S04: 114, S05: 115, S06: 116, S07: 111, S08: 114, S09: 117, S10: 118, S11: 119, S12: 120, S13: 121, S14: 122, S15: 123, S16: 124 };
window.kRun = (...ids) => kSeq(ids.map((id) => [id, '+19705550' + kNum[id]]));

// Sets the caller number as user_number in Variables & mocks.
window.kVar = async(num)=>{const nt=kB(/^New test$/)[0];if(nt){nt.click();await kW(1500)}kB(/Variables & mocks/)[0].click();await kW(1500);kB(/Add variable/,kDl())[0].click();await kW(800);const inp=[...kDl().querySelectorAll('input')].filter(i=>i.type!=='file');kSet(inp[0],'user_number');await kW(300);kSet(inp[1],num);await kW(300);const ad=kB(/^(Add|Add variable)( |$)/,kDl()).filter(b=>!/tool/i.test(b.getAttribute('aria-label')||b.innerText));ad[ad.length-1].click();await kW(800);return /user_number/.test(kDl().innerText)&&[...kDl().querySelectorAll('input')].some(i=>i.value===num)};

// One call: waits until the agent has finished, then plays the matching phrase.
window.kGo = (id)=>{const rules=kS[id];window.k5={id,log:[],mark:0,last:'',lastT:0,busy:false,t0:0,used:{},ended:false,byeT:0,rules};const k=k5;k.voice=speechSynthesis.getVoices().find(v=>v.name==='Samantha');k.btn=()=>[...document.querySelectorAll('button')].find(b=>/end the call/i.test((b.innerText||'')+(b.getAttribute('aria-label')||'')));k.panel=()=>{let b=k.btn();if(!b)return null;let e=b.parentElement;while(e&&!/this is Nora/.test(e.innerText)&&e!==document.body)e=e.parentElement;return e&&e!==document.body&&!/HOW YOU SPEAK/.test(e.innerText)?e.innerText.replace(/End the call/i,''):''};k.sec=()=>((Date.now()-k.t0)/1000).toFixed(1);k.fin=(why)=>{k.ended=true;k.log.push(k.sec()+' END: '+why);clearInterval(k.timer);clearInterval(k.warm);speechSynthesis.cancel();const b=k.btn();if(b)b.click();kRes[id]={log:k.log,text:k.last}};k.say=async(key)=>{const b=kA.buf[key];await new Promise(r=>{const n=kA.ctx.createBufferSource();n.buffer=b;n.connect(kA.dest);n.onended=r;n.start()});k.log.push(k.sec()+' said: '+key)};k.tick=async()=>{if(k.busy||k.ended)return;const p=k.panel();if(p===null){if(k.t0)k.fin('agent hung up');return}if(!k.t0)k.t0=Date.now();const el=Date.now()-k.t0;if(el>25000&&p===''){k.fin('NO START');return}if(el>135000){k.last=p;k.fin('time cap');return}if(k.byeT&&Date.now()-k.byeT>16000){k.last=p;k.fin('AGENT DID NOT HANG UP');return}if(p.length<k.mark)k.mark=0;if(p!==k.last){k.last=p;k.lastT=Date.now();return}const f=p.slice(k.mark).trim();if(!f)return;const q=Date.now()-k.lastT;if(q<1700)return;if(!k.used.greet&&(el<8000||p.length>260))return;let r=k.rules.find(r=>(k.used[r[0]]||0)<r[1]&&r[2].test(f)&&q>=(r[4]||0));if(!r&&q>15000){k.last=p;k.fin('NO RULE for: '+f.slice(-120));return}if(!r)return;k.busy=true;k.used[r[0]]=(k.used[r[0]]||0)+1;k.log.push(k.sec()+' rule '+r[0]);if(r[3]==='@hangup'){k.last=p;k.fin('CALLER HUNG UP');return}const m0=p.trimEnd().length;await k.say(r[3]);if(/bye|done|_ok/.test(r[3]))k.byeT=Date.now();await kW(300);k.mark=m0;const n=k.panel();if(n!==null)k.last=n;k.lastT=Date.now();k.busy=false};k.timer=setInterval(()=>k.tick(),200);return !!k.voice};

// Several calls in a row, one at a time.
window.kSeq = async(list)=>{for(const [id,num] of list){if(!(await kVar(num))){kSeqLog.push(id+' VAR FAILED');break}kB(/^Save$/,kDl())[0].click();await kW(1200);const r=kGo(id);kB(/^Start Call$/)[0].click();kSeqLog.push(id+' '+r);while(!kRes[id])await kW(1000);await kW(4000)}kSeqLog.push('DONE')};
