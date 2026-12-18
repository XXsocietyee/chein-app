# XCX-ROAM report

Branch `proto/xcx-roam`. Not pushed. Screenshots were refreshed from `origin/proto/xcx-shots` on 2026-12-17. The only files there are `proto/refs/xcx/roam__start.jpg` and `proto/refs/xcx/roam__passport.jpg`. They are untracked and were not committed. No other roam page has a screenshot, so those pages were built from the mini-program source.

Scale used on the roam home: `rpx * 402/750`. Checked in the iOS simulator `2337B386-AC5F-4417-B8B8-012A8DB888BD` against `http://127.0.0.1:8766`. The island reading `419 m / ~42:00` is the simulator Live Activity, not the prototype.

## Rebuilt

### roam — `/pages/roam/index`

Screenshots: `roam__start.jpg`, `roam__passport.jpg`.

States: normal, passport, passport-loading, passport-error, loading, empty, error, city, fold, locate, denied, no-permission, recover, signed-out, continue, teams-live, entry-activity, entry-joined, entry-team, entry-place, entry-sources, map, paused, hold, pace, pace-far, pace-done, pace-err, nearby, event, event-paused, footprint, prompt, visit, visit-ok, multi, shops, shops-error, live, map-slow, idle, map-recover, offline, pin-count, search, cam, more, settings, clear, rules, topic, checkin, runner, place-card, reward, arrive, arrive-err, arrive-incomplete, share.

Gaps: only the start tab and the passport tab were screenshotted. The map HUD is a shortened stack of the mini-program's `wx:if`s. Settle numbers, 阿柚 / 林深, and the ticket drawings are sample stand-ins. The routes play card is omitted because the source only shows it when the API returns at least one route. Activity covers are brighter than the shot because the source shade is the 30% → 0.8 gradient. The share sheet does not include 发到广场 / 更多.

### official-routes — `/subpackageRoam/official-routes/index`

Screenshots: none.

States: normal, loading, error, empty.

Gaps: the 圣诞寻树 card was removed. Every route cover is shown. Names and distances are the prototype samples 老城慢行 and 苏州河慢走.

### official-route — `/subpackageRoam/official-route/index`

Screenshots: none.

States: normal, loading, error, notfound, no-nodes.

Gaps: the map block, the 沿这条线路漫游 button, and the nav ellipsis were removed. A node with coordinates still opens the existing node sheet. That sheet is not specified by the page wxml.

### my-teams — `/subpackageRoam/my-teams/index`

Screenshots: none.

States: the page's previous set, with 发起组队 removed from the empty state and the list footer. Guest copy is 登录后查看 with no extra subtitle.

Gaps: team names are still the prototype samples.

### roam-history — `/subpackageRoam/history/index`

Screenshots: none.

States: normal, loading, error, partial, local, empty, in-progress, signed-out.

Gaps: fog colors are 已点亮区域 `#8C88FF` and 仍有迷雾 `#1D2233`. The fog map no longer pushes another page. Totals and route cards are sample records. Summary label is 家店. Card label is 探店.

### roam-nearby — `/subpackageRoam/nearby/index`

Screenshots: none. Checked in the simulator: map, chips 全部 / 主题队伍 / 地点玩法 / 商家, map/list toggle, header `附近 · 2 支队伍 · 1 处地点`, bottom cards.

States: normal, list, teams, wide, loading, empty, list-empty, error, denied, team, team-ticket, team-joined, team-pending, team-rejected, leader, leader-empty, filter, filter-shop, poi, poi-back, poi-expand, poi-game, poi-hint, poi-src, fail, cam, cam-full.

Gaps: the titled list, the plus button, 发起组队, and the slide-up dock were removed. Sample rows are 外滩夜行, 苏州河胶片小队, and catalog place 山阴路 (里弄建筑 / 街巷漫步). Range options are 1 / 3 / 5 / 10 / 20 km, default 20 公里. Map styles are 白 / 黑 / 纸本 / 2077. The my-teams corner has no count until the API returns one. The place card's game steps are the three source step strings (到场拍照, 观察答题, 收藏勋章), not a photographed challenge.

### citynode-code — `/subpackageRoam/citynode-code/index`

Screenshots: none. Checked in the simulator: QR, countdown, 出示给商家扫码领券.

States: normal, loading, error, error-issue, error-qr, error-ttl, missing-param, signed-out.

Gaps: the page's missing state uses the empty-component default 链接已失效, with 返回. The scene component's own string 这个核销码无法打开 is not what this page renders. Guests see 登录后查看 and 登录, with no extra sentence. Errors are 网络异常，请稍后重试 / 暂时无法生成核销码，请稍后重试 / 核销码二维码没能生成，请重试 / 核销码有效期未确认，请重新生成. The ready card does not show a short code or 立即刷新. The embedded voucher in the source has no close glyph; the prototype keeps an X so the phone frame can leave the page.

### roam-record — `/subpackageRoam/session/index`

Screenshots: none. Checked in the simulator: title 本次漫游, route card, stats.

States: normal, loading, error, missing-param, shared-loading, gone, no-track, server-fact, no-places, no-rewards, share-open-error, share-drawing, share-no-track, share-private, share-nolink, share-fail, share-unmade, share-denied.

Gaps: replay starts with an empty progress label and fills only while playing. No-track and server-fact use the two source sentences. Server-fact hides 分享足迹卡. Place rows say 点亮 and do not push another page. Stats and the medal name 老城慢行者 are the existing session sample.

### city-stamp — `/subpackageRoam/citystamp/index`

Screenshots: none. Checked in the simulator: the shared viewfinder on the map, copy 正在打开相机.

States: cam, cam-denied, cam-fail, cam-full, normal, sending, print, print-empty, album-denied, mail-fail, save-miss, exchange-fail, print-guard, print-noimg.

Gaps: write and print already followed the source (投进信箱, 换 TA 那张…, 还没有可以换的票, 这一站的某个人, scratch-to-reveal). The camera step now uses `cy-proto-cam` copy instead of a custom frame. Camera errors are 相机没授权，去设置里打开 and 相机无法打开，去设置里检查权限. The sample stop is still 芙城公园 · 老门柱. The printed line 雨天走后门，屋檐能躲雨 is sample caption text, not a screenshot.

## Not rebuilt this pass

These still use the previous prototype and were not given a 12-17 review entry:

- `poi-detail` (`/subpackageRoam/poi-detail/index`, scene `scene-roam-poi-detail`). The page still shows the merchant sample (share in the nav, 河边的那杯咖啡, 招牌主推, named reviews). The scene's real branches — 暂无评分，等你来体验, 暂无导航, 节点已下线, 出示核销码, 继续答题, 评价暂时无法读取, 页面暂时无法显示 — are not all reachable.
- Passport tiles: `p3-stamp-album`, `p3-badge-wall`, `tools-goals`, `tools-monthly-recap`, `growth` (`/subpackageP3/pages/growthcenter/index/index`).
- `roam-passport` in `proto/pages/roam-journey/passport.js` still has its own stats and a `mist` state. The roam home does not call it. The home passport tab is the one matched to `roam__passport.jpg`.
