/* topic-template lane · 模板 area: 玩法模板详情 (templatedetail), 主题模板预览 (topic-preview),
   主题模板详情 (topic-detail) and the 模板货架 (shelf component as a page).
   MP sources: pages/templatedetail/{templatedetail,topic-preview,topic-detail,shelf}. Legacy /pages/templatedetail2 skipped. */
(function (P) {
  'use strict';
  const tt = P.tt;
  const D = P.data.tt;
  const esc = P.esc;
  const I = P.icon;
  const A = (n) => tt.img(n);
  const px = (rpx) => Math.round(rpx * 402 / 750);

  /* ------------------------------------------------------------------ data */
  // 玩法货架清单(shelf/game-covers.js):标题 → [封面, 分组, 一行短介绍]
  const SHELF_GAMES = [
    ['今晚的暗号', 'secret-code', 'shop', '说出暗号拿奖励'], ['老板的秘密题', 'secret-question', 'shop', '答对店铺小问题'],
    ['拍下这一刻', 'photo-moment', 'city', '一张照片过关'], ['收集这枚风味印章', 'flavor-stamp', 'shop', '到店集印章'],
    ['新品盲测局', 'blind-test', 'shop', '抢先试新品'], ['今日搭配任务', 'style-mission', 'shop', '搭出今日风格'],
    ['集合点亮', 'gather', 'team', '到点领身份'], ['小队竞速点亮', 'team-race', 'team', '抢先点亮目标'],
    ['街角谜题', 'street-puzzle', 'city', '找线索解暗号'], ['城市取景任务', 'city-camera', 'city', '按主题拍一张'],
    ['城市接力棒', 'relay', 'team', '解题传给下一队'], ['今日角色任务', 'role-mission', 'team', '抽身份做任务'],
    ['招牌菜限时盲猜', 'signature-dish', 'shop', '限时猜菜名'], ['咖啡风味人格', 'coffee-personality', 'shop', '两题测风味'],
    ['分支故事接力', 'branch-story', 'team', '轮流讲故事'], ['细节观察挑战', 'detail-observation', 'city', '90 秒找细节'],
    ['一桌任务宾果', 'table-bingo', 'team', '同桌破冰'], ['小队能量接力', 'team-energy', 'team', '小队答题接力'],
    ['闭眼味觉师', 'blind-taste', 'shop', '闭眼猜味道'], ['沉默点单', 'silent-order', 'shop', '不说话点单'],
    ['便利店调酒师', 'diy-drink', 'shop', '调一杯起个名'], ['治愈音乐角', 'music-corner', 'shop', '听完一首歌'],
    ['午夜电台', 'midnight-radio', 'shop', '只在深夜开放'], ['低碳行动', 'low-carbon', 'city', '步数换爪印'],
    ['今日城市签', 'daily-city-sign', 'city', '每天一张签'],
  ];
  const GROUPS = [{ key: 'shop', name: '到店互动', color: '#FF9F0A' }, { key: 'team', name: '小队协作', color: '#0A84FF' }, { key: 'city', name: '城市探索', color: '#30D158' }];
  const FEATURED_GAMES = [
    ['一桌任务宾果', '三项任务，一桌人。', '等餐时抽三张卡，同桌一起完成。', '#2f3636'],
    ['分支故事接力', '轮到你讲下一段。', '2–4 人接力，故事走向由你们决定。', '#423c23'],
    ['招牌菜限时盲猜', '60 秒猜出招牌。', '看三条线索，抢先说出店里的招牌菜。', '#4e4a4a'],
    ['闭眼味觉师', '闭上眼，尝一口。', '从四个选项里猜出杯里是什么。', '#764a22'],
    ['城市取景任务', '拍下今天的城市。', '按主题找画面，一张照片就过关。', '#483933'],
    ['小队竞速点亮', '谁先到，谁点亮。', '和队友分头出发，抢先点亮目标点。', '#262f3f'],
    ['拍下这一刻', '把这一刻拍下来。', '一张照片，完成今天的城市任务。', '#392b3a'],
    ['咖啡风味人格', '测测你的咖啡人格。', '两道选择题，抽一张专属风味卡。', '#373d41'],
  ];
  const GRP_DEF = { shop: { mins: 10, people: '1-4 人', diff: '简单' }, team: { mins: 25, people: '小队 2-6 人', diff: '中等' }, city: { mins: 15, people: '单人可玩', diff: '简单' } };
  const CAT_GRP = { 城市探索: 'city', 拍照: 'city', 解谜: 'city', 互动: 'shop', 美食: 'shop', 团队: 'team', 剧情: 'team' };
  // 主题模板 lane 数据的玩法 + 货架上的 25 个玩法,统一成一种形状
  const GAMES = D.games.map((g) => ({ id: g.id, title: g.title, short: g.sub, cover: g.cover, grp: CAT_GRP[g.cat] || 'city', cat: g.cat, mins: g.mins, people: g.people, diff: g.diff, uses: g.uses }))
    .concat(SHELF_GAMES.map(([title, slug, grp, short], i) => Object.assign({ id: 'sg-' + slug, title, short, cover: tt.cover('game-' + slug), grp, uses: 120 + ((i * 137) % 900) }, GRP_DEF[grp])));
  GAMES.forEach((g) => { const f = FEATURED_GAMES.find((x) => x[0] === g.title); if (f) { g.lead = f[1]; g.rest = f[2]; g.tint = f[3]; } });
  const ALIAS = { 音乐角落: 'sg-music-corner' };
  const findTpl = (id) => GAMES.find((g) => g.id === id) || GAMES.find((g) => g.id === D.findGame(id).id);
  const tplByTitle = (t) => GAMES.find((g) => g.title === t) || findTpl(ALIAS[t] || '') ;

  // 主题(shelf/art.js THEMES + 展示名)
  const THEMES = [
    ['城市藏宝猎人', '外滩秘宝猎人', 'treasure-hunter', 1, 150, 3, 6, '沿外滩寻找失落的藏宝图', 19],
    ['异常事务局：不存在的坐标', '', 'anomaly-coordinate', 1, 120, 3, 5, '城市里出现了不该存在的坐标', 216],
    ['末日广播：最后一座中继站', '', 'apocalypse-broadcast', 1, 180, 3, 6, '在信号中断前找到最后的中继站', 264],
    ['时间污染：被删除的今天', '', 'time-pollution', 1, 100, 3, 5, '把被删除的一天找回来', 36],
    ['风味巡游', '街头寻味猎人', 'flavor-tour', 2, 240, 4, 4, '一条巷子一口味道', 31],
    ['不惑之年', '四十岁出逃指南', 'midlife-day', 2, 180, 4, 4, '把一天过成一部短片', 97],
    ['预制人生', '反预制人生实验', 'prebuilt-life', 2, 180, 4, 4, '今天偏离标准答案一次', 26],
    ['高温末日逃生', '', 'heat-escape', 2, 360, 4, 4, '浦东四座室内方舟', 209],
    ['上海像一部旧电影', '苏州河胶片计划', 'old-movie', 2, 300, 4, 4, '沿苏州河寻找四个镜头', 211],
    ['生活不掉线', '城市离线生存册', 'life-backup', 1, 90, 2, 4, '断网一下午，也能过得很好', 199],
    ['上海生活切片', '魔都折叠切片', 'shanghai-slice', 1, 120, 3, 5, '把城市折成五个切面', 18],
    ['四十正当时', '重启人生游乐场', 'midlife-forty', 2, 200, 4, 4, '给人生按一次重启键', 32],
    ['一起动起来', '城市多巴胺开跑', 'fe-move', 2, 90, 3, 3, '跑起来，城市就亮了', 27],
    ['咖啡散步', '梧桐咖啡漫游局', 'fe-coffee', 2, 120, 3, 3, '梧桐树下走三家店', 21],
    ['茶里偷闲', '偷闲茶馆奇遇', 'fe-tea', 2, 100, 3, 3, '一壶茶的工夫', 26],
    ['周末做点东西', '周末造物实验室', 'fe-craft', 2, 180, 3, 3, '周末亲手做一件东西', 17],
    ['今天认真约会', '心动双人漫游记', 'fe-date', 2, 150, 3, 3, '两个人的城市支线', 215],
    ['朋友别只在群里', '逃离微信群面基局', 'fe-friends', 2, 160, 3, 3, '把群聊搬到街上', 36],
    ['穿出新心情', '街头换装变身局', 'fe-style', 2, 120, 3, 3, '换一身衣服换一种心情', 20],
    ['夜猫子城市生活', '午夜霓虹漫游者', 'fe-night', 2, 140, 3, 3, '夜里的城市另有一张地图', 252],
  ].map(([key, disp, slug, type, mins, chapters, games, sub, hue]) => ({
    id: 'st-' + slug, key, title: disp || key, sub, slug, cover: tt.cover('topic-' + slug), productType: type, type: type === 1 ? '城市定向' : '自由探索',
    mins, seconds: mins * 60, chapterCount: chapters, games, glow: `hsla(${hue},${hue === 252 ? 38 : 35}%,34%,.85)`, author: '城瘾', official: true,
  }));
  const glowFor = (cover) => { const t = THEMES.find((x) => x.cover === cover); return t ? t.glow : 'hsla(270,45%,34%,.85)'; };
  function findTopicAny(id) {
    const st = THEMES.find((t) => t.id === id);
    if (st) return Object.assign({}, st, { nodes: Math.min(st.games, 6) });
    const t = D.findTopic(id);
    return { id: t.id, key: t.title, title: t.title, sub: t.sub, cover: t.cover, productType: t.type === '城市定向' ? 1 : 2, type: t.type, mins: t.hours * 60, seconds: t.hours * 3600, chapterCount: 3, games: t.nodes, nodes: t.nodes, glow: glowFor(t.cover), author: t.author, official: t.author === '城瘾官方' };
  }
  const fmtMin = (m) => (m < 60 ? m + ' 分钟' : Math.floor(m / 60) + ' 小时' + (m % 60 ? (m % 60) + ' 分' : ''));
  const TEASERS = ['门牌上刻着建成的年份，先找到它', '向店员问出那句只说一次的话', '钟声曾经传到这里，听一听', '把散落的碎片拼成街区地图', '对上暗号，换一张线索卡', '在老机位复刻一张照片'];
  function chaptersOf(t) {
    let left = t.nodes || 6;
    return D.chapters.map((c) => { const nodes = c.nodes.slice(0, Math.max(0, Math.min(c.nodes.length, left))); left -= nodes.length; return Object.assign({}, c, { nodes }); }).filter((c) => c.nodes.length);
  }

  /* ------------------------------------------------------------------ detail model for one 玩法模板 */
  const SCENE_ICON_RULES = [[/运动|健身|徒步|户外|跑/, 'sport'], [/科技|数码|电子/, 'tech'], [/咖啡|茶饮|饮品/, 'coffee'], [/美食|烹饪|餐|吃/, 'food'], [/娱乐|游戏|达人|电竞/, 'fun'], [/宠物/, 'pet'], [/商务|职场|办公/, 'biz'], [/世界|旅行|旅游/, 'world'], [/出行|交通|驾/, 'travel'], [/戏剧|演出|剧场|表演|话剧/, 'stage'], [/文化|历史|人文|博物|古迹/, 'culture'], [/设计|美学|艺术|文艺|手作/, 'art'], [/衣物|洗护|服饰/, 'cloth'], [/家政|维修/, 'repair'], [/亲子|家庭|儿童/, 'family'], [/摄影|拍照|影像/, 'photo'], [/城市|街区|城区|商圈/, 'city']];
  const sceneIcon = (n) => { const r = SCENE_ICON_RULES.find((x) => x[0].test(n)); return A('cat/' + (r ? r[1] : 'other') + '.png'); };
  function detailOf(g) {
    const t = g.title;
    const method = /观察|宾果|人格|盲测|盲猜|味觉|签|盲品/.test(t) ? 3 : /暗号|秘密|谜题|问答|拼图|接力|剧情|故事/.test(t) ? 1 : 0;
    const methodStr = method === 3 ? '选择题验证' : method === 1 ? '文字验证' : /拍|取景|照/.test(t) ? '拍照验证' : '定位验证';
    const q = method === 3
      ? (/观察/.test(t) ? { q: '门楣上刻着的建成年份是哪一年？', o: ['1912 年', '1924 年', '1930 年', '1937 年'] }
        : /味|盲|菜|宾果/.test(t) ? { q: '杯里的第一种味道是什么？', o: ['柑橘', '焦糖', '茉莉', '烟熏'] }
          : { q: '你更想在哪种时刻喝一杯？', o: ['清晨出门前', '午后发呆时', '傍晚散步后', '深夜收工后'] })
      : method === 1 ? { q: /暗号/.test(t) ? '对店员说出今晚的暗号' : '这一站的答案是什么？', o: [] } : { q: '', o: [] };
    const scenes = { shop: ['咖啡茶饮', '美食餐饮', '城市街区'], team: ['娱乐游戏', '亲子家庭', '商务团建'], city: ['城市街区', '摄影拍照', '文化历史'] }[g.grp];
    const materials = { shop: ['任务卡', '店铺小礼品', '印章'], team: ['队伍号码牌', '计时器', '任务卡'], city: ['手机', '充电宝'] }[g.grp];
    return {
      desc: (g.lead ? g.lead + g.rest : g.short + '。') + `把「${t}」放进你的路线或门店活动里：玩家到点后打开任务卡，按规则完成就能点亮这一站。适合 ${g.people} 一起玩，单局约 ${g.mins} 分钟，不需要额外搭建场地，店员只要记住一句话就能接待。`,
      rules: ['到达节点后打开任务卡，先读完本关说明', `按提示完成「${t}」任务：${g.short}`, method === 0 ? '在指定位置拍照或定位打卡，提交给系统核验' : '提交答案，系统即时核验对错', '通过后点亮节点，领取下一条线索或奖励', '超时未完成可以跳过，本关不计入通关勋章'],
      method, methodStr, question: q.q, options: q.o, scenes, sceneIcons: scenes.map(sceneIcon), materials,
      rating: (4.4 + ((g.uses || 100) % 6) / 10).toFixed(1), comments: Math.round((g.uses || 100) / 9),
      story: '我们想让玩家在十几分钟里，真正停下来看一眼身边的城市 —— 规则越简单，大家越愿意抬头。',
    };
  }

  /* ------------------------------------------------------------------ live state (survives re-render) */
  const LIVE = {
    tpl: { desc: false, rule: false, cap: {}, answer: '', opt: '', reason: '', viewer: null },
    prev: { id: '', sel: 0, flip: false },
    td: { opening: false },
    shelf: { tab: 0, tf: 'all', gf: 'all', feat: 0 },
  };
  const reduced = () => window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  /* ------------------------------------------------------------------ css */
  tt.css('template', `
    .topic-template-xb-bg{position:absolute;left:0;right:0;top:0;height:520px;z-index:0;overflow:hidden;pointer-events:none;will-change:transform,opacity}
    .topic-template-xb-bg img{position:absolute;left:-12%;top:-15%;width:124%;height:130%;object-fit:cover;filter:blur(36px) saturate(1.35)}
    .topic-template-xb-bg::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(136,136,136,.2) 0%,rgba(136,136,136,.2) 46%,rgba(2,1,4,.58) 62%,#000 82%)}
    .topic-template-xb{position:relative;z-index:1}
    .topic-template-xb-nav{transition:background .25s}
    .topic-template-xb-nav .topic-template-xb-mini{position:absolute;left:72px;right:110px;top:54px;height:52px;display:flex;align-items:center;justify-content:center;gap:8px;opacity:0;transform:translateY(6px);transition:opacity .25s,transform .35s var(--spring);pointer-events:none;font:600 15px var(--sysd);white-space:nowrap;overflow:hidden}
    .topic-template-xb-nav .topic-template-xb-mini img{width:26px;height:26px;border-radius:8px;object-fit:cover;flex:0 0 auto}
    .topic-template-xb-nav .topic-template-xb-mini span{overflow:hidden;text-overflow:ellipsis}
    .topic-template-xb-nav.topic-template-xb-navc::before{background:var(--glass-strong);backdrop-filter:blur(20px) saturate(1.6);-webkit-backdrop-filter:blur(20px) saturate(1.6);border-bottom:.5px solid var(--line)}
    .topic-template-xb-nav.topic-template-xb-navc .topic-template-xb-mini{opacity:1;transform:none}
    .topic-template-xb-nav .glass-btn.on{color:#FF6961}
    .topic-template-xb-head{display:flex;align-items:center;gap:16px;padding:16px 16px 20px}
    .topic-template-xb-cover{width:${px(230)}px;height:${px(230)}px;border-radius:16px;overflow:hidden;flex:none;background:var(--elev);box-shadow:0 10px 30px rgba(0,0,0,.35);cursor:pointer;display:grid;place-items:center}
    .topic-template-xb-cover img{width:100%;height:100%;object-fit:cover;display:block}
    .topic-template-xb-cover img.art{width:70%;height:70%;object-fit:contain}
    .topic-template-xb-meta{flex:1;min-width:0}
    .topic-template-xb-title{font:700 20px/1.25 var(--sysd);display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
    .topic-template-xb-sub{margin-top:4px;font-size:15px;color:rgba(255,255,255,.82);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;background:none;border:0;padding:0;cursor:pointer;display:block;max-width:100%;text-align:left}
    .topic-template-xb-badge{display:inline-block;margin-top:8px;font:700 12px var(--sys);color:#0A0A0A;background:#F8F8F8;padding:2px 6px;border-radius:4px}
    .topic-template-xb-cta{display:flex;align-items:center;gap:12px;padding:0 16px;margin-bottom:24px}
    .topic-template-xb-cta .btn{flex:1;height:48px}
    .topic-template-xb-cta .btn.ghost{background:rgba(255,255,255,.1);color:var(--ink);border:0}
    .topic-template-xb-share{width:48px;height:48px;border-radius:22px;flex:none;background:rgba(255,255,255,.1);border:0;color:var(--ink);display:grid;place-items:center;cursor:pointer;transition:transform .2s var(--spring)}
    .topic-template-xb-share:active{transform:scale(.92)}
    .topic-template-xb-tabs .topic-template-tabs{justify-content:flex-start;gap:22px;border-bottom:0}
    .topic-template-xb-tabs .topic-template-tabs button{flex:0 0 auto;padding:10px 4px}
    .topic-template-xb-tabs{margin-bottom:12px}
    .topic-template-xb-block{padding:0 16px 24px}
    .topic-template-xb-block.lead{padding-top:8px}
    .topic-template-xb-st{display:flex;align-items:center;gap:8px;font:700 17px var(--sysd);margin-bottom:12px}
    .topic-template-xb-st img{width:21px;height:21px;object-fit:contain}
    .topic-template-xb-st small{margin-left:auto;font:500 13px var(--sys);color:var(--ink3)}
    .topic-template-xb-body{font-size:15px;line-height:1.65;color:var(--ink2);white-space:pre-wrap}
    .topic-template-xb-clamp{display:-webkit-box;-webkit-line-clamp:4;-webkit-box-orient:vertical;overflow:hidden}
    .topic-template-xb-more{position:relative}.topic-template-xb-more::after{content:"";position:absolute;left:50%;top:50%;width:max(100%,44px);height:max(100%,44px);transform:translate(-50%,-50%)}
    .topic-template-xb-more{margin-top:8px;color:var(--ink);font:600 13px var(--sys);background:none;border:0;padding:4px 0;cursor:pointer}
    .topic-template-xb-stats{display:flex;gap:8px;padding:0 16px 24px}
    .topic-template-xb-stats.wrap{flex-wrap:wrap}
    .topic-template-xb-stats.wrap>div{flex:0 0 calc((100% - 16px)/3)}
    .topic-template-xb-stat{flex:1;min-width:0;padding:11px 12px;border-radius:12px;background:var(--surface2)}
    .topic-template-xb-stat b{display:block;font:700 17px/1.2 var(--sysd);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-xb-stat span{font-size:12px;color:var(--ink3)}
    .topic-template-xb-rule{background:var(--surface2);border-radius:12px;padding:12px 14px;display:flex;flex-direction:column;gap:10px}
    .topic-template-xb-rule.clamp{max-height:132px;overflow:hidden;-webkit-mask-image:linear-gradient(#000 70%,transparent);mask-image:linear-gradient(#000 70%,transparent)}
    .topic-template-xb-step{display:flex;gap:10px;align-items:flex-start;font-size:15px;line-height:1.5;color:var(--ink2)}
    .topic-template-xb-step i{flex:none;width:22px;height:22px;border-radius:12px;background:var(--raised);display:grid;place-items:center;font:600 12px var(--sys);font-style:normal;color:var(--ink)}
    .topic-template-xb-kv{background:var(--surface2);border-radius:12px;padding:0 14px}
    .topic-template-xb-kv>div{display:flex;justify-content:space-between;gap:16px;padding:12px 0;font-size:15px}
    .topic-template-xb-kv>div+div{border-top:.5px solid var(--line)}
    .topic-template-xb-kv span{color:var(--ink3);flex:none}
    .topic-template-xb-kv b{font-weight:600;text-align:right;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
    .topic-template-xb-chiprow{display:flex;flex-wrap:wrap;gap:8px;padding:0 16px 24px}
    .topic-template-xb-chiprow.in{padding:0}
    .topic-template-xb-chip{display:inline-flex;align-items:center;gap:4px;height:30px;padding:0 12px;border-radius:16px;background:var(--surface2);border:.5px solid var(--line);font:500 13px var(--sys);color:var(--ink)}
    button.topic-template-xb-chip{cursor:pointer}
    button.topic-template-xb-chip.act{background:rgba(10,132,255,.16);color:#64A8FF;border-color:transparent}
    .topic-template-xb-types{display:flex;gap:14px;overflow-x:auto;scrollbar-width:none;margin:0 -16px;padding:0 16px}
    .topic-template-xb-types::-webkit-scrollbar{display:none}
    .topic-template-xb-type{width:${px(108)}px;flex:none;display:flex;flex-direction:column;align-items:center;gap:6px;font-size:12px;color:var(--ink);background:none;border:0;cursor:pointer;padding:0}
    .topic-template-xb-type span{width:${px(88)}px;height:${px(88)}px;border-radius:50%;background:var(--surface2);display:grid;place-items:center}
    .topic-template-xb-type img{width:30px;height:30px;object-fit:contain}
    .topic-template-xb-nodes{display:flex;gap:12px;overflow-x:auto;scrollbar-width:none;margin:0 -16px;padding:0 16px 4px}
    .topic-template-xb-nodes::-webkit-scrollbar{display:none}
    .topic-template-xb-node{width:${px(232)}px;flex:none;cursor:pointer;transition:transform .2s var(--spring)}
    .topic-template-xb-node:active,.topic-template-xb-edition:active{transform:scale(.97)}
    .topic-template-xb-node img{width:${px(232)}px;height:${px(232)}px;border-radius:12px;object-fit:cover;display:block;background:var(--surface2)}
    .topic-template-xb-node b{display:block;margin-top:8px;font:600 13px var(--sys)}
    .topic-template-xb-node small{display:block;font-size:12px;color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-xb-edition{border-radius:16px;overflow:hidden;background:var(--surface2);cursor:pointer;transition:transform .2s var(--spring)}
    .topic-template-xb-edition img{width:100%;height:${px(520)}px;object-fit:cover;display:block}
    .topic-template-xb-edition div{padding:12px 14px;font:600 15px var(--sys);display:flex;justify-content:space-between;align-items:center}
    .topic-template-xb-quote{display:flex;gap:12px;align-items:center;background:var(--surface2);border-radius:12px;padding:14px}
    .topic-template-xb-quote img{width:56px;height:56px;border-radius:12px;object-fit:cover;flex:none}
    .topic-template-xb-quote b{display:block;font:600 13px var(--sys);margin-bottom:4px}
    .topic-template-xb-quote p{margin:0;font-size:13px;line-height:1.55;color:var(--ink2)}
    .topic-template-xb-rating{display:flex;gap:14px;align-items:center;background:var(--surface2);border-radius:12px;padding:14px;cursor:pointer}
    .topic-template-xb-rating>b{font:700 28px/1 var(--sysd)}
    .topic-template-xb-stars{display:flex;gap:2px;color:#FFD60A;margin-bottom:4px}
    .topic-template-xb-stars .off{color:var(--strong)}
    .topic-template-xb-notice{background:var(--surface);border:.5px solid var(--line);border-radius:12px;padding:12px 14px}
    .topic-template-xb-notice b{display:block;font:600 15px var(--sys);margin-bottom:4px}
    .topic-template-xb-notice p{margin:0;font-size:13px;line-height:1.55;color:var(--ink3)}
    .topic-template-xb-report{display:block;margin:0 auto;color:var(--ink3);font-size:13px;background:none;border:0;padding:8px 16px;cursor:pointer;text-decoration:underline;text-underline-offset:3px}
    .topic-template-xb-caps{padding:4px 16px 20px;display:flex;flex-direction:column}
    .topic-template-xb-caprow{display:flex;gap:14px;align-items:flex-start;padding:12px 0;border-bottom:.5px solid var(--line)}
    .topic-template-xb-caprow>span{flex:none;width:44px;color:var(--ink3);font-size:13px;line-height:30px}
    .topic-template-xb-caprow>div{flex:1;min-width:0;display:flex;flex-wrap:wrap;gap:8px}
    .topic-template-xb-caprow>div.clamp{max-height:30px;overflow:hidden}
    .topic-template-xb-caprow>button{flex:none;background:none;border:0;color:var(--link);font-size:13px;line-height:30px;cursor:pointer;padding:0}
    .topic-template-xb-own{margin:-8px 16px 20px;padding:12px 14px;border-radius:12px;background:var(--surface2);display:flex;align-items:center;gap:10px;font-size:13px;color:var(--ink2)}
    .topic-template-xb-own .btn{margin-left:auto;flex:none}
    .topic-template-xb-pad{height:40px}
    .topic-template-xb-status{flex:none;font:600 12px var(--sys);padding:3px 9px;border-radius:100px}
    .topic-template-xb-status.green{background:rgba(48,209,88,.16);color:#5BE584}.topic-template-xb-status.red{background:rgba(255,69,58,.16);color:#FF6961}.topic-template-xb-status.orange{background:rgba(255,159,10,.16);color:#FFB340}
    .topic-template-xb-skel{padding:8px 16px}
    /* topic-detail chapter / stop cards */
    .topic-template-td-ch{display:flex;gap:12px;align-items:center;background:var(--surface2);border-radius:12px;padding:12px 14px;margin-top:10px}
    .topic-template-td-ch i{flex:none;width:28px;height:28px;border-radius:12px;background:var(--raised);display:grid;place-items:center;font:700 13px var(--sys);font-style:normal}
    .topic-template-td-ch b{display:block;font:700 15px/1.4 var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-td-ch span{display:block;font-size:12px;color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-td-ch>div{min-width:0}
    .topic-template-td-grp{padding:0 16px 20px}
    .topic-template-td-grp h5{display:flex;align-items:center;gap:8px;margin:0 0 10px;font:700 15px var(--sysd)}
    .topic-template-td-grp h5 i{width:22px;height:22px;border-radius:12px;background:var(--raised);display:grid;place-items:center;font:700 12px var(--sys);font-style:normal}
    .topic-template-td-stop{display:flex;gap:12px;background:var(--surface2);border-radius:16px;padding:14px}
    .topic-template-td-stop+.topic-template-td-stop{margin-top:8px}
    .topic-template-td-stop>i{flex:none;width:26px;height:26px;border-radius:8px;background:#F8F8F8;color:#0A0A0A;display:grid;place-items:center;font:700 13px var(--sys);font-style:normal}
    .topic-template-td-stop>div{flex:1;min-width:0;display:flex;flex-direction:column;align-items:flex-start;gap:7px}
    .topic-template-td-stop b{font:700 15px var(--sys)}
    .topic-template-td-pill{display:inline-flex;align-items:center;gap:6px;height:28px;padding:0 10px 0 4px;border-radius:12px;background:rgba(255,255,255,.1);border:0;color:var(--ink);font:500 13px var(--sys);cursor:pointer;transition:transform .2s var(--spring)}
    .topic-template-td-pill:active{transform:scale(.95)}
    .topic-template-td-pill img{width:20px;height:20px;border-radius:8px;object-fit:cover}
    .topic-template-td-stop p{margin:0;font-size:13px;line-height:1.5;color:var(--ink3)}
    .topic-template-td-dur{display:flex;align-items:center;gap:4px;font-size:12px;color:var(--ink3)}
    /* topic-preview */
    .topic-template-tp{position:relative;min-height:100%;display:flex;flex-direction:column;background:#000;overflow:clip;z-index:0}
    .topic-template-tp-glow{position:absolute;left:0;right:0;top:0;height:${px(840)}px;pointer-events:none;background:radial-gradient(120% 70% at 50% 18%,var(--glow),rgba(0,0,0,0) 70%)}
    .topic-template-tp>*:not(.topic-template-tp-glow):not(.topic-template-tp-cta){position:relative}
    .topic-template-tp-stk{height:${px(528)}px;touch-action:pan-y;user-select:none;-webkit-user-select:none}
    .topic-template-tp-kc{position:absolute;left:50%;top:${px(92)}px;width:${px(328)}px;height:${px(328)}px;margin-left:-${px(164)}px;border-radius:16px;transition:transform .5s cubic-bezier(.3,.8,.3,1),opacity .4s,filter .4s;cursor:pointer;perspective:900px}
    .topic-template-tp-stk.pre .topic-template-tp-kc{transform:translateY(20px) scale(.8)!important;opacity:0!important;transition:none!important}
    .topic-template-tp-kin{position:absolute;inset:0;transform-style:preserve-3d;transition:transform .6s cubic-bezier(.3,.8,.3,1)}
    .topic-template-tp-kc.fl .topic-template-tp-kin{transform:rotateY(180deg)}
    .topic-template-tp-fc,.topic-template-tp-bk{position:absolute;inset:0;border-radius:16px;overflow:hidden;-webkit-backface-visibility:hidden;backface-visibility:hidden;box-shadow:0 17px 43px rgba(0,0,0,.55)}
    .topic-template-tp-fc{background:#111}
    .topic-template-tp-fc img{width:100%;height:100%;object-fit:cover;display:block}
    .topic-template-tp-bk{transform:rotateY(180deg);background:#1C1C1E;border:.5px solid rgba(255,255,255,.14);padding:14px 14px 12px;display:flex;flex-direction:column}
    .topic-template-tp-bk b{font:700 12px/1.3 var(--sys)}
    .topic-template-tp-bk ol{margin:11px 0 0;padding:0;list-style:none;display:flex;flex-direction:column;gap:7px}
    .topic-template-tp-bk li{display:flex;gap:7px;font-size:12px;color:rgba(255,255,255,.88);white-space:nowrap;overflow:hidden}
    .topic-template-tp-bk li em{font-style:normal;font-weight:700;color:rgba(255,255,255,.45);width:8px;flex:none}
    .topic-template-tp-bk li span{overflow:hidden;text-overflow:ellipsis}
    .topic-template-tp-bk small{margin-top:auto;display:flex;align-items:center;gap:4px;font-size:12px;color:rgba(255,255,255,.45)}
    .topic-template-tp-info{transition:opacity .4s}
    .topic-template-tp-info.dim{opacity:.35}
    .topic-template-tp-title{display:block;margin-top:8px;padding:0 21px;font:800 28px/1.15 var(--sysd);letter-spacing:-.01em}
    .topic-template-tp-ck{margin:17px 0 0;padding:0 21px;list-style:none;display:flex;flex-direction:column;gap:11px}
    .topic-template-tp-ck li{display:flex;gap:10px;align-items:center;font-size:15px}
    .topic-template-tp-intro{margin-top:19px;padding:0 21px;display:flex;flex-direction:column;gap:11px}
    .topic-template-tp-intro p{margin:0;font-size:15px;line-height:1.7;color:rgba(255,255,255,.72);display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:4;overflow:hidden}
    .topic-template-tp-intro b{display:block;font:700 15px var(--sys)}
    .topic-template-tp-intro span{display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:2;overflow:hidden;font-size:13px;line-height:1.6;color:rgba(255,255,255,.6)}
    .topic-template-tp-cta{position:sticky;bottom:0;margin-top:auto;padding:40px 17px 34px;z-index:6}
    .topic-template-tp-cta::before{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0),#000 55%);z-index:-2}
    .topic-template-tp-cta i{position:absolute;left:10%;right:10%;top:8px;height:64px;border-radius:50%;background:var(--glow);filter:blur(28px);z-index:-1;opacity:.9}
    .topic-template-tp-cta>div{display:flex;gap:11px}
    .topic-template-tp-cta .btn{height:51px;font-weight:700}
    .topic-template-tp-cta .btn.secondary{width:auto;flex:none;white-space:nowrap;padding:0 24px;background:rgba(255,255,255,.12);border:0}
    .topic-template-tp-rise{animation:topic-template-rise .5s var(--spring) both}
    @keyframes topic-template-rise{from{opacity:0;transform:translateY(12px)}to{opacity:1;transform:none}}
    .topic-template-tp-hint{text-align:center;font-size:12px;color:var(--ink3);margin-top:-10px}
    /* shelf */
    .topic-template-sh{position:relative;min-height:100%;margin-top:-106px;padding-top:106px}
    .topic-template-sh-glow{position:absolute;left:0;right:0;top:0;height:420px;pointer-events:none;background:radial-gradient(120% 70% at 50% 0%,var(--glow,rgba(0,0,0,0)),rgba(0,0,0,0) 70%);transition:background .4s}
    .topic-template-sh>*:not(.topic-template-sh-glow){position:relative}
    .topic-template-sh-top{display:flex;align-items:center;gap:12px;padding:4px 16px 0}
    .topic-template-sh-top .seg{margin:0;flex:0 0 auto}
    .topic-template-sh-search{flex:1;min-width:0;height:${px(68)}px;border-radius:100px;background:rgba(118,118,128,.24);display:flex;align-items:center;gap:8px;padding:0 13px;color:var(--ph);font-size:13px;cursor:pointer;border:0}
    .topic-template-sh-rail{display:flex;gap:11px;overflow-x:auto;scroll-snap-type:x mandatory;scroll-padding:0 16px;scrollbar-width:none;padding:13px 16px 4px}
    .topic-template-sh-rail::-webkit-scrollbar{display:none}
    .topic-template-sh-rail>*{scroll-snap-align:start;flex:0 0 auto}
    .topic-template-sh-lc{width:${px(622)}px;height:${px(368)}px;border-radius:22px;overflow:hidden;position:relative;background:var(--elev);cursor:pointer;transition:transform .2s var(--spring)}
    .topic-template-sh-lc:active,.topic-template-sh-mc:active,.topic-template-sh-ap:active,.topic-template-sh-tci:active,.topic-template-sh-gg:active{transform:scale(.97)}
    .topic-template-sh-lc img{width:100%;height:100%;object-fit:cover;display:block}
    .topic-template-sh-lc>div{position:absolute;left:0;right:0;bottom:0;padding:47px 15px 13px;background:linear-gradient(180deg,rgba(0,0,0,0),rgba(0,0,0,.78));display:flex;flex-direction:column}
    .topic-template-sh-type{font:600 12px var(--sys);letter-spacing:.02em}
    .topic-template-sh-type.city{color:#CBB8FF}.topic-template-sh-type.free{color:#8BE6C4}
    .topic-template-sh-lc b{font:700 20px var(--sysd);margin-top:2px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-sh-lc small{font-size:13px;color:rgba(255,255,255,.75);margin-top:2px}
    .topic-template-sh-dots{display:flex;justify-content:center;gap:6px;padding-top:11px}
    .topic-template-sh-dots i{width:6px;height:6px;border-radius:3px;background:rgba(128,128,128,.4);transition:width .3s var(--spring),background .25s}
    .topic-template-sh-dots i.on{width:17px;background:rgba(248,248,248,.85)}
    .topic-template-sh .chips{padding:14px 16px 4px}
    .topic-template-sh .chips button{height:${px(60)}px;display:inline-flex;align-items:center;gap:8px;padding:0 14px;font-size:13px;border:0;background:rgba(118,118,128,.24)}
    .topic-template-sh .chips button img{width:28px;height:28px;margin:-6px 2px -6px -8px;object-fit:contain}
    .topic-template-sh .chips button.sel{background:#F8F8F8;color:#0A0A0A}
    .topic-template-sh .chips button.more{color:var(--ink2)}
    .topic-template-sh-h{display:flex;align-items:center;gap:2px;padding:24px 16px 0;font:700 20px var(--sysd);background:none;border:0;color:var(--ink);cursor:pointer}
    .topic-template-sh-col{width:${px(622)}px;display:flex;flex-direction:column}
    .topic-template-sh-col.g{width:${px(580)}px}
    .topic-template-sh-r5{display:flex;align-items:center;gap:13px;padding:7px 0;cursor:pointer;background:none;border:0;color:inherit;text-align:left;width:100%}
    .topic-template-sh-r5 img{width:${px(208)}px;height:${px(128)}px;border-radius:12px;object-fit:cover;flex:none;background:var(--elev)}
    .topic-template-sh-r5>div{flex:1;min-width:0;align-self:stretch;display:flex;flex-direction:column;justify-content:center;border-bottom:.5px solid var(--line)}
    .topic-template-sh-r5:last-child>div{border-bottom:0}
    .topic-template-sh-r5 b{font:600 15px var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-sh-r5 small{font-size:13px;color:var(--ink3);margin-top:2px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-sh-r5 em{font-style:normal;font-size:12px;color:var(--ink3);margin-top:4px;display:flex;gap:6px;align-items:center;white-space:nowrap}
    .topic-template-sh-tb{font-size:12px;padding:1px 6px;border-radius:5px}
    .topic-template-sh-tb.city{background:rgba(166,139,255,.18);color:#CBB8FF}.topic-template-sh-tb.free{background:rgba(63,191,142,.18);color:#8BE6C4}
    .topic-template-sh-mc{width:${px(424)}px;cursor:pointer;transition:transform .2s var(--spring)}
    .topic-template-sh-mc img{width:${px(424)}px;height:${px(238)}px;border-radius:16px;object-fit:cover;display:block;background:var(--elev)}
    .topic-template-sh-mc b{display:block;font:600 15px var(--sys);margin-top:8px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-sh-mc small{display:block;font-size:12px;color:var(--ink3);margin-top:2px}
    .topic-template-sh-ch9{display:flex;align-items:center;gap:13px;padding:17px 16px 6px}
    .topic-template-sh-ch9 img{width:${px(128)}px;height:${px(128)}px;padding:8px;border-radius:50%;object-fit:contain;background:radial-gradient(closest-side,rgba(255,255,255,.14),rgba(255,255,255,0))}
    .topic-template-sh-ch9 b{font:700 24px var(--sysd);letter-spacing:-.01em}
    .topic-template-sh-ch9 small{margin-left:auto;color:var(--ink3);font-size:13px}
    .topic-template-sh-tci{margin:17px 16px 0;cursor:pointer;transition:transform .2s var(--spring)}
    .topic-template-sh-tci img{width:100%;height:${px(386)}px;border-radius:16px;object-fit:cover;display:block;background:var(--elev)}
    .topic-template-sh-tci>div{padding:11px 2px 15px;border-bottom:.5px solid var(--line);display:flex;flex-direction:column}
    .topic-template-sh-tci b{font:700 20px var(--sysd);margin-top:3px}
    .topic-template-sh-tci span{font-size:13px;color:var(--ink2);margin-top:2px}
    .topic-template-sh-tci p{margin:6px 0 0;font-size:13px;line-height:1.55;color:var(--ink3);display:-webkit-box;-webkit-line-clamp:3;-webkit-box-orient:vertical;overflow:hidden}
    .topic-template-sh-ap{width:${px(636)}px;cursor:pointer;transition:transform .2s var(--spring)}
    .topic-template-sh-ap>small{display:block;font:600 13px var(--sys)}
    .topic-template-sh-ap>p{margin:2px 0 0;font-size:20px;line-height:1.25;height:2.5em;color:var(--ink3);overflow:hidden;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical}
    .topic-template-sh-ap>p b{color:var(--ink);font-weight:400}
    .topic-template-sh-apc{margin-top:11px;height:${px(408)}px;border-radius:16px;position:relative;overflow:hidden;background:var(--elev);box-shadow:0 8px 24px rgba(0,0,0,.35)}
    .topic-template-sh-apc>img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
    .topic-template-sh-apc>i{position:absolute;left:0;right:0;bottom:0;height:46%;background:linear-gradient(to bottom,rgba(0,0,0,0),var(--tm) 45%,var(--te));backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px);-webkit-mask-image:linear-gradient(to bottom,transparent,#000 40%);mask-image:linear-gradient(to bottom,transparent,#000 40%)}
    .topic-template-sh-apb{position:absolute;left:0;right:0;bottom:0;height:${px(124)}px;display:flex;align-items:center;gap:11px;padding:0 13px;color:#fff}
    .topic-template-sh-apb img{width:${px(80)}px;height:${px(80)}px;border-radius:8px;object-fit:cover;flex:none}
    .topic-template-sh-apb>div{flex:1;min-width:0;display:flex;flex-direction:column}
    .topic-template-sh-apb b{font:600 15px var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-sh-apb small{font-size:13px;color:rgba(255,255,255,.75);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-sh-apb span{flex:none;height:30px;padding:0 19px;border-radius:16px;display:flex;align-items:center;font:700 15px var(--sys);color:#007AFF;background:rgba(235,235,245,.92)}
    .topic-template-sh-r16{display:flex;align-items:center;gap:13px;padding:7px 0;cursor:pointer;background:none;border:0;color:inherit;text-align:left;width:100%}
    .topic-template-sh-r16 img{width:${px(120)}px;height:${px(120)}px;border-radius:50%;object-fit:cover;flex:none;box-shadow:0 0 0 4px rgba(255,255,255,.06)}
    .topic-template-sh-r16>div{flex:1;min-width:0;display:flex;flex-direction:column}
    .topic-template-sh-r16 b{font:500 15px var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-sh-r16 small{font-size:13px;color:var(--ink2);margin-top:2px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-sh-ggrid{display:grid;grid-template-columns:1fr 1fr;gap:19px 13px;padding:15px 16px 0}
    .topic-template-sh-gg{min-width:0;display:flex;flex-direction:column;cursor:pointer;transition:transform .2s var(--spring)}
    .topic-template-sh-gg img{width:100%;aspect-ratio:1;border-radius:16px;object-fit:cover;display:block;background:var(--elev)}
    .topic-template-sh-gg b{font:600 15px var(--sys);margin-top:8px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-sh-gg small{font-size:13px;color:var(--ink2);margin-top:2px;line-height:1.45}
    .topic-template-sh-at{padding:0 16px}
    .topic-template-sh-at h6{margin:14px 0 8px;font:600 13px var(--sys);color:var(--ink3)}
    .topic-template-sh-at>div{display:flex;flex-wrap:wrap;gap:8px 6px}
    .topic-template-sh-at button{height:34px;display:inline-flex;align-items:center;gap:6px;padding:0 13px 0 8px;border-radius:16px;border:0;background:rgba(255,255,255,.1);color:var(--ink);font:500 13px var(--sys);cursor:pointer}
    .topic-template-sh-at button img{width:22px;height:22px;object-fit:contain}
    .topic-template-sh-at button.sel{background:#F8F8F8;color:#0A0A0A;font-weight:600}
    /* sheets */
    .topic-template-pv{padding:0 20px 8px}
    .topic-template-pv h5{margin:0 0 14px;font:600 17px/1.4 var(--sysd)}
    .topic-template-pv .opt2{display:block;width:100%;text-align:left;padding:14px 16px;margin-bottom:10px;border-radius:12px;border:1px solid var(--line);background:rgba(255,255,255,.06);color:var(--ink);font:500 15px var(--sys);cursor:pointer;transition:background .2s,border-color .2s}
    .topic-template-pv .opt2.on{border-color:#F8F8F8;background:rgba(255,255,255,.14)}
    .topic-template-pv input{width:100%;background:var(--elev);border:0;border-radius:12px;color:var(--ink);font:15px var(--sys);padding:14px 16px;outline:none}
    .topic-template-pv .btn.dim{opacity:.4}
    .topic-template-pv .tips{padding:24px 8px;text-align:center;color:var(--ink2);font-size:15px;line-height:1.6}
    .topic-template-viewer img{display:block;width:calc(100% - 32px);margin:0 16px;border-radius:16px;max-height:60vh;object-fit:cover}
    .topic-template-viewer p{margin:12px 16px 0;text-align:center;color:var(--ink2);font-size:13px}
    .topic-template-rv{margin:0 16px 10px;padding:12px 14px;border-radius:12px;background:rgba(255,255,255,.06)}
    .topic-template-rv b{font-size:13px}.topic-template-rv p{margin:4px 0 0;font-size:13px;color:var(--ink2);line-height:1.5}
    @media (prefers-reduced-motion: reduce){.topic-template-tp-rise{animation:none}.topic-template-tp-kc,.topic-template-tp-kin{transition:none}}
  `);

  /* ------------------------------------------------------------------ shared bits */
  const attr = (o) => P.ui.attrs(o);
  // Delegated actions inside overlays (the sheet is outside the page screen, so bind() cannot reach it).
  document.addEventListener('click', (e) => {
    const t = e.target.closest('[data-ttact]');
    if (!t || !t.closest('.sheet')) return;
    const act = t.dataset.ttact;
    const sheet = t.closest('.sheet');
    if (act === 'pv-opt') {
      LIVE.tpl.opt = t.dataset.k;
      sheet.querySelectorAll('[data-ttact="pv-opt"]').forEach((b) => b.classList.toggle('on', b === t));
      const done = sheet.querySelector('[data-ttact="pv-done"]'); if (done) done.classList.remove('dim');
    } else if (act === 'pv-done') {
      const ok = LIVE.tpl.opt || (LIVE.tpl.answer || '').trim();
      if (!ok) { P.toast('请先作答再完成预览'); return; }
      P.closeOverlays(); P.toast('预览完成'); LIVE.tpl.opt = ''; LIVE.tpl.answer = '';
    } else if (act === 'rp-reason') {
      LIVE.tpl.reason = t.dataset.k;
      sheet.querySelectorAll('[data-ttact="rp-reason"]').forEach((b) => b.classList.toggle('on', b === t));
      const sub = sheet.querySelector('[data-ttact="rp-submit"]'); if (sub) sub.classList.remove('dim');
    } else if (act === 'rp-submit') {
      if (!LIVE.tpl.reason) { P.toast('请选择举报原因'); return; }
      t.classList.add('busy'); t.textContent = '';
      setTimeout(() => { P.closeOverlays(); P.toast('已提交举报'); LIVE.tpl.reason = ''; }, 900);
    } else if (act === 'sh-tag') {
      LIVE.shelf[t.dataset.kind] = t.dataset.k;
      P.closeOverlays();
      const scr = [...document.querySelectorAll('#stack .screen')].pop();
      if (scr && scr.dataset.page === 'template-shelf') scr.dispatchEvent(new CustomEvent('tt-shelf-refresh'));
    }
  });
  document.addEventListener('input', (e) => { if (e.target.matches && e.target.matches('[data-ttact="pv-input"]')) { LIVE.tpl.answer = e.target.value; const d = e.target.closest('.sheet').querySelector('[data-ttact="pv-done"]'); if (d) d.classList.toggle('dim', !e.target.value.trim()); } });

  const REPORT_REASONS = ['色情低俗', '违法违规', '侵犯版权或抄袭', '虚假宣传', '引人不适', '其他'];
  const sheetReport = () => { LIVE.tpl.reason = ''; return `<h4>选择举报原因</h4><div class="topic-template-pv">${REPORT_REASONS.map((r) => `<button class="opt2" data-ttact="rp-reason" data-k="${r}">${r}</button>`).join('')}<button class="btn primary dim" data-ttact="rp-submit" style="margin-top:6px">提交举报</button></div>`; };
  const sheetViewer = () => { const v = LIVE.tpl.viewer || {}; return `<div class="topic-template-viewer"><img src="${v.img || ''}" alt="${esc(v.cap || '')}" data-close><p>${esc(v.cap || '')}</p><div class="pad" style="margin-top:14px"><button class="btn secondary" data-toast="已保存到相册">保存图片</button></div></div>`; };

  /* ================================================================== 按小程序还原 (12-17)
     templatedetail.{wxml,wxss,js}, topic-preview/index.*, topic-detail/index.*; px = rpx / 2.
     Own <style> (not tt.css) so zz-opt's 12px font floor does not touch the mini-program's 10–11px captions. */
  const xcss = (k, t) => { if (document.getElementById('xcx-css-' + k)) return; const st = document.createElement('style'); st.id = 'xcx-css-' + k; st.textContent = t; document.head.appendChild(st); };
  const X = (n) => 'assets/xcx/' + n;
  Object.assign(P.icons, {
    'xcx-back': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M15 19 8 12l7-7"/>',
    'xcx-share': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M15 6 12 3 9 6m3-3v10M7 10c-.93 0-1.4 0-1.77.15a2 2 0 0 0-1.08 1.08C4 11.6 4 12.07 4 13v4.8c0 1.12 0 1.68.22 2.11.19.38.5.68.87.87.43.22.99.22 2.11.22h9.6c1.12 0 1.68 0 2.11-.22.38-.19.68-.5.87-.87.22-.43.22-.99.22-2.11V13c0-.93 0-1.4-.15-1.77a2 2 0 0 0-1.08-1.08C18.4 10 17.93 10 17 10"/>',
    'xcx-arrowr': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M5 12h14m-6 6 6-6-6-6"/>',
    'xcx-info': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M12 11v5m0 5a9 9 0 1 1 0-18 9 9 0 0 1 0 18zm.05-13v.1h-.1V8z"/>',
    'xcx-clock': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M12 7v5h5m-5 9a9 9 0 1 1 0-18 9 9 0 0 1 0 18z"/>',
    'xcx-star': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M2.33 10.34c-.31-.29-.14-.81.28-.86l6-.71a.5.5 0 0 0 .4-.29l2.53-5.49c.18-.39.73-.39.91 0l2.53 5.49a.5.5 0 0 0 .4.29l6 .71c.42.05.59.57.28.86l-4.44 4.1a.5.5 0 0 0-.15.47l1.18 5.93c.08.42-.36.74-.73.53l-5.28-2.95a.5.5 0 0 0-.49 0l-5.28 2.95c-.37.21-.82-.11-.73-.53l1.18-5.93a.5.5 0 0 0-.15-.47z"/>',
    'xcx-starf': '<path fill="currentColor" d="M2.33 10.34c-.31-.29-.14-.81.28-.86l6-.71a.5.5 0 0 0 .4-.29l2.53-5.49c.18-.39.73-.39.91 0l2.53 5.49a.5.5 0 0 0 .4.29l6 .71c.42.05.59.57.28.86l-4.44 4.1a.5.5 0 0 0-.15.47l1.18 5.93c.08.42-.36.74-.73.53l-5.28-2.95a.5.5 0 0 0-.49 0l-5.28 2.95c-.37.21-.82-.11-.73-.53l1.18-5.93a.5.5 0 0 0-.15-.47z"/>',
    'xcx-play': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M9 5.5 19 12 9 18.5z"/>',
  });
  Object.assign(P.stateNames, { 'mine-readonly': P.stateNames['mine-readonly'] || '他人个人模板' });
  xcss('xcx-tpl', `
    .screen[data-page="template-detail"],.screen[data-page="topic-template-detail"],.screen[data-page="topic-preview"]{background:#000}
    .screen[data-page="template-detail"]>.amb,.screen[data-page="topic-template-detail"]>.amb,.screen[data-page="topic-preview"]>.amb{display:none}
    .xt-bg{position:absolute;left:0;right:0;top:0;height:812px;z-index:0;overflow:hidden;pointer-events:none}
    .xt-bg img{position:absolute;left:-12%;top:-15%;width:124%;height:130%;object-fit:cover;filter:blur(36px) saturate(1.35)}
    .xt-bg::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(136,136,136,.2) 0%,rgba(136,136,136,.2) 26%,rgba(2,1,4,.58) 34%,#000 44%,#000 100%)}
    .xt{position:relative;z-index:1;color:#F8F8F8}
    .xt-nav{position:sticky;top:0;z-index:30;height:100px;display:flex;align-items:flex-end;padding:0 16px 8px;pointer-events:none}
    .xt-nav button{pointer-events:auto;width:34px;height:34px;border-radius:50%;border:0;display:flex;align-items:center;justify-content:center;color:#F8F8F8;cursor:pointer;background:none}
    .xt-nav.pill button{background:rgba(0,0,0,.35);-webkit-backdrop-filter:blur(12px);backdrop-filter:blur(12px)}
    .xt-head{display:flex;align-items:center;gap:16px;padding:16px 16px 24px;margin-top:-8px}
    .xt-head.top{align-items:flex-start}
    .xt-cover{width:115px;height:115px;border-radius:16px;overflow:hidden;flex:none;background:#1C1C1E}
    .xt-cover img{width:100%;height:100%;display:block;object-fit:cover}
    .xt-cover .ph{width:100%;height:100%;display:flex;align-items:center;justify-content:center;background:radial-gradient(circle at 50% 38%,#141416,#141416 72%)}
    .xt-cover .ph img{width:64px;height:64px;object-fit:contain}
    .xt-meta{flex:1;min-width:0}
    .xt-title{font-size:20px;font-weight:700;line-height:1.25;display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:2;overflow:hidden}
    .xt-sub{margin-top:4px;font-size:14px;color:rgba(255,255,255,.78);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .xt-badge{display:inline-block;margin-top:8px;font-size:10px;font-weight:700;color:#0A0A0A;background:#F8F8F8;padding:2px 5px;border-radius:3px}
    .xt-cta{display:flex;align-items:center;gap:12px;padding:0 16px;margin-bottom:32px}
    .xt-btn{flex:1;min-width:0;min-height:44px;border:0;border-radius:12px;background:#F8F8F8;color:#0A0A0A;font:600 14px/1.6 var(--sys);cursor:pointer;transition:transform .15s,opacity .15s}
    .xt-btn.ghost{background:rgba(255,255,255,.1);color:#F8F8F8;border-radius:999px}
    .xt-btn:active,.xt-share:active{opacity:.92;transform:scale(.97)}
    .xt-share{width:44px;height:44px;flex:none;border:0;border-radius:50%;background:rgba(255,255,255,.1);color:#F8F8F8;display:flex;align-items:center;justify-content:center;cursor:pointer}
    .xt-tabs{display:flex;height:44px;margin:0 16px 28px;border-bottom:1px solid rgba(255,255,255,.08)}
    .xt-tabs button{position:relative;padding:0 12px;border:0;background:none;color:#A8A8A8;font:600 14px var(--sys);cursor:pointer}
    .xt-tabs button.sel{color:#F8F8F8;font-weight:700}
    .xt-tabs button.sel::after{content:"";position:absolute;left:12px;right:12px;bottom:-1px;height:2px;border-radius:1px;background:#F8F8F8}
    .xt-block{padding:0 16px 44px}
    .xt-block.lead{padding-bottom:24px}
    .xt-st{display:flex;align-items:center;gap:6px;margin-bottom:12px;font-size:16px;font-weight:700}
    .xt-st img{width:20px;height:20px;flex:none}
    .xt-st svg{color:#C7C7C7}
    .xt-st small{margin-left:auto;font-size:11px;font-weight:500;color:#C7C7C7}
    .xt-body{font-size:14px;line-height:22px;color:#F8F8F8;white-space:pre-line}
    .xt-body.soft{color:#C7C7C7}
    .xt-body.clamp{display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:5;overflow:hidden}
    .xt-body.clamp4{display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:4;overflow:hidden}
    .xt-more{display:block;margin-top:10px;padding:0;border:0;background:none;font:600 14px var(--sys);color:#F8F8F8;cursor:pointer}
    .xt-stats{display:flex;gap:8px;padding:0 16px 32px}
    .xt-stats.wrap{flex-wrap:wrap;padding-bottom:24px}
    .xt-stats.wrap .xt-stat{flex:0 0 calc((100% - 16px) / 3);box-sizing:border-box}
    .xt-stat{flex:1;min-width:0;padding:10px;border-radius:12px;background:#141416}
    .xt-stat b{display:block;font-size:16px;line-height:1.2;font-weight:700;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;font-variant-numeric:tabular-nums}
    .xt-stat span{display:block;margin-top:4px;font-size:11px;line-height:1.35;color:#C7C7C7}
    .xt-card{padding:12px;border-radius:12px;background:#141416}
    .xt-rule{max-height:none}.xt-rule.clamp{max-height:110px;overflow:hidden}
    .xt-steps{display:flex;flex-direction:column;gap:8px}
    .xt-step{display:flex;gap:12px}
    .xt-mark{flex:none;width:22px;height:22px;border-radius:999px;background:#1C1C1E;font-size:11px;font-weight:700;line-height:22px;text-align:center}
    .xt-kv{padding:4px 12px;border-radius:12px;background:#141416}
    .xt-kv>div{display:flex;align-items:center;justify-content:space-between;gap:12px;padding:10px 0;border-bottom:.5px solid rgba(255,255,255,.08)}
    .xt-kv>div:last-child{border-bottom:0}
    .xt-kv span{flex:none;font-size:12px;color:#C7C7C7}
    .xt-kv b{flex:1;min-width:0;text-align:right;font-size:12px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .xt-kv.cond>div{align-items:flex-start}.xt-kv.cond b{font-weight:500;line-height:1.5;white-space:normal}
    .xt-chips{display:flex;flex-wrap:wrap;gap:8px;padding:0 20px 44px}
    .xt-chips.in{padding:0}
    .xt-chip{box-sizing:border-box;display:inline-flex;align-items:center;min-height:28px;padding:4px 10px;border:0;border-radius:999px;background:#141416;font:11px var(--sys);color:#F8F8F8}
    .xt-chip.act{gap:4px;font-weight:600;cursor:pointer}
    .xt-types{display:flex;gap:10px;overflow-x:auto;scrollbar-width:none}
    .xt-type{width:54px;flex:none;display:flex;flex-direction:column;align-items:center;gap:4px;font-size:11px}
    .xt-type i{width:44px;height:44px;border-radius:50%;background:#141416;display:flex;align-items:center;justify-content:center}
    .xt-type img{width:30px;height:30px}
    .xt-edition{border-radius:12px;overflow:hidden;background:#1C1C1E}
    .xt-edition img{width:100%;height:260px;display:block;object-fit:cover;background:#141416}
    .xt-edition div{padding:14px 14px 16px;font-size:14px;font-weight:600;line-height:20px}
    .xt-nodes{display:flex;gap:10px;overflow-x:auto;scrollbar-width:none}
    .xt-node{width:116px;flex:none;cursor:pointer;transition:transform .15s}
    .xt-node:active{transform:scale(.97)}
    .xt-node img{width:116px;height:116px;display:block;border-radius:12px;background:#141416;object-fit:cover}
    .xt-node b{display:block;padding-top:8px;font-size:12px;font-weight:700;line-height:1.4}
    .xt-node small{display:block;margin-top:4px;font-size:11px;line-height:1.4;color:#C7C7C7;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .xt-quote{display:flex;gap:12px}
    .xt-quote img{flex:none;width:64px;height:64px;border-radius:8px;background:#1C1C1E;object-fit:cover}
    .xt-quote img.medal{width:56px;height:56px;object-fit:contain;background:none}
    .xt-quote b{display:block;font-size:12px;font-weight:700}
    .xt-quote p{margin:4px 0 0;font-size:11px;line-height:1.6;color:#C7C7C7}
    .xt-rating{display:flex;align-items:center;gap:12px}
    .xt-rating>b{font-size:28px;line-height:1;font-weight:700;font-variant-numeric:tabular-nums}
    .xt-rating .stars{display:flex;gap:4px;color:#FF9F0A;margin-bottom:4px}
    .xt-rating span{font-size:11px;color:#C7C7C7}
    .xt-caps{padding:4px 12px;margin:0 16px;border-radius:16px;background:#0A0A0B}
    .xt-caprow{display:flex;align-items:flex-start;gap:12px;padding:12px 0;border-bottom:.5px solid rgba(255,255,255,.08)}
    .xt-caprow:last-child{border-bottom:0}
    .xt-caprow>span{flex:none;font-size:14px;font-weight:700;color:#C7C7C7;line-height:28px}
    .xt-caprow>div{flex:1;display:flex;flex-wrap:wrap;gap:8px}
    .xt-notice{padding:10px 12px;border-radius:12px;background:#0A0A0B}
    .xt-notice b{display:block;font-size:12px;font-weight:400;line-height:1.5}
    .xt-notice p{margin:4px 0 0;font-size:11px;line-height:1.6;color:#C7C7C7}
    .xt-report{display:block;margin:12px 16px 0 auto;padding:0;border:0;background:none;font:11px/1.4 var(--sys);color:#C7C7C7;cursor:pointer}
    .xt-pad{height:calc(40px + env(safe-area-inset-bottom))}
    .xt-ch{display:flex;align-items:center;gap:12px;margin-top:8px;padding:10px 12px;border-radius:12px;background:#141416}
    .xt-more+.xt-ch{margin-top:12px}
    .xt-ch>div{flex:1;min-width:0}
    .xt-ch b{display:block;font-size:12px;font-weight:700;line-height:1.4;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .xt-ch span{display:block;margin-top:2px;font-size:11px;line-height:1.4;color:#C7C7C7;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .xt-grp{padding:0 16px 16px}
    .xt-grp h5{display:flex;align-items:center;gap:8px;margin:0;padding:4px 0 8px;font-size:16px;font-weight:700}
    .xt-grp h5 i{flex:none;min-width:22px;height:22px;line-height:22px;padding:0 6px;box-sizing:border-box;border-radius:999px;text-align:center;background:#1C1C1E;font-size:11px;font-style:normal;font-weight:400}
    .xt-stop{display:flex;align-items:flex-start;gap:12px;padding:12px;border-radius:12px;background:#141416}
    .xt-stop+.xt-stop{margin-top:8px}
    .xt-stop>i{flex:none;width:24px;height:24px;line-height:24px;border-radius:999px;text-align:center;background:#1C1C1E;font-size:11px;font-weight:700;font-style:normal}
    .xt-stop>div{flex:1;min-width:0;display:flex;flex-direction:column;align-items:flex-start;gap:6px}
    .xt-stop b{align-self:stretch;font-size:14px;font-weight:700;line-height:1.4;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .xt-pill{max-width:100%;box-sizing:border-box;display:inline-flex;align-items:center;gap:4px;min-height:24px;padding:2px 8px 2px 4px;border-radius:999px;background:#1C1C1E;font-size:11px}
    .xt-pill img{flex:none;width:18px;height:18px;border-radius:4px;object-fit:cover}
    .xt-stop p{align-self:stretch;margin:0;font-size:12px;line-height:1.6;color:#C7C7C7;display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:2;overflow:hidden}
    .xt-dur{display:flex;align-items:center;gap:4px;font-size:11px;color:#C7C7C7}
    .xt-state{padding-top:24px}
    .xt-sk{padding:0 16px}
    .xt-sk i{display:block;border-radius:8px;background:linear-gradient(90deg,#191919 25%,#242424 37%,#191919 63%);background-size:400% 100%;animation:xt-sk 1.4s ease infinite}
    @keyframes xt-sk{0%{background-position:100% 0}100%{background-position:-100% 0}}
    @media (prefers-reduced-motion: reduce){.xt-sk i{animation:none;background:#191919}}
    .xt-sk .hero{height:250px;border-radius:0;margin-bottom:16px}.xt-sk .ln{height:14px;margin-top:8px}.xt-sk .gap{height:16px}
    .xt-empty{min-height:560px;display:flex;flex-direction:column;align-items:center;justify-content:center;padding:24px 16px;text-align:center}
    .xt-empty .gl{width:120px;height:90px;display:flex;align-items:center;justify-content:center;color:#A8A8A8;margin-bottom:12px}
    .xt-empty b{font-size:18px;font-weight:600}
    .xt-empty p{margin:8px 0 0;font-size:14px;line-height:1.6;color:#A8A8A8}
    .xt-empty button{margin-top:12px;padding:0 24px;height:44px;border:0;border-radius:999px;background:#F8F8F8;color:#0A0A0A;font:12px var(--sys);cursor:pointer}
    .xt-empty.sm{min-height:0;padding:24px 16px}.xt-empty.sm .gl{width:80px;height:60px}.xt-empty.sm b{font-size:14px}.xt-empty.sm button{padding:0 16px}
    .topic-template-tp-intro p{white-space:normal}
  `);
  const xtNav = (pill) => `<div class="xt-nav${pill ? ' pill' : ''}"><button data-back aria-label="返回">${I('xcx-back', 22)}</button></div>`;
  const xtSk = () => `<div class="xt-state">${xtNav(false)}<div class="xt-sk" aria-label="加载中"><i class="hero"></i><i class="ln" style="width:70%"></i><i class="ln" style="width:40%"></i><div class="gap"></div><i class="ln"></i><i class="ln"></i><i class="ln" style="width:85%"></i></div></div>`;
  const xtEmpty = (o) => `<div class="xt-empty${o.sm ? ' sm' : ''}" role="status">${o.glyph ? `<div class="gl">${I(o.glyph, o.sm ? 24 : 32)}</div>` : ''}<b>${esc(o.title)}</b>${o.sub ? `<p>${esc(o.sub)}</p>` : ''}${o.cta ? `<button${attr(o.on)}>${esc(o.cta)}</button>` : ''}</div>`;
  const xtRetry = { busy: '', 'busy-then': { state: 'normal' } };
  const xtSec = (img, t, note) => `<div class="xt-st">${img.indexOf('<svg') === 0 ? img : `<img src="${img}" alt="" aria-hidden="true">`}<span>${t}</span>${note ? `<small>${note}</small>` : ''}</div>`;
  const xtTabs = (sel, pane) => `<div class="xt-tabs" role="tablist" data-tt-tabs="${pane}">${['详情', '能力'].map((t, i) => `<button role="tab" class="${i === sel ? 'sel' : ''}" data-p="${i}">${t}</button>`).join('')}</div>`;
  const xtStat = (v, l) => `<div class="xt-stat"><b>${esc(v)}</b><span>${l}</span></div>`;

  /* ================================================================== 玩法模板详情 */
  P.page({
    id: 'template-detail', title: '玩法', area: '模板', route: '/pages/templatedetail/templatedetail',
    states: ['normal', 'loading', 'error', 'missing-param', 'mine', 'mine-readonly', 'rejected'],
    refs: { normal: 'B57-templatedetail-normal', loading: 'B58-templatedetail-loading' },
    nav: false,
    sheets: {
      preview: (ctx) => {
        const g = findTpl(ctx.params.id); const d = detailOf(g);
        LIVE.tpl.opt = ''; LIVE.tpl.answer = '';
        let body;
        if (d.method === 3) body = `<h5>${esc(d.question)}</h5>${d.options.map((o, i) => `<button class="opt2" data-ttact="pv-opt" data-k="${'ABCD'[i]}">${'ABCD'[i]}.${esc(o)}</button>`).join('')}<button class="btn primary dim" data-ttact="pv-done" style="margin-top:14px">完成预览</button>`;
        else if (d.method === 1) body = `<h5>${esc(d.question)}</h5><input data-ttact="pv-input" placeholder="输入预览答案" aria-label="预览答案"><button class="btn primary dim" data-ttact="pv-done" style="margin-top:22px">完成预览</button>`;
        else body = `<div class="tips">该玩法验证方式为「${esc(d.methodStr)}」，请报名参与活动后体验。</div>`;
        return `<div class="between" style="padding:0 16px 10px"><span style="width:34px"></span><h4 style="margin:0">节点交互预览</h4><button class="glass-btn" style="min-width:34px;height:34px;padding:0" data-close aria-label="关闭">${I('xmark', 16)}</button></div><div class="topic-template-pv">${body}</div>`;
      },
      report: sheetReport,
    },
    render: ({ state, params }) => {
      if (state === 'loading') return xtSk();
      if (state === 'error') return `<div class="xt-state">${xtNav(false)}${xtEmpty({ title: '玩法没能打开', sub: '网络异常，玩法详情加载失败。', cta: '重试', on: xtRetry })}</div>`;
      if (state === 'missing-param') return `<div class="xt-state">${xtNav(false)}${xtEmpty({ glyph: 'xcx-info', title: '链接已失效', cta: '返回', on: { back: '' } })}</div>`;
      const g = findTpl(params.id);
      const d = detailOf(g);
      const mine = params.scope === 'my' || ['mine', 'mine-readonly', 'rejected'].includes(state);
      const canEdit = mine && state !== 'mine-readonly';
      const publisher = mine ? (canEdit ? (P.data.me.name || '我的作品') : '创作者') : '城瘾';
      const official = !mine;
      const tabSel = params.tab === 'capabilities' ? 1 : 0;
      const primary = !mine ? `<button class="xt-btn ghost"${attr({ push: 'template-editor', params: { from: g.id } })}>应用</button>`
        : canEdit ? `<button class="xt-btn"${attr({ push: 'template-editor', params: { id: g.id, scope: 'my' } })}>继续编辑</button>`
          : `<button class="xt-btn" data-tab="publish">去模板广场选用</button>`;
      const stars = [1, 2, 3, 4, 5].map((i) => I(+d.rating >= i ? 'xcx-starf' : 'xcx-star', 12)).join('');
      const details = `
        <div class="xt-block lead">${xtSec(A('3d/book.png'), '简介')}<div class="xt-body soft${LIVE.tpl.desc ? '' : ' clamp'}" data-tt-desc>${esc(d.desc)}</div>${d.desc.length > 110 ? `<button class="xt-more" data-ttact="desc">${LIVE.tpl.desc ? '收起' : '更多'}</button>` : ''}</div>
        ${state === 'rejected' ? '<div class="xt-block"><span class="xt-body">审核反馈：封面图包含第三方商标，请替换后重新提交</span></div>' : ''}
        <div class="xt-stats">${xtStat(String(g.uses), '采用次数')}${xtStat(d.rating, '评分')}${xtStat(g.mins + ' 分钟', '预计时长')}</div>
        <div class="xt-block">${xtSec(X('interaction.png'), '规则')}<div class="xt-card"><div class="xt-rule${LIVE.tpl.rule ? '' : ' clamp'}" data-tt-rule><div class="xt-steps">${d.rules.map((r, i) => `<div class="xt-step"><i class="xt-mark">${i + 1}</i><span class="xt-body soft">${esc(r)}</span></div>`).join('')}</div></div></div><button class="xt-more" data-ttact="rule">${LIVE.tpl.rule ? '收起' : '更多'}</button></div>
        <div class="xt-block">${xtSec(A('3d/magnifier.png'), '怎么验证')}<div class="xt-kv"><div><span>核验方式</span><b>${d.methodStr}</b></div>${d.question ? `<div><span>节点题面</span><b>${esc(d.question)}</b></div>` : ''}</div></div>
        <div class="xt-chips"><span class="xt-chip">难度 ${esc(g.diff)}</span><span class="xt-chip">${esc(g.people)}</span></div>
        <div class="xt-block">${xtSec(X('city.png'), '分类与适用场景')}<div class="xt-types">${d.scenes.map((s, i) => `<div class="xt-type"><i><img src="${d.sceneIcons[i]}" alt="" aria-hidden="true"></i><span>${esc(s)}</span></div>`).join('')}</div></div>
        <div class="xt-block">${xtSec(A('3d/flashlight.png'), '所需物料')}<div class="xt-chips in">${d.materials.map((m) => `<span class="xt-chip">${esc(m)}</span>`).join('')}</div></div>
        <div class="xt-block">${xtSec(X('explore.png'), '包含内容')}<div class="xt-edition"><img src="${g.cover}" alt="" loading="lazy"><div>${esc(g.title)}</div></div></div>
        <div class="xt-block">${xtSec(A('3d/bulb.png'), '创作者说')}<div class="xt-card xt-quote"><img src="${g.cover}" alt=""><div><b>${esc(publisher)}</b><p>${esc(d.story)}</p></div></div></div>
        <div class="xt-block">${xtSec(A('3d/star.png'), '评价')}<div class="xt-card xt-rating"><b>${d.rating}</b><div><div class="stars">${stars}</div><span>${d.comments} 条来自真实玩家</span></div></div></div>`;
      const caps = `<div class="xt-caps"><div class="xt-caprow"><span>方式</span><div><span class="xt-chip">${esc(d.methodStr)}</span><button class="xt-chip act"${attr({ sheet: 'preview' })}>节点预览${I('xcx-arrowr', 12)}</button></div></div><div class="xt-caprow"><span>来源</span><div><span class="xt-chip">${esc(publisher)}</span></div></div></div><div style="height:44px"></div>`;
      const notice = `<div class="xt-block" style="padding-bottom:0"><div class="xt-notice"><b>这是玩法模板，不能直接开团</b><p>${mine ? (canEdit ? '这是你的玩法模板，可以继续编辑；玩家要在活动发布后才能玩到。' : '此个人模板仅供查看，请到模板广场的“游戏”中选用玩法；保存为自己的副本后可查看完整配置。') : '「应用」会把这个玩法复制成你自己的玩法模板；玩家要在活动发布后才能玩到。'}</p></div></div>`;
      const report = canEdit ? '' : `<button class="xt-report" data-sheet="report">举报</button>`;
      return `<div class="xt-bg"><img src="${g.cover}" alt=""></div>${xtNav(true)}
        <div class="xt">
          <div class="xt-head"><div class="xt-cover"><img src="${g.cover}" alt="${esc(g.title)} 的封面"></div>
            <div class="xt-meta"><div class="xt-title">${esc(g.title)}</div><div class="xt-sub">${esc(publisher)}</div>${official ? '<span class="xt-badge">官方</span>' : ''}</div></div>
          <div class="xt-cta">${primary}<button class="xt-share" data-sheet="share" aria-label="分享玩法">${I('xcx-share', 20)}</button></div>
          ${xtTabs(tabSel, 'tplx')}
          ${P.ui.pane('tplx', 0, details, tabSel)}${P.ui.pane('tplx', 1, caps, tabSel)}
          ${notice}${report}<div class="xt-pad"></div>
        </div>`;
    },
    bind: (root, ctx) => {
      if (['loading', 'error', 'missing-param'].includes(ctx.state)) return;
      root.addEventListener('click', (e) => {
        const t = e.target.closest('[data-ttact]'); if (!t) return;
        const a = t.dataset.ttact;
        if (a === 'desc') { LIVE.tpl.desc = !LIVE.tpl.desc; root.querySelector('[data-tt-desc]').classList.toggle('clamp', !LIVE.tpl.desc); t.textContent = LIVE.tpl.desc ? '收起' : '更多'; }
        else if (a === 'rule') { LIVE.tpl.rule = !LIVE.tpl.rule; root.querySelector('[data-tt-rule]').classList.toggle('clamp', !LIVE.tpl.rule); t.textContent = LIVE.tpl.rule ? '收起' : '更多'; }
      });
    },
  });

  /* ================================================================== 主题模板预览 (fan card stack) */
  xcss('xcx-tp', `
    .screen[data-page="topic-preview"] .topic-template-tp-stk{height:264px}
    .screen[data-page="topic-preview"] .topic-template-tp-kc{top:46px;width:164px;height:164px;margin-left:-82px;border-radius:16px}
    .screen[data-page="topic-preview"] .topic-template-tp-fc,.screen[data-page="topic-preview"] .topic-template-tp-bk{border-radius:16px;box-shadow:0 16px 40px rgba(0,0,0,.55)}
    .screen[data-page="topic-preview"] .topic-template-tp-bk{padding:13px 13px 11px}
    .screen[data-page="topic-preview"] .topic-template-tp-bk b{font:700 11.5px/1.3 var(--sys)}
    .screen[data-page="topic-preview"] .topic-template-tp-bk ol{margin-top:10px;gap:7px}
    .screen[data-page="topic-preview"] .topic-template-tp-bk li{font-size:10px;line-height:1.35;gap:7px}
    .screen[data-page="topic-preview"] .topic-template-tp-bk small{font-size:9.5px}
    .screen[data-page="topic-preview"] .topic-template-tp-bk small img{width:10px;height:10px}
    .screen[data-page="topic-preview"] .topic-template-tp-title{margin-top:8px;padding:0 20px;font:800 26px/1.15 var(--sys)}
    .screen[data-page="topic-preview"] .topic-template-tp-ck{margin-top:16px;padding:0 20px;gap:10px}
    .screen[data-page="topic-preview"] .topic-template-tp-ck li{gap:9px;font-size:15px}
    .screen[data-page="topic-preview"] .topic-template-tp-ck img{width:16px;height:16px;flex:none}
    .screen[data-page="topic-preview"] .topic-template-tp-intro{margin-top:18px;padding:0 20px;gap:10px}
    .screen[data-page="topic-preview"] .topic-template-tp-intro p{font-size:13.5px;line-height:1.7;color:rgba(255,255,255,.72)}
    .screen[data-page="topic-preview"] .topic-template-tp-intro>div{display:flex;flex-direction:column;gap:3px}
    .screen[data-page="topic-preview"] .topic-template-tp-intro b{font:700 14px var(--sys)}
    .screen[data-page="topic-preview"] .topic-template-tp-intro span{font-size:12.5px;line-height:1.6;color:rgba(255,255,255,.6)}
    .screen[data-page="topic-preview"] .topic-template-tp{padding-bottom:150px;min-height:100%;box-sizing:border-box}
    .screen[data-page="topic-preview"] .topic-template-tp-cta{position:sticky;bottom:0;margin:0;padding:40px 16px calc(28px + env(safe-area-inset-bottom))}
    .xtp-btn{margin:0!important;height:48px;border:0;border-radius:999px;background:#F8F8F8;color:#0A0A0A;font:700 15px var(--sys);display:flex;align-items:center;justify-content:center;cursor:pointer;transition:transform .15s,opacity .15s}
    .xtp-btn:active{opacity:.92;transform:scale(.97)}
    .xtp-btn.pri{flex:1}
    .xtp-btn.sec{flex:none;padding:0 22px;background:rgba(255,255,255,.12);color:#F8F8F8}
    .xtp-state{padding:120px 16px 0}
  `);
  const CROP = [[50, 50, 1], [18, 40, 1.7], [82, 35, 1.8], [30, 75, 1.9], [70, 70, 1.7], [45, 20, 2], [60, 55, 2.2], [25, 25, 1.9]];
  const FAN_X = [0, 62, 108, 140];
  const FAN_R = [0, 6, 11, 15];
  function deckOf(t) {
    const nodes = chaptersOf(t).reduce((a, c) => a.concat(c.nodes), []);
    const total = fmtMin(t.mins);
    const cards = nodes.map((n) => ({ title: n.game, steps: [], foot: n.mins + ' 分钟' }));
    const list = cards.map((c) => c.title);
    return [{ cover: true, title: t.title, steps: list.length > 5 ? list.slice(0, 5).concat('…') : list, foot: total }].concat(cards);
  }
  function checksOf(t, gameCount) {
    const chs = chaptersOf(t);
    const dur = fmtMin(t.mins);
    if (t.productType === 1) {
      const nodes = chs.reduce((n, c) => n + c.nodes.length, 0);
      return [chs.length + ' 章节 · ' + nodes + ' 节点', '约 ' + dur, '勋章「年轮收藏家」'];
    }
    if (gameCount <= 1) return ['1 个玩法', '约 ' + dur];
    return [chs.map((c) => c.title.split(' ')[0]).join(' / '), gameCount + ' 个小玩法', '首局约 ' + fmtMin(Math.round(t.mins / gameCount))];
  }
  function placeCards(root) {
    const s = LIVE.prev;
    const cards = [...root.querySelectorAll('.topic-template-tp-kc')];
    const n = cards.length;
    cards.forEach((el, i) => {
      let o = i - s.sel;
      if (n > 2) { if (o > n / 2) o -= n; if (o < -n / 2) o += n; }
      const a = Math.min(Math.abs(o), 3); const sg = Math.sign(o);
      let tf, z, op, fil = '';
      if (s.flip && !a) { tf = 'scale(1.25)'; z = 40; op = 1; }
      else if (s.flip) { tf = `translateX(${sg * 124}px) translateY(8px) rotate(${sg * 8}deg) scale(.9)`; z = 10 - a; op = a === 1 ? 1 : 0; fil = 'brightness(.7)'; }
      else { tf = `translateX(${sg * FAN_X[a]}px) translateY(${a * 6}px) rotate(${sg * FAN_R[a]}deg) scale(${1 - a * 0.07})`; z = 10 - a; op = a > 2 ? 0 : 1; fil = a ? `brightness(${1 - a * 0.22})` : ''; }
      el.style.transform = tf; el.style.zIndex = z; el.style.opacity = op; el.style.filter = fil;
      el.style.transitionDelay = root.dataset.settled ? '' : (Math.abs(o) * 0.09 + 0.05).toFixed(2) + 's';
      el.classList.toggle('fl', s.flip && !a);
      el.setAttribute('aria-label', (el.dataset.name || '') + (!a ? '，点按翻面' : ''));
    });
    const info = root.querySelector('.topic-template-tp-info'); if (info) info.classList.toggle('dim', s.flip);
  }
  P.page({
    id: 'topic-preview', title: '主题模板', area: '模板', route: '/pages/templatedetail/topic-preview/index',
    states: ['normal', 'loading', 'error', 'missing-param'],
    refs: { normal: 'B76-topic-preview-normal' },
    nav: { clear: true, title: '' },
    render: ({ state, params }) => {
      if (state === 'loading') return `<div class="xtp-state" style="padding-left:0;padding-right:0">${xtSk().replace(xtNav(false), '')}</div>`;
      if (state === 'error') return `<div class="xtp-state">${xtEmpty({ sm: true, glyph: 'warn', title: '主题模板加载失败', cta: '重试', on: xtRetry })}</div>`;
      if (state === 'missing-param') return `<div class="xtp-state">${xtEmpty({ sm: true, glyph: 'xcx-info', title: '链接已失效', cta: '返回', on: { back: '' } })}</div>`;
      const t = findTopicAny(params.id);
      if (LIVE.prev.id !== t.id) Object.assign(LIVE.prev, { id: t.id, sel: 0, flip: false });
      const deck = deckOf(t);
      const checks = checksOf(t, deck.length - 1);
      const chs = chaptersOf(t);
      const card = (c, i) => {
        const cr = CROP[i % CROP.length];
        return `<div class="topic-template-tp-kc" data-ttact="card" data-i="${i}" data-name="${esc(c.cover ? t.title : c.title)}" role="button" tabindex="0"><div class="topic-template-tp-kin">
          <div class="topic-template-tp-fc"><img src="${t.cover}" alt="" style="transform:scale(${cr[2]});transform-origin:${cr[0]}% ${cr[1]}%"></div>
          <div class="topic-template-tp-bk"><b>${esc(c.title)}</b><ol>${c.steps.map((s, si) => `<li><em>${s === '…' ? '' : si + 1}</em><span>${esc(s)}</span></li>`).join('')}</ol>${c.foot ? `<small><img src="${X('clock.svg')}" alt="">${esc(c.foot)}</small>` : ''}</div></div></div>`;
      };
      return `<div class="topic-template-tp" style="--glow:${t.glow};margin-top:-106px;padding-top:106px">
        <div class="topic-template-tp-glow" aria-hidden="true"></div>
        <div class="topic-template-tp-stk${reduced() ? '' : ' pre'}" data-ttact="stack">${deck.map(card).join('')}</div>
        <div class="topic-template-tp-info">
          <b class="topic-template-tp-title topic-template-tp-rise" style="animation-delay:.25s">${esc(t.title)}</b>
          <ul class="topic-template-tp-ck">${checks.map((c, i) => `<li class="topic-template-tp-rise" style="animation-delay:${(0.35 + i * 0.08).toFixed(2)}s"><img src="${X('check.svg')}" alt=""><span>${esc(c)}</span></li>`).join('')}</ul>
          <div class="topic-template-tp-intro"><p>${esc(t.sub)}</p>${chs.map((c) => `<div><b>${esc(c.title)}</b><span>${esc(c.story)}</span></div>`).join('')}</div>
        </div>
        <div class="topic-template-tp-cta"><i aria-hidden="true"></i><div>
          <button class="xtp-btn sec topic-template-tp-rise" style="animation-delay:.6s" data-push="topic-template-detail" data-params='${JSON.stringify({ id: t.id })}'>查看详情</button>
          <button class="xtp-btn pri topic-template-tp-rise" style="animation-delay:.6s" data-busy data-busy-then='${JSON.stringify({ push: 'publish-topic', params: { fromTemplate: t.id } })}'>用这个模板</button>
        </div></div>
      </div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state !== 'normal') return;
      const stk = root.querySelector('.topic-template-tp-stk');
      const n = stk.children.length;
      placeCards(stk.parentElement);
      if (stk.classList.contains('pre')) {
        setTimeout(() => stk.classList.remove('pre'), 60);
        setTimeout(() => { stk.parentElement.dataset.settled = '1'; placeCards(stk.parentElement); }, 1400);
      } else stk.parentElement.dataset.settled = '1';
      const move = (step) => { if (n < 2) return; LIVE.prev.sel = (LIVE.prev.sel + step + n) % n; LIVE.prev.flip = false; stk.parentElement.dataset.settled = '1'; placeCards(stk.parentElement); };
      let x0 = null, swiped = false;
      stk.addEventListener('pointerdown', (e) => { x0 = e.clientX; swiped = false; });
      stk.addEventListener('pointerup', (e) => { if (x0 == null) return; const dx = e.clientX - x0; x0 = null; if (Math.abs(dx) >= 30) { swiped = true; move(dx < 0 ? 1 : -1); } });
      stk.addEventListener('click', (e) => {
        if (swiped) { swiped = false; return; }
        const c = e.target.closest('.topic-template-tp-kc'); if (!c) return;
        const i = +c.dataset.i;
        if (i === LIVE.prev.sel) LIVE.prev.flip = !LIVE.prev.flip; else { LIVE.prev.sel = i; LIVE.prev.flip = false; }
        stk.parentElement.dataset.settled = '1'; placeCards(stk.parentElement);
      });
      stk.addEventListener('keydown', (e) => { if (e.key === 'ArrowLeft') move(-1); else if (e.key === 'ArrowRight') move(1); else if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); e.target.click(); } });
    },
  });

  /* ================================================================== 主题模板详情 */
  P.page({
    id: 'topic-template-detail', title: '主题模板', area: '模板', route: '/pages/templatedetail/topic-detail/index',
    states: ['normal', 'loading', 'error', 'missing-param'],
    refs: { normal: 'B78-topic-detail-normal' },
    nav: false,
    sheets: { viewer: sheetViewer },
    render: ({ state, params }) => {
      if (state === 'loading') return xtSk();
      if (state === 'error') return `<div class="xt-state">${xtNav(false)}${xtEmpty({ title: '主题模板没能打开', sub: '网络异常，主题模板加载失败。', cta: '重试', on: xtRetry })}</div>`;
      if (state === 'missing-param') return `<div class="xt-state">${xtNav(false)}${xtEmpty({ glyph: 'xcx-info', title: '链接已失效', cta: '返回', on: { back: '' } })}</div>`;
      const t = findTopicAny(params.id);
      const chs = chaptersOf(t);
      const free = t.productType !== 1;
      let no = 0;
      const groups = chs.map((c, ci) => ({ no: ci + 1, name: c.title, stops: c.nodes.map((n) => { no += 1; const g = tplByTitle(n.game); return { no, name: n.name, game: n.game, g, doText: TEASERS[(no - 1) % TEASERS.length], dur: '约 ' + n.mins + ' 分钟' }; }) }));
      const stops = groups.reduce((a, gr) => a.concat(gr.stops), []);
      const total = fmtMin(t.mins);
      const opening = t.sub;
      const tabSel = params.tab === 'capabilities' ? 1 : 0;
      const details = `
        <div class="xt-block lead">${xtSec(A('3d/book.png'), '剧情')}
          <div class="xt-body soft${LIVE.td.opening ? '' : ' clamp4'}" data-tt-open>${esc(opening)}</div>
          ${chs.map((c, i) => `<div class="xt-ch"><i class="xt-mark">${i + 1}</i><div><b>${esc(c.title)}</b><span>${esc(c.story)}</span></div></div>`).join('')}
        </div>
        ${free ? '' : `<div class="xt-stats">${xtStat(String(chs.length), '章节')}${xtStat(String(stops.length), '节点')}${xtStat(total, '总时长')}</div>`}
        <div class="xt-block">${xtSec(X('explore.png'), '节点')}<div class="xt-nodes">${stops.map((s) => `<div class="xt-node" data-ttact="viewer" data-img="${s.g.cover}" data-cap="${esc(s.name)}" data-sheet="viewer" role="button" aria-label="查看大图"><img src="${s.g.cover}" alt="" loading="lazy"><b>${esc(s.name)}</b><small>${esc(s.doText)}</small></div>`).join('')}</div></div>
        <div class="xt-block">${xtSec(I('xcx-star', 15), '通关勋章')}<div class="xt-card xt-quote"><img class="medal" src="${A('3d/star.png')}" alt=""><div><b>年轮收藏家</b><p>走完全部节点时点亮</p></div></div></div>`;
      const summary = [['模式', free ? '自由探索' : '城市定向'], free ? ['时间', '可以跨天'] : null, ['章节', String(chs.length)], ['站点', String(stops.length)], ['玩法', String(new Set(stops.map((s) => s.game)).size)], ['总时长', total]].filter(Boolean);
      const caps = `<div class="xt-stats wrap">${summary.map(([l, v]) => xtStat(v, l)).join('')}</div>
        ${groups.map((gr) => `<div class="xt-grp"><h5><i>${gr.no}</i><span>${esc(gr.name)}</span></h5>${gr.stops.map((s) => `<div class="xt-stop"><i>${s.no}</i><div><b>${esc(s.name)}</b><span class="xt-pill"><img src="${s.g.cover}" alt="" aria-hidden="true"><span>${esc(s.game)}</span></span><p>${esc(s.doText)}</p><span class="xt-dur">${I('xcx-clock', 11)}${esc(s.dur)}</span></div></div>`).join('')}</div>`).join('')}
        <div class="xt-block" style="padding-top:8px">${xtSec('<svg width="0" height="0"></svg>', '采用条件')}<div class="xt-kv cond">${[['地点', '需要到现场 · ' + stops.length + ' 个地点'], ['运营资料', '需预约 · 主持约 20 分钟'], ['验证', '待补充'], ['端侧', '待核实'], ['语言', '简体中文'], ['许可', '许可信息未提供'], ['版本', '第 3 版']].map(([k, v]) => `<div><span>${k}</span><b>${v}</b></div>`).join('')}</div></div>`;
      return `<div class="xt-bg"><img src="${t.cover}" alt=""></div>${xtNav(true)}
        <div class="xt">
          <div class="xt-head top"><div class="xt-cover"><img src="${t.cover}" alt="${esc(t.title)} 的封面"></div>
            <div class="xt-meta"><div class="xt-title">${esc(t.title)}</div><div class="xt-sub">${esc(t.author || '创作者')}</div>${t.official ? '<span class="xt-badge">官方</span>' : ''}</div></div>
          <div class="xt-cta"><button class="xt-btn" data-busy data-busy-then='${JSON.stringify({ push: 'publish-topic', params: { fromTemplate: t.id } })}'>用这个模板</button><button class="xt-share" data-sheet="share" aria-label="分享主题模板">${I('xcx-share', 20)}</button></div>
          ${xtTabs(tabSel, 'tdx')}
          ${P.ui.pane('tdx', 0, details, tabSel)}${P.ui.pane('tdx', 1, caps, tabSel)}
          <div class="xt-pad"></div>
        </div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state !== 'normal') return;
      root.addEventListener('click', (e) => {
        const t = e.target.closest('[data-ttact]'); if (!t) return;
        if (t.dataset.ttact === 'viewer') LIVE.tpl.viewer = { img: t.dataset.img, cap: t.dataset.cap };
      });
    },
  });

  /* ================================================================== 模板货架 */
  const byKeys = (names) => (t) => names.indexOf(t.key) >= 0;
  const byTitles = (titles) => (g) => titles.indexOf(g.title) >= 0;
  const FREE = ['风味巡游', '不惑之年', '预制人生', '高温末日逃生', '上海像一部旧电影'];
  const STORIES = ['城市藏宝猎人', '异常事务局：不存在的坐标', '末日广播：最后一座中继站', '时间污染：被删除的今天'];
  const TOPIC_TAG_GROUPS = [
    { name: '类型', tags: [['explore', '城市探索', 'city', byKeys(FREE.filter((n) => n !== '高温末日逃生'))], ['story', '剧情叙事', 'culture', byKeys(STORIES)], ['survival', '生存逃脱', 'other', byKeys(['末日广播：最后一座中继站', '高温末日逃生', '异常事务局：不存在的坐标'])], ['puzzle', '解谜推理', 'fun', byKeys(['城市藏宝猎人', '异常事务局：不存在的坐标', '时间污染：被删除的今天'])], ['life', '生活实用', 'repair', byKeys(['生活不掉线'])]] },
    { name: '风格', tags: [['scifi', '科幻异常', 'tech', byKeys(['异常事务局：不存在的坐标', '末日广播：最后一座中继站', '时间污染：被删除的今天'])], ['nostalgia', '怀旧人文', 'stage', byKeys(['上海像一部旧电影', '城市藏宝猎人', '时间污染：被删除的今天'])], ['calm', '治愈放松', 'coffee', byKeys(['不惑之年', '预制人生'])]] },
    { name: '适合谁', tags: [['solo', '一个人', 'travel', (t) => t.key !== '生活不掉线'], ['date', '约会', 'art', byKeys(['上海像一部旧电影', '风味巡游', '今天认真约会'])], ['newcomer', '初来上海', 'world', byKeys(['风味巡游', '城市藏宝猎人', '上海像一部旧电影'])], ['local', '本地居民', 'family', byKeys(['生活不掉线', '预制人生'])]] },
    { name: '时长', tags: [['t1h', '一小时内', 'sport', (t) => t.seconds <= 3600], ['t2h', '两小时内', 'photo', (t) => t.seconds > 3600 && t.seconds <= 7200], ['halfday', '半天', 'culture', (t) => t.seconds > 7200], ['multiday', '可以跨天', 'world', byKeys(FREE)]] },
  ];
  const TOPIC_ROW = ['explore', 'story', 'survival', 'puzzle', 'scifi', 'nostalgia', 'solo', 't2h'];
  const GAME_TAG_GROUPS = [
    { name: '用途', tags: [['promo', '营销引流', 'biz', byTitles(['今晚的暗号', '老板的秘密题', '收集这枚风味印章', '新品盲测局', '招牌菜限时盲猜', '咖啡风味人格'])], ['plugin', '插件玩法', 'city', byTitles(['拍下这一刻', '集合点亮', '今日角色任务', '城市接力棒', '今日城市签', '午夜电台', '治愈音乐角'])], ['icebreak', '社交破冰', 'fun', byTitles(['一桌任务宾果', '分支故事接力', '便利店调酒师', '今日搭配任务'])], ['teambuild', '团建', 'family', byTitles(['小队能量接力', '小队竞速点亮', '一桌任务宾果', '分支故事接力'])]] },
    { name: '玩法', tags: [['riddle', '解谜', 'tech', byTitles(['街角谜题', '今晚的暗号', '老板的秘密题', '细节观察挑战'])], ['quiz', '问答抢答', 'culture', byTitles(['老板的秘密题', '招牌菜限时盲猜', '咖啡风味人格', '小队能量接力'])], ['blind', '盲猜盲测', 'food', byTitles(['闭眼味觉师', '新品盲测局', '招牌菜限时盲猜'])], ['photo', '拍照打卡', 'photo', byTitles(['拍下这一刻', '城市取景任务'])], ['relay', '接力', 'sport', byTitles(['城市接力棒', '分支故事接力', '小队能量接力'])], ['roleplay', '角色扮演', 'stage', byTitles(['今日角色任务', '集合点亮'])], ['collect', '收集', 'art', byTitles(['收集这枚风味印章', '今日城市签'])], ['silent', '无声挑战', 'other', byTitles(['沉默点单'])]] },
    { name: '题材', tags: [['sport', '运动', 'sport', byTitles(['低碳行动', '小队竞速点亮'])], ['versus', '竞技对抗', 'fun', byTitles(['小队竞速点亮', '小队能量接力', '招牌菜限时盲猜'])], ['taste', '味觉', 'food', byTitles(['闭眼味觉师', '便利店调酒师', '咖啡风味人格'])], ['music', '音乐', 'stage', byTitles(['治愈音乐角', '午夜电台'])], ['fashion', '时尚', 'cloth', byTitles(['今日搭配任务'])]] },
    { name: '适合的店', tags: [['cafe', '咖啡馆', 'coffee', byTitles(['咖啡风味人格', '闭眼味觉师', '治愈音乐角', '新品盲测局'])], ['dining', '餐饮', 'food', byTitles(['招牌菜限时盲猜', '一桌任务宾果', '沉默点单'])], ['bar', '酒吧', 'world', byTitles(['闭眼味觉师', '午夜电台', '便利店调酒师'])], ['store', '便利店', 'biz', byTitles(['便利店调酒师', '沉默点单'])], ['street', '街头户外', 'travel', byTitles(['街角谜题', '城市取景任务', '低碳行动', '城市接力棒', '小队竞速点亮'])]] },
    { name: '分区', tags: GROUPS.map((g) => [g.key, g.name, g.key === 'shop' ? 'coffee' : g.key === 'team' ? 'family' : 'city', (x) => x.grp === g.key]) },
  ];
  const GAME_ROW = ['promo', 'plugin', 'riddle', 'sport', 'versus', 'icebreak', 'taste', 'cafe'];
  const flatTags = (gs) => gs.reduce((a, g) => a.concat(g.tags.map(([key, name, icon, test]) => ({ key, name, icon: A('cat/' + icon + '.png'), test }))), []);
  const TOPIC_TAGS = flatTags(TOPIC_TAG_GROUPS);
  const GAME_TAGS = flatTags(GAME_TAG_GROUPS);
  const FEATURED_TOPICS = ['异常事务局：不存在的坐标', '风味巡游', '末日广播：最后一座中继站', '上海像一部旧电影', '时间污染：被删除的今天', '城市藏宝猎人', '高温末日逃生'];
  const SHELF_G = GAMES.filter((g) => g.id.indexOf('sg-') === 0);
  const topicMeta = (t) => [t.chapterCount > 1 ? t.chapterCount + ' 章' : '', t.games + ' 个玩法', fmtMin(t.mins)].filter(Boolean).join(' · ');
  const typeCls = (t) => (t.productType === 1 ? 'city' : 'free');
  const cols = (list, n) => { const out = []; for (let i = 0; i < list.length; i += n) out.push(list.slice(i, i + n)); return out; };
  const pT = (t) => ` data-push="topic-preview" data-params='${JSON.stringify({ id: t.id })}'`;
  const pG = (g) => ` data-push="template-detail" data-params='${JSON.stringify({ id: g.id })}'`;

  function topicBody() {
    const tf = LIVE.shelf.tf;
    const tag = TOPIC_TAGS.find((x) => x.key === tf);
    if (tag) {
      const items = THEMES.filter(tag.test);
      return `<div class="topic-template-sh-ch9 topic-template-insert"><img src="${tag.icon}" alt=""><b>${tag.name}</b><small>${items.length} 个主题</small></div>${items.map((t) => `<div class="topic-template-sh-tci topic-template-insert"${pT(t)} role="button"><img src="${t.cover}" alt="" loading="lazy"><div><span class="topic-template-sh-type ${typeCls(t)}">${t.type} · ${topicMeta(t)}</span><b>${esc(t.title)}</b><span>${esc(t.sub)}</span><p>${esc(t.sub)}。整包复制后可以替换任意一站的地点与玩法，剧情会跟着你的路线重新串起来。</p></div></div>`).join('')}`;
    }
    const shelves = [['两小时内玩完', (t) => t.seconds <= 7200], ['科幻异常', TOPIC_TAGS.find((x) => x.key === 'scifi').test], ['城市记忆', TOPIC_TAGS.find((x) => x.key === 'nostalgia').test], ['一个人也能玩', TOPIC_TAGS.find((x) => x.key === 'solo').test]];
    return `<button class="topic-template-sh-h" data-ttact="sh-open" data-k="solo">全部主题${I('chev', 18)}</button>
      <div class="topic-template-sh-rail">${cols(THEMES, 3).map((c) => `<div class="topic-template-sh-col">${c.map((t) => `<button class="topic-template-sh-r5"${pT(t)}><img src="${t.cover}" alt="" loading="lazy"><div><b>${esc(t.title)}</b><small>${esc(t.sub)}</small><em><span class="topic-template-sh-tb ${typeCls(t)}">${t.type}</span>${topicMeta(t)}</em></div></button>`).join('')}</div>`).join('')}</div>
      ${shelves.map(([title, test]) => { const items = THEMES.filter(test).slice(0, 8); return `<button class="topic-template-sh-h" data-ttact="sh-open" data-k="${({ 两小时内玩完: 't2h', 科幻异常: 'scifi', 城市记忆: 'nostalgia', 一个人也能玩: 'solo' })[title]}">${title}${I('chev', 18)}</button><div class="topic-template-sh-rail">${items.map((t) => `<div class="topic-template-sh-mc"${pT(t)} role="button"><img src="${t.cover}" alt="" loading="lazy"><b>${esc(t.title)}</b><small>${topicMeta(t)}</small></div>`).join('')}</div>`; }).join('')}`;
  }
  function gameBody() {
    const gf = LIVE.shelf.gf;
    const tag = GAME_TAGS.find((x) => x.key === gf);
    if (tag) {
      const items = SHELF_G.filter(tag.test);
      return `<div class="topic-template-sh-ch9 topic-template-insert"><img src="${tag.icon}" alt=""><b>${tag.name}</b><small>${items.length} 个玩法</small></div><div class="topic-template-sh-ggrid">${items.map((g) => `<div class="topic-template-sh-gg topic-template-insert"${pG(g)} role="button"><img src="${g.cover}" alt="" loading="lazy"><b>${esc(g.title)}</b><small>${esc(g.short)}</small></div>`).join('')}</div>`;
    }
    return GROUPS.map((grp) => `<button class="topic-template-sh-h" data-ttact="sh-open" data-k="${grp.key}">${grp.name}${I('chev', 18)}</button><div class="topic-template-sh-rail">${cols(SHELF_G.filter((g) => g.grp === grp.key), 3).map((c) => `<div class="topic-template-sh-col g">${c.map((g) => `<button class="topic-template-sh-r16"${pG(g)}><img src="${g.cover}" alt="" loading="lazy"><div><b>${esc(g.title)}</b><small>${esc(g.short)}</small></div></button>`).join('')}</div>`).join('')}</div>`).join('');
  }
  const tagRow = (kind) => {
    const isT = kind === 'tf';
    const tags = (isT ? TOPIC_ROW : GAME_ROW).map((k) => (isT ? TOPIC_TAGS : GAME_TAGS).find((x) => x.key === k));
    const cur = LIVE.shelf[kind];
    return `<div class="chips" data-tt-chips="${kind}"><button class="${cur === 'all' ? 'sel' : ''}" data-k="all">全部</button>${tags.map((t) => `<button class="${cur === t.key ? 'sel' : ''}" data-k="${t.key}"><img src="${t.icon}" alt="">${t.name}</button>`).join('')}<button class="more" data-k="__more" data-sheet="alltags">全部分类</button></div>`;
  };
  P.page({
    id: 'template-shelf', title: '模板货架', area: '模板', route: '/pages/templatedetail/shelf/index',
    states: ['normal', 'loading', 'empty', 'error'],
    nav: { title: '', clear: true },
    sheets: {
      alltags: () => {
        const isT = LIVE.shelf.tab === 0; const kind = isT ? 'tf' : 'gf';
        const groups = isT ? TOPIC_TAG_GROUPS : GAME_TAG_GROUPS;
        return { full: false, html: `<h4>全部分类</h4><div class="topic-template-sh-at">${groups.map((g) => `<h6>${g.name}</h6><div>${g.tags.map(([key, name, icon]) => `<button class="${LIVE.shelf[kind] === key ? 'sel' : ''}" data-ttact="sh-tag" data-kind="${kind}" data-k="${key}"><img src="${A('cat/' + icon + '.png')}" alt="">${name}</button>`).join('')}</div>`).join('')}</div><div class="pad" style="margin-top:16px"><button class="btn secondary" data-ttact="sh-tag" data-kind="${kind}" data-k="all">显示全部</button></div>` };
      },
    },
    render: ({ state, params }) => {
      if (params.tag && LIVE.shelf._p !== params) {
        LIVE.shelf._p = params;
        const hit = GAME_TAGS.find((x) => params.tag.indexOf(x.name.slice(0, 2)) >= 0);
        LIVE.shelf.tab = 1; LIVE.shelf.gf = hit ? hit.key : 'all';
      }
      const tab = LIVE.shelf.tab;
      const top = `<div class="topic-template-sh-top">${P.ui.seg([{ t: '主题', icon: P.tplTabIcons ? P.tplTabIcons.topic : 'assets/core/tpl-tab-topic.svg' }, { t: '玩法', icon: P.tplTabIcons ? P.tplTabIcons.game : 'assets/core/tpl-tab-game.svg' }], tab, 'shx', 'icon')}<button class="topic-template-sh-search" data-push="search">${I('search', 15)}搜索主题与玩法</button></div>`;
      const glow = tab === 0 ? THEMES.find((t) => t.key === FEATURED_TOPICS[LIVE.shelf.feat]).glow : 'rgba(0,0,0,0)';
      if (state === 'loading') return `<div class="topic-template-sh">${top}<div style="height:12px"></div>${P.ui.skeleton('list')}</div>`;
      if (state === 'error') return `<div class="topic-template-sh">${top}${P.ui.error({ title: tab === 0 ? '主题加载失败' : '玩法加载失败', detail: '网络开小差了，请稍后重试' })}</div>`;
      if (state === 'empty') return `<div class="topic-template-sh">${top}${P.ui.empty({ icon: 'sparkle', title: tab === 0 ? '还没有主题' : '还没有玩法', detail: '上新后会出现在这里，也可以自己发布一个', action: { label: '去发布', on: { sheet: 'publish' } } })}</div>`;
      const feats = FEATURED_TOPICS.map((k) => THEMES.find((t) => t.key === k));
      const featG = FEATURED_GAMES.map((f) => SHELF_G.find((g) => g.title === f[0]));
      const hex = (h, a) => 'rgba(' + [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16)).join(',') + ',' + a + ')';
      const topicPane = `<div class="topic-template-sh-rail" data-tt-feat>${feats.map((t) => `<div class="topic-template-sh-lc"${pT(t)} role="button"><img src="${t.cover}" alt=""><div><span class="topic-template-sh-type ${typeCls(t)}">${t.type}</span><b>${esc(t.title)}</b><small>${topicMeta(t)}</small></div></div>`).join('')}</div>
        <div class="topic-template-sh-dots" aria-hidden="true">${feats.map((_, i) => `<i class="${i === LIVE.shelf.feat ? 'on' : ''}"></i>`).join('')}</div>
        ${tagRow('tf')}<div data-tt-body="tf">${topicBody()}</div>`;
      const gamePane = `<div class="topic-template-sh-rail">${featG.map((g) => { const grp = GROUPS.find((x) => x.key === g.grp); return `<div class="topic-template-sh-ap"${pG(g)} role="button"><small style="color:${grp.color}">${grp.name}</small><p><b>${esc(g.lead)}</b>${esc(g.rest)}</p><div class="topic-template-sh-apc" style="--tm:${hex(g.tint, 0.55)};--te:${hex(g.tint, 0.88)}"><img src="${g.cover}" alt=""><i></i><div class="topic-template-sh-apb"><img src="${g.cover}" alt=""><div><b>${esc(g.title)}</b><small>${esc(g.short)}</small></div><span data-push="template-editor" data-params='${JSON.stringify({ from: g.id })}'>使用</span></div></div></div>`; }).join('')}</div>
        ${tagRow('gf')}<div data-tt-body="gf">${gameBody()}</div>`;
      return `<div class="topic-template-sh" style="--glow:${glow}"><div class="topic-template-sh-glow" aria-hidden="true"></div>${top}${P.ui.pane('shx', 0, topicPane, tab)}${P.ui.pane('shx', 1, gamePane, tab)}<div style="height:40px"></div></div>`;
    },
    bind: (root, ctx) => {
      const sh = root.querySelector('.topic-template-sh');
      root.querySelectorAll('[data-seg] button').forEach((b) => b.addEventListener('click', () => {
        LIVE.shelf.tab = +b.dataset.p;
        if (sh) sh.style.setProperty('--glow', LIVE.shelf.tab === 0 ? THEMES.find((t) => t.key === FEATURED_TOPICS[LIVE.shelf.feat]).glow : 'rgba(0,0,0,0)');
        if (ctx.state !== 'normal') P.nav.setState(ctx.state); // re-render state copy for the other tab
      }));
      if (ctx.state !== 'normal') return;
      const refresh = (kind) => {
        const body = root.querySelector(`[data-tt-body="${kind}"]`);
        body.innerHTML = kind === 'tf' ? topicBody() : gameBody();
        root.querySelectorAll(`[data-tt-chips="${kind}"] button`).forEach((x) => x.classList.toggle('sel', x.dataset.k === LIVE.shelf[kind]));
      };
      root.querySelectorAll('[data-tt-chips]').forEach((row) => row.addEventListener('click', (e) => {
        const b = e.target.closest('button'); if (!b) return;
        const kind = row.dataset.ttChips;
        if (b.dataset.k === '__more') { setTimeout(() => refresh(kind), 0); return; }
        LIVE.shelf[kind] = b.dataset.k;
        setTimeout(() => refresh(kind), 0); // after the framework's chip toggle
      }));
      root.addEventListener('click', (e) => {
        const h = e.target.closest('[data-ttact="sh-open"]'); if (!h) return;
        const kind = LIVE.shelf.tab === 0 ? 'tf' : 'gf';
        LIVE.shelf[kind] = h.dataset.k; refresh(kind);
        const row = root.querySelector(`[data-tt-chips="${kind}"]`); if (row) row.scrollIntoView({ block: 'nearest' });
      });
      root.addEventListener('tt-shelf-refresh', () => { refresh('tf'); refresh('gf'); });
      const rail = root.querySelector('[data-tt-feat]');
      if (rail) {
        if (LIVE.shelf.feat) rail.scrollLeft = LIVE.shelf.feat * (px(622) + 11);
        rail.addEventListener('scroll', () => {
          const i = Math.max(0, Math.min(FEATURED_TOPICS.length - 1, Math.round(rail.scrollLeft / (px(622) + 11))));
          if (i === LIVE.shelf.feat) return;
          LIVE.shelf.feat = i;
          rail.nextElementSibling.querySelectorAll('i').forEach((d, k) => d.classList.toggle('on', k === i));
          if (sh) sh.style.setProperty('--glow', THEMES.find((t) => t.key === FEATURED_TOPICS[i]).glow);
        }, { passive: true });
      }
    },
  });
})(window.Proto);
