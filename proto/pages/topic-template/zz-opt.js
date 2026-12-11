/* Lane topic-template · optimisation pass (owner: "complete all the optimizations").
   Loaded last in this folder; wraps existing pages instead of rewriting them.
   1. Wizard ↔ full chapter editor: opened from the guide, the editor's bottom button becomes 完成编辑 and returns to step 3.
   2. Cover upload: 相册 / 拍照 / 图库 → photo grid → 3:4 crop preview (zoom) → ✓.
   3. Dates & times: iOS-style inline calendar + hour/minute wheels in a sheet (wizard dates and ticket sale windows).
   4. topic-preview: the theme-entry layout (full-bleed photo, chapter deck, dots, big title, two CTAs).
   5. topic-detail: 我的旅程 strip (门票 → topic-tickets, 游玩记录 → read-only run report), share poster hook, 文字大小.
   6. Accessibility: Dynamic Type scaling for every lane font size (min 12px), labels on image-only controls and route pins,
      text next to colour-only status, readable captions over photos, Reduce Motion cross-fade for the story flip. */
(function (P) {
  'use strict';
  const tt = P.tt; const D = P.data.tt; const { esc } = P; const I = P.icon;
  if (!tt) return;
  const at = (o) => P.ui.attrs(o);
  const reduced = () => window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  const curState = () => { const m = location.hash.match(/state=([\w-]+)/); return m ? m[1] : 'normal'; };
  const pad = (n) => String(n).padStart(2, '0');

  /* ---------------------------------------------------------------- 6a. Dynamic Type for lane CSS */
  const scaleCss = (text) => text
    .replace(/font-size:\s*(\d+(?:\.\d+)?)px/g, (m, n) => `font-size:calc(${Math.max(12, +n)}px * var(--dt,1))`)
    .replace(/(font:\s*(?:italic\s+)?(?:\d{3}|bold|normal|[a-z-]+)?\s*)(\d+(?:\.\d+)?)px(\/[\d.]+)?/g, (m, pre, n, lh) => `${pre}calc(${Math.max(12, +n)}px * var(--dt,1))${lh || ''}`);
  const rescale = (el) => { if (!el || el.dataset.dt) return; el.textContent = scaleCss(el.textContent); el.dataset.dt = '1'; };
  document.querySelectorAll('style[id^="topic-template-css-"]').forEach(rescale);
  const origCss = tt.css;
  tt.css = function (key, text) { origCss(key, scaleCss(text)); const s = document.getElementById('topic-template-css-' + key); if (s) s.dataset.dt = '1'; };
  try { const v = localStorage.getItem('tt-dt'); if (v) document.documentElement.style.setProperty('--dt', v); } catch (_) { /* storage blocked */ }
  tt.setTextScale = (v) => { document.documentElement.style.setProperty('--dt', String(v)); try { localStorage.setItem('tt-dt', String(v)); } catch (_) { /* ignore */ } };

  tt.css('opt', `
/* 4. topic-preview entry */
body .tto-pv{position:relative;margin-top:-100px}
body .tto-pv .tt-wel{min-height:760px}
body .tto-pv .tto-pv-acts{display:flex;gap:10px;margin-top:14px;width:100%}
body .tto-pv .tto-pv-acts .btn{height:52px;flex:1}
body .tto-pv-info{padding:22px 16px 40px}
body .tto-pv-info .topic-template-tp-info{position:static;opacity:1;transform:none;padding:0}
/* 5. topic-detail journey strip */
body .tto-mine{margin:6px 16px 18px;border-radius:18px;background:rgba(255,255,255,.06);border:.5px solid rgba(255,255,255,.1);overflow:hidden}
body .tto-mine .r{display:flex;align-items:center;gap:12px;padding:13px 14px;cursor:pointer;min-height:56px}
body .tto-mine .r+.r{border-top:.5px solid rgba(255,255,255,.08)}
body .tto-mine .ic{width:34px;height:34px;border-radius:10px;display:grid;place-items:center;flex:0 0 auto}
body .tto-mine .tx{flex:1;min-width:0}
body .tto-mine .tx b{display:block;font:600 calc(15px * var(--dt,1)) var(--sys)}
body .tto-mine .tx span{display:block;font-size:calc(13px * var(--dt,1));color:var(--ink3);line-height:1.35}
body .tto-mine .r:active{background:rgba(255,255,255,.06)}
/* 2. cover picker */
.tto-sh{padding:0 16px 20px}
.tto-hd{display:flex;align-items:center;justify-content:space-between;margin:0 -2px 14px;min-height:40px}
.tto-hd b{font:600 calc(17px * var(--dt,1)) var(--sysd)}
.tto-hd .rx,.tto-hd .ok{width:40px;height:40px;border-radius:20px;border:0;display:grid;place-items:center;cursor:pointer;color:#fff;background:rgba(255,255,255,.12);backdrop-filter:blur(12px);-webkit-backdrop-filter:blur(12px)}
.tto-hd .ok{background:#0A84FF}.tto-hd .ok[disabled]{opacity:.35;pointer-events:none}
.tto-src{display:flex;gap:8px;margin-bottom:12px}
.tto-src button{flex:1;height:40px;border-radius:20px;border:0;background:rgba(255,255,255,.08);color:var(--ink);font:600 calc(14px * var(--dt,1)) var(--sys);cursor:pointer;display:inline-flex;align-items:center;justify-content:center;gap:6px}
.tto-src button.on{background:#F8F8F8;color:#0A0A0A}
.tto-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:4px;border-radius:14px;overflow:hidden}
.tto-grid button{aspect-ratio:1;border:0;padding:0;background:center/cover #222;cursor:pointer;position:relative}
.tto-grid button.on::after{content:"";position:absolute;inset:0;box-shadow:inset 0 0 0 3px #0A84FF}
.tto-grid button.on::before{content:"1";position:absolute;right:6px;top:6px;width:22px;height:22px;border-radius:50%;background:#0A84FF;color:#fff;font:700 12px var(--sys);display:grid;place-items:center;z-index:1}
.tto-cam{height:300px;border-radius:18px;background:#000;display:grid;place-items:center;position:relative;overflow:hidden}
.tto-cam .shutter{position:absolute;bottom:18px;left:50%;transform:translateX(-50%);width:66px;height:66px;border-radius:50%;border:4px solid #fff;background:rgba(255,255,255,.25);cursor:pointer}
.tto-crop{position:relative;margin:0 auto;width:220px;aspect-ratio:3/4;border-radius:18px;overflow:hidden;background:#111;box-shadow:0 0 0 2000px rgba(0,0,0,.0)}
.tto-crop img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;transform-origin:center;transition:transform .15s}
.tto-crop::after{content:"";position:absolute;inset:0;border:1px solid rgba(255,255,255,.6);border-radius:18px;background:linear-gradient(rgba(255,255,255,.25),rgba(255,255,255,.25)) 33.3% 0/1px 100% no-repeat,linear-gradient(rgba(255,255,255,.25),rgba(255,255,255,.25)) 66.6% 0/1px 100% no-repeat,linear-gradient(90deg,rgba(255,255,255,.25),rgba(255,255,255,.25)) 0 33.3%/100% 1px no-repeat,linear-gradient(90deg,rgba(255,255,255,.25),rgba(255,255,255,.25)) 0 66.6%/100% 1px no-repeat;pointer-events:none}
.tto-zoom{display:flex;align-items:center;gap:10px;margin:16px 4px 4px;color:var(--ink3);font-size:calc(13px * var(--dt,1))}
.tto-zoom input{flex:1;accent-color:#0A84FF}
.tto-note{font-size:calc(13px * var(--dt,1));color:var(--ink3);text-align:center;margin:10px 0 0;line-height:1.4}
/* 3. date & time picker */
.tto-cal-h{display:flex;align-items:center;justify-content:space-between;margin:2px 4px 8px}
.tto-cal-h b{font:600 calc(17px * var(--dt,1)) var(--sysd)}
.tto-cal-h .nv{display:flex;gap:6px}
.tto-cal-h .nv button{width:36px;height:36px;border-radius:18px;border:0;background:rgba(255,255,255,.08);color:#0A84FF;cursor:pointer;display:grid;place-items:center}
.tto-cal{display:grid;grid-template-columns:repeat(7,1fr);gap:2px;text-align:center}
.tto-cal .w{font:600 calc(12px * var(--dt,1)) var(--sys);color:var(--ink3);padding:6px 0}
.tto-cal button{height:42px;border:0;border-radius:21px;background:none;color:var(--ink);font:500 calc(17px * var(--dt,1)) var(--sys);cursor:pointer;font-variant-numeric:tabular-nums}
.tto-cal button.today{color:#0A84FF;font-weight:700}
.tto-cal button.on{background:#0A84FF;color:#fff;font-weight:700}
.tto-cal button.past{color:var(--ink3);opacity:.45}
.tto-time{display:flex;align-items:center;justify-content:center;gap:4px;margin:14px 0 6px;position:relative;height:150px}
.tto-time::before{content:"";position:absolute;left:24px;right:24px;top:57px;height:36px;border-radius:10px;background:rgba(255,255,255,.1);pointer-events:none}
.tto-wh{height:150px;width:84px;overflow-y:auto;scroll-snap-type:y mandatory;scrollbar-width:none;-webkit-mask-image:linear-gradient(transparent,#000 30%,#000 70%,transparent);mask-image:linear-gradient(transparent,#000 30%,#000 70%,transparent)}
.tto-wh::-webkit-scrollbar{display:none}
.tto-wh div{height:36px;line-height:36px;text-align:center;scroll-snap-align:center;font:500 calc(21px * var(--dt,1)) var(--sys);font-variant-numeric:tabular-nums;color:var(--ink2)}
.tto-wh .sp{scroll-snap-align:none}
.tto-colon{font:600 22px var(--sys)}
.tto-pick-v{text-align:center;font:600 calc(15px * var(--dt,1)) var(--sys);color:#0A84FF;margin-top:4px}
input.tto-dt{cursor:pointer;caret-color:transparent}
/* 6. contrast + colour-independent status */
body .topic-template-tpd-mcard .cap,body .topic-template-sh-lc .cap{text-shadow:0 1px 8px rgba(0,0,0,.55)}
body .tto-st{display:inline-flex;align-items:center;gap:4px}
/* 6. reduce motion: the story flip cross-fades instead of rotating */
@media (prefers-reduced-motion: reduce){
  body .tt5f{transition:opacity .2s!important}
  body .tt5f .in{transform:none!important;transition:none!important}
  body .tt5f .fc.fr{transition:opacity .25s}
  body .tt5f.open .fc.fr{opacity:0}
  body .tt5f .bk{transform:none!important;opacity:0;transition:opacity .25s}
  body .tt5f.open .bk{opacity:1}
  body .tt5f.open .bk .sc>*{animation:none}
  body .tt-dc{transition:opacity .2s!important}
}
`);

  /* ---------------------------------------------------------------- helpers */
  function wrapBind(id, fn) { const d = P.pages[id]; if (!d) return; const o = d.bind; d.bind = function (root, ctx) { if (o) o(root, ctx); try { fn(root, ctx); } catch (e) { console.error(e); } }; }
  function wrapRender(id, fn) { const d = P.pages[id]; if (!d) return; const o = d.render; d.render = function (ctx) { return fn(o(ctx), ctx); }; }
  const head = (title, okAttr, okDisabled) => `<div class="tto-hd"><button class="rx" data-close aria-label="关闭">${I('xmark', 18)}</button><b>${esc(title)}</b>${okAttr ? `<button class="ok" ${okAttr}${okDisabled ? ' disabled' : ''} aria-label="完成">${I('check', 18)}</button>` : '<span style="width:40px"></span>'}</div>`;
  function a11y(root) {
    root.querySelectorAll('[data-push],[data-ttact],[role="button"],button').forEach((el) => {
      if (el.getAttribute('aria-label') || (el.textContent || '').trim()) return;
      const img = el.querySelector('img[alt]:not([alt=""])');
      const lab = el.dataset.name || el.title || (img && img.alt) || (el.style.backgroundImage ? '图片' : '');
      if (lab) el.setAttribute('aria-label', lab);
    });
    root.querySelectorAll('[class*="pin"]:not([aria-label])').forEach((el) => { const t = (el.textContent || '').trim(); if (el.closest('svg')) return; el.setAttribute('role', el.dataset.push || el.dataset.ttact ? 'button' : 'img'); el.setAttribute('aria-label', t ? '站点 ' + t : '地图标记'); });
    root.querySelectorAll('i.dot,span.dot,.topic-template-xb-dot').forEach((el) => el.setAttribute('aria-hidden', 'true'));
  }
  ['topic-detail', 'topic-preview', 'topic-template-detail', 'template-detail', 'template-shelf', 'topic-tickets', 'publish-topic', 'publish-topic-editor', 'publish-template', 'template-editor', 'publish-map'].forEach((id) => wrapBind(id, (root) => a11y(root)));

  /* ---------------------------------------------------------------- 1. guide ↔ full editor */
  document.addEventListener('click', (e) => {
    const t = e.target.closest && e.target.closest('[data-push="publish-topic-editor"]'); if (!t) return;
    const m = location.hash.match(/^#\/([\w-]+)(?:\?state=([\w-]+))?/);
    tt._editorFrom = m && m[1] === 'publish-topic' ? (m[2] || 'normal') : null;
  }, true);
  wrapBind('publish-topic-editor', (root) => {
    if (!tt._editorFrom) return;
    const back = tt._editorFrom;
    root.querySelectorAll('.topic-template-fabu-bar .btn.primary[data-state]').forEach((b) => {
      b.removeAttribute('data-state'); b.setAttribute('aria-label', '完成编辑，回到发布向导'); b.innerHTML = `完成编辑 ${I('check', 14)}`;
      b.addEventListener('click', (e) => { e.preventDefault(); e.stopPropagation(); tt._editorFrom = null; P.nav.pop(); setTimeout(() => { P.nav.setState(back === 'normal' ? 's3' : back); P.toast('章节与站点已保存'); }, 460); }, true);
    });
  });

  /* ---------------------------------------------------------------- 2. cover picker */
  const PICK = { src: 'album', sel: null, zoom: 1, step: 'grid' };
  const PHOTOS = ['topic-old-movie', 'topic-flavor-tour', 'topic-shanghai-slice', 'topic-fe-night', 'topic-fe-coffee', 'topic-anomaly-coordinate', 'topic-time-pollution', 'topic-life-backup', 'topic-heat-escape', 'topic-fe-tea', 'topic-fe-craft', 'topic-treasure-hunter'].map(tt.cover);
  function coverSheet() {
    if (PICK.step === 'crop') {
      return `<div class="tto-sh" data-tto="cover">${head('调整封面', 'data-tto-a="cover-ok"')}
        <div class="tto-crop"><img src="${PICK.sel}" alt="封面预览" style="transform:scale(${PICK.zoom})"></div>
        <div class="tto-zoom">${I('image', 16)}<input id="tto-zoom" type="range" min="1" max="2" step="0.05" value="${PICK.zoom}" aria-label="缩放" data-tto-zoom>${I('image', 22)}</div>
        <p class="tto-note">3:4 竖图会用在主题卡和详情页顶部。拖动滑块放大，主体放在中间偏下更好看。</p>
        <div style="height:12px"></div><button class="btn secondary" data-tto-a="cover-back">重新选择</button></div>`;
    }
    const src = PICK.src;
    const body = src === 'camera'
      ? `<div class="tto-cam" aria-label="相机取景框"><span class="muted">${I('camera', 28)}</span><button class="shutter" data-tto-a="shoot" aria-label="拍照"></button></div>`
      : `<div class="tto-grid" role="listbox" aria-label="${src === 'album' ? '相册' : '城瘾图库'}">${(src === 'album' ? PHOTOS.slice(0, 9) : PHOTOS.slice(3)).map((p, i) => `<button role="option" aria-selected="${PICK.sel === p}" class="${PICK.sel === p ? 'on' : ''}" style="background-image:url(${p})" data-tto-a="pick" data-v="${esc(p)}" aria-label="${src === 'album' ? '照片' : '图库图片'} ${i + 1}"></button>`).join('')}</div>`;
    return `<div class="tto-sh" data-tto="cover">${head('选择封面', PICK.sel ? 'data-tto-a="cover-next"' : 'data-tto-a="cover-next"', !PICK.sel)}
      <div class="tto-src" role="tablist">${[['album', '相册', 'image'], ['camera', '拍照', 'camera'], ['library', '图库', 'sparkle']].map(([k, t, ic]) => `<button role="tab" aria-selected="${src === k}" class="${src === k ? 'on' : ''}" data-tto-a="src" data-v="${k}">${I(ic, 15)}${t}</button>`).join('')}</div>
      ${body}<p class="tto-note">${src === 'library' ? '城瘾图库里的图片可以免费用于你的主题' : src === 'camera' ? '横着拿手机拍，之后可以裁成竖图' : '选一张，下一步可以调整裁切'}</p></div>`;
  }
  function redrawSheet(html) { const sh = document.getElementById('sheet'); const box = sh && sh.querySelector('[data-tto]'); if (box) box.outerHTML = html; }

  /* ---------------------------------------------------------------- 3. date & time picker */
  const DT = { key: null, y: 2026, m: 11, d: 20, h: 9, mi: 0, vy: 2026, vm: 11 };
  const parse = (v) => { const m = String(v || '').match(/(\d{4})-(\d{1,2})-(\d{1,2})(?:\s+(\d{1,2}):(\d{2}))?/); return m ? { y: +m[1], m: +m[2] - 1, d: +m[3], h: m[4] != null ? +m[4] : 9, mi: m[5] != null ? +m[5] : 0 } : null; };
  const fmt = () => `${DT.y}-${pad(DT.m + 1)}-${pad(DT.d)} ${pad(DT.h)}:${pad(DT.mi)}`;
  function calHtml() {
    const first = new Date(DT.vy, DT.vm, 1).getDay(); const days = new Date(DT.vy, DT.vm + 1, 0).getDate();
    const today = new Date(2026, 11, 12);
    const cells = [];
    for (let i = 0; i < first; i++) cells.push('<span></span>');
    for (let d = 1; d <= days; d++) {
      const isSel = DT.y === DT.vy && DT.m === DT.vm && DT.d === d;
      const dt = new Date(DT.vy, DT.vm, d); const past = dt < today; const isToday = +dt === +today;
      cells.push(`<button class="${isSel ? 'on' : ''}${isToday ? ' today' : ''}${past ? ' past' : ''}" data-tto-a="day" data-v="${d}" aria-label="${DT.vm + 1}月${d}日${isToday ? '，今天' : ''}${past ? '，已过去' : ''}" aria-pressed="${isSel}">${d}</button>`);
    }
    return `<div data-tto-cal><div class="tto-cal-h"><b>${DT.vy} 年 ${DT.vm + 1} 月</b><span class="nv"><button data-tto-a="mon" data-v="-1" aria-label="上个月">${I('back', 16)}</button><button data-tto-a="mon" data-v="1" aria-label="下个月" style="transform:scaleX(-1)">${I('back', 16)}</button></span></div>
      <div class="tto-cal">${['日', '一', '二', '三', '四', '五', '六'].map((w) => `<span class="w">${w}</span>`).join('')}${cells.join('')}</div></div>`;
  }
  function dateSheet() {
    const label = /end|End/.test(DT.key) ? '结束时间' : '开始时间';
    const wheel = (n, step, sel, k) => `<div class="tto-wh" data-tto-wh="${k}" role="listbox" aria-label="${k === 'h' ? '小时' : '分钟'}"><div class="sp"></div><div class="sp"></div>${Array.from({ length: n / step }, (_, i) => `<div role="option" data-v="${i * step}" aria-selected="${i * step === sel}">${pad(i * step)}</div>`).join('')}<div class="sp"></div><div class="sp"></div></div>`;
    return `<div class="tto-sh" data-tto="date">${head(label, 'data-tto-a="date-ok"')}${calHtml()}
      <div class="tto-time">${wheel(24, 1, DT.h, 'h')}<span class="tto-colon">:</span>${wheel(60, 5, DT.mi - (DT.mi % 5), 'mi')}</div>
      <div class="tto-pick-v" data-tto-v>${fmt()}</div></div>`;
  }
  function bindWheels() {
    const sh = document.getElementById('sheet'); if (!sh) return;
    sh.querySelectorAll('[data-tto-wh]').forEach((w) => {
      const k = w.dataset.ttoWh; const items = [...w.querySelectorAll('[data-v]')];
      const idx = Math.max(0, items.findIndex((x) => +x.dataset.v === (k === 'h' ? DT.h : DT.mi - (DT.mi % 5))));
      w.scrollTop = idx * 36;
      let t; w.addEventListener('scroll', () => { clearTimeout(t); t = setTimeout(() => { const i = Math.round(w.scrollTop / 36); const it = items[Math.min(items.length - 1, Math.max(0, i))]; DT[k] = +it.dataset.v; items.forEach((x) => { x.style.color = x === it ? 'var(--ink)' : ''; x.setAttribute('aria-selected', String(x === it)); }); const v = sh.querySelector('[data-tto-v]'); if (v) v.textContent = fmt(); }, 80); }, { passive: true });
      items[idx] && (items[idx].style.color = 'var(--ink)');
    });
  }
  function readKey(key) { const s = tt.pub.getS(); const m = key.match(/^tk\.(\d+)\.(\w+)$/); if (m) { const k = s.tickets[+m[1]]; return k ? k[m[2]] : ''; } if (key.startsWith('dates.')) return s.dates[key.split('.')[1]]; return ''; }
  function writeKey(key, v) { const s = tt.pub.getS(); const m = key.match(/^tk\.(\d+)\.(\w+)$/); if (m) { const k = s.tickets[+m[1]]; if (k) k[m[2]] = v; return; } if (key.startsWith('dates.')) s.dates[key.split('.')[1]] = v; }
  function openDate(key) {
    const cur = parse(readKey(key)) || (key.endsWith('end') || /End/.test(key) ? parse(readKey(key.replace(/end$/, 'start').replace(/End$/, 'Start'))) : null) || { y: 2026, m: 11, d: 20, h: /end|End/.test(key) ? 21 : 9, mi: 0 };
    Object.assign(DT, cur, { key, vy: cur.y, vm: cur.m });
    if (/end|End/.test(key) && !readKey(key) && cur) { DT.d = Math.min(28, DT.d + 7); DT.h = 21; }
    P.openSheet('tto-date');
  }

  /* sheets live on the publish pages */
  ['publish-topic', 'publish-topic-editor'].forEach((id) => { const d = P.pages[id]; if (!d) return; d.sheets = Object.assign({}, d.sheets, { 'tto-cover': () => coverSheet(), 'tto-date': () => ({ html: dateSheet(), full: false }) }); });
  wrapBind('publish-topic', (root) => {
    const up = root.querySelector('.wz-covers .up');
    if (up) { up.removeAttribute('data-toast'); up.setAttribute('aria-label', '上传自己的封面'); up.addEventListener('click', (e) => { e.preventDefault(); e.stopPropagation(); Object.assign(PICK, { step: 'grid', sel: null, zoom: 1, src: 'album' }); P.openSheet('tto-cover'); }, true); }
    root.querySelectorAll('input[data-wzin^="dates."],input[data-wzin$=".saleStart"],input[data-wzin$=".saleEnd"]').forEach((inp) => {
      inp.readOnly = true; inp.classList.add('tto-dt'); inp.setAttribute('aria-haspopup', 'dialog');
      if (!inp.value) inp.placeholder = '点按选择日期和时间';
      const go = (e) => { e.preventDefault(); inp.blur(); openDate(inp.dataset.wzin); };
      inp.addEventListener('click', go); inp.addEventListener('keydown', (e) => { if (e.key === 'Enter' || e.key === ' ') go(e); });
    });
  });
  document.addEventListener('click', (e) => {
    const sh = document.getElementById('sheet'); if (!sh || !sh.contains(e.target)) return;
    const b = e.target.closest('[data-tto-a]'); if (!b) return;
    e.preventDefault(); e.stopPropagation();
    const a = b.dataset.ttoA; const v = b.dataset.v;
    if (a === 'src') { PICK.src = v; redrawSheet(coverSheet()); return; }
    if (a === 'pick') { PICK.sel = v; redrawSheet(coverSheet()); return; }
    if (a === 'shoot') { PICK.sel = PHOTOS[1]; PICK.step = 'crop'; redrawSheet(coverSheet()); return; }
    if (a === 'cover-next') { if (!PICK.sel) return; PICK.step = 'crop'; redrawSheet(coverSheet()); return; }
    if (a === 'cover-back') { PICK.step = 'grid'; redrawSheet(coverSheet()); return; }
    if (a === 'cover-ok') { const s = tt.pub.getS(); s.coverV = PICK.sel; s.coverZoom = PICK.zoom; P.closeOverlays(); setTimeout(() => { P.nav.setState(curState()); P.toast('封面已更新'); }, 280); return; }
    if (a === 'mon') { DT.vm += +v; if (DT.vm < 0) { DT.vm = 11; DT.vy--; } if (DT.vm > 11) { DT.vm = 0; DT.vy++; } const c = sh.querySelector('[data-tto-cal]'); if (c) c.outerHTML = calHtml(); return; }
    if (a === 'day') { DT.y = DT.vy; DT.m = DT.vm; DT.d = +v; const c = sh.querySelector('[data-tto-cal]'); if (c) c.outerHTML = calHtml(); const t = sh.querySelector('[data-tto-v]'); if (t) t.textContent = fmt(); return; }
    if (a === 'date-ok') { writeKey(DT.key, fmt()); P.closeOverlays(); setTimeout(() => P.nav.setState(curState()), 280); }
  }, true);
  document.addEventListener('input', (e) => { const z = e.target.closest && e.target.closest('[data-tto-zoom]'); if (!z) return; PICK.zoom = +z.value; const img = z.closest('[data-tto]').querySelector('.tto-crop img'); if (img) img.style.transform = `scale(${PICK.zoom})`; });
  new MutationObserver(() => { const sh = document.getElementById('sheet'); if (sh && sh.querySelector('[data-tto="date"]') && !sh.querySelector('[data-tto="date"]').dataset.b) { sh.querySelector('[data-tto="date"]').dataset.b = '1'; sh.classList.add('large'); requestAnimationFrame(bindWheels); } })
    .observe(document.getElementById('sheet') || document.body, { childList: true, subtree: true });

  /* ---------------------------------------------------------------- 4. topic-preview → theme-entry layout */
  wrapRender('topic-preview', (html, ctx) => {
    if (ctx.state !== 'normal') return html;
    const box = document.createElement('div'); box.innerHTML = html;
    const title = (box.querySelector('.topic-template-tp-title') || {}).textContent || '主题模板';
    const img = box.querySelector('.topic-template-tp-fc img'); const cover = img ? img.getAttribute('src') : tt.cover('topic-old-movie');
    const info = box.querySelector('.topic-template-tp-info'); const intro = info ? info.querySelector('.topic-template-tp-intro p') : null;
    const btns = [...box.querySelectorAll('.topic-template-tp-cta .btn')].map((b) => b.outerHTML).join('');
    const T = { title, cover, sub: intro ? intro.textContent.split('。')[0] : '', type: '主题模板', city: '上海' };
    const imgs = (D.topicDetail && D.topicDetail.chapterImgs) || [cover];
    return `<div class="tto-pv"><section class="topic-template-tpd-cover tt-wel"><div class="kb" style="background-image:url(${cover})"></div>${tt.welcome(T, D.chapters || [], imgs)}
        <div class="txt tt-wel-txt"><span class="ty">主题模板 · 可直接套用</span><h1>${esc(title)}</h1><p>${esc(T.sub)}</p><div class="tto-pv-acts">${btns}</div></div></section>
      <div class="tto-pv-info">${info ? info.outerHTML : ''}</div></div>`;
  });

  /* ---------------------------------------------------------------- 5. topic-detail additions */
  const RUNS = [
    { when: '12月6日 19:40', mins: 186, stops: '6/6', km: 3.4, result: '通关 · 第 12 名' },
    { when: '11月22日 14:05', mins: 142, stops: '4/6', km: 2.1, result: '中途结束 · 第 2 章' },
  ];
  wrapRender('topic-detail', (html, ctx) => {
    if (!['normal', 'route', 'applied'].includes(ctx.state)) return html;
    const strip = `<div class="tto-mine" role="group" aria-label="我的旅程">
      <div class="r" role="button" tabindex="0"${at({ push: 'topic-tickets', params: ctx.params || {} })} aria-label="我的门票，${ctx.state === 'applied' ? '1 张可用' : '还没有门票'}"><span class="ic" style="background:rgba(255,159,10,.16);color:#FFB340">${I('ticket', 18)}</span><span class="tx"><b>我的门票</b><span>${ctx.state === 'applied' ? '1 张可用 · 90 天内有效' : '还没有门票 · 看看票种和场次'}</span></span>${I('chev', 14)}</div>
      <div class="r" role="button" tabindex="0" data-ttopt="history" aria-label="游玩记录，${RUNS.length} 次"><span class="ic" style="background:rgba(10,132,255,.16);color:#64A8FF">${I('route', 18)}</span><span class="tx"><b>游玩记录 · ${RUNS.length} 次</b><span>最近 ${RUNS[0].when} · ${RUNS[0].result}</span></span>${I('chev', 14)}</div>
      <div class="r" role="button" tabindex="0" data-ttopt="poster" aria-label="生成分享海报"><span class="ic" style="background:rgba(48,209,88,.16);color:#5BE584">${I('share', 18)}</span><span class="tx"><b>分享海报</b><span>带路线缩略图和主题码，好友扫码直达</span></span>${I('chev', 14)}</div></div>`;
    return html.replace('<div class="topic-template-tpd-tabs"', strip + '<div class="topic-template-tpd-tabs"');
  });
  const tdDef = P.pages['topic-detail'];
  if (tdDef) {
    tdDef.sheets = Object.assign({}, tdDef.sheets, {
      'tto-history': () => `<div class="tto-sh">${head('游玩记录')}${RUNS.map((r, i) => `<div class="tto-mine" style="margin:0 0 10px"><div class="r" role="button" tabindex="0"${at({ push: 'journey-report', params: { readonly: 1, run: i } })} aria-label="${esc(r.when)}，${esc(r.result)}，查看战报"><span class="ic" style="background:rgba(255,255,255,.08)">${I(i ? 'clock' : 'medal', 18)}</span><span class="tx"><b>${esc(r.when)}</b><span>${esc(r.result)} · ${r.stops} 站 · ${r.km} 公里 · ${r.mins} 分钟</span></span>${I('chev', 14)}</div></div>`).join('')}<p class="tto-note">战报只读，记录不会因为重玩而被覆盖。</p></div>`,
      'tto-textsize': () => `<div class="tto-sh">${head('文字大小')}<div class="tto-src">${[[1, '标准'], [1.15, '大'], [1.3, '特大']].map(([v, t]) => `<button data-tto-dt="${v}" class="${(+getComputedStyle(document.documentElement).getPropertyValue('--dt') || 1) === v ? 'on' : ''}">${t}</button>`).join('')}</div><p class="tto-note">只影响主题和模板页面；系统的「更大字体」会在 App 里自动生效。</p></div>`,
    });
    const navFn = tdDef.nav;
    tdDef.nav = (ctx) => { const n = typeof navFn === 'function' ? navFn(ctx) : navFn; if (n && n.right && n.right[0] && n.right[0].on && n.right[0].on.asheet) { const it = n.right[0].on.asheet.items; if (!it.some((x) => x.t === '生成海报')) it.splice(1, 0, { t: '生成海报', ttopt: 'poster' }, { t: '游玩记录', sheet: 'tto-history' }, { t: '文字大小', sheet: 'tto-textsize' }); } return n; };
  }
  function poster(root) {
    const t = root && root.querySelector('.tt-wel-txt h1'); const title = t ? t.textContent : (root && root.querySelector('h2') || {}).textContent || '城市主题';
    const kb = root && root.querySelector('.topic-template-tpd-cover .kb'); const img = kb ? (kb.style.backgroundImage.match(/url\(["']?(.*?)["']?\)/) || [])[1] : '';
    if (P.poster) P.poster({ kind: 'topic', title, sub: '上海 · 城市定向 · 3 章', img, code: 'CY-' + (title.length * 7919 % 100000) });
    else P.openSheet('share');
  }
  document.addEventListener('click', (e) => {
    const phone = document.getElementById('phone'); if (!phone || !phone.contains(e.target)) return;
    const b = e.target.closest('[data-ttopt],[data-tto-dt]'); const share = e.target.closest('.topic-template-tpd-sq[aria-label="分享主题"]');
    const screen = e.target.closest('.screen') || [...document.querySelectorAll('#stack > .screen')].pop();
    if (share && P.poster) { e.preventDefault(); e.stopPropagation(); poster(screen); return; }
    if (!b) return;
    e.preventDefault(); e.stopPropagation();
    if (b.dataset.ttoDt) { tt.setTextScale(+b.dataset.ttoDt); b.parentElement.querySelectorAll('button').forEach((x) => x.classList.toggle('on', x === b)); P.toast('文字大小已调整'); return; }
    if (b.dataset.ttopt === 'history') { P.openSheet('tto-history'); return; }
    if (b.dataset.ttopt === 'poster') { P.closeOverlays(); poster([...document.querySelectorAll('#stack > .screen')].pop()); }
  }, true);
  document.addEventListener('keydown', (e) => { const r = e.target.closest && e.target.closest('.tto-mine .r'); if (r && (e.key === 'Enter' || e.key === ' ')) { e.preventDefault(); r.click(); } });

  Object.assign(P.stateNames || {}, { s2: P.stateNames.s2 || '第 2 步' });
})(window.Proto);
if (window.Proto.__dtWrap) window.Proto.__dtWrap('topic-template');
/* AUDIT-2 P1 #14: the wizard's bottom CTA sits on a real scroll-edge bar (dense blur + fade above) so helper text
   scrolling underneath never shows around the buttons. */
(function () {
  const st = document.createElement('style');
  st.textContent = `.wz-bar{background:rgba(14,14,16,.9)!important;backdrop-filter:blur(22px) saturate(150%);-webkit-backdrop-filter:blur(22px) saturate(150%);padding-top:12px!important;border-top:.5px solid rgba(255,255,255,.08)}
.wz-bar::before{content:"";position:absolute;left:0;right:0;bottom:100%;height:32px;background:linear-gradient(rgba(14,14,16,0),rgba(14,14,16,.9));pointer-events:none}
.wz-foot{font-size:13px}`;
  document.head.appendChild(st);
})();
