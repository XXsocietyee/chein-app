/* clubs-a lane — shared helpers, sample data and lane CSS for the member-side club pages.
   Mini-program source: chengyinhub-xcx/pages/club/{detail,apply,create,edit,enroll,join-requests,roles,group-code,badges,notify}.
   rpx → px = rpx × 402 / 750 (e.g. 32rpx page gutter → 17px, 240rpx hero → 129px). */
(function (P) {
  'use strict';
  const A = (P.clubsA = {});
  const esc = P.esc;
  A.img = (n) => 'assets/clubs-a/' + n;
  A.px = (rpx) => Math.round((rpx * 402) / 750);

  Object.assign(P.stateNames, {
    guest: '游客', 'guest-review': '游客·需审核', member: '成员', owner: '主理人', admin: '管理员', rejected: '申请未通过',
    gone: '链接失效', intro: '引导页', step1: '第 1 步', step2: '第 2 步', step3: '第 3 步', step4: '第 4 步', merchant: '商家账号',
    'merchant-inactive': '商家未生效', 'status-unconfirmed': '状态未确认', 'submit-failed': '创建未完成', redirecting: '前往申请',
    'missing-param': '链接已失效', 'gate-login': '需登录', 'gate-deny': '不能查看', 'create-unknown': '创建未确认', 'cancel-readback': '取消待刷新',
    'bind-failed': '绑定失败', 'unbind-failed': '解除失败', 'signed-out': '未登录', 'save-unconfirmed': '保存未确认', 'export-failed': '导出失败',
    limit: '已达上限', 'name-taken': '名称被占用', selecting: '选择场次', invalid: '参数缺失', ready: '已出码', 'posts-empty': '帖文为空',
    'posts-error': '帖文失败', 'events-empty': '活动为空', refreshing: '更新中', stale: '未更新', previewed: '已预览', sending: '投递中',
    delivered: '已送达', 'partial-failed': '部分失败', 'action-failed': '处理失败', 'event-scope': '场次委派', draft: '有草稿',
    'save-failed': '保存失败', dissolve: '解散检查', 'mine-empty': '我的为空', 'nearby-empty': '附近为空',
    'member-nopost': '成员·不可发帖',
    'admin-scan': '管理员·扫码', 'admin-code': '管理员·团码', 'admin-checkin': '管理员·核销',
    'admin-activities': '管理员·活动', 'admin-events': '管理员·场次', 'admin-roles': '管理员·角色',
    'owner-publish': '主理人·发布主题', 'owner-review': '主理人·审核中', 'owner-sale-review': '主理人·开售审核',
    'owner-run': '主理人·开一场', 'owner-pending': '主理人·等商家', 'owner-accepted': '主理人·已接受',
    'owner-recruit': '主理人·招商', 'owner-price': '主理人·终价', 'owner-contract': '主理人·发邀约',
    'owner-coop': '主理人·合作邀约', 'owner-execution': '主理人·活动运营',
    'not-started': '未开局', live: '进行中', paused: '已暂停', ended: '已结束',
  });

  /* ---------- sample data (mirrors the mini-program's /api/club/* shapes, zh-Hans copy) ---------- */
  const av = (n) => 'assets/' + (n || 'avatar.jpg');
  A.clubs = {
    c1: { id: 'c1', name: '外滩夜行俱乐部', type: '兴趣社群', city: '上海', members: 26, joinPolicy: 0, leader: '阿柚', cover: 'assets/club_apply_hero.jpg', logo: 'assets/fe-night.jpg',
      intro: '每周五晚在外滩、北外滩和老码头之间走一条夜行路线：解谜、拍照、在江边吃一碗面。新人跟着走一次就熟了。', welcome: '欢迎！周五 19:30 老码头集合，第一次来记得带充电宝。', topics: 3, pending: 2 },
    c2: { id: 'c2', name: '苏州河摄影社', type: '兴趣社群', city: '上海', members: 58, joinPolicy: 1, leader: '老周', cover: 'assets/shanghai-slice.jpg', logo: 'assets/city-camera.jpg',
      intro: '沿苏州河拍胶片，每月一条新路线。入会需要审核，说一句你想拍什么就行。', welcome: '', topics: 1, pending: 0 },
    c3: { id: 'c3', name: '寻味城市小队', type: '旅行组织', city: '上海', members: 12, joinPolicy: 1, leader: '小满', cover: '', logo: '',
      intro: '', welcome: '', topics: 0, pending: 0 },
  };
  A.club = (params) => A.clubs[(params && (params.id || params.clubId)) || 'c1'] || A.clubs.c1;
  A.members = [
    { id: 'm1', name: '阿柚', role: 'owner', lv: 6, join: '创建俱乐部', avatar: av('avatar.jpg') },
    { id: 'm2', name: '老周', role: 'admin', lv: 4, join: '加入 2026-03-02', avatar: av('city-camera.jpg') },
    { id: 'm3', name: '小满', role: '', lv: 3, join: '加入 2026-05-18', avatar: av('flavor-tour.jpg') },
    { id: 'm4', name: 'Kiki', role: '', lv: 2, join: '加入 2026-08-09', avatar: av('treasure-hunter.jpg') },
    { id: 'm5', name: '夜猫子', role: '', lv: 1, join: '加入 2026-11-30', avatar: av('fe-night.jpg') },
    { id: 'm6', name: '城瘾玩家', role: '', lv: 0, join: '加入 2026-12-08', avatar: A.img('d_profile.jpg') },
  ];
  A.events = [
    { id: 'a1', name: '外滩夜行档案', addr: '老码头', cat: '城市定向', tag: '12月12日 19:30 · 未开始', tone: 'upcoming', signup: '6/20', stations: '5', km: '3.2km', img: 'assets/fe-night.jpg' },
    { id: 'a3', name: '寻宝猎人 · 豫园篇', addr: '豫园', cat: '解谜路线', tag: '今天 14:00 · 已开始', tone: 'live', signup: '12/16', stations: '7', km: '', img: 'assets/treasure-hunter.jpg', game: true },
  ];
  A.posts = [
    { id: 'p1', who: '阿柚', avatar: av('avatar.jpg'), when: '2 小时前', mine: false, text: '昨晚的外滩夜行路线太好玩了，第三个线索在老码头。下周五换北外滩线，想来的在活动里报名。', img: 'assets/fe-night.jpg', likes: 23, comments: [['小满', '第三个线索我找了二十分钟'], ['Kiki', '下周一定来']], notice: false, edited: 1 },
    { id: 'p2', who: '探索者', avatar: av('avatar.jpg'), when: '昨天', mine: true, text: '第一次跟团，节奏刚刚好，江边那碗葱油拌面记住了。', img: 'assets/flavor-tour.jpg', likes: 8, comments: [], notice: false, edited: 0 },
    { id: 'p3', who: '老周', avatar: av('city-camera.jpg'), when: '3 天前', mine: false, text: '【公告】12月起集合点改到老码头东门，迟到超过 15 分钟请在群里说一声。', img: '', likes: 15, comments: [['阿柚', '收到']], notice: true, edited: 0 },
  ];
  A.board = [
    { rank: 1, name: '阿柚', avatar: av('avatar.jpg'), n: 6, km: '18.4km', t: '5h12m', pts: '920' },
    { rank: 2, name: 'Kiki', avatar: av('treasure-hunter.jpg'), n: 5, km: '15.0km', t: '4h40m', pts: '810' },
    { rank: 3, name: '老周', avatar: av('city-camera.jpg'), n: 4, km: '12.2km', t: '3h55m', pts: '760' },
    { gap: true, hidden: 9 },
    { rank: 13, name: '你', me: true, avatar: av('avatar.jpg'), n: 1, km: '3.2km', t: '1h05m', pts: '120' },
  ];

  /* ---------- tiny view-model helper: a page renders a host, bind() redraws it from a model ---------- */
  // actions: { name(el, model, draw, ev) }; elements use data-ca="name". Inputs use data-f="field".
  A.mount = function (root, hostSel, model, view, actions, onInput) {
    const host = typeof hostSel === 'string' ? root.querySelector(hostSel) : hostSel;
    const draw = () => { if (host) { host.innerHTML = view(model); A.initSeg(host); } };
    root.addEventListener('click', (e) => {
      const t = e.target.closest('[data-ca]');
      if (!t || !root.contains(t)) return;
      const fn = actions && actions[t.dataset.ca];
      if (!fn) return;
      e.preventDefault(); e.stopPropagation();
      fn(t, model, draw, e);
    });
    if (onInput) root.addEventListener('input', (e) => { const t = e.target.closest('[data-f]'); if (t) onInput(t, model, draw, e); });
    draw();
    return draw;
  };
  // segmented controls drawn after the framework's initControls ran (A.mount redraws)
  A.initSeg = function (scope) {
    scope.querySelectorAll('[data-seg]').forEach((seg) => {
      if (seg.dataset.caInit) return; seg.dataset.caInit = '1';
      const thumb = seg.querySelector('.thumb'); const btns = [...seg.querySelectorAll('button')];
      const place = (b) => { if (b && thumb) P.ui.placeThumb(seg, b); };
      btns.forEach((b) => b.addEventListener('click', () => { btns.forEach((x) => x.classList.toggle('sel', x === b)); place(b); }));
      requestAnimationFrame(() => place(seg.querySelector('.sel') || btns[0]));
    });
  };
  // Sheets opened from model-driven pages: A.openSheet(html, handlers) — buttons inside use data-cas="name".
  let sheetHandlers = null;
  A.sheetHtml = '';
  P.sheets = P.sheets || {};
  P.sheets['clubs-a-dyn'] = () => A.sheetHtml;
  A.openSheet = function (html, handlers, full) {
    A.sheetHtml = html; sheetHandlers = handlers || {};
    P.openSheet('clubs-a-dyn', full);
  };
  document.addEventListener('click', (e) => {
    const t = e.target.closest('[data-cas]');
    if (!t || !sheetHandlers) return;
    const fn = sheetHandlers[t.dataset.cas];
    if (!fn) return;
    e.preventDefault(); e.stopPropagation();
    fn(t, e);
  });
  document.addEventListener('input', (e) => {
    const t = e.target.closest('[data-casf]');
    if (t && sheetHandlers && sheetHandlers.input) sheetHandlers.input(t, e);
  });
  // alert dialog whose OK runs a callback (framework dialogs only take declarative actions)
  A.confirm = function (cfg, fn) {
    P.openDialog(Object.assign({}, cfg, { then: { close: '' } }));
    const ok = document.querySelector('#dialog .acts .rv-btn.pri');
    if (ok && fn) ok.addEventListener('click', () => fn(), { once: true });
  };
  A.later = (ms, fn) => setTimeout(fn, ms);
  A.busy = (el, ms, fn) => { if (!el) return fn(); el.classList.add('busy'); el.dataset.label = el.innerHTML; el.innerHTML = ''; setTimeout(() => { el.classList.remove('busy'); el.innerHTML = el.dataset.label; if (document.body.contains(el)) fn(); }, ms || 800); };
  // timers that die with the screen
  A.interval = (root, fn, ms) => { const h = setInterval(() => { if (!document.body.contains(root)) { clearInterval(h); return; } fn(); }, ms); return h; };

  /* ---------- shared fragments ---------- */
  A.pageTitle = (t, sub) => `<div class="lt clubs-a-title">${esc(t)}</div>${sub ? `<div class="subtitle clubs-a-sub">${esc(sub)}</div>` : ''}`;
  A.progress = (step, n) => `<div class="clubs-a-prog" role="status" aria-label="第${step}步，共${n || 4}步">${Array.from({ length: n || 4 }, (_, i) => `<i class="${i < step ? 'on' : ''}"></i>`).join('')}</div>`;
  A.inlineErr = (title, sub, action, ca) => `<div class="clubs-a-ierr" role="alert">${P.icon('warn', 16)}<div><b>${esc(title)}</b>${sub ? `<span>${esc(sub)}</span>` : ''}</div>${action ? `<button class="link" ${ca}>${esc(action)}</button>` : ''}</div>`;
  A.fieldErr = (t) => (t ? `<div class="clubs-a-ferr">${P.icon('warn', 13)}${esc(t)}</div>` : '');
  A.qr = (seed) => {
    // deterministic pseudo-QR (21×21) so the code visibly changes on refresh
    let s = 0; String(seed).split('').forEach((c) => { s = (s * 31 + c.charCodeAt(0)) >>> 0; });
    const rnd = () => ((s = (s * 1103515245 + 12345) >>> 0) / 4294967296);
    let cells = '';
    for (let y = 0; y < 21; y++) for (let x = 0; x < 21; x++) {
      const finder = (x < 7 && y < 7) || (x > 13 && y < 7) || (x < 7 && y > 13);
      let on;
      if (finder) { const fx = x > 13 ? x - 14 : x; const fy = y > 13 ? y - 14 : y; on = fx === 0 || fx === 6 || fy === 0 || fy === 6 || (fx > 1 && fx < 5 && fy > 1 && fy < 5); } else on = rnd() > 0.52;
      if (on) cells += `<rect x="${x}" y="${y}" width="1" height="1"/>`;
    }
    return `<svg viewBox="-1 -1 23 23" width="100%" height="100%" aria-label="团核销码" role="img"><rect x="-1" y="-1" width="23" height="23" fill="#fff"/><g fill="#000">${cells}</g></svg>`;
  };

  /* ---------- lane CSS (prefixed .clubs-a-) ---------- */
  const css = `
.clubs-a-title{margin-top:10px;margin-bottom:10px}
.clubs-a-sub{margin:-2px 16px 22px;color:var(--ink3);font-size:13px}
.clubs-a-prog{display:flex;gap:6px;margin:18px 16px 26px}
.clubs-a-prog i{flex:1;height:4px;border-radius:2px;background:rgba(255,255,255,.14);transition:background .35s var(--ease)}
.clubs-a-prog i.on{background:#F8F8F8}
.clubs-a-ierr{display:flex;gap:10px;align-items:flex-start;margin:0 16px 12px;padding:12px 14px;border-radius:12px;background:rgba(255,69,58,.14);color:#FF6961;font-size:13px;animation:clubs-a-rise .35s var(--spring)}
.clubs-a-ierr>div{flex:1;display:flex;flex-direction:column;gap:2px}.clubs-a-ierr span{color:var(--ink2)}
.clubs-a-ierr .link{color:#FF6961;font-weight:600;background:none;border:0;cursor:pointer;white-space:nowrap}
.clubs-a-ferr{display:flex;align-items:center;gap:4px;color:#FF6961;font-size:12px;margin:6px 4px 0}
.clubs-a-rise{animation:clubs-a-rise .45s var(--spring) both}
@keyframes clubs-a-rise{from{opacity:0;transform:translateY(14px)}to{opacity:1;transform:none}}
@keyframes clubs-a-pop{0%{transform:scale(.6);opacity:0}60%{transform:scale(1.12)}100%{transform:scale(1);opacity:1}}
@keyframes clubs-a-leave{to{opacity:0;transform:translateX(40px);height:0;margin:0;padding:0}}
.clubs-a-leaving{animation:clubs-a-leave .4s var(--ease) forwards;overflow:hidden}
.clubs-a-insert{animation:clubs-a-rise .4s var(--spring) both}
/* detail — pages/club/detail/index.wxss, rpx × 402/750.
   Cover 320rpx under the nav spacer; logo 112rpx sits on the cover seam; name is the 58rpx page title. */
.clubs-a-cover{height:${A.px(320)}px;margin:0;background:center/cover var(--surface);position:relative;z-index:3}
.clubs-a-cover::after{content:"";position:absolute;inset:0;z-index:2;pointer-events:none;background:linear-gradient(180deg,rgba(0,0,0,0) 0%,rgba(0,0,0,0) 38%,rgba(0,0,0,.55) 68%,var(--bg) 100%)}
.clubs-a-profile{position:relative;z-index:4;margin:0;padding:${A.px(16)}px ${A.px(28)}px ${A.px(8)}px;background:var(--bg);animation:clubs-a-rise .5s var(--spring) both}
.clubs-a-id{display:flex;align-items:center;gap:${A.px(20)}px;min-height:${A.px(112)}px;position:relative;top:calc(-${A.px(56)}px - ${A.px(16)}px);margin-bottom:calc(-${A.px(56)}px - ${A.px(16)}px)}
.screen[data-page="club-detail"] .clubs-a-id .glass-btn{width:${A.px(88)}px;height:${A.px(88)}px;border-radius:50%;background:var(--surface2);border:0;box-shadow:none;backdrop-filter:none;-webkit-backdrop-filter:none}
.clubs-a-logo{width:${A.px(112)}px;height:${A.px(112)}px;border-radius:${A.px(24)}px;object-fit:cover;background:var(--ink);border:${A.px(6)}px solid var(--bg);box-sizing:border-box;flex:0 0 auto;cursor:pointer}
.clubs-a-name{flex:1;min-width:0;font:700 ${A.px(58)}px/1.15 var(--sysd);letter-spacing:-.02em;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.clubs-a-meta{display:flex;flex-direction:column;align-items:flex-start;gap:${A.px(12)}px;margin:${A.px(20)}px 0 0;color:var(--ink);font-size:${A.px(32)}px}
.clubs-a-meta>div{display:flex;align-items:center;gap:${A.px(12)}px;min-width:0;align-self:stretch;max-width:100%}
.clubs-a-meta svg{flex:0 0 auto;color:var(--ink)}
.clubs-a-meta .grow{flex:1;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.clubs-a-quit{margin-left:auto;min-height:${A.px(88)}px;color:var(--ink3);background:none;border:0;font:500 ${A.px(24)}px var(--sys);cursor:pointer;padding:0}
.clubs-a-reason{display:block;margin-top:${A.px(8)}px;color:#D58300;font-size:${A.px(24)}px}
.clubs-a-tabs{margin:${A.px(8)}px 0 0}
.clubs-a-tabs .seg{margin:0 ${A.px(32)}px}
.clubs-a-feed{padding:0 0 40px;border-top:.5px solid var(--line)}
.clubs-a-composer{display:flex;align-items:flex-start;gap:${A.px(24)}px;margin:0;padding:${A.px(24)}px ${A.px(32)}px;border-radius:0;background:none;border-bottom:.5px solid var(--line);cursor:pointer}
.clubs-a-composer:active{opacity:.88}
.clubs-a-composer .who{display:block;font:600 ${A.px(28)}px var(--sys)}
.clubs-a-composer .ph{margin-top:2px;font-size:${A.px(28)}px;color:var(--ink2)}
.clubs-a-composer .tools{display:flex;gap:${A.px(48)}px;color:var(--ink);margin-top:${A.px(24)}px}
.clubs-a-notice{margin:${A.px(24)}px ${A.px(32)}px 0;padding:${A.px(24)}px;border-radius:${A.px(24)}px;background:var(--surface);border:.5px solid rgba(255,255,255,.16);color:var(--ink);font-size:${A.px(22)}px;cursor:pointer}
.clubs-a-notice .k{font:600 ${A.px(24)}px var(--sys);margin-bottom:${A.px(16)}px}
.clubs-a-notice .row{display:flex;align-items:center;gap:${A.px(16)}px}
.clubs-a-notice .dot{width:${A.px(12)}px;height:${A.px(12)}px;border-radius:50%;background:var(--ink);flex:0 0 auto}
.clubs-a-notice span{flex:1;color:var(--ink2);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.clubs-a-post{position:relative;margin:0;padding:${A.px(24)}px ${A.px(32)}px ${A.px(12)}px;border-radius:0;background:none;border-bottom:.5px solid var(--line)}
.clubs-a-post .ava{position:absolute;left:${A.px(32)}px;top:${A.px(24)}px;width:${A.px(72)}px;height:${A.px(72)}px;border-radius:50%;object-fit:cover;border:1.5px solid rgba(255,255,255,.16);box-sizing:border-box;background:var(--elev)}
.clubs-a-post .main{min-width:0;padding-left:calc(${A.px(72)}px + ${A.px(24)}px)}
.clubs-a-post .hd{display:flex;align-items:flex-start;gap:8px;min-height:${A.px(40)}px}
.clubs-a-post .hd .who{flex:1;min-width:0;cursor:pointer}
.clubs-a-post .hd .who b{display:block;font:600 ${A.px(28)}px var(--sys);overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.clubs-a-post .hd .tiny{margin-top:1px;font-size:${A.px(24)}px;color:var(--ink3)}
.clubs-a-post p{margin:4px 0 8px;font-size:${A.px(28)}px;line-height:1.45}
.clubs-a-post p.clamp{display:-webkit-box;-webkit-line-clamp:4;-webkit-box-orient:vertical;overflow:hidden}
.clubs-a-post .img{aspect-ratio:4/3;height:auto;border-radius:${A.px(16)}px;background:center/cover var(--strong);cursor:zoom-in;margin-bottom:8px}
.clubs-a-acts{display:flex;gap:18px;align-items:center;color:var(--ink2);font-size:13px}
.clubs-a-acts button{background:none;border:0;color:inherit;display:inline-flex;gap:5px;align-items:center;cursor:pointer;font:inherit;padding:4px 0;transition:transform .18s var(--spring)}
.clubs-a-acts button:active{transform:scale(.92)}
.clubs-a-acts button.on{color:#FF453A}
.clubs-a-acts button.on svg{animation:clubs-a-pop .4s var(--spring)}
.clubs-a-mod{display:flex;gap:14px;margin-top:10px;padding-top:10px;border-top:.5px solid var(--line)}
.clubs-a-mod button{background:none;border:0;color:var(--ink3);font-size:13px;cursor:pointer;padding:2px 0}
.clubs-a-follow{position:absolute;left:calc(${A.px(32)}px + ${A.px(72)}px - 12px);top:calc(${A.px(24)}px + ${A.px(72)}px - 12px);width:18px;height:18px;padding:0;border-radius:50%;border:2px solid var(--bg);background:#F8F8F8;color:#0A0A0A;font-size:0;cursor:pointer;z-index:2}
.clubs-a-follow::before{content:"+";font:700 13px/14px var(--sys)}
.clubs-a-follow.on{background:#22C55E;color:#fff}
.clubs-a-follow.on::before{content:"✓";font-size:11px}
.clubs-a-comments{margin-top:10px;padding:10px 12px;border-radius:12px;background:var(--surface2);font-size:13px}
.clubs-a-cm{display:flex;gap:6px;align-items:baseline;padding:4px 0}
.clubs-a-cm b{font-weight:600;color:var(--ink2)}.clubs-a-cm span{flex:1}
.clubs-a-cm button{background:none;border:0;color:var(--ink3);font-size:12px;cursor:pointer}
.clubs-a-cbar{display:flex;gap:8px;margin-top:8px}
.clubs-a-cbar input{flex:1;background:var(--raised);border:0;border-radius:16px;height:36px;padding:0 14px;color:var(--ink);font:13px var(--sys);outline:none}
.clubs-a-ev{margin:0 ${A.px(32)}px ${A.px(24)}px;border-radius:${A.px(32)}px;overflow:hidden;background:var(--elev);cursor:pointer}
.clubs-a-ev:active{opacity:.92}
.clubs-a-ev .cv{height:${A.px(260)}px;background:center/cover var(--strong);position:relative}
.clubs-a-ev .st{position:absolute;left:${A.px(16)}px;top:${A.px(16)}px;padding:2px ${A.px(16)}px;border-radius:100px;background:var(--elev);font:500 ${A.px(20)}px var(--sys);color:#D58300}
.clubs-a-ev .st.live{color:#22C55E}
.clubs-a-ev .bd{display:flex;flex-direction:column;gap:${A.px(12)}px;padding:${A.px(24)}px}
.clubs-a-ev .nm{font:700 ${A.px(28)}px var(--sys)}
.clubs-a-ev .tm{color:var(--ink2);font-size:${A.px(24)}px}
.clubs-a-ev .stats{display:flex;gap:${A.px(64)}px}
.clubs-a-ev .stats div{display:flex;flex-direction:column;gap:1px}
.clubs-a-ev .stats b{font:700 ${A.px(32)}px var(--sys);font-variant-numeric:tabular-nums}
.clubs-a-ev .stats span{font-size:${A.px(20)}px;color:var(--ink3)}
.clubs-a-ev .acts{display:flex;align-items:center;flex-wrap:wrap;gap:${A.px(16)}px}
.clubs-a-sechead{display:flex;align-items:center;gap:10px;margin:6px 16px 12px;color:var(--ink2);font-size:13px}
.clubs-a-sechead i{flex:1;height:.5px;background:var(--line)}
.clubs-a-sechead button{background:none;border:0;color:var(--ink);font:600 13px var(--sys);cursor:pointer;display:inline-flex;align-items:center;gap:2px}
.clubs-a-intro{margin:0 16px 16px;line-height:1.6;color:var(--ink2);white-space:pre-wrap}
.clubs-a-facts{display:flex;gap:8px;margin:0 16px 12px}
.clubs-a-facts div{flex:1;padding:${A.px(24)}px ${A.px(20)}px;border-radius:${A.px(32)}px;background:var(--strong);text-align:center;display:flex;flex-direction:column;gap:3px;cursor:pointer}
.clubs-a-facts b{font:600 15px var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.clubs-a-facts span{font-size:12px;color:var(--ink3)}
.clubs-a-badgeentry{display:flex;align-items:center;gap:${A.px(20)}px;min-height:${A.px(88)}px;margin:0 ${A.px(32)}px ${A.px(32)}px;padding:0 ${A.px(28)}px;border-radius:${A.px(32)}px;background:var(--strong);cursor:pointer}
.clubs-a-badgeentry span{flex:1}
.clubs-a-strip{display:flex;gap:10px;margin:0 16px 8px;overflow-x:auto}
.clubs-a-strip button{flex:0 0 ${A.px(112)}px;background:none;border:0;color:var(--ink);display:flex;flex-direction:column;align-items:center;gap:4px;cursor:pointer;font:12px var(--sys);padding:0}
.clubs-a-strip .ph{width:52px;height:52px;border-radius:50%;background:center/cover var(--raised)}
.clubs-a-strip em{font-style:normal;font-size:12px;padding:1px 6px;border-radius:8px;background:rgba(255,255,255,.12);color:var(--ink)}
.clubs-a-strip em.admin{background:rgba(255,255,255,.12);color:var(--ink2)}
.clubs-a-locked{margin:0 16px 8px;padding:22px 14px;border-radius:12px;background:var(--elev);text-align:center;color:var(--ink3);display:flex;flex-direction:column;align-items:center;gap:8px}
.clubs-a-member{display:flex;align-items:center;gap:12px;padding:10px 16px;animation:clubs-a-rise .4s var(--spring) both}
.clubs-a-member .tx{flex:1;min-width:0;cursor:pointer}
.clubs-a-member .tx b{display:flex;gap:6px;align-items:center;font-weight:600}
.clubs-a-member .tx span{font-size:12px;color:var(--ink3)}
.clubs-a-member .role{font-size:12px;padding:1px 6px;border-radius:8px;background:rgba(255,255,255,.12);color:var(--ink);font-weight:500}
.clubs-a-member .role.admin{background:rgba(255,255,255,.12);color:var(--ink2)}
.clubs-a-member .acts{display:flex;gap:6px}
.clubs-a-mini{height:30px;padding:0 11px;border-radius:16px;border:0;background:rgba(255,255,255,.1);color:var(--ink);font:500 12px var(--sys);cursor:pointer;white-space:nowrap;transition:transform .18s var(--spring)}
.clubs-a-mini:active{transform:scale(.94)}
.clubs-a-mini.warn{color:#FFB340}.clubs-a-mini.red{color:#FF6961}.clubs-a-mini.pri{background:#F8F8F8;color:#0A0A0A}
.clubs-a-mini.busy{pointer-events:none;opacity:.6}
.clubs-a-lb{margin:0 16px 8px;border-radius:16px;background:var(--elev);overflow:hidden}
.clubs-a-lb .r{display:flex;align-items:center;gap:10px;padding:10px 14px;cursor:pointer}
.clubs-a-lb .r+.r{border-top:.5px solid var(--line)}
.clubs-a-lb .r.me{background:rgba(255,255,255,.06)}
.clubs-a-lb .rk{width:22px;text-align:center;font:700 15px var(--cond);color:var(--ink3)}.clubs-a-lb .rk.top{color:var(--ink)}
.clubs-a-lb .mn{flex:1;min-width:0}.clubs-a-lb .mn span{display:block;font-size:12px;color:var(--ink3)}
.clubs-a-lb .pts{font:700 17px var(--cond)}
.clubs-a-lb .gap{text-align:center;color:var(--ink3);font-size:12px;padding:8px 0;border-top:.5px solid var(--line)}
.clubs-a-quick{display:grid;grid-template-columns:repeat(5,minmax(0,1fr));margin:0 0 4px;padding:${A.px(24)}px ${A.px(32)}px ${A.px(32)}px}
.clubs-a-quick button{background:none;border:0;color:var(--ink);display:flex;flex-direction:column;align-items:center;gap:${A.px(16)}px;font:${A.px(22)}px var(--sys);cursor:pointer;width:100%;min-width:0;white-space:nowrap;padding:0}
.clubs-a-quick button span{width:${A.px(98)}px;height:${A.px(98)}px;border-radius:50%;display:grid;place-items:center;background:#4D4D4D;border:0;color:var(--ink)}
.clubs-a-quick button:active span{opacity:.88}
.clubs-a-now{margin:0 ${A.px(32)}px ${A.px(24)}px;padding:${A.px(32)}px;border-radius:${A.px(32)}px;background:var(--elev);border:.5px solid rgba(255,255,255,.12)}
.clubs-a-now .k{display:flex;align-items:center;gap:${A.px(12)}px;font-size:${A.px(22)}px;color:var(--ink3)}
.clubs-a-now .k i{width:${A.px(12)}px;height:${A.px(12)}px;border-radius:50%;background:#D58300}
@keyframes clubs-a-pulse{50%{opacity:.3}}
.clubs-a-now .t{font:700 ${A.px(36)}px/1.2 var(--sysd);margin:${A.px(16)}px 0 0;color:var(--ink)}
.clubs-a-now .h{font-size:13px;color:var(--ink2);margin-bottom:12px}
.clubs-a-stats{display:grid;grid-template-columns:repeat(4,1fr);gap:8px;margin:0 16px 10px}
.clubs-a-stats div{padding:${A.px(16)}px ${A.px(8)}px;border-radius:${A.px(16)}px;background:var(--elev);text-align:center;display:flex;flex-direction:column;gap:${A.px(8)}px;cursor:pointer}
.clubs-a-stats b{font:800 ${A.px(28)}px var(--sys);font-variant-numeric:tabular-nums}.clubs-a-stats span{font-size:${A.px(22)}px;color:var(--ink3)}
.clubs-a-proj{display:flex;align-items:center;gap:12px;padding:12px 14px;cursor:pointer}
.clubs-a-proj+.clubs-a-proj{border-top:.5px solid var(--line)}
.clubs-a-proj img{width:56px;height:56px;border-radius:12px;object-fit:cover}
.clubs-a-proj .mn{flex:1;min-width:0}.clubs-a-proj .mn span{display:block;font-size:12px;color:var(--ink3);margin-top:2px}
.clubs-a-proj .tools{display:flex;gap:6px;margin-top:8px}
.clubs-a-fold{margin:0 16px 10px;border-radius:16px;background:var(--elev);overflow:hidden}
.clubs-a-fold>button{width:100%;display:flex;align-items:center;justify-content:space-between;padding:14px 16px;background:none;border:0;color:var(--ink);font:500 15px var(--sys);cursor:pointer}
.clubs-a-fold>button svg{transition:transform .3s var(--spring);opacity:.5}
.clubs-a-fold.open>button svg{transform:rotate(90deg)}
.clubs-a-fold .panel{padding:0 14px 14px;animation:clubs-a-rise .35s var(--spring)}
.clubs-a-pool{padding:12px;border-radius:12px;background:var(--surface2);margin-top:8px}
.clubs-a-pool .top{display:flex;justify-content:space-between;gap:8px}
.clubs-a-pool .foot{display:flex;justify-content:space-between;align-items:center;margin-top:8px;font-size:12px;color:var(--ink3)}
.clubs-a-joinfloat{position:sticky;top:calc(100% - 72px);height:0;display:flex;justify-content:flex-end;padding:0 ${A.px(32)}px;z-index:30;pointer-events:none;transition:transform .35s var(--ease),opacity .3s}
.clubs-a-joinfloat.hide{transform:translateY(calc(100% + 48px));opacity:0}
.clubs-a-joinbtn{pointer-events:auto;height:${A.px(68)}px;padding:0 ${A.px(32)}px;border-radius:100px;border:0;background:#F8F8F8;color:#0A0A0A;font:600 ${A.px(24)}px var(--sys);display:inline-flex;align-items:center;gap:4px;cursor:pointer;box-shadow:0 4px 12px rgba(0,0,0,.28)}
.clubs-a-joinbtn:active{transform:scale(.96)}
.clubs-a-joinbtn .ck{display:none}
.clubs-a-joinbtn.busy{background:#8E8E93;color:#1c1c1e;pointer-events:none}
.clubs-a-joinbtn.done{background:var(--green);color:#fff}.clubs-a-joinbtn.done .ck{display:inline-flex;animation:clubs-a-pop .45s var(--spring)}
.clubs-a-joinbtn.pending{background:rgba(255,255,255,.14);color:var(--ink2);pointer-events:none}
.clubs-a-welcome .note{padding:12px 14px;border-radius:12px;background:var(--elev);margin:0 16px 12px}
.clubs-a-welcome .note small{display:block;color:var(--ink3);margin-bottom:4px}
.clubs-a-welcome .it{display:flex;gap:12px;align-items:center;margin:0 16px 10px;animation:clubs-a-rise .45s var(--spring) both}
.clubs-a-welcome .it .ic{width:40px;height:40px;border-radius:12px;background:var(--raised);display:grid;place-items:center}
.clubs-a-welcome .it span{display:block;font-size:12px;color:var(--ink3)}
.clubs-a-conseq{margin:0 16px 14px;display:flex;flex-direction:column;gap:10px}
.clubs-a-conseq div{display:flex;gap:10px;align-items:flex-start;font-size:13px;color:var(--ink2)}
.clubs-a-conseq svg{flex:0 0 auto;color:#FF9F0A;margin-top:1px}
/* forms */
.clubs-a-opt{display:flex;align-items:center;justify-content:space-between;margin:0 16px 10px;padding:16px;border-radius:16px;background:var(--elev);cursor:pointer;border:1.5px solid transparent;transition:border-color .2s,transform .18s var(--spring)}
.clubs-a-opt:active{transform:scale(.98)}
.clubs-a-opt.on{border-color:#F8F8F8}
.clubs-a-radio{width:22px;height:22px;border-radius:50%;border:1.5px solid rgba(255,255,255,.35);display:grid;place-items:center;transition:all .2s}
.clubs-a-opt.on .clubs-a-radio{background:#F8F8F8;border-color:#F8F8F8}
.clubs-a-opt.on .clubs-a-radio::after{content:"";width:8px;height:8px;border-radius:50%;background:#000;animation:clubs-a-pop .3s var(--spring)}
.clubs-a-check{width:22px;height:22px;border-radius:8px;border:1.5px solid rgba(255,255,255,.35);display:grid;place-items:center;color:#000;transition:all .2s}
.clubs-a-opt.on .clubs-a-check{background:#F8F8F8;border-color:#F8F8F8}
.clubs-a-chips{display:flex;flex-wrap:wrap;gap:10px;margin:0 16px}
.clubs-a-chips button{height:40px;padding:0 14px;border-radius:22px;border:.5px solid rgba(255,255,255,.16);background:rgba(255,255,255,.06);color:var(--ink);font:500 15px var(--sys);display:inline-flex;align-items:center;gap:6px;cursor:pointer;transition:all .2s var(--spring)}
.clubs-a-chips button img{width:18px;height:18px;filter:invert(1)}
.clubs-a-chips button.on{background:#F8F8F8;color:#0A0A0A}.clubs-a-chips button.on img{filter:none}
.clubs-a-chips button.shake{animation:clubs-a-shake .35s}
@keyframes clubs-a-shake{25%{transform:translateX(-4px)}75%{transform:translateX(4px)}}
.clubs-a-count{margin:12px 20px;color:var(--ink3);font-size:13px}
.clubs-a-imgs{display:flex;gap:10px;margin:0 16px 16px}
.clubs-a-imgs button{border:1px dashed rgba(255,255,255,.25);background:center/cover var(--elev);color:var(--ink3);border-radius:16px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;font:12px var(--sys);cursor:pointer;transition:transform .18s var(--spring)}
.clubs-a-imgs button:active{transform:scale(.97)}
.clubs-a-imgs button.has{border-style:solid;border-color:transparent;color:transparent}
.clubs-a-imgs .cv{flex:1;height:${A.px(260)}px}.clubs-a-imgs .lg{width:${A.px(260)}px;height:${A.px(260)}px}
.clubs-a-req{color:#FF453A;margin-left:2px}
.clubs-a-bottom{position:sticky;bottom:0;padding:12px 16px 30px;background:linear-gradient(rgba(0,0,0,0),var(--bg) 35%);z-index:15}
.clubs-a-bottom .btn:not(.small):not(.link){height:52px!important;min-height:52px;border-radius:100px!important;font:600 15px var(--sys)!important;padding-top:0;padding-bottom:0}
.clubs-a-bottom{display:flex;flex-wrap:wrap;gap:10px}
/* review 5: forms breathe — stacked label-above fields (full width, nothing clipped), more space between groups */
.screen[data-page="club-apply"] .clubs-a-title,.screen[data-page="club-create"] .clubs-a-title{margin-bottom:22px}
.screen[data-page="club-apply"] .field,.screen[data-page="club-create"] .field,.screen[data-page="club-edit"] .field{margin:0 16px 20px}
.screen[data-page="club-apply"] .field label,.screen[data-page="club-create"] .field label,.screen[data-page="club-edit"] .field label{font:500 13px var(--sys);color:var(--ink2);margin:0 4px 8px}
.screen[data-page="club-apply"] .field input,.screen[data-page="club-create"] .field input,.screen[data-page="club-edit"] .field input{min-height:52px;background:rgba(28,28,30,.72);text-overflow:clip}
.screen[data-page="club-apply"] .field textarea,.screen[data-page="club-create"] .field textarea,.screen[data-page="club-edit"] .field textarea{field-sizing:content;min-height:110px;background:rgba(28,28,30,.72)}
.clubs-a-opt{min-height:56px}
.clubs-a-opt+.clubs-a-opt{margin-top:10px}
.clubs-a-bottom>.btn{flex:1 1 0}
.clubs-a-bottom>:not(.btn){flex:1 0 100%}
.clubs-a-bottom .btn[aria-disabled="true"]{opacity:.38}
.clubs-a-introhero{position:absolute;inset:0;background:center/cover #111;z-index:0}
.clubs-a-introhero::after{content:"";position:absolute;inset:0;background:linear-gradient(rgba(0,0,0,.1),rgba(0,0,0,.2) 40%,#000 92%)}
.clubs-a-introbody{position:absolute;left:0;right:0;bottom:0;padding:0 16px 40px;z-index:2}
.clubs-a-introbody h1{font:800 34px/1.25 var(--sysd);margin:0 0 24px;white-space:pre-line;animation:clubs-a-rise .6s var(--spring) both}
.clubs-a-status{margin:0 16px 12px;padding:16px;border-radius:16px;background:var(--elev)}
.clubs-a-status .kv{display:flex;justify-content:space-between;padding:8px 0;font-size:15px}.clubs-a-status .kv span{color:var(--ink3)}
.clubs-a-upload{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin:0 16px}
.clubs-a-upload>*{aspect-ratio:1;border-radius:12px;background:center/cover var(--elev);position:relative;border:0;cursor:pointer;color:var(--ink3);display:grid;place-items:center}
.clubs-a-upload .x{position:absolute;right:4px;top:4px;width:22px;height:22px;border-radius:12px;background:rgba(0,0,0,.6);display:grid;place-items:center;color:#fff;border:0;cursor:pointer}
.clubs-a-upload .fail{position:absolute;inset:0;border-radius:12px;background:rgba(255,69,58,.45);color:#fff;display:grid;place-items:center;font-size:12px}
.clubs-a-upload .up::after{content:"";position:absolute;inset:0;border-radius:12px;background:rgba(0,0,0,.5)}
/* ops pages */
.clubs-a-team{margin:0 16px 12px;border-radius:16px;background:var(--elev);overflow:hidden;animation:clubs-a-rise .45s var(--spring) both}
.clubs-a-team .hd{display:flex;align-items:center;gap:12px;padding:14px;cursor:pointer}
.clubs-a-team .hd img{width:${A.px(170)}px;height:${A.px(170)}px;border-radius:12px;object-fit:cover}
.clubs-a-team .hd .mn{flex:1;min-width:0}.clubs-a-team .hd b{font:700 17px var(--sysd)}.clubs-a-team .hd span{display:block;color:var(--ink3);font-size:13px;margin-top:4px}
.clubs-a-team .hd svg{transition:transform .3s var(--spring);opacity:.6}
.clubs-a-team.open .hd svg{transform:rotate(90deg)}
.clubs-a-team .bd{padding:0 14px 14px;animation:clubs-a-rise .35s var(--spring)}
.clubs-a-money{padding:10px 12px;border-radius:12px;background:var(--surface2);margin-bottom:10px;font-size:12px}
.clubs-a-money .nums{display:flex;gap:10px;color:var(--ink3);margin-top:4px;flex-wrap:wrap}.clubs-a-money .net{color:var(--ink)}
.clubs-a-ticket{padding:10px 0;border-top:.5px solid var(--line)}
.clubs-a-ticket .top{display:flex;justify-content:space-between;font-weight:600;margin-bottom:6px}
.clubs-a-reg{display:flex;align-items:center;gap:10px;padding:6px 0}
.clubs-a-reg .l{flex:1;display:flex;align-items:center;gap:10px;cursor:pointer}
.clubs-a-reg .ck{font-size:12px;padding:3px 9px;border-radius:8px;cursor:pointer;background:rgba(255,159,10,.16);color:#FFB340}
.clubs-a-reg .ck.done{background:rgba(48,209,88,.16);color:#5BE584}
.clubs-a-req-card{margin:0 16px 12px;padding:14px;border-radius:16px;background:var(--elev);transition:all .4s var(--ease)}
.clubs-a-req-card .row{gap:12px}
.clubs-a-req-card .msg{display:block;margin-top:10px;padding:10px 12px;border-radius:12px;background:var(--surface2);color:var(--ink2);font-size:13px}
.clubs-a-pill{display:inline-flex;align-items:center;gap:4px;height:30px;padding:0 12px;border-radius:16px;background:var(--elev);font-size:13px;color:var(--ink2);margin:0 16px 12px}
.clubs-a-code{margin:0 16px;padding:20px;border-radius:22px;background:var(--elev);text-align:center}
.clubs-a-code .qr{width:220px;height:220px;margin:14px auto;border-radius:16px;overflow:hidden;background:#fff;padding:10px;transition:opacity .3s}
.clubs-a-code .qr.fade{opacity:.15}
.clubs-a-code .num{font:700 24px var(--mono);letter-spacing:4px}
.clubs-a-badge{display:flex;align-items:center;gap:12px;padding:12px 14px}
.clubs-a-badge+.clubs-a-badge{border-top:.5px solid var(--line)}
.clubs-a-badge .md{width:46px;height:46px;border-radius:50%;display:grid;place-items:center;background:linear-gradient(135deg,#FFD60A,#FF9F0A);color:#3a2500;flex:0 0 auto}
.clubs-a-badge .mn{flex:1;min-width:0}.clubs-a-badge .mn span{display:block;font-size:12px;color:var(--ink3)}
.clubs-a-aud{display:flex;flex-wrap:wrap;gap:8px;margin:0 16px 6px}
.clubs-a-aud button{height:36px;padding:0 14px;border-radius:16px;border:.5px solid rgba(255,255,255,.16);background:rgba(255,255,255,.06);color:var(--ink);font:500 13px var(--sys);cursor:pointer}
.clubs-a-aud button.on{background:#F8F8F8;color:#0A0A0A}
.clubs-a-aud button[disabled]{opacity:.35;cursor:not-allowed}
.clubs-a-deliv{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin:0 16px 10px}
.clubs-a-deliv div{padding:12px 6px;border-radius:12px;background:var(--elev);text-align:center;display:flex;flex-direction:column;gap:3px}
.clubs-a-deliv b{font:700 20px var(--cond)}.clubs-a-deliv span{font-size:12px;color:var(--ink3)}
.clubs-a-bar{height:6px;border-radius:3px;background:rgba(255,255,255,.1);overflow:hidden;margin:0 16px 12px}
.clubs-a-bar i{display:block;height:100%;background:var(--green);transition:width .5s var(--ease)}
.clubs-a-clubrow{display:flex;gap:12px;align-items:center;padding:12px 16px;cursor:pointer;animation:clubs-a-rise .45s var(--spring) both}
.clubs-a-clubrow img{width:64px;height:64px;border-radius:16px;object-fit:cover;background:#222}
.clubs-a-clubrow .mn{flex:1;min-width:0}.clubs-a-clubrow .mn span{display:block;color:var(--ink3);font-size:13px;margin-top:3px}
@media (prefers-reduced-motion:reduce){[class*="clubs-a-"]{animation:none!important;transition:none!important}}
`;
  const st = document.createElement('style'); st.id = 'clubs-a-css'; st.textContent = css; document.head.appendChild(st);

  // icons this lane needs that the framework does not ship
  Object.assign(P.icons, {
    'clubs-a-scan': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M4 8V5.5A1.5 1.5 0 0 1 5.5 4H8M16 4h2.5A1.5 1.5 0 0 1 20 5.5V8M20 16v2.5a1.5 1.5 0 0 1-1.5 1.5H16M8 20H5.5A1.5 1.5 0 0 1 4 18.5V16M4 12h16"/>',
    'clubs-a-yuan': '<circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="2"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="m8.5 7 3.5 5 3.5-5M8.5 12.5h7M8.5 15.5h7M12 12v6"/>',
    'clubs-a-image': '<rect x="3" y="4.5" width="18" height="15" rx="2.5" fill="none" stroke="currentColor" stroke-width="2"/><circle cx="8.5" cy="9.5" r="1.8" fill="currentColor"/><path fill="currentColor" d="m4 18 5-5 3.5 3.5L16 13l4 5z"/>',
    'clubs-a-repost': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M17 3l3 3-3 3M20 6H8a4 4 0 0 0-4 4v1M7 21l-3-3 3-3M4 18h12a4 4 0 0 0 4-4v-1"/>',
    'clubs-a-logout': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M15 4h3.5A1.5 1.5 0 0 1 20 5.5v13a1.5 1.5 0 0 1-1.5 1.5H15M10 8l-4 4 4 4M6 12h10"/>',
    'clubs-a-pin': '<path fill="currentColor" d="M15 3l6 6-2 1-3 3 .5 4.5L15 19l-4-4-6 6-1-1 6-6-4-4 1.5-1.5L12 9l3-3z"/>',
  });
})(window.Proto);

/* iOS 26 sheet header shared by the clubs / home-search / member / ticketing lanes (owner review 5):
   round glass ✕ on the left closes, centred title, round blue ✓ on the right appears only when the sheet has a
   primary action and confirms it. Lanes write P.ui.sheetHead(title) or a plain <h4>; plain h4 headers inside these
   lanes' sheets are upgraded when the sheet opens. No text 取消 / 完成 in sheet headers. */
(function (P) {
  'use strict';
  if (P.ui.sheetHead) return;
  const I = P.icon;
  const st = document.createElement('style'); st.id = 'ios26-sheet-head';
  st.textContent = `
body .sheet .ios-sh{display:grid;grid-template-columns:44px 1fr 44px;align-items:center;gap:8px;margin:0 12px 14px}
body .sheet .ios-sh h4{margin:0;text-align:center;font:600 17px var(--sysd);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
body .sheet .ios-sh .ios-x,body .sheet .ios-sh .ios-ok{width:44px;height:44px;border-radius:22px;border:.5px solid rgba(255,255,255,.16);display:grid;place-items:center;cursor:pointer;padding:0;transition:transform .25s var(--spring),opacity .2s}
body .sheet .ios-sh .ios-x{background:rgba(120,120,128,.28);color:var(--ink);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px)}
body .sheet .ios-sh .ios-ok{background:#0A84FF;color:#fff;border-color:transparent;box-shadow:0 4px 14px rgba(10,132,255,.35)}
body .sheet .ios-sh .ios-ok[hidden]{display:none}
body .sheet .ios-sh .ios-x:active,body .sheet .ios-sh .ios-ok:active{transform:scale(.88)}
body .sheet .ios-sh .ios-x svg,body .sheet .ios-sh .ios-ok svg{width:16px;height:16px}
/* review 5: long values wrap to a second line instead of being cut off (home-search / ticketing / member lanes) */
.home-search-srow .v,.ticketing-b-cp .shop .addr,.ticketing-b-ob .addr,.ticketing-b-tcell .tx b{white-space:normal!important;overflow:visible!important;text-overflow:clip!important;overflow-wrap:anywhere;line-height:1.35}
.member-in,.clubs-b-input,.ticketing-a-form input,.ticketing-b-form input,.home-search-form input{text-overflow:clip;min-width:0}
.member-ta,.clubs-b-ta,.ticketing-a-form textarea{field-sizing:content;min-height:96px}`;
  document.head.appendChild(st);
  const head = (title, okAttrs) => `<div class="ios-sh"><button class="ios-x" data-close aria-label="关闭">${I('xmark', 16)}</button><h4>${P.esc(title)}</h4>${okAttrs === false ? '<span></span>' : `<button class="ios-ok" data-ios-ok${okAttrs || ''} aria-label="完成" hidden>${I('check', 16)}</button>`}</div>`;
  P.ui.sheetHead = head;
  // upgrade plain <h4> headers and wire ✓ to the sheet's primary action
  const sheet = document.getElementById('sheet');
  const upgrade = () => {
    if (!sheet || !sheet.classList.contains('on')) return;
    const h = sheet.querySelector(':scope > h4, :scope > .grab + h4');
    if (h && !sheet.querySelector('.ios-sh')) { const w = document.createElement('div'); w.innerHTML = head(h.textContent); h.replaceWith(w.firstChild); }
    const ok = sheet.querySelector('.ios-sh .ios-ok');
    if (ok && !ok.dataset.iosWired) {
      ok.dataset.iosWired = '1';
      const primary = [...sheet.querySelectorAll('.btn.primary')].pop();
      if (primary || ok.dataset.push || ok.dataset.toast || ok.dataset.state) ok.hidden = false;
      if (primary && !ok.dataset.push && !ok.dataset.toast && !ok.dataset.state) ok.addEventListener('click', (e) => { e.preventDefault(); e.stopPropagation(); primary.click(); });
    }
  };
  if (sheet) new MutationObserver(upgrade).observe(sheet, { attributes: true, attributeFilter: ['class'], childList: true });
})(window.Proto);
