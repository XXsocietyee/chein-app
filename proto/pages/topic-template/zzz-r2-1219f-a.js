/* R2 owner-1219f · topic-a: rebuilds of the topic / template / project / earnings pages in direction A · 朱印.
   Brief: /handoff/PROTO-FULL-PASS-1219.md (R2 lane), DESIGN-STANDARD-1219 §1–§4 + §7, NATIVE-RULES §0/§2, DESIGN-DIRECTION-1219 §1 A.
   Parts come from the R2 kit (P.r2, pages/ticketing-a/00-r2-1219f.js) and the §7 kit (P.c7). Each page keeps its states,
   sheets and the delegated actions of its source file (data-ttact / data-tt* attributes), so the original behaviour keeps working.
   Pages: topic-detail, topic-tickets, topic-pricing, topic-pricing-partner, topic-merchant-info, topic-merchant-apply,
   template-detail, topic-preview, topic-template-detail, template-shelf, my-templates, my-projects, project-detail,
   info-guide, info-detail, earnings, income-detail, earnings-analysis. Table: handoff/r2-1219f/topic-a.md */
(function (P) {
  'use strict';
  const R = P.r2;
  if (!R || !P.pages) return;
  const T = R.T;
  const esc = P.esc;
  const I = (n, s) => P.icon(n, s);
  const at = P.ui.attrs;
  const ui = P.ui;
  const tt = P.tt;
  const D = P.data.tt;
  const c7 = P.c7;
  const C = R.C;
  const en = () => !!(P.lang && P.lang() === 'en');
  const yuan = (n) => '¥' + (Math.round(Number(n) * 100) / 100).toFixed(2).replace(/\.00$/, '');
  const money = (n) => Number(n).toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
  const parse = (html) => { const t = document.createElement('template'); t.innerHTML = html; return t.content; };
  const txt = (root, sel) => { const e = root && root.querySelector(sel); return e ? e.textContent.trim() : ''; };
  const def = (id) => P.pages[id];
  const glassBtn = (icon, label, on, extra) => `<button class="r2-btn glass${extra ? ' ' + extra : ''}" aria-label="${esc(label)}"${on ? at(on) : ''}>${I(icon, 20)}</button>`;
  const stars = (n, s) => `<span class="r2a-stars" aria-label="${n}/5">${[1, 2, 3, 4, 5].map((i) => `<i class="${i <= Math.round(n) ? 'on' : ''}">${I('star', s || 12)}</i>`).join('')}</span>`;
  const navT = (zh, enT, extra) => (ctx) => Object.assign({ title: T(zh, enT) }, typeof extra === 'function' ? extra(ctx) : extra || {});
  const noPerm = (title, action) => R.empty({ icon: 'lock', title, sub: T('请联系管理员开通', 'Ask an admin for access'), action: action || [T('去我的', 'Go to Me'), { tab: 'me' }] });
  const wrapBind = (id, fn) => { const d = def(id); if (!d) return; const b0 = d.bind; d.bind = function (root, ctx) { if (b0) { try { b0.call(this, root, ctx); } catch (e) { /* original bind expects the old markup */ } } fn(root, ctx); }; };

  /* ======================================================================
     styles (scoped to R2 screens; prefix r2a-)
     ====================================================================== */
  const MINE = ['topic-detail', 'topic-tickets', 'topic-pricing', 'topic-pricing-partner', 'topic-merchant-info', 'topic-merchant-apply', 'template-detail', 'topic-preview', 'topic-template-detail', 'template-shelf', 'my-templates', 'my-projects', 'project-detail', 'info-guide', 'info-detail', 'earnings', 'income-detail', 'earnings-analysis'];
  const SC = MINE.map((id) => `.screen[data-page="${id}"]`).join(',');
  const css = `
/* perforated edge only (the kit mask tiles holes over the whole cover): solid centre + a ring of half-holes on the edge */
:is(${SC}) .r2-stamp{-webkit-mask:linear-gradient(#000 0 0) center/calc(100% - 10px) calc(100% - 10px) no-repeat,radial-gradient(circle 3.6px at 5px 5px,#0000 96%,#000) -5px -5px/10px 10px;mask:linear-gradient(#000 0 0) center/calc(100% - 10px) calc(100% - 10px) no-repeat,radial-gradient(circle 3.6px at 5px 5px,#0000 96%,#000) -5px -5px/10px 10px;padding:9px}
.r2a-by{all:unset;display:inline-flex;align-items:center;gap:8px;cursor:pointer;font:500 15px var(--sys);color:var(--r2-ink)}
.r2a-by img{width:24px;height:24px;border-radius:50%;object-fit:cover}
.r2a-by small{font:400 15px var(--sys);color:var(--r2-ink2)}
.r2a-rate{display:inline-flex;align-items:center;gap:6px}
.r2a-stars{display:inline-flex;gap:1px;color:var(--r2-gold)}.r2a-stars i{display:inline-flex;opacity:.28}.r2a-stars i.on{opacity:1}
.r2a-status{display:flex;align-items:center;gap:10px;margin:18px 20px 0;font:500 15px var(--sys);color:var(--r2-ink2)}
.r2a-status .r2-dot{font-size:15px}
.r2a-status button{all:unset;margin-left:auto;color:var(--r2-accent);font:500 15px var(--sys);cursor:pointer}
.r2a-offline{display:flex;align-items:center;gap:10px;margin:14px 20px 0;padding:12px 16px;border-radius:16px;background:var(--r2-card);font:500 15px var(--sys);color:var(--r2-ink)}
.r2a-offline svg{color:var(--r2-ink3)}
.r2a-stats{margin-top:26px}
.screen:has(>.r2-mark) .topic-template-tpd-stat:empty{display:none}
.r2a-stops{display:grid;grid-template-columns:repeat(var(--n,6),minmax(0,1fr));gap:6px;margin:0 20px;text-align:center}
.r2a-stops>button{all:unset;display:flex;flex-direction:column;align-items:center;gap:8px;cursor:pointer;min-width:0}
.r2a-stops small{font:400 11px/1.25 var(--sys);color:var(--r2-ink2);max-width:100%;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.r2a-segw{margin:30px 0 0}
.r2a-segw .seg{margin-bottom:0!important}
.r2a-pane{padding-bottom:8px}
.r2a-avs{display:inline-flex;flex:0 0 auto;min-width:56px}
.r2a-need{display:block;font:500 13px var(--sys);color:var(--r2-gold);text-align:right;margin-top:2px}
.r2a-rv-top{display:flex;align-items:center;gap:16px;margin:0 20px 14px}
.r2a-rv-top b{font:700 44px/1 var(--sysd);color:var(--r2-ink);font-variant-numeric:tabular-nums}
.r2a-rv-top>span{display:flex;flex-direction:column;gap:4px;font:400 13px var(--sys);color:var(--r2-ink2)}
.r2a-rv-top .r2-btn{margin-left:auto}
.r2a-rv{padding:16px;display:flex;flex-direction:column;gap:6px;position:relative}
.r2a-rv+.r2a-rv::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--r2-line)}
.r2a-rv-h{display:flex;align-items:center;gap:8px;font:600 15px var(--sys);color:var(--r2-ink)}
.r2a-rv-h .r2-dot{font-size:12px}
.r2a-rv-h time{margin-left:auto;font:400 13px var(--sys);color:var(--r2-ink3)}
.r2a-rv p{margin:0;font:400 15px/1.5 var(--sys);color:var(--r2-ink2)}
.r2a-spoil{all:unset;cursor:pointer;display:block;position:relative;border-radius:10px;overflow:hidden}
.r2a-spoil p{filter:blur(6px)}
.r2a-spoil span{position:absolute;inset:0;display:grid;place-items:center;font:600 13px var(--sys);color:var(--r2-ink)}
.r2a-spoil.open p{filter:none}.r2a-spoil.open span{display:none}
.r2a-story{margin:0 20px;font:400 17px/1.65 var(--sys);color:var(--r2-ink);white-space:pre-line}
.r2a-ch{margin:0;position:relative}
.r2a-ch+.r2a-ch::before{content:"";position:absolute;top:0;left:76px;right:0;border-top:.5px solid var(--r2-line);z-index:1}
.r2a-ch summary{list-style:none}.r2a-ch summary::-webkit-details-marker{display:none}
.r2a-ch summary .r2-chev svg{transition:transform .3s var(--spring)}
.r2a-ch[open] summary .r2-chev svg{transform:rotate(90deg)}
.r2a-ch p{margin:0;padding:0 16px 16px 76px;font:400 15px/1.55 var(--sys);color:var(--r2-ink2)}
.r2a-cast{display:flex;gap:18px;overflow-x:auto;scrollbar-width:none;padding:0 20px}
.r2a-cast::-webkit-scrollbar{display:none}
.r2a-cast>button{all:unset;cursor:pointer;flex:0 0 84px;display:flex;flex-direction:column;align-items:center;gap:6px;text-align:center}
.r2a-cast img{width:64px;height:64px;border-radius:50%;object-fit:cover}
.r2a-cast b{font:500 15px var(--sys);color:var(--r2-ink)}
.r2a-cast span{font:400 13px var(--sys);color:var(--r2-ink2);max-width:84px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.r2a-map{all:unset;box-sizing:border-box;display:block;position:relative;margin:0 20px;width:calc(100% - 40px);height:188px;border-radius:22px;overflow:hidden;background:var(--r2-card);cursor:pointer}
.r2a-map svg{position:absolute;inset:0;width:100%;height:100%}
.r2a-map>span{position:absolute;right:12px;bottom:12px;display:inline-flex;align-items:center;gap:6px;height:34px;padding:0 14px;border-radius:17px;background:color-mix(in srgb,var(--r2-paper) 72%,transparent);backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px);font:500 15px var(--sys);color:var(--r2-ink)}
.r2a-chh{margin:22px 20px 10px;font:600 15px var(--sys);color:var(--r2-ink2)}
.r2a-tl .c7-tl{margin:0 20px}
.screen:has(>.r2-mark) .c7-tl.card{border-radius:22px}
.r2a-cta-price{font-variant-numeric:tabular-nums}
/* event.js club block on topic-detail (Bet 3), re-toned */
.screen:has(>.r2-mark) .bc-add{margin:28px 20px 0;padding:0;background:none;border:0}
.screen:has(>.r2-mark) .bc-add .bc-add-tag{display:none}
.screen:has(>.r2-mark) .bc-add .bc-inv-club>span{flex:1;min-width:0}.screen:has(>.r2-mark) .bc-add .bc-inv-club b{display:block}
.screen:has(>.r2-mark) .bc-add .group{margin-left:0!important;margin-right:0!important}
/* generic */
.r2a-lead{margin:6px 20px 0;font:400 15px var(--sys);color:var(--r2-ink2)}
.r2a-big{margin:8px 20px 0;display:flex;flex-direction:column;gap:6px}
.r2a-big span{font:500 15px var(--sys);color:var(--r2-ink2)}
.r2a-big b{font:700 56px/1 var(--sysd);letter-spacing:-1px;color:var(--r2-ink);font-variant-numeric:tabular-nums}
.r2a-big b small{font:600 24px var(--sysd);color:var(--r2-ink2);margin-right:4px}
.r2a-acts{display:grid;grid-template-columns:repeat(var(--n,4),1fr);gap:8px;margin:26px 20px 0}
.r2a-acts button{all:unset;cursor:pointer;display:flex;flex-direction:column;align-items:center;gap:8px;font:500 13px var(--sys);color:var(--r2-ink)}
.r2a-acts button>span{width:56px;height:56px;border-radius:28px;display:grid;place-items:center;background:var(--r2-card);color:var(--r2-ink);transition:transform .2s var(--spring)}
.r2a-acts button.pri>span{background:var(--r2-btn);color:var(--r2-on-btn)}
.r2a-acts button:active>span{transform:scale(.92)}
.r2a-chart{margin:0 20px;padding:20px 16px 14px;border-radius:22px;background:var(--r2-card)}
.r2a-bars{display:grid;grid-template-columns:repeat(var(--n,6),1fr);gap:10px;align-items:end;height:150px}
.r2a-bars button{all:unset;cursor:pointer;height:100%;display:flex;flex-direction:column;justify-content:flex-end;align-items:center;gap:8px;font:400 12px var(--sys);color:var(--r2-ink3)}
.r2a-bars button i{display:block;width:100%;max-width:34px;height:var(--h);min-height:4px;border-radius:8px 8px 3px 3px;background:color-mix(in srgb,var(--r2-ink) 16%,transparent);transition:background .25s,height .5s cubic-bezier(.3,1.3,.5,1)}
.r2a-bars button.cur i{background:var(--r2-accent)}
.r2a-bars button.cur{color:var(--r2-ink)}
.r2a-chart-k{display:flex;align-items:baseline;justify-content:space-between;margin-bottom:18px}
.r2a-chart-k span{font:500 15px var(--sys);color:var(--r2-ink2)}
.r2a-chart-k b{font:700 28px var(--sysd);color:var(--r2-ink);font-variant-numeric:tabular-nums}
.r2a-amt-in{color:var(--r2-jade)!important}
.r2a-amt-out{color:var(--r2-ink)!important}
.r2a-src{padding:14px 16px;display:flex;flex-direction:column;gap:10px;position:relative;cursor:pointer}
.r2a-src+.r2a-src::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--r2-line)}
.r2a-src>div{display:flex;justify-content:space-between;font:400 17px var(--sys);color:var(--r2-ink)}
.r2a-src>div b{font:600 17px var(--sys);font-variant-numeric:tabular-nums}
.r2a-filter{display:flex;gap:8px;overflow-x:auto;scrollbar-width:none;padding:0 20px;margin:14px 0 6px}
.r2a-filter::-webkit-scrollbar{display:none}
.r2a-filter .chips{margin:0;padding:0;flex-wrap:nowrap}
.r2a-mcard{display:flex;flex-direction:column}
.r2a-tags{display:flex;flex-wrap:wrap;gap:8px;margin:0 20px}
.r2a-tags>*{all:unset;display:inline-flex;align-items:center;gap:6px;height:34px;padding:0 14px;border-radius:17px;background:var(--r2-card);font:500 15px var(--sys);color:var(--r2-ink);cursor:pointer}
.r2a-tags img{width:18px;height:18px;object-fit:contain}
.r2a-tags>.sel{background:var(--r2-btn);color:var(--r2-on-btn)}
.r2a-rail{display:flex;gap:14px;overflow-x:auto;scrollbar-width:none;padding:0 20px;scroll-padding:0 20px;scroll-snap-type:x mandatory}
.r2a-rail::-webkit-scrollbar{display:none}
.r2a-tcard{all:unset;cursor:pointer;flex:0 0 228px;scroll-snap-align:start;display:flex;flex-direction:column;gap:10px}
.r2a-tcard .r2-stamp{--w:100%}
.r2a-tcard b{font:600 17px/1.3 var(--sys);color:var(--r2-ink);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.r2a-tcard span{font:400 13px var(--sys);color:var(--r2-ink2);margin-top:-6px}
.r2a-tcard.sm{flex-basis:160px}
.r2a-feat{all:unset;cursor:pointer;display:block;margin:0 20px;position:relative}
.r2a-feat .r2-stamp img{aspect-ratio:16/10}
.r2a-feat .r2-seal{position:absolute;right:-4px;bottom:62px}
.r2a-feat div{padding:14px 2px 0}
.r2a-feat div b{display:block;font:900 26px/1.15 var(--r2-serif);color:var(--r2-ink)}
.r2a-feat div span{display:block;margin-top:6px;font:400 15px var(--sys);color:var(--r2-ink2)}
.r2a-doc{margin:0 20px;font:400 17px/1.65 var(--sys);color:var(--r2-ink)}
.r2a-doc h5{font:700 20px var(--sysd);margin:26px 0 8px;color:var(--r2-ink)}
.r2a-doc p{margin:0 0 14px}
.r2a-doc ul{margin:0 0 14px;padding-left:20px}
.r2a-doc li{margin:0 0 8px}
.r2a-doc a{color:var(--r2-accent);cursor:pointer}
.r2a-date{margin:6px 20px 0;font:400 15px var(--sys);color:var(--r2-ink2)}
.r2a-h1{margin:4px 20px 0;font:700 28px/1.2 var(--sysd);color:var(--r2-ink)}
.r2a-form{margin:0 20px;background:var(--r2-card);border-radius:22px;overflow:hidden}
.r2a-fr{display:flex;align-items:center;gap:12px;min-height:56px;padding:10px 16px;position:relative;font:400 17px var(--sys);color:var(--r2-ink)}
.r2a-fr+.r2a-fr::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--r2-line)}
.r2a-fr>span:first-child{flex:0 0 auto}
.r2a-fr input{flex:1;min-width:0;background:none;border:0;outline:none;text-align:right;font:400 17px var(--sys);color:var(--r2-ink2)}
.r2a-fr.err input,.r2a-fr.err>span:first-child{color:var(--r2-red)}
.r2a-fr .r2a-req{color:var(--r2-red);margin-left:2px}
.r2a-fr textarea{flex:1;min-height:96px;background:none;border:0;outline:none;resize:none;font:400 17px/1.45 var(--sys);color:var(--r2-ink)}
.r2a-fr.col{flex-direction:column;align-items:stretch}
.r2a-fr .cnt{align-self:flex-end;font:400 13px var(--sys);color:var(--r2-ink3)}
.r2a-fr .r2a-v{flex:1;text-align:right;color:var(--r2-ink2);overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.r2a-fr .r2a-v.ph{color:var(--r2-ink3)}
.r2a-fr.tap{cursor:pointer}
.r2a-foot{margin:8px 36px 0;font:400 13px var(--sys);color:var(--r2-ink3)}
.r2a-foot.err{color:var(--r2-red)}
.r2a-price{display:flex;align-items:center;gap:14px;margin:0 20px}
.r2a-price input[type=range]{flex:1;accent-color:var(--r2-accent)}
.r2a-split{display:flex;height:12px;border-radius:6px;overflow:hidden;gap:2px;margin:0 20px}
.r2a-split i{display:block;height:100%}
.r2a-legend{margin-top:14px}
.r2a-sw{width:10px;height:10px;border-radius:3px;display:inline-block;margin-right:8px}
.r2a-pics{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;padding:4px 16px 16px}
.r2a-pics>div,.r2a-pics>button{all:unset;box-sizing:border-box;position:relative;aspect-ratio:5/3;border-radius:10px;background:center/cover color-mix(in srgb,var(--r2-ink) 7%,transparent);display:grid;place-items:center;color:var(--r2-ink2);cursor:pointer}
.r2a-pics .del{all:unset;position:absolute;top:4px;right:4px;width:22px;height:22px;border-radius:11px;background:rgba(0,0,0,.55);color:#fff;display:grid;place-items:center;cursor:pointer}
.r2a-succ{display:flex;flex-direction:column;align-items:center;text-align:center;gap:10px;padding:48px 24px 8px}
.r2a-succ b{font:700 28px var(--sysd);color:var(--r2-ink)}
.r2a-succ span{font:400 15px var(--sys);color:var(--r2-ink2)}
.r2a-succ .r2-seal{margin-bottom:12px}
.r2a-grp{margin:22px 20px 8px;font:400 13px var(--sys);color:var(--r2-ink2);text-transform:none}
.r2a-tkt .c7-tk{margin:0 20px 14px}
.r2a-tk{margin:0 20px 14px;border-radius:22px;overflow:hidden;background:var(--r2-card)}
.r2a-tk>button{all:unset;cursor:pointer;display:block;width:100%;position:relative}
.r2a-tk .r2-stamp{--w:100%;margin:0;filter:none}
.r2a-tk .r2-stamp img{aspect-ratio:16/7}
.r2a-tk.open .r2-stamp img{aspect-ratio:16/9}
.r2a-tk-h{display:flex;align-items:center;gap:12px;padding:14px 16px}
.r2a-tk-h b{flex:1;font:900 22px/1.2 var(--r2-serif);color:var(--r2-ink)}
.r2a-tk-h span{font:400 13px var(--sys);color:var(--r2-ink2)}
.r2a-tk-b{padding:0 16px 16px}
.r2a-tk-b p{margin:0 0 16px;font:400 15px/1.5 var(--sys);color:var(--r2-ink2)}
.r2a-tk-b .r2-stats{margin:0 0 16px}
.r2a-tk-b .r2-stat b{font-size:24px}
.r2a-mrow{display:flex;gap:10px;margin:14px 20px 0}
.r2a-mrow .r2-btn{flex:1;height:44px;font-size:15px}
.r2a-pad{height:24px}
.r2a-mtl{background:var(--r2-card)!important;border-radius:22px!important}
.r2a-mtl .mt-more{background:color-mix(in srgb,var(--r2-ink) 10%,transparent)!important;color:var(--r2-ink)!important}
.r2a-mtl .c7-item b{color:var(--r2-ink)!important}
.r2a-shelf{background:none!important}
.r2a-cuv-sm .r2-cuv{padding:24px 32px 8px}
.r2a-pj{position:relative}
.r2a-pj+.r2a-pj::before{content:"";position:absolute;top:0;left:74px;right:0;border-top:.5px solid var(--r2-line)}
.r2a-pj .r2-rt>span{display:flex;align-items:center;gap:6px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.r2a-sep{font-style:normal;color:var(--r2-ink3)}
.r2a-more{all:unset;flex:0 0 auto;width:36px;height:36px;border-radius:18px;display:grid;place-items:center;color:var(--r2-ink2);cursor:pointer;background:color-mix(in srgb,var(--r2-ink) 8%,transparent)}
.r2a-ops{display:flex;flex-wrap:wrap;gap:8px;padding:0 16px 14px 74px}
.r2a-ops .r2-btn{height:32px;font-size:13px;padding:0 12px}
.r2a-ops .r2a-del{background:color-mix(in srgb,var(--r2-red) 14%,transparent);color:var(--r2-red)}
.r2a-shelf .topic-template-sh-rail{padding-left:20px!important;padding-right:20px!important}
.r2a-shelf .topic-template-sh-h{padding-left:20px!important}
.r2a-shelf .chips{padding-left:20px!important}
:is(${SC}):has(>.r2-cta){display:flex;flex-direction:column}
:is(${SC})>.r2-cta{margin-top:auto}
:is(${SC}):has(>.r2-cta)>*{flex-shrink:0}
:is(${SC}) .seg.cyt-fill button.sel{color:var(--r2-ink)!important}
:is(${SC}) .r2-list .r2-rt b{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.r2-btn.busy{pointer-events:none;opacity:.7}
.r2a-fr .topic-template-ma-up{border:1px dashed var(--r2-line);color:var(--r2-ink2);border-radius:12px}
.r2a-fr .topic-template-ma-up small{color:var(--r2-ink3)}
.r2a-fr .topic-template-ma-grid>div{background-color:color-mix(in srgb,var(--r2-ink) 7%,transparent);color:var(--r2-ink2)}
.r2a-hero-sm{display:flex;gap:16px;align-items:center;margin:4px 20px 0}
.r2a-hero-sm .r2-stamp{--w:112px;flex:0 0 auto}
.r2a-hero-sm .r2-stamp img{aspect-ratio:1}
.r2a-hero-sm>div{flex:1;min-width:0;display:flex;flex-direction:column;gap:6px}
.r2a-hero-sm h1{margin:0;font:900 26px/1.15 var(--r2-serif);color:var(--r2-ink)}
.r2a-hero-sm span{font:400 15px var(--sys);color:var(--r2-ink2)}
.r2a-quote{margin:0 20px;padding:16px 18px;border-radius:22px;background:var(--r2-card);font:400 17px/1.55 var(--sys);color:var(--r2-ink);position:relative}
.r2a-quote small{display:block;margin-top:10px;font:500 13px var(--sys);color:var(--r2-ink2)}
.r2a-chips{display:flex;flex-wrap:wrap;gap:8px;margin:0 20px}
.r2a-chips span{display:inline-flex;align-items:center;height:30px;padding:0 12px;border-radius:15px;background:var(--r2-card);font:500 13px var(--sys);color:var(--r2-ink)}
.r2a-steps{margin:0 20px;counter-reset:s}
.r2a-steps li{list-style:none;display:flex;gap:12px;padding:10px 0;font:400 17px/1.45 var(--sys);color:var(--r2-ink)}
.r2a-steps li i{flex:0 0 26px;height:26px;border-radius:7px;display:grid;place-items:center;background:var(--r2-seal);color:var(--r2-on-seal);font:900 14px var(--r2-serif);font-style:normal;transform:rotate(-3deg)}
.r2a-steps ol{margin:0;padding:0}
.r2a-deck{position:relative;height:330px;margin:4px 0 0}
.r2a-deck .r2-stamp{position:absolute;left:50%;top:10px;--w:220px;margin-left:-110px;transition:transform .5s cubic-bezier(.3,1.3,.5,1),opacity .3s}
.r2a-deck .r2-stamp img{aspect-ratio:3/4}
.r2a-deck .p1{transform:translateX(-86px) rotate(-9deg) scale(.88);opacity:.85}
.r2a-deck .p2{transform:translateX(86px) rotate(9deg) scale(.88);opacity:.85}
.r2a-deck .p0{z-index:2}
.r2a-deck .r2-seal{position:absolute;left:50%;margin-left:70px;top:258px;z-index:3}
.r2a-mid{text-align:center;padding:0 20px}
.r2a-mid h1{margin:0;font:900 30px/1.15 var(--r2-serif);color:var(--r2-ink)}
.r2a-mid p{margin:8px 0 0;font:400 15px var(--sys);color:var(--r2-ink2)}
.reduce-motion .r2a-deck .r2-stamp,.reduce-motion .r2a-bars button i{transition:none}
`;
  if (!document.getElementById('r2a-css')) { const st = document.createElement('style'); st.id = 'r2a-css'; st.textContent = css; document.head.appendChild(st); }

  /* ======================================================================
     topic-detail · H (system frame + stamp cover, seal route) — /pages/topic/index/index
     ====================================================================== */
  const TD = D.topicDetail;
  const STOP_SEAL = { n1: '思', n2: '周', n3: '音', n4: '世', n5: '和', n6: '塔' };
  const TOPIC_SEAL = { t1: '年', t2: '味', t3: '热', t4: '影', t5: '日', t6: '异' };
  const STOPS = []; D.chapters.forEach((c) => c.nodes.forEach((n) => STOPS.push(Object.assign({ ch: c.title }, n))));
  const PREP_ST = ['prep-done', 'prep-night', 'prep-loading', 'prep-error', 'prep-refused'];
  const tdDef = def('topic-detail');
  if (tdDef) {
    const r0 = tdDef.render;
    const prepRow = (mode) => {
      let ic = 'info'; let text = T('开局前准备 · 还有 2 项未勾选', 'Pre-round prep · 2 items left'); let on = { sheet: 'prep' }; let tint = 'var(--r2-gold)'; let busy = false;
      if (mode === 'prep-done' || mode === 'prep-refused') { ic = 'check'; text = T('开局前准备 · 已全部勾选', 'Pre-round prep · all ticked'); tint = 'var(--r2-jade)'; }
      if (mode === 'prep-night') { ic = 'moon'; text = T('开局前准备 · 夜间 20:00–06:00 开放', 'Pre-round prep · opens 20:00–06:00'); tint = 'var(--r2-ink2)'; }
      if (mode === 'prep-loading') { busy = true; text = T('开局前准备 · 正在加载', 'Pre-round prep · loading'); on = { toast: T('正在加载…', 'Loading…') }; }
      if (mode === 'prep-error') { ic = 'warn'; text = T('开局前准备加载失败 · 轻点重试', 'Couldn’t load prep · tap to retry'); on = { busy: '', 'busy-then': { state: 'applied' } }; tint = 'var(--r2-red)'; }
      const lead = busy ? '<span class="r2-lead ic"><span class="spinner" style="width:20px;height:20px"></span></span>' : `<span class="r2-lead ic" style="--t:${tint}">${I(ic, 20)}</span>`;
      return `<button type="button" class="r2-row tap" data-tp-preprow aria-label="${esc(text)}"${at(on)}>${lead}<span class="r2-rt"><b data-tp-preptx>${esc(text)}</b></span><span class="r2-chev">${I('chev', 14)}</span></button>`;
    };
    const cta = (st, Tp, mode) => {
      const price = Tp.price ? yuan(Tp.price) : '';
      const buyLabel = Tp.price ? `${price} · ${T('购买', 'Buy')}` : T('免费报名', 'Sign up free');
      const fav = (on) => glassBtn('heart', T('收藏', 'Save'), on, '');
      if (st === 'applied') {
        if (mode === 'prep-loading') return R.cta(R.btn(T('开始游玩', 'Start'), null, { disabled: true }), glassBtn('ticket', T('票夹', 'Tickets'), { push: 'ticket-wallet' }));
        if (mode === 'prep-night') return R.cta(R.btn(T('20:00 开放', 'Opens 20:00'), { sheet: 'prep' }), glassBtn('ticket', T('票夹', 'Tickets'), { push: 'ticket-wallet' }));
        return R.cta(R.btn(T('开始游玩', 'Start'), { sheet: 'prep' }, { icon: 'play' }), glassBtn('ticket', T('票夹', 'Tickets'), { push: 'ticket-wallet' }));
      }
      if (st === 'sold-out') return R.cta(R.btn(T('加场时提醒我', 'Notify me'), { toast: T('加场时会通知你', 'We’ll tell you when seats open') }, { icon: 'bell' }), fav({ toggle: T('已收藏', 'Saved') }));
      if (st === 'ended') return R.cta(R.btn(T('看看其他主题', 'See other topics'), { tab: 'home' }), '');
      if (st === 'signed-out') return R.cta(R.btn(buyLabel, { push: 'login' }), fav({ push: 'login' }));
      if (st === 'offline') return R.cta(R.btn(buyLabel, { toast: T('网络未连接，请稍后再试', 'You’re offline. Try again later.') }), fav({ toggle: T('已收藏', 'Saved') }));
      return R.cta(R.btn(buyLabel, Tp.price ? { sheet: 'buy' } : { sheet: 'session' }), `<button class="r2-btn glass" aria-label="${esc(T('收藏', 'Save'))}" data-toggle="${esc(T('已收藏', 'Saved'))}" data-ttact="tp-fav" data-id="${Tp.id}">${I('heart', 20)}</button>`);
    };
    const mapSvg = (done) => {
      const pts = [[34, 150], [96, 112], [156, 128], [220, 70], [286, 98], [340, 42]];
      return `<svg viewBox="0 0 370 188" preserveAspectRatio="none" aria-hidden="true"><g stroke="currentColor" stroke-opacity=".08" stroke-width="1">${Array.from({ length: 9 }, (_, i) => `<line x1="${i * 46}" y1="0" x2="${i * 46 - 30}" y2="188"/>`).join('')}${Array.from({ length: 5 }, (_, i) => `<line x1="0" y1="${i * 45 + 10}" x2="370" y2="${i * 45 + 25}"/>`).join('')}</g><polyline points="${pts.map((p) => p.join(',')).join(' ')}" fill="none" stroke="var(--r2-accent)" stroke-width="3.5" stroke-dasharray="2 7" stroke-linecap="round" stroke-linejoin="round"/>${pts.map((p, i) => `<rect x="${p[0] - 11}" y="${p[1] - 11}" width="22" height="22" rx="3" transform="rotate(${[-5, 3, -2, 6, -4, 2][i]} ${p[0]} ${p[1]})" fill="${i < done ? 'var(--r2-seal)' : 'var(--r2-card)'}" stroke="${i < done ? 'none' : 'var(--r2-ink3)'}" stroke-width="1.2"/><text x="${p[0]}" y="${p[1] + 5}" text-anchor="middle" font-size="13" font-weight="900" fill="${i < done ? 'var(--r2-on-seal)' : 'var(--r2-ink2)'}" style="font-family:var(--r2-serif)">${STOP_SEAL[STOPS[i].id] || STOPS[i].name[0]}</text>`).join('')}</svg>`;
    };
    const reviewHtml = (r) => `<div class="r2a-rv"><div class="r2a-rv-h">${esc(r.who)}${r.verified ? R.dot(C.ok, T('已实走', 'Played')) : ''}${stars(r.rating, 11)}<time>${esc(r.when)}</time></div>${r.spoiler ? `<button class="r2a-spoil" data-r2a-spoil aria-label="${esc(T('含剧透，轻点查看', 'Spoiler, tap to show'))}"><p>${esc(r.text)}</p><span>${T('含剧透 · 轻点查看', 'Spoiler · tap to show')}</span></button>` : `<p>${esc(r.text)}</p>`}</div>`;
    tdDef.sheets = Object.assign({}, tdDef.sheets, {
      'r2a-reviews': () => ({ tall: true, title: T('评价', 'Reviews'), sub: T(`${TD.reviews.length + TD.moreReviews.length + 17} 条 · 4.8 分`, `${TD.reviews.length + TD.moreReviews.length + 17} reviews · 4.8`), html: `<div class="r2-list" style="margin:0 16px">${TD.reviews.concat(TD.moreReviews).map(reviewHtml).join('')}</div><div class="r2a-pad"></div>` }),
    });
    tdDef.render = function (ctx) {
      r0.call(this, ctx); // keeps topic.js live state (prep ticks, review renderer) in step with the state
      const mode = PREP_ST.indexOf(ctx.state) >= 0 ? ctx.state : null;
      const st = mode ? 'applied' : ctx.state;
      if (st === 'loading') return R.skeleton('detail');
      if (st === 'error') return R.error({ title: T('主题没能打开', 'Couldn’t open this topic') });
      if (st === 'missing-param') return R.empty({ icon: 'link', title: T('链接已失效', 'This link no longer works'), sub: T('换个主题看看', 'Try another topic'), action: [T('去首页', 'Go to Home'), { tab: 'home' }] });
      const Tp = D.findTopic(ctx.params && ctx.params.id);
      const applied = st === 'applied';
      const out = st === 'signed-out';
      const blocked = st === 'sold-out' || st === 'ended';
      const done = applied ? 2 : 0;
      const pub = `<button class="r2a-by"${at({ push: 'friend-profile', params: { name: Tp.author || TD.publisher.name } })}><img src="${TD.publisher.avatar}" alt="">${esc(Tp.author || TD.publisher.name)}</button><span class="r2a-rate">${stars(Tp.rating, 13)}<span style="color:var(--r2-ink2)">${Tp.rating.toFixed(1)}</span></span>`;
      const hero = R.hero({ img: Tp.cover, seal: TOPIC_SEAL[Tp.id] || Tp.title[0], kicker: esc(`${Tp.city} · ${Tp.type}`), title: Tp.title, sub: esc(Tp.sub), meta: pub }).replace('r2-hero-seal', 'r2-hero-seal stamp-in');
      let status = '';
      if (applied) status = `<div class="r2a-status">${R.dot(C.ok, T('已购 · 90 天内可玩', 'Bought · playable for 90 days'))}<button${at({ push: 'ticket-wallet' })}>${T('票夹', 'Tickets')}</button></div>`;
      else if (st === 'sold-out') status = `<div class="r2a-status">${R.dot(C.warn, T('本期已售罄', 'Sold out'))}</div>`;
      else if (st === 'ended') status = `<div class="r2a-status">${R.dot(C.idle, T('已截止', 'Closed'))}</div>`;
      else if (out) status = `<div class="r2a-status">${R.dot(C.idle, T('未登录', 'Signed out'))}<button${at({ push: 'login' })}>${T('登录', 'Sign in')}</button></div>`;
      const offline = st === 'offline' ? `<div class="r2a-offline">${I('wifioff', 18)}${T('网络未连接', 'You’re offline')}</div>` : '';
      const stats = `<div class="r2a-stats">${R.stats([{ v: String(Tp.nodes), unit: T('站', ''), l: T('站点', 'Stops') }, { v: '3.2', unit: T('公里', 'km'), l: T('全程', 'Distance') }, { v: Tp.hours + '+', unit: T('小时', 'h'), l: T('时长', 'Time') }])}</div>`;
      const seals = `${R.sec(T('沿途印章', 'Stamps on the route'), `<span style="color:var(--r2-ink2)">${done}/${STOPS.length}</span>`)}<div class="r2a-stops" style="--n:${STOPS.length}">${STOPS.map((n, i) => `<button data-r2a-tab="2" aria-label="${esc(n.name)}">${R.seal(STOP_SEAL[n.id] || n.name[0], { z: 40, off: i >= done, rot: [-5, 3, -2, 6, -4, 2][i % 6], cls: i < done ? 'stamp-in' : '' })}<small>${esc(n.name)}</small></button>`).join('')}</div>`;
      const mine = [];
      if (applied) mine.push(prepRow(mode));
      if (out) mine.push(R.row({ icon: 'clock', title: T('开局前准备', 'Pre-round prep'), sub: T('登录并购买后查看', 'Sign in and buy to see it'), on: { push: 'login' } }));
      if (['normal', 'route', 'applied'].indexOf(st) >= 0) {
        mine.push(R.row({ icon: 'ticket', title: T('我的门票', 'My tickets'), sub: applied ? T('1 张可用', '1 ready to use') : T('还没有门票', 'No tickets yet'), on: { push: 'topic-tickets', params: ctx.params || {} } }));
        mine.push(R.row({ icon: 'route', title: T('游玩记录', 'Play history'), sub: T('2 次 · 最近通关', '2 runs · last one finished'), on: { ttopt: 'history' } }));
      }
      const mineHtml = mine.length ? `<div style="margin-top:28px">${R.list(mine)}</div>` : '';
      /* detail pane */
      const sessions = applied ? '' : R.sec(T('场次', 'Sessions'), `<span style="color:var(--r2-ink2)">${T(`本期 ${blocked ? 0 : 40} 张`, `${blocked ? 0 : 40} left`)}</span>`) + R.list(TD.sessions.map((s) => {
        const left = blocked ? 0 : s.remaining;
        return { icon: 'calendar', title: esc(s.name), sub: esc(`${s.time} · ${s.meet}`), value: `<span style="display:flex;flex-direction:column;align-items:flex-end;gap:2px"><b>${yuan(s.price)}</b>${R.dot(left ? C.ok : C.bad, left ? T(`余 ${left} 席`, `${left} left`) : st === 'ended' ? T('已截止', 'Closed') : T('已售罄', 'Sold out'))}</span>`, on: blocked ? { toast: st === 'ended' ? T('主题已截止', 'This topic has closed') : T('该场次已售罄', 'This session is sold out') } : out ? { push: 'login' } : { sheet: 'session' } };
      }));
      const need = TD.teams.rows.reduce((a, r) => a + r.missing, 0);
      const faces = ['assets/avatar.jpg', tt.cover('game-gather'), tt.cover('game-team-energy')];
      const teams = R.sec(T('组队', 'Teams'), need ? `<span style="color:var(--r2-gold)">${T(`还差 ${need} 人`, `${need} spots open`)}</span>` : '') + R.list(TD.teams.rows.map((r) => ({
        title: esc(T(r.title, r.en)), sub: esc(T(r.sub, r.subEn)),
        value: `<span style="display:flex;flex-direction:column;align-items:flex-end">${c7.avatars(faces.slice(0, Math.min(3, 4 - r.missing)), { size: 26, max: 3, empty: r.missing, rim: 'var(--r2-card)' })}<span class="r2a-need">${r.missing ? T(`还差 ${r.missing} 人`, `${r.missing} more`) : T('已满', 'Full')}</span></span>`,
        on: applied ? { push: 'team-detail', params: { id: r.id } } : { toast: T('购买后可在地图上组队', 'Buy a ticket to team up on the map') }, chev: applied,
      })).concat(applied ? [{ icon: 'people', title: T('本场全部队伍', 'All teams in this session'), on: { push: 'my-teams', params: { tab: 'recruit', scope: Tp.title + ' · 12月13日 14:00 场' }, pstate: 'open' } }] : []));
      const partners = R.sec(T('合作伙伴', 'Partners')) + R.list([{ img: TD.lineup[0].avatar, title: esc(TD.lineup[0].name), sub: T('俱乐部 · 带队', 'Club · leads walks'), on: { push: 'club-detail', params: { id: TD.lineup[0].id } } }].concat(TD.merchants.map((m) => ({ img: m.img, title: esc(m.name), sub: esc(m.perk), on: { push: 'poi-detail', params: { id: m.id, name: m.name } } }))));
      const total = TD.reviews.length + TD.moreReviews.length + 17;
      const reviews = R.sec(T('评价', 'Reviews'), `<button data-sheet="r2a-reviews">${T(`全部 ${total} 条`, `All ${total}`)}</button>`)
        + `<div class="r2a-rv-top"><b>${Tp.rating.toFixed(1)}</b><span>${stars(Tp.rating, 14)}${T(`${total} 条评价`, `${total} reviews`)}</span>${R.btn(T('写评价', 'Write'), out ? { push: 'login' } : { sheet: 'vote' }, { kind: 'tinted' })}</div>`
        + `<div class="r2-list">${TD.reviews.slice(0, 2).map(reviewHtml).join('')}</div>`;
      const notes = R.note(TD.departNotes.join('\n'), T('购买须知', 'Before you buy'));
      const detail = `${sessions}${teams}${partners}${reviews}${notes}`;
      /* story pane */
      const chapters = D.chapters.map((c, i) => {
        const locked = !applied && i === 2;
        const mins = c.nodes.reduce((a, n) => a + n.mins, 0);
        const head = `<span class="r2-lead"><img class="r2-lead img" src="${TD.chapterImgs[i]}" alt=""></span><span class="r2-rt"><b>${esc(c.title)}</b><span>${T(`${c.nodes.length} 站 · 约 ${mins} 分钟`, `${c.nodes.length} stops · ~${mins} min`)}</span></span>`;
        if (locked) return `<button type="button" class="r2-row tap r2a-ch" aria-label="${esc(c.title)} ${T('未解锁', 'locked')}"${at({ sheet: out ? 'login-hint' : blocked ? 'r2a-reviews' : 'buy' })}>${head}<span class="r2-chev">${I('lock', 15)}</span></button>`;
        return `<details class="r2a-ch"${i === 0 ? ' open' : ''}><summary class="r2-row tap">${head}<span class="r2-chev">${I('chev', 14)}</span></summary><p>${esc(c.story)}</p></details>`;
      }).join('');
      const cast = `<div class="r2a-cast">${TD.cast.map((c) => `<button data-tt-char='${esc(JSON.stringify({ id: c.id, name: c.name, identity: c.identity, face: c.face }))}' aria-label="${esc(c.name)}"><img src="${c.face}" alt=""><b>${esc(c.name)}</b><span>${esc(c.identity)}</span></button>`).join('')}</div>`;
      const story = `<div style="height:26px"></div><p class="r2a-story">${esc(TD.story)}</p>${R.sec(T('章节', 'Chapters'), `<span style="color:var(--r2-ink2)">${D.chapters.length}</span>`)}<div class="r2-list">${chapters}</div>${R.sec(T('人物', 'Characters'))}${cast}`;
      /* route pane */
      const tl = D.chapters.map((c) => `<div class="r2a-chh">${esc(c.title)}</div><div class="r2a-tl">${c7.timeline(c.nodes.map((n) => { const i = STOPS.findIndex((s) => s.id === n.id); return { st: i < done ? 'done' : applied && i === done ? 'run' : 'todo', t: esc(n.name), sub: esc(`${n.addr} · ${n.game} · ${n.mins} ${T('分钟', 'min')}`) + (TD.gifts[n.id] ? ` · <span style="color:var(--r2-gold)">${esc(T('到店礼 ', 'Gift: ') + TD.gifts[n.id])}</span>` : ''), meta: TD.walks[n.id] ? esc(TD.walks[n.id].replace('直线约 ', '')) : '', on: { push: 'poi-detail', params: { id: n.id, name: n.name } } }; }))}</div>`).join('');
      const route = `<div style="height:26px"></div><button class="r2a-map" aria-label="${esc(T('打开路线地图', 'Open route map'))}"${at({ push: 'roam-map', params: { topic: Tp.id } })}>${mapSvg(done)}<span>${I('map', 15)}${T('地图', 'Map')}</span></button>${tl}`;
      const tab = st === 'route' ? 2 : 0;
      const seg = `<div class="r2a-segw" id="tp-tabs">${ui.seg([T('详情', 'Details'), T('剧情', 'Story'), T('路线', 'Route')], tab, 'tptab')}</div>`;
      return `${hero}${status}${offline}${stats}<div class="topic-template-tpd-stat"></div>${seals}${mineHtml}${seg}
        ${ui.pane('tptab', 0, `<div class="r2a-pane">${detail}</div>`, tab)}${ui.pane('tptab', 1, `<div class="r2a-pane">${story}</div>`, tab)}${ui.pane('tptab', 2, `<div class="r2a-pane" id="tp-route">${route}</div>`, tab)}
        ${cta(st, Tp, mode)}`;
    };
    wrapBind('topic-detail', (root, ctx) => {
      root._tpParams = ctx.params;
      root.addEventListener('click', (e) => {
        const sp = e.target.closest('[data-r2a-spoil]'); if (sp) { sp.classList.add('open'); return; }
        const tb = e.target.closest('[data-r2a-tab]');
        if (tb) { const b = root.querySelector(`[data-pane="tptab"] button[data-p="${tb.dataset.r2aTab}"]`); if (b) { b.click(); const seg = root.querySelector('#tp-tabs'); if (seg) root.scrollTo({ top: seg.offsetTop - 110, behavior: 'smooth' }); } }
      });
      if (ctx.state === 'route') requestAnimationFrame(() => { const seg = root.querySelector('#tp-tabs'); if (seg) root.scrollTop = seg.offsetTop - 110; });
    });
  }

  /* ======================================================================
     topic-tickets · S — 主题票 (captured topic-tickets shots): stamp ticket per topic, one expands
     ====================================================================== */
  const TTK = [
    { name: '末日寒冬', place: '上海 · 星尘', cover: 'assets/gameplay/cover-9915101.jpg', desc: '2043 极寒应急电台：零下 28°C 静安热网红警，05:40 维护窗口倒计时', stats: [['120', '分钟', 'min'], ['1.53', '公里', 'km'], ['12', '章', 'ch'], ['星尘', '外观', 'look']] },
    { name: '一猫三主', place: '上海 · 星尘', cover: 'assets/gameplay/cover-9914601.jpg', desc: '借一只在三条街干饭的胖猫，慢逛徐汇梧桐区的红砖洋房与老弄堂', stats: [['85', '分钟', 'min'], ['1.38', '公里', 'km'], ['6', '章', 'ch'], ['星尘', '外观', 'look']] },
    { name: '冒牌货', place: '上海 · 星尘', cover: 'assets/gameplay/cover-9914501.jpg' },
    { name: '陌生同学', place: '上海 · 星尘', cover: 'assets/gameplay/cover-9914401.jpg' },
    { name: '旧物罢工', place: '上海 · 城市', cover: 'assets/gameplay/cover-9914301.jpg' },
  ];
  const tkDef = def('topic-tickets');
  if (tkDef) {
    tkDef.large = true;
    tkDef.nav = navT('主题票', 'Topic tickets');
    tkDef.render = function (ctx) {
      const open = ctx.state === 'open' ? 1 : 0;
      return `<p class="r2a-lead">${T(`${TTK.length} 张 · 上海`, `${TTK.length} tickets · Shanghai`)}</p><div style="height:18px"></div>${TTK.map((t, i) => {
        const on = i === open && !!t.stats;
        const body = t.stats ? `<div class="ttk-body r2a-tk-b"${on ? '' : ' hidden'}><p>${esc(t.desc)}</p>${R.stats(t.stats.map((s) => ({ v: s[0], l: T(s[1], s[2]), raw: true })), { cols: 4 })}${R.btn(T('选择这张', 'Choose'), { 'ttk-pick': String(i) })}</div>` : '';
        return `<article class="r2a-tk${on ? ' open' : ''}" data-ttk="${i}"><button type="button" data-ttk-toggle="${i}" aria-expanded="${on}" aria-label="${esc(t.name)}">${R.stamp(t.cover, { alt: t.name })}<span class="r2a-tk-h"><b>${esc(t.name)}</b><span>${esc(t.place)}</span>${t.stats ? `<span class="r2-chev">${I('chev', 14)}</span>` : ''}</span></button>${body}</article>`;
      }).join('')}<div class="r2a-pad"></div>`;
    };
  }

  /* ======================================================================
     topic-pricing · S (merchant, light) — 确认终价. Live numbers stay driven by topic.js (data-pr / data-ttin / data-ttact)
     ====================================================================== */
  const prDef = def('topic-pricing');
  if (prDef) {
    const r0 = prDef.render;
    prDef.nav = navT('确认终价', 'Set the final price');
    prDef.render = function (ctx) {
      const st = ctx.state;
      if (st === 'loading') return R.skeleton('cards');
      if (st === 'error') return R.error({ title: T('定价没能加载', 'Couldn’t load pricing') });
      if (st === 'missing-param') return R.empty({ icon: 'link', title: T('缺少主题', 'No topic in this link'), action: [T('去我的项目', 'Go to My projects'), { push: 'my-projects' }] });
      const o = parse(r0.call(this, ctx));
      const q = (s) => o.querySelector(s);
      const val = (s) => { const e = q(s); return e ? e.getAttribute('value') || '' : ''; };
      const t = (s) => txt(o, s);
      const segSel = q('.topic-template-pr-seg .seg button.sel');
      const mode = segSel ? +segSel.dataset.p : 0;
      const saved = st === 'saved'; const busy = st === 'submitting';
      const dis = saved || busy ? ' disabled' : '';
      const range = q('[data-pr="range"]');
      const terr = q('[data-pr="terr"]'); const perr = q('[data-pr="perr"]');
      const terrOn = terr && !terr.hasAttribute('hidden');
      const perrOn = perr && !perr.hasAttribute('hidden');
      const cost = mode === 0 && !saved ? `${R.sec(T('带队成本', 'Guide cost'))}<div class="r2a-form"><label class="r2a-fr"><span>${T('本团带队总成本', 'Total guide cost')}</span><input type="number" inputmode="decimal" data-ttin="pr-cost" value="${esc(val('[data-ttin="pr-cost"]'))}" placeholder="0"${dis}></label><label class="r2a-fr${terrOn ? ' err' : ''}"><span>${T('成团人数', 'Group size')}<i class="r2a-req">*</i></span><input type="number" data-ttin="pr-team" value="${esc(val('[data-ttin="pr-team"]'))}" placeholder="0"${dis}></label></div><div class="r2a-foot err"><span data-pr="terr"${terrOn ? '' : ' hidden'}>${esc(terr ? terr.textContent : '')}</span></div><div class="r2a-mrow">${R.btn(T('重新计算最低价', 'Recalculate floor'), { ttact: 'pr-recalc' }, { kind: 'tinted', disabled: saved || busy })}</div>` : '';
      const pend = [...o.querySelectorAll('.topic-template-pr-pend')].map((p) => { const sp = p.querySelectorAll('span'); return { icon: 'clock', tint: 'var(--r2-gold)', title: esc(sp[0] ? sp[0].textContent : ''), sub: esc(sp[1] ? sp[1].textContent : ''), value: `<b>${esc(txt(p, 'b'))}</b>` }; });
      const lineup = [...o.querySelectorAll('.topic-template-pr-lu')].map((l, i) => ({ icon: i === 0 ? 'people' : 'store', title: esc(txt(l, 'b')), sub: esc(txt(l, '.tx span')), on: { push: 'topic-pricing-partner', params: { idx: i } } }));
      const finalBlock = `<div class="r2a-big" style="margin-top:28px"><span>${T('你的终价', 'Your final price')}</span><b data-pr="final">${esc(t('[data-pr="final"]'))}</b></div>
        <div class="r2a-status" style="margin-top:10px"><span>${T('最低价', 'Floor')} <b data-pr="floor" style="color:var(--r2-ink);font-weight:600">${esc(t('[data-pr="floor"]'))}</b></span><span data-pr="perr" style="margin-left:auto;color:var(--r2-red)"${perrOn ? '' : ' hidden'}>${esc(perr ? perr.textContent : '')}</span></div>
        <div class="r2a-price" style="margin-top:18px"><input type="range" data-ttin="pr-range" data-pr="range" min="${range ? range.getAttribute('min') : 0}" max="${range ? range.getAttribute('max') : 100}" step="1" value="${range ? range.getAttribute('value') : 49}" aria-label="${esc(T('终价', 'Final price'))}"${dis}>${saved || busy ? '' : tt.stepper(+(range ? range.getAttribute('value') : 49), 0, 999, 'pr-price')}</div>
        <div class="r2a-status" style="margin-top:6px;font-size:13px;justify-content:space-between"><span data-pr="floorl">${esc(t('[data-pr="floorl"]'))}</span><span data-pr="max">${esc(t('[data-pr="max"]'))}</span></div>`;
      const kv = R.kv([[T('平台服务费', 'Platform fee'), `<span data-pr="fee">${esc(t('[data-pr="fee"]'))}</span>`], [T('预计到手', 'You receive'), `<span data-pr="take" style="color:var(--r2-ink);font-weight:600">${esc(t('[data-pr="take"]'))}</span>`], [T('同城参考 ¥45', 'Local avg ¥45'), `<span data-pr="delta">${esc(t('[data-pr="delta"]'))}</span>`]]);
      const status = saved ? `<div class="r2a-status" style="margin-top:22px">${R.dot(C.ok, T('终价已确认 · 等待开售审核', 'Price confirmed · awaiting sale review'))}</div>` : '';
      const cta = saved ? R.cta(R.btn(T('查看项目', 'View project'), { push: 'project-detail' }), R.btn(T('重新调整', 'Adjust'), { state: 'normal' }, { kind: 'glass' }))
        : R.cta(`<button class="r2-btn primary${busy ? ' busy' : ''}" data-ttact="pr-confirm"${busy ? ' disabled' : ''}>${busy ? T('提交中…', 'Submitting…') : T('确认终价并提交审核', 'Confirm and submit')}</button>`);
      return `<div class="topic-template-pr-seg" style="margin:6px 0 0">${ui.seg([T('有人带', 'Guided'), T('无人带', 'Self-guided')], mode)}</div>${status}${finalBlock}<div style="height:22px"></div>${kv}${cost}${pend.length ? R.sec(T('结算待处理', 'Settlement pending')) + R.list(pend) : ''}${R.sec(T('合作阵容', 'Partners'))}${R.list(lineup)}${cta}`;
    };
  }

  /* ======================================================================
     topic-pricing-partner · S (merchant, light) — 合作方条款 + 分账预览
     ====================================================================== */
  const PARTNER = [
    { name: '外滩夜行俱乐部', toType: 'club', shareMode: 1, shareRate: 20, desc: '专注城市夜行与老建筑导览的俱乐部，每周两场带队活动。', items: [['主理人', '阿柚'], ['所在城市', '上海'], ['俱乐部类型', '城市探索'], ['成员数', '26 人'], ['等级', 'Lv.3 活跃俱乐部']] },
    { name: '老码头咖啡', toType: 'merchant', shareMode: 2, fixedFee: 15, desc: '外滩边上的烘焙工坊，可承接 20 人以内的小团。', items: [['品类', '咖啡 · 烘焙'], ['可容纳', '20 人'], ['可承接时段', '每天 10:00–18:00'], ['收费方式', '收费承接'], ['门店地址', '中山东二路 1 号', 1]] },
    { name: '思南书局', toType: 'merchant', shareMode: 0, items: [['品类', '书店 · 文创'], ['可容纳', '12 人'], ['收费方式', '免费承接'], ['合作诉求', '希望带来更多年轻读者'], ['门店地址', '复兴中路 505 号', 1]] },
  ];
  const ppDef = def('topic-pricing-partner');
  if (ppDef) {
    const r0 = ppDef.render;
    const pOf = (params) => PARTNER[Math.max(0, Math.min(PARTNER.length - 1, Number(params && params.idx) || 0))];
    ppDef.nav = (ctx) => ({ title: pOf(ctx.params).toType === 'club' ? T('合作俱乐部', 'Partner club') : T('承接商家', 'Partner merchant') });
    ppDef.sheets = Object.assign({}, ppDef.sheets, { profile: (ctx) => { const pt = pOf(ctx.params); return { tall: true, title: pt.name, html: `${pt.desc ? `<p class="r2a-lead" style="margin:0 20px 16px">${esc(pt.desc)}</p>` : ''}${R.kv(pt.items.map((it) => [it[0], esc(it[1])]))}<div class="r2a-pad"></div>` }; } });
    ppDef.render = function (ctx) {
      const st = ctx.state;
      if (st === 'loading') return R.skeleton('list');
      if (st === 'error') return R.error({ title: T('合作条款没能加载', 'Couldn’t load the terms') });
      if (st === 'missing-param') return R.empty({ icon: 'link', title: T('合作链接已失效', 'This partner link no longer works'), action: [T('回到定价', 'Back to pricing'), { push: 'topic-pricing' }] });
      const o = parse(r0.call(this, ctx));
      const m = o.textContent.match(/按终价 ¥(\d+(?:\.\d+)?)/);
      const price = m ? Number(m[1]) : 49;
      const pt = pOf(ctx.params);
      const fee = Math.round(price * 0.1 * 100) / 100;
      const cut = pt.shareMode === 1 ? Math.round((price - fee) * pt.shareRate) / 100 : pt.shareMode === 2 ? pt.fixedFee : 0;
      const host = Math.max(0, price - fee - cut);
      const parts = [[T('平台服务费', 'Platform fee'), fee, 'var(--r2-ink3)'], [pt.name, cut, 'var(--r2-gold)'], [T('主办方', 'Host'), host, 'var(--r2-jade)']].filter((x) => x[1] > 0);
      const mode = pt.shareMode === 1 ? T('分成型', 'Revenue share') : pt.shareMode === 2 ? T('固定型', 'Fixed fee') : T('引流型', 'Traffic only');
      const head = R.list([{ icon: pt.toType === 'club' ? 'people' : 'store', title: esc(pt.name), sub: esc(pt.desc || pt.items[0][1]), on: pt.toType === 'club' ? { push: 'club-detail', params: { id: 'c1' } } : { sheet: 'profile' } }]);
      const terms = R.kv([[T('结算方式', 'Settlement'), mode], pt.shareMode === 1 ? [T('分成比例', 'Share'), pt.shareRate + '%'] : null, pt.shareMode === 2 ? [T('固定合作费', 'Fixed fee'), yuan(pt.fixedFee) + T('/人', '/person')] : null, [T('锁定', 'Locked'), T('开售即锁定', 'When sales open')]]);
      const profile = R.kv(pt.items.map((it) => [it[0], esc(it[1]), it[2] ? { push: 'poi-detail', params: { name: pt.name } } : null]));
      return `<div style="height:6px"></div>${head}${R.sec(T('合作条款', 'Terms'))}${terms}${R.sec(T('每卖出 1 份', 'Per ticket sold'), `<span style="color:var(--r2-ink2)">${T('终价', 'Price')} ${yuan(price)}</span>`)}
        <div class="r2a-split">${parts.map((x) => `<i style="flex:${x[1]};background:${x[2]}"></i>`).join('')}</div>
        <div class="r2a-legend">${R.kv(parts.map((x) => [x[0], `${yuan(x[1])} · ${Math.round((x[1] / price) * 100)}%`]))}</div>
        ${R.sec(T('档案', 'Profile'))}${profile}<div class="r2a-pad"></div>`;
    };
  }

  /* ======================================================================
     topic-merchant-info · H (merchant, light) — 承接邀请 / 承接中 / 已拒绝 / 未通过
     ====================================================================== */
  const miDef = def('topic-merchant-info');
  if (miDef) {
    const MI = {
      normal: [C.warn, '待接受邀请', 'Invitation waiting'],
      done: [C.ok, '承接中', 'Hosting'],
      closed: [C.idle, '已拒绝邀请', 'Invitation declined'],
      rejected: [C.bad, '未通过', 'Not approved'],
    };
    miDef.render = function (ctx) {
      const st = ctx.state;
      if (st === 'loading') return R.skeleton('detail');
      if (st === 'error') return R.error();
      if (st === 'missing-param') return R.empty({ icon: 'link', title: T('链接已失效', 'This link no longer works'), action: [T('去我的项目', 'Go to My projects'), { push: 'my-projects' }] });
      if (st === 'signed-out') return R.signedOut();
      if (st === 'no-permission') return noPerm(T('这条邀请只对受邀商家开放', 'Only the invited merchant can open this'));
      const Tp = D.topics[0]; const c2 = D.chapters[1]; const s = MI[st] || MI.normal;
      const pending = st === 'normal'; const done = st === 'done';
      const hero = R.hero({ img: TD.chapterImgs[1], seal: '钟', kicker: esc(T('邀请你承接 · ', 'You’re invited to host · ') + c2.title), title: Tp.title, meta: `${R.dot(s[0], T(s[1], s[2]))}<span style="color:var(--r2-ink2)">${T('12月13日 – 12月31日', 'Dec 13 – Dec 31')}</span>` });
      const reason = st === 'rejected' ? `<div style="margin-top:22px">${R.list([{ icon: 'warn', tint: 'var(--r2-red)', title: T('门店照片与承接说明不一致', 'Shop photos don’t match the description'), sub: T('补充现场照片后重新提交', 'Add on-site photos and resubmit') }])}</div>` : '';
      const acts = [['bubble', T('联系主办', 'Message host'), { push: 'im-chat', params: { with: '城瘾官方' } }], ['doc', T('玩法规则', 'Rules'), { sheet: 'rules' }], [done ? 'camera' : 'qr', done ? T('扫码核销', 'Scan') : T('打卡码', 'Code'), done ? { toast: T('已打开扫码核销', 'Scanner opened') } : { sheet: 'qr' }], ['ellipsis', T('更多', 'More'), { asheet: { items: [{ t: T('承接进度', 'Progress'), sheet: 'progress' }, { t: T('分润明细', 'Earnings'), push: 'income-detail' }, { t: T('全部收益', 'All earnings'), push: 'earnings' }, { t: T('退出承接', 'Stop hosting'), destructive: true, dialog: { title: T('联系客服申请退出？', 'Ask support to stop hosting?'), msg: T('场次开始前 3 天可申请退出。', 'You can stop up to 3 days before a session.'), ok: T('联系客服', 'Contact support'), then: { push: 'im-chat' } } }] } }]];
      const actRow = `<div class="r2a-acts" style="--n:4">${acts.map((a) => `<button${at(a[2])} aria-label="${esc(a[1])}"><span>${I(a[0], 22)}</span>${esc(a[1])}</button>`).join('')}</div>`;
      const supply = R.kv([[T('章节', 'Chapter'), esc(c2.title)], [T('结算', 'Payout'), T('¥8 / 核销人次', '¥8 per check-in')], done ? [T('本期剩余', 'Left this run'), T('32 人次', '32 check-ins')] : null, [T('票款', 'Ticket money'), T('主办方收取', 'Collected by host')]]);
      const manage = done ? `<div style="height:14px"></div>${R.list([{ icon: 'pencil', title: T('填写实际供给', 'Update supply'), on: { push: 'topic-merchant-apply', params: { edit: 1 } } }, { icon: 'pause', title: T('暂停新售', 'Pause new sales'), on: { toggle: T('已暂停新售', 'New sales paused') } }, { icon: 'door', tint: 'var(--r2-red)', title: T('退出供给', 'Stop supplying'), on: { dialog: { title: T('退出供给？', 'Stop supplying?'), msg: T('退出后玩家将不能在本站核销权益。', 'Players won’t be able to redeem here.'), ok: T('退出供给', 'Stop'), danger: true, then: { toast: T('已提交退出申请', 'Request sent') } } } }])}` : '';
      const counts = R.stats([{ v: done ? '6' : '0', l: T('待我核销', 'To check in') }, { v: done ? '14' : '0', l: T('我已核销', 'Checked in') }, { v: done ? '42' : '0', l: T('本场人数', 'Players') }], { cols: 3 });
      const nodes = []; D.chapters.forEach((c) => c.nodes.forEach((n) => nodes.push({ n, g: D.games.find((g) => g.title === n.game) || D.games[0] })));
      const detail = `<div style="height:18px"></div>${R.list(nodes.map((x) => ({ img: x.g.cover, title: esc(x.n.name), sub: esc(`${x.g.title} · ${x.n.mins} ${T('分钟', 'min')}`), on: { push: 'template-detail', params: { id: x.g.id } } })))}`;
      const guide = `<div style="height:18px"></div><div class="r2a-tl">${c7.timeline(STOPS.map((n, i) => ({ st: i < 2 && done ? 'done' : 'todo', t: esc(n.name), sub: esc(`${n.ch.split(' · ')[0]} · ${n.addr}`), on: { push: 'poi-detail', params: { id: n.id } } })), { numbers: true })}</div>`;
      const primary = pending ? R.cta(R.btn(T('接受邀请', 'Accept'), { dialog: { title: T('接受合作邀请？', 'Accept this invitation?'), msg: T('按 ¥8/核销人次结算，开售后条款锁定。', '¥8 per check-in; terms lock when sales open.'), ok: T('接受', 'Accept'), then: { state: 'done' } } }), R.btn(T('婉拒', 'Decline'), { dialog: { title: T('婉拒这条邀请？', 'Decline this invitation?'), ok: T('婉拒', 'Decline'), danger: true, then: { state: 'closed' } } }, { kind: 'glass' }).replace('class="r2-btn glass"', 'class="r2-btn glass" style="padding:0 22px"'))
        : st === 'closed' ? R.cta(R.btn(T('申请承接其他章节', 'Apply for another chapter'), { sheet: 'pick' }))
          : st === 'rejected' ? R.cta(R.btn(T('修改并重新提交', 'Edit and resubmit'), { push: 'topic-merchant-apply', params: { edit: 1 } }))
            : R.cta(R.btn(T('扫码核销', 'Scan to check in'), { toast: T('已打开扫码核销', 'Scanner opened') }, { icon: 'camera' }));
      return `${hero}${reason}${actRow}${R.sec(T('我的章节供给', 'My supply'), `<button data-sheet="progress">${T('进度', 'Progress')}</button>`)}${supply}${manage}
        ${R.sec(T('核销', 'Check-ins'), `<button data-push="income-detail">${T('台账', 'Ledger')}</button>`)}${counts}
        ${R.sec(T('承接章节', 'Your chapter'))}${R.list([{ img: TD.chapterImgs[1], title: esc(c2.title), sub: esc(`${c2.nodes[0].name} · ${c2.nodes[0].addr}`), on: { sheet: 'chapter' } }])}
        ${R.sec(T('主题内容', 'Topic'))}${ui.seg([T('站点', 'Stops'), T('任务向导', 'Guide')], 0, 'mitab')}${ui.pane('mitab', 0, detail)}${ui.pane('mitab', 1, guide)}${primary}`;
    };
  }

  /* ======================================================================
     topic-merchant-apply · S form (merchant, light) — 商家报名. Values come from topic.js live state (parsed from its render)
     ====================================================================== */
  const maDef = def('topic-merchant-apply');
  if (maDef) {
    const r0 = maDef.render;
    maDef.nav = (ctx) => ({ title: ctx.state === 'success' ? '' : ctx.state === 'review' ? '' : (ctx.params && ctx.params.edit ? T('修改报名', 'Edit application') : T('商家报名', 'Merchant application')) });
    maDef.render = function (ctx) {
      const st = ctx.state;
      if (st === 'loading') return R.skeleton('list');
      if (st === 'error') return R.error();
      if (st === 'signed-out') return R.signedOut();
      if (st === 'missing-param') return R.empty({ icon: 'link', title: T('链接已失效', 'This link no longer works'), action: [T('回到承接邀请', 'Back to invitation'), { push: 'topic-merchant-info' }] });
      if (st === 'not-merchant') return R.empty({ icon: 'store', title: T('商家账号才能报名', 'Merchant accounts only'), sub: T('成为城瘾商家后可承接章节', 'Become a merchant to host chapters'), action: [T('了解成为商家', 'Become a merchant'), { push: 'merchant-intro' }] });
      const Tp = D.topics[0]; const c2 = D.chapters[1]; const node = c2.nodes[0];
      if (st === 'success' || st === 'review') {
        const edit = st === 'review';
        return `<div class="r2a-succ">${R.seal('承', { z: 72, rot: -6, cls: 'stamp-in' })}<b>${edit ? T('修改已保存', 'Changes saved') : T('报名已提交', 'Application sent')}</b><span>${edit ? T('已重新提交审核', 'Sent for review again') : T('主理人确认后生效 · 约 1–3 天', 'Live after host approval · 1–3 days')}</span></div>
          <div style="height:22px"></div>${R.kv([[T('主题', 'Topic'), esc(Tp.title)], [T('章节', 'Chapter'), esc(c2.title)], [T('站点', 'Stop'), esc(node.name)]])}
          ${R.cta(R.btn(T('查看承接进度', 'View progress'), { push: 'topic-merchant-info' }))}`;
      }
      const o = parse(r0.call(this, ctx));
      const rows = [...o.querySelectorAll('.topic-template-ma-row')];
      const rowV = (r) => { const v = r && r.querySelector('.v'); return v ? { t: v.textContent.trim(), ph: v.classList.contains('ph') } : { t: '', ph: true }; };
      const rowE = (r) => txt(r, '.er');
      const [rAddr, rRule, rPic, rRange, rTime, rLimit] = rows;
      const busy = st === 'submitting';
      const dis = busy ? ' disabled' : '';
      const edit = ctx.params && ctx.params.edit;
      const addr = rowV(rAddr); const range = rowV(rRange); const time = rowV(rTime);
      const rule = rRule && rRule.querySelector('textarea') ? rRule.querySelector('textarea').textContent : '';
      const limit = rLimit && rLimit.querySelector('input') ? rLimit.querySelector('input').getAttribute('value') || '' : '';
      const pics = rPic && rPic.querySelector('[data-tp="pics"]') ? rPic.querySelector('[data-tp="pics"]').innerHTML : '';
      const err = (r) => (rowE(r) ? `<div class="r2a-foot err">${esc(rowE(r))}</div>` : '');
      const req = '<i class="r2a-req">*</i>';
      return `${R.list([{ img: TD.chapterImgs[1], title: esc(node.name), sub: esc(`${Tp.title} · ${c2.title}`) }, { img: tt.cover('topic-fe-tea'), title: T('大世界茶室', 'Great World Tea House'), sub: T('西藏南路 1 号 2 楼 · 10:00–22:00', '2F, 1 Xizang Rd S · 10:00–22:00'), on: { push: 'poi-detail', params: { name: '大世界茶室' } } }])}
        <div class="r2a-grp">${T('承接内容', 'What you offer')}</div>
        <div class="r2a-form"><div class="r2a-fr tap${rowE(rAddr) ? ' err' : ''}" role="button" data-sheet="poi"><span>${T('承接地点', 'Location')}${req}</span><span class="r2a-v${addr.ph ? ' ph' : ''}">${esc(addr.ph ? T('选择', 'Choose') : addr.t)}</span><span class="r2-chev">${I('chev', 14)}</span></div>
          <label class="r2a-fr col${rowE(rRule) ? ' err' : ''}"><span>${T('承接说明', 'Description')}${req}</span><textarea data-ttin="ma-rule" maxlength="500" placeholder="${esc(T('空间、安全条件、拍摄许可、物料', 'Space, safety, photo rules, materials'))}"${dis}>${esc(rule)}</textarea><span class="cnt" data-tp="cnt">${rule.length}/500</span></label>
          <div class="r2a-fr col${rowE(rPic) ? ' err' : ''}"><span>${T('现场照片', 'On-site photos')}${req}</span><div data-tp="pics">${pics}</div></div></div>
        ${err(rAddr)}${err(rRule)}${err(rPic)}
        <div class="r2a-grp">${T('可配合的时间', 'When you can host')}</div>
        <div class="r2a-form"><div class="r2a-fr tap${rowE(rRange) ? ' err' : ''}" role="button" data-sheet="cal"><span>${T('日期', 'Dates')}${req}</span><span class="r2a-v${range.ph ? ' ph' : ''}">${esc(range.ph ? T('选择', 'Choose') : range.t)}</span><span class="r2-chev">${I('chev', 14)}</span></div>
          <div class="r2a-fr tap" role="button" data-sheet="time"><span>${T('每日时段', 'Daily hours')}</span><span class="r2a-v${time.ph ? ' ph' : ''}">${esc(time.ph ? T('选填', 'Optional') : time.t)}</span><span class="r2-chev">${I('chev', 14)}</span></div>
          <label class="r2a-fr"><span>${T('限定人数', 'Max players')}</span><input type="number" data-ttin="ma-limit" value="${esc(limit)}" placeholder="${esc(T('不限', 'No limit'))}"${dis}></label></div>${err(rRange)}
        ${R.cta(`<button class="r2-btn primary${busy ? ' busy' : ''}" data-ttact="ma-submit"${dis}>${busy ? T('提交中…', 'Sending…') : edit ? T('保存修改', 'Save changes') : T('提交报名', 'Submit')}</button>`)}`;
    };
  }

  /* segmented control whose segments switch page states (system Picker .segmented) */
  const segState = (items, sel) => { let h = ui.seg(items.map((x) => x[0]), sel); items.forEach((x, i) => { h = h.replace(`data-p="${i}">`, `data-p="${i}" data-state="${x[1]}">`); }); return h; };
  const btnFrom = (el, label, kind) => { if (!el) return ''; const a = [...el.attributes].filter((x) => x.name.indexOf('data-') === 0).map((x) => ` ${x.name}='${esc(x.value)}'`).join(''); return `<button class="r2-btn ${kind || 'primary'}"${a}>${esc(label || el.textContent.trim())}</button>`; };

  /* ======================================================================
     template-detail · H — 玩法模板详情 (/pages/templatedetail/templatedetail). Data read from template.js's own render.
     ====================================================================== */
  const tdx = def('template-detail');
  if (tdx) {
    const r0 = tdx.render;
    let navRight = '';
    tdx.nav = (ctx) => (['loading', 'error', 'missing-param'].indexOf(ctx.state) >= 0 ? { title: '' } : { clear: true, title: '', right: navRight ? [navRight] : [] });
    tdx.render = function (ctx) {
      const st = ctx.state;
      navRight = '';
      if (st === 'loading') return R.skeleton('detail');
      if (st === 'error') return R.error({ title: T('玩法没能打开', 'Couldn’t open this game') });
      if (st === 'missing-param') return R.empty({ icon: 'link', title: T('链接已失效', 'This link no longer works'), action: [T('去模板货架', 'Browse templates'), { push: 'template-shelf' }] });
      const o = parse(r0.call(this, ctx));
      const side = o.querySelector('.topic-template-xb-nav .side.r'); navRight = side ? side.innerHTML.replace(/class="glass-btn"/g, 'class="glass-btn"') : '';
      const title = txt(o, '.topic-template-xb-title');
      const img = o.querySelector('.topic-template-xb-cover img'); const cover = img ? img.getAttribute('src') : '';
      const pub = txt(o, '.topic-template-xb-sub');
      const official = !!o.querySelector('.topic-template-xb-badge');
      const desc = txt(o, '[data-tt-desc]');
      const stats = [...o.querySelectorAll('.topic-template-xb-stats .topic-template-xb-stat')].map((s) => ({ v: txt(s, 'b').replace(' 分钟', ''), unit: /分钟/.test(txt(s, 'b')) ? T('分钟', 'min') : '', l: txt(s, 'span'), raw: true }));
      const rules = [...o.querySelectorAll('.topic-template-xb-step span')].map((s) => s.textContent);
      const kv = [...o.querySelectorAll('.topic-template-xb-kv>div')].map((d) => [txt(d, 'span'), esc(txt(d, 'b'))]);
      const chips = [...o.querySelectorAll('.topic-template-xb-chiprow:not(.in) .topic-template-xb-chip')].map((c) => c.textContent);
      const scenes = [...o.querySelectorAll('.topic-template-xb-type')].map((b) => ({ t: b.textContent.trim(), img: (b.querySelector('img') || { getAttribute: () => '' }).getAttribute('src') }));
      const mats = [...o.querySelectorAll('.topic-template-xb-chiprow.in .topic-template-xb-chip')].map((c) => c.textContent);
      const quote = txt(o, '.topic-template-xb-quote p');
      const rating = txt(o, '.topic-template-xb-rating b');
      const reviews = txt(o, '.topic-template-xb-rating .small');
      const fill = o.querySelector('.topic-template-xb-cta .tt-fill');
      const caps = [...o.querySelectorAll('.topic-template-xb-caprow')].map((r) => [txt(r, ':scope>span'), [...r.querySelectorAll('.topic-template-xb-chip')].map((c) => c.textContent.trim())]);
      const mine = !!o.querySelector('.topic-template-xb-own');
      const own = o.querySelector('.topic-template-xb-own');
      const ownBtn = own ? own.querySelector('.btn') : null;
      const out = st === 'signed-out';
      const status = st === 'off-shelf' ? R.dot(C.warn, T('已下架', 'Off the shelf')) : st === 'rejected' ? R.dot(C.bad, T('未通过 · 封面含第三方商标', 'Not approved · cover has a trademark')) : mine ? R.dot(C.ok, T('已上架 · 96 次浏览', 'Live · 96 views')) : out ? R.dot(C.idle, T('未登录', 'Signed out')) : '';
      const statusHtml = status ? `<div class="r2a-status">${status}${ownBtn && st !== 'normal' ? `<button${[...ownBtn.attributes].filter((x) => x.name.indexOf('data-') === 0).map((x) => ` ${x.name}='${esc(x.value)}'`).join('')}>${esc(ownBtn.textContent.trim())}</button>` : out ? `<button data-push="login">${T('登录', 'Sign in')}</button>` : ''}</div>` : '';
      const hero = R.hero({ img: cover, seal: title[0], kicker: esc(pub + (official ? T(' · 官方', ' · Official') : '')), title, meta: `${stars(+rating || 4.6, 13)}<span style="color:var(--r2-ink2)">${esc(rating)} · ${esc(reviews)}</span>` })
        .replace('<span class="r2-stamp big"', `<span role="button" data-ttact="viewer" data-img="${esc(cover)}" data-cap="${esc(title)}" data-sheet="viewer" aria-label="${esc(T('查看封面', 'View cover'))}" style="display:block"><span class="r2-stamp big"`).replace('</span><span class="r2-seal', '</span></span><span class="r2-seal');
      const details = `<div style="height:24px"></div><p class="r2a-story" style="font-size:16px">${esc(desc)}</p>
        ${R.sec(T('规则', 'How it works'))}<ol class="r2a-steps">${rules.map((r, i) => `<li><i>${'一二三四五六七八'[i] || i + 1}</i><span>${esc(r)}</span></li>`).join('')}</ol>
        ${R.sec(T('怎么验证', 'How it’s checked'))}${R.kv(kv)}
        ${R.sec(T('适用场景', 'Good for'))}<div class="r2a-tags">${scenes.map((s) => `<button${at({ push: 'template-shelf', params: { tag: s.t } })}><img src="${esc(s.img)}" alt="">${esc(s.t)}</button>`).join('')}</div>
        ${R.sec(T('所需物料', 'You’ll need'))}<div class="r2a-chips">${chips.concat(mats).map((c) => `<span>${esc(c)}</span>`).join('')}</div>
        ${R.sec(T('创作者说', 'From the creator'))}<div class="r2a-quote">${esc(quote)}<small>${esc(pub)}</small></div>
        ${R.note(T('「应用」会把这个玩法复制成你自己的玩法模板；玩家要在活动发布后才能玩到。', '“Use” copies this game into your own templates; players can play it once an event is published.'), T('关于玩法模板', 'About game templates'))}`;
      const capHtml = `<div style="height:24px"></div>${R.kv(caps.map((c) => [c[0], esc(c[1].filter((x) => x !== '节点预览').join(' · '))]))}<div style="height:14px"></div>${R.list([{ icon: 'eye', title: T('节点预览', 'Preview a stop'), sub: T('看玩家在这一站看到什么', 'See what players see here'), on: { sheet: 'preview' } }, { icon: 'star', title: T('评价', 'Reviews'), sub: esc(`${rating} · ${reviews}`), on: { sheet: 'reviews' } }])}`;
      const tab = ctx.params && ctx.params.tab === 'capabilities' ? 1 : 0;
      const primary = fill ? btnFrom(fill, mine ? T('继续编辑', 'Keep editing') : T('应用', 'Use')) : '';
      return `${hero}${statusHtml}<div style="margin-top:26px">${R.stats(stats, { cols: 3 })}</div><div class="r2a-segw">${ui.seg([T('详情', 'Details'), T('能力', 'Capabilities')], tab, 'tplx')}</div>${ui.pane('tplx', 0, details, tab)}${ui.pane('tplx', 1, capHtml, tab)}
        ${R.cta(primary, glassBtn('share', T('分享', 'Share'), { sheet: 'share' }))}`;
    };
  }

  /* ======================================================================
     topic-template-detail · H — 主题模板详情. Data read from template.js's render.
     ====================================================================== */
  const ttd = def('topic-template-detail');
  if (ttd) {
    const r0 = ttd.render;
    let navRight = '';
    ttd.nav = (ctx) => (['loading', 'error', 'missing-param'].indexOf(ctx.state) >= 0 ? { title: '' } : { clear: true, title: '', right: navRight ? [navRight] : [] });
    ttd.render = function (ctx) {
      const st = ctx.state; navRight = '';
      if (st === 'loading') return R.skeleton('detail');
      if (st === 'error') return R.error({ title: T('主题模板没能打开', 'Couldn’t open this template') });
      if (st === 'missing-param') return R.empty({ icon: 'link', title: T('链接已失效', 'This link no longer works'), action: [T('去模板货架', 'Browse templates'), { push: 'template-shelf' }] });
      const o = parse(r0.call(this, ctx));
      const side = o.querySelector('.topic-template-xb-nav .side.r'); navRight = side ? side.innerHTML : '';
      const title = txt(o, '.topic-template-xb-title');
      const img = o.querySelector('.topic-template-xb-cover img'); const cover = img ? img.getAttribute('src') : '';
      const author = txt(o, '.topic-template-xb-sub');
      const opening = txt(o, '[data-tt-open]').split('\n')[0];
      const chs = [...o.querySelectorAll('.topic-template-td-ch')].map((c) => [txt(c, 'b'), txt(c, 'div span')]);
      const sum = [...o.querySelectorAll('.topic-template-xb-stats.wrap .topic-template-xb-stat')].map((s) => [txt(s, 'span'), txt(s, 'b')]);
      const stops = [...o.querySelectorAll('.topic-template-td-stop')].map((s) => ({ name: txt(s, 'b'), game: txt(s, '.topic-template-td-pill'), doText: txt(s, 'p'), dur: txt(s, '.topic-template-td-dur'), params: (s.querySelector('.topic-template-td-pill') || { getAttribute: () => '{}' }).getAttribute('data-params') }));
      const cond = [...o.querySelectorAll('.topic-template-xb-kv>div')].map((d) => [txt(d, 'span'), esc(txt(d, 'b'))]).filter((r) => !/待补充|待核实|未提供/.test(r[1]));
      const fill = o.querySelector('.topic-template-xb-cta .tt-fill');
      const n = (k) => { const f = sum.find((x) => x[0] === k); return f ? f[1] : ''; };
      const hero = R.hero({ img: cover, seal: title[0], kicker: esc(`${n('模式')} · ${author}`), title, sub: esc(opening.split('。')[0]) }).replace('r2-hero-seal', 'r2-hero-seal stamp-in');
      const stats = R.stats([{ v: n('章节'), l: T('章节', 'Chapters') }, { v: n('站点'), l: T('站点', 'Stops') }, { v: n('总时长').replace(' 小时', 'h').replace(' 分钟', 'm'), l: T('总时长', 'Total'), raw: true }], { cols: 3 });
      const tab = ctx.params && ctx.params.tab === 'capabilities' ? 1 : 0;
      const details = `${R.sec(T('剧情', 'Story'))}<div class="r2a-tl">${c7.timeline(chs.map((c) => ({ st: 'todo', t: esc(c[0]), sub: esc(c[1]) })), { numbers: true })}</div>
        ${R.sec(T('站点', 'Stops'), `<span style="color:var(--r2-ink2)">${stops.length}</span>`)}${R.list(stops.map((s) => ({ seal: s.name[0], title: esc(s.name), sub: esc(`${s.game} · ${s.dur}`), on: { push: 'template-detail', params: JSON.parse(s.params || '{}') } })))}
        ${R.sec(T('通关勋章', 'Finisher badge'))}${R.list([{ img: tt.img('3d/star.png'), title: T('年轮收藏家', 'Ring collector'), sub: T('走完全部站点时点亮', 'Lights up when every stop is done'), on: { push: 'badges' } }])}`;
      const caps = `<div style="height:24px"></div>${R.kv(sum.map((s) => [s[0], esc(s[1])]))}${R.sec(T('采用条件', 'Requirements'))}${R.kv(cond)}`;
      return `${hero}<div style="margin-top:26px">${stats}</div><div class="r2a-segw">${ui.seg([T('详情', 'Details'), T('能力', 'Capabilities')], tab, 'tdx')}</div>${ui.pane('tdx', 0, details, tab)}${ui.pane('tdx', 1, caps, tab)}
        ${R.cta(fill ? btnFrom(fill, T('用这个模板', 'Use this template')) : '', glassBtn('share', T('分享', 'Share'), { sheet: 'share' }))}`;
    };
  }

  /* ======================================================================
     topic-preview · H — 主题模板预览: a fanned deck of chapter stamps, serif title, what's inside.
     Replaces the bind too: the old one read .topic-template-tp-stk, which the zz-opt layout no longer renders (TypeError at template.js:618).
     ====================================================================== */
  const tpv = def('topic-preview');
  if (tpv) {
    const r0 = tpv.render;
    tpv.render = function (ctx) {
      const st = ctx.state;
      if (st === 'loading') return R.skeleton('detail');
      if (st === 'error') return R.error({ title: T('主题模板没能加载', 'Couldn’t load this template') });
      if (st === 'missing-param') return R.empty({ icon: 'link', title: T('链接已失效', 'This link no longer works'), action: [T('去模板货架', 'Browse templates'), { push: 'template-shelf' }] });
      const o = parse(r0.call(this, ctx));
      const title = txt(o, '.tt-wel-txt h1') || txt(o, '.topic-template-tp-title');
      const kb = o.querySelector('.kb'); const m = kb ? (kb.getAttribute('style') || '').match(/url\(["']?(.*?)["']?\)/) : null;
      const cover = m ? m[1] : tt.cover('topic-old-movie');
      const checks = [...o.querySelectorAll('.topic-template-tp-ck li span')].map((s) => s.textContent);
      const chs = [...o.querySelectorAll('.topic-template-tp-intro>div')].map((d) => [txt(d, 'b'), txt(d, 'span')]);
      const btns = [...o.querySelectorAll('.tto-pv-acts .btn, .topic-template-tp-cta .btn')];
      const imgs = [cover].concat(TD.chapterImgs.slice(0, 2));
      const deck = `<div class="r2a-deck" data-r2a-deck role="button" tabindex="0" aria-label="${esc(T('翻看章节卡', 'Flip through chapters'))}">${imgs.map((s, i) => R.stamp(s, { cls: 'p' + [0, 1, 2][i], alt: '' })).join('')}${R.seal(title[0] || '印', { z: 52, rot: -7, cls: 'stamp-in' })}</div>`;
      return `${deck}<div class="r2a-mid"><span class="r2-kick">${T('主题模板 · 可直接套用', 'Topic template · ready to use')}</span><h1 class="r2-moment" data-hero-title>${esc(title)}</h1></div>
        ${R.sec(T('包含', 'Inside'))}${R.list(checks.map((c, i) => ({ icon: ['flag', 'clock', 'medal', 'sparkle'][i] || 'check', title: esc(c) })))}
        ${chs.length ? R.sec(T('章节', 'Chapters')) + `<div class="r2a-tl">${c7.timeline(chs.map((c) => ({ st: 'todo', t: esc(c[0]), sub: esc(c[1]) })), { numbers: true })}</div>` : ''}
        ${R.cta(btnFrom(btns[1], T('用这个模板', 'Use this template')), btnFrom(btns[0], T('详情', 'Details'), 'glass').replace('class="r2-btn glass"', 'class="r2-btn glass" style="padding:0 20px"'))}`;
    };
    tpv.bind = function (root) {
      const deck = root.querySelector('[data-r2a-deck]'); if (!deck) return;
      deck.addEventListener('click', () => { deck.querySelectorAll('.r2-stamp').forEach((s) => { const k = +(s.className.match(/p(\d)/) || [0, 0])[1]; s.classList.remove('p' + k); s.classList.add('p' + ((k + 2) % 3)); }); });
    };
  }

  /* ======================================================================
     template-shelf · H browse — 模板货架. Rails and filters stay template.js's (its bind drives them); top + featured rebuilt.
     ====================================================================== */
  const tsh = def('template-shelf');
  if (tsh) {
    const r0 = tsh.render;
    tsh.nav = (ctx) => ({ title: T('模板货架', 'Templates'), right: [{ icon: 'search', label: T('搜索', 'Search'), on: { push: 'search' } }, { icon: 'person', label: T('我的模板', 'My templates'), on: { push: 'my-templates' } }] });
    tsh.render = function (ctx) {
      const st = ctx.state;
      const html = r0.call(this, ctx);
      const o = parse(html);
      const segSel = o.querySelector('.topic-template-sh-top .seg button.sel');
      const tab = segSel ? +segSel.dataset.p : 0;
      const seg = ui.seg([T('主题', 'Topics'), T('玩法', 'Games')], tab, 'shx');
      if (st === 'loading') return `${seg}<div style="height:18px"></div>${R.skeleton('list')}`;
      if (st === 'error') return `${seg}${R.error()}`;
      if (st === 'empty') return `${seg}${R.empty({ icon: 'sparkle', title: tab ? T('还没有玩法', 'No games yet') : T('还没有主题', 'No topics yet'), action: [T('发布一个', 'Publish one'), { push: tab ? 'publish-template' : 'publish-topic' }] })}`;
      const feats = [...o.querySelectorAll('.topic-template-sh-lc')].map((c) => ({ img: (c.querySelector('img') || {}).getAttribute('src'), t: txt(c, 'b'), s: txt(c, 'small'), type: txt(c, '.topic-template-sh-type'), p: c.getAttribute('data-params') }));
      const gfeat = [...o.querySelectorAll('.topic-template-sh-ap')].map((c) => ({ img: (c.querySelector('img') || {}).getAttribute('src'), t: txt(c, '.topic-template-sh-apb b'), s: txt(c, '.topic-template-sh-apb small'), lead: txt(c, 'p b'), p: c.getAttribute('data-params') }));
      const f0 = feats[0];
      const topicTop = f0 ? `<button class="r2a-feat"${at({ push: 'topic-preview', params: JSON.parse(f0.p || '{}') })}>${R.stamp(f0.img, { alt: f0.t })}${R.seal(f0.t[0], { z: 48, rot: -6 })}<div><span class="r2-kick" style="margin:0 0 4px">${esc(f0.type)} · ${T('本周推荐', 'Featured')}</span><b>${esc(f0.t)}</b><span>${esc(f0.s)}</span></div></button>
        <div style="height:24px"></div><div class="r2a-rail">${feats.slice(1).map((f) => `<button class="r2a-tcard"${at({ push: 'topic-preview', params: JSON.parse(f.p || '{}') })}>${R.stamp(f.img, { alt: '' })}<b>${esc(f.t)}</b><span>${esc(f.s)}</span></button>`).join('')}</div>` : '';
      const gameTop = `<div class="r2a-rail" style="margin-top:6px">${gfeat.map((f) => `<button class="r2a-tcard"${at({ push: 'template-detail', params: JSON.parse(f.p || '{}') })}>${R.stamp(f.img, { cls: 'sq', alt: '' })}<b>${esc(f.t)}</b><span>${esc(f.lead || f.s)}</span></button>`).join('')}</div>`;
      const paneT = o.querySelector('[data-pane-for="shx"][data-p="0"]');
      const paneG = o.querySelector('[data-pane-for="shx"][data-p="1"]');
      const rest = (pane, sel) => { if (!pane) return ''; const keep = [...pane.children].filter((c) => !c.matches('.topic-template-sh-rail[data-tt-feat], .topic-template-sh-dots') && !(sel && c.matches(sel))); const d = document.createElement('div'); keep.forEach((k) => d.appendChild(k)); return d.innerHTML; };
      const tRest = rest(paneT); const gRest = rest(paneG, '.topic-template-sh-rail:first-child');
      return `${seg}<div class="topic-template-sh r2a-shelf">${ui.pane('shx', 0, `<div style="height:20px"></div>${topicTop}<div style="height:10px"></div>${tRest}`, tab)}${ui.pane('shx', 1, `<div style="height:20px"></div>${gameTop}<div style="height:10px"></div>${gRest}`, tab)}</div><div class="r2a-pad"></div>`;
    };
  }

  /* ======================================================================
     my-templates · S list (DESIGN-STANDARD §4) — rows stay my-templates.js's (kobra Item 72 pt, dot + word); frame rebuilt
     ====================================================================== */
  const mtp = def('my-templates');
  if (mtp) {
    const r0 = mtp.render;
    mtp.nav = navT('我的模板', 'My templates');
    mtp.render = function (ctx) {
      const st = ctx.state;
      if (st === 'signed-out') return R.signedOut();
      if (st === 'error') return R.error({ title: T('我的模板没能加载', 'Couldn’t load your templates') });
      const o = parse(r0.call(this, ctx));
      const counts = [...o.querySelectorAll('.mt-seg button i')].map((i) => i.textContent);
      const tabSt = st === 'empty' || st === 'loading' ? 'normal' : st;
      const tabs = [['normal', T('我发布的', 'Published')], ['favorites', T('收藏', 'Saved')], ['imported', T('导入的', 'Imported')]];
      const seg = segState(tabs.map((x, i) => [`${x[1]} ${counts[i] || 0}`, x[0]]), Math.max(0, tabs.findIndex((x) => x[0] === tabSt)));
      if (st === 'loading') return `${seg}<div style="height:18px"></div>${R.skeleton('list')}`;
      const add = st === 'imported' ? [T('导入游戏', 'Import a game'), { push: 'game-import' }] : [T('发布玩法模板', 'Publish a game template'), { push: 'publish-template' }];
      if (st === 'empty') return `${seg}${R.empty({ icon: 'sparkle', title: T('还没有发布过模板', 'No templates yet'), action: add })}`;
      const list = o.querySelector('.mt-list');
      if (!list) {
        const e = st === 'favorites' ? { icon: 'heart', title: T('还没有收藏', 'Nothing saved yet'), action: [T('去模板货架', 'Browse templates'), { push: 'template-shelf' }] } : st === 'imported' ? { icon: 'play', title: T('还没有导入的游戏', 'No imported games'), action: add } : { icon: 'sparkle', title: T('还没有发布过模板', 'No templates yet'), action: add };
        return `${seg}${R.empty(e)}`;
      }
      list.classList.add('r2a-mtl');
      return `${seg}<div style="height:22px"></div><div class="mt" style="padding:0 20px">${list.outerHTML}</div>${st === 'favorites' ? '<div class="r2a-pad"></div>' : R.cta(R.btn(add[0], add[1], { icon: 'plus' }))}`;
    };
  }

  /* ======================================================================
     my-projects · S list — 我的项目 (主题 / 活动 / 模板). Cards read from projects.js's render so its live state
     (下架 / 删除 / 广场状态) and delegated actions (data-pj, data-ttcur, data-ttset …) keep working.
     ====================================================================== */
  const ST_C = { 进行中: C.ok, 报名中: C.ok, 已上架: C.ok, 通过: C.ok, 审核中: C.warn, 未通过: C.bad, 草稿: C.idle, 已下架: C.idle, 已取消: C.idle, 招募中: C.accent };
  const ST_EN = { 进行中: 'On sale', 报名中: 'Open', 已上架: 'Live', 通过: 'Approved', 审核中: 'In review', 未通过: 'Not approved', 草稿: 'Draft', 已下架: 'Off sale', 已取消: 'Cancelled', 招募中: 'Recruiting' };
  const dataAttrs = (el, skip) => (el ? [...el.attributes].filter((x) => x.name.indexOf('data-') === 0 && !(skip && skip.indexOf(x.name) >= 0)).map((x) => ` ${x.name}='${esc(x.value)}'`).join('') : '');
  const mpd = def('my-projects');
  if (mpd) {
    const r0 = mpd.render;
    mpd.nav = navT('我的项目', 'My projects');
    const card = (c) => {
      const st = txt(c, '.topic-template-mp-st');
      const img = c.querySelector('.topic-template-mp-cover');
      const more = c.querySelector('.topic-template-mp-more');
      const addr = txt(c, '.topic-template-mp-addr');
      const bot = txt(c, '.topic-template-mp-bot');
      const meta = txt(c, '.topic-template-mp-meta');
      const type = txt(c, '.topic-template-mp-type');
      const when = txt(c, '.topic-template-mp-when');
      const sub = addr || when || meta || bot;
      const ops = [...c.querySelectorAll('.topic-template-mp-op')].map((b) => `<button class="r2-btn tinted${b.classList.contains('del') ? ' r2a-del' : ''}"${dataAttrs(b)} aria-label="${esc(b.getAttribute('aria-label') || b.textContent.trim())}">${esc(b.textContent.trim())}</button>`).join('');
      const pend = !!c.querySelector('.topic-template-mp-dot');
      return `<div class="r2a-pj" data-pj="${esc(c.getAttribute('data-pj'))}"><div class="r2-row tap" role="button"${dataAttrs(c, ['data-pj'])}><img class="r2-lead img" src="${esc(img ? img.getAttribute('src') : '')}" alt=""><span class="r2-rt"><b>${esc(txt(c, '.topic-template-mp-tit'))}</b><span>${st ? R.dot(ST_C[st] || C.idle, T(st, ST_EN[st] || st), { live: pend }) : esc(type)}${sub ? `<em class="r2a-sep">·</em>${esc(sub)}` : ''}</span></span>${more ? `<button class="r2a-more" aria-label="${esc(T('更多', 'More'))}"${dataAttrs(more)}>${I('ellipsis', 18)}</button>` : `<span class="r2-chev">${I('chev', 14)}</span>`}</div>${ops ? `<div class="r2a-ops">${ops}</div>` : ''}</div>`;
    };
    mpd.render = function (ctx) {
      const st = ctx.state;
      if (st === 'signed-out') return R.signedOut();
      if (st === 'no-permission') return noPerm(T('当前身份不能查看这些项目', 'You can’t see these projects'));
      const o = parse(r0.call(this, ctx));
      const selB = o.querySelector('[data-pane="mp"] button.sel');
      const sel = selB ? +selB.dataset.p : 0;
      const seg = ui.seg([T('主题', 'Topics'), T('活动', 'Events'), T('模板', 'Templates')], sel, 'mp');
      if (st === 'loading') return `${seg}<div style="height:18px"></div>${R.skeleton('list')}`;
      if (st === 'error') return `${seg}${R.error({ title: T('项目没能加载', 'Couldn’t load projects') })}`;
      const pane = (i) => {
        const p = o.querySelector(`[data-pane-for="mp"][data-p="${i}"]`);
        const cards = p ? [...p.querySelectorAll('[data-pj]')] : [];
        if (i === 2 && st === 'tpl-denied') return noPerm(T('当前身份不能查看这些模板', 'You can’t see these templates'));
        if (i === 2 && st === 'tpl-error') return R.error({ title: T('节点玩法没能加载', 'Couldn’t load games'), action: [T('重试', 'Try again'), { state: 'templates' }] });
        if (i === 2 && st === 'tpl-loading') return `<div style="height:18px"></div>${R.skeleton('list')}`;
        if (!cards.length) {
          const e = [[T('还没有主题', 'No topics yet'), [T('发布主题', 'Publish a topic'), { push: 'publish-topic' }], 'flag'], [T('还没有活动', 'No events yet'), [T('发布单场活动', 'Publish an event'), { push: 'publish-activity' }], 'calendar'], [T('还没有模板', 'No templates yet'), [T('做一个玩法', 'Make a game'), { push: 'publish-template' }], 'sparkle']][i];
          return R.empty({ icon: e[2], title: e[0], action: e[1] });
        }
        const sync = st === 'refreshing' ? `<div class="r2a-status" style="margin:16px 20px 0" role="status"><span class="spinner" style="width:14px;height:14px"></span>${T('正在同步', 'Syncing')}</div>` : '';
        const cap = st === 'capped' ? `<div class="r2a-foot" style="text-align:center;margin:14px 20px 0">${T('仅显示最近 200 条', 'Showing the latest 200')}</div>` : '';
        return `${sync}<div style="height:18px"></div><div class="r2-list r2a-pjl">${cards.map(card).join('')}</div>${cap}`;
      };
      return `${seg}${[0, 1, 2].map((i) => ui.pane('mp', i, pane(i), sel)).join('')}<div class="r2a-pad"></div>${!o.querySelector(`[data-pane-for="mp"][data-p="${sel}"] [data-pj]`) || /^tpl-/.test(st) ? '' : R.cta(R.btn(T('发布', 'Publish'), { push: 'publish-topic' }, { icon: 'plus' }))}`;
    };
  }

  /* ======================================================================
     project-detail · H — 项目主页 (host view of a topic)
     ====================================================================== */
  const pjd = def('project-detail');
  if (pjd) {
    const r0 = pjd.render;
    pjd.render = function (ctx) {
      const st = ctx.state;
      if (st === 'loading') return R.skeleton('detail');
      if (st === 'error') return R.error({ title: T('项目没能加载', 'Couldn’t load this project') });
      if (st === 'no-permission') return noPerm(T('这个项目不属于你', 'This project isn’t yours'));
      const o = parse(r0.call(this, ctx));
      const hero0 = o.querySelector('.topic-template-pd-hero'); const m = hero0 ? (hero0.getAttribute('style') || '').match(/url\((.*?)\)/) : null;
      const cover = m ? m[1].replace(/["']/g, '') : '';
      const stB = o.querySelector('.topic-template-pd-status'); const stText = stB ? stB.textContent.trim() : '';
      const dotCls = stB && stB.querySelector('i') ? stB.querySelector('i').className : '';
      const dc = { warn: C.warn, bad: C.bad, mute: C.idle }[dotCls] || C.ok;
      const title = txt(o, '.topic-template-pd-title');
      const meta = [...o.querySelectorAll('.topic-template-pd-meta button')];
      const when = meta[0] ? meta[0].textContent.trim() : '';
      const banner = o.querySelector('.banner');
      const bLink = banner ? banner.querySelector('button') : null;
      const qa = [...o.querySelectorAll('.topic-template-pd-qa button')].map((b, i) => `<button${dataAttrs(b)} aria-label="${esc(b.textContent.trim())}"><span>${I(['people', 'store2', 'person', 'qr', 'ellipsis'][i] || 'ellipsis', 22)}</span>${esc(b.textContent.trim())}</button>`);
      const mets = [...o.querySelectorAll('.topic-template-pd-metrics')].map((g) => [...g.querySelectorAll('button')].map((b) => ({ v: txt(b, 'b'), l: txt(b, 'span'), on: null, attrs: dataAttrs(b) })));
      const statRow = (arr) => `<div class="r2-stats" style="--cols:3">${arr.map((s) => `<div class="r2-stat" role="button" tabindex="0"${s.attrs}><b>${c7.roll(s.v)}</b><span>${esc(s.l)}</span></div>`).join('')}</div>`;
      const regs = [...o.querySelectorAll('.topic-template-pd-reg')].map((r) => `<div class="r2-row tap" role="button"${dataAttrs(r)}>${r.querySelector('img') ? `<img class="r2-lead img" style="border-radius:50%" src="${esc(r.querySelector('img').getAttribute('src'))}" alt="">` : `<span class="r2-lead ic">${esc(txt(r, '.topic-template-pd-av'))}</span>`}<span class="r2-rt"><b>${esc(txt(r, '.tx b'))}</b><span>${esc(txt(r, '.tx span'))}</span></span>${R.dot(txt(r, 'em') === '已核销' ? C.ok : C.warn, txt(r, 'em'))}</div>`);
      const audit = [...o.querySelectorAll('.topic-template-pd-pg .topic-template-tl-row')].map((r) => ({ st: { ok: 'done', now: 'run', bad: 'fail' }[(r.querySelector('i') || {}).className ? r.querySelector('i').className.replace('topic-template-tl-dot ', '') : ''] || 'todo', t: esc(txt(r, 'b')), sub: esc(txt(r, 'div span')) }));
      const steps = [...o.querySelectorAll('.topic-template-pd-step')].map((s) => ({ st: s.classList.contains('done') ? 'done' : s.classList.contains('now') ? 'run' : 'todo', t: esc(txt(s, '.t b')), meta: esc(txt(s, '.t .mute, .t .link')), sub: [...s.querySelectorAll('.topic-template-pd-sub')].map((u) => esc(u.textContent.trim())).join(' · ') }));
      const primary = o.querySelector('.topic-template-pd-bar .btn');
      const hero = R.hero({ img: cover, seal: title[0] || '主', kicker: T('主办 · 城市定向', 'Host · City orienteering'), title, meta: `<button class="r2a-by" data-sheet="audit">${R.dot(dc, stText)}</button><span style="color:var(--r2-ink2)">${esc(when)}</span>` });
      const bannerRow = banner ? `<div style="margin-top:20px">${R.list([`<div class="r2-row"><span class="r2-lead ic" style="--t:${dc}">${I(dotCls === 'bad' ? 'warn' : dotCls === 'warn' ? 'clock' : 'pencil', 20)}</span><span class="r2-rt"><b>${dotCls === 'bad' ? T('封面含第三方商标', 'Cover has a trademark') : dotCls === 'warn' ? T('平台审核中 · 约 1 个工作日', 'In review · about 1 working day') : T('草稿 · 玩家还看不到', 'Draft · not visible to players')}</b></span>${bLink ? `<button class="r2-btn tinted"${dataAttrs(bLink)}>${esc(bLink.textContent.trim())}</button>` : ''}</div>`])}</div>` : '';
      const regsHtml = regs.length ? R.list(regs) : '<div class="r2a-cuv-sm">' + R.empty({ icon: 'people', title: st === 'normal' || st === 'empty' ? T('还没有人报名', 'No sign-ups yet') : T('开售后显示报名', 'Sign-ups show after launch'), action: st === 'empty' ? [T('分享主题', 'Share'), { sheet: 'share' }] : null }) + '</div>';
      return `${hero}${bannerRow}<div class="r2a-acts" style="--n:5">${qa.join('')}</div>
        ${R.sec(T('概览', 'Overview'), `<button data-push="earnings">${T('结算', 'Payouts')}</button>`)}${mets[0] ? statRow(mets[0]) : ''}
        ${R.sec(T('售卖', 'Sales'), `<button${at({ push: 'topic-pricing', params: { id: ctx.params.id || 'pj1' } })}>${T('定价', 'Pricing')}</button>`)}${mets[1] ? statRow(mets[1]) : ''}
        ${R.sec(T('报名', 'Sign-ups'), regs.length ? `<button data-sheet="customers">${T('全部', 'All')}</button>` : '')}${regsHtml}
        ${R.sec(T('进度', 'Progress'))}<div class="r2a-tl">${c7.timeline(steps)}</div>
        ${audit.length ? R.sec(T('审核记录', 'Review history'), `<button data-sheet="audit">${T('详情', 'Details')}</button>`) + `<div class="r2a-tl">${c7.timeline(audit)}</div>` : ''}
        ${R.list([{ img: cover, title: esc(title), sub: T('查看玩家视角', 'See the player view'), on: { push: 'topic-detail', params: { id: 't1', host: 1 } } }]).replace('class="r2-list"', 'class="r2-list" style="margin-top:28px"')}
        ${R.note(T('开卖后日期、站点和票价不能再改；名称、描述和封面随时可改。', 'Once on sale, dates, stops and price are locked; name, description and cover can change any time.'), T('哪些内容还能改', 'What you can still change'))}
        ${R.cta(primary ? btnFrom(primary, '', primary.classList.contains('secondary') ? 'glass' : 'primary').replace('class="r2-btn glass"', 'class="r2-btn glass" style="flex:1"') : '')}`;
    };
  }

  /* ======================================================================
     info-guide · S — 城瘾玩法 (modes, ready-made games, docs)
     ====================================================================== */
  const IG_TPLS = [
    { id: 'g1', title: '城市线索路线', desc: '沿着门牌年份拼出城市年轮', cover: tt.img('route_city_cover.jpg'), used: 0 },
    { id: 'g5', title: '拍照时刻', desc: '在指定机位复刻一张老照片', cover: tt.cover('game-photo-moment'), used: 1650 },
    { id: 'g3', title: '暗号接头', desc: '向店员说出暗号，换取线索卡', cover: tt.cover('game-secret-code'), used: 742 },
  ];
  const igd = def('info-guide');
  if (igd) {
    igd.nav = navT('城瘾玩法', 'How Chein works');
    igd.render = function (ctx) {
      const st = ctx.state;
      const modes = R.list([['城市定向', 'City orienteering', 'flag', '按顺序走完每一站', 'Stops in order', { tab: 'home' }], ['自由探索', 'Free exploring', 'route', '按自己的顺序盖章', 'Collect stamps in any order', { tab: 'home' }], ['漫游', 'Roaming', 'nav', '走过的街区会被点亮', 'Streets you walk light up', { tab: 'roam' }]].map((m) => ({ icon: m[2], title: T(m[0], m[1]), sub: T(m[3], m[4]), on: m[5] })));
      const retry = { busy: '', 'busy-then': { state: 'normal' } };
      const errRow = (t) => R.list([{ icon: 'warn', tint: 'var(--r2-red)', title: t, sub: T('轻点重试', 'Tap to retry'), on: retry }]);
      const emptyRow = (icon, t, on) => R.list([{ icon, title: t, on, sub: on ? T('去发布广场', 'Go to Publish') : '' }]);
      const tplOk = R.list(IG_TPLS.map((t) => ({ img: t.cover, title: esc(t.title), sub: esc(t.used ? T(`${t.used} 次游玩`, `${t.used} plays`) : t.desc), on: { push: 'template-detail', params: { id: t.id } } })).concat([{ icon: 'arrowr', title: T('更多玩法', 'More games'), on: { tab: 'publish' } }]));
      const docOk = R.list(D.infoDocs.map((d) => ({ icon: 'doc', title: esc(d.title), sub: esc(d.description), on: { push: 'info-detail', params: { id: d.id } } })));
      let tpls = tplOk; let docs = docOk;
      if (st === 'loading') { tpls = R.skeleton('list'); docs = ''; }
      if (st === 'error' || st === 'tpl-error') tpls = errRow(T('现成玩法没能加载', 'Couldn’t load games'));
      if (st === 'error' || st === 'docs-error') docs = errRow(T('玩法文档没能加载', 'Couldn’t load guides'));
      if (st === 'empty' || st === 'tpl-empty') tpls = emptyRow('sparkle', T('还没有上架的现成玩法', 'No ready-made games yet'), { tab: 'publish' });
      if (st === 'empty' || st === 'docs-empty') docs = emptyRow('doc', T('暂无玩法说明', 'No guides yet'));
      return `<div style="height:8px"></div>${modes}${R.sec(T('现成玩法', 'Ready-made games'))}${tpls}${st === 'loading' ? '' : R.sec(T('玩法文档', 'Guides')) + docs}<div class="r2a-pad"></div>`;
    };
  }

  /* ======================================================================
     info-detail · S reading — 玩法详情 (article)
     ====================================================================== */
  const ifd = def('info-detail');
  if (ifd) {
    ifd.large = false;
    ifd.nav = { title: '', right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] };
    ifd.render = function (ctx) {
      const st = ctx.state;
      if (st === 'loading') return R.skeleton('detail').replace('<i class="r2-sk hero"></i>', '');
      if (st === 'missing-param') return R.empty({ icon: 'link', title: T('链接已失效', 'This link no longer works'), action: [T('看全部玩法说明', 'All guides'), { push: 'info-guide' }] });
      if (st === 'unavailable') return R.empty({ icon: 'doc', title: T('这篇说明暂时没有内容', 'This guide is empty for now'), action: [T('看全部玩法说明', 'All guides'), { push: 'info-guide' }] });
      if (st === 'error') return R.error();
      const d = D.infoDocs.find((x) => x.id === (ctx.params && ctx.params.id)) || D.infoDocs[0];
      return `<h1 class="r2a-h1" data-hero-title>${esc(d.title)}</h1><div class="r2a-date">${esc(d.time.slice(0, 10))}</div><div style="height:20px"></div><div class="r2a-doc">${d.html.replace(/<a>/g, '<a data-push="badges">')}</div>
        ${R.sec(T('更多玩法说明', 'More guides'))}${R.list(D.infoDocs.filter((x) => x.id !== d.id).map((x) => ({ icon: 'doc', title: esc(x.title), sub: esc(x.description), on: { push: 'info-detail', params: { id: x.id } } })))}<div class="r2a-pad"></div>`;
    };
  }

  /* ======================================================================
     earnings · H — 账户收益: one big number (affectui Stat Card), evilcharts bars, ledger rows
     ====================================================================== */
  const SERIES = { income: [86.2, 140, 64.5, 212.8, 168.3, 262.8], withdraw: [0, 100, 0, 300, 0, 200] };
  const MONTHS = [['7月', 'Jul'], ['8月', 'Aug'], ['9月', 'Sep'], ['10月', 'Oct'], ['11月', 'Nov'], ['12月', 'Dec']];
  const bars = (s, unitK) => { const max = Math.max.apply(null, s) || 1; return `<div class="r2a-bars" style="--n:${s.length}">${s.map((v, i) => `<button class="${i === s.length - 1 ? 'cur' : ''}" data-r2a-bar="${i}" data-v="${v}" aria-label="${esc(T(MONTHS[i][0], MONTHS[i][1]))} ${v}"><i style="--h:${Math.max(3, Math.round((v / max) * 100))}%"></i>${T(MONTHS[i][0], MONTHS[i][1])}</button>`).join('')}</div>`; };
  const bindBars = (root) => root.querySelectorAll('[data-r2a-chart]').forEach((c) => c.addEventListener('click', (e) => {
    const b = e.target.closest('[data-r2a-bar]'); if (!b) return;
    c.querySelectorAll('[data-r2a-bar]').forEach((x) => x.classList.toggle('cur', x === b));
    const k = c.querySelector('[data-r2a-k]'); const v = c.querySelector('[data-r2a-v]');
    if (k) k.textContent = T(MONTHS[+b.dataset.r2aBar][0], MONTHS[+b.dataset.r2aBar][1]) + (c.dataset.r2aChart === 'withdraw' ? T('提现', ' withdrawn') : T('收入', ' income'));
    if (v) v.textContent = '¥' + money(b.dataset.v);
  }));
  const INCOME = [
    { ev: 1, title: '城市线索路线 · 门票分润', en: 'City Clue Route · ticket share', date: '今天', dEn: 'Today', income: true, amount: '23.40' },
    { ev: 2, title: '品牌合作 · 外滩夜行', en: 'Brand deal · Bund Night Walk', date: '昨天', dEn: 'Yesterday', income: true, amount: '120.00' },
    { ev: 3, title: '提现', en: 'Withdrawal', date: '12月6日', dEn: 'Dec 6', income: false, amount: '200.00' },
    { ev: 1, title: '城市线索路线 · 门票分润', en: 'City Clue Route · ticket share', date: '12月5日', dEn: 'Dec 5', income: true, amount: '23.40' },
    { ev: 2, title: '品牌合作 · 咖啡地图', en: 'Brand deal · Coffee Map', date: '12月2日', dEn: 'Dec 2', income: true, amount: '86.00' },
    { ev: 5, title: '邀请奖励', en: 'Invite reward', date: '11月28日', dEn: 'Nov 28', income: true, amount: '10.00' },
  ];
  const MORE_INCOME = [
    { ev: 1, title: '老建筑年份线索 · 门票分润', en: 'Old Building Years · ticket share', date: '11月21日', dEn: 'Nov 21', income: true, amount: '31.20' },
    { ev: 2, title: '活动分润 · 苏州河胶片计划', en: 'Event share · Suzhou Creek Film', date: '11月18日', dEn: 'Nov 18', income: true, amount: '45.00' },
  ];
  const EV_IC = { 1: 'route', 2: 'flag', 3: 'arrowr', 5: 'gift' };
  const EV_T = { 1: ['创作收益', 'Creator'], 2: ['品牌收益', 'Brand'], 3: ['提现', 'Withdrawal'], 5: ['邀请奖励', 'Invite'] };
  const incRow = (r) => ({ icon: EV_IC[r.ev] || 'coin', tint: r.income ? 'var(--r2-jade)' : 'var(--r2-ink2)', title: esc(T(r.title, r.en)), sub: esc(`${T(EV_T[r.ev][0], EV_T[r.ev][1])} · ${T(r.date, r.dEn)}`), value: `<b class="${r.income ? 'r2a-amt-in' : 'r2a-amt-out'}">${r.income ? '+' : '−'}${r.amount}</b>`, on: { dialog: { title: T(r.title, r.en), msg: `${T(r.date, r.dEn)} · ${r.income ? '+' : '−'}¥${r.amount}`, ok: T('好', 'OK'), cancel: false, then: { toast: T('好', 'OK') } } } });
  const ern = def('earnings');
  if (ern) {
    ern.nav = navT('账户收益', 'Earnings');
    ern.render = function (ctx) {
      const st = ctx.state;
      if (st === 'loading') return `<div class="r2a-big"><i class="r2-sk" style="height:14px;width:110px"></i><i class="r2-sk" style="height:56px;width:230px;margin-top:6px"></i></div><div style="height:26px"></div>${R.skeleton('list')}`;
      if (st === 'error') return R.error({ title: T('收益没能加载', 'Couldn’t load earnings') });
      if (st === 'signed-out') return R.signedOut();
      if (st === 'no-permission') return noPerm(T('当前身份不能查看收益', 'You can’t see earnings'));
      const empty = st === 'empty';
      const wd = empty ? { dialog: { title: T('还没有可提现的收益', 'Nothing to withdraw yet'), msg: T('请在小程序客服会话里确认金额。', 'Confirm amounts with support in the mini-program.'), ok: T('知道了', 'OK'), cancel: false, then: { toast: T('知道了', 'OK') } } } : { sheet: 'withdraw' };
      const acts = [['arrowr', T('提现', 'Withdraw'), wd, 1], ['list', T('明细', 'Activity'), { push: 'income-detail' }], ['chart', T('分析', 'Insights'), { push: 'earnings-analysis' }], ['ellipsis', T('更多', 'More'), { asheet: { items: [{ t: T('本人俱乐部结算', 'My club payouts'), push: 'club-settlement', params: { mine: 1 } }, { t: T('个人收款', 'Payout account'), sheet: 'receiver' }, { t: T('提现记录', 'Withdrawals'), push: 'withdraw-history' }, { t: T('邀请记录', 'Invites'), push: 'invite' }] } }]];
      const head = `<div class="r2a-big"><span>${T('账户收益（元）', 'Balance (¥)')}</span><b data-ttamt>${empty ? '0.00' : money(1286.4)}</b></div>
        <div class="r2a-acts" style="--n:4">${acts.map((a) => `<button class="${a[3] ? 'pri' : ''}"${at(a[2])} aria-label="${esc(a[1])}"><span>${I(a[0], 22)}</span>${esc(a[1])}</button>`).join('')}</div>`;
      if (empty) return head + R.empty({ icon: 'coin', title: T('还没有收益', 'No earnings yet'), action: [T('去发布路线', 'Publish a route'), { push: 'publish-topic' }] });
      const chart = `${R.sec(T('近 6 个月', 'Last 6 months'), `<button data-push="earnings-analysis">${T('分析', 'Insights')}</button>`)}<div class="r2a-chart" data-r2a-chart="income"><div class="r2a-chart-k"><span data-r2a-k>${T('12月收入', 'Dec income')}</span><b data-r2a-v>¥${money(262.8)}</b></div>${bars(SERIES.income)}</div>`;
      const month = INCOME.filter((x) => x.income).slice(0, 4).map(incRow).concat([{ icon: 'people', tint: 'var(--r2-jade)', title: T('核销 #20481', 'Check-in #20481'), sub: T('俱乐部计酬 · 待结清', 'Club pay · pending'), value: '<b class="r2a-amt-in">+18.00</b>', on: { push: 'club-settlement', params: { mine: 1 } } }]);
      return `${head}${chart}${R.sec(T('本月收入', 'This month'), `<button data-push="income-detail">${T('全部', 'All')}</button>`)}${R.list(month)}
        ${R.sec(T('我的资产', 'Balances'))}${R.list([{ icon: 'coin', title: T('可提现', 'Available'), value: `<b>${money(1086.4)}</b>`, on: { sheet: 'withdraw' } }, { icon: 'clock', title: T('待结算', 'Pending'), value: '<b>200.00</b>', on: { dialog: { title: T('待结算', 'Pending'), msg: T('活动结束和客诉期后自动转为可提现。', 'Moves to Available after the event and the complaint window.'), ok: T('知道了', 'OK'), cancel: false, then: { toast: T('知道了', 'OK') } } } }])}<div class="r2a-pad"></div>`;
    };
    wrapBind('earnings', (root) => bindBars(root));
  }

  /* ======================================================================
     income-detail · S list — 收益明细 (收益 / 分佣; 全部 · 创作 · 品牌 · 主办分润)
     ====================================================================== */
  const icd = def('income-detail');
  if (icd) {
    let loadedMore = false;
    icd.nav = navT('收益明细', 'Earnings activity');
    icd.render = function (ctx) {
      const st = ctx.state;
      if (st === 'no-permission') return noPerm(T('当前身份不能查看收益明细', 'You can’t see earnings'));
      if (st === 'profit-denied') return noPerm(T('当前身份不能查看分润', 'You can’t see host shares'));
      if (st === 'profit-error') return R.error({ title: T('分润没能加载', 'Couldn’t load host shares'), action: [T('重试', 'Try again'), { state: 'profit-empty' }] });
      if (st === 'profit-login' || st === 'signed-out') return R.signedOut();
      const top = ui.seg([T('收益', 'Earnings'), T('分佣', 'Commission')], 0, 'idr');
      const sel = st === 'brand' ? 2 : st === 'capsule-empty' ? 1 : st === 'profit-empty' ? 3 : 0;
      const filters = [T('全部', 'All'), T('创作', 'Creator'), T('品牌', 'Brand'), T('主办分润', 'Host share')];
      const filter = `<div style="height:14px"></div>${ui.seg(filters, sel, 'idf')}`;
      if (st === 'loading') return `${top}${filter}<div style="height:18px"></div>${R.skeleton('list')}`;
      if (st === 'error') return `${top}${filter}${R.error()}`;
      const all = st === 'empty' || st === 'capsule-empty' ? [] : INCOME.concat(loadedMore ? MORE_INCOME : []);
      const lists = [all, all.filter((r) => r.ev === 1), all.filter((r) => r.ev === 2)];
      const profit = st === 'empty' || st === 'profit-empty' ? R.empty({ icon: 'tray', title: T('还没有合作结算', 'No host shares yet') })
        : `<div class="r2a-big" style="margin-top:24px"><span>${T('已入账分润', 'Host share received')}</span><b>¥231.60</b></div><div class="r2a-mrow">${R.btn(T('联系客服提现', 'Withdraw via support'), { dialog: { title: T('联系平台客服提现', 'Withdraw via support'), msg: T('请在小程序客服会话里确认金额。', 'Confirm amounts with support in the mini-program.'), ok: T('知道了', 'OK'), cancel: false, then: { toast: T('知道了', 'OK') } } }, { kind: 'tinted' })}</div>
          ${R.sec(T('各主题结算', 'By topic'))}${R.list([{ icon: 'route', title: T('城市线索路线', 'City Clue Route'), sub: R.dot(C.ok, T('已入账', 'Paid')), value: '<b>¥117.00</b>', on: { push: 'club-settlement', params: { topic: 'pj1' } } }, { icon: 'flag', title: T('外滩夜行 · 周五场', 'Bund Night Walk · Fri'), sub: R.dot(C.warn, T('待结算', 'Pending')), value: '<b>—</b>', on: { push: 'club-settlement', params: { topic: 'pj5' } } }])}`;
      const pane = (i) => {
        if (i === 3) return profit;
        const l = lists[i];
        if (!l.length) return R.empty({ icon: 'tray', title: i === 0 ? T('还没有收益记录', 'No earnings yet') : T(`还没有${['', '创作', '品牌'][i]}收益`, 'Nothing here yet') });
        return `<div style="height:18px"></div><div data-r2a-list="${i}">${R.list(l.map(incRow))}</div>${i === 0 && !loadedMore ? `<div class="r2a-mrow" style="justify-content:center"><button class="r2-btn plain" data-r2a-more>${T('加载更多', 'Load more')}</button></div>` : ''}`;
      };
      const inc = filter + filters.map((f, i) => ui.pane('idf', i, pane(i), sel)).join('');
      const rev = st === 'empty' ? R.empty({ icon: 'tray', title: T('还没有分佣', 'No commission yet') }) : `<div style="height:18px"></div>${R.list([{ icon: 'flag', title: T('外滩夜行 · 周五场', 'Bund Night Walk · Fri'), sub: `${R.dot(C.ok, T('已分配', 'Allocated'))}<em class="r2a-sep">·</em>${T('12月8日', 'Dec 8')}`, value: '<b class="r2a-amt-in">+8.60</b>', on: { push: 'club-settlement', params: { rev: 1 } } }, { icon: 'route', title: T('城市线索路线', 'City Clue Route'), sub: `${R.dot(C.warn, T('待分配', 'Pending'))}<em class="r2a-sep">·</em>${T('12月10日', 'Dec 10')}`, value: '<b class="r2a-amt-in">+5.85</b>', on: { push: 'club-settlement', params: { rev: 2 } } }])}`;
      return `${top}${ui.pane('idr', 0, inc)}${ui.pane('idr', 1, rev)}<div class="r2a-pad"></div>`;
    };
    icd.bind = function (root) {
      const b = root.querySelector('[data-r2a-more]'); if (!b) return;
      b.addEventListener('click', () => {
        b.textContent = T('加载中…', 'Loading…');
        setTimeout(() => { loadedMore = true; const box = root.querySelector('[data-r2a-list="0"] .r2-list'); if (box) box.insertAdjacentHTML('beforeend', MORE_INCOME.map((r) => R.row(incRow(r))).join('')); b.parentElement.innerHTML = `<span class="r2a-foot" style="margin:0">${T('没有更多了', 'That’s everything')}</span>`; }, 700);
      });
    };
  }

  /* ======================================================================
     earnings-analysis · H chart — 分析 (evilcharts bar chart, sources)
     ====================================================================== */
  const ean = def('earnings-analysis');
  if (ean) {
    ean.nav = navT('分析', 'Insights');
    ean.bind = (root) => bindBars(root);
    ean.render = function (ctx) {
      const st = ctx.state;
      if (st === 'signed-out') return R.signedOut();
      const seg = ui.seg([T('收入', 'Income'), T('提现', 'Withdrawals')], 0, 'anm');
      if (st === 'loading') return `${seg}<div style="height:18px"></div>${R.skeleton('cards')}`;
      if (st === 'error') return `${seg}${R.error({ title: T('分析没能加载', 'Couldn’t load insights') })}`;
      const empty = st === 'empty';
      const card = (mode) => { const s = empty ? [0, 0, 0, 0, 0, 0] : SERIES[mode]; return `<div style="height:22px"></div><div class="r2a-chart" data-r2a-chart="${mode}"><div class="r2a-chart-k"><span data-r2a-k>${mode === 'income' ? T('12月收入', 'Dec income') : T('12月提现', 'Dec withdrawn')}</span><b data-r2a-v>¥${money(s[5])}</b></div>${bars(s)}</div>`; };
      const SRC = [['主题售卖', 'Topic sales', 46.8, 'normal'], ['活动分润', 'Event share', 206, 'brand'], ['邀请奖励', 'Invites', 10, 'normal']];
      const total = SRC.reduce((a, b) => a + b[2], 0);
      const src = R.sec(T('收入来源', 'Where it came from')) + (empty ? '<div class="r2a-cuv-sm">' + R.empty({ icon: 'chart', title: T('这个月还没有收入', 'No income this month') }) + '</div>' : `<div class="r2-list">${SRC.map((x) => `<div class="r2a-src" role="button"${at({ push: 'income-detail', pstate: x[3] })}><div><span>${T(x[0], x[1])}</span><b>¥${money(x[2])}</b></div>${R.bar(x[2], total)}</div>`).join('')}</div>`);
      return `${seg}${ui.pane('anm', 0, card('income') + src)}${ui.pane('anm', 1, card('withdraw') + `<div style="height:16px"></div>${R.list([{ icon: 'list', title: T('提现记录', 'Withdrawal history'), on: { push: 'withdraw-history' } }])}`)}<div class="r2a-pad"></div>`;
    };
  }
})(window.Proto);
