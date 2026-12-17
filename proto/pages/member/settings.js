/* Member lane — settings pages: settings (shezhi), about, marketing, privacy, legal (agreement), deregister. */
(function (P) {
  const { ui } = P;
  const M = P.member;
  const I = P.icon;
  const esc = P.esc;
  const A = ui.attrs;
  const S = M.store;
  const L = (zh, en) => M.L(zh, en);

  /* ============ settings · /pages/shezhi/shezhi ============ */
  P.page({
    id: 'settings', title: '设置', area: '我的', route: '/pages/shezhi/shezhi',
    states: ['normal', 'signed-out', 'no-permission', 'club', 'offline'],
    refs: { normal: 'A59-shezhi-club', club: 'A59-shezhi-club' },
    nav: { title: '' },
    sheets: {
      howto: () => `<h4>${L('城瘾玩法', 'How CHEIN works')}</h4><div class="pad gap12">${[['route', '选一条主题路线', '在模板或附近活动里挑一条感兴趣的城市路线'], ['ticket', '报名并拿到票', '票夹里的票就是你的入场凭证'], ['compass', '到点打卡、解谜', '按线索走到地点，完成任务获得积分'], ['medal', '点亮城市', '收集徽章与邮票，在成长中心查看足迹']].map(([ic, t, d], i) => `<div class="opt" data-close data-toast="第 ${i + 1} 步：${t}"><span class="ic">${I(ic, 20)}</span><div><b>${t}</b><span>${d}</span></div></div>`).join('')}<button class="btn primary" data-close data-tab="roam">开始探索</button></div>`,
      ai: () => {
        const rows = S.aiRecords === null ? [['外滩夜行 · 线索助手', '12月10日 21:40 · 6 条对话'], ['寻味城市 · 店铺推荐', '12月6日 13:12 · 3 条对话'], ['发布主题 · 文案润色', '11月29日 18:03 · 9 条对话']] : S.aiRecords;
        return { full: true, html: `<h4>AI 对话记录</h4>${rows.length ? `<div class="group">${rows.map(([t, s]) => ui.cell({ icon: 'sparkle', title: t, sub: s, on: { toast: '打开：' + t } })).join('')}</div><div class="group-foot">AI 生成内容仅供参考，记录保留 90 天</div><div class="pad" style="margin-top:20px"><button class="btn danger" data-dialog='${esc(JSON.stringify({ title: '清空全部 AI 对话记录？', msg: '清空后无法恢复', danger: true, ok: '清空', then: { mact: 'clearAi', toast: '已清空' } }))}'>清空全部记录</button></div>` : ui.empty({ icon: 'sparkle', title: '还没有 AI 对话记录' })}` };
      },
      governance: () => `<h4>帖文处置与申诉</h4><div class="group">${ui.cell({ title: '「昨晚的外滩夜行…」', sub: '12月3日 · 限制展示 · 可申诉至 12月10日', on: { push: 'appeal' } })}${ui.cell({ title: '「胶片第二站…」', sub: '11月20日 · 申诉已通过，已恢复展示', on: { push: 'post-detail', params: { id: 'p2' } } })}</div><div class="group-foot">帖文被限制展示或删除后，7 天内可以申诉</div><div class="pad" style="margin-top:16px"><button class="btn primary" data-close data-push="appeal">查看我的申诉</button></div>`,
    },
    render: ({ state }) => {
      const en = S.lang === 'en';
      const head = `<div class="lt">${L('设置', 'Settings')}</div>`;
      const offline = state === 'offline' ? ui.offline() : '';
      let first;
      if (state === 'signed-out') first = ui.cell({ icon: 'person', title: L('登录后查看账号信息', 'Sign in to see your account'), on: { push: 'login' } });
      else if (state === 'no-permission') first = ui.cell({ icon: 'person', title: L('当前身份不能查看账号信息', 'This role cannot view account info'), sub: L('点击刷新并确认当前账号权限', 'Tap to refresh permissions'), on: { busy: '', 'busy-then': { state: 'normal', toast: '已刷新' } } });
      else first = ui.cell({ icon: 'person', title: L('个人资料', 'Profile'), on: { push: 'profile-edit' } });
      const identity = state === 'club' ? [ui.cell({ icon: 'flag', title: L('俱乐部工作台', 'Club workspace'), on: { push: 'club-detail', params: { id: 'c1' } } })] : [ui.cell({ icon: 'flag', title: L('成为俱乐部主理人', 'Become a club host'), on: { push: 'club-apply' } }), ui.cell({ icon: 'm-store', title: L('成为商家', 'Become a merchant'), on: { push: 'merchant-intro' } })];
      const g1 = [first, ...identity, ui.cell({ icon: 'compass', title: L('城瘾玩法', 'How to play'), on: { sheet: 'howto' } }), ui.cell({ icon: 'heart', title: L('我的收藏', 'Saved'), on: { push: 'my-likes' } }), ui.cell({ icon: 'gift', title: L('邀请与收益', 'Invites & rewards'), on: { push: 'invite' } }), ui.cell({ icon: 'people', title: L('参与人信息', 'Participants'), on: { push: 'address-list' } })];
      const g2 = [ui.cell({ icon: 'lock', title: L('隐私与定位', 'Privacy & location'), on: { push: 'privacy' } }), ui.cell({ icon: 'sparkle', title: L('AI 对话记录', 'AI chat history'), on: { sheet: 'ai', full: '' } }), ui.cell({ icon: 'ticket', title: L('营销消息与优惠券', 'Marketing & coupons'), on: { push: 'marketing' } }), ui.cell({ icon: 'm-shield', title: L('帖文处置与申诉', 'Post moderation'), on: { sheet: 'governance' } })];
      const notif = [M.tcell({ icon: 'bell', title: L('活动提醒', 'Event reminders'), sub: L('开场前 2 小时、集合点变更', '2h before start, meeting point changes'), key: 'notifyActivity', onText: L('已开启活动提醒', 'Event reminders on'), offText: L('已关闭活动提醒', 'Event reminders off') }), M.tcell({ icon: 'bubble', title: L('俱乐部与频道消息', 'Club & channel messages'), key: 'notifyClub', onText: L('已开启频道消息通知', 'Channel notifications on'), offText: L('已关闭频道消息通知', 'Channel notifications off') }), M.tcell({ icon: 'bag', title: L('订单与票券', 'Orders & tickets'), key: 'notifyOrder', onText: L('已开启订单通知', 'Order notifications on'), offText: L('已关闭订单通知', 'Order notifications off') }), M.tcell({ icon: 'm-megaphone', title: L('系统公告', 'Announcements'), key: 'notifySystem', onText: L('已开启系统公告', 'Announcements on'), offText: L('已关闭系统公告', 'Announcements off') }), M.tcell({ icon: 'm-bolt', title: L('触感反馈', 'Haptics'), sub: L('盖印、打卡和到达时轻震一下', 'A light tap when you stamp, check in or arrive'), key: 'notifySound', onText: L('已开启触感反馈', 'Haptics on'), offText: L('已关闭触感反馈', 'Haptics off') })];
      const extras = [ui.cell({ icon: 'sparkle', title: L('小组件', 'Widgets'), sub: L('主屏幕、锁屏和待机显示', 'Home Screen, Lock Screen and StandBy'), on: { push: 'widgets-gallery' } }), ui.cell({ icon: 'compass', title: L('重新体验新手引导', 'Replay the first-run tour'), on: { push: 'onb-hero' } })];
      const general = [ui.cell({ icon: 'm-globe', title: L('语言', 'Language'), value: en ? 'English' : '简体中文', on: { asheet: { title: L('选择语言', 'Choose language'), items: [{ t: '简体中文', mact: 'lang', v: 'zh' }, { t: 'English', mact: 'lang', v: 'en' }] } } }), ui.cell({ icon: 'm-moon', title: L('外观', 'Appearance'), value: L('深色', 'Dark'), on: { toast: L('城瘾玩家端仅提供深色外观', 'The player app is dark-only') } }), ui.cell({ icon: 'trash', title: L('清除缓存', 'Clear cache'), value: S.cacheCleared ? '0 KB' : '23.4 MB', on: { dialog: { title: L('清除缓存？', 'Clear cache?'), msg: L('会清除已下载的图片和地图，不影响账号数据', 'Downloaded images and maps will be removed'), ok: L('清除', 'Clear'), then: { mact: 'clearCache', toast: L('已清除 23.4 MB', 'Cleared 23.4 MB') } } } })];
      const g3 = [ui.cell({ icon: 'm-megaphone', title: L('投诉建议', 'Feedback'), on: { push: 'complaint' } }), ui.cell({ icon: 'm-shield', title: L('我的申诉', 'My appeals'), on: { push: 'appeal' } }), ui.cell({ icon: 'warn', title: L('我的举报', 'My reports'), on: { push: 'report-list' } }), ui.cell({ icon: 'm-doc', title: L('发票', 'Invoices'), on: { push: 'invoice-list' } })];
      const g4 = [ui.cell({ icon: 'm-doc', title: L('用户服务协议', 'Terms of Service'), on: { push: 'legal', params: { type: 'service' } } }), ui.cell({ icon: 'm-userx', title: L('账号注销', 'Delete account'), on: { push: 'deregister' } }), ui.cell({ icon: 'info', title: L('关于', 'About'), on: { push: 'about' } })];
      const logout = state === 'signed-out' ? '' : `<div class="pad" style="margin:26px 0 40px"><button class="btn secondary" data-dialog='${esc(JSON.stringify({ title: L('退出账号？', 'Sign out?'), msg: L('退出后可以随时重新登录，票夹和记录都会保留', 'You can sign back in any time'), ok: L('退出', 'Sign out'), then: { tab: 'me', state: 'signed-out' } }))}'>${I('m-logout', 18)}${L('退出账号', 'Sign out')}</button></div>`;
      return `${head}${offline}<div class="group">${g1.join('')}</div>
        <div class="group-title">${L('隐私与消息', 'Privacy & messages')}</div><div class="group">${g2.join('')}</div>
        <div class="group-title">${L('通知', 'Notifications')}</div><div class="group">${notif.join('')}</div><div class="group-foot">${L('系统通知权限可在 iPhone 设置中修改', 'System permission is managed in iPhone Settings')}</div>
        <div class="group-title">${L('通用', 'General')}</div><div class="group">${general.join('')}</div>
        <div class="group" style="margin-top:14px">${extras.join('')}</div>
        <div class="group-title">${L('帮助与反馈', 'Help & feedback')}</div><div class="group">${g3.join('')}</div>
        <div style="height:22px"></div><div class="group">${g4.join('')}</div>${logout}`;
    },
  });
  Object.assign(M.act, {
    lang: (el) => { S.lang = el.dataset.v; P.closeOverlays(); M.rerender(); P.toast(S.lang === 'en' ? 'Language set to English' : '已切换为简体中文'); },
    clearCache: () => { S.cacheCleared = true; setTimeout(() => M.rerender(), 40); },
    clearAi: () => { S.aiRecords = []; },
  });

  /* ============ about · /pages/shezhi/about/index ============ */
  P.page({
    id: 'about', title: '关于', area: '我的', route: '/pages/shezhi/about/index',
    states: ['normal', 'update'],
    nav: { title: '' },
    render: ({ state }) => `<div class="lt">关于</div>
      <div class="member-about"><img src="${M.img('logo.webp')}" alt="城瘾" data-mact="aboutTap"><b style="font:700 20px var(--sysd)">城瘾</b><span class="small muted">版本 1.0.0 (1209)</span><span class="tiny faint">网信算备 610113000000000000001 号</span></div>
      ${state === 'update' ? `<div class="banner info">${I('info', 16)}发现新版本 1.0.1 <button class="link" data-busy data-busy-then='{"state":"normal","toast":"已更新到最新版本"}' style="margin-left:auto">更新</button></div>` : ''}
      <div class="group">${ui.cell({ icon: 'm-doc', title: '用户服务协议', on: { push: 'legal', params: { type: 'service' } } })}${ui.cell({ icon: 'm-doc', title: '隐私保护指引', on: { dialog: { title: '隐私保护指引', msg: '将以系统网页打开《城瘾隐私保护指引》', ok: '打开', then: { toast: '已在浏览器中打开' } } } })}${ui.cell({ icon: 'm-headset', title: '联系我们', on: { asheet: { title: '客服时间 9:00–21:00', items: [{ t: '在线客服', push: 'im-chat', params: { name: '城瘾客服' } }, { t: '拨打 152 2902 0419', toast: '正在呼叫…' }, { t: '复制客服邮箱', toast: '已复制' }] } } })}${ui.cell({ icon: 'm-refresh', title: '检查更新', value: '已是最新', on: { busy: '', 'busy-then': { toast: '已是最新版本' } } })}${ui.cell({ icon: 'star', title: '去 App Store 评分', on: { toast: '打开 App Store' } })}</div>
      <div class="member-attr"><span style="font:600 13px var(--sys);color:var(--ink2)">素材署名</span>
        <b>game-icons.net 游戏图标 · Creative Commons BY 3.0（要求署名）</b>作者：Delapouite、Lorc、Skoll、Sbed、Quoting、Lord Berandas<br><button data-toast="已复制 https://game-icons.net/">复制来源地址 · game-icons.net</button>
        <b>像素城市场景 · Luis Zuno（ansimuz）· CC0 1.0</b>底图：Synth Cities、Warped City、Warped Miami Synth<br><button data-toast="已复制 https://ansimuz.itch.io/">复制来源地址 · ansimuz.itch.io</button>
        <b>Lucide 图标 · ISC License</b>Lucide Contributors；部分图形源自 Feather · Cole Bemis · MIT License。完整版权与许可声明随图标文件保留。<br>来源：lucide.dev · 许可：lucide.dev/license
        <b>龙藏体 Long Cang · SIL Open Font License 1.1</b>Copyright 2018 The LongCang Project Authors · 设计：ZhongQi。故事正文所用字体。</div><div style="height:40px"></div>`,
  });
  let taps = 0;
  M.act.aboutTap = (el) => { taps++; el.style.transform = 'rotate(' + taps * 30 + 'deg)'; el.style.transition = 'transform .4s var(--spring)'; if (taps >= 5) { taps = 0; P.toast('西安吾令文化传媒有限公司 · 城瘾'); } };

  /* ============ marketing · /pages/shezhi/marketing/index ============ */
  const merchants = [['外滩老码头咖啡', '咖'], ['寻味弄堂小馆', '寻'], ['苏州河胶片冲印', '胶']];
  P.page({
    id: 'marketing', title: '营销消息与优惠券', area: '我的', route: '/pages/shezhi/marketing/index',
    states: ['normal', 'loading', 'empty', 'error', 'failed', 'signed-out'],
    nav: { title: '' },
    render: ({ state }) => {
      const head = '<div class="lt" style="font-size:28px">营销消息与优惠券</div><div class="subtitle">按商家选择是否接收活动消息与优惠券</div>';
      if (state === 'signed-out') return head + ui.signedOut();
      if (state === 'loading') return head + `<div class="pad muted small" style="text-align:center;margin:30px 0">正在加载…</div>${ui.skeleton('list')}`;
      if (state === 'error') return head + ui.error({ title: '营销同意状态加载失败' });
      if (state === 'empty') return head + ui.empty({ icon: 'm-store', title: '还没有商家消息', detail: '去过的商家可以在这里管理消息偏好' });
      return head + (state === 'failed' ? `<div class="banner err">${I('warn', 16)}营销同意状态未更新：网络超时，开关已还原</div>` : '') + merchants.map(([n, a], i) => `<div class="group-title" style="display:flex;gap:8px;align-items:center"><span style="width:24px;height:24px;border-radius:8px;background:var(--raised);display:grid;place-items:center;color:var(--ink);font-weight:700">${a}</span>${n}</div><div class="group">${M.tcell({ title: '站内活动消息', on: i !== 1, onText: '已接收 ' + n + ' 的活动消息', offText: '不再接收 ' + n + ' 的活动消息' })}${M.tcell({ title: '商家优惠券', on: i === 0, onText: '已接收 ' + n + ' 的优惠券', offText: '不再接收 ' + n + ' 的优惠券' })}</div>`).join('') + '<div class="group-foot">关闭后，商家不能再给你发券或推送活动；已领取的券不受影响</div><div style="height:40px"></div>';
    },
  });

  /* ============ privacy · /pages/privacy/index ============ */
  P.page({
    id: 'privacy', title: '隐私保护', area: '我的', route: '/pages/privacy/index',
    states: ['normal', 'pending', 'submitting', 'error', 'media-empty', 'signed-out'],
    refs: { normal: 'A58-privacy-revoked', pending: 'A58b-privacy-pending' },
    nav: ({ state }) => ({ title: '', back: state !== 'pending' && state !== 'submitting', left: state === 'pending' || state === 'submitting' ? '<span></span>' : undefined }),
    render: ({ state }) => {
      const head = '<div class="lt">隐私保护</div>';
      if (state === 'pending' || state === 'submitting') {
        return `${head}<div class="subtitle">我们只在你使用相关功能时处理必要信息。</div>
          <div class="group">${[['pin', '位置信息', '地图、附近地点、到点打卡和漫游轨迹', '只在你主动使用相关功能时申请，不在后台持续采集'], ['camera', '相机与相册', '上传头像、探索作品和打卡照片', '只读取你选中的照片'], ['phone', '手机号', '账号登录与活动联系', '不会向其他玩家展示']].map(([ic, t, s, m]) => ui.cell({ icon: ic, title: t, sub: s, on: { dialog: { title: t, msg: m, cancel: false, ok: '知道了', then: { toast: '已了解' + t + '用途' } } } })).join('')}</div>
          <div class="member-cbox" role="checkbox" aria-checked="false" data-mact="cbox" id="m-pv-ck"><i></i><span>我已阅读并同意<button class="link" data-push="legal"${A({ params: { type: 'service' } })}>《用户服务协议》</button><button class="link" data-dialog='{"title":"隐私保护指引","msg":"将以系统网页打开《城瘾隐私保护指引》","ok":"打开","then":{"toast":"已在浏览器中打开"}}'>《隐私保护指引》</button></span></div>
          <div class="cta"><button class="btn secondary" data-dialog='{"title":"暂不同意？","msg":"不同意将无法使用定位、上传等功能，你可以稍后在设置中重新授权","ok":"暂不同意","then":{"back":""}}'>暂不同意</button><button class="btn primary${state === 'submitting' ? ' busy' : ''}" id="m-pv-ok" disabled data-mact="privacyAgree">${state === 'submitting' ? '' : '同意并继续'}</button></div>`;
      }
      if (state === 'signed-out') return head + ui.signedOut({ detail: '登录后管理定位与媒体授权' });
      const T = S.toggles;
      const media = state === 'media-empty' ? '<div class="member-end">暂无已上传媒体</div>' : [['IMAGE', '图片', '12月10日 21:02', '审核中', 'orange', 'assets/fe-night.jpg'], ['IMAGE', '图片', '12月6日 13:40', '未通过', 'red', 'assets/flavor-tour.jpg', '图片中含有他人清晰面部，请打码后重新提审'], ['AUDIO', '音频', '11月30日 19:22', '已通过', 'green']].concat(S.mediaMore ? [['IMAGE', '图片', '11月12日 10:05', '已通过', 'green', 'assets/shanghai-slice.jpg']] : []).map(([k, t, d, st, tone, src, why]) => `<div class="member-media">${src ? `<img class="th" src="${src}" alt="">` : `<span class="th">${I('m-video', 22)}</span>`}<div style="flex:1;min-width:0"><div class="between"><b class="small">${t} · ${d}</b>${M.tag(st, tone)}</div>${why ? `<div class="tiny" style="color:#FF6961;margin-top:4px">${why}</div>` : ''}<div class="acts"><button class="btn secondary small" ${src ? `data-sheet="mediaPreview" data-mact="setPreview" data-src="${src}"` : 'data-toast="正在播放音频预览"'}>本人预览</button><button class="btn secondary small" data-busy data-busy-then='${esc(JSON.stringify({ toast: '当前状态：' + st }))}'>查询状态</button>${st === '未通过' ? '<button class="btn secondary small" data-busy data-busy-then=\'{"toast":"已重新提交审核"}\'>重新提审</button>' : ''}${st === '已通过' ? '<button class="btn secondary small" data-toast="已复制已审链接">复制已审链接</button>' : ''}</div></div></div>`).join('');
      return `${head}${state === 'error' ? `<div class="banner err">${I('wifioff', 16)}保存失败，请重试 <button class="link" data-state="normal" style="margin-left:auto">重试</button></div>` : ''}
        <div class="group">${ui.cell({ icon: 'people', title: '附近的人与位置模糊', sub: '默认关闭；开启后只显示约 200 米范围', on: { push: 'privacy-nearby' } })}</div><div style="height:14px"></div><div class="group">${M.tcell({ icon: 'pin', title: '首页城市自动定位', sub: '打开首页时按位置切换城市', key: 'homeCity', onText: '已开启首页城市自动定位', offText: '已关闭首页城市自动定位' })}${M.tcell({ icon: 'people', title: '附近的人位置分享', sub: '关闭后，附近的玩家看不到你', key: 'nearby', onText: '已开启位置分享', offText: '已关闭附近的人位置分享' })}${M.rcell({ icon: 'route', title: '漫游定位', sub: S.roamWithdrawn ? '已撤回，本机不再采集漫游位置' : '本机未在为漫游采集位置', right: S.roamWithdrawn ? '<span class="member-rv empty">已撤回</span>' : '<button class="btn secondary small">撤回</button>', chev: false, on: S.roamWithdrawn ? { toast: '开始漫游时会再次询问' } : { dialog: { title: '撤回漫游定位授权？', msg: '撤回后，漫游不再记录轨迹，已记录的轨迹仍保留在漫游护照里', ok: '撤回', danger: true, then: { mact: 'roamWithdraw', toast: '已撤回漫游定位授权' } } } })}</div>
        <div class="group-foot">位置权限仅在你主动使用地图、附近地点、到点打卡或轨迹相关功能时申请</div>
        <div class="group-title">我的待审媒体</div><div class="group">${media}</div>
        ${state === 'media-empty' || S.mediaMore ? '' : '<div class="pad" style="margin-top:12px"><button class="btn secondary" data-mact="mediaMore">加载更早媒体</button></div>'}
        <div class="group" style="margin-top:22px">${ui.cell({ icon: 'm-doc', title: '查看《隐私保护指引》', on: { dialog: { title: '隐私保护指引', msg: '将以系统网页打开《城瘾隐私保护指引》', ok: '打开', then: { toast: '已在浏览器中打开' } } } })}${ui.cell({ icon: 'lock', title: '系统权限设置', sub: '定位、相机、通知', on: { toast: '打开 iPhone 设置 › 城瘾' } })}</div><div style="height:40px"></div>`;
    },
    sheets: { mediaPreview: () => `<h4>本人预览</h4><div class="pad gap12"><img src="${M.previewSrc || 'assets/fe-night.jpg'}" alt="" style="border-radius:16px;width:100%"><div class="tiny faint" style="text-align:center">仅你本人可见，审核通过后才会公开</div><button class="btn secondary" data-close>关闭本人预览</button></div>` },
    bind: (root, { state }) => {
      const ck = root.querySelector('#m-pv-ck'); const ok = root.querySelector('#m-pv-ok');
      if (ck && ok) ck.addEventListener('member-change', () => { ok.disabled = !ck.classList.contains('on'); });
      if (state === 'submitting') setTimeout(() => { if (root.isConnected) { P.nav.setState('normal'); P.toast('已同意，可以正常使用了'); } }, 1100);
    },
  });
  Object.assign(M.act, {
    privacyAgree: () => P.nav.setState('submitting'),
    roamWithdraw: () => { S.roamWithdrawn = true; setTimeout(() => M.rerender(), 40); },
    mediaMore: (el) => M.busy(el, 800, () => { S.mediaMore = true; M.rerender(); }),
    setPreview: (el) => { M.previewSrc = el.dataset.src; },
  });

  /* ============ legal · /pages/agreement/index ============ */
  P.page({
    id: 'legal', title: '用户服务协议', area: '我的', route: '/pages/agreement/index',
    states: ['normal', 'deregister', 'loading', 'error'],
    refs: { normal: 'A56-agreement-service', deregister: 'A57-agreement-deregister' },
    nav: { title: '', right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] },
    render: ({ state, params }) => {
      if (state === 'loading') return `<div class="pad gap12"><div class="sk" style="height:40px;width:60%"></div>${'<div class="sk" style="height:90px"></div>'.repeat(4)}</div>`;
      /* State gap (account area): the agreement text is fetched; a failed fetch must not show a blank document. */
      if (state === 'error') return ui.error({ title: '协议内容加载失败', detail: '网络开小差了，请稍后重试' });
      const d = M.docs[state === 'deregister' || params.type === 'deregister' ? 'deregister' : 'service'];
      return `<div class="lt" style="font-size:28px">${esc(d.title)}</div><div class="member-doc"><p class="intro">${esc(d.intro)}</p>${d.sections.map((s) => `<div class="member-docsec"><h5 data-mact="docSec" role="button" aria-expanded="true">${esc(s.h)}${I('down', 16)}</h5><p>${esc(s.p).replace(/客服电话：(\d+)/, '客服电话：<button class="link" data-asheet=\'{"items":[{"t":"呼叫 $1","toast":"正在呼叫…"},{"t":"复制号码","toast":"已复制"}]}\'>$1</button>')}</p></div>`).join('')}<div class="meta">版本 ${esc(d.version)} · 生效日期：${esc(d.updatedAt)}</div></div>`;
    },
  });
  M.act.docSec = (el) => { const s = el.parentElement; s.classList.toggle('closed'); el.setAttribute('aria-expanded', String(!s.classList.contains('closed'))); };

  /* ============ deregister · /pages/deregister/index ============ */
  P.page({
    id: 'deregister', title: '账号注销', area: '我的', route: '/pages/deregister/index',
    states: ['normal', 'wechat', 'submitting', 'pending', 'cooling-ended', 'blocked', 'loading', 'error', 'signed-out', 'no-permission'],
    nav: { title: '' },
    render: ({ state }) => {
      const head = '<div class="lt">账号注销</div>';
      if (state === 'loading') return head + `<div class="state-box"><span class="member-spin"></span><b>正在核验注销条件</b></div>`;
      if (state === 'error') return head + ui.error({ title: '注销条件核验失败', detail: '网络超时，请重试' });
      if (state === 'signed-out') return head + ui.signedOut({ title: '登录后查看账号注销条件', detail: ' ' });
      if (state === 'no-permission') return head + ui.noPermission({ title: '当前身份不能查看注销条件', detail: '请切换到本人账号', action: { label: '刷新', on: { busy: '', 'busy-then': { state: 'normal' } } } });
      if (state === 'pending' || state === 'cooling-ended') {
        const ended = state === 'cooling-ended';
        return `${head}<div class="member-card"><h4>注销申请已提交</h4><p>${ended ? '冷静期已结束，账号将在随后的凌晨批次中完成注销；完成前仍可撤销。' : '账号功能已暂停，冷静期结束前可撤销申请'}</p><div class="member-kv"><span class="muted">${ended ? '冷静期结束时间' : '预计执行时间'}</span><span>${ended ? '2026-12-11 00:00' : '2026-12-18 03:00'}</span></div>${ended ? '' : '<div class="member-meter"><i style="width:14%"></i></div><div class="tiny faint">七日冷静期 · 第 1 天</div>'}<div style="height:16px"></div><button class="btn secondary" data-dialog='${esc(JSON.stringify({ title: '撤销注销申请？', msg: '撤销后账号立即恢复正常使用', ok: '撤销申请', then: { mact: 'deregCancel' } }))}'>撤销注销申请</button></div>`;
      }
      if (state === 'blocked') return `${head}<div class="member-card"><h4 class="danger">暂时无法注销</h4><p>请先处理以下事项：</p><div class="group" style="margin:0 -16px 14px;background:none">${ui.cell({ title: '账户还有 ¥36.50 余额', sub: '提现后再申请', on: { push: 'withdraw-history' } })}${ui.cell({ title: '1 张未核销的报名', sub: '外滩夜行 · 12月12日', on: { push: 'ticket-wallet' } })}${ui.cell({ title: '你仍是「外滩夜行俱乐部」主理人', sub: '先转让或解散俱乐部', on: { push: 'club-detail', params: { id: 'c1' } } })}</div><button class="btn secondary" data-busy data-busy-then='{"state":"normal","toast":"已无阻断事项"}'>我已处理，重新检查</button></div>`;
      const wechat = state === 'wechat';
      return `${head}<div class="member-card"><p>注销后账号无法恢复；公开内容将匿名化，依法需要留存的交易记录将停止用于其他目的。</p><button class="link" data-push="legal"${A({ params: { type: 'deregister' } })}>查看《账号注销须知》</button></div>
        <div class="group">${ui.cell({ icon: 'check', title: '账户余额已结清', on: { push: 'withdraw-history' } })}${ui.cell({ icon: 'check', title: '没有进行中的订单或退款', on: { push: 'order-list' } })}${ui.cell({ icon: 'check', title: '不持有商家或俱乐部身份', on: { push: 'my-teams' } })}</div><div class="group-foot">提交后进入七日冷静期，冷静期内可以撤销</div>
        <div class="member-cbox" role="checkbox" aria-checked="false" data-mact="cbox" id="m-dr-ck"><i></i><span>我已阅读并理解注销后果</span></div>
        ${wechat ? '<div class="pad small muted">此账号未绑定手机号，提交时将通过微信重新确认本人。</div>' : `<div class="pad"><div class="member-codes"><input class="member-in" id="m-dr-code" placeholder="短信验证码" inputmode="numeric" maxlength="6" aria-label="短信验证码" data-minput="drCode" style="flex:1"><button class="btn secondary small" style="height:50px" data-mact="sendSms">获取验证码</button></div><div class="member-hint" id="m-dr-h"></div></div>`}
        <div style="height:100px"></div><div class="cta"><button class="btn danger${state === 'submitting' ? ' busy' : ''}" id="m-dr-ok" disabled data-dialog='${esc(JSON.stringify({ title: '确认注销账号？', msg: '提交后进入七日冷静期，账号功能将暂停。冷静期结束后账号无法恢复。', danger: true, ok: '确认注销', then: { state: 'submitting' } }))}'>${state === 'submitting' ? '' : wechat ? '微信确认并申请注销' : '确认申请注销'}</button></div>`;
    },
    bind: (root, { state }) => {
      const ck = root.querySelector('#m-dr-ck'); const ok = root.querySelector('#m-dr-ok'); const code = root.querySelector('#m-dr-code');
      const upd = () => { if (ok) ok.disabled = !(ck && ck.classList.contains('on') && (!code || /^\d{6}$/.test(code.value))); };
      if (ck) ck.addEventListener('member-change', upd); M.drUpd = upd;
      if (state === 'submitting') setTimeout(() => { if (root.isConnected) { P.nav.setState('pending'); P.toast('注销申请已提交'); } }, 1200);
    },
  });
  M.inp.drCode = () => { if (M.drUpd) M.drUpd(); };
  M.act.sendSms = (el) => {
    if (el.disabled) return;
    M.busy(el, 700, () => {
      const h = document.getElementById('m-dr-h'); if (h) { h.className = 'member-hint ok'; h.textContent = '验证码已发送至尾号 8001 的手机号（演示：123456）'; }
      let n = 60; el.disabled = true; el.textContent = n + 's';
      const t = setInterval(() => { n--; if (!el.isConnected || n <= 0) { clearInterval(t); el.disabled = false; el.textContent = '重新获取'; return; } el.textContent = n + 's'; }, 1000);
    });
  };
  M.act.deregCancel = () => M.busy(document.createElement('i'), 600, () => { P.nav.setState('normal'); P.toast('已撤销注销申请，账号已恢复'); });
})(window.Proto);
