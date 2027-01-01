// 虚拟钟：网页的时间由脚本一帧帧推。V.run(毫秒) 推完才回来。
(()=>{const R={raf:window.requestAnimationFrame.bind(window),to:window.setTimeout.bind(window)},t0=performance.now(),d0=Date.now();let t=t0,id=1;const T=new Map(),A=new WeakMap();let F=new Map();
performance.now=()=>t;Date.now=()=>d0+(t-t0);
window.requestAnimationFrame=f=>{const i=id++;F.set(i,f);return i};window.cancelAnimationFrame=i=>F.delete(i);
const add=(f,ms,a,every)=>{const i=id++;ms=Math.max(every?4:0,+ms||0);T.set(i,{f,at:t+ms,every:every?ms:0,a});return i};
window.setTimeout=(f,ms,...a)=>add(f,ms,a,0);window.setInterval=(f,ms,...a)=>add(f,ms,a,1);window.clearTimeout=window.clearInterval=i=>{T.delete(i)};
const call=(f,a)=>{try{typeof f==='function'?f(...a):(0,eval)(f)}catch(e){V.err.push(String(e&&e.stack||e).slice(0,300))}};
const anims=dt=>{for(const a of document.getAnimations()){let s=A.get(a);if(!s){if(a.playState==='paused')continue;s={v:+a.currentTime||0};A.set(a,s);try{a.pause()}catch(e){continue}}else if(a.playState!=='paused'){if(a.playState==='finished')continue;s.v=+a.currentTime||0;try{a.pause()}catch(e){}}
 s.v+=dt*(a.playbackRate||1);const end=a.effect?a.effect.getComputedTiming().endTime:0;try{if(s.v>=end){A.delete(a);a.finish()}else a.currentTime=s.v}catch(e){}}};
const mc=()=>new Promise(r=>R.to(r,0));
const V=window.V={err:[],n:0,async tick(dt){const goal=t+dt;for(let k=0;k<400;k++){let b=null,bi=0;for(const [i,x] of T)if(x.at<=goal&&(!b||x.at<b.at)){b=x;bi=i}if(!b)break;t=Math.max(t,b.at);if(b.every)b.at+=b.every;else T.delete(bi);call(b.f,b.a);await 0}
 t=goal;anims(dt);const q=F;F=new Map();for(const f of q.values())call(f,[t]);V.n++;await mc()},
 async until(p){let done=0;p.then(()=>done=1,e=>{done=1;throw e});while(!done)await V.tick(1000/30)},async run(ms){for(let k=0;k<ms;k+=1000/30)await V.tick(1000/30)},real:ms=>new Promise(r=>R.to(r,ms)),
 show:()=>new Promise(r=>R.raf(()=>R.raf(()=>R.to(r,60))))};
// 开页：图还在下，先慢慢推，等脚本都在了交给 webdice
(async()=>{while(!V.go){await V.tick(1000/30);await V.real(12)}})();})();
