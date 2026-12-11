/* topic-template lane · owner review 4 layer (loads after _common.js, before the page files):
   - native iOS sheet nav bars + inset-grouped form styling for the theme-publishing flow (publish-topic / project-edit)
   - native controls on template / topic detail (filled tinted CTA, iOS segmented control .tt-nseg)
   - the theme entry screen ("welcome" hero: full-bleed photo, title bottom-left, stacked chapter deck with a spring swap,
     pager dots, one primary CTA — after the owner's "Welcome to Saudi" reference)
   - story character pop-up card, drag/wheel-scrollable badge & chip rows.
   Selectors are prefixed with `body` because lane styles are injected into <head>, i.e. before proto.css in document
   order, and would otherwise lose ties against framework rules such as `.btn.primary{width:100%}`. */
(function (P) {
  'use strict';
  const tt = P.tt;
  const esc = P.esc;
  const I = P.icon;

  tt.css('native', `
/* ---------- native sheet nav bar (publish flow) ---------- */
body .topic-template-fabu-sheethd{display:grid;grid-template-columns:minmax(72px,1fr) auto minmax(72px,1fr);align-items:center;gap:6px;min-height:44px;padding:0 8px 12px}
body .topic-template-fabu-sheethd>:first-child{justify-self:start}
body .topic-template-fabu-sheethd>:last-child{justify-self:end}
body .topic-template-fabu-sheethd>b{flex:none;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;max-width:200px;font:600 17px var(--sysd);text-align:center}
body .tt-nb{background:none;border:0;color:#0A84FF;font:400 17px var(--sys);height:44px;padding:0 10px;cursor:pointer;white-space:nowrap;width:auto;border-radius:10px;transition:opacity .15s}
body .tt-nb:active{opacity:.45}
body .tt-nb.strong{font-weight:600}
body .tt-nb[aria-disabled="true"]{color:var(--ink3)}
/* ---------- inset-grouped form (publish flow) ---------- */
body .topic-template-fabu-sbox{margin:0 16px 22px;background:none;border-radius:0;padding:0}
body .topic-template-fabu-sbox>label,body .topic-template-fabu-lbl{font:400 13px var(--sys);color:var(--ink3);margin:0 16px 7px;text-transform:none;letter-spacing:0}
body .topic-template-fabu-in{background:rgba(58,58,62,.55);border-radius:12px;font:17px var(--sys);padding:12px 16px;backdrop-filter:blur(18px);-webkit-backdrop-filter:blur(18px)}
body textarea.topic-template-fabu-in{min-height:96px;line-height:1.4}
body .topic-template-fabu-group{background:rgba(58,58,62,.55);border-radius:12px;backdrop-filter:blur(18px);-webkit-backdrop-filter:blur(18px)}
body .topic-template-fabu-row{min-height:46px;padding:11px 16px}
body .topic-template-fabu-row .ri{width:29px;height:29px;border-radius:7px;background:#636366;color:#fff}
body .topic-template-fabu-row .rk{font-weight:400;font-size:17px}
body .topic-template-fabu-row .rv{font-size:17px}
body .topic-template-fabu-row+.topic-template-fabu-row::before{left:61px;border-color:rgba(255,255,255,.12)}
body .topic-template-fabu-segx{background:rgba(118,118,128,.24);border-radius:9px;padding:2px;height:32px}
body .topic-template-fabu-segx button{height:28px;border-radius:7px;font:500 13px var(--sys)}
body .topic-template-fabu-segx button.on{background:#636366;box-shadow:0 3px 8px rgba(0,0,0,.12),0 3px 1px rgba(0,0,0,.04)}
body .topic-template-fabu-live{border-radius:16px}
/* ---------- native controls on detail pages ---------- */
body .tt-fill{background:#0A84FF;color:#fff;border:0;height:50px;border-radius:25px;font:600 17px var(--sys);display:inline-flex;align-items:center;justify-content:center;gap:6px;cursor:pointer;transition:transform .18s var(--spring),opacity .15s}
body .tt-fill:active{transform:scale(.97);opacity:.85}
body .topic-template-xb-cta .tt-fill{flex:1;width:auto}
body .topic-template-xb-share{width:50px;height:50px;border-radius:25px;background:rgba(118,118,128,.24);border:0;color:#0A84FF;display:grid;place-items:center;cursor:pointer}
body .tt-nseg{display:flex;position:relative;background:rgba(118,118,128,.24);border-radius:9px;padding:2px;height:32px}
body .tt-nseg button{flex:1;border:0;background:none;color:var(--ink);font:500 13px var(--sys);border-radius:7px;cursor:pointer;position:relative;z-index:1;white-space:nowrap}
body .tt-nseg button.on,body .tt-nseg button.sel{background:#636366;font-weight:600;box-shadow:0 3px 8px rgba(0,0,0,.12)}
body .topic-template-fabu-pvtop .btn{width:auto;height:36px;padding:0 16px;font-size:15px}
body .topic-template-tpd-sq{width:50px;height:50px;border-radius:25px}
body .topic-template-pr-seg .seg{background:rgba(118,118,128,.24);border-radius:9px;padding:2px;height:32px;margin:0}
body .topic-template-pr-seg .seg button{height:28px;border-radius:7px;color:var(--ink);font:500 13px var(--sys)}
body .topic-template-pr-seg .seg button.sel{color:var(--ink);font-weight:600}
body .topic-template-pr-seg .seg .thumb{top:2px;bottom:2px;border-radius:7px;background:#636366;box-shadow:0 3px 8px rgba(0,0,0,.12)}
/* ---------- scrollable badge / chip rows ---------- */
body .topic-template-tpd-stat{background:none;scroll-snap-type:x mandatory;-webkit-mask-image:linear-gradient(90deg,transparent 0,#000 14px,#000 calc(100% - 28px),transparent);mask-image:linear-gradient(90deg,transparent 0,#000 14px,#000 calc(100% - 28px),transparent);cursor:grab}
body .topic-template-tpd-stat .c{scroll-snap-align:start}
body .topic-template-xb-chiprow,body .topic-template-tpd-chips,body .topic-template-tpd-cast{display:flex;flex-wrap:nowrap;overflow-x:auto;scrollbar-width:none;scroll-snap-type:x proximity;-webkit-mask-image:linear-gradient(90deg,#000 calc(100% - 24px),transparent);mask-image:linear-gradient(90deg,#000 calc(100% - 24px),transparent)}
body .topic-template-xb-chiprow::-webkit-scrollbar,body .topic-template-tpd-chips::-webkit-scrollbar,body .topic-template-tpd-cast::-webkit-scrollbar{display:none}
body .topic-template-xb-chiprow>*,body .topic-template-tpd-chips>*,body .topic-template-tpd-cast>*{flex:0 0 auto;scroll-snap-align:start}
/* ---------- story character pop-up card ---------- */
.tt-cpop{position:absolute;inset:0;z-index:66;display:grid;place-items:center;padding:24px}
.tt-cpop .scrim{position:absolute;inset:0;background:rgba(0,0,0,.5);opacity:0;transition:opacity .3s}
.tt-cpop.on .scrim{opacity:1}
.tt-cpop .cd{position:relative;width:100%;max-width:340px;border-radius:32px;overflow:hidden;background:rgba(28,28,30,.9);backdrop-filter:blur(30px) saturate(170%);-webkit-backdrop-filter:blur(30px) saturate(170%);border:.5px solid rgba(255,255,255,.16);box-shadow:0 30px 80px rgba(0,0,0,.55);transform:scale(.82) translateY(24px);opacity:0;transition:transform .55s cubic-bezier(.34,1.42,.5,1),opacity .25s}
.tt-cpop.on .cd{transform:none;opacity:1}
.tt-cpop .ph{height:230px;background:center/cover #222;position:relative}
.tt-cpop .ph::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 45%,rgba(28,28,30,.95))}
.tt-cpop .x{position:absolute;right:12px;top:12px;z-index:2;width:34px;height:34px;border-radius:17px;border:0;background:rgba(0,0,0,.35);backdrop-filter:blur(10px);-webkit-backdrop-filter:blur(10px);color:#fff;display:grid;place-items:center;cursor:pointer}
.tt-cpop .bd{padding:0 20px 20px;margin-top:-46px;position:relative;z-index:1}
.tt-cpop .role{display:inline-block;font:600 11px var(--sys);letter-spacing:.06em;padding:3px 9px;border-radius:10px;background:rgba(10,132,255,.22);color:#64A8FF}
.tt-cpop h3{margin:8px 0 2px;font:700 26px var(--sysd)}
.tt-cpop .id{color:var(--ink2);font-size:14px}
.tt-cpop .story{margin:14px 0 0;font-size:15px;line-height:1.55;color:var(--ink)}
.tt-cpop .quote{margin:14px 0 0;padding:12px 14px;border-radius:14px;background:rgba(255,255,255,.07);font-size:14.5px;line-height:1.5;color:var(--ink2);border-left:3px solid #0A84FF}
.tt-cpop .chs{display:flex;gap:6px;flex-wrap:wrap;margin-top:14px}
.tt-cpop .chs span{font:500 12px var(--sys);padding:4px 10px;border-radius:12px;background:rgba(118,118,128,.24)}
.tt-cpop .acts{display:flex;gap:10px;margin-top:18px}
@media (prefers-reduced-motion:reduce){.tt-cpop .cd,.tt-cpop .scrim{transition:none}}
/* ---------- theme entry "welcome" hero ---------- */
body .tt-wel .kb{filter:saturate(1.05)}
body .tt-wel::after{background:linear-gradient(180deg,rgba(0,0,0,.35) 0,rgba(0,0,0,.05) 22%,rgba(0,0,0,0) 45%,rgba(0,0,0,.55) 68%,rgba(0,0,0,.92) 100%)}
.tt-wel-tint{position:absolute;inset:-60px;background:center/cover no-repeat;filter:blur(40px) saturate(1.3);opacity:0;transition:opacity .7s ease;z-index:0}
.tt-wel-tint.on{opacity:.55}
.tt-wel-top{position:absolute;left:0;right:0;top:108px;z-index:2;text-align:center;pointer-events:none}
.tt-wel-top small{display:block;font:600 11px var(--sys);letter-spacing:.14em;color:rgba(255,255,255,.7)}
.tt-wel-top b{display:block;margin-top:4px;font:600 22px var(--sysd);letter-spacing:-.2px}
.tt-deck{position:absolute;left:50%;top:214px;width:224px;height:300px;margin-left:-112px;z-index:2;perspective:900px}
.tt-dc{position:absolute;inset:0;border:0;padding:0;border-radius:26px;overflow:hidden;background:center/cover #1c1c1e;color:#fff;cursor:pointer;text-align:left;box-shadow:0 24px 50px rgba(0,0,0,.55),inset 0 0 0 .5px rgba(255,255,255,.18);transform-origin:50% 0;transition:transform .62s cubic-bezier(.34,1.32,.5,1),opacity .4s ease,filter .4s ease;will-change:transform}
.tt-dc .hd{position:absolute;left:0;right:0;top:0;padding:16px 16px 30px;z-index:2;text-align:center;background:linear-gradient(rgba(0,0,0,.45),rgba(0,0,0,0))}
.tt-dc .hd small{display:block;font:600 10.5px var(--sys);letter-spacing:.16em;opacity:.85}
.tt-dc .hd b{display:block;margin-top:4px;font:700 19px/1.15 var(--sysd);letter-spacing:.5px;text-transform:uppercase}
.tt-dc .ft{position:absolute;left:14px;right:14px;bottom:12px;z-index:3;display:flex;justify-content:space-between;align-items:center;font:500 12px var(--sys)}
.tt-dc .ft i{font-style:normal;width:26px;height:26px;border-radius:13px;background:rgba(255,255,255,.22);display:grid;place-items:center}
.tt-dc>.pb{position:absolute;left:0;right:0;bottom:0;height:46%;z-index:2;pointer-events:none}
.tt-dc>.pb>i{position:absolute;inset:0;display:block}
.tt-dc>.pb>i:nth-child(1){backdrop-filter:blur(1px);-webkit-backdrop-filter:blur(1px);-webkit-mask-image:linear-gradient(transparent 0%,#000 25%,#000 50%,transparent 75%);mask-image:linear-gradient(transparent 0%,#000 25%,#000 50%,transparent 75%)}
.tt-dc>.pb>i:nth-child(2){backdrop-filter:blur(3px);-webkit-backdrop-filter:blur(3px);-webkit-mask-image:linear-gradient(transparent 25%,#000 50%,#000 75%,transparent 100%);mask-image:linear-gradient(transparent 25%,#000 50%,#000 75%,transparent 100%)}
.tt-dc>.pb>i:nth-child(3){backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px);-webkit-mask-image:linear-gradient(transparent 50%,#000 75%,#000 100%);mask-image:linear-gradient(transparent 50%,#000 75%,#000 100%)}
.tt-dc>.pb>i:nth-child(4){backdrop-filter:blur(12px);-webkit-backdrop-filter:blur(12px);-webkit-mask-image:linear-gradient(transparent 75%,#000 100%);mask-image:linear-gradient(transparent 75%,#000 100%);background:linear-gradient(rgba(0,0,0,0),rgba(0,0,0,.25))}
.tt-dc.p0{transform:translateY(0) scale(1);z-index:5;opacity:1}
.tt-dc.p1{transform:translateY(-20px) scale(.92);z-index:4;opacity:.85;filter:brightness(.72)}
.tt-dc.p2{transform:translateY(-38px) scale(.84);z-index:3;opacity:.6;filter:brightness(.55)}
.tt-dc.pn{transform:translateY(-50px) scale(.78);z-index:2;opacity:0}
.tt-dc.out{transform:translateY(70px) rotateX(-18deg) scale(.94);opacity:0;z-index:6;transition:transform .42s cubic-bezier(.4,0,.6,1),opacity .32s ease}
.tt-dots{position:absolute;left:0;right:0;top:532px;z-index:2;display:flex;justify-content:center;gap:7px}
.tt-dots button{width:7px;height:7px;padding:0;border:0;border-radius:4px;background:rgba(255,255,255,.35);cursor:pointer;transition:width .35s cubic-bezier(.34,1.32,.5,1),background .3s}
.tt-dots button.on{width:20px;background:#fff}
body .tt-wel .txt.tt-wel-txt{left:24px;right:24px;bottom:96px;align-items:flex-start;text-align:left;gap:8px}
body .tt-wel .tt-wel-txt h1{font:700 40px/1.05 var(--sysd);letter-spacing:-1px}
body .tt-wel .tt-wel-txt p{font-size:15px;max-width:30ch;color:rgba(255,255,255,.78)}
body .tt-wel .tt-wel-txt .ty{height:24px;font-size:11px}
body .tt-wel .tt-wel-cta{margin-top:12px;height:50px;padding:0 26px;border-radius:25px;border:0;background:#F8F8F8;color:#0A0A0A;font:600 16px var(--sys);cursor:pointer;display:inline-flex;align-items:center;gap:8px;transition:transform .2s var(--spring)}
body .tt-wel .tt-wel-cta:active{transform:scale(.96)}
@media (prefers-reduced-motion:reduce){.tt-dc,.tt-dots button,.tt-wel-tint{transition:none}}
`);

  /* ---------- native nav button helpers for sheet headers ---------- */
  tt.nb = (label, attrs, strong) => `<button class="tt-nb${strong ? ' strong' : ''}"${attrs || ''}>${esc(label)}</button>`;

  /* ---------- story characters: lore for the pop-up card ---------- */
  const LORE = {
    c1: { role: '守夜人', story: '老周在钟楼里守了四十年夜。1937 年那个冬天，钟停在了 11:47 —— 他说那是有人故意的，可他从没说过是谁。', quote: '「钟会停，人不会。你只要记住它停下的那一刻。」', chapters: ['第一章', '第三章'] },
    c2: { role: '记者', story: '林小姐是报社最年轻的外勤记者，她的笔记本里夹着六张没有寄出的明信片，每张背面都写着一个年份。', quote: '「门牌会骗人，年份不会。」', chapters: ['第一章', '第二章'] },
    c3: { role: '邮差', story: '阿福送了一辈子信，每封信的年份都记得。他会在你最迷路的时候出现，递给你下一条线索。', quote: '「这封信，晚到了八十年。」', chapters: ['第二章', '第三章'] },
  };
  tt.charLore = LORE;
  function openChar(d) {
    const phone = document.getElementById('phone'); if (!phone) return;
    const L = LORE[d.id] || { role: '角色', story: d.identity || '', quote: '', chapters: [] };
    const el = document.createElement('div');
    el.className = 'tt-cpop'; el.setAttribute('role', 'dialog'); el.setAttribute('aria-label', d.name);
    el.innerHTML = `<div class="scrim" data-tt-cpop-close></div><div class="cd"><div class="ph" style="background-image:url(${esc(d.face)})"></div><button class="x" data-tt-cpop-close aria-label="关闭">${I('xmark', 15)}</button>
      <div class="bd"><span class="role">${esc(L.role)}</span><h3>${esc(d.name)}</h3><div class="id">${esc(d.identity)}</div>
      <p class="story">${esc(L.story)}</p>${L.quote ? `<div class="quote">${esc(L.quote)}</div>` : ''}
      ${L.chapters.length ? `<div class="chs">${L.chapters.map((c) => `<span>出场 · ${esc(c)}</span>`).join('')}</div>` : ''}
      <div class="acts"><button class="btn secondary" style="height:46px" data-tt-cpop-close>关闭</button><button class="btn primary" style="height:46px" data-tt-cpop-close data-tt-cpop-route>看他的路线</button></div></div></div>`;
    phone.appendChild(el);
    requestAnimationFrame(() => requestAnimationFrame(() => el.classList.add('on')));
    const close = () => { el.classList.remove('on'); setTimeout(() => el.remove(), 320); };
    el.addEventListener('click', (e) => {
      const c = e.target.closest('[data-tt-cpop-close]'); if (!c) return;
      e.stopPropagation(); close();
      if (c.hasAttribute('data-tt-cpop-route')) { const b = document.querySelector('#stack > .screen:last-child [data-pane="tptab"] button[data-p="2"]'); if (b) setTimeout(() => b.click(), 200); }
    });
    const esc2 = (e) => { if (e.key === 'Escape') { close(); document.removeEventListener('keydown', esc2); } };
    document.addEventListener('keydown', esc2);
  }
  tt.openChar = openChar;

  /* ---------- welcome deck ---------- */
  function deckGo(deck, to) {
    const cards = [...deck.querySelectorAll('.tt-dc')]; const n = cards.length; if (!n) return;
    const cur = +deck.dataset.cur || 0;
    const next = ((to % n) + n) % n; if (next === cur) return;
    const front = cards[cur];
    front.classList.add('out');
    const lay = () => cards.forEach((c, i) => { const k = (i - next + n) % n; c.classList.remove('p0', 'p1', 'p2', 'pn', 'out'); c.classList.add(k === 0 ? 'p0' : k === 1 ? 'p1' : k === 2 ? 'p2' : 'pn'); c.setAttribute('aria-hidden', String(k !== 0)); c.tabIndex = k === 0 ? 0 : -1; });
    setTimeout(lay, 200);
    deck.dataset.cur = String(next);
    const sec = deck.closest('.tt-wel');
    if (sec) {
      sec.querySelectorAll('.tt-dots button').forEach((b, i) => b.classList.toggle('on', i === next));
      const tint = sec.querySelector('.tt-wel-tint');
      if (tint) { tint.classList.remove('on'); setTimeout(() => { tint.style.backgroundImage = cards[next].style.backgroundImage; tint.classList.add('on'); }, 220); }
      const lbl = sec.querySelector('.tt-wel-top b'); if (lbl) lbl.textContent = cards[next].dataset.k || lbl.textContent;
    }
  }
  tt.welcome = function (T, chapters, imgs) {
    const chs = chapters.map((c, i) => { const [k, t] = c.title.split(' · '); return { k, t: t || c.title, img: imgs[i] || T.cover, mins: c.nodes.reduce((a, n) => a + n.mins, 0), nodes: c.nodes.length }; });
    return `<div class="tt-wel-tint on" style="background-image:url(${chs[0] ? chs[0].img : T.cover})"></div>
      <div class="tt-wel-top"><small>${esc(T.city || '')} · ${esc(T.type || '')} · ${chs.length} 章</small><b>${esc(chs[0] ? chs[0].k : '')}</b></div>
      <div class="tt-deck" data-tt-deck data-cur="0" role="group" aria-label="章节卡，点按切换">${chs.map((c, i) => `<button class="tt-dc ${i === 0 ? 'p0' : i === 1 ? 'p1' : i === 2 ? 'p2' : 'pn'}" data-k="${esc(c.k)}" data-i="${i}" style="background-image:url(${c.img})" aria-label="${esc(c.k + ' ' + c.t)}"${i ? ' tabindex="-1" aria-hidden="true"' : ''}><span class="hd"><small>${esc(c.k)}</small><b>${esc(c.t)}</b></span><i class="pb"><i></i><i></i><i></i><i></i></i><span class="ft"><span>约 ${c.mins} 分钟 · ${c.nodes} 个节点</span><i>${I('chev', 12)}</i></span></button>`).join('')}</div>
      <div class="tt-dots" role="tablist" aria-label="章节">${chs.map((c, i) => `<button class="${i ? '' : 'on'}" data-tt-dot="${i}" aria-label="${esc(c.k)}"></button>`).join('')}</div>`;
  };

  /* ---------- delegated interactions ---------- */
  document.addEventListener('click', (e) => {
    const phone = document.getElementById('phone');
    if (!phone || !phone.contains(e.target)) return;
    const ch = e.target.closest('[data-tt-char]');
    if (ch) { e.preventDefault(); e.stopPropagation(); try { openChar(JSON.parse(ch.dataset.ttChar)); } catch (_) { /* ignore */ } return; }
    const dot = e.target.closest('[data-tt-dot]');
    if (dot) { const deck = dot.closest('.tt-wel').querySelector('[data-tt-deck]'); e.stopPropagation(); deckGo(deck, +dot.dataset.ttDot); return; }
    const card = e.target.closest('.tt-dc');
    if (card) { const deck = card.closest('[data-tt-deck]'); e.stopPropagation(); deckGo(deck, (+deck.dataset.cur || 0) + 1); }
  }, true);

  /* drag / wheel → horizontal scroll for badge & chip rows (desktop review: a mouse can't swipe sideways) */
  const HROWS = '.topic-template-tpd-stat,.topic-template-xb-chiprow,.topic-template-tpd-chips,.topic-template-tpd-cast,.topic-template-fabu-cats';
  let drag = null;
  document.addEventListener('pointerdown', (e) => {
    if (e.pointerType !== 'mouse') return;
    const row = e.target.closest && e.target.closest(HROWS); if (!row || row.scrollWidth <= row.clientWidth) return;
    drag = { row, x: e.clientX, sl: row.scrollLeft, moved: false }; row.style.scrollSnapType = 'none';
  });
  window.addEventListener('pointermove', (e) => { if (!drag) return; const d = e.clientX - drag.x; if (Math.abs(d) > 4) drag.moved = true; drag.row.scrollLeft = drag.sl - d; });
  window.addEventListener('pointerup', () => { if (!drag) return; const r = drag.row; r.style.scrollSnapType = ''; if (drag.moved) { const stop = (ev) => { ev.stopPropagation(); ev.preventDefault(); }; r.addEventListener('click', stop, { capture: true, once: true }); setTimeout(() => r.removeEventListener('click', stop, { capture: true }), 50); } drag = null; });
  document.addEventListener('wheel', (e) => {
    const row = e.target.closest && e.target.closest(HROWS); if (!row || row.scrollWidth <= row.clientWidth) return;
    if (Math.abs(e.deltaY) <= Math.abs(e.deltaX)) return;
    const max = row.scrollWidth - row.clientWidth; const nx = Math.max(0, Math.min(max, row.scrollLeft + e.deltaY));
    if (nx !== row.scrollLeft) { e.preventDefault(); row.scrollLeft = nx; }
  }, { passive: false });
})(window.Proto);
