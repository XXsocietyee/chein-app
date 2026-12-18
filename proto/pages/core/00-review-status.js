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
    'club-director': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/event-ops/index' },
    'club-event-ops': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/event-ops/index' },
    'club-detail': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/detail/index' },
    'club-workbench': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/workbench/index' },
    'club-customers': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/customers/index' },
    'club-customer-detail': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/customer-detail/index' },
    'club-roles': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/roles/index' },
    'club-join-requests': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/join-requests/index' },
    'club-notify': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/notify/index' },
    'club-governance': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/governance/index' },
    'club-checkin': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/checkin-detail/index' },
    'club-badges': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/badges/index' },
    'club-group-code': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/group-code/index' },
    'club-topic-detail': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/topic-detail/index' },
    'club-topic-story': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/topic-story/index' },
    'club-settlement': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/settlement/index' },
    'club-enroll': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/enroll/index' },
    'club-payout': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/payout-receiver/index' },
    'club-apply': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/apply/index' },
    'club-create': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/create/index' },
    'club-edit': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/club/edit/index' },
    'published-coupons': { kind: 'new', status: 'pending', date: '12-17', note: '我发布的优惠券（小程序有、原型缺）' },
    'official-inbox': { kind: 'new', status: 'pending', date: '12-17', note: '官方活动邀约（小程序有、原型缺）' },
    'official-mine': { kind: 'new', status: 'pending', date: '12-17', note: '我发布的官方活动（小程序有、原型缺）' },
    'official-organizer': { kind: 'new', status: 'pending', date: '12-17', note: '主办控制台（小程序有、原型缺）' },
    'playkit-holder': { kind: 'new', status: 'pending', date: '12-17', note: '玩法组件承载页（小程序有、原型缺）' },
    'play-session': { kind: 'redesign', status: 'pending', date: '12-17', note: '游戏内导航：在地图弹窗里逐向导航，故事线自动打开' },
    'orienteering': { kind: 'redesign', status: 'pending', date: '12-17', note: '城市定向：地图弹窗内导航' },
  };
})(window.Proto);
