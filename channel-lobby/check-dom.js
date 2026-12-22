const {JSDOM,VirtualConsole}=require('jsdom');const fs=require('fs');
const vc=new VirtualConsole();const errs=[];vc.on('jsdomError',e=>{if(!/Not implemented|parse CSS/.test(e.message))errs.push(e.message.slice(0,200))});vc.on('error',(...a)=>errs.push('console: '+a.map(String).join(' ').slice(0,220)));
const html=fs.readFileSync(__dirname+'/phone.html','utf8');
const state=process.argv[2]||'normal',lang=process.argv[3]||'zh';
const d=new JSDOM(html,{url:'http://localhost/x.html?phone'+(lang==='en'?'&lang=en':'')+'#/game-channel?state='+state,runScripts:'dangerously',pretendToBeVisual:true,virtualConsole:vc,beforeParse(w){w.matchMedia=()=>({matches:false,addEventListener(){},addListener(){}});w.IntersectionObserver=class{observe(){}unobserve(){}disconnect(){}};w.ResizeObserver=class{observe(){}unobserve(){}disconnect(){}};w.HTMLCanvasElement.prototype.getContext=()=>null;w.scrollTo=()=>{};w.Element.prototype.scrollTo=()=>{};w.Element.prototype.scrollIntoView=()=>{};w.Element.prototype.animate=()=>({finished:Promise.resolve(),cancel(){}});w.HTMLMediaElement.prototype.play=()=>Promise.resolve();w.HTMLMediaElement.prototype.pause=()=>{};}});
const w=d.window,doc=w.document,sleep=t=>new Promise(r=>setTimeout(r,t));
const txt=e=>e?e.textContent.replace(/\s+/g,' ').trim():'(none)';
(async()=>{await sleep(2500);
 const pg=()=>[...doc.querySelectorAll('#stack > .screen')].pop();
 console.log('page',pg()&&pg().dataset.page,'| tabbar',doc.getElementById('tabbar').className);
 console.log('RAIL',[...pg().querySelectorAll('.dc-rail .dc-sv')].map(b=>b.getAttribute('aria-label')).join(' · '));
 console.log('BANNER',txt(pg().querySelector('.dc-banner')),'| BACK',txt(pg().querySelector('.dc-backbar')));
 console.log('BUTTONS',txt(pg().querySelector('.dc-hbtns')));
 console.log('INVITE',txt(pg().querySelector('.lb-pill')));
 for(const c of pg().querySelectorAll('.dc-cat')) console.log('GROUP',txt(c).slice(0,230));
 if(state==='ask'){console.log('DIALOG',txt(doc.getElementById('dialog')))}
 const click=async(sel,root)=>{const e=(root||doc).querySelector(sel);if(!e){console.log('!! no',sel);return}e.dispatchEvent(new w.MouseEvent('click',{bubbles:true,cancelable:true}));await sleep(700)};
 if(state==='normal'){
  await click('.lb-tm',pg());console.log('TAP TEAM →',txt(doc.getElementById('dialog')));
  await click('#dialog .rv-btn.pri');await sleep(600);console.log('JOINED →',txt(doc.getElementById('sheet')).slice(0,260));
  await click('#sheet .lb-say button');console.log('PHRASE → toast',txt(doc.getElementById('toast')));
  const inv=pg().querySelectorAll('.lb-inv');console.log('invite buttons',inv.length);await click('.lb-inv',pg());console.log('AFTER INVITE',[...pg().querySelectorAll('.lb-mem')].map(txt).join(' | '));
  await click('.lb-mem',pg());console.log('PERSON →',txt(doc.getElementById('asheet')));
 }
 if(state==='invited'){await click('.lb-pill .acc-btn',pg());await sleep(500);console.log('ACCEPT →',txt(doc.getElementById('sheet')).slice(0,160),'| groups',txt(pg().querySelector('.dc-cat')))}
 console.log('ERRORS',errs.length,[...new Set(errs)].slice(0,6));process.exit(0)})();
