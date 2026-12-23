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
  // 12-19 owner review round 3 (cloud-1219 proto-v4-align): align team / event / club-leader pages with the owner's v4 prototypes (2026-10-27)
  P.reviewBets.v4 = { zh: 'v4 对齐 · 队伍 / 活动 / 未成年', en: 'v4 alignment · teams / events / minors', lane: 'proto/integrated-1218', report: 'handoff/PROTO-INTEGRATED-1218-REPORT.md § owner-1219c' };
  if (P.reviewBetOrder.indexOf('v4') < 0) P.reviewBetOrder.push('v4');
  const V4NEW = {
    'age-gate': { why: '登录后确认年龄：出生日期算年龄；已满 18 周岁 / 未满 18 周岁（进监护授权，不是死路）/ 暂不填写（未知 ≠ 成年，报名前要补）', ext: '新增 · 小程序没有年龄确认（用户服务协议 §十 写不面向未成年人）', entry: 'login 登录 / 通过 Apple 登录' },
    'minor-mode': { why: '未成年模式总览：我的状态、我是监护人、我授权的孩子、规则（下单付款不需要监护授权；满 18 周岁自动结束）', ext: '新增', entry: '设置「未成年模式」；age-gate' },
    'guardian-auth': { why: '监护授权：监护人填孩子出生日期生成邀请码 → 孩子确认（看到授权内容：姓名 + 手机号，用于报名）→ 双方看到授权记录，监护人可撤销', ext: '新增', entry: 'age-gate 未满 18 周岁；minor-mode' },
  };
  Object.keys(V4NEW).forEach((id) => {
    R[id] = Object.assign(R[id] || {}, { bet: 'v4', kind: 'new', status: 'pending', date: '12-19', note: '12-19 v4 对齐：未成年模式 / 监护授权（负责人 v4 原型 2026-10-27）' }, V4NEW[id]);
  });
  const V4 = {
    'topic-detail': '12-19 v4 对齐：组队卡每队显示开始时间 · 集合点、n/4、还差 n 人（满员不显示），点队伍进队伍详情，「查看本场全部队伍 ›」进我的队伍 · 本场招募；开局前准备 加载中 / 加载失败 · 轻点重试 / 夜间 20:00–06:00 开放 / 还有 2 项未勾选 / 已全部勾选 / 未登录，开始游玩先做安全预检',
    'my-teams': '12-19 v4 对齐：已通过 / 审核中 / 带队 / 未通过 改为可筛选标签；本场招募（已加入 · 进入队伍 / 可申请 · 申请加入）',
    'team-detail': '12-19 v4 对齐：队伍进度矩阵（节点 × 成员，队长 / 队员 / 我 / 不在岗）、全队已完成 n / 8 个节点、当前在岗 n 人每项需 m 人完成（ceil(比例 × 在岗)，doneTaskIds 随 /api/play/arrive 更新）、排名、退队不退款提示',
    'club-live-board': '12-19 v4 对齐：队伍卡和成员弹层复用队伍进度矩阵（另有答题和位置）',
    'play-session': '12-19 v4 对齐：游玩页「更多」入口；更多照小程序顺序：联系主办 / 联系商家（只拨号，灰字）、同行者榜、暂停这一局（点按暂停，长按 3 秒结束）、队伍位置 3/4 地图、旅程手记、入场码、扫码到达、自动记录足迹、到点提醒；站点卡：故事 + 去<下一站> ›',
    'official-detail': '12-19 v4 对齐：报名 → 签到 → 开局 → 联系主办；集合与联系（联系主办 · 拨打 + 灰字）；到场签到（签到窗口、号码布、每 30 秒自动刷新的签到码、更换签到码；签到只记录到场，不影响计时、成绩或奖励）',
    'play-arrive': '12-19 v4 对齐：移动速度异常被拦 → 申诉（原因 + 说明）→ 复核 → 原局重验 / 未通过',
    'orient-score': '12-19 v4 对齐：成绩流程 结算 → 公示 → 争议 → 我的申诉；公示期暂列',
    'appeal': '12-19 v4 对齐：我的申诉列出到达申诉（与计分申诉、成绩争议并列）',
    'settings': '12-19 v4 对齐：加「未成年模式」一行',
    'login': '12-19 v4 对齐：登录后先确认年龄（age-gate）',
  };
  Object.keys(V4).forEach((id) => {
    const r = R[id] || (R[id] = { kind: 'redesign', note: '' });
    if (r.kind !== 'new') r.kind = 'redesign';
    r.status = 'pending'; r.date = '12-19';
    r.note = (r.note ? r.note + '。' : '') + V4[id];
  });

  // 12-19 owner review round 3 (cloud-1219 proto-design-round3): handoff/DESIGN-STANDARD-1219.md (NRC / Strava bar)
  P.reviewBets.r3 = { zh: '第三轮 · 设计标准', en: 'Round 3 · design standard', lane: 'proto/integrated-1218', report: 'handoff/PROTO-INTEGRATED-1218-REPORT.md § owner-1219d' };
  if (P.reviewBetOrder.indexOf('r3') < 0) P.reviewBetOrder.push('r3');
  P.stateNames = P.stateNames || {};
  P.stateNames['owner-1219d'] = P.stateNames['owner-1219d'] || '12-19 第三轮';
  R['team-invites'] = Object.assign(R['team-invites'] || {}, { bet: 'r3', kind: 'new', status: 'pending', date: '12-19',
    note: '12-19 第三轮：组队邀请 收到 / 发出；收到的邀请是卡片（加入 / 婉拒），发出邀请是原地两步的 D 弹层（选人、场次、章节、留言、预览），发出的可撤回',
    why: '负责人 12-19 设计标准 §4：收到的组队邀请不能是页面；发出邀请要能选人、选章节场次、写留言、看对方主页', ext: '新增 · 小程序只有邀请码 / 分享链接', entry: '通知 · 漫游地图 · 队伍详情「已发出的邀请」· 邀请队友' });
  const R3 = {
    'club-live-board': '12-19 第三轮：改名「队伍状态」；一列队伍卡（队名、用时、状态点、当前站、进度条 n/8、头像），点卡片 E 全屏（实时地图 + 成员 + 每站进度，答案收在站下）',
    'club-director': '12-19 第三轮：邀请商家改为原地两步（商家卡片 → 邀约设置：站点、条款键值、留言），无步骤条、无底部上一步，× 在左上（每步同一位置），第 2 步返回紧随其后',
    'my-templates': '12-19 第三轮：列表左右 20、行高 72、状态圆点 + 字、副标题一行',
    'team-detail': '12-19 第三轮：成员头像可点（名字 + 队长 / 队员在下方），三格大数字，过期一行小字；「已发出的邀请」入口；邀请队友打开新的发出邀请弹层；去掉原型演示按钮',
    'notifications': '12-19 第三轮：组队邀请通知打开邀请卡片',
    'roam': '12-19 第三轮：地图上的组队邀请（状态 team-invite）打开邀请卡片',
    'publish-activity': '12-19 第三轮：去掉步骤条和底部「上一步」（左上返回退一步），发布成功加「查看项目 / 完成」',
    'play-hub': '12-19 第三轮：三张玩法卡说明改一行标签',
    'fe-play': '12-19 第三轮：副标题改「6 家小店 · 30 天内任意顺序」',
    'impact-memory': '12-19 第三轮：说明改短标签', 'impact-month': '12-19 第三轮：说明改短标签',
    'safety-share': '12-19 第三轮：说明改短标签；去掉「（演示）」', 'privacy-nearby': '12-19 第三轮：说明改短标签',
    'stamp-set': '12-19 第三轮：图例改短', 'crew-diary': '12-19 第三轮：说明改「每周日 21:00 更新」',
    'blocked-users': '12-19 第三轮：说明改短', 'club-join-requests': '12-19 第三轮：说明改短', 'notify-settings': '12-19 第三轮：去掉开发说明',
    'club-ai-plan': '12-19 第三轮：说明改短', 'home-feed': '12-19 第三轮：俱乐部推广卡说明改短',
    'play-sensor': '12-19 第三轮：默认状态显示了程序报错文字，已修；说明改短', 'friend-profile': '12-19 第三轮：修横向滚动',
    'guardian-auth': '12-19 第三轮：去掉「（演示）」字样', 'official-detail': '12-19 第三轮：去掉「（原型）模拟」字样',
    'checkout': '12-19 第三轮：去掉「模拟：支付失败 / 结果待确认」按钮（用状态面板看）', 'club-topic-detail': '12-19 第三轮：去掉「模拟」字样',
    'play-arrive': '12-19 第三轮：去掉「（演示）」字样', 'publish-topic': '12-19 第三轮：去掉「（原型）」字样',
    'club-detail': '12-19 第三轮：扫码弹层去掉「模拟」与底部关闭', 'club-workbench': '12-19 第三轮：已解散状态改「去俱乐部」',
    'club-enroll': '12-19 第三轮：无权限 / 加载失败不再放底部返回', 'club-apply': '12-19 第三轮：去掉底部返回', 'club-create': '12-19 第三轮：去掉底部返回',
    'topic-detail': '12-19 第三轮：链接失效改「去首页」', 'topic-merchant-info': '12-19 第三轮：承接进度弹层去掉底部关闭',
    'merchant-intro': '12-19 第三轮：底部返回改「回到首页」', 'post-detail': '12-19 第三轮：加载失败去掉底部返回',
    'im-list': '12-19 第三轮：合作邀请弹层去掉底部关闭',
    'club-roles': '12-19 第三轮：无权限 / 过期状态底部「返回」改「回到俱乐部」', 'club-notify': '12-19 第三轮：无权限状态「返回」改「回到俱乐部」',
    'club-badges': '12-19 第三轮：加载失败去掉底部返回', 'scan-entry': '12-19 第三轮：去掉「模拟」字样', 'stamp-earn': '12-19 第三轮：去掉「模拟」字样',
    'square': '12-19 第三轮：加载失败去掉底部「返回上一页」', 'topic-merchant-apply': '12-19 第三轮：去掉底部返回',
    'journey-xmas-city': '12-19 第三轮：「返回」改「取消」', 'xmas-hunt': '12-19 第三轮：「返回」改「取消」', 'play-kit': '12-19 第三轮：去掉「演示」字样',
    'p3-stamp-camera': '12-19 第三轮：相机失败「返回上一页」改「重试」', 'playkit-holder': '12-19 第三轮：「返回」改「去首页」',
    'publishkit': '12-19 第三轮：俱乐部推广卡说明改短', 'home': '12-19 第三轮：俱乐部推广卡说明改短',
  };
  Object.keys(R3).forEach((id) => {
    const r = R[id] || (R[id] = { kind: 'redesign', note: '' });
    if (r.kind !== 'new' || id === 'club-live-board') r.kind = 'redesign';
    r.status = 'pending'; r.date = '12-19';
    r.note = (r.note ? r.note + '。' : '') + R3[id];
  });
  // owner-1219e · §7 component catalog — parts rebuilt from the source components the owner named (report § owner-1219e)
  const R7 = {
    'club-live-board': '12-19 §7：队伍卡按 affectui Running Now / Agent Fleet + boardui 分段进度 + bencho 头像组；卡片放大到全屏（transitions.dev Card resize）；全屏里弧形进度环、Stat Card、站点 Workflow Run Timeline',
    'team-invites': '12-19 §7：邀请卡按 affectui Decision Card / bencho Access request，婉拒 / 加入并排，加入后对勾；列表 kobra Item + Badge',
    'club-director': '12-19 §7：邀请商家改 kobra Product Cards 两列网格（评分角标、选中对勾、ⓘ 进商家页）',
    'team-detail': '12-19 §7：三格数字改 affectui Stat Card + 滚动数字',
    'my-templates': '12-19 §7：列表行改 kobra Item + Badge',
    'official-detail': '12-19 §7：我的签到码改 bencho Ticket + kobra 圆点二维码（波纹出现）；活动流程改 bencho Progress tracker',
    'order-detail': '12-19 §7：订单进度改 affectui Workflow Run Timeline',
    'appeal': '12-19 §7：申诉列表改 kobra Item + Badge（圆点 + 字）',
    'guardian-auth': '12-19 §7：邀请码输入改 kobra Input OTP；生成的邀请码按 6 格显示',
    'invoice-title-edit': '12-19 §7：表单改 kobra Form Field（标签在上、聚焦圈、字数、出错抖动）',
    'invoice-list': '12-19 §7：发票列表改 kobra Item + Badge，金额靠右',
    'orient-score': '12-19 §7：成绩流程改 bencho Progress tracker',
    'play-arrive': '12-19 §7：申诉进度改 bencho Progress tracker（颜色随状态）；申诉说明改 kobra Textarea',
    'ticket-wallet': '12-19 §7：入场码改 kobra 圆点二维码（波纹出现）',
    'play-session': '12-19 §7：长按结束改 bencho Hold to delete 细节（按下缩小、红色渐变填充）',
  };
  Object.keys(R7).forEach((id) => {
    const r = R[id] || (R[id] = { kind: 'redesign', note: '' });
    if (r.kind !== 'new') r.kind = 'redesign';
    r.status = 'pending'; r.date = '12-19';
    r.note = (r.note ? r.note + '。' : '') + R7[id];
  });
  // 12-19 initiative A · design direction (handoff/INITIATIVES-1219.md § A, spec handoff/DESIGN-DIRECTION-1219.md)
  P.reviewBets.dd = { zh: '设计方向 · 三选一', en: 'Design direction · pick one', lane: 'proto/integrated-1218', report: 'handoff/DESIGN-DIRECTION-1219.md' };
  if (P.reviewBetOrder.indexOf('dd') < 0) P.reviewBetOrder.push('dd');
  R['design-direction'] = Object.assign(R['design-direction'] || {}, { bet: 'dd', kind: 'new', status: 'pending', date: '12-19',
    note: '12-19 设计方向：A 朱印 / B 灯火 / C 棋盘，各 6 屏（首页、主题详情、游玩 HUD、护照、队伍状态、设置）浅色 + 深色；推荐 A，HUD 和漫游地图借 B 的点亮迷雾',
    why: '负责人 12-19 计划 A：一句话主张、标志元素、字体 / 颜色 / 动效体系；三个方向在同一套 iOS 26 系统框架里只换内容', ext: '仅原型（方向评审页）', entry: '审核列表 · 12-18 新增索引' });
})(window.Proto);
