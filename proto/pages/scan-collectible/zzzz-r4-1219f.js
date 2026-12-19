/* owner-1219f · lane R4 · scan-to-collectible pages on direction A (player dark, merchant light; shared layer:
   pages/gameplay/zzzz-r4-1219f.js). */
(function (P) {
  'use strict';
  const R4 = P.r4; if (!R4) return;
  R4.IDS.forEach((id) => { if (P.pages[id]) R4.wrap(id); });
  R4.sheets();
  R4.lightCopy('sc-css', /cam|coach|ar-|-ar\b|viewer|hud|find|reticle/i);
})(window.Proto);

/* owner-1219f · R4 registry marks + whats-new rows (pages/core/zz-wn-1219f.js collects them) */
(function (P) {
  'use strict';
  const R4 = P.r4; if (!R4) return;
  const R = (P.review = P.review || {});
  const NOTE = {
    'roam-passport': '12-19f R4：A 朱印护照 — 12 枚印的印章册（7 已盖、下一枚虚线脉动 3 次）、四格大数字、我的三行、齿孔邮票卡；漫游 tab「漫游护照」同一份',
    'journey-report': '12-19f R4：六站全印 — 衬线大标题，六枚站印依次落下（stamp 弹簧 60 ms 间隔），三格大数字，本局 / 节点分组列表，底部 结算 + 分享',
    'play-recap': '12-19f R4：本局回顾 — 衬线标题，店 / 站 / 检查点印依次落下，三格大数字',
    'journey-settle': '12-19f R4：结算 — 去掉步骤圆点，一枚「印」落下，三格大数字，纪念票根 / 排行榜两行',
    'roam-record': '12-19f R4：本次漫游 — 衬线标题、地图卡 + 回放、六格数字、点亮的地点与奖励用印章行',
    'official-routes': '12-19f R4：主题线路改齿孔邮票横排，城市线路改分组列表（印章 + 一行信息）',
    'official-route': '12-19f R4：线路详情 — 衬线标题、地图、三格数字、站点印章列表（可导航），底部「沿这条线路漫游」',
    'poi-detail': '12-19f R4：据点详情 — 大图、名字 + 营业点、右侧地点印（完成挑战后盖上）、收藏 / 导航 / 投一张 / 评价四个按钮、挑战卡、相册拼图、店铺分组、评价行',
    'roam-history': '12-19f R4：三格大数字、工具三按钮、按月分组 72 pt 行',
    'roam-start': '12-19f R4：地图卡、路线三选一（印章 + 勾选）、设置与出发前两组，去掉地图上的说明标签',
    'play-hub': '12-19f R4：三张玩法卡（大图 + 模式印 + 衬线标题 + 一行），进行中一行，更多 / 最近分组列表',
    'journey-seats': '12-19f R4 / I：内容里的「邀请」去掉，右上「+」打开邀请弹层',
    'sc-merchant-home': '12-19f R4：商家浅色（A 浅色：纸 #F5F0E6、卡 #FFFDF8、墨 #1F1A15）',
    'sc-make': '12-19f R4：商家浅色；拍摄 / 生成中的取景画面保持深色（相机）',
    roam: '12-19f R4：漫游 tab 的「漫游护照」分段改用新护照；地图在推入页面下不再把 tab 栏露出来',
  };
  R4.IDS.forEach((id) => {
    if (!P.pages[id]) return;
    const r = R[id] || (R[id] = { kind: 'redesign', note: '' });
    if (r.kind !== 'new') r.kind = 'redesign';
    r.status = 'pending'; r.date = '12-19';
    const n = NOTE[id] || `12-19f R4：A 朱印${R4.LIGHT.includes(id) ? '浅色（商家）' : '深色'}色板（暖纸黑、朱砂强调），系统分组列表 / 分段控件 / 白色主按钮，${R4.CLASS[id] === 'C' ? '游戏画面保持原样，只换外框' : '间距 20 / 28–32'}`;
    r.note = (r.note ? r.note + '。' : '') + n;
  });
  if (P.wn1219f && P.wn1219f.add) P.wn1219f.add('R4', [
    ['护照 · 一本印章册', 'Passport · a seal book', '12 枚朱印（7 已盖，下一枚虚线脉动三次），四格大数字，我的三行，去走走改齿孔邮票卡；漫游 tab 的护照分段同一份。', '12 cinnabar seals (7 stamped, the next one dashed and pulsing three times), four big numbers, three rows, perforated stamp cards; the 漫游 tab passport segment is the same.', [['roam-passport', 'normal'], ['roam-passport', 'mist'], ['roam', 'passport']]],
    ['跑完一局 · 印一枚一枚落下', 'Run finished · seals land one by one', '本局战报、本局回顾、结算：衬线大标题，站点 / 店 / 检查点的印依次落下（stamp 弹簧、60 ms 间隔、成功触感），NRC 三格大数字。结算去掉步骤圆点。', 'Run report, recap and settle: serif moment title, stop / shop / checkpoint seals land in sequence (stamp spring, 60 ms apart, success haptic), NRC three-up numbers. Settle loses its step dots.', [['journey-report', 'normal'], ['journey-report', 'in-progress'], ['play-recap', 'explore'], ['play-recap', 'score'], ['play-recap', 'monopoly'], ['journey-settle', 'normal']]],
    ['开始漫游 · 三张玩法卡', 'Play hub · three game cards', '大图 + 模式印 + 衬线标题 + 一行；进行中一行；更多与最近改分组列表。', 'Photo, mode seal, serif title, one line; a live row; more and recent as inset lists.', [['play-hub', 'normal'], ['play-hub', 'active'], ['roam-start', 'normal']]],
    ['线路与据点', 'Routes and places', '官方线路：主题改齿孔邮票横排，城市线路分组列表；线路详情：地图、三格数字、站点印章列表；据点详情：地点印（完成挑战后盖上）、四个操作按钮、挑战卡、相册拼图。', 'Official routes: themes as a perforated stamp rail, city routes as an inset list; route detail: map, three numbers, stop seals; place: a seal stamped after the challenge, four actions, challenge card, photo mosaic.', [['official-routes', 'normal'], ['official-route', 'normal'], ['poi-detail', 'normal'], ['poi-detail', 'completed']]],
    ['记录', 'Records', '漫游记录三格大数字 + 按月分组；本次漫游：地图回放 + 六格数字 + 点亮的地点 / 奖励印章行。', 'Roam history with three big numbers and month groups; a roam: map replay, six numbers, places and rewards as seal rows.', [['roam-history', 'normal'], ['roam-record', 'normal'], ['roam-record', 'no-track']]],
    ['收藏品 · 玩家深色、商家浅色', 'Collectibles · player dark, merchant light', '负责人决定 12：商家首页和招牌收藏品流程改 A 浅色（拍摄取景保持深色）；玩家的我的城市收藏 / 收藏品 / 找到收藏品改 A 深色。收集册三段改系统分段控件。', 'Owner decision 12: the merchant home and the make-a-collectible flow are A light (the capture viewfinder stays dark); the player pages are A dark. The 收集册 switcher is a system segmented control.', [['sc-merchant-home', 'live'], ['sc-make', 'intro'], ['sc-make', 'details'], ['sc-collection', 'normal'], ['sc-item', 'normal'], ['p3-stamp-album', 'normal']]],
    ['游戏（C 类）', 'Games (class C)', '城市大富翁、城市迷雾、城市定向、圣诞寻树、体感小游戏和 games/ 里的游戏画面不改，只换外框（返回 / 关闭在左上，工具在弹层）。', 'City Monopoly, City Fog, orienteering, Christmas tree hunt, the sensor games and games/ keep their renderers; only the native chrome changed (back / close top-leading, tools in a sheet).', [['monopoly', 'normal'], ['city-fog', 'normal'], ['orienteering', 'normal'], ['journey-xmas-city', 'normal']]],
  ], 'handoff/PROTO-INTEGRATED-1218-REPORT.md § owner-1219f-R4');
})(window.Proto);

/* owner-1219f · R4 English for the shortened labels */
(function (P) {
  if (!P.r4) return;
  P.r4.en({
    '光线太暗 · 开灯后重扫，或导入模型': 'Too dark · turn on a light and rescan, or import a model',
    '需要带激光雷达的 Pro 机型 · 也可以导入模型': 'Needs a Pro iPhone with LiDAR · or import a model',
    '扫一件店里的东西，玩家到店用 AR 收下': 'Scan one thing in your shop; players collect it in AR on site',
    '40 秒移动 1.2 公里，不像步行 · 可扫码到达': '1.2 km in 40 s is not walking · scan the code to arrive',
    '定位精度 ±260 米 · 到开阔处或扫码到达': 'Accuracy ±260 m · move into the open or scan the code',
    '离老码头 612 米 · 开局范围 300 米': '612 m from Old Pier · start range 300 m',
    '只用于判定本站 · 不公开 · 30 天后删除': 'Only used to verify this stop · private · deleted after 30 days',
    '故事约 40 分钟 · 可分几天听完': 'Story about 40 min · listen over several days',
    '昨天 21:40 · 已走 1.8 公里 · 点亮 6 个街区': 'Yesterday 21:40 · 1.8 km walked · 6 districts lit',
    '改为「始终」定位，锁屏也能点亮': 'Set location to Always to light streets while locked',
    '15 分钟内到外白渡桥 · ✦50 +「桥」字印 · 640 m': 'Reach Garden Bridge in 15 min · ✦50 + the 桥 seal · 640 m',
    '需要运动与方向权限 · 也可以手动玩': 'Needs motion and orientation access · or play by hand',
    '「走马灯」12月1日–15日限定 · 下一期会提醒你': 'Lantern is Dec 1–15 only · we will remind you next time',
    '这个节点暂时打不开': "This stop can't be opened right now",
    '清掉本机的迷雾、足迹和漫游记录 · 已上传的记录保留': 'Clears fog, tracks and roam records on this phone · uploaded records stay',
  });
})(window.Proto);
(function (P) { if (P.r4) P.r4.en({ '2 件道具 · 1 张券': '2 items · 1 coupon', '主题背包 · 2 件道具 · 1 张券': 'Theme backpack · 2 items · 1 coupon', '纪念票根': 'Keepsake stub', '保存或分享': 'Save or share', '评价与分享': 'Rate and share', '排行榜': 'Leaderboard', '已通关 · 12月10日': 'Cleared · Dec 10', '本关': 'This round', '印': '印' }); })(window.Proto);
(function (P) { if (P.r4) P.r4.en({"沿中山南路向南 236 米 · 红色铸铁路灯处": "South on Zhongshan S Rd 236 m · at the red cast-iron lamp", "24 小时内出结果 · 可以先去下一站": "Result within 24 h · you can go on to the next stop", "原局重验 · 只取一次当前位置": "Re-verify · one location reading", "离线 · 位置已暂存，联网后提交": "Offline · location saved, submits when back online", "翻过来再扫一圈，补上底部": "Flip it and scan once more to capture the base", "已转成 USDZ": "Converted to USDZ", "USDZ / GLB · 最大 50 MB · 30 万面以内": "USDZ / GLB · up to 50 MB · under 300k faces", "故事里不能写价格和优惠": "No prices or offers in the story", "1 个工作日内出结果": "Result within 1 working day"}); })(window.Proto);
