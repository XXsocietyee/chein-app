/* topic-template lane · owner review 5: long-press drag to reorder, drag to the bottom to delete (no ↑/↓ or ✕ buttons).
   Markup: a container with data-dnd="<group>"; its direct children with data-dnd-slot="<index>" take part in ordering,
   and the ones that can be picked up also carry data-dnd-grab. Text slots (no data-dnd-grab) stay put but still count as
   positions, so a picture can be dropped between two paragraphs.
   Handlers: P.tt.dnd.on(prefix, fn) — fn({ group, from, to, del }) is called on drop; for a delete it may return an
   undo function, which drives the "已删除 · 撤销" pill.
   Also here: auto-growing textareas (.tt5-auto) so typed text is never clipped. */
(function (P) {
  'use strict';
  const tt = P.tt;
  const handlers = [];
  const dnd = (tt.dnd = { on: (prefix, fn) => handlers.push([prefix, fn]) });
  if (!P.icons.pause) P.icons.pause = '<path fill="currentColor" d="M6.5 4.5h4v15h-4zm7 0h4v15h-4z"/>';
  if (!P.icons.grip) P.icons.grip = '<g fill="currentColor"><circle cx="9" cy="6" r="1.6"/><circle cx="15" cy="6" r="1.6"/><circle cx="9" cy="12" r="1.6"/><circle cx="15" cy="12" r="1.6"/><circle cx="9" cy="18" r="1.6"/><circle cx="15" cy="18" r="1.6"/></g>';

  tt.css('dnd', `
body .tt5-lift{position:relative;z-index:40;transition:none!important;box-shadow:0 18px 44px rgba(0,0,0,.55),0 0 0 1px rgba(255,255,255,.14);border-radius:16px;cursor:grabbing}
body .tt5-shift{transition:transform .32s cubic-bezier(.3,1.3,.5,1)!important}
body .tt5-trash{position:absolute;left:12px;right:12px;bottom:14px;height:86px;border-radius:26px;z-index:85;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;
  background:rgba(40,40,44,.62);backdrop-filter:blur(20px) saturate(170%);-webkit-backdrop-filter:blur(20px) saturate(170%);border:.5px solid rgba(255,255,255,.16);
  color:var(--ink2);font:600 13px var(--sys);transform:translateY(130%);transition:transform .42s cubic-bezier(.3,1.3,.5,1),background .2s,color .2s;pointer-events:none}
body .tt5-trash svg{width:24px;height:24px;transition:transform .3s cubic-bezier(.3,1.5,.5,1)}
body .tt5-trash.on{transform:none}
body .tt5-trash.hot{background:rgba(255,69,58,.85);color:#fff}
body .tt5-trash.hot svg{transform:scale(1.25) rotate(-8deg)}
body .tt5-undo{position:absolute;left:50%;bottom:28px;z-index:86;transform:translate(-50%,140%);display:flex;align-items:center;gap:14px;padding:10px 12px 10px 18px;border-radius:24px;
  background:rgba(28,28,30,.9);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);border:.5px solid rgba(255,255,255,.14);font:500 14px var(--sys);white-space:nowrap;transition:transform .45s cubic-bezier(.3,1.3,.5,1)}
body .tt5-undo.on{transform:translate(-50%,0)}
body .tt5-undo button{border:0;background:rgba(10,132,255,.18);color:#64A8FF;font:600 14px var(--sys);height:32px;padding:0 14px;border-radius:16px;cursor:pointer}
body [data-dnd-grab]{touch-action:pan-y;-webkit-user-select:none;user-select:none;-webkit-touch-callout:none}
body .tt5-auto{overflow:hidden;resize:none}
@media (prefers-reduced-motion: reduce){body .tt5-shift,body .tt5-trash,body .tt5-undo{transition:none!important}}
`);

  const phone = () => document.getElementById('phone');
  let trash = null; let undoEl = null; let undoT = 0;
  function trashEl() {
    if (!trash || !trash.isConnected) {
      trash = document.createElement('div'); trash.className = 'tt5-trash'; trash.setAttribute('aria-hidden', 'true');
      trash.innerHTML = `${P.icon('trash', 24)}<span>拖到这里删除</span>`;
      phone().appendChild(trash);
    }
    return trash;
  }
  function showUndo(label, fn) {
    if (!undoEl || !undoEl.isConnected) { undoEl = document.createElement('div'); undoEl.className = 'tt5-undo'; undoEl.setAttribute('role', 'status'); phone().appendChild(undoEl); }
    undoEl.innerHTML = `<span>${P.esc(label)}</span><button type="button">撤销</button>`;
    undoEl.querySelector('button').onclick = () => { undoEl.classList.remove('on'); clearTimeout(undoT); try { fn(); } catch (e) { console.error(e); } P.toast('已撤销'); };
    requestAnimationFrame(() => undoEl.classList.add('on'));
    clearTimeout(undoT); undoT = setTimeout(() => undoEl && undoEl.classList.remove('on'), 5000);
  }
  dnd.showUndo = showUndo;

  let pend = null; let drag = null; let suppressClick = false;
  const HOLD = 350;
  document.addEventListener('pointerdown', (e) => {
    if (e.button && e.button !== 0) return;
    const item = e.target.closest && e.target.closest('[data-dnd-grab]');
    if (!item || e.target.closest('input,textarea,select,[contenteditable],.toggle')) return;
    const box = item.parentElement; if (!box || !box.hasAttribute('data-dnd')) return;
    pend = { item, box, x: e.clientX, y: e.clientY, id: e.pointerId, t: setTimeout(() => start(e), HOLD) };
  });
  function cancelPend() { if (pend) { clearTimeout(pend.t); pend = null; } }
  function start() {
    if (!pend) return;
    const { item, box, x, y } = pend; pend = null;
    const slots = [...box.children].filter((c) => c.hasAttribute('data-dnd-slot'));
    const from = slots.indexOf(item);
    if (from < 0) return;
    const rects = slots.map((s) => s.getBoundingClientRect());
    const gap = slots.length > 1 ? Math.max(0, rects[1].top - rects[0].bottom) : 8;
    drag = { item, box, slots, rects, from, to: from, x, y, h: rects[from].height + gap, over: false };
    item.classList.add('tt5-lift');
    item.style.transform = 'scale(1.03)';
    slots.forEach((s) => { if (s !== item) s.classList.add('tt5-shift'); });
    trashEl().classList.add('on');
    { try { (window.Proto && window.Proto.haptic ? window.Proto.haptic('medium') : 0); } catch (_) { /* no haptics on web */ } }
  }
  window.addEventListener('pointermove', (e) => {
    if (pend && (Math.abs(e.clientX - pend.x) > 8 || Math.abs(e.clientY - pend.y) > 8)) cancelPend();
    if (!drag) return;
    e.preventDefault();
    const dy = e.clientY - drag.y; const dx = e.clientX - drag.x;
    drag.item.style.transform = `translate(${dx * 0.15}px,${dy}px) scale(1.03)`;
    const tr = trashEl().getBoundingClientRect();
    drag.over = e.clientY > tr.top - 10;
    trashEl().classList.toggle('hot', drag.over);
    // where would it land: count slot midpoints the pointer has passed
    const mid = drag.rects[drag.from].top + drag.rects[drag.from].height / 2 + dy;
    let to = drag.from;
    drag.rects.forEach((r, i) => { const m = r.top + r.height / 2; if (i < drag.from && mid < m) to = Math.min(to, i); if (i > drag.from && mid > m) to = Math.max(to, i); });
    if (drag.over) to = drag.from;
    drag.to = to;
    drag.slots.forEach((s, i) => {
      if (s === drag.item) return;
      let off = 0;
      if (drag.from < to && i > drag.from && i <= to) off = -drag.h;
      if (drag.from > to && i < drag.from && i >= to) off = drag.h;
      s.style.transform = off ? `translateY(${off}px)` : '';
    });
  }, { passive: false });
  document.addEventListener('touchmove', (e) => { if (drag) e.preventDefault(); }, { passive: false });
  function end() {
    cancelPend();
    if (!drag) return;
    const d = drag; drag = null;
    suppressClick = true; setTimeout(() => { suppressClick = false; }, 60);
    trashEl().classList.remove('on', 'hot');
    d.slots.forEach((s) => { s.style.transform = ''; s.classList.remove('tt5-shift'); });
    d.item.classList.remove('tt5-lift'); d.item.style.transform = '';
    const group = d.box.getAttribute('data-dnd');
    const idx = (el) => +el.getAttribute('data-dnd-slot');
    const ev = { group, from: idx(d.slots[d.from]), to: idx(d.slots[d.to]), del: d.over };
    if (!ev.del && ev.from === ev.to) return;
    handlers.forEach(([prefix, fn]) => {
      if (group.indexOf(prefix) !== 0) return;
      const undo = fn(ev);
      if (ev.del && typeof undo === 'function') showUndo('已删除', undo);
    });
  }
  window.addEventListener('pointerup', end);
  window.addEventListener('pointercancel', end);
  document.addEventListener('click', (e) => { if (suppressClick) { e.stopPropagation(); e.preventDefault(); } }, true);
  document.addEventListener('contextmenu', (e) => { if (e.target.closest && e.target.closest('[data-dnd-grab]')) e.preventDefault(); });

  /* auto-growing textareas: text is never cut off */
  const grow = (t) => { t.style.height = 'auto'; t.style.height = t.scrollHeight + 'px'; };
  document.addEventListener('input', (e) => { if (e.target.classList && e.target.classList.contains('tt5-auto')) grow(e.target); });
  const sizeAll = (root) => root.querySelectorAll && root.querySelectorAll('textarea.tt5-auto').forEach(grow);
  const mo = new MutationObserver((ms) => ms.forEach((m) => m.addedNodes.forEach((n) => { if (n.nodeType === 1) requestAnimationFrame(() => sizeAll(n)); })));
  const boot = () => { const ph = phone(); if (ph) mo.observe(ph, { childList: true, subtree: true }); else setTimeout(boot, 50); };
  boot();
  tt.grow = sizeAll;
})(window.Proto);

/* ---------- owner review 5 · styles for the reworked publish flow (iOS 26 sheet header, story editor, picker, map) ---------- */
(function (P) {
  'use strict';
  P.tt.css('review5', `
/* iOS 26 sheet header: glass ✕ on the left, blue ✓ on the right, centred title */
body .topic-template-fabu-sheethd,body .topic-template-pt-eh,body .roam-journey-sheethd{display:grid;grid-template-columns:52px 1fr 52px;align-items:center;gap:6px;min-height:48px;padding:2px 14px 14px}
body .topic-template-fabu-sheethd>:first-child,body .topic-template-pt-eh>:first-child{justify-self:start}
body .topic-template-fabu-sheethd>:last-child,body .topic-template-pt-eh>:last-child{justify-self:end}
body .topic-template-fabu-sheethd>b,body .topic-template-pt-eh>b{text-align:center;max-width:none;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;font:600 17px var(--sysd)}
body .topic-template-fabu-sheethd>.tt-nb{grid-column:3;justify-self:end;font-size:15px;padding:0 4px}
body .tt-gx,body .tt-gc,body .topic-template-pt-eh .tt-gx,body .topic-template-pt-eh .tt-gc{width:40px;height:40px;min-width:40px;padding:0;border-radius:50%;display:grid;place-items:center;border:.5px solid rgba(255,255,255,.16);
  background:rgba(255,255,255,.12);backdrop-filter:blur(20px) saturate(170%);-webkit-backdrop-filter:blur(20px) saturate(170%);color:var(--ink);cursor:pointer;
  box-shadow:inset 0 1px 0 rgba(255,255,255,.14);transition:transform .25s cubic-bezier(.3,1.4,.5,1),background .2s}
body .tt-gc,body .topic-template-pt-eh .tt-gc{background:#0A84FF;border-color:rgba(255,255,255,.22);color:#fff}
body .tt-gc[aria-disabled="true"]{background:rgba(10,132,255,.35);color:rgba(255,255,255,.6)}
body .tt-gx:active,body .tt-gc:active{transform:scale(.88)}
body .tt-gx svg,body .tt-gc svg{width:17px;height:17px}

/* story editor: text on the background, cards only for media / game / branch, generous spacing */
body .tt5-story{padding-bottom:120px}
body .tt5-meta{display:flex;align-items:center;justify-content:space-between;margin:0 20px 10px;font-size:13px;color:var(--ink3)}
body .tt5-meta em{font-style:normal;color:#FFB340}
body .tt5-pv{display:inline-flex;align-items:center;gap:5px;height:32px;padding:0 12px;border-radius:16px;border:0;background:rgba(255,255,255,.1);color:var(--ink);font:500 13px var(--sys);cursor:pointer}
body .tt5-add{margin:0 8px 18px;border-bottom:0;padding:4px 8px 8px;justify-content:space-between}
body .tt5-add button{width:auto;flex:1 0 54px;font-size:12px;gap:6px;padding:8px 0}
body .tt5-cover{display:flex;align-items:center;justify-content:center;width:calc(100% - 40px);margin:0 20px 22px;height:180px;border-radius:22px;border:0;background:rgba(255,255,255,.06) center/cover;color:var(--ink2);font:500 15px var(--sys);cursor:pointer;position:relative;overflow:hidden}
body .tt5-cover span{display:flex;align-items:center;gap:8px}
body .tt5-cover em{position:absolute;left:12px;top:12px;font:600 12px var(--sys);font-style:normal;padding:4px 9px;border-radius:9px;background:rgba(0,0,0,.45);backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px);color:#fff}
body .tt5-title{display:block;width:calc(100% - 40px);margin:0 20px 10px;background:none;border:0;outline:none;color:var(--ink);font:700 26px/1.25 var(--sysd);padding:0}
body .tt5-lead,body .tt5-tx textarea,body .tt5-end textarea{display:block;width:100%;background:none;border:0;outline:none;color:var(--ink);font:17px/1.75 var(--sys);padding:0;min-height:30px}
body .tt5-lead{width:calc(100% - 40px);margin:0 20px 26px;color:var(--ink2)}
body .tt5-blocks{display:flex;flex-direction:column;gap:22px;margin:0 20px}
body .tt5-tx{padding:2px 0}
body .tt5-bk{border-radius:18px;background:rgba(255,255,255,.07);border:.5px solid rgba(255,255,255,.08);padding:14px;cursor:grab}
body .tt5-bk .lb{font:600 12px var(--sys);color:var(--ink3);letter-spacing:.5px;margin-bottom:10px}
body .tt5-bk.t-divider{background:none;border:0;padding:10px 0}
body .tt5-bk.t-divider .lb{display:none}
body .tt5-bk .dv{height:2px;background:repeating-linear-gradient(90deg,rgba(255,255,255,.35) 0 8px,transparent 8px 16px)}
body .tt5-bk .im{height:190px;border-radius:12px;background:center/cover #222}
body .tt5-bk .cap{margin-top:10px;font-size:14px;color:var(--ink2);line-height:1.5;min-height:22px}
body .tt5-bk .au{display:flex;align-items:center;gap:10px}
body .tt5-bk .au .pl{width:40px;height:40px;border-radius:50%;border:0;background:#F8F8F8;color:#0A0A0A;display:grid;place-items:center;cursor:pointer;flex:0 0 auto}
body .tt5-bk .au .wv{flex:1;display:flex;align-items:center;gap:3px;height:26px;overflow:hidden}
body .tt5-bk .au .wv i{flex:1;max-width:4px;border-radius:2px;background:rgba(255,255,255,.4)}
body .tt5-bk .au .tm,body .tt5-bk .nm{font-size:12.5px;color:var(--ink3)}
body .tt5-bk .nm{margin-top:8px}
body .tt5-bk .q{font:600 16px var(--sysd);margin-bottom:10px}
body .tt5-bk .ops{display:flex;flex-direction:column;gap:8px}
body .tt5-bk .ops span{padding:11px 14px;border-radius:12px;background:rgba(255,255,255,.08);font-size:15px}
body .tt5-bk .gm{display:flex;align-items:center;gap:12px;cursor:pointer}
body .tt5-bk .gm img{width:52px;height:52px;border-radius:12px;object-fit:cover}
body .tt5-bk .gm div{flex:1;min-width:0}
body .tt5-bk .gm b{display:block;font:600 16px var(--sysd)}
body .tt5-bk .gm span{display:block;font-size:13px;color:var(--ink3);margin-top:2px}
body .tt5-more{display:flex;align-items:center;gap:6px;margin:22px 20px 0;height:44px;padding:0;border:0;background:none;color:#0A84FF;font:500 15px var(--sys);cursor:pointer}
body .tt5-end{margin:26px 20px 0;padding-top:20px;border-top:.5px solid rgba(255,255,255,.1)}
body .tt5-end span{display:block;font:600 12px var(--sys);color:var(--ink3);letter-spacing:.5px;margin-bottom:8px}
body .tt5-hint{display:flex;align-items:center;gap:6px;margin:28px 20px 0;font-size:12.5px;color:var(--ink3)}

/* cast sheet: rows reorder by long-press; identity rows never clip text */
body textarea.topic-template-fabu-in.tt5-auto{min-height:48px;line-height:1.45;white-space:pre-wrap}
body .tt5-ident{display:flex;gap:10px;align-items:flex-start;margin-bottom:12px;border-radius:14px;cursor:grab}
body .tt5-ident .gr{flex:0 0 22px;height:48px;display:grid;place-items:center;color:var(--ink3)}
body .tt5-ident .f{flex:1;min-width:0;display:flex;flex-direction:column;gap:8px}
body .tt5-ident .f>*{width:100%}
body .tt5-ident textarea{min-height:46px;line-height:1.45}
body .tt5-role{cursor:grab;gap:12px}
body .tt5-role>svg{opacity:.4;flex:0 0 auto}
body .topic-template-fabu-node[data-dnd-grab],body .topic-template-fabu-ch[data-dnd-grab]{cursor:grab}

/* picture picker */
body .tt5-src{display:flex;gap:4px;margin:0 16px 14px;padding:3px;border-radius:10px;background:rgba(118,118,128,.24)}
body .tt5-src button{flex:1;height:32px;border:0;border-radius:8px;background:none;color:var(--ink);font:500 14px var(--sys);cursor:pointer}
body .tt5-src button.on{background:#636366;font-weight:600}
body .tt5-pick-note{margin:0 16px 12px;font-size:13px;color:var(--ink3)}
body .tt5-pv-img{margin:0 16px 14px;height:180px;border-radius:16px;background:center/cover;position:relative;overflow:hidden;animation:tt5in .4s cubic-bezier(.3,1.3,.5,1)}
body .tt5-pv-img span{position:absolute;left:10px;bottom:10px;font:600 12.5px var(--sys);padding:5px 10px;border-radius:10px;background:rgba(0,0,0,.5);backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px)}
body .tt5-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:3px;margin:0 16px}
body .tt5-grid button{aspect-ratio:1;border:0;padding:0;background:center/cover #222;position:relative;cursor:pointer;border-radius:4px}
body .tt5-grid button i{position:absolute;right:6px;top:6px;width:22px;height:22px;border-radius:50%;border:1.5px solid #fff;background:rgba(0,0,0,.25);display:grid;place-items:center}
body .tt5-grid button.on i{background:#0A84FF;border-color:#0A84FF}
body .tt5-grid button.on{outline:3px solid #0A84FF;outline-offset:-3px}
@keyframes tt5in{from{opacity:0;transform:scale(.94)}to{opacity:1;transform:none}}

/* 地图模式 — its own full-screen page */
body .screen.tt5-mapscreen{overflow:hidden}
body .tt5-map{position:absolute;inset:0;z-index:0;touch-action:none}
body .tt5-map .bg{position:absolute;inset:0;background:center/cover no-repeat #0d1220;filter:brightness(1.5) contrast(1.1)}
body .tt5-map .bg::after{content:"";position:absolute;inset:0;background:linear-gradient(rgba(10,10,12,.55),transparent 22%,transparent 70%,rgba(10,10,12,.6))}
body .tt5-map .ln{position:absolute;inset:0;width:100%;height:100%;pointer-events:none}
body .tt5-pin{position:absolute;width:36px;height:36px;margin:-18px 0 0 -18px;border-radius:50%;border:2.5px solid #fff;background:#1c1c1e;color:#fff;font:800 14px var(--sysd);display:grid;place-items:center;cursor:grab;box-shadow:0 6px 16px rgba(0,0,0,.45);transition:transform .3s cubic-bezier(.3,1.4,.5,1),background .2s;touch-action:none}
body .tt5-pin.on{background:#FF8A3D;color:#111;transform:scale(1.15)}
body .tt5-pin.lift{transform:scale(1.3);cursor:grabbing;transition:none}
body .tt5-mbot{position:absolute;left:12px;right:12px;bottom:28px}
body .tt5-mcard{display:flex;align-items:center;gap:12px;padding:14px;border-radius:24px;background:rgba(30,30,34,.62);backdrop-filter:blur(30px) saturate(170%);-webkit-backdrop-filter:blur(30px) saturate(170%);border:.5px solid rgba(255,255,255,.16);animation:tt5in .4s cubic-bezier(.3,1.3,.5,1)}
body .tt5-mcard .no{width:36px;height:36px;border-radius:50%;background:#FF8A3D;color:#111;font:800 15px var(--sysd);display:grid;place-items:center;flex:0 0 auto}
body .tt5-mcard .tx{flex:1;min-width:0}
body .tt5-mcard b{display:block;font:600 17px var(--sysd)}
body .tt5-mcard span{display:block;font-size:13px;color:var(--ink2);margin-top:2px}
body .tt5-fab{position:absolute;right:16px;bottom:128px;width:56px;height:56px;border-radius:28px;border:0;background:#F8F8F8;color:#0A0A0A;display:grid;place-items:center;box-shadow:0 10px 26px rgba(0,0,0,.45);cursor:pointer}
body .tt5-mhint{position:absolute;left:0;right:0;top:112px;text-align:center;font-size:12.5px;color:rgba(255,255,255,.75);margin:0;pointer-events:none}
`);
})(window.Proto);
