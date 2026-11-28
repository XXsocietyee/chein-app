# K50-P03 activity pages

Branch `cursor/1128-k50-p03` from `cursor/1128-mp-page-specs` `1099449052d5914b5f1895d64564cdfb49665f03` (includes `ui/combined-r7` `620ee83b0`). Compared only the six sanitized specs under `docs/mp-pages/pages/activity/`. No restyle. No SQL, no deploy, no secrets. `App/AppSession.swift` was not edited. `RuntimeDependencyConfiguration.init` order was not edited. `PlayerLaunch.merchantCenterEnabled` stays false in Release. Money switches were not edited. No new `String(localized:)`.

## Fixed

| Page | What changed |
|---|---|
| `pages/activity/baoming/baoming` | A link with no `activityId` opens the missing-param shell (`MemberMissingLinkState`, 返回) instead of the unbuilt-page placeholder. |
| `pages/activity/baoming/baoming` | The ticket row opens the picker only when there is more than one ticket and the waitlist is not `OFFERED`. One ticket, or a held offer, stays a display row. The price line still shows. |
| `pages/activity/baoming/baoming` | `goMySignups` (查看我的报名) pushes the member page (`AccountView`), the same screen as `pages/member/index/index`. Signed out, it uses the missing-link shell. |
| `pages/activity/official-detail/index` | Signup recovery keeps the request id, copies it (local pasteboard, 120s), and offers 查询原请求 / 按原输入重试 / 终止尚未执行的请求 plus the abort note. A terminal result (applied, rejected, cancelled) offers 确认结果, which returns the card to the signup button. Paths stay `api/official/signup-command`, `/query`, `/cancel`. |
| `pages/activity/official-organizer/index` | The same five recovery actions on the organizer console. The pending card and the terminal card show the request id. 确认结果 dismisses a terminal result and drops the id once no request is still pending. Existing command paths are unchanged. |

## Already matching

| Page | Wiring already in the app |
|---|---|
| `pages/activity/list/index` | 我发布的 opens the published list, 邀约 opens the inbox, a row opens the event. Search is hidden on 我的. 登录后查看我的活动 / 当前身份不能查看这些活动. Inbox appears after the list loads. Publish appears only when `can-publish` allows it. Cards show subtitle, city, countdown, and collective percent, with a cover fallback. Reads `/api/official/can-publish`, `/api/official/events`, `/api/official/my-events`. System back stands in for reLaunch home. |
| `pages/activity/official-detail/index` | Event read, topic `info-to-user`, complete, share card, organizer entry, roam switch, mission tap, safety-blocked sentence, collective / rewards / board / tasks. An incomplete record goes back to the list. |
| `pages/activity/official-inbox/index` | `party-inbox`, organizer-invite accept and decline, party accept / decline / withdraw. Loading, refreshing, empty, and failure. Role note, capacity, paused, responsibility summary. An invited row can accept or decline. An official organizer row explains the handover and does not offer withdraw. Busy reads 正在提交，请稍候. A failed action reads 这次操作没有完成 and can be retried. No navigation. |
| `pages/activity/official-mine/index` | `my-published`. A row opens the event. A v2 row opens the organizer console. A broadcast row loads stats. Recover asks 安全恢复原投递 and states that recovery uses the original recipients and does not resend an unknown or historically pending delivery. Empty states 还没发过活动 / 还没发过通知. Load failure 发布记录加载失败. |
| `pages/activity/official-organizer/index` | Loading 正在确认主办身份, denied 只有本场主办方可以使用控制台 with 返回, load failure with retry. Publish check passed / blocked / unread. Pause and resume, including presets. Schedule, pause, and resume call the existing command APIs. Reads `/api/official/events/` and `/api/official/my-published`. |
| `pages/activity/baoming/baoming` | Quote, create, pay, payment-readiness, and cancel stay on their existing paths. Waitlist status / join / cancel, host request, promotions catalog, activity info, address list. Already-registered banner, signup closed, no tickets, points / promo / pass / delivery / child age, participant sheet, address management, host-share consent, order navigation. 本单不可退 and 该场次已开始，支付后不可退款。确认继续下单？ already confirm before a non-refundable paid order. 报名成功 is the result line. |

## Owner-only

None of these six pages needed a money switch or the merchant center opened. `PlayerLaunch.merchantCenterEnabled` stays false in Release. `/api/registration/pay` and payment-readiness stay behind the existing money switches.

`handlePayment` also names the sentence 取消只退 50%. The within-24-hour refund row already reads 退 50%. The sanitized spec does not name the branch that opens a separate confirm, so no extra payment gate was added.

## lane-layout

Left as they are. Copy or placement only.

| Page | Left alone |
|---|---|
| `pages/activity/list/index` | Load failure title is 官方活动内容未能加载. The spec sentence is 活动列表没能打开. |
| `pages/activity/official-detail/index` | The recovery card stays in 参与情况. The spec lists it at the top of the page. |
| `pages/activity/official-inbox/index` | The organizer handover notice is 主办需先完成转交才能退出, with the detail line that the next host must be invited and accept before the current host hands over. The spec's one line is 要换主办，先邀请对方接受，再由你转交. Withdraw stays hidden. |
| `pages/activity/baoming/baoming` | The club gate button reads 查看所属俱乐部 and opens the club. The section comment says 去加入俱乐部. That phrase is not in the spec's visible copy. |

## Gates

`python3 tools/check_scaffold.py`, `python3 -B tools/check_a11y_lint.py`, and `python3 -B tools/contract_ratchet.py --check` were run after the edits. Scaffold passed. Accessibility lint: 0 new. Contract ratchet: 46 failing, baseline 46, new 0. No new Swift file, so `tools/generate_project.py` was not run. No `xcodebuild`.
