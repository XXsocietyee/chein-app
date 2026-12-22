/* sc-make · ui2 round 4 · "the shop makes one" (handoff/ui2-1222/r4-phones.html, section #mk, phones 1 to 3).
   Three pages: walk around it (camera, dark) → two sentences (light) → on the counter (light).
   Replaces the old sc-make (merchant.js). Every old state id still opens: intro … submitted and the kit states f-*.
   New: counter, paused, retired, not-open, loading, signed-out, no-permission.
   Server facts: docs/api/collectibles.md (backend branch feature/collectible-items): name ≤ 20, story ≤ 120, hint ≤ 40,
   counted after trim + collapsing spaces, in code points; a limited window ≤ 120 days; TIME_OF_DAY may wrap midnight;
   files up to 10 MB; price or offer text → COLLECTIBLE_TEXT_REJECTED. The code and the two numbers exist only after review. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const at = P.ui.attrs;
  const ID = 'sc-make';

  /* ---------- server rules, ported (CollectiblePolicy) ---------- */
  const LIMIT = { name: 20, story: 120, hint: 40 };
  const MAX_DAYS = 120;
  const MAX_MB = 10;
  const norm = (s) => String(s || '').trim().replace(/\s+/g, ' ');
  const count = (s) => [...norm(s)].length;
  const PROMO = /[¥￥$€£]|\d+\s*(元|块|折|%)|优惠|促销|打折|折扣|特价|满减|团购|下单|买一送一|代金券|优惠券|\bdiscount\b|\bcoupon\b|\bon sale\b|\bpromo\b|% off|\bbuy one\b/i;
  const sentences = (s) => String(s || '').match(/[^。！？!?；;\n]+[。！？!?；;\n]?/g) || [];
  const CODE_AB = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const REJECT_MSG = '收藏品不带价格和优惠信息,写这件东西本身的故事就好'; // the server's msg, verbatim

  /* ---------- the draft, kept on this phone ---------- */
  const KEY = 'sc-make-draft-1222';
  const SAMPLE = { name: '河畔铜壶', story: '老板从苏州河边的旧货摊淘来，每天第一壶都用它。', when: 'c', from: '2027-01-20', to: '2027-02-12', h: [20, 24], hint: '有人在晚上 8 点以后见过它', model: { file: '河畔铜壶 · 扫描', mb: 8.2, kind: 'scan' } };
  const load = () => { try { const v = JSON.parse(localStorage.getItem(KEY) || 'null'); return v && typeof v === 'object' ? Object.assign({}, SAMPLE, v) : Object.assign({}, SAMPLE); } catch (e) { return Object.assign({}, SAMPLE); } };
  const D = load();
  if (!Array.isArray(D.h) || D.h.length !== 2) D.h = SAMPLE.h.slice();
  D.h = [Math.max(0, Math.min(23, +D.h[0] || 0)), Math.max(1, Math.min(24, +D.h[1] || 24))];
  const save = () => { try { localStorage.setItem(KEY, JSON.stringify(D)); } catch (e) { /* private window: the page still works */ } };
  const S = { pass: 1, code: 'AB3C9D', flags: { name: false, story: false, hint: false }, real: false, msg: '', shots: 0, prog: 0 };

  /* ---------- icons from the drawing ---------- */
  const PATH = {
    x: '<path d="M6 6l12 12M18 6L6 18"/>',
    back: '<path d="M15 5l-7 7 7 7"/>',
    dots: '<path d="M5.5 12h.01M12 12h.01M18.5 12h.01" stroke-width="3"/>',
    print: '<path d="M7.5 9V4h9v5M7.5 16.5H5A1.5 1.5 0 013.5 15v-4.5A1.5 1.5 0 015 9h14a1.5 1.5 0 011.5 1.5V15a1.5 1.5 0 01-1.5 1.5h-2.5M7.5 14h9v6h-9z"/>',
    file: '<path d="M7 3.5h6.5L18 8v12.5H7zM13.5 3.5V8H18"/>',
  };
  const ic = (n) => `<svg class="sc-make-i" viewBox="0 0 24 24" aria-hidden="true">${PATH[n]}</svg>`;
  const reduce = () => { const ph = document.getElementById('phone'); return !!(ph && ph.classList.contains('reduce-motion')) || matchMedia('(prefers-reduced-motion: reduce)').matches; };

  /* ---------- style (every rule under .sc-make) ---------- */
  if (!document.getElementById('sc-make-css')) {
    const st = document.createElement('style'); st.id = 'sc-make-css';
    st.textContent = `
.sc-make{position:absolute;inset:0;overflow:hidden;font-family:-apple-system,BlinkMacSystemFont,"PingFang SC","Helvetica Neue",sans-serif;-webkit-font-smoothing:antialiased}
.sc-make button{font:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
.sc-make button:active{transform:scale(.97)}
.sc-make .sc-make-i{width:20px;height:20px;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
.sc-make.mk-lt{background:#f3f4f4;color:#111}
.sc-make.mk-lt :focus-visible{outline:2px solid #000;outline-offset:2px}
.sc-make.mk-dk{background:#000;color:#fff}
.sc-make.mk-dk :focus-visible{outline:2px solid #fff;outline-offset:2px}
.sc-make .mk-scroll{position:absolute;inset:0;overflow-y:auto;scrollbar-width:none}
.sc-make .mk-scroll::-webkit-scrollbar{display:none}
.sc-make .mk-in{padding:58px 16px 120px}
.sc-make .mk-hd1{display:flex;align-items:center;justify-content:space-between;gap:10px}
.sc-make .mk-rb{width:44px;height:44px;border-radius:50%;background:#fff;color:#111;display:flex;align-items:center;justify-content:center;box-shadow:0 1px 2px rgba(0,0,0,.05),0 6px 18px rgba(0,0,0,.07);border:0;padding:0;cursor:pointer;flex:0 0 auto}
.sc-make .mk-rb .sc-make-i{width:20px;height:20px}
.sc-make .mk-rb.mk-ghost{visibility:hidden}
.sc-make .mk-kb{height:54px;border-radius:27px;background:#000;color:#fff;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:7px;border:0;width:100%;cursor:pointer}
.sc-make .mk-kb.mk-w{background:#fff;color:#111}
.sc-make .mk-kb:disabled,.sc-make .mk-kb.mk-off{background:#dcdddd;color:#8a8a8a;cursor:default}
.sc-make .mk-kb .sc-make-i{width:19px;height:19px}
.sc-make .mk-tbk{display:block;margin:6px auto 0;height:44px;border:0;background:none;color:#555;font-size:15px;cursor:pointer;padding:0 14px}
.sc-make .mk-btm{position:absolute;left:0;right:0;bottom:0;padding:34px 16px 30px;background:linear-gradient(180deg,rgba(243,244,244,0),#f3f4f4 34%);z-index:9;display:flex;flex-direction:column;gap:2px}
/* camera (phone 1) */
.sc-make .mk-vw{position:absolute;inset:0;background:url(assets/midlife-day.jpg) 50% 100%/cover;filter:grayscale(.25) saturate(.7) brightness(.62);transition:filter .6s}
.sc-make .mk-vwf{position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.55),rgba(0,0,0,0) 24%,rgba(0,0,0,0) 52%,rgba(0,0,0,.9) 80%,#000)}
.sc-make.mk-low .mk-vw{filter:grayscale(.5) brightness(.22)}
.sc-make.mk-proc .mk-vw{filter:grayscale(1) brightness(.18) blur(6px)}
.sc-make .mk-topx{position:absolute;left:16px;right:16px;top:58px;z-index:7;display:flex;justify-content:space-between;align-items:center}
.sc-make .mk-xb{width:44px;height:44px;border-radius:50%;background:rgba(30,30,32,.62);backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px);color:#fff;border:0;display:flex;align-items:center;justify-content:center;cursor:pointer;padding:0}
.sc-make .mk-ttl{font-size:15px;font-weight:600;color:#fff;text-shadow:0 1px 6px rgba(0,0,0,.5)}
.sc-make .mk-dial{position:absolute;left:50%;top:190px;width:340px;height:340px;margin-left:-170px;z-index:2}
.sc-make .mk-dial line{stroke:rgba(255,255,255,.34);stroke-width:3.4;stroke-linecap:round;transition:stroke .2s}
.sc-make .mk-dial line.mk-on{stroke:#fff}
.sc-make .mk-dial line.mk-me{stroke-width:7}
.sc-make.mk-low .mk-dial line.mk-on{stroke:rgba(255,255,255,.55)}
.sc-make .mk-obj{position:absolute;left:0;right:0;touch-action:pan-y;cursor:grab;z-index:3}
.sc-make .mk-obj:active{cursor:grabbing}
.sc-make .mk-obj canvas,.sc-make .mk-obj .mk-flat{display:block}
.sc-make .mk-flat svg{width:100%;height:100%}
.sc-make.mk-dk .mk-obj{top:190px;height:340px}
.sc-make.mk-dk .mk-obj canvas,.sc-make.mk-dk .mk-obj .mk-flat{position:absolute;left:50%;top:80px;width:262px;height:194px;margin-left:-131px;transition:transform .9s cubic-bezier(.2,.9,.25,1)}
.sc-make.mk-dk .mk-obj .mk-flat{width:150px;height:150px;margin-left:-75px;top:96px}
.sc-make.mk-flip .mk-obj canvas,.sc-make.mk-flip .mk-obj .mk-flat{transform:rotate(180deg)}
.sc-make .mk-box{position:absolute;left:50%;top:250px;width:250px;height:220px;margin-left:-125px;z-index:2;border-radius:22px;border:2px dashed rgba(255,255,255,.75)}
.sc-make .mk-bt4{position:absolute;left:18px;right:18px;bottom:30px;text-align:center;z-index:5}
.sc-make .mk-bh{font-size:29px;font-weight:750;letter-spacing:-.015em;line-height:1.16}
.sc-make .mk-bs{color:#a1a1a6;font-size:15px;margin-top:5px;line-height:1.5;font-variant-numeric:tabular-nums;min-height:22px}
.sc-make .mk-wb{height:54px;border-radius:27px;background:#fff;color:#000;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:8px;border:0;width:100%;cursor:pointer;margin-top:16px}
.sc-make .mk-wb:disabled,.sc-make .mk-wb.mk-off{background:#2c2c2e;color:#a1a1a6;cursor:default}
.sc-make .mk-wt{display:block;margin:4px auto 0;height:44px;border:0;background:none;color:#c7c7cc;font-size:15px;cursor:pointer;padding:0 14px}
.sc-make .mk-pct{position:absolute;left:0;right:0;top:340px;text-align:center;z-index:4;font-size:44px;font-weight:700;letter-spacing:-.02em;font-variant-numeric:tabular-nums}
/* model check (import, heavy, blocked, preview) and phone 2 */
.sc-make.mk-lt .mk-obj{position:relative;height:230px;margin:6px -16px 0}
.sc-make.mk-lt .mk-obj canvas{width:100%;height:100%}
.sc-make.mk-lt .mk-obj .mk-flat{width:170px;height:170px;margin:26px auto 0}
.sc-make.mk-lt .mk-obj:after{content:"";position:absolute;left:50%;bottom:14px;width:230px;height:32px;margin-left:-115px;border-radius:50%;background:radial-gradient(closest-side,rgba(0,0,0,.24),rgba(0,0,0,0));z-index:-1}
.sc-make .mk-none{height:230px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;color:#6b6b6b;font-size:15px}
.sc-make .mk-none .mk-kb{width:auto;padding:0 22px;height:44px;font-size:15px;margin-top:8px}
.sc-make [contenteditable],.sc-make [contenteditable]:focus-visible{outline:none;caret-color:#000;-webkit-user-select:text;user-select:text}
.sc-make [contenteditable]:empty:before{content:attr(data-ph);color:#8a8a8a}
.sc-make .mk-nm{font-size:33px;font-weight:800;letter-spacing:-.015em;line-height:1.14;text-align:center;padding:6px 4px 0}
.sc-make .mk-story{font-size:16.5px;line-height:1.6;color:#2b2b2b;text-align:center;padding:8px 14px 0;min-height:62px;white-space:pre-wrap}
.sc-make .mk-nm mark,.sc-make .mk-story mark,.sc-make .mk-hint mark{background:#dcdddd;color:#000;border-radius:4px;box-shadow:0 2px 0 #111;padding:0 1px}
.sc-make .mk-ct{text-align:center;font-size:13px;color:#6b6b6b;min-height:20px;font-variant-numeric:tabular-nums}
.sc-make .mk-note{background:#fff;border-radius:20px;padding:13px 16px;margin:10px 0 2px;font-size:14.5px;line-height:1.45;color:#2b2b2b}
.sc-make .mk-note b{display:block;font-size:15.5px;color:#111;margin-bottom:2px}
.sc-make .mk-sgm{display:grid;grid-template-columns:repeat(3,1fr);background:#e6e7e7;border-radius:19px;padding:3px;height:40px;position:relative;margin-top:4px}
.sc-make .mk-sgm button{border:0;background:none;color:#6b6b6b;font-size:13.5px;font-weight:600;padding:0 8px;border-radius:16px;position:relative;z-index:1;cursor:pointer;white-space:nowrap}
.sc-make .mk-sgm button[aria-checked=true]{color:#111}
.sc-make .mk-sgm i{position:absolute;top:3px;bottom:3px;left:3px;width:calc((100% - 6px) / 3);border-radius:16px;background:#fff;box-shadow:0 1px 3px rgba(0,0,0,.12);transition:transform .34s cubic-bezier(.2,.9,.25,1.08),width .34s cubic-bezier(.2,.9,.25,1.08)}
.sc-make .mk-when{margin-top:12px;min-height:112px}
.sc-make .mk-when>p{text-align:center;color:#6b6b6b;font-size:15px;padding-top:14px}
.sc-make .mk-dts{display:grid;grid-template-columns:1fr 1fr;gap:9px}
.sc-make .mk-dts label{position:relative;height:68px;border-radius:20px;background:#fff;padding:12px 16px 0;color:#111;cursor:pointer;display:block}
.sc-make .mk-dts small{display:block;font-size:13px;color:#6b6b6b}
.sc-make .mk-dts b{font-size:18px;font-weight:650;font-variant-numeric:tabular-nums}
.sc-make .mk-dts input{position:absolute;inset:0;opacity:0;width:100%;height:100%;cursor:pointer;border:0}
.sc-make .mk-dts label:focus-within{outline:2px solid #000;outline-offset:2px}
.sc-make .mk-wl{text-align:center;font-size:13px;color:#6b6b6b;min-height:20px;margin-top:6px}
.sc-make .mk-wl.mk-bad{color:#111;font-weight:600}
.sc-make .mk-hr{padding:4px 18px 0;text-align:center}
.sc-make .mk-hr .mk-tt{font-size:22px;font-weight:700;font-variant-numeric:tabular-nums}
.sc-make .mk-trk{position:relative;height:44px;margin-top:2px}
.sc-make .mk-trk:before{content:"";position:absolute;left:0;right:0;top:20px;height:4px;border-radius:2px;background:#d6d7d7}
.sc-make .mk-trk i{position:absolute;top:20px;height:4px;background:#111}
.sc-make .mk-trk button{position:absolute;top:0;width:44px;height:44px;margin-left:-22px;border:0;background:none;padding:0;cursor:ew-resize;touch-action:none}
.sc-make .mk-trk button:active{transform:none}
.sc-make .mk-trk button:after{content:"";position:absolute;inset:8px;border-radius:50%;background:#fff;box-shadow:0 1px 3px rgba(0,0,0,.22),0 5px 14px rgba(0,0,0,.16)}
.sc-make .mk-hint{margin-top:4px;background:#fff;border-radius:18px;padding:13px 16px;font-size:15.5px;line-height:1.45;text-align:left}
.sc-make .mk-meta{text-align:center;margin-top:4px}
.sc-make .mk-meta b{display:block;font-size:22px;font-weight:750}
.sc-make .mk-meta small{display:block;color:#6b6b6b;font-size:14px;margin-top:2px;font-variant-numeric:tabular-nums}
.sc-make .mk-one{text-align:center;font-size:15px;color:#2b2b2b;margin-top:14px;line-height:1.5}
.sc-make .mk-one b{font-weight:650;color:#111}
.sc-make .mk-file{position:absolute;width:1px;height:1px;opacity:0;pointer-events:none}
/* phone 3 */
.sc-make .mk-stand{height:338px;perspective:900px;display:flex;align-items:flex-end;justify-content:center;position:relative;margin-top:4px}
.sc-make .mk-tent{width:238px;height:312px;border-radius:26px;background:linear-gradient(168deg,#1d1d1f,#0b0b0c);color:#fff;transform:rotateX(5deg) rotateY(var(--ry,0deg));transform-origin:50% 100%;transition:transform .35s cubic-bezier(.2,.8,.2,1),filter .5s,opacity .5s;text-align:center;position:relative;z-index:1;box-shadow:0 34px 30px -24px rgba(0,0,0,.42)}
.sc-make .mk-tent canvas,.sc-make .mk-tent .mk-flat{width:214px;height:158px;display:block;margin:10px auto 0}
.sc-make .mk-tent .mk-flat{width:130px;height:130px;margin:24px auto 14px}
.sc-make .mk-tent b{display:block;font-size:21px;font-weight:750}
.sc-make .mk-tent small{display:block;font-size:13.5px;color:#a1a1a6;margin-top:3px}
.sc-make .mk-cd{display:flex;gap:5px;justify-content:center;margin-top:20px}
.sc-make .mk-cd span{width:31px;height:41px;border-radius:9px;background:#fff;color:#000;font:700 21px/41px "SF Mono",Menlo,monospace}
.sc-make .mk-tent .mk-rv{margin:20px auto 0;display:inline-block;font-size:13px;font-weight:600;color:#fff;border:1px solid #3a3a3c;border-radius:14px;padding:5px 12px}
.sc-make.mk-off .mk-tent{filter:grayscale(1);opacity:.45}
.sc-make .mk-rw{display:flex;align-items:center;gap:12px;background:#fff;border-radius:24px;padding:0 16px;min-height:60px;margin-top:20px}
.sc-make .mk-rw b{font-size:16.5px;font-weight:600}
.sc-make .mk-rw small{margin-left:auto;color:#6b6b6b;font-size:14px}
.sc-make .mk-sw{margin-left:auto;width:52px;height:32px;border-radius:16px;border:0;background:#c9caca;position:relative;cursor:pointer;padding:0;transition:background .25s}
.sc-make .mk-sw:active{transform:none}
.sc-make .mk-sw:after{content:"";position:absolute;left:2.5px;top:2.5px;width:27px;height:27px;border-radius:50%;background:#fff;transition:transform .28s cubic-bezier(.2,.9,.25,1.1)}
.sc-make .mk-sw[aria-checked=true]{background:#111}
.sc-make .mk-sw[aria-checked=true]:after{transform:translateX(20px)}
.sc-make .mk-sw:disabled{opacity:.5}
.sc-make .mk-nn{display:grid;grid-template-columns:1fr 1fr;gap:9px;margin-top:9px}
.sc-make .mk-nn div{background:#fff;border-radius:24px;padding:13px 18px 14px}
.sc-make .mk-nn b{font-size:33px;font-weight:750;letter-spacing:-.02em;font-variant-numeric:tabular-nums;line-height:1.1;display:block}
.sc-make .mk-nn small{color:#6b6b6b;font-size:14px}
/* one honest line pages */
.sc-make .mk-hon{position:absolute;left:24px;right:24px;top:300px;text-align:center}
.sc-make .mk-hon h2{font-size:29px;font-weight:750;letter-spacing:-.015em}
.sc-make .mk-hon p{color:#6b6b6b;font-size:15.5px;margin-top:6px;line-height:1.5}
.sc-make .mk-hon .mk-kb{margin-top:26px}
.sc-make .mk-sk{background:linear-gradient(90deg,#e6e7e7 0,#eeefef 40%,#e6e7e7 80%);background-size:300% 100%;animation:scmksk 1.4s ease-in-out infinite;border-radius:24px}
@keyframes scmksk{0%{background-position:100% 0}100%{background-position:-100% 0}}
@media (prefers-reduced-motion:reduce){.sc-make *{animation:none!important;transition-duration:.01ms!important}}
#phone.reduce-motion .sc-make *{animation:none!important;transition-duration:.01ms!important}
#phone.sc-make-cam.phone>.status{color:#fff!important}#phone.sc-make-cam.phone>.status svg{color:#fff}#phone.sc-make-cam.phone>.status svg path,#phone.sc-make-cam.phone>.status svg rect{fill:#fff}`;
    document.head.appendChild(st);
  }

  /* ---------- the object: one copper kettle, drawn from distances in a fragment shader (ported from the drawing).
     Drawn only when something changes. Without WebGL the flat picture from 00-shared.js stands in. ---------- */
  const FS = `precision highp float;uniform vec2 R;uniform float Y,P,L,S;
float cp(vec3 p,vec3 a,vec3 b,float ra,float rb){vec3 q=p-a,d=b-a;float h=clamp(dot(q,d)/dot(d,d),0.,1.);return length(q-d*h)-mix(ra,rb,h);}
float ct(vec3 p,float ax,float ay,float ra,float an,float rb){vec2 q=vec2(abs(p.x*ay-p.y*ax),p.x*ax+p.y*ay),s=vec2(sin(an),cos(an));float k=s.y*q.x>s.x*q.y?dot(q,s):length(q);return sqrt(max(dot(q,q)+p.z*p.z+ra*ra-2.*ra*k,0.))-rb;}
float sm(float a,float b,float k){float h=max(k-abs(a-b),0.)/k;return min(a,b)-h*h*k*.25;}
float cn(vec3 p,float h,float a,float b){vec2 q=vec2(length(p.xz),p.y),k1=vec2(b,h),k2=vec2(b-a,2.*h),c=vec2(q.x-min(q.x,q.y<0.?a:b),abs(q.y)-h),e=q-k1+k2*clamp(dot(k1-q,k2)/dot(k2,k2),0.,1.);float s=(e.x<0.&&c.y<0.)?-1.:1.;return s*sqrt(min(dot(c,c),dot(e,e)));}
vec2 map(vec3 p){float c=cos(Y),s=sin(Y);p.xz=mat2(c,-s,s,c)*p.xz;
 float b=cn(p-vec3(0,-.34,0),.42,.78,.52)-.05;
 float t=sm(ct(p-vec3(.72,-.20,0),.7071,-.7071,.38,.80,.082),cp(p,vec3(1.10,-.22,0),vec3(1.09,.12,0),.080,.058),.03);
 t=sm(t,ct(p-vec3(1.36,.12,0),-.7660,.6428,.27,.70,.056),.03);t=sm(t,cp(p,vec3(1.31,.385,0),vec3(1.53,.43,0),.055,.043),.03);
 b=sm(b,t,.10);
 float l=min(cn(p-vec3(0,.185,0),.020,.535,.520)-.018,cn(p-vec3(0,.262,0),.030,.44,.20)-.035);l=min(l,cp(p,vec3(0,.30,0),vec3(0,.42,0),.045,.035));
 float m=min(b,l);
 float k=length(p-vec3(0,.485,0))-.088;
 float h=ct(p-vec3(-.64,-.17,0),-.8290,.5592,.45,1.78,.062);k=min(k,h);
 return m<k?vec2(m,0.):vec2(k,1.);}
float bd(float a,float b,float e,float x){return smoothstep(a-e,a+e,x)*(1.-smoothstep(b-e,b+e,x));}
float env(vec3 d){float b=mix(.030,.34,L)+mix(.09,.34,L)*smoothstep(-.5,1.,d.y);
 b+=mix(1.35,1.05,L)*bd(-.92,-.52,.06,d.x)*bd(-.42,.80,.14,d.y);b+=mix(.95,.8,L)*bd(.70,.80,.035,d.x)*bd(-.60,.85,.10,d.y);b+=.95*smoothstep(.74,.97,d.y);b+=.22*bd(-.12,.16,.10,d.x)*bd(-.1,.5,.2,d.y);
 return b*mix(mix(.30,.55,L),1.,smoothstep(-.75,-.05,d.y));}
void main(){vec2 u=(gl_FragCoord.xy*2.-R)/R.x;vec3 o=vec3(.17,-.10,5.2),d=normalize(vec3(u*1.62,-5.2));float c=cos(P),s=sin(P);
 mat2 m=mat2(c,s,-s,c);o.yz=m*o.yz;d.yz=m*d.yz;float t=3.2,mn=1e3,tm=3.2;vec2 h;bool hit=false;
 for(int i=0;i<84;i++){h=map(o+d*t);float r=h.x/t;if(r<mn){mn=r;tm=t;}if(h.x<.0012){hit=true;break;}t+=h.x*.9;if(t>7.4)break;}
 float px=3.24/R.x/5.2,a=hit?1.:1.-smoothstep(0.,px*1.2,mn);if(a<=0.){gl_FragColor=vec4(0);return;}
 vec3 p=o+d*(hit?t:tm);vec2 e=vec2(.0014,-.0014);vec3 n=normalize(e.xyy*map(p+e.xyy).x+e.yyx*map(p+e.yyx).x+e.yxy*map(p+e.yxy).x+e.xxx*map(p+e.xxx).x);float id=map(p).y;
 vec3 nv=n,dv=d;mat2 q=mat2(c,-s,s,c);nv.yz=q*nv.yz;dv.yz=q*dv.yz;vec3 r=reflect(dv,nv);float f=pow(1.-max(dot(nv,-dv),0.),5.);
 float ao=clamp(map(p+n*.10).x/.10,0.,1.)*.55+.45;
 vec3 cu=mix(vec3(.955,.560,.400),vec3(1.),f);vec3 k=cu*(env(r)*.86+env(nv)*.24)*ao;
 if(id>.5){float df=max(dot(nv,normalize(vec3(-.6,.7,.6))),0.);k=vec3(.018)+vec3(.075)*df*ao+vec3(1.)*env(r)*(.035+.5*f);}
 k=k/(1.+k*.22);k=pow(k,vec3(1./2.2));
 float rim=pow(1.-max(dot(nv,-dv),0.),2.6);vec3 sil=mix(vec3(.085),vec3(.80),L)+rim*mix(.34,-.10,L);
 k=mix(k,sil,S);gl_FragColor=vec4(k*a,a);}`;
  const LIVE = []; // contexts of this page; the ones whose canvas left the page are released
  const release = () => { for (let i = LIVE.length - 1; i >= 0; i -= 1) { const [cv, gl] = LIVE[i]; if (!cv.isConnected) { const x = gl.getExtension('WEBGL_lose_context'); if (x) x.loseContext(); LIVE.splice(i, 1); } } };
  const NOOP = (o) => ({ o, draw() {}, to(v) { Object.assign(o, v); }, spin() {} });
  function kettle(cv, opt) {
    const o = Object.assign({ yaw: -0.5, pitch: 0.2, light: 0, sil: 0 }, opt);
    if (!cv) return NOOP(o);
    release();
    let gl = null;
    try { gl = cv.getContext('webgl', { alpha: true, premultipliedAlpha: true, antialias: false, preserveDrawingBuffer: true }); } catch (e) { gl = null; }
    if (!gl || P.SCMAKE_NOGL) { // the existing flat picture
      const f = document.createElement('div'); f.className = 'mk-flat'; f.setAttribute('aria-hidden', 'true');
      f.innerHTML = P.SC && P.SC.svg ? P.SC.svg('kettle', 150) : '';
      if (o.sil) f.style.filter = 'brightness(0) invert(' + (o.light ? '.75' : '.2') + ')';
      cv.replaceWith(f); return NOOP(o);
    }
    LIVE.push([cv, gl]);
    const sh = (t, s) => { const x = gl.createShader(t); gl.shaderSource(x, s); gl.compileShader(x); return x; };
    const p = gl.createProgram();
    gl.attachShader(p, sh(gl.VERTEX_SHADER, 'attribute vec2 v;void main(){gl_Position=vec4(v,0,1);}'));
    gl.attachShader(p, sh(gl.FRAGMENT_SHADER, FS)); gl.bindAttribLocation(p, 0, 'v'); gl.linkProgram(p);
    if (!gl.getProgramParameter(p, gl.LINK_STATUS)) { const x = gl.getExtension('WEBGL_lose_context'); if (x) x.loseContext(); return kettle(null, o); }
    gl.useProgram(p);
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
    const U = (n) => gl.getUniformLocation(p, n); const u = { R: U('R'), Y: U('Y'), P: U('P'), L: U('L'), S: U('S') };
    cv.width = (cv.clientWidth || 300) * 2; cv.height = (cv.clientHeight || 230) * 2;
    let q = 0; let raf = 0;
    const draw = () => { q = 0; if (gl.isContextLost()) return; gl.viewport(0, 0, cv.width, cv.height); gl.uniform2f(u.R, cv.width, cv.height); gl.uniform1f(u.Y, o.yaw); gl.uniform1f(u.P, o.pitch); gl.uniform1f(u.L, o.light); gl.uniform1f(u.S, o.sil); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); gl.drawArrays(gl.TRIANGLES, 0, 3); };
    const K = {
      o,
      draw() { if (!q) q = requestAnimationFrame(draw); },
      to(v, ms) {
        cancelAnimationFrame(raf); const a = {}; Object.keys(v).forEach((k) => { a[k] = o[k]; }); const t0 = performance.now();
        if (reduce() || !ms) { Object.assign(o, v); K.draw(); return; }
        const f = (t) => { const k = Math.min(1, (t - t0) / ms); const e = 1 - Math.pow(1 - k, 3); Object.keys(v).forEach((n) => { o[n] = a[n] + (v[n] - a[n]) * e; }); draw(); if (k < 1 && cv.isConnected) raf = requestAnimationFrame(f); };
        raf = requestAnimationFrame(f);
      },
      /* drag sideways to turn it; let go and it runs out. Arrow keys and VoiceOver actions do the same. */
      spin(el, cb) {
        let x0 = null; let y0 = 0; let v = 0; let l = 0;
        el.addEventListener('pointerdown', (e) => { if (e.target.closest('button')) return; cancelAnimationFrame(raf); x0 = e.clientX; y0 = o.yaw; l = x0; v = 0; try { el.setPointerCapture(e.pointerId); } catch (er) { /* synthetic */ } });
        el.addEventListener('pointermove', (e) => { if (x0 === null) return; v = (e.clientX - l) * 0.011; l = e.clientX; o.yaw = y0 + (e.clientX - x0) * 0.011; K.draw(); if (cb) cb(o.yaw); });
        const up = () => { if (x0 === null) return; x0 = null; if (reduce()) return; const f = () => { v *= 0.94; o.yaw += v; draw(); if (cb) cb(o.yaw); if (Math.abs(v) > 0.002 && cv.isConnected) raf = requestAnimationFrame(f); }; raf = requestAnimationFrame(f); };
        ['pointerup', 'pointercancel'].forEach((n) => el.addEventListener(n, up));
        el.tabIndex = 0;
        el.addEventListener('keydown', (e) => { const s = { ArrowLeft: -0.2, ArrowRight: 0.2 }[e.key]; if (s) { e.preventDefault(); o.yaw += s; K.draw(); if (cb) cb(o.yaw); } });
      },
    };
    draw();
    return K;
  }
  const spinner = (root, sel, opt, cb) => { const box = root.querySelector(sel); if (!box) return null; const K = kettle(box.querySelector('canvas'), opt); K.spin(box, cb); return K; };
  P.SCMAKE = { count, norm, PROMO, sentences, LIMIT, kettle };

  /* ---------- pieces ---------- */
  const top = (left, right) => `<div class="mk-hd1">${left}${right || '<span class="mk-rb mk-ghost" aria-hidden="true"></span>'}</div>`;
  const backBtn = `<button class="mk-rb" aria-label="返回"${at({ back: '' })}>${ic('back')}</button>`;
  const camClose = (t) => `<div class="mk-topx"><button class="mk-xb" aria-label="离开"${at({ back: '' })}>${ic('x')}</button>${t ? `<span class="mk-ttl">${esc(t)}</span>` : ''}<span style="width:44px"></span></div>`;
  const cam = (cls, inner) => `<div class="sc-make mk-dk ${cls ? 'mk-' + cls : ''}" data-sc-make><div class="mk-vw"></div><div class="mk-vwf"></div>${inner}</div>`;
  const obj = (label) => `<div class="mk-obj" role="img" aria-label="${esc(label)}"><canvas aria-hidden="true"></canvas></div>`;
  const hasModel = () => !!(D.model && D.model.file);
  const canSend = () => count(D.name) > 0 && count(D.story) > 0 && hasModel() && whenOK().ok;
  const pad = (n) => String(n).padStart(2, '0');
  const hh = (h) => (h === 24 ? '24:00' : h + ':00');
  const hoursText = (a, b) => (a < b ? `${hh(a)} 到 ${hh(b)}` : `${hh(a)} 到 次日 ${hh(b)}`);
  const md = (iso) => { const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(iso || ''); return m ? `${+m[2]}月${+m[3]}日` : '选日子'; };
  const today = () => { const d = new Date(); return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`; };
  const days = (a, b) => { const x = Date.parse(a + 'T00:00:00Z'); const y = Date.parse(b + 'T00:00:00Z'); return isNaN(x) || isNaN(y) ? NaN : Math.round((y - x) / 864e5); };
  function whenOK() {
    // both ends count (从 1月20日 到 1月20日 = 1 天), as the native page and the server window (midnight to midnight)
    if (D.when === 'b') { const d = days(D.from, D.to); if (isNaN(d)) return { ok: false, t: '选两个日子' }; const n = d + 1; if (n < 1) return { ok: false, t: '结束不能早于开始' }; if (n > MAX_DAYS) return { ok: false, t: `最长 ${MAX_DAYS} 天` }; if (days(today(), D.to) < 0) return { ok: false, t: '这几天已经过了' }; return { ok: true, t: `${n} 天` }; }
    if (D.when === 'c') { const [a, b] = D.h; if (a === b) return { ok: false, t: '开始和结束不能相同' }; return { ok: true, t: '' }; }
    return { ok: true, t: '' };
  }
  // the sentence the server sent back, marked; plain text everywhere else
  // the field the price / offer really stands in; the other fields stay plain
  const flagsOf = () => ({ name: PROMO.test(D.name), story: PROMO.test(D.story), hint: D.when === 'c' && PROMO.test(D.hint) });
  const anyFlag = () => S.flags.name || S.flags.story || S.flags.hint;
  const marked = (txt, field) => { if (!S.flags[field]) return esc(txt); return sentences(txt).map((x) => (PROMO.test(x) ? `<mark>${esc(x)}</mark>` : esc(x))).join(''); };

  /* ---------- 1 · walk around it (dark) ---------- */
  const R1 = {
    intro: () => cam('', `${camClose('招牌收藏品')}${obj('要扫的东西')}<div class="mk-bt4"><div class="mk-bh">放在桌上</div><div class="mk-bs">四周留出走一圈的地方</div><button class="mk-wb" data-mk="ready">开始</button><button class="mk-wt" data-mk="import">导入模型文件</button></div>`),
    ready: () => cam('', `${camClose('招牌收藏品')}<div class="mk-box" aria-hidden="true"></div>${obj('框住的东西')}<div class="mk-bt4"><div class="mk-bh">框住它</div><div class="mk-bs">框要贴着它的边</div><button class="mk-wb" data-mk="go">开始绕圈</button></div>`),
    capturing: (low) => cam(low ? 'low' : '', `${camClose(S.pass === 2 ? '底下' : '')}<svg class="mk-dial" viewBox="0 0 300 300" aria-hidden="true"><g></g></svg><div class="mk-obj" role="slider" aria-label="绕着它走，左右拖" aria-valuemin="0" aria-valuemax="100" aria-valuenow="0"><canvas aria-hidden="true"></canvas></div>
      <div class="mk-bt4"><div class="mk-bh" aria-live="polite">${low ? '太暗了' : S.pass === 2 ? '再绕一圈' : '绕着它走一圈'}</div><div class="mk-bs">${low ? '开一盏灯再继续' : '0 张照片'}</div><button class="mk-wb mk-off" data-mk="${S.pass === 2 ? 'build' : 'flip'}" disabled>${S.pass === 2 ? '做模型' : '翻过来，扫底下'}</button></div>`),
    flip: () => cam('flip', `${camClose('')}${obj('翻过来的东西')}<div class="mk-bt4"><div class="mk-bh">翻过来</div><div class="mk-bs">${S.shots || 62} 张照片 · 底朝外放好</div><button class="mk-wb" data-mk="pass2">翻好了</button><button class="mk-wt" data-mk="build">底下不用扫</button></div>`),
    processing: () => cam('proc', `${camClose('')}<svg class="mk-dial" viewBox="0 0 300 300" aria-hidden="true"><g></g></svg>${obj('正在做的模型')}<div class="mk-bt4"><div class="mk-bh" aria-live="polite">正在做模型</div><div class="mk-bs"><span data-pct>0</span>% · 可以先去别的页面</div><button class="mk-wb" data-mk="leave">先离开</button></div>`),
    'process-error': () => cam('proc', `${camClose('')}${obj('没做成的模型')}<div class="mk-bt4"><div class="mk-bh">没做成</div><div class="mk-bs">照片不够清楚</div><button class="mk-wb" data-mk="rescan">再扫一次</button><button class="mk-wt" data-mk="import">导入模型文件</button></div>`),
  };

  /* ---------- model check (light): import · heavy · blocked · preview · no-lidar ---------- */
  const fileInput = '<input class="mk-file" type="file" accept=".usdz,.glb,model/vnd.usdz+zip,model/gltf-binary" tabindex="-1" aria-hidden="true" data-mk-file>';
  function check(kind) {
    const m = kind === 'preview' ? { file: '河畔铜壶 · 扫描', meta: 'USDZ · 8.2 MB · 在这台手机上做的' }
      : kind === 'heavy' ? { file: D.model && D.model.kind === 'file' && D.model.file ? D.model.file : 'riverside-kettle-hd.usdz', meta: 'USDZ · 9.6 MB' }
        : kind === 'blocked' ? { file: S.badFile || 'riverside-kettle-raw.usdz', meta: S.badMeta || 'USDZ · 31.6 MB' }
          : { file: D.model && D.model.kind === 'file' ? D.model.file : 'riverside-kettle.glb', meta: D.model && D.model.kind === 'file' && D.model.mb ? `${/\.glb$/i.test(D.model.file) ? 'GLB' : 'USDZ'} · ${D.model.mb} MB` : 'GLB · 6.4 MB' };
    const line = { heavy: '<b>文件偏大</b>，有些手机转起来会慢', blocked: `<b>超过 ${MAX_MB} MB 或不是 USDZ / GLB</b>，换一个文件`, preview: '', import: '' }[kind];
    const btn = kind === 'blocked' ? '<button class="mk-kb" data-mk="pick">换一个文件</button>'
      : `<button class="mk-kb" data-mk="use" data-file="${esc(m.file)}" data-kind="${kind === 'preview' ? 'scan' : 'file'}">用这个</button>${kind === 'preview' ? '<button class="mk-tbk" data-mk="rescan">再扫一次</button>' : '<button class="mk-tbk" data-mk="pick">换一个文件</button>'}`;
    return `<div class="sc-make mk-lt" data-sc-make><div class="mk-scroll"><div class="mk-in">${top(backBtn)}
      ${kind === 'blocked' ? `<div class="mk-none" role="img" aria-label="不能用的文件">${ic('file').replace('sc-make-i', 'sc-make-i" style="width:56px;height:56px;stroke-width:1.2')}</div>` : obj('模型，左右拖可以转')}
      <div class="mk-meta"><b>${esc(m.file)}</b><small>${esc(m.meta)}</small></div>${line ? `<p class="mk-one">${line}</p>` : ''}</div></div>
      <div class="mk-btm">${btn}</div>${fileInput}</div>`;
  }
  const noLidar = () => `<div class="sc-make mk-lt" data-sc-make><div class="mk-scroll"><div class="mk-in">${top(backBtn)}</div></div>
    <div class="mk-hon"><h2>选一个模型文件</h2><p>这台手机没有激光雷达，扫不了</p><button class="mk-kb" data-mk="pick">选择文件</button><p style="font-size:13px">USDZ 或 GLB · 最大 ${MAX_MB} MB</p></div>${fileInput}</div>`;

  /* ---------- 2 · two sentences (light) ---------- */
  const SEG = [['a', '一直都在'], ['b', '这几天'], ['c', '这几点']];
  function write(state) {
    const st = state || 'details';
    const loading = st === 'f-loading';
    const name = D.name; const story = D.story;
    // 没通过 with the server's words; 改一下标出来的那句 only when a sentence was found and marked
    const reason = st === 'rejected' || st === 'f-error' ? `<div class="mk-note" role="alert"><b>${st === 'f-error' && anyFlag() ? '改一下标出来的那句' : '没通过'}</b>${esc(S.msg)}</div>` : '';
    const ok = canSend() && !loading;
    return `<div class="sc-make mk-lt" data-sc-make data-st="${st}"><div class="mk-scroll"><div class="mk-in">${top(backBtn, `<button class="mk-rb" aria-label="更多" data-mk="more">${ic('dots')}</button>`)}
      ${reason}
      ${hasModel() ? obj('铜壶，左右拖可以转') : '<div class="mk-none"><span>还没有模型</span><button class="mk-kb" data-mk="rescan">去扫</button></div>'}
      <div class="mk-nm" contenteditable="plaintext-only" role="textbox" aria-label="名字" data-ph="它叫什么" data-f="name" spellcheck="false">${marked(name, 'name')}</div>
      <div class="mk-ct" data-ct="name" aria-live="polite"></div>
      <div class="mk-story" contenteditable="plaintext-only" role="textbox" aria-multiline="true" aria-label="它的故事" data-ph="它是怎么来的" data-f="story" spellcheck="false">${marked(story, 'story')}</div>
      <div class="mk-ct" data-ct="story" aria-live="polite"></div>
      <div class="mk-sgm" role="radiogroup" aria-label="什么时候能找到"><i></i>${SEG.map(([k, t]) => `<button role="radio" aria-checked="${D.when === k}" data-v="${k}">${t}</button>`).join('')}</div>
      <div class="mk-when"></div></div></div>
      <div class="mk-btm"><button class="mk-kb${ok ? '' : ' mk-off'}" data-mk="send"${ok ? '' : ' disabled'}${loading ? ' aria-busy="true"' : ''}>${loading ? '正在交…' : '交去审核'}</button></div></div>`;
  }
  const WHEN = {
    a: () => '<p>开着门就能找到</p>',
    b: () => `<div class="mk-dts"><label><small>从</small><b data-d="from">${md(D.from)}</b><input type="date" aria-label="从哪天" value="${esc(D.from)}" data-date="from"></label><label><small>到</small><b data-d="to">${md(D.to)}</b><input type="date" aria-label="到哪天" value="${esc(D.to)}" data-date="to"></label></div><div class="mk-wl" aria-live="polite"></div>`,
    c: () => `<div class="mk-hr"><b class="mk-tt" aria-live="polite"></b><div class="mk-trk"><i></i><i></i><button class="mk-h1" role="slider" aria-label="从几点" aria-valuemin="0" aria-valuemax="23"></button><button class="mk-h2" role="slider" aria-label="到几点" aria-valuemin="1" aria-valuemax="24"></button></div></div><div class="mk-wl" aria-live="polite"></div><div class="mk-hint" contenteditable="plaintext-only" role="textbox" aria-label="给玩家的提示" data-ph="给玩家一句提示" data-f="hint" spellcheck="false">${marked(D.hint, 'hint')}</div><div class="mk-ct" data-ct="hint" aria-live="polite"></div>`,
  };

  /* ---------- 3 · on the counter (light) ---------- */
  function counter(st) {
    const live = st === 'counter'; const paused = st === 'paused'; const retired = st === 'retired'; const review = st === 'submitted' || st === 'preview-review';
    const code = live || paused;
    const more = live || paused ? `<button class="mk-rb" aria-label="更多" data-mk="cmore">${ic('dots')}</button>` : '';
    const row = review ? '<div class="mk-rw"><b class="mk-stt">审核中</b></div>'
      : retired ? '<div class="mk-rw"><b class="mk-stt">已下架</b><small>收下的人还留着</small></div>'
        : `<div class="mk-rw"><b class="mk-stt" aria-live="polite">${live ? '正在店里展示' : '先收起来了'}</b><button class="mk-sw" role="switch" aria-checked="${live}" aria-label="在店里展示" data-mk="sw"></button></div>`;
    const nums = code || retired ? `<div class="mk-nn"><div><b>${S.week}</b><small>这周找到它的人</small></div><div><b>${S.all}</b><small>一共</small></div></div>` : '';
    const btm = code ? `<div class="mk-btm"><button class="mk-kb" data-mk="print">${ic('print')}打印这张卡</button></div>`
      : retired ? '<div class="mk-btm"><button class="mk-kb" data-mk="again">再做一个</button></div>' : '';
    return `<div class="sc-make mk-lt${paused || retired ? ' mk-off' : ''}" data-sc-make><div class="mk-scroll"><div class="mk-in">${top(backBtn, more)}
      <div class="mk-stand"><div class="mk-tent"><canvas aria-hidden="true"></canvas><b>${esc(D.name || '河畔铜壶')}</b><small>打开城瘾，在店里找到它</small>
      ${code ? `<div class="mk-cd" role="img" aria-label="柜台码 ${S.code.split('').join(' ')}">${S.code.split('').map((c) => `<span>${c}</span>`).join('')}</div>` : review ? '<span class="mk-rv">审核中</span>' : ''}</div></div>
      ${row}${nums}</div></div>${btm}</div>`;
  }
  S.week = 23; S.all = 118;

  /* ---------- the honest pages ---------- */
  const honest = (h, p, btn) => `<div class="sc-make mk-lt" data-sc-make><div class="mk-scroll"><div class="mk-in">${top(backBtn)}</div></div><div class="mk-hon"><h2>${h}</h2>${p ? `<p>${p}</p>` : ''}${btn}</div></div>`;
  const R3 = {
    'not-open': () => honest('招牌收藏品', '还没开放', `<button class="mk-kb"${at({ back: '' })}>返回</button>`),
    'signed-out': () => honest('先登录', '', `<button class="mk-kb"${at({ push: 'login' })}>登录</button>`),
    'no-permission': () => honest('只有店主和店长能做', '', `<button class="mk-kb"${at({ back: '' })}>返回</button>`),
    // COLLECTIBLE_LIMIT_REACHED: six objects per shop that are not taken down
    limit: () => honest('一家店最多 6 个', '', `<button class="mk-kb"${at({ back: '' })}>去下架一个</button>`),
    loading: () => `<div class="sc-make mk-lt" data-sc-make aria-busy="true"><div class="mk-scroll"><div class="mk-in">${top(backBtn)}<div class="mk-stand"><div class="mk-sk" style="width:238px;height:312px;border-radius:26px"></div></div><div class="mk-sk" style="height:60px;margin-top:20px"></div><div class="mk-nn"><div class="mk-sk" style="height:84px"></div><div class="mk-sk" style="height:84px"></div></div></div></div></div>`,
  };

  const STATES = ['intro', 'no-lidar', 'ready', 'capturing', 'low-light', 'flip', 'processing', 'process-error', 'import', 'heavy', 'blocked', 'details', 'rejected', 'preview', 'submitted',
    'counter', 'paused', 'retired', 'not-open', 'loading', 'signed-out', 'no-permission', 'limit', 'f-empty', 'f-focused', 'f-filled', 'f-error', 'f-loading'];
  const WRITE = ['details', 'f-filled', 'f-focused', 'f-empty', 'f-loading'];
  const CAM = ['intro', 'ready', 'capturing', 'low-light', 'flip', 'processing', 'process-error'];

  function render({ state }) {
    if (state === 'f-error' || state === 'rejected') {
      // Opened from the state list: a sample answer on top of the draft (never after a real check).
      if (!S.real) {
        S.msg = state === 'rejected' ? '故事里有优惠信息' : REJECT_MSG;
        if (!PROMO.test(D.story)) { S.kept = D.story; D.story = (D.story || SAMPLE.story) + '今天 8 折。'; S.demo = D.story; }
        S.flags = flagsOf();
      }
      S.real = false;
    } else if (WRITE.indexOf(state) >= 0) {
      if (S.demo && D.story === S.demo) { D.story = S.kept; S.demo = ''; }
      if (state === 'f-empty') { D.name = ''; D.story = ''; save(); }
      else if (state !== 'details' && !count(D.name) && !count(D.story)) { D.name = SAMPLE.name; D.story = SAMPLE.story; save(); }
      const now = flagsOf(); S.flags = { name: S.flags.name && now.name, story: S.flags.story && now.story, hint: S.flags.hint && now.hint };
    }
    if (state === 'capturing' || state === 'low-light') { if (S.from !== 'pass2') S.pass = 1; }
    S.from = '';
    if (R1[state]) return R1[state]();
    if (state === 'low-light') return R1.capturing(true);
    if (state === 'no-lidar') return noLidar();
    if (state === 'import' || state === 'heavy' || state === 'blocked' || state === 'preview') return check(state);
    if (state === 'submitted' || state === 'counter' || state === 'paused' || state === 'retired') return counter(state);
    if (R3[state]) return R3[state]();
    return write(state === 'normal' ? 'details' : state);
  }

  /* ---------- behaviour ---------- */
  function camFlag(on) { const ph = document.getElementById('phone'); if (ph) ph.classList.toggle('sc-make-cam', !!on); }
  let watching = false;
  function watch() {
    if (watching) return; const st = document.getElementById('stack'); if (!st) return; watching = true;
    new MutationObserver(() => { const tops = st.querySelectorAll(':scope > .screen:not(.out)'); const t = tops[tops.length - 1]; if (!t || t.dataset.page !== ID) camFlag(false); }).observe(st, { childList: true });
  }
  const go = (s) => P.nav.setState(s);
  const toast = (t) => P.toast && P.toast(t);
  const hap = (n) => { const ua = navigator.userActivation; if (P.haptic && (!ua || ua.hasBeenActive)) P.haptic(n); };

  // caret to the end of a contenteditable
  const toEnd = (el) => { try { const r = document.createRange(); r.selectNodeContents(el); r.collapse(false); const s = getSelection(); s.removeAllRanges(); s.addRange(r); } catch (e) { /* no selection API */ } };
  function textField(el, root) {
    const f = el.dataset.f; const max = LIMIT[f]; const ct = root.querySelector(`[data-ct="${f}"]`);
    const near = { name: 16, story: 90, hint: 32 }[f];
    const show = () => { const n = count(el.textContent); ct.textContent = n > near ? `还能写 ${Math.max(0, max - n)} 字` : ''; };
    // Chinese input: nothing is rewritten while pinyin is being composed; the check runs when the word is chosen
    const check = () => {
      let t = el.textContent;
      if (f === 'name') t = t.replace(/\n/g, '');
      if (count(t) > max) { const cps = [...t.replace(/^\s+/, '')]; t = cps.slice(0, max).join(''); el.textContent = t; toEnd(el); }
      if (el.children.length) { const sel = getSelection(); const off = sel && sel.rangeCount ? (() => { const r = sel.getRangeAt(0).cloneRange(); r.selectNodeContents(el); r.setEnd(sel.getRangeAt(0).endContainer, sel.getRangeAt(0).endOffset); return r.toString().length; })() : t.length; el.textContent = t; try { const r = document.createRange(); r.setStart(el.firstChild || el, Math.min(off, t.length)); r.collapse(true); sel.removeAllRanges(); sel.addRange(r); } catch (e) { toEnd(el); } }
      if (S.flags[f] && !PROMO.test(t)) S.flags[f] = false;
      D[f] = t; save(); show(); sendState(root);
    };
    el.addEventListener('input', (e) => { if (e.isComposing) return; check(); });
    el.addEventListener('compositionend', check);
    el.addEventListener('keydown', (e) => { if (e.key === 'Enter' && f !== 'story') { e.preventDefault(); el.blur(); } });
    el.addEventListener('paste', (e) => { e.preventDefault(); const t = (e.clipboardData || window.clipboardData).getData('text').replace(f === 'story' ? /\r/g : /[\r\n]+/g, ' '); document.execCommand('insertText', false, t); });
    show();
  }
  function sendState(root) {
    const b = root.querySelector('[data-mk="send"]'); if (!b) return;
    const ok = canSend(); b.disabled = !ok; b.classList.toggle('mk-off', !ok);
  }
  function seg(root) {
    const s = root.querySelector('.mk-sgm'); if (!s) return; const i = s.querySelector('i');
    const place = (b, anim) => { const k = [...s.querySelectorAll('button')].indexOf(b); if (!anim) i.style.transition = 'none'; i.style.transform = `translateX(${k * 100}%)`; if (!anim) { void i.offsetWidth; i.style.transition = ''; } };
    const pick = (b, anim) => { s.querySelectorAll('button').forEach((x) => x.setAttribute('aria-checked', x === b)); place(b, anim); D.when = b.dataset.v; save(); when(root); sendState(root); };
    s.addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; hap('selection'); pick(b, true); });
    s.addEventListener('keydown', (e) => { const d = { ArrowLeft: -1, ArrowRight: 1 }[e.key]; if (!d) return; const bs = [...s.querySelectorAll('button')]; const k = bs.findIndex((x) => x.getAttribute('aria-checked') === 'true'); const n = bs[(k + d + bs.length) % bs.length]; e.preventDefault(); n.focus(); pick(n, true); });
    pick(s.querySelector('[aria-checked="true"]') || s.querySelector('button'), false);
  }
  function when(root) {
    const w = root.querySelector('.mk-when'); w.innerHTML = WHEN[D.when](); const wl = w.querySelector('.mk-wl');
    const say = () => { const r = whenOK(); if (wl) { wl.textContent = r.t; wl.classList.toggle('mk-bad', !r.ok); } sendState(root); };
    if (D.when === 'b') {
      w.querySelectorAll('[data-date]').forEach((inp) => inp.addEventListener('change', () => { D[inp.dataset.date] = inp.value; save(); w.querySelector(`[data-d="${inp.dataset.date}"]`).textContent = md(inp.value); say(); }));
    }
    if (D.when === 'c') {
      const t = w.querySelector('.mk-trk'); const B = [w.querySelector('.mk-h1'), w.querySelector('.mk-h2')]; const fill = t.querySelectorAll('i');
      const set = () => {
        const [a, b] = D.h;
        B.forEach((x, k) => { x.style.left = D.h[k] / 24 * 100 + '%'; x.setAttribute('aria-valuenow', D.h[k]); x.setAttribute('aria-valuetext', (k && b <= a ? '次日 ' : '') + hh(D.h[k])); });
        w.querySelector('.mk-tt').textContent = a === b ? hh(a) : hoursText(a, b);
        if (a < b) { fill[0].style.left = a / 24 * 100 + '%'; fill[0].style.right = 100 - b / 24 * 100 + '%'; fill[1].style.display = 'none'; }
        else { fill[0].style.left = a / 24 * 100 + '%'; fill[0].style.right = '0%'; fill[1].style.display = ''; fill[1].style.left = '0%'; fill[1].style.right = 100 - b / 24 * 100 + '%'; }
        save(); say();
      };
      B.forEach((x, k) => {
        let on = false;
        const mv = (cx) => { const r = t.getBoundingClientRect(); const h = k ? Math.max(1, Math.min(24, Math.round((cx - r.left) / r.width * 24))) : Math.max(0, Math.min(23, Math.round((cx - r.left) / r.width * 24))); if (h !== D.h[k]) { D.h[k] = h; hap('selection'); set(); } };
        x.addEventListener('pointerdown', (e) => { on = true; try { x.setPointerCapture(e.pointerId); } catch (er) { /* synthetic */ } });
        x.addEventListener('pointermove', (e) => { if (on) mv(e.clientX); });
        ['pointerup', 'pointercancel'].forEach((n) => x.addEventListener(n, () => { on = false; }));
        x.addEventListener('keydown', (e) => { const s = { ArrowLeft: -1, ArrowRight: 1, ArrowDown: -1, ArrowUp: 1 }[e.key]; if (!s) return; e.preventDefault(); D.h[k] = k ? Math.max(1, Math.min(24, D.h[k] + s)) : Math.max(0, Math.min(23, D.h[k] + s)); set(); });
      });
      set();
      const hint = w.querySelector('.mk-hint'); if (hint) textField(hint, root);
    }
    say();
  }

  function bindWrite(root, state) {
    const K = spinner(root, '.mk-obj', { yaw: -0.45, light: 1 });
    void K;
    root.querySelectorAll('.mk-nm,.mk-story').forEach((el) => textField(el, root));
    seg(root);
    if (state === 'f-focused') { const n = root.querySelector('.mk-nm'); setTimeout(() => { n.focus(); toEnd(n); }, 60); }
    if (state === 'f-error' || state === 'rejected') { const m = root.querySelector('[data-f] mark'); if (m) setTimeout(() => { const sc = root.querySelector('.mk-scroll'); const y = m.getBoundingClientRect().top - sc.getBoundingClientRect().top + sc.scrollTop - sc.clientHeight / 2; if (m.getBoundingClientRect().bottom > sc.getBoundingClientRect().bottom - 130 && y > 0) sc.scrollTo({ top: y, behavior: reduce() ? 'auto' : 'smooth' }); }, 120); }
    sendState(root);
  }

  function bindCapture(root, state) {
    const g = root.querySelector('.mk-dial g'); const N = 72; const A = new Set();
    g.innerHTML = Array.from({ length: N }, (_, i) => { const a = i / N * Math.PI * 2; return `<line x1="${150 + Math.sin(a) * 132}" y1="${150 - Math.cos(a) * 132}" x2="${150 + Math.sin(a) * 146}" y2="${150 - Math.cos(a) * 146}"/>`; }).join('');
    const T = [...g.querySelectorAll('line')]; const b = root.querySelector('.mk-wb'); const bh = root.querySelector('.mk-bh'); const bs = root.querySelector('.mk-bs'); const o = root.querySelector('.mk-obj');
    const low = state === 'low-light';
    let full = false;
    const mark = (y) => {
      if (low) return;
      const c = ((Math.round((y + 0.45) / 6.2832 * N) % N) + N) % N; for (let k = -1; k < 2; k += 1) A.add((c + k + N) % N);
      T.forEach((l, i) => { l.classList.toggle('mk-on', A.has(i)); l.classList.toggle('mk-me', i === c); });
      const n = A.size; const was = full; full = n >= N; S.shots = Math.round(n / N * 62);
      bh.textContent = full ? '这一圈好了' : S.pass === 2 ? '再绕一圈' : '绕着它走一圈'; bs.textContent = `${S.shots} 张照片`;
      b.disabled = !full; b.classList.toggle('mk-off', !full);
      o.setAttribute('aria-valuenow', Math.round(n / N * 100)); o.setAttribute('aria-valuetext', `${S.shots} 张照片`);
      if (full && !was) hap('success');
    };
    const K = spinner(root, '.mk-obj', { yaw: -0.45, pitch: S.pass === 2 ? -0.35 : 0.2 }, mark);
    if (low) { T.forEach((l, i) => l.classList.toggle('mk-on', i < 20)); bs.textContent = '开一盏灯再继续'; }
    else { for (let y = -0.45; y < (S.pass === 2 ? 0.6 : 2.6); y += 0.05) mark(y); }
    // VoiceOver: increment = walk on
    o.addEventListener('keydown', (e) => { if (e.key === 'ArrowUp') { e.preventDefault(); K.o.yaw += 0.3; K.draw(); mark(K.o.yaw); } });
    if (low) { o.addEventListener('pointerdown', () => { if (!root.isConnected) return; }); }
  }

  function bindProcessing(root) {
    const g = root.querySelector('.mk-dial g'); const N = 72;
    g.innerHTML = Array.from({ length: N }, (_, i) => { const a = i / N * Math.PI * 2; return `<line x1="${150 + Math.sin(a) * 132}" y1="${150 - Math.cos(a) * 132}" x2="${150 + Math.sin(a) * 146}" y2="${150 - Math.cos(a) * 146}"/>`; }).join('');
    const T = [...g.querySelectorAll('line')]; const pct = root.querySelector('[data-pct]');
    const K = kettle(root.querySelector('.mk-obj canvas'), { yaw: -0.45, sil: 1 });
    const D0 = reduce() ? 900 : 4200; const t0 = performance.now(); const p0 = S.prog || 0; let last = -1;
    const step = (t) => {
      if (!root.isConnected) return;
      const k = Math.min(1, p0 + (t - t0) / D0); S.prog = k; const n = Math.round(k * N);
      if (n !== last) { last = n; T.forEach((l, i) => l.classList.toggle('mk-on', i < n)); pct.textContent = Math.round(k * 100); K.o.sil = 1 - k; K.draw(); }
      if (k < 1) requestAnimationFrame(step); else { S.prog = 0; hap('success'); go('preview'); }
    };
    requestAnimationFrame(step);
  }

  function bindCounter(root, state) {
    const K = kettle(root.querySelector('.mk-tent canvas'), { yaw: -0.45 }); void K;
    const c = root.querySelector('.mk-tent'); const s = root.querySelector('.mk-stand');
    if (c && s && !reduce()) { s.addEventListener('pointermove', (e) => { const r = s.getBoundingClientRect(); c.style.setProperty('--ry', ((e.clientX - r.left) / r.width - 0.5) * 22 + 'deg'); }); s.addEventListener('pointerleave', () => c.style.setProperty('--ry', '0deg')); }
  }

  function pickFile(root) {
    const inp = root.querySelector('[data-mk-file]'); if (!inp) return;
    inp.value = ''; inp.click();
  }
  function onFile(root, inp) {
    const f = inp.files && inp.files[0]; if (!f) return;
    const ext = (/\.([a-z0-9]+)$/i.exec(f.name) || [])[1] || '';
    const mb = Math.round(f.size / 1048576 * 10) / 10;
    if (!/^(usdz|glb)$/i.test(ext)) { S.badFile = f.name; S.badMeta = '只收 USDZ 和 GLB'; go('blocked'); return; }
    if (f.size > MAX_MB * 1048576) { S.badFile = f.name; S.badMeta = `${ext.toUpperCase()} · ${mb} MB`; go('blocked'); return; }
    D.model = { file: f.name, mb, kind: 'file' }; save(); go(f.size > MAX_MB * 1048576 * 0.8 ? 'heavy' : 'import');
  }

  function bind(root, ctx) {
    const state = ctx.state;
    watch(); camFlag(CAM.indexOf(state) >= 0);
    release();
    if (state === 'capturing' || state === 'low-light') bindCapture(root, state);
    else if (state === 'processing') bindProcessing(root);
    else if (state === 'flip') { const K = kettle(root.querySelector('.mk-obj canvas'), { yaw: -0.45 }); void K; }
    else if (state === 'intro' || state === 'ready' || state === 'process-error') spinner(root, '.mk-obj', { yaw: -0.45, sil: state === 'process-error' ? 0.7 : 0 });
    else if (state === 'import' || state === 'heavy' || state === 'preview') spinner(root, '.mk-obj', { yaw: -0.45, light: 1 });
    else if (state === 'submitted' || state === 'counter' || state === 'paused' || state === 'retired') bindCounter(root, state);
    else if (root.querySelector('.mk-nm')) bindWrite(root, state);
    const fi = root.querySelector('[data-mk-file]'); if (fi) fi.addEventListener('change', () => onFile(root, fi));

    root.addEventListener('click', (e) => {
      const b = e.target.closest('[data-mk]'); if (!b || b.disabled) return;
      const a = b.dataset.mk;
      if (a === 'ready') go('ready');
      else if (a === 'go') { S.pass = 1; go('capturing'); }
      else if (a === 'flip') { hap('selection'); go('flip'); }
      else if (a === 'pass2') { S.pass = 2; S.from = 'pass2'; go('capturing'); }
      else if (a === 'build') { S.prog = 0; go('processing'); }
      else if (a === 'leave') { toast('做好了会回到这里'); P.nav.pop ? P.nav.pop() : history.back(); }
      else if (a === 'rescan') { S.pass = 1; go(state === 'details' || state.indexOf('f-') === 0 ? 'intro' : 'capturing'); }
      else if (a === 'import' || a === 'pick') { if (a === 'pick') pickFile(root); else go('import'); }
      else if (a === 'use') { D.model = { file: b.dataset.file, mb: 8.2, kind: b.dataset.kind }; save(); hap('selection'); go('details'); }
      else if (a === 'more') P.openActionSheet({ items: [{ t: '重扫', state: 'intro' }, { t: '换一个模型文件', state: 'import' }, { t: '清空', destructive: true, dialog: { title: '清空这份草稿？', msg: '名字、故事和时间都会清掉', ok: '清空', danger: true, then: { state: 'f-empty' } } }] });
      else if (a === 'send') send(root);
      else if (a === 'sw') { const on = b.getAttribute('aria-checked') !== 'true'; b.disabled = true; setTimeout(() => { b.disabled = false; hap('selection'); go(on ? 'counter' : 'paused'); }, 350); }
      else if (a === 'cmore') P.openActionSheet({ items: [
        { t: '换一个码', dialog: { title: '换一个码？', msg: '打印出来的卡会马上不能用', ok: '换码', then: { toast: '新码已生效，重新打印' } } },
        { t: '下架', destructive: true, dialog: { title: '下架它？', msg: '下架后不能恢复。已经收下的人还留着', ok: '下架', danger: true, then: { state: 'retired' } } },
      ] });
      else if (a === 'print') P.openActionSheet({ title: `${D.name || '河畔铜壶'} · 柜台卡`, items: [{ t: '打印', toast: '已交给打印机' }, { t: '存到「文件」', toast: '已存为 PDF' }, { t: '分享…', toast: '系统分享' }] });
      else if (a === 'again') go('intro');
    });
  }
  // 换一个码 changes the code only after the dialog says yes (the dialog's then.toast runs, then we redraw)
  document.addEventListener('click', (e) => {
    const ok = e.target.closest('.dialog button'); if (!ok) return;
    const dlg = ok.closest('.dialog'); if (!dlg || !/换一个码/.test(dlg.textContent) || !/换码/.test(ok.textContent)) return;
    let c = ''; for (let i = 0; i < 6; i += 1) c += CODE_AB[Math.floor(Math.random() * CODE_AB.length)];
    S.code = c; setTimeout(() => { if (P.nav && document.querySelector(`.screen[data-page="${ID}"]`)) go('counter'); }, 320);
  }, true);

  function send(root) {
    if (!canSend()) return;
    const joined = [D.name, D.story, D.when === 'c' ? D.hint : ''].join(' ');
    go('f-loading');
    setTimeout(() => {
      // the prototype's stand-in for the server: 422 COLLECTIBLE_TEXT_REJECTED with its msg; mark the field that has it
      if (PROMO.test(joined)) { S.flags = flagsOf(); S.msg = REJECT_MSG; S.real = true; hap('error'); go('f-error'); return; }
      hap('success'); try { localStorage.removeItem(KEY); } catch (e) { /* ignore */ } go('submitted');
    }, reduce() ? 200 : 900);
    void root;
  }

  const DEF = {
    id: ID, title: '招牌收藏品', area: '收藏品 · 商家', route: null,
    states: STATES.slice(), nav: false, large: false, dockHide: true,
    render, bind,
  };
  P.page(DEF);
  const own = { render, bind, nav: false, large: false, states: STATES.slice() };
  const reassert = () => {
    const d = P.pages[ID] || DEF; Object.assign(d, { render: own.render, bind: own.bind, nav: own.nav, large: own.large, dockHide: true });
    STATES.forEach((s) => { if (d.states.indexOf(s) < 0) d.states.push(s); });
    if (P.fk && P.fk.KEEP && P.fk.KEEP.indexOf(ID) < 0) P.fk.KEEP.push(ID);
    if (P.fk && P.fk.forms) delete P.fk.forms[ID];
    const r = (P.review = P.review || {});
    r[ID] = Object.assign({}, r[ID] || {}, { kind: 'redesign', status: 'pending', date: '12-22', note: 'ui2 R4 #mk：绕着走一圈 → 写两句话 → 放在柜台上；黑白灰，浅色页，拍摄部分深色' });
  };
  // later files (forms kit) wrap this page at start; put ours back after them
  const start0 = P.start;
  P.start = function () { try { reassert(); } catch (e) { console.error(e); } return start0.apply(this, arguments); };
})(window.Proto);
