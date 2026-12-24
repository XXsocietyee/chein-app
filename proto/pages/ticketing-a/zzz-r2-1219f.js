/* R2 owner-1219f · ticketing-a page rebuilds (agent ticketing-a; handoff/r2-1219f/ticketing-a.md).
   Every page of this folder re-rendered from the R2 kit (P.r2, pages/ticketing-a/00-r2-1219f.js) and the §7 kit (P.c7):
   activity-detail, official-detail (H · stamp hero, serif title, seals for steps, check-in code = bencho Ticket),
   checkout (S · system list, Apple Pay capsule in the pay sheet), checkout-success (H · the seal stamps onto the ticket),
   participant-pick, market*, pass-reveal (retired passes, restyled), official-inbox / -mine / -organizer,
   participation-list / -detail. States, sheets and the original actions keep working: where an original action
   wrote its own markup (refreshCo, refreshPick, pp-tick, pay result, pk-save…) it is replaced here. */
(function (P) {
  'use strict';
  const R = P.r2; const A = P.ticketingA;
  if (!R || !A || !P.pages) return;
  const T = R.T; const C = R.C; const esc = P.esc; const ui = P.ui; const at = P.ui.attrs;
  const I = (n, s) => P.icon(n, s);
  const en = () => !!(P.lang && P.lang() === 'en');

  /* ---------- data words in English (the mini-program data is Chinese) ---------- */
  const D = {
    '外滩夜行': 'Bund Night Walk', '城市相机漫步': 'City Camera Walk', '寻宝猎人': 'Treasure Hunter', '城市探索': 'City exploring', '拍照玩法': 'Photo play',
    '城市定向': 'City orienteering', '自由探索': 'Free explore', '外滩源 · 圆明园路 169 号': 'Rockbund · 169 Yuanmingyuan Rd', '外滩源': 'Rockbund', '武康路 · 武康大楼': 'Wukang Rd · Wukang Mansion',
    '武康大楼': 'Wukang Mansion', '豫园 · 九曲桥': 'Yuyuan · Zigzag Bridge', '九曲桥': 'Zigzag Bridge', '苏州河摄影社': 'Suzhou Creek Photo Club', '寻味城市小队': 'City Flavor Crew',
    '外滩夜行档案': 'Bund Night Files', '城市相机': 'City Camera', '5 个节点 · 约 2 小时': '5 stops · about 2 h', '拍照玩法 · 2 小时': 'Photo play · 2 h', '反预制人生实验': 'Unscripted Life Lab',
    '6 个节点 · 3 小时': '6 stops · 3 h', '标准票': 'Standard', '双人票': 'Duo', '学生票': 'Student', '早鸟票': 'Early bird', '免费体验票': 'Free trial',
    '林野': 'Lin Ye', '阿柚': 'Ayou', '小满': 'Xiaoman', '北岛': 'Beidao', '橘子': 'Juzi', '木木': 'Mumu', '老周': 'Lao Zhou', 'Kiki': 'Kiki',
    '城市包': 'City pack', '时限通票': 'Timed pass', '团体票': 'Group ticket', '上海': 'Shanghai', '全国': 'Nationwide', '河畔咖啡': 'Riverside Café',
    '外滩夜行 7 日通票': 'Bund Night 7-day pass', '寻宝猎人 · 4 人团': 'Treasure Hunter · group of 4', '首次游玩起 7 天内有效': '7 days from first play',
    '购买后 30 天内有效': '30 days from purchase', '4 人': '4 people', '苏州河胶片计划': 'Suzhou Creek Film Project', '街头寻味猎人': 'Street Food Hunter',
    '高温末日逃生': 'Heatwave Escape', '中年的一天': 'A Midlife Day', '外滩夜行计划': 'Bund Night Plan', '圣诞颂歌': 'Christmas Carol',
    '南京路上的四座高峰': 'Four Peaks of Nanjing Road', '海上方舟': 'Ark on the Sea', '已完成': 'Completed',
    'JAKC 静安嘉里中心店北二门（静安区南京西路1515号）': 'JAKC North Gate 2 (1515 W Nanjing Rd)', '上海市黄浦区南京东路—南京西路': 'Nanjing Rd E–W, Huangpu', '上海市虹口区提篮桥': 'Tilanqiao, Hongkou',
    '城市相机 · 秋日限定': 'City Camera · Autumn', '协办方': 'Co-organizer', '商家履约': 'Merchant', '主办方': 'Organizer', '待你确认': 'Awaiting you', '已接受': 'Accepted',
    '履约中': 'Active', '本场整体职责': 'Whole event', '指定节点职责': 'Assigned stops', '未限定服务时段': 'Any time', '报名中': 'Open', '草稿': 'Draft',
    '沿外滩负责夜间接待与集合点签到。': 'Night reception and check-in at the meeting point.', '在指定节点提供到店履约。': 'In-store service at assigned stops.',
    '夜行集合提醒': 'Night walk meet-up reminder', '胶片计划开场': 'Film project kickoff', '立即发送': 'Sent now', '定时发送': 'Scheduled', '已报名玩家': 'signed-up players',
    '关注用户': 'followers', '已发送': 'Sent', '待发送': 'Scheduled',
  };
  const L = (s) => (en() && D[s] ? D[s] : s);
  // 12月12日 周六 19:30 → Sat, Dec 12, 19:30 in English (same rule as 0-dt.js)
  const fd = (s) => (!en() || !P.fmtDate ? s : String(s).replace(/(\d{1,2})月(\d{1,2})日(\s*周[一二三四五六日])?(\s*\d{1,2}:\d{2})?/g, (m, mo, d, w, t) => {
    const iso = '2026-' + String(mo).padStart(2, '0') + '-' + String(d).padStart(2, '0') + (t ? ' ' + t.trim() : '');
    try { return P.fmtDate(iso, { style: t ? 'mdt' : w ? 'mdw' : 'md' }); } catch (_) { return m; }
  }));

  /* ---------- small shared parts (built on P.r2) ---------- */
  function rebuild(id, fn) {
    const d = P.pages[id]; if (!d) return null;
    const r0 = d.render;
    d.render = function (ctx) { return fn.call(this, ctx, (c) => r0.call(this, c || ctx), d); };
    return d;
  }
  const lt = (t) => `<div class="lt">${esc(t)}</div>`;
  const para = (t) => `<p class="r2ta-p">${esc(t)}</p>`;
  const foot = (t) => `<p class="r2ta-foot">${t}</p>`;
  const status = (o) => R.list([o], { cls: 'r2ta-status' });
  const live = (t) => `<div class="r2ta-live" role="status">${R.dot(C.live, t, { live: true })}</div>`;
  const back = (label) => `<button class="glass-btn plain" data-state="normal" aria-label="${esc(label || T('返回', 'Back'))}">${I('back', 21)}</button>`;
  const avatar = (name, i) => A.initial(L(name), i).replace('ticketing-a-av', 'ticketing-a-av r2-lead r2ta-av');
  const avRow = (name, i, o) => {
    const tag = o.on ? 'button type="button"' : 'div';
    return `<${tag} class="r2-row${o.on ? ' tap' : ''}"${o.on ? at(o.on) : ''}>${avatar(name, i)}<span class="r2-rt"><b>${esc(L(name))}${o.after || ''}</b>${o.sub ? `<span${o.subCls ? ` class="${o.subCls}"` : ''}>${o.sub}</span>` : ''}</span>${o.value != null ? `<span class="r2-val">${o.value}</span>` : ''}${o.on && o.chev !== false ? `<span class="r2-chev">${I('chev', 14)}</span>` : ''}</${o.on ? 'button' : 'div'}>`;
  };
  const pickRow = (o) => `<${o.div ? 'div' : 'button type="button"'} class="r2-row tap r2ta-pick${o.sel ? ' sel' : ''}${o.off ? ' off' : ''}"${o.attrs || ''} role="${o.role || 'radio'}" aria-checked="${!!o.sel}"><span class="r2ta-radio" aria-hidden="true">${I('check', 13)}</span>${o.lead || ''}<span class="r2-rt"><b>${o.title}</b>${o.sub ? `<span>${o.sub}</span>` : ''}</span>${o.value != null ? `<span class="r2-val">${o.value}</span>` : ''}${o.trail || ''}</${o.div ? 'div' : 'button'}>`;
  const rowBtn = (label, attrs, o) => `<button type="button" class="r2ta-rowbtn${o && o.cls ? ' ' + o.cls : ''}"${attrs}${o && o.disabled ? ' disabled aria-disabled="true"' : ''}>${o && o.icon ? I(o.icon, 18) : ''}<span>${esc(label)}</span></button>`;
  const sealSteps = (done, items, o) => `<div class="r2ta-steps" style="--n:${items.length}" role="list">${items.map((it, i) => `<div role="listitem" class="${i < done ? 'on' : i === done ? 'cur' : ''}">${R.seal(it[0], { z: (o && o.z) || 44, off: i >= done, rot: [-5, 3, -2, 6, -4, 2][i % 6], cls: i === done - 1 ? 'stamp-in' : '' })}<span>${esc(it[1])}</span></div>`).join('')}</div>`;
  const money = (n) => (n > 0 ? A.money(n) : T('免费', 'Free'));
  const spin = '<span class="r2ta-spin" aria-hidden="true"></span>';
  const mask = (ph) => String(ph).replace(/^(\d{3})\d{4}(\d{4})$/, '$1 **** $2');
  const AV = ['avatar.jpg', 'member/memoji-1.webp', 'member/memoji-2.webp', 'member/memoji-3.webp', 'member/avatar-default.webp'].map((x) => 'assets/' + x);
  const stars = (n) => `<span class="r2ta-stars" aria-label="${n}/5">${I('star', 12).repeat(n)}${I('star-o', 12).repeat(5 - n)}</span>`;

  /* ============================== activity-detail (H) ============================== */
  const ACT_SEAL = { a1: '夜', a2: '影', a3: '宝' };
  const ACT_EN = {
    a1: 'Start at Rockbund and follow the old docks south. At night the Bund has another set of clues: door plates, neon signs, reflections on the river.\nFive stops; hot drinks at the finish.',
    a2: 'Bring a phone or a film camera and remember Wukang Road in 24 frames.', a3: 'Find six lost treasures around Yuyuan Garden.',
  };
  const CMT_EN = { 小满: 'The third clue is at the old dock — took a while to find. The hot cocoa at the end was a treat.', 北岛: 'Good pace, great night views. The meeting point is a little hard to find.', 橘子: 'Really well-made puzzles.' };
  const AD = { sel: null, key: '', extra: [] };
  const adValid = (a, s) => a.tickets.filter((t) => t.left > 0 && !t.passed && s !== 'sold-out');
  const ad = rebuild('activity-detail', function (ctx) {
    const s = ctx.state; const id = (ctx.params && ctx.params.id) || 'a1'; const a = A.act(id);
    if (AD.key !== id) { AD.key = id; AD.sel = null; }
    A.lastActivity = id; A.lastActivityKey = id;
    if (s === 'loading') return R.skeleton('detail');
    if (s === 'error') return R.error({ title: T('活动没能打开', 'Couldn’t open this event') });
    if (s === 'empty') return R.empty({ icon: 'calendar', title: T('活动不存在', 'Event not found'), sub: T('可能已被主办方删除', 'The host may have removed it'), action: [T('看看其他活动', 'Browse events'), { push: 'activity-list' }] });
    if (s === 'missing-param') return R.empty({ icon: 'link', title: T('链接不完整', 'Incomplete link'), sub: T('换个入口再试', 'Try opening it another way'), action: [T('看看其他活动', 'Browse events'), { push: 'activity-list' }] });
    if (s === 'gate') return R.empty({ icon: 'lock', title: T('俱乐部成员活动', 'Members-only event'), sub: T('加入外滩夜行俱乐部后查看', 'Join Bund Night Club to see it'), action: [T('查看俱乐部', 'View club'), { push: 'club-detail', params: { id: 'c1' } }] });
    const valid = adValid(a, s);
    if (!valid.some((t) => t.id === AD.sel)) AD.sel = valid[0] ? valid[0].id : '';
    const st = { joined: [T('已报名', 'Signed up'), C.accent], ended: [T('已结束', 'Ended'), C.idle], cancelled: [T('已取消', 'Cancelled'), C.bad], 'sold-out': [T('已满员', 'Full'), C.warn] }[s] || [T('报名中', 'Open'), C.live];
    const from = Math.min.apply(null, a.tickets.filter((t) => !t.passed).map((t) => t.price));
    const parts = [];
    parts.push(R.hero({ img: a.img, kicker: `${R.dot(st[1], st[0], { live: st[1] === C.live })}<span class="r2ta-kdot">·</span>${esc(L(a.category))}`, title: L(a.name), sub: esc(fd(a.date)), seal: ACT_SEAL[a.id] || '印' }));
    if (s === 'cancelled') parts.push(`<div class="r2ta-gap"></div>${status({ icon: 'warn', tint: C.bad, title: T('主办方已取消', 'Cancelled by the host'), sub: T('原因：场地临时封闭', 'Reason: venue closed'), value: T('退款进度', 'Refund'), on: { push: 'order-detail', params: { id: 'o1' } } })}`);
    if (s === 'cancel-blocked') parts.push(`<div class="r2ta-gap"></div>${status({ icon: 'warn', tint: C.warn, title: T('暂不能取消这场活动', 'Can’t cancel this event yet'), sub: T('稍后重新检查', 'Check again later'), value: T('重新检查', 'Check'), on: { sheet: 'r2-owner' } })}`);
    parts.push(`<div class="r2ta-gap"></div>${R.stats([{ v: String(a.joined), l: T('已报名', 'Going') }, { v: a.rating, l: T('评分', 'Rating') }, { v: from > 0 ? '¥' + from : T('免费', 'Free'), l: T('起价', 'From'), raw: !(from > 0) }], { cols: 3 })}`);
    if (s === 'joined' || s === 'ended') parts.push(R.sec(T('我的行程', 'My trip')) + sealSteps(s === 'ended' ? 4 : 1, [['报', T('报名', 'Signed up')], ['验', T('核验', 'Check-in')], [ACT_SEAL[a.id] || '行', T('出发', 'Go')], ['终', T('终点', 'Finish')]]));
    const t0 = a.tickets.find((t) => t.id === AD.sel) || a.tickets[0];
    parts.push(R.sec(T('时间与地点', 'When and where')) + R.list([
      { icon: 'calendar', title: esc(fd(a.date)), sub: `${T('报名截止', 'Sign-up closes')} ${esc(fd(t0.deadline))}` },
      { icon: 'pin', title: esc(L(a.address)), sub: T('集合点', 'Meeting point'), on: { asheet: { title: L(a.address), items: [{ t: T('在地图中打开', 'Open in map'), push: 'roam-map' }, { t: T('用 Apple 地图导航', 'Directions in Apple Maps'), toast: T('正在打开 Apple 地图', 'Opening Apple Maps') }, { t: T('复制地址', 'Copy address'), toast: T('地址已复制', 'Address copied') }] } } },
      { icon: 'route', title: T('主题路线', 'Topic route'), sub: esc(L(a.templates[0].name)), on: { push: 'topic-detail', params: { id: a.topic } } },
    ]));
    parts.push(R.sec(T('关于', 'About')) + para(en() ? ACT_EN[a.id] || a.desc : a.desc));
    parts.push(R.sec(a.shop ? T('主办方', 'Host') : T('主理人', 'Organizer')) + R.list([avRow(a.host, 0, { sub: a.shop ? T('商家', 'Merchant') : T('发起人 · 主理人', 'Founder · organizer'), on: a.shop ? { push: 'merchant-intro' } : { push: 'friend-profile', params: { id: 'u1' } } })]));
    parts.push(R.sec(`${a.joined} ${T('人已报名', 'going')}`) + R.list([`<button type="button" class="r2-row tap" data-sheet="r2-people" aria-label="${esc(T('查看已报名的人', 'See who’s going'))}">${P.c7.avatars(AV, { max: 5, total: a.joined, size: 38, rim: 'var(--r2-card)' })}<span class="r2-rt"></span><span class="r2-val">${T('全部', 'All')}</span><span class="r2-chev">${I('chev', 14)}</span></button>`]));
    parts.push(R.sec(T('玩法', 'Play')) + R.list(a.templates.map((t) => ({ img: t.img, title: esc(L(t.name)), sub: esc(L(t.meta)), on: { push: 'template-detail', params: { id: t.id } } }))));
    const canPick = !['joined', 'ended', 'cancelled', 'sold-out'].includes(s);
    const tk = (t) => {
      const off = t.left <= 0 || t.passed || s === 'sold-out';
      const sub = t.passed ? T('该场次已过', 'Session passed') : off ? R.dot(C.warn, T('已售罄 · 可候补', 'Sold out · waitlist')) : `${esc(fd(t.date))} · ${T(`剩 ${t.left} 张`, `${t.left} left`)}`;
      return pickRow({ sel: canPick && !off && t.id === AD.sel, off, title: esc(L(t.name)), sub, value: `<b>${money(t.price)}</b>`, attrs: ` data-ta="r2-tk" data-ta-id="${t.id}"` });
    };
    parts.push(R.sec(T('票种', 'Tickets')) + (s === 'no-tickets' ? status({ icon: 'ticket', title: T('暂无票种', 'No tickets yet'), sub: T('主办方还没开放报名', 'Sign-up isn’t open yet') }) : R.list(a.tickets.map(tk), { cls: 'r2ta-tks' })));
    const cm = AD.extra.concat(a.comments);
    const cmRows = cm.map((c, i) => avRow(c.name, i + 2, { after: ` ${stars(c.rating)}<span class="r2ta-time r2ta-ctime">${esc(fd(c.time === '刚刚' ? T('刚刚', 'Just now') : c.time))}</span>`, sub: esc(en() && CMT_EN[c.name] ? CMT_EN[c.name] : c.text), subCls: 'r2ta-cmt', on: { push: 'friend-profile', params: { id: 'u3' } }, chev: false }));
    parts.push(R.sec(T('评价', 'Reviews'), `<button type="button" data-ta="review-open">${T('写评价', 'Write a review')}</button>`)
      + `<div class="r2ta-score"><b>${a.rating}</b><span>${stars(Math.round(+a.rating))}<em>${T(`${cm.length} 条评价`, `${cm.length} reviews`)}</em></span></div>`
      + (s === 'review-failed' ? status({ icon: 'warn', tint: C.bad, title: T('评价没有发布', 'Review not posted'), sub: T('评分和文字已保留', 'Your rating and text are kept'), value: T('重试', 'Retry'), on: { ta: 'review-open' } }) + '<div class="r2ta-gap s"></div>' : '')
      + (cmRows.length ? R.list(cmRows) : status({ icon: 'star', title: T('还没有评价', 'No reviews yet'), sub: T('参加后来写第一条', 'Be the first after you go') })));
    let cta = '';
    if (s === 'owner' || s === 'cancel-blocked') cta = R.btn(T('取消活动并退款', 'Cancel event and refund'), { sheet: 'r2-owner' }, { kind: 'danger' });
    else if (s === 'joined') cta = R.btn(T('查看报名', 'View my ticket'), { push: 'ticket-detail', params: { id: 'k1' } });
    else if (s === 'ended') cta = R.btn(T('查看足迹', 'View my trip'), { push: 'participation-detail', params: { id: 'c96' } });
    else if (s === 'sold-out') cta = R.btn(T('加入候补', 'Join waitlist'), { push: 'checkout', params: { aid: a.id, tid: 'stu' }, pstate: 'sold-out' });
    else if (s === 'no-tickets') cta = R.btn(T('暂无票种', 'No tickets'), null, { disabled: true });
    else if (s !== 'cancelled') { const t = a.tickets.find((x) => x.id === AD.sel); cta = `<button class="r2-btn primary" data-ta="r2-signup" data-r2ta-cta>${esc(t ? `${t.price > 0 ? T('报名', 'Sign up') : T('免费报名', 'Sign up free')}${t.price > 0 ? ' · ' + A.money(t.price) : ''}` : T('选择票种', 'Pick a ticket'))}</button>`; }
    return parts.join('') + (cta ? R.cta(cta) : '<div class="r2ta-end"></div>');
  });
  if (ad) {
    ad.nav = (ctx) => {
      if (['loading', 'error', 'empty', 'missing-param', 'gate'].includes(ctx.state)) return { title: T('活动', 'Event') };
      const a = A.act((ctx.params && ctx.params.id) || 'a1');
      return { title: '', clear: true, right: [
        { icon: 'heart', label: T('收藏', 'Save'), on: { toast: T('已收藏活动', 'Saved') } },
        { icon: 'ellipsis', label: T('更多', 'More'), on: { asheet: { items: [{ t: T('分享活动', 'Share event'), sheet: 'share' }, { t: T('复制活动链接', 'Copy link'), toast: T('链接已复制', 'Link copied') }, { t: T('查看主题路线', 'View topic route'), push: 'topic-detail', params: { id: a.topic } }, { t: T('举报活动', 'Report event'), destructive: true, push: 'report', params: { type: 'activity' } }] } } },
      ] };
    };
    ad.bind = null;
    ad.sheets = Object.assign({}, ad.sheets, {
      'r2-people': () => `<h4>${T('已报名', 'Going')}</h4><div class="r2ta-sheet">${R.list(A.people.map((p, i) => avRow(p.name, i, { on: { push: 'friend-profile', params: { id: p.id } } })))}</div>`,
      review: () => `<h4>${T('评价这场活动', 'Review this event')}</h4><div class="r2ta-sheet">
        <div class="ticketing-a-starpick r2ta-starpick" role="radiogroup" aria-label="${T('选择评分', 'Rating')}">${[1, 2, 3, 4, 5].map((n) => `<button data-ta="star" data-ta-n="${n}" aria-label="${n}" class="${n <= A.store.rating ? 'on' : ''}">${I('star', 34)}</button>`).join('')}</div>
        <div class="r2-list r2ta-box"><textarea class="r2ta-ta" placeholder="${T('写下你的真实体验', 'How was it?')}" maxlength="300" id="ta-review-text" aria-label="${T('评价内容', 'Review')}"></textarea></div>
        <div class="ticketing-a-ups r2ta-ups" id="ta-ups"><button data-ta="up-add">${I('camera', 20)}<span>${T('照片', 'Photo')}</span></button></div>
        ${R.btn(T('发布', 'Post'), { ta: 'review-submit' })}</div>`,
      'r2-owner': () => `<h4>${T('取消活动', 'Cancel event')}</h4><div class="r2ta-sheet"><div class="r2ta-ownbox"><div class="r2-list r2ta-box"><textarea class="r2ta-ta" maxlength="100" placeholder="${T('取消原因（会展示给已报名的人）', 'Reason (shown to people going)')}" data-ta-input="owner-reason" aria-label="${T('取消原因', 'Reason')}"></textarea></div>
        ${R.note(T('未核销的报名全额退款并下架，不可撤销。', 'Every unused sign-up is fully refunded and the event is taken down. This can’t be undone.'), T('取消规则', 'Cancellation rules'))}
        <button class="r2-btn danger" data-ta="owner-submit" aria-disabled="true" style="opacity:.45">${T('确认取消并退款', 'Cancel and refund')}</button></div></div>`,
    });
  }
  Object.assign(A.actions, {
    'r2-tk': (el) => {
      const s = A.state(); const a = A.act(A.lastActivity || 'a1');
      const t = a.tickets.find((x) => x.id === el.dataset.taId); if (!t) return;
      if (t.passed) return P.toast(T('该场次已过', 'This session has passed'));
      if (t.left <= 0 || s === 'sold-out') return P.openDialog({ title: T('本票种已满', 'Sold out'), msg: T('加入候补，有名额时按顺序保留。', 'Join the waitlist; spots are held in order.'), ok: T('加入候补', 'Join waitlist'), then: { push: 'checkout', params: { aid: a.id, tid: t.id }, pstate: 'sold-out' } });
      if (['joined', 'ended', 'cancelled'].includes(s)) return P.toast(s === 'joined' ? T('你已报名该活动', 'You’re already signed up') : s === 'ended' ? T('活动已结束', 'This event has ended') : T('活动已取消', 'This event was cancelled'));
      AD.sel = t.id;
      const root = A.topScreen('activity-detail'); if (!root) return;
      root.querySelectorAll('.r2ta-tks .r2ta-pick').forEach((n) => { const on = n.dataset.taId === t.id; n.classList.toggle('sel', on); n.setAttribute('aria-checked', String(on)); });
      const b = root.querySelector('[data-r2ta-cta]'); if (b) b.textContent = t.price > 0 ? `${T('报名', 'Sign up')} · ${A.money(t.price)}` : T('免费报名', 'Sign up free');
    },
    'r2-signup': () => {
      const a = A.act(A.lastActivity || 'a1');
      if (!AD.sel) return P.toast(T('请先选择票种', 'Pick a ticket first'));
      A.resetStore({ aid: a.id, tid: AD.sel });
      P.nav.push('checkout', { aid: a.id, tid: AD.sel });
    },
  });

  /* ============================== official-detail (H) ============================== */
  const CKS = ['checkin-soon', 'checkin-open', 'checkin-code', 'checked-in', 'checkin-closed', 'contact-host'];
  const OD_TASKS = [
    { t: ['到达外滩源集合点', 'Reach the Rockbund meeting point'], topic: true, d: ['到达后自动验证', 'Verified on arrival'], done: true },
    { t: ['点亮老码头街区', 'Light up the Old Dock block'], d: ['在漫游中点亮该街区', 'Light it up while roaming'], arrive: true },
    { t: ['完成外滩夜行档案', 'Finish Bund Night Files'], topic: true, d: ['完成全部 5 个节点', 'Finish all 5 stops'] },
    { t: ['上传一张夜景照片', 'Post a night photo'], d: ['暂不支持', 'Not supported yet'], unsupported: true },
  ];
  const tr = (p) => T(p[0], p[1]);
  const od = rebuild('official-detail', function (ctx) {
    const s = ctx.state;
    if (s === 'loading') return R.skeleton('detail');
    if (s === 'error') return R.error({ title: T('活动详情加载失败', 'Couldn’t load this event') });
    if (s === 'missing') return R.empty({ icon: 'link', title: T('链接已失效', 'This link has expired'), action: [T('看看其他活动', 'Browse events'), { push: 'activity-list' }] });
    if (s === 'unavailable') return R.empty({ icon: 'tray', title: T('活动内容不可用', 'Event unavailable'), sub: T('活动可能已下线', 'It may have been taken down'), action: [T('看看其他活动', 'Browse events'), { push: 'activity-list' }] });
    if (s === 'network') return R.error({ title: T('网络没连上', 'You’re offline') });
    if (s === 'data') return R.error({ icon: 'warn', title: T('活动内容没加载成功', 'Event didn’t load'), sub: T('服务暂时不可用', 'The service is unavailable') });
    const joined = ['joined', 'wait-start', 'theme', 'explore', 'unsupported'].concat(CKS).includes(s);
    const ckOn = ['joined', 'wait-start'].concat(CKS).includes(s);
    const ckStep = s === 'checked-in' ? 2 : s === 'contact-host' ? 3 : 1;
    const ended = s === 'ended' || s === 'offline';
    const st = ({ ended: [T('已结束', 'Ended'), C.idle], offline: [T('已下线', 'Offline'), C.idle], paused: [T('已暂停', 'Paused'), C.warn], settling: [T('待结算', 'Settling'), C.idle], soon: [T('即将开放', 'Opening soon'), C.warn] })[s] || (joined ? [T('已报名', 'Signed up'), C.accent] : [T('报名中', 'Open'), C.live]);
    const parts = [];
    if (s === 'refreshing') parts.push(live(T('正在更新活动详情', 'Updating')));
    parts.push(R.hero({ img: 'assets/fe-night.jpg', kicker: `${R.dot(st[1], st[0], { live: st[1] === C.live })}<span class="r2ta-kdot">·</span>${T('城瘾官方', 'Chengyin official')}<span class="r2ta-kdot">·</span>${T('城市探索', 'City exploring')}`, title: L('外滩夜行档案'), sub: T('一个月内，沿黄浦江完成四项城市任务', 'Four city tasks along the Huangpu in one month'), seal: '夜',
      meta: `<span>${I('calendar', 15)}${fd('12.01 – 12.31')}</span><button type="button" class="r2ta-metab"${at({ push: 'roam-map' })}>${I('pin', 15)}${T('上海 · 外滩', 'Shanghai · the Bund')}</button>` }));
    const inline = {
      paused: [C.warn, 'pause', T('活动已暂停', 'Event paused'), T('恢复前不能报名', 'Sign-up reopens when it resumes')],
      settling: [C.idle, 'clock', T('活动待结算', 'Settling'), T('奖励结算后发放', 'Rewards arrive after settlement')],
      offline: [C.idle, 'tray', T('活动已下线', 'Event offline'), ''],
      invalid: [C.bad, 'warn', T('参与资格已失效', 'Your entry is no longer valid'), T('可联系主办方', 'Contact the host')],
      blocked: [C.bad, 'lock', T('暂时不能报名这一场', 'You can’t sign up for this one'), T('按平台规则', 'Per platform rules')],
      ended: [C.idle, 'flag', T('本期已于 12月8日 结束', 'Ended on Dec 8'), T('下一期开放会通知你', 'We’ll tell you when the next one opens')],
      soon: [C.warn, 'clock', T('报名即将开放', 'Sign-up opens soon'), T('开放后通知你', 'We’ll let you know')],
      'wait-start': [C.accent, 'clock', T('已报名 · 待开始', 'Signed up · starts soon'), T('12月20日 19:00 集合', 'Meet Dec 20, 19:00')],
    }[s];
    if (inline) parts.push(`<div class="r2ta-gap"></div>${status({ icon: inline[1], tint: inline[0], title: fd(inline[2]), sub: inline[3] })}`);
    if (s === 'recovery') parts.push(R.sec(T('报名结果待确认', 'Sign-up result pending')) + R.list([
      { icon: 'search', title: T('查询原请求', 'Check the request'), on: { toast: T('已查询原请求', 'Checked') } },
      { icon: 'refresh', title: T('按原输入重试', 'Retry with the same input'), on: { toast: T('已按原输入重试', 'Retried') } },
      { icon: 'copy', title: T('复制请求号', 'Copy request ID'), on: { toast: T('请求号已复制', 'Request ID copied') } },
      { icon: 'xmark', tint: C.bad, title: `<span class="r2ta-red">${T('终止尚未执行的请求', 'Stop the pending request')}</span>`, on: { toast: T('已终止尚未执行的请求', 'Stopped') } },
    ]) + R.note(T('输入已保留。终止只针对未执行的原请求；已经提交的业务不会撤销。', 'Your input is kept. Stopping only affects a request that hasn’t run; anything already submitted is not undone.'), T('说明', 'Details')));
    parts.push(`<div class="r2ta-gap"></div>${R.stats([{ v: '1,284', l: T('参与', 'Joined'), raw: true }, joined ? { v: '1/4', l: T('我的进度', 'My progress'), raw: true } : { v: '4', l: T('任务', 'Tasks') }, ended ? { v: '30', unit: T('天', 'd'), l: T('活动周期', 'Duration') } : { v: '20', unit: T('天', 'd'), l: T('剩余', 'Left') }], { cols: 3 })}`);
    if (ckOn) {
      parts.push(R.sec(T('活动流程', 'Event steps')) + sealSteps(ckStep, [['报', T('报名', 'Sign up')], ['签', T('签到', 'Check in')], ['开', T('开局', 'Start')], ['联', T('联系主办', 'Contact')]]));
      const done = s === 'checked-in' || s === 'contact-host';
      const closed = s === 'checkin-closed';
      const before = s === 'joined' || s === 'checkin-soon' || s === 'wait-start';
      const chip = done ? R.dot(C.ok, T('已签到', 'Checked in')) : closed ? R.dot(C.idle, T('已截止', 'Closed')) : before ? R.dot(C.warn, T('18:30 开放', 'Opens 18:30')) : R.dot(C.live, T('可签到', 'Open'), { live: true });
      const rows = [[T('签到窗口', 'Window'), '18:30–19:30'], [T('集合', 'Meet'), '19:00']];
      const lock = (ic, b, sub) => `<div class="c7-tk-code r2ta-lock">${I(ic, 26)}<b>${b}</b><span>${sub}</span></div>`;
      let tkt;
      if (done) tkt = `<div class="r2ta-tkwrap" data-od-ck="done" role="button">${P.c7.ticket({ kicker: T('已签到', 'Checked in'), title: T('号码布 A-128', 'Bib A-128'), sub: fd(T('12月20日 18:52 · 老码头广场', '12月20日 18:52 · Old Dock Square')), rows })}${R.seal('到', { z: 64, rot: -9, cls: 'stamp-in r2ta-tkseal' })}</div>`;
      else if (closed) tkt = `<div class="r2ta-tkwrap" data-od-ck="closed" role="button">${P.c7.ticket({ kicker: T('到场签到', 'Check-in'), title: T('号码布 A-128', 'Bib A-128'), sub: fd(T('12月20日 周六 · 老码头广场', '12月20日 周六 · Old Dock Square')), rows, stub: lock('clock', T('签到已截止', 'Check-in closed'), T('不影响继续玩和领奖', 'You can still play and earn rewards')) })}</div>`;
      else if (before) tkt = `<div class="r2ta-tkwrap" data-od-ck="soon" role="button">${P.c7.ticket({ kicker: T('到场签到', 'Check-in'), title: T('号码布 A-128', 'Bib A-128'), sub: fd(T('12月20日 周六 · 老码头广场', '12月20日 周六 · Old Dock Square')), rows, stub: lock('clock', T('18:30 开放', 'Opens at 18:30'), T('到集合点给主办扫一下', 'The host scans it at the meeting point')) })}</div>`;
      else tkt = `<div class="r2ta-tkwrap tap" data-od-ck="code" role="button" aria-label="${T('出示我的签到码', 'Show my check-in code')}">${P.c7.ticket({ kicker: T('到场签到', 'Check-in'), title: T('号码布 A-128', 'Bib A-128'), sub: fd(T('12月20日 周六 · 老码头广场', '12月20日 周六 · Old Dock Square')), rows, stub: { code: 'ck-preview', size: 120, caption: T('点按出示签到码', 'Tap to show the code') } })}</div>`;
      parts.push(R.sec(T('到场签到', 'Check-in'), chip) + tkt + R.note(T('签到仅记录到场，不影响计时、成绩或奖励。\n签到窗口：12月20日 18:30 至 19:30（北京时间）。\n开局不需要先签到。', 'Check-in only records that you were there; it never changes timing, score or rewards.\nWindow: Dec 20, 18:30–19:30 (Beijing time).\nYou can start without checking in.'), T('签到规则', 'Check-in rules')));
      parts.push(R.sec(T('集合与联系', 'Meet and contact')) + R.list([
        { icon: 'pin', title: T('老码头广场', 'Old Dock Square'), sub: fd(T('12月20日 19:00 集合', 'Meet 12月20日 19:00')), value: T('导航', 'Directions'), on: { 'od-ck': 'nav' } },
        { icon: 'phone', title: T('城瘾官方', 'Chengyin official'), sub: T('主办方', 'Host'), value: T('拨打', 'Call'), on: { 'od-ck': 'call' } },
      ]) + R.note(T('拨号不代表已接听或救援已受理；不上传你的位置。', 'Dialling doesn’t mean the call was answered or help is on the way. Your location isn’t uploaded.'), T('拨号说明', 'About calling')));
    }
    parts.push(R.sec(T('活动介绍', 'Highlights')) + `<div class="r2ta-strip">${[['沿江线索', 'Riverside clues', 'fe-night.jpg'], ['老码头', 'Old Dock', 'shanghai-slice.jpg'], ['终点热饮', 'Hot drink finish', 'flavor-tour.jpg']].map((x, i) => `<button type="button" class="r2ta-stripi"${at({ toast: T(x[0], x[1]) })}>${R.stamp('assets/' + x[2], { w: 156 })}<b>${T(x[0], x[1])}</b><span>${T(`第 ${i + 1} 段 · 约 30 分钟`, `Part ${i + 1} · about 30 min`)}</span></button>`).join('')}</div>`);
    const steps = OD_TASKS.map((m, i) => {
      const unsup = m.unsupported;
      const miss = s === 'topic-miss' && i === 2;
      const isDone = joined && m.done;
      const meta = isDone ? R.dot(C.ok, T('已验证', 'Verified')) : miss ? R.dot(C.warn, T('主题未找到', 'Topic missing')) : unsup ? R.dot(C.idle, T('暂不支持', 'Not supported')) : m.arrive ? R.dot(C.accent, T('去验证', 'Verify')) : R.dot(C.idle, T('自动同步', 'Auto-sync'));
      const on = !joined ? { toast: T('报名后才能完成任务', 'Sign up to complete tasks') } : isDone ? { toast: T('已验证', 'Verified') } : unsup ? { toast: T('暂不支持该任务', 'This task isn’t supported yet') } : m.arrive ? { tab: 'roam' } : { push: 'topic-detail', params: { id: 't1' } };
      return { st: isDone ? 'done' : miss ? 'warn' : 'todo', t: tr(m.t), sub: miss ? T('点此前往绑定主题', 'Tap to open the bound topic') : m.topic ? `${T('主题', 'Topic')} · ${L('外滩夜行档案')}` : tr(m.d), meta, on };
    });
    parts.push(R.sec(T('我的任务', 'My tasks'), joined ? `<span class="r2ta-muted">1/4</span>` : `<span class="r2ta-muted">${T('报名后计入', 'Counts after sign-up')}</span>`) + `<div class="r2ta-tl">${P.c7.timeline(steps, { numbers: true })}</div>`);
    parts.push(R.sec(T('榜单', 'Leaderboard')) + R.list([['北岛', '4 项 · 2 天', '4 tasks · 2 d'], ['橘子', '4 项 · 3 天', '4 tasks · 3 d'], ['小满', '3 项', '3 tasks']].map((x, i) => avRow(x[0], i + 3, { sub: T(x[1], x[2]), value: `<span class="r2ta-rank${i ? '' : ' top'}">${i + 1}</span>`, on: { push: 'friend-profile', params: { id: 'u' + (i + 3) } } }))));
    parts.push(R.sec(T('奖励', 'Rewards')) + R.list([
      { icon: 'medal', tint: 'var(--r2-gold)', title: T('参与纪念徽章', 'Participation badge'), sub: T('完成任意 1 项任务', 'Finish any task'), on: { dialog: { title: T('参与纪念徽章', 'Participation badge'), msg: T('完成任意 1 项任务后自动发放到你的账户', 'Added to your account after any task'), cancel: false, ok: T('好', 'OK') } } },
      { icon: 'sparkle', tint: 'var(--r2-accent)', title: T('80 成长值', '80 growth points'), sub: T('完成全部任务', 'Finish every task'), on: { dialog: { title: T('80 成长值', '80 growth points'), msg: T('完成全部任务后自动发放到你的账户', 'Added after you finish every task'), cancel: false, ok: T('好', 'OK') } } },
    ]));
    if (s === 'collective' || s === 'collective-plain') parts.push(R.sec(T('全城点亮', 'City lit up')) + `<div class="r2ta-big"><b>37<small>%</small></b><span>128 / 400</span></div><div class="r2ta-barw">${R.bar(128, 400)}</div>` + (s === 'collective' ? R.note(T('开启且集体达标、本人保持有效报名并完成全部任务后发放集体奖励。', 'Group rewards are paid when the city goal is met, your sign-up is valid and you finish every task.'), T('集体奖励规则', 'Group reward rules')) : foot(T('未配置集体奖励', 'No group reward'))));
    if (s === 'organizer') parts.push(R.sec(T('主办', 'Host')) + R.list([{ icon: 'gear', title: T('主办控制台', 'Host console'), sub: T('发布 · 暂停 · 恢复', 'Publish · pause · resume'), on: { push: 'official-organizer', params: { id: 'oe1' } } }]));
    if (s === 'policy') parts.push(`<div class="r2ta-gap"></div><div class="r2-list"><label class="r2-row tap r2ta-check"><input type="checkbox" data-od-policy aria-label="${T('我已阅读并同意《外滩夜行安全须知》', 'I’ve read the Bund Night safety notes')}"><span class="r2-rt"><b>${T('我已阅读并同意《外滩夜行安全须知》', 'I’ve read the Bund Night safety notes')}</b></span></label></div>`);
    const dis = (t) => R.btn(t, null, { disabled: true });
    let cta;
    if (s === 'ended') cta = dis(T('活动已结束', 'Ended'));
    else if (s === 'offline') cta = dis(T('活动已下线', 'Offline'));
    else if (s === 'settling') cta = dis(T('活动待结算', 'Settling'));
    else if (s === 'paused') cta = dis(T('活动已暂停', 'Paused'));
    else if (s === 'invalid') cta = dis(T('参与资格已失效', 'Entry invalid'));
    else if (s === 'soon') cta = dis(T('报名即将开放', 'Opens soon'));
    else if (s === 'blocked') cta = dis(T('暂不可报名', 'Can’t sign up'));
    else if (s === 'wait-start') cta = dis(T('已报名 · 待开始', 'Signed up · starts soon'));
    else if (s === 'unsupported') cta = dis(T('任务暂不支持核验', 'Task can’t be verified yet'));
    else if (s === 'theme') cta = R.btn(T('去绑定主题', 'Open the bound topic'), { push: 'topic-detail', params: { id: 't1' } });
    else if (s === 'explore') cta = R.btn(T('去探索', 'Go explore'), { tab: 'roam' });
    else if (s === 'checked-in' || s === 'checkin-closed' || s === 'contact-host') cta = R.btn(T('开局', 'Start'), { push: 'play-session' });
    else if (s === 'checkin-open' || s === 'checkin-code') cta = R.btn(T('出示签到码', 'Show check-in code'), { 'od-ck': 'code' }, { icon: 'qr' });
    else if (s === 'checkin-soon') cta = dis(T('签到 18:30 开放', 'Check-in opens 18:30'));
    else if (joined) cta = R.btn(T('去漫游 · 验证到达', 'Roam to verify arrival'), { tab: 'roam' });
    else if (s === 'policy') cta = `<button class="r2-btn primary" data-od="signup">${T('报名', 'Sign up')}</button>`;
    else cta = R.btn(T('报名', 'Sign up'), { busy: '', 'busy-then': { state: 'joined', toast: T('报名成功', 'You’re signed up') } });
    return parts.join('') + R.cta(cta);
  });
  if (od) {
    od.nav = (ctx) => (['loading', 'error', 'missing', 'unavailable', 'network', 'data'].includes(ctx.state)
      ? { title: T('官方活动', 'Official event') }
      : { title: '', clear: true, right: [{ icon: 'share', label: T('分享', 'Share'), on: { sheet: 'share' } }] });
    // §7 · bencho Ticket + kobra QR Code — the attendance code; the original timer/rotate/sim handlers keep driving it
    od.sheets['od-code'] = () => ({ tall: true, html: `<h4>${T('我的签到码', 'My check-in code')}</h4><div class="r2ta-sheet r2ta-tk">
      ${P.c7.ticket({ kicker: T('到场签到', 'Check-in'), title: T('号码布 A-128', 'Bib A-128'), sub: fd(T('12月20日 周六 · 老码头广场', '12月20日 周六 · Old Dock Square')),
        rows: [[T('签到窗口', 'Window'), '18:30–19:30'], [T('集合', 'Meet'), '19:00']],
        stub: `<div class="c7-tk-code"><div data-od-qr><span class="c7-qr-wrap">${P.c7.qr('ck7', { size: 180, label: T('我的签到码', 'My check-in code') })}</span></div><span class="od-cd"><i style="--t:30"></i></span><span data-od-left aria-live="polite">${T('每 30 秒自动刷新 · 30 秒', 'Refreshes every 30 s · 30 s')}</span></div>` })}
      <p class="r2ta-cap">${T('仅记录到场 · 截图无效', 'Attendance only · screenshots don’t work')}</p>
      ${R.list([{ icon: 'refresh', title: T('更换签到码', 'Change code'), on: { 'od-ck': 'rotate' } }, { icon: 'check', title: T('刷新签到状态', 'Refresh status'), on: { 'od-ck': 'sim' } }])}</div>` });
  }

  /* ============================== checkout (S) ============================== */
  const CO = A.co;
  const coBody = (s) => {
    const S = A.store; const a = A.act(S.aid); const q = A.quote(); const t = q.t;
    const soldOut = ['sold-out', 'waitlist', 'offered'].includes(s);
    const free = !(t.price > 0);
    const member = s === 'member-discount' ? 10 : 0;
    const total = Math.max(0, q.total - member);
    const p = [];
    if (s === 'submit-failed') p.push(status({ icon: 'warn', tint: C.bad, title: T('这次报名还没完成', 'Sign-up didn’t finish'), sub: T('报名服务暂时不可用', 'The service is unavailable'), value: T('重新提交', 'Retry'), on: { ta: 'pay' } }) + '<div class="r2ta-gap s"></div>');
    if (s === 'already') p.push(status({ icon: 'check', tint: C.ok, title: T('你已报名这场活动', 'You’re already signed up'), sub: T('从报名订单继续处理', 'Continue from your order'), on: { push: 'participation-list' } }) + '<div class="r2ta-gap s"></div>');
    if (s === 'pay-unavailable') p.push(status({ icon: 'clock', tint: C.warn, title: T('支付通道维护中', 'Payments under maintenance'), sub: T('约 10 分钟后恢复', 'Back in about 10 min') }) + '<div class="r2ta-gap s"></div>');
    if (s === 'nonrefundable') p.push(status({ icon: 'info', tint: C.warn, title: T('本场已开始', 'This session has started'), sub: T('支付后不可退款', 'No refunds after payment') }) + '<div class="r2ta-gap s"></div>');
    if (s === 'member-discount') p.push(status({ icon: 'people', tint: C.ok, title: T('俱乐部成员价', 'Club member price'), sub: T('外滩夜行俱乐部 · 已减 ¥10', 'Bund Night Club · ¥10 off') }) + '<div class="r2ta-gap s"></div>');
    p.push(R.list([{ img: a.img, title: esc(L(a.name)), sub: `${esc(fd(a.dateShort))} · ${esc(L(a.meeting))}`, on: { asheet: { title: L(a.address), items: [{ t: T('在地图中打开', 'Open in map'), push: 'roam-map' }, { t: T('复制地址', 'Copy address'), toast: T('地址已复制', 'Address copied') }] } } }]));
    if (s === 'closed') { p.push(R.empty({ icon: 'clock', title: T('报名已截止', 'Sign-up closed'), sub: T('这一场的报名时间已经过了', 'This session has closed'), action: [T('看看其他场次', 'Other sessions'), { back: '' }] })); return p.join(''); }
    // participants
    const need = A.need();
    const picked = S.picked.map((id) => A.participants.find((x) => x.id === id)).filter(Boolean);
    let pp;
    if (s === 'participant-error') pp = status({ icon: 'warn', tint: C.bad, title: T('参与人加载失败', 'Couldn’t load participants'), sub: T('检查网络后重试', 'Check your connection'), value: T('重试', 'Retry'), on: { busy: '', 'busy-then': { state: 'normal' } } });
    else {
      const rows = picked.map((x) => ({ icon: 'person', title: esc(L(x.name)), sub: mask(x.phone), on: { ta: 'pp-open' } }));
      if (picked.length < need) rows.push({ icon: 'plus', tint: CO.tried ? C.bad : C.accent, title: `<span class="${CO.tried ? 'r2ta-red' : 'r2ta-acc'}">${T('选择参与人', 'Add participant')}</span>`, sub: CO.tried ? T(`还差 ${need - picked.length} 位`, `${need - picked.length} more needed`) : '', on: { ta: 'pp-open' }, cls: CO.tried ? 'r2ta-err' : '' });
      pp = R.list(rows);
    }
    p.push(R.sec(T('参与人', 'Participants'), `<span class="r2ta-muted">${picked.length}/${need}</span>`) + pp);
    if (s === 'family') p.push(R.sec(T('孩子年龄', 'Children’s ages')) + R.list([[T('孩子 1', 'Child 1'), 8], [T('孩子 2', 'Child 2'), 5]].map(([n, age], i) => `<div class="r2-row"><span class="r2-lead ic">${I('person', 20)}</span><span class="r2-rt"><b>${n}</b></span><select class="r2ta-select" id="age-${i}" aria-label="${esc(n)}">${Array.from({ length: 15 }, (_, k) => `<option${k + 1 === age ? ' selected' : ''}>${k + 1} ${T('岁', 'yrs')}</option>`).join('')}</select></div>`)) + R.note(T('3–14 岁可用家庭票；15 岁及以上请买标准票。核销时可能会核对年龄。', 'Family tickets are for ages 3–14; 15 and over need a standard ticket. Ages may be checked at entry.'), T('家庭票规则', 'Family ticket rules')));
    // waitlist
    if (soldOut) {
      let rows;
      const sm = (label, ta) => `<button class="r2-btn tinted r2ta-sm" data-ta="${ta}">${esc(label)}</button>`;
      if (CO.wl === 'offered') rows = [{ icon: 'check', tint: C.ok, title: T('名额已为你保留', 'A spot is held for you'), sub: `${T('请在', 'Finish within')} <b class="ta-count">15:00</b> ${T('内完成', '')}` }, `<button type="button" class="r2-row tap" data-ta="wl-giveup"><span class="r2-rt"><b class="r2ta-red">${T('放弃名额', 'Give up the spot')}</b></span></button>`];
      else if (CO.wl === 'waiting') rows = [{ icon: 'clock', tint: C.warn, title: T('候补排队中', 'On the waitlist'), sub: T('你排在第 2 位', 'You’re 2nd in line') }, `<button type="button" class="r2-row tap" data-ta="wl-refresh"><span class="r2-rt"><b class="r2ta-acc">${T('刷新状态', 'Refresh')}</b></span></button>`, `<button type="button" class="r2-row tap" data-ta="wl-leave"><span class="r2-rt"><b class="r2ta-red">${T('退出候补', 'Leave waitlist')}</b></span></button>`];
      else if (CO.wl === 'left') rows = [{ icon: 'clock', title: T('已退出候补', 'You left the waitlist'), sub: T('本票种仍已满', 'Still sold out'), value: sm(T('重新加入', 'Rejoin'), 'wl-join') }];
      else rows = [{ icon: 'clock', tint: C.warn, title: T('本票种已满', 'Sold out'), sub: T('按加入顺序保留名额', 'Spots are held in order'), value: sm(T('加入候补', 'Join'), 'wl-join') }];
      p.push(R.sec(T('候补', 'Waitlist')) + R.list(rows));
    }
    // price
    const many = A.act(S.aid).tickets.length > 1 && CO.wl !== 'offered';
    const fee = [{ title: esc(L(t.name)), sub: `${T('截止', 'Closes')} ${esc(fd(t.deadline))}${t.seats ? ' · ' + T(`每份 ${t.seats} 人`, `${t.seats} people`) : ''}`, value: `<b>${money(t.price)}</b>`, on: many ? { ta: 'tk-sheet' } : null }];
    if (!free) {
      fee.push(`<button type="button" class="r2-row tap" data-ta="points" role="switch" aria-checked="${S.usePoints}"><span class="r2-rt"><b>${T('积分抵扣', 'Use points')}</b><span>${S.usePoints ? T(`抵扣 ${q.pointsUsed} 积分`, `${q.pointsUsed} points used`) : T(`可用 ${A.points} 积分`, `${A.points} points available`)}</span></span>${S.usePoints ? `<span class="r2-val r2ta-minus">−${A.money2(q.pointsMoney)}</span>` : ''}<span class="toggle${S.usePoints ? ' on' : ''}" aria-hidden="true"></span></button>`);
      fee.push(S.promo ? `<div class="r2-row"><span class="r2-rt"><b>${T('优惠码', 'Promo code')} ${esc(S.promo)}</b></span><span class="r2-val r2ta-minus">−${A.money(q.promo)}</span><button type="button" class="r2ta-x" data-ta="promo-clear" aria-label="${T('清除优惠码', 'Remove code')}">${I('xmark', 12)}</button></div>`
        : { title: T('优惠码', 'Promo code'), value: T('输入', 'Enter'), on: { sheet: 'r2-promo' } });
      if (member) fee.push({ title: T('成员价', 'Member price'), value: `<span class="r2ta-minus">−¥10</span>` });
    }
    const saved = q.coupon + q.promo + q.pointsMoney + member;
    fee.push(`<div class="r2-row r2ta-total"><span class="r2-rt"><b>${T('合计', 'Total')}</b>${saved > 0 ? `<span>${T('已省', 'Saved')} ${A.money(saved)}</span>` : ''}</span><span class="r2ta-sum">${money(total)}</span></div>`);
    p.push(R.sec(T('费用', 'Price')) + R.list(fee));
    p.push(R.sec(T('包含', 'Included')) + R.kv([[T('线索卡', 'Clue cards'), T('每人 1 套', '1 set each')], [T('终点热饮', 'Hot drink'), T('每人 1 杯', '1 each')], [T('入场', 'Entry'), T('出示入场码', 'Show your entry code')]]));
    p.push(R.note(T('集合前 24 小时以上：全额退\n集合前 24 小时内：退 50%\n开始后：不退\n每单 1 张票。和朋友一起去可买双人票，或付款后在票夹里邀请同行。', 'More than 24 h before meeting: full refund\nWithin 24 h: 50% refund\nAfter the start: no refund\nOne ticket per order. Going with a friend? Buy a duo ticket, or invite them from your wallet after paying.'), T('退款与购票规则', 'Refunds and ticket rules')));
    p.push(`<div class="r2ta-gap"></div>${R.list([`<button type="button" class="r2-row tap r2ta-pick r2ta-consent${S.consent ? ' sel' : ''}" data-ta="consent" role="checkbox" aria-checked="${S.consent}"><span class="r2ta-radio" aria-hidden="true">${I('check', 13)}</span><span class="r2-rt"><b>${T('把姓名和手机号提供给主办方核验', 'Share name and phone with the host')}</b></span></button>`])}`);
    let cta;
    if (s === 'already') cta = R.btn(T('查看订单', 'View order'), { push: 'order-detail', params: { id: 'o1' } });
    else if (soldOut && CO.wl !== 'offered') cta = R.btn({ none: T('等待候补名额', 'Waiting for a spot'), waiting: T('候补排队中', 'On the waitlist'), left: T('已退出候补', 'Left the waitlist') }[CO.wl] || T('等待候补名额', 'Waiting for a spot'), null, { disabled: true });
    else if (s === 'pay-unavailable') cta = R.btn(T('支付暂不可用', 'Payments unavailable'), null, { disabled: true });
    else if (s === 'paying') cta = `<button class="r2-btn primary busy" aria-label="${T('正在支付', 'Paying')}"></button>`;
    else cta = `<button class="r2-btn primary" data-ta="pay">${total > 0 ? `${T('付款', 'Pay')} ${A.money(total)}` : T('免费报名', 'Sign up free')}</button>`;
    return p.join('') + R.cta(cta);
  };
  const co = rebuild('checkout', function (ctx, r0) {
    const s = ctx.state;
    if (s === 'quote') return `<div class="r2ta-wait" role="status" aria-live="polite">${spin}<b>${T('正在确认价格', 'Confirming the price')}</b></div>`;
    if (s === 'quote-refused') return R.empty({ icon: 'warn', title: T('这个票种暂时买不了', 'This ticket isn’t available'), sub: T('票种或场次刚有调整', 'Tickets or times just changed'), action: [T('刷新票种', 'Refresh'), { state: 'normal' }] });
    r0(ctx); // the original keeps the purchase store and waitlist state (defaults per state)
    CO.state = s;
    if (s === 'missing-param') return R.empty({ icon: 'link', title: T('链接不完整', 'Incomplete link'), action: [T('看看其他活动', 'Browse events'), { push: 'activity-list' }] });
    if (s === 'loading') return R.skeleton('list');
    if (s === 'error') return R.error({ title: T('活动信息加载失败', 'Couldn’t load the event') });
    if (s === 'gate') return R.empty({ icon: 'lock', title: T('仅俱乐部成员可报名', 'Members only'), sub: T('入会后可报名', 'Join the club to sign up'), action: [T('查看俱乐部', 'View club'), { push: 'club-detail', params: { id: 'c1' } }] });
    return `<div class="r2ta-co" data-r2co>${coBody(s)}</div>`;
  });
  if (co) {
    co.nav = () => ({ title: T('结算', 'Checkout') });
    A.refreshCo = () => { const root = A.screens('checkout'); const box = root && root.querySelector('[data-r2co]'); if (box) box.innerHTML = coBody(CO.state); };
    const ppInner = () => {
      const S = A.store; const need = A.need();
      return R.list(A.participants.map((x) => pickRow({ sel: S.picked.includes(x.id), title: esc(L(x.name)), sub: mask(x.phone), role: 'checkbox', attrs: ` data-ta="pp-tick" data-ta-id="${x.id}"` })))
        + foot(T(`本单需要 ${need} 位 · 已选 ${S.picked.length}`, `${need} needed · ${S.picked.length} picked`))
        + R.list([{ icon: 'person', title: T('管理参与人', 'Manage participants'), on: { push: 'participant-pick' } }])
        + `<div class="r2ta-sheetcta">${R.btn(T('完成', 'Done'), { ta: 'pp-done' })}</div>`;
    };
    const payBtn = (m, total) => (m === 'apple'
      ? `<button class="r2ta-apay" data-ta="pay-go" aria-label="Apple Pay">${I('ta-apple', 22)}<span>Pay</span></button>`
      : R.btn(`${T('微信支付', 'Pay with WeChat')} ${A.money2(total)}`, { ta: 'pay-go' }));
    const resultHtml = (kind) => {
      const total = A.quote().total;
      if (kind === 'ok') return `<div class="r2ta-result">${R.seal('成', { z: 68, rot: -7, cls: 'stamp-in' })}<b class="r2-moment">${total > 0 ? T('支付成功', 'Paid') : T('报名成功', 'You’re in')}</b><span>${T('订单号', 'Order')} CY20261211${1000 + A.store.qty}</span></div>`;
      if (kind === 'fail') return `<div class="r2ta-result"><span class="r2ta-bad">${I('xmark', 30)}</span><b>${T('这笔没有付成功', 'Payment didn’t go through')}</b><span>${T('未扣款，可重试', 'You weren’t charged')}</span>${R.btn(T('好', 'OK'), { close: '' }, { kind: 'tinted' })}</div>`;
      return `<div class="r2ta-result">${spin}<b>${T('确认支付结果', 'Confirming payment')}</b></div>`;
    };
    const showResult = (kind) => {
      CO.result = kind;
      const sh = A.sheetEl(); const box = sh && sh.classList.contains('on') && sh.querySelector('[data-r2ta-result]');
      if (box) box.innerHTML = resultHtml(kind); else if (sh && sh.classList.contains('on')) { sh.innerHTML = `<div class="grab"></div><div data-r2ta-result>${resultHtml(kind)}</div>`; } else P.openSheet('result');
    };
    const goSuccess = () => { const q = A.quote(); P.closeOverlays(); setTimeout(() => P.nav.push('checkout-success', { aid: A.store.aid, tid: A.store.tid, qty: A.store.qty, total: q.total }, q.total > 0 ? 'normal' : 'free'), 260); };
    co.sheets = Object.assign({}, co.sheets, {
      participants: () => `<h4>${T('选择参与人', 'Participants')}</h4><div class="r2ta-sheet" data-r2ta-pp>${ppInner()}</div>`,
      tickets: () => { const S = A.store; return `<h4>${T('选择票种', 'Ticket type')}</h4><div class="r2ta-sheet">${R.list(A.act(S.aid).tickets.map((t) => { const off = t.left <= 0 || t.passed; return pickRow({ sel: t.id === S.tid, off, title: esc(L(t.name)), sub: t.passed ? T('该场次已过', 'Session passed') : off ? T('已售罄', 'Sold out') : `${esc(fd(t.date))} · ${T(`剩 ${t.left} 张`, `${t.left} left`)}`, value: `<b>${money(t.price)}</b>`, attrs: ` data-ta="tk-set" data-ta-id="${t.id}"` }); }))}</div>`; },
      'r2-promo': () => `<h4>${T('优惠码', 'Promo code')}</h4><div class="r2ta-sheet"><div class="r2-list r2ta-box"><input id="r2ta-promo" class="r2ta-in" placeholder="${T('输入优惠码', 'Enter a code')}" maxlength="32" autocapitalize="characters" aria-label="${T('优惠码', 'Promo code')}"></div><p class="r2ta-foot r2ta-red" id="r2ta-promo-err" role="alert"></p><div class="r2ta-sheetcta">${R.btn(T('使用', 'Apply'), { ta: 'r2-promo' })}</div></div>`,
      pay: () => {
        const q = A.quote(); const a = A.act(A.store.aid); const m = A.payMethod === 'wx' ? 'wx' : 'apple'; A.payMethod = m;
        const total = Math.max(0, q.total - (CO.state === 'member-discount' ? 10 : 0));
        const mrow = (k) => pickRow({ sel: m === k, lead: `<span class="r2-lead ic">${I(k === 'apple' ? 'ta-apple' : 'ta-wechat', 20)}</span>`, title: k === 'apple' ? 'Apple Pay' : T('微信支付', 'WeChat Pay'), attrs: ` data-ta="r2-paym" data-ta-id="${k}"` });
        return `<h4>${T('确认付款', 'Confirm payment')}</h4><div class="r2ta-sheet r2ta-pay"><div class="r2ta-amt">${A.money2(total)}</div><div class="r2ta-who">${esc(L(a.name))} · ${esc(L(q.t.name))}</div>${R.list([mrow('apple'), mrow('wx')])}<div class="r2ta-sheetcta" data-r2ta-paybtn>${payBtn(m, total)}</div></div>`;
      },
      result: () => `<div data-r2ta-result>${resultHtml(CO.result)}</div>`,
    });
    Object.assign(A.actions, {
      pay: (el) => {
        const S = A.store;
        if (S.picked.length < A.need()) { CO.tried = true; A.refreshCo(); return P.openSheet('participants'); }
        if (!S.consent) return A.actions['consent-alert']();
        if (CO.state === 'pay-unavailable') return P.toast(T('支付暂不可用', 'Payments are unavailable'));
        if (CO.state === 'nonrefundable' && !CO.confirmed) return P.openDialog({ title: T('本单不可退', 'No refunds'), msg: T('该场次已开始，支付后不可退款。', 'This session has started; payment can’t be refunded.'), ok: T('继续下单', 'Continue'), cancel: T('再想想', 'Not now'), then: { 'ta-then': 'nonref-ok' } });
        if (A.quote().total <= 0) {
          if (el && el.classList.contains('r2-btn')) el.classList.add('busy');
          CO.result = 'loading'; P.openSheet('result');
          setTimeout(() => { showResult('ok'); setTimeout(goSuccess, 1100); }, 1000);
          return;
        }
        P.openSheet('pay');
      },
      'nonref-ok': () => { CO.confirmed = true; P.openSheet('pay'); },
      'r2-paym': (el) => {
        A.payMethod = el.dataset.taId;
        const sh = A.sheetEl(); if (!sh) return;
        sh.querySelectorAll('.r2ta-pick').forEach((n) => { const on = n.dataset.taId === A.payMethod; n.classList.toggle('sel', on); n.setAttribute('aria-checked', String(on)); });
        const box = sh.querySelector('[data-r2ta-paybtn]'); if (box) box.innerHTML = payBtn(A.payMethod, Math.max(0, A.quote().total - (CO.state === 'member-discount' ? 10 : 0)));
      },
      'pay-go': () => { const go = () => { showResult('loading'); setTimeout(() => { showResult('ok'); setTimeout(goSuccess, 1200); }, 1400); }; if (P.requireAccount) P.requireAccount('购买门票', go); else go(); },
      'consent-alert': () => {
        const r = A.screens('checkout'); const c = r && r.querySelector('.r2ta-consent');
        if (c) { c.classList.remove('alert'); void c.offsetWidth; c.classList.add('alert'); c.scrollIntoView({ behavior: 'smooth', block: 'center' }); }
        P.toast(T('请先同意提供参与人信息', 'Agree to share participant details first'));
      },
      'pp-tick': (el) => {
        const S = A.store; const id = el.dataset.taId; const need = A.need();
        if (S.picked.includes(id)) S.picked = S.picked.filter((x) => x !== id);
        else if (need === 1) S.picked = [id];
        else if (S.picked.length >= need) return P.toast(T(`本单最多选择 ${need} 位参与人`, `Up to ${need} participants`));
        else S.picked = S.picked.concat(id);
        const sh = A.sheetEl(); const box = sh && sh.classList.contains('on') && sh.querySelector('[data-r2ta-pp]'); if (box) box.innerHTML = ppInner();
        A.refreshCo(); if (A.refreshPick) A.refreshPick();
      },
      'r2-promo': (el) => {
        const inp = document.getElementById('r2ta-promo'); const err = document.getElementById('r2ta-promo-err');
        const code = ((inp && inp.value) || '').trim().toUpperCase();
        if (!code) { if (err) err.textContent = T('请输入优惠码', 'Enter a code'); return; }
        el.classList.add('busy'); const label = el.textContent; el.textContent = '';
        setTimeout(() => {
          el.classList.remove('busy'); el.textContent = label;
          if (/^CHEIN/.test(code)) { A.store.promo = code; P.closeOverlays(); A.refreshCo(); P.toast(T('优惠码已生效', 'Code applied')); } else if (err) err.textContent = T('优惠码无效或已过期', 'Invalid or expired code');
        }, 800);
      },
    });
  }

  /* ============================== checkout-success (H · the seal stamps in) ============================== */
  const cs = rebuild('checkout-success', function (ctx) {
    const params = ctx.params || {};
    const a = A.act(params.aid || 'a1');
    const t = a.tickets.find((x) => x.id === params.tid) || a.tickets[0];
    const qty = params.qty || 1;
    const total = params.total != null ? params.total : t.price * qty;
    const free = ctx.state === 'free' || total <= 0;
    const names = (A.store.picked.length ? A.store.picked : ['p1']).map((id) => (A.participants.find((x) => x.id === id) || {}).name).filter(Boolean).map(L).join(T('、', ', '));
    return `<div class="r2ta-done"><span class="r2-kick">${esc(L(a.name))}</span><h1 class="r2-moment">${free ? T('报名成功', 'You’re in') : T('支付成功', 'Paid')}</h1><p class="r2ta-sub">${T('票已放入票夹', 'Your ticket is in the wallet')}</p></div>
      <div class="r2ta-tkwrap r2ta-done-tk tap" ${at({ push: 'ticket-detail', params: { id: 'k1' } })} role="button" aria-label="${T('查看入场码', 'View entry code')}">${P.c7.ticket({ kicker: `${esc(L(t.name))} × ${qty}`, title: L(a.name), sub: `${esc(fd(a.dateShort))} · ${esc(L(a.meeting))}`, rows: [[T('参与人', 'Guest'), esc(names)], [T('入场', 'Entry'), T('出示入场码', 'Show code')]], stub: { code: 'k1' + a.id, size: 132, caption: T('入场码', 'Entry code') } })}${R.seal(ACT_SEAL[a.id] || '印', { z: 76, rot: -11, cls: 'stamp-in r2ta-tkseal' })}</div>
      ${R.sec(T('订单', 'Order'))}${R.kv([[T('订单号', 'Order no.'), 'CY2026121110' + qty, { toast: T('订单号已复制', 'Order number copied') }], [free ? T('费用', 'Price') : T('实付', 'Paid'), free ? T('免费', 'Free') : A.money2(total), { push: 'order-detail', params: { id: 'o1' } }], [T('参与人', 'Guest'), esc(names), { push: 'participant-pick' }], [T('集合点', 'Meet at'), esc(L(a.meeting)), { push: 'roam-map' }]])}
      ${R.sec(T('接下来', 'Next'))}${R.list([
        { icon: 'people', title: T('和队友一起出发', 'Go with teammates'), on: { push: 'team-create' } },
        { icon: 'calendar', title: T('添加到日历', 'Add to Calendar'), on: { toast: T('已添加到日历', 'Added to Calendar') } },
        { icon: 'share', title: T('分享给朋友', 'Share with friends'), on: { sheet: 'share' } },
      ])}
      ${R.cta(R.btn(T('查看票夹', 'View wallet'), { push: 'ticket-wallet' }, { icon: 'ticket' }))}`;
  });
  if (cs) cs.nav = () => ({ title: '', left: '<span></span>', right: [{ text: T('完成', 'Done'), label: T('完成', 'Done'), on: { tab: 'home' } }] });

  /* ============================== participant-pick (S) ============================== */
  const PV = { edit: null, err: {} };
  const pickBody = (s) => {
    if (s === 'loading') return R.skeleton('list');
    if (s === 'error') return R.error({ title: T('参与人没能加载', 'Couldn’t load participants') });
    if (s === 'empty' || !A.participants.length) return R.empty({ icon: 'person', title: T('还没有参与人', 'No participants yet'), sub: T('报名需要姓名和手机号', 'Sign-up needs a name and phone'), action: [T('新增参与人', 'Add participant'), { ta: 'pk-add' }] });
    const S = A.store; const need = A.need(); const full = need > 1 && S.picked.length >= need;
    return R.list(A.participants.map((x) => pickRow({ div: true, sel: S.picked.includes(x.id), role: 'checkbox', title: esc(L(x.name)), sub: mask(x.phone), attrs: ` data-ta="pp-tick" data-ta-id="${x.id}" tabindex="0"`, trail: `<button type="button" class="r2ta-ed" data-ta="pk-edit" data-ta-id="${x.id}" aria-label="${T('编辑', 'Edit')} ${esc(L(x.name))}">${I('pencil', 16)}</button>` })))
      + foot(full ? T(`已选满 ${need} 位，取消一位后可换人`, `All ${need} picked — untick one to swap`) : T(`本单需要 ${need} 位 · 已选 ${S.picked.length}`, `${need} needed · ${S.picked.length} picked`))
      + R.list([{ icon: 'plus', tint: C.accent, title: `<span class="r2ta-acc">${T('新增参与人', 'Add participant')}</span>`, on: { ta: 'pk-add' } }])
      + foot(T('仅提供给本场主办方核验', 'Only shared with this event’s host'))
      + R.cta(R.btn(`${T('确认', 'Confirm')} · ${S.picked.length}/${need}`, { ta: 'pk-confirm' }));
  };
  const pk = rebuild('participant-pick', function (ctx, r0) { r0(ctx); return `<div data-r2ta-pick>${pickBody(ctx.state)}</div>`; });
  if (pk) {
    pk.nav = () => ({ title: T('参与人', 'Participants'), right: [{ icon: 'plus', label: T('新增', 'Add'), on: { 'ta-then': 'pk-add' } }] });
    A.refreshPick = () => { const r = A.screens('participant-pick'); const b = r && r.querySelector('[data-r2ta-pick]'); if (b) b.innerHTML = pickBody(A.state()); };
    const formInner = () => {
      const x = A.participants.find((y) => y.id === PV.edit) || { name: '', phone: '' };
      const f = (k, label, v, ph, extra) => `<label class="r2-row r2ta-frow${PV.err[k] ? ' err' : ''}"><span class="r2ta-fl">${label}</span><input id="ta-pk-${k}" class="r2ta-in" value="${esc(v)}" placeholder="${ph}" ${extra}></label>`;
      return `<div class="r2-list">${f('name', T('姓名', 'Name'), x.name, T('与证件一致', 'As on your ID'), 'maxlength="20"')}${f('phone', T('手机号', 'Phone'), x.phone, T('11 位手机号', '11-digit mobile'), 'inputmode="tel" maxlength="11"')}</div>
        ${PV.err.name || PV.err.phone ? `<p class="r2ta-foot r2ta-red" role="alert">${esc(PV.err.name || PV.err.phone)}</p>` : '<div class="r2ta-gap s"></div>'}
        <div class="r2ta-sheetcta">${R.btn(T('保存', 'Save'), { ta: 'pk-save' })}</div>
        ${PV.edit ? `<div class="r2ta-gap s"></div>${R.list([`<button type="button" class="r2-row tap" data-ta="pk-del"><span class="r2-rt"><b class="r2ta-red">${T('删除参与人', 'Delete participant')}</b></span></button>`])}` : ''}`;
    };
    pk.sheets = Object.assign({}, pk.sheets, { pkform: () => `<h4>${PV.edit ? T('编辑参与人', 'Edit participant') : T('新增参与人', 'New participant')}</h4><div class="r2ta-sheet" data-r2ta-pkform>${formInner()}</div>` });
    Object.assign(A.actions, {
      'pk-add': () => { PV.edit = null; PV.err = {}; P.openSheet('pkform'); },
      'pk-edit': (el, e) => { if (e) e.stopPropagation(); PV.edit = el.dataset.taId; PV.err = {}; P.openSheet('pkform'); },
      'pk-save': () => {
        const nEl = document.getElementById('ta-pk-name'); const pEl = document.getElementById('ta-pk-phone');
        const name = ((nEl && nEl.value) || '').trim(); const phone = ((pEl && pEl.value) || '').replace(/\s/g, '');
        PV.err = {};
        if (!name) PV.err.name = T('请填写姓名', 'Enter a name');
        else if (!/^1\d{10}$/.test(phone)) PV.err.phone = T('请输入 11 位手机号', 'Enter an 11-digit mobile number');
        if (PV.err.name || PV.err.phone) {
          const box = document.querySelector('#sheet [data-r2ta-pkform]');
          if (box) { box.innerHTML = formInner(); document.getElementById('ta-pk-name').value = name; document.getElementById('ta-pk-phone').value = phone; }
          return;
        }
        const S = A.store;
        if (PV.edit) Object.assign(A.participants.find((x) => x.id === PV.edit), { name, phone });
        else { const id = 'p' + Date.now(); A.participants.push({ id, name, phone }); if (S.picked.length < A.need()) S.picked.push(id); }
        P.closeOverlays(); P.toast(PV.edit ? T('已保存', 'Saved') : T('已新增参与人', 'Participant added'));
        if (A.state() === 'empty') A.flowState('normal'); else A.refreshPick();
        A.refreshCo();
      },
      'pk-del': () => P.openDialog({ title: T('删除这位参与人？', 'Delete this participant?'), msg: T('不影响已完成的报名。', 'Completed sign-ups aren’t affected.'), ok: T('删除', 'Delete'), danger: true, then: { 'ta-then': 'pk-del-go' } }),
      'pk-del-go': () => { const i = A.participants.findIndex((x) => x.id === PV.edit); if (i >= 0) A.participants.splice(i, 1); A.store.picked = A.store.picked.filter((x) => x !== PV.edit); A.refreshPick(); A.refreshCo(); P.toast(T('已删除', 'Deleted')); },
    });
  }

  /* ============================== market (retired passes · S) ============================== */
  const MK_IMG = { m1: 'flavor-tour.jpg', m2: 'fe-night.jpg', m3: 'treasure-hunter.jpg' };
  const prods = () => A.marketProducts || [];
  const prod = (id) => prods().find((x) => x.id === id) || prods()[0];
  const mk = rebuild('market', function (ctx) {
    const s = ctx.state; const M = A.market; const head = lt(T('通行证', 'Passes'));
    if (s === 'signed-out') return head + R.signedOut();
    const bal = s === 'loading' || s === 'error' ? '' : `${R.stats([{ v: String(A.points), l: T('积分', 'Points'), on: { push: 'points-history' } }, M.active ? { v: '18', unit: T('天', 'd'), l: T('通行证剩余', 'Pass left') } : { v: T('未开通', 'Off'), l: T('城瘾30天通行证', '30-day pass'), raw: true, on: { push: 'market-membership' } }], { cols: 2 })}<div class="r2ta-gap"></div>`;
    const body = (pane) => {
      if (s === 'loading') return R.skeleton('list');
      if (s === 'error') return R.error();
      if (pane === 0) {
        if (s === 'empty') return R.empty({ seal: '证', title: T('暂无在售通行证', 'No passes on sale') });
        return R.list([{ seal: '证', rot: -4, title: T('城瘾30天通行证', '30-day pass'), sub: M.active ? T('已开通 · 剩余 18 天', 'Active · 18 days left') : T('首发价 ¥19.90', 'Launch price ¥19.90'), on: { push: 'market-membership' } }])
          + R.sec(T('通票', 'Ticket passes')) + R.list(prods().map((x) => ({ img: 'assets/' + MK_IMG[x.id], title: esc(L(x.name)), sub: `${esc(L(x.kind))} · ${T(`含 ${x.cover} 个作品`, `${x.cover} ${x.cover === 1 ? 'work' : 'works'}`)}`, value: `<b>${esc(x.price)}</b>`, on: { push: 'market-pass', params: { id: x.id } } })))
          + R.sec(T('更多', 'More')) + R.list([{ icon: 'flag', title: T('游戏主题库', 'Topic library'), on: { push: 'market-library' } }, { icon: 'qr', title: T('兑换码', 'Redeem a code'), on: { push: 'market-gift', params: { mode: 'code' } } }]);
      }
      if (pane === 1) {
        if (s === 'empty') return R.empty({ icon: 'doc', title: T('还没有通行证订单', 'No pass orders yet') });
        return R.list([['城瘾30天通行证', '30-day pass', [C.ok, T('已购买', 'Purchased')], '¥19.90', '12月2日', 'paid'], ['外滩夜行 7 日通票', 'Bund Night 7-day pass', [C.warn, T('待支付', 'Unpaid')], '¥99.00', '12月10日', 'pending'], ['河畔咖啡', 'Riverside Café', [C.warn, T('退款审核中', 'Refund in review')], '¥69.00', '11月28日', 'refunding'], ['寻宝猎人 · 4 人团', 'Treasure Hunter · group of 4', [C.idle, T('已退款', 'Refunded')], '¥268.00', '11月3日', 'refunded']]
          .map(([zh, e, d, amt, date, st]) => ({ icon: 'ticket', title: T(zh, e), sub: `${R.dot(d[0], d[1])}<span class="r2ta-kdot">·</span>${esc(fd(date))}`, value: `<b>${amt}</b>`, on: { push: 'market-pass-order', params: { no: st }, pstate: st === 'paid' ? 'normal' : st } })));
      }
      if (s === 'empty') return R.empty({ icon: 'gift', title: T('还没有礼品记录', 'No gifts yet') });
      return R.sec(T('我送出的', 'Sent')) + R.list([
        { icon: 'gift', title: T('外滩夜行 7 日通票', 'Bund Night 7-day pass'), sub: `${R.dot(C.warn, T('待领取', 'Not claimed'))}<span class="r2ta-kdot">·</span>${esc(fd('12月9日'))}`, on: { asheet: { title: T('外滩夜行 7 日通票', 'Bund Night 7-day pass'), items: [{ t: T('再次发给好友', 'Send again'), sheet: 'share' }, { t: T('撤销礼品', 'Revoke gift'), destructive: true, dialog: { title: T('撤销这份礼品？', 'Revoke this gift?'), msg: T('撤销后通行证退回给你。', 'The pass comes back to you.'), ok: T('撤销', 'Revoke'), danger: true, then: { toast: T('已撤销 · 退回给你', 'Revoked — returned to you') } } }] } } },
        { icon: 'gift', title: T('河畔咖啡', 'Riverside Café'), sub: `${R.dot(C.ok, T('已领取', 'Claimed'))}<span class="r2ta-kdot">·</span>${esc(fd('11月20日'))}`, on: { toast: T('好友已领取', 'Your friend claimed it') } },
      ]) + R.sec(T('我领取的', 'Received')) + R.list([{ icon: 'gift', title: T('城市相机通票', 'City Camera pass'), sub: `${R.dot(C.ok, T('已领取', 'Claimed'))}<span class="r2ta-kdot">·</span>${esc(fd('11月11日'))}`, on: { push: 'market-library' } }]);
    };
    return `${head}${bal}${ui.seg([T('可购买', 'Buy'), T('我的订单', 'Orders'), T('礼品', 'Gifts')], 0, 'mkt', 'segmented')}<div class="r2ta-gap s"></div>${[0, 1, 2].map((i) => ui.pane('mkt', i, body(i))).join('')}<div class="r2ta-end"></div>`;
  });
  if (mk) mk.nav = () => ({ title: '', right: [{ icon: 'qr', label: T('兑换码', 'Redeem'), on: { push: 'market-gift', params: { mode: 'code' } } }] });

  const mp = rebuild('market-pass', function (ctx) {
    const s = ctx.state;
    if (s === 'loading') return R.skeleton('detail');
    if (s === 'error') return R.error();
    if (s === 'missing-param') return R.empty({ icon: 'bag', title: T('商品已下架', 'No longer available'), action: [T('看看其他通行证', 'Other passes'), { push: 'market' }] });
    const x = prod((ctx.params || {}).id); const M = A.market;
    M.forGift = s === 'gift'; const gift = M.forGift;
    const parts = [R.hero({ img: 'assets/' + MK_IMG[x.id], kicker: `${esc(L(x.kind))}<span class="r2ta-kdot">·</span>${esc(L(x.city))}`, title: L(x.name), sub: esc(L(x.validity)), seal: '通' })];
    const inl = { unavailable: [C.idle, 'lock', T('当前设备暂不支持开通', 'Not available on this device')], requote: [C.warn, 'warn', T('报价暂不可用', 'Price unavailable right now')], checkout: [C.accent, 'ticket', T('需在活动报名中购买', 'Buy it when you sign up')] }[s];
    if (inl) parts.push(`<div class="r2ta-gap"></div>${status({ icon: inl[1], tint: inl[0], title: inl[2] })}`);
    parts.push(R.sec(T('通票', 'Pass')) + R.kv([[T('类型', 'Type'), esc(L(x.kind))], [T('城市', 'City'), esc(L(x.city))], [T('有效期', 'Valid'), esc(L(x.validity))], x.seats && /人/.test(x.seats) ? [T('包含人数', 'People'), esc(L(x.seats))] : null, [T('使用人', 'For'), gift ? T('领取礼品的好友', 'The friend who claims it') : T('你本人', 'You')]]));
    if (x.gift) parts.push(R.sec(T('给谁用', 'Who’s it for')) + ui.seg([T('自己用', 'Me'), T('送给好友', 'A friend')], gift ? 1 : 0).replace('data-seg', 'data-seg data-ta-seg="gift"') + (gift ? foot(T('好友领取后才能游玩', 'Playable once your friend claims it')) : ''));
    parts.push(R.sec(T('可游玩作品', 'Playable works'), `<span class="r2ta-muted">${x.topics.length}</span>`) + R.list(x.topics.map((t, i) => ({ icon: 'flag', title: esc(L(t)), on: { push: 'topic-detail', params: { id: 't' + ((i % 6) + 1) } } }))));
    if (s !== 'signed-out' && s !== 'unavailable') parts.push(R.sec(T('价格', 'Price')) + R.kv([[T('现金', 'Cash'), `<b class="r2ta-strong">${esc(x.price)}</b>`], x.points ? [T('积分兑换', 'Or points'), T(`${x.points} 积分`, `${x.points} points`)] : null]));
    let cta;
    if (s === 'signed-out') cta = R.btn(T('登录后购买', 'Sign in to buy'), { push: 'login' });
    else if (s === 'checkout') cta = R.btn(T('去报名', 'Go to sign-up'), { push: 'checkout', params: { id: x.id } });
    else if (s === 'unavailable') cta = R.btn(T('暂不可购买', 'Unavailable'), null, { disabled: true });
    else if (s === 'requote') cta = R.btn(T('重试', 'Try again'), { busy: '', 'busy-then': { state: 'normal' } });
    else cta = (x.points ? `<button class="r2-btn glass r2ta-pts" data-ta="pass-buy" data-ta-mode="points" data-ta-id="${x.id}">${T(`${x.points} 积分`, `${x.points} pts`)}</button>` : '') + `<button class="r2-btn primary" data-ta="pass-buy" data-ta-mode="cash" data-ta-id="${x.id}">${T('支付', 'Pay')} ${esc(x.price)}</button>`;
    return parts.join('') + `<div class="r2-cta">${cta}</div>`;
  });
  if (mp) {
    mp.nav = () => ({ title: '', clear: true });
    mp.sheets = Object.assign({}, mp.sheets, {
      giftDone: () => `<h4>${T('礼品已买好', 'Gift ready')}</h4><div class="r2ta-sheet r2ta-center"><div class="r2ta-giftart">${R.stamp('assets/fe-night.jpg', { w: 190 })}${R.seal('礼', { z: 56, rot: -8, cls: 'stamp-in r2ta-giftseal' })}</div><b class="r2-moment r2ta-mid">${T('外滩夜行 7 日通票', 'Bund Night 7-day pass')}</b><span class="r2ta-muted">${T('领取前你和好友都不能游玩', 'Neither of you can play until it’s claimed')}</span>
        <div class="r2ta-sheetcta">${R.btn(T('发给好友', 'Send to a friend'), { sheet: 'share' }, { icon: 'share' })}${R.btn(T('稍后再发', 'Later'), { dialog: { title: T('礼品还没发给好友', 'Gift not sent yet'), msg: T('离开后无法再次发送领取链接', 'You can’t resend the link after leaving'), ok: T('仍要离开', 'Leave anyway'), cancel: T('去发送', 'Send'), then: { push: 'market' } } }, { kind: 'plain' })}</div></div>`,
    });
    A.actions['pass-buy'] = (el) => {
      const x = prod(el.dataset.taId);
      if (el.dataset.taMode === 'points' && A.points < x.points) return P.openDialog({ title: T('积分不足', 'Not enough points'), msg: T(`需要 ${x.points} 积分，你现在有 ${A.points} 积分。`, `Needs ${x.points} points; you have ${A.points}.`), cancel: T('好', 'OK'), ok: T('查看积分记录', 'Points history'), then: { push: 'points-history' } });
      el.classList.add('busy'); el.textContent = '';
      const gift = A.market.forGift;
      setTimeout(() => {
        if (el.dataset.taMode === 'points') A.points -= x.points;
        if (gift) { P.openSheet('giftDone'); A.flowState('gift'); } else P.nav.push('pass-reveal', {}, 'active');
      }, 900);
    };
  }

  const STEP_NAV = (title) => ({ title, left: back() });
  const mo = rebuild('market-pass-order', function (ctx) {
    const s = ctx.state;
    const head = lt(s === 'refund-form' ? T('申请退款', 'Request refund') : T('通行证订单', 'Pass order'));
    if (s === 'loading') return head + R.skeleton('list');
    if (s === 'missing-param') return head + R.empty({ icon: 'doc', title: T('找不到这笔订单', 'Order not found'), action: [T('查看通行证', 'View passes'), { push: 'market' }] });
    if (s === 'error') return head + R.error();
    if (s === 'signed-out') return head + R.signedOut();
    if (s === 'refund-form') {
      return head + R.list([{ title: T('城瘾30天通行证', '30-day pass'), sub: T('月卡 · 30 天', 'Monthly · 30 days'), value: '<b>¥19.90</b>' }])
        + R.sec(T('退款', 'Refund')) + R.kv([[T('退款方式', 'Method'), T('整单原路退回', 'Whole order, original method')], [T('续费', 'Renewal'), T('不自动续费', 'No auto-renewal')]])
        + R.sec(T('退款原因', 'Reason')) + `<div class="field r2ta-field"><textarea class="r2ta-ta" maxlength="200" placeholder="${T('说说退款原因', 'Tell us why')}" data-ta-input="refund-reason" aria-label="${T('退款原因', 'Reason')}"></textarea><div class="hint"><span id="ta-refund-note" class="r2ta-red"></span><span id="ta-refund-count">0/200</span></div></div>`
        + R.cta(R.btn(T('提交申请', 'Submit'), { ta: 'refund-submit' }));
    }
    const st = { normal: [C.ok, T('已购买', 'Purchased')], pending: [C.warn, T('待付款', 'Unpaid')], refunding: [C.warn, T('退款审核中', 'Refund in review')], refunded: [C.idle, T('已退款', 'Refunded')], 'refund-rejected': [C.bad, T('退款未通过', 'Refund declined')] }[s] || [C.ok, T('已购买', 'Purchased')];
    const parts = [head, `<div class="r2ta-sumhead"><b>¥19.90</b><span>${T('城瘾30天通行证 · 月卡 30 天', '30-day pass · monthly')}</span>${R.dot(st[0], st[1])}</div>`];
    if (s === 'pending') parts.push(status({ icon: 'clock', tint: C.warn, title: T('14:32 后自动关闭', 'Closes in 14:32'), sub: T('关闭后需重新下单', 'You’ll need to order again') }));
    if (['refunding', 'refunded', 'refund-rejected'].includes(s)) {
      parts.push(R.sec(T('退款进度', 'Refund progress')) + `<div class="r2ta-tl">${P.c7.timeline([
        { st: 'done', t: T('提交退款申请', 'Refund requested'), meta: `<span class="r2ta-time">${esc(fd('12月10日'))}</span>` },
        { st: s === 'refunding' ? 'run' : s === 'refunded' ? 'done' : 'fail', t: s === 'refund-rejected' ? T('未通过', 'Declined') : T('平台审核', 'Review'), sub: s === 'refund-rejected' ? T('已开始游玩的通行证不支持退款', 'Passes already in use can’t be refunded') : '' },
        { st: s === 'refunded' ? 'done' : 'todo', t: T('原路退回 ¥19.90', '¥19.90 back to you'), meta: s === 'refunded' ? `<span class="r2ta-time">${esc(fd('12月11日 10:24'))}</span>` : '' },
      ])}</div>`);
    }
    const kv = [];
    if (s !== 'pending') kv.push([T('有效期至', 'Valid until'), T('2027年1月1日', 'Jan 1, 2027')], [T('支付时间', 'Paid'), esc(fd('12月2日 21:03'))]);
    kv.push([T('续费', 'Renewal'), T('不自动续费', 'No auto-renewal')], [T('订单号', 'Order no.'), 'CY2026120221', { toast: T('订单号已复制', 'Order number copied') }]);
    if (s === 'refund-rejected') kv.push([T('申请复核', 'Ask for review'), T('城瘾小助手', 'Chengyin helper'), { push: 'im-chat', params: { name: '城瘾小助手' } }]);
    parts.push(R.sec(T('订单', 'Order')) + R.kv(kv));
    if (s === 'normal') parts.push(R.note(T('购买后 24 小时内、未开始游玩可申请整单退款。', 'Within 24 hours of purchase and before you play, you can refund the whole order.'), T('退款规则', 'Refund rules')));
    if (s === 'pending') parts.push(`<div class="r2ta-gap"></div>${R.list([`<button type="button" class="r2-row tap"${at({ dialog: { title: T('取消这笔订单？', 'Cancel this order?'), ok: T('取消订单', 'Cancel order'), cancel: T('再想想', 'Not now'), danger: true, then: { back: '' } } })}><span class="r2-rt"><b class="r2ta-red">${T('取消订单', 'Cancel order')}</b></span></button>`])}`);
    let cta = '';
    if (s === 'pending') cta = R.btn(T('继续付款', 'Pay now'), { busy: '', 'busy-then': { push: 'pass-reveal', pstate: 'active' } });
    else if (s === 'normal') cta = R.btn(T('申请退款', 'Request refund'), { state: 'refund-form' }, { kind: 'tinted r2ta-wide' });
    else if (s === 'refunding') cta = R.btn(T('联系城瘾小助手', 'Contact the helper'), { push: 'im-chat', params: { name: '城瘾小助手' } }, { kind: 'tinted r2ta-wide' });
    return parts.join('') + (cta ? R.cta(cta) : '<div class="r2ta-end"></div>');
  });
  if (mo) mo.nav = (ctx) => (ctx.state === 'refund-form' ? STEP_NAV(T('申请退款', 'Request refund')) : { title: '' });

  const mm = rebuild('market-membership', function (ctx) {
    const s = ctx.state; const M = A.market;
    if (s === 'loading') return R.skeleton('detail');
    if (s === 'error') return R.error();
    if (s === 'merchant') return R.empty({ icon: 'lock', title: T('商家账号没有通行证', 'Merchant accounts have no pass'), action: [T('了解商家', 'About merchants'), { push: 'merchant-intro' }] });
    if (s === 'not-open') return R.empty({ seal: '证', title: T('通行证暂未开放', 'Passes aren’t open yet'), sub: T('开放后会通知你', 'We’ll let you know') });
    const active = s === 'active';
    const plans = [{ code: 'MONTH', t: T('月卡', 'Monthly'), price: '¥19.90', line: T('30 天 · 首发价', '30 days · launch price') }, { code: 'YEAR', t: T('年卡', 'Yearly'), price: '¥168.00', line: T('365 天', '365 days'), best: true }];
    const sel = plans.find((x) => x.code === M.plan) || plans[0];
    const hero = `<header class="r2-hero"><div class="r2-hero-art"><span class="r2ta-keystamp"><span class="ticketing-a-gk r2ta-gk" aria-hidden="true"></span></span>${active ? R.seal('证', { z: 54, rot: -7, cls: 'r2-hero-seal stamp-in' }) : ''}</div>
      <span class="r2-kick">${active ? R.dot(C.ok, T('已开通', 'Active')) : R.dot(C.idle, T('未开通', 'Not active'))}</span><h1 class="r2-moment" data-hero-title>${T('城瘾30天通行证', 'Chengyin 30-day pass')}</h1><p class="r2-hero-sub">${active ? esc(fd(T('有效期至 12月29日', 'Valid until 12月29日'))) : T('主题库里的城市定向随时开玩', 'Play any orienteering topic in the library')}</p></header>`;
    const parts = [hero];
    if (active) parts.push(`<div class="r2ta-gap"></div>${R.stats([{ v: '18', unit: T('天', 'd'), l: T('剩余', 'Left') }, { v: '12', l: T('可玩主题', 'Topics') }, { v: '1', unit: T('人', ''), l: T('可带同行', 'Guest') }], { cols: 3 })}<div class="r2ta-barw">${R.bar(18, 30)}</div>`);
    parts.push(R.sec(active ? T('续买', 'Extend') : T('选择方案', 'Choose a plan')) + R.list(plans.map((x) => pickRow({ sel: x.code === M.plan, title: `${x.t}${x.best ? ` <span class="r2ta-best">${T('最划算', 'Best value')}</span>` : ''}`, sub: x.line, value: `<b>${x.price}</b>`, attrs: ` data-ta="plan" data-ta-code="${x.code}"` }))));
    parts.push(R.sec(T('包含', 'Includes')) + R.kv([[T('有效期', 'Valid'), M.plan === 'MONTH' ? T('30 天', '30 days') : T('365 天', '365 days')], [T('可玩主题', 'Topics'), T('12 个主题', '12 topics'), { push: 'market-library' }], [T('适用范围', 'Who'), T('本人及同行 1 人', 'You + 1 guest')], [T('续费', 'Renewal'), T('不自动续费', 'No auto-renewal')], [T('退款', 'Refunds'), T('整单退款', 'Whole order')]]));
    parts.push(`<div class="r2-cta r2ta-col"><button class="ticketing-a-consent r2ta-agree" data-ta="agree" role="checkbox" aria-checked="${M.agreed}"><span class="ticketing-a-radio${M.agreed ? ' on' : ''}"></span>${T('已阅读购买须知：不自动续费、整单退款', 'I’ve read the terms: no auto-renewal, whole-order refunds')}</button><button class="r2-btn primary" data-ta="member-buy">${active ? T('续买', 'Extend') : T('开通', 'Get pass')} · ${sel.price}</button></div>`);
    return parts.join('');
  });
  if (mm) mm.nav = () => ({ title: '', clear: true });

  const LIB = [
    { id: 't1', title: '外滩夜行计划', kind: 1, free: true, data: ['城市探索 · 5 个节点', 'City exploring · 5 stops'], img: 'fe-night.jpg' },
    { id: 't2', title: '苏州河胶片计划', kind: 2, free: true, data: ['拍照 · 4 个镜头', 'Photo · 4 shots'], img: 'shanghai-slice.jpg' },
    { id: 't3', title: '高温末日逃生', kind: 1, free: false, data: ['生存逃脱 · 6 小时', 'Escape · 6 h'], img: 'heat-escape.jpg' },
    { id: 't1', title: '街头寻味猎人', kind: 2, free: true, data: ['美食 · 4 小时', 'Food · 4 h'], img: 'flavor-tour.jpg' },
  ];
  const ml = rebuild('market-library', function (ctx) {
    const s = ctx.state; const M = A.market;
    const head = `${lt(T('游戏主题库', 'Topic library'))}${ui.seg([T('全部', 'All'), T('城市定向', 'Orienteering'), T('自由探索', 'Free explore')], M.kind, 'lib', 'segmented')}<div class="r2ta-gap s"></div>`;
    if (s === 'loading') return head + R.skeleton('cards');
    if (s === 'error') return head + R.error({ title: T('主题库暂未加载', 'Library didn’t load') });
    const cards = (k) => {
      const l = s === 'empty' ? [] : LIB.filter((x) => !k || x.kind === k);
      if (!l.length) return R.empty({ icon: 'flag', title: T('这一类还没有主题', 'Nothing here yet') });
      return `<div class="r2ta-grid">${l.map((x) => `<button type="button" class="r2ta-gcard"${at({ push: 'topic-detail', params: { id: x.id } })}>${R.stamp('assets/' + x.img)}<b>${esc(L(x.title))}</b><span>${T(x.data[0], x.data[1])}</span>${x.free ? R.dot(C.ok, T('¥0 可玩', 'Free to play')) : R.dot(C.idle, T('需通行证', 'Needs a pass'))}</button>`).join('')}</div>`;
    };
    return head + [0, 1, 2].map((k) => ui.pane('lib', k, cards(k), M.kind)).join('') + '<div class="r2ta-end"></div>';
  });
  if (ml) ml.nav = () => ({ title: '' });

  const mg = rebuild('market-gift', function (ctx) {
    const s = ctx.state; const code = s === 'code' || (ctx.params || {}).mode === 'code';
    if (s === 'missing-param') return R.empty({ icon: 'link', title: T('链接已失效', 'This link has expired'), action: [T('去通行证', 'View passes'), { push: 'market' }] });
    if (code) {
      if (s === 'failed') return R.empty({ icon: 'warn', title: T('兑换码无效或已使用', 'Invalid or used code'), action: [T('重新输入', 'Try another'), { state: 'code' }] });
      if (s === 'claimed') return `<div class="r2ta-moment">${R.seal('兑', { z: 88, rot: -8, cls: 'stamp-in' })}<h1 class="r2-moment">${T('兑换成功', 'Redeemed')}</h1><p class="r2ta-sub">${T('通行证已放入你的账户', 'The pass is in your account')}</p></div>${R.cta(R.btn(T('去玩', 'Play'), { push: 'market-library' }))}`;
      return `<div class="r2ta-moment"><span class="r2ta-bigic">${I('qr', 40)}</span><h1 class="r2-moment">${T('输入兑换码', 'Enter a code')}</h1></div><div class="r2-list r2ta-box"><input class="r2ta-in r2ta-codein" placeholder="CY········" maxlength="64" data-ta-input="code" aria-label="${T('兑换码', 'Code')}" autocapitalize="characters"></div>${R.cta(`<button class="r2-btn primary" data-ta="gift-claim" data-ta-mode="code" aria-disabled="true" style="opacity:.45">${T('兑换', 'Redeem')}</button>`)}`;
    }
    if (s === 'failed') return R.empty({ icon: 'clock', title: T('礼品领取码已过期', 'This gift link expired'), sub: T('请好友重新发送', 'Ask your friend to resend it'), action: [T('去通行证', 'View passes'), { push: 'market' }] });
    const claimed = s === 'claimed';
    return `<div class="r2ta-moment"><div class="r2ta-giftart">${R.stamp('assets/fe-night.jpg', { w: 210 })}${R.seal(claimed ? '领' : '礼', { z: 60, rot: -8, cls: 'r2ta-giftseal' + (claimed ? ' stamp-in' : '') })}</div><span class="r2-kick">${T('来自 阿柚', 'From Ayou')}</span><h1 class="r2-moment">${claimed ? T('已领取', 'Claimed') : T('好友送你一份通行证', 'A pass from a friend')}</h1></div>
      ${s === 'unknown' ? status({ icon: 'clock', tint: C.warn, title: T('结果确认中', 'Still confirming'), sub: T('再点一次看看', 'Tap again to check') }) + '<div class="r2ta-gap s"></div>' : ''}
      ${R.kv([[T('通行证', 'Pass'), T('外滩夜行 7 日通票', 'Bund Night 7-day pass')], [T('有效期', 'Valid'), T('首次游玩起 7 天', '7 days from first play')], [T('来自', 'From'), T('阿柚', 'Ayou'), { push: 'friend-profile', params: { id: 'u1' } }]])}
      ${R.cta(claimed ? R.btn(T('查看', 'View'), { push: 'market-pass-order', params: { no: 'gift' } }) : R.btn(T('领取', 'Claim'), { ta: 'gift-claim' }))}`;
  });
  if (mg) {
    mg.nav = (ctx) => ({ title: ctx.state === 'code' || (ctx.params || {}).mode === 'code' ? T('兑换码', 'Redeem') : T('领取礼品', 'Claim gift') });
    A.actions['input:code'] = (el) => { const r = el.closest('.screen'); const b = r && r.querySelector('[data-ta="gift-claim"]'); if (!b) return; const ok = !!el.value.trim(); b.setAttribute('aria-disabled', String(!ok)); b.style.opacity = ok ? '' : '.45'; };
    A.actions['gift-claim'] = (el) => {
      if (el.getAttribute('aria-disabled') === 'true') return P.toast(T('请输入兑换码', 'Enter a code'));
      const r = el.closest('.screen'); const inp = r && r.querySelector('.r2ta-codein');
      const v = ((inp && inp.value) || '').trim().toUpperCase();
      el.classList.add('busy'); el.textContent = '';
      setTimeout(() => {
        const isCode = el.dataset.taMode === 'code';
        A.flowState(isCode ? (/^CY/.test(v) ? 'claimed' : 'failed') : 'claimed');
        P.toast(isCode ? (/^CY/.test(v) ? T('兑换成功', 'Redeemed') : T('兑换码无效', 'Invalid code')) : T('领取成功', 'Claimed'));
      }, 900);
    };
  }

  const prv = rebuild('pass-reveal', function (ctx) {
    const s = ctx.state;
    if (s === 'merchant') return R.empty({ icon: 'lock', title: T('商家账号没有通行证', 'Merchant accounts have no pass'), action: [T('了解商家', 'About merchants'), { push: 'merchant-intro' }] });
    const c = s === 'active'
      ? { eb: T('通行证 · 已开通', 'Pass · active'), h: T('12 个主题，全部可玩', 'All 12 topics, open'), p: fd(T('有效期至 12月29日', 'Valid until 12月29日')), btn: T('进入主题库', 'Open the library'), go: { push: 'market-library' } }
      : { eb: T('通 行 证', 'P A S S'), h: T('赢取你的钥匙', 'Win your key'), p: T('主题库里的城市定向随时开玩', 'Play any orienteering topic, any time'), btn: T('开始', 'Start'), go: { push: 'market-membership' } };
    const frame = `assets/ticketing-a/key/${s === 'active' ? 'idle' : 'intro'}-00.webp`;
    return `<div class="ticketing-a-ky r2ta-ky"><div class="stage" aria-hidden="true"><img src="${frame}" alt=""></div><div class="grad" aria-hidden="true"></div>
      <button class="skip" data-ta="ky-skip">${T('跳过', 'Skip')}</button>
      <div class="txt"><span class="eb in">${R.seal('钥', { z: 40, rot: -6 })}<em>${c.eb}</em></span><span class="h in r2-moment">${c.h}</span><span class="p in">${c.p}</span><button class="go in r2-btn primary"${at(c.go)}>${c.btn}</button></div></div>`;
  });
  if (prv) prv.nav = (ctx) => (ctx.state === 'merchant' ? { title: T('通行证', 'Pass') } : { title: '', clear: true });

  /* ============================== official-inbox / -mine / -organizer (S) ============================== */
  const INV = [
    { id: 'p1', title: '外滩夜行档案', city: '上海', role: 'CO_ORGANIZER', g: '协', roleLabel: '协办方', status: 'INVITED', statusLabel: '待你确认', c: C.warn, scope: '本场整体职责', window: '12月1日 09:00 — 12月31日 22:00', capacity: '2', summary: '沿外滩负责夜间接待与集合点签到。', paused: '' },
    { id: 'p2', title: '苏州河胶片计划', city: '全国', role: 'FULFILLMENT_MERCHANT', g: '商', roleLabel: '商家履约', status: 'ACCEPTED', statusLabel: '已接受', c: C.ok, scope: '指定节点职责', window: '未限定服务时段', capacity: '', summary: '在指定节点提供到店履约。', paused: true },
    { id: 'p3', title: '城市相机 · 秋日限定', city: '上海', role: 'ORGANIZER', g: '主', roleLabel: '主办方', status: 'ACTIVE', statusLabel: '履约中', c: C.live, scope: '本场整体职责', window: '10月1日 10:00 — 11月15日 18:00', capacity: '', summary: '', paused: '' },
  ];
  const kvl = (k, v) => `<div class="r2ta-kvl"><span>${esc(k)}</span><b>${v}</b></div>`;
  function inviteCard(it, mode) {
    const busy = mode === 'submitting' && it.id === 'p1';
    const err = mode === 'action-error' && it.id === 'p1';
    const invited = it.status === 'INVITED';
    const organizer = it.role === 'ORGANIZER';
    let acts;
    if (invited) acts = `<div class="r2ta-acts"><button class="r2-btn tinted${busy ? ' busy' : ''}" data-oi="decline" data-id="${it.id}"${busy ? ' disabled' : ''}>${busy ? '' : T('拒绝', 'Decline')}</button><button class="r2-btn primary${busy ? ' busy' : ''}" data-oi="accept" data-id="${it.id}"${busy ? ' disabled' : ''}>${busy ? '' : T('接受职责', 'Accept')}</button></div>`;
    else if (organizer) acts = `<p class="r2ta-cardfoot">${T('转交主办需先邀请对方接受', 'To hand over, invite the new host first')}</p>`;
    else acts = rowBtn(T('退出本场职责', 'Leave this role'), ` data-oi="withdraw" data-id="${it.id}"`, { cls: 'red' });
    return `<div class="r2-list r2ta-card">
      ${R.row({ seal: it.g, rot: -4, title: esc(L(it.title)), sub: `${esc(L(it.city))} · ${esc(L(it.roleLabel))}`, value: R.dot(it.c, L(it.statusLabel), { live: it.status === 'ACTIVE' }) })}
      <div class="r2ta-kvs">${kvl(T('职责', 'Scope'), esc(L(it.scope)))}${kvl(T('时段', 'When'), esc(fd(L(it.window))))}${it.capacity ? kvl(T('承接名额', 'Capacity'), it.capacity) : ''}</div>
      ${it.paused ? `<div class="r2ta-cardline">${R.dot(C.warn, T('本场已暂停 · 以主办通知为准', 'Paused · follow the host’s notice'))}</div>` : ''}
      ${it.summary ? `<p class="r2ta-cardfoot">${esc(L(it.summary))}</p>` : ''}
      ${err ? `<div class="r2ta-cardline">${R.dot(C.bad, T('这次操作没有完成', 'That didn’t go through'))}<button class="r2ta-linkb" data-oi="retry" data-id="${it.id}">${T('重试', 'Retry')}</button></div>` : ''}
      ${acts}</div>`;
  }
  const oi = rebuild('official-inbox', function (ctx) {
    const s = ctx.state;
    if (s === 'loading') return R.skeleton('list');
    if (s === 'error') return R.error({ title: T('邀约加载失败', 'Couldn’t load invitations') });
    if (s === 'empty') return R.empty({ seal: '约', title: T('暂无待处理的活动职责', 'No event roles to handle') });
    if (s === 'signed-out') return R.signedOut();
    const list = (s === 'submitting' || s === 'action-error' ? INV.slice(0, 1) : INV).map((it) => inviteCard(it, s)).join('<div class="r2ta-gap s"></div>');
    return `${s === 'refreshing' ? live(T('正在同步最新邀约', 'Syncing invitations')) : ''}${list}${R.note(T('主办方：对整场活动负责，发布、暂停和恢复由主办操作。\n协办方：与主办方共同承办本场活动，按职责范围履约。\n商家履约：以商家身份在指定范围和时段内提供履约服务。', 'Organizer: owns the whole event and publishes, pauses or resumes it.\nCo-organizer: runs the event with the organizer within the agreed scope.\nMerchant: serves players in-store within the assigned scope and hours.'), T('角色说明', 'About roles'))}<div class="r2ta-end"></div>`;
  });
  if (oi) oi.nav = () => ({ title: T('官方活动邀约', 'Event invitations') });

  const CASTS = [
    { title: '夜行集合提醒', mode: '立即发送', aud: '已报名玩家', st: '已发送', c: C.ok, stats: [['128', '站内入库', 'In-app'], ['40', '渠道受理', 'Accepted'], ['3', '明确拒绝', 'Refused']], more: [['12', '未提交', 'Not sent'], ['6', '可恢复', 'Recoverable'], ['1', '结果不明', 'Unknown'], ['0', '历史待核', 'To review'], ['2', '频控未发', 'Rate-limited']], recover: true },
    { title: '胶片计划开场', mode: '定时发送', aud: '关注用户', st: '待发送', c: C.warn, stats: [['0', '站内触达', 'Reached']], more: [], recover: false },
  ];
  const om = rebuild('official-mine', function (ctx) {
    const s = ctx.state;
    if (s === 'loading') return R.skeleton('list');
    if (s === 'no-permission') return R.noPerm(T('无官方发布权限', 'No official publishing access'));
    if (s === 'error') return R.error({ title: T('发布记录加载失败', 'Couldn’t load your posts') });
    if (s === 'empty') return R.empty({ seal: '发', title: T('还没有发布记录', 'Nothing published yet'), action: [T('发布活动', 'Publish an event'), { push: 'publish-activity' }] });
    const ev = R.list([
      { img: 'assets/fe-night.jpg', title: L('外滩夜行档案'), sub: `${L('上海')} · ${L('城市探索')}`, value: R.dot(C.live, L('报名中'), { live: true }), on: { push: 'official-detail', params: { id: 'oe1' } } },
      { icon: 'gear', title: T('主办控制台', 'Host console'), sub: T('发布 · 暂停 · 恢复', 'Publish · pause · resume'), on: { push: 'official-organizer', params: { id: 'oe1' } } },
      { img: 'assets/shanghai-slice.jpg', title: L('苏州河胶片计划'), sub: L('全国'), value: R.dot(C.idle, L('草稿')), on: { push: 'official-detail', params: { id: 'oe2' } } },
    ]);
    const cast = (c, i) => {
      const all = s === 'stats' && i === 0;
      const st = all ? c.stats.concat(c.more) : c.stats;
      return `<div class="r2-list r2ta-card">${R.row({ icon: 'megaphone', title: esc(L(c.title)), sub: `${esc(L(c.mode))} · ${T('发给', 'to')} ${esc(L(c.aud))}`, value: R.dot(c.c, L(c.st)) })}
        <div class="r2ta-cardstats">${R.stats(st.map((x) => ({ v: x[0], l: T(x[1], x[2]) })), { cols: Math.min(3, st.length) })}</div>
        ${c.more.length && !all ? R.note(T('站内已入库 128 · 订阅渠道受理 40 · 明确拒绝 3 · 未提交 12 · 可恢复 6 · 结果不明 1 · 历史待核 0 · 频控未发 2。\n触达不代表已读。', 'In-app 128 · accepted 40 · refused 3 · not sent 12 · recoverable 6 · unknown 1 · to review 0 · rate-limited 2.\nReached doesn’t mean read.'), T('全部触达数据', 'All delivery numbers')) : all ? `<p class="r2ta-cardfoot">${T('触达不代表已读', 'Reached doesn’t mean read')}</p>` : ''}
        ${c.recover ? rowBtn(T('安全恢复原投递', 'Safely resend to original recipients'), ` data-om="recover" data-i="${i}"`, { icon: 'refresh' }) : ''}
        ${c.recover && s === 'recover-error' ? `<div class="r2ta-cardline">${R.dot(C.bad, T('这次恢复没有完成', 'The resend didn’t finish'))}</div>` : ''}</div>`;
    };
    return `${s === 'refreshing' ? live(T('正在更新发布记录', 'Updating')) : ''}${R.sec(T('我发起的活动', 'My events'), '<span class="r2ta-muted">2</span>')}${ev}${R.sec(T('我发的通知', 'My notices'), '<span class="r2ta-muted">2</span>')}${CASTS.map(cast).join('<div class="r2ta-gap s"></div>')}<div class="r2ta-end"></div>`;
  });
  if (om) om.nav = () => ({ title: T('我发布的', 'Published') });

  const PAUSE = [
    ['reason', ['暂停原因', 'Reason'], [['天气或安全原因', 'Weather or safety'], ['场地或合作商家临时不可用', 'Venue or partner unavailable'], ['活动内容或任务需要修正', 'Content or tasks need fixing']]],
    ['impactScope', ['影响范围', 'Who’s affected'], [['全部已报名玩家', 'Everyone signed up'], ['部分节点或任务', 'Some stops or tasks'], ['尚未报名的玩家', 'Players not signed up yet']]],
    ['alternativePlan', ['替代方案', 'Plan B'], [['恢复后按原计划继续', 'Continue as planned'], ['改期，时间另行通知', 'Reschedule later'], ['暂无替代方案', 'No plan B yet']]],
    ['notificationPlan', ['通知策略', 'Notice'], [['站内通知全部已报名玩家', 'Notify everyone in-app'], ['主办方另行发布公告', 'Host posts a notice'], ['影响较小，暂不单独通知', 'Minor — no separate notice']]],
  ];
  const oo = rebuild('official-organizer', function (ctx) {
    const s = ctx.state;
    if (s === 'loading') return R.skeleton('list');
    if (s === 'missing') return R.empty({ icon: 'link', title: T('链接已失效', 'This link has expired'), action: [T('看看我发布的', 'My published events'), { back: '' }] });
    if (s === 'denied') return R.noPerm(T('只有本场主办方可以使用控制台', 'Only this event’s host can use the console'));
    if (s === 'error') return R.error({ title: T('控制台加载失败', 'Console didn’t load'), action: [T('重试', 'Try again'), { state: 'ready' }] });
    if (s === 'account') return R.error({ icon: 'person', title: T('账号状态已变化', 'Your account changed'), sub: T('重新加载后再操作', 'Reload to continue'), action: [T('重新加载', 'Reload'), { state: 'ready' }] });
    const paused = s === 'paused'; const published = paused || s === 'success';
    const parts = [R.list([{ img: 'assets/fe-night.jpg', title: L('外滩夜行档案'), sub: paused ? T('已暂停 · 天气或安全原因', 'Paused · weather or safety') : published ? T('已排期', 'Scheduled') : T('草稿', 'Draft'), value: R.dot(paused ? C.warn : C.ok, paused ? T('已暂停', 'Paused') : T('正常运行', 'Running')), on: { push: 'official-detail', params: { id: 'oe1' } } }])];
    if (s === 'recovery') parts.push(R.sec(T('发布结果待确认', 'Publish result pending')) + R.list([
      { icon: 'search', title: T('查询原请求', 'Check the request'), on: { oo: 'query' } }, { icon: 'refresh', title: T('按原输入重试', 'Retry with the same input'), on: { oo: 'retry-cmd' } },
      { icon: 'copy', title: T('复制请求号', 'Copy request ID'), on: { toast: T('请求号已复制', 'Request ID copied') } }, { icon: 'xmark', tint: C.bad, title: `<span class="r2ta-red">${T('终止尚未执行的请求', 'Stop the pending request')}</span>`, on: { oo: 'cancel-cmd' } },
    ]) + R.note(T('输入已保留。终止只针对未执行的原请求；已经提交的业务不会撤销。', 'Your input is kept. Stopping only affects a request that hasn’t run.'), T('说明', 'Details')));
    if (s === 'success') parts.push(`<div class="r2ta-gap"></div>${status({ icon: 'check', tint: C.ok, title: T('活动已发布', 'Event published'), sub: T('已按平台最新记录刷新', 'Refreshed from the latest record') })}`);
    const check = s === 'blocked' ? [{ icon: 'warn', tint: C.bad, title: T('发布检查未通过', 'Publish check failed'), sub: T('缺少任务', 'No tasks yet') }]
      : s === 'unknown' ? [{ icon: 'info', tint: C.idle, title: T('检查结果加载失败', "Couldn't load the check result"), sub: T('刷新后再操作', 'Refresh, then try again') }]
        : published ? [{ icon: 'check', tint: C.ok, title: T('活动已发布', 'Published'), sub: T('只有草稿需要发布', 'Only drafts need publishing') }]
          : [{ icon: 'check', tint: C.ok, title: T('发布检查已通过', 'Publish check passed'), sub: T('发布后对报名可见', 'Visible for sign-up once published') }];
    const dis = s === 'blocked' || s === 'unknown' || published;
    parts.push(R.sec(T('发布', 'Publish')) + R.list(check.concat([`<button type="button" class="r2ta-rowbtn acc${s === 'submitting' ? ' busy' : ''}" data-oo="schedule"${dis ? ' disabled aria-disabled="true"' : ''}>${I('send', 18)}<span>${s === 'submitting' ? '' : T('发布活动', 'Publish event')}</span></button>`])));
    if (paused) {
      parts.push(R.sec(T('恢复', 'Resume')) + `<div class="r2-list r2ta-box"><textarea id="oo-resume" class="r2ta-ta" maxlength="200" placeholder="${T('风险处理说明（必填）', 'How the risk was handled (required)')}" aria-label="${T('风险处理说明', 'Risk handling note')}"></textarea></div><div class="r2ta-gap s"></div>` + R.list([rowBtn(T('恢复活动', 'Resume event'), ' data-oo="resume"', { cls: 'acc', icon: 'play' })]));
    } else {
      parts.push(R.sec(T('暂停', 'Pause')) + PAUSE.map(([key, label, presets]) => `<div class="r2-list r2ta-pf"><span class="r2ta-pfl">${tr(label)}</span><div class="r2ta-chips">${presets.map((x) => `<button type="button" class="r2ta-chip" data-oo-key="${key}" data-oo-preset="${esc(x[0])}">${esc(tr(x))}</button>`).join('')}</div><textarea class="r2ta-ta sm" data-oo-extra="${key}" maxlength="200" placeholder="${T('补充说明', 'Add a note')}" aria-label="${esc(tr(label))}"></textarea></div>`).join('<div class="r2ta-gap xs"></div>')
        + (s === 'form-error' ? `<div class="r2ta-gap s"></div>${status({ icon: 'warn', tint: C.bad, title: T('还不能提交', 'Can’t submit yet'), sub: T('四项都要选一项或写几句', 'Pick or write something for all four') })}` : '')
        + `<div class="r2ta-gap s"></div>${R.list([rowBtn(T('暂停活动', 'Pause event'), ' data-oo="pause"', { cls: 'red', icon: 'pause' })])}`);
    }
    parts.push(R.sec(T('联络与签到', 'Contact and check-in')) + R.kv([[T('主办值班', 'On duty'), T('活动当天', 'Event day')], [T('签到窗口', 'Window'), T('尚未配置', 'Not set')]])
      + `<div class="r2ta-gap s"></div><div class="r2-list r2ta-box"><input class="r2ta-in" aria-label="${T('完整签到码', 'Full check-in code')}" placeholder="${T('完整签到码（不是号码布）', 'Full check-in code (not the bib)')}"></div><div class="r2ta-gap s"></div>`
      + R.list([{ icon: 'qr', title: T('扫描候选码', 'Scan a code'), on: { sheet: 'privacy' } }, { icon: 'check', title: T('核验到场签到', 'Verify check-in'), on: { toast: T('请使用完整的本场签到码', 'Use this event’s full check-in code') } }, { icon: 'doc', title: T('保存联系与签到配置', 'Save contact and check-in'), on: { toast: T('已保存联系与签到配置', 'Saved') } }])
      + R.note(T('拨号不代表已接听或救援已受理；不上传你的位置。保险不是参与必要条件。\n保存即确认以上岗位电话可公开，并负责其有效性。', 'Dialling doesn’t mean the call was answered or help is on the way; your location isn’t uploaded. Insurance isn’t required to take part.\nSaving confirms these duty numbers can be public and that you keep them valid.'), T('联络说明', 'About contact')));
    return parts.join('') + '<div class="r2ta-end"></div>';
  });
  if (oo) {
    oo.nav = () => ({ title: T('主办控制台', 'Host console') });
    oo.sheets = Object.assign({}, oo.sheets, {
      privacy: () => `<h4>${T('隐私保护', 'Privacy')}</h4><div class="r2ta-sheet">${R.list([{ icon: 'shield', title: T('仅在使用对应功能时收集必要信息', 'Only what this feature needs') }, { icon: 'gear', title: T('可在设置中撤回授权', 'Withdraw any time in Settings') }])}${R.list([{ icon: 'doc', title: T('用户服务协议', 'Terms of service'), on: { push: 'legal' } }, { icon: 'doc', title: T('隐私保护指引', 'Privacy policy'), on: { push: 'legal' } }]).replace('class="r2-list"', 'class="r2-list r2ta-mt"')}
        <div class="r2ta-sheetcta">${R.btn(T('同意并继续', 'Agree and continue'), { toast: T('已同意并继续', 'Agreed'), close: '' })}${R.btn(T('暂不同意', 'Not now'), { close: '' }, { kind: 'plain' })}</div></div>`,
    });
  }

  /* ============================== participation-list / -detail ============================== */
  const REC_SEAL = { c96: '圣', 'c-peak': '峰', 'c-ark': '舟' };
  const recs = () => A.records || [];
  const rec = (id) => recs().find((x) => x.id === id) || recs()[0];
  const PL = { open: 'c96' };
  document.addEventListener('click', (e) => { const c = e.target.closest && e.target.closest('[data-cy]'); if (c) PL.open = c.dataset.cy; }, true);
  const pl = rebuild('participation-list', function (ctx) {
    const s = ctx.state;
    if (s === 'signed-out') return R.signedOut();
    const tabs = ui.seg([T('全部', 'All'), T('未开始', 'Upcoming'), T('进行中', 'Live'), T('已完成', 'Done')], s === 'filter-empty' ? 1 : 0, 'cy', 'segmented');
    if (s === 'loading') return tabs + R.skeleton('list');
    if (s === 'error') return tabs + R.error({ title: T('参与记录没能打开', 'Couldn’t load your events') });
    const none = R.empty({ seal: '参', title: T('暂无参与记录', 'Nothing here yet'), action: [T('看看活动', 'Browse events'), { push: 'activity-list' }] });
    if (s === 'empty') return tabs + none;
    if (s === 'filter-empty') return tabs + R.empty({ seal: '参', title: T('这一类暂无记录', 'Nothing in this filter') });
    const row = (r) => `<button type="button" class="r2-row tap r2ta-rec" data-cy="${esc(r.id)}" data-sheet="detail"><img class="r2-lead img r2ta-cover" src="assets/${esc(r.img)}" alt=""><span class="r2-rt"><b>${esc(L(r.name))}</b><span>${esc(L(r.type))}${r.date ? ' · ' + esc(r.date) : ''}</span><span class="r2ta-sub2">${R.dot(C.ok, L(r.state))}</span></span><span class="r2-chev">${I('chev', 14)}</span></button>`;
    const list = (tab) => { const rows = recs().filter((r) => !tab || r.tab === tab); return rows.length ? R.list(rows.map(row)) : R.empty({ seal: '参', title: T('这一类暂无记录', 'Nothing in this filter') }); };
    return `${s === 'refreshing' ? live(T('正在更新参与记录', 'Updating')) : ''}${tabs}<div class="r2ta-gap s"></div>${[0, 1, 2, 3].map((t) => ui.pane('cy', t, list(t))).join('')}<div class="r2ta-end"></div>`;
  });
  if (pl) {
    pl.nav = () => ({ title: T('我的参与', 'My events') });
    pl.sheets = Object.assign({}, pl.sheets, {
      detail: () => { const r = rec(PL.open); return { tall: false, html: `<h4>${T('参与详情', 'Event')}</h4><div class="r2ta-sheet"><div class="r2ta-recsh">${R.stamp('assets/' + r.img, { w: 120, cls: 'sq' })}<div><span class="r2-kick">${R.dot(C.ok, L(r.state))}<span class="r2ta-kdot">·</span>${esc(L(r.type))}</span><b class="r2-moment r2ta-mid">${esc(L(r.name))}</b><span class="r2ta-muted">${esc(L(r.addr))}</span></div></div>
        ${R.list([{ icon: 'ticket', title: T('报名凭证', 'Entry pass'), on: { push: 'ticket-wallet', params: { focusId: r.id } } }, { icon: 'doc', title: T('完整详情', 'Full details'), on: { push: 'participation-detail', params: { id: r.id } } }, { icon: 'person', title: T('我的角色卡', 'My character'), on: { push: 'character' } }])}</div>` }; },
    });
  }

  const pd = rebuild('participation-detail', function (ctx) {
    const s0 = ctx.state; const s = s0 === 'normal' ? 'completed' : s0;
    if (s === 'missing-param') return R.empty({ icon: 'link', title: T('链接已失效', 'This link has expired'), action: [T('我的参与', 'My events'), { push: 'participation-list' }] });
    if (s === 'loading') return R.skeleton('detail');
    if (s === 'error') return R.error({ title: T('参与详情没能打开', 'Couldn’t open this event') });
    if (s === 'cancelled') return R.empty({ seal: '退', title: T('已取消报名', 'Sign-up cancelled'), sub: T('¥39 将在 1–3 个工作日退回', '¥39 back in 1–3 business days'), action: [T('查看订单', 'View order'), { push: 'order-detail', params: { id: 'o1' } }] });
    const r = rec((ctx.params || {}).id);
    const done = s === 'completed' || s === 'links' || s === 'entry-error' || s === 'host';
    const st = s === 'soon' ? [C.warn, T('还剩 2 天', '2 days to go')] : s === 'cancel' ? [C.idle, T('未开始', 'Upcoming')] : s === 'modify' ? [C.bad, T('需修改', 'Needs changes')] : [C.ok, L(r.state)];
    const parts = [R.hero({ img: 'assets/' + r.img, kicker: `${R.dot(st[0], st[1])}<span class="r2ta-kdot">·</span>${esc(L(r.type))}`, title: L(r.name), sub: esc(L(r.addr)), seal: REC_SEAL[r.id] || '印' })];
    if (s === 'modify') parts.push(`<div class="r2ta-gap"></div>${status({ icon: 'warn', tint: C.bad, title: T('报名信息需修改', 'Your sign-up needs changes'), sub: T('主办方退回了报名', 'The host sent it back') })}`);
    if (done) {
      parts.push(`<div class="r2ta-gap"></div>${R.stats([{ v: '1:48', l: T('用时', 'Time'), raw: true }, { v: '12', l: T('全场名次', 'Rank') }, { v: '5', l: T('印章', 'Seals') }], { cols: 3 })}`);
      parts.push(R.sec(T('角色与成绩', 'Character and score')) + R.list([{ seal: '侦', rot: -4, title: T('夜行侦探', 'Night detective'), sub: T('本场角色', 'Your role'), on: { push: 'character' } }, { icon: 'flag', title: T('定向成绩', 'Orienteering score'), on: { push: 'orient-score' } }].concat(s === 'links' ? [{ icon: 'compass', title: T('自由探索权益', 'Free-explore access'), on: { push: 'free-explore' } }] : [])));
      if (s === 'entry-error') parts.push(`<div class="r2ta-gap s"></div>${status({ icon: 'warn', tint: C.bad, title: T('角色卡与成绩暂不可用', 'Character and score unavailable'), value: T('重新加载', 'Reload'), on: { state: 'completed' } })}`);
    }
    if (r.desc) {
      const stops = [['静安嘉里中心北二门', 'JAKC North Gate 2'], ['Assemble', 'Assemble'], ['静安寺久光步行街', 'Jing’an Temple Jiuguang Walk'], ['愚园路', 'Yuyuan Road'], ['CP 静安东门', 'CP Jing’an East Gate']];
      parts.push(R.sec(T('路线', 'Route'), `<span class="r2ta-muted">${done ? '5/5' : '0/5'}</span>`) + `<div class="r2ta-tl">${P.c7.timeline(stops.map((x, i) => ({ st: done ? 'done' : 'todo', t: tr(x), sub: i === 0 ? T('起点', 'Start') : i === stops.length - 1 ? T('终点', 'Finish') : '' })), { numbers: true })}</div>`
        + `<div class="r2ta-gap s"></div>${R.list([{ icon: 'gift', tint: 'var(--r2-gold)', title: T('集齐 5 棵圣诞树兑换千元礼品', 'Find all 5 trees for a ¥1,000 gift'), sub: T('不透露具体位置', 'Locations are secret') }])}`);
    }
    const self = [];
    if (!done) {
      self.push({ icon: 'qr', title: T('出示核销码', 'Show entry code'), sub: T('工作人员扫码签到', 'Staff scan to check you in'), on: { sheet: 'pd-code' } });
      self.push({ icon: 'camera', title: T('扫场地码', 'Scan the venue code'), sub: T('GPS 不准时用', 'When GPS is off'), on: { sheet: 'pd-scan' } });
      self.push({ icon: 'pencil', title: T('修改报名信息', 'Edit sign-up'), sub: T('参与人、手机号、场次', 'Guest, phone, session'), on: { sheet: 'pd-edit' } });
    }
    self.push({ icon: 'bubble', title: T('联系客服', 'Contact support'), sub: T('9:00–21:00', '9:00–21:00'), on: { sheet: 'cs' } });
    if (!done) self.push(`<button type="button" class="r2-row tap"${at({ dialog: { title: T('取消这次报名？', 'Cancel this sign-up?'), msg: T('开场前 24 小时以上取消可全额退款 ¥39；名额会释放给候补的人。', 'Cancel 24 h or more before the start for a full ¥39 refund; your spot goes to the waitlist.'), ok: T('取消报名', 'Cancel sign-up'), danger: true, then: { state: 'cancelled' } } })}><span class="r2-lead ic" style="--t:var(--r2-red)">${I('trash', 20)}</span><span class="r2-rt"><b class="r2ta-red">${T('取消报名', 'Cancel sign-up')}</b><span>${T('开场前 24 小时以上全额退', 'Full refund 24 h+ before')}</span></span></button>`);
    parts.push(R.sec(T('现场与自助', 'On site')) + R.list(self));
    if (s === 'soon' || s === 'cancel') parts.push(R.note(T('场次开始前 3 天可申请退出，开始后不能退出或暂停，紧急情况请联系客服。', 'You can leave up to 3 days before the start. After it starts you can’t leave or pause; contact support in an emergency.'), T('退出与暂停规则', 'Leaving and pausing')));
    let cta;
    if (s === 'modify') cta = R.btn(T('去修改', 'Make changes'), { push: 'topic-merchant-apply', params: { id: r.id, mode: '1' } });
    else if (s === 'host') cta = R.btn(T('核验扫码', 'Scan to verify'), { toast: T('正在打开扫码', 'Opening scanner') }, { icon: 'qr' });
    else cta = R.btn(T('开始游戏', 'Start'), { push: 'play-session', params: { id: r.id } }, { icon: 'play' });
    return parts.join('') + R.cta(cta);
  });
  if (pd) {
    pd.nav = (ctx) => (['loading', 'error', 'missing-param', 'cancelled'].includes(ctx.state) ? { title: T('参与详情', 'Event') } : { title: '', clear: true });
    pd.bind = (root, ctx) => {
      if (ctx.state === 'cancel-confirm') setTimeout(() => { if (root.isConnected) P.openDialog({ title: T('取消这次报名？', 'Cancel this sign-up?'), msg: T('开场前 24 小时以上取消可全额退款 ¥39；名额会释放给候补的人。', 'Cancel 24 h or more before the start for a full ¥39 refund; your spot goes to the waitlist.'), ok: T('取消报名', 'Cancel sign-up'), danger: true, then: { state: 'cancelled' } }); }, 350);
    };
    pd.sheets = Object.assign({}, pd.sheets, {
      'pd-code': () => ({ tall: true, html: `<h4>${T('核销码', 'Entry code')}</h4><div class="r2ta-sheet r2ta-tk">${P.c7.ticket({ kicker: T('出示给工作人员', 'Show to staff'), title: L(rec('c96').name), sub: L('JAKC 静安嘉里中心店北二门（静安区南京西路1515号）'), rows: [[T('参与人', 'Guest'), L('林野')], [T('票种', 'Ticket'), L('标准票')]], stub: { code: '82641937', size: 176, caption: '8264 1937', sub: T('每 30 秒自动刷新 · 截图无效', 'Refreshes every 30 s · screenshots don’t work') } })}<div class="r2ta-gap s"></div>${R.list([{ icon: 'tb-sun', title: T('调高亮度', 'Brighten screen'), on: { toast: T('已调高屏幕亮度', 'Brightness up') } }])}</div>` }),
      'pd-scan': () => `<h4>${T('扫场地码', 'Scan the venue code')}</h4><div class="r2ta-sheet r2ta-center"><div class="r2ta-finder">${I('camera', 40)}</div><p class="r2ta-cap">${T('对准集合点或站点上的城瘾码', 'Point at the Chengyin code at the meeting point or stop')}</p><div class="r2ta-sheetcta">${R.btn(T('扫码', 'Scan'), { busy: '', 'busy-then': { toast: T('签到成功 · 老码头集合点', 'Checked in · Old Dock') } })}</div></div>`,
      'pd-edit': () => `<h4>${T('修改报名信息', 'Edit sign-up')}</h4><div class="r2ta-sheet">${R.kv([[T('参与人', 'Guest'), L('林野'), { push: 'participant-pick' }], [T('手机号', 'Phone'), '138 **** 0000', { toast: T('已发送验证码', 'Code sent') }], [T('场次', 'Session'), esc(fd('12月12日 19:30')), { toast: T('只能改到同价场次', 'Only sessions at the same price') }]])}${R.note(T('开场前 24 小时内不能再修改。修改不影响已付金额。', 'No changes within 24 h of the start. Changes don’t affect what you paid.'), T('修改规则', 'Edit rules'))}<div class="r2ta-sheetcta">${R.btn(T('保存', 'Save'), { busy: '', 'busy-then': { toast: T('报名信息已更新', 'Sign-up updated') } })}</div></div>`,
      cs: () => `<h4>${T('联系客服', 'Contact support')}</h4><div class="r2ta-sheet">${R.list([{ icon: 'bubble', title: T('在线客服', 'Chat'), sub: T('平均 2 分钟回复', 'Replies in about 2 min'), on: { push: 'im-chat', params: { id: 'sys' } } }, { icon: 'phone', title: '400-820-1314', sub: T('9:00–21:00 · 点按复制', '9:00–21:00 · tap to copy'), on: { toast: T('已复制电话号码', 'Number copied') } }])}</div>`,
    });
  }

  /* ---------- styles (only the parts the kit doesn't have) ---------- */
  const css = `
.phone:has(.stack>.screen:last-child>.r2-mark) .sheet{--r2-card:#2E261F;--r2-paper:#231D17;--r2-ink:#F2EBDF;--r2-ink2:#B3A797;--r2-ink3:#9A8E7F;--r2-line:rgba(242,235,223,.10);--r2-accent:#FF6F61;--r2-seal:#B8281F;--r2-on-seal:#FFF3EA;--r2-jade:#5FC2A4;--r2-gold:#D9B54A;--r2-red:#FF6961;--r2-btn:#F2EBDF;--r2-on-btn:#15110D;--r2-serif:"R2 Serif","Songti SC","Noto Serif SC",serif}
.r2ta-sheet{padding:4px 0 26px}
.r2ta-sheet>.r2-list,.r2ta-sheet .r2-list{margin-left:16px;margin-right:16px}
.r2ta-sheet .r2-note{margin-left:16px;margin-right:16px}
.r2ta-sheetcta{display:flex;flex-direction:column;gap:8px;padding:16px 16px 0}
.r2ta-sheetcta>.r2-btn{width:100%}
.r2ta-mt{margin-top:12px!important}
.r2ta-p{margin:0 20px;font:400 16px/1.65 var(--sys);color:var(--r2-ink2);white-space:pre-wrap}
.r2ta-foot{margin:8px 24px 0;font:400 13px/1.4 var(--sys);color:var(--r2-ink3)}
.r2ta-gap{height:20px}.r2ta-gap.s{height:12px}.r2ta-gap.xs{height:10px}
.r2ta-end{height:40px}
.r2ta-kdot{margin:0 6px;color:var(--r2-ink3)}
.r2-kick .r2-dot{font-size:13px}
.r2ta-muted{color:var(--r2-ink3);font:500 15px var(--sys)}
.r2ta-red{color:var(--r2-red)!important}.r2ta-acc{color:var(--r2-accent)!important}
.r2ta-minus{color:var(--r2-jade)!important}
.r2ta-strong{color:var(--r2-ink)!important;font-weight:600!important}
.r2ta-status .r2-row{min-height:64px}
.r2ta-live{margin:0 20px 10px}
.r2ta-metab{all:unset;display:inline-flex;align-items:center;gap:6px;cursor:pointer;color:var(--r2-ink);text-decoration:underline;text-decoration-color:var(--r2-line);text-underline-offset:4px}
.r2ta-av{width:40px;height:40px;font-size:15px}
.r2-row .c7-avs{flex:0 0 auto}
.r2ta-time{font:400 13px var(--sys);color:var(--r2-ink3)}
.r2ta-ctime{float:right;font-weight:400}
.r2ta-cmt{display:-webkit-box;-webkit-line-clamp:3;-webkit-box-orient:vertical;overflow:hidden;white-space:normal}
.r2ta-stars{display:inline-flex;gap:1px;color:var(--r2-gold);vertical-align:-1px;margin-left:4px}
.r2ta-score{display:flex;align-items:center;gap:14px;margin:0 20px 14px}
.r2ta-score>b{font:700 44px/1 var(--sysd);font-variant-numeric:tabular-nums;color:var(--r2-ink)}
.r2ta-score>span{display:flex;flex-direction:column;gap:4px;font:400 13px var(--sys);color:var(--r2-ink2)}
.r2ta-score em{font-style:normal}
.r2ta-score .r2ta-stars{margin:0}
.r2ta-pick .r2ta-radio{width:24px;height:24px;border-radius:50%;box-shadow:inset 0 0 0 1.6px var(--r2-ink3);display:grid;place-items:center;color:transparent;flex:0 0 auto;transition:background .2s,box-shadow .2s,color .2s}
.r2ta-pick.sel .r2ta-radio{background:var(--r2-accent);box-shadow:none;color:var(--r2-paper)}
.r2ta-pick.off{opacity:.5}
.r2ta-pick .r2-val b{font:600 17px var(--sys);color:var(--r2-ink)}
.r2ta-consent.alert{animation:r2taShake .4s}.r2ta-consent.alert .r2ta-radio{box-shadow:inset 0 0 0 2px var(--r2-red)}
@keyframes r2taShake{20%,60%{transform:translateX(-5px)}40%,80%{transform:translateX(5px)}}
.r2ta-steps{display:grid;grid-template-columns:repeat(var(--n),minmax(0,1fr));gap:8px;margin:0 20px;position:relative}
.r2ta-steps>div{display:flex;flex-direction:column;align-items:center;gap:8px;text-align:center;position:relative}
.r2ta-steps>div+div::before{content:"";position:absolute;top:22px;right:calc(50% + 28px);width:calc(100% - 48px);border-top:1.5px dashed var(--r2-line)}
.r2ta-steps>div.on+div::before{border-top-style:solid;border-color:color-mix(in srgb,var(--r2-seal) 70%,transparent)}
.r2ta-steps span{font:500 13px var(--sys);color:var(--r2-ink2)}
.r2ta-steps>.on span{color:var(--r2-ink)}
.r2ta-steps>.cur .r2-seal{box-shadow:inset 0 0 0 1.6px var(--r2-accent);color:var(--r2-accent)}
.r2ta-steps>.cur span{color:var(--r2-accent);font-weight:600}
.r2ta-tkwrap{position:relative;margin:0 20px}
.r2ta-tkwrap.tap,.r2ta-tkwrap[role=button]{cursor:pointer}
.r2ta-tkwrap .c7-tk{background:var(--r2-card)}
.r2ta-tkwrap .c7-tk-perf{border-color:var(--r2-line)}
.r2ta-tkseal{position:absolute!important;right:18px;top:18px;box-shadow:0 6px 16px rgba(0,0,0,.35)}
.r2ta-lock{padding:6px 0;color:var(--r2-ink2)}
.r2ta-lock b{font:600 17px var(--sys)!important;color:var(--r2-ink)}
.r2ta-tk .c7-tk{background:var(--r2-card)}
.r2ta-tk .c7-tk-perf{border-color:var(--r2-line)}
.r2ta-tk>.c7-tk{margin:0 16px}
.r2ta-tk .od-cd i{background:var(--r2-jade)}
.r2ta-cap{margin:14px 20px 12px;text-align:center;font:400 13px var(--sys);color:var(--r2-ink3)}
.r2ta-strip{display:flex;gap:14px;overflow-x:auto;padding:0 20px 6px;scroll-snap-type:x mandatory;scrollbar-width:none}
.r2ta-strip::-webkit-scrollbar{display:none}
.r2ta-stripi{all:unset;flex:0 0 156px;scroll-snap-align:start;display:flex;flex-direction:column;gap:4px;cursor:pointer}
.r2ta-stripi .r2-stamp{margin-bottom:8px;filter:drop-shadow(0 4px 10px rgba(0,0,0,.25))}
.r2ta-stripi b{font:600 15px var(--sys);color:var(--r2-ink)}
.r2ta-stripi span{font:400 13px var(--sys);color:var(--r2-ink3)}
.r2ta-tl{margin:0 20px}
.r2ta-tl .c7-tl.card{background:var(--r2-card)}
.r2ta-tl .c7-tn{background:var(--r2-raised);box-shadow:0 0 0 4px var(--r2-card)}
.r2ta-tl .c7-tn.done{background:var(--r2-seal);color:var(--r2-on-seal);border-radius:7px}
.r2ta-tl .c7-ts.done:not(.nx-todo):not(.nx-fail)::before{background:var(--r2-seal)}
.r2ta-tl .c7-ts::before{background:var(--r2-line)}
.r2ta-tl .c7-tm .r2-dot{font-size:13px}
.r2ta-rank{display:inline-grid;place-items:center;width:28px;height:28px;border-radius:8px;font:700 15px var(--sysd);color:var(--r2-ink2);background:color-mix(in srgb,var(--r2-ink) 8%,transparent)}
.r2ta-rank.top{background:var(--r2-seal);color:var(--r2-on-seal);font-family:var(--r2-serif)}
.r2ta-big{display:flex;align-items:baseline;justify-content:space-between;margin:0 20px 10px}
.r2ta-big b{font:700 44px/1 var(--sysd);color:var(--r2-ink);font-variant-numeric:tabular-nums}
.r2ta-big b small{font-size:22px;margin-left:2px}
.r2ta-big span{font:500 15px var(--sys);color:var(--r2-ink2);font-variant-numeric:tabular-nums}
.r2ta-barw{margin:12px 20px 0}
.r2ta-check input{width:22px;height:22px;accent-color:var(--r2-accent);flex:0 0 auto}
.r2ta-check .r2-rt b{font-size:15px}
.r2ta-wait{display:flex;flex-direction:column;align-items:center;gap:14px;padding:120px 32px;text-align:center;color:var(--r2-ink)}
.r2ta-wait b{font:600 17px var(--sys)}
.r2ta-spin{width:34px;height:34px;border-radius:50%;border:3px solid color-mix(in srgb,var(--r2-ink) 14%,transparent);border-top-color:var(--r2-ink);animation:spin .9s linear infinite;display:inline-block}
.r2ta-co{padding-top:2px}
.r2ta-co>.r2-list:first-child,.r2ta-co>.r2ta-status:first-child{margin-top:4px}
.r2ta-total{min-height:64px}
.r2ta-total .r2-rt b{font-weight:600}
.r2ta-sum{font:700 26px var(--sysd);font-variant-numeric:tabular-nums;color:var(--r2-ink)}
.r2-row.tap[data-ta] .toggle{pointer-events:none}
.r2ta-x{all:unset;width:26px;height:26px;border-radius:50%;display:grid;place-items:center;background:color-mix(in srgb,var(--r2-ink) 12%,transparent);color:var(--r2-ink2);cursor:pointer;flex:0 0 auto}
.r2ta-select{background:color-mix(in srgb,var(--r2-ink) 9%,transparent);color:var(--r2-ink);border:0;border-radius:9px;height:34px;padding:0 10px;font:15px var(--sys)}
.r2-btn.r2ta-sm{height:34px;padding:0 14px;font-size:15px;border-radius:17px}
.r2-btn.danger{background:color-mix(in srgb,var(--r2-red) 18%,transparent);color:var(--r2-red)}
.r2-btn.tinted.r2ta-wide{height:52px;font-size:17px}
.r2-btn.busy{color:transparent!important;position:relative}
.r2-btn.busy::after{position:absolute;inset:0;margin:auto;color:var(--r2-on-btn)}
.r2-btn.tinted.busy::after{color:var(--r2-accent)}
.r2ta-pay .r2ta-amt{text-align:center;font:700 44px var(--sysd);font-variant-numeric:tabular-nums;color:var(--r2-ink);margin:4px 0 2px}
.r2ta-pay .r2ta-who{text-align:center;font:400 15px var(--sys);color:var(--r2-ink2);margin-bottom:18px}
.r2ta-apay{border:0;width:100%;height:52px;border-radius:26px;background:#fff;color:#000;display:flex;align-items:center;justify-content:center;gap:2px;font:600 22px -apple-system,"SF Pro Display",var(--sysd);letter-spacing:-.3px;cursor:pointer;transition:transform .18s var(--spring)}
.r2ta-apay:active{transform:scale(.97)}
.r2ta-apay svg{margin-top:-4px}
.r2ta-result{display:flex;flex-direction:column;align-items:center;gap:10px;text-align:center;padding:22px 24px 34px;color:var(--r2-ink)}
.r2ta-result>b{font:600 20px var(--sys)}
.r2ta-result>b.r2-moment{font:900 28px/1.15 var(--r2-serif);margin-top:8px}
.r2ta-result>span:not(.r2-seal):not(.r2ta-bad):not(.r2ta-spin){font:400 15px var(--sys);color:var(--r2-ink2)}
.r2ta-result .r2-btn{margin-top:8px}
.r2ta-bad{width:64px;height:64px;border-radius:50%;display:grid;place-items:center;background:color-mix(in srgb,var(--r2-red) 18%,transparent);color:var(--r2-red)}
.r2ta-done{padding:8px 20px 22px}
.r2ta-done .r2-moment{font-size:40px}
.r2ta-sub{margin:8px 0 0;font:400 17px var(--sys);color:var(--r2-ink2)}
.r2ta-done-tk .r2ta-tkseal{top:auto;bottom:118px;right:-6px}
.r2ta-ed{all:unset;width:40px;height:40px;border-radius:50%;display:grid;place-items:center;color:var(--r2-ink2);cursor:pointer;flex:0 0 auto}
.r2ta-ed:active{background:color-mix(in srgb,var(--r2-ink) 8%,transparent)}
.r2ta-frow{min-height:56px!important}
.r2ta-fl{flex:0 0 72px;font:400 17px var(--sys);color:var(--r2-ink)}
.r2ta-in{flex:1;min-width:0;width:100%;box-sizing:border-box;background:none;border:0;outline:none;color:var(--r2-ink);font:400 17px var(--sys);padding:0}
.r2ta-in::placeholder,.r2ta-ta::placeholder{color:var(--r2-ink3)}
.r2ta-box{padding:14px 16px}
.r2ta-ta{display:block;width:100%;box-sizing:border-box;min-height:110px;background:none;border:0;outline:none;resize:none;color:var(--r2-ink);font:400 16px/1.5 var(--sys);padding:0}
.r2ta-ta.sm{min-height:44px;margin-top:10px;padding:10px 12px;border-radius:12px;background:color-mix(in srgb,var(--r2-ink) 6%,transparent);font-size:15px}
.r2ta-frow.err .r2ta-fl{color:var(--r2-red)}
.r2ta-field{margin:0 20px!important;padding:14px 16px;border-radius:22px;background:var(--r2-card)}
.r2ta-field .hint{display:flex;justify-content:space-between;margin-top:8px;font:400 13px var(--sys);color:var(--r2-ink3)}
.r2ta-field.err{box-shadow:inset 0 0 0 1.5px var(--r2-red)}
.r2ta-starpick{display:flex;justify-content:center;gap:4px;margin:4px 0 16px}
.r2ta-starpick button{width:48px;height:48px;border:0;background:none;color:var(--r2-ink3);cursor:pointer;transition:transform .2s var(--spring),color .2s}
.r2ta-starpick button.on{color:var(--r2-gold);transform:scale(1.1)}
.r2ta-ups{margin:14px 16px 0!important}
.r2ta-ups>*{background:color-mix(in srgb,var(--r2-ink) 8%,transparent)!important;color:var(--r2-ink2)!important;border-radius:14px!important;display:flex!important;flex-direction:column;gap:2px}
.r2ta-ownbox{display:flex;flex-direction:column;gap:0}
.r2ta-ownbox>.r2-btn{margin:16px 16px 0}
.r2ta-sumhead{display:flex;flex-direction:column;align-items:flex-start;gap:6px;margin:4px 20px 22px}
.r2ta-sumhead b{font:700 44px/1 var(--sysd);font-variant-numeric:tabular-nums;color:var(--r2-ink)}
.r2ta-sumhead>span:not(.r2-dot){font:400 15px var(--sys);color:var(--r2-ink2)}
.r2ta-keystamp{display:block;padding:7px;background:#F5F0E6;-webkit-mask:radial-gradient(circle 4px at 4px 4px,#0000 98%,#000) -4px -4px/10px 10px,linear-gradient(#000 0 0) content-box;mask:radial-gradient(circle 4px at 4px 4px,#0000 98%,#000) -4px -4px/10px 10px,linear-gradient(#000 0 0) content-box;filter:drop-shadow(0 8px 18px rgba(0,0,0,.28))}
.r2ta-gk{display:block;width:100%!important;height:auto!important;aspect-ratio:5/4;background-color:#1B1610;background-size:600% 400%;background-repeat:no-repeat;background-position:0 0}
.r2ta-best{display:inline-block;margin-left:6px;padding:1px 8px;border-radius:6px;background:var(--r2-seal);color:var(--r2-on-seal);font:600 12px var(--sys);vertical-align:2px}
.r2ta-col{flex-direction:column;gap:12px}
.r2ta-col>*{flex:0 0 auto!important}
.r2-cta.r2ta-col{background:linear-gradient(color-mix(in srgb,var(--r2-paper) 0%,transparent),var(--r2-paper) 22%);padding-top:30px}
.r2ta-agree{display:flex;gap:10px;align-items:center;background:none;border:0;padding:0;text-align:left;font:400 13px/1.4 var(--sys);color:var(--r2-ink2);cursor:pointer}
.r2ta-agree .ticketing-a-radio.on{background:var(--r2-accent);border-color:var(--r2-accent)}
.r2ta-agree.alert{animation:r2taShake .4s}
.r2ta-col .r2-btn{width:100%}
.r2ta-pts{padding:0 18px!important}
.r2ta-grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:22px 16px;margin:0 20px}
.r2ta-gcard{all:unset;display:flex;flex-direction:column;gap:4px;cursor:pointer;min-width:0}
.r2ta-gcard .r2-stamp{margin-bottom:10px}
.r2ta-gcard b{font:600 16px/1.3 var(--sys);color:var(--r2-ink)}
.r2ta-gcard>span:not(.r2-stamp):not(.r2-dot){font:400 13px var(--sys);color:var(--r2-ink3)}
.r2ta-gcard:active{transform:scale(.98)}
.r2ta-moment{display:flex;flex-direction:column;align-items:center;text-align:center;gap:10px;padding:40px 24px 28px}
.r2ta-moment .r2-moment{font-size:30px}
.r2ta-bigic{width:84px;height:84px;border-radius:24px;display:grid;place-items:center;background:color-mix(in srgb,var(--r2-ink) 8%,transparent);color:var(--r2-ink)}
.r2ta-codein{text-align:center;font:600 22px var(--mono,ui-monospace);letter-spacing:.14em;height:40px}
.r2ta-giftart{position:relative;display:inline-block;margin-bottom:12px}
.r2ta-giftseal{position:absolute!important;right:-18px;bottom:-14px;box-shadow:0 6px 16px rgba(0,0,0,.35)}
.r2ta-center{display:flex;flex-direction:column;align-items:center;text-align:center;gap:8px}
.r2ta-center .r2ta-sheetcta{align-self:stretch}
.r2ta-mid{font-size:24px!important}
.r2ta-ky .grad{background:linear-gradient(180deg,rgba(21,17,13,0) 0%,#231D17 34%,#3A1E17 62%,#7A2A1F 86%,#B8281F 100%)!important}
.r2ta-ky .eb{display:flex!important;flex-direction:column;align-items:center;gap:12px;letter-spacing:.32em}
.r2ta-ky .eb em{font-style:normal}
.r2ta-ky .h{font:900 32px/1.15 var(--r2-serif,serif)!important}
.r2ta-ky .go{height:52px!important;border-radius:26px!important;background:var(--r2-btn)!important;color:var(--r2-on-btn)!important;font:600 17px var(--sys)!important}
.r2ta-ky .skip{top:64px!important;font-size:15px}
.r2ta-card{padding-bottom:4px}
.r2ta-kvs{display:grid;grid-template-columns:1fr;gap:10px;padding:4px 16px 12px 70px}
.r2ta-kvl{display:flex;justify-content:space-between;gap:12px;font:400 15px var(--sys)}
.r2ta-kvl span{color:var(--r2-ink3);flex:0 0 auto}
.r2ta-kvl b{font-weight:400;color:var(--r2-ink);text-align:right;min-width:0}
.r2ta-cardline{display:flex;align-items:center;justify-content:space-between;gap:12px;padding:0 16px 12px 70px}
.r2ta-cardfoot{margin:0;padding:0 16px 14px 70px;font:400 15px/1.45 var(--sys);color:var(--r2-ink2)}
.r2ta-linkb{all:unset;color:var(--r2-accent);font:600 15px var(--sys);cursor:pointer}
.r2ta-acts{display:flex;gap:10px;padding:4px 16px 14px}
.r2ta-acts .r2-btn{flex:1;height:46px}
.r2ta-acts .r2-btn.tinted{font-size:17px}
.r2ta-rowbtn{all:unset;box-sizing:border-box;display:flex;align-items:center;gap:10px;width:100%;min-height:56px;padding:12px 16px;font:500 17px var(--sys);color:var(--r2-accent);cursor:pointer;position:relative;border-top:.5px solid var(--r2-line)}
.r2-list>.r2ta-rowbtn:first-child{border-top:0}
.r2ta-rowbtn.red{color:var(--r2-red)}
.r2ta-rowbtn.acc{color:var(--r2-accent)}
.r2ta-rowbtn[disabled]{opacity:.4;cursor:default}
.r2ta-rowbtn.busy::after{margin-left:auto}
.r2ta-cardstats{padding:6px 0 14px}
.r2ta-cardstats .r2-stats{margin:0 16px}
.r2ta-cardstats .r2-stat b{font-size:24px}
.r2ta-card .r2-note{margin:0 16px;padding:4px 0 12px}
.r2ta-pf{padding:14px 16px}
.r2ta-pfl{display:block;font:600 15px var(--sys);color:var(--r2-ink);margin-bottom:10px}
.r2ta-chips{display:flex;flex-wrap:wrap;gap:8px}
.r2ta-chip{height:34px;padding:0 14px;border-radius:17px;border:.5px solid var(--r2-line);background:color-mix(in srgb,var(--r2-ink) 7%,transparent);color:var(--r2-ink);font:400 15px var(--sys);cursor:pointer;transition:background .2s,color .2s}
.r2ta-chip.sel{background:var(--r2-btn);color:var(--r2-on-btn);border-color:transparent}
.r2ta-rec{min-height:84px!important}
.r2ta-cover{width:60px!important;height:60px!important;border-radius:12px!important}
.r2ta-sub2{margin-top:2px}
.r2-list:has(.r2ta-rec) .r2-row+.r2-row::before{left:90px}
.r2ta-recsh{display:flex;gap:16px;align-items:center;margin:0 20px 18px}
.r2ta-recsh>div{display:flex;flex-direction:column;gap:6px;min-width:0}
.r2ta-recsh .r2-stamp{flex:0 0 auto}
.r2ta-finder{width:220px;height:220px;border-radius:28px;display:grid;place-items:center;background:#0D0A08;color:var(--r2-ink2);box-shadow:inset 0 0 0 2px color-mix(in srgb,var(--r2-ink) 30%,transparent);margin:6px auto 0}
/* hero stamp at 3:2 so the page's first screen also shows what comes next */
.screen:is([data-page="activity-detail"],[data-page="official-detail"],[data-page="market-pass"],[data-page="participation-detail"]) .r2-hero .r2-stamp.big img{aspect-ratio:3/2}
`;
  if (!document.getElementById('r2ta-1219f-css')) { const st = document.createElement('style'); st.id = 'r2ta-1219f-css'; st.textContent = css; document.head.appendChild(st); }
})(window.Proto);
