/* studio · H5 (wave-1224) — 主题工作室：作品数据、复测计划、试玩预注册与评分表.
   Functions / fields / states follow App/StudioPublisherView.swift (StudioPublisherMetrics, StudioWeekPicker,
   StudioRetestPlan / StudioRetestEditor), App/StudioRemotePreviewAPI.swift (StudioWeekly.Band / Share, release weeks),
   App/StudioVaultView.swift (StudioReleaseLibrary reportsOnly, StudioJourneyRows), App/StudioTrialPanel.swift
   (two independent reviews, SEALED evidence, failure reasons) and App/StudioPublisherGrant.swift (grant states).
   All titles, people and numbers are invented sample content. No story text, no solutions.
   Rules kept from the source: people (普通主题 · 去重参与者) and rooms (工作室版本 · 开局房间) are never summed or shown
   in one figure; only the last four complete, sealed weeks; bands below 5 show 样本不足, never 0; 0% only when confirmed. */
(function (P) {
  'use strict';
  const ui = P.ui; const esc = P.esc; const fkOf = () => P.fk || null;
  const I = (n, s) => P.icon(n, s || 18);
  const A = (o) => ui.attrs(o);

  Object.assign(P.icons, {
    'sth5-chart': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M5 20V11M12 20V5M19 20v-7"/>',
    'sth5-check': '<path fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" d="m5 12.5 4.5 4.5L19 7.5"/>',
    'sth5-circle': '<circle cx="12" cy="12" r="8.5" fill="none" stroke="currentColor" stroke-width="1.8"/>',
    'sth5-done': '<circle cx="12" cy="12" r="9.5" fill="currentColor"/><path fill="none" stroke="var(--bg,#15110D)" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" d="m7.5 12.3 3 3 6-6.3"/>',
    'sth5-door': '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" d="M6 20V5.5A1.5 1.5 0 0 1 7.5 4h9A1.5 1.5 0 0 1 18 5.5V20M4 20h16"/><circle cx="14.5" cy="12.5" r="1.1" fill="currentColor"/>',
    'sth5-flag': '<path fill="currentColor" d="M5 3h1.8v18H5zM8 4h10l-2.4 4L18 12H8z"/>',
  });
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, {
    'permission-denied': '无权限', 'small-sample': '样本不足', 'no-weeks': '尚无完整周', 'rate-limited': '查询过频', reconciling: '核对中',
    saved: '已保存', conflict: '版本冲突', unconfirmed: '结果待核实', 'testers-empty': '未邀请', results: '复测结果', resolved: '已解决',
    unregistered: '未预注册', preregistered: '已预注册', 'scoring-b': '评审 B', compare: '对比', 'joint-done': '复评完成', blocked: '有阻断项', submitted: '已提交',
  });
  const parent = () => (P.pages['studio-home'] ? 'studio-home' : 'template');

  /* ---------------- style (scoped .sth5) ---------------- */
  if (!document.getElementById('sth5-style')) {
    const st = document.createElement('style'); st.id = 'sth5-style';
    st.textContent = `
.sth5{padding-bottom:120px}
.sth5 .group{margin:0 16px}
.sth5 .group-title{margin:24px 32px 7px}
.sth5 .group-foot{margin:7px 32px 0}
.sth5-sub{margin:-6px 16px 14px;color:var(--ink3);font:400 13px/18px var(--sys)}
.sth5-seg{margin:0 0 4px}
.sth5-wk{margin:14px 16px 0}
.sth5-cap{margin:8px 32px 0;color:var(--ink3);font:400 12px/16px var(--sys)}
.sth5-kv{display:flex;align-items:center;gap:12px;min-height:44px;padding:0 16px;position:relative}
.sth5-kv+.sth5-kv::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
.sth5-kv b{flex:1;font:400 16px/21px var(--sys);color:var(--ink)}
.sth5-kv span{font:400 16px/21px var(--sys);color:var(--ink2);font-variant-numeric:tabular-nums;text-align:right}
.sth5-kv span.ns{color:var(--ink3)}
.sth5-ns{display:inline-flex;align-items:center;gap:4px;color:var(--ink3)}
.sth5-ns::before{content:"";width:9px;height:9px;border-radius:2px;border:1.2px dashed currentColor}
.sth5-hero{display:grid;grid-template-columns:1fr 1fr;margin:0 16px;border-radius:20px;background:var(--elev);overflow:hidden}
.sth5-hero>div{padding:16px}
.sth5-hero>div+div{box-shadow:inset .5px 0 0 var(--line)}
.sth5-hero b{display:block;font:700 26px/32px var(--sysd);letter-spacing:-.3px;font-variant-numeric:tabular-nums;color:var(--ink)}
.sth5-hero b.ns{font-size:20px;color:var(--ink3)}
.sth5-hero span{display:block;margin-top:4px;font:400 13px/18px var(--sys);color:var(--ink3)}
/* week strip: ordinal band columns, one series, one hue */
.sth5-strip{margin:0 16px;padding:16px 16px 12px;border-radius:20px;background:var(--elev)}
.sth5-strip-h{display:flex;justify-content:space-between;align-items:baseline;margin-bottom:12px}
.sth5-strip-h b{font:600 15px/20px var(--sys);color:var(--ink)}
.sth5-strip-h span{font:400 13px/18px var(--sys);color:var(--ink2);font-variant-numeric:tabular-nums}
.sth5-cols{display:grid;grid-template-columns:repeat(4,1fr);gap:10px;height:96px;align-items:end;border-bottom:.5px solid var(--line)}
.sth5-col{position:relative;height:100%;display:flex;align-items:flex-end;justify-content:center;border:0;background:none;padding:0;cursor:pointer}
.sth5-col i{display:block;width:28px;border-radius:4px 4px 0 0;background:var(--accent);opacity:.42;transform-origin:bottom;transition:opacity .2s,transform .5s var(--spring)}
.sth5-col.sel i{opacity:1}
.sth5-col i.ns{height:24px!important;background:none;border:1.2px dashed var(--ink3);border-bottom:0;opacity:.8}
.sth5-col i.z{height:2px!important}
.sth5-axis{display:grid;grid-template-columns:repeat(4,1fr);gap:10px;margin-top:6px;text-align:center;font:400 11px/14px var(--sys);color:var(--ink3);font-variant-numeric:tabular-nums}
.sth5-axis .sel{color:var(--ink);font-weight:600}
.sth5-ticks{display:flex;justify-content:space-between;margin-top:8px;font:400 11px/14px var(--sys);color:var(--ink3)}
@media (prefers-reduced-motion:reduce){.sth5-col i{transition:none}}
/* range bars (share bands) */
.sth5-rb{position:relative;flex:0 0 112px;height:8px;border-radius:4px;background:var(--raised);overflow:hidden}
.sth5-rb i{position:absolute;top:0;bottom:0;border-radius:4px;background:var(--accent)}
.sth5-rb i.lo{opacity:1}.sth5-rb i.hi{opacity:.38}
.sth5-rb.ns{background:none;border:1.2px dashed var(--ink3);box-sizing:border-box}
.sth5-scene{display:block;padding:12px 16px;position:relative;cursor:pointer}
.sth5-scene+.sth5-scene::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
.sth5-scene:active{background:rgba(255,255,255,.05)}
.sth5-scene .r1{display:flex;align-items:center;gap:12px}
.sth5-scene .r1 b{flex:1;font:400 16px/21px var(--sys);color:var(--ink)}
.sth5-scene .r1 em{font-style:normal;font:400 14px/19px var(--sys);color:var(--ink2);min-width:84px;text-align:right;font-variant-numeric:tabular-nums}
.sth5-scene .det{display:grid;grid-template-columns:1fr 1fr;gap:4px 12px;margin-top:8px;font:400 13px/18px var(--sys);color:var(--ink3)}
.sth5-scene .det span b{font-weight:400;color:var(--ink2)}
.sth5-scene .det[hidden]{display:none}
.sth5-banner{display:flex;gap:10px;align-items:flex-start;margin:0 16px 14px;padding:12px 14px;border-radius:16px;background:var(--elev);font:400 14px/19px var(--sys);color:var(--ink)}
.sth5-banner svg{flex:0 0 auto;margin-top:1px}
.sth5-banner.warn{background:rgba(255,159,10,.14)}.sth5-banner.warn svg{color:#FFB340}
.sth5-banner.err{background:rgba(255,105,97,.14)}.sth5-banner.err svg{color:var(--red)}
.sth5-banner.ok{background:rgba(95,194,164,.14)}.sth5-banner.ok svg{color:var(--green)}
.sth5-banner .tx{flex:1}
.sth5-banner .tx b{display:block;font-weight:600}
.sth5-banner .acts{display:flex;gap:8px;margin-top:10px;flex-wrap:wrap}
.sth5-pill{height:32px;padding:0 14px;border:0;border-radius:16px;background:var(--raised);color:var(--ink);font:600 14px/1 var(--sys);cursor:pointer;transition:transform .18s var(--spring)}
.sth5-pill:active{transform:scale(.96)}
.sth5-pill.danger{color:var(--red)}
.sth5-chip{display:inline-flex;align-items:center;height:22px;padding:0 8px;border-radius:11px;background:var(--raised);color:var(--ink2);font:500 12px/1 var(--sys);white-space:nowrap}
.sth5-chip.ok{color:var(--green);background:rgba(95,194,164,.14)}
.sth5-chip.warn{color:#FFB340;background:rgba(255,159,10,.14)}
.sth5-chip.bad{color:var(--red);background:rgba(255,105,97,.14)}
.sth5-row{display:flex;align-items:center;gap:12px;min-height:52px;padding:10px 16px;position:relative;cursor:pointer}
.sth5-row+.sth5-row::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
.sth5-row:active{background:rgba(255,255,255,.05)}
.sth5-row .tx{flex:1;min-width:0}
.sth5-row .tx b{display:block;font:400 16px/21px var(--sys);color:var(--ink);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.sth5-row .tx span{display:block;margin-top:2px;font:400 13px/18px var(--sys);color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.sth5-row .v{font:400 15px/20px var(--sys);color:var(--ink2);font-variant-numeric:tabular-nums;white-space:nowrap}
.sth5-row .chev{color:var(--ink3);opacity:.6;flex:0 0 auto}
.sth5-row.off{opacity:.5}
.sth5-av{width:32px;height:32px;border-radius:50%;display:grid;place-items:center;background:var(--raised);color:var(--ink);font:600 13px/1 var(--sys);flex:0 0 auto}
.sth5-chk{flex:0 0 auto;color:var(--ink3);display:grid;place-items:center}
.sth5-chk.on{color:var(--green)}
.sth5-w{flex:0 0 auto;width:30px;text-align:center;font:600 12px/22px var(--sys);border-radius:8px;background:var(--raised);color:var(--ink2);font-variant-numeric:tabular-nums}
.sth5-sc{flex:0 0 auto;min-width:30px;text-align:right;font:600 17px/22px var(--sysd);color:var(--ink);font-variant-numeric:tabular-nums}
.sth5-sc.u{color:var(--ink3);font-weight:400}
.sth5-gap{flex:0 0 auto;font:600 13px/1 var(--sys);color:#FFB340}
.sth5-cmp{display:flex;gap:6px;align-items:center;font:400 15px/20px var(--sys);color:var(--ink2);font-variant-numeric:tabular-nums}
.sth5-cmp i{font-style:normal;color:var(--ink3)}
.sth5-tot{display:grid;grid-template-columns:repeat(3,1fr);margin:0 16px;border-radius:20px;background:var(--elev)}
.sth5-tot>div{padding:14px 14px 12px}
.sth5-tot>div+div{box-shadow:inset .5px 0 0 var(--line)}
.sth5-tot b{display:block;font:700 24px/30px var(--sysd);font-variant-numeric:tabular-nums;color:var(--ink)}
.sth5-tot span{display:block;margin-top:2px;font:400 12px/16px var(--sys);color:var(--ink3)}
.sth5-blk-h{display:flex;align-items:center;gap:10px;margin:0 16px;padding:14px 16px;border-radius:20px;background:var(--elev);cursor:pointer;border:0;width:calc(100% - 32px);color:inherit;font:inherit;text-align:left}
.sth5-blk-h .tx{flex:1}
.sth5-blk-h .tx b{display:block;font:600 16px/21px var(--sys);color:var(--ink)}
.sth5-blk-h .tx span{display:block;margin-top:2px;font:400 13px/18px var(--sys);color:var(--ink3)}
.sth5-blk-h .cv{color:var(--ink3);transition:transform .3s var(--spring)}
.sth5-blk-h.open .cv{transform:rotate(90deg)}
.sth5-blk-h.open{border-radius:20px 20px 0 0}
.sth5-blk{margin:0 16px;border-radius:0 0 20px 20px;background:var(--elev);overflow:hidden;box-shadow:inset 0 .5px 0 var(--line)}
.sth5-blk[hidden]{display:none}
.sth5-lock{display:flex;align-items:center;gap:6px;margin:0 32px 8px;font:400 13px/18px var(--sys);color:var(--ink3)}
.sth5-ins{animation:sth5in .42s var(--spring) both}
@keyframes sth5in{from{opacity:0;transform:translateY(8px)}to{opacity:1;transform:none}}
@media (prefers-reduced-motion:reduce){.sth5-ins{animation:none}}
/* score sheet */
.sth5-sh{padding:0 16px 24px}
.sth5-sh h5{margin:4px 0 4px;font:600 17px/22px var(--sys);color:var(--ink)}
.sth5-sh .w{font:400 13px/18px var(--sys);color:var(--ink3)}
.sth5-grid{display:grid;grid-template-columns:repeat(6,1fr);gap:8px;margin:16px 0 8px}
.sth5-grid button{height:44px;border:0;border-radius:22px;background:var(--fk-sys,rgba(118,104,88,.24));color:var(--ink);font:600 17px/1 var(--sysd);font-variant-numeric:tabular-nums;cursor:pointer;transition:transform .18s var(--spring),background .2s}
.sth5-grid button:active{transform:scale(.94)}
.sth5-grid button.sel{background:var(--fk-pri,#F2EBDF);color:var(--fk-on-pri,#15110D)}
.sth5-grid button.unk{grid-column:span 1;font:500 14px/1 var(--sys)}
.sth5-ev{display:block;width:100%;box-sizing:border-box;min-height:96px;margin-top:12px;padding:14px 16px;border:0;border-radius:20px;background:var(--fk-fill,#231D17);color:var(--ink);font:400 16px/22px var(--sys);resize:none;outline:none}
.sth5-ev::placeholder{color:var(--ph,#8C8070)}
.sth5-two{display:grid;grid-template-columns:1fr 1fr;gap:10px;margin-top:12px}
.sth5-two>div{padding:12px;border-radius:16px;background:var(--fk-fill,#231D17)}
.sth5-two b{display:block;font:700 22px/28px var(--sysd);color:var(--ink)}
.sth5-two span{display:block;margin-top:4px;font:400 13px/18px var(--sys);color:var(--ink2)}
.sth5-sh .fk-btn{margin-top:16px;width:100%}
.sth5-btn{display:flex;align-items:center;justify-content:center;width:100%;height:52px;margin-top:16px;border:0;border-radius:26px;background:var(--fk-pri,#F2EBDF);color:var(--fk-on-pri,#15110D);font:600 17px/1 var(--sys);cursor:pointer;transition:transform .18s var(--spring)}
.sth5-btn:active{transform:scale(.97)}
.sth5-btn.alt{background:var(--fk-sec,#2E261F);color:var(--ink)}
.sth5-btn[aria-disabled="true"]{opacity:.4;pointer-events:none}
.sth5-dock{position:sticky;bottom:0;z-index:15;padding:14px 16px 30px;background:linear-gradient(color-mix(in srgb,var(--bg) 0%,transparent),var(--bg) 24px)}
.sth5-dock .sth5-btn{margin-top:0}
.sth5-dock .sth5-btn+.sth5-btn{margin-top:10px}
.sth5-dock .sth5-btn.busy{pointer-events:none}
.sth5-dock .sth5-btn.busy span{display:none}
.sth5-dock .sth5-btn.busy::after{content:"";width:20px;height:20px;border-radius:50%;border:2px solid currentColor;border-right-color:transparent;animation:spin .8s linear infinite}
.sth5-stp{display:flex;align-items:center;gap:0;border-radius:16px;background:var(--fk-sys,rgba(118,104,88,.24));overflow:hidden}
.sth5-stp button{width:44px;height:32px;border:0;background:none;color:var(--ink);font:500 20px/1 var(--sys);cursor:pointer}
.sth5-stp button+button{box-shadow:inset .5px 0 0 var(--line)}
`;
    document.head.appendChild(st);
  }

  /* ---------------- shared bits ---------------- */
  const NS = '样本不足';
  const BAND = { NONE: ['暂无数据', 0], PENDING: [NS, -1], FIVE: ['5–9', 1], TEN: ['10–24', 2], TWENTY_FIVE: ['25–99', 3], HUNDRED: ['100+', 4] };
  const SHARE = { NONE: ['暂无数据', null], PENDING: [NS, null], ZERO: ['0%', [0, 0]], LOW: ['< 40%', [0, 40]], MEDIUM: ['40–70%', [40, 70]], HIGH: ['≥ 70%', [70, 100]] };
  const STARS = { NONE: '暂无评分', PENDING: NS, UNDER_THREE: '不足 3 星', THREE_TO_FOUR: '3–4 星', FOUR_PLUS: '4 星及以上' };
  const val = (lab) => (lab === NS ? `<span class="sth5-ns">${NS}</span>` : esc(lab));
  const kv = (k, v) => `<div class="sth5-kv"><b>${esc(k)}</b><span>${val(v)}</span></div>`;
  const card = (rows, title, foot) => `${title ? `<div class="group-title">${esc(title)}</div>` : ''}<div class="group">${rows.join('')}</div>${foot ? `<div class="group-foot">${esc(foot)}</div>` : ''}`;
  const banner = (kind, icon, title, sub, acts) => `<div class="sth5-banner ${kind}">${I(icon, 18)}<div class="tx"><b>${esc(title)}</b>${sub ? `<span>${esc(sub)}</span>` : ''}${acts ? `<div class="acts">${acts}</div>` : ''}</div></div>`;
  const pill = (t, on, danger) => `<button class="sth5-pill${danger ? ' danger' : ''}"${A(on)}>${esc(t)}</button>`;
  const chev = I('chev', 14).replace('<svg', '<svg class="chev"');
  const WEEKS = ['11-23', '11-30', '12-07', '12-14'];
  const weekSeg = (sel) => `<div class="sth5-wk">${ui.seg(WEEKS, sel, null, 'segmented').replace('data-seg', 'data-seg data-sth5-week')}</div><div class="sth5-cap">UTC 周一起 · 本周 12-21 未结算 · 已封存</div>`;
  const rateLimited = () => banner('warn', 'clock', '查询过于频繁', '稍后再刷新', pill('知道了', { toast: '1 分钟后可刷新' }));
  const deniedBox = () => ui.noPermission({ title: '发布者授权已失效', detail: '授权过期或被撤销', action: { label: '查看授权', on: { toast: '发布者授权 · 已过期' } } });

  /* the four-week band strip: ordinal height by band, 样本不足 dashed, one hue; tap = pick week */
  const strip = (title, bands, sel) => {
    const cols = bands.map((b, i) => {
      const d = BAND[b]; const h = d[1] > 0 ? (d[1] / 4) * 100 : 0;
      const cls = d[1] < 0 ? 'ns' : d[1] === 0 ? 'z' : '';
      return `<button class="sth5-col${i === sel ? ' sel' : ''}" data-sth5-col="${i}" aria-label="${esc(WEEKS[i] + ' ' + d[0])}"><i class="${cls}" style="height:${h}%"></i></button>`;
    }).join('');
    return `<div class="sth5-strip" data-sth5-strip='${esc(JSON.stringify(bands))}'><div class="sth5-strip-h"><b>${esc(title)}</b><span data-sth5-strip-v>${esc(BAND[bands[sel]][0])}</span></div>
      <div class="sth5-cols">${cols}</div><div class="sth5-axis">${WEEKS.map((w, i) => `<span class="${i === sel ? 'sel' : ''}">${w}</span>`).join('')}</div>
      <div class="sth5-ticks"><span>分档：5–9 · 10–24 · 25–99 · 100+</span><span class="sth5-ns">${NS}</span></div></div>`;
  };
  const rangeBar = (code) => {
    const r = SHARE[code][1];
    if (!r) return `<span class="sth5-rb ns" aria-hidden="true"></span>`;
    if (r[1] === 0) return `<span class="sth5-rb" aria-hidden="true"><i class="lo" style="left:0;width:2px"></i></span>`;
    return `<span class="sth5-rb" aria-hidden="true"><i class="lo" style="left:0;width:${r[0]}%"></i><i class="hi" style="left:${r[0]}%;width:${r[1] - r[0]}%"></i></span>`;
  };
  const bindWeeks = (root, redraw) => {
    const seg = root.querySelector('[data-sth5-week]');
    const pick = (i) => {
      if (seg) { seg.querySelectorAll('button').forEach((b) => b.classList.toggle('sel', +b.dataset.p === i)); if (ui.placeThumb) ui.placeThumb(seg, seg.querySelector(`button[data-p="${i}"]`)); }
      root.querySelectorAll('.sth5-strip').forEach((s) => {
        const bands = JSON.parse(s.dataset.sth5Strip);
        s.querySelectorAll('.sth5-col').forEach((c) => c.classList.toggle('sel', +c.dataset.sth5Col === i));
        s.querySelectorAll('.sth5-axis span').forEach((c, k) => c.classList.toggle('sel', k === i));
        s.querySelector('[data-sth5-strip-v]').textContent = BAND[bands[i]][0];
      });
      redraw(i);
      if (P.haptic) P.haptic('selection');
    };
    if (seg) seg.addEventListener('click', (e) => { const b = e.target.closest('button[data-p]'); if (b) pick(+b.dataset.p); });
    root.querySelectorAll('[data-sth5-col]').forEach((c) => c.addEventListener('click', () => pick(+c.dataset.sth5Col)));
  };

  /* ---------------- sample data (invented) ---------------- */
  const TOPICS = [
    { id: 4102, title: '旧城门的钟', sub: '6 关 · 在架', bands: ['TEN', 'TWENTY_FIVE', 'TWENTY_FIVE', 'TEN'] },
    { id: 4117, title: '江边电报站', sub: '5 关 · 在架', bands: ['FIVE', 'FIVE', 'TEN', 'FIVE'] },
    { id: 4135, title: '梧桐巷寻声', sub: '4 关 · 在架', bands: ['PENDING', 'PENDING', 'FIVE', 'PENDING'] },
  ];
  const VERSIONS = [
    { id: 'v3', title: '雨巷邮差', ver: 3, sub: '#A3F1 · 第 3 版', bands: ['FIVE', 'TEN', 'TEN', 'TEN'] },
    { id: 'v2', title: '雨巷邮差', ver: 2, sub: '#A3F1 · 第 2 版 · 已下架', bands: ['TEN', 'FIVE', 'PENDING', 'NONE'] },
    { id: 'v1', title: '灯塔夜课', ver: 1, sub: '#C07B · 第 1 版', bands: ['PENDING', 'PENDING', 'PENDING', 'FIVE'] },
  ];
  const TOPIC_WEEK = (w, small) => small ? { players: 'PENDING', completion: 'PENDING', reviewers: 'PENDING', rating: 'PENDING' }
    : [{ players: 'TEN', completion: 'MEDIUM', reviewers: 'FIVE', rating: 'THREE_TO_FOUR' }, { players: 'TEN', completion: 'HIGH', reviewers: 'FIVE', rating: 'FOUR_PLUS' },
      { players: 'TWENTY_FIVE', completion: 'MEDIUM', reviewers: 'TEN', rating: 'FOUR_PLUS' }, { players: 'TEN', completion: 'MEDIUM', reviewers: 'PENDING', rating: 'PENDING' }][w];
  const NODES = [
    { id: 1, t: '钟楼下', w: ['LOW', 'LOW', 'LOW', 'ZERO'], h: ['LOW', 'LOW', 'LOW', 'LOW'] },
    { id: 2, t: '石阶与门牌', w: ['MEDIUM', 'MEDIUM', 'HIGH', 'MEDIUM'], h: ['MEDIUM', 'HIGH', 'HIGH', 'MEDIUM'] },
    { id: 3, t: '旧报亭', w: ['LOW', 'LOW', 'LOW', 'LOW'], h: ['LOW', 'ZERO', 'LOW', 'LOW'] },
    { id: 4, t: '河堤转角', w: ['PENDING', 'LOW', 'LOW', 'PENDING'], h: ['PENDING', 'LOW', 'LOW', 'PENDING'] },
    { id: 5, t: '城门之上', w: ['LOW', 'MEDIUM', 'LOW', 'LOW'], h: ['LOW', 'MEDIUM', 'MEDIUM', 'LOW'] },
    { id: 6, t: '新关卡', w: [null, null, null, 'PENDING'], h: [null, null, null, 'PENDING'] },
  ];
  const SCENES = [
    { s: 1, pass: ['HIGH', 'HIGH', 'HIGH', 'HIGH'], d: ['LOW', 'LOW', 'PENDING', 'LOW'] },
    { s: 2, pass: ['HIGH', 'MEDIUM', 'HIGH', 'HIGH'], d: ['LOW', 'MEDIUM', 'PENDING', 'LOW'] },
    { s: 3, pass: ['MEDIUM', 'LOW', 'MEDIUM', 'MEDIUM'], d: ['HIGH', 'HIGH', 'MEDIUM', 'MEDIUM'] },
    { s: 4, pass: ['HIGH', 'MEDIUM', 'HIGH', 'HIGH'], d: ['LOW', 'LOW', 'LOW', 'ZERO'] },
    { s: 5, pass: ['PENDING', 'MEDIUM', 'MEDIUM', 'HIGH'], d: ['PENDING', 'PENDING', 'LOW', 'LOW'] },
  ];
  const VWEEK = [{ completion: 'MEDIUM' }, { completion: 'LOW' }, { completion: 'MEDIUM' }, { completion: 'MEDIUM' }];

  /* ================= 1 · studio-insights (作品数据) ================= */
  const listTopics = (w, small) => TOPICS.map((t) => {
    const b = small ? 'PENDING' : t.bands[w];
    return `<div class="sth5-row sth5-ins"${A({ push: 'studio-insight-topic', params: { id: t.id } })}><div class="tx"><b>${esc(t.title)}</b><span>${esc(t.sub)}</span></div><span class="v">${val(BAND[b][0])}</span>${chev}</div>`;
  }).join('');
  const listVersions = (w, small) => VERSIONS.map((v) => {
    const b = small ? 'PENDING' : v.bands[w];
    return `<div class="sth5-row sth5-ins"${A({ push: 'studio-insight-version', params: { id: v.id }, pstate: v.id === 'v1' ? 'reconciling' : 'normal' })}><div class="tx"><b>《${esc(v.title)}》</b><span>${esc(v.sub)}</span></div><span class="v">${val(BAND[b][0])}</span>${chev}</div>`;
  }).join('');
  const insightsBody = (w, small, tab) => tab === 1
    ? `<div class="group-title">工作室版本 · 本版开局房间</div><div class="group" data-sth5-list>${listVersions(w, small)}</div><div class="group-foot">同局多人只计一间房</div>`
    : `<div class="group-title">在架主题 · 去重参与者</div><div class="group" data-sth5-list>${listTopics(w, small)}</div><div class="group-foot">按当周新增进度或有效报名去重</div>`;

  P.page({
    id: 'studio-insights', title: '作品数据', area: '主题工作室', route: null, parent: parent(),
    states: ['normal', 'versions', 'small-sample', 'no-weeks', 'empty', 'loading', 'error', 'offline', 'rate-limited', 'permission-denied'],
    nav: { right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '刷新', toast: '已刷新 · 12-21 12:26' }, { t: '统计口径', sheet: 'sth5-rules' }, { t: '发布者授权', toast: '授权有效 · 至 2027-03-31' }] } } }] },
    sheets: {
      'sth5-rules': () => ({ title: '统计口径', html: `<div class="sth5" style="padding-bottom:24px">${card([
        kv('人数', '在架主题 · 去重'), kv('房间', '工作室版本 · 开局'), kv('合计', '人数与房间不相加'), kv('统计周', '最近 4 个完整周'), kv('封存', '首次读取后不变'), kv('分档', '满 5 才分档'), kv(NS, '不足 5 · 不是 0'), kv('0%', '已确认零次'),
      ])}</div>` }),
    },
    render: ({ state }) => {
      const tab = state === 'versions' ? 1 : 0;
      const head = `<div class="sth5-sub">发布者 · 仅本人可见</div><div class="sth5-seg">${ui.seg(['在架主题 · 人数', '工作室版本 · 房间'], tab, null, 'segmented').replace('data-seg', 'data-seg data-sth5-tab')}</div>`;
      if (state === 'loading') return `<div class="sth5">${head}<div class="pad" style="margin-top:14px"><div class="sk" style="height:36px;border-radius:18px"></div></div>${ui.skeleton('list')}</div>`;
      if (state === 'error') return `<div class="sth5">${head}${ui.error({ detail: '已有数据未更新' })}</div>`;
      if (state === 'permission-denied') return `<div class="sth5">${deniedBox()}</div>`;
      if (state === 'empty') return `<div class="sth5">${head}${ui.empty({ icon: 'sth5-chart', title: '还没有在架作品', detail: '上架后按周统计', action: { label: '去送审', on: { toast: '打开我的已审版本' } } })}</div>`;
      if (state === 'no-weeks') return `<div class="sth5">${head}${ui.empty({ icon: 'calendar', title: '尚无完整周', detail: '12-21 这周结束后封存第一周', action: { label: '统计口径', on: { sheet: 'sth5-rules' } } })}</div>`;
      const small = state === 'small-sample'; const w = 3;
      const pre = state === 'offline' ? ui.offline() : state === 'rate-limited' ? rateLimited() : small ? banner('', 'info', '各项都不足 5', `显示${NS}，不按 0 计`) : '';
      return `<div class="sth5">${pre}${head}${weekSeg(w)}<div data-sth5-body>${insightsBody(w, small, tab)}</div>
        <div class="group-title">复测</div><div class="group">${ui.cell({ icon: 'calendar', title: '复测计划', value: '2 个进行中', on: { push: 'studio-retest' } })}${ui.cell({ icon: 'star', title: '试玩评分表', value: '第 3 版', on: { push: 'studio-scoring' } })}</div></div>`;
    },
    bind: (root, ctx) => {
      let tab = ctx.state === 'versions' ? 1 : 0; let w = 3; const small = ctx.state === 'small-sample';
      const body = root.querySelector('[data-sth5-body]');
      const draw = () => { if (body) body.innerHTML = insightsBody(w, small, tab); };
      bindWeeks(root, (i) => { w = i; draw(); });
      const ts = root.querySelector('[data-sth5-tab]');
      if (ts) ts.addEventListener('click', (e) => { const b = e.target.closest('button[data-p]'); if (!b || !body) return; tab = +b.dataset.p; draw(); });
    },
  });

  /* ================= 2 · studio-insight-topic (主题 · 按参与者) ================= */
  const nodeRows = (w, small) => NODES.map((n) => {
    const wr = n.w[w]; const hn = n.h[w];
    if (!wr) return `<div class="sth5-row off"${A({ toast: '该周未收录此关' })}><div class="tx"><b>${esc(n.t)} · #${n.id}</b><span>该周未收录</span></div></div>`;
    const W = small ? 'PENDING' : wr; const H = small ? 'PENDING' : hn;
    return `<div class="sth5-row"${A({ push: 'studio-retest', params: { scope: 'topic', title: `${n.t} · #${n.id}` } })}><div class="tx"><b>${esc(n.t)} · #${n.id}</b><span>曾答错 ${SHARE[W][0]} · 曾用提示 ${SHARE[H][0]}</span></div>${rangeBar(W)}${chev}</div>`;
  }).join('');
  const topicWeek = (w, small) => {
    const d = TOPIC_WEEK(w, small);
    return `${card([kv('路线玩家', BAND[d.players][0]), kv('完成比例', SHARE[d.completion][0])], '本周')}
      ${card([kv('评分人数', BAND[d.reviewers][0]), kv('平均星级', STARS[d.rating])], '星级评价', '先按人均分，再按人平均')}
      <div class="group-title">关卡 · 曾答错</div><div class="group">${nodeRows(w, small)}</div><div class="group-foot">点关卡写复测计划</div>`;
  };
  P.page({
    id: 'studio-insight-topic', title: '旧城门的钟', area: '主题工作室', route: null, parent: 'studio-insights',
    states: ['normal', 'small-sample', 'loading', 'error', 'offline', 'rate-limited', 'permission-denied', 'empty'],
    nav: { right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '刷新本主题', toast: '已刷新' }, { t: '统计口径', sheet: 'sth5-rules' }] } } }] },
    sheets: { 'sth5-rules': (c) => P.pages['studio-insights'].sheets['sth5-rules'](c) },
    render: ({ state }) => {
      if (state === 'loading') return `<div class="sth5"><div class="pad"><div class="sk" style="height:36px;border-radius:18px"></div><div class="sk" style="height:150px;margin-top:14px;border-radius:20px"></div></div>${ui.skeleton('list')}</div>`;
      if (state === 'error') return `<div class="sth5">${ui.error({ detail: '已有数据未更新' })}</div>`;
      if (state === 'permission-denied') return `<div class="sth5">${deniedBox()}</div>`;
      if (state === 'empty') return `<div class="sth5">${ui.empty({ icon: 'tray', title: '暂无可查看的关卡', detail: '主题已下架或关卡未纳入周报', action: { label: '返回作品数据', on: { back: '' } } })}</div>`;
      const small = state === 'small-sample'; const w = 3; const t = TOPICS[small ? 2 : 0];
      const pre = state === 'offline' ? ui.offline() : state === 'rate-limited' ? rateLimited() : '';
      const bands = small ? ['PENDING', 'PENDING', 'PENDING', 'PENDING'] : t.bands;
      return `<div class="sth5">${pre}<div class="sth5-sub">主题 #${t.id} · 去重参与者</div>${weekSeg(w)}<div style="height:14px"></div>
        ${strip('参与人数', bands, w)}<div data-sth5-body>${topicWeek(w, small)}</div></div>`;
    },
    bind: (root, ctx) => {
      const small = ctx.state === 'small-sample'; const body = root.querySelector('[data-sth5-body]');
      bindWeeks(root, (i) => { if (body) body.innerHTML = topicWeek(i, small); });
    },
  });

  /* ================= 3 · studio-insight-version (工作室版本 · 按房间) ================= */
  const sceneRows = (w) => SCENES.map((s) => {
    const p = s.pass[w]; const d = s.d[w];
    return `<div class="sth5-scene" data-sth5-scene><div class="r1"><b>第 ${s.s} 场</b>${rangeBar(p)}<em>${val(SHARE[p][0])}</em></div>
      <div class="det" hidden><span>曾答错 <b>${SHARE[d][0]}</b></span><span>用时 ≥ 2 分 <b>${SHARE[p === 'PENDING' ? 'PENDING' : 'MEDIUM'][0]}</b></span><span>自报 · 想离开 <b>${SHARE[p === 'PENDING' ? 'PENDING' : 'LOW'][0]}</b></span><span>自报 · 二级提示 <b>${SHARE[d === 'ZERO' ? 'ZERO' : 'PENDING'][0]}</b></span>
      <span style="grid-column:1/-1;margin-top:6px"><button class="sth5-pill"${A({ push: 'studio-retest', params: { scope: 'release', title: `第 3 版 · 第 ${s.s} 场` } })}>第 ${s.s} 场复测计划</button></span></div></div>`;
  }).join('');
  const versionWeek = (w) => `${card([kv('完成比例', SHARE[VWEEK[w].completion][0])], '本周', '完成全稿的房间 ÷ 本版开局房间')}
    <div class="group-title">分场通过</div><div class="group">${sceneRows(w)}</div><div class="group-foot">点一场看明细 · 缺少报告不算零次</div>`;
  P.page({
    id: 'studio-insight-version', title: '雨巷邮差 · 第 3 版', area: '主题工作室', route: null, parent: 'studio-insights',
    states: ['normal', 'reconciling', 'small-sample', 'loading', 'error', 'offline', 'rate-limited', 'permission-denied'],
    nav: { right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '读取各场通过情况', toast: '已读取' }, { t: '试玩评分表', push: 'studio-scoring' }, { t: '统计口径', sheet: 'sth5-rules' }] } } }] },
    sheets: { 'sth5-rules': (c) => P.pages['studio-insights'].sheets['sth5-rules'](c) },
    render: ({ state }) => {
      if (state === 'loading') return `<div class="sth5"><div class="pad"><div class="sk" style="height:36px;border-radius:18px"></div><div class="sk" style="height:150px;margin-top:14px;border-radius:20px"></div></div>${ui.skeleton('list')}</div>`;
      if (state === 'error') return `<div class="sth5">${ui.error({ title: '未能读取本版场景统计', detail: '已有数据未更新' })}</div>`;
      if (state === 'permission-denied') return `<div class="sth5">${deniedBox()}</div>`;
      if (state === 'reconciling') return `<div class="sth5">${banner('warn', 'clock', '本版仍在核对场次', '稍后重新读取', pill('重新读取', { busy: '', 'busy-then': { state: 'normal' } }))}${ui.empty({ icon: 'sth5-door', title: '核对完成后显示', detail: '已开局的房间不受影响' })}</div>`;
      const w = 3; const pre = state === 'offline' ? ui.offline() : state === 'rate-limited' ? rateLimited() : '';
      if (state === 'small-sample') {
        return `<div class="sth5"><div class="sth5-sub">#A3F1 · 开局房间</div>${weekSeg(w)}<div style="height:14px"></div>${strip('本版开局房间', ['PENDING', 'PENDING', 'PENDING', 'PENDING'], w)}
          ${card([kv('完成比例', NS)], '本周')}<div class="group-title">分场通过</div><div class="group">${SCENES.map((s) => `<div class="sth5-scene"${A({ toast: '不足 5 间房 · 不分档' })}><div class="r1"><b>第 ${s.s} 场</b>${rangeBar('PENDING')}<em>${val(NS)}</em></div></div>`).join('')}</div><div class="group-foot">满 5 个独立房间才分档</div></div>`;
      }
      return `<div class="sth5">${pre}<div class="sth5-sub">#A3F1 · 开局房间</div>${weekSeg(w)}<div style="height:14px"></div>
        ${strip('本版开局房间', VERSIONS[0].bands, w)}<div data-sth5-body>${versionWeek(w)}</div></div>`;
    },
    bind: (root) => {
      const body = root.querySelector('[data-sth5-body]');
      const wire = () => root.querySelectorAll('[data-sth5-scene]').forEach((s) => s.addEventListener('click', (e) => {
        if (e.target.closest('button')) return; const d = s.querySelector('.det'); d.hidden = !d.hidden; if (!d.hidden) d.classList.add('sth5-ins');
      }));
      bindWeeks(root, (i) => { if (body) { body.innerHTML = versionWeek(i); wire(); } });
      wire();
    },
  });

  /* ================= 4 · studio-retest (复测计划) ================= */
  const TESTERS = [
    { n: '阿栗', s: ['已完成', 'ok'] }, { n: 'Momo', s: ['已接受', ''] }, { n: '七号', s: ['待回复', 'warn'] },
    { n: '南风', s: ['玩过第 2 版', 'bad'], off: true }, { n: '小禾', s: ['婉拒', ''], off: true },
  ];
  const ROOMS = [{ r: '房间 1', ok: true, t: '42 分' }, { r: '房间 2', ok: true, t: '51 分' }, { r: '房间 3', ok: false, t: '38 分' }];
  const field = (o) => (fkOf() ? (o.area ? fkOf().area(o) : fkOf().field(o)) : `<label class="field"><span>${esc(o.label)}</span><input value="${esc(o.value || '')}"></label>`);
  const pickF = (o) => (fkOf() ? fkOf().pick(o) : `<div class="cell">${esc(o.label)} ${esc(o.value || '')}</div>`);
  const dock = (pri, sec) => `<div class="sth5-dock">${pri}${sec || ''}</div>`;
  const btn = (t, on, o) => `<button class="sth5-btn${o && o.alt ? ' alt' : ''}${o && o.busy ? ' busy' : ''}"${o && o.disabled ? ' aria-disabled="true"' : ''}${o && o.save ? ' data-sth5-save' : ''}${A(on)}><span>${esc(t)}</span></button>`;

  const retestPlan = (st) => {
    const empty = st === 'empty'; const ro = st === 'offline' || st === 'conflict' || st === 'unconfirmed' || st === 'submitting';
    const v = (s) => (empty ? '' : s);
    const fs = [
      field({ k: 'obs', area: true, label: '观察现象与证据', value: v('三间房在第 3 场停留超过 10 分钟，两间用了二级提示'), max: 500, rows: 3 }),
      field({ k: 'chg', area: true, label: '拟修改内容', value: v('门牌线索改为白天也能看清的位置'), max: 500, rows: 2 }),
      pickF({ k: 'ver', label: '目标版本', value: v('第 4 版 · 草稿'), items: [['第 4 版 · 草稿', ''], ['第 3 版 · 在架', '']], sheetTitle: '目标版本' }),
      field({ k: 'crit', area: true, label: '验证条件', value: v('新人 3 间房中至少 2 间不用二级提示通过'), max: 500, rows: 2 }),
      pickF({ k: 'when', label: '复测时间', value: v('12-27 周日 14:00'), items: [['12-26 周六 10:00', ''], ['12-27 周日 14:00', ''], ['01-02 周六 15:00', '']], sheetTitle: '复测时间' }),
    ].join('');
    const rev = empty ? '尚未创建计划' : st === 'saved' ? '计划修订 3' : '计划修订 2';
    const pri = st === 'resolved' ? btn('已复测解决', { toast: '计划已关闭' }, { disabled: true })
      : st === 'unconfirmed' ? btn('只查询结果', { busy: '', 'busy-then': { state: 'saved' } }) + btn('用原请求重试', { busy: '', 'busy-then': { state: 'saved' } }, { alt: 1 })
        : st === 'conflict' ? btn('读取最新计划', { busy: '', 'busy-then': { state: 'normal' } })
          : btn(st === 'saved' ? '已保存' : '保存复测计划', st === 'offline' ? { toast: '离线时不能保存' } : { busy: '', 'busy-then': { state: 'saved' } }, { busy: st === 'submitting', disabled: empty || st === 'offline' || st === 'saved', save: 1 });
    return `<div class="sth5-lock">${I('calendar', 14)}${esc(rev)}</div><div class="pad"${ro ? ' style="pointer-events:none;opacity:.6"' : ''}><div class="fk-body" style="margin-top:0">${fs}${fkOf() ? fkOf().toggle({ k: 'res', label: '已复测解决', on: st === 'resolved' }) : ''}</div></div>
      <div class="group-foot" style="margin-top:10px">仅记匿名现象 · 每次改一处 · 四项必填</div>${dock(pri)}`;
  };
  const retestTesters = (st) => {
    if (st === 'testers-empty') return `${ui.empty({ icon: 'people', title: '还没有邀请测试者', detail: '只邀请没玩过本作的新人', action: { label: '邀请测试者', on: { sheet: 'sth5-invite' } } })}`;
    const rows = TESTERS.map((t, i) => `<div class="sth5-row${t.off ? ' off' : ''}" data-sth5-tester="${i}"${A({ asheet: { title: t.n, items: [{ t: '提醒', toast: `已提醒${t.n}` }, { t: '撤回邀请', destructive: true, dialog: { title: `撤回给${t.n}的邀请？`, ok: '撤回', danger: true, then: { toast: '已撤回' } } }] } })}><span class="sth5-av">${esc(t.n.slice(0, 1))}</span><div class="tx"><b>${esc(t.n)}</b></div><span class="sth5-chip ${t.s[1]}">${esc(t.s[0])}</span></div>`).join('');
    return `${card([kv('需要', '3 人 · 新人'), kv('已接受', '2 人'), kv('不计入', '2 人')], '12-27 周日 14:00')}
      <div class="group-title">测试者</div><div class="group" data-sth5-testers>${rows}</div><div class="group-foot">玩过旧版的人不计入结果</div>
      ${dock(btn('邀请测试者', { sheet: 'sth5-invite' }))}`;
  };
  const retestResults = (st) => {
    if (st !== 'results' && st !== 'resolved') return ui.empty({ icon: 'clock', title: '复测还没开始', detail: '12-27 周日 14:00', action: { label: '提醒测试者', on: { toast: '已提醒 2 位测试者' } } });
    const rows = ROOMS.map((r) => `<div class="sth5-row"${A({ toast: `${r.r} · ${r.ok ? '符合验证条件' : '用了二级提示'}` })}><span class="sth5-chk ${r.ok ? 'on' : ''}">${I(r.ok ? 'sth5-done' : 'sth5-circle', 22)}</span><div class="tx"><b>${esc(r.r)}</b><span>${r.ok ? '未用二级提示' : '用了二级提示'}</span></div><span class="v">${esc(r.t)}</span></div>`).join('');
    return `<div class="sth5-hero" style="margin-top:4px"><div><b>2 / 3</b><span>房间符合条件</span></div><div><b>${st === 'resolved' ? '已解决' : '达标'}</b><span>条件：≥ 2 间</span></div></div>
      <div class="group-title">按房间</div><div class="group">${rows}</div><div class="group-foot">按房间计 · 不显示个人记录</div>
      ${st === 'resolved' ? '' : dock(btn('标记已复测解决', { dialog: { title: '标记已复测解决？', msg: '计划修订 3，之后仍可重新打开。', ok: '标记', then: { state: 'resolved' } } }))}`;
  };
  P.page({
    id: 'studio-retest', title: '复测计划', area: '主题工作室', route: null, parent: 'studio-insights',
    states: ['normal', 'empty', 'submitting', 'saved', 'conflict', 'unconfirmed', 'testers-empty', 'results', 'resolved', 'loading', 'error', 'offline', 'permission-denied', 'rate-limited'],
    nav: (ctx) => ({ title: '复测计划', left: `<button class="glass-btn" data-sth5-x aria-label="关闭"${A(ctx.state === 'normal' || ctx.state === 'empty' ? { dialog: { title: '放弃未保存的修改？', ok: '放弃', danger: true, then: { back: '' } } } : { back: '' })}>${I('xmark', 18)}</button>`,
      right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '读取最新计划', toast: '已是最新 · 修订 2' }, { t: '试玩评分表', push: 'studio-scoring' }, { t: '放弃输入并重新读取', destructive: true, dialog: { title: '放弃输入并重新读取？', ok: '放弃', danger: true, then: { state: 'normal' } } }] } } }] }),
    sheets: {
      'sth5-invite': () => ({ title: '邀请测试者', html: `<div class="sth5" style="padding-bottom:20px">
        ${card([`<div class="sth5-kv"><b>邀请码</b><span style="font-family:ui-monospace,Menlo,monospace;color:var(--ink)">RT-7H2M</span></div>`, kv('有效期', '至 12-27 12:00'), kv('名额', '3 人')], '本次复测')}
        <div class="group" style="margin-top:14px">${ui.cell({ title: '只限没玩过本作', toggle: true })}${ui.cell({ title: '允许同队报名', toggle: false })}</div>
        <div class="group" style="margin-top:14px">${ui.cell({ icon: 'share', title: '分享邀请', on: { sheet: 'share' } })}${ui.cell({ icon: 'qr', title: '显示二维码', on: { toast: '二维码已放大' } })}${ui.cell({ icon: 'person', title: '从俱乐部成员选', on: { toast: '打开成员列表' } })}</div>
        <div class="pad">${btn('复制邀请码', { toast: '已复制 RT-7H2M' })}</div></div>` }),
    },
    render: ({ state, params }) => {
      const p = params || {}; const title = p.title || '石阶与门牌 · #2';
      const scope = p.scope === 'release' ? '工作室版本 · 第 3 版' : '在架主题 · 旧城门的钟';
      if (state === 'loading') return `<div class="sth5"><div class="pad"><div class="sk" style="height:36px;border-radius:18px"></div><div class="sk" style="height:90px;margin-top:14px;border-radius:20px"></div><div class="sk" style="height:56px;margin-top:10px;border-radius:28px"></div><div class="sk" style="height:90px;margin-top:10px;border-radius:20px"></div></div></div>`;
      if (state === 'error') return `<div class="sth5">${ui.error({ detail: '本次读取失败，请重试' })}</div>`;
      if (state === 'permission-denied') return `<div class="sth5">${ui.noPermission({ title: '测试入口已不可用', detail: '授权失效或主题已下架', action: { label: '返回', on: { back: '' } } })}</div>`;
      const tab = state === 'testers-empty' ? 1 : state === 'results' || state === 'resolved' ? 2 : 0;
      const pre = state === 'offline' ? ui.offline() : state === 'rate-limited' ? rateLimited()
        : state === 'conflict' ? banner('err', 'warn', '计划已在别处更新', '你的输入未保存', pill('放弃输入并重新读取', { dialog: { title: '放弃输入并重新读取？', ok: '放弃', danger: true, then: { state: 'normal' } } }, true))
          : state === 'unconfirmed' ? banner('warn', 'clock', '上次保存结果待核实', '网络中断，不确定是否已保存')
            : state === 'saved' ? banner('ok', 'check', '已保存 · 计划修订 3', '') : '';
      return `<div class="sth5">${pre}<div class="sth5-sub">${esc(title)} · ${esc(scope)}</div>
        <div class="sth5-seg">${ui.seg(['计划', '测试者', '结果'], tab, 'rt')}</div><div style="height:14px"></div>
        ${ui.pane('rt', 0, retestPlan(state), tab)}${ui.pane('rt', 1, retestTesters(state), tab)}${ui.pane('rt', 2, retestResults(state), tab)}</div>`;
    },
    bind: (root, ctx) => {
      if (fkOf()) fkOf().bind(root);
      // save is enabled once all four required fields have text (StudioRetestPlan.validFields)
      const save = root.querySelector('[data-sth5-save]');
      if (save && ctx.state === 'empty') {
        const req = ['obs', 'chg', 'crit'].map((k) => root.querySelector(`[data-fk="${k}"] textarea`)).filter(Boolean);
        const sync = () => { const ok = req.every((t) => t.value.trim()); if (ok) save.removeAttribute('aria-disabled'); else save.setAttribute('aria-disabled', 'true'); };
        req.forEach((t) => t.addEventListener('input', sync));
      }
    },
  });

  /* ================= 5 · studio-scoring (试玩预注册 + 评分表) ================= */
  const CRIT = [
    ['城市不可替代', 20], ['值得重玩的操作', 15], ['开场钩子', 10], ['清晰与反馈', 10], ['人物与真相', 10],
    ['我的选择有用', 10], ['现场在场感', 10], ['同伴贡献', 5], ['不同玩家都能完成', 5], ['结束后留下我的东西', 5],
  ];
  const BLOCKERS = ['路线全程可步行且安全', '各站开放时间已核实', '无需付费进入', '离线可继续', '不拍摄或上传他人面部', '每一站都有不在场的替代', '终点可在 3 小时内完成', '无障碍说明已写'];
  const SEED = {
    A: [[8, '换到别的城市就不成立'], [7, '第 3 场想再试一次'], [9, '开场 2 分钟内就出发'], [5, '第 3 场反馈慢'], [7, ''], [4, '选择后结局差别小'], [8, '需要看真实门牌'], [null, ''], [6, ''], [7, '带走一张手写明信片']],
    B: [[9, '依赖本地建筑'], [6, ''], [8, ''], [8, '提示及时'], [6, ''], [7, '两条线明显不同'], [7, ''], [3, '同伴只能旁观'], [null, ''], [7, '']],
  };
  const S = { A: null, B: null, joint: {} };
  const reset = (st) => {
    S.A = SEED.A.map((x) => x.slice()); S.B = SEED.B.map((x) => x.slice()); S.joint = {};
    if (st === 'joint-done' || st === 'submitted') { S.joint = { 3: 7, 5: 6, 7: 4 }; }
  };
  const blockersDone = (st) => (st === 'blocked' ? 6 : 8);
  const totals = (r) => {
    let sum = 0; let known = 0; let unk = 0;
    CRIT.forEach((c, i) => { const s = S.joint[i] != null ? S.joint[i] : S[r][i][0]; if (s == null) { unk += 1; return; } sum += (c[1] * s) / 10; known += c[1]; });
    return { sum: Math.round(sum * 10) / 10, known, unk };
  };
  const gaps = () => CRIT.map((c, i) => { const a = S.A[i][0]; const b = S.B[i][0]; return a != null && b != null && Math.abs(a - b) >= 3 && S.joint[i] == null ? i : -1; }).filter((i) => i >= 0);
  const totCard = (r) => { const t = totals(r); return `<div class="sth5-tot" data-sth5-tot="${r}"><div><b>${t.sum}</b><span>加权得分</span></div><div><b>${t.known}</b><span>已评权重 / 100</span></div><div><b>${t.unk}</b><span>未知项</span></div></div>`; };
  const critRows = (r, locked) => CRIT.map((c, i) => {
    const s = S.joint[i] != null ? S.joint[i] : S[r][i][0]; const ev = S[r][i][1];
    return `<div class="sth5-row" data-sth5-crit="${r}:${i}"${locked ? A({ toast: '已提交 · 不能修改' }) : ''}><span class="sth5-w">${c[1]}</span><div class="tx"><b>${esc(c[0])}</b><span>${esc(S.joint[i] != null ? '共同复评' : ev || '无证据记录')}</span></div><span class="sth5-sc${s == null ? ' u' : ''}">${s == null ? '未知' : s}</span>${chev}</div>`;
  }).join('');
  const cmpRows = () => CRIT.map((c, i) => {
    const a = S.A[i][0]; const b = S.B[i][0]; const j = S.joint[i];
    const g = a != null && b != null ? Math.abs(a - b) : null; const flag = g != null && g >= 3 && j == null;
    const f = (x) => (x == null ? '<i>未知</i>' : x);
    return `<div class="sth5-row" data-sth5-joint="${i}"><span class="sth5-w">${c[1]}</span><div class="tx"><b>${esc(c[0])}</b>${flag ? '<span style="color:#FFB340">差 ' + g + ' · 需共同复评</span>' : j != null ? `<span>共同复评 · ${j}</span>` : '<span>一致</span>'}</div><span class="sth5-cmp">${f(a)}<i>·</i>${f(b)}</span>${flag ? `<span class="sth5-gap">${I('sth5-flag', 14)}</span>` : chev}</div>`;
  }).join('');
  const blockerCard = (st, open) => {
    const done = blockersDone(st); const n = BLOCKERS.length;
    const rows = BLOCKERS.map((b, i) => { const on = i < done || (st === 'blocked' && false); return `<div class="sth5-row" data-sth5-blk="${i}"><span class="sth5-chk${on ? ' on' : ''}">${I(on ? 'sth5-done' : 'sth5-circle', 22)}</span><div class="tx"><b>${esc(b)}</b></div></div>`; }).join('');
    return `<button class="sth5-blk-h${open ? ' open' : ''}" data-sth5-blkh aria-expanded="${!!open}"><span class="sth5-chk ${done === n ? 'on' : ''}" style="color:${done === n ? 'var(--green)' : 'var(--red)'}">${I(done === n ? 'sth5-done' : 'warn', 22)}</span><div class="tx"><b>上线阻断项</b><span data-sth5-blkc>${done === n ? `全部通过 · ${n}/${n}` : `${n - done} 项未通过 · 不能送审`}</span></div><span class="cv">${I('chev', 14)}</span></button><div class="sth5-blk"${open ? '' : ' hidden'}>${rows}</div>`;
  };
  const prereg = (st) => {
    const locked = st !== 'unregistered';
    const lockNote = locked ? `<div class="sth5-lock">${I('lock', 14)}12-20 21:40 已预注册 · 已锁定</div>` : '';
    const body = locked
      ? card([kv('版本', '雨巷邮差 · 第 3 版'), kv('试玩日期', '12-27 周日'), kv('房间', '3 间 · 每间 2–4 人'), kv('评审 A', '林野'), kv('评审 B', '周岚')], '试玩')
        + card([kv('预期', '90 分钟内完成'), kv('通过线', '加权 ≥ 70'), kv('关键维度', '城市不可替代 ≥ 7')], '预注册')
        + card(CRIT.map((c) => kv(c[0], String(c[1]))), '权重', '合计 100 · 锁定后不能改')
      : `<div class="pad"><div class="fk-body" style="margin-top:0">${field({ k: 'pv', label: '版本', value: '雨巷邮差 · 第 3 版' })}${pickF({ k: 'pd', label: '试玩日期', value: '', items: [['12-26 周六', ''], ['12-27 周日', ''], ['01-02 周六', '']], sheetTitle: '试玩日期' })}
          <div style="display:flex;align-items:center;justify-content:space-between;min-height:58px;padding:0 20px;border-radius:29px;background:var(--fk-fill)"><span style="font:400 16px/21px var(--sys)">房间数</span><span style="display:flex;align-items:center;gap:12px"><b data-sth5-rooms style="font:600 17px/1 var(--sysd)">3</b><span class="sth5-stp"><button data-sth5-step="-1" aria-label="减少">−</button><button data-sth5-step="1" aria-label="增加">+</button></span></span></div>
          ${pickF({ k: 'ra', label: '评审 A', value: '', items: [['林野', ''], ['周岚', ''], ['陈默', '']], sheetTitle: '评审 A' })}${pickF({ k: 'rb', label: '评审 B', value: '', items: [['林野', ''], ['周岚', ''], ['陈默', '']], sheetTitle: '评审 B' })}
          ${field({ k: 'pe', area: true, label: '预期', value: '', max: 200, rows: 2 })}${field({ k: 'pt', label: '通过线（加权）', value: '70' })}</div></div><div class="group-foot">两位评审不能是同一人 · 提交后锁定</div>`;
    return `${lockNote}${body}${locked ? '' : dock(btn('提交预注册', { dialog: { title: '提交预注册？', msg: '提交后版本、预期、通过线和权重都不能修改。', ok: '提交', then: { state: 'preregistered' } } }))}`;
  };
  const sheetBody = (r, st, tab) => {
    if (st === 'unregistered') return ui.empty({ icon: 'lock', title: '先完成预注册', detail: '试玩前锁定预期和通过线', action: { label: '去预注册', on: { state: 'unregistered' } } });
    const locked = st === 'submitted';
    return `${totCard(r)}<div class="group-title">评审 ${r} · 0–10</div><div class="group" data-sth5-crits="${r}">${critRows(r, locked)}</div><div class="group-foot">不确定就留空 · 留空不按 0 计</div>`;
  };
  const compare = (st) => {
    if (st === 'unregistered') return sheetBody('A', st);
    const g = gaps(); const ta = totals('A'); const tb = totals('B');
    const head = g.length ? banner('warn', 'sth5-flag', `${g.length} 项差 ≥ 3`, '两位评审一起复评') : banner('ok', 'check', '没有需要复评的项', '');
    return `${head}<div class="sth5-hero"><div><b>${ta.sum}</b><span>评审 A · 已评 ${ta.known}</span></div><div><b>${tb.sum}</b><span>评审 B · 已评 ${tb.known}</span></div></div>
      <div class="group-title">逐项 · A · B</div><div class="group" data-sth5-cmp>${cmpRows()}</div><div class="group-foot">分开计 · 不取平均</div>
      ${st === 'submitted' ? '' : dock(btn('提交评分表', st === 'blocked' ? { toast: '还有 2 项阻断' } : g.length ? { toast: `还有 ${g.length} 项待复评` } : { dialog: { title: '提交评分表？', msg: '提交后两位评审都不能再改分。', ok: '提交', then: { state: 'submitted' } } }, { disabled: st === 'blocked' || g.length > 0 }))}`;
  };
  P.page({
    id: 'studio-scoring', title: '试玩评分', area: '主题工作室', route: null, parent: 'studio-insights',
    states: ['normal', 'unregistered', 'preregistered', 'scoring-b', 'compare', 'joint-done', 'blocked', 'submitted', 'loading', 'error', 'offline', 'permission-denied'],
    nav: { right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '导出评分表', toast: '已生成 PDF' }, { t: '复测计划', push: 'studio-retest' }, { t: '作品数据', push: 'studio-insight-version' }] } } }] },
    sheets: {
      'sth5-score': () => ({ title: '评分', html: '<div class="sth5-sh" data-sth5-sh></div>' }),
      'sth5-jointsh': () => ({ title: '共同复评', html: '<div class="sth5-sh" data-sth5-jsh></div>' }),
    },
    render: ({ state }) => {
      reset(state);
      if (state === 'loading') return `<div class="sth5"><div class="pad"><div class="sk" style="height:56px;border-radius:20px"></div><div class="sk" style="height:36px;margin-top:14px;border-radius:18px"></div><div class="sk" style="height:72px;margin-top:14px;border-radius:20px"></div></div>${ui.skeleton('list')}</div>`;
      if (state === 'error') return `<div class="sth5">${ui.error({ detail: '评分表未能读取' })}</div>`;
      if (state === 'permission-denied') return `<div class="sth5">${ui.noPermission({ title: '只有本作的评审可以查看', detail: '请让作者邀请你', action: { label: '返回', on: { back: '' } } })}</div>`;
      const tab = state === 'unregistered' || state === 'preregistered' ? 0 : state === 'scoring-b' ? 2 : state === 'compare' || state === 'joint-done' || state === 'blocked' || state === 'submitted' ? 3 : 1;
      const pre = state === 'offline' ? ui.offline() : state === 'submitted' ? banner('ok', 'check', '已提交 · 12-27 18:05', '加权 A 70.5 · B 69.0') : '';
      return `<div class="sth5">${pre}<div class="sth5-sub">雨巷邮差 · 第 3 版 · 12-27 试玩</div>${blockerCard(state, state === 'blocked')}<div style="height:16px"></div>
        <div class="sth5-seg">${ui.seg(['预注册', '评审 A', '评审 B', '对比'], tab, 'sc')}</div><div style="height:14px"></div>
        ${ui.pane('sc', 0, prereg(state), tab)}${ui.pane('sc', 1, `<div data-sth5-p="A">${sheetBody('A', state)}</div>`, tab)}${ui.pane('sc', 2, `<div data-sth5-p="B">${sheetBody('B', state)}</div>`, tab)}${ui.pane('sc', 3, `<div data-sth5-p="C">${compare(state)}</div>`, tab)}</div>`;
    },
    bind: (root, ctx) => {
      const st = ctx.state; if (fkOf()) fkOf().bind(root);
      const redraw = () => {
        ['A', 'B'].forEach((r) => { const el = root.querySelector(`[data-sth5-p="${r}"]`); if (el) el.innerHTML = sheetBody(r, st); });
        const c = root.querySelector('[data-sth5-p="C"]'); if (c) c.innerHTML = compare(st);
      };
      const openScore = (r, i) => {
        P.openSheet('sth5-score'); const box = document.querySelector('#phone [data-sth5-sh]'); if (!box) return;
        let cur = S[r][i][0];
        box.innerHTML = `<h5>${esc(CRIT[i][0])}</h5><div class="w">权重 ${CRIT[i][1]} · 评审 ${r}</div>
          <div class="sth5-grid">${[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10].map((n) => `<button data-v="${n}" class="${cur === n ? 'sel' : ''}">${n}</button>`).join('')}<button class="unk${cur == null ? ' sel' : ''}" data-v="">未知</button></div>
          <textarea class="sth5-ev" placeholder="证据：看到了什么" maxlength="300">${esc(S[r][i][1])}</textarea>
          <button class="sth5-btn" data-sth5-ok><span>完成</span></button>`;
        box.querySelectorAll('.sth5-grid button').forEach((b) => b.addEventListener('click', () => {
          box.querySelectorAll('.sth5-grid button').forEach((x) => x.classList.toggle('sel', x === b)); cur = b.dataset.v === '' ? null : +b.dataset.v; if (P.haptic) P.haptic('selection');
        }));
        box.querySelector('[data-sth5-ok]').addEventListener('click', () => {
          S[r][i][0] = cur; S[r][i][1] = box.querySelector('textarea').value.trim(); delete S.joint[i];
          if (P.closeOverlays) P.closeOverlays(); redraw(); P.toast(cur == null ? '已标为未知' : `已评 ${cur} 分`);
        });
      };
      const openJoint = (i) => {
        P.openSheet('sth5-jointsh'); const box = document.querySelector('#phone [data-sth5-jsh]'); if (!box) return;
        let cur = null;
        box.innerHTML = `<h5>${esc(CRIT[i][0])}</h5><div class="w">权重 ${CRIT[i][1]} · 两位评审一起定</div>
          <div class="sth5-two"><div><b>${S.A[i][0]}</b><span>A · ${esc(S.A[i][1] || '无证据记录')}</span></div><div><b>${S.B[i][0]}</b><span>B · ${esc(S.B[i][1] || '无证据记录')}</span></div></div>
          <div class="sth5-grid">${[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10].map((n) => `<button data-v="${n}">${n}</button>`).join('')}<button class="unk" data-v="">未知</button></div>
          <button class="sth5-btn" data-sth5-ok aria-disabled="true"><span>确定复评分</span></button>`;
        const ok = box.querySelector('[data-sth5-ok]');
        box.querySelectorAll('.sth5-grid button').forEach((b) => b.addEventListener('click', () => {
          box.querySelectorAll('.sth5-grid button').forEach((x) => x.classList.toggle('sel', x === b)); cur = b.dataset.v === '' ? 'u' : +b.dataset.v; ok.removeAttribute('aria-disabled');
        }));
        ok.addEventListener('click', () => {
          if (cur === 'u') { S.A[i][0] = null; S.B[i][0] = null; } else { S.joint[i] = cur; }
          if (P.closeOverlays) P.closeOverlays(); redraw(); P.toast('已记录共同复评');
        });
      };
      root.addEventListener('click', (e) => {
        if (st === 'submitted') return;
        const c = e.target.closest('[data-sth5-crit]'); if (c) { const [r, i] = c.dataset.sth5Crit.split(':'); openScore(r, +i); return; }
        const j = e.target.closest('[data-sth5-joint]');
        if (j) { const i = +j.dataset.sth5Joint; if (gaps().indexOf(i) >= 0) openJoint(i); else P.toast(S.joint[i] != null ? '已共同复评' : '两位评审差距 < 3'); return; }
        const bh = e.target.closest('[data-sth5-blkh]');
        if (bh) { const list = bh.nextElementSibling; list.hidden = !list.hidden; bh.classList.toggle('open', !list.hidden); bh.setAttribute('aria-expanded', String(!list.hidden)); return; }
        const bk = e.target.closest('[data-sth5-blk]');
        if (bk) {
          const k = bk.querySelector('.sth5-chk'); const on = !k.classList.contains('on'); k.classList.toggle('on', on); k.innerHTML = I(on ? 'sth5-done' : 'sth5-circle', 22);
          const all = root.querySelectorAll('[data-sth5-blk] .sth5-chk'); const done = [...all].filter((x) => x.classList.contains('on')).length;
          const lab = root.querySelector('[data-sth5-blkc]'); if (lab) lab.textContent = done === all.length ? `全部通过 · ${done}/${all.length}` : `${all.length - done} 项未通过 · 不能送审`;
          const hk = root.querySelector('[data-sth5-blkh] .sth5-chk'); if (hk) { hk.style.color = done === all.length ? 'var(--green)' : 'var(--red)'; hk.innerHTML = I(done === all.length ? 'sth5-done' : 'warn', 22); }
          if (P.haptic) P.haptic('selection'); return;
        }
        const sp = e.target.closest('[data-sth5-step]');
        if (sp) { const b = root.querySelector('[data-sth5-rooms]'); const n = Math.max(1, Math.min(8, +b.textContent + +sp.dataset.sth5Step)); b.textContent = String(n); }
      });
    },
  });

  /* review panel */
  P.review = P.review || {};
  P.reviewBets = P.reviewBets || {}; P.reviewBetOrder = P.reviewBetOrder || [];
  if (!P.reviewBets.studio) { P.reviewBets.studio = { zh: '主题工作室', en: 'Theme studio', lane: 'proto/studio-1221' }; if (P.reviewBetOrder.indexOf('studio') < 0) P.reviewBetOrder.push('studio'); }
  const note = {
    'studio-insights': '12-21 H5：作品数据 — 在架主题按去重参与者、工作室版本按开局房间，两段分开，不相加；最近 4 个封存完整周；不足 5 显示样本不足',
    'studio-insight-topic': '12-21 H5：主题周报 — 参与人数 4 周分档柱、玩家 / 完成比例 / 星级、关卡曾答错（区间条）→ 复测计划',
    'studio-insight-version': '12-21 H5：版本周报 — 本版开局房间 4 周分档柱、完成比例、分场通过区间条，点开明细 → 本场复测计划；核对中状态',
    'studio-retest': '12-21 H5：复测计划 — 计划（四项必填 + 目标版本 + 时间）· 测试者（邀请码，只限新人）· 结果（按房间）；冲突、待核实、已解决',
    'studio-scoring': '12-21 H5：试玩评分 — 阻断项清单在上；预注册锁定；两位评审 10 项加权 0–10，未知留空；差 ≥ 3 标出共同复评',
  };
  Object.keys(note).forEach((id) => { P.review[id] = Object.assign(P.review[id] || {}, { bet: 'studio', kind: 'new', status: 'pending', date: '12-21', note: note[id] }); });
})(window.Proto);
