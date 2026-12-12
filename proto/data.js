/* Shared sample data, state labels and app-wide sheets. Page modules read Proto.data; extend it in your own
   page file (Proto.data.myThing = ...) instead of editing this file. Images live in assets/ (from the mini-program). */
(function (P) {
  P.stateNames = {
    normal: '正常', loading: '加载中', empty: '空', error: '出错', 'signed-out': '未登录', 'no-permission': '无权限',
    offline: '离线', partial: '部分加载', submitting: '提交中', success: '成功', failed: '失败', expired: '已过期',
    pending: '待处理', closed: '已关闭', full: '已满', ended: '已结束', paying: '支付中', 'not-started': '未开始',
    locked: '未解锁', done: '已完成', draft: '草稿', review: '审核中', rejected: '被拒', unavailable: '不可用',
  };
  const img = (n) => 'assets/' + n;
  P.data.account = true; // reviewer persona is signed in; the first-run flow resets this to a new, unsigned player
  P.data.me = { name: '探索者', level: 'Lv.6 城市探索者', lv: 6, exp: 1280, expNext: 1500, city: '上海', streak: 5, following: 12, fans: 34, avatar: img('avatar.jpg') };
  P.data.topics = [
    { id: 't1', title: '街头寻味猎人', sub: '一条巷子一口味道', tag: '自由探索', meta: '1 个玩法 · 4 小时', img: img('flavor-tour.jpg'), price: 39 },
    { id: 't2', title: '苏州河胶片计划', sub: '沿苏州河寻找四个镜头', tag: '自由探索', meta: '1 个玩法 · 5 小时', img: img('shanghai-slice.jpg'), price: 49 },
    { id: 't3', title: '高温末日逃生', sub: '浦东四座室内方舟', tag: '自由探索', meta: '1 个玩法 · 6 小时', img: img('heat-escape.jpg'), price: 59 },
    { id: 't4', title: '反预制人生实验', sub: '今天偏离标准答案一次', tag: '自由探索', meta: '1 个玩法 · 3 小时', img: img('treasure-hunter.jpg'), price: 29 },
    { id: 't5', title: '中年的一天', sub: '把一天过成一部短片', tag: '城市剧情', meta: '2 个玩法 · 3 小时', img: img('midlife-day.jpg'), price: 39 },
    { id: 't6', title: '城市相机', sub: '用一卷胶片记住一座城', tag: '玩法', meta: '拍照 · 2 小时', img: img('city-camera.jpg'), price: 0 },
  ];
  P.data.activities = [
    { id: 'a1', title: '外滩夜行', when: '今晚 19:30', where: '外滩 · 2.1 km', img: img('fe-night.jpg'), price: 68, seats: '剩 6 席' },
    { id: 'a2', title: '城市相机漫步', when: '周六 14:00', where: '武康路 · 3.4 km', img: img('city-camera.jpg'), price: 0, seats: '免费' },
    { id: 'a3', title: '寻宝猎人', when: '周日 10:00', where: '豫园 · 5.0 km', img: img('treasure-hunter.jpg'), price: 88, seats: '剩 12 席' },
  ];
  P.data.clubs = [
    { id: 'c1', name: '外滩夜行俱乐部', city: '上海', members: 26, groups: 3, img: img('club_apply_hero.jpg'), free: true },
    { id: 'c2', name: '苏州河摄影社', city: '上海', members: 58, groups: 1, img: img('shanghai-slice.jpg'), free: true },
    { id: 'c3', name: '寻味城市小队', city: '上海', members: 12, groups: 0, img: img('flavor-tour.jpg'), free: false },
  ];
  P.data.posts = [
    { id: 'p1', who: '探索者', where: '外滩夜行俱乐部', when: '2 小时前', text: '昨晚的外滩夜行路线太好玩了，第三个线索在老码头。', img: img('fe-night.jpg'), likes: 23, comments: 5 },
    { id: 'p2', who: '阿柚', where: '苏州河摄影社', when: '昨天', text: '胶片计划第二站，光线刚刚好。', img: img('shanghai-slice.jpg'), likes: 41, comments: 9 },
  ];
  P.data.tickets = [
    { id: 'k1', title: '外滩夜行', when: '12月12日 19:30', status: '待使用', img: img('fe-night.jpg') },
    { id: 'k2', title: '街头寻味猎人', when: '12月14日 10:00', status: '待使用', img: img('flavor-tour.jpg') },
    { id: 'k3', title: '苏州河胶片计划', when: '11月30日', status: '已使用', img: img('shanghai-slice.jpg') },
  ];
  P.data.orders = [
    { id: 'o1', title: '外滩夜行 · 2 张', amount: '¥136.00', status: '待使用', when: '12月10日' },
    { id: 'o2', title: '街头寻味猎人', amount: '¥39.00', status: '已完成', when: '12月2日' },
    { id: 'o3', title: '高温末日逃生', amount: '¥59.00', status: '已退款', when: '11月21日' },
  ];

  // App-wide sheets any page can open with data-sheet="publish" etc.
  P.sheets = {
    publish: ({ icon }) => `<h4>发布模板</h4>
      <div class="opt" data-sheet="create-theme" data-cover><span class="ic">${icon('flag', 20)}</span><div><b>发布主题</b><span>用模板组织一条城市路线</span></div></div>
      <div class="opt" data-push="publish-template"><span class="ic">${icon('sparkle', 20)}</span><div><b>发布玩法模板</b><span>设计谜题、任务和奖励</span></div></div>`,
    /* Create theme (Trip Way "Create Trip"): the whole sheet takes the colour of the swatch under the centre while you drag the strip; font chips restyle the name. */
    'create-theme': () => ({ cover: true, html: `<div class="ct" data-ct>
      <div class="ct-top"><span></span><button class="ct-go" data-ct-go>创建</button></div>
      <div class="ct-mid"><small>新建主题</small><input class="ct-name" data-ct-name placeholder="主题名称" maxlength="16" aria-label="主题名称"></div>
      <div class="ct-fonts" role="tablist">${[['经典', 'classic'], ['优雅', 'serif'], ['趣味', 'round'], ['打字机', 'mono'], ['窄体', 'cond']].map(([t, k], i) => `<button class="${i ? '' : 'sel'}" data-ct-font="${k}">${t}</button>`).join('')}</div>
      <div class="ct-sw" data-ct-sw>${['#8FE388', '#7FD4C6', '#9AA0A6', '#E9E6F5', '#B8A4F4', '#7C9CF5', '#F4D35E', '#F6A57C', '#F28B9B', '#2E2E33'].map((c) => `<button style="--c:${c}" data-c="${c}" aria-label="颜色 ${c}"></button>`).join('')}</div>
    </div>` }),
    share: ({ icon }) => `<h4>分享</h4><div class="hscroll" style="padding-bottom:12px">${['微信好友', '朋友圈', '复制链接', '生成海报', '保存图片'].map((t, i) => `<button class="gap8" style="width:72px;align-items:center;background:none;border:0;cursor:pointer" data-toast="${{ 微信好友: '已发送给微信好友', 朋友圈: '已分享到朋友圈', 复制链接: '已复制链接', 生成海报: '海报已生成，长按可保存', 保存图片: '已保存到相册' }[t]}"><span class="glass-btn" style="width:56px;height:56px;border-radius:16px">${icon(['bubble', 'sparkle', 'share', 'camera', 'down'][i], 24)}</span><span class="tiny muted">${t}</span></button>`).join('')}</div>`,
  };
})(window.Proto);
