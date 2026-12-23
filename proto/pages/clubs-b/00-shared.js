/* clubs-b lane — shared styles, sample data and live-state helpers for the club host tools
   (workbench / event-ops / governance / checkin / customers / settlement / payout / topic-detail / topic-story)
   and the team pages (team-create / team-detail / team-join / my-teams).
   Layout & copy follow chengyinhub-xcx pages/club/* · pages/team/* · subpackageRoam/my-teams (zh-Hans verbatim);
   controls are native iOS (Proto.ui + proto.css). Per-lane CSS lives here with the .clubs-b- prefix. */
(function (P) {
  'use strict';
  const B = (P.clubsB = P.clubsB || {});
  const esc = P.esc;
  const A = (n) => 'assets/clubs-b/' + n;
  B.img = A;

  /* ---------------- styles (rpx → px = rpx × 402 / 750) ---------------- */
  const css = `
.clubs-b-pt{font:700 34px/1.12 var(--sysd);margin:4px 20px 18px;letter-spacing:.2px}
.clubs-b-count{margin:-10px 20px 14px;color:var(--ink3);font-size:13px}
.clubs-b-sec{display:flex;justify-content:space-between;align-items:baseline;margin:32px 20px 12px;font:700 22px var(--sysd)}
.clubs-b-sec small{font:500 13px var(--sys);color:var(--ink3)}
.clubs-b-sec .link{font:500 15px var(--sys);color:var(--ink2);display:inline-flex;align-items:center;gap:2px}
.clubs-b-note{margin:8px 36px 0;font-size:13px;color:var(--ink3);line-height:1.5}
.clubs-b-note.warn{color:var(--orange)}.clubs-b-note.danger{color:var(--red)}
.clubs-b-card{margin:0 20px;background:var(--r3-card,var(--elev));border-radius:20px;overflow:hidden}
.clubs-b-card.raised{background:var(--raised)}
.clubs-b-row{display:flex;align-items:center;gap:14px;padding:0 16px;min-height:64px;position:relative;cursor:pointer}
.clubs-b-row:active{background:var(--r3-press,rgba(255,255,255,.06))}
.clubs-b-row+.clubs-b-row::before,.clubs-b-row+.clubs-b-sub::before,.clubs-b-sub+.clubs-b-row::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
.clubs-b-row .tx{flex:1;min-width:0;padding:13px 0}
.clubs-b-row .tx b{display:block;font:500 16px var(--sys)}
.clubs-b-row .tx span{display:block;font-size:14px;color:var(--ink3);margin-top:3px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.clubs-b-row .v{color:var(--ink3);font-size:15px;text-align:right;flex:0 0 auto;max-width:55%}
.clubs-b-row .v.danger,.clubs-b-row b.danger{color:var(--red)}.clubs-b-row .v.warn{color:var(--orange)}.clubs-b-row .v.ok{color:var(--green)}
.clubs-b-row.dis{opacity:.45;pointer-events:none}
.clubs-b-row.static{cursor:default}.clubs-b-row.static:active{background:none}
.clubs-b-row svg.chev{width:14px;height:14px;opacity:.45;flex:0 0 auto}
.clubs-b-sub{display:flex;align-items:center;gap:10px;padding:10px 16px;font-size:13px;color:var(--ink3);cursor:pointer;position:relative}
.clubs-b-occ{padding:4px 16px 10px 28px;display:flex;flex-direction:column;gap:8px}
.clubs-b-occ>div{display:flex;justify-content:space-between;align-items:center;gap:10px}
.clubs-b-occ b{display:block;font:500 15px var(--sys)}.clubs-b-occ span{font-size:12px;color:var(--ink3)}
.clubs-b-badge{--c:var(--ink3);font:500 13px var(--sys);padding:0;background:none;color:var(--ink2);white-space:nowrap;flex:0 0 auto;display:inline-flex;align-items:center;gap:6px}.clubs-b-badge::before{content:"";width:7px;height:7px;border-radius:50%;background:var(--c);flex:0 0 auto}
.clubs-b-badge.ok{--c:var(--green)}.clubs-b-badge.warn{--c:var(--orange)}
.clubs-b-badge.danger{--c:var(--red)}.clubs-b-badge.lead{--c:var(--r3-accent,#7B5BD6)}
.clubs-b-field-l{display:block;margin:24px 36px 8px;font:500 13px var(--sys);color:var(--ink3)}
.clubs-b-field-l i{color:var(--red);font-style:normal;margin-left:2px}.clubs-b-field-l em{float:right;font-style:normal;color:var(--ink3);font-weight:400}
.clubs-b-picker{margin:0 20px;min-height:52px;height:auto;border-radius:14px;background:var(--r3-card,var(--elev));display:flex;align-items:center;justify-content:space-between;padding:0 16px;font-size:15px;cursor:pointer;border:0;width:calc(100% - 40px);color:var(--ink);text-align:left;gap:12px}
.clubs-b-picker:active{background:var(--r3-press,var(--strong))}
.clubs-b-picker svg{width:14px;height:14px;opacity:.5;transform:rotate(90deg)}
.clubs-b-picker.locked{opacity:.7;cursor:default}.clubs-b-picker.locked small{color:var(--ink3);font-size:12px}
.clubs-b-input{margin:0 20px;width:calc(100% - 40px);height:52px;border-radius:14px;background:var(--r3-card,var(--elev));border:0;color:var(--ink);font:15px var(--sys);padding:0 16px;outline:none}
.clubs-b-input:focus{background:var(--r3-card,var(--strong))}
.clubs-b-ta{margin:10px 20px 0;width:calc(100% - 40px);min-height:110px;border-radius:14px;background:var(--r3-card,var(--elev));border:0;color:var(--ink);font:15px/1.5 var(--sys);padding:12px 14px;outline:none;resize:none}
.clubs-b-cta{position:sticky;bottom:0;z-index:15;display:flex;gap:10px;margin:18px 0 0;padding:14px 20px 30px;background:linear-gradient(transparent,var(--bg) 35%)}
.clubs-b-cta .btn+.btn{margin-top:0}
.clubs-b-cta .btn:not(.small):not(.link){height:52px!important;min-height:52px;border-radius:100px!important;font:600 15px var(--sys)!important;padding-top:0;padding-bottom:0}
.clubs-b-member{display:flex;align-items:center;gap:14px;padding:12px 16px;min-height:64px;position:relative}
.clubs-b-member+.clubs-b-member::before{content:"";position:absolute;top:0;left:64px;right:0;border-top:.5px solid var(--line)}
.clubs-b-mark{width:38px;height:38px;border-radius:50%;display:grid;place-items:center;font:600 15px var(--sysd);background:var(--raised);flex:0 0 auto;overflow:hidden}
.clubs-b-mark img{width:100%;height:100%;object-fit:cover}
.clubs-b-member .tx{flex:1;min-width:0}.clubs-b-member .tx b{display:block;font:500 16px var(--sys)}.clubs-b-member .tx span{display:block;font-size:13px;color:var(--ink3);margin-top:2px}
.clubs-b-mini{height:32px;padding:0 13px;border-radius:100px;border:.5px solid var(--line);background:var(--r3-fill,rgba(255,255,255,.08));color:var(--ink);font:600 13px var(--sys);cursor:pointer;flex:0 0 auto;transition:transform .18s var(--spring)}
.clubs-b-mini:active{transform:scale(.94)}
.clubs-b-mini,.clubs-b-call{position:relative}.clubs-b-mini::after,.clubs-b-call::after{content:"";position:absolute;left:50%;top:50%;width:max(100%,44px);height:max(100%,44px);transform:translate(-50%,-50%)}
.clubs-b-call:active{transform:scale(.9)}
.clubs-b-mini.pri{background:var(--r3-pri-bg,#F8F8F8);color:var(--r3-pri-fg,#0A0A0A);border-color:transparent}.clubs-b-mini.danger{color:var(--red)}
.clubs-b-mini[disabled]{opacity:.4;pointer-events:none}
.clubs-b-call{width:34px;height:34px;border-radius:50%;background:color-mix(in srgb,var(--green) 16%,transparent);color:var(--green);display:grid;place-items:center;border:0;cursor:pointer;flex:0 0 auto}
.clubs-b-call svg{width:17px;height:17px}
.clubs-b-ins{animation:clubs-b-in .42s var(--spring)}
@keyframes clubs-b-in{from{opacity:0;transform:translateY(-8px) scale(.98)}to{opacity:1;transform:none}}
.clubs-b-out{animation:clubs-b-out .3s var(--ease) forwards}
@keyframes clubs-b-out{to{opacity:0;transform:translateX(30px);height:0;padding:0;margin:0}}
.clubs-b-stat3{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:12px;margin:0 20px}
.clubs-b-stat3>div{min-width:0;padding:4px 0 0;border-top:.5px solid var(--line)}
.clubs-b-stat3 b{display:block;font:800 30px/1.15 var(--sysd);font-variant-numeric:tabular-nums;margin-top:10px}
.clubs-b-stat3 span{font-size:13px;color:var(--ink3)}
.clubs-b-inline-err{margin:12px 20px 0;padding:14px 16px;border-radius:16px;background:color-mix(in srgb,var(--red) 10%,transparent);display:flex;gap:10px;align-items:flex-start}
.clubs-b-inline-err.net{background:color-mix(in srgb,var(--orange) 12%,transparent)}
.clubs-b-inline-err .tx{flex:1}.clubs-b-inline-err b{display:block;font:600 15px var(--sys);color:var(--red)}.clubs-b-inline-err.net b{color:var(--orange)}
.clubs-b-inline-err span{font-size:12px;color:var(--ink2)}
.clubs-b-inline-err button{flex:0 0 auto}
.clubs-b-sheet-list{display:flex;flex-direction:column;margin:0 8px}
.clubs-b-sheet-list>button{display:flex;align-items:center;gap:12px;padding:12px;border-radius:12px;background:none;border:0;cursor:pointer;color:var(--ink);font:15px var(--sys);text-align:left}
.clubs-b-sheet-list>button:active{background:var(--r3-press,rgba(255,255,255,.08))}
.clubs-b-sheet-list>button .tx{flex:1}
.clubs-b-sheet-list>button .mk{color:var(--ink3);font-size:13px}
.clubs-b-sheet-list>button.on .mk{color:var(--link);font-weight:600}
.clubs-b-wheel{position:relative;height:200px;overflow:hidden;margin:0 16px;display:flex;gap:4px;mask-image:linear-gradient(transparent,#000 30%,#000 70%,transparent);-webkit-mask-image:linear-gradient(transparent,#000 30%,#000 70%,transparent)}
.clubs-b-wheel::before{content:"";position:absolute;left:0;right:0;top:82px;height:36px;border-radius:8px;background:var(--r3-fill,rgba(255,255,255,.1));pointer-events:none}
.clubs-b-wcol{flex:1;overflow-y:auto;scroll-snap-type:y mandatory;scrollbar-width:none;padding:82px 0;text-align:center}
.clubs-b-wcol::-webkit-scrollbar{display:none}
.clubs-b-wcol div{height:36px;line-height:36px;scroll-snap-align:center;font:400 20px var(--sys);color:var(--ink2);cursor:pointer}
.clubs-b-wcol div.on{color:var(--ink);font-weight:500}
.clubs-b-copy{display:inline-flex;align-items:center;gap:4px;height:30px;padding:0 12px;border-radius:100px;background:var(--r3-fill,rgba(255,255,255,.12));border:0;color:var(--ink);font:600 13px var(--sys);cursor:pointer;transition:background .25s,color .25s}
.clubs-b-copy.done{background:color-mix(in srgb,var(--green) 16%,transparent);color:var(--green)}
.clubs-b-sk-line{height:14px;border-radius:8px}
.clubs-b-kv{display:flex;justify-content:space-between;align-items:center;gap:16px;padding:12px 0;font-size:15px}
.clubs-b-kv span:first-child{color:var(--ink3)}
.clubs-b-hint{margin:12px 20px 0;text-align:center;font-size:12px;color:var(--ink3)}
/* R3 owner-1219f: §7 progress tracker inside clubs-b cards follows the page tokens (light + dark) */
.clubs-b-card .c7-steps{margin:0}
.clubs-b-card .c7-steps>div i{background:var(--raised);color:var(--r3-card,#000);box-shadow:0 0 0 4px var(--r3-card,var(--elev))}
.clubs-b-card .c7-steps>.done i{background:var(--green);color:var(--r3-card,#000)}
.clubs-b-card .c7-steps>.cur i{background:var(--r3-accent,#0A84FF);box-shadow:0 0 0 4px var(--r3-card,var(--elev)),0 0 0 7px color-mix(in srgb,var(--r3-accent,#0A84FF) 26%,transparent)}
.clubs-b-card .c7-steps-rail{background:var(--line)}.clubs-b-card .c7-steps-rail span{background:var(--green)}
.screen:is([data-page^="team-"],[data-page="my-teams"],[data-page^="club-"])>.lt{max-width:calc(100% - 40px)}
.clubs-b-hero{margin:4px 20px 24px}.clubs-b-hero b{display:block;font:800 56px/1.05 var(--sysd);letter-spacing:-1px;font-variant-numeric:tabular-nums}.clubs-b-hero b small{font:700 26px var(--sysd);margin-right:2px;letter-spacing:0}.clubs-b-hero span{font:500 15px var(--sys);color:var(--ink3)}

`;
  const st = document.createElement('style');
  st.id = 'clubs-b-style';
  st.textContent = css;
  document.head.appendChild(st);

  /* extra icons (README: extend Proto.icons from your own file) */
  P.icons.handset = '<path fill="currentColor" d="M6.6 2.8 9 2.3l2 4.6-1.9 1.6a11 11 0 0 0 6.3 6.3l1.6-1.9 4.6 2-.5 2.4a2 2 0 0 1-2 1.6C10.6 18.9 5.1 13.4 5 5a2 2 0 0 1 1.6-2.2"/>';

  /* ---------------- helpers ---------------- */
  const I = (n, s) => P.icon(n, s);
  /* R3 owner-1219f: the core ambient layer (.amb, #0A0A0B gradient) would paint dark behind light merchant pages */
  if (P.r3 && typeof document !== 'undefined' && !document.getElementById('clubs-b-r3amb')) {
    const ids = P.r3.LIGHT.concat(P.r3.DARK).map((i) => `[data-page="${i}"]`).join(',');
    const st = document.createElement('style'); st.id = 'clubs-b-r3amb';
    st.textContent = `.screen:is(${ids})>.amb>i:not(.img):not(.map){background:var(--bg)}.screen:is(${P.r3.LIGHT.map((i) => `[data-page="${i}"]`).join(',')})>.amb>i.img::after{background:linear-gradient(180deg,rgba(245,240,230,.1) 0%,rgba(245,240,230,.6) 38%,var(--bg) 78%)}`;
    document.head.appendChild(st);
  }
  B.hero = (v, label, cur) => `<div class="clubs-b-hero"><b>${cur ? `<small>${esc(cur)}</small>` : ''}${esc(v)}</b><span>${esc(label)}</span></div>`;
  /* a delayed state change only fires while its screen is still the top one (no dialogs leaking onto the next page) */
  B.live = (root) => !!root && root.isConnected && [...document.querySelectorAll('#stack > .screen')].pop() === root;
  /* R3 owner-1219f — English for strings added by the restyle */
  if (window.__EN) Object.assign(window.__EN, {
    '俱乐部治理 · 11月20日 至 12月20日': 'Club governance · Nov 20 – Dec 20', '队伍获取失败 · 轻点重试': "Couldn't load teams · tap to retry", '活动中多次无故缺席': 'Repeated no-shows at events',
    '收入分账到你本人的微信': 'Income goes to your own WeChat', '附近持票玩家可申请': 'Nearby ticket holders can apply', '举报对象': 'Reported member', '本场招募': 'This session',
    '本场排名': 'Session ranking', '不影响订单与退款': "Doesn't change orders or refunds", '仅主理人与管理员可用': 'Hosts and admins only', '你仍是俱乐部成员': "You're still a club member",
    '你的票仍然有效': 'Your ticket is still valid', '号码已隐藏': 'Number hidden', '客诉中': 'In dispute', '履约': 'Fulfilment', '常用': 'Shortcuts', '正在进入管理…': 'Opening management…',
    '没有可申诉的封禁': 'No ban to appeal', '讲解员临时生病 · 退款已受理': 'Guide fell ill · refund accepted', '只能用邀请码加入': 'Join with an invite code only', '场次已开始': 'Session has started',
    '当前封禁': 'Current ban', '暂无工单': 'No tickets', '暂无成员': 'No members', '全部日期': 'All dates', '签到更正': 'Check-in corrections', '选择俱乐部': 'Choose a club', '订单': 'Order',
    '自由探索结算': 'Free-explore settlement', '待结算': 'Pending', '可提现': 'Withdrawable', '已入账分润': 'Revenue share received', '累计实付': 'Total paid', '已取消': 'Cancelled', '公开': 'Public',
    '活动开始至结束后 48 小时内可更正。本场：12月13日 19:30 – 12月15日 22:30': 'Corrections are open from the start until 48 h after the end. This session: Dec 13 19:30 – Dec 15 22:30',
    '活动结束后进入客诉期': 'Dispute period starts after the event', '暂不可提现': 'Not withdrawable yet', '联系平台客服': 'Contact platform support', '线下结款，平台不代收': 'Settled offline; the platform does not collect',
    '自由探索': 'Free explore', '外滩夜行 · 霓虹拾光 · 12月13日 19:30': 'Bund Night Walk · Neon · Dec 13 19:30', '封禁中': 'Banned', '规则': 'Rules', '加载失败 · 轻点重试': "Couldn't load · tap to retry",
  });
  B.chev = () => P.icon('chev', 14).replace('<svg', '<svg class="chev"');
  B.at = P.ui.attrs;
  B.pt = (t) => `<div class="clubs-b-pt">${esc(t)}</div>`;
  B.sec = (t, extra) => `<div class="clubs-b-sec"><span>${esc(t)}</span>${extra || ''}</div>`;
  /* an inset-grouped row: {title, sub, value, tone, on, chev, cls, attrs} */
  B.row = (o) => `<div class="clubs-b-row${o.cls ? ' ' + o.cls : ''}${o.on || o.raw ? '' : ' static'}"${o.on ? B.at(o.on) : ''}${o.raw || ''} role="${o.on || o.raw ? 'button' : 'group'}" tabindex="${o.on || o.raw ? 0 : -1}">${o.lead || ''}<div class="tx"><b${o.danger ? ' class="danger"' : ''}>${o.html || esc(o.title)}</b>${o.sub ? `<span>${esc(o.sub)}</span>` : ''}</div>${o.value != null ? `<span class="v${o.tone ? ' ' + o.tone : ''}">${esc(o.value)}</span>` : ''}${o.right || ''}${o.chev === false || (!o.on && !o.raw) ? '' : B.chev()}</div>`;
  B.mark = (name, src, size) => `<span class="clubs-b-mark" style="${size ? `width:${size}px;height:${size}px;font-size:${Math.round(size * 0.4)}px` : ''}">${src ? `<img src="${esc(src)}" alt="">` : esc((name || '城')[0])}</span>`;
  B.inlineErr = (o) => `<div class="clubs-b-inline-err${o.net ? ' net' : ''}" role="alert">${I(o.net ? 'wifioff' : 'warn', 18)}<div class="tx"><b>${esc(o.title)}</b>${o.sub ? `<span>${esc(o.sub)}</span>` : ''}</div>${o.action ? `<button class="clubs-b-mini"${B.at(o.on || {})}>${esc(o.action)}</button>` : ''}</div>`;
  B.loading = (label, kind) => `${P.ui.skeleton(kind || 'list')}<div class="clubs-b-hint" role="status">${esc(label || '正在加载…')}</div>`;
  B.missing = (title) => P.ui.empty({ icon: 'warn', title: title || '链接已失效', detail: '请从俱乐部页面重新进入', action: { label: '返回', primary: false, on: { back: '' } } });
  B.copy = (text, done) => {
    try { if (navigator.clipboard) navigator.clipboard.writeText(text).catch(() => {}); } catch (_) { /* clipboard blocked in some previews */ }
    P.toast(done || '已复制');
  };
  B.phoneSheet = (name, phone) => ({ title: `联系 ${name}`, items: [{ t: `呼叫 ${phone}`, toast: '正在拨号…' }, { t: '复制号码', toast: '号码已复制' }] });

  /* current top entry from the hash the framework keeps in sync */
  B.top = () => { const m = location.hash.match(/^#\/([\w-]+)(?:\?state=([\w-]+))?/); return { id: m && m[1], state: (m && m[2]) || 'normal' }; };
  /* re-render the top page in place, keeping its scroll position (used after live edits) */
  B.rr = (state) => {
    const screens = document.querySelectorAll('#stack .screen');
    const cur = screens[screens.length - 1];
    const y = cur ? cur.scrollTop : 0;
    P.nav.setState(state || B.top().state);
    const s2 = document.querySelectorAll('#stack .screen');
    const nu = s2[s2.length - 1];
    if (nu) nu.scrollTop = y;
  };

  /* live callbacks: data-cb="name" data-arg='json' on any element (page or sheet) */
  B.fn = B.fn || {};
  document.addEventListener('click', (e) => {
    const t = e.target.closest('[data-cb]');
    if (!t || !document.getElementById('phone').contains(t)) return;
    const fn = B.fn[t.dataset.cb];
    if (!fn) { P.toast('未定义的操作：' + t.dataset.cb); return; }
    let arg = t.dataset.arg;
    try { arg = arg != null ? JSON.parse(arg) : undefined; } catch (_) { /* plain string */ }
    fn(arg, t, e);
  });
  B.cb = (name, arg) => ` data-cb="${name}"${arg !== undefined ? ` data-arg='${esc(JSON.stringify(arg))}'` : ''}`;

  /* list-sheet picker: B.pick({title, items:[{t, sub}], sel, cb}) — tapping a row calls B.fn[cb](index) and closes */
  B.pickSheet = (title, items, sel, cb, extra) => `<h4>${esc(title)}</h4><div class="clubs-b-sheet-list" role="listbox">${items.map((it, i) => `<button class="${i === sel ? 'on' : ''}" role="option" aria-selected="${i === sel}"${B.cb(cb, i)} data-close>${it.avatar !== undefined ? B.mark(it.t, it.avatar) : ''}<span class="tx">${esc(it.t)}${it.sub ? `<br><small class="faint">${esc(it.sub)}</small>` : ''}</span><span class="mk">${i === sel ? '已选' : '选择'}</span></button>`).join('')}</div>${extra || ''}`;

  /* native wheel (date / time). cols: [{items:[..], sel}] ; confirm calls B.fn[cb]([values]) */
  B.wheelSheet = (title, cols, cb) => `<h4>${esc(title)}</h4><div class="clubs-b-wheel" data-wheel>${cols.map((c, ci) => `<div class="clubs-b-wcol" data-col="${ci}">${c.items.map((v, i) => `<div class="${i === c.sel ? 'on' : ''}" data-v="${esc(v)}">${esc(v)}</div>`).join('')}</div>`).join('')}</div><div class="pad" style="margin-top:14px"><button class="btn primary"${B.cb(cb)} data-close>确定</button></div>`;
  /* wire wheels whenever the sheet opens: snap the selected row into the band, read selection on scroll */
  const sheetEl = document.getElementById('sheet');
  new MutationObserver(() => {
    sheetEl.querySelectorAll('.clubs-b-wcol').forEach((col) => {
      if (col.dataset.wired) return;
      col.dataset.wired = '1';
      const rows = [...col.children];
      const on = col.querySelector('.on') || rows[0];
      requestAnimationFrame(() => { col.scrollTop = on.offsetTop - 82; });
      let tm;
      col.addEventListener('scroll', () => { clearTimeout(tm); tm = setTimeout(() => { const i = Math.round(col.scrollTop / 36); rows.forEach((r, k) => r.classList.toggle('on', k === i)); }, 60); });
      rows.forEach((r) => r.addEventListener('click', () => { col.scrollTo({ top: r.offsetTop - 82, behavior: 'smooth' }); }));
    });
  }).observe(sheetEl, { childList: true });
  B.wheelValues = () => [...sheetEl.querySelectorAll('.clubs-b-wcol')].map((c) => { const on = c.querySelector('.on'); return on ? on.dataset.v : ''; });
  B.sheetText = (sel) => { const el = sheetEl.querySelector(sel || 'textarea,input'); return el ? el.value.trim() : ''; };

  /* a "prompt" sheet (mini-program modal with editable textarea): title, content, placeholder, confirm, cb, danger */
  B.promptSheet = (o) => `<h4>${esc(o.title)}</h4>${o.content ? `<p class="pad muted small" style="margin:-6px 0 6px;text-align:center">${esc(o.content)}</p>` : ''}<textarea class="clubs-b-ta" style="background:rgba(255,255,255,.08)" placeholder="${esc(o.placeholder || '')}" maxlength="${o.max || 200}" aria-label="${esc(o.placeholder || o.title)}"></textarea><div class="pad row" style="margin-top:14px"><button class="btn secondary" data-close>${esc(o.cancel || '取消')}</button><button class="btn ${o.danger ? 'danger' : 'primary'}"${B.cb(o.cb)}>${esc(o.confirm || '确定')}</button></div>`;

  /* danger-confirm (mini-program cy-danger-confirm): title + consequence rows + confirm (+ alt) */
  /* destructive / irreversible confirm. 12-19 pop-up audit: this was a medium sheet; per LANE-POPUPS-TALL §1 it is the
     A centred alert now (the kit's openSheet opens res.alert with P.openDialog). Consequence rows become its message. */
  B.dangerSheet = (o) => {
    const parts = [o.content].concat((o.rows || []).map((r) => r[1])).filter(Boolean).map((t) => String(t).replace(/[。.]\s*$/, ''));
    const then = o.on ? o.on : o.cb ? Object.assign({ cb: o.cb }, o.arg !== undefined ? { arg: o.arg } : {}) : { close: '' };
    return { alert: { title: o.title, msg: parts.length ? parts.join('。') + '。' : '', ok: o.confirm, cancel: '取消', then, alt: o.alt ? { t: o.alt.text, on: o.alt.on } : null } };
  };

  /* ---------------- sample data ---------------- */
  const AV = [A('memoji-1.webp'), A('memoji-2.webp'), A('memoji-3.webp'), 'assets/avatar.jpg', A('d_profile.webp')];
  B.AV = AV;
  B.club = { id: '42', name: '外滩夜行俱乐部', owner: true };
  B.topic = { id: '9', name: '外滩夜行 · 霓虹拾光', cover: 'assets/fe-night.jpg', dateRange: '8月2日 — 8月16日', verifyMode: '玩家可到店核销', chips: ['经典定向', '本场 24 人'], structure: '3 章 · 7 站 · 经典定向' };
  B.customers = [
    { id: 41, name: '林夏', avatar: AV[0], verified: 3, pending: 0, last: '外滩夜行 · 霓虹拾光', day: '08-31', remark: '喜欢夜场，常带两位朋友', phone: '138****5621', tags: ['常客', '夜场'], isNew: false },
    { id: 52, name: '阿柚', avatar: AV[1], verified: 0, pending: 2, last: '苏州河夜航', day: '09-02', remark: '', phone: '139****0218', tags: [], isNew: true },
    { id: 63, name: '周一一', avatar: AV[2], verified: 5, pending: 1, last: '外滩建筑线索', day: '08-20', remark: '', phone: '无号码查看权限', tags: ['回头客'], isNew: false },
    { id: 74, name: '未留姓名', avatar: '', verified: 1, pending: 0, last: '', day: '07-28', remark: '', phone: '137****8890', tags: [], isNew: true },
    { id: 85, name: 'Momo', avatar: AV[3], verified: 2, pending: 0, last: '苏州河夜航', day: '08-12', remark: '对坚果过敏', phone: '186****3321', tags: ['过敏提醒'], isNew: false },
  ];
  B.custMeta = (c) => c.pending > 0 ? `待核销 ${c.pending} 张${c.last ? ` · 最近参加「${c.last}」` : ''}` : `核销 ${c.verified} 次${c.day ? ` · 最近 ${c.day}` : ''}`;
  B.members = [
    { id: 11, name: '林夏', avatar: AV[0] }, { id: 12, name: '阿柚', avatar: AV[1] }, { id: 13, name: '周一一', avatar: AV[2] },
    { id: 14, name: 'Momo', avatar: AV[3] }, { id: 15, name: '老陈', avatar: '' },
  ];
})(window.Proto);
