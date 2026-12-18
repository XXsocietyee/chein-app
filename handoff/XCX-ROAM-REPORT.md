# XCX-ROAM report (second pass)

Branch `proto/xcx-roam`. Not pushed. `proto/refs/xcx/` was checked out from `origin/proto/xcx-shots` and left untracked. Do not commit it.

Ground truth: the jpgs plus `proto/refs/xcx/INDEX.md`, then the read-only mini-program at `/Users/fanning/chengyin-promo/chengyinhub-xcx`. Roam home scale is `rpx * 402/750`. Checked on `http://127.0.0.1:8771` (and a fresh `:8772` when Safari was holding an old script) in simulator `2337B386-AC5F-4417-B8B8-012A8DB888BD`. The island reading `420 m / 42:00` is the simulator Live Activity, not the prototype.

The first-pass note that only `roam__start.jpg` and `roam__passport.jpg` exist is stale. INDEX maps a shot for every roam page below except growth.

## roam — `/pages/roam/index`

Shots: `roam__start.jpg`, `roam__passport.jpg`, plus the `roam__map__*`, `roam__start__*`, `roam__passport__*`, and `roam__scene-*` set in INDEX. Live page id is `roam` (`xcx-roam-root.js`). INDEX still names the older ids `roam-start` / `roam-session` / `roam-passport`.

Start tab matches the shot: avatar, 漫游, 开始漫游 / 漫游护照, green 开始漫游 and blue 打开地图 tickets, two 圣诞颂歌 / 城市定向 cards. Passport copy matches: fog line, the three riddle lines, stats 3 漫游 / — 探店 / 3 活跃日 / 0.1 公里.

Settle (`arrive`, `share`) was not captured. The sample 6 处到达 / 1.4 公里 / 上海 / 12月17日 17:40 is gone. The screen now shows the source empty shape: 自由漫游, 0, 0.0 公里, 00:00, 0%, 0 邮票, 0 探索值, 0 勋章（枚）. Share swatches are the source colors `#121317 #20283A #3A2A1E #2E2A6B`, watermark `城瘾 · CityFog`, and the channel row includes 更多. 发到广场 stays off because the source only draws it when `share.communityWrite` is set. Map HUD states were matched in `6f993f776` and were not re-shot one by one this pass.

## official-routes — `/subpackageRoam/official-routes/index`

Shots: `subpackageRoam-official-routes__normal.jpg`, `__scroll1.jpg`, `__empty__sim.jpg`, `__error__sim.jpg`, `__loading__sim.jpg`.

The captured list is the mini-program list. Sample names such as 老城慢行 and the removed 圣诞寻树 card are not on this page.

## official-route — `/subpackageRoam/official-route/index`

Shots: `subpackageRoam-official-route__normal.jpg` (外滩夜线, id 1), `__error__sim.jpg`, `__loading__sim.jpg`, `__notfound__sim.jpg`.

Nodes for id 1 only: 外滩观景台, 外白渡桥, 东方明珠对岸, 十六铺码头. No cover, no node sheet. Other presets show 这条线路还没有节点. Error and loading keep the 外滩夜线 title because those shots were `setData` on the open page. Cold miss is 这条线路不存在或已下架. 武康路 / 豫园 node lists and topic-detail were not captured.

## my-teams — `/subpackageRoam/my-teams/index`

Shots: `__normal.jpg` (mine empty), `__open.jpg` (nearby empty), `__error__sim.jpg`, `__guest__sim.jpg`.

Empty mine: 还没有队伍, 去地图找队伍, no people icon, no zero stats. Nearby: 附近暂时没有在招募的队伍. Guest: lock, 登录后查看, 登录. Error: 队伍获取失败 · 轻点重试. States `rows` and `nearby-rows` still hold uncaptured sample rows so the review panel can open a list.

## roam-history — `/subpackageRoam/history/index`

Shots: `__normal.jpg`, `__scroll1.jpg`, `__error__sim.jpg`.

Three captured cards. Summary 0.1 km / 3 次漫游 / — 家店 / 97:07. No fog map. Empty uses the two-layer illustration and 出发第一次漫游.

## roam-nearby — `/subpackageRoam/nearby/index`

Shots: `__normal.jpg`, `__list.jpg`, `__range.jpg`, `__error__sim.jpg`, `__no-permission__sim.jpg`.

Captured map and list are empty: 附近暂无节点, range `范围 20 公里内 · N 个`, range sheet 确定 with 20 km selected. Error card is 附近信息获取失败 + 重试. Denied card is 当前内容无法查看 + 重试. Both sit over the map with the chip row, matching the shots. Team, leader, and place sheets are source branches with no captured row, so their copy is the component text, not a photographed card.

## city-stamp — `/subpackageRoam/citystamp/index`

Shots: `__write__sim.jpg`, `__print__sim.jpg`, `__print-empty__sim.jpg`, `__cam.jpg`.

Write and print use 山阴路. Counter 5/30, line 山阴路的风, footer 山阴路 / 18:27. The write shot does not paint the mailbox, so the mailbox is hidden on that state. `assets/xcx/stamp-route.svg` is a stand-in for the route chart. The print hint stays the default 把它拖进信箱，或点下面 because the capture `setData` did not change it.

## roam-record — `/subpackageRoam/session/index`

Shot: `subpackageRoam-session__notfound.jpg`.

`notfound` is the missing-session screen: 找不到这次漫游, 返回漫游历史. A successful session was not captured. Other session states are the source branches, not a photographed track.

## poi-detail — `/subpackageRoam/poi-detail/index`

Shot: `subpackageRoam-poi-detail__error.jpg` only.

Error is the full-screen sheet: 节点详情, 节点无法打开, the server sentence about the Long id `sh-shanyin-road`, white 重试. The source page is a thin deep-link shell. There is no successful node shot, so the normal state is still the old sample 河边的那杯咖啡. It was not replaced with a new design.

## citynode-code — `/subpackageRoam/citynode-code/index`

Shots: `__missing.jpg`, `__loading__sim.jpg`.

Missing: info mark, 链接已失效, white 返回. Loading: white voucher, spinner, 出示给商家扫码领券. Refs now point at those two files. A issued QR was not captured.

## p3-badge-wall — `/subpackageP3/pages/badge-wall/index/index`

Shots: `__normal.jpg`, `__sheet.jpg`, `__empty__sim.jpg`, `__error__sim.jpg`.

Normal matches the shot: album head, ring 9 / 共 18, section 已点亮, 开始在场 (2026-09-28), 完成一程 (2026-12-18), and two etching tiles whose names sit under the home indicator and were not invented. Pins are crops of the jpgs (`badge-arrival.png`, `badge-route.png`, `badge-etch.jpg`), not canvas exports. The other lit badges and the 未解锁 section are off-screen. Empty has no album head and no illustration: 还没有点亮勋章, 去探索. Error has the illustration and 勋章数据没有到达. Confirmed in the simulator.

## p3-stamp-album — `/subpackageP3/pages/stamp-album/index/index`

Shots: `__normal.jpg`, `__empty__sim.jpg`, `__error__sim.jpg`, `__loading__sim.jpg`, `__no-permission__sim.jpg`.

The account has 0 stamps, so normal and empty are the same: album head, 还没有邮票, 打开集邮相机, no count and no collage. The file named no-permission is the login gate (登录后查看自己的册子). The real non-login denial (当前身份不能查看, no button) has no shot. Next-page and page-failed are the footer lines only, because no stamp row was captured.

## tools-goals — `/subpackageTools/exploration-goals/index`

Shots: `__normal.jpg`, `__create.jpg`, `__error__sim.jpg`.

Normal is the empty screen: 我的目标, illustration, 还没有探索目标, white plus. Confirmed in the simulator. Error is the banner 目标列表没有读到, no illustration. Create uses the capture day 2026-12-18 (week through 12-21, month through 2027-01-01, 30 days through 2027-01-17), target 5, 本月 selected. The prototype clock is still 2026-12-11. Signed-out follows the source guest banner 请先登录 with no retry, and was not shot. A saved goal row was not captured.

## tools-monthly-recap — `/subpackageTools/monthly-recap/index`

Shots: `__normal.jpg`, `__empty__sim.jpg`, `__error__sim.jpg`, `__no-permission__sim.jpg`.

December 2026 is the captured month: hero 1 次路线完成, 0 首次地点, 0 城市签, chip 路线, 每周路线, only 第3周 has a bar and the number 1, row 圣诞颂歌 / 12/18 · 路线. Non-peak week numbers are omitted (the source hides them). Other months, and the 首次地点 / 城市签 rows, were not captured. The footnote and 读取下一页 are not in the wxml, so they are not on the page. Signed-out uses 请先登录后使用 + 重试, then the empty line. Confirmed in the simulator. The 圣诞颂歌 row sits under the Safari toolbar on the simulator; it is in the page and visible in a taller capture.

## growth — `/subpackageP3/pages/growthcenter/index/index`

No screenshot.

Rebuilt from `growthcenter/index.wxml`. Removed the invented 450 积分, 总积分榜 · 第 2 名, Lv.6 城市探索者, 探索值 1,280, 完成路线 3, 探索距离 42.6 km, the sample badge list, the 夜行者 banner, and the member-lane level card that `zz-opt.js` was injecting.

Normal and empty are the source new-player shell: score 0 积分, 总积分榜, 查看榜单, footprint hidden, 还没有点亮任何徽章, 去探索. Loading is skeletons. Error is footprint dashes plus 成长数据没有加载出来 and 重试. Signed-out and no-permission use the source lock copy. The avatar slot is `assets/avatar.jpg` because the growth screen was not captured. The badge wall shows this account has 9 lit badges, so a real open of growth would not be this empty. Those rows, the score, and the rank were not invented.

## Review notes

`proto/pages/core/00-review-status.js` lists each rebuilt page as `redesign` / `pending` / `12-17`, including `poi-detail` and `growth`.
