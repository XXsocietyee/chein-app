# AUDIT-G7 — clubs

Lane G7, branch `proto/audit-g7`, 2026-12-17. Source: `~/chengyin-promo/chengyinhub-xcx/pages/club/` (20 pages). Prototype edits are under `proto/` only. Preview `http://127.0.0.1:8824`, simulator `2337B386-AC5F-4417-B8B8-012A8DB888BD`.

`pages/club/detail` role × state and the director console `club-director` are already in `handoff/GROK-CLUB-ROLES-REPORT.md`. This lane did not rebuild them. The live join-request page is `zz-club3.js` (it replaces the earlier registration in `ops.js`). `A.confirm` now binds the Revolut primary button (`.rv-btn.pri`), so confirm callbacks run.

A fresh document load reads `#/<page>?state=<state>`. A later hash change on the same document does not. Spot-checks used a new `v=` each time.

## Coverage

| mini-program page | prototype page id | state / pop-up / operation | was | now |
|---|---|---|---|---|
| pages/club/detail/index | club-detail | role × state machine (visitor, member, admin, owner stages, manage shells) | covered | covered — see GROK-CLUB-ROLES-REPORT. Not rebuilt |
| pages/club/topic-detail/index | club-director | 活动导演台 not-started / live / paused / ended / no-permission / offline | covered | covered — see GROK-CLUB-ROLES-REPORT. Not rebuilt |
| pages/club/apply/index | club-apply | intro, four steps, submitting, failed, success, loading, signed-out, active merchant | covered | covered |
| pages/club/apply/index | club-apply | error 主理人资格未确认 / 暂时无法确认当前账号的主理人资格，请重试 / 重新检查 | partial (subtitle was 网络开小差了) | covered |
| pages/club/apply/index | club-apply | `merchant-inactive` 这个账号有商家入驻记录… / 查看商家入驻 | missing | covered |
| pages/club/apply/index | club-apply | `status-unconfirmed` 主理人状态未确认 / 重新确认 (no subtitle) | missing | covered |
| pages/club/apply/index | club-apply | step-4 button 提交中…; step 1 back returns to the intro; name 商家 toasts 商家账号不能申请主理人 | partial | covered |
| pages/club/create/index | club-create | steps, name-taken, success, review, limit, signed-out, loading | covered | covered |
| pages/club/create/index | club-create | 放弃创建俱乐部？ / 已填写的信息和上传的图片不会保留。 | partial | covered |
| pages/club/create/index | club-create | error 创建资格未确认 / 暂时无法确认主理人资格，请重新检查 | partial | covered |
| pages/club/create/index | club-create | `submit-failed` 创建没有完成 / 创建没有完成，请稍后重试 / 重试 | missing | covered |
| pages/club/create/index | club-create | `redirecting` 正在前往主理人申请 / 即将打开申请页 | missing | covered |
| pages/club/create/index | club-create | intro 一句话介绍 limit 200 | partial (60) | covered |
| pages/club/edit/index | club-edit | form, draft banner, save, dissolve checklist, dirty-back 放弃本轮修改 | covered | covered |
| pages/club/edit/index | club-edit | `missing-param` 链接已失效 / 返回 | missing | covered |
| pages/club/edit/index | club-edit | `gate-login` 登录后查看 / 请登录后查看俱乐部信息 | missing | covered |
| pages/club/edit/index | club-edit | `gate-deny` 暂时不能查看 / 当前身份不能进入该俱乐部, leaves after 2s | missing | covered |
| pages/club/edit/index | club-edit | no-permission 暂无编辑权限 / 只有该俱乐部主理人或管理员可以编辑资料，请返回俱乐部页 / 返回俱乐部 | partial | covered |
| pages/club/edit/index | club-edit | error 编辑资料没能打开 / 资料加载失败，请重试 / 重新加载; offline 网络异常，请重试 | partial | covered |
| pages/club/edit/index | club-edit | save failure 保存失败 / 网络异常，请重试 / 重新保存 / 继续编辑 | partial | covered |
| pages/club/edit/index | club-edit | blocked dissolve 暂时不能解散 / 解散条件未通过 / 返回检查; success 俱乐部已解散 / 成员已收到通知。未结事项仍需在合作中心逐笔处理。 | missing (toast only) | covered |
| pages/club/enroll/index | club-enroll | list, expand, 该团暂无票种 / 还没有人报名, search 搜索报名人, no-permission, stale 报名名册暂未更新, detail fail | covered | covered |
| pages/club/join-requests/index | club-join-requests | route is `/pages/club/join-requests/index`; empty 暂无待审申请; error 入会申请加载失败; offline 网络连接失败 / 网络没有连上; `missing-param` 链接已失效 | partial (wrong route and copy) | covered |
| pages/club/join-requests/index | club-join-requests | 通过「{名}」的入会申请 dialog; reject sheet 拒绝「{名}」的入会申请？ / 会随未通过通知告诉对方，可不填 / 确认拒绝 | missing (instant toast, preset reasons) | covered |
| pages/club/roles/index | club-roles | assign, search, phone toggle, empty, scope footers | covered | covered |
| pages/club/roles/index | club-roles | revoke 撤销「{角色}」？ / 撤销后对方立即失去这个范围内的权限。 / 撤销角色 / toast 角色已撤销 | partial | covered |
| pages/club/group-code/index | club-group-code | pick session, empty, invalid, no-permission, ready code, 出码失败, save dialog | covered | covered |
| pages/club/badges/index | club-badges | list, empty, create form, grant picker, error, stale | covered | covered |
| pages/club/badges/index | club-badges | `create-unknown` 创建结果未确认 / 我已确认; create stays disabled until then (toast 先核对上次的创建结果) | missing | covered |
| pages/club/badges/index | club-badges | grant confirm 把「{勋章}」颁给 {成员}？ / 颁发勋章 / toast 勋章已颁发 | missing | covered |
| pages/club/notify/index | club-notify | audience, counters, preview, send dialog, delivery, permission, offline | covered | covered |
| pages/club/notify/index | club-notify | back with a draft: 放弃未发送的通知？ / 已填写的标题和正文不会保留。 / 放弃 / 继续编辑 | missing | covered |
| pages/club/workbench/index | club-workbench | error 没能进入俱乐部管理; extra shells (signed-out, no-permission, pick-club, offline, gone, admin-removed) and the brief 活动导演台 entry | covered | covered — extras kept |
| pages/club/checkin-detail/index | club-checkin | ready variants, refund confirm, refund-failed, refund-unknown, expired 链接已失效, error | covered | covered |
| pages/club/checkin-detail/index | club-checkin | `signed-out` 登录后查看 / 请登录后查看; refund toast 取消请求已受理，请刷新订单查看结果 | partial | covered |
| pages/club/customers/index | club-customers | list, filters, search, no-match, error, offline | covered | covered |
| pages/club/customers/index | club-customers | `missing-param` 链接已失效; `signed-out` 登录后查看; no-permission title only; empty 还没有客户 | partial | covered |
| pages/club/customer-detail/index | club-customer-detail | profile, records, edit, save-failed, refused 链接已失效, error | covered | covered |
| pages/club/customer-detail/index | club-customer-detail | `signed-out`; no-permission title only; `save-unconfirmed` 网络异常，标签与备注可能没保存成功，请重新打开确认 | partial / missing | covered |
| pages/club/settlement/index | club-settlement | ledger, stages, sessions, topics, withdraw dialog, empty, error, offline | covered | covered |
| pages/club/settlement/index | club-settlement | `missing-param` 链接已失效; `signed-out`; 自由探索结算（参考） with 标记已线下结清？ and 对账表已生成; `export-failed` toast 导出失败，请重试 | missing | covered |
| pages/club/payout-receiver/index | club-payout | unbound / bound / paused, bind dialog, loading, error, missing, no-club | covered | covered |
| pages/club/payout-receiver/index | club-payout | unbind 解除个人收款？ / 解除后新的俱乐部收入会暂停，重新绑定后继续; `bind-failed` toast 绑定失败，请重试; `unbind-failed` 没能完成 / 解除失败，请重试 / 重试 / 先不弄了 | partial | covered |
| pages/club/event-ops/index | club-event-ops | hub, roster, phone sheet, series edit toasts, permission, empty, offline | covered | covered |
| pages/club/event-ops/index | club-event-ops | `missing-param` 链接已失效; cancel is two steps (取消本场活动, then 确认取消本场？); `cancel-readback` 取消状态刷新失败，请重试 / 刷新; fail sub 取消失败，请稍后重试 | partial | covered |
| pages/club/governance/index | club-governance | ban, unban, transfer, report, appeal sheets (bodies already matched), empty, permission | covered | covered |
| pages/club/governance/index | club-governance | `missing-param` 链接已失效 | partial (title was 缺少俱乐部信息) | covered |
| pages/club/topic-detail/index | club-topic-detail | reviewing / confirmed / preparing / selfrun / ended, 开始这场活动？, 结束主题, 扫码核销, share | covered | covered — director pills not rebuilt |
| pages/club/topic-story/index | club-topic-story | story, play, empty, loading, error, missing 链接已失效 / 缺少主题信息，请从俱乐部页面重新进入, answer sheet | covered | covered |

## Not done, and why

- Club-detail role screens and `club-director` — already reported. Non-role club-detail gaps were not re-audited.
- `ops.js` still registers `club-join-requests`, then `zz-club3.js` replaces it. The dead registration was left in place so load order stays stable.
- Edit’s full draft machine (conflict, corrupt, unreadable, blocked) was not split. The page still uses the one `draft` banner.
- Settlement’s direct-pay ledger, fund stages, and withdraw dialog keep their existing prototype layout. The new block is only 自由探索结算（参考）.
- Group-code keeps the 保存到相册？ dialog. The mini-program saves without that confirm. Album denial (去设置) was not added.
- Notify still asks 发送给 {n} 人？ before sending. The mini-program sends after preview with no second confirm. The leave dialog was the missing one.

## Limits left on purpose

- Create still offers Shanghai / Beijing city chips and a cover / logo sample sheet. The mini-program uses a free city field and the system cropper.
- Apply still toasts 已成为俱乐部主理人 on the done card. The mini-program goes straight to the card.
- Workbench still shows the extra shells and the short-lived 活动导演台 button. Source is a skeleton, then a redirect, plus the error screen.
- Join requests still offer 全部通过. That control is prototype-only.
- Check-in denial stays a sticky 核销记录不可见 page. Source shows a short fail sheet and leaves.
- Customer and settlement offline banners still say the cached-content line from `P.ui.offline`.
- Topic-story stop addresses still open the map directly. A 复制地址 action sheet was not added.
- `?sheet=cancel` did not paint in the 3-second capture. The reason sheet is opened from 取消本场 on `club-event-ops`.

## Verify

`node` `vm.Script` parsed `00-shared.js`, `forms.js`, `ops.js`, `zz-club3.js`, `club-ops.js`, and `club-ops2.js`. Simulator spot-checks (fresh `v=` each): apply `merchant-inactive` and `status-unconfirmed`, edit `missing-param`, join-requests `empty` (暂无待审申请), badges `create-unknown`, event-ops `cancel-readback`, payout `unbind-failed` (没能完成), create `submit-failed` (创建没有完成). English keys were spliced into `proto/i18n.js` (60 new, then the gate-deny pair). `build_manifest.py` still lists 114 page modules.
