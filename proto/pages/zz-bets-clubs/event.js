/* Bet 3 · club loop: the invite landing of a shared event link (club-event), club calendar subscription,
   meetup check-in with the 亲临现场 stamp and leader medal levels.
   Members do not get a new event page: they keep the mini-program's 主题详情 (topic/index, via=session); this file
   only adds a marked 新增 block to it (topic-detail states club-session / club-ended).
   References: Partiful / Luma invite links, Pokémon GO Campfire check-in (see REFERENCES.md). */
(function (P) {
  'use strict';
  const X = P.bcc; const { esc, I, at } = X;
  const ui = P.ui;

  const EV = {
    title: '外滩夜行 · 周五夜游', club: '外滩夜行俱乐部', host: '阿柚', img: 'assets/fe-night.jpg', clubImg: 'assets/club_apply_hero.jpg',
    date: '12月20日 周五', time: '19:30 – 21:30', place: '外白渡桥北堍', addr: '黄浦区中山东一路 · 集合点', link: 'chein.app/e/7K3Q',
    going: 12, interested: 5, cap: 20,
  };
  const price = () => (X.cn() ? '¥39' : '$5');
  const payer = () => (X.cn() ? '微信支付' : 'Apple Pay');
  const openClub = { push: 'club-detail', params: { id: 'c1' }, pstate: 'guest' };

  /* ======================= club-event: invite landing (one screen, no scrolling) ======================= */
  P.page({
    id: 'club-event', title: '活动邀请页', area: '俱乐部 · 聚会（新）', route: null,
    states: ['normal', 'going', 'paid', 'full', 'ended', 'cancelled', 'error'],
    nav: false,
    render: ({ state }) => {
      if (state === 'error') return `<div class="bc-inv"><div class="bc-inv-web">${I('lock', 11)} ${EV.link}</div>${ui.error({ title: '活动没能打开', detail: '网络开小差了，请稍后重试', label: '重新加载' })}</div>`;
      const going = EV.going + (state === 'going' ? 1 : 0);
      const tag = state === 'cancelled' ? '<span class="bc-tag red">已取消</span>' : state === 'ended' ? '<span class="bc-tag">已结束</span>'
        : state === 'full' ? '<span class="bc-tag orange">名额已满 · 可候补</span>' : state === 'going' ? `<span class="bc-tag green">${I('check', 11)} 你会去</span>` : '';
      const who = state === 'full' ? `${going} 人去 · 名额已满` : state === 'ended' ? `${going} 人去过 · 照片墙 28 张` : `${going} 人去 · 还有 ${EV.cap - going} 个名额`;
      const primary = {
        normal: `<button class="btn primary" data-sheet="ev-link-reply">我去</button>`,
        paid: `<button class="btn primary"${at({ dialog: { title: `支付 ${price()}`, msg: `将通过${payer()}付款。开始前 24 小时可退。`, ok: '支付', alert: true, then: X.then({ state: 'going', toast: '已报名 · 票在票夹里' }) } })}>我去 · ${price()}</button>`,
        full: `<button class="btn primary"${at({ toast: '已加入候补 · 第 2 位' })}>加入候补</button>`,
        going: `<button class="btn primary"${at(X.calSheet())}>加到日历</button>`,
        ended: `<button class="btn primary"${at({ push: 'club-calendar' })}>看俱乐部下一场</button>`,
        cancelled: `<button class="btn primary"${at({ push: 'club-calendar' })}>看俱乐部下一场</button>`,
      }[state];
      const terms = {
        normal: '回复不用下载城瘾。回复即表示同意《用户协议》和《隐私政策》。',
        paid: `${price()} / 人 · 含一杯热饮 · 通过${payer()}付款，开始前 24 小时可退`,
        full: '有人取消时按顺序补上，并通知你。',
        going: '已回复：我去 · 活动开始前 2 小时提醒你',
        ended: '照片墙只对来过的人和俱乐部成员可见。',
        cancelled: '主理人取消了这场活动，已付款的会原路退回。',
      }[state];
      return `<div class="bc-inv">
        <div class="bc-inv-web">${I('lock', 11)} ${EV.link}</div>
        <div class="bc-inv-cv" style="background-image:url(${EV.img})">${tag}</div>
        <div class="bc-inv-club"><img src="${EV.clubImg}" alt=""><span><b>${esc(EV.club)}</b><small>${esc(EV.host)} 邀请你</small></span></div>
        <h1 class="bc-inv-t">${esc(EV.title)}</h1>
        <div class="bc-inv-rows">
          <div>${I('calendar', 17)}<span><b>${EV.date}</b><small>${EV.time}</small></span></div>
          <div>${I('pin', 17)}<span><b>${EV.place}</b><small>${EV.addr}</small></span></div>
        </div>
        <button class="bc-inv-who" data-sheet="ev-guests" aria-label="查看谁会去">${X.faces(5, Math.max(0, going - 5), 32)}<span>${who}</span></button>
        <div class="bc-inv-fill"></div>
        <div class="bc-inv-cta"><p class="legal-pin">${terms}</p>${primary}<button class="btn secondary"${at(openClub)}>打开俱乐部</button></div>
      </div>`;
    },
    sheets: {
      'ev-guests': ({ state }) => ({ tall: true, title: '谁会去', sub: EV.title, html: `<div class="group bc-gl">${X.PEOPLE.slice(0, EV.going).map((n, i) => `<div class="cell"><img class="avatar" src="${X.AV[i % X.AV.length]}" width="36" height="36" alt=""><div class="tx"><b>${esc(n)}</b>${i === 0 ? '<span>主理人</span>' : i < 3 ? '<span>俱乐部成员</span>' : ''}</div></div>`).join('')}</div>
        <p class="bc-foot">${state === 'going' ? '来宾名单只对回复过的人可见。' : '回复后能看到完整名单。'}</p>` }),
      'ev-link-reply': () => ({ tall: true, title: '回复：我去', sub: `${EV.title} · ${EV.date} 19:30`, html: `<div class="bc-pad gap12">
        <div class="field"><label>你的名字</label><input placeholder="主理人会在名单里看到它" value=""></div>
        <div class="field"><label>${X.cn() ? '手机号' : '邮箱'}</label><input placeholder="${X.cn() ? '用于活动变动通知' : '用于活动变动通知（邮件）'}" inputmode="${X.cn() ? 'tel' : 'email'}"></div>
        <p class="legal-pin">回复即表示同意《用户协议》和《隐私政策》。联系方式只给主理人发通知用。</p>
        <button class="btn primary"${at({ busy: '', 'busy-then': { state: 'going', toast: '已回复：我去' } })}>回复</button></div>` }),
    },
  });

  /* ======================= member view: 新增 block on the existing 主题详情 (topic-detail) ======================= */
  const TDP = P.pages['topic-detail'];
  if (TDP) {
    const MAP = { 'club-session': 'applied', 'club-ended': 'normal' };
    TDP.states.push('club-session', 'club-ended');
    const base = (ctx) => (MAP[ctx.state] ? Object.assign({}, ctx, { state: MAP[ctx.state] }) : ctx);
    const isClub = (ctx) => !!MAP[ctx.state] || !!(ctx.params && ctx.params.via === 'session');
    const added = (ended) => `<div class="bc-add" aria-label="新增"><span class="bc-add-tag">新增 · Bet 3</span>
      <div class="bc-inv-club" style="margin:0 2px 8px"><img src="${EV.clubImg}" alt=""><span><b>${esc(EV.club)} · 本场</b><small>${EV.date} 19:30 · ${EV.place}</small></span></div>
      <button class="bc-inv-who" style="margin:0 2px 8px" data-sheet="ev-guests" aria-label="查看谁会去">${X.faces(5, EV.going - 4, 30)}<span>${ended ? `${EV.going + 1} 人去过` : `${EV.going + 1} 人去 · 你也去`}</span></button>
      ${ended ? `<div class="bc-wall">${['fe-night', 'shanghai-slice', 'city-camera', 'flavor-tour', 'treasure-hunter', 'midlife-day'].map((n, i) => `<button style="background-image:url(assets/${n}.jpg)"${at({ toast: `第 ${i + 1} 张 · ${X.PEOPLE[i]} 上传` })} aria-label="照片 ${i + 1}"></button>`).join('')}</div>
        <div class="group bc-g">${ui.cell({ icon: 'camera', title: '照片墙 · 28 张', sub: '只对来过的人和俱乐部成员可见', on: { toast: '已打开相册' } })}${ui.cell({ icon: 'calendar', title: '俱乐部日历', sub: '接下来还有 3 场', on: { push: 'club-calendar' } })}</div>`
        : `<div class="group bc-g">${ui.cell({ icon: 'calendar', title: '加到日历', on: X.calSheet() })}${ui.cell({ icon: 'pin', title: '到场签到', sub: '开始前 30 分钟起，在集合点 200 米内签到', on: { push: 'meetup-checkin' } })}${ui.cell({ icon: 'people', title: '找队友', sub: '2–4 人一队，游戏结束自动解散', on: { push: 'pickup-teams' } })}${ui.cell({ icon: 'share', title: '邀请朋友', sub: '对方打开的是活动邀请页，不用下载', on: { bcshare: { title: EV.title, sub: `${EV.club} · ${EV.date} 19:30`, img: EV.img } } })}</div>`}
    </div>`;
    const render = TDP.render; const bind = TDP.bind; const nav = TDP.nav;
    TDP.render = (ctx) => {
      const html = render(base(ctx));
      if (!isClub(ctx)) return html;
      const ended = ctx.state === 'club-ended';
      return html.replace('<div class="topic-template-tpd-stat">', added(ended) + '<div class="topic-template-tpd-stat">');
    };
    if (bind) TDP.bind = (root, ctx) => bind(root, base(ctx));
    if (typeof nav === 'function') TDP.nav = (ctx) => nav(base(ctx));
    TDP.sheets = Object.assign({ 'ev-guests': () => ({ tall: true, title: '谁会去', sub: EV.title, html: `<div class="group bc-gl">${X.PEOPLE.slice(0, EV.going).map((n, i) => `<div class="cell"><img class="avatar" src="${X.AV[i % X.AV.length]}" width="36" height="36" alt=""><div class="tx"><b>${esc(n)}</b>${i === 0 ? '<span>主理人</span>' : ''}</div></div>`).join('')}</div>` }) }, TDP.sheets || {});
  }

  /* ======================= club-calendar ======================= */
  const RSVP = { going: '我去', interested: '感兴趣' };
  const UP = [
    ['12', '20', '外滩夜行 · 周五夜游', '周五 19:30 · 外白渡桥北堍', 'going', 'club-session'],
    ['12', '27', '苏州河胶片散步', '周六 14:00 · 四行仓库', 'interested', 'normal'],
    ['01', '03', '新年第一局 · 豫园寻宝', '周六 10:00 · 豫园九曲桥', '', 'normal'],
  ];
  P.page({
    id: 'club-calendar', title: '俱乐部日历', area: '俱乐部 · 聚会（新）', route: null,
    states: ['normal', 'subscribed', 'empty', 'loading'],
    nav: { title: '俱乐部日历' },
    render: ({ state }) => {
      if (state === 'loading') return ui.skeleton('list');
      const sub = state === 'subscribed';
      const head = `<div class="bc-cal-hd"><img src="assets/club_apply_hero.jpg" alt=""><div class="tx"><b>${esc(EV.club)}</b><span>${sub ? '已订阅 · 新活动会自动出现在你的日历里' : '26 名成员 · 每月 3–4 场'}</span></div>
        <button class="btn ${sub ? 'secondary' : 'primary'} small" data-sheet="cal-sub">${sub ? '已订阅' : '订阅'}</button></div>`;
      if (state === 'empty') return head + ui.empty({ icon: 'calendar', title: '还没有排期', detail: '订阅后，主理人一发布新活动就会出现在你的日历里', action: { label: '订阅俱乐部日历', on: { sheet: 'cal-sub' } } });
      const rowEv = ([m, d, t, s, mine, st]) => `<div class="bc-cr"${at({ push: 'topic-detail', params: { via: 'session' }, pstate: st })} role="button"><div class="dt"><small>${m} 月</small><b>${d}</b></div><div class="tx"><b>${esc(t)}</b><span>${esc(s)}</span></div>${mine ? `<span class="bc-tag${mine === 'going' ? ' green' : ''}">${RSVP[mine]}</span>` : ''}${I('chev', 14)}</div>`;
      return `${head}<div class="bc-hd"><b>接下来</b><span>3 场</span></div><div class="group bc-g">${UP.map(rowEv).join('')}</div>
        <div class="bc-hd"><b>过去的活动</b><span>8 场</span></div><div class="group bc-g">${rowEv(['12', '13', '外滩夜行档案 · 霓虹拾光', '周五 19:30 · 照片墙 28 张', '', 'club-ended'])}${rowEv(['12', '06', '北外滩老建筑漫步', '周六 15:00 · 照片墙 41 张', '', 'club-ended'])}</div>
        ${X.note('info', '订阅用的是标准日历订阅链接（webcal），iPhone、Mac、Google 日历都能用。')}<div class="spacer"></div>`;
    },
    sheets: {
      'cal-sub': ({ state }) => `<h4>订阅俱乐部日历</h4><div class="group">
        ${ui.cell({ icon: 'calendar', title: X.cn() ? '订阅到 iOS 日历' : '订阅到 Apple 日历', sub: '新活动和时间变动自动同步', on: X.then({ state: 'subscribed', toast: '已订阅俱乐部日历' }) })}
        ${X.cn() ? '' : ui.cell({ icon: 'calendar', title: '订阅到 Google 日历', sub: '复制订阅链接后在 Google 日历里添加', on: { toast: '已复制订阅链接' } })}
        ${ui.cell({ icon: 'bell', title: '在城瘾里关注', sub: '有新活动时通知我', toggle: state === 'subscribed' })}</div>
        ${state === 'subscribed' ? `<div class="pad"><button class="btn line"${at(X.then({ state: 'normal', toast: '已取消订阅' }))}>取消订阅</button></div>` : '<div style="height:12px"></div>'}`,
    },
  });

  /* ======================= meetup-checkin ======================= */
  const MEDAL = [['铜章', 1], ['银章', 10], ['金章', 25], ['铂金章', 50]];
  const LEAD = [['铜章', 3], ['银章', 10], ['金章', 30]];
  const medalRow = (levels, n, unit) => `<div class="bc-medals">${levels.map(([t, need]) => `<div class="${n >= need ? 'on' : ''}"><span class="md ${['bronze', 'silver', 'gold', 'plat'][levels.findIndex((l) => l[0] === t)]}">${I('medal', 22)}</span><b>${t}</b><small>${need} ${unit}</small></div>`).join('')}</div>`;
  P.page({
    id: 'meetup-checkin', title: '到场签到', area: '俱乐部 · 聚会（新）', route: null,
    states: ['normal', 'near', 'checked', 'early', 'no-location', 'no-app', 'leader'],
    nav: { title: '到场签到' },
    render: ({ state }) => {
      if (state === 'no-app') return `<div class="state-box"><span class="ico">${I('pin', 26)}</span><b>签到要在城瘾 App 里完成</b><p>回复「我去」不用下载。到了现场想领「亲临现场」印章，再下载城瘾签到。</p><button class="btn primary"${at({ toast: '正在打开 App Store' })}>下载城瘾</button><button class="btn line" data-back>返回活动</button></div>`;
      const near = state === 'near' || state === 'checked' || state === 'leader';
      const map = X.map({ ring: [200, 150, 70], me: near ? [214, 162] : [70, 250], stops: [[200, 150]], label: '集合点和你的位置', h: 300 });
      const top = `<div class="bc-ck-map">${map}<div class="bc-ck-chip">${near ? `${I('check', 14)} 你在集合点 200 米内` : state === 'no-location' ? `${I('warn', 14)} 没有位置权限` : `距集合点 1.2 公里`}</div></div>
        <div class="bc-ck-ev"><b>${esc(EV.title)}</b><span>${EV.place} · ${EV.date} 19:30</span></div>`;
      if (state === 'leader') {
        return `${top}<div class="bc-host"><div class="row3"><div><b>9</b><span>已签到</span></div><div><b>13</b><span>回复我去</span></div><div><b>4</b><span>还没到</span></div></div></div>
          <div class="bc-hd"><b>领队勋章</b><span>已带 7 场</span></div>${medalRow(LEAD, 7, '场')}
          ${X.note('info', '一场至少 3 人到场签到，才算你带过的一场。再带 3 场升银章。')}
          <div class="bc-hd"><b>已签到</b><span>9 人</span></div><div class="group bc-gl">${X.PEOPLE.slice(0, 5).map((n, i) => `<div class="cell"><img class="avatar" src="${X.AV[i]}" width="34" height="34" alt=""><div class="tx"><b>${esc(n)}</b><span>19:${String(12 + i * 3)} 签到</span></div></div>`).join('')}</div>
          <div class="bc-pad" style="margin-top:12px"><button class="btn secondary"${at({ push: 'club-group-code', params: { clubId: 'c1' } })}>出示团码 · 帮没网的人签到</button></div><div class="spacer"></div>`;
      }
      const btn = state === 'checked' ? '<button class="btn secondary" disabled>今天已签到</button>'
        : state === 'early' ? '<button class="btn primary" disabled>19:00 开放签到</button>'
          : state === 'no-location' ? `<button class="btn primary"${at({ toast: '已打开系统设置' })}>去设置里打开定位</button>`
            : near ? '<button class="btn primary" data-bcck>签到</button>' : '<button class="btn primary" disabled>到集合点 200 米内可签到</button>';
      return `${top}<div class="bc-pad" style="margin-top:14px">${btn}</div>
        ${X.note('lock', X.cn() ? '只在你点「签到」这一刻读取一次位置，用来确认你在现场，不保存轨迹。' : '只在你点「签到」这一刻读取一次位置，不保存轨迹。')}
        <div class="bc-hd"><b>亲临现场勋章</b><span>${state === 'checked' ? 7 : 6} 次</span></div>${medalRow(MEDAL, state === 'checked' ? 7 : 6, '次')}
        ${X.note('medal', '每到场一次，护照里多一枚「亲临现场」印章。勋章只能自己挣，不能转送或交易。')}<div class="spacer"></div>`;
    },
    bind: (root) => {
      const b = root.querySelector('[data-bcck]'); if (!b) return;
      b.addEventListener('click', () => P.openDialog({ title: '允许「城瘾」使用你的位置？', msg: '只在签到时用一次，确认你在集合点附近。', ok: '使用一次', cancel: '不允许', alert: true, then: X.then({ sheet: 'ck-stamp', cover: 1 }) }));
    },
    sheets: {
      'ck-stamp': () => ({ cover: true, html: `<div class="bc-stamp-wrap"><div class="bc-stamp"><small>亲临现场</small><b>外滩夜行</b><span>12.20 · 上海</span></div>
        <h2>签到成功</h2><p>第 7 次亲临现场 · 再来 3 次升银章</p></div>
        <div class="dock-legal"><button class="btn primary"${at(X.then({ state: 'checked', toast: '印章已放进护照' }))}>完成</button><button class="btn line"${at({ bcshare: { title: '我在外滩夜行现场', sub: '亲临现场 · 12.20 · 上海', img: EV.img } })}>分享</button></div>` }),
    },
  });

  const st = document.createElement('style');
  st.textContent = `
.bc-inv{height:100%;box-sizing:border-box;display:flex;flex-direction:column;padding:54px 0 30px;overflow:hidden}
.bc-inv-web{margin:2px auto 10px;display:inline-flex;align-self:center;gap:5px;align-items:center;padding:5px 14px;border-radius:12px;background:#2C2C2E;color:var(--ink2);font-size:12.5px}
.bc-inv-cv{position:relative;height:268px;margin:0 16px;border-radius:26px;background:center/cover;box-shadow:0 18px 50px rgba(0,0,0,.45);flex:0 0 auto}
.bc-inv-cv .bc-tag{position:absolute;left:12px;top:12px;background:rgba(0,0,0,.6);backdrop-filter:blur(10px)}
.bc-inv-club{display:flex;align-items:center;gap:10px;margin:14px 20px 0}.bc-inv-club img{width:34px;height:34px;border-radius:10px;object-fit:cover;flex:0 0 auto}
.bc-inv-club span{display:flex;flex-direction:column;min-width:0}.bc-inv-club b{font-size:15px;font-weight:600}.bc-inv-club small{font-size:12.5px;color:#8E8E93}
.bc-inv-t{font:700 26px/1.18 var(--sysd);letter-spacing:-.3px;margin:10px 20px 0;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.bc-inv-rows{display:flex;flex-direction:column;gap:10px;margin:14px 20px 0}.bc-inv-rows>div{display:flex;gap:12px;align-items:flex-start;color:var(--ink3)}
.bc-inv-rows span{display:flex;flex-direction:column;min-width:0;color:var(--ink)}.bc-inv-rows b{font-size:15px;font-weight:500}.bc-inv-rows small{font-size:12.5px;color:#8E8E93}
.bc-inv-who{display:flex;align-items:center;gap:10px;margin:14px 20px 0;padding:0;background:none;border:0;color:var(--ink);cursor:pointer;font:500 14px var(--sys);text-align:left}
.bc-inv-fill{flex:1 1 0;min-height:8px}
.bc-inv-cta{display:flex;flex-direction:column;gap:10px;padding:0 16px}.bc-inv-cta .legal-pin{margin:0 4px;text-align:center}
.bc-tag{display:inline-block;padding:3px 10px;border-radius:10px;background:#2C2C2E;color:var(--ink2);font:600 12px var(--sys);white-space:nowrap}
.bc-tag.red{background:rgba(255,69,58,.18);color:#FF6961}.bc-tag.orange{background:rgba(255,159,10,.18);color:#FFB340}.bc-tag.green{background:rgba(48,209,88,.18);color:#5BE584}
.bc-g{margin-top:12px}
.bc-banner{display:flex;gap:10px;margin:16px;padding:12px 14px;border-radius:18px;background:#1C1C1E}
.bc-banner.red{background:rgba(255,69,58,.14);color:#FF6961}.bc-banner div{display:flex;flex-direction:column;gap:2px}.bc-banner span{color:var(--ink2);font-size:13px}
.bc-wall{display:grid;grid-template-columns:repeat(3,1fr);gap:3px;margin:0 16px;border-radius:18px;overflow:hidden}
.bc-wall button{aspect-ratio:1;border:0;background:center/cover;cursor:zoom-in}
.bc-host{margin:16px;padding:14px;border-radius:20px;background:#1C1C1E;display:flex;flex-direction:column;gap:10px}
.bc-host .row3{display:grid;grid-template-columns:repeat(3,1fr);text-align:center}.bc-host .row3 b{font:700 24px var(--sysd);display:block}.bc-host .row3 span{font-size:12px;color:#8E8E93}
.bc-gl .cell img.avatar{border-radius:50%;object-fit:cover;flex:0 0 auto}
.bc-cal-hd{display:flex;align-items:center;gap:12px;margin:8px 16px 0;padding:14px;border-radius:20px;background:#1C1C1E}
.bc-cal-hd img{width:48px;height:48px;border-radius:14px;object-fit:cover}.bc-cal-hd .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}
.bc-cal-hd b{font-size:16px}.bc-cal-hd span{font-size:12.5px;color:#8E8E93;line-height:1.35}.bc-cal-hd .btn{width:auto;padding:0 16px;flex:0 0 auto}
.bc-cr{display:flex;align-items:center;gap:12px;padding:12px 14px;cursor:pointer}
.bc-cr+.bc-cr{border-top:.5px solid var(--line)}
.bc-cr .dt{flex:0 0 46px;height:50px;border-radius:12px;background:#2C2C2E;display:flex;flex-direction:column;align-items:center;justify-content:center}
.bc-cr .dt small{font-size:10px;color:#FF6961;font-weight:600}.bc-cr .dt b{font:700 20px var(--sysd);line-height:1}
.bc-cr .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}.bc-cr .tx b{font-size:15px}.bc-cr .tx span{font-size:12.5px;color:#8E8E93}
.bc-cr>svg{color:#636366}
.bc-ck-map{position:relative;height:260px;margin:0 16px;border-radius:24px;overflow:hidden}
.bc-ck-chip{position:absolute;left:12px;bottom:12px;display:inline-flex;gap:6px;align-items:center;padding:7px 12px;border-radius:14px;background:rgba(0,0,0,.6);backdrop-filter:blur(12px);font-size:13px;font-weight:600}
.bc-ck-ev{margin:14px 20px 0;display:flex;flex-direction:column;gap:2px}.bc-ck-ev b{font-size:17px}.bc-ck-ev span{font-size:13px;color:#8E8E93}
.bc-medals{display:grid;grid-template-columns:repeat(4,1fr);gap:8px;margin:0 16px}
.bc-medals>div{background:#1C1C1E;border-radius:16px;padding:12px 4px;display:flex;flex-direction:column;align-items:center;gap:4px;opacity:.45}
.bc-medals>div.on{opacity:1}.bc-medals b{font-size:13px}.bc-medals small{font-size:11px;color:#8E8E93}
.bc-medals .md{width:40px;height:40px;border-radius:50%;display:grid;place-items:center;color:#000}
.md.bronze{background:linear-gradient(135deg,#E0A872,#9C5B2E)}.md.silver{background:linear-gradient(135deg,#F2F2F7,#8E8E93)}.md.gold{background:linear-gradient(135deg,#FFE27A,#C99400)}.md.plat{background:linear-gradient(135deg,#E5F4FF,#7FA8C9)}
.bc-stamp-wrap{display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;min-height:70%;padding:90px 24px 0}
.bc-stamp{width:190px;height:190px;border-radius:50%;border:5px double #FF6961;color:#FF6961;display:flex;flex-direction:column;align-items:center;justify-content:center;transform:rotate(-8deg);animation:bc-stamp .6s var(--spring) both}
.bc-stamp small{font-size:14px;letter-spacing:2px}.bc-stamp b{font:800 30px var(--sysd);margin:4px 0}.bc-stamp span{font-size:13px}
.bc-stamp-wrap h2{font:700 26px var(--sysd);margin:30px 0 6px}.bc-stamp-wrap p{color:#8E8E93;margin:0}
@keyframes bc-stamp{from{transform:rotate(-8deg) scale(1.8);opacity:0}to{transform:rotate(-8deg) scale(1);opacity:1}}
@media (prefers-reduced-motion: reduce){.bc-stamp{animation:none}}
.phone.reduce-motion .bc-stamp{animation:none}
`;
  document.head.appendChild(st);
})(window.Proto);
