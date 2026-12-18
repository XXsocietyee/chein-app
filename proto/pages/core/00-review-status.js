/* Owner review tracker (12-17): every NEW or REDESIGNED page is listed here so the review panel on the left can
   mark it. kind: 'new' = page did not exist before; 'redesign' = existing page with a new design.
   status: 'pending' = waiting for the owner's review (not in the native app until approved); 'approved'.
   Add an entry whenever a lane creates or redesigns a page. */
(function (P) {
  'use strict';
  P.review = {
    // approved earlier (built natively after approval)
    'game-import': { kind: 'new', status: 'approved', date: '12-17', note: '导入游戏：表单 + 上传方式弹层' },
    'my-templates': { kind: 'new', status: 'approved', date: '12-17', note: '我的模板：我发布的 / 收藏 / 导入的' },
    // waiting for review
    'club-director': { kind: 'new', status: 'pending', date: '12-17', note: '自创设计，将按小程序 活动运营(event-ops) 重做' },
    'club-detail': { kind: 'redesign', status: 'pending', date: '12-17', note: '俱乐部按身份区分：访客 / 成员 / 管理员 / 主理人（含各阶段）' },
    'published-coupons': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageMember/coupon/coupon。对照 subpackageMember-coupon__denied.jpg、__loading__sim.jpg' },
    'official-inbox': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/activity/official-inbox/index。对照 activity-official-inbox__empty.jpg' },
    'official-mine': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/activity/official-mine/index。对照 activity-official-mine__denied.jpg' },
    'official-organizer': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/activity/official-organizer/index。对照 denied / error / loading / missing' },
    'playkit-holder': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/playkit/index/index。对照 playkit__index.jpg' },
    'order-list': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageMember/order/order。对照 ready / scroll：蓝标签、方封面、灰查看详情、已完成实拍单' },
    'order-detail': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageMember/orderinfo/orderinfo。对照 ready / scroll：免费已完成路线，本次路线已结束' },
    'refund': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：取消确认为 danger-actions 弹窗，无退款表单页' },
    'ticket-wallet': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageMember/signup/index。对照 ready / flipped：圣诞颂歌已通关，背面只有标题' },
    'coupon-wallet': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageMember/coupon-wallet/index。对照 coupon-wallet__empty.jpg：大标题、胶囊筛选、空插画' },
    'coupon-detail': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageMember/coupon-qr/index' },
    'participation-list': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageMember/mycanyu/mycanyu。对照 mycanyu__ready.jpg：三条已完成；点卡打开参与详情' },
    'participation-detail': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageMember/mycanyuinfo/mycanyuinfo。对照 mycanyuinfo__detail.jpg：圣诞颂歌已完成' },
    'points-history': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageMember/points-history/index。对照 points-history__ready.jpg / __income.jpg：8 条节点打卡，获得与全部同一列表' },
    'withdraw-history': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageMember/tixianjilu/tixianjilu。对照 tixianjilu__empty.jpg：空插画「还没有发起提现」' },
    'invoice-list': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageMember/invoice/index' },
    'invoice-apply': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageMember/invoice-apply/index' },
    'invoice-detail': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageMember/invoice-detail/index' },
    'invoice-titles': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageMember/invoice-titles/index' },
    'invoice-title-edit': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageMember/invoice-title-edit/index' },
    'invite': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageMember/myinvite/myinvite。对照 myinvite__empty.jpg：空插画「还没有人接受你的邀请」' },
    'topic-tickets': { kind: 'redesign', status: 'pending', date: '12-17', note: '按截图还原：topic-tickets__ok.jpg 展开末日寒冬，__open.jpg 展开一猫三主。源码无此路由' },
    'ticket-detail': { kind: 'redesign', status: 'pending', date: '12-17', note: '小程序没有独立入场码页，出示在票夹翻面，此页转到票夹' },
    'publishkit': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/publishkit/index/index 分包占位，进入后回到首页' },
    'publish-template': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/publish/template-intro/index' },
    'template-editor': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/publish/temp/index。对照 publish-temp__new.jpg：新建直接打开选择玩法，互动页、九宫格不可选' },
    'publish-activity': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/publish/activity/index。对照 denied、login、checking、form、content、tickets' },
    'publish-topic': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/publish/fabu/index。对照 publish-fabu__new.jpg：浅底、已存本机、9 项未填、空章节无按钮' },
    'publish-map': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/publish/fabu/index?view=map。对照 publish-fabu__map.jpg：空白浅色地图，无搜索无图钉' },
    'my-projects': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageA/pages/myproject/index。对照 subpackageA-myproject__ready.jpg、__topic__scroll1.jpg、__template.jpg、__activity.jpg' },
    'play-session': { kind: 'redesign', status: 'pending', date: '12-17', note: '游戏内导航：在地图弹窗里逐向导航，故事线自动打开' },
    'orienteering': { kind: 'redesign', status: 'pending', date: '12-17', note: '城市定向：地图弹窗内导航' },
  };
})(window.Proto);
