# Cloud QA results: guest-route-sweep-qa-testing

Chat slug: `guest-route-sweep-qa-testing`

Batch: L-V0 guest part (V09, V94, V44) plus Maestro `r31-offline`.

## Run 1 — first guest batch

| Field | Value |
|---|---|
| Date | 2026-12-19, America/Los_Angeles |
| Build | Debug `origin/qa/parity-1219` @ `7a8a0fbd7ad19eb21eb05b40cb556e90427bb293` |
| Simulator | iPhone 17, iOS 27.2, UDID `20AA3BDB-0867-4013-9038-76D078BDC21D` |
| Host | TEST only: `--e2e-test-host https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech` |
| Account | Guest, signed out |
| Flags at start | `communityPostRead` true, `communityPostWrite` false, `userInvoice` true, `clubMembership` false, `finishNearbyRoute` true |
| Batch verdict | **FAIL** |

The 216 original V09 PNGs were captured during the sweep. After the session those files were no longer on disk. Surviving evidence is the JPEG set under `QA/cloud/shots/guest-route-sweep-qa-testing/`. Rows without a surviving JPEG say `first-run PNG not retained`.

Discord `dc-*` rows were recorded as NOTE in the first report because L07 is preview-only. They are listed here as PASS: the expected guest result is `无法打开此页面` + `首页`.

## Batch feature IDs

| Feature ID | Result | Evidence | Screenshots |
|---|---|---|---|
| V09 | FAIL | 216/216 opened. 0 blank. 0 sample markers. 1 crash (`city-stamp`). 65 FAIL, 151 PASS after mapping Discord NOTE to PASS. Close controls were usually an X or chevron; OCR could not score missing back. | `v09_city_stamp_crash.jpg`, `v09_guest_home.jpg` |
| V94 | FAIL | Guest three-way split failed on most screens. Nearby offline copy differed. Official route showed the same `线路加载失败` online, offline, and for a bad id. Post detail failed once on TLS, then loaded. Real 403 needs a signed account. | `v94_my_projects_offline.jpg`, `v94_nearby_offline.jpg`, `v94_leaderboard_offline_signin.jpg`, `v94_official_route_failed.jpg`, `v94_post_detail_tls_fail.jpg`, `v94_post_detail_retest_ok.jpg` |
| V44 | FAIL | Restore dialog appears on a guest launch and says a login is still kept. Topic 更多 did not open a sheet. Bad topic shows `链接已失效` + `返回`. Unsupported link shows `无法打开此页面` + `首页`. Offline home shows the banner + `重试连接`. | `v44_restore_dialog_guest.jpg`, `v44_topic_restore_dialog.jpg`, `v44_topic_missing.jpg`, `v44_unsupported_link.jpg`, `v44_home_offline_banner.jpg` |
| r31-offline | FAIL | Maestro wait for `tab.home` failed: restore dialog covered home, and the dock id is not `tab.home`. After `稍后`, offline banner and `重试连接` were visible. | `v44_restore_dialog_guest.jpg`, `v44_home_offline_banner.jpg` |
| r33-popups | LOCAL | Flow needs a signed-in account. Guest subset is under V44. | — |
| S03 | SKIPPED | Release sample-data gate. This batch was a Debug guest run. V09 OCR found 0 sample markers. | — |
| 9.0.1-2 | SKIPPED | Hard-coded festival card. Not opened as a live roam session in the guest sweep. OCR found 0 hits for `外滩夜行节` / `集体进度 68%`. | — |
| 9.0.1-3 | SKIPPED | Hard-coded team code. Guest team pages were sign-in gated. OCR found 0 hits for `TEAM-7K3Q-9M`. | — |
| 9.0.1-5 | SKIPPED | Coupon threshold copy. Guest coupon wallet was a sign-in gate. OCR found 0 hits for `满 50 元可用`. | — |
| 9.0.1-6 | SKIPPED | Sample content in data files. Not opened as order detail. OCR found 0 sample markers on the 216 guest shots. | — |
| V94-403 | LOCAL | Real 403 / no-permission needs a signed account. Guest 403 is a sign-in gate. | — |

## V09 route sweep (216 ids)

Counts: 151 PASS, 65 FAIL, 0 BLOCKED, 0 SKIPPED. Crash: 1. Blank: 0. Sample markers: 0.

| # | Feature ID | Result | Evidence | Screenshots |
|---|---|---|---|---|
| 001 | `order-list` | PASS | Guest sign-in gate: 我的订单 / 登录后查看订单 / 登录 | first-run PNG not retained |
| 002 | `order-detail` | PASS | Guest sign-in gate: 订单详情 / 登录后查看订单 | first-run PNG not retained |
| 003 | `refund` | PASS | Guest sign-in gate: 我的订单 / 登录后查看订单 | first-run PNG not retained |
| 004 | `ticket-wallet` | PASS | Guest sign-in gate: 票夹 / 登录后查看票夹 | first-run PNG not retained |
| 005 | `ticket-detail` | PASS | Guest sign-in gate: 票夹 / 登录后查看票夹 | first-run PNG not retained |
| 006 | `coupon-wallet` | PASS | Guest sign-in gate: 优惠券 / 登录后查看我的优惠券 | first-run PNG not retained |
| 007 | `coupon-detail` | FAIL | Opened 我发布的优惠券, not coupon detail | first-run PNG not retained |
| 008 | `published-coupons` | PASS | Guest sign-in gate: 请登录后管理优惠券 | first-run PNG not retained |
| 009 | `my-projects` | PASS | Guest sign-in gate: 登录后查看我的项目 | first-run PNG not retained |
| 010 | `project-detail` | PASS | 这个项目已不在这里打开 | first-run PNG not retained |
| 011 | `info-guide` | PASS | 城瘾玩法 guide opened | first-run PNG not retained |
| 012 | `info-detail` | FAIL | 暂时无法显示 + 重试 | first-run PNG not retained |
| 013 | `earnings` | PASS | Guest sign-in gate: 登录后查看账户收益 | first-run PNG not retained |
| 014 | `income-detail` | PASS | Guest sign-in gate: 登录后查看收益明细 | first-run PNG not retained |
| 015 | `earnings-analysis` | FAIL | 暂时无法查看分析 | first-run PNG not retained |
| 016 | `template-detail` | PASS | 找不到这个玩法 + 返回 | first-run PNG not retained |
| 017 | `topic-preview` | PASS | 找不到这个玩法 + 返回 | first-run PNG not retained |
| 018 | `topic-template-detail` | PASS | 找不到这个玩法 + 返回 | first-run PNG not retained |
| 019 | `template-shelf` | PASS | 模板 / 主题 / 玩法 | first-run PNG not retained |
| 020 | `topic-detail` | PASS | Live 外滩钟声 · 老城寻踪三章, back present | `v09_topic_992001.jpg` |
| 021 | `topic-tickets` | PASS | Same live topic page | first-run PNG not retained |
| 022 | `my-templates` | PASS | Guest sign-in gate | first-run PNG not retained |
| 023 | `invoice-list` | FAIL | 该页面暂未开放 while userInvoice is true | first-run PNG not retained |
| 024 | `invoice-apply` | FAIL | 该页面暂未开放 | first-run PNG not retained |
| 025 | `invoice-detail` | FAIL | 该页面暂未开放 | first-run PNG not retained |
| 026 | `invoice-titles` | FAIL | 该页面暂未开放 | first-run PNG not retained |
| 027 | `invoice-title-edit` | FAIL | 该页面暂未开放 | first-run PNG not retained |
| 028 | `points-history` | PASS | Guest sign-in gate | first-run PNG not retained |
| 029 | `withdraw-history` | FAIL | 提现记录加载失败; guest was not sent to sign-in | first-run PNG not retained |
| 030 | `withdraw-apply` | FAIL | Opened 提现记录 failure, not the apply form | first-run PNG not retained |
| 031 | `play-kit` | PASS | Landed on MP home | first-run PNG not retained |
| 032 | `play-arrive` | PASS | 这个旅程暂时不能游玩 | first-run PNG not retained |
| 033 | `play-scan` | PASS | 这个旅程暂时不能游玩 | first-run PNG not retained |
| 034 | `play-proof` | PASS | 这个旅程暂时不能游玩 | first-run PNG not retained |
| 035 | `play-lead` | PASS | 这个旅程暂时不能游玩 | first-run PNG not retained |
| 036 | `play-sensor` | PASS | 这个旅程暂时不能游玩 | first-run PNG not retained |
| 037 | `play-merchant` | PASS | 链接已失效 + 返回 | first-run PNG not retained |
| 038 | `play-circle` | PASS | 这个旅程暂时不能游玩 | first-run PNG not retained |
| 039 | `play-hub` | PASS | Redirected to 漫游 sign-in gate | first-run PNG not retained |
| 040 | `play-recap` | PASS | Guest sign-in gate: 登录后查看战报 | first-run PNG not retained |
| 041 | `fe-play` | PASS | Redirected to order sign-in gate | first-run PNG not retained |
| 042 | `free-explore` | PASS | Guest sign-in gate | first-run PNG not retained |
| 043 | `poi-challenge` | PASS | 挑战暂时打不开 + 返回地图 | first-run PNG not retained |
| 044 | `playkit-holder` | PASS | Landed on MP home | first-run PNG not retained |
| 045 | `club-detail` | PASS | MP path opened club 7006 with 加入 | `v09_club_7006_mp.jpg` |
| 046 | `club-members` | PASS | Club 7006 overview; members gated until join | first-run PNG not retained |
| 047 | `club-mine` | FAIL | 俱乐部列表加载失败; POST /prod-api/api/club/home notConfigured | `v09_clubs_list_failed.jpg` |
| 048 | `club-badges` | FAIL | 该页面暂未开放 | first-run PNG not retained |
| 049 | `club-apply` | PASS | Guest sign-in gate | first-run PNG not retained |
| 050 | `club-create` | FAIL | Guest skeleton, no sign-in gate | first-run PNG not retained |
| 051 | `club-edit` | FAIL | Guest skeleton on 编辑资料 | first-run PNG not retained |
| 052 | `club-enroll` | PASS | 请登录后继续 + 重新加载 | first-run PNG not retained |
| 053 | `club-join-requests` | PASS | Opened 入会申请 | first-run PNG not retained |
| 054 | `club-roles` | PASS | 请登录后继续 + 重试 | first-run PNG not retained |
| 055 | `club-group-code` | FAIL | 团核销码无法打开 / 场次加载失败 | first-run PNG not retained |
| 056 | `club-notify` | FAIL | Guest opened 群发通知 form | first-run PNG not retained |
| 057 | `club-transfer` | PASS | 请登录后继续 + 重试 | first-run PNG not retained |
| 058 | `club-ai-plan` | PASS | Club 7006 overview | first-run PNG not retained |
| 059 | `home-feed` | PASS | MP home, documented mapping | first-run PNG not retained |
| 060 | `topic-list` | PASS | MP home, CheinRoute mapping | first-run PNG not retained |
| 061 | `activity-list` | FAIL | 官方活动暂不可用 | first-run PNG not retained |
| 062 | `merchant-intro` | PASS | Guest sign-in gate | first-run PNG not retained |
| 063 | `search` | PASS | Search opens; 暂时无法保存搜索历史 | first-run PNG not retained |
| 064 | `search-results` | PASS | Search results open | first-run PNG not retained |
| 065 | `search-map` | PASS | Map search opened | first-run PNG not retained |
| 066 | `city-picker` | FAIL | Opened search, not a city picker | first-run PNG not retained |
| 067 | `square` | FAIL | 社区暂未开放 while communityPostRead is true | `v09_square_community_closed.jpg` |
| 068 | `my-likes` | PASS | Guest sign-in gate | first-run PNG not retained |
| 069 | `notifications` | FAIL | Landed on MP home | first-run PNG not retained |
| 070 | `notify-settings` | PASS | Settings with guest account gate | first-run PNG not retained |
| 071 | `scan-entry` | FAIL | Landed on MP home | first-run PNG not retained |
| 072 | `character` | FAIL | 暂时无法显示角色卡 | first-run PNG not retained |
| 073 | `orient-score` | PASS | 请登录本人账号查看对局 | first-run PNG not retained |
| 074 | `badges` | PASS | Guest sign-in gate | first-run PNG not retained |
| 075 | `badge-3d` | PASS | 链接已失效 + 返回 | first-run PNG not retained |
| 076 | `growth` | PASS | Guest sign-in gate | first-run PNG not retained |
| 077 | `leaderboard` | PASS | Guest sign-in gate | first-run PNG not retained |
| 078 | `video-bounty` | FAIL | Page reachable and 读取失败; P46 says hidden in v1 | first-run PNG not retained |
| 079 | `collection-book` | PASS | Guest sign-in gate | first-run PNG not retained |
| 080 | `report` | PASS | Guest sign-in gate | first-run PNG not retained |
| 081 | `report-list` | PASS | Guest sign-in gate | first-run PNG not retained |
| 082 | `report-detail` | PASS | Guest sign-in gate | first-run PNG not retained |
| 083 | `complaint` | PASS | 页面已关闭，请返回后重新打开 | first-run PNG not retained |
| 084 | `appeal` | PASS | Guest sign-in gate | first-run PNG not retained |
| 085 | `invite` | PASS | Guest sign-in gate | first-run PNG not retained |
| 086 | `activity-detail` | FAIL | 暂时无法查看此活动 for 992031 | `v09_activity_detail_unavailable.jpg` |
| 087 | `official-detail` | FAIL | 官方活动暂不可用 | first-run PNG not retained |
| 088 | `checkout` | FAIL | Club-join copy, not checkout | first-run PNG not retained |
| 089 | `checkout-success` | PASS | Ticket-wallet sign-in gate | first-run PNG not retained |
| 090 | `participant-pick` | PASS | Guest sign-in gate | first-run PNG not retained |
| 091 | `roam-start` | PASS | 漫游 sign-in gate | first-run PNG not retained |
| 092 | `roam-session` | FAIL | 该页面暂未开放 | first-run PNG not retained |
| 093 | `roam-map` | PASS | 漫游 sign-in gate | first-run PNG not retained |
| 094 | `roam-nearby` | FAIL | 附近信息获取失败 + 重试 | first-run PNG not retained |
| 095 | `poi-detail` | PASS | 请登录后继续 | first-run PNG not retained |
| 096 | `official-routes` | FAIL | 线路加载失败 + 重试 | `v94_official_route_failed.jpg` |
| 097 | `official-route` | FAIL | 线路加载失败 + 重试 | `v94_official_route_failed.jpg` |
| 098 | `profile-edit` | PASS | Guest sign-in gate | first-run PNG not retained |
| 099 | `crop` | PASS | 没有可裁剪的图片 | first-run PNG not retained |
| 100 | `user-profile` | FAIL | 暂时无法显示 for user 9001 | first-run PNG not retained |
| 101 | `follow-list` | FAIL | 该页面暂未开放 | `v09_me_not_open.jpg` |
| 102 | `address-list` | PASS | Guest sign-in gate | first-run PNG not retained |
| 103 | `address-edit` | PASS | Guest sign-in gate | first-run PNG not retained |
| 104 | `settings` | PASS | Settings with guest account gate | first-run PNG not retained |
| 105 | `about` | PASS | 关于 / 版本 1.0.0 (24) | first-run PNG not retained |
| 106 | `marketing` | PASS | 营销消息与优惠券 | first-run PNG not retained |
| 107 | `privacy` | PASS | Privacy page opened | first-run PNG not retained |
| 108 | `legal` | PASS | 用户服务协议 opened | first-run PNG not retained |
| 109 | `deregister` | PASS | Guest sign-in gate | first-run PNG not retained |
| 110 | `team-create` | PASS | Guest sign-in gate | first-run PNG not retained |
| 111 | `team-detail` | PASS | Guest sign-in gate | first-run PNG not retained |
| 112 | `team-join` | PASS | 加入队伍 code form | first-run PNG not retained |
| 113 | `my-teams` | PASS | 需要定位才能看附近的队伍 | first-run PNG not retained |
| 114 | `club-topic-detail` | PASS | 请登录后继续 + 重试 | first-run PNG not retained |
| 115 | `club-topic-story` | PASS | 请登录后继续 + 重试 | first-run PNG not retained |
| 116 | `publish-template` | PASS | Guest sign-in gate | first-run PNG not retained |
| 117 | `template-editor` | PASS | Guest sign-in gate | first-run PNG not retained |
| 118 | `publish-activity` | FAIL | Guest opened 发布活动 editor | `v09_publish_activity_guest.jpg` |
| 119 | `publish-topic` | FAIL | Guest opened 编辑主题 | first-run PNG not retained |
| 120 | `project-edit` | FAIL | Guest opened topic editor | first-run PNG not retained |
| 121 | `publish-map` | FAIL | Guest opened topic editor | first-run PNG not retained |
| 122 | `topic-pricing` | FAIL | 该页面暂未开放 | first-run PNG not retained |
| 123 | `topic-pricing-partner` | FAIL | 该页面暂未开放 | first-run PNG not retained |
| 124 | `topic-merchant-info` | PASS | 请重新登录后继续 | first-run PNG not retained |
| 125 | `topic-merchant-apply` | PASS | 请重新登录后继续 | first-run PNG not retained |
| 126 | `game-import` | PASS | Template shelf | first-run PNG not retained |
| 127 | `monopoly` | PASS | 这个旅程暂时不能游玩 | first-run PNG not retained |
| 128 | `city-fog` | PASS | 这个旅程暂时不能游玩 | first-run PNG not retained |
| 129 | `orienteering` | PASS | 这个旅程暂时不能游玩 | first-run PNG not retained |
| 130 | `play-session` | PASS | 这个旅程暂时不能游玩 | first-run PNG not retained |
| 131 | `play-nav` | PASS | 这个旅程暂时不能游玩 | first-run PNG not retained |
| 132 | `theme-picker` | PASS | Template shelf | first-run PNG not retained |
| 133 | `theme-editor` | PASS | Guest sign-in gate | first-run PNG not retained |
| 134 | `xmas-intro` | FAIL | Landed on MP home | first-run PNG not retained |
| 135 | `xmas-hunt` | PASS | 这个旅程暂时不能游玩 | first-run PNG not retained |
| 136 | `club-workbench` | PASS | Club 7006 overview | first-run PNG not retained |
| 137 | `club-checkin` | PASS | 请登录后继续 | first-run PNG not retained |
| 138 | `club-customers` | PASS | 请登录后继续 | first-run PNG not retained |
| 139 | `club-customer-detail` | PASS | 请登录后继续 | first-run PNG not retained |
| 140 | `club-settlement` | FAIL | 无法打开此页面 | first-run PNG not retained |
| 141 | `club-payout` | FAIL | 无法打开此页面 | first-run PNG not retained |
| 142 | `club-event-ops` | PASS | 活动运营暂时不可用 + 重新加载 | first-run PNG not retained |
| 143 | `club-governance` | PASS | 请登录后继续 | first-run PNG not retained |
| 144 | `club-director` | PASS | 请登录后继续 | first-run PNG not retained |
| 145 | `dc-events` | PASS | L07 preview-only; 无法打开此页面 + 首页 | `v09_dc_events_unsupported.jpg` |
| 146 | `dc-event` | PASS | L07 preview-only; 无法打开此页面 + 首页 | first-run PNG not retained |
| 147 | `dc-calendar` | PASS | L07 preview-only; 无法打开此页面 + 首页 | first-run PNG not retained |
| 148 | `dc-event-create` | PASS | L07 preview-only; 无法打开此页面 + 首页 | first-run PNG not retained |
| 149 | `dc-channel-create` | PASS | L07 preview-only; 无法打开此页面 + 首页 | first-run PNG not retained |
| 150 | `dc-category-create` | PASS | L07 preview-only; 无法打开此页面 + 首页 | first-run PNG not retained |
| 151 | `dc-channel-settings` | PASS | L07 preview-only; 无法打开此页面 + 首页 | first-run PNG not retained |
| 152 | `dc-server-create` | PASS | L07 preview-only; 无法打开此页面 + 首页 | first-run PNG not retained |
| 153 | `dc-join` | PASS | L07 preview-only; 无法打开此页面 + 首页 | first-run PNG not retained |
| 154 | `dc-search` | PASS | L07 preview-only; 无法打开此页面 + 首页 | first-run PNG not retained |
| 155 | `dc-notify` | PASS | L07 preview-only; 无法打开此页面 + 首页 | first-run PNG not retained |
| 156 | `dc-roles` | PASS | L07 preview-only; 无法打开此页面 + 首页 | first-run PNG not retained |
| 157 | `dc-role-edit` | PASS | L07 preview-only; 无法打开此页面 + 首页 | first-run PNG not retained |
| 158 | `dc-server-profile` | PASS | L07 preview-only; 无法打开此页面 + 首页 | first-run PNG not retained |
| 159 | `market` | FAIL | 通行证 加载失败; P44 expects 通行证暂未开放 | first-run PNG not retained |
| 160 | `market-pass` | PASS | 商品不存在或已下架 | first-run PNG not retained |
| 161 | `market-pass-order` | PASS | 链接已失效 + 返回 | first-run PNG not retained |
| 162 | `market-membership` | FAIL | 加载失败 | first-run PNG not retained |
| 163 | `market-library` | PASS | 主题库暂未加载 + 重试 | first-run PNG not retained |
| 164 | `market-gift` | PASS | 链接已失效 + 返回 | first-run PNG not retained |
| 165 | `pass-reveal` | FAIL | 赢取你的钥匙 animation | first-run PNG not retained |
| 166 | `participation-list` | PASS | Guest sign-in gate | first-run PNG not retained |
| 167 | `participation-detail` | PASS | Guest sign-in gate | first-run PNG not retained |
| 168 | `journey-report` | PASS | Guest sign-in gate | first-run PNG not retained |
| 169 | `journey-landing` | PASS | 邀请链接无效 | first-run PNG not retained |
| 170 | `journey-seats` | PASS | Guest sign-in gate | first-run PNG not retained |
| 171 | `journey-promo` | PASS | Guest sign-in gate | first-run PNG not retained |
| 172 | `journey-settle` | PASS | Guest sign-in gate | first-run PNG not retained |
| 173 | `journey-xmas` | FAIL | Landed on MP home | first-run PNG not retained |
| 174 | `journey-xmas-city` | FAIL | Landed on MP home | first-run PNG not retained |
| 175 | `p3-badge-wall` | PASS | Guest sign-in gate | first-run PNG not retained |
| 176 | `p3-badge-3d` | PASS | 链接已失效 + 返回 | first-run PNG not retained |
| 177 | `p3-stamp-album` | PASS | Guest sign-in gate | first-run PNG not retained |
| 178 | `p3-stamp-camera` | PASS | 暂时无法在这里使用相机 | first-run PNG not retained |
| 179 | `p3-object-cards` | PASS | Guest sign-in gate | first-run PNG not retained |
| 180 | `roam-passport` | PASS | Guest sign-in gate | first-run PNG not retained |
| 181 | `roam-history` | PASS | Guest sign-in gate | first-run PNG not retained |
| 182 | `roam-record` | PASS | Guest sign-in gate | first-run PNG not retained |
| 183 | `city-stamp` | FAIL | Crash to SpringBoard; Fatal error: No ObservableObject of type AppSession found | `v09_city_stamp_crash.jpg` |
| 184 | `citynode-code` | PASS | 暂时无法出示核销码 | first-run PNG not retained |
| 185 | `tools-monthly-recap` | PASS | 请登录后继续 | first-run PNG not retained |
| 186 | `tools-goals` | PASS | 请登录后继续 | first-run PNG not retained |
| 187 | `tools-anniversary` | PASS | 请登录后继续 | first-run PNG not retained |
| 188 | `tools-export` | PASS | 请登录后继续 | first-run PNG not retained |
| 189 | `home` | PASS | MP home with 你好 / 我的票夹 | `v09_mp_home_guest_tickets.jpg` |
| 190 | `roam` | PASS | 漫游 sign-in gate | first-run PNG not retained |
| 191 | `clubs` | FAIL | 俱乐部列表加载失败 | `v09_clubs_list_failed.jpg` |
| 192 | `post-feed` | FAIL | 社区暂未开放 | `v09_square_community_closed.jpg` |
| 193 | `template` | PASS | Template shelf | first-run PNG not retained |
| 194 | `me` | FAIL | 该页面暂未开放 | `v09_me_not_open.jpg` |
| 195 | `channel` | FAIL | 消息暂不可用 | first-run PNG not retained |
| 196 | `login` | FAIL | 该页面暂未开放 | `v09_me_not_open.jpg` |
| 197 | `onb-hero` | FAIL | Landed on MP home | first-run PNG not retained |
| 198 | `onb-location` | FAIL | Landed on MP home | first-run PNG not retained |
| 199 | `onb-stamp` | PASS | Stamp camera unavailable on simulator | first-run PNG not retained |
| 200 | `onb-account` | FAIL | 该页面暂未开放 | `v09_me_not_open.jpg` |
| 201 | `impact-month` | PASS | 请登录后继续 | first-run PNG not retained |
| 202 | `impact-memory` | PASS | Guest sign-in gate | first-run PNG not retained |
| 203 | `safety-share` | PASS | Privacy page | first-run PNG not retained |
| 204 | `privacy-nearby` | PASS | Privacy page | first-run PNG not retained |
| 205 | `widgets-gallery` | FAIL | Landed on MP home | first-run PNG not retained |
| 206 | `im-list` | FAIL | 消息暂不可用 | first-run PNG not retained |
| 207 | `im-chat` | FAIL | 消息暂不可用 | first-run PNG not retained |
| 208 | `im-new` | FAIL | 消息暂不可用 | first-run PNG not retained |
| 209 | `friend-profile` | FAIL | 暂时无法显示 for user 9001 | first-run PNG not retained |
| 210 | `blocked-users` | PASS | Settings guest gate | first-run PNG not retained |
| 211 | `social-privacy` | PASS | Privacy page | first-run PNG not retained |
| 212 | `channel-create` | FAIL | 消息暂不可用 | first-run PNG not retained |
| 213 | `channel-chat` | FAIL | 消息暂不可用 | first-run PNG not retained |
| 214 | `channel-info` | FAIL | 消息暂不可用 | first-run PNG not retained |
| 215 | `post-detail` | FAIL | V09 shot 动态加载失败; later retest loaded post 1 | `v94_post_detail_tls_fail.jpg` |
| 216 | `post-compose` | FAIL | Square feed 社区暂未开放; composer did not open | `v09_square_community_closed.jpg` |

## V94 guest screens

| Feature ID | Result | Evidence | Screenshots |
|---|---|---|---|
| V94-my-projects | FAIL | Online and offline both showed `登录后查看我的项目` with no `重试`. | `v94_my_projects_offline.jpg` |
| V94-nearby | FAIL | Online: `附近信息获取失败` + `重试`. Offline: `当前离线，联网后再试一次` + `重试`. | `v94_nearby_offline.jpg` |
| V94-club-enroll | FAIL | Online and offline both showed `请登录后继续` + `重新加载`. | first-run PNG not retained |
| V94-post-detail | FAIL | Online shot hit TLS `-1200`, then a later retest loaded post 1. Offline relaunch still logged `GET /api/v1/community/posts/1 -> 200`. | `v94_post_detail_tls_fail.jpg`, `v94_post_detail_retest_ok.jpg` |
| V94-address-list | FAIL | Online and offline both showed the sign-in gate. | first-run PNG not retained |
| V94-leaderboard | FAIL | Online and offline both showed `登录后查看成长记录`. | `v94_leaderboard_offline_signin.jpg` |
| V94-official-route | FAIL | id `1` and `99999999`, online and offline, all showed `线路加载失败` + `重试`. No `[E2E]` request line. | `v94_official_route_failed.jpg` |
| V94-403 | LOCAL | Real 403 needs a signed account. | — |

## V44 guest pop-ups

| Feature ID | Result | Evidence | Screenshots |
|---|---|---|---|
| V44-restore | FAIL | Guest cold launch showed `暂时连不上服务器` with `稍后` / `重试`, and the copy said a login is still kept. | `v44_restore_dialog_guest.jpg`, `v44_topic_restore_dialog.jpg` |
| V44-topic-ok | PASS | Topic `992001` rendered; `更多` was visible. | `v09_topic_992001.jpg` |
| V44-topic-more | FAIL | `更多` was visible; tap did not open an action sheet. | first-run PNG not retained |
| V44-topic-missing | PASS | Bad topic showed `链接已失效` + `返回`. | `v44_topic_missing.jpg` |
| V44-club-nonmember | FAIL | `chein://club/7006` as guest showed `登录后查看俱乐部`. MP path `chein://mp/pages/club/detail/index?id=7006` showed club 7006 with `加入`. | `v09_club_7006_chein_scheme.jpg`, `v09_club_7006_mp.jpg` |
| V44-clubs-fail | FAIL | Clubs list showed `俱乐部列表加载失败`. Log: `POST /prod-api/api/club/home: notConfigured`. | `v09_clubs_list_failed.jpg` |
| V44-offline-home | PASS | Offline home showed the banner and `重试连接` after the restore dialog was dismissed. | `v44_home_offline_banner.jpg` |
| V44-unsupported | PASS | Unsupported link showed `无法打开此页面` + `首页`. | `v44_unsupported_link.jpg`, `v09_dc_events_unsupported.jpg` |

## Other guest findings from the same run

| Feature ID | Result | Evidence | Screenshots |
|---|---|---|---|
| guest-home-cold | PASS | Cold guest home showed CHEIN and `登录城瘾`. | `v09_guest_home.jpg` |
| guest-home-mp | FAIL | `chein://mp/pages/index/index` showed a different home with `你好` and `我的票夹`. | `v09_mp_home_guest_tickets.jpg` |

## New issues

| Severity | Where | What | File:line |
|---|---|---|---|
| P0 | `city-stamp` | Opening the city-stamp route crashes to SpringBoard. Log: `Fatal error: No ObservableObject of type AppSession found`. The camera destination builds `SessionRoamStampCameraView` without forwarding `AppSession`. | `App/SessionRoamMediaViews.swift:56` |
| P1 | `clubs`, `club-mine` | Guest clubs list shows `俱乐部列表加载失败`. Log: `[E2E] composition refused or failed POST /prod-api/api/club/home: notConfigured`. | `Core/ClubService.swift:19`, `CheinUI/Sources/L08Clubs/ClubRest.swift:561` |
| P1 | guest launch | Restore dialog `暂时连不上服务器` appears while signed out and claims a login is still kept. It covers home and blocks Maestro `tab.home`. | — |
| P1 | `me`, `login`, `onb-account`, `follow-list` | Guest open of `pages/member/index/index` shows `该页面暂未开放` when the route is not a root tab switch. | `App/MPReviewedPageScreen.swift:227` |
| P1 | `square`, `post-feed`, `post-compose` | Feed shows `社区暂未开放` while TEST `communityPostRead` is true. | `CheinUI/Sources/L02Discover/Square.swift:370`, `CheinUI/Sources/L06Messages/PostViews.swift:117` |
| P1 | `activity-list`, `activity-detail`, `official-detail` | Live activity pages show `官方活动暂不可用` / `暂时无法查看此活动` for fixture `992031`. | `CheinUI/Sources/L11Checkout/Catalog.swift:108` |
| P1 | `official-route`, `official-routes` | Online, offline, and bad id all show `线路加载失败`. No `[E2E]` request line. | `CheinUI/Sources/L03RoamLive/L03Model.swift:652`, `App/OfficialRouteViews.swift:38` |
| P1 | `publish-activity`, `publish-topic`, `project-edit`, `publish-map`, `club-notify` | Guest can open publish / notify editors with no sign-in gate. | — |
| P2 | `chein://club/7006` vs MP club path | Native club scheme shows `登录后查看俱乐部`. MP club path shows club 7006 with `加入`. | — |
| P2 | guest home | Cold home shows `登录城瘾`. MP home deep link shows `你好` / `我的票夹`. | — |
| P2 | `invoice-*` | Invoice pages show `该页面暂未开放` while TEST `userInvoice` is true. | — |
| P2 | V94 guest screens | Offline and online guest states collapse to the same sign-in gate on my-projects, club-enroll, address-list, and leaderboard. | — |
| P2 | V94 post detail | `--e2e-force-offline` did not block `GET /api/v1/community/posts/1` (log still 200). One online shot also hit TLS `-1200`. | — |
| P2 | `club-create`, `club-edit` | Guest stays on a skeleton with no sign-in gate. | — |
| P2 | `channel`, `im-*`, `channel-*` | Guest sees `消息暂不可用` instead of a sign-in or closed-page result that matches the plan. | — |
| P3 | `coupon-detail` | Deep link opened `我发布的优惠券`, not coupon detail. | — |
| P3 | `city-picker` | Deep link opened search, not a city picker. | — |
| P3 | `notifications`, `scan-entry`, `xmas-intro`, `journey-xmas`, `journey-xmas-city`, `onb-hero`, `onb-location`, `widgets-gallery` | Deep link landed on MP home. | — |
| P3 | `pass-reveal` | Guest saw the `赢取你的钥匙` animation. | — |
| P3 | `video-bounty` | Page is reachable and shows `读取失败`; P46 says hidden in v1. | — |
| P3 | `market`, `market-membership` | `通行证 加载失败` / `加载失败`; P44 expects `通行证暂未开放`. | — |
| P3 | V44 topic more | Topic `更多` is visible and did not open a sheet. | — |

## Screenshot index

All files are under `QA/cloud/shots/guest-route-sweep-qa-testing/`. Small JPEGs, no personal data.

- `v09_activity_detail_unavailable.jpg`
- `v09_city_stamp_crash.jpg`
- `v09_club_7006_chein_scheme.jpg`
- `v09_club_7006_mp.jpg`
- `v09_clubs_list_failed.jpg`
- `v09_dc_events_unsupported.jpg`
- `v09_guest_home.jpg`
- `v09_me_not_open.jpg`
- `v09_mp_home_guest_tickets.jpg`
- `v09_publish_activity_guest.jpg`
- `v09_square_community_closed.jpg`
- `v09_topic_992001.jpg`
- `v44_home_offline_banner.jpg`
- `v44_restore_dialog_guest.jpg`
- `v44_topic_missing.jpg`
- `v44_topic_restore_dialog.jpg`
- `v44_unsupported_link.jpg`
- `v94_leaderboard_offline_signin.jpg`
- `v94_my_projects_offline.jpg`
- `v94_nearby_offline.jpg`
- `v94_official_route_failed.jpg`
- `v94_post_detail_retest_ok.jpg`
- `v94_post_detail_tls_fail.jpg`
