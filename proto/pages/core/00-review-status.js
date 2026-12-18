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
    'published-coupons': { kind: 'new', status: 'pending', date: '12-17', note: '我发布的优惠券（小程序有、原型缺）' },
    'official-inbox': { kind: 'new', status: 'pending', date: '12-17', note: '官方活动邀约（小程序有、原型缺）' },
    'official-mine': { kind: 'new', status: 'pending', date: '12-17', note: '我发布的官方活动（小程序有、原型缺）' },
    'official-organizer': { kind: 'new', status: 'pending', date: '12-17', note: '主办控制台（小程序有、原型缺）' },
    'playkit-holder': { kind: 'new', status: 'pending', date: '12-17', note: '玩法组件承载页（小程序有、原型缺）' },
    'play-session': { kind: 'redesign', status: 'pending', date: '12-17', note: '游戏内导航：在地图弹窗里逐向导航，故事线自动打开' },
    'orienteering': { kind: 'redesign', status: 'pending', date: '12-17', note: '城市定向：地图弹窗内导航' },
    'roam': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/pages/roam/index' },
    'official-routes': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageRoam/official-routes/index' },
    'official-route': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageRoam/official-route/index' },
    'my-teams': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageRoam/my-teams/index' },
    'roam-history': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageRoam/history/index' },
    'roam-nearby': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageRoam/nearby/index' },
    'citynode-code': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageRoam/citynode-code/index' },
    'roam-record': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageRoam/session/index' },
    'city-stamp': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageRoam/citystamp/index' },
    'p3-badge-wall': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageP3/pages/badge-wall/index/index' },
    'p3-stamp-album': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageP3/pages/stamp-album/index/index' },
    'tools-goals': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageTools/exploration-goals/index' },
    'tools-monthly-recap': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageTools/monthly-recap/index' },
    'poi-detail': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageRoam/poi-detail/index' },
    'growth': { kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：/subpackageP3/pages/growthcenter/index/index' },
  };
})(window.Proto);
