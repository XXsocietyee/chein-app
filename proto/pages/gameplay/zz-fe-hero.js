/* 自由探索 · tapping a shop tile (owner 12-12, mini-program pages/play/index.wxml .fx-hero / .fx-card3d):
   the tile's photo becomes a thick 3D card that flies from the tile to the top of a full-screen layer, spins once,
   then floats; it can be dragged left/right to turn (back face = the chapter lead). The detail body scrolls up from
   behind the card in staggered rows; once scrolled, the card shrinks away and a compact header (thumb + name) appears.
   Back (top-left) flies the card home into its tile. Replaces the centred scrolling station pop-up. */
(function (P) {
  const css = `
.feh{position:absolute;inset:0;z-index:58;pointer-events:none}
.feh.on{pointer-events:auto}
.feh-bg{position:absolute;inset:0;opacity:0;transition:opacity .35s}
.feh.on .feh-bg{opacity:1}
.feh-bg b{position:absolute;inset:-40px;background:center/cover;filter:blur(34px) saturate(1.25);transform:scale(1.2)}
.feh-bg i{position:absolute;inset:0;background:linear-gradient(180deg,rgba(10,10,12,.35),rgba(10,10,12,.82) 55%,#0A0A0C)}
.feh-back{position:absolute;left:14px;top:58px;z-index:5;opacity:0;transition:opacity .25s .2s}
.feh.on .feh-back{opacity:1}
.feh-hdr{position:absolute;left:64px;right:64px;top:58px;height:44px;z-index:4;display:flex;align-items:center;justify-content:center;gap:10px;opacity:0;transform:translateY(-6px);transition:opacity .2s,transform .3s var(--spring)}
.feh.collapsed .feh-hdr{opacity:1;transform:none}
.feh-hdr img{width:30px;height:30px;border-radius:8px;object-fit:cover}
.feh-hdr b{font:600 15px var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.feh-top{position:absolute;left:0;right:0;top:0;height:118px;z-index:3;pointer-events:none;opacity:0;transition:opacity .25s;background:linear-gradient(rgba(10,10,12,.7),rgba(10,10,12,.4) 60%,rgba(10,10,12,0));backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);-webkit-mask-image:linear-gradient(#000 45%,transparent);mask-image:linear-gradient(#000 45%,transparent)}
.feh.collapsed .feh-top{opacity:1}
.feh-card{position:absolute;z-index:2;perspective:900px;transform-origin:50% 0;transition:opacity .25s}
.feh-float{width:100%;height:100%}
.feh-float.settled{animation:fehFloat 4.2s ease-in-out infinite}
@keyframes fehFloat{0%,100%{transform:translateY(0) rotateZ(0)}50%{transform:translateY(-6px) rotateZ(-.6deg)}}
.feh-3d{position:relative;width:100%;height:100%;transform-style:preserve-3d;transform:rotateY(var(--ry,0deg));transition:transform .5s cubic-bezier(.3,1.25,.5,1);cursor:grab;touch-action:pan-y}
.feh-3d.drag{transition:none}
.feh-face{position:absolute;inset:0;border-radius:22px;overflow:hidden;backface-visibility:hidden;-webkit-backface-visibility:hidden;box-shadow:0 24px 50px rgba(0,0,0,.5)}
.feh-front{background:center/cover}
.feh-back3d{transform:rotateY(180deg);background:linear-gradient(160deg,#2a2236,#141118);padding:22px;display:flex;flex-direction:column;justify-content:center;gap:10px}
.feh-back3d small{font:600 13px var(--sys);color:#B07CFF}
.feh-back3d p{margin:0;font:500 15px/1.6 var(--sys);color:#F2F2F4}
.feh-side{position:absolute;top:6px;bottom:6px;width:10px;background:#3a3340;border-radius:4px}
.feh-side.l{left:-5px;transform:rotateY(-90deg)}.feh-side.r{right:-5px;transform:rotateY(90deg)}
.feh-body{position:absolute;inset:0;z-index:1;overflow-y:auto;scrollbar-width:none;padding:0 18px 60px}
.feh-hold{pointer-events:none}
.feh-in{opacity:0;transform:translateY(18px)}
.feh.on .feh-in{opacity:1;transform:none;transition:opacity .4s calc(.42s + var(--i)*60ms),transform .55s var(--spring) calc(.42s + var(--i)*60ms)}
.feh-ey{font:600 13px var(--sys);color:var(--ink3);margin:18px 0 6px}
.feh-name{font:700 28px/1.2 var(--sysd)}
.feh-st{display:inline-block;margin-top:2px;padding:5px 12px;border-radius:12px;background:rgba(255,159,10,.18);color:#FFB340;font:600 13px var(--sys)}
.feh-hook{margin-top:12px;padding:14px 16px;border-radius:16px;background:rgba(176,124,255,.14);font:15px/1.6 var(--sys)}
.feh-hook small{display:block;font:700 12px var(--sys);color:#C9A4FF;margin-bottom:4px}
.feh-shop{border-radius:22px;background:rgba(255,255,255,.07);overflow:hidden}
.feh-shop .t{display:flex;gap:12px;align-items:center;padding:14px}
.feh-shop .t img{width:52px;height:52px;border-radius:12px;object-fit:cover}
.feh-shop .t b{display:block;font:600 15px var(--sys)}.feh-shop .t span{font-size:13px;color:var(--ink2)}
.feh-shop .t i{display:inline-block;width:7px;height:7px;border-radius:50%;margin-right:6px;vertical-align:1px}
.feh-shop .n{display:flex;align-items:center;gap:8px;padding:13px 14px;border-top:.5px solid rgba(255,255,255,.08);font-size:13px;color:var(--ink2)}
.feh-shop .n em{margin-left:auto;font-style:normal;color:#fff;font-weight:600}
.feh-task{border-radius:22px;background:rgba(255,255,255,.07);padding:16px}
.feh-task b{display:block;font:600 15px var(--sys)}.feh-task span{font-size:13px;color:var(--ink2)}
.feh-opts{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin-top:12px}
.feh-opts button{height:76px;border-radius:16px;border:0;background:rgba(255,255,255,.08);color:#fff;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;font:600 13px var(--sys);cursor:pointer}
.feh-opts button svg{width:22px;height:22px}
.feh-note{font-size:13px;color:var(--ink3);text-align:center;margin:12px 0 4px}
.feh-cta{display:flex;flex-direction:column;gap:10px;margin-top:16px}
.feh-done{display:flex;justify-content:space-between;padding:14px 16px;border-radius:16px;background:rgba(48,209,88,.14);color:#5EE08A;font:600 15px var(--sys)}
.phone.reduce-motion .feh-float.settled{animation:none}`;
  const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st);

  const ICON = { '拍照证明': 'camera', '从相册选': 'image', '扫码到店': 'qr', '选一个答案': 'check', '写下答案': 'pencil', '扫城瘾码': 'qr', '输入编号': 'pencil' };
  let cur = null;

  P.feHero = function (tile, node, opts) {
    const phone = document.getElementById('phone'); if (!tile || !node || cur) return;
    const esc = P.esc, I = P.icon; const done = !!(opts && opts.done);
    const pr = phone.getBoundingClientRect(); const z = pr.width / phone.offsetWidth || 1; const r = tile.getBoundingClientRect();
    const from = { x: (r.left - pr.left) / z, y: (r.top - pr.top) / z, w: r.width / z, h: r.height / z };
    const W = phone.offsetWidth; const cw = Math.round(W * 0.62); const ch = Math.round(cw * 1.18); const to = { x: Math.round((W - cw) / 2), y: 110, w: cw, h: ch };
    const kinds = { photo: ['拍照证明', '从相册选', '扫码到店'], choice: ['选一个答案', '扫码到店', '拍照证明'], answer: ['写下答案', '扫码到店', '拍照证明'], qr: ['扫城瘾码', '拍照证明', '输入编号'] }[node.kind] || ['拍照证明', '从相册选', '扫码到店'];
    const dot = node.open && node.open[1] === 'closed' ? '#8E8E93' : node.open && node.open[1] === 'soon' ? '#FF9F0A' : '#30D158';
    const el = document.createElement('div'); el.className = 'feh'; el.setAttribute('role', 'dialog'); el.setAttribute('aria-modal', 'true'); el.setAttribute('aria-label', node.name);
    el.innerHTML = `<div class="feh-bg"><b style="background-image:url(${node.img})"></b><i></i></div><div class="feh-top"></div>
      <button class="glass-btn feh-back" aria-label="收起，回到商家格">${I('back', 21)}</button>
      <div class="feh-hdr"><img src="${node.img}" alt=""><b>${esc(node.name)}</b></div>
      <div class="feh-card" style="left:${from.x}px;top:${from.y}px;width:${to.w}px;height:${to.h}px"><div class="feh-float"><div class="feh-3d" role="button" aria-label="左右拖可以转动卡片">
        <div class="feh-face feh-front" style="background-image:url(${node.img})"></div>
        <div class="feh-face feh-back3d"><small>${esc(node.chap)}</small><p>${esc(node.hook)}</p></div><i class="feh-side l"></i><i class="feh-side r"></i></div></div></div>
      <div class="feh-body"><div class="feh-hold" style="height:${to.y + to.h + 10}px"></div>
        ${node.crowd && !done ? `<div class="feh-in" style="--i:0"><span class="feh-st">${esc(node.crowd)}</span></div>` : ''}
        <div class="feh-ey feh-in" style="--i:1">${esc(node.chap)} · ${esc(node.dist)}</div>
        <div class="feh-name feh-in" style="--i:1">${esc(node.name)}</div>
        <div class="feh-hook feh-in" style="--i:2"><small>小瘾说</small>${esc(node.hook)}</div>
        <div class="feh-ey feh-in" style="--i:3">店铺</div>
        <div class="feh-shop feh-in" style="--i:3"><div class="t"><img src="${node.img}" alt=""><div style="flex:1;min-width:0"><b>${esc(node.name)}</b><span><i style="background:${done ? '#8E8E93' : dot}"></i>${done ? '已核销' : esc(node.open ? node.open[0] : '营业中')} · 今日 10:00–21:00</span></div>${I('chev', 16)}</div>
          <div class="n" role="button" data-toast="打开地图导航去 ${esc(node.name)}">${I('pin', 16)}<span>${esc(node.dist)} · 步行可达</span><em>导航</em></div></div>
        <div class="feh-ey feh-in" style="--i:4">本店权益</div>
        <div class="feh-task feh-in" style="--i:4"><b>${esc(node.play)}</b><span>持主题卡到店可享 · 每人一次</span></div>
        ${done ? `<div class="feh-in" style="--i:5;margin-top:16px"><div class="feh-done"><span>这一家你已体验</span><span>+1 枚章</span></div></div>`
          : `<div class="feh-ey feh-in" style="--i:5">店里的小任务</div>
        <div class="feh-task feh-in" style="--i:5"><b>${esc(node.game[0])}</b><span>${esc(node.game[1])}</span>
          <div class="feh-opts">${kinds.map((t) => `<button data-fe-do="${node.id}" data-how="${t}">${I(ICON[t] || 'check', 22)}${t}</button>`).join('')}</div></div>
        <div class="feh-note feh-in" style="--i:6">到店后出示核销码给商家扫 · 也可以直接完成上面的小任务</div>
        <div class="feh-cta feh-in" style="--i:6"><button class="rv-btn pri" data-push="citynode-code" data-params='{"poiId":"${node.id}"}'>出示核销码</button></div>`}
      </div>`;
    phone.appendChild(el); cur = el;
    const card = el.querySelector('.feh-card'); const flo = el.querySelector('.feh-float'); const c3 = el.querySelector('.feh-3d'); const body = el.querySelector('.feh-body');
    const reduce = phone.classList.contains('reduce-motion') || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches);
    tile.style.visibility = 'hidden';
    const sx = from.w / to.w;
    // fly from the tile, spin once, land
    card.animate([
      { transform: `translate(0,0) scale(${sx})` },
      { transform: `translate(${to.x - from.x}px,${to.y - from.y}px) scale(1)` },
    ], { duration: reduce ? 1 : 560, easing: 'cubic-bezier(.3,1.15,.4,1)', fill: 'forwards' });
    if (!reduce) c3.animate([{ transform: 'rotateY(0deg)' }, { transform: 'rotateY(360deg)' }], { duration: 900, delay: 120, easing: 'cubic-bezier(.25,.8,.3,1)' });
    requestAnimationFrame(() => el.classList.add('on'));
    setTimeout(() => flo.classList.add('settled'), reduce ? 0 : 1050);
    (window.Proto && window.Proto.haptic ? window.Proto.haptic('light') : 0); // haptic: .impact(light)
    // drag to turn
    let ry = 0, d = null;
    c3.addEventListener('pointerdown', (e) => { d = { x: e.clientX, ry }; c3.classList.add('drag'); c3.setPointerCapture(e.pointerId); });
    c3.addEventListener('pointermove', (e) => { if (!d) return; ry = d.ry + (e.clientX - d.x) * 0.8; c3.style.setProperty('--ry', ry + 'deg'); });
    const up = () => { if (!d) return; d = null; c3.classList.remove('drag'); ry = Math.round(ry / 180) * 180; c3.style.setProperty('--ry', ry + 'deg'); };
    c3.addEventListener('pointerup', up); c3.addEventListener('pointercancel', up);
    // scroll: card recedes, compact header appears
    body.addEventListener('scroll', () => { const y = body.scrollTop; const p = Math.min(1, y / (to.h * 0.8)); card.style.opacity = String(1 - p); flo.style.transform = `translateY(${-y * 0.35}px) scale(${1 - p * 0.25})`; el.classList.toggle('collapsed', y > to.h * 0.6); }, { passive: true });
    const close = () => {
      if (!cur) return; cur = null; el.classList.remove('on'); flo.classList.remove('settled'); body.scrollTop = 0; card.style.opacity = '1'; flo.style.transform = '';
      const r2 = tile.getBoundingClientRect(); const f2 = { x: (r2.left - pr.left) / z, y: (r2.top - pr.top) / z, w: r2.width / z };
      card.getAnimations().forEach((a) => a.cancel());
      card.animate([{ transform: `translate(${to.x - from.x}px,${to.y - from.y}px) scale(1)` }, { transform: `translate(${f2.x - from.x}px,${f2.y - from.y}px) scale(${f2.w / to.w})` }], { duration: reduce ? 1 : 380, easing: 'cubic-bezier(.3,0,.1,1)', fill: 'forwards' })
        .onfinish = () => { tile.style.visibility = ''; el.remove(); };
    };
    el.querySelector('.feh-back').addEventListener('click', close);
    el.addEventListener('click', (e) => { if (e.target.closest('[data-fe-do]')) setTimeout(close, 950); if (e.target.closest('[data-push]')) setTimeout(() => { if (cur === el) { cur = null; tile.style.visibility = ''; el.remove(); } }, 120); });
    P.feHero.close = close;
  };
  // closing the screen also drops the layer
  const pop0 = P.nav.pop; P.nav.pop = function () { if (cur && P.feHero.close) { P.feHero.close(); return; } return pop0.apply(this, arguments); };
})(window.Proto);
