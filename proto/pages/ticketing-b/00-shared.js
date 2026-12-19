/* ticketing-b shared: lane CSS (injected <style>, every class prefixed .ticketing-b-), extra icons, sample data,
   a deterministic QR drawer and a delegated [data-tb] action bus (works inside sheets / dialogs / action sheets too,
   because the framework copies every `then` key onto the OK button as data-*). Loaded first (00-) in this folder. */
(function (P) {
  const B = (P.ticketingB = P.ticketingB || {});
  const img = (n) => 'assets/' + n;

  /* ---------- state labels this lane adds ---------- */
  Object.assign(P.stateNames, {
    'qr-error': '出码失败', 'focus-missing': '凭证未定位', flipped: '已翻面', refunding: '退款中', refunded: '退款成功',
    'in-progress': '进行中', 'non-refundable': '不可退款', manual: '人工售后', used: '已核销', 'not-mine': '非本人',
    'missing-param': '缺少参数', 'poll-error': '状态未更新', 'cancel-pending': '撤回待确认', issued: '已开具',
    paused: '退款核对中', cancelled: '已撤回', max: '超出上限', 'no-title': '无抬头', edit: '编辑', landscape: '横屏',
    'more-error': '更多失败', free: '免费单', unknown: '结果未确认',
  });

  /* ---------- icons ---------- */
  Object.assign(P.icons, {
    'tb-sun': '<circle cx="12" cy="12" r="4.2" fill="currentColor"/><path stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M12 2.5v2.2M12 19.3v2.2M2.5 12h2.2M19.3 12h2.2M5.3 5.3l1.6 1.6M17.1 17.1l1.6 1.6M5.3 18.7l1.6-1.6M17.1 6.9l1.6-1.6"/>',
    'tb-rotate': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M20 12a8 8 0 1 1-2.4-5.7M20 4v4.5h-4.5"/>',
    'tb-copy': '<rect x="8" y="8" width="12" height="12" rx="2.5" fill="none" stroke="currentColor" stroke-width="2"/><path fill="none" stroke="currentColor" stroke-width="2" d="M16 8V5.5A1.5 1.5 0 0 0 14.5 4h-9A1.5 1.5 0 0 0 4 5.5v9A1.5 1.5 0 0 0 5.5 16H8"/>',
    'tb-refresh': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M4 12a8 8 0 0 1 13.7-5.6L20 8.5M20 4v4.5h-4.5M20 12a8 8 0 0 1-13.7 5.6L4 15.5M4 20v-4.5h4.5"/>',
    'tb-go': '<path fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" d="M7 17 17 7M9 7h8v8"/>',
    'tb-card': '<rect x="2.5" y="5" width="19" height="14" rx="2.5" fill="none" stroke="currentColor" stroke-width="2"/><path stroke="currentColor" stroke-width="2.4" d="M2.5 9.5h19"/><path stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M6 15h4"/>',
    'tb-doc': '<path fill="currentColor" d="M6 2.5h8l5 5V20a1.5 1.5 0 0 1-1.5 1.5h-11A1.5 1.5 0 0 1 5 20V4a1.5 1.5 0 0 1 1-1.5m2 9v2h8v-2zm0 4v2h5v-2z"/>',
    'tb-coin': '<circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="2"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M9 8l3 4 3-4M12 12v5M9 13h6"/>',
    'tb-wallet': '<path fill="currentColor" d="M4 6.5A2.5 2.5 0 0 1 6.5 4H18v3h1.5A1.5 1.5 0 0 1 21 8.5v10a1.5 1.5 0 0 1-1.5 1.5h-13A2.5 2.5 0 0 1 4 17.5zM6.5 6a.5.5 0 0 0 0 1H16V6zM16 12.5a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3"/>',
    'tb-radio': '<circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="1.8"/>',
    'tb-radio-on': '<circle cx="12" cy="12" r="10" fill="currentColor"/><path fill="none" stroke="#000" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" d="m7.5 12.3 3 3 6-6.3"/>',
    'tb-shop': '<path fill="currentColor" d="M4 4h16l1.5 5a3 3 0 0 1-5.2 2 3 3 0 0 1-4.3.2A3 3 0 0 1 7.7 11a3 3 0 0 1-5.2-2zM5 13.2a4.6 4.6 0 0 0 2.7-.4 4.6 4.6 0 0 0 4.3.3 4.6 4.6 0 0 0 4.3-.3 4.6 4.6 0 0 0 2.7.4V20H5z"/>',
  });

  /* ---------- sample data (lane-local; extends Proto.data, never edits data.js) ---------- */
  B.tickets = [
    { id: 'w1', kind: 'topic', title: '圣诞颂歌', type: '城市定向', color: '#E8C66A', sub: '城市定向 · 剩 16 天', tag: '已通关', completed: true, img: img('gameplay/cover-9914601.jpg'), order: 'c96' },
    { id: 'w2', kind: 'topic', title: '街头寻味猎人', type: '自由探索', color: '#7CF0A0', sub: '自由探索 · 剩 12 天 · 已核销 2/5 家', tag: '', expiry: '12 天内过期', img: img('flavor-tour.jpg'), order: 'o2' },
    { id: 'w3', kind: 'topic', title: '苏州河胶片计划', type: '城市定向', color: '#E8C66A', sub: '城市定向 · 剩 30 天 · 1 大 1 小同享', tag: '未通关', expiry: '30 天内过期', img: img('shanghai-slice.jpg'), team: { title: '胶片二人组', n: '2/4' }, order: 'o3' },
    { id: 'w4', kind: 'topic', title: '中年的一天', type: '城市定向', color: '#E8C66A', sub: '城市定向 · 剩 45 天', tag: '已通关', completed: true, img: img('midlife-day.jpg'), order: 'o5' },
    { id: 'w5', kind: 'seat', title: '城市相机漫步', type: '同伴席位', color: '#5AA9FF', sub: '同伴席位 · 剩 3 天 · 阿柚 赠送', tag: '', expiry: '3 天内过期', img: '', noGame: true, order: 'o7' },
    { id: 'w6', kind: 'topic', title: '高温末日逃生', type: '城市定向', color: '#E8C66A', sub: '城市定向', tag: '退款中', locked: true, img: img('heat-escape.jpg'), order: 'o4' },
    { id: 'w7', kind: 'activity', title: '寻宝猎人', type: '场次', color: '#E8B86B', sub: '场次', tag: '12月20日开始', locked: true, img: img('treasure-hunter.jpg'), order: 'o8' },
  ];

  B.orderStatus = {
    pending_payment: { text: '待支付', tone: 'warn', title: '还没付款', sub: '请在 15 分钟内完成支付，超时订单将自动关闭' },
    not_started: { text: '未开始', tone: 'info', title: '还没开场', sub: '开场前在票夹出示入场码即可入场' },
    in_progress: { text: '进行中', tone: 'ok', title: '正在进行', sub: '已首次扫码，祝你玩得开心' },
    completed: { text: '已完成', tone: 'body', title: '已经完成', sub: '感谢参与，图鉴与通关奖励已发放' },
    refunding: { text: '退款中', tone: 'warn', title: '退款申请已提交', sub: '平台审核通过后原路退回，预计 1–3 个工作日到账' },
    refunded: { text: '退款成功', tone: 'ok', title: '退款成功', sub: '现金已原路退回微信，积分已返还到账户' },
    cancelled: { text: '已取消', tone: 'mute', title: '订单已取消', sub: '名额已释放，需要时请重新报名' },
    non_refundable: { text: '不可退款', tone: 'mute', title: '不可退款', sub: '已过退款截止时间（开场前 24 小时），如有问题请联系客服' },
    manual_refund: { text: '人工售后', tone: 'mute', title: '售后处理进度', sub: '客服正在核对，处理结果会通过站内消息通知你' },
  };
  B.orders = [
    { id: 'o1', title: '外滩夜行', mode: '城市定向', img: img('fe-night.jpg'), when: '12.12 19:30 – 21:30', addr: '外滩老码头 · 中山东二路 22 号', status: 'not_started', price: 68, qty: 2, points: 1000, pointYuan: 10, no: 'CY202612101930120', ticket: '成人票', org: '外滩夜行俱乐部', team: true },
    { id: 'o2', title: '街头寻味猎人', mode: '自由探索', img: img('flavor-tour.jpg'), when: '12.14 10:00 – 12.26 23:59', addr: '', status: 'pending_payment', price: 39, qty: 1, points: 0, pointYuan: 0, no: 'CY202612110812551', ticket: '单人票', org: '城瘾官方' },
    { id: 'o3', title: '苏州河胶片计划', mode: '城市定向', img: img('shanghai-slice.jpg'), when: '12.09 09:00 – 01.09 23:59', addr: '苏州河 · 四行仓库', status: 'in_progress', price: 49, qty: 2, points: 0, pointYuan: 0, no: 'CY202612090911032', ticket: '亲子票（1 大 1 小）', org: '苏州河摄影社' },
    { id: 'o4', title: '高温末日逃生', mode: '城市定向', img: img('heat-escape.jpg'), when: '12.20 14:00 – 18:00', addr: '浦东 · 世纪大道 100 号', status: 'refunding', price: 59, qty: 1, points: 0, pointYuan: 0, no: 'CY202611211402118', ticket: '成人票', org: '城瘾官方', reason: '行程有变，去不了了' },
    { id: 'o5', title: '中年的一天', mode: '城市定向', img: img('midlife-day.jpg'), when: '12.02 13:00 – 16:00', addr: '徐汇 · 武康路 393 号', status: 'completed', price: 39, qty: 1, points: 0, pointYuan: 0, no: 'CY202612021300087', ticket: '成人票', org: '城瘾官方' },
    { id: 'o6', title: '反预制人生实验', mode: '自由探索', img: img('treasure-hunter.jpg'), when: '11.18 10:00 – 11.30 23:59', addr: '', status: 'refunded', price: 29, qty: 1, points: 300, pointYuan: 3, no: 'CY202611181000776', ticket: '单人票', org: '城瘾官方', reason: '买错场次或票种' },
    { id: 'o7', title: '城市相机漫步', mode: '活动', img: img('city-camera.jpg'), when: '12.13 14:00 – 16:00', addr: '武康路 · 武康大楼', status: 'not_started', price: 0, qty: 1, points: 0, pointYuan: 0, no: 'CY202612081400213', ticket: '免费票', org: '苏州河摄影社', free: true },
    { id: 'o8', title: '寻宝猎人', mode: '城市定向', img: img('treasure-hunter.jpg'), when: '12.20 10:00 – 12:30', addr: '豫园 · 九曲桥', status: 'non_refundable', price: 88, qty: 1, points: 0, pointYuan: 0, no: 'CY202612051000654', ticket: '成人票', org: '寻味城市小队' },
    { id: 'o9', title: '外滩夜行', mode: '城市定向', img: img('fe-night.jpg'), when: '11.28 19:30 – 21:30', addr: '外滩老码头 · 中山东二路 22 号', status: 'manual_refund', price: 68, qty: 1, points: 0, pointYuan: 0, no: 'CY202611281930441', ticket: '成人票', org: '外滩夜行俱乐部' },
  ];
  B.order = (id) => B.orders.find((o) => o.id === id) || B.orders[0];
  B.money = (n) => '¥' + Number(n || 0).toFixed(2);
  B.money0 = (n) => '¥' + (Number(n) % 1 ? Number(n).toFixed(2) : Number(n));
  B.paid = (o) => o.price * o.qty;

  B.coupons = [
    { id: 'q1', name: '到店立减10元', status: 0, desc: '满 50 元可用 · 限堂食，不与其他优惠同享', shop: '老码头咖啡 · 中山东二路 579 号', date: '有效期至 12月31日', merchant: '老码头咖啡' },
    { id: 'q2', name: '第二杯半价', status: 0, notStarted: true, desc: '任意饮品第二杯半价', shop: '苏州河胶片咖啡 · 光复路 1 号', date: '12月15日 10:00 · 有效期至 1月15日', merchant: '苏州河胶片咖啡' },
    { id: 'q3', name: '免费观景票', status: 1, desc: '外白渡桥观景台单人票一张', shop: '外白渡桥观景台 · 黄浦路 2 号', date: '有效期至 12月20日', used: '12月9日 20:41 已核销', merchant: '外白渡桥观景台' },
    { id: 'q4', name: '外滩夜行 8 折券', status: 2, desc: '报名外滩夜行任意场次可用', shop: '', date: '有效期至 12月1日', merchant: '外滩夜行俱乐部' },
    { id: 'q5', name: '胶片冲洗 9 折', status: 3, desc: '彩色负片冲扫', shop: '暗房 35 · 长乐路 88 号', date: '该券已被平台手动失效', merchant: '暗房 35' },
  ];
  B.couponStatus = ['待使用', '已使用', '已过期', '已失效'];

  B.titles = [
    { id: 'h1', type: 'COMPANY', name: '上海城瘾文化科技有限公司', taxNo: '91310115MA1K4C2X3X', masked: '9131********2X3X', def: true },
    { id: 'h2', type: 'PERSONAL', name: '探索者', def: false },
  ];
  B.titleLine = (t) => [t.type === 'COMPANY' ? '单位' : '个人', t.masked, t.def ? '默认' : ''].filter(Boolean).join(' · ');
  B.invoices = [
    { id: 'i1', status: 'SUBMITTED', key: 'ing', title: 'h1', created: '12月10日 20:14', issuer: '外滩夜行俱乐部', orders: [{ t: '外滩夜行 · 成人票', a: 136 }], total: 136 },
    { id: 'i2', status: 'ISSUED', key: 'issued', title: 'h1', created: '12月2日 18:30', issuer: '城瘾官方', orders: [{ t: '中年的一天 · 成人票', a: 39 }, { t: '街头寻味猎人 · 单人票', a: 39 }], total: 78, invoiceNo: '26312000000041183572', issued: '12月3日 10:22' },
    { id: 'i3', status: 'REJECTED', key: 'rejected', title: 'h2', created: '11月26日 09:12', issuer: '苏州河摄影社', orders: [{ t: '苏州河胶片计划 · 亲子票', a: 98 }], total: 98, reason: '抬头名称与付款人信息不一致，请核对后重新申请' },
    { id: 'i4', status: 'CANCELLED', key: 'cancelled', title: 'h2', created: '11月20日 15:47', issuer: '城瘾官方', orders: [{ t: '反预制人生实验 · 单人票', a: 29 }], total: 29 },
    { id: 'i5', status: 'PAUSED', key: 'paused', title: 'h1', created: '11月22日 11:05', issuer: '城瘾官方', orders: [{ t: '高温末日逃生 · 成人票', a: 59 }], total: 59 },
  ];
  B.invoiceStatus = { ing: '开具中', paused: '退款核对中', issued: '已开具', rejected: '已驳回', cancelled: '已撤回' };

  /* Captured points-history__ready.jpg / __income.jpg. Do not append rows past 余额 1170. */
  B.points = [
    { m: '2026年12月', rows: [['节点打卡', '12月18日 03:58', 10, 1240]] },
    { m: '2026年10月', rows: [['节点打卡', '10月27日 17:35', 10, 1230], ['节点打卡', '10月27日 17:34', 10, 1220], ['节点打卡', '10月27日 17:31', 10, 1210], ['节点打卡', '10月27日 17:26', 10, 1200], ['节点打卡', '10月27日 17:19', 10, 1190], ['节点打卡', '10月27日 17:18', 10, 1180], ['节点打卡', '10月27日 16:59', 10, 1170]] },
  ];

  B.withdrawals = [
    { id: 'x1', time: '2026-12-08 14:22', amount: 320, status: 0 },
    { id: 'x2', time: '2026-12-01 09:10', amount: 500, status: 1 },
    { id: 'x3', time: '2026-11-20 18:45', amount: 88, status: 2 },
    { id: 'x4', time: '2026-11-02 11:31', amount: 1200, status: 1 },
  ];
  B.withdrawStatus = [['提现中', 'warn'], ['提现成功', 'ok'], ['提现失败，提现金额已全部退回', 'err']];

  /* ---------- deterministic fake QR (finder patterns + seeded modules + centre logo) ---------- */
  B.qr = function (seed, size, dark) {
    // §7 · kobra QR Code (dot ripple) — round modules ripple in from the centre whenever a code is drawn or refreshed
    if (P.c7 && P.c7.qr && !dark) return P.c7.qr(seed, { size, cls: 'ticketing-b-qrsvg', bg: '#fff', label: '动态二维码' });
    const N = 29; let s = 0;
    for (const ch of String(seed)) s = (s * 31 + ch.charCodeAt(0)) >>> 0;
    const rnd = () => ((s = (s * 1664525 + 1013904223) >>> 0) / 4294967296);
    const finder = (x, y) => (x < 7 && y < 7) || (x >= N - 7 && y < 7) || (x < 7 && y >= N - 7);
    let d = '';
    const box = (x0, y0) => { d += `M${x0} ${y0}h7v7h-7zM${x0 + 1} ${y0 + 1}v5h5v-5zM${x0 + 2} ${y0 + 2}h3v3h-3z`; };
    box(0, 0); box(N - 7, 0); box(0, N - 7);
    for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
      if (finder(x, y) || (x > 10 && x < 18 && y > 10 && y < 18)) continue;
      if (x === 6 || y === 6 ? (x + y) % 2 === 0 : rnd() < 0.48) d += `M${x} ${y}h1v1h-1z`;
    }
    const c = dark || '#111';
    return `<svg class="ticketing-b-qrsvg" width="${size}" height="${size}" viewBox="-1 -1 ${N + 2} ${N + 2}" role="img" aria-label="动态二维码"><rect x="-1" y="-1" width="${N + 2}" height="${N + 2}" fill="#fff"/><path fill="${c}" fill-rule="evenodd" d="${d}"/><rect x="11.5" y="11.5" width="6" height="6" rx="1.6" fill="#111"/><path fill="#fff" transform="translate(11.9 11.9) scale(.22)" d="M12 1.5 21 6.8v10.4L12 22.5 3 17.2V6.8zm0 4.9a5.6 5.6 0 1 0 5.3 7.4h-3.2a2.7 2.7 0 1 1-2.1-4.4z"/></svg>`;
  };

  /* ---------- action bus: data-tb="name" (+ any data-*) → B.acts[name](el, dataset) ---------- */
  B.acts = B.acts || {};
  B.act = (name, fn) => { B.acts[name] = fn; };
  document.addEventListener('click', (e) => {
    const el = e.target.closest && e.target.closest('[data-tb]');
    if (!el || !document.getElementById('phone').contains(el)) return;
    const fn = B.acts[el.dataset.tb];
    const FW = '[data-push],[data-tab],[data-back],[data-sheet],[data-asheet],[data-dialog],[data-toast],[data-state],[data-busy]';
    // a bare data-tb control inside a tappable card must not also trigger the card's own push
    if (!el.matches(FW)) e.stopPropagation();
    if (fn) fn(el, el.dataset, e);
    // a bare data-tb item inside an action sheet / dialog closes it like any native menu item
    if (el.closest('.asheet,.dialog') && !el.matches('[data-push],[data-tab],[data-back],[data-sheet],[data-asheet],[data-dialog],[data-toast],[data-state],[data-busy]')) P.closeOverlays();
  }, true); // capture: runs before the framework's bubble handler, so a sheet opened by the same tap sees fresh state
  B.top = () => { const s = document.querySelectorAll('#stack > .screen'); return s[s.length - 1]; };
  B.alive = (root) => root && root.isConnected && !root.classList.contains('leave');
  B.copy = (text, label) => { try { if (navigator.clipboard) navigator.clipboard.writeText(text).catch(() => {}); } catch (_) { /* clipboard blocked in previews */ } P.toast((label || '已复制') ); };
  B.mapSheet = (addr) => ({ title: addr, items: [{ t: '在苹果地图中打开', toast: '正在打开苹果地图' }, { t: '在高德地图中打开', toast: '正在打开高德地图' }, { t: '复制地址', toast: '地址已复制' }] });
  B.csSheet = () => `<h4>联系客服</h4><div class="opt" data-push="channel-chat" data-params='{"name":"城瘾客服"}'><span class="ic">${P.icon('bubble', 20)}</span><div><b>在线客服</b><span>工作日 9:00–21:00 · 平均 2 分钟回复</span></div></div><div class="opt" data-dialog='{"title":"拨打 400-820-1234？","msg":"客服热线 9:00–21:00","ok":"呼叫","then":{"toast":"正在呼叫 400-820-1234"}}'><span class="ic">${P.icon('phone', 20)}</span><div><b>电话客服</b><span>400-820-1234</span></div></div><div class="opt" data-push="complaint"><span class="ic">${P.icon('pencil', 20)}</span><div><b>投诉与建议</b><span>提交后可在「我的投诉」查看进度</span></div></div>`;

  /* ---------- lane CSS ---------- */
  const css = `
/* shared */
.ticketing-b-lt{font:700 34px/1.1 var(--sysd);margin:4px 16px 14px}
.ticketing-b-card{margin:0 16px 12px;background:var(--elev);border-radius:16px;padding:14px 16px;cursor:pointer;transition:transform .2s var(--spring)}
.ticketing-b-card:active{transform:scale(.98)}
.ticketing-b-sec{margin:22px 32px 7px;font-size:13px;color:var(--ink3)}
.ticketing-b-rows{margin:0 16px;background:var(--elev);border-radius:16px;overflow:hidden}
.ticketing-b-row{display:flex;justify-content:space-between;gap:16px;align-items:center;padding:13px 16px;min-height:46px;position:relative;font-size:15px}
.ticketing-b-row+.ticketing-b-row::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
.ticketing-b-row>span:first-child{color:var(--ink2);flex:0 0 auto}
.ticketing-b-row>span:last-child{text-align:right;min-width:0;overflow-wrap:anywhere}
.ticketing-b-row.tap{cursor:pointer}.ticketing-b-row.tap:active{background:rgba(255,255,255,.06)}
.ticketing-b-row .lnk{color:var(--link)}
.ticketing-b-row.total>span{font-weight:700;color:var(--ink)!important}.ticketing-b-row.total>span:last-child{font-size:17px}
.ticketing-b-tone-ok{color:#5BE584}.ticketing-b-tone-warn{color:#FFB340}.ticketing-b-tone-info{color:#64A8FF}.ticketing-b-tone-mute{color:var(--ink3)}.ticketing-b-tone-err{color:#FF6961}.ticketing-b-tone-body{color:#C7C7C7}
.ticketing-b-pill{display:inline-flex;align-items:center;height:24px;padding:0 10px;border-radius:12px;font:600 12px var(--sys);background:rgba(255,255,255,.14)}
.ticketing-b-pill.ok{background:rgba(48,209,88,.2);color:#5BE584}.ticketing-b-pill.warn{background:rgba(255,158,20,.2);color:#FFB340}.ticketing-b-pill.info{background:rgba(10,132,255,.2);color:#64A8FF}.ticketing-b-pill.err{background:rgba(255,69,58,.2);color:#FF6961}
.ticketing-b-foot{position:sticky;bottom:0;z-index:15;display:flex;gap:10px;padding:12px 16px 30px;background:linear-gradient(rgba(0,0,0,0),var(--bg) 35%)}
.ticketing-b-foot .btn:not(.small):not(.link){height:52px!important;min-height:52px;border-radius:100px!important;font:600 15px var(--sys)!important;padding-top:0;padding-bottom:0}
.ticketing-b-foot .btn{flex:1}
.ticketing-b-ins{animation:ticketing-b-in .45s var(--spring) both}
@keyframes ticketing-b-in{from{opacity:0;transform:translateY(12px) scale(.98)}}
.ticketing-b-out{animation:ticketing-b-out .3s var(--ease) forwards}
@keyframes ticketing-b-out{to{opacity:0;transform:translateX(-30px);height:0;margin:0;padding:0}}
.ticketing-b-sk-card{width:309px;height:464px;border-radius:28px;margin:0 auto}
.ticketing-b-dev{display:block;margin:18px auto 0;background:none;border:.5px dashed rgba(255,255,255,.25);color:var(--ink3);font:12px var(--mono);border-radius:8px;padding:6px 10px;cursor:pointer}
.ticketing-b-result{display:flex;flex-direction:column;align-items:center;gap:8px;text-align:center;margin:30px 24px}
.ticketing-b-result .ring{width:84px;height:84px;border-radius:50%;display:grid;place-items:center;background:rgba(48,209,88,.18);color:#5BE584;animation:ticketing-b-pop .6s var(--spring) both}
.ticketing-b-result .ring.mute{background:var(--raised);color:var(--ink2)}.ticketing-b-result .ring.err{background:rgba(255,69,58,.18);color:#FF6961}
.ticketing-b-result b{font:700 24px var(--sysd)}.ticketing-b-result p{margin:0;color:var(--ink2);font-size:15px;max-width:30ch}
@keyframes ticketing-b-pop{from{transform:scale(.4);opacity:0}}

/* ---------- 票夹 deck (subpackageMember/signup) ---------- */
.ticketing-b-wl{position:absolute;inset:0;overflow:hidden}
.ticketing-b-wbg{position:absolute;inset:-40px;background:center/cover #000;filter:blur(22px) saturate(1.15);transform:scale(1.1);opacity:0;transition:opacity .8s ease}
.ticketing-b-wbg.vis{opacity:1}
.ticketing-b-wmask{position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.55),rgba(0,0,0,.72) 60%,rgba(0,0,0,.9))}
.ticketing-b-wl .nav{position:absolute;left:0;right:0;top:0}
.ticketing-b-wl-t{position:absolute;left:16px;top:92px;font:700 34px/1.1 var(--sysd);letter-spacing:.2px;z-index:3} /* same large title as every other pushed page (audit-3 P1) */
.ticketing-b-deck{position:absolute;left:0;right:0;top:200px;height:464px;perspective:800px;z-index:2;touch-action:pan-y;user-select:none}
.ticketing-b-wc{position:absolute;top:0;left:46.5px;width:309px;height:464px;transform-style:preserve-3d;transition:transform .5s var(--spring),opacity .3s,filter .3s;cursor:pointer;outline-offset:6px}
.ticketing-b-deck.drag .ticketing-b-wc{transition:none}
.ticketing-b-wc.c{z-index:10;transform:translate3d(var(--dx,0),0,0)}
.ticketing-b-wc.p{z-index:8;transform:translate3d(calc(-322px + var(--dx,0px)),0,0) scale(.86) rotateY(-18deg);transform-origin:100% 50%;filter:brightness(.55)}
.ticketing-b-wc.n{z-index:8;transform:translate3d(calc(322px + var(--dx,0px)),0,0) scale(.86) rotateY(18deg);transform-origin:0 50%;filter:brightness(.55)}
.ticketing-b-wc.pp{transform:translate3d(-650px,0,0) scale(.8);opacity:0;pointer-events:none}
.ticketing-b-wc.nn{transform:translate3d(650px,0,0) scale(.8);opacity:0;pointer-events:none}
.ticketing-b-deck.flipped .ticketing-b-wc.p,.ticketing-b-deck.flipped .ticketing-b-wc.n{opacity:0;pointer-events:none}
.ticketing-b-flip{position:absolute;inset:0;transform-style:preserve-3d;transition:transform .62s cubic-bezier(.2,.9,.25,1.08)}
.ticketing-b-wc.flipped .ticketing-b-flip{transform:rotateY(180deg)}
.ticketing-b-face{position:absolute;inset:0;border-radius:28px;overflow:hidden;backface-visibility:hidden;-webkit-backface-visibility:hidden;background:linear-gradient(180deg,#1c1d1f,#0f1011);box-shadow:inset 0 1px 0 rgba(255,255,255,.14),inset 0 0 0 .5px rgba(255,255,255,.1),0 25px 52px rgba(0,0,0,.55)}
.ticketing-b-front::before,.ticketing-b-front::after{content:"";position:absolute;top:134px;width:15px;height:15px;border-radius:50%;background:rgba(0,0,0,.6);z-index:3}
.ticketing-b-front::before{left:-7.5px}.ticketing-b-front::after{right:-7.5px}
.ticketing-b-front.locked{filter:grayscale(1);opacity:.55}
.ticketing-b-go{position:absolute;right:17px;top:14.5px;width:33px;height:33px;border-radius:50%;display:grid;place-items:center;color:#111}
.ticketing-b-wt{position:absolute;left:25px;right:25px;top:54px;display:flex;flex-direction:column;align-items:center;text-align:center}
.ticketing-b-wt b{font:600 24px/1.18 var(--sysd);letter-spacing:.5px}
.ticketing-b-wt span{margin-top:8px;font-size:12px;letter-spacing:1px;color:rgba(255,255,255,.65)}
.ticketing-b-wt em{font-style:normal;margin-top:7px;padding:2px 9px;border-radius:100px;font-size:12px;letter-spacing:1px;background:rgba(255,255,255,.16)}
.ticketing-b-wim{position:absolute;left:14.5px;right:14.5px;top:154px;bottom:14.5px;border-radius:22px;background:center/cover #15161a;overflow:hidden}
.ticketing-b-wim::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 65%,rgba(0,0,0,.6))}
.ticketing-b-wim.illus{display:grid;place-items:center;color:rgba(255,255,255,.28)}.ticketing-b-wim.illus::after{display:none}
.ticketing-b-spec{position:absolute;top:-10%;bottom:-10%;left:0;width:46%;z-index:4;pointer-events:none;opacity:0;background:linear-gradient(100deg,rgba(255,255,255,0),rgba(255,255,255,.26),rgba(255,255,255,0));transform:translateX(-120%)}
.ticketing-b-deck.drag .ticketing-b-wc.c .ticketing-b-spec{opacity:1;transform:translateX(calc(80px + var(--dx,0px)))}
.ticketing-b-back{transform:rotateY(180deg);background:#f6f6f4;color:#111;display:flex;flex-direction:column;align-items:center;justify-content:center;padding:24px;gap:0}
.ticketing-b-back .bn{font:700 20px var(--sysd);max-width:100%;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ticketing-b-qrbox{margin-top:24px;width:214px;height:214px;border-radius:16px;background:#fff;display:grid;place-items:center;box-shadow:0 4px 15px rgba(0,0,0,.08);color:rgba(17,17,17,.55);font-size:13px}
.ticketing-b-qrbox .tip{background:none;border:0;color:rgba(17,17,17,.6);font:13px var(--sys);padding:10px 16px;cursor:pointer}
.ticketing-b-qrbox.done{background:#ecf8ef;color:#1f8a3a;font-weight:600;text-align:center;padding:20px}
.ticketing-b-back .exp{margin-top:20px;font-size:12px;color:rgba(17,17,17,.5)}
.ticketing-b-back .full{margin-top:14px;border:0;border-radius:100px;background:#111;color:#fff;font:600 13px var(--sys);height:32px;padding:0 14px;cursor:pointer;display:inline-flex;align-items:center;gap:6px}
.ticketing-b-wc.c{-webkit-box-reflect:below 6px linear-gradient(transparent 70%,rgba(255,255,255,.14))}
.ticketing-b-wc.c.flipped{-webkit-box-reflect:none}
.ticketing-b-strip{position:absolute;top:32px;width:15px;height:400px;z-index:20;pointer-events:none;background:linear-gradient(90deg,rgba(255,255,255,.10),rgba(255,255,255,.02));backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px)}
.ticketing-b-strip.l{left:0;border-right:.5px solid rgba(255,255,255,.2)}.ticketing-b-strip.r{right:0;transform:scaleX(-1);border-right:.5px solid rgba(255,255,255,.2)}
.ticketing-b-count{position:absolute;left:0;right:0;top:676px;text-align:center;font-size:12px;letter-spacing:1px;color:var(--ink3);font-variant-numeric:tabular-nums;z-index:3}
.ticketing-b-team{position:absolute;left:50%;top:146px;transform:translateX(-50%);z-index:4;display:flex;align-items:center;gap:8px;min-height:44px;padding:0 16px;border-radius:100px;background:rgba(40,40,42,.72);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);border:.5px solid var(--glass-edge);color:#fff;font:13px var(--sys);cursor:pointer;white-space:nowrap;transition:opacity .25s,transform .2s var(--spring)}
.ticketing-b-team:active{transform:translateX(-50%) scale(.96)}
.ticketing-b-team .k{color:var(--ink2)}.ticketing-b-team .n{font-variant-numeric:tabular-nums;color:var(--ink2)}
.ticketing-b-team.gone{opacity:0;pointer-events:none}
.ticketing-b-start{position:absolute;left:50%;bottom:60px;width:247px;height:52px;margin-left:-123.5px;border-radius:28px;overflow:hidden;background:#fff;border:0;color:#111;cursor:pointer;z-index:6;transition:transform .18s var(--spring),opacity .25s}
.ticketing-b-start:active{transform:scale(.96)}
.ticketing-b-start.gone{opacity:0;pointer-events:none;transform:translateY(20px)}
.ticketing-b-start .fill{position:absolute;inset:0;background:#e8e8e8;transform:scaleX(0);transform-origin:0 50%;transition:transform .5s cubic-bezier(.4,0,.2,1)}
.ticketing-b-start .shine{position:absolute;top:0;bottom:0;left:0;width:64px;background:linear-gradient(100deg,rgba(255,255,255,0),rgba(255,255,255,.9),rgba(255,255,255,0));transform:translateX(-90px) skewX(-18deg);transition:transform 1.1s cubic-bezier(.4,0,.2,1)}
.ticketing-b-start.lit .shine{transform:translateX(300px) skewX(-18deg)}
.ticketing-b-start .lbl{position:relative;display:flex;align-items:center;justify-content:center;gap:8px;font:700 17px var(--sys);letter-spacing:2px}
.ticketing-b-burst{position:absolute;left:50%;bottom:88px;width:32px;height:32px;margin:0 0 -16px -16px;border-radius:50%;background:#050505;transform:scale(0);pointer-events:none;z-index:7;transition:transform .55s cubic-bezier(.6,0,.4,1) .45s}
.ticketing-b-wl.go .ticketing-b-start .fill{transform:scaleX(1)}
.ticketing-b-wl.go .ticketing-b-burst{transform:scale(60)}
.ticketing-b-wl.go .ticketing-b-deck{transform:scale(1.18) translateY(-20px);opacity:0;transition:transform .5s cubic-bezier(.5,0,.2,1) .3s,opacity .35s .45s}
.ticketing-b-wl .state-box{position:relative;z-index:3;margin-top:180px}
.ticketing-b-wl-sk{position:absolute;left:0;right:0;top:200px;z-index:2;text-align:center}
.ticketing-b-wl-sk span{display:block;margin-top:14px;color:var(--ink3);font-size:13px}

/* ---------- 入场码 / 核销码 present screens ---------- */
.ticketing-b-present{min-height:calc(100% - 106px);display:flex;flex-direction:column;align-items:center;padding:0 16px 40px;position:relative;transition:background .5s}
.ticketing-b-present::before{content:"";position:absolute;inset:-106px 0 0;background:radial-gradient(60% 45% at 50% 38%,rgba(255,255,255,.22),rgba(255,255,255,0));opacity:0;transition:opacity .5s;pointer-events:none}
.ticketing-b-present.bright::before{opacity:1}
.ticketing-b-qrcard{position:relative;width:310px;background:#f6f6f4;color:#111;border-radius:28px;padding:22px 20px 18px;display:flex;flex-direction:column;align-items:center;box-shadow:0 25px 52px rgba(0,0,0,.55);transition:transform .6s var(--spring),filter .5s}
.ticketing-b-present.bright .ticketing-b-qrcard{filter:brightness(1.08);box-shadow:0 0 0 1px rgba(255,255,255,.4),0 0 60px rgba(255,255,255,.25)}
.ticketing-b-present.land .ticketing-b-qrcard{transform:rotate(90deg) scale(.8);margin:40px 0}
.ticketing-b-qrcard h2{margin:0;font:700 20px var(--sysd);text-align:center}
.ticketing-b-qrcard .sub{margin-top:4px;font-size:12px;color:rgba(17,17,17,.55);text-align:center}
.ticketing-b-qrcard .qr{margin-top:16px;width:230px;height:230px;border-radius:16px;background:#fff;display:grid;place-items:center;box-shadow:0 4px 15px rgba(0,0,0,.08);position:relative;overflow:hidden}
.ticketing-b-qrcard .qr.dim .ticketing-b-qrsvg{filter:blur(5px);opacity:.35}
.ticketing-b-qrcard .qr .over{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:8px;color:#111;font:600 15px var(--sys);text-align:center;padding:16px}
.ticketing-b-qrcard .qr .over button{border:0;border-radius:100px;background:#111;color:#fff;height:34px;padding:0 16px;font:600 13px var(--sys);cursor:pointer}
.ticketing-b-qrcard .cd{margin-top:12px;font-size:12px;color:rgba(17,17,17,.55);display:flex;gap:10px;align-items:center;font-variant-numeric:tabular-nums}
.ticketing-b-qrcard .cd button{border:0;background:none;color:#0a64d6;font:600 12px var(--sys);cursor:pointer;display:inline-flex;gap:4px;align-items:center}
.ticketing-b-qrcard .meta{align-self:stretch;margin-top:14px;border-top:1px dashed rgba(17,17,17,.15);padding-top:10px;display:grid;grid-template-columns:auto 1fr;gap:6px 12px;font-size:13px}
.ticketing-b-qrcard .meta span:nth-child(odd){color:rgba(17,17,17,.5)}.ticketing-b-qrcard .meta span:nth-child(even){text-align:right;cursor:pointer}
.ticketing-b-qrcard::before,.ticketing-b-qrcard::after{content:"";position:absolute;bottom:92px;width:18px;height:18px;border-radius:50%;background:var(--bg)}
.ticketing-b-qrcard::before{left:-9px}.ticketing-b-qrcard::after{right:-9px}
.ticketing-b-qrcard.plain::before,.ticketing-b-qrcard.plain::after{display:none}
.ticketing-b-tools{display:flex;gap:10px;margin-top:20px;position:relative}
.ticketing-b-tools .glass-btn{height:40px;font-size:13px;padding:0 14px}
.ticketing-b-tools .glass-btn.on{background:#F8F8F8;color:#0A0A0A}
.ticketing-b-note{margin-top:14px;font-size:12px;color:var(--ink3);text-align:center;max-width:30ch;position:relative}
.ticketing-b-scan{position:absolute;left:0;right:0;height:2px;top:0;background:linear-gradient(90deg,transparent,#30D158,transparent);animation:ticketing-b-scan 1.8s ease-in-out infinite;opacity:.8}
@keyframes ticketing-b-scan{50%{top:calc(100% - 2px)}}

/* ---------- coupon wallet ---------- */
.ticketing-b-cp{margin:0 16px 12px;background:var(--elev);border-radius:16px;padding:14px 16px;cursor:pointer;border:.5px solid transparent;transition:transform .2s var(--spring)}
.ticketing-b-cp:active{transform:scale(.98)}
.ticketing-b-cp.usable{border-color:rgba(255,255,255,.16);background:linear-gradient(135deg,#232326,#1a1a1c)}
.ticketing-b-cp .hd{display:flex;justify-content:space-between;gap:10px;align-items:center}
.ticketing-b-cp .hd b{font:600 17px var(--sysd)}
.ticketing-b-cp .desc{margin-top:6px;font-size:13px;color:var(--ink2)}
.ticketing-b-cp .shop{margin-top:10px;display:flex;justify-content:space-between;gap:10px;align-items:center;font-size:12px;color:var(--ink3)}
.ticketing-b-cp .shop .addr{flex:1;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;cursor:pointer}
.ticketing-b-cp .shop .nv{display:inline-flex;align-items:center;gap:3px;color:var(--ink2);background:rgba(255,255,255,.08);border:0;border-radius:100px;padding:4px 10px;font:12px var(--sys);cursor:pointer}
.ticketing-b-cp .ft{margin-top:12px;padding-top:10px;border-top:1px dashed rgba(255,255,255,.12);display:flex;justify-content:space-between;align-items:center;font-size:12px;color:var(--ink3)}
.ticketing-b-cp .ft .go{display:inline-flex;align-items:center;gap:2px;color:var(--ink);font-weight:600}
.ticketing-b-cp.dim .hd b,.ticketing-b-cp.dim .desc{opacity:.55}

/* ---------- order list (scene-member-order-history) ---------- */
.ticketing-b-ob{margin:0 16px 12px;background:#121214;border:.5px solid rgba(255,255,255,.08);border-radius:16px;padding:14px 14px 12px;cursor:pointer;transition:transform .2s var(--spring)}
.ticketing-b-ob:active{transform:scale(.985)}
.ticketing-b-ob .con{display:flex;gap:14px}
.ticketing-b-ob .tu{width:88px;height:88px;border-radius:8px;background:center/cover var(--elev);flex:0 0 auto}
.ticketing-b-ob .inf{flex:1;min-width:0}
.ticketing-b-ob .head{display:flex;justify-content:space-between;align-items:center;gap:6px;min-height:18px}
.ticketing-b-ob .mode{font:800 12px/17px var(--sys);padding:0 6px;border-radius:100px;background:rgba(255,255,255,.08);color:#4C86FF}
.ticketing-b-ob .mode.green{background:rgba(124,240,160,.14);color:#7CF0A0}.ticketing-b-ob .mode.plain{background:rgba(255,255,255,.1);color:var(--ink2)}
.ticketing-b-ob .st{font-size:12px;margin-left:auto}
.ticketing-b-ob .name{font:700 17px/1.3 var(--sysd);margin-top:6px;overflow:hidden;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical}
.ticketing-b-ob .time,.ticketing-b-ob .addr{display:flex;align-items:center;gap:4px;font-size:12px;color:var(--ink3);margin-top:5px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ticketing-b-ob .addr{cursor:pointer;color:var(--ink2)}
.ticketing-b-ob .bot{display:flex;justify-content:space-between;align-items:center;margin-top:12px;padding-top:10px;border-top:.5px solid rgba(255,255,255,.08);min-height:40px}
.ticketing-b-ob .amt{font-size:12px;color:var(--ink2)}.ticketing-b-ob .amt b{font:700 20px var(--sysd);color:var(--ink);margin-left:2px}
.ticketing-b-ob .acts{display:flex;gap:8px}
.ticketing-b-ob .acts button{height:30px;padding:0 13px;border-radius:16px;border:0;font:600 12px var(--sys);cursor:pointer;background:rgba(255,255,255,.14);color:var(--ink);transition:transform .18s var(--spring)}
.ticketing-b-ob .acts button:active{transform:scale(.94)}
.ticketing-b-ob .acts button.pri{background:#F8F8F8;color:#0A0A0A}
.ticketing-b-ob .acts button.busy{pointer-events:none;opacity:.6}
.ticketing-b-endnote{text-align:center;color:var(--ink3);font-size:12px;margin:14px 0 24px}

/* ---------- order detail (scene-member-order-detail) ---------- */
.ticketing-b-hero{position:relative;height:300px;margin-top:-106px;background:center/cover var(--elev)}
.ticketing-b-hero::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.35),rgba(0,0,0,.1) 35%,rgba(0,0,0,.85) 88%,#000)}
.ticketing-b-hero .tx{position:absolute;left:16px;right:16px;bottom:16px;z-index:1}
.ticketing-b-hero .amt{font:700 34px var(--sysd);font-variant-numeric:tabular-nums}
.ticketing-b-hero .tt{font:600 17px var(--sysd);margin-top:2px}
.ticketing-b-hero .wh{font-size:12px;color:var(--ink2);margin:3px 0 8px}
.ticketing-b-notice{margin:14px 16px 0;background:var(--elev);border-radius:16px;padding:14px 16px}
.ticketing-b-notice .h{display:flex;justify-content:space-between;align-items:center;gap:10px}
.ticketing-b-notice .h b{font:600 15px var(--sysd)}
.ticketing-b-notice p{margin:6px 0 0;font-size:13px;color:var(--ink2)}
.ticketing-b-tl{margin:0 16px;background:var(--elev);border-radius:16px;padding:14px 16px}
.ticketing-b-tl .st{display:flex;gap:12px;position:relative;padding-bottom:16px}
.ticketing-b-tl .st:last-child{padding-bottom:0}
.ticketing-b-tl .st::before{content:"";position:absolute;left:5px;top:14px;bottom:-2px;width:1.5px;background:rgba(255,255,255,.14)}
.ticketing-b-tl .st:last-child::before{display:none}
.ticketing-b-tl .dot{width:12px;height:12px;border-radius:50%;background:var(--strong);margin-top:4px;flex:0 0 auto;position:relative;z-index:1}
.ticketing-b-tl .st.done .dot{background:var(--green)}
.ticketing-b-tl .st.current .dot{background:var(--orange);box-shadow:0 0 0 4px rgba(255,159,10,.22);animation:ticketing-b-pulse 1.6s ease-in-out infinite}
@keyframes ticketing-b-pulse{50%{box-shadow:0 0 0 7px rgba(255,159,10,0)}}
.ticketing-b-tl .st.todo .tt{color:var(--ink3)}
.ticketing-b-tl .tt{font-size:15px}.ticketing-b-tl .tm{font-size:12px;color:var(--ink3);margin-top:1px}
.ticketing-b-stamps{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin:0 16px}
.ticketing-b-stamps button{aspect-ratio:1;border-radius:12px;background:var(--elev);border:.5px dashed rgba(255,255,255,.18);color:var(--ink3);font:12px var(--sys);cursor:pointer;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;padding:6px}
.ticketing-b-stamps button.on{border-style:solid;border-color:rgba(232,198,106,.5);color:#E8C66A;background:rgba(232,198,106,.08)}
.ticketing-b-stamps button b{font:600 13px var(--sys);color:var(--ink)}
.ticketing-b-check{display:flex;gap:10px;align-items:flex-start;cursor:pointer;font-size:13px;color:var(--ink2);padding:14px 16px}
.ticketing-b-check .bx{width:22px;height:22px;border-radius:8px;border:1.5px solid var(--ink3);flex:0 0 auto;display:grid;place-items:center;transition:background .2s}
.ticketing-b-check.on .bx{background:var(--green);border-color:var(--green);color:#000}
.ticketing-b-sec2{display:flex;flex-direction:column;gap:10px;margin:24px 16px 0}
.ticketing-b-sec2 .pair{display:flex;gap:10px}.ticketing-b-sec2 .pair .btn{flex:1;height:46px;font-size:15px}

/* ---------- refund ---------- */
.ticketing-b-radio{display:flex;align-items:center;gap:12px;padding:12px 16px;min-height:48px;cursor:pointer;position:relative;font-size:15px}
.ticketing-b-radio+.ticketing-b-radio::before{content:"";position:absolute;top:0;left:50px;right:0;border-top:.5px solid var(--line)}
.ticketing-b-radio svg{color:var(--ink3);flex:0 0 auto}
.ticketing-b-radio.on svg{color:var(--green)}
.ticketing-b-radio:active{background:rgba(255,255,255,.06)}
.ticketing-b-conseq{margin:0 16px;display:flex;flex-direction:column;gap:8px}
.ticketing-b-conseq div{display:flex;gap:8px;font-size:13px;color:var(--ink2);align-items:flex-start}
.ticketing-b-conseq svg{flex:0 0 auto;color:#FFB340;margin-top:1px}
.ticketing-b-ta{margin:10px 16px 0}
.ticketing-b-ta textarea{width:100%;min-height:90px;background:var(--elev);border:0;border-radius:12px;color:var(--ink);font:15px var(--sys);padding:12px 14px;outline:none;resize:none}
.ticketing-b-ta .cnt{text-align:right;font-size:12px;color:var(--ink3);margin-top:4px}

/* ---------- invoice ---------- */
.ticketing-b-iv{margin:0 16px 12px;background:var(--elev);border-radius:16px;padding:14px 16px 12px;cursor:pointer;transition:transform .2s var(--spring)}
.ticketing-b-iv:active{transform:scale(.985)}
.ticketing-b-iv .hd{display:flex;justify-content:space-between;align-items:center}
.ticketing-b-iv .hd b{font:600 15px var(--sysd)}
.ticketing-b-iv .ty{display:flex;gap:6px;align-items:center;margin-top:10px;font-size:12px;color:var(--ink3)}
.ticketing-b-iv .nm{font:600 15px var(--sys);margin-top:4px}
.ticketing-b-iv .ln{display:flex;align-items:center;gap:5px;font-size:12px;color:var(--ink3);margin-top:5px}
.ticketing-b-iv .bt{display:flex;justify-content:space-between;align-items:center;margin-top:12px;padding-top:10px;border-top:.5px solid var(--line)}
.ticketing-b-iv .bt .a{font-size:12px;color:var(--ink2)}.ticketing-b-iv .bt .a b{font:700 17px var(--sysd);color:var(--ink)}
.ticketing-b-iv .bt .acts{display:flex;gap:8px}
.ticketing-b-iv .bt button{height:30px;padding:0 13px;border-radius:16px;border:0;font:600 12px var(--sys);cursor:pointer;background:rgba(255,255,255,.14);color:var(--ink)}
.ticketing-b-pick{display:flex;align-items:center;gap:12px;padding:12px 16px;min-height:52px;cursor:pointer;position:relative}
.ticketing-b-pick+.ticketing-b-pick::before{content:"";position:absolute;top:0;left:50px;right:0;border-top:.5px solid var(--line)}
.ticketing-b-pick .nm{flex:1;min-width:0;font-size:15px}
.ticketing-b-pick .am{font:600 15px var(--sys);font-variant-numeric:tabular-nums}
.ticketing-b-pick svg{color:var(--ink3);flex:0 0 auto}.ticketing-b-pick.on svg{color:var(--green)}
.ticketing-b-pick.blocked{opacity:.45}
.ticketing-b-grph{display:flex;justify-content:space-between;align-items:center;margin:22px 32px 7px;font-size:13px;color:var(--ink3)}
.ticketing-b-grph button{background:none;border:0;color:var(--link);font:13px var(--sys);cursor:pointer;padding:0}
.ticketing-b-tcell{display:flex;align-items:center;gap:12px;padding:12px 16px;min-height:58px;position:relative}
.ticketing-b-tcell+.ticketing-b-tcell::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
.ticketing-b-tcell .tx{flex:1;min-width:0;cursor:pointer}.ticketing-b-tcell .tx b{display:block;font-weight:500;font-size:15px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.ticketing-b-tcell .tx span{font-size:12px;color:var(--ink3)}
.ticketing-b-tcell .ed{background:rgba(255,255,255,.1);border:0;color:var(--ink);border-radius:100px;height:30px;padding:0 12px;font:13px var(--sys);cursor:pointer}
.ticketing-b-tcell .del{background:none;border:0;color:var(--ink3);cursor:pointer;width:30px;height:30px;display:grid;place-items:center}
.ticketing-b-tcell.sel{cursor:pointer}.ticketing-b-tcell.sel svg.ck{color:var(--green)}

/* ---------- points / withdraw ---------- */
.ticketing-b-pm{margin:20px 32px 7px;font-size:13px;color:var(--ink3)}
.ticketing-b-pr{display:flex;justify-content:space-between;gap:12px;align-items:center;padding:12px 16px;position:relative;cursor:pointer}
.ticketing-b-pr+.ticketing-b-pr::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
.ticketing-b-pr:active{background:rgba(255,255,255,.06)}
.ticketing-b-pr .l{min-width:0}.ticketing-b-pr .l b{display:block;font-weight:500;font-size:15px}.ticketing-b-pr .l span{font-size:12px;color:var(--ink3)}
.ticketing-b-pr .r{text-align:right;flex:0 0 auto}.ticketing-b-pr .r b{display:block;font:600 17px var(--sysd);font-variant-numeric:tabular-nums}.ticketing-b-pr .r span{font-size:12px;color:var(--ink3)}
.ticketing-b-pr .r b.plus{color:#5BE584}
.ticketing-b-more{display:block;margin:16px auto;background:rgba(255,255,255,.08);border:.5px solid rgba(255,255,255,.14);color:var(--ink);border-radius:100px;height:36px;padding:0 18px;font:500 13px var(--sys);cursor:pointer}
.ticketing-b-more.busy{pointer-events:none;opacity:.6}
.ticketing-b-bal{margin:0 16px;border-radius:22px;padding:18px;background:linear-gradient(135deg,#2a2a2e,#151517);border:.5px solid rgba(255,255,255,.12)}
.ticketing-b-bal span{font-size:13px;color:var(--ink2)}.ticketing-b-bal b{display:block;font:700 34px var(--sysd);margin-top:4px;font-variant-numeric:tabular-nums}
.ticketing-b-bal .row2{display:flex;gap:16px;margin-top:10px;font-size:12px;color:var(--ink3)}
.ticketing-b-amt{margin:0 16px;background:var(--elev);border-radius:16px;padding:14px 16px}
.ticketing-b-amt .in{display:flex;align-items:baseline;gap:6px;border-bottom:.5px solid var(--line);padding-bottom:8px}
.ticketing-b-amt .in i{font:700 28px var(--sysd);font-style:normal}
.ticketing-b-amt input{flex:1;min-width:0;background:none;border:0;color:var(--ink);font:700 34px var(--sysd);outline:none}
.ticketing-b-amt .hint{display:flex;justify-content:space-between;margin-top:8px;font-size:12px;color:var(--ink3)}
.ticketing-b-amt .hint.err{color:#FF6961}
.ticketing-b-stage{display:flex;margin:0 16px;gap:4px}
.ticketing-b-stage div{flex:1;text-align:center;font-size:12px;color:var(--ink3);padding-top:22px;position:relative}
.ticketing-b-stage div::before{content:"";position:absolute;top:6px;left:50%;width:10px;height:10px;margin-left:-5px;border-radius:50%;background:var(--strong)}
.ticketing-b-stage div::after{content:"";position:absolute;top:10px;left:calc(50% + 8px);right:calc(-50% + 8px);height:2px;background:var(--strong)}
.ticketing-b-stage div:last-child::after{display:none}
.ticketing-b-stage div.on{color:var(--ink)}.ticketing-b-stage div.on::before{background:var(--green)}
`;
  const st = document.createElement('style');
  st.id = 'ticketing-b-style';
  st.textContent = css;
  document.head.appendChild(st);
})(window.Proto);
