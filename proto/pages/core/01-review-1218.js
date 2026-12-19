/* 12-18 integration (proto/integrated-1218): marks every page added by today's prototype lanes.
   Each lane registered its pages in 00-review-status.js as {kind:'new', status:'pending', date:'12-18'}; this file adds
   - bet:   which approved feature the page serves (passport, recaps, collectible, clubs, ar, popups; creators + year-review removed 12-19)
   - why:   one line — what it is for and whether it replaces / extends a mini-program page or is app-only
   - ext:   the existing prototype page (and mini-program route) it replaces or extends, or 仅 App
   - entry: where the owner can reach it from an existing page (entries are outlined dashed in review mode)
   Kept in its own file so the lane branches can be re-merged without touching their registry lines.
   The review panel (proto.js) reads P.reviewBets for the feature names and P.review[id].bet for grouping. */
(function (P) {
  'use strict';
  P.reviewBets = {
    passport: { zh: '护照 2.0 · 季节印章', en: 'Passport 2.0 · seasonal stamps', lane: 'proto/bets-passport-recaps', report: 'handoff/BET-PASSPORT-RECAPS-REPORT.md' },
    recaps: { zh: '回顾 · 故事', en: 'Recaps · stories', lane: 'proto/bets-passport-recaps', report: 'handoff/BET-PASSPORT-RECAPS-REPORT.md' },
    collectible: { zh: '扫码收藏品', en: 'Scan-to-collectible', lane: 'proto/bets-scan-collectible', report: 'handoff/BET-SCAN-COLLECTIBLE-REPORT.md' },
    clubs: { zh: '俱乐部 · 聚会', en: 'Club meetups', lane: 'proto/bets-clubs-creators', report: 'handoff/BET-CLUBS-CREATORS-REPORT.md' },
    ar: { zh: '显形 AR + 3D 导入', en: 'AR reveal + 3D import', lane: 'proto/ar-3d-import', report: 'handoff/PROTO-AR-3D-IMPORT-REPORT.md' },
    popups: { zh: '弹层规范', en: 'Pop-up rules', lane: 'proto/popups-tall', report: 'handoff/LANE-POPUPS-TALL-REPORT.md' },
  };
  P.reviewBetOrder = ['passport', 'recaps', 'collectible', 'clubs', 'ar', 'popups'];

  const META = {
    // bet 1 · passport 2.0
    'passport-sets': { bet: 'passport', why: '季节印章册列表（限时 / 常驻 / 已结束）；扩展集邮册和漫游护照，App 新增页', ext: 'p3-stamp-album · roam 漫游护照', entry: 'roam 漫游护照 → 季节印章；集邮册顶部卡片' },
    'stamp-set': { bet: 'passport', why: '一册 12 枚印章的进度、隐藏款、商家彩色版；扩展集邮册，App 新增页', ext: 'p3-stamp-album', entry: 'passport-sets' },
    'stamp-earn': { bet: 'passport', why: '定位 + 扫站牌码盖章（免费），到店解锁彩色版；扩展城市印章盖章流程', ext: 'city-stamp（/subpackageRoam/citystamp）', entry: 'stamp-set' },
    'set-reward': { bet: 'passport', why: '集齐奖励：编号徽章 / 明信片、取件码；仅 App', ext: '仅 App', entry: 'stamp-set' },
    // bet 4 · recaps
    'game-recap': { bet: 'recaps', why: '本局故事式回顾（12-19 去掉 9:16 / 3:4 导出）；扩展本局结算页，App 新增', ext: 'play-recap', entry: 'play-recap「看故事回顾」；月度回顾' },
    'crew-diary': { bet: 'recaps', why: '俱乐部 / 好友小队的本周城市日记（足迹单独同意）；仅 App', ext: '仅 App', entry: 'tools-monthly-recap「更多回顾」' },
    // bet 2 · scan-to-collectible
    'sc-merchant-home': { bet: 'collectible', why: '商家首页新增「招牌收藏品」一行（邀请 / 审核 / 上线 / 暂停）；扩展小程序商家首页', ext: '/pages/merchant/index（原型无此页）', entry: '发布 · 商家身份（template?state=merchant）' },
    'sc-make': { bet: 'collectible', why: '商家把招牌做成收藏品：扫描或导入模型 → 详情 → 预览 → 提审；仅 App', ext: '仅 App', entry: 'sc-merchant-home' },
    'sc-find': { bet: 'collectible', why: '到店在 AR 里找到并收下收藏品；仅 App', ext: '仅 App', entry: 'sc-collection / sc-item' },
    'sc-collection': { bet: 'collectible', why: '我的城市收藏：贴纸格子、未找到剪影、按区筛选；仅 App（放 收藏册 还是 我的 待定）', ext: '仅 App（相邻 collection-book）', entry: '收集册（collection-book）顶部一行' },
    'sc-item': { bet: 'collectible', why: '收藏品详情：店铺、地址、第几位收藏者、可删除找到记录；仅 App', ext: '仅 App', entry: 'sc-collection' },
    // bet 3 · club loop
    'club-event': { bet: 'clubs', why: '分享链接打开的一屏活动邀请页（对方可能不是成员）：我去 / 打开俱乐部；仅 App，成员看活动仍用主题详情', ext: '不替换（成员用 topic-detail 新增块）', entry: 'club-detail → 分享出去的邀请页' },
    'club-calendar': { bet: 'clubs', why: '订阅俱乐部日历（webcal），即将开始 / 往期，点一场进主题详情成员视图；仅 App', ext: '仅 App', entry: 'club-detail → 俱乐部日历；topic-detail 新增块' },
    'meetup-checkin': { bet: 'clubs', why: '集合点 200 米内签到 →「亲临现场」章和奖牌；扩展小程序俱乐部签到', ext: '小程序 club/checkin-detail', entry: 'topic-detail 新增块（club-session）' },
    'pickup-teams': { bet: 'clubs', why: '本场公开队伍 2–4 人（后端上限 4），实名后加入陌生人队伍；组队本身仍用原页面', ext: 'team-detail / team-join（不替换）', entry: 'topic-detail 新增块（club-session）' },
    // AR + 3D import
    'station-reveal': { bet: 'ar', why: '显形站 AR 设置 + 导入 3D 模型（GLB / USDZ）；扩展小程序 publish/temp 扫码 · 显形', ext: 'template-editor（/pages/publish/temp）', entry: 'template-editor → 参与方式下方' },
    'ar-reveal': { bet: 'ar', why: '玩家显形 AR：放在地上 / 认一张图，看不到时改叠图；替换 playkit 扫码叠图', ext: '/pages/playkit cy-scan-ar（ar-gate）', entry: '扫一扫 → 显形 AR' },
    // pop-ups v3
    // 12-19 owner review round 2
    'club-live-board': { bet: 'clubs', why: '导演 / 队长看每队每人的状态（未出发 / 进行中 / 已到站 / 完成）、当前站、地图上的位置、按站 / 按人的答题记录；位置只在本场进行中、需同意', ext: 'club-director 队伍进度（小程序 topic-detail director.js teamView；小程序没有成员答题列表和实时成员地图）', entry: 'club-director 现场工具「队伍与答题」；队伍进度弹层' },
    'popup-rules': { bet: 'popups', why: '六种弹层类型（HIG）和高弹层状态变体的规范页；仅原型参考', ext: '仅原型（规范页）', entry: '审核列表' },
  };
  const R = P.review || (P.review = {});
  // redesigns that carry the clubs lane's structured why (e.g. topic-detail): move it to whyDetail too
  Object.keys(R).forEach((id) => { if (R[id].why && typeof R[id].why === 'object') { R[id].whyDetail = R[id].why; delete R[id].why; } });
  Object.keys(META).forEach((id) => {
    const r = R[id] || (R[id] = { kind: 'new', status: 'pending', date: '12-18', note: '' });
    if (r.why && typeof r.why === 'object') r.whyDetail = r.why; // the clubs lane's {bet, rel, text} box (pp-why) reads whyDetail
    Object.assign(r, META[id]);
  });
  // 12-19 owner review: pages whose pop-up container changed to the shared A–F kit (handoff/POPUP-INVENTORY.md § 12-19)
  ['team-detail', 'club-topic-detail', 'club-checkin', 'club-payout', 'template-editor', 'publish-topic', 'project-edit', 'publish-activity',
    'game-import', 'merchant-intro', 'search', 'search-map', 'participation-list', 'p3-badge-wall', 'square', 'template-detail',
    'topic-template-detail', 'journey-report', 'poi-detail', 'im-chat', 'channel-chat', 'post-detail', 'dc-events', 'dc-event', 'dc-calendar', 'club-enroll']
    .forEach((id) => { if (!R[id]) R[id] = { kind: 'redesign', status: 'pending', date: '12-19', note: '弹层统一：只换容器（A / C / D / E），内容不变' }; });
  // 12-19 owner review round 2 (cloud-1219 proto-review-2): new / changed pages, all pending, dated 12-19
  if (!R['club-live-board'].whyDetail) R['club-live-board'].whyDetail = { bet: '俱乐部 · 主理人（负责人 12-19 第二轮第 5 条）', rel: '新增 · 小程序只有队伍进度（n/m 节点、卡在哪站）和「查看答案」，没有成员答题列表和实时成员地图', text: '隐私：位置只在本场进行中显示，只给本场的导演和队长看，只显示出发前单独同意「让导演和队长看到我的位置」的玩家（行踪轨迹属敏感个人信息，单独同意，可随时关）；成员退出或本场结束后不再显示、不保留。' };
  Object.assign(R['club-live-board'], { kind: 'new', status: 'pending', date: '12-19', note: '队伍与答题：队伍 / 地图 / 答题三段；成员答题记录是 D 高弹层' });
  const R2 = {
    'club-director': '12-19 第二轮：商家改为 D 高弹层（照小程序招商抽屉）+ 邀请商家（选商家 → 选站点 → 邀约承接 → 发出邀约；已邀请 / 已接受 / 已拒绝 / 已过期 / 已撤回）；更多 → 现场 → 允许队员广播；现场工具加「队伍与答题」',
    'play-session': '12-19 第二轮：更多最上面加「队伍广播」（玩家发给我的队伍 / 本场全部）；收到的广播置顶；导演关掉后入口置灰',
    'sc-find': '12-19 第二轮：去掉「做一段回顾片」（回顾视频页删了）',
    'sc-item': '12-19 第二轮：去掉底部「做一段回顾片」',
    'game-recap': '12-19 第二轮：最后一页去掉 9:16 / 3:4 导出卡片',
    'passport-sets': '12-19 第二轮：分享面板只剩一张 3:4 图片（去掉 9:16）',
    'stamp-set': '12-19 第二轮：分享面板只剩一张 3:4 图片（去掉 9:16），按钮改为「分享图片」',
    'crew-diary': '12-19 第二轮：分享面板只剩一张 3:4 图片（去掉 9:16）',
    'club-event': '12-19 第二轮：分享面板只剩 3:4 图片（去掉 9:16 竖版）',
    'poi-detail': '12-19 第二轮：去掉常客一行',
  };
  Object.keys(R2).forEach((id) => {
    const r = R[id] || (R[id] = { kind: 'redesign', note: '' });
    r.status = 'pending'; r.date = '12-19';
    r.note = (r.note ? r.note + '。' : '') + R2[id];
  });
})(window.Proto);
