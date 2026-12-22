/* review-o9-location-privacy — wave-1224 lane O9 proposal (owner review). Not an approved page.
   Shows the visible changes the location-privacy work needs before they are built natively:
   (1) roam-start without permission offers "roam without trace" and a Settings row instead of a dead Start button;
   (2) the in-run team section shares a coarse area with a visible "sharing" indicator, two-sided consent and expiry.
   All map content is illustrative; no real coordinates. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const at = P.ui.attrs;
  const en = () => P.lang && P.lang() === 'en';
  const L = (zh, e) => (en() ? e : zh);
  const I = (n, s) => P.icon(n, s || 18);
  P.parents = P.parents || {};
  P.parents['review-o9-location-privacy'] = '';

  const note = (zh, e) => `<div class="group-foot">${esc(L(zh, e))}</div>`;
  const badge = (txt) => `<span style="display:inline-block;padding:2px 8px;border-radius:999px;background:rgba(255,159,10,.18);color:#FF9F0A;font-size:12px;font-weight:600">${esc(txt)}</span>`;

  function roamNoPermission(approx) {
    const head = approx
      ? L('精确位置已关闭', 'Precise location is off')
      : L('定位未开启', 'Location is off');
    const sub = approx
      ? L('迷雾格子约 60 米，大致位置会误点亮。可以先走一趟不留轨迹的漫游。', 'Fog cells are about 60 m; an approximate fix would light the wrong ones. You can still walk without a trace.')
      : L('不开定位也能漫游：不点亮迷雾、不记距离，也不上传任何位置。', 'You can roam without location: no fog, no distance, nothing uploaded.');
    return `<div class="pad" style="padding-top:8px">${badge(L('提案 · 待确认', 'Proposal · for review'))}</div>
      ${P.ui.group([
        { icon: 'warn', tint: '#FF9F0A', title: head, sub, chev: false },
      ], L('开始前', 'Before you start'))}
      ${P.ui.group([
        { icon: 'info', tint: '#0A84FF', title: L('打开“设置”', 'Open Settings'), sub: approx ? L('设置 › 城瘾 › 位置 › 精确位置', 'Settings › Chein › Location › Precise Location') : L('设置 › 城瘾 › 位置 › 使用 App 期间', 'Settings › Chein › Location › While Using the App'), on: { toast: L('打开系统设置（演示）', 'Opens Settings') } },
      ], null, L('只在你轻点时打开设置；不会反复弹窗。', 'Settings opens only when you tap; no repeated prompts.'))}
      <div class="pad gap12">
        <button class="btn primary" ${at({ toast: L('开始无轨迹漫游', 'Roam without trace started') })}>${esc(L('无轨迹漫游', 'Roam without trace'))}</button>
        <button class="btn secondary" ${at({ state: approx ? 'roam-denied' : 'roam-approx' })}>${esc(approx ? L('查看：定位关闭', 'See: location off') : L('查看：精确位置关闭', 'See: Precise off'))}</button>
      </div>
      ${note('替换已批准 roam-start@no-permission 中灰色不可用的“开始”按钮。', 'Replaces the disabled Start button in the approved roam-start@no-permission state.')}`;
  }

  function teamSection(mode) {
    const rows = mode === 'sharing' ? [
      { icon: 'check', tint: '#30D158', title: L('正在共享大致位置', 'Sharing your area'), sub: L('约 500 米范围 · 24 分钟后自动结束', 'About 500 m · ends by itself in 24 min'), value: L('实时 · 每 15 秒', 'Live · 15 s'), chev: false },
      { title: L('一队 · 狐狸', 'Team 1 · Fox'), sub: L('第 3 站附近 · 1 分钟前', 'Near stop 3 · 1 min ago'), chev: false },
      { title: L('二队 · 猫头鹰', 'Team 2 · Owl'), sub: L('未共享位置', 'Location off'), chev: false },
    ] : mode === 'waiting' ? [
      { icon: 'info', tint: '#0A84FF', title: L('等待队友同意', 'Waiting for a teammate'), sub: L('双方都同意后才会共享；此前不上传任何位置。', 'Nothing is shared until a teammate also agrees.'), chev: false },
    ] : [
      { icon: 'lock', tint: '#8E8E93', title: L('共享已结束', 'Sharing ended'), sub: L('30 分钟到期，已停止定位并清除本机记录。', 'Ended after 30 min; location stopped and cleared from this phone.'), chev: false },
    ];
    const action = mode === 'ended'
      ? `<button class="btn secondary" ${at({ state: 'team-sharing' })}>${esc(L('再共享 30 分钟', 'Share for 30 more min'))}</button>`
      : `<button class="btn secondary" ${at({ state: 'team-ended' })}>${esc(L('停止共享', 'Stop sharing'))}</button>`;
    return `<div class="pad" style="padding-top:8px">${badge(L('提案 · 待确认', 'Proposal · for review'))}</div>
      ${P.ui.group(rows, L('同场位置', 'Team areas'))}
      <div class="pad gap12">${action}</div>
      ${note('只共享约 500 米的大致区域，不共享路线；结束本场、离队、关闭定位或到期都会立即停止并清除。', 'Only a ~500 m area is shared, never a route. Ending the run, leaving, turning off location or expiry stops it at once and clears it.')}`;
  }

  P.page({
    id: 'review-o9-location-privacy', title: '定位隐私（提案）', area: '审阅 · O9', route: null,
    states: ['roam-denied', 'roam-approx', 'team-sharing', 'team-waiting', 'team-ended'],
    nav: { title: L('定位隐私', 'Location privacy') },
    render: ({ state }) => {
      if (state === 'roam-approx') return roamNoPermission(true);
      if (state === 'team-sharing') return teamSection('sharing');
      if (state === 'team-waiting') return teamSection('waiting');
      if (state === 'team-ended') return teamSection('ended');
      return roamNoPermission(false);
    },
  });
})(window.Proto);
