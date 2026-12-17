# Audit G3 — create / publish

Lane: `pages/publish` (4), `pages/publishkit`, `subpackageA` (7), `subpackageB` (2).
Checkout: `/Volumes/iOS_Dev_Drive/chein-build/w15`, branch `proto/audit-g3`.
No Swift. Club pages were left alone. Preview `http://127.0.0.1:8830`. Simulator `AE8E669A-B085-4A4C-BE83-AC75511B97FB`.

Every user page in this lane already had a prototype except `pages/publishkit/index/index`, which is an empty subpackage that relaunches home. Gap-fill stayed inside the existing pages: new `states`, dialogs, sheets, and corrected copy. zh is the mini-program string. New phrases are in `proto/i18n.js`.

The large fabu/temp runtime editors (survival, zero-hp, structure, look, cast, reward-selector, d20, story-rule) were not cloned. Where the prototype already has a simpler sheet or toast for that operation, the row stays **partial**.

| mini-program page | prototype page id | state / pop-up / operation | was | now |
|---|---|---|---|---|
| `/pages/publish/fabu/index` | `publish-topic` | Editor steps, hard issues dialog, review full page, date sheet, 「下一站」 action sheet | covered | covered |
| `/pages/publish/fabu/index` | `publish-topic` | Pending tray 「待编排」 / 「未入章」, delete unplaced asset | missing | covered (`staging`) |
| `/pages/publish/fabu/index` | `publish-topic` | Move a stop to pending (confirm, undo) | missing | covered |
| `/pages/publish/fabu/index` | `publish-topic` | Delete a non-empty text block; empty text still deletes immediately | missing | covered |
| `/pages/publish/fabu/index` | `publish-topic` | Delete role: spoken lines become paragraphs, 5s undo | partial | covered |
| `/pages/publish/fabu/index` | `publish-topic` | Clear local draft also removes unplaced assets | partial | covered |
| `/pages/publish/fabu/index` | `publish-topic` | Publish failed 「这次还没有发布出去」 | partial | covered (`failed`) |
| `/pages/publish/fabu/index` | `publish-topic` | Outcomes: 城市路线已发布, 自由探索已发布, merchant publish, publish/save unknown, draft recheck, draft not in cloud, rejected unsaved, saved to cloud | missing | covered |
| `/pages/publish/fabu/index` | `publish-topic` | Dialogs: other device updated the draft, last publish unknown, exit while unsaved, resave gameplay, remap deleted act, publish-and-sell, soft warn 「第2站没有玩法」, copy reminder | missing | covered |
| `/pages/publish/fabu/index` | `publish-topic` | Switch mode when chapters exist: copy to a new draft, then the copy reminder. Mode sheet kept | missing | covered |
| `/pages/publish/fabu/index` | `publish-topic` | Resave banner for 「外滩信号塔」 | missing | covered (`resave`) |
| `/pages/publish/fabu/index` | `publish-topic` | Survival, zero-hp, structure, d20, story-rule, reward-selector, coupon abandon-create, topic-state-keys 「不能删除 name」 | missing | partial — runtime editors, not cloned |
| `/pages/publish/fabu/index` | `publish-topic` | Look 「高级」, clues | partial | partial — existing toast / sheet kept |
| `/pages/publish/fabu/index` | `publish-topic` | `cy-privacy-gate` before the account is settled | partial | covered by signed-out |
| `/pages/publish/fabu/index?id=<projectId>` | `project-edit` | Same editor. Edit results 「已发布」 (submitted version vs later local edits). Same conflict, exit, resave, remap, staging dialogs. On-sale and soft-warn dialogs stay on a new publish only | partial | covered |
| `/pages/publish/fabu/index?id=<projectId>` | `project-edit` | Review full page, published, off-shelf, rejected, draft banners | covered | covered |
| `/pages/publish/fabu/index?view=map` | `publish-map` | Empty map, location-off banner (`no-permission` is location, not an ACL deny) | covered | covered |
| `/pages/publish/temp/index` | `template-editor` | Editor, submit, review, rejected, failed, signed-out | covered | covered |
| `/pages/publish/temp/index` | `template-editor` | Tool row: info dialog, then the existing 编辑 / 移除这个工具 sheet | partial | covered |
| `/pages/publish/template-intro/index` | `publish-template` | Loading, error, empty, failed. Signed-out is extra versus the mini-program and was kept | covered | covered |
| `/pages/publish/activity/index` | `publish-activity` | Steps, permission, submitting, success, review, failed 「活动尚未发布」, identity error, signed-out | covered | covered |
| `/pages/publish/activity/index` | `publish-activity` | Updated event 「活动已更新」 | missing | covered (`updated`) |
| `/pages/publish/activity/index` | `publish-activity` | Save not confirmed 「还没确认是否保存成功…」 | missing | covered (`net-fail`) |
| `/pages/publish/activity/index` | `publish-activity` | Activity failed to load | missing | covered (`load-error`) |
| `/pages/publish/activity/index` | `publish-activity` | Abandon unpublished vs abandon unsaved edits | partial | covered (`editing`) |
| `/pages/publish/activity/index` | `publish-activity` | Template picker loading / error / empty | missing | covered |
| `/pages/publish/activity/index` | `publish-activity` | Collaborator list error, empty, more-failed (shared list used by the template editor too) | missing | covered |
| `/pages/publishkit/index/index` | — | Empty placeholder, `wx.reLaunch` home. No UI | missing | not built |
| `/subpackageA/pages/myproject/index` | `my-projects` | Projects, activities, templates, loading, empty, error, signed-out | covered | covered |
| `/subpackageA/pages/myproject/index` | `my-projects` | This account cannot view projects; cannot view templates | missing | covered (`no-permission`, `tpl-denied`) |
| `/subpackageA/pages/infomation/infomation` | `info-guide` | Both columns error, or both empty, together | partial | covered — each column can fail or be empty on its own |
| `/subpackageA/pages/infomationdetail/infomationdetail` | `info-detail` | Unavailable and load-error titles | partial | covered |
| `/subpackageA/pages/assetcenter/earnings/index` | `earnings` | Balance, empty, error, signed-out, withdraw 「联系平台客服提现」 | covered | covered |
| `/subpackageA/pages/assetcenter/earnings/index` | `earnings` | This account cannot view earnings | missing | covered (`no-permission`) |
| `/subpackageA/pages/assetcenter/income-detail/income-detail` | `income-detail` | Filters, empty capsule, brand, error, signed-out | covered | covered |
| `/subpackageA/pages/assetcenter/income-detail/income-detail` | `income-detail` | No permission, profit empty, profit denied, profit load error, profit signed-out | missing | covered |
| `/subpackageA/pages/assetcenter/analysis/index` | `earnings-analysis` | Loading, empty, error 「分析数据加载失败」, signed-out 「登录后查看」. Mini-program has no permission branch | covered | covered — permission state not invented |
| `/subpackageA/pages/video-bounty/index` | `video-bounty` | Form, rules sheet, submitting, live URL checks (https, duplicate, homepage, platform, mismatch) | covered | covered |
| `/subpackageA/pages/video-bounty/index` | `video-bounty` | Empty submit 「请填写视频链接」 | missing | covered (`invalid`) |
| `/subpackageA/pages/video-bounty/index` | `video-bounty` | Submit result unknown 「结果待确认，请刷新」 | missing | covered (`submit-error`) |
| `/subpackageA/pages/video-bounty/index` | `video-bounty` | Appeal sheet 「说明理由」; success 「已提交申诉」 | partial | covered (`appeal`) |
| `/subpackageA/pages/video-bounty/index` | `video-bounty` | Cancel submission 「取消后这条投稿不再参与悬赏」 / 「已取消」 | partial | covered |
| `/subpackageB/pages/im/list/index` | `im-list` | Inbox, refresh error, signed-out, swipe actions | covered | covered |
| `/subpackageB/pages/im/list/index` | `im-list` | Collaboration invite, invitation-alert on / off / unsupported | missing | covered |
| `/subpackageB/pages/im/list/index` | `im-list` | Invitations failed to load | missing | covered (`invite-error`) |
| `/subpackageB/pages/im/list/index` | `im-list` | 「预测待答」 opens merchant predict | missing | partial — toast only. That page is G6; no merchant page added |
| `/subpackageB/pages/im/chat/index` | `im-chat` | Thread, block, hide, report, system composer, route picker list | covered | covered |
| `/subpackageB/pages/im/chat/index` | `im-chat` | 「生成时记录」 sheet: ready, loading, error, plus the transcript card | missing | covered (`review`, `review-loading`, `review-error`) |
| `/subpackageB/pages/im/chat/index` | `im-chat` | Route picker loading and error | missing | covered (`routes-loading`, `routes-error`) |
| `/subpackageB/pages/im/chat/index` | `im-chat` | 「审核记录暂时无法读取」 and 「审核记录与当前通知不一致」 | missing | partial — one error state, not two extra copies |

## Not done, and why

- **publishkit** has no screen. The mini-program file is an empty relaunch.
- **Fabu/temp runtime editors** (survival, zero-hp, structure, look advanced, reward selector, d20, story rule, coupon create) are hundreds of kilobytes of game-specific forms. The prototype keeps the sheets and toasts it already had. Confirm dialogs that wrap those flows were added on the existing publish pages.
- **Merchant predict** is the destination of 「预测待答」. G6 owns merchant pages and this lane does not add HTML there. The row toasts that it lives in host tools.
- **Earnings analysis** has no permission branch in the mini-program, so none was added.
- **`project-detail`** routes to `/pages/topic/index/index` (G1). It was not expanded.
- Two review-record error strings share the one `review-error` sheet instead of their own states.
- Invitation-alert 「当前微信版本不支持邀约提醒」 is a deep-link banner. The switch itself only turns the alert on or off.
- Video-bounty field errors other than an empty link stay on the live URL checker (duplicate, homepage, platform, mismatch).

## Check

`node` script-parse passed for the edited page files and `proto/i18n.js` (115 new English keys; two phrases were already in the dictionary). No new JS files, so `build_manifest.py` was not run.

Simulator spot-check (phone frame, fresh load per state): publish-topic `draft-conflict`, `exit-blocked`, `published-ok`, `failed`, `publish-warn`, `onsale`, `staging`; publish-activity `updated`; my-projects, earnings, and income-detail `no-permission`; video-bounty `invalid` (empty field, 「请填写视频链接」); im-list `merchant` (stays on this page: 协作邀请, 邀约提醒, 预测待答); im-chat `review` (transcript card 「审核未通过」 and 「查看生成时记录」, which opens the 生成时记录 sheet); info-guide `docs-error` (templates still listed while the doc column fails below). Dialogs use the dark card, white pill, then grey pill. `staging` shows 「待编排 / 老照片 / 未入章」 under the delete dialog.
