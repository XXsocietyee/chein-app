/* Bet 3 (owner 12-18): club loop (bet 5 creator pages removed 12-19). Shared helpers for this lane: region switch
   (?region=cn|us, also a box in the review panel), the iOS share sheet with 3:4 / 9:16 exports, add-to-calendar,
   a drawn map, faces. References per page: pages/zz-bets-clubs/REFERENCES.md. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const I = (n, s) => P.icon(n, s);
  const at = (o) => Object.entries(o).map(([k, v]) => ` data-${k}='${typeof v === 'string' ? esc(v) : esc(JSON.stringify(v))}'`).join('');
  const X = P.bcc = { esc, I, at };

  /* ---------- region (cn | us) ---------- */
  const m0 = location.href.match(/[?&]region=(cn|us)\b/);
  let region = m0 ? m0[1] : null;
  X.region = () => region || (document.documentElement.lang === 'en' ? 'us' : 'cn');
  X.cn = () => X.region() === 'cn';
  X.top = () => { const m = location.hash.match(/^#\/([\w-]+)(?:\?state=([\w-]+))?/); return { id: m && m[1], state: (m && m[2]) || 'normal' }; };
  X.setRegion = (r) => {
    region = r;
    document.querySelectorAll('#pp-region [data-region]').forEach((b) => b.classList.toggle('sel', b.dataset.region === r));
    P.closeOverlays(); P.nav.setState(X.top().state);
    P.toast(r === 'cn' ? '地区：中国' : '地区：美国');
  };
  function regionBox() {
    if (document.getElementById('pp-region')) return;
    const lang = document.getElementById('pp-lang'); if (!lang) return;
    const box = document.createElement('div'); box.className = 'box';
    box.innerHTML = `<h2>地区 · Region</h2><div class="states" id="pp-region"><button data-region="cn">中国</button><button data-region="us">美国 US</button></div>`;
    lang.closest('.box').after(box);
    box.addEventListener('click', (e) => { const b = e.target.closest('[data-region]'); if (b) X.setRegion(b.dataset.region); });
    box.querySelectorAll('[data-region]').forEach((b) => b.classList.toggle('sel', b.dataset.region === X.region()));
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', regionBox); else regionBox();

  /* ---------- review panel: NEW · why (which approved bet, adds to or replaces a mini-program page) ---------- */
  function whyBox() {
    const title = document.getElementById('pp-title'); if (!title) return;
    const paint = () => {
      const r = (P.review || {})[X.top().id]; let b = document.getElementById('pp-why');
      const w = r && (r.whyDetail || (r.why && typeof r.why === 'object' ? r.why : null)); // 12-18 integration: r.why is now the one-line string
      if (!w) { if (b) b.remove(); return; }
      if (!b) { b = document.createElement('div'); b.id = 'pp-why'; }
      const anchor = document.getElementById('pp-review') || title; if (anchor.nextSibling !== b) anchor.after(b);
      b.innerHTML = `<b>NEW · why</b><span>${esc(w.bet)}</span><span>${esc(w.rel)}</span>${w.text ? `<small>${esc(w.text)}</small>` : ''}`;
    };
    new MutationObserver(paint).observe(title, { childList: true, characterData: true, subtree: true });
    paint();
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', whyBox); else whyBox();

  /* ---------- several actions on one tap (close the pop-up, then state / sheet / toast) ---------- */
  X.then = (o) => ({ bcthen: o });
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-bcthen]'); if (!b) return;
    let d = {}; try { d = JSON.parse(b.dataset.bcthen); } catch (_) { return; }
    P.closeOverlays();
    setTimeout(() => { if (d.state) P.nav.setState(d.state); if (d.push) P.nav.push(d.push, d.params || {}, d.pstate || 'normal'); if (d.sheet) P.openSheet(d.sheet, false, !!d.cover); if (d.toast) P.toast(d.toast); }, d.sheet ? 340 : 120);
  });

  /* ---------- people ---------- */
  X.AV = ['assets/clubs-b/memoji-1.webp', 'assets/clubs-b/memoji-2.webp', 'assets/clubs-b/memoji-3.webp', 'assets/avatar.jpg', 'assets/clubs-b/d_profile.webp', 'assets/city-camera.jpg', 'assets/flavor-tour.jpg', 'assets/treasure-hunter.jpg'];
  X.PEOPLE = ['阿柚', '老周', '小满', 'Kiki', '夜猫子', '林夏', 'Momo', '周一一', '小鹿', '阿哲', 'Leo', '豆豆'];
  X.faces = (n, more, size) => `<span class="bc-faces" style="--s:${size || 30}px">${X.AV.slice(0, Math.min(n, 6)).map((a) => `<img src="${a}" alt="">`).join('')}${more ? `<span class="more">+${more}</span>` : ''}</span>`;

  /* ---------- share (iOS share sheet, 3:4 and 9:16 exports, no reward for sharing) ---------- */
  let shareCtx = { title: '外滩夜行 · 周五夜游', sub: '外滩夜行俱乐部 · 12月20日 19:30', img: 'assets/fe-night.jpg' };
  X.share = (o) => at({ bcshare: o });
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-bcshare]'); if (!b) return;
    try { shareCtx = Object.assign({}, shareCtx, JSON.parse(b.dataset.bcshare)); } catch (_) { /* keep last */ }
    P.openSheet('bc-share');
  });
  const TARGETS = {
    cn: [['bubble', '微信'], ['sparkle', '朋友圈'], ['heart', '小红书'], ['play', '抖音'], ['camera', '存图']],
    us: [['bubble', 'Messages'], ['camera', 'Instagram'], ['play', 'TikTok'], ['phone', 'WhatsApp'], ['camera', '存图']],
  };
  P.sheets = P.sheets || {};
  P.sheets['bc-share'] = () => {
    const c = shareCtx;
    const card = (r) => `<div class="bc-sc r${r}"><div class="im" style="background-image:url(${c.img})"></div><div class="tx"><b>${esc(c.title)}</b><span>${esc(c.sub)}</span><small>城瘾 · ${r === 34 ? '3:4' : '9:16'}</small></div><span class="qr">${I('qr', 30)}</span></div>`;
    return {
      tall: true, title: '分享', sub: c.title,
      html: `<div class="bc-pad">
        <div class="bc-sc-row" data-bcfmt>${card(34)}${card(916)}</div>
        <div class="bc-fmt">${P.ui.seg(['3:4 图片', '9:16 竖版'], 0)}</div>
        <div class="bc-targets">${TARGETS[X.region()].map(([ic, t]) => `<button${at({ toast: t === '存图' ? '已保存到相册' : (X.cn() ? '正在打开' : 'Opening ') + t })}><span>${I(ic, 24)}</span>${esc(t)}</button>`).join('')}</div>
        <div class="group">${P.ui.cell({ icon: 'share', title: '复制链接', sub: '没装城瘾也能打开，直接在网页里回复', on: { toast: '已复制链接' } })}</div>
        <p class="bc-foot">分享不会获得任何奖励。图片里的二维码打开的是这一页。</p></div>`,
    };
  };

  /* ---------- add to calendar (B: action sheet, ≤ 6 rows) ---------- */
  X.calSheet = (title) => ({ asheet: { title: title || '添加到日历', items: X.cn()
    ? [{ t: 'iOS 日历', toast: '已添加到日历' }, { t: '订阅俱乐部日历', push: 'club-calendar' }, { t: '下载 .ics 文件', toast: '已下载日历文件' }]
    : [{ t: 'Apple 日历', toast: '已添加到日历' }, { t: 'Google 日历', toast: '已打开 Google 日历' }, { t: 'Outlook', toast: '已打开 Outlook' }, { t: '订阅俱乐部日历', push: 'club-calendar' }] } });

  /* ---------- map (drawn, no tiles: works offline / no CDN) ---------- */
  X.map = (o) => {
    o = o || {};
    const pts = o.stops || [];
    const line = pts.length > 1 ? `<polyline points="${pts.map((p) => p.join(',')).join(' ')}" class="ln${o.dash ? ' dash' : ''}"/>` : '';
    const track = o.track ? `<polyline points="${o.track.map((p) => p.join(',')).join(' ')}" class="tk"/>` : '';
    const ring = o.ring ? `<circle cx="${o.ring[0]}" cy="${o.ring[1]}" r="${o.ring[2]}" class="ring"/>` : '';
    const me = o.me ? `<circle cx="${o.me[0]}" cy="${o.me[1]}" r="13" class="me-h"/><circle cx="${o.me[0]}" cy="${o.me[1]}" r="6.5" class="me"/>` : '';
    const pins = pts.map((p, i) => `<g class="pin${o.sel === i ? ' sel' : ''}" transform="translate(${p[0]},${p[1]})"><circle r="13"/><text y="4.5">${i + 1}</text></g>`).join('');
    const pois = (o.pois || []).map((p) => `<g class="poi" transform="translate(${p[0]},${p[1]})"${p[3] ? at(p[3]) : ''}><circle r="7"/><text x="11" y="4">${esc(p[2] || '')}</text></g>`).join('');
    return `<svg class="bc-map${o.cls ? ' ' + o.cls : ''}" viewBox="0 0 400 ${o.h || 300}" preserveAspectRatio="xMidYMid slice" role="img" aria-label="${esc(o.label || '地图')}">
      <rect width="400" height="${o.h || 300}" class="bg"/>
      <path d="M-10 ${(o.h || 300) * 0.62} C 80 ${(o.h || 300) * 0.5}, 150 ${(o.h || 300) * 0.78}, 240 ${(o.h || 300) * 0.6} S 360 ${(o.h || 300) * 0.4}, 420 ${(o.h || 300) * 0.48}" class="river"/>
      <rect x="250" y="30" width="110" height="70" rx="10" class="park"/>
      ${[40, 95, 150, 205, 260, 330].map((x) => `<line x1="${x}" y1="0" x2="${x + 18}" y2="${o.h || 300}" class="st"/>`).join('')}
      ${[50, 120, 190, 250].map((y) => `<line x1="0" y1="${y}" x2="400" y2="${y - 14}" class="st"/>`).join('')}
      ${ring}${track}${line}${pois}${pins}${me}</svg>`;
  };

  /* ---------- small blocks ---------- */
  X.hd = (t, sub) => `<div class="bc-hd"><b>${t}</b>${sub ? `<span>${sub}</span>` : ''}</div>`;
  X.note = (ic, t) => `<div class="bc-note">${I(ic, 16)}<span>${t}</span></div>`;
  X.newBadge = '<span class="bc-new">新</span>';

  const st = document.createElement('style');
  st.textContent = `
#pp-why{margin-top:8px;padding:8px 10px;border-radius:10px;border:1.5px dashed rgba(255,214,10,.6);background:rgba(255,214,10,.08);color:#FFD60A;font-size:12px;line-height:1.45;display:flex;flex-direction:column;gap:2px}
#pp-why b{font-size:11px;letter-spacing:.4px}#pp-why small{color:rgba(255,255,255,.7);font-size:11.5px}
.bc-add{margin:14px 16px;padding:12px 12px 6px;border:1.5px dashed rgba(255,214,10,.55);border-radius:22px;position:relative}
.bc-add-tag{display:inline-block;margin:0 0 10px 2px;padding:2px 8px;border-radius:6px;background:#FFD60A;color:#000;font:700 11px var(--sys)}
.bc-add .group.bc-g{margin:10px 0 6px!important}
.bc-pad{padding:0 16px 16px}
.bc-pad .field{margin:0!important}
.bc-f{display:flex;flex-direction:column;gap:8px}.bc-f>label{font:500 13px var(--sys);color:var(--ink3);margin:0 4px}
.bc-hd{display:flex;align-items:baseline;justify-content:space-between;gap:8px;margin:22px 20px 10px}
.bc-hd b{font:700 20px var(--sysd)}.bc-hd span{color:var(--ink3);font-size:14px}
.bc-note{display:flex;gap:8px;align-items:flex-start;margin:10px 20px 0;color:var(--ink3);font-size:13px;line-height:1.45}
.bc-note svg{flex:0 0 auto;margin-top:1px}
.bc-foot{color:#8E8E93;font-size:12px;line-height:1.45;text-align:center;margin:12px 8px 0}
.bc-new{display:inline-block;margin-left:6px;padding:1px 6px;border-radius:8px;background:rgba(10,132,255,.2);color:#64B5FF;font:600 11px var(--sys);vertical-align:2px}
.bc-faces{display:inline-flex;align-items:center}
.bc-faces img,.bc-faces .more{width:var(--s);height:var(--s);border-radius:50%;object-fit:cover;border:2px solid var(--bg);margin-left:calc(var(--s) * -.28);background:#2C2C2E}
.bc-faces img:first-child{margin-left:0}
.bc-faces .more{display:grid;place-items:center;font:600 11px var(--sys);color:var(--ink2)}
.bc-sc-row{display:flex;gap:12px;justify-content:center;align-items:flex-end;margin:4px 0 14px}
.bc-sc{position:relative;border-radius:16px;overflow:hidden;background:#1C1C1E;display:flex;flex-direction:column;transition:transform .35s var(--spring),opacity .25s}
.bc-sc.r34{width:150px;height:200px}.bc-sc.r916{width:112px;height:200px}
.bc-sc .im{flex:1;background:center/cover}
.bc-sc .tx{padding:8px 10px 10px;display:flex;flex-direction:column;gap:2px}
.bc-sc .tx b{font-size:12px;line-height:1.25}.bc-sc .tx span,.bc-sc .tx small{font-size:9.5px;color:#8E8E93}
.bc-sc .qr{position:absolute;right:8px;bottom:8px;width:34px;height:34px;border-radius:7px;background:#fff;color:#000;display:grid;place-items:center}
.bc-sc-row[data-f="1"] .r34,.bc-sc-row:not([data-f="1"]) .r916{opacity:.45;transform:scale(.94)}
.bc-fmt{margin:0 0 16px}
.bc-targets{display:flex;justify-content:space-between;margin:0 2px 16px}
.bc-targets button{display:flex;flex-direction:column;align-items:center;gap:6px;background:none;border:0;color:var(--ink2);font-size:12px;cursor:pointer;width:62px}
.bc-targets button span{width:54px;height:54px;border-radius:16px;background:#2C2C2E;display:grid;place-items:center;color:#fff}
.bc-map{display:block;width:100%;height:100%}
.bc-map .bg{fill:#14161A}.bc-map .river{fill:none;stroke:#1C3448;stroke-width:26;stroke-linecap:round}
.bc-map .park{fill:#18261D}.bc-map .st{stroke:#23272E;stroke-width:5}
.bc-map .ln{fill:none;stroke:#fff;stroke-width:4;stroke-linejoin:round;stroke-linecap:round}
.bc-map .ln.dash{stroke-dasharray:2 9}
.bc-map .tk{fill:none;stroke:#30D158;stroke-width:4.5;stroke-linejoin:round;stroke-linecap:round}
.bc-map .ring{fill:rgba(48,209,88,.12);stroke:rgba(48,209,88,.6);stroke-width:1.5;stroke-dasharray:4 4}
.bc-map .me{fill:#0A84FF;stroke:#fff;stroke-width:2.5}.bc-map .me-h{fill:rgba(10,132,255,.22)}
.bc-map .pin circle{fill:#fff;stroke:#000;stroke-width:2}.bc-map .pin text{font:700 12px var(--sys);fill:#000;text-anchor:middle}
.bc-map .pin.sel circle{fill:#FFD60A}
.bc-map .poi{cursor:pointer}.bc-map .poi circle{fill:#3A3A3C;stroke:#8E8E93;stroke-width:1.5}.bc-map .poi text{font:500 11px var(--sys);fill:#C7C7CC}
@media (prefers-reduced-motion: reduce){.bc-sc{transition:none}}
`;
  document.head.appendChild(st);
  // 3:4 / 9:16 preview follows the segmented control inside the share sheet
  document.addEventListener('click', (e) => {
    const b = e.target.closest('.sheet .bc-fmt [data-seg] button'); if (!b) return;
    const row = b.closest('.sheet').querySelector('[data-bcfmt]'); if (row) row.dataset.f = b.dataset.p;
  });
})(window.Proto);
