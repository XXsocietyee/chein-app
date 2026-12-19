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
      const tag = state === 'cancelled' ? `<span class="bc-cv-st">${P.r3.dot('bad', '已取消')}</span>` : state === 'ended' ? `<span class="bc-cv-st">${P.r3.dot('off', '已结束')}</span>`
        : state === 'full' ? `<span class="bc-cv-st">${P.r3.dot('warn', '已满 · 可候补')}</span>` : state === 'going' ? `<span class="bc-cv-st">${P.r3.dot('ok', '你会去')}</span>` : '';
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
        normal: '回复即同意《用户协议》《隐私政策》',
        paid: `${price()} / 人 · 开始前 24 小时可退`,
        full: '有人取消会按顺序补上',
        going: '开始前 2 小时提醒你',
        ended: '照片墙仅来过的人可见',
        cancelled: '已付款原路退回',
      }[state];
      return `<div class="bc-inv">
        <div class="bc-inv-web">${I('lock', 11)} ${EV.link}</div>
        <div class="bc-inv-cv"><div class="im" style="background-image:url(${EV.img})"></div>${tag}${P.r3.seal('夜', { size: 40, cls: 'bc-cv-seal' })}</div>
        <button type="button" class="bc-inv-club"${at(openClub)} aria-label="打开${esc(EV.club)}"><img src="${EV.clubImg}" alt=""><span><b>${esc(EV.club)}</b><small>${esc(EV.host)} 邀请你</small></span>${I('chev', 13)}</button>
        <h1 class="bc-inv-t">${esc(EV.title)}</h1>
        <div class="bc-inv-rows">
          <div>${I('calendar', 17)}<span><b>${EV.date}</b><small>${EV.time}</small></span></div>
          <div role="button"${at({ toast: '已在地图中打开' })}>${I('pin', 17)}<span><b>${EV.place}</b><small>${EV.addr}</small></span></div>
        </div>
        <button class="bc-inv-who" data-sheet="ev-guests" aria-label="查看谁会去">${X.faces(5, Math.max(0, going - 5), 32)}<span>${who}</span></button>
        <div class="bc-inv-fill"></div>
        <div class="bc-inv-cta"><p class="legal-pin">${terms}</p>${primary}<button class="btn secondary"${at(openClub)}>打开俱乐部</button></div>
      </div>`;
    },
    sheets: {
      'ev-guests': ({ state }) => ({ tall: true, title: '谁会去', sub: EV.title, html: `<div class="group bc-gl">${X.PEOPLE.slice(0, EV.going).map((n, i) => `<div class="cell"${at({ push: 'friend-profile', params: { name: n } })} role="button"><img class="avatar" src="${X.AV[i % X.AV.length]}" width="40" height="40" alt=""><div class="tx"><b>${esc(n)}</b>${i === 0 ? '<span>主理人</span>' : i < 3 ? '<span>俱乐部成员</span>' : ''}</div>${I('chev', 13).replace('<svg', '<svg class="chev"')}</div>`).join('')}</div>
        <p class="bc-foot">${state === 'going' ? '仅回复过的人可见' : '回复后可见完整名单'}</p>` }),
      'ev-link-reply': () => ({ tall: true, title: '回复：我去', sub: `${EV.title} · ${EV.date} 19:30`, html: `<div class="bc-pad gap12">
        <div class="field"><label>你的名字</label><input placeholder="名单里显示的名字" value=""></div>
        <div class="field"><label>${X.cn() ? '手机号' : '邮箱'}</label><input placeholder="用于活动变动通知" inputmode="${X.cn() ? 'tel' : 'email'}"></div>
        <p class="legal-pin">回复即同意《用户协议》《隐私政策》</p>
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
      const head = `<div class="bc-cal-hd"><img role="button"${at(openClub)} src="assets/club_apply_hero.jpg" alt=""><div class="tx"><b>${esc(EV.club)}</b><span>${sub ? P.r3.dot('ok', '已订阅') : '26 名成员 · 每月 3–4 场'}</span></div>
        <button class="btn ${sub ? 'secondary' : 'primary'} small" data-sheet="cal-sub">${sub ? '已订阅' : '订阅'}</button></div>`;
      if (state === 'empty') return head + ui.empty({ icon: 'calendar', title: '还没有排期', detail: '新活动发布后会出现在这里', action: { label: '订阅俱乐部日历', on: { sheet: 'cal-sub' } } });
      const rowEv = ([m, d, t, s, mine, st]) => `<div class="bc-cr"${at({ push: 'topic-detail', params: { via: 'session' }, pstate: st })} role="button"><div class="dt"><small>${m} 月</small><b>${d}</b></div><div class="tx"><b>${esc(t)}</b><span>${esc(s)}</span></div>${mine ? P.r3.dot(mine === 'going' ? 'ok' : 'info', RSVP[mine]) : ''}${I('chev', 14)}</div>`;
      return `${head}<div class="bc-hd"><b>接下来</b><span>3 场</span></div><div class="group bc-g">${UP.map(rowEv).join('')}</div>
        <div class="bc-hd"><b>过去的活动</b><span>8 场</span></div><div class="group bc-g">${rowEv(['12', '13', '外滩夜行档案 · 霓虹拾光', '周五 19:30 · 照片墙 28 张', '', 'club-ended'])}${rowEv(['12', '06', '北外滩老建筑漫步', '周六 15:00 · 照片墙 41 张', '', 'club-ended'])}</div>
        <div class="spacer"></div>`;
    },
    sheets: {
      'cal-sub': ({ state }) => `<h4>订阅俱乐部日历</h4><div class="group">
        ${ui.cell({ icon: 'calendar', title: X.cn() ? '订阅到 iOS 日历' : '订阅到 Apple 日历', sub: '新活动自动同步', on: X.then({ state: 'subscribed', toast: '已订阅俱乐部日历' }) })}
        ${X.cn() ? '' : ui.cell({ icon: 'calendar', title: '订阅到 Google 日历', sub: '复制订阅链接', on: { toast: '已复制订阅链接' } })}
        ${ui.cell({ icon: 'bell', title: '新活动通知', toggle: state === 'subscribed' })}</div>
        ${state === 'subscribed' ? `<div class="pad"><button class="btn danger"${at(X.then({ state: 'normal', toast: '已取消订阅' }))}>取消订阅</button></div>` : '<div style="height:12px"></div>'}`,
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
      if (state === 'no-app') return `<div class="state-box"><span class="ico">${I('pin', 26)}</span><b>在城瘾 App 里签到</b><p>到场签到，领「亲临现场」印章</p><button class="btn primary"${at({ toast: '正在打开 App Store' })}>下载城瘾</button></div>`;
      const near = state === 'near' || state === 'checked' || state === 'leader';
      const map = X.map({ ring: [200, 150, 70], me: near ? [214, 162] : [70, 250], stops: [[200, 150]], label: '集合点和你的位置', h: 300 });
      const top = `<div class="bc-ck-map">${map}<div class="bc-ck-chip">${near ? `${I('check', 14)} 你在集合点 200 米内` : state === 'no-location' ? `${I('warn', 14)} 没有位置权限` : `距集合点 1.2 公里`}</div></div>
        <div class="bc-ck-ev"><b>${esc(EV.title)}</b><span>${EV.place} · ${EV.date} 19:30</span></div>`;
      if (state === 'leader') {
        return `${top}<div class="pad" style="margin-top:24px">${P.c7.stat([{ v: '9', l: '已签到', dot: 'var(--green)', meter: 9 / 13 }, { v: '13', l: '回复我去' }, { v: '4', l: '还没到', dot: 'var(--orange)' }])}</div>
          <div class="bc-hd"><b>领队勋章</b><span>已带 7 场</span></div>${medalRow(LEAD, 7, '场')}
          ${X.note('info', '再带 3 场升银章')}
          <div class="bc-hd"><b>已签到</b><span>9 人</span></div><div class="group bc-gl">${X.PEOPLE.slice(0, 5).map((n, i) => `<div class="cell"${at({ push: 'friend-profile', params: { name: n } })} role="button"><img class="avatar" src="${X.AV[i]}" width="40" height="40" alt=""><div class="tx"><b>${esc(n)}</b><span>19:${String(12 + i * 3)} 签到</span></div>${I('chev', 13).replace('<svg', '<svg class="chev"')}</div>`).join('')}</div>
          <div class="bc-pad" style="margin-top:12px"><button class="btn secondary"${at({ push: 'club-group-code', params: { clubId: 'c1' } })}>出示团码</button></div><div class="spacer"></div>`;
      }
      const btn = state === 'checked' ? '<button class="btn secondary" disabled>今天已签到</button>'
        : state === 'early' ? '<button class="btn primary" disabled>19:00 开放签到</button>'
          : state === 'no-location' ? `<button class="btn primary"${at({ toast: '已打开系统设置' })}>去设置里打开定位</button>`
            : near ? '<button class="btn primary" data-bcck>签到</button>' : '<button class="btn primary" disabled>到集合点 200 米内可签到</button>';
      return `${top}<div class="bc-pad" style="margin-top:14px">${btn}</div>
        ${X.note('lock', '只在签到时读取一次位置')}
        <div class="bc-hd"><b>亲临现场勋章</b><span>${state === 'checked' ? 7 : 6} 次</span></div>${medalRow(MEDAL, state === 'checked' ? 7 : 6, '次')}<div class="spacer"></div>`;
    },
    bind: (root) => {
      const b = root.querySelector('[data-bcck]'); if (!b) return;
      b.addEventListener('click', () => P.openDialog({ title: '允许「城瘾」使用你的位置？', msg: '只在签到时用一次', ok: '使用一次', cancel: '不允许', alert: true, then: X.then({ sheet: 'ck-stamp', cover: 1 }) }));
    },
    sheets: {
      'ck-stamp': () => ({ cover: true, html: `<div class="bc-stamp-wrap"><div class="bc-stamp"><small>亲临现场</small><b>外滩夜行</b><span>12.20 · 上海</span></div>
        <h2>签到成功</h2><p>第 7 次亲临现场 · 再来 3 次升银章</p></div>
        <div class="dock-legal"><button class="btn primary"${at(X.then({ state: 'checked', toast: '印章已放进护照' }))}>完成</button><button class="btn secondary"${at({ bcshare: { title: '我在外滩夜行现场', sub: '亲临现场 · 12.20 · 上海', img: EV.img } })}>分享</button></div>` }),
    },
  });

  /* R3 owner-1219f: direction A tokens (warm paper dark), NRC spacing, stamp cover, seal moment */
  const st = document.createElement('style');
  st.textContent = `
.bc-inv{height:100%;box-sizing:border-box;display:flex;flex-direction:column;padding:54px 0 30px;overflow:hidden}
.bc-inv-web{margin:2px auto 12px;display:inline-flex;align-self:center;gap:5px;align-items:center;padding:5px 14px;border-radius:12px;background:var(--raised);color:var(--ink2);font-size:13px}
/* direction A: the cover is a postage stamp (perforated paper edge) with the topic seal */
.bc-inv-cv{position:relative;height:262px;margin:0 20px;flex:0 0 auto;background:#EFE6D6;--perf:radial-gradient(circle at 6px 6px,transparent 3.4px,#000 3.8px);-webkit-mask:var(--perf) 0 0/12px 12px,linear-gradient(#000,#000) 6px 6px/calc(100% - 12px) calc(100% - 12px) no-repeat;mask:var(--perf) 0 0/12px 12px,linear-gradient(#000,#000) 6px 6px/calc(100% - 12px) calc(100% - 12px) no-repeat}
.bc-inv-cv .im{position:absolute;inset:11px;background:center/cover}
.bc-cv-st{position:absolute;left:22px;top:22px;padding:5px 11px;border-radius:14px;background:rgba(21,17,13,.66);backdrop-filter:blur(10px);-webkit-backdrop-filter:blur(10px)}
.bc-cv-st .r3-dot{color:#F2EBDF;font-weight:600;font-size:13px}
.bc-cv-seal{position:absolute;right:22px;bottom:22px;transform:rotate(-6deg)}
.bc-inv-club{display:flex;align-items:center;gap:12px;margin:16px 20px 0;padding:0;border:0;background:none;color:var(--ink);font:inherit;text-align:left;cursor:pointer;min-height:44px;flex:0 0 auto}
.bc-inv-club img{width:36px;height:36px;border-radius:10px;object-fit:cover;flex:0 0 auto}
.bc-inv-club span{display:flex;flex-direction:column;min-width:0;flex:1}.bc-inv-club b{font-size:15px;font-weight:600}.bc-inv-club small{font-size:13px;color:var(--ink3)}
.bc-inv-club>svg{color:var(--ink3);opacity:.7}
.bc-inv-t{font:700 28px/1.15 var(--sysd);letter-spacing:-.3px;margin:8px 20px 0;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden;flex:0 0 auto}
.bc-inv-rows{display:flex;flex-direction:column;gap:12px;margin:16px 20px 0}.bc-inv-rows>div{display:flex;gap:12px;align-items:flex-start;color:var(--r3-accent)}
.bc-inv-rows>div[role=button]{cursor:pointer}
.bc-inv-rows span{display:flex;flex-direction:column;min-width:0;color:var(--ink)}.bc-inv-rows b{font-size:16px;font-weight:500}.bc-inv-rows small{font-size:13px;color:var(--ink3)}
.bc-inv-who{display:flex;align-items:center;gap:10px;margin:14px 20px 0;padding:0;background:none;border:0;color:var(--ink);cursor:pointer;font:500 15px var(--sys);text-align:left;min-height:44px;flex:0 0 auto}
.bc-inv-fill{flex:1 1 0;min-height:8px}
.bc-inv-cta{display:flex;flex-direction:column;gap:10px;padding:0 20px}.bc-inv-cta .legal-pin{margin:0 4px;text-align:center;color:var(--ink3)}
.bc-tag{display:inline-block;padding:3px 10px;border-radius:10px;background:var(--raised);color:var(--ink2);font:600 12px var(--sys);white-space:nowrap}
.bc-tag.red{color:var(--red)}.bc-tag.orange{color:var(--orange)}.bc-tag.green{color:var(--green)}
.bc-g{margin-top:12px}
.bc-banner{display:flex;gap:12px;margin:20px;padding:14px 16px;border-radius:20px;background:var(--r3-card);align-items:flex-start}
.bc-banner.red{color:var(--red)}.bc-banner div{display:flex;flex-direction:column;gap:2px}.bc-banner span{color:var(--ink3);font-size:13px}
.bc-wall{display:grid;grid-template-columns:repeat(3,1fr);gap:3px;margin:0 20px;border-radius:18px;overflow:hidden}
.bc-wall button{aspect-ratio:1;border:0;background:center/cover;cursor:zoom-in}
.bc-gl .cell{min-height:64px}
.bc-gl .cell img.avatar{border-radius:50%;object-fit:cover;flex:0 0 auto}
.bc-cal-hd{display:flex;align-items:center;gap:14px;margin:8px 20px 0;padding:16px;border-radius:20px;background:var(--r3-card)}
.bc-cal-hd img{width:52px;height:52px;border-radius:14px;object-fit:cover;cursor:pointer}.bc-cal-hd .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:3px}
.bc-cal-hd b{font-size:17px}.bc-cal-hd span{font-size:13px;color:var(--ink3);line-height:1.35}.bc-cal-hd .btn{width:auto;padding:0 18px;flex:0 0 auto}
.bc-cr{display:flex;align-items:center;gap:14px;padding:10px 16px;min-height:72px;cursor:pointer;position:relative}
.bc-cr:active{background:var(--r3-press)}
.bc-cr+.bc-cr::before{content:"";position:absolute;top:0;left:76px;right:0;border-top:.5px solid var(--line)}
.bc-cr .dt{flex:0 0 46px;height:50px;border-radius:12px;background:var(--raised);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:2px}
.bc-cr .dt small{font-size:11px;color:var(--r3-accent);font-weight:700}.bc-cr .dt b{font:700 20px var(--sysd);line-height:1;font-variant-numeric:tabular-nums}
.bc-cr .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:3px}.bc-cr .tx b{font-size:16px;font-weight:600}.bc-cr .tx span{font-size:13px;color:var(--ink3)}
.bc-cr>svg{color:var(--ink3);opacity:.6;flex:0 0 auto}
.bc-ck-map{position:relative;height:260px;margin:0 20px;border-radius:24px;overflow:hidden}
.bc-ck-chip{position:absolute;left:12px;bottom:12px;display:inline-flex;gap:6px;align-items:center;padding:7px 12px;border-radius:14px;background:rgba(21,17,13,.66);backdrop-filter:blur(12px);-webkit-backdrop-filter:blur(12px);color:#F2EBDF;font-size:13px;font-weight:600}
.bc-ck-ev{margin:16px 20px 0;display:flex;flex-direction:column;gap:3px}.bc-ck-ev b{font:700 20px var(--sysd)}.bc-ck-ev span{font-size:14px;color:var(--ink3)}
.bc-medals{display:grid;grid-template-columns:repeat(4,1fr);gap:8px;margin:0 20px}
.bc-medals>div{background:var(--r3-card);border-radius:18px;padding:14px 4px 12px;display:flex;flex-direction:column;align-items:center;gap:5px}
.bc-medals>div:not(.on) .md{filter:grayscale(1) brightness(.55)}.bc-medals>div:not(.on) b{color:var(--ink3)}
.bc-medals b{font-size:14px}.bc-medals small{font-size:12px;color:var(--ink3)}
.bc-medals .md{width:42px;height:42px;border-radius:50%;display:grid;place-items:center;color:#15110D}
.md.bronze{background:linear-gradient(135deg,#E0A872,#9C5B2E)}.md.silver{background:linear-gradient(135deg,#F2F2F7,#8E8E93)}.md.gold{background:linear-gradient(135deg,#FFE27A,#C99400)}.md.plat{background:linear-gradient(135deg,#E5F4FF,#7FA8C9)}
/* stamp earned (direction A moment): the seal drops from 1.6x with the stamp spring, then rests at -6deg */
.bc-stamp-wrap{display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;min-height:70%;padding:90px 24px 0}
.bc-stamp{width:184px;height:184px;border-radius:26px;background:var(--r3-seal,#B8281F);color:var(--r3-on-seal,#FFF3EA);box-shadow:inset 0 0 0 7px rgba(255,243,234,.9),inset 0 0 0 10px var(--r3-seal,#B8281F),0 20px 50px rgba(184,40,31,.35);display:flex;flex-direction:column;align-items:center;justify-content:center;transform:rotate(-6deg);animation:bc-stamp .55s cubic-bezier(.32,1.6,.52,1) both}
.bc-stamp small{font-size:14px;letter-spacing:3px;font-weight:600}.bc-stamp b{font:900 32px "NotoSerifSC-Black","Songti SC","STSong","Noto Serif CJK SC",serif;margin:6px 0;letter-spacing:2px}.bc-stamp span{font-size:13px;opacity:.9}
.bc-stamp-wrap h2{font:700 28px var(--sysd);margin:34px 0 6px}.bc-stamp-wrap p{color:var(--ink3);margin:0;font-size:15px}
@keyframes bc-stamp{from{transform:rotate(-6deg) scale(1.6);opacity:0}60%{opacity:1}to{transform:rotate(-6deg) scale(1);opacity:1}}
@media (prefers-reduced-motion: reduce){.bc-stamp{animation:none}}
.phone.reduce-motion .bc-stamp{animation:none}
`;
  document.head.appendChild(st);
  Object.assign(window.__EN || {}, { '回复即同意《用户协议》《隐私政策》': 'By replying you agree to the Terms and Privacy Policy', ' / 人 · 开始前 24 小时可退': ' / person · refundable until 24 h before', '有人取消会按顺序补上': "You'll move up if someone drops out", '开始前 2 小时提醒你': "We'll remind you 2 h before", '照片墙仅来过的人可见': 'Photo wall: attendees only', '已付款原路退回': 'Payments are refunded', '已满 · 可候补': 'Full · waitlist open', '你会去': "You're going", '已在地图中打开': 'Opened in Maps', '仅回复过的人可见': 'Visible to people who replied', '回复后可见完整名单': 'Reply to see the full list', '名单里显示的名字': 'Name on the guest list', '用于活动变动通知': 'For event updates', '新活动发布后会出现在这里': 'New events will show up here', '新活动自动同步': 'New events sync automatically', '复制订阅链接': 'Copy subscription link', '新活动通知': 'New event alerts', '在城瘾 App 里签到': 'Check in with the Chein app', '到场签到，领「亲临现场」印章': 'Check in on site to earn the Been There seal', '再带 3 场升银章': '3 more to Silver', '只在签到时读取一次位置': 'Location is read once, at check-in', '只在签到时用一次': 'Used once, at check-in', '出示团码': 'Show group code', '还没到': 'Not here yet', '回复我去': 'Replied going' });
})(window.Proto);
