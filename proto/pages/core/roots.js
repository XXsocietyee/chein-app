/* Core: the six tab roots + login. Reference implementation for every other page module. */
(function (P) {
  const { ui, data } = P;
  const I = P.icon;

  P.page({
    id: 'home', title: '首页', area: '核心', route: '/pages/index/index', nav: false,
    states: ['normal', 'loading', 'error', 'signed-out'],
    refs: { normal: 'A04-index-logout', loading: 'A02-index-skeleton', error: 'A03-index-error', 'signed-out': 'A04-index-logout' },
    render: ({ state }) => {
      const menu = [['推荐主题', "EDITOR'S PICKS", { push: 'topic-list' }], ['附近活动', 'NEARBY', { push: 'activity-list' }], ['成为俱乐部', 'CLUBS', { push: 'club-apply' }], ['成为商家', 'MERCHANTS', { push: 'merchant-intro' }], ['圣诞颂歌', 'CHRISTMAS CAROL', { push: 'xmas-intro' }]];
      const item = ([cn, en, on], big) => `<div class="hm${big ? ' big' : ''}" tabindex="0"${ui.attrs(on)}><b>${cn}</b><i>${en}</i></div>`;
      let body;
      if (state === 'loading') body = `<div class="gap12" style="margin-top:20px">${'<div class="sk" style="height:30px;width:60%"></div>'.repeat(5)}</div>`;
      else if (state === 'error') body = `<div class="banner err" style="margin:20px 0">${I('warn', 16)}首页内容加载失败 <button class="link" data-state="normal" style="margin-left:auto">重试</button></div>${menu.map((m) => item(m)).join('')}`;
      else body = menu.map((m) => item(m)).join('') + `<div style="height:48px"></div>${item(['开始探索', 'START EXPLORING', { tab: 'roam' }], true)}${state === 'signed-out' ? item(['登录城印', 'SIGN IN', { push: 'login' }], true) : item(['我的票夹', 'MY TICKETS', { push: 'ticket-wallet' }], true)}`;
      return `<div class="home-bg"></div><div class="home-c"><div class="between"><span>${I('logo', 30)}</span><button class="avatar-btn" ${ui.attrs(state === 'signed-out' ? { push: 'login' } : { tab: 'me' })} aria-label="我的"><img src="${data.me.avatar}" alt="" style="width:40px;height:40px"></button></div><div class="wordmark">CHEIN</div>${body}</div><button class="glass-btn down" data-push="home-feed" aria-label="更多">${I('down', 20)}</button>`;
    },
  });

  P.page({
    id: 'roam', title: '漫游', area: '核心', route: '/pages/roam/index',
    states: ['normal', 'no-permission', 'empty', 'signed-out'],
    refs: { normal: 'B01-roam-intro', 'no-permission': 'B03-roam-noperm', empty: 'B04-roam-notrack' },
    bg: 'map:assets/gameplay/map-9914601-dark.jpg',
    nav: { title: '', left: `<img class="roam-ava" src="${P.data.me ? P.data.me.avatar : 'assets/avatar.jpg'}" alt="我的" data-tab="me">`, right: [{ icon: 'pin', label: '定位', on: { push: 'city-picker' } }, { icon: 'map', label: '地图', on: { push: 'roam-map' } }] },
    render: ({ state }) => {
      const pins = state === 'signed-out' || state === 'no-permission' ? '' : `<div class="roam-pins"><span class="roam-me" style="left:52%;top:47%"></span>${[[24, 40, 'flag', 'activity-detail'], [78, 36, 'camera', 'activity-detail'], [66, 60, 'star', 'activity-detail'], [33, 63, 'route', 'roam-start']].map(([x, y, ic, to]) => `<span class="roam-pin" style="left:${x}%;top:${y}%" data-push="${to}" role="button" aria-label="地图标记">${I(ic, 15)}</span>`).join('')}</div>`;
      if (state === 'signed-out') return `<div class="lt">漫游</div>${ui.signedOut({ detail: '登录后开始漫游，点亮你走过的城市' })}`;
      const perm = state === 'no-permission' ? `<div class="banner">${I('pin', 16)}开启定位后才能点亮附近的街区 <button class="link" data-dialog='{"title":"允许城印使用你的位置？","msg":"用于显示附近路线和点亮城市地图","ok":"允许","then":{"state":"normal"}}' style="margin-left:auto">开启</button></div>` : '';
      const tickets = state === 'empty'
        ? ui.empty({ icon: 'route', title: '还没有漫游路线', detail: '从附近活动或主题里选一条，开始你的第一次漫游', action: { label: '去看看主题', on: { push: 'topic-list' } } })
        : `<div class="hscroll">${data.topics.slice(0, 3).map((t, i) => `<div class="ticket" data-push="roam-start" data-params='{"id":"${t.id}"}'><div class="stub" style="background:${['#62B26F', '#5B8DEF', '#E8A23A'][i]}">${I(['route', 'compass', 'flag'][i], 26)}<small>NO.0${i + 1}</small></div><div class="body"><b>${t.title}</b><span>${t.sub}</span></div></div>`).join('')}</div><div class="dots"><i class="on"></i><i></i><i></i></div>`;
      return `${pins}<div class="roam-c"><div class="lt">漫游</div>${perm}<div class="roam-tabs">${ui.seg(['开始漫游', '漫游护照'], 0, 'roamseg', 'plain').replace('margin:0 16px', '')}</div>${ui.pane('roamseg', 0, tickets)}${ui.pane('roamseg', 1, `<div class="pad"><div class="card gap8" style="background:rgba(28,28,30,.72);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px)" data-push="roam-passport"><div class="between"><b>上海 · 已点亮 12%</b>${I('chev', 14)}</div><div class="muted small">38 个街区 · 6 枚城市印章 · 3 条路线</div></div></div>`)}
        <div style="height:300px"></div>
        <div class="sec"><h3>附近活动<span>本城推荐</span></h3><button class="link" data-push="activity-list">全部 ${I('chev', 14)}</button></div>
        <div class="hscroll">${data.activities.map((a) => `<div class="pcard" style="width:250px;height:170px;background-image:url(${a.img})" data-push="activity-detail" data-params='{"id":"${a.id}"}'><div class="cap"><b>${a.title}</b><span>${a.when} · ${a.where}</span></div></div>`).join('')}</div></div>`;
    },
  });

  /* 俱乐部 — clubs only. Posts are a separate page (post-feed) per owner review 12-11. */
  P.page({
    id: 'clubs', title: '俱乐部', area: '核心', route: '/pages/talent/list/index',
    states: ['normal', 'loading', 'empty', 'signed-out'],
    refs: { normal: 'A14-talent-mine-content', empty: 'A16-talent-nearby-empty' },
    bg: () => data.clubs[0] && data.clubs[0].img,
    nav: { left: `<button class="glass-btn" data-push="notifications" aria-label="通知">${P.icon('bell', 21)}</button>`, right: [{ icon: 'bubble', label: '帖文', on: { push: 'post-feed' } }, { icon: 'search', label: '搜索', on: { push: 'search' } }] },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后加入俱乐部、参加近期团' });
      const card = (c) => `<div class="pcard club-card" style="background-image:url(${c.img})" data-push="club-detail" data-params='{"id":"${c.id}"}'><span class="tl chip">${P.icon('pin', 12)}${c.city}</span><div class="cap"><b>${c.name}</b><span>${P.icon('people', 13)} ${c.members} 位成员 · ${c.groups} 个近期团</span><div style="margin-top:8px"><span class="chip">${c.free ? '免费加入' : '需申请'}</span></div></div></div>`;
      const list = (arr) => state === 'loading' ? ui.skeleton('cards') : state === 'empty'
        ? ui.empty({ icon: 'people', title: '附近还没有俱乐部', detail: '创建一个，邀请朋友一起玩', action: { label: '创建俱乐部', on: { push: 'club-create' } } })
        : arr.map(card).join('');
      return `${ui.seg(['推荐', '我加入的', '附近'], 0, 'cl', 'wide')}
        <div class="between" style="margin:20px 16px 14px"><b style="font:700 18px var(--sysd)">创建你自己的俱乐部</b><button class="btn secondary small" data-push="club-create">创建俱乐部</button></div>
        ${ui.pane('cl', 0, list(data.clubs))}${ui.pane('cl', 1, list(data.clubs.slice(0, 1)))}${ui.pane('cl', 2, list(data.clubs.slice().reverse()))}`;
    },
  });

  /* 帖文 — the post feed, split out of 俱乐部. */
  P.page({
    id: 'post-feed', title: '帖文', area: '核心', route: '/pages/talent/list/index?tab=post',
    states: ['normal', 'loading', 'empty', 'signed-out'],
    refs: { normal: 'A10-square-detail-normal' },
    nav: { right: [{ icon: 'plus', label: '发帖', on: { push: 'post-compose' } }] },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后查看和发布帖文' });
      if (state === 'loading') return ui.skeleton('cards');
      if (state === 'empty') return ui.empty({ icon: 'bubble', title: '还没有帖文', detail: '发第一条，分享你在城市里的发现', action: { label: '发帖', on: { push: 'post-compose' } } });
      const posts = data.posts.map((p) => `<div class="card" style="margin:0 16px 12px;background:rgba(28,28,30,.78)" data-push="post-detail" data-params='{"id":"${p.id}"}'><div class="row" style="margin-bottom:8px"><img class="avatar" src="${data.me.avatar}" width="32" height="32" alt=""><div><b class="small">${p.who}</b><div class="tiny faint">${p.where} · ${p.when}</div></div></div><p style="margin:0 0 10px">${p.text}</p><div class="pcard" style="height:150px;background-image:url(${p.img})"></div><div class="row" style="margin-top:10px;gap:18px"><button class="link muted" data-toggle="已点赞" style="color:var(--ink2)">${P.icon('heart', 16)} ${p.likes}</button><span class="small muted">${P.icon('bubble', 16)} ${p.comments}</span></div></div>`).join('');
      return `${ui.seg(['推荐', '关注', '同城'], 0, 'pf', 'wide')}<div style="height:14px"></div>${ui.pane('pf', 0, posts)}${ui.pane('pf', 1, posts)}${ui.pane('pf', 2, posts)}`;
    },
  });

  P.page({
    id: 'template', title: '模板', area: '核心', route: '/pages/template/index',
    states: ['normal', 'loading', 'empty'],
    refs: { normal: 'B59-template-index', empty: 'B45-template-intro' },
    bg: () => data.topics[0] && data.topics[0].img,
    nav: { left: `<button class="glass-btn" data-push="notifications" aria-label="通知">${P.icon('bell', 21)}</button>` },
    render: ({ state }) => {
      const top = `<div class="row" style="margin:2px 16px 14px;gap:16px;align-items:flex-end">${ui.seg([{ t: '主题', icon: 'assets/core/tpl-tab-topic.svg' }, { t: '玩法', icon: 'assets/core/tpl-tab-game.svg' }], 0, 'tm', 'icon')}<div class="searchf" style="flex:1;margin:0 0 10px" data-push="search">${P.icon('search', 16)}搜索主题与玩法</div></div>`;
      if (state === 'loading') return top + ui.skeleton('cards');
      if (state === 'empty') return top + ui.empty({ icon: 'sparkle', title: '还没有可用的模板', detail: '换个分类看看，或者自己发布一个', action: { label: '发布模板', on: { sheet: 'publish' } } });
      const list = (arr) => arr.map((t) => `<div class="lrow" data-push="template-detail" data-params='{"id":"${t.id}"}'><img src="${t.img}" alt=""><div class="tx"><b>${t.title}</b><div class="s">${t.sub}</div><div class="m"><span class="chip green">${t.tag}</span>${t.meta}</div></div></div>`).join('');
      return `${top}<div class="hscroll">${data.topics.slice(0, 3).map((t) => `<div class="pcard" style="width:300px;height:190px;background-image:url(${t.img})" data-push="template-detail" data-params='{"id":"${t.id}"}'><div class="cap"><span class="chip green">${t.tag}</span><b style="margin-top:6px">${t.title}</b><span>${t.meta}</span></div></div>`).join('')}</div><div class="dots"><i class="on"></i><i></i><i></i></div>
        ${ui.chips(['全部', '城市探索', '生存逃脱', '怀旧', '约会'])}
        ${ui.pane('tm', 0, `<div class="sec"><h3>全部主题</h3><button class="link" data-push="topic-list">更多 ${P.icon('chev', 14)}</button></div>${list(data.topics.slice(0, 5))}<div class="sec"><h3>两小时内玩完</h3></div>${list(data.topics.slice(3))}`)}
        ${ui.pane('tm', 1, `<div class="sec"><h3>全部玩法</h3></div>${list(data.topics.slice(5).concat(data.topics.slice(0, 2)))}`)}
        <div style="position:sticky;bottom:178px;height:0;z-index:30"><button class="glass-btn" style="position:absolute;right:16px;bottom:0;width:56px;height:56px;border-radius:28px;background:#F8F8F8;color:#0A0A0A" data-sheet="publish" aria-label="发布">${P.icon('plus', 24)}</button></div>`;
    },
  });

  P.page({
    id: 'me', title: '主页', area: '核心', route: '/pages/member/index/index',
    bg: 'assets/member/profile-hero.jpg',
    states: ['normal', 'empty', 'loading', 'signed-out'],
    refs: { normal: 'A32-member-home-player', empty: 'A34-member-home-empty' },
    nav: { left: `<button class="glass-btn" data-push="settings" aria-label="设置">${P.icon('gear', 21)}</button>`, right: [{ icon: 'qr', label: '我的二维码', on: { sheet: 'myqr' } }] },
    sheets: { myqr: () => `<h4>我的城印码</h4><div class="pad gap12" style="align-items:center;text-align:center"><div style="width:200px;height:200px;border-radius:20px;background:#fff;display:grid;place-items:center;color:#000">${P.icon('qr', 150)}</div><div class="muted small">让朋友扫一扫，加你为好友</div><button class="btn primary" data-toast="已保存到相册">保存图片</button></div>` },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut();
      if (state === 'loading') return ui.skeleton('profile');
      const m = data.me;
      const mine = state === 'empty'
        ? ui.empty({ icon: 'ticket', title: '还没有订单和项目', detail: '去发现一个感兴趣的主题吧', action: { label: '去逛逛', on: { tab: 'publish' } } })
        : `<div class="sec"><h3>我的订单</h3><button class="link" data-push="order-list">${P.icon('chev', 16)}</button></div><div class="pcard" style="margin:0 16px;width:230px;height:140px;background-image:url(assets/fe-night.jpg)" data-push="order-detail" data-params='{"id":"o1"}'><div class="cap"><b>外滩夜行路线</b></div></div>
          <div class="sec"><h3>我的项目</h3><button class="link" data-push="my-projects">管理全部 ${P.icon('chev', 14)}</button></div>
          <div class="group">${ui.cell({ title: '外滩夜行档案', sub: '8月1日 · 已发布', on: { push: 'project-detail' } })}${ui.cell({ icon: 'sparkle', title: '视频悬赏', sub: '参与城市影像征集', on: { push: 'video-bounty' } })}</div>`;
      return `<div class="row" style="margin:6px 16px 18px;gap:14px"><div style="position:relative" data-push="profile-edit"><img class="avatar" src="${m.avatar}" width="74" height="74" alt="头像" style="box-shadow:0 0 0 2px var(--purple)"><span class="glass-btn" style="position:absolute;right:-6px;top:-6px;min-width:26px;height:26px;padding:0">${P.icon('pencil', 12)}</span></div><div><b style="font:700 22px var(--sysd)">${m.name}</b><div class="small muted">${m.level}</div><div class="tiny muted">${P.icon('pin', 12)} ${m.city} · 连续探索 ${m.streak} 天</div></div></div>
        <div class="stat" style="margin:0 16px 18px"><div data-push="follow-list" style="cursor:pointer"><b>${m.following}</b><span>关注</span></div><div data-push="follow-list" data-params='{"tab":1}' style="cursor:pointer"><b>${m.fans}</b><span>粉丝</span></div></div>
        <div class="pad" style="margin-bottom:18px"><button class="btn primary" data-push="ticket-wallet">${P.icon('ticket', 18)}票夹</button></div>
        ${ui.seg(['我的', '成就', '关于'], 0, 'mes')}
        ${ui.pane('mes', 0, mine)}
        ${ui.pane('mes', 1, `<div style="height:16px"></div><div class="group">${ui.cell({ icon: 'medal', title: '城市点亮 12%', sub: '上海 · 已点亮 38 个街区', on: { push: 'roam-passport' } })}${ui.cell({ icon: 'star', title: '徽章墙', sub: '已获得 6 枚', on: { push: 'badges' } })}${ui.cell({ icon: 'sparkle', title: '成长中心', sub: 'Lv.1 · 再 120 经验升级', on: { push: 'growth' } })}</div>`)}
        ${ui.pane('mes', 2, `<div style="height:16px"></div><div class="group">${ui.cell({ title: '个人简介', sub: '喜欢在城市里慢慢走的人。', on: { push: 'profile-edit' } })}${ui.cell({ title: '常驻城市', value: '上海', on: { push: 'city-picker' } })}</div>`)}`;
    },
  });

  P.page({
    id: 'channel', title: '频道', area: '核心', route: null,
    states: ['normal', 'empty', 'signed-out'],
    nav: { left: '<span></span>', right: [{ icon: 'plus', label: '新建', on: { asheet: { items: [{ t: '新建群聊', push: 'channel-create' }, { t: '扫一扫加入', toast: '打开扫码' }] } } }] },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后查看俱乐部频道和消息' });
      if (state === 'empty') return `<div class="searchf">${P.icon('search', 16)}搜索频道和消息</div>${ui.empty({ icon: 'bubble', title: '还没有频道', detail: '加入俱乐部后，这里会出现俱乐部频道', action: { label: '去发现俱乐部', on: { tab: 'clubs' } } })}`;
      const rows = [['夜', '#2F5E3A', '外滩夜行俱乐部', '21:04', '群主：今晚 19:30 老码头集合', 3], ['摄', '#3A4C7A', '苏州河摄影社', '昨天', '阿柚：第二站的照片已上传', 0], ['圣', '#7A3A3A', '圣诞颂歌 · 城市夜游', '周一', '活动通知：线索更新', 1], ['印', '#555', '城印官方', '12月8日', '新的城市主题上线了', 0]];
      return `<div class="searchf" style="margin-bottom:8px">${P.icon('search', 16)}<input placeholder="搜索频道和消息" aria-label="搜索频道"></div>${rows.map(([a, c, n, t, m, u]) => `<div class="lrow" data-push="channel-chat" data-params='{"name":"${n}"}'><span style="width:46px;height:46px;border-radius:14px;background:${c};display:grid;place-items:center;font:700 18px var(--sysd);flex:0 0 auto">${a}</span><div class="tx"><div class="between"><b>${n}</b><span class="tiny faint">${t}</span></div><div class="between"><span class="s">${m}</span>${u ? `<span class="badge">${u}</span>` : ''}</div></div></div>`).join('')}`;
    },
  });

  P.page({
    id: 'login', title: '登录', area: '核心', route: '/pages/login/index',
    states: ['normal', 'submitting', 'error'],
    nav: { title: '' },
    render: ({ state }) => `<div class="lt">登录城印</div><div class="subtitle">同步你的票夹、俱乐部和城市印记</div>
      <div class="field${state === 'error' ? ' err' : ''}"><label>手机号</label><input inputmode="tel" value="${state === 'normal' ? '' : '138 0000 0000'}" placeholder="请输入手机号"><div class="hint">${state === 'error' ? '验证码错误，请重新获取' : '我们会发送 6 位验证码'}</div></div>
      <div class="field"><label>验证码</label><div class="row"><input inputmode="numeric" placeholder="6 位验证码" style="flex:1"><button class="btn secondary small" data-busy data-busy-then='{"toast":"验证码已发送"}'>获取验证码</button></div></div>
      <div class="pad gap12" style="margin-top:20px"><button class="btn primary${state === 'submitting' ? ' busy' : ''}" data-busy data-busy-then='{"tab":"me"}'>${state === 'submitting' ? '' : '登录'}</button><button class="btn secondary" data-busy data-busy-then='{"tab":"me"}'> 通过 Apple 登录</button><div class="tiny faint" style="text-align:center">登录即表示同意 <button class="link tiny" data-push="legal">用户协议</button> 和 <button class="link tiny" data-push="legal">隐私政策</button></div></div>`,
  });
})(window.Proto);
