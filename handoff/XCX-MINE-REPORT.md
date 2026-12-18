# XCX-MINE report

Lane: published content, tickets, and wallet. Branch `proto/xcx-g2`. Not pushed.

Screenshots: `origin/proto/xcx-shots` was fetched on 2026-12-17. It still has no captures for this lane (roam, badge, stamp, and tools only). `proto/refs/xcx` was left untracked and was not committed. Every state below is a screenshot gap. The prototype was built from the mini-program source.

Simulator: Questify-iPhone17-Lane2 (`2337B386-AC5F-4417-B8B8-012A8DB888BD`), proto served at `127.0.0.1:8772`. Safari’s chrome and the sim status overlay are not part of the prototype. Checked this session, after a script reload: 创建节点玩法 (copy, floating covers, 开始创建), 发布活动 `no-permission` (title, reason, 返回, no extra apply button), topic-tickets (back only, empty body). An earlier session shot 订单详情 `normal`. The other pages were not compared on the simulator.

## Pages

| Page | Route | States | Gaps |
| --- | --- | --- | --- |
| 我的项目 `my-projects` | `/subpackageA/pages/myproject/index` | normal, templates, activities, activities-plain, loading, empty, error, refreshing, capped, signed-out, no-permission, tpl-loading, tpl-error, tpl-denied | No lane shots |
| 官方活动邀约 `official-inbox` | `/pages/activity/official-inbox/index` | normal, loading, error, empty, signed-out, refreshing, submitting, action-error | No lane shots |
| 我发布的 `official-mine` | `/pages/activity/official-mine/index` | normal, loading, error, no-permission, empty, refreshing, recover-error, stats | No lane shots |
| 主办控制台 `official-organizer` | `/pages/activity/official-organizer/index` | ready, loading, missing, denied, error, account, blocked, unknown, paused, form-error, submitting, success, recovery | No lane shots |
| 玩法占位 `playkit-holder` | `/pages/playkit/index/index` | normal | Placeholder. No lane shot |
| 我的订单 `order-list` | `/subpackageMember/order/order` | normal, loading, empty, error, partial, signed-out, no-permission | No lane shots |
| 订单详情 `order-detail` | `/subpackageMember/orderinfo/orderinfo` | normal, pending, paying, free, in-progress, done, expired, wallet-expired, refunding, refunded, closed, cancelling, non-refundable, manual, invoice-ing, invoice-blocked, consent-failed, loading, error, failed, denied, signed-out, missing-param, stale | Only `normal` was opened in the simulator. No lane shots |
| 取消确认 `refund` | same order-detail route; the mini-program uses a danger dialog, not a form | normal, free, unpaid, submitting | The later overlay that added a “退一半” state was removed. No lane shot |
| 优惠券 `published-coupons` | `/subpackageMember/coupon/coupon` | normal, merchant, loading, empty, error, bad-response, signed-out, denied, denied-merchant, stopped, stop-failed, stop-unknown, detail | No lane shots |
| 票夹 `ticket-wallet` | `/subpackageMember/signup/index` | normal, loading, empty, error, signed-out, flipped, qr-error, locked, focus-loading, focus-missing | Entry code is the card flip. Companion-seat pills and the Apple Wallet sheet were removed from the overlay. No lane shot |
| 入场码 `ticket-detail` | none in the mini-program | normal | Opens 票夹 and does not keep a present screen. Still reachable from out-of-lane links |
| 优惠券包 `coupon-wallet` | `/subpackageMember/coupon-wallet/index` | normal, loading, empty, error, signed-out, no-permission | No lane shots |
| 优惠券出示 `coupon-detail` | `/subpackageMember/coupon-qr/index` | normal, loading, error, poll-error, used, expired, unavailable, not-started, not-mine, missing-param, login-pending, revoked, disabled | No lane shots |
| 我的参与 `participation-list` | `/subpackageMember/mycanyu/mycanyu` | normal, loading, empty, filter-empty, refreshing, error, signed-out | No lane shots |
| 参与详情 `participation-detail` | `/subpackageMember/mycanyuinfo/mycanyuinfo` | normal, completed, soon, cancel, modify, host, links, entry-error, loading, error, missing-param | Host counts use the fixture when the source would show 0. No lane shots |
| 积分明细 `points-history` | `/subpackageMember/points-history/index` | normal, loading, empty, error, signed-out, income-empty, expense-empty, more, end, refresh-fail | No lane shots |
| 提现记录 `withdraw-history` | `/subpackageMember/tixianjilu/tixianjilu` | normal, loading, empty, error, more, more-error, signed-out, no-permission | No lane shots |
| 我的发票 `invoice-list` | `/subpackageMember/invoice/index` | normal, loading, empty, filter-empty, error, signed-out, unavailable, unknown, notfound | No lane shots |
| 申请开票 `invoice-apply` | `/subpackageMember/invoice-apply/index` | normal, loading, error, signed-out, unavailable, no-title, empty, submitting, failed, max, unknown | No lane shots |
| 发票详情 `invoice-detail` | `/subpackageMember/invoice-detail/index` | normal, issued, rejected, paused, cancelled, cancel-pending, loading, error, signed-out, unavailable, missing-param | No lane shots |
| 发票抬头 `invoice-titles` | `/subpackageMember/invoice-titles/index` | normal, loading, empty, error, signed-out, unavailable, unknown | No lane shots |
| 发票抬头编辑 `invoice-title-edit` | `/subpackageMember/invoice-title-edit/index` | normal, edit, loading, error, signed-out, unavailable, submitting, failed, unknown | No lane shots |
| 邀请记录 `invite` | `/subpackageMember/myinvite/myinvite` | normal, loading, empty, error, no-permission, pending-sync, signed-out | No lane shots |
| 主题票 `topic-tickets` | `/pages/topic/tickets/index` is not in `app.json` | normal | Empty page kept so existing links resolve. The stacked-ticket UI is gone. Checked in the simulator |
| 创建节点玩法 `publish-template` | `/pages/publish/template-intro/index` | normal, loading, error, empty, failed | Info button and the invented sign-in state removed. `empty` draws no “暂无”. Checked `normal` in the simulator |
| 编辑玩法模板 `template-editor` | `/pages/publish/temp/index` | normal, loading, error, load-access, load-op, load-invalid, draft, submitting, review, rejected, failed, signed-out | Login and load-failure titles match the source. The editor body (about 2,000 lines of wxml) was not compared line by line |
| 发布活动 `publish-activity` | `/pages/publish/activity/index` | normal, step2, step3, no-permission, submitting, success, updated, failed, net-fail, loading, load-error, error, signed-out, editing, tpl-loading, tpl-error, tpl-empty, collab-error, collab-empty, collab-more | Result sheet has no extra buttons and leaves for 我的项目 after 2 seconds. Removed the invented “审核中” result and “申请成为俱乐部主理人”. Checked `no-permission` in the simulator |
| 分包占位 `publishkit` | `/pages/publishkit/index/index` | normal | Empty, then returns to 首页, matching `wx.reLaunch` |
| 发布主题 `publish-topic` | `/pages/publish/fabu/index` | existing editor states, not rewritten this pass | Source wxml is about 2,000 lines and the page script is about 9,800. Not line-compared |
| 编辑主题 `project-edit` | `/pages/publish/fabu/index?id=` | existing editor states, not rewritten this pass | Same fabu page. Not line-compared |
| 地图模式 `publish-map` | map is a mode of fabu, not its own page | normal, empty, no-permission | Still a separate invented screen (search toast, draggable pins). The mini-program toggles the map on the editor page |

## Left as-is

`withdraw-apply` is outside this lane. project-detail, info-guide, info-detail, earnings, play-session, orienteering, club-director, and club-detail were not edited.
