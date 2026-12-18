# Grok native wave 2 — lane NC

Checkout `/Volumes/iOS_Dev_Drive/chein-build/wnC`, branch `native/nw2-C`. Audits: `AUDIT-G4`, `AUDIT-G5`, `AUDIT-G7`. Native folders: L08–L16.

`CheinDesign` was not edited. New copy is `CheinCopy` (zh from the HTML, en from `proto/i18n.js` when that key exists). No new endpoints and no production writes. Fixture states stay when no live provider is registered. Club-detail role screens and `club-director` were left as N2 ported them.

Build: `/Volumes/iOS_Dev_Drive/chein-build/xb.sh` on this checkout, log `/Volumes/iOS_Dev_Drive/chein-build/wnC-app.log`. It printed `BUILD SUCCEEDED`.

## Ported

| page | states / pop-ups |
|---|---|
| character | `session-changed` (登录状态已变更 / 重新加载), `upgrade` (请更新小程序). Signed-out button is 微信登录. |
| orient-score | `board-empty` (本场暂无成绩), `board-error` (榜单没加载出来，再点一次试试 / 再点一次). |
| invoice-list | `notfound` (暂未查到这次申请 / 请稍后再查，或联系客服 / 再查一次). |
| invoice-titles, invoice-title-edit | Delete confirm is 删除发票抬头 / 删除后不影响已提交的申请。 / 删除. |
| published-coupons | New page in L13. States: normal, merchant (累计领取 86 / 累计核销 41), loading, empty, error, bad-response, signed-out, denied, denied-merchant, stopped, stop-failed, stop-unknown, detail. Detail sheet 优惠券详情; 停发该券 confirms 停发「到店立减10元」？. |
| participation-detail | `soon` (还剩 2 天, 分配节点, 接待时间, 退出与暂停规则, 取消参与 → 取消报名？ / 取消并退款), `modify` (去修改), `contact` (联系客服 sheet), `host` (待核销 / 已核销/总订单, 核验扫码 toast), `links`, `entry-error`. Loading is 参与详情加载中. Error is 参与详情没能打开. |
| order-detail | `expired` keeps the completed order and the ticket line 已过期，票夹不再显示. Done still says 已通关，仍可查看记录. |
| report-detail | Sheets 申诉没有提交成功 and 还没确认申诉是否提交. States `appeal-fail`, `appeal-unknown`, `no-timeline`. Busy appeal shows 提交中. |
| market-pass | `error` (加载失败 / 重试), `checkout` (去报名, 该商品需在活动报名中购买 → activity-detail). 稍后再发 confirms 礼品还没发给好友 / 离开后无法再次发送领取链接 / 仍要离开 / 去发送. |
| address-list | `address.delete` three-step (删除这条参与人信息？ → 参与人信息已删除). `delete-failed` fails once (没能完成 / 网络错误，请重试), 重试 then removes the row. Participant mode (`mode=participant`) selects the row, pops, and toasts. |
| address-edit | Field errors 请输入姓名 / 请输入正确的手机号. `error` / `offline` / `failed` use the audit lines. `bound-phone` locks the phone field. |
| settings | 退出账号 is `account.logout` three-step. `logout-failed` fails once. `club-load-error` spins the 成为俱乐部主理人 row, then toasts 俱乐部信息加载失败 (no new endpoint). 隐私与定位 is a half sheet (隐私指引, 城市定位与更多隐私设置, 关闭附近的人位置分享, 撤回漫游定位同意). `privacy-error` opens that sheet with both retry lines. AI sheet keeps the record list, adds 导出对话记录, and 清除对话记录 is `ai.npc.chatData.delete`. Governance sheet has the five dispositions, 复核说明, and the inline appeal form. `gov-loading` / `gov-error` / `gov-empty` / `gov-signed-out` open that sheet. |
| profile-edit | `error`, `offline`, `refreshing`, `failed`, `save-taken` (改昵称, not a retry), `avatar-rejected`. Name sheet: 这个昵称可以用 / 已被占用 / 字符规则, 换一批. `nick-checking`, `nick-error`. Phone stays the bind / change / unbind sheet. |
| crop | `queue` title 裁剪 2/3. `error` / `failed` use the audit lines, with 重试 and 使用原图. |
| privacy | `agree-error` on the pending gate. Turning on 首页城市自动定位 asks 同意定位 / 暂不定位 first. `home-city-error`, `presence-error`, `roam-error`, `media-error`, `media-denied`. Media labels 待审核 / 审核暂不可用 and a 3D 模型 row. |
| deregister | 撤销注销申请 is `account.deregister.cancel` three-step. `cancel-error`, `sms-error`, `apply-error` (each with 重试). `verify-unavailable` disables submit. `unknown` (账号状态待确认). `error` sub line 网络异常，注销条件没有核验成功. |
| team-detail | `stale` keeps the snapshot under 队伍状态暂未更新. `board-empty` shows 暂无节点 and 暂无队伍排名. |
| team-join | `invite-expired`, `legacy-link`, `denied` are full status boxes. `stale` keeps the invite card. `under-review` / `not-public` / `applied` disable the join pill (队伍审核中 / 队伍不公开招募 / 申请审核中). |
| club-apply | Error detail 暂时无法确认当前账号的主理人资格，请重试. `merchant-inactive` (查看商家入驻). `status-unconfirmed` (重新确认, no subtitle). Step 4 button 提交中…. Step 1 back returns to the intro. Name 商家 toasts 商家账号不能申请主理人. |
| club-create | Abandon copy 已填写的信息和上传的图片不会保留。. Error detail 暂时无法确认主理人资格，请重新检查. `submit-failed` (创建没有完成 / 重试). `redirecting` (正在前往主理人申请). Intro limit 200. |
| club-edit | `missing-param`, `gate-login`, `gate-deny` (leaves after 2s). No-permission, error, offline, and save-failure copy match the audit (重新保存 / 继续编辑). Dissolve blocked 暂时不能解散 and success 俱乐部已解散 are cards, not only toasts. |
| club-join-requests | `missing-param`. Approve confirms 通过「名」的入会申请. Reject is a sheet (可不填 / 确认拒绝), not preset reasons. |
| club-roles | Revoke is 撤销「角色」？ / 撤销后对方立即失去这个范围内的权限。 / 撤销角色, then toast 角色已撤销. |
| club-badges | `create-unknown` (我已确认; create stays disabled and toasts 先核对上次的创建结果). Grant confirms 把「勋章」颁给 成员？ / 颁发勋章. |
| club-notify | Back with a draft asks 放弃未发送的通知？. The existing send confirm stays. |
| club-checkin | `signed-out`. Refund toast 取消请求已受理，请刷新订单查看结果. |
| club-customers | `signed-out`, `missing-param`, empty 还没有客户. |
| club-customer-detail | `signed-out`, `save-unconfirmed`. |
| club-settlement | `signed-out`, `missing-param`, `export-failed` toast. Block 自由探索结算（参考） with 标记已线下结清？ → 对账表已生成. Existing ledger stays. |
| club-payout | Unbind confirm 解除个人收款？. `bind-failed` toast. `unbind-failed` is 没能完成 / 解除失败，请重试 / 重试 / 先不弄了. |
| club-event-ops | `missing-param`. Cancel is two steps (取消本场活动, then 确认取消本场？). `cancel-readback` (刷新). Fail sub 取消失败，请稍后重试. |
| club-governance | `missing-param` title is 链接已失效. |

Pages the audits already marked covered, with no new state in `now`, were left on their existing native screens: invoice-detail, invoice-apply, complaint, coupon-wallet, coupon-detail, participation-list, invite, order-list, refund, points-history, report-list, appeal, ticket-wallet, withdraw-history, market, market-gift, market-membership, market-pass-order, market-library, about, marketing, user-profile, legal, club-enroll, club-group-code, club-workbench, club-topic-detail, club-topic-story.

## Not ported

| page | why |
|---|---|
| free-explore (`unsold`, `swap-pending`, `review-pending`) | The native page is `L20Play` (lane NB’s folder). |
| my-likes un-favourite confirm | The native page is `L02Discover` (lane NA’s folder). |
| settings 用户服务协议 / 账号注销 | Audit left these as pushes to `legal` and `deregister`. Same text, same back result. |
| settings scene discard, merchant theme, invoice feature flag | Audit: no dirty settings scene; merchant tools are G6; the prototype always shows 发票. |
| profile-edit WeChat `getPhoneNumber`, avatar-sync toast | No WeChat phone button. The toast only fires after a background upload race and has no screen state. |
| my-likes 取消结果未确认 | Audit: a network race with no screen state. |
| withdraw-apply | Not in `app.json`. Audit left it. |
| collection-book | Not a subpackageMember page. |
| club-detail roles, club-director | Already in `GROK-CLUB-ROLES-REPORT` / N2. Not rebuilt. |
| club-edit full draft machine (conflict, corrupt, unreadable) | Audit kept the one `draft` banner. |
| club-group-code album denial (去设置) | Audit kept 保存到相册？. |
| club-notify second send confirm | Audit: the mini-program sends after preview; the leave dialog was the missing one. The send confirm stays. |
| 全部通过 on join requests | Prototype-only. It still approves every row without the per-row confirm. |
| Live edit-save and live payout failures | Fixture states show the new dialogs. A live server sentence keeps its existing toast. |
| participation `links` 自由探索权益 | That page is L20. The row shows 角色卡 and 定向成绩. |
| entry-error 重新加载 | The audit line is the unavailable sentence only. |
| 核验扫码 camera | Toasts. No camera API and no new endpoint. |
