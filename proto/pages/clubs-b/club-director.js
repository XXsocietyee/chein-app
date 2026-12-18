/* clubs-b · 活动详情 / 导演台.
   Phase 1: restore the owner Figma frames in proto/refs/figma-director (ground truth,
   above the mini-program). H4 is the main state. Scoped .cdirect-* only.
   No second back button, no WeChat capsule, no tab bar — the phone shell draws those. */
(function (P) {
  'use strict';
  const B = P.clubsB;
  const { ui } = P;
  const esc = P.esc;
  const I = P.icon;

  const CUP = '<svg width="22" height="22" viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" d="M5 8h11v5.2A4.8 4.8 0 0 1 11.2 18H9.8A4.8 4.8 0 0 1 5 13.2V8z"/><path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" d="M16 9.2h1.6A2.6 2.6 0 0 1 20.2 11.8 2.6 2.6 0 0 1 17.6 14.4H16M8 4.2c.5 1 .4 1.7-.1 2.7M11.5 4.2c.5 1 .4 1.7-.1 2.7"/></svg>';
  const COPY = '<svg width="14" height="14" viewBox="0 0 24 24" aria-hidden="true"><rect x="8" y="8" width="12" height="12" rx="2" fill="none" stroke="currentColor" stroke-width="2"/><path fill="none" stroke="currentColor" stroke-width="2" d="M16 8V6a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v8a2 2 0 0 0 2 2h2"/></svg>';
  const COVER = 'assets/topic-template/covers/topic-fe-night.jpg';

  if (!document.getElementById('cdirect-style')) {
    const st = document.createElement('style');
    st.id = 'cdirect-style';
    st.textContent = `
.screen[data-page="club-director"]{background:#0A0A0B}
.cdirect-hero{margin-top:-100px;padding:116px 16px 8px;background:linear-gradient(180deg,#1F1B2B 0%,#16141E 46%,#0A0A0B 100%)}
.cdirect-top{display:flex;align-items:flex-start;justify-content:space-between;gap:12px}
.cdirect-cover{width:72px;height:72px;border-radius:16px;background:#2A2A2C center/cover no-repeat;flex:0 0 auto}
.cdirect-status{display:inline-flex;align-items:center;gap:6px;height:28px;padding:0 10px 0 8px;border-radius:100px;background:rgba(0,0,0,.55);font:600 13px/1 var(--sys);color:#F8F8F8}
.cdirect-status i{width:8px;height:8px;border-radius:50%;background:#30D158}
.cdirect-status.is-end{padding-left:10px}
.cdirect-status.is-end i{display:none}
.cdirect-name{margin:14px 0 0;font:700 28px/1.2 var(--sysd);letter-spacing:.2px}
.cdirect-meta{display:flex;flex-wrap:wrap;gap:6px 14px;margin-top:10px;color:#C7C7C7;font:400 13px/1.3 var(--sys)}
.cdirect-meta span{display:inline-flex;align-items:center;gap:5px}
.cdirect-meta svg{width:14px;height:14px;flex:0 0 auto}
.cdirect-tags{display:flex;flex-wrap:wrap;gap:8px;margin-top:12px}
.cdirect-tag{display:inline-flex;align-items:center;height:28px;padding:0 10px;border-radius:8px;border:1px solid rgba(255,255,255,.22);color:#F8F8F8;font:500 13px/1 var(--sys)}
.cdirect-rounds{display:flex;justify-content:space-between;margin:20px 8px 4px}
.cdirect-round{display:flex;flex-direction:column;align-items:center;gap:8px;width:64px;padding:0;border:0;background:none;color:inherit;cursor:pointer}
.cdirect-round .ic{width:52px;height:52px;border-radius:50%;background:#2C2C2E;display:grid;place-items:center;color:#F8F8F8}
.cdirect-round .ic svg{width:22px;height:22px}
.cdirect-round em{font:500 12px/1 var(--sys);font-style:normal;color:#C7C7C7}
.cdirect-body{padding:8px 16px 8px}
.cdirect-sec{display:flex;align-items:center;justify-content:space-between;gap:8px;margin:18px 0 8px}
.cdirect-sec b{font:700 20px/1.25 var(--sysd)}
.cdirect-jump{display:inline-flex;align-items:center;gap:2px;border:0;background:none;color:#A8A8A8;font:500 15px/1 var(--sys);cursor:pointer;padding:0}
.cdirect-stats{display:flex;gap:8px}
.cdirect-stat{flex:1;min-width:0;padding:16px 10px 14px;border-radius:16px;background:#2A2A2C;text-align:center}
.cdirect-stat b{display:block;font:700 28px/1 var(--sysd);font-variant-numeric:tabular-nums}
.cdirect-stat span{display:block;margin-top:6px;font-size:12px;line-height:1.3;color:#A8A8A8}
.cdirect-theme{display:block;width:100%;margin-top:8px;padding:0;border:0;border-radius:16px;background:#1C1C1E;color:inherit;text-align:left;cursor:pointer;overflow:hidden}
.cdirect-theme .hd{display:flex;gap:12px;padding:14px 14px 10px}
.cdirect-theme .cv{width:64px;height:64px;border-radius:12px;background:#2A2A2C center/cover no-repeat;flex:0 0 auto}
.cdirect-theme .tx b{display:block;font:600 16px/1.35 var(--sys)}
.cdirect-theme .tx span{display:block;margin-top:4px;font-size:13px;color:#A8A8A8}
.cdirect-pills{display:flex;flex-wrap:wrap;gap:6px;margin-top:8px}
.cdirect-pilltag{display:inline-flex;align-items:center;height:24px;padding:0 8px;border-radius:6px;background:#2A2A2C;color:#C7C7C7;font:500 12px/1 var(--sys)}
.cdirect-pilltag.ok{background:rgba(48,209,88,.16);color:#30D158}
.cdirect-open{display:flex;align-items:center;justify-content:space-between;padding:12px 14px;border-top:.5px solid rgba(255,255,255,.08);color:#C7C7C7;font:500 14px/1.3 var(--sys)}
.cdirect-next{margin-top:4px}
.cdirect-slot{display:flex;gap:12px;padding:8px 0 14px}
.cdirect-rail{display:flex;flex-direction:column;align-items:center;width:10px;flex:0 0 auto;padding-top:6px}
.cdirect-rail i{width:8px;height:8px;border-radius:50%;background:#F8F8F8;box-shadow:0 0 0 3px rgba(255,255,255,.08)}
.cdirect-rail b{flex:1;width:1px;margin-top:6px;background:rgba(255,255,255,.12)}
.cdirect-slot .tx b{display:block;font:600 16px/1.35 var(--sys)}
.cdirect-slot .tx span{display:block;margin-top:3px;font-size:13px;line-height:1.4;color:#A8A8A8}
.cdirect-slot .cdirect-pilltag{margin-top:8px}
.cdirect-foot{padding:8px 16px 32px}
.cdirect-rules{display:flex;align-items:center;justify-content:center;gap:4px;width:100%;min-height:36px;border:0;background:none;color:#A8A8A8;font:400 14px/1 var(--sys);cursor:pointer}
.cdirect-rules svg{width:14px;height:14px}
.cdirect-pill{display:flex;align-items:center;justify-content:center;width:100%;min-height:52px;margin-top:8px;padding:0 16px;border:0;border-radius:100px;background:#F8F8F8;color:#0A0A0A;font:600 17px/1 var(--sys);cursor:pointer}
.cdirect-pill:active{transform:scale(.98)}
.cdirect-pill.is-off{opacity:.4;pointer-events:none}
.cdirect-kicker{margin:18px 0 8px}
.cdirect-kicker b{display:block;font:700 20px/1.25 var(--sysd)}
.cdirect-kicker span{display:block;margin-top:4px;font-size:13px;line-height:1.45;color:#A8A8A8}
.cdirect-card{background:#1C1C1E;border-radius:16px;overflow:hidden}
.cdirect-row{display:flex;align-items:center;gap:12px;width:100%;padding:14px 16px;border:0;background:none;color:inherit;text-align:left;font:inherit;cursor:pointer}
.cdirect-row.is-on{background:rgba(255,255,255,.06)}
div.cdirect-row{cursor:default}
.cdirect-row+.cdirect-row{box-shadow:inset 0 .5px 0 rgba(255,255,255,.08)}
.cdirect-row .tx{flex:1;min-width:0}
.cdirect-row .tx b{display:block;font:500 16px/1.35 var(--sys)}
.cdirect-row .tx span{display:block;margin-top:2px;font-size:13px;line-height:1.4;color:#A8A8A8}
.cdirect-row .v{flex:0 0 auto;font:500 15px/1.3 var(--sys);font-variant-numeric:tabular-nums;color:#F8F8F8}
.cdirect-row .v.ok{color:#30D158}
.cdirect-row .v.warn{color:#FF9F0A}
.cdirect-row .v.bad{color:#FF453A}
.cdirect-row .v.dim{color:#A8A8A8}
.cdirect-row.danger b{color:#FF453A}
.cdirect-row .chev,.cdirect-jump svg,.cdirect-open svg{flex:0 0 auto;color:#8E8E93}
.cdirect-warn{margin:10px 4px 0;font-size:13px;line-height:1.45;color:#FF9F0A}
.cdirect-footn{margin:12px 4px 0;font-size:12px;line-height:1.5;color:#A8A8A8}
.cdirect-metrics{display:flex;gap:8px;margin-top:8px}
.cdirect-metrics div{flex:1;min-width:0;padding:16px 8px;border-radius:16px;background:#2A2A2C;text-align:center}
.cdirect-metrics b{display:block;font:700 28px/1 var(--sysd);font-variant-numeric:tabular-nums}
.cdirect-metrics span{display:block;margin-top:6px;font-size:13px;color:#A8A8A8}
.cdirect-page{padding:0 16px 36px}
.sheet:has(.cdirect-sheet){background:rgba(28,28,30,.92);backdrop-filter:blur(12px);-webkit-backdrop-filter:blur(12px)}
.cdirect-sheet{position:relative;padding:0 0 28px}
.cdirect-sh{display:flex;align-items:center;justify-content:space-between;gap:12px;padding:2px 16px 8px}
.cdirect-sh h4{margin:0;text-align:left;font:700 22px/1.2 var(--sysd)}
.cdirect-x{width:40px;height:40px;border:0;border-radius:20px;display:grid;place-items:center;background:rgba(120,120,128,.28);color:#fff;cursor:pointer;flex:0 0 auto}
.cdirect-pad{padding:0 16px}
.cdirect-counts{display:flex;gap:8px;padding:4px 16px 12px}
.cdirect-counts div{flex:1;text-align:center}
.cdirect-counts b{display:block;font:700 22px/1 var(--sysd);font-variant-numeric:tabular-nums}
.cdirect-counts span{display:block;margin-top:4px;font-size:12px;color:#A8A8A8}
.cdirect-counts .warn{color:#FF9F0A}
.cdirect-counts .ok{color:#30D158}
.cdirect-chips{display:flex;flex-wrap:wrap;gap:8px;padding:0 16px 12px}
.cdirect-chip{height:32px;padding:0 14px;border:0;border-radius:100px;background:#2A2A2C;color:#F8F8F8;font:500 14px/1 var(--sys);cursor:pointer}
.cdirect-chip.is-on{background:#F8F8F8;color:#0A0A0A;font-weight:600}
.cdirect-mem{display:flex;align-items:flex-start;gap:12px;padding:12px 16px}
.cdirect-mem+.cdirect-mem{box-shadow:inset 0 .5px 0 rgba(255,255,255,.08)}
.cdirect-av{width:40px;height:40px;border-radius:50%;background:#3A3A3C;display:grid;place-items:center;font:700 16px/1 var(--sysd);flex:0 0 auto}
.cdirect-av.sq{border-radius:12px}
.cdirect-mem .tx{flex:1;min-width:0}
.cdirect-mem .tx b{display:block;font:600 16px/1.3 var(--sys)}
.cdirect-mem .tx span{display:block;margin-top:2px;font-size:13px;color:#A8A8A8}
.cdirect-phone{display:inline-flex;align-items:center;gap:6px}
.cdirect-copy{width:28px;height:28px;border:0;border-radius:8px;background:transparent;color:#A8A8A8;display:inline-grid;place-items:center;cursor:pointer;padding:0}
.cdirect-st{text-align:right;flex:0 0 auto}
.cdirect-st b{display:block;font:600 14px/1.3 var(--sys)}
.cdirect-st span{display:block;margin-top:2px;font-size:12px;color:#A8A8A8}
.cdirect-st .ok{color:#30D158}
.cdirect-st .warn{color:#FF9F0A}
.cdirect-note{margin:8px 16px 0;font-size:12px;line-height:1.5;color:#A8A8A8}
.cdirect-bcast{display:flex;align-items:center;gap:8px;width:calc(100% - 32px);margin:14px 16px 0;padding:14px 0 0;border:0;border-top:.5px solid rgba(255,255,255,.08);background:none;color:inherit;text-align:left;cursor:pointer}
.cdirect-bcast .tx{flex:1}
.cdirect-bcast b{display:block;font:600 16px/1.3 var(--sys)}
.cdirect-bcast span{display:block;margin-top:2px;font-size:13px;line-height:1.4;color:#A8A8A8}
.cdirect-mini{min-height:36px;padding:0 14px;border:0;border-radius:100px;background:#3A3A3C;color:#F8F8F8;font:600 14px/1 var(--sys);cursor:pointer;flex:0 0 auto}
.cdirect-box{margin:0 16px;padding:12px 14px;border-radius:12px;background:#2A2A2C;color:#F8F8F8;font:400 15px/1.5 var(--sys)}
.cdirect-ta{box-sizing:border-box;display:block;width:calc(100% - 32px);margin:0 16px;min-height:88px;padding:12px 14px;border:0;border-radius:12px;background:#2A2A2C;color:#F8F8F8;font:400 15px/1.5 var(--sys);resize:none}
.cdirect-lab{display:block;margin:14px 16px 8px;font:600 13px/1.3 var(--sys);color:#A8A8A8}
.cdirect-qr{display:block;width:220px;height:220px;margin:8px auto 14px;background:#fff;border-radius:12px}
.cdirect-qr-t{display:block;text-align:center;font:700 18px/1.3 var(--sysd)}
.cdirect-qr-m{margin:6px 16px 0;text-align:center;font-size:14px;color:#C7C7C7}
.cdirect-rule h3{margin:18px 16px 8px;font:700 17px/1.3 var(--sysd)}
.cdirect-rule .cdirect-row{align-items:flex-start}
.cdirect-sk{padding:16px}
.cdirect-sk i{display:block;height:64px;margin:0 0 10px;border-radius:14px;background:#1C1C1E}
.dialog.cdirect-t2{width:311px;left:50%;right:auto;background:#4D4D4D;border:0;border-radius:18px;backdrop-filter:none;-webkit-backdrop-filter:none;padding:22px 18px 0;text-align:center}
.dialog.cdirect-t2.on{transform:translate(-50%,-50%) scale(1)}
.dialog.cdirect-t2:not(.on){transform:translate(-50%,-50%) scale(1.08)}
.dialog.cdirect-t2 b{font:700 17px/1.3 var(--sysd)!important}
.dialog.cdirect-t2 p{margin:0;color:#E5E5E5;font-size:15px;line-height:1.45}
.dialog.cdirect-t2 .acts{flex-direction:row!important;gap:0;margin:18px -18px 0;border-top:.5px solid rgba(255,255,255,.16)}
.dialog.cdirect-t2 .rv-btn{background:transparent!important;color:#F8F8F8!important;border-radius:0!important;height:52px!important}
.dialog.cdirect-t2 .rv-btn+.rv-btn{box-shadow:inset .5px 0 0 rgba(255,255,255,.16)}
.dialog.cdirect-t2 .rv-btn.danger{color:#FF453A!important}
`;
    document.head.appendChild(st);
  }

  const dialogEl = document.getElementById('dialog');
  if (dialogEl && !dialogEl.dataset.cdirectWatch) {
    dialogEl.dataset.cdirectWatch = '1';
    new MutationObserver(() => {
      if (!dialogEl.classList.contains('on')) dialogEl.classList.remove('cdirect-t2');
    }).observe(dialogEl, { attributes: true, attributeFilter: ['class'] });
  }

  P.stateNames = P.stateNames || {};
  if (!P.stateNames.running) P.stateNames.running = '进行中';
  if (!P.stateNames.confirmed) P.stateNames.confirmed = '已确认';
  if (!P.stateNames.selfrun) P.stateNames.selfrun = '进行中 · 自发布';
  if (!P.stateNames.preparing) P.stateNames.preparing = '准备总览';
  if (!P.stateNames.recap) P.stateNames.recap = '活动复盘';
  if (!P.stateNames.series) P.stateNames.series = '场次系列';
  if (!P.stateNames.network) P.stateNames.network = '网络失败';

  const ALIAS = {
    live: 'running', normal: 'running', paused: 'running', unknown: 'running',
    'not-started': 'confirmed', offline: 'network', 'no-permission': 'error',
  };
  const alias = (state) => ALIAS[state] || state || 'running';

  const MEMBERS = [
    { initial: '林', name: '林夏', when: '2026-08-31 14:00', phone: '138****5621', status: '已核销', tone: 'ok', time: '14:08', tag: 'done' },
    { initial: '周', name: '周屿', when: '2026-08-31 14:00', phone: '186****0937', status: '已接洽', tone: 'warn', tag: 'talk' },
    { initial: '许', name: '许棠', when: '2026-08-31 14:00', phone: '159****4180', status: '待核销', tone: 'warn', tag: 'wait' },
  ];
  const FILTERS = [
    { id: 'all', label: '全部' },
    { id: 'wait', label: '待核销' },
    { id: 'talk', label: '已接洽' },
    { id: 'done', label: '已核销' },
  ];

  const D = {
    mem: 'all',
    scope: 'TEAM',
    teams: { san: true, ye: false },
    rolePick: 'guide',
    bc: '第 3 站商家临时排队，先去第 4 站，回头再补。',
    who: 'lin',
    role: 'guide',
    mode: 'pause',
    board: true,
    cancelled: false,
  };

  function row(o) {
    const tag = (o.on || o.cb) ? 'button' : 'div';
    const attr = o.cb ? B.cb(o.cb, o.arg) : (o.on ? B.at(o.on) : '');
    const type = tag === 'button' ? ' type="button"' : '';
    const val = o.value != null ? `<span class="v ${o.tone || ''}">${esc(o.value)}</span>` : '';
    const chev = o.chev ? `<span class="chev">${I('chev', 14)}</span>` : '';
    const sub = o.sub ? `<span>${esc(o.sub)}</span>` : '';
    return `<${tag}${type} class="cdirect-row${o.danger ? ' danger' : ''}${o.sel ? ' is-on' : ''}"${attr}>${o.lead || ''}<div class="tx"><b>${esc(o.title)}</b>${sub}</div>${val}${chev}</${tag}>`;
  }
  const card = (rows) => `<div class="cdirect-card">${rows.join('')}</div>`;
  const kicker = (t, sub) => `<div class="cdirect-kicker"><b>${esc(t)}</b>${sub ? `<span>${esc(sub)}</span>` : ''}</div>`;
  const warn = (t) => `<p class="cdirect-warn">${esc(t)}</p>`;
  const note = (t) => `<p class="cdirect-note">${esc(t)}</p>`;
  function chips(list, cur, cb) {
    return `<div class="cdirect-chips">${list.map((o) => `<button type="button" class="cdirect-chip${o.id === cur ? ' is-on' : ''}"${B.cb(cb, o.id)}>${esc(o.label)}</button>`).join('')}</div>`;
  }
  function pill(label, attr, dis) {
    return `<button type="button" class="cdirect-pill${dis ? ' is-off' : ''}"${dis ? ' disabled aria-disabled="true"' : ''}${attr || ''}>${esc(label)}</button>`;
  }
  function sheet(title, body) {
    return `<div class="cdirect-sheet" data-close-own><div class="cdirect-sh"><h4>${esc(title)}</h4><button type="button" class="cdirect-x" data-close aria-label="关闭">${I('xmark', 16)}</button></div>${body}</div>`;
  }
  function readFields() {
    const root = document.getElementById('sheet');
    if (!root) return;
    const bc = root.querySelector('[data-cdirect-bc]');
    if (bc) D.bc = bc.value;
  }
  function replaceSheet(name) {
    readFields();
    const el = document.getElementById('sheet');
    if (!el || !el.classList.contains('on')) { P.openSheet(name); return; }
    el.style.transition = 'none';
    el.classList.remove('on');
    P.openSheet(name);
    el.classList.add('on');
    requestAnimationFrame(() => { el.style.transition = ''; });
  }
  function t2(cfg) {
    const scrim = document.getElementById('scrim');
    dialogEl.innerHTML = `<b>${esc(cfg.title)}</b><p>${esc(cfg.msg)}</p><div class="acts"><button type="button" class="rv-btn" data-close>${esc(cfg.cancel)}</button><button type="button" class="rv-btn pri danger"${B.cb(cfg.cb)}>${esc(cfg.ok)}</button></div>`;
    scrim.classList.add('on');
    dialogEl.classList.add('cdirect-t2', 'on');
    P.haptic('warning');
  }
  function later(fn) {
    P.closeOverlays();
    setTimeout(fn, 280);
  }

  function qrSvg() {
    let s = '<svg class="cdirect-qr" viewBox="0 0 29 29" aria-hidden="true"><rect width="29" height="29" rx="1.2" fill="#fff"/>';
    const finder = (x, y) => {
      s += `<rect x="${x}" y="${y}" width="7" height="7" fill="#111"/><rect x="${x + 1}" y="${y + 1}" width="5" height="5" fill="#fff"/><rect x="${x + 2}" y="${y + 2}" width="3" height="3" fill="#111"/>`;
    };
    finder(2, 2); finder(20, 2); finder(2, 20);
    for (let y = 0; y < 29; y++) {
      for (let x = 0; x < 29; x++) {
        if (x < 10 && y < 10) continue;
        if (x > 18 && y < 10) continue;
        if (x < 10 && y > 18) continue;
        if (((x * 7 + y * 13) % 5) < 2) s += `<rect x="${x}" y="${y}" width="1" height="1" fill="#111"/>`;
      }
    }
    return s + '</svg>';
  }

  function bcPreview() {
    if (D.scope === 'ALL') return { n: 9, teams: 2, ready: true };
    if (D.scope === 'ROLE') {
      const n = D.rolePick === 'guide' ? 4 : D.rolePick === 'wire' ? 3 : 2;
      return { n, teams: 1, ready: true };
    }
    let n = 0; let teams = 0;
    if (D.teams.san) { n += 5; teams += 1; }
    if (D.teams.ye) { n += 4; teams += 1; }
    return { n, teams, ready: teams > 0 };
  }

  function membersSheet() {
    const list = MEMBERS.filter((m) => D.mem === 'all' || m.tag === D.mem);
    const rows = list.map((m) => `<div class="cdirect-mem"><span class="cdirect-av">${esc(m.initial)}</span><div class="tx"><b>${esc(m.name)}</b><span>${esc(m.when)}</span><span class="cdirect-phone">${esc(m.phone)}<button type="button" class="cdirect-copy"${B.cb('dirCopy', m.phone)} aria-label="复制手机号">${COPY}</button></span></div><div class="cdirect-st"><b class="${m.tone}">${esc(m.status)}</b>${m.time ? `<span>${esc(m.time)}</span>` : ''}</div></div>`).join('');
    return sheet('成员', `<div class="cdirect-counts"><div><b>3</b><span>已售</span></div><div><b class="warn">1</b><span>待核销</span></div><div><b class="ok">1</b><span>已核销</span></div></div>${chips(FILTERS, D.mem, 'dirMem')}<div class="cdirect-card" style="margin:0 16px">${rows || note('这个筛选下还没有成员')}</div>${note('手机号按岗位权限下发;没有权限时这一格由服务端给替代说明。')}<button type="button" class="cdirect-bcast"${B.cb('dirBcOpen')}><div class="tx"><b>定向广播</b><span>选队伍发一条现场通知。进去后先选范围再发送。</span></div><span class="chev">${I('chev', 14)}</span></button>`);
  }

  function merchantsSheet() {
    const a = `<div class="cdirect-mem"><span class="cdirect-av sq">拾</span><div class="tx"><b>拾光咖啡</b><span>第 1 站 · 老巷口咖啡</span><span class="cdirect-phone">陈姐 · 138****5621<button type="button" class="cdirect-copy"${B.cb('dirCopy', '138****5621')} aria-label="复制手机号">${COPY}</button></span></div></div>`;
    const b = `<div class="cdirect-mem"><span class="cdirect-av sq">街</span><div class="tx"><b>街角酒馆</b><span>第 3 站 · 钟楼下</span><span>未确认，暂无联系方式</span></div></div>`;
    return sheet('商家', `<div class="cdirect-card" style="margin:0 16px">${a}${b}</div>${note('联系方式在商家接受合作后才下发;未确认的商家不展示手机号。')}`);
  }

  function moreSheet() {
    const rows = [
      row({ title: '编辑主题内容', sub: '名称、封面、剧情、日期、票价都在编辑主题页改。', chev: true, cb: 'dirEdit' }),
      row({ title: '剧情与玩法', sub: '看这条路线有几章几站、玩法配没配。', chev: true, on: { push: 'club-topic-story' } }),
      row({ title: '核销台账', sub: '按团看报名与核销，能清退退款。', chev: true, on: { push: 'club-checkin' } }),
      row({ title: '场次管理', sub: '加日期、改未来场次、取消本场。', chev: true, cb: 'dirSeries' }),
      row({ title: '退出与暂停规则', sub: '玩家退出、队长移交、暂停与退款的判据。', chev: true, cb: 'dirRules' }),
    ];
    const tog = (title, sub, on) => `<div class="cdirect-row"><div class="tx"><b>${esc(title)}</b><span>${esc(sub)}</span></div><button type="button" class="toggle${on ? ' on' : ''}" data-toggle="" aria-label="${esc(title)}"></button></div>`;
    return sheet('更多', `${card(rows)}<div class="cdirect-lab">开放商家对接</div>${card([tog('开放商家承接', '关掉后本主题不再出现在商家的可承接列表。', true)])}<div class="cdirect-lab">在俱乐部的展示</div>${card([
      tog('置顶在俱乐部主页', '俱乐部页「活动」tab 里排在最前。', true),
      tog('只对成员可见', '开启后非成员看不到这条主题。', false),
    ])}${card([row({ title: '结束主题', sub: '停止售卖，未核销的票原价退回。不可撤回。', danger: true, cb: 'dirEndTheme' })])}${note('只是想让它不再露出的话，下架就够了——下架在编辑主题页。')}`);
  }

  function codeSheet() {
    return sheet('出示团码', `${qrSvg()}<b class="cdirect-qr-t">外滩夜行 · 霓虹拾光</b><p class="cdirect-qr-m">8月31日 周六 14:00 · 12 人</p>${note('团码只登记当前场次，不能跨场次使用。商家扫码后按人数核销。')}`);
  }

  function broadcastSheet() {
    const prev = bcPreview();
    const scopes = [{ id: 'ALL', label: '全部' }, { id: 'TEAM', label: '队伍' }, { id: 'ROLE', label: '角色' }];
    let list = '';
    if (D.scope === 'TEAM') {
      list = card([
        row({ title: '三队 · 苏河', sub: '5 人', value: D.teams.san ? '已选' : '选择', tone: D.teams.san ? 'ok' : 'dim', cb: 'dirBcTeam', arg: 'san' }),
        row({ title: '四队 · 夜灯', sub: '4 人', value: D.teams.ye ? '已选' : '选择', tone: D.teams.ye ? 'ok' : 'dim', cb: 'dirBcTeam', arg: 'ye' }),
      ]);
    } else if (D.scope === 'ROLE') {
      list = card([
        row({ title: '向导', value: D.rolePick === 'guide' ? '已选' : '选择', tone: D.rolePick === 'guide' ? 'ok' : 'dim', cb: 'dirBcRole', arg: 'guide' }),
        row({ title: '电报员', value: D.rolePick === 'wire' ? '已选' : '选择', tone: D.rolePick === 'wire' ? 'ok' : 'dim', cb: 'dirBcRole', arg: 'wire' }),
        row({ title: '记录员', value: D.rolePick === 'note' ? '已选' : '选择', tone: D.rolePick === 'note' ? 'ok' : 'dim', cb: 'dirBcRole', arg: 'note' }),
      ]);
    }
    const ready = prev.ready && !!String(D.bc || '').trim();
    const count = prev.n + ' 人' + (prev.teams ? ' · ' + prev.teams + ' 队' : '');
    return sheet('定向广播', `${chips(scopes, D.scope, 'dirBcScope')}<div style="margin:0 16px">${list}</div><span class="cdirect-lab">内容</span><textarea class="cdirect-ta" data-cdirect-bc maxlength="80" aria-label="广播内容">${esc(D.bc)}</textarea><div class="cdirect-card" style="margin:12px 16px 0">${row({ title: '发送前预览', value: count })}</div><div class="cdirect-pad">${pill('确认发送', B.cb('dirBcSend'), !ready)}</div>${note('接收范围待确认时不能发送;已送达按站内回执计。')}`);
  }

  function chapterSheet() {
    return sheet('章节控制', `<div class="cdirect-pad">${card([
      row({ title: '第一章 · 苏州河的回声', sub: '3 站 · 12 人在场', value: '已开放', tone: 'ok' }),
      row({ title: '第二章 · 霓虹拾光', sub: '4 站 · 未开放', value: '解锁', tone: 'warn' }),
      row({ title: '第三章 · 苏河湾夜话', sub: '未招商，当前没有可解锁的内容', value: '无站点', tone: 'dim' }),
    ])}${pill('确认解锁章节', B.cb('dirUnlock'))}${warn('解锁后玩家立即可进入该章节的站点，不可撤回。')}</div>`);
  }

  function teamsSheet() {
    return sheet('队伍进度', `<div class="cdirect-pad">${card([
      row({ title: '一队 · 梧桐', sub: '5 人 · 全部提交', value: '3 / 3 站', tone: 'ok' }),
      row({ title: '二队 · 霓虹', sub: '4 人 · 全部提交', value: '3 / 3 站', tone: 'ok' }),
      row({ title: '三队 · 苏河', sub: '5 人 · 第 3 站待提交', value: '2 / 3 站', tone: 'warn' }),
      row({ title: '四队 · 夜灯', sub: '4 人 · 兜底完成', value: '3 / 3 站', tone: 'ok' }),
    ])}${kicker('队伍协作')}${card([
      row({ title: '同队待分配成员', value: '0 人' }),
      row({ title: '回执待同步', value: '1 条', tone: 'warn' }),
    ])}</div>`);
  }

  const ROLE_CHIPS = [{ id: 'wire', label: '电报员' }, { id: 'guide', label: '向导' }, { id: 'note', label: '记录员' }];
  const ROLE_PEOPLE = {
    lin: '林小满',
    zhou: '周屿',
    ken: '阿KEN',
  };
  function rolesSheet() {
    return sheet('角色分配', `<span class="cdirect-lab">选择成员</span><div class="cdirect-pad">${card([
      row({ title: '林小满', sub: '一队 · 已确认', value: '电报员', sel: D.who === 'lin', cb: 'dirWho', arg: 'lin' }),
      row({ title: '周屿', sub: '三队 · 未接受', value: '待分配', tone: 'warn', sel: D.who === 'zhou', cb: 'dirWho', arg: 'zhou' }),
      row({ title: '阿KEN', sub: '二队 · 已确认', value: '向导', sel: D.who === 'ken', cb: 'dirWho', arg: 'ken' }),
    ])}</div><span class="cdirect-lab">分配固定角色</span>${chips(ROLE_CHIPS, D.role, 'dirRole')}<span class="cdirect-lab">角色接管</span><div class="cdirect-pad">${card([
      row({ title: '把「三队 · 向导」接管给我', sub: '来源角色待确认时不可接管', value: '接管', cb: 'dirTake' }),
    ])}${pill('确认分配', B.cb('dirRoleOk'))}</div>`);
  }

  function incidentSheet() {
    const modes = [{ id: 'pause', label: '暂停本站' }, { id: 'fallback', label: '兜底完成' }, { id: 'reject', label: '驳回重交' }];
    return sheet('现场事件', `<div class="cdirect-pad">${card([
      row({ title: '商家暂停', sub: '幸会咖啡 · 临时排队，预计 15 分钟', value: '处理', tone: 'warn' }),
      row({ title: '商家兜底', sub: '老码头补给站 · 物料缺失，改为兜底完成', value: '处理', tone: 'warn' }),
      row({ title: '任务驳回', sub: '三队第 2 站照片不符，已驳回待重交', value: '处理', tone: 'bad' }),
    ])}</div><span class="cdirect-lab">处理方式</span>${chips(modes, D.mode, 'dirMode')}<div class="cdirect-pad">${pill('确认处理', B.cb('dirIncidentOk'))}</div>${note('暂停只影响本站，不改变已发放的权益与已完成的提交。')}`);
  }

  const RULES = [
    ['退出俱乐部', [
      ['主理人不能直接退出', '要先转让主理人或解散俱乐部。（“主理人不能直接退出；请先在成员治理中转让主理人，或解散俱乐部”）'],
      ['退出会一并终止会籍', '回包给出四个数：已取消期数 / 被拦下的账单 / 待审核条数 / 不可退条数，以及打款是否已完成。'],
      ['群聊清理与退出同事务', '清理没成功就整体回滚，不会出现「退了但群还在」。（“退出失败，群聊权限清理未完成”）'],
    ]],
    ['退出队伍', [
      ['最后一人退出 = 队伍解散', '同时关闭队伍群聊。'],
      ['队长退出会自动移交', '移交给最早加入的其他在队成员，并通知他“你已成为队长”。'],
      ['不在队里就退不了', '（“你不在该队伍中”）'],
    ]],
    ['退出以后的钱（RefundPolicy 是唯一真源）', [
      ['已核销不退', '（“已核销报名不可退款”）。探店日是唯一例外，转人工：（“已核销订单需人工处理”）', 'bad'],
      ['过了时点不退', '经典定向按集合时间、自由定向按主题有效期、活动按开始时间，各自一句话。'],
      ['进了履约窗不退', '（“已进入履约窗，不可退款”）'],
      ['算不出来 ≠ 不该退', '退款截止时间缺失时转人工——系统没资格自己决定。（“退款截止时间缺失，需人工处理”）'],
    ]],
    ['暂停一个站点', [
      ['原因和预计恢复时间都必填', '（“请选择暂停原因” / “请选择预计恢复时间”）'],
      ['必须绑一个已批准的备用方案', '不能直接指定备用站点。（“备用站点必须由已批准方案解析”）'],
      ['暂停期间这一站停摆', '玩家提交不了（“站点暂停中”），商家也核验不了（“站点暂停中，不能核验”）。'],
      ['暂停只影响本站', '不改变已发放的权益，也不动已经完成的提交。'],
      ['「兜底完成」是自动的', '站点暂停并绑好方案后，玩家走到备用站点时由服务端记为兜底完成——没有这个按钮。'],
      ['恢复要过两个服务窗', '活动服务窗和站点服务窗都得在窗内才恢复得了。'],
    ]],
    ['取消一整场', [
      ['会下架本场、处理退款并终止候补', '取消原因 2–255 字必填，会随通知一起发给已报名的人。', 'bad'],
    ]],
  ];
  function rulesSheet() {
    const body = RULES.map(([h, rows]) => `<div class="cdirect-rule"><h3>${esc(h)}</h3><div class="cdirect-card" style="margin:0 16px">${rows.map(([t, d, tone]) => row({ title: t, sub: d, danger: tone === 'bad' })).join('')}</div></div>`).join('');
    return sheet('退出与暂停规则', `${note('这一页写的都是系统真正在执行的判据，不是倡议。括号里是代码里的原话。')}${body}${note('以上每一条都能在代码里指到具体判据；改文案前先改判据，否则这一页会变成许愿。')}`);
  }

  function hero(status, ended) {
    return `<div class="cdirect-hero"><div class="cdirect-top"><div class="cdirect-cover" style="background-image:url(${COVER})" role="img" aria-label="主题封面"></div><span class="cdirect-status${ended ? ' is-end' : ''}"><i></i>${esc(status)}</span></div><h1 class="cdirect-name" data-hero-title>外滩夜行 · 霓虹拾光</h1><div class="cdirect-meta"><span>${I('calendar', 14)}8月2日 - 8月16日</span><span>${I('clock', 14)}玩家可到店核销</span></div><div class="cdirect-tags"><span class="cdirect-tag">经典定向</span><span class="cdirect-tag">本场 24 人</span></div><div class="cdirect-rounds"><button type="button" class="cdirect-round" data-sheet="merchants" aria-label="商家"><span class="ic">${CUP}</span><em>商家</em></button><button type="button" class="cdirect-round" data-sheet="members" aria-label="成员"><span class="ic">${I('people', 22)}</span><em>成员</em></button><button type="button" class="cdirect-round" data-sheet="code" aria-label="团码"><span class="ic">${I('qr', 22)}</span><em>团码</em></button><button type="button" class="cdirect-round" data-sheet="more" aria-label="更多"><span class="ic">${I('pencil', 22)}</span><em>更多</em></button></div></div>`;
  }
  function verify(a, b, c) {
    return `<div class="cdirect-sec"><b>核销</b><button type="button" class="cdirect-jump" data-push="club-checkin">台账 ${I('chev', 14)}</button></div><div class="cdirect-stats"><div class="cdirect-stat"><b>${a}</b><span>待我核销</span></div><div class="cdirect-stat"><b>${b}</b><span>我已核销</span></div><div class="cdirect-stat"><b>${c}</b><span>本场总人数</span></div></div>`;
  }
  function theme() {
    return `<div class="cdirect-sec"><b>主题</b></div><div class="cdirect-theme" data-push="club-topic-story" role="button" tabindex="0"><div class="hd"><div class="cv" style="background-image:url(${COVER})"></div><div class="tx"><b>外滩夜行 · 霓虹拾光</b><span>3 章 · 7 站 · 经典定向</span><div class="cdirect-pills"><span class="cdirect-pilltag ok">剧情已写</span><span class="cdirect-pilltag">玩法 7/7</span></div></div></div><div class="cdirect-open">打开剧情与玩法 ${I('chev', 14)}</div></div>`;
  }
  function nextList() {
    const slot = (when, line, arrive, tag, last) => `<div class="cdirect-slot"><div class="cdirect-rail"><i></i>${last ? '' : '<b></b>'}</div><div class="tx"><b>${esc(when)}</b><span>${esc(line)}</span><span>${esc(arrive)}</span><span class="cdirect-pilltag">${esc(tag)}</span></div></div>`;
    return `<div class="cdirect-sec"><b>接下来</b></div><div class="cdirect-next">${slot('8.6 周三 19:30', '夜行者俱乐部 · 8 人', '预计 19:20–19:40 到店', '俱乐部包团')}${slot('8.9 周六 14:00', '3人散客 · 3 人', '预计 13:50–14:10 到店', '自由到店', true)}</div>`;
  }
  function activity(kind) {
    const ended = kind === 'ended';
    const status = kind === 'confirmed' ? '已确认' : (ended ? '已结束' : '进行中');
    const stats = ended ? verify('0', '24', '24') : (kind === 'confirmed' ? '' : verify('13', '11', '24'));
    let primary = pill('结束活动', B.cb('dirEnd'));
    if (kind === 'confirmed') primary = pill('开始准备', ' data-state="preparing"');
    if (kind === 'ended') primary = pill('查看结算报告', ' data-state="recap"');
    if (kind === 'selfrun') primary = pill('去核销', ' data-push="club-checkin"');
    return hero(status, ended) + `<div class="cdirect-body">${stats}${theme()}${nextList()}</div>` + `<div class="cdirect-foot"><button type="button" class="cdirect-rules" data-sheet="rules" aria-label="退出与暂停规则">${I('info', 14)}退出与暂停规则 ${I('chev', 12)}</button>${primary}</div>`;
  }

  function prepPage() {
    return `<div class="cdirect-page">${kicker('站点准备', '每个站点的商家与物料是否就位')}${card([
      row({ title: '第 1 站 幸会咖啡', value: '已准备', tone: 'ok' }),
      row({ title: '第 2 站 老码头补给站', value: '已准备', tone: 'ok' }),
      row({ title: '第 3 站 旧钟楼', value: '未准备', tone: 'warn' }),
    ])}${kicker('队伍与角色', '开局后玩家将按当前角色和节点状态进入活动')}${card([
      row({ title: '已组队', value: '4 队 / 18 人', chev: true, on: { sheet: 'teams' } }),
      row({ title: '角色已分配', value: '16 人', chev: true, on: { sheet: 'roles' } }),
      row({ title: '待分配', value: '2 人', tone: 'warn', chev: true, on: { sheet: 'roles' } }),
      row({ title: '成员待同步', value: '0 人' }),
    ])}${pill('开始活动', B.cb('dirStart'))}${warn('还有 1 个站点未准备。准备未完成，暂时不能开局。')}</div>`;
  }

  function recapPage() {
    return `<div class="cdirect-page">${kicker('活动漏斗', '复盘由服务端生成,缺失指标不显示为零')}<div class="cdirect-metrics"><div><b>24</b><span>付费</span></div><div><b>18</b><span>到场</span></div><div><b>16</b><span>提交</span></div></div>${kicker('完成情况')}${card([
      row({ title: '完成队伍 / 可统计队伍', value: '3 / 4' }),
      row({ title: '正常完成', value: '2 队', tone: 'ok' }),
      row({ title: '兜底完成', value: '1 队', tone: 'warn' }),
      row({ title: '未完成', sub: '三队第 3 站未提交', value: '1 队' }),
    ])}${kicker('榜单')}${card([
      row({ title: '榜单对外可见性', sub: '确认对玩家显示当前榜单?', value: D.board ? '显示榜单' : '不显示榜单', tone: D.board ? 'ok' : 'dim', cb: 'dirBoard' }),
      row({ title: '榜单状态', value: '已生效' }),
    ])}${note('复盘尚未生成时不会把缺失指标显示为零;导出功能当前版本未开放。')}</div>`;
  }

  function seriesPage() {
    const locked = D.cancelled
      ? row({ title: '8月29日 周四 18:30', sub: '12 人已报名 · 不可编辑', value: '本场已取消', tone: 'bad' })
      : row({ title: '8月29日 周四 18:30', sub: '12 人已报名 · 不可编辑', value: '已锁定', tone: 'dim' });
    return `<div class="cdirect-page">${kicker('日期清单', '编辑只影响未来且无报名、无结算事实的场次')}${card([
      locked,
      row({ title: '8月31日 周六 14:00', sub: '3 人已报名', value: '编辑', cb: 'dirEditDate' }),
      row({ title: '9月5日 周四 18:30', sub: '未开售', value: '编辑', cb: 'dirEditDate' }),
      row({ title: '9月7日 周六 14:00', sub: '已退款 4 单', value: '本场已取消', tone: 'bad' }),
      row({ title: '添加日期', sub: '按重复方式批量生成', value: '+', cb: 'dirAddDate' }),
    ])}${kicker('重复方式')}${card([
      row({ title: '首次日期', value: '8月29日' }),
      row({ title: '重复', value: '每周四、周六' }),
      row({ title: '场次数', value: '6 场' }),
      row({ title: '默认负责人', value: '林岸' }),
    ])}${kicker('容量与候补', '容量可选;满员后按活动 + 票种先进先出')}${card([
      row({ title: '容量', value: '24 人 / 场' }),
      row({ title: '满员后开启候补', value: '已开', tone: 'ok' }),
      row({ title: '候补认领窗口', sub: '超时自动顺延给下一位', value: '30 分钟' }),
    ])}${kicker('本场管理')}${card([
      row({ title: '本场名册', value: '12 人' }),
      D.cancelled
        ? row({ title: '取消本场', sub: '会下架本场、处理退款并终止候补', value: '已取消', tone: 'dim' })
        : row({ title: '取消本场', sub: '会下架本场、处理退款并终止候补', chev: true, cb: 'dirCancel' }),
    ])}</div>`;
  }

  P.page({
    id: 'club-director',
    title: '活动导演台',
    area: '俱乐部 · 主理人',
    route: '/pages/club/topic-detail/index (导演台)',
    states: ['running', 'confirmed', 'selfrun', 'ended', 'preparing', 'recap', 'series', 'loading', 'error', 'network', 'empty'],
    nav: (ctx) => {
      const key = alias(ctx.state);
      if (key === 'preparing') return { title: '准备总览' };
      if (key === 'recap') return { title: '活动复盘' };
      if (key === 'series') return { title: '场次系列' };
      if (key === 'loading' || key === 'error' || key === 'network' || key === 'empty') return { title: '活动导演台' };
      return { title: '', clear: true };
    },
    sheets: {
      members: membersSheet,
      merchants: merchantsSheet,
      more: moreSheet,
      code: codeSheet,
      rules: rulesSheet,
      broadcast: broadcastSheet,
      chapter: chapterSheet,
      teams: teamsSheet,
      roles: rolesSheet,
      incident: incidentSheet,
    },
    render: ({ state }) => {
      const key = alias(state);
      if (key === 'loading') return `<div class="cdirect-sk" role="status" aria-label="正在加载"><i></i><i></i><i></i><i></i></div>`;
      if (key === 'error') return ui.error({ title: '导演台读取失败', detail: '活动导演台暂时无法打开', label: '重新加载', on: { state: 'running' } });
      if (key === 'network') return ui.error({ title: '网络连接失败', detail: '活动导演台暂时无法打开', label: '重新连接', on: { state: 'running' } });
      if (key === 'empty') return ui.empty({ title: '还没有可管理的活动局', detail: '先从俱乐部管理区开一场，再进入导演台。' });
      if (key === 'preparing') return prepPage();
      if (key === 'recap') return recapPage();
      if (key === 'series') return seriesPage();
      if (key === 'confirmed' || key === 'ended' || key === 'selfrun') return activity(key);
      return activity('running');
    },
  });

  B.fn.dirCopy = (phone) => B.copy(phone, '已复制');
  B.fn.dirMem = (id) => { D.mem = id; replaceSheet('members'); };
  B.fn.dirBcOpen = () => { readFields(); P.openSheet('broadcast'); };
  B.fn.dirBcScope = (id) => { D.scope = id; replaceSheet('broadcast'); };
  B.fn.dirBcTeam = (id) => { D.teams[id] = !D.teams[id]; replaceSheet('broadcast'); };
  B.fn.dirBcRole = (id) => { D.rolePick = id; replaceSheet('broadcast'); };
  B.fn.dirBcSend = () => {
    readFields();
    const prev = bcPreview();
    if (!prev.ready || !String(D.bc || '').trim()) { P.toast('接收范围待确认时不能发送'); return; }
    P.closeOverlays();
    P.haptic('success');
    P.toast('已发送给 ' + prev.n + ' 人');
  };
  B.fn.dirEdit = () => P.toast('名称、封面、剧情、日期、票价都在编辑主题页改。');
  B.fn.dirEditDate = () => P.toast('编辑只影响未来且无报名、无结算事实的场次');
  B.fn.dirAddDate = () => P.toast('按重复方式批量生成');
  B.fn.dirSeries = () => later(() => P.nav.setState('series'));
  B.fn.dirRules = () => later(() => P.openSheet('rules'));
  B.fn.dirEndTheme = () => P.toast('停止售卖，未核销的票原价退回。不可撤回。');
  B.fn.dirEnd = () => t2({
    title: '确认结束活动?',
    msg: '结束后将停止玩家继续提交，并等待服务端生成复盘。',
    cancel: '再想想',
    ok: '结束活动',
    cb: 'dirEndOk',
  });
  B.fn.dirEndOk = () => { P.closeOverlays(); P.haptic('success'); P.nav.setState('ended'); };
  B.fn.dirStart = () => P.toast('还有 1 个站点未准备。准备未完成，暂时不能开局。');
  B.fn.dirWho = (id) => { D.who = id; replaceSheet('roles'); };
  B.fn.dirRole = (id) => { D.role = id; replaceSheet('roles'); };
  B.fn.dirRoleOk = () => {
    const name = ROLE_PEOPLE[D.who] || '林小满';
    const role = (ROLE_CHIPS.find((r) => r.id === D.role) || ROLE_CHIPS[1]).label;
    P.closeOverlays();
    P.haptic('success');
    P.toast('已分配：' + name + ' · ' + role);
  };
  B.fn.dirTake = () => P.toast('来源角色待确认时不可接管');
  B.fn.dirUnlock = () => { P.closeOverlays(); P.haptic('success'); P.toast('已解锁「第二章 · 霓虹拾光」'); };
  B.fn.dirMode = (id) => { D.mode = id; replaceSheet('incident'); };
  B.fn.dirIncidentOk = () => {
    const label = { pause: '暂停本站', fallback: '兜底完成', reject: '驳回重交' }[D.mode] || '暂停本站';
    P.closeOverlays();
    P.haptic('success');
    P.toast('已按「' + label + '」处理');
  };
  B.fn.dirCancel = () => t2({
    title: '确认取消本场?',
    msg: '会下架本场、处理退款并终止候补。已核销的部分不退。',
    cancel: '再想想',
    ok: '取消本场',
    cb: 'dirCancelOk',
  });
  B.fn.dirCancelOk = () => { D.cancelled = true; P.closeOverlays(); P.haptic('warning'); P.nav.setState('series'); };
  B.fn.dirBoard = () => { D.board = !D.board; B.rr('recap'); };
})(window.Proto);
