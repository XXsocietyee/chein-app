/* Bet 3 · club loop: event card / RSVP (also the landing page of a shared link), club calendar subscription,
   meetup check-in with the 亲临现场 stamp and leader medal levels.
   References: BFF RSVP's, Partiful / Luma, Apple Invites event settings, Givingli RSVP options, Pokémon GO
   Campfire check-in (see REFERENCES.md). Club words are the mini-program's (主理人 / 成员 / 集合点 / 签到). */
(function (P) {
  'use strict';
  const X = P.bcc; const { esc, I, at } = X;
  const ui = P.ui;

  const EV = {
    title: '外滩夜行 · 周五夜游', club: '外滩夜行俱乐部', host: '阿柚', img: 'assets/fe-night.jpg',
    date: '12月20日 周五', time: '19:30 – 21:30', place: '外白渡桥北堍', addr: '黄浦区中山东一路 · 集合点', link: 'chein.app/e/7K3Q',
    going: 12, interested: 5, cant: 3, cap: 20,
  };
  const nav = () => (X.cn()
    ? [{ t: 'Apple 地图', toast: '打开 Apple 地图' }, { t: '高德地图', toast: '打开高德地图' }, { t: '腾讯地图', toast: '打开腾讯地图' }]
    : [{ t: 'Apple 地图', toast: '打开 Apple 地图' }, { t: 'Google 地图', toast: '打开 Google 地图' }]);
  const price = () => (X.cn() ? '¥39 / 人 · 含一杯热饮' : '$5 / 人 · 含一杯热饮');
  const payer = () => (X.cn() ? '微信支付' : 'Apple Pay');

  const RSVP = { going: '我去', interested: '感兴趣', cant: '下次吧' };
  function rsvpPills(mine, link) {
    return `<div class="bc-rsvp" role="radiogroup" aria-label="回复">${['cant', 'interested', 'going'].map((k) => `<button role="radio" aria-checked="${mine === k}" class="${mine === k ? 'on' : ''}" data-bcrsvp="${k}"${link ? ' data-link="1"' : ''}>${RSVP[k]}</button>`).join('')}</div>`;
  }
  const row = (ic, b, s, on) => `<div class="bc-er"${on ? at(on) : ''}${on ? ' role="button"' : ''}><span class="ic">${ic}</span><div class="tx"><b>${b}</b>${s ? `<span>${s}</span>` : ''}</div>${on ? I('chev', 14) : ''}</div>`;

  P.page({
    id: 'club-event', title: '俱乐部活动', area: '俱乐部 · 聚会（新）', route: null,
    states: ['normal', 'going', 'interested', 'cant', 'from-link', 'link-going', 'paid', 'full', 'host', 'ended', 'cancelled', 'loading', 'error'],
    nav: ({ state }) => (state === 'from-link' || state === 'link-going' ? false : {
      title: '', clear: true,
      right: ['loading', 'error'].includes(state) ? [] : [{ icon: 'share', label: '分享', on: { bcshare: { title: EV.title, sub: `${EV.club} · ${EV.date} 19:30`, img: EV.img } } }].concat(state === 'host'
        ? [{ icon: 'gear', label: '活动设置', on: { sheet: 'ev-settings' } }]
        : [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '举报这场活动', destructive: true, push: 'report' }, { t: '复制链接', toast: '已复制链接' }, { t: '查看俱乐部', push: 'club-detail', params: { id: 'c1' } }] } } }]),
    }),
    render: ({ state }) => {
      if (state === 'loading') return ui.skeleton('detail');
      if (state === 'error') return ui.error({ title: '活动没能打开', detail: '网络开小差了，请稍后重试', label: '重新加载' });
      const link = state === 'from-link' || state === 'link-going';
      const mine = { going: 'going', interested: 'interested', cant: 'cant', 'link-going': 'going', host: 'going' }[state] || '';
      const ended = state === 'ended'; const cancelled = state === 'cancelled';
      const going = EV.going + (mine === 'going' && state !== 'host' ? 1 : 0);
      const parts = [];
      if (link) parts.push(`<div class="bc-web"><span>${I('lock', 12)} ${EV.link}</span></div><div class="bc-getapp"><img src="assets/fe-night.jpg" alt=""><div><b>城瘾</b><span>在 App 里签到、领印章、看照片</span></div><button class="btn secondary small"${at({ toast: X.cn() ? '正在打开 App Store' : '正在打开 App Store' })}>打开</button></div>`);
      parts.push(`<div class="bc-ev-top"><div class="bc-ev-cover" style="background-image:url(${EV.img})"></div>
        <h1 class="bc-ev-t">${esc(EV.title)}</h1>
        ${cancelled ? '<span class="bc-tag red">已取消</span>' : ended ? '<span class="bc-tag">已结束</span>' : state === 'full' ? '<span class="bc-tag orange">名额已满 · 可候补</span>' : ''}</div>`);
      parts.push(`<div class="bc-ers">
        ${row(`<img src="assets/club_apply_hero.jpg" alt="">`, esc(EV.club), '俱乐部活动', link ? null : { push: 'club-detail', params: { id: 'c1' } })}
        ${row(I('person', 18), `主理人 ${esc(EV.host)} 发起`, '')}
        ${row(I('calendar', 18), `${EV.date}`, EV.time, cancelled || ended ? null : X.calSheet())}
        ${row(I('pin', 18), EV.place, EV.addr, { asheet: { title: '导航到集合点', items: nav() } })}
        ${state === 'paid' ? row(I('ticket', 18), price(), `通过${payer()}付款 · 开始前 24 小时可退`) : ''}
        ${row(I('share', 18), EV.link, '没装城瘾也能打开这一页', { toast: '已复制链接' })}
        ${row(I('check', 18), `${going} 人去 · ${EV.interested} 人感兴趣`, state === 'full' ? `${EV.cap} 个名额已满` : `还有 ${EV.cap - going} 个名额`, { sheet: 'ev-guests' })}</div>`);
      parts.push(`<button class="bc-ev-faces" data-sheet="ev-guests" aria-label="查看谁会去">${X.faces(6, going - 6, 40)}</button>`);
      if (cancelled) parts.push(`<div class="bc-banner red">${I('warn', 18)}<div><b>主理人取消了这场活动</b><span>已付款的会原路退回，进度见订单详情</span></div></div>`);
      else if (ended) {
        parts.push(X.hd('照片墙', '28 张'));
        parts.push(`<div class="bc-wall">${['fe-night', 'shanghai-slice', 'city-camera', 'flavor-tour', 'treasure-hunter', 'midlife-day', 'heat-escape', 'home-bg', 'fe-night'].map((n, i) => `<button style="background-image:url(assets/${n}.jpg)"${at({ toast: `第 ${i + 1} 张 · ${X.PEOPLE[i]} 上传` })} aria-label="照片 ${i + 1}"></button>`).join('')}</div>
          <div class="bc-pad" style="margin-top:12px"><button class="btn secondary"${at({ toast: '已打开相册' })}>${I('camera', 18)} 上传我拍的照片</button></div>
          ${X.note('lock', '照片墙只对来过的人和俱乐部成员可见。')}
          <div class="bc-pad" style="margin-top:14px"><button class="btn primary"${at({ push: 'club-calendar' })}>看俱乐部下一场</button></div>`);
      } else if (state === 'host') {
        parts.push(`<div class="bc-host"><div class="row3"><div><b>${going}</b><span>去</span></div><div><b>${EV.interested}</b><span>感兴趣</span></div><div><b>2</b><span>待批准</span></div></div>
          <button class="btn secondary" data-sheet="ev-guests">管理来宾</button><button class="btn secondary"${at({ push: 'meetup-checkin', pstate: 'leader' })}>现场签到 · 领队</button></div>`);
      } else {
        parts.push(rsvpPills(mine, link));
        if (mine === 'going') {
          parts.push(`<div class="bc-yes"><b>${link ? '已回复：我去' : '你会去'}</b><span>活动开始前 2 小时提醒你</span></div>
            <div class="group bc-g">${ui.cell({ icon: 'calendar', title: '添加到日历', on: X.calSheet() })}${ui.cell({ icon: 'pin', title: '到场签到', sub: '开始前 30 分钟起，在集合点 200 米内签到，领「亲临现场」印章', on: { push: 'meetup-checkin', pstate: link ? 'no-app' : 'normal' } })}${ui.cell({ icon: 'people', title: '这场要组队玩 · 找队友', sub: '2–5 人一队，游戏结束自动解散', on: { push: 'pickup-teams' } })}</div>`);
          if (link) parts.push(`<div class="bc-pad"><button class="btn primary"${at({ toast: '正在打开 App Store' })}>下载城瘾，到场签到领印章</button></div>${X.note('info', '不下载也算回复成功。主理人会在名单里看到你。')}`);
        } else if (mine === 'interested') parts.push(X.note('bell', '名额快满或时间变动时提醒你。改主意了随时点「我去」。'));
        else if (mine === 'cant') parts.push(X.note('calendar', '下次俱乐部有新活动会通知你。订阅俱乐部日历，不错过下一场。'));
        else if (state === 'full') parts.push(X.note('people', '点「我去」会进候补，有人取消时按顺序补上并通知你。'));
      }
      if (!cancelled) {
        parts.push(X.hd('关于这场'));
        parts.push(`<p class="bc-p">从外白渡桥出发，沿着北外滩走一圈老建筑，路上玩一局 5 站城市定向。慢慢走，适合第一次来的朋友。结束后在老码头喝一杯。</p>`);
        parts.push(`<div class="group bc-g">${ui.cell({ icon: 'calendar', title: '俱乐部日历', sub: '接下来还有 3 场', on: { push: 'club-calendar' } })}</div>`);
      }
      return `<div class="bc-ev${link ? ' bc-fromlink' : ''}">${parts.join('')}<div class="spacer"></div></div>`;
    },
    bind: (root, ctx) => {
      root.addEventListener('click', (e) => {
        const b = e.target.closest('[data-bcrsvp]'); if (!b) return;
        const k = b.dataset.bcrsvp; P.haptic('selection');
        if (b.dataset.link) { if (k === 'going') P.openSheet('ev-link-reply'); else { P.toast(k === 'interested' ? '已标记感兴趣' : '已回复：下次吧'); root.querySelectorAll('[data-bcrsvp]').forEach((x) => x.classList.toggle('on', x === b)); } return; }
        if (ctx.state === 'paid' && k === 'going') { P.openDialog({ title: `支付 ${price().split(' · ')[0]}`, msg: `将通过${payer()}付款。开始前 24 小时可退。`, ok: '支付', alert: true, then: { state: 'going', toast: '已报名 · 票在票夹里' } }); return; }
        if (ctx.state === 'full' && k === 'going') { P.toast('已加入候补 · 第 2 位'); return; }
        P.nav.setState(ctx.state === k ? 'normal' : k);
      });
    },
    sheets: {
      'ev-guests': ({ state }) => {
        const host = state === 'host';
        const list = (names, extra) => `<div class="group bc-gl">${names.map((n, i) => `<div class="cell"><img class="avatar" src="${X.AV[i % X.AV.length]}" width="36" height="36" alt=""><div class="tx"><b>${esc(n)}</b>${extra ? `<span>${extra(i)}</span>` : ''}</div>${host && extra === pend ? `<button class="btn secondary small"${at({ toast: `已拒绝 ${n}` })}>拒绝</button><button class="btn primary small"${at({ toast: `已批准 ${n}` })}>批准</button>` : ''}</div>`).join('')}</div>`;
        const pend = () => '想跟一次夜行 · 刚刚';
        const tabs = ['去 · ' + EV.going, '感兴趣 · ' + EV.interested, '下次吧 · ' + EV.cant].concat(host ? ['待批准 · 2'] : []);
        return { tall: true, title: '谁会去', sub: EV.title, html: `<div class="bc-pad">${ui.seg(tabs, 0, 'evg')}</div>
          ${ui.pane('evg', 0, list(X.PEOPLE.slice(0, EV.going), (i) => (i === 0 ? '主理人' : i < 3 ? '俱乐部成员' : '')))}
          ${ui.pane('evg', 1, list(X.PEOPLE.slice(4, 4 + EV.interested)))}
          ${ui.pane('evg', 2, list(X.PEOPLE.slice(8, 8 + EV.cant)))}
          ${host ? ui.pane('evg', 3, list(['Leo', '豆豆'], pend)) : ''}
          <p class="bc-foot">来宾名单只对回复过的人可见。</p>` };
      },
      'ev-link-reply': () => ({ tall: true, title: '回复：我去', sub: `${EV.title} · ${EV.date} 19:30`, html: `<div class="bc-pad gap12">
        <div class="field"><label>你的名字</label><input placeholder="主理人会在名单里看到它" value=""></div>
        <div class="field"><label>${X.cn() ? '手机号' : '邮箱'}</label><input placeholder="${X.cn() ? '用于活动变动通知' : '用于活动变动通知（邮件）'}" inputmode="${X.cn() ? 'tel' : 'email'}"></div>
        <p class="legal-pin">回复即表示同意《用户协议》和《隐私政策》。联系方式只给主理人发通知用。</p>
        <button class="btn primary"${at({ busy: '', 'busy-then': { state: 'link-going' } })}>回复</button></div>` }),
      'ev-settings': () => ({ tall: true, title: '活动设置', html: `<div class="group-title">来宾</div><div class="group">
          ${ui.cell({ title: '每人可带朋友', value: '+1', on: { asheet: { title: '每人可带朋友', items: ['不可以', '+1', '+2', '+3', '+4'].map((t) => ({ t, toast: '已设为 ' + t })) } } })}
          ${ui.cell({ title: '需要我批准', toggle: true })}</div><div class="group-foot">打开后，新回复要你批准才算报名成功。</div>
        <div class="group-title">隐私</div><div class="group">${ui.cell({ title: '来宾名单只对来宾可见', toggle: true })}${ui.cell({ title: '只对俱乐部成员开放', toggle: false })}</div>
        <div class="group-foot">关掉「只对俱乐部成员开放」后，拿到链接的人都能回复。</div>
        <div class="group-title">名额</div><div class="group">${ui.cell({ title: '名额上限', value: `${EV.cap} 人`, on: { asheet: { title: '名额上限', items: ['10 人', '20 人', '30 人', '不限'].map((t) => ({ t, toast: '名额上限 ' + t })) } } })}${ui.cell({ title: '满员后开放候补', toggle: true })}</div>
        <div class="group-title">活动管理</div><div class="group">${ui.cell({ title: '复制这场活动', on: { toast: '已复制为新活动草稿' } })}${ui.cell({ title: '暂停回复', toggle: false })}
          ${ui.cell({ title: '取消活动', destructive: true, on: { dialog: { title: '取消这场活动？', msg: '已回复的人会收到通知，已付款的原路退回。', ok: '取消活动', cancel: '再想想', danger: true, alert: true, then: { state: 'cancelled' } } } })}</div><div style="height:16px"></div>` }),
    },
  });

  /* ======================= club-calendar ======================= */
  const UP = [
    ['12', '20', '外滩夜行 · 周五夜游', '周五 19:30 · 外白渡桥北堍', 'going', 'normal'],
    ['12', '27', '苏州河胶片散步', '周六 14:00 · 四行仓库', 'interested', 'interested'],
    ['01', '03', '新年第一局 · 豫园寻宝', '周六 10:00 · 豫园九曲桥', '', 'paid'],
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
      const rowEv = ([m, d, t, s, mine, st]) => `<div class="bc-cr"${at({ push: 'club-event', pstate: st })} role="button"><div class="dt"><small>${m} 月</small><b>${d}</b></div><div class="tx"><b>${esc(t)}</b><span>${esc(s)}</span></div>${mine ? `<span class="bc-tag${mine === 'going' ? ' green' : ''}">${RSVP[mine]}</span>` : ''}${I('chev', 14)}</div>`;
      return `${head}<div class="bc-hd"><b>接下来</b><span>3 场</span></div><div class="group bc-g">${UP.map(rowEv).join('')}</div>
        <div class="bc-hd"><b>过去的活动</b><span>8 场</span></div><div class="group bc-g">${rowEv(['12', '13', '外滩夜行档案 · 霓虹拾光', '周五 19:30 · 照片墙 28 张', '', 'ended'])}${rowEv(['12', '06', '北外滩老建筑漫步', '周六 15:00 · 照片墙 41 张', '', 'ended'])}</div>
        ${X.note('info', '订阅用的是标准日历订阅链接（webcal），iPhone、Mac、Google 日历都能用。')}<div class="spacer"></div>`;
    },
    sheets: {
      'cal-sub': ({ state }) => `<h4>订阅俱乐部日历</h4><div class="group">
        ${ui.cell({ icon: 'calendar', title: X.cn() ? '订阅到 iOS 日历' : '订阅到 Apple 日历', sub: '新活动和时间变动自动同步', on: { state: 'subscribed' } })}
        ${X.cn() ? '' : ui.cell({ icon: 'calendar', title: '订阅到 Google 日历', sub: '复制订阅链接后在 Google 日历里添加', on: { toast: '已复制订阅链接' } })}
        ${ui.cell({ icon: 'bell', title: '在城瘾里关注', sub: '有新活动时通知我', toggle: state === 'subscribed' })}</div>
        ${state === 'subscribed' ? `<div class="pad"><button class="btn line"${at({ state: 'normal' })}>取消订阅</button></div>` : '<div style="height:12px"></div>'}`,
    },
  });

  /* ======================= meetup-checkin ======================= */
  const MEDAL = [['铜', 1], ['银', 10], ['金', 25], ['铂金', 50]];
  const LEAD = [['铜', 3], ['银', 10], ['金', 30]];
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
      if (!X.stampBound) { X.stampBound = true; document.addEventListener('click', (e) => { if (!e.target.closest('[data-bcstamp]')) return; P.closeOverlays(); setTimeout(() => P.openSheet('ck-stamp', false, true), 320); }); }
      const b = root.querySelector('[data-bcck]'); if (!b) return;
      b.addEventListener('click', () => P.openDialog({ title: '允许「城瘾」使用你的位置？', msg: '只在签到时用一次，确认你在集合点附近。', ok: '使用一次', cancel: '不允许', alert: true, then: { bcstamp: '1' } }));
    },
    sheets: {
      'ck-stamp': () => ({ cover: true, html: `<div class="bc-stamp-wrap"><div class="bc-stamp"><small>亲临现场</small><b>外滩夜行</b><span>12.20 · 上海</span></div>
        <h2>签到成功</h2><p>第 7 次亲临现场 · 再来 3 次升银章</p></div>
        <div class="dock-legal"><button class="btn primary"${at({ state: 'checked' })}>完成</button><button class="btn line"${at({ bcshare: { title: '我在外滩夜行现场', sub: '亲临现场 · 12.20 · 上海', img: EV.img } })}>分享</button></div>` }),
    },
  });

  const st = document.createElement('style');
  st.textContent = `
.bc-ev{padding-top:58px}.bc-ev.bc-fromlink{padding-top:0}
.bc-web{position:sticky;top:0;z-index:3;padding:54px 16px 8px;background:rgba(28,28,30,.92);backdrop-filter:blur(20px);text-align:center}
.bc-web span{display:inline-flex;gap:5px;align-items:center;padding:6px 14px;border-radius:12px;background:#2C2C2E;color:var(--ink2);font-size:13px}
.bc-getapp{display:flex;gap:10px;align-items:center;margin:10px 16px 0;padding:10px 12px;border-radius:16px;background:#1C1C1E}
.bc-getapp img{width:38px;height:38px;border-radius:10px;object-fit:cover}.bc-getapp div{flex:1;display:flex;flex-direction:column}
.bc-getapp b{font-size:14px}.bc-getapp span{font-size:12px;color:#8E8E93}.bc-getapp .btn{width:auto;padding:0 16px}
.bc-ev-top{display:flex;flex-direction:column;align-items:center;padding:14px 24px 4px;text-align:center}
.bc-ev-cover{width:150px;height:150px;border-radius:30px;background:center/cover;box-shadow:0 18px 50px rgba(0,0,0,.5)}
.bc-ev-t{font:700 26px/1.2 var(--sysd);margin:18px 0 6px;letter-spacing:-.3px}
.bc-tag{display:inline-block;padding:3px 10px;border-radius:10px;background:#2C2C2E;color:var(--ink2);font:600 12px var(--sys);white-space:nowrap}
.bc-tag.red{background:rgba(255,69,58,.18);color:#FF6961}.bc-tag.orange{background:rgba(255,159,10,.18);color:#FFB340}.bc-tag.green{background:rgba(48,209,88,.18);color:#5BE584}
.bc-ers{margin:12px 16px 0;display:flex;flex-direction:column}
.bc-er{display:flex;align-items:center;gap:12px;padding:9px 4px;cursor:default}.bc-er[role="button"]{cursor:pointer}
.bc-er .ic{flex:0 0 28px;height:28px;display:grid;place-items:center;color:var(--ink3)}.bc-er .ic img{width:26px;height:26px;border-radius:8px;object-fit:cover}
.bc-er .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:1px}.bc-er .tx b{font-size:15px;font-weight:500}.bc-er .tx span{font-size:13px;color:#8E8E93}
.bc-er>svg{color:#636366}
.bc-ev-faces{display:block;margin:6px 20px 0;padding:6px 0;background:none;border:0;cursor:pointer}
.bc-rsvp{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;margin:18px 16px 0}
.bc-rsvp button{height:46px;border-radius:23px;border:1.5px solid rgba(255,255,255,.22);background:none;color:var(--ink);font:600 15px var(--sys);cursor:pointer;transition:transform .3s var(--spring),background .2s}
.bc-rsvp button:active{transform:scale(.96)}.bc-rsvp button.on{background:#fff;color:#000;border-color:#fff}
.bc-yes{margin:14px 20px 0;display:flex;flex-direction:column;gap:2px}.bc-yes b{font-size:16px;color:#5BE584}.bc-yes span{font-size:13px;color:#8E8E93}
.bc-g{margin-top:12px}
.bc-p{margin:0 20px;color:var(--ink2);font-size:15px;line-height:1.55}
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
