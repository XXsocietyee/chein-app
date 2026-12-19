/* Bets 1 + 4 (owner 12-18): fair stamp passport with seasonal sets, and recaps (per game, weekly crew diary,
   year in review). References per page: pages/bets-passport/REFERENCES.md. Shared here: data, the ink seal
   (onb-stamp look), region switch (?region=cn|us), the share sheet (9:16 / 3:4 export, system share targets per
   region), the location-history consent sheet, and the story engine (Spotify Wrapped stories). */
(function (P) {
  'use strict';
  const esc = P.esc;
  const at = (o) => P.ui.attrs(o);
  const BP = (P.bp = {});
  BP.at = at;
  const reg = (location.href.match(/[?&#]region=(cn|us)\b/) || [])[1];
  BP.region = () => reg || (P.lang && P.lang() === 'en' ? 'us' : 'cn');
  BP.reduced = () => window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches;
  BP.AREA1 = '护照 2.0 · 季节印章';
  BP.AREA4 = '回顾 · 故事';

  /* ---------------- data ---------------- */
  const M = (name, c1, c2) => ({ name, c1, c2 });
  BP.set = {
    id: 'winter-old', name: '冬季·老城', city: '上海', total: 12, from: '12月1日', to: '2月28日', left: '还剩 72 天', limited: true,
    reward: { total: 500, left: 123, no: 378 },
    stamps: [
      { g: '园', name: '豫园', at: '豫园站', got: '12月10日 15:42', people: '2,318', m: Object.assign(M('绿波廊', '#1F6E5A', '#C9A227'), { got: '12月14日' }) },
      { g: '庙', name: '城隍庙', at: '城隍庙站', got: '12月10日 16:05', people: '2,904', m: M('南翔馒头店', '#8E3B2F', '#E2B34A') },
      { g: '门', name: '老西门', at: '老西门站', got: '12月11日 19:20', people: '1,207', m: null },
      { g: '文', name: '文庙', at: '文庙站', got: '12月11日 19:48', people: '986', m: Object.assign(M('文庙旧书市', '#33415C', '#D9B26F'), { got: '12月11日' }) },
      { g: '渡', name: '董家渡', at: '董家渡站', got: '12月13日 10:12', people: '642', m: null },
      { g: '铺', name: '十六铺', at: '十六铺码头站', got: '12月13日 11:30', people: '1,530', m: M('老码头咖啡', '#3D2B1F', '#C8955A') },
      { g: '浜', name: '方浜中路', at: '方浜中路站', got: '12月14日 14:02', people: '1,118', m: null },
      { g: '南', name: '小南门', at: '小南门站', got: '12月14日 15:10', people: '701', m: null },
      { g: '阁', name: '大境阁', at: '大境阁站', got: '12月16日 18:44', people: '455', m: M('大境茶室', '#2E4A3A', '#B7C77A') },
      { g: '香', name: '露香园', at: '露香园站', got: null, people: '389', m: null },
      { g: '乔', name: '乔家路', at: '乔家路站', got: null, people: '512', m: M('乔家栅点心', '#7A2E3B', '#E7C07A') },
      { g: '书', name: '书隐楼', at: '书隐楼站', got: null, people: '274', m: null },
    ],
    hidden: { g: '雪', name: '夜雪·九曲桥', hint: '下雪的夜里，去九曲桥走一走', people: '37' },
    shops: [
      { name: '城隍庙文创店', addr: '方浜中路 249 号', hours: '10:00 – 21:00', dist: '320 米', left: 41 },
      { name: '老码头咖啡', addr: '中山南路 505 弄 2 号', hours: '09:00 – 22:00', dist: '1.1 公里', left: 52 },
      { name: '文庙旧书市', addr: '文庙路 215 号', hours: '周日 07:30 – 16:00', dist: '1.4 公里', left: 30 },
    ],
  };
  BP.sets = [
    { id: 'winter-old', name: '冬季·老城', got: 9, total: 12, kind: 'limited', when: '12月1日 – 2月28日 · 还剩 72 天', glyph: '园', tone: '#C8102E', hidden: true },
    { id: 'xmas-bund', name: '圣诞颂歌·外滩', got: 4, total: 6, kind: 'limited', when: '12月12日 – 12月26日 · 还剩 8 天', glyph: '颂', tone: '#2F7D4F', hidden: false },
    { id: 'bund-arch', name: '外滩万国建筑', got: 8, total: 8, kind: 'always', when: '常驻 · 已集齐', glyph: '滩', tone: '#B08A2E', hidden: true, done: true },
    { id: 'suzhou-creek', name: '苏州河十八湾', got: 3, total: 18, kind: 'always', when: '常驻', glyph: '河', tone: '#4E6BB0' },
    { id: 'wukang', name: '武康路', got: 0, total: 10, kind: 'always', when: '常驻', glyph: '武', tone: '#7A5BA6' },
    { id: 'autumn-plane', name: '秋季·梧桐', got: 7, total: 10, kind: 'ended', when: '已结束 · 11月30日', glyph: '梧', tone: '#9A6B2E' },
  ];
  BP.crew = {
    club: { name: '外滩夜行俱乐部', n: 23, people: [['林夕', 'assets/roam-journey/memoji-1.png'], ['阿哲', 'assets/roam-journey/memoji-2.png'], ['小满', 'assets/roam-journey/memoji-3.png'], ['我', 'assets/avatar.jpg'], ['周周', '']] },
    friends: { name: '周末小队', n: 4, people: [['我', 'assets/avatar.jpg'], ['阿哲', 'assets/roam-journey/memoji-2.png'], ['桃子', ''], ['老K', '']] },
  };
  BP.photos = ['assets/fe-night.jpg', 'assets/gameplay/xm-sh-rockbund.jpg', 'assets/shanghai-slice.jpg', 'assets/gameplay/xm-sh.jpg', 'assets/flavor-tour.jpg', 'assets/city-camera.jpg', 'assets/gameplay/xm-sh-peninsula.jpg', 'assets/midlife-day.jpg', 'assets/treasure-hunter.jpg'];

  /* ---------------- artwork ---------------- */
  // kind: 'base' (red ink, free) | 'merchant' (merchant colours) | 'empty' (not yet) | 'hidden' (silhouette) | 'hidden-found'
  /* 12-19 owner feedback: the stamps use the mini-program's enamel-pin badge art (badge-wall enamel-pin.js), rendered
     into assets/badges/*.webp by assets/badges/build-badges.js. Earned = lit pin, not yet = the renderer's own line-art
     silhouette (dim), hidden = "?" line art, hidden found = 幻彩 pin, merchant colour version = gold pin in the
     merchant's colours. Glyphs without badge art (the small 城 logo in recaps) keep the old ink seal. */
  const STAMP_IX = {}; BP.set.stamps.forEach((x, i) => { STAMP_IX[x.g] = i + 1; });
  const SET_ART = { 园: 'winter-old', 颂: 'xmas-bund', 滩: 'bund-arch', 河: 'suzhou-creek', 武: 'wukang', 梧: 'autumn-plane' };
  BP.badgeSrc = (g, kind) => {
    const k = kind || 'base';
    if (k === 'hidden') return 'assets/badges/hidden-l.webp';
    if (k === 'hidden-found') return 'assets/badges/hidden.webp';
    if (k === 'reward') return 'assets/badges/reward-white.webp';
    if (k === 'reward-gold') return 'assets/badges/reward-gold.webp';
    if (k === 'set' || k === 'set-l') return SET_ART[g] ? `assets/badges/set-${SET_ART[g]}${k === 'set-l' ? '-l' : ''}.webp` : null;
    const i = STAMP_IX[g]; if (!i) return null;
    if (k === 'merchant') return BP.set.stamps[i - 1].m ? `assets/badges/stamp-${i}-m.webp` : `assets/badges/stamp-${i}.webp`;
    if (k === 'empty') return `assets/badges/stamp-${i}-l.webp`;
    return `assets/badges/stamp-${i}.webp`;
  };
  // kind: 'base' | 'merchant' | 'empty' (not yet) | 'hidden' (? silhouette) | 'hidden-found' | 'set' | 'set-l' | 'reward' | 'reward-gold'
  BP.seal = (g, kind, size, m, extra) => {
    const s = size || 64;
    const k = kind || 'base';
    const src = BP.badgeSrc(g, k);
    const lit = !/^(empty|hidden|set-l)$/.test(k);
    if (src) return `<span class="bp-badge ${lit ? 'lit' : 'dim'} k-${k}${extra ? ' ' + extra : ''}" style="--s:${s}px" aria-hidden="true"><img src="${src}" alt="" draggable="false"></span>`;
    const st = `--s:${s}px;${m ? `--m1:${m.c1};--m2:${m.c2};` : ''}`;
    const glyph = k === 'hidden' ? '?' : g;
    return `<span class="bp-seal ${k}${extra ? ' ' + extra : ''}" style="${st}" translate="no" aria-hidden="true">${esc(glyph)}</span>`;
  };
  BP.ring = (got, total, size, tone, label) => {
    const r = 44, c = 2 * Math.PI * r, f = total ? got / total : 0;
    return `<span class="bp-ring" style="--rs:${size || 88}px" role="img" aria-label="${esc(label || `${got} / ${total}`)}"><svg viewBox="0 0 100 100" aria-hidden="true"><circle cx="50" cy="50" r="${r}" fill="none" stroke="rgba(255,255,255,.12)" stroke-width="8"/><circle class="arc" cx="50" cy="50" r="${r}" fill="none" stroke="${tone || '#C8102E'}" stroke-width="8" stroke-linecap="round" stroke-dasharray="${c}" stroke-dashoffset="${c * (1 - f)}" style="--c:${c}"/></svg><b>${got}<small>/${total}</small></b></span>`;
  };
  BP.avatar = (p, size) => p[1] ? `<span class="bp-av" style="--a:${size || 32}px;background-image:url(${p[1]})" aria-label="${esc(p[0])}"></span>` : `<span class="bp-av ch" style="--a:${size || 32}px" aria-label="${esc(p[0])}">${esc(p[0].slice(0, 1))}</span>`;
  BP.shenTu = () => (BP.region() === 'cn' ? '<span class="bp-shentu">审图号：GS(2025)1508号</span>' : '');

  /* ---------------- share sheet (C) ---------------- */
  BP.share = { title: '冬季·老城', sub: '城瘾 · 季节印章', ratio: '34', art: '' };
  BP.openShare = (cfg) => { Object.assign(BP.share, { ratio: '34', art: '' }, cfg || {}); P.openSheet('bp-share'); };
  const APPS = {
    cn: [['微信', 'WeChat', '#07C160', 'bubble'], ['朋友圈', 'Moments', '#07C160', 'sparkle'], ['小红书', 'RED', '#FF2442', 'star'], ['抖音', 'Douyin', '#161823', 'play'], ['信息', 'Messages', '#30D158', 'bubble'], ['更多', 'More', '#3A3A3C', 'ellipsis']],
    us: [['信息', 'Messages', '#30D158', 'bubble'], ['Instagram', 'Instagram', '#C13584', 'camera'], ['TikTok', 'TikTok', '#161823', 'play'], ['WhatsApp', 'WhatsApp', '#25D366', 'bubble'], ['邮件', 'Mail', '#0A84FF', 'share'], ['更多', 'More', '#3A3A3C', 'ellipsis']],
  };
  BP.card = (ratio, title, sub, art) => `<div class="bp-card r${ratio}"><div class="bp-card-art">${art || BP.seal('园', 'base', 76)}</div><div class="bp-card-tx"><small>${esc(sub)}</small><b>${esc(title)}</b></div><div class="bp-card-ft"><span>城瘾 Chein</span>${BP.shenTu()}</div></div>`;
  P.sheets = P.sheets || {};
  P.sheets['bp-share'] = () => {
    const s = BP.share; const apps = APPS[BP.region()];
    return { medium: true, html: `<h4>分享图片</h4>
      <div class="bp-sh-prev" data-bp-prev>${BP.card(s.ratio, s.title, s.sub, s.art)}</div>
      <div class="bp-sh-seg" role="radiogroup" aria-label="图片比例">${[['916', '9:16 · 快拍'], ['34', '3:4 · 帖子']].map(([k, t]) => `<button role="radio" aria-checked="${s.ratio === k}" class="${s.ratio === k ? 'on' : ''}" data-bp-ratio="${k}">${t}</button>`).join('')}</div>
      <div class="bp-sh-apps">${apps.map(([zh, en, c, ic]) => { const n = P.lang() === 'en' ? en : zh; return `<button aria-label="${esc(n)}"${at({ toast: zh === '更多' ? '已打开系统分享' : (P.lang() === 'en' ? 'Opened ' : '已打开') + n })}><span style="background:${c}">${P.icon(ic, 22)}</span><small translate="no">${esc(n)}</small></button>`; }).join('')}</div>
      <div class="group bp-sh-acts"><div role="button" class="cell"${at({ toast: '已保存到相册' })}><div class="tx"><b>存储图像</b></div>${P.icon('down', 18)}</div><div role="button" class="cell"${at({ toast: '已复制链接' })}><div class="tx"><b>拷贝链接</b></div>${P.icon('share', 18)}</div></div>
      <p class="bp-sh-note">图片不显示起点和终点附近 150 米。</p>` };
  };
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-bp-ratio]'); if (!b) return;
    BP.share.ratio = b.dataset.bpRatio;
    const sh = b.closest('.sheet'); if (!sh) return;
    sh.querySelectorAll('[data-bp-ratio]').forEach((x) => { const on = x === b; x.classList.toggle('on', on); x.setAttribute('aria-checked', String(on)); });
    const card = sh.querySelector('[data-bp-prev] .bp-card'); if (card) { card.classList.remove('r34', 'r916'); card.classList.add('r' + BP.share.ratio); }
  });

  /* ---------------- location history consent (C) ---------------- */
  BP.consentOn = true;
  P.sheets['bp-consent'] = () => ({ medium: true, html: `<h4>我的足迹分享</h4>
    <div class="gap12 bp-cons">
      <div class="group"><div class="cell"><div class="tx"><b>分享我的足迹</b><span>同组成员能看到你这周去过的站点和照片</span></div><button class="toggle${BP.consentOn ? ' on' : ''}" data-bp-consent aria-label="分享我的足迹"></button></div></div>
      <p class="bp-p">只显示站点和你选的照片，不显示实时位置，也不显示起点和终点附近 150 米。随时可以关掉。</p>
      ${BP.region() === 'cn' ? '<p class="bp-p dim">依据《个人信息保护法》，行踪轨迹属于敏感个人信息，这里需要你单独同意。</p>' : ''}
      <div class="group"><div role="button" class="cell destructive"${at({ dialog: { title: '删除我的位置记录？', msg: '会删除你所有的行走轨迹和足迹记录，已盖的印章会保留。删除后不能恢复。', ok: '删除', cancel: '取消', danger: true, alert: true, then: { toast: '位置记录已删除' } } })}><div class="tx"><b>删除我的位置记录</b></div></div></div>
    </div>` });
  document.addEventListener('click', (e) => {
    const t = e.target.closest('[data-bp-consent]'); if (!t) return;
    BP.consentOn = !BP.consentOn; t.classList.toggle('on', BP.consentOn);
    P.toast(BP.consentOn ? '已开启足迹分享' : '已关闭足迹分享，你的足迹不再出现在日记里');
  }, true);

  /* ---------------- story engine (Spotify Wrapped stories) ----------------
     markup: .bps > .bps-bars (one <i><b></b></i> per slide) + .bps-slide × n. Tap right third → next, left third →
     back, hold → pause. The last slide does not advance. opts: { start, dur, onSlide(i, el) } */
  BP.storyBars = (n) => `<div class="bps-bars" aria-hidden="true">${Array.from({ length: n }, () => '<i><b></b></i>').join('')}</div>`;
  BP.story = (root, opts) => {
    const box = root.querySelector('.bps'); if (!box) return;
    const slides = [...box.querySelectorAll('.bps-slide')]; const bars = [...box.querySelectorAll('.bps-bars b')];
    const DUR = (opts && opts.dur) || 5000; let i = -1, el = 0, last = 0, paused = false, down = 0, raf = 0;
    const show = (k) => {
      i = Math.max(0, Math.min(slides.length - 1, k)); el = 0;
      slides.forEach((s, j) => { s.classList.toggle('on', j === i); s.setAttribute('aria-hidden', String(j !== i)); });
      bars.forEach((b, j) => { b.style.transform = `scaleX(${j < i ? 1 : 0})`; });
      box.dataset.slide = String(i);
      if (opts && opts.onSlide) opts.onSlide(i, slides[i]);
    };
    const tick = (now) => {
      if (!root.isConnected) return;
      const dt = last ? now - last : 0; last = now;
      if (!paused && i < slides.length - 1) { el += dt; bars[i].style.transform = `scaleX(${Math.min(1, el / DUR)})`; if (el >= DUR) show(i + 1); }
      if (i === slides.length - 1) bars[i].style.transform = 'scaleX(1)';
      raf = requestAnimationFrame(tick);
    };
    box.addEventListener('pointerdown', (e) => { if (e.target.closest('button,a,[data-sheet],[data-push],[data-toast]')) return; paused = true; down = performance.now(); box.classList.add('held'); });
    const up = (e) => {
      if (!down) return; const held = performance.now() - down; down = 0; paused = false; box.classList.remove('held');
      if (held > 260) return;
      const r = box.getBoundingClientRect(); const x = (e.clientX - r.left) / r.width;
      show(x < 1 / 3 ? i - 1 : i + 1);
    };
    box.addEventListener('pointerup', up);
    box.addEventListener('pointercancel', () => { down = 0; paused = false; box.classList.remove('held'); });
    box.addEventListener('keydown', (e) => { if (e.key === 'ArrowRight') show(i + 1); if (e.key === 'ArrowLeft') show(i - 1); });
    BP.storyGo = (k) => show(k);
    show((opts && opts.start) || 0);
    cancelAnimationFrame(raf); raf = requestAnimationFrame(tick);
  };
  BP.hideDock = (root) => { const f = () => { if (root.isConnected) document.getElementById('tabbar').classList.add('hide'); }; requestAnimationFrame(f); setTimeout(f, 80); setTimeout(f, 450); };

  /* ---------------- styles ---------------- */
  const st = document.createElement('style'); st.id = 'bp-css';
  st.textContent = `
.bp-seal{--c:#C8102E;flex:none;width:var(--s);height:var(--s);border-radius:12% 15% 11% 14%;background:var(--c);color:#F3EAD7;display:grid;place-items:center;font:900 calc(var(--s) * .44)/1 "Songti SC","STSong",serif;box-shadow:inset 0 0 0 calc(var(--s) * .05) #F3EAD7,inset 0 0 0 calc(var(--s) * .085) var(--c);transform:rotate(-4deg);position:relative}
.bp-seal.merchant{background:linear-gradient(140deg,var(--m1),var(--m1) 55%,var(--m2));color:#FFF6DF;box-shadow:inset 0 0 0 calc(var(--s) * .05) var(--m2),inset 0 0 0 calc(var(--s) * .085) var(--m1),0 calc(var(--s) * .06) calc(var(--s) * .18) rgba(0,0,0,.35)}
.bp-seal.empty{background:transparent;color:rgba(255,255,255,.16);box-shadow:none;border:1.5px dashed rgba(255,255,255,.22);transform:none}
.bp-seal.hidden{background:radial-gradient(circle at 50% 40%,#2C2C2E,#121214);color:rgba(255,255,255,.4);box-shadow:inset 0 0 0 1px rgba(255,255,255,.12);transform:none;font-family:var(--sysd);font-weight:700}
.bp-seal.hidden-found{background:linear-gradient(140deg,#F4E7C4,#D6B25E);color:#5A3B10;box-shadow:inset 0 0 0 calc(var(--s) * .05) #FFF6DF,inset 0 0 0 calc(var(--s) * .085) #D6B25E,0 0 calc(var(--s) * .3) rgba(214,178,94,.45)}
.bp-badge{position:relative;flex:none;display:inline-grid;place-items:center;width:var(--s);height:var(--s)}
.bp-badge img{width:100%;height:100%;object-fit:contain;-webkit-user-drag:none;user-select:none}
.bp-badge.lit img{filter:drop-shadow(0 calc(var(--s) * .06) calc(var(--s) * .1) rgba(0,0,0,.55))}
.bp-badge.dim img{opacity:.55}
.bp-badge.k-hidden-found img,.bp-badge.k-reward-gold img{filter:drop-shadow(0 0 calc(var(--s) * .16) rgba(160,190,255,.45)) drop-shadow(0 calc(var(--s) * .06) calc(var(--s) * .1) rgba(0,0,0,.5))}
.bp-badge.k-merchant img{filter:drop-shadow(0 0 calc(var(--s) * .14) rgba(233,197,106,.35)) drop-shadow(0 calc(var(--s) * .06) calc(var(--s) * .1) rgba(0,0,0,.5))}
.bp-ring{position:relative;flex:none;width:var(--rs);height:var(--rs);display:grid;place-items:center}
.bp-ring svg{position:absolute;inset:0;transform:rotate(-90deg)}
.bp-ring .arc{animation:bpRing 1.1s var(--ease) both}
@keyframes bpRing{from{stroke-dashoffset:var(--c)}}
.bp-ring b{font:800 calc(var(--rs) * .28)/1 var(--sysd);font-variant-numeric:tabular-nums}.bp-ring small{font-size:.5em;color:var(--ink3);font-weight:600}
.bp-av{flex:none;width:var(--a);height:var(--a);border-radius:50%;background:#2C2C2E center/cover;display:inline-grid;place-items:center;font:700 calc(var(--a) * .42) var(--sys);border:2px solid #0A0A0B}
.bp-shentu{font-size:10px;opacity:.7}
.bp-cons{padding-bottom:16px}.bp-cons .bp-p{margin:0 20px}.bp-p{margin:0 2px;color:var(--ink2);font-size:15px;line-height:1.5}.bp-p.dim{color:var(--ink3);font-size:13px}
.bp-fair{display:flex;align-items:center;gap:8px;margin:0 16px;padding:10px 14px;border-radius:14px;background:rgba(200,16,46,.12);color:#FF8A8A;font:600 14px var(--sys);cursor:pointer}
.bp-fair span{flex:1}.bp-fair svg:last-child{opacity:.6}
.bp-sec{display:flex;align-items:baseline;justify-content:space-between;margin:26px 20px 10px;font:700 20px var(--sysd)}.bp-sec small{font:500 13px var(--sys);color:var(--ink3)}
/* share sheet */
.bp-sh-prev{display:flex;justify-content:center;padding:4px 0 12px}
.bp-card{position:relative;height:210px;border-radius:18px;overflow:hidden;background:#EFE6D2;color:#1B1712;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:10px;box-shadow:0 14px 36px rgba(0,0,0,.45);transition:width .35s var(--spring)}
.bp-card.r34{width:158px}.bp-card.r916{width:118px}
.bp-card-art{display:grid;place-items:center;transform:scale(.9)}
.bp-card-art img{width:100%;height:100%;object-fit:cover}
.bp-card-tx{text-align:center;padding:0 8px}.bp-card-tx small{display:block;font:700 9px var(--sys);letter-spacing:.14em;color:#8A6F4C}.bp-card-tx b{display:block;font:800 15px/1.25 "Songti SC","STSong",serif;margin-top:3px}
.bp-card-ft{position:absolute;left:8px;right:8px;bottom:7px;display:flex;flex-direction:column;align-items:center;gap:1px;font-size:9px;color:#8A6F4C}.bp-card-ft .bp-shentu{font-size:8px}
.bp-sh-seg{display:flex;margin:0 16px 14px;padding:3px;border-radius:10px;background:#2C2C2E}
.bp-sh-seg button{flex:1;height:34px;border:0;border-radius:8px;background:none;color:var(--ink2);font:600 14px var(--sys);cursor:pointer}
.bp-sh-seg button.on{background:#636366;color:#fff}
.bp-sh-apps{display:flex;justify-content:space-between;padding:0 14px 14px}
.bp-sh-apps button{width:56px;display:flex;flex-direction:column;align-items:center;gap:6px;background:none;border:0;color:inherit;cursor:pointer;padding:0}
.bp-sh-apps span{width:54px;height:54px;border-radius:14px;display:grid;place-items:center;color:#fff}
.bp-sh-apps small{font-size:11px;color:var(--ink2);white-space:nowrap;max-width:62px;overflow:hidden;text-overflow:ellipsis}
.bp-sh-acts .cell{width:100%;border:0;background:none;color:inherit;text-align:left;font:inherit}
.bp-sh-note{margin:10px 20px 14px;font-size:12px;color:var(--ink3);text-align:center}
/* story engine */
.bps{position:absolute;inset:0;background:#000;overflow:hidden;touch-action:manipulation;user-select:none;-webkit-user-select:none}
.bps-bars{position:absolute;left:10px;right:10px;top:58px;z-index:20;display:flex;gap:4px}
.bps-bars i{flex:1;height:3px;border-radius:2px;background:rgba(255,255,255,.3);overflow:hidden}
.bps-bars b{display:block;height:100%;background:#fff;transform:scaleX(0);transform-origin:left center}
.bps-top{position:absolute;left:14px;right:10px;top:70px;z-index:21;display:flex;align-items:center;gap:8px;font:600 13px var(--sys);color:rgba(255,255,255,.85)}
.bps-top .sp{flex:1}
.bps-top .glass-btn{min-width:36px;height:36px;border-radius:18px;padding:0}
.bps-slide{position:absolute;inset:0;padding:120px 24px 40px;display:flex;flex-direction:column;opacity:0;visibility:hidden;transition:opacity .35s var(--ease),visibility 0s .35s}
.bps-slide.on{opacity:1;visibility:visible;transition:opacity .35s var(--ease)}
.bps-slide .in{opacity:0;transform:translateY(22px) scale(.98)}
.bps-slide.on .in{opacity:1;transform:none;transition:opacity .5s var(--ease) calc(var(--d,0) * 140ms + 120ms),transform .7s var(--spring) calc(var(--d,0) * 140ms + 120ms)}
.bps.held .bps-bars,.bps.held .bps-top{opacity:.35;transition:opacity .2s}
.bps-k{font:700 13px var(--sys);letter-spacing:.14em;text-transform:uppercase;color:rgba(255,255,255,.7)}
.bps-h{font:800 34px/1.12 var(--sysd);letter-spacing:-.5px;margin:10px 0 0}
.bps-big{font:900 92px/1 var(--sysd);letter-spacing:-3px;font-variant-numeric:tabular-nums;margin:18px 0 0}
.bps-big small{font-size:28px;letter-spacing:0;font-weight:800;margin-left:4px}
.bps-sub{font:500 17px/1.45 var(--sys);color:rgba(255,255,255,.78);margin:12px 0 0}
.bps-acts{margin-top:auto;display:flex;flex-direction:column;gap:10px}
.bps-acts .row2{display:flex;gap:10px}.bps-acts .row2 .btn{flex:1}
.bps-hint{position:absolute;left:0;right:0;bottom:16px;text-align:center;font-size:12px;color:rgba(255,255,255,.45)}
@media (prefers-reduced-motion:reduce){.bps-slide .in,.bps-slide.on .in{transform:none!important;transition:opacity .2s!important}.bp-ring .arc{animation:none}.bp-card{transition:none}}
`;
  document.head.appendChild(st);
})(window.Proto);
