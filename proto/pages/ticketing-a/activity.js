/* ticketing-a: 活动详情 (/pages/activity/detail → cy-scene-play-activity-detail) and 官方活动详情
   (/pages/activity/official-detail). Section order, copy and CTA states follow the mini-program scene. */
(function (P) {
  'use strict';
  const A = P.ticketingA;
  const { ui, esc } = P;
  const I = P.icon;
  const on = A.on;

  /* --- local, per-visit UI state (selected ticket, expanded roster, new reviews) --- */
  const V = { sel: null, open: null, extraComments: [], cancelText: '' };

  function ticketMeta(t) {
    const inv = t.left > 0 ? `剩余 ${t.left} 张` : '已售罄';
    return `${t.date || '场次时间待定'} · ${inv}${t.passed ? ' · 该场次已过' : ''}`;
  }
  function ticketCard(t, i, state) {
    const off = t.left <= 0 || t.passed || state === 'sold-out';
    const ppl = t.people.map((n) => A.people[n]);
    return `<div class="ticketing-a-tk${V.sel === t.id && !off ? ' sel' : ''}${off ? ' off' : ''}${V.open === t.id ? ' open' : ''}" style="animation-delay:${i * 60}ms" data-ta="tk-pick" data-ta-id="${t.id}" role="radio" aria-checked="${V.sel === t.id}">
      <div class="hd"><span>${esc(t.name)}</span><b>${t.price ? A.money(t.price) : '免费'}</b></div>
      <div class="mt">${ticketMeta(state === 'sold-out' ? Object.assign({}, t, { left: 0 }) : t)}</div>
      <button class="more" data-ta="tk-more" data-ta-id="${t.id}" aria-expanded="${V.open === t.id}">${V.open === t.id ? '收起阵容' : '查看阵容与截止时间'}${I('down', 14)}</button>
      <div class="dt">${esc(t.desc || '')}<div>报名截止 ${esc(t.deadline)}</div>${ppl.length ? `<div class="ppl">${ppl.map((p, k) => `<div${on({ push: 'friend-profile', params: { id: p.id } })}>${A.initial(p.name, k + i)}<span>${esc(p.name)}</span></div>`).join('')}</div>` : '<div class="ticketing-a-mini" style="margin-top:8px">这个票种还没有人报名</div>'}</div>
    </div>`;
  }
  function cta(state, a) {
    const share = `<button class="btn secondary ticketing-a-share" data-sheet="share">${I('share', 18)}分享</button>`;
    let main;
    if (state === 'cancelled') main = '<div class="ta-offcol"><button class="btn primary" disabled>活动已取消</button><div class="ta-offwhy">主办方已取消本场，已报名的人会自动全额退款</div></div>';
    else if (state === 'owner') main = `<button class="btn danger" style="flex:1" data-ta="owner-cancel">取消活动并退款</button>`;
    else if (state === 'joined') main = `<button class="btn primary"${on({ push: 'ticket-detail', params: { id: 'k1' } })}>查看报名</button>`;
    else if (state === 'ended') main = `<button class="btn primary"${on({ push: 'participation-detail', params: { id: a.id } })}>查看足迹</button>`;
    else if (state === 'sold-out') main = `<button class="btn primary" aria-disabled="true" data-toast="暂无可报名票种，点票种可加入候补">暂无可报名票种</button>`;
    else main = `<button class="btn primary" data-ta="signup"${V.sel ? '' : ' aria-disabled="true"'}>立即报名</button>`;
    return `<div class="ticketing-a-bar">${share}${main}</div>`;
  }

  P.page({
    id: 'activity-detail', title: '活动详情', area: '票务 · 活动', route: '/pages/activity/detail/index',
    states: ['normal', 'joined', 'sold-out', 'ended', 'cancelled', 'owner', 'gate', 'loading', 'error', 'empty', 'missing-param', 'no-tickets', 'cancel-blocked', 'review-failed'],
    nav: (ctx) => ({
      title: '活动详情',
      right: ['loading', 'error', 'empty', 'missing-param', 'gate'].includes(ctx.state) ? [] : [
        { icon: 'heart', label: '收藏', on: { toast: '已收藏活动' } },
        { icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '分享活动', sheet: 'share' }, { t: '复制活动链接', toast: '链接已复制' }, { t: '查看主题路线', push: 'topic-detail', params: { id: A.act(ctx.params.id).topic } }, { t: '举报活动', destructive: true, push: 'report', params: { type: 'activity' } }] } } },
      ],
    }),
    sheets: {
      review: () => `<h4>评价场次</h4><div class="ticketing-a-sheet"><div class="sub">未参与本次活动的评价不计首评积分</div>
        <div class="ticketing-a-starpick" role="radiogroup" aria-label="选择评分">${[1, 2, 3, 4, 5].map((n) => `<button data-ta="star" data-ta-n="${n}" aria-label="${n} 星" class="${n <= A.store.rating ? 'on' : ''}">${I('star', 34)}</button>`).join('')}</div>
        <textarea placeholder="写下你的真实体验" maxlength="300" id="ta-review-text" aria-label="评价内容"></textarea>
        <div class="ticketing-a-ups" id="ta-ups">${upTiles()}</div>
        <button class="btn primary" data-ta="review-submit">发布评价</button></div>`,
    },
    render: ({ state, params }) => {
      const a = A.act(params.id);
      if (state === 'loading') return ui.skeleton('detail');
      if (state === 'error') return ui.error({ title: '活动详情无法打开', detail: '网络开小差了，请稍后重试', label: '重新读取' });
      if (state === 'empty') return ui.empty({ icon: 'calendar', title: '活动不存在', action: { label: '返回活动列表', on: { push: 'activity-list' } } });
      if (state === 'missing-param') return ui.empty({ icon: 'warn', title: '链接缺少活动信息', detail: '这条链接不完整，换个入口再试', action: { label: '返回', on: { back: '' } } });
      if (state === 'gate') return ui.empty({ icon: 'lock', title: '来自俱乐部的活动，加入后查看', detail: '这是外滩夜行俱乐部的成员活动', action: { label: '去加入俱乐部', on: { push: 'club-detail', params: { id: 'c1' } } } });
      if (V.sel === null || !a.tickets.some((t) => t.id === V.sel && t.left > 0 && !t.passed)) { const f = a.tickets.find((t) => t.left > 0 && !t.passed); V.sel = f ? f.id : ''; }
      const status = { joined: ['已报名', 'blue'], ended: ['已结束', 'gray'], cancelled: ['已取消', 'red'], 'sold-out': ['已满员', 'orange'], owner: ['报名中', ''] }[state] || [a.status, ''];
      const comments = V.extraComments.concat(a.comments);
      return `<div class="ticketing-a-hero"><img src="${a.img}" alt=""><div class="cp">${A.badge(status[0], status[1])}<b>${esc(a.name)}</b><span>${esc(a.date)}</span></div></div>
        ${state === 'cancelled' ? '<div class="ticketing-a-cancelled"><b>该活动已被主办方取消</b><div>原因：场地临时封闭</div><span>退款进度见对应订单详情</span></div>' : ''}
        <div class="ticketing-a-sec"><div class="ticketing-a-rows">
          <div class="ticketing-a-row">分类<b>${esc(a.category)}</b></div>
          <div class="ticketing-a-row"${on({ asheet: { title: a.address, items: [{ t: '在地图中打开', push: 'roam-map' }, { t: '用 Apple 地图导航', toast: '正在打开 Apple 地图' }, { t: '用高德地图导航', toast: '正在打开高德地图' }, { t: '复制地址', toast: '地址已复制' }] } })} aria-label="导航到集合点">集合点<b style="text-decoration:underline">${esc(a.address)}</b></div>
          <div class="ticketing-a-row"${on({ toast: `已报名 ${a.joined} 人` })}>已报名<b>${a.joined} 人</b></div>
          <div class="ticketing-a-row"${on({ push: 'topic-detail', params: { id: a.topic } })}>主题路线<b>查看路线${I('chev', 13).replace('<svg', '<svg class="chev"')}</b></div>
        </div></div>
        <div class="ticketing-a-sec"><h3>关于这场活动</h3><p class="ticketing-a-copy">${esc(a.desc)}</p></div>
        <div class="ticketing-a-sec"><h3>${a.shop ? '主办方' : '主理人'}</h3><div class="ticketing-a-host"${on(a.shop ? { push: 'merchant-intro' } : { push: 'friend-profile', params: { id: 'u1' } })}>${A.initial(a.host, 0)}<div><b style="display:block">${esc(a.host)}</b><span class="tiny faint">${a.shop ? '商家' : esc(a.hostRole)}</span></div><span style="margin-left:auto;opacity:.45">${I('chev', 14)}</span></div></div>
        <div class="ticketing-a-sec"><h3>${a.joined} 人已报名</h3><div class="ticketing-a-people">${A.people.map((p, i) => `<span style="animation-delay:${i * 40}ms"${on({ push: 'friend-profile', params: { id: p.id } })} aria-label="查看${esc(p.name)}主页">${A.initial(p.name, i)}</span>`).join('')}<span${on({ toast: `还有 ${a.joined - A.people.length} 位玩家` })} class="ticketing-a-av" style="background:var(--raised)">+${a.joined - A.people.length}</span></div></div>
        <div class="ticketing-a-sec"><h3>关联玩法模板</h3>${a.templates.map((t) => `<div class="ticketing-a-node"${on({ push: 'template-detail', params: { id: t.id } })}><img src="${t.img}" alt=""><div class="tx"><b>${esc(t.name)}</b><span>${esc(t.meta)}</span></div>${I('chev', 14)}</div>`).join('')}</div>
        <div class="ticketing-a-sec"><h3>票种</h3>${state === 'no-tickets' ? '<div class="ticketing-a-mini">暂无票种</div>' : `<div class="ticketing-a-tks" role="radiogroup">${a.tickets.map((t, i) => ticketCard(t, i, state)).join('')}</div>`}</div>
        <div class="ticketing-a-sec"><div class="between"><div class="ticketing-a-score"><b>${a.rating}</b><span class="tiny faint">${comments.length} 条评价</span></div><button class="btn secondary small" data-ta="review-open">写评价</button></div>
          ${comments.length ? comments.map((c) => `<div class="ticketing-a-cmt"><div class="h">${esc(c.name)}<span>${esc(c.time)}</span></div><div class="ticketing-a-stars">${I('star', 13).repeat(c.rating)}</div><p>${esc(c.text)}</p></div>`).join('') : '<div class="ticketing-a-mini" style="margin-top:10px">还没有评价</div>'}</div>
        ${state === 'review-failed' ? '<div class="banner err" style="margin:0 16px 12px"><b>评价没有发布</b><div class="small">网络异常，评分和文案已保留，请重试</div><button class="link" data-ta="review">重试</button></div>' : ''}
        ${state === 'cancel-blocked' ? '<div class="ticketing-a-form danger"><b>取消活动</b><div class="banner err" style="margin-top:8px"><b>暂不能取消这场活动</b><div>当前不能取消这场活动</div><button class="link" data-ta="owner-cancel">重新检查</button></div></div>' : ''}
        <div id="ta-owner-form"></div>
        <div style="height:18px"></div>
        ${cta(state, a)}`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'owner' && V.ownerOpen) renderOwnerForm(root);
    },
  });

  function upTiles() {
    const imgs = ['fe-night.jpg', 'city-camera.jpg', 'flavor-tour.jpg', 'shanghai-slice.jpg', 'heat-escape.jpg', 'treasure-hunter.jpg', 'midlife-day.jpg', 'home-bg.jpg', 'avatar.jpg'];
    let h = '';
    for (let i = 0; i < A.store.reviewImgs; i++) h += `<button style="background-image:url(assets/${imgs[i]})" data-ta="up-view" aria-label="查看评论大图"><span class="x" data-ta="up-del" data-ta-i="${i}" aria-label="删除这张评论图">${I('xmark', 10)}</span></button>`;
    if (A.store.reviewImgs < 9) h += `<button data-ta="up-add">${I('camera', 20)}<span>添加图片</span></button>`;
    return h;
  }
  function renderOwnerForm(root) {
    const box = root.querySelector('#ta-owner-form');
    if (!box) return;
    box.innerHTML = `<div class="ticketing-a-form danger"><div class="between"><b style="font:700 17px var(--sysd)">取消活动</b><button class="ticketing-a-link" style="color:var(--ink2)" data-ta="owner-close">关闭</button></div>
      <span class="small muted">未核销报名全额退款并下架，不可撤销</span>
      <textarea maxlength="100" placeholder="填写取消原因（会展示给已报名用户）" data-ta-input="owner-reason" aria-label="取消原因">${esc(V.cancelText)}</textarea>
      <button class="btn danger" data-ta="owner-submit"${V.cancelText.trim() ? '' : ' aria-disabled="true" style="opacity:.45"'}>确认取消并退款</button></div>`;
    box.scrollIntoView({ behavior: 'smooth', block: 'center' });
  }

  /* --- actions --- */
  Object.assign(A.actions, {
    'tk-pick': (el, e) => {
      if (e.target.closest('[data-push]')) return;
      const root = A.topScreen('activity-detail'); if (!root) return;
      const state = (location.hash.match(/state=([\w-]+)/) || [])[1] || 'normal';
      const a = A.act((P.ticketingA.lastActivity) || 'a1');
      const t = a.tickets.find((x) => x.id === el.dataset.taId);
      if (!t) return;
      if (t.passed) return P.toast('该场次已过');
      if (t.left <= 0 || state === 'sold-out') return P.openDialog({ title: '本票种已满', msg: '加入后按先到先得顺序候补；名额保留有时限。', ok: '去候补', then: { push: 'checkout', params: { aid: a.id, tid: t.id }, pstate: 'sold-out' } });
      if (['joined', 'ended', 'cancelled'].includes(state)) return P.toast(state === 'joined' ? '您已报名该活动' : state === 'ended' ? '活动已结束' : '活动已取消');
      V.sel = t.id;
      root.querySelectorAll('.ticketing-a-tk').forEach((n) => { n.classList.toggle('sel', n.dataset.taId === t.id); n.setAttribute('aria-checked', String(n.dataset.taId === t.id)); });
      root.querySelector('.ticketing-a-tks').classList.remove('attention');
      const b = root.querySelector('[data-ta="signup"]'); if (b) b.removeAttribute('aria-disabled');
    },
    'tk-more': (el, e) => {
      e.stopPropagation();
      const card = el.closest('.ticketing-a-tk');
      const open = !card.classList.contains('open');
      card.parentNode.querySelectorAll('.ticketing-a-tk').forEach((n) => { n.classList.remove('open'); n.querySelector('.more').firstChild.textContent = '查看阵容与截止时间'; });
      card.classList.toggle('open', open);
      el.firstChild.textContent = open ? '收起阵容' : '查看阵容与截止时间';
      el.setAttribute('aria-expanded', String(open));
      V.open = open ? card.dataset.taId : null;
    },
    signup: () => {
      const root = A.topScreen('activity-detail');
      const a = A.act(A.lastActivity || 'a1');
      if (!V.sel) {
        const l = root && root.querySelector('.ticketing-a-tks');
        if (l) { l.classList.remove('attention'); void l.offsetWidth; l.classList.add('attention'); l.scrollIntoView({ behavior: 'smooth', block: 'center' }); }
        return P.toast('请先选择票种');
      }
      A.resetStore({ aid: a.id, tid: V.sel });
      P.nav.push('checkout', { aid: a.id, tid: V.sel });
    },
    'review-open': () => { A.store.rating = 0; A.store.reviewImgs = 0; P.openSheet('review'); },
    star: (el) => {
      A.store.rating = +el.dataset.taN;
      el.parentNode.querySelectorAll('button').forEach((b) => b.classList.toggle('on', +b.dataset.taN <= A.store.rating));
    },
    'up-add': () => { A.store.reviewImgs = Math.min(9, A.store.reviewImgs + 1); document.getElementById('ta-ups').innerHTML = upTiles(); },
    'up-del': (el, e) => { e.stopPropagation(); A.store.reviewImgs = Math.max(0, A.store.reviewImgs - 1); document.getElementById('ta-ups').innerHTML = upTiles(); },
    'up-view': () => P.toast('查看大图'),
    'review-submit': (el) => {
      const text = (document.getElementById('ta-review-text') || {}).value || '';
      if (!A.store.rating) return P.toast('请先选择评分');
      if (!text.trim()) return P.toast('写几句真实体验吧');
      el.classList.add('busy'); el.textContent = '';
      setTimeout(() => {
        V.extraComments.unshift({ name: P.data.me.name, time: '刚刚', rating: A.store.rating, text: text.trim() });
        P.closeOverlays();
        A.flowState((location.hash.match(/state=([\w-]+)/) || [])[1] || 'normal');
        P.toast('评价已发布');
      }, 900);
    },
    'owner-cancel': () => { V.ownerOpen = true; const r = A.topScreen('activity-detail'); if (r) renderOwnerForm(r); },
    'owner-close': () => { V.ownerOpen = false; const b = document.getElementById('ta-owner-form'); if (b) b.innerHTML = ''; },
    'input:owner-reason': (el) => {
      V.cancelText = el.value;
      const b = el.parentNode.querySelector('[data-ta="owner-submit"]');
      if (el.value.trim()) { b.removeAttribute('aria-disabled'); b.style.opacity = ''; } else { b.setAttribute('aria-disabled', 'true'); b.style.opacity = '.45'; }
    },
    'owner-submit': (el) => {
      if (!V.cancelText.trim()) return P.toast('请填写取消原因');
      P.openDialog({ title: '确认取消这场活动？', msg: '未核销报名将全额退款并下架，不可撤销。', ok: '确认取消', danger: true, then: { 'ta-then': 'owner-go' } });
    },
    'owner-go': () => {
      const b = document.querySelector('[data-ta="owner-submit"]');
      if (b) { b.classList.add('busy'); b.textContent = ''; }
      setTimeout(() => {
        V.ownerOpen = false; V.cancelText = '';
        P.openDialog({ title: '活动已取消', msg: '已全额退款给所有已报名用户', cancel: false, ok: '知道了', then: { state: 'cancelled' } });
      }, 900);
    },
  });

  // remember which activity the visible detail page shows (params live on the stack entry)
  const origRender = P.pages['activity-detail'].render;
  P.pages['activity-detail'].render = (ctx) => { if (A.lastActivityKey !== (ctx.params.id || 'a1')) { V.sel = null; V.open = null; V.extraComments = []; V.ownerOpen = false; } A.lastActivityKey = ctx.params.id || 'a1'; A.lastActivity = ctx.params.id || 'a1'; return origRender(ctx); };

  /* ====================== 官方活动详情 ====================== */
  const missions = [
    { t: '到达外滩源集合点', topic: '外滩夜行档案', d: '到达后自动验证', done: true },
    { t: '点亮老码头街区', topic: '', d: '在漫游中点亮该街区', done: false, arrive: true },
    { t: '完成外滩夜行档案', topic: '外滩夜行档案', d: '完成全部 5 个节点', done: false },
    { t: '上传一张夜景照片', topic: '', d: '小程序暂不支持该任务', done: false, unsupported: true },
  ];
  /* 12-19 v4 align (owner's v4 prototypes 10-27): 报名 → 签到 → 开局 → 联系主办 on the player view of the official event.
     Words from the mini-program player view of cy event-attendance (pages/activity/components/event-attendance):
     集合与联系 · 联系主办 · 拨打 · 到场签到 (chip 18:30 开放 / 可签到 / 已签到 / 已截止) · 出示我的签到码 · 号码布 · 更换签到码.
     The code also refreshes itself every 30 s (owner v4: rotating attendance code). Check-in records attendance only. */
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const CK = { seed: 7, left: 30, timer: 0 };
  const CK_STATES = ['checkin-soon', 'checkin-open', 'checkin-code', 'checked-in', 'checkin-closed', 'contact-host'];
  function qrSvg(seed) {
    const n = 21; let x = seed * 9301 + 49297; const rnd = () => { x = (x * 9301 + 49297) % 233280; return x / 233280; };
    const fin = (r, c) => { const f = (a, b) => r >= a && r < a + 7 && c >= b && c < b + 7; return f(0, 0) || f(0, 14) || f(14, 0); };
    const finOn = (r, c) => { const rr = r % 14 === r ? r : r - 14, cc = c % 14 === c ? c : c - 14; const d = Math.max(Math.abs(rr - 3), Math.abs(cc - 3)); return d !== 2; };
    let cells = '';
    for (let r = 0; r < n; r++) for (let c = 0; c < n; c++) { const on = fin(r, c) ? finOn(r, c) : rnd() > 0.52; if (on) cells += `<rect x="${c}" y="${r}" width="1" height="1"/>`; }
    return `<svg viewBox="-1 -1 23 23" width="196" height="196" role="img" aria-label="${L('我的签到码', 'My check-in code')}" style="display:block;background:#fff;border-radius:14px;fill:#111">${cells}</svg>`;
  }
  function flowStrip(step) {
    const steps = [L('报名', 'Sign up'), L('签到', 'Check in'), L('开局', 'Start'), L('联系主办', 'Contact host')];
    return `<div class="ticketing-a-sec" style="margin-top:14px"><div role="list" aria-label="${L('活动流程', 'Event steps')}" style="display:flex;align-items:center;gap:6px;flex-wrap:wrap">${steps.map((t, i) => {
      const st = i < step ? 'done' : i === step ? 'cur' : '';
      return `<span role="listitem" style="display:inline-flex;align-items:center;gap:5px;font:600 13px var(--sys);color:${st ? 'var(--ink)' : 'var(--ink3)'}"><i style="width:20px;height:20px;border-radius:50%;display:grid;place-items:center;font:700 11px var(--sys);font-style:normal;background:${st === 'done' ? 'var(--green,#30D158)' : st === 'cur' ? '#fff' : 'var(--line)'};color:${st ? '#111' : 'var(--ink3)'}">${st === 'done' ? I('check', 12) : i + 1}</i>${t}</span>${i < 3 ? `<span aria-hidden="true" style="color:var(--ink3)">›</span>` : ''}`;
    }).join('')}</div></div>`;
  }
  function checkinBlock(state) {
    const done = state === 'checked-in';
    const closed = state === 'checkin-closed';
    const before = state === 'joined' || state === 'checkin-soon' || state === 'wait-start';
    const chip = done ? L('已签到', 'Checked in') : closed ? L('已截止', 'Closed') : before ? L('18:30 开放', 'Opens 18:30') : L('可签到', 'Open');
    const ok = done || (!closed && !before);
    const meet = `<div class="ticketing-a-mis" data-od-ck="nav" role="button" aria-label="${L('12月20日 19:00 · 老码头广场集合，导航', 'Dec 20 19:00 · meet at Old Dock Square, navigate')}"><span class="n">${I('pin', 14)}</span><div class="tx"><b>${L('12月20日 19:00 · 老码头广场集合', 'Dec 20 19:00 · meet at Old Dock Square')}</b></div><em>${L('导航', 'Navigate')}</em></div>`;
    const host = `<div class="ticketing-a-mis" data-od-ck="call" role="button" aria-label="${L('联系主办 · 城瘾官方，拨打', 'Contact host · Chengyin official, call')}"><span class="n">${I('phone', 14)}</span><div class="tx"><b>${L('联系主办 · 城瘾官方', 'Contact host · Chengyin official')}</b></div><em>${L('拨打', 'Call')}</em></div>`;
    const row = done
      ? `<div class="ticketing-a-mis" data-od-ck="done" role="button"><span class="n ok">${I('check', 14)}</span><div class="tx"><b>${L('已签到 · 12月20日 18:52', 'Checked in · Dec 20 18:52')}</b><span>${L('号码布 A-128', 'Bib A-128')}</span></div><em class="ok">${L('已记录', 'Recorded')}</em></div>`
      : closed ? `<div class="ticketing-a-mis" data-od-ck="closed" role="button"><span class="n">${I('clock', 14)}</span><div class="tx"><b>${L('签到已截止', 'Check-in has closed')}</b><span>${L('没签到不影响你继续玩和领奖', 'Missing check-in does not stop you playing or getting rewards')}</span></div><em class="no">${L('已截止', 'Closed')}</em></div>`
        : before ? `<div class="ticketing-a-mis" data-od-ck="soon" role="button"><span class="n">${I('qr', 14)}</span><div class="tx"><b>${L('出示我的签到码', 'Show my check-in code')}</b><span>${L('18:30 开放，到集合点给主办扫一下', 'Opens at 18:30 — let the host scan it at the meeting point')}</span></div><em class="no">${L('未开放', 'Not open')}</em></div>`
          : `<div class="ticketing-a-mis" data-od-ck="code" role="button" aria-label="${L('出示我的签到码', 'Show my check-in code')}"><span class="n">${I('qr', 14)}</span><div class="tx"><b>${L('出示我的签到码', 'Show my check-in code')}</b><span>${L('到集合点给主办扫一下', 'Let the host scan it at the meeting point')}</span></div><em>${L('出示', 'Show')}</em></div>`;
    return `<div class="ticketing-a-sec"><h3>${L('集合与联系', 'Meeting and contact')}</h3><div class="ticketing-a-rows">${meet}${host}</div>
        <div class="tiny faint" style="margin-top:8px">${L('拨号不代表已接听或救援已受理；不上传你的位置。', 'Dialling does not mean the call was answered or help is on the way. Your location is not uploaded.')}</div></div>
      <div class="ticketing-a-sec"><div class="between"><h3 style="margin:0">${L('到场签到', 'Check-in')}</h3><span class="chip${ok ? ' green' : ''}">${chip}</span></div>
        <div class="tiny faint" style="margin:6px 0 10px">${L('签到窗口：12月20日 18:30 至 19:30（北京时间）', 'Check-in window: Dec 20 18:30–19:30 (Beijing time)')}</div>
        <div class="ticketing-a-rows">${row}</div>
        <div class="tiny faint" style="margin-top:8px">${L('签到仅记录到场，不影响计时、成绩或奖励。', 'Check-in only records that you were there. It never changes timing, score or rewards.')}</div></div>`;
  }
  const ckSheets = {
    'od-code': () => ({ medium: true, html: `<h4>${L('我的签到码', 'My check-in code')}</h4><div class="pad" style="display:flex;flex-direction:column;align-items:center;gap:10px;padding-bottom:20px">
        <div data-od-qr>${qrSvg(CK.seed)}</div>
        <b style="font:700 22px var(--sysd)">${L('号码布 A-128', 'Bib A-128')}</b>
        <span class="tiny faint" data-od-left aria-live="polite">${L(`每 30 秒自动刷新 · ${CK.left} 秒`, `Refreshes every 30 s · ${CK.left} s`)}</span>
        <span class="small muted" style="text-align:center">${L('签到仅记录到场，不影响计时、成绩或奖励。截图无效，请出示本页。', 'Check-in only records attendance; timing, score and rewards never change. Screenshots do not work — show this screen.')}</span>
        <button class="link" data-od-ck="rotate">${L('更换签到码', 'Change check-in code')}</button>
        <button class="link tiny faint" data-od-ck="sim">${L('（原型）模拟主办已扫码', '(Prototype) simulate the host scanning')}</button></div>` }),
  };
  function ckRefresh(manual) {
    CK.seed += 1; CK.left = 30;
    const q = document.querySelector('.sheet [data-od-qr]'); if (q) q.innerHTML = qrSvg(CK.seed);
    if (manual) P.toast(L('已更换，旧码已失效', 'Changed — the old code no longer works'));
  }
  function ckTick() {
    const el = document.querySelector('.sheet [data-od-left]');
    if (!el) { clearInterval(CK.timer); CK.timer = 0; return; }
    CK.left -= 1; if (CK.left <= 0) ckRefresh(false);
    el.textContent = L(`每 30 秒自动刷新 · ${CK.left} 秒`, `Refreshes every 30 s · ${CK.left} s`);
  }
  function openCode() { CK.left = 30; P.openSheet('od-code'); clearInterval(CK.timer); CK.timer = setInterval(ckTick, 1000); }
  function callHost() {
    P.openDialog({ title: '', msg: L('拨打「城瘾官方」的电话？', 'Call 「Chengyin official」?'), ok: L('拨打', 'Call'), then: { toast: L('正在打开拨号；平台无法判断接听或救援是否受理', 'Opening the dialler; the platform cannot tell whether the call is answered or help accepted') } });
  }
  function ckClick(root, e) {
    const b = e.target.closest('[data-od-ck]'); if (!b) return;
    const k = b.dataset.odCk;
    if (k === 'nav') P.toast(L('打开地图导航到老码头广场', 'Opening Maps to Old Dock Square'));
    else if (k === 'call') callHost();
    else if (k === 'code') openCode();
    else if (k === 'soon') P.toast(L('签到 18:30 开放', 'Check-in opens at 18:30'));
    else if (k === 'closed') P.toast(L('签到已截止', 'Check-in has closed'));
    else if (k === 'done') P.toast(L('已签到 · 12月20日 18:52', 'Checked in · Dec 20 18:52'));
    else if (k === 'rotate') P.openDialog({ title: L('更换签到码？', 'Change the check-in code?'), msg: L('旧码会失效，签到记录保留。', 'The old code stops working; your check-in record stays.'), ok: L('更换', 'Change'), then: { 'ta-then': 'od-rotate' } });
    else if (k === 'sim') { clearInterval(CK.timer); P.closeOverlays(); P.toast(L('已签到', 'Checked in')); P.nav.setState('checked-in'); }
  }
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-od-ck]'); if (!b || !b.closest('.sheet')) return; ckClick(null, e);
  });
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, { 'checkin-soon': '签到未开放', 'checkin-open': '可签到', 'checkin-code': '我的签到码', 'checked-in': '已签到 · 开局', 'checkin-closed': '签到已截止', 'contact-host': '联系主办' });
  A.actions = A.actions || {};
  A.actions['od-rotate'] = () => ckRefresh(true);

  P.page({
    id: 'official-detail', title: '官方活动', area: '票务 · 活动', route: '/pages/activity/official-detail/index',
    states: ['normal', 'joined', 'ended', 'loading', 'error', 'refreshing', 'missing', 'unavailable', 'network', 'data', 'paused', 'settling', 'offline', 'invalid', 'soon', 'wait-start', 'unsupported', 'theme', 'explore', 'blocked', 'policy', 'recovery', 'organizer', 'collective', 'collective-plain', 'topic-miss'].concat(CK_STATES),
    refs: { ended: 'B30-official-detail-ended', normal: 'B30-official-detail-ended' },
    nav: (ctx) => ({ title: '', clear: true, right: ['loading', 'error', 'missing', 'unavailable', 'network', 'data'].includes(ctx.state) ? [] : [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] }),
    sheets: ckSheets,
    render: ({ state }) => {
      if (state === 'loading') return ui.skeleton('detail');
      if (state === 'error') return ui.error({ title: '活动详情加载失败', detail: '活动详情加载失败，连接恢复后可以重试。' });
      if (state === 'missing') return ui.empty({ icon: 'warn', title: '链接已失效', action: { label: '返回', on: { back: '' } } });
      if (state === 'unavailable') return ui.empty({ icon: 'tray', title: '活动内容不可用', action: { label: '返回活动列表', on: { back: '' } } });
      if (state === 'network') return ui.error({ title: '网络没连上', detail: '活动详情加载失败，连接恢复后可以重试。' });
      if (state === 'data') return ui.error({ title: '活动内容没加载成功', detail: '服务暂时不可用，请稍后重试。' });
      const joined = ['joined', 'wait-start', 'theme', 'explore', 'unsupported'].concat(CK_STATES).includes(state);
      const ckOn = ['joined', 'wait-start'].concat(CK_STATES).includes(state);
      const ckStep = state === 'checked-in' ? 2 : state === 'contact-host' ? 3 : 1;
      const ended = state === 'ended' || state === 'offline';
      const wait = (text, why) => `<div class="ta-offcol"><button class="btn primary" disabled>${text}</button>${why ? `<div class="ta-offwhy">${why}</div>` : ''}</div>`;
      const signup = state === 'policy'
        ? '<button class="btn primary" data-od="signup">立即报名</button>'
        : `<button class="btn primary" data-busy data-busy-then='{"state":"joined","toast":"报名成功"}'>立即报名</button>`;
      const ctaHtml = state === 'ended' ? wait('活动已结束', '本期活动已于 12月8日 结束，下一期开放后会通知你')
        : state === 'offline' ? wait('活动已下线')
          : state === 'settling' ? wait('活动待结算')
            : state === 'paused' ? wait('活动已暂停')
              : state === 'invalid' ? wait('参与资格已失效')
                : state === 'soon' ? wait('报名即将开放')
                  : state === 'wait-start' ? wait('已报名 · 待开始')
                    : state === 'unsupported' ? wait('任务暂不支持核验')
                      : state === 'theme' ? `<button class="btn primary"${on({ push: 'topic-detail', params: { id: 't1' } })}>完成绑定主题后自动同步</button>`
                        : state === 'explore' ? `<button class="btn primary"${on({ tab: 'roam' })}>去探索 · 完成任务</button>`
                          : state === 'checked-in' || state === 'checkin-closed' || state === 'contact-host' ? `<button class="btn primary" data-push="play-session">${L('开局', 'Start')}</button>`
                          : state === 'checkin-open' || state === 'checkin-code' ? `<button class="btn primary" data-od-ck="code">${L('出示我的签到码', 'Show my check-in code')}</button>`
                          : state === 'checkin-soon' ? wait(L('签到 18:30 开放', 'Check-in opens at 18:30'), L('开局不需要先签到；签到仅记录到场', 'You can start without checking in; check-in only records attendance'))
                          : joined ? `<button class="btn primary"${on({ tab: 'roam' })}>去漫游 · 验证到达</button>`
                            : signup;
      const recovery = state === 'recovery' ? `<div class="card" style="margin:12px 16px 0;padding:14px 16px"><b>报名活动</b><div class="small" style="margin-top:6px">原请求结果待确认；输入已保留，请查询或按原请求重试</div><button class="link" data-toast="请求号已复制">复制请求号</button><div class="tiny muted" style="margin-top:8px">终止只针对未执行的原请求；已经提交的业务不会撤销。</div><div class="gap8" style="margin-top:10px"><button class="btn secondary" data-toast="已查询原请求">查询原请求</button><button class="btn secondary" data-toast="已按原输入重试">按原输入重试</button><button class="btn secondary" data-toast="已终止尚未执行的请求">终止尚未执行的请求</button></div></div>` : '';
      const safety = state === 'policy' ? '<label class="legal-pin" style="display:flex;gap:10px;align-items:flex-start;text-align:left"><input type="checkbox" data-od-policy aria-label="我已阅读并同意《外滩夜行安全须知》"><span>我已阅读并同意《外滩夜行安全须知》</span></label>' : state === 'blocked' ? '<div class="legal-pin">按平台规则，你暂时不能报名这一场。</div>' : '';
      const collective = state === 'collective' || state === 'collective-plain' ? `<div class="ticketing-a-sec"><div class="between"><div><b style="font:700 28px var(--sysd)">37%</b><div class="tiny muted">全城已点亮</div></div><span class="tiny muted">128 / 400</span></div><div class="pg" style="height:6px;border-radius:99px;background:var(--line);overflow:hidden;margin:8px 0"><i style="display:block;height:100%;width:37%;background:#fff"></i></div><div class="tiny muted">${state === 'collective' ? '开启且集体达标、本人保持有效报名并完成全部任务后发放集体奖励' : '未配置集体奖励'}</div></div>` : '';
      const organizer = state === 'organizer' ? `<div class="ticketing-a-sec"><h3>主办控制台</h3><p class="ticketing-a-copy">你参与主办这场活动，可以在控制台里发布、暂停或恢复活动（只有本场有效主办能提交）。</p><button class="btn secondary" data-push="official-organizer" data-params='{"id":"oe1"}'>打开主办控制台</button></div>` : '';
      return `${state === 'refreshing' ? '<div class="banner" style="margin:8px 16px">正在更新活动详情…</div>' : ''}${recovery}<div style="margin-top:-106px;height:250px;position:relative;background:url(assets/fe-night.jpg) center/cover">
          <div style="position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.2),rgba(0,0,0,.75))"></div>
          <div style="position:absolute;left:16px;right:16px;bottom:12px;display:flex;justify-content:space-between;align-items:flex-end"><span class="chip">城市探索</span><span class="tiny"${on({ toast: '城瘾官方发起的活动' })} style="cursor:pointer"><b>城瘾官方</b> 发起</span></div></div>
        <div class="ticketing-a-stats" role="list">
          <div${on({ toast: '已有 1,284 人参与' })}>参与<b>1,284</b></div>
          ${joined ? '<div>我的进度<b>1 / 4</b><span>有效任务</span></div>' : ''}
          <div>活动周期<b>30 天</b></div><div>开放时间<b>12.01 – 12.31</b></div>
          <div>活动范围<b>上海</b><span>${ended ? '活动已结束' : '还剩 20 天'}</span></div><div>活动任务<b>4</b></div></div>
        <div class="ticketing-a-sec" style="margin-top:14px"><h3 style="font-size:20px">外滩夜行档案</h3><p class="ticketing-a-copy">一个月内，沿着黄浦江完成四项城市任务，点亮属于你的外滩。</p>
          <div class="ticketing-a-row" style="padding:12px 0"${on({ push: 'roam-map' })}>${I('pin', 16)} 上海 · 外滩<b>查看地图${I('chev', 13)}</b></div></div>
        ${ckOn ? flowStrip(ckStep) + checkinBlock(state) : ''}
        <div class="ticketing-a-sec"><h3>活动介绍</h3><div class="hscroll" style="padding:0">${['沿江线索', '老码头', '终点热饮'].map((t, i) => `<div class="card" style="width:200px;padding:0;overflow:hidden;cursor:pointer"${on({ toast: t })}><div style="height:100px;background:url(assets/${['fe-night.jpg', 'shanghai-slice.jpg', 'flavor-tour.jpg'][i]}) center/cover"></div><div style="padding:10px 12px"><b style="font-size:15px">${t}</b><div class="tiny faint">${P.lang() === 'en' ? `Part ${i + 1} · about 30 min` : `第 ${i + 1} 段 · 约 30 分钟`}</div></div></div>`).join('')}</div></div>
        <div class="ticketing-a-sec"><div class="between"><h3 style="margin:0">我的活动任务</h3><span class="tiny faint">${joined ? '1 / 4 已完成' : '报名后计入'}</span></div>
          ${joined ? '' : '<div class="tiny faint" style="margin:6px 0">报名后的到达才计入活动</div>'}
          <div class="ticketing-a-rows" style="margin-top:10px">${missions.map((m, i) => {
            const st = joined && m.done ? ['已验证', 'ok'] : m.unsupported ? ['暂不支持', 'no'] : m.arrive ? ['去验证', ''] : ['自动同步', 'no'];
            const act = !joined ? { toast: '报名后才能完成任务' } : m.done ? { toast: '已验证' } : m.unsupported ? { toast: '小程序暂不支持该任务' } : m.arrive ? { tab: 'roam' } : { push: 'topic-detail', params: { id: 't1' } };
            return `<div class="ticketing-a-mis"${on(act)}><span class="n${joined && m.done ? ' ok' : ''}">${joined && m.done ? I('check', 14) : i + 1}</span><div class="tx"><b>${m.t}</b>${m.topic ? `<span>绑定主题：${m.topic}</span><br>` : ''}<span>${m.d}</span></div><em class="${st[1]}">${st[0]}</em></div>`;
          }).join('')}</div>${state === 'topic-miss' ? '<div class="tiny muted" style="margin-top:8px">点任务仍可前往绑定主题</div>' : ''}</div>
        <div class="ticketing-a-sec"><h3>赛事榜单</h3><div class="ticketing-a-rows">${[['1', '北岛', '4 项 · 2 天'], ['2', '橘子', '4 项 · 3 天'], ['3', '小满', '3 项']].map(([r, n, v], i) => `<div class="ticketing-a-row"${on({ push: 'friend-profile', params: { id: 'u' + (i + 3) } })}><span style="display:flex;gap:12px;align-items:center"><b style="width:18px;color:${i ? 'var(--ink3)' : '#FFD60A'}">${r}</b>${A.initial(n, i + 3).replace('ticketing-a-av', 'ticketing-a-av sm')}${n}</span><b>${v}</b></div>`).join('')}</div></div>
        <div class="ticketing-a-sec"><h3>活动奖励</h3>${[['🥇 参与纪念徽章', '完成任意 1 项任务'], ['✨ 80 成长值', '完成全部任务']].map(([t, d]) => `<div class="ticketing-a-rw"${on({ dialog: { title: t, msg: d + '后自动发放到你的账户', cancel: false, ok: '知道了' } })}><span>${t}</span>${I('gift', 18)}</div>`).join('')}</div>
        ${collective}${organizer}
        <div class="dock-legal">${safety}<div class="ticketing-a-bar" style="position:static;background:none;padding:0;margin:0"><button class="glass-btn" data-sheet="share" aria-label="分享">${I('share', 20)}</button>${ctaHtml}</div></div>`;
    },
    bind: (root, ctx) => {
      root.addEventListener('click', (e) => ckClick(root, e));
      if (ctx && ctx.state === 'checkin-code') setTimeout(() => { if (root.isConnected) openCode(); }, 150);
      if (ctx && ctx.state === 'contact-host') setTimeout(() => { if (root.isConnected) callHost(); }, 150);
      const btn = root.querySelector('[data-od="signup"]'); if (!btn) return;
      btn.addEventListener('click', () => {
        const box = root.querySelector('[data-od-policy]');
        if (box && !box.checked) { P.toast('请先勾选安全须知'); return; }
        btn.classList.add('busy'); btn.textContent = '';
        setTimeout(() => { if (root.isConnected) { P.toast('报名成功'); P.nav.setState('joined'); } }, 700);
      });
    },
  });
})(window.Proto);
