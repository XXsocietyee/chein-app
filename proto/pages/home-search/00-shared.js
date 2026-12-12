/* home-search lane: shared styles, sample data, icons, sheets and delegated behaviour for
   home-feed · search · search-results · search-map · city-picker · notifications · square · my-likes ·
   topic-list · activity-list · merchant-intro. Every class is prefixed `.home-search-`. */
(function (P) {
  'use strict';
  const K = 'home-search-';
  const esc = P.esc;

  /* ---------------- state labels used by this lane ---------------- */
  Object.assign(P.stateNames, {
    'long-value': '长正文', 'no-media': '无媒体', locate: '定位授权', splash: '开屏', promo: '活动弹窗',
    refreshing: '刷新中', gone: '链接失效', 'missing-param': '缺参数', 'no-history': '无历史', 'no-category': '无类别',
    'load-more-error': '加载更多失败', 'club-denied': '俱乐部不可搜', locating: '定位中', 'comments-error': '评论失败',
    'comments-empty': '无评论', owner: '本人帖文', applied: '已提交', approved: '已入驻',
  });

  /* ---------------- extra icons ---------------- */
  Object.assign(P.icons, {
    'heart-o': '<path fill="none" stroke="currentColor" stroke-width="1.9" d="M12 19.6s-7.3-4.3-7.3-10A4.2 4.2 0 0 1 12 7a4.2 4.2 0 0 1 7.3 2.6c0 5.7-7.3 10-7.3 10z"/>',
    'star-o': '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" d="m12 3.8 2.5 5.1 5.6.8-4 3.9.9 5.6-5-2.6-5 2.6.9-5.6-4-3.9 5.6-.8z"/>',
    'bubble-o': '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" d="M12 4.5c4.6 0 8 3 8 6.6s-3.4 6.6-8 6.6c-.8 0-1.6-.1-2.4-.3L5.5 19.5l.9-3.2C5 15 4 13.2 4 11.1c0-3.6 3.4-6.6 8-6.6z"/>',
    gps: '<path fill="currentColor" d="M20.5 3.5 3.5 10.6l7 2.1 2.1 7z"/>',
    image: '<rect x="3" y="4.5" width="18" height="15" rx="2.5" fill="none" stroke="currentColor" stroke-width="2"/><circle cx="8.5" cy="9.5" r="1.8" fill="currentColor"/><path fill="currentColor" d="m4 18 5-5 3 3 3-4 5 6z"/>',
    store: '<path fill="currentColor" d="M4 4h16l1.5 5a3 3 0 0 1-5 2.2 3 3 0 0 1-4.5 0 3 3 0 0 1-4.5 0A3 3 0 0 1 2.5 9zM4.5 12.6V20h6v-5h3v5h6v-7.4a4.5 4.5 0 0 1-3-.7 4.6 4.6 0 0 1-4.5.3 4.6 4.6 0 0 1-4.5-.3 4.5 4.5 0 0 1-3 .7"/>',
    refresh: '<path fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" d="M19.5 12a7.5 7.5 0 1 1-2.2-5.3M19.5 4v4h-4"/>',
    megaphone: '<path fill="currentColor" d="M3 10h3l10-5v14L6 14H3zM7 15h3l1.5 5h-3z"/><path stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M19 9.5a3 3 0 0 1 0 5"/>',
    at: '<circle cx="12" cy="12" r="3.6" fill="none" stroke="currentColor" stroke-width="2"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M15.6 12v1.3a2.4 2.4 0 0 0 4.8 0V12a8.4 8.4 0 1 0-3.3 6.7"/>',
    leaf: '<path fill="currentColor" d="M20 4C9 4 4 9 4 16c0 1.5.3 2.8.8 4l1.8-1.6C8 13 12 10 16 8.5 12.5 11 9.7 14 8 18.5c1 .4 2 .5 3 .5 7 0 9-7 9-15"/>',
    moon: '<path fill="currentColor" d="M20 14.5A8.5 8.5 0 0 1 9.5 4a8.5 8.5 0 1 0 10.5 10.5"/>',
    book: '<path fill="currentColor" d="M4 4.5A1.5 1.5 0 0 1 5.5 3H11v17H5.5A1.5 1.5 0 0 1 4 18.5zM13 3h5.5A1.5 1.5 0 0 1 20 4.5v14a1.5 1.5 0 0 1-1.5 1.5H13z"/>',
    bike: '<circle cx="6" cy="16" r="3.5" fill="none" stroke="currentColor" stroke-width="2"/><circle cx="18" cy="16" r="3.5" fill="none" stroke="currentColor" stroke-width="2"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" d="M6 16 9.5 8h5l3.5 8M9.5 8 12 16h2.5L11 5H8.5"/>',
    copy: '<rect x="8" y="8" width="12" height="12" rx="2" fill="none" stroke="currentColor" stroke-width="2"/><path fill="none" stroke="currentColor" stroke-width="2" d="M16 5.5V5a1 1 0 0 0-1-1H5a1 1 0 0 0-1 1v10a1 1 0 0 0 1 1h.5"/>',
  });

  /* ---------------- sample data (mini-program copy) ---------------- */
  const A = (n) => 'assets/home-search/' + n;
  const T = P.data.topics;
  const hs = (P.data.hs = {
    city: '上海市',
    // utils/index/home-city-location.js CITY_OPTIONS
    cities: ['北京市', '上海市', '广州市', '深圳市', '杭州市', '成都市', '重庆市', '武汉市', '西安市', '南京市', '苏州市', '天津市', '长沙市', '郑州市', '青岛市', '厦门市', '昆明市', '沈阳市', '济南市', '合肥市'],
    hotCities: ['上海市', '北京市', '杭州市', '成都市', '广州市', '深圳市'],
    history: ['外滩', '夜行'],
    // pages/search2/utils/hot-words.js SEARCH_HOT_WORDS
    hot: ['骑行', '城市', '外滩', '书店', '美术馆', '摄影', '苏州河', '菜场'],
    categories: [{ n: '城市探索', i: 'compass' }, { n: '美食', i: 'bag' }, { n: '摄影', i: 'camera' }, { n: '夜游', i: 'moon' }, { n: '骑行', i: 'bike' }, { n: '书店', i: 'book' }, { n: '自然', i: 'leaf' }, { n: '亲子', i: 'people' }],
    reco: T.slice(0, 4).map((t, i) => Object.assign({}, t, { beta: i === 1, metaLine: ['上海 · 4 个据点 · 约 4 小时', '上海 · 4 个镜头 · 约 5 小时', '浦东 · 4 座方舟 · 约 6 小时', '上海 · 5 个任务 · 约 3 小时'][i] })),
    nearby: [
      { id: 't1', name: '街头寻味猎人', img: T[0].img, kind: 2, dist: '1.2km' },
      { id: 't2', name: '苏州河胶片计划', img: T[1].img, kind: 2, dist: '2.8km' },
      { id: 't5', name: '中年的一天', img: T[4].img, kind: 1, dist: '3.5km' },
    ],
    upcoming: [{ id: 'a3', name: '寻宝猎人 · 豫园站', img: P.data.activities[2].img, remaining: '3 天后开始' }],
    xmasCities: [
      { id: 'sh', no: 1, name: '上海 · 外滩到武康路', blurb: '沿着外滩的灯，一路找到武康路尽头那棵最高的树。', trees: 12, best: '最佳 18:00 后', img: 'assets/fe-night.jpg' },
      { id: 'bj', no: 2, name: '北京 · 三里屯到国贸', blurb: '在胡同与玻璃幕墙之间，听见第一声颂歌。', trees: 9, best: '最佳 17:30 后', img: 'assets/city-camera.jpg' },
      { id: 'gz', no: 3, name: '广州 · 沙面到花城', blurb: '南方没有雪，但有一整条会发光的江。', trees: 7, best: '最佳 19:00 后', img: A('fog.jpg') },
    ],
    feedTopics: [
      { id: 't1', name: '街头寻味猎人', eyebrow: '自由探索', tags: ['美食', '老街', '4 小时'], img: T[0].img, price: 39, time: '长期开放', place: '黄浦区 · 云南南路' },
      { id: 't2', name: '苏州河胶片计划', eyebrow: '自由探索', tags: ['摄影', '苏州河'], img: T[1].img, price: 49, time: '长期开放', place: '静安区 · 苏州河' },
      { id: 't3', name: '高温末日逃生', eyebrow: '城市定向', tags: ['生存', '室内'], img: T[2].img, price: 59, time: '12月13日 10:00', place: '浦东新区 · 陆家嘴' },
      { id: 't5', name: '中年的一天', eyebrow: '城市剧情', tags: ['剧情', '3 小时'], img: T[4].img, price: 39, time: '长期开放', place: '徐汇区 · 武康路' },
    ],
    moreTopics: [
      { id: 't4', name: '反预制人生实验', eyebrow: '自由探索', tags: ['反套路'], img: T[3].img, price: 29, time: '长期开放', place: '长宁区 · 愚园路' },
      { id: 't6', name: '城市相机', eyebrow: '玩法', tags: ['拍照', '2 小时'], img: T[5].img, price: 0, time: '长期开放', place: '黄浦区 · 外滩' },
    ],
    feedActivities: [
      { id: 'a1', name: '外滩夜行', eyebrow: '官方活动', tags: ['夜游', '剩 6 席'], img: 'assets/fe-night.jpg', price: 68, time: '今晚 19:30', place: '黄浦区 · 外滩' },
      { id: 'a2', name: '城市相机漫步', eyebrow: '俱乐部活动', tags: ['免费', '摄影'], img: 'assets/city-camera.jpg', price: 0, time: '周六 14:00', place: '徐汇区 · 武康路' },
      { id: 'a3', name: '寻宝猎人', eyebrow: '官方活动', tags: ['亲子', '剩 12 席'], img: 'assets/treasure-hunter.jpg', price: 88, time: '周日 10:00', place: '黄浦区 · 豫园' },
    ],
    filter: { date: '', start: '开始日期', end: '结束日期', min: 0, max: 500, sort: '1', mcat: '', tag: '', role: '' },
    likes: { p1: false, p2: false },
  });
  hs.money = (n) => (n ? '¥' + n : '免费');
  hs.mapPoints = [
    { id: 'a1', name: '外滩夜行', label: '活动节点', x: 66, y: 40, img: 'assets/fe-night.jpg', tags: ['夜游', '城市定向'], address: '黄浦区中山东一路 外滩观景平台', start: '12-12 19:30', end: '12-12 22:00', topicId: 't1' },
    { id: 'a2', name: '城市相机漫步', label: '活动节点', x: 30, y: 62, img: 'assets/city-camera.jpg', tags: ['摄影'], address: '徐汇区武康路 393 号', start: '12-13 14:00', end: '12-13 17:00', topicId: 't6' },
    { id: 'a3', name: '寻宝猎人', label: '活动节点', x: 74, y: 58, img: 'assets/treasure-hunter.jpg', tags: ['亲子', '寻物'], address: '黄浦区豫园路 85 号', start: '12-14 10:00', end: '12-14 16:00', topicId: '' },
    { id: 'm1', name: '河畔咖啡', label: '商家据点', x: 46, y: 30, img: A('mer1.jpg'), tags: ['咖啡'], address: '静安区南苏州路 1247 号', start: '每天 08:00', end: '20:00', topicId: 't2', merchant: true },
  ];

  /* ---------------- styles ---------------- */
  const css = `
.${K}page{position:relative;height:874px;overflow:hidden;scroll-snap-align:start;background:#000}
.${K}fill{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.${K}shade{position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.55),rgba(0,0,0,.1) 40%,rgba(0,0,0,.85))}
.${K}head{position:absolute;left:22px;right:22px;top:15.2%;display:flex;flex-direction:column;color:#fff;z-index:2}
.${K}zh{font:800 24px/1.15 var(--sysd)}
.${K}en{margin-top:4px;font:700 17px/1 var(--cond);text-transform:uppercase;letter-spacing:.01em}
.${K}label{position:absolute;left:22px;right:22px;top:29.1%;font-size:15px;color:rgba(255,255,255,.85);display:flex;justify-content:space-between;align-items:baseline;z-index:2}
.${K}body{position:absolute;left:0;right:0;top:34%;bottom:14%;z-index:2}
.${K}rail{display:flex;gap:12px;overflow-x:auto;height:100%;padding:0 22px;scroll-snap-type:x mandatory;scrollbar-width:none}
.${K}rail::-webkit-scrollbar{display:none}
.${K}reco{flex:none;position:relative;width:355px;height:100%;border-radius:22px;overflow:hidden;scroll-snap-align:start;cursor:pointer;transition:transform .2s var(--spring)}
.${K}reco:active,.${K}ev:active,.${K}xc:active,.${K}fcard:active,.${K}press:active{transform:scale(.96)}
.${K}reco::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 40%,rgba(0,0,0,.82))}
.${K}reco .b{position:absolute;left:18px;right:18px;bottom:20px;z-index:1}
.${K}reco .t{font:800 24px/1.2 var(--sysd);margin:8px 0 6px}
.${K}reco .m{font-size:13px;color:rgba(255,255,255,.8)}
.${K}tag{display:inline-flex;padding:3px 9px;border-radius:100px;font:600 12px var(--sys);background:rgba(255,255,255,.18);margin-right:6px}
.${K}tag.beta{background:#FFD60A;color:#000}.${K}tag.acc{background:#fff;color:#000}
.${K}bar{position:absolute;left:22px;right:22px;bottom:11%;height:3px;border-radius:2px;background:rgba(255,255,255,.2);z-index:2}
.${K}bar i{display:block;height:100%;border-radius:2px;background:#fff;transition:transform .2s linear}
.${K}chev{position:absolute;left:50%;bottom:34px;transform:translateX(-50%);z-index:3;opacity:.7;animation:${K}bob 1.8s ease-in-out infinite}
@keyframes ${K}bob{50%{transform:translate(-50%,6px)}}
.${K}ev{flex:none;width:219px;scroll-snap-align:start;cursor:pointer;transition:transform .2s var(--spring)}
.${K}ev .im{position:relative;width:219px;height:307px;border-radius:12px;overflow:hidden;background:var(--elev)}
.${K}ev .im img{width:100%;height:100%;object-fit:cover;display:block}
.${K}ev .dt{position:absolute;left:0;top:13px;padding:5px 11px;background:#fff;color:#000;font:700 13px var(--sys);border-radius:0 9px 9px 0}
.${K}ev .ds{position:absolute;right:9px;top:13px;padding:3px 9px;border-radius:12px;background:rgba(0,0,0,.5);font:600 12px var(--sys)}
.${K}ev .t{margin-top:13px;font:700 17px var(--sysd);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.${K}copy{position:absolute;left:22px;right:22px;bottom:16%;z-index:2;display:flex;flex-direction:column;align-items:flex-start}
.${K}copy .lead{font:800 28px/1.25 var(--sysd);margin-bottom:11px}
.${K}copy .bd{font-size:15px;line-height:1.7;color:rgba(255,255,255,.82)}
.${K}wbtn{margin-top:19px;height:52px;padding:0 29px;border-radius:28px;background:#fff;color:#000;border:0;font:700 17px var(--sys);cursor:pointer;transition:transform .18s var(--spring)}
.${K}wbtn:active{transform:scale(.96)}
.${K}dots{position:absolute;inset:0;overflow:hidden;pointer-events:none}
.${K}dots i{position:absolute;width:10px;height:10px;border-radius:50%;opacity:.85;animation:${K}pop 2.4s var(--spring) infinite alternate}
@keyframes ${K}pop{from{transform:scale(.4);opacity:.2}to{transform:scale(1);opacity:.9}}
.${K}xmas{background:radial-gradient(120% 80% at 50% 0,#5B0F14,#1B0507 60%,#000)}
.${K}xc{position:relative;flex:none;width:309px;height:100%;border-radius:22px;overflow:hidden;background:#111;box-shadow:0 13px 32px rgba(0,0,0,.45);scroll-snap-align:start;cursor:pointer;transition:transform .2s var(--spring)}
.${K}xc .no{position:absolute;right:12px;top:12px;padding:3px 9px;border-radius:8px;background:rgba(0,0,0,.45);font:700 12px var(--sys);z-index:1}
.${K}xc .ft{position:absolute;left:0;right:0;bottom:0;padding:58px 17px 17px;display:flex;flex-direction:column;align-items:flex-start;background:linear-gradient(180deg,rgba(0,0,0,0),rgba(0,0,0,.55) 38%,rgba(0,0,0,.85));z-index:1}
.${K}xc .ft b{font:800 24px/1.2 var(--sysd)}
.${K}xc .ft p{margin:6px 0 0;font-size:13px;line-height:1.55;color:rgba(255,255,255,.88)}
.${K}xc .ft .m{margin-top:8px;display:flex;gap:12px;font:600 12px var(--sys);color:rgba(255,255,255,.75)}
.${K}xc .ft small{margin-top:8px;font-size:12px;color:rgba(255,255,255,.55)}
.${K}xbtn{margin-top:12px;height:39px;padding:0 25px;border-radius:22px;background:#fff;color:#B3141D;border:0;font:800 15px var(--sys);cursor:pointer}
.${K}pac{position:absolute;left:0;right:0;top:0;height:360px;background:#000}
.${K}pac i{position:absolute;width:8px;height:8px;border-radius:50%;background:#FFD60A;transition:opacity .3s}
.${K}pac i.big{width:16px;height:16px;background:#30D158}
.${K}pac .pm{position:absolute;width:26px;height:26px;border-radius:50%;background:#FFD60A;clip-path:polygon(0 0,100% 0,100% 30%,50% 50%,100% 70%,100% 100%,0 100%);animation:${K}chomp .35s steps(2) infinite}
@keyframes ${K}chomp{50%{clip-path:polygon(0 0,100% 0,100% 48%,50% 50%,100% 52%,100% 100%,0 100%)}}
.${K}snow{position:absolute;inset:0;pointer-events:none;z-index:4;overflow:hidden}
.${K}snow i{position:absolute;top:-10px;border-radius:50%;background:#fff;animation:${K}fall linear infinite}
@keyframes ${K}fall{to{transform:translateY(900px)}}
.${K}feed{padding:20px 0 40px;min-height:600px}
.${K}fitem{margin:0 16px 26px;animation:${K}rise .5s var(--spring) both}
@keyframes ${K}rise{from{opacity:0;transform:translateY(18px)}}
.${K}fcard{position:relative;height:200px;border-radius:16px;overflow:hidden;cursor:pointer;background:var(--elev);transition:transform .2s var(--spring)}
.${K}fcard img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.${K}fcard::after{content:"";position:absolute;left:0;right:0;bottom:0;height:70%;background:linear-gradient(180deg,rgba(0,0,0,0),rgba(0,0,0,.72))}
.${K}fcard .l{position:absolute;left:14px;right:14px;bottom:12px;z-index:1}
.${K}fcard .e{font:600 12px var(--sys);color:rgba(255,255,255,.75)}
.${K}fcard .t{font:700 20px var(--sysd);margin:2px 0 6px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.${K}status{margin-top:3px;padding:2px 12px 0}
.${K}srow{display:flex;justify-content:space-between;align-items:center;min-height:40px;border-bottom:.5px solid var(--line);font-size:13px;cursor:pointer}
.${K}srow:last-child{border-bottom:0}
.${K}srow .k{color:var(--ink3)}.${K}srow .v{min-width:0;margin-left:12px;text-align:right;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.${K}srow .v.price{font-weight:700}
.${K}end{text-align:center;color:var(--ink3);font-size:13px;padding:10px 0 20px}
.${K}pill{position:absolute;left:50%;transform:translateX(-50%);top:31%;z-index:5;padding:6px 14px;border-radius:100px;background:var(--glass-strong);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);border:.5px solid var(--glass-edge);font-size:12px;white-space:nowrap;display:flex;gap:6px;align-items:center}
.${K}pill::before{content:"";width:10px;height:10px;border-radius:50%;border:2px solid currentColor;border-right-color:transparent;animation:spin .8s linear infinite}
.${K}ovw{position:sticky;top:0;height:0;margin-top:-106px;z-index:40}
.${K}ov{position:absolute;left:0;top:0;width:100%;height:874px}
.${K}splash .prog{position:absolute;left:20px;right:20px;top:62px;display:flex;gap:4px}
.${K}splash .prog i{flex:1;height:3px;border-radius:2px;background:rgba(255,255,255,.3);overflow:hidden}
.${K}splash .prog i.on::after{content:"";display:block;height:100%;background:#fff;animation:${K}grow 3s linear forwards}
@keyframes ${K}grow{from{width:0}to{width:100%}}
.${K}splash .skip{position:absolute;right:20px;top:76px}
.${K}promo{background:rgba(0,0,0,.6);backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:22px;animation:${K}fade .3s both}
@keyframes ${K}fade{from{opacity:0}}
.${K}promo .card{width:300px;border-radius:28px;overflow:hidden;background:#B3141D;animation:${K}fly .55s var(--spring) both;position:relative}
@keyframes ${K}fly{from{transform:translateY(40px) scale(.9);opacity:0}}
.${K}promo .big{padding:40px 22px 22px;font:900 44px/1 var(--cond);color:#fff;display:flex;flex-direction:column}
.${K}promo .pb{background:#fff;color:#000;padding:18px 22px 22px;display:flex;flex-direction:column;gap:4px}
.${K}promo .pb .k{font:700 13px var(--cond);color:#B3141D}
.${K}promo .pb b{font:800 20px var(--sysd)}
.${K}locp{margin:16px;padding:16px;border-radius:22px;background:var(--elev);display:flex;flex-direction:column;gap:8px;animation:${K}rise .45s var(--spring) both}
.${K}locp b{font:700 15px var(--sysd)}.${K}locp p{margin:0;color:var(--ink2);font-size:13px;line-height:1.55}
.${K}locp .acts{display:flex;gap:10px;margin-top:6px}
.${K}stbox{position:absolute;inset:0;display:flex;align-items:center;justify-content:center;padding:0 22px}
.${K}stbox .state-box{margin:0;width:100%;background:rgba(0,0,0,.35)}
/* search */
.${K}sbar{display:flex;gap:8px;align-items:center;margin:0 16px 4px}
.${K}sbar .searchf{flex:1;margin:0;height:40px}
.${K}sx{width:20px;height:20px;border-radius:50%;background:rgba(255,255,255,.3);border:0;display:grid;place-items:center;cursor:pointer;color:#000;flex:0 0 auto;padding:0}
.${K}sec{display:flex;justify-content:space-between;align-items:center;margin:22px 16px 10px;font:600 15px var(--sysd)}
.${K}sec button{background:none;border:0;color:var(--ink3);font-size:13px;cursor:pointer}
.${K}kw{display:flex;flex-wrap:wrap;gap:8px;padding:0 16px}
.${K}kw button{height:34px;padding:0 14px;border-radius:12px;background:rgba(255,255,255,.08);border:.5px solid rgba(255,255,255,.14);color:var(--ink);font:500 13px var(--sys);cursor:pointer;transition:transform .18s var(--spring)}
.${K}kw button:active{transform:scale(.96)}
.${K}kw button.in{animation:${K}rise .35s var(--spring) both}
.${K}cats{display:grid;grid-template-columns:1fr 1fr;gap:10px;padding:0 16px}
.${K}cat{display:flex;align-items:center;gap:10px;height:56px;padding:0 14px;border-radius:12px;background:var(--elev);border:0;color:var(--ink);font:600 15px var(--sys);cursor:pointer;text-align:left;transition:transform .18s var(--spring)}
.${K}cat:active{transform:scale(.96)}
.${K}cat .ic{width:32px;height:32px;border-radius:8px;background:var(--raised);display:grid;place-items:center}
.${K}cat.sel{background:#F8F8F8;color:#000}.${K}cat.sel .ic{background:#e5e5ea}
.${K}mapbtn{margin:26px 16px 30px}
.${K}fl{padding:0 16px 8px}
.${K}fl .dt{font:600 15px var(--sysd);margin:16px 4px 10px}
.${K}opt{display:flex;align-items:center;justify-content:space-between;height:48px;padding:0 16px;background:var(--elev);border:0;width:100%;color:var(--ink);font:400 15px var(--sys);cursor:pointer;border-bottom:.5px solid var(--line)}
.${K}opt:first-child{border-radius:14px 14px 0 0}.${K}opt:last-child{border-radius:0 0 14px 14px;border-bottom:0}.${K}opt:only-child{border-radius:12px}
.${K}opt svg{color:var(--link)}
.${K}dr{display:flex;align-items:center;gap:8px;margin-top:10px;padding:0 4px;color:var(--ink2)}
.${K}dr button{flex:1;height:40px;border-radius:8px;background:rgba(118,118,128,.24);border:0;color:var(--ink);font:500 15px var(--sys);cursor:pointer}
.${K}dr button.ph{color:var(--ph)}
.${K}price{display:flex;gap:10px}
.${K}price label{flex:1;font-size:12px;color:var(--ink3)}
.${K}price input{display:block;margin-top:6px;width:100%;height:42px;border-radius:12px;background:var(--elev);border:0;color:var(--ink);font:500 15px var(--sys);padding:0 12px;outline:none}
.${K}slider{position:relative;height:32px;margin:14px 6px 4px}
.${K}slider .tr{position:absolute;left:0;right:0;top:14px;height:4px;border-radius:2px;background:rgba(118,118,128,.32)}
.${K}slider .rg{position:absolute;top:14px;height:4px;border-radius:2px;background:var(--link)}
.${K}slider input{position:absolute;left:-6px;right:-6px;width:calc(100% + 12px);top:2px;height:28px;margin:0;background:none;pointer-events:none;-webkit-appearance:none;appearance:none}
.${K}slider input::-webkit-slider-thumb{pointer-events:auto;-webkit-appearance:none;width:28px;height:28px;border-radius:50%;background:#fff;box-shadow:0 2px 8px rgba(0,0,0,.35);cursor:grab}
.${K}slider input::-moz-range-thumb{pointer-events:auto;width:28px;height:28px;border-radius:50%;background:#fff;border:0;cursor:grab}
.${K}tip{font-size:12px;color:var(--ink3);padding:0 4px}
.${K}fbtns{display:flex;gap:10px;padding:14px 16px 8px;position:sticky;bottom:-8px;background:linear-gradient(rgba(28,28,30,0),var(--glass-strong) 30%)}
.${K}wheel{display:flex;height:216px;position:relative;margin:0 16px;-webkit-mask-image:linear-gradient(transparent,#000 30%,#000 70%,transparent);mask-image:linear-gradient(transparent,#000 30%,#000 70%,transparent)}
.${K}wheel::before{content:"";position:absolute;left:0;right:0;top:90px;height:36px;border-radius:8px;background:rgba(118,118,128,.24);pointer-events:none}
.${K}wcol{flex:1;overflow-y:auto;scroll-snap-type:y mandatory;scrollbar-width:none;padding:90px 0;position:relative}
.${K}wcol::-webkit-scrollbar{display:none}
.${K}wcol div{height:36px;line-height:36px;text-align:center;font:400 20px var(--sys);scroll-snap-align:center;cursor:pointer}
.${K}rtabs{position:sticky;top:106px;z-index:10;background:rgba(20,20,24,.35);backdrop-filter:blur(20px) saturate(160%);-webkit-backdrop-filter:blur(20px) saturate(160%);padding:8px 0 10px}
.${K}rlist{padding:4px 16px 0;display:flex;flex-direction:column;gap:12px}
.${K}fly{animation:${K}rise .45s var(--spring) both}
.${K}tcard{border-radius:16px;overflow:hidden;background:var(--elev);cursor:pointer;transition:transform .2s var(--spring)}
.${K}tcard .md{position:relative;height:150px}
.${K}tcard .md img{width:100%;height:100%;object-fit:cover;display:block}
.${K}tcard .md .k{position:absolute;left:12px;top:12px;padding:3px 9px;border-radius:8px;background:rgba(0,0,0,.55);font:600 12px var(--sys)}
.${K}tcard .bd{padding:12px 14px 14px}
.${K}tcard .bd b{display:block;font:700 17px var(--sysd)}
.${K}tcard .bd span{display:block;font-size:13px;color:var(--ink2);margin-top:2px}
.${K}rtags{display:flex;gap:6px;margin-top:8px;flex-wrap:wrap}
.${K}rtags i{font-style:normal;font-size:12px;padding:2px 8px;border-radius:8px;background:rgba(255,255,255,.1);color:var(--ink2)}
.${K}rcard{display:flex;gap:12px;align-items:center;padding:12px;border-radius:16px;background:var(--elev);cursor:pointer;transition:transform .2s var(--spring)}
.${K}rcard:active,.${K}tcard:active,.${K}big:active{transform:scale(.97)}
.${K}rcard .cv{width:72px;height:72px;border-radius:12px;object-fit:cover;flex:0 0 auto;background:var(--raised);display:grid;place-items:center}
.${K}rcard .bd{flex:1;min-width:0}
.${K}rcard .ty{font:600 12px var(--sys);color:var(--ink3)}
.${K}rcard b{display:block;font:600 15px var(--sysd);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.${K}rcard .dt{font-size:12px;color:var(--ink2);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.${K}rcard .ar{opacity:.45}
.${K}big{position:relative;height:190px;border-radius:16px;overflow:hidden;cursor:pointer;transition:transform .2s var(--spring)}
.${K}big img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.${K}big::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 30%,rgba(0,0,0,.8))}
.${K}big .tg{position:absolute;left:12px;top:12px;z-index:1;padding:3px 9px;border-radius:8px;background:rgba(0,0,0,.55);font:600 12px var(--sys)}
.${K}big .bd{position:absolute;left:14px;right:14px;bottom:12px;z-index:1}
.${K}big .bd b{font:700 20px var(--sysd)}
.${K}big .ft{display:flex;justify-content:space-between;align-items:center;margin-top:4px;font-size:12px;color:var(--ink2)}
.${K}big .ft span.btn{background:#000;color:#fff;height:28px;padding:0 14px;font-size:13px}
.${K}pager{display:flex;flex-direction:column;align-items:center;gap:10px;padding:20px 16px 40px}
/* map */
.${K}map{position:absolute;inset:0;overflow:hidden;background:#15171c;cursor:grab}
.${K}map svg.base{position:absolute;left:-20%;top:-10%;width:140%;height:120%;transition:transform .5s var(--ease)}
.${K}mk{position:absolute;transform:translate(-50%,-100%);border:0;background:none;cursor:pointer;padding:0;z-index:2;transition:transform .3s var(--spring)}
.${K}mk span{display:grid;place-items:center;width:38px;height:38px;border-radius:50% 50% 50% 4px;transform:rotate(-45deg);background:#F8F8F8;color:#000;box-shadow:0 6px 14px rgba(0,0,0,.45)}
.${K}mk span svg{transform:rotate(45deg)}
.${K}mk.m span{background:#FF9F0A}
.${K}mk.sel{transform:translate(-50%,-100%) scale(1.25)}
.${K}mk.in{animation:${K}drop .5s var(--spring) both}
@keyframes ${K}drop{from{transform:translate(-50%,-160%);opacity:0}}
.${K}me{position:absolute;left:50%;top:50%;width:18px;height:18px;margin:-9px;border-radius:50%;background:#0A84FF;border:3px solid #fff;box-shadow:0 0 0 0 rgba(10,132,255,.5);animation:${K}pulse 2s infinite;z-index:1}
@keyframes ${K}pulse{70%{box-shadow:0 0 0 22px rgba(10,132,255,0)}}
.${K}mtop{position:absolute;left:0;right:0;top:54px;display:flex;gap:8px;align-items:center;padding:6px 16px;z-index:5}
.${K}mtop .searchf{flex:1;min-width:0;margin:0;height:44px;border-radius:22px;background:var(--glass);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);border:.5px solid var(--glass-edge)}
.${K}cap{position:absolute;left:50%;bottom:44px;transform:translateX(-50%);z-index:5;height:48px;padding:0 20px;border-radius:22px;border:.5px solid var(--glass-edge);background:var(--glass-strong);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);color:var(--ink);font:600 15px var(--sys);display:flex;gap:8px;align-items:center;white-space:nowrap;cursor:pointer;transition:transform .2s var(--spring)}
.${K}cap:active{transform:translateX(-50%) scale(.96)}
.${K}cap.err{color:#FF6961}
.${K}cap .sp{width:14px;height:14px;border-radius:50%;border:2px solid currentColor;border-right-color:transparent;animation:spin .8s linear infinite}
.${K}cap small{color:var(--ink3);font-weight:500}
.${K}loc{position:absolute;right:16px;bottom:104px;z-index:5;width:48px;height:48px;border-radius:22px}
.${K}locerr{position:absolute;left:16px;right:16px;bottom:104px;z-index:6;padding:14px 16px;border-radius:22px;background:var(--glass-strong);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);border:.5px solid var(--glass-edge);display:flex;align-items:center;gap:10px;animation:${K}rise .4s var(--spring) both}
.${K}locerr span{flex:1;font-size:13px}
.${K}moff{position:absolute;left:0;right:0;top:112px;z-index:5}
.${K}act{border-radius:16px;overflow:hidden;background:var(--elev);margin:0 16px}
.${K}act .pic{position:relative;height:168px;background:var(--raised)}
.${K}act .pic img{width:100%;height:100%;object-fit:cover;display:block;cursor:pointer}
.${K}act .pic .cat{position:absolute;left:10px;top:10px}
.${K}act .pic .tg{position:absolute;left:10px;bottom:10px;display:flex;gap:6px}
.${K}act .tx{padding:12px 14px 14px;cursor:pointer}
.${K}act .tx b{display:block;font:700 17px var(--sysd)}
.${K}act .as{display:inline-block;margin-top:4px;font-size:12px;color:#64A8FF}
.${K}act .mr{display:flex;gap:6px;align-items:center;margin-top:8px;font-size:13px;color:var(--ink2)}
.${K}swipe{display:flex;gap:12px;overflow-x:auto;scroll-snap-type:x mandatory;padding:0 16px 8px;scrollbar-width:none}
.${K}swipe::-webkit-scrollbar{display:none}
.${K}swipe>.${K}act{flex:0 0 100%;margin:0;scroll-snap-align:center}
/* lists */
.${K}nrow{display:flex;gap:12px;padding:12px 16px;cursor:pointer;position:relative;align-items:flex-start;transition:background .2s}
.${K}nrow:active{background:rgba(255,255,255,.05)}
.${K}nrow .ic{width:42px;height:42px;border-radius:50%;display:grid;place-items:center;flex:0 0 auto;position:relative}
.${K}nrow .ic img{width:42px;height:42px;border-radius:50%;object-fit:cover}
.${K}nrow .tx{flex:1;min-width:0;border-bottom:.5px solid var(--line);padding-bottom:12px}
.${K}nrow .tx b{font:600 15px var(--sysd)}
.${K}nrow .tx p{margin:3px 0 0;font-size:13px;color:var(--ink2);line-height:1.45}
.${K}nrow .tm{font-size:12px;color:var(--ink3);white-space:nowrap}
.${K}nrow.unread .tx b::before{content:"";display:inline-block;width:8px;height:8px;border-radius:50%;background:var(--link);margin-right:6px;vertical-align:2px}
.${K}nrow .th{width:54px;height:54px;border-radius:8px;object-fit:cover;flex:0 0 auto}
.${K}nrow.gone{animation:${K}out .35s var(--ease) forwards}
@keyframes ${K}out{to{opacity:0;transform:translateX(-40px);height:0;padding:0}}
.${K}idx{position:absolute;right:2px;top:200px;display:flex;flex-direction:column;font:600 12px var(--sys);color:var(--link);z-index:5}
.${K}idx button{background:none;border:0;color:inherit;font:inherit;padding:1px 4px;cursor:pointer}
.${K}ccur{display:flex;align-items:center;gap:10px;margin:0 16px;padding:14px 16px;border-radius:16px;background:var(--elev)}
.${K}ccur b{flex:1;font:600 15px var(--sysd)}
.${K}hot{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;padding:0 16px}
.${K}hot button{height:40px;border-radius:12px;background:rgba(255,255,255,.08);border:.5px solid rgba(255,255,255,.14);color:var(--ink);font:500 15px var(--sys);cursor:pointer;transition:transform .18s var(--spring)}
.${K}hot button.sel{background:#F8F8F8;color:#000;border-color:transparent;font-weight:600}
.${K}hot button:active{transform:scale(.96)}
/* square detail */
.${K}ph{display:flex;align-items:center;gap:10px;padding:4px 16px 0}
.${K}ph .av{width:44px;height:44px;border-radius:50%;object-fit:cover;cursor:pointer}
.${K}ph .md{flex:1;min-width:0}
.${K}ph .md b{display:block;font:600 15px var(--sysd)}
.${K}ph .md span{font-size:12px;color:var(--ink3)}
.${K}gz{height:30px;padding:0 14px;border-radius:16px;background:#fff;color:#000;border:0;font:600 13px var(--sys);cursor:pointer;transition:all .25s var(--spring)}
.${K}gz.on{background:rgba(255,255,255,.12);color:var(--ink2)}
.${K}gz.on::after{content:"已关注"}.${K}gz.on span{display:none}
.${K}pb{padding:6px 16px 0 70px}
.${K}pt{font-size:15px;line-height:1.6;white-space:pre-wrap;word-break:break-word;overflow-wrap:anywhere}
.${K}media{display:flex;gap:8px;overflow-x:auto;margin:12px -16px 0 0;padding-right:16px;scrollbar-width:none;scroll-snap-type:x mandatory}
.${K}media::-webkit-scrollbar{display:none}
.${K}media img{width:240px;height:180px;border-radius:12px;object-fit:cover;flex:0 0 auto;cursor:zoom-in;scroll-snap-align:start}
.${K}media img:only-child{width:100%}
.${K}acts{display:flex;gap:22px;align-items:center;margin:14px 0 6px}
.${K}acts button{display:flex;align-items:center;gap:5px;background:none;border:0;color:var(--ink);font:500 13px var(--sys);cursor:pointer;padding:4px 0;transition:transform .18s var(--spring)}
.${K}acts button:active{transform:scale(.88)}
.${K}acts .like.on{color:#FF375F}.${K}acts .fav.on{color:#FFD60A}
.${K}burst{animation:${K}burst .45s var(--spring)}
@keyframes ${K}burst{40%{transform:scale(1.35)}}
.${K}cl{border-top:.5px solid var(--line);margin-top:10px;padding:6px 0 120px}
.${K}cm{display:flex;gap:10px;padding:12px 16px}
.${K}cm .u{position:relative;flex:0 0 auto}
.${K}cm .u img{width:36px;height:36px;border-radius:50%;object-fit:cover;cursor:pointer}
.${K}cm .u .jia{position:absolute;right:-4px;bottom:-4px;width:18px;height:18px;border-radius:50%;background:#fff;color:#000;border:2px solid #000;display:grid;place-items:center;padding:0;cursor:pointer}
.${K}cm .u .jia.on{display:none}
.${K}cm .c{flex:1;min-width:0}
.${K}cm .hd{display:flex;justify-content:space-between;font-size:13px}
.${K}cm .hd b{font-weight:600}.${K}cm .hd span{color:var(--ink3);font-size:12px}
.${K}cm .d{font-size:15px;line-height:1.5;margin-top:3px;word-break:break-word}
.${K}cm .ln{display:flex;gap:18px;margin-top:6px;align-items:center}
.${K}cm .ln button{background:none;border:0;color:var(--ink3);display:flex;align-items:center;gap:4px;font:13px var(--sys);cursor:pointer;padding:2px 0}
.${K}cm .ln button.on{color:#FF375F}
.${K}cm.del .d{color:var(--ink3);font-style:italic}
.${K}cbar{position:sticky;bottom:0;z-index:15;display:flex;gap:10px;align-items:center;padding:10px 16px 30px;background:linear-gradient(rgba(0,0,0,0),#000 30%)}
.${K}cbar img{width:36px;height:36px;border-radius:50%;object-fit:cover}
.${K}cbar .in{flex:1;display:flex;align-items:center;height:42px;border-radius:22px;background:var(--elev);padding:0 6px 0 16px}
.${K}cbar input{flex:1;min-width:0;background:none;border:0;color:var(--ink);font:15px var(--sys);outline:none}
.${K}cbar .send{height:32px;width:32px;border-radius:16px;border:0;background:var(--link);color:#fff;display:grid;place-items:center;cursor:pointer;opacity:0;transform:scale(.6);transition:all .25s var(--spring)}
.${K}cbar .in.has .send{opacity:1;transform:none}
.${K}cbar .in.busy input{color:var(--ink3)}
.${K}playcard{margin-top:12px;border-radius:16px;overflow:hidden;background:var(--elev);cursor:pointer}
.${K}playcard .im{height:160px;position:relative}
.${K}playcard .im img{width:100%;height:100%;object-fit:cover}
.${K}playcard .bd{padding:12px 14px;display:flex;align-items:center;gap:10px}
.${K}playcard .bd div{flex:1}
.${K}viewer{position:relative;height:520px;margin:0 8px;border-radius:22px;overflow:hidden;background:#000}
.${K}viewer img{width:100%;height:100%;object-fit:contain}
/* favourites */
.${K}fav{position:relative;height:196px;margin:0 16px 14px;border-radius:16px;overflow:hidden;animation:${K}rise .45s var(--spring) both}
.${K}fav>img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;cursor:pointer}
.${K}fav .sc{position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 40%,rgba(0,0,0,.78));pointer-events:none}
.${K}fav .bd{position:absolute;left:16px;right:110px;bottom:14px;pointer-events:none}
.${K}fav .bd b{display:block;font:700 20px var(--sysd)}.${K}fav .bd span{font-size:12px;color:var(--ink2)}
.${K}fav .ac{position:absolute;right:12px;bottom:12px;display:flex;gap:8px}
.${K}fav .ac .glass-btn{width:40px;min-width:40px;height:40px}
.${K}fav .ac .glass-btn.liked{color:#FF375F}
.${K}fav.gone,.${K}post.gone{animation:${K}out .35s var(--ease) forwards}
.${K}note{display:inline-block;margin:0 16px 10px;font-size:13px;color:var(--ink3);background:none;border:0;cursor:pointer;padding:0}
.${K}post{margin:0 16px 12px;padding:14px;border-radius:16px;background:var(--elev);cursor:pointer;animation:${K}rise .45s var(--spring) both}
.${K}post .hd{display:flex;align-items:center;gap:10px}
.${K}post .hd img{width:34px;height:34px;border-radius:50%;object-fit:cover}
.${K}post .hd b{flex:1;font:600 15px var(--sysd)}
.${K}post p{margin:10px 0;font-size:15px;line-height:1.55}
.${K}post .pic{height:150px;border-radius:12px;background:center/cover var(--raised)}
.${K}post .ln{display:flex;gap:22px;margin-top:10px}
.${K}post .ln button{background:none;border:0;color:var(--ink2);display:flex;gap:5px;align-items:center;font:13px var(--sys);cursor:pointer;padding:0}
.${K}post .ln button.on{color:#FF375F}
.${K}post .ln .sh{margin-left:auto}
.${K}refresh{display:flex;justify-content:center;padding:4px 0 10px}
.${K}refresh span{display:flex;gap:6px;align-items:center;font-size:12px;color:var(--ink2);padding:5px 12px;border-radius:100px;background:var(--elev)}
.${K}refresh span::before{content:"";width:10px;height:10px;border-radius:50%;border:2px solid currentColor;border-right-color:transparent;animation:spin .8s linear infinite}
/* activity list + intro */
.${K}oe{margin:0 16px 14px;border-radius:16px;overflow:hidden;background:var(--elev);cursor:pointer;animation:${K}rise .45s var(--spring) both;transition:transform .2s var(--spring)}
.${K}oe:active{transform:scale(.97)}
.${K}oe .cv{height:172px;background:center/cover var(--raised);display:grid;place-items:center;color:var(--ink3)}
.${K}oe .bd{padding:12px 14px 14px}
.${K}oe .tr{display:flex;justify-content:space-between;align-items:center;gap:8px}
.${K}oe .tr b{font:700 17px var(--sysd)}
.${K}oe .sub{font-size:13px;color:var(--ink2);margin-top:2px}
.${K}oe .mt{font-size:12px;color:var(--ink3);margin-top:8px}
.${K}oe .pg{display:flex;align-items:center;gap:8px;margin-top:8px;font-size:12px;color:var(--ink2)}
.${K}oe .pg .b{flex:1;height:4px;border-radius:2px;background:rgba(255,255,255,.12);overflow:hidden}
.${K}oe .pg .b i{display:block;height:100%;background:var(--green);border-radius:2px;animation:${K}growx 1s var(--ease) both}
@keyframes ${K}growx{from{width:0!important}}
.${K}sum{display:flex;justify-content:space-between;align-items:center;margin:4px 16px 12px;font-size:13px;color:var(--ink3)}
.${K}sum button{background:none;border:0;color:var(--ink2);font-size:13px;display:flex;align-items:center;gap:2px;cursor:pointer}
.${K}hero{position:relative;height:420px;margin-top:-106px}
.${K}hero .t{position:absolute;left:22px;right:22px;bottom:28px;z-index:2}
.${K}hero .t .lead{font:800 28px/1.25 var(--sysd);margin:12px 0 8px}
.${K}hero .t p{margin:0;font-size:15px;line-height:1.7;color:rgba(255,255,255,.85)}
.${K}steps{margin:0 16px;display:flex;flex-direction:column;gap:0}
.${K}step{display:flex;gap:14px;padding:12px 0;cursor:pointer}
.${K}step .n{width:30px;height:30px;border-radius:50%;background:var(--raised);display:grid;place-items:center;font:700 13px var(--sysd);flex:0 0 auto;position:relative}
.${K}step:not(:last-child) .n::after{content:"";position:absolute;top:34px;left:14px;width:2px;height:30px;background:var(--raised)}
.${K}step.done .n{background:var(--green);color:#000}
.${K}step.cur .n{background:#F8F8F8;color:#000}
.${K}step b{display:block;font:600 15px var(--sysd)}.${K}step span{font-size:13px;color:var(--ink2)}
.${K}ben{display:grid;grid-template-columns:1fr 1fr;gap:10px;margin:0 16px}
.${K}ben div{padding:14px;border-radius:16px;background:var(--elev);cursor:pointer;transition:transform .2s var(--spring)}
.${K}ben div:active{transform:scale(.96)}
.${K}ben b{display:block;margin:8px 0 2px;font:600 15px var(--sysd)}.${K}ben span{font-size:12px;color:var(--ink2);line-height:1.45;display:block}
.${K}faq summary{list-style:none;cursor:pointer;display:flex;justify-content:space-between;align-items:center;padding:14px 16px;font:500 15px var(--sys)}
.${K}faq summary::-webkit-details-marker{display:none}
.${K}faq summary svg{transition:transform .3s var(--spring)}
.${K}faq details[open] summary svg{transform:rotate(90deg)}
.${K}faq details+details{border-top:.5px solid var(--line)}
.${K}faq p{margin:0;padding:0 16px 14px;font-size:13px;color:var(--ink2);line-height:1.6}
.${K}stcard{margin:0 16px;padding:18px;border-radius:22px;background:var(--elev);display:flex;flex-direction:column;gap:6px;animation:${K}rise .45s var(--spring) both}
.${K}stcard b{font:700 20px var(--sysd)}
.${K}cta{position:sticky;bottom:0;padding:12px 16px 30px;background:linear-gradient(rgba(0,0,0,0),#000 35%);z-index:10;display:flex;flex-direction:column;gap:8px;align-items:center}
.${K}cta .btn:not(.small):not(.link){height:52px!important;min-height:52px;border-radius:100px!important;font:600 15px var(--sys)!important;padding-top:0;padding-bottom:0}
@media (prefers-reduced-motion: reduce){
  [class*="${K}"],[class*="${K}"]::before,[class*="${K}"]::after,[class*="${K}"] *{animation:none!important;transition:none!important}
}`;
  const st = document.createElement('style');
  st.id = K + 'style';
  st.textContent = css;
  document.head.appendChild(st);

  /* ---------------- shared render helpers ---------------- */
  const H = (P.hs = {});
  H.K = K;
  H.data = hs;
  H.attrs = P.ui.attrs;
  /* fake map: streets, the river and a park, drawn in SVG (no tiles, no network) */
  H.mapSvg = () => `<svg class="base" viewBox="0 0 560 1050" preserveAspectRatio="xMidYMid slice" aria-hidden="true">
    <rect width="560" height="1050" fill="#16181d"/>
    <path d="M0 330 C120 300 210 360 300 330 S470 260 560 300 L560 340 C470 300 400 380 300 372 S120 340 0 372z" fill="#1d3550"/>
    <path d="M410 0 C400 160 430 330 470 520 S520 860 500 1050 L540 1050 C560 860 510 680 500 520 S440 160 450 0z" fill="#1d3550"/>
    <ellipse cx="170" cy="620" rx="70" ry="48" fill="#1c2d22"/><ellipse cx="350" cy="820" rx="52" ry="36" fill="#1c2d22"/>
    <g stroke="#2a2d34" stroke-width="10" fill="none" stroke-linecap="round">
      <path d="M0 160H560M0 480H560M0 700H560M0 900H560M120 0V1050M260 0V1050M380 0V1050"/>
      <path d="M0 260 L560 600M60 1050 L520 0"/>
    </g>
    <g stroke="#3a3e47" stroke-width="16" fill="none" stroke-linecap="round"><path d="M0 560 C180 540 300 600 560 520"/><path d="M200 0 C220 300 180 700 240 1050"/></g>
    <g fill="#6d717b" font-size="13" font-family="PingFang SC,sans-serif">
      <text x="300" y="320">苏州河</text><text x="440" y="470" transform="rotate(80 440 470)">黄浦江</text>
      <text x="130" y="660">复兴公园</text><text x="40" y="550">延安中路</text><text x="270" y="150">北京西路</text><text x="390" y="690">人民路</text><text x="128" y="890">淮海中路</text>
    </g></svg>`;
  H.actItem = (it) => `<div class="${K}act">
      <div class="pic"><img src="${it.img}" alt="${esc(it.name)}"${H.attrs({ push: it.merchant ? 'poi-detail' : 'activity-detail', params: { id: it.id } })}><span class="cat chip">${esc(it.label)}</span><div class="tg">${it.tags.map((t) => `<span class="chip">${esc(t)}</span>`).join('')}</div></div>
      <div class="tx"${H.attrs({ push: it.merchant ? 'poi-detail' : 'activity-detail', params: { id: it.id } })}><b>${esc(it.name)}</b>${it.topicId ? `<span class="as">关联主题路线</span>` : ''}
        <div class="mr" data-hs="addr" data-name="${esc(it.name)}" data-addr="${esc(it.address)}" style="cursor:pointer">${P.icon('pin', 14)}<span>${esc(it.address || '位置暂未提供')}</span></div>
        <div class="mr">${P.icon('clock', 14)}<span>${esc(it.start)} - ${esc(it.end)}</span></div></div></div>`;
  H.feedItem = (t, kind, i) => {
    const target = kind === 'a' ? { push: 'activity-detail', params: { id: t.id } } : { push: 'topic-detail', params: { id: t.id } };
    return `<div class="${K}fitem" style="animation-delay:${Math.min(i || 0, 5) * 50}ms"><div class="${K}fcard"${H.attrs(target)}><img src="${t.img}" alt="" loading="lazy"><div class="l"><div class="e">${esc(t.eyebrow)}</div><div class="t">${esc(t.name)}</div><div>${t.tags.map((g) => `<span class="${K}tag">${esc(g)}</span>`).join('')}</div></div></div>
      <div class="${K}status"><div class="${K}srow"${H.attrs(target)}><span class="k">价格</span><span class="v price">${t.price ? '¥' + t.price + ' 起' : '免费'}</span></div><div class="${K}srow"${H.attrs(target)}><span class="k">时间</span><span class="v">${esc(t.time)}</span></div><div class="${K}srow" data-hs="addr" data-name="${esc(t.name)}" data-addr="${esc(t.place)}" aria-label="在地图中打开 ${esc(t.place)}"><span class="k">地点</span><span class="v">${esc(t.place)} ${P.icon('chev', 11)}</span></div></div></div>`;
  };

  /* ---------------- app-wide sheets of this lane ---------------- */
  const f = hs.filter;
  const check = P.icon('check', 18);
  H.filterSheet = (merchantFields) => {
    const pct = (v) => (v / 500) * 100;
    const dOpt = (v, t) => `<button class="${K}opt" data-hs="fdate" data-v="${v}" data-m="${merchantFields ? 1 : 0}"><span>${t}</span>${f.date === v ? check : ''}</button>`;
    // AUDIT-5 P1-8: one confirm only — the 重置 / 搜索 pills at the bottom; the header carries just the ✕ (no ✓)
    return `${P.ui.sheetHead ? P.ui.sheetHead('筛选', false) : '<h4>筛选</h4>'}<div class="${K}fl">
      ${merchantFields ? `<div class="dt">商家发现</div><div><button class="${K}opt" data-hs="mcat"><span>${esc(f.mcat || '全部品类')}</span>${P.icon('chev', 14)}</button><input class="${K}opt" style="cursor:text" placeholder="探索标签" value="${esc(f.tag)}" data-hs-in="tag" aria-label="探索标签"><input class="${K}opt" style="cursor:text" placeholder="城市角色" value="${esc(f.role)}" data-hs-in="role" aria-label="城市角色"></div>` : ''}
      <div class="dt">日期</div><div>${dOpt('1', '今天')}${dOpt('2', '明天')}${dOpt('3', '选择日期')}</div>
      ${f.date === '3' ? `<div class="${K}dr">${P.icon('calendar', 18)}<button class="${f.start === '开始日期' ? 'ph' : ''}" data-hs="date" data-field="start" data-m="${merchantFields ? 1 : 0}">${esc(f.start)}</button><span>-</span><button class="${f.end === '结束日期' ? 'ph' : ''}" data-hs="date" data-field="end" data-m="${merchantFields ? 1 : 0}">${esc(f.end)}</button></div>` : ''}
      <div class="dt">价格</div>
      <div class="${K}price"><label>最低区间<input inputmode="numeric" value="${f.min}" data-hs-in="min" aria-label="最低价格"></label><label>最高区间<input inputmode="numeric" value="${f.max}" data-hs-in="max" aria-label="最高价格"></label></div>
      <div class="${K}slider"><div class="tr"></div><div class="rg" style="left:${pct(f.min)}%;right:${100 - pct(f.max)}%"></div><input type="range" min="0" max="500" step="10" value="${f.min}" data-hs-in="rmin" aria-label="最低价格滑块"><input type="range" min="0" max="500" step="10" value="${f.max}" data-hs-in="rmax" aria-label="最高价格滑块"></div>
      <div class="${K}tip" data-hs-tip>价格区间：¥${f.min} - ¥${f.max}</div>
      <div class="dt">排序</div><div><button class="${K}opt" data-hs="fsort"><span>最近</span>${f.sort === '1' ? check : ''}</button></div>
    </div><div class="${K}fbtns"><button class="btn secondary" data-hs="freset" data-m="${merchantFields ? 1 : 0}">重置</button><button class="btn primary" data-hs="fgo" data-m="${merchantFields ? 1 : 0}">搜索</button></div>`;
  };
  const wheelCol = (arr, sel, unit, key) => `<div class="${K}wcol" data-wheel="${key}">${arr.map((v) => `<div data-v="${v}"${v === sel ? ' data-sel' : ''}>${v}${unit}</div>`).join('')}</div>`;
  P.sheets['hs-filter'] = () => ({ html: H.filterSheet(false), full: true });
  P.sheets['hs-filter-map'] = () => ({ html: H.filterSheet(true), full: true });
  P.sheets['hs-date'] = () => {
    const field = H.dateField || 'start';
    const range = (a, b) => Array.from({ length: b - a + 1 }, (_, i) => a + i);
    return `<div class="between" style="padding:0 16px 8px"><button class="link" data-hs="dateback" style="color:var(--ink2)">取消</button><b style="font:600 17px var(--sysd)">${field === 'start' ? '开始日期' : '结束日期'}</b><button class="link" data-hs="dateok" style="font-weight:600">确定</button></div>
      <div class="${K}wheel">${wheelCol(range(2026, 2027), 2026, '年', 'y')}${wheelCol(range(1, 12), 12, '月', 'm')}${wheelCol(range(1, 31), field === 'start' ? 12 : 14, '日', 'd')}</div><div style="height:24px"></div>`;
  };
  P.sheets['hs-mcat'] = () => `<h4>选择品类</h4><div class="group" style="margin-bottom:16px">${['全部品类', '咖啡', '餐饮', '书店', '文创', '酒吧', '展览'].map((c) => `<div class="cell" data-hs="mcatpick" data-v="${c}"><div class="tx"><b>${c}</b></div>${(f.mcat || '全部品类') === c ? `<span style="color:var(--link)">${check}</span>` : ''}</div>`).join('')}</div>`;
  P.sheets['hs-addr'] = () => {
    const a = H.addr || { name: '', addr: '' };
    return `<h4>${esc(a.name)}</h4><div class="pad gap12" style="padding-bottom:16px"><div class="${K}map" style="position:relative;height:180px;border-radius:16px">${H.mapSvg()}<span class="${K}mk" style="left:50%;top:58%"><span>${P.icon('pin', 18)}</span></span></div>
      <div class="small muted">${P.icon('pin', 13)} ${esc(a.addr)}</div>
      <div class="group" style="margin:0">${P.ui.cell({ icon: 'map', title: '苹果地图', on: { toast: '正在打开苹果地图' } })}${P.ui.cell({ icon: 'route', title: '高德地图', on: { toast: '正在打开高德地图' } })}${P.ui.cell({ icon: 'compass', title: '腾讯地图', on: { toast: '正在打开腾讯地图' } })}${P.ui.cell({ icon: 'copy', title: '复制地址', on: { toast: '地址已复制' } })}</div></div>`;
  };

  /* ---------------- delegated behaviour ---------------- */
  const phone = document.getElementById('phone');
  const sheetEl = document.getElementById('sheet');
  const reopen = (name, delay) => setTimeout(() => P.openSheet(name, true), delay || 0);
  const filterName = (el) => (el && el.dataset.m === '1' ? 'hs-filter-map' : 'hs-filter');
  H.acts = {
    addr: (el) => { H.addr = { name: el.dataset.name, addr: el.dataset.addr }; P.openSheet('hs-addr'); },
    fdate: (el) => { f.date = f.date === el.dataset.v ? '' : el.dataset.v; reopen(filterName(el)); },
    fsort: () => { f.sort = f.sort === '1' ? '' : '1'; reopen(H.lastFilter || 'hs-filter'); },
    date: (el) => { H.dateField = el.dataset.field; H.lastFilter = filterName(el); P.closeOverlays(); setTimeout(() => P.openSheet('hs-date'), 320); },
    dateback: () => { P.closeOverlays(); reopen(H.lastFilter || 'hs-filter', 320); },
    dateok: () => {
      const val = (k) => { const col = sheetEl.querySelector(`[data-wheel="${k}"]`); const items = [...col.children]; const i = Math.round(col.scrollTop / 36); return items[Math.max(0, Math.min(items.length - 1, i))].dataset.v; };
      const s = `${val('y')}-${String(val('m')).padStart(2, '0')}-${String(val('d')).padStart(2, '0')}`;
      if (H.dateField === 'start') f.start = s; else f.end = s;
      P.closeOverlays(); reopen(H.lastFilter || 'hs-filter', 320);
    },
    freset: (el) => { Object.assign(f, { date: '', start: '开始日期', end: '结束日期', min: 0, max: 500, sort: '1', mcat: '', tag: '', role: '' }); P.toast('已重置筛选'); reopen(filterName(el)); },
    fgo: (el) => {
      P.closeOverlays();
      const label = [f.date === '1' ? '今天' : f.date === '2' ? '明天' : f.date === '3' ? '自选日期' : '', `¥${f.min}-${f.max}`].filter(Boolean).join(' · ');
      if (el.dataset.m === '1') { P.toast('已筛选：' + label); setTimeout(() => { P.nav.setState('loading'); setTimeout(() => P.nav.setState('normal'), 800); }, 200); }
      else P.nav.push('search-results', { keyword: H.lastKeyword || '', filter: label, auto: true }, 'loading');
    },
    // a submit button inside a sheet: spinner, then close the sheet and run the follow-up (framework busy keeps sheets open)
    submit: (el) => {
      if (el.classList.contains('busy')) return;
      const then = JSON.parse(el.dataset.then || '{}'); el.classList.add('busy'); el.dataset.label = el.innerHTML; el.innerHTML = '';
      setTimeout(() => {
        P.closeOverlays(); el.classList.remove('busy'); el.innerHTML = el.dataset.label;
        if (then.state) P.nav.setState(then.state);
        if (then.push) P.nav.push(then.push, then.params || {}, then.pstate || 'normal');
        if (then.toast) P.toast(then.toast);
      }, 900);
    },
    mcat: () => { P.closeOverlays(); setTimeout(() => P.openSheet('hs-mcat'), 320); },
    mcatpick: (el) => { f.mcat = el.dataset.v === '全部品类' ? '' : el.dataset.v; P.closeOverlays(); reopen('hs-filter-map', 320); },
  };
  document.addEventListener('click', (e) => {
    if (!phone.contains(e.target)) return;
    const el = e.target.closest('[data-hs]');
    if (!el) return;
    const fn = H.acts[el.dataset.hs];
    if (!fn) return;
    e.preventDefault(); e.stopPropagation();
    if (el.dataset.hs === 'fsort') H.lastFilter = sheetEl.querySelector('[data-hs="mcat"]') ? 'hs-filter-map' : 'hs-filter';
    fn(el, e);
  }, true); // capture: runs before the framework's bubbling handler, so nested data-hs wins over an outer data-push
  document.addEventListener('input', (e) => {
    const el = e.target.closest && e.target.closest('[data-hs-in]');
    if (!el || !phone.contains(el)) return;
    const k = el.dataset.hsIn;
    const num = (v) => Math.max(0, Math.min(500, parseInt(v, 10) || 0));
    if (k === 'tag' || k === 'role') { f[k] = el.value; return; }
    if (k === 'rmin') f.min = Math.min(num(el.value), f.max - 10);
    if (k === 'rmax') f.max = Math.max(num(el.value), f.min + 10);
    if (k === 'min') f.min = Math.min(num(el.value), f.max);
    if (k === 'max') f.max = Math.max(num(el.value), f.min);
    const box = el.closest('.sheet') || document;
    const rg = box.querySelector(`.${K}slider .rg`);
    if (rg) { rg.style.left = (f.min / 5) + '%'; rg.style.right = (100 - f.max / 5) + '%'; }
    if (k === 'rmin' || k === 'rmax') { el.value = k === 'rmin' ? f.min : f.max; const mi = box.querySelector('[data-hs-in="min"]'); const ma = box.querySelector('[data-hs-in="max"]'); if (mi) mi.value = f.min; if (ma) ma.value = f.max; }
    else { const a = box.querySelector('[data-hs-in="rmin"]'); const b = box.querySelector('[data-hs-in="rmax"]'); if (a) a.value = f.min; if (b) b.value = f.max; }
    const tip = box.querySelector('[data-hs-tip]'); if (tip) tip.textContent = `价格区间：¥${f.min} - ¥${f.max}`;
  });
  /* date wheel: scroll the preselected rows into place and let a tap select a row */
  new MutationObserver(() => {
    sheetEl.querySelectorAll(`.${K}wcol`).forEach((col) => {
      if (col.dataset.ready) return; col.dataset.ready = '1';
      const sel = col.querySelector('[data-sel]');
      if (sel) col.scrollTop = [...col.children].indexOf(sel) * 36;
      col.addEventListener('click', (e) => { const d = e.target.closest('[data-v]'); if (d) col.scrollTo({ top: [...col.children].indexOf(d) * 36, behavior: 'smooth' }); });
    });
  }).observe(sheetEl, { childList: true });
})(window.Proto);
