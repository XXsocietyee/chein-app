/* P.poster — generated share posters (gap #10; mini-program pages/play/index.js posters, topic poster with route
   strip + topic code + referral). Loads first in pages/channel (aa-) so every lane can call it:

     P.poster({ kind: 'topic' | 'post' | 'roam' | 'finish' | 'club', title, sub, img, stats: [[value, label]…],
                code: 'CY-7Q2K', route: true|false, who: '探索者', quote: '…' })

   Opens a full-screen cover sheet with the poster (art per kind), a QR + topic code + referral line, a 3-way style
   switch (纸本 / 夜色 / 印章), and 保存到相册 / 分享到… / 发到帖文. */
(function (P) {
  'use strict';
  const esc = P.esc; const I = P.icon;
  const KIND = {
    topic: { tag: '主题', ink: '#C8102E', line: '扫码查看主题，一起走一趟' },
    post: { tag: '帖文', ink: '#0A84FF', line: '扫码在城印看完整帖文' },
    roam: { tag: '漫游', ink: '#30D158', line: '扫码看我点亮的城市' },
    finish: { tag: '通关', ink: '#C8102E', line: '我通关了，扫码来挑战' },
    club: { tag: '俱乐部', ink: '#BF5AF2', line: '扫码加入俱乐部' },
  };
  let cur = null; let style = 0;
  const STYLES = ['纸本', '夜色', '印章'];
  // deterministic pseudo-QR from the code string
  function qr(code, ink) {
    let h = 0; for (const c of code) h = (h * 31 + c.charCodeAt(0)) >>> 0;
    const n = 21; let cells = '';
    const finder = (x, y) => (x < 7 && y < 7) || (x >= n - 7 && y < 7) || (x < 7 && y >= n - 7);
    for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
      let on;
      if (finder(x, y)) { const fx = x >= n - 7 ? x - (n - 7) : x; const fy = y >= n - 7 ? y - (n - 7) : y; on = fx === 0 || fy === 0 || fx === 6 || fy === 6 || (fx >= 2 && fx <= 4 && fy >= 2 && fy <= 4); }
      else { h = (h * 1103515245 + 12345) >>> 0; on = (h >> 16) & 1; }
      if (on) cells += `<rect x="${x}" y="${y}" width="1.02" height="1.02"/>`;
    }
    return `<svg viewBox="0 0 ${n} ${n}" width="78" height="78" fill="${ink}" role="img" aria-label="二维码 ${esc(code)}">${cells}</svg>`;
  }
  function art(o) {
    const k = KIND[o.kind] || KIND.topic;
    const stats = (o.stats || []).slice(0, 4).map(([v, l]) => `<div><b>${esc(v)}</b><span>${esc(l)}</span></div>`).join('');
    const route = o.route ? `<svg class="pst-route" viewBox="0 0 300 60" aria-hidden="true"><path d="M8 48 C 50 10, 90 52, 130 28 S 210 8, 250 34 S 285 40, 292 14" fill="none" stroke="${k.ink}" stroke-width="3" stroke-linecap="round" stroke-dasharray="1 7"/>${[8, 130, 250, 292].map((x, i) => `<circle cx="${x}" cy="${[48, 28, 34, 14][i]}" r="5" fill="${k.ink}"/>`).join('')}</svg>` : '';
    return `<div class="pst pst-s${style}" style="--ink:${k.ink}">
      ${o.img ? `<div class="pst-img" style="background-image:url(${o.img})"></div>` : ''}
      <div class="pst-bd">
        <div class="pst-tag"><span>${k.tag}</span><i>城印 · CITY SEAL</i></div>
        <h2>${esc(o.title || '')}</h2>${o.sub ? `<p class="pst-sub">${esc(o.sub)}</p>` : ''}
        ${o.quote ? `<blockquote>${esc(o.quote)}</blockquote>` : ''}
        ${route}${stats ? `<div class="pst-stats">${stats}</div>` : ''}
        <div class="pst-ft">${qr(o.code || 'CY-0000', style === 1 ? '#F4EFE6' : '#141416')}<div><b>${esc(o.code || 'CY-0000')}</b><span>${esc(k.line)}</span><small>${esc(o.who || P.data.me.name)} 邀请你 · 新人首单立减 10 元</small></div><span class="pst-seal" aria-hidden="true">印</span></div>
      </div></div>`;
  }
  P.sheets = P.sheets || {};
  P.sheets['poster'] = () => ({ cover: true, html: `<div class="pst-wrap"><h4 class="pst-h">分享海报</h4><div class="pst-stage" data-pst>${art(cur)}</div>
    <div class="pst-styles" role="tablist">${STYLES.map((t, i) => `<button role="tab" class="${i === style ? 'sel' : ''}" data-pst-style="${i}">${t}</button>`).join('')}</div>
    <div class="pst-acts"><button data-pst-act="save">${I('down', 20)}<span>保存到相册</span></button><button data-pst-act="share">${I('share', 20)}<span>分享到…</span></button><button data-pst-act="post">${I('pencil', 20)}<span>发到帖文</span></button></div></div>` });
  P.poster = (o) => { cur = Object.assign({ kind: 'topic', title: '', code: 'CY-' + Math.random().toString(36).slice(2, 6).toUpperCase() }, o || {}); style = 0; P.openSheet('poster', false, true); };
  document.addEventListener('click', (e) => {
    const s = e.target.closest('[data-pst-style]'); const a = e.target.closest('[data-pst-act]');
    if (s) { style = +s.dataset.pstStyle; const st = document.querySelector('[data-pst]'); if (st) st.innerHTML = art(cur); document.querySelectorAll('[data-pst-style]').forEach((b) => b.classList.toggle('sel', b === s)); }
    if (a) {
      const k = a.dataset.pstAct;
      if (k === 'save') { a.classList.add('busy'); setTimeout(() => { a.classList.remove('busy'); P.toast('已保存到相册'); }, 700); }
      if (k === 'share') P.openActionSheet({ title: '分享到', items: ['微信好友', '朋友圈', '小红书', '复制链接'].map((t) => ({ t, toast: t === '复制链接' ? '已复制链接' : '已打开' + t })) });
      if (k === 'post') { P.closeOverlays(); P.nav.push('post-compose', { poster: cur.title }); }
    }
  });
  // any [data-poster='{json}'] element opens a poster
  document.addEventListener('click', (e) => { const el = e.target.closest('[data-poster]'); if (!el) return; e.stopPropagation(); try { P.poster(JSON.parse(el.dataset.poster)); } catch (_) { P.poster({ title: el.dataset.poster }); } }, true);
  const css = `
.pst-wrap{display:flex;flex-direction:column;align-items:center;padding:4px 18px 30px;gap:16px}
.pst-h{margin:6px 0 0!important}
.pst-stage{width:100%;display:flex;justify-content:center}
.pst{width:300px;border-radius:20px;overflow:hidden;background:#F4EFE6;color:#141416;box-shadow:0 24px 60px rgba(0,0,0,.5);animation:pstIn .5s cubic-bezier(.3,1.2,.5,1)}
@keyframes pstIn{from{transform:translateY(24px) scale(.94);opacity:0}}
.pst-s1{background:#141416;color:#F4EFE6}.pst-s2{background:#F4EFE6;outline:3px solid var(--ink);outline-offset:-10px}
.pst-img{height:190px;background:center/cover}
.pst-bd{padding:16px 18px 16px}
.pst-tag{display:flex;justify-content:space-between;align-items:center;font:600 11px var(--sys);letter-spacing:.08em}
.pst-tag span{color:#fff;background:var(--ink);padding:3px 8px;border-radius:6px}.pst-tag i{font-style:normal;opacity:.55}
.pst h2{margin:10px 0 4px;font:800 24px/1.2 "Songti SC","New York",Georgia,serif}
.pst-sub{margin:0;font-size:13px;opacity:.7}
.pst blockquote{margin:10px 0 0;font:500 14px/1.5 "Songti SC",Georgia,serif;opacity:.85;border-left:3px solid var(--ink);padding-left:10px}
.pst-route{width:100%;height:60px;margin-top:10px}
.pst-stats{display:flex;margin-top:10px;border-top:1px dashed currentColor;border-bottom:1px dashed currentColor;padding:8px 0;opacity:.9}
.pst-stats div{flex:1;text-align:center}.pst-stats b{display:block;font:800 18px var(--sysd);font-variant-numeric:tabular-nums}.pst-stats span{font-size:10.5px;opacity:.6}
.pst-ft{display:flex;gap:10px;align-items:center;margin-top:12px;position:relative}
.pst-ft svg{background:#fff;padding:4px;border-radius:6px;flex:0 0 auto}.pst-s1 .pst-ft svg{background:transparent}
.pst-ft b{display:block;font:700 15px ui-monospace,Menlo,monospace;letter-spacing:.06em}.pst-ft span{display:block;font-size:12px;opacity:.8}.pst-ft small{display:block;font-size:10.5px;opacity:.55;margin-top:2px}
.pst-seal{position:absolute;right:-4px;bottom:-4px;width:40px;height:40px;border-radius:8px;border:2px solid var(--ink);color:var(--ink);display:grid;place-items:center;font:900 20px "Songti SC",serif;transform:rotate(-12deg);opacity:.85}
.pst-styles{display:flex;gap:8px}
.pst-styles button{height:34px;padding:0 16px;border-radius:17px;border:0;background:rgba(255,255,255,.12);color:var(--ink);font:600 14px var(--sys);cursor:pointer}
.pst-styles button.sel{background:#F8F8F8;color:#0A0A0A}
.pst-acts{display:flex;gap:10px;width:100%}
.pst-acts button{flex:1;min-height:64px;border:0;border-radius:18px;background:rgba(255,255,255,.1);color:var(--ink);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;font:600 12.5px var(--sys);cursor:pointer}
.pst-acts button.busy{opacity:.5}`;
  const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st);
})(window.Proto);
