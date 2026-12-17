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
    'club-director': { kind: 'new', status: 'pending', date: '12-17', note: '活动导演台：主持一场活动（队伍进度、放行、广播、暂停/结束）' },
    'club-detail': { kind: 'redesign', status: 'pending', date: '12-17', note: '俱乐部按身份区分：访客 / 成员 / 管理员 / 主理人（含各阶段）' },
    'published-coupons': { kind: 'new', status: 'pending', date: '12-17', note: '我发布的优惠券（小程序有、原型缺）' },
    'official-inbox': { kind: 'new', status: 'pending', date: '12-17', note: '官方活动邀约（小程序有、原型缺）' },
    'official-mine': { kind: 'new', status: 'pending', date: '12-17', note: '我发布的官方活动（小程序有、原型缺）' },
    'official-organizer': { kind: 'new', status: 'pending', date: '12-17', note: '主办控制台（小程序有、原型缺）' },
    'playkit-holder': { kind: 'new', status: 'pending', date: '12-17', note: '玩法组件承载页（小程序有、原型缺）' },
    'play-session': { kind: 'redesign', status: 'pending', date: '12-17', note: '游戏内导航：在地图弹窗里逐向导航，故事线自动打开' },
    'orienteering': { kind: 'redesign', status: 'pending', date: '12-17', note: '城市定向：地图弹窗内导航' },
    'roam': { kind: 'redesign', status: 'pending', date: '12-17', note: 'NRC 风格漫游首页：步行等时圈（拖动看 N 分钟能走到哪）、邮件式分段' },
    'roam-session': { kind: 'redesign', status: 'pending', date: '12-17', note: 'NRC 风格进行中：大数字、迷雾开关、到店了（店铺目录）' },
    'roam-record': { kind: 'redesign', status: 'pending', date: '12-17', note: 'NRC 风格漫游总结' },
    'roam-history': { kind: 'redesign', status: 'pending', date: '12-17', note: 'NRC 风格历史：按月分组 + 周/月/年/全部' },
    'roam-passport': { kind: 'redesign', status: 'pending', date: '12-17', note: 'NRC 风格护照数据' },
    'official-routes': { kind: 'redesign', status: 'pending', date: '12-17', note: 'NRC 风格官方路线' },
    'official-route': { kind: 'redesign', status: 'pending', date: '12-17', note: 'NRC 风格路线详情' },
    'tools-monthly-recap': { kind: 'redesign', status: 'pending', date: '12-17', note: 'NRC 风格月度回顾' },
    'impact-month': { kind: 'redesign', status: 'pending', date: '12-17', note: 'NRC 风格本月足迹' },
    'impact-memory': { kind: 'redesign', status: 'pending', date: '12-17', note: '老城记忆：真实功能（需要服务端，见 IMPACT-MEMORY-API.md）' },
  };
})(window.Proto);
