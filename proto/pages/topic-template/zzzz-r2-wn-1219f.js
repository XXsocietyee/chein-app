/* owner-1219f · lane R2 · registry marks + whats-new rows (pages/core/zz-wn-1219f.js collects them).
   Report: handoff/PROTO-INTEGRATED-1218-REPORT.md § owner-1219f-R2. */
(function (P) {
  'use strict';
  const R2 = P.r2; if (!R2) return;
  const R = (P.review = P.review || {});
  const NOTE = {
    'topic-detail': '齿孔邮票封面 + 年字印落下、衬线标题、三格大数字、沿途印章（盖到哪站红到哪站）、详情 / 剧情 / 路线分段、底部一个购买',
    'activity-detail': '邮票封面 + 衬线标题 + 印，我的行程印章行，选票后主按钮价格跟着变',
    'official-detail': '报名 → 签到 → 开局 → 联系主办四枚印；签到码 bencho Ticket + 圆点码，签到后「到」字印盖上',
    'checkout': '系统分组列表；付款弹层 Apple Pay / 微信支付两行 + 系统 Apple Pay 按钮',
    'checkout-success': '活动印落到票上（stamp 弹簧）',
    'order-list': '分段筛选、72 pt 行、状态圆点 + 字；只读',
    'order-detail': '24 个状态全部重做：时间线（affectui Workflow Run Timeline）、键值行、只读 + 24 小时内申请退款',
    'refund': '推入页（不再是内容里带 × 的假弹层）：金额、原因、24 小时说明在页脚、破坏性确认',
    'ticket-wallet': '齿孔邮票卡轮播 + 翻面；用过的票盖「通」字印',
    'ticket-detail': '真正的入场码页：邮票、票根、圆点码 60 秒刷新',
    'coupon-detail': '推入页；核销后盖「核」字印，过期 / 作废虚线印',
    'withdraw-apply': '余额 + 客服微信（复制 / 二维码弹层），时间线以「App 内不发生转账」结尾；去掉银行卡流程',
    'my-templates': '72 pt 行、20 pt 边距、状态圆点 + 字、副标题一行',
    'earnings': '一个大数字（滚动计数）、近 6 个月柱状图（本月朱砂）、流水行',
    'publish-topic': '系统表单：名称、主题分组、每章一组（印章编号）；步骤原地切换，第 2 步起左上返回上一步；唯一底部按钮',
    'project-edit': '同发布主题：表单、原地步骤、结果用圆点 + 字或结果页',
    'publish-map': '深色地图 + 虚线路线 + 编号印章；去掉底部保存 / 下一步栏',
    'game-import': '选来源 → 读取 / 安全检查进度 → 结果 → 信息表单 → 确认 → 结果页（游字印待审核通过后盖上）',
    'station-reveal': 'AR 模型导入：导入行、上传 / 转换进度、可拖动 3D 预览、文件键值行；通过后「显」字印盖上',
    'ar-reveal': 'C 类相机画面保留；「退出」改左上玻璃 ×，放置后印落下',
    'topic-merchant-apply': '商家浅色：门店卡、承接地点 / 说明 / 照片分组表单、一个提交',
    'topic-pricing': '商家浅色：分段 有人带 / 无人带，最低价 / 你的终价大数字，键值行',
  };
  R2.ids.forEach((id) => {
    if (!P.pages[id]) return;
    const r = R[id] || (R[id] = { kind: 'redesign', note: '' });
    if (r.kind !== 'new') r.kind = 'redesign';
    r.status = 'pending'; r.date = '12-19';
    const n = `12-19f R2：A 朱印${R2.scheme(id) === 'light' ? '浅色（商家）' : '深色'}；` + (NOTE[id] || '系统分组列表 / 分段控件 / 圆点状态 / 一个主按钮，间距 20 / 28–32，说明文字改标签或 ⓘ');
    r.note = (r.note ? r.note + '。' : '') + n;
  });
  if (P.wn1219f && P.wn1219f.add) P.wn1219f.add('R2', [
    ['主题详情 · 一张盖印的邮票', 'Topic detail · a stamped postage stamp', '齿孔邮票封面，年字印落下；衬线标题、三格大数字；沿途六枚站印（盖到哪站红到哪站）；详情 / 剧情 / 路线改分段控件；底部一个购买。全部 17 个状态。', 'Perforated stamp cover with a 年 seal landing; serif title, three big numbers; six stop seals that turn red as you go; details / story / route as a segmented control; one buy button. All 17 states.', [['topic-detail', 'normal'], ['topic-detail', 'route'], ['topic-detail', 'club-session'], ['topic-detail', 'sold-out']]],
    ['活动与官方活动 · 签到码是一张票', 'Events · the check-in code is a ticket', '活动详情、官方活动：邮票封面 + 印；报名 → 签到 → 开局 → 联系主办四枚印；签到码 bencho Ticket + 圆点码，签到后「到」字印盖上。', 'Activity and official event: stamp cover + seal; sign up → check in → start → contact host as four seals; the check-in code is a ticket with a dot QR, and a 到 seal lands once checked in.', [['activity-detail', 'normal'], ['official-detail', 'normal'], ['official-detail', 'checkin-code'], ['official-detail', 'checked-in']]],
    ['结算与支付成功', 'Checkout and success', '结算改系统分组列表，付款弹层 Apple Pay / 微信支付 + 系统 Apple Pay 按钮；支付成功时活动印落到票上。', 'Checkout as inset-grouped lists; the pay sheet has Apple Pay / WeChat Pay and the system Apple Pay button; on success the event seal lands on the ticket.', [['checkout', 'normal'], ['checkout', 'paying'], ['checkout-success', 'normal']]],
    ['订单 · 只读 + 24 小时退款', 'Orders · read-only + 24-hour refund', '我的订单分段筛选、72 pt 行、圆点状态；订单详情 24 个状态改时间线 + 键值行；没有付款 / 取消按钮，未开始的订单可申请退款（推入页，规则在 ⓘ）。', 'Orders filtered by a segmented control, 72 pt rows, dot status; order detail (24 states) as a timeline + key-value rows; no pay / cancel buttons, a refund request on not-started orders (a pushed page, rules behind ⓘ).', [['order-list', 'normal'], ['order-detail', 'normal'], ['order-detail', 'refunding'], ['refund', 'normal']]],
    ['票夹、入场码、优惠券', 'Tickets, entry code, coupons', '票夹改齿孔邮票卡轮播 + 翻面，用过的票盖「通」；入场码是真页面（不再跳回票夹）；优惠券出示核销后盖「核」，过期 / 作废虚线印。', 'Wallet as a stamp-card carousel with flip, used tickets get a 通 seal; the entry code is a real page; coupons get a 核 seal when redeemed, dashed when expired.', [['ticket-wallet', 'normal'], ['ticket-detail', 'normal'], ['coupon-wallet', 'normal'], ['coupon-detail', 'used']]],
    ['积分、提现、发票', 'Points, withdrawals, invoices', '积分明细与提现记录改分组列表；提现只显示金额和客服微信，时间线以「App 内不发生转账」结尾；发票列表 / 申请 / 详情 / 抬头改系统表单（页脚校验，无边框输入）。', 'Points and withdrawals as inset lists; withdraw shows amounts and the support WeChat only, ending "no money moves in the app"; invoices as system forms with footer validation.', [['points-history', 'normal'], ['withdraw-apply', 'normal'], ['invoice-list', 'normal'], ['invoice-title-edit', 'normal']]],
    ['发布主题 · 系统表单，步骤原地切换', 'Publish a topic · a system form, steps in place', '没有步骤条和底部上一步：第 2、3 步原地打开，左上返回上一步；章节一组一组（印章编号）；保存草稿 / 地图 / 预览进工具栏；结果用圆点 + 字或结果页，发布后盖印。', 'No step pills or bottom back: steps 2 and 3 open in place and the top-left back goes to the previous step; one section per chapter (seal numbers); save / map / preview in the toolbar; results as dot + word or a result screen, sealed when published.', [['publish-topic', 'normal'], ['publish-topic', 'step2'], ['publish-topic', 'review'], ['publish-map', 'normal'], ['publish-activity', 'step2']]],
    ['导入游戏 · 导入 AR 模型（必做）', 'Game import · AR model import (required)', '导入游戏：来源 → 读取 / 安全检查 → 结果 → 信息 → 确认 → 结果页（游字印待审核）。显形：导入、上传 / 转换进度、可拖动 3D 预览、文件键值行，通过后「显」字印盖上；AR 显形左上玻璃 ×。', 'Game import: source → read / safety check → result → details → confirm → result (游 seal waits for review). Reveal: import, upload / convert progress, a draggable 3D preview, file facts as rows, a 显 seal on approval; AR reveal has a glass ✕ at the top left.', [['game-import', 'normal'], ['game-import', 'done'], ['station-reveal', 'normal'], ['station-reveal', 'approved'], ['ar-reveal', 'plane-placed']]],
    ['模板、项目、收益', 'Templates, projects, earnings', '我的模板 72 pt 行 + 圆点状态；我的项目 / 项目主页分组列表；账户收益一个大数字 + 近 6 个月柱状图；模板货架邮票卡。', 'My templates with 72 pt rows and dot status; projects as inset lists; earnings as one big number and a 6-month bar chart; template shelf as stamp cards.', [['my-templates', 'normal'], ['my-projects', 'normal'], ['earnings', 'normal'], ['template-shelf', 'normal']]],
    ['商家页 · 浅色', 'Merchant pages · light', '负责人决定 12：商家报名、主题（商家）、确认终价、合作方、已发布优惠券（商家）改 A 浅色。', 'Owner decision 12: merchant apply, topic (merchant), final price, partners and published coupons (merchant) use A light.', [['topic-merchant-apply', 'normal'], ['topic-pricing', 'normal'], ['published-coupons', 'merchant']]],
  ], 'handoff/PROTO-INTEGRATED-1218-REPORT.md § owner-1219f-R2');
})(window.Proto);
