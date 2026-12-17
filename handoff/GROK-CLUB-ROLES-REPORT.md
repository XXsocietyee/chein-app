# Club roles + 导演台 — report

Commit: `66a3c437c30eba802b108a0f2ec5763006a0663d`

Branch `proto/club-roles`. Not pushed. New page id: `club-director`.

## What changed

`club-detail` treats role as a state. Visitors, members, scoped admins, and the owner stage machine each get their own screen. Existing states stay (`normal`, `guest`, `guest-review`, `pending`, `rejected`, `owner`, `admin`, `loading`, `error`, `signed-out`, `gone`, `posts-empty`, `posts-error`, `events-empty`, `offline`, `manage-loading`, `manage-empty`, `manage-error`, `manage-offline`, `admin-removed`, plus `dissolved` from `zz-club3`).

Owners and the activity admin publish from the club. `发布主题` opens the mode sheet, then `publish-topic` with `clubId` and `mode` (`1` 城市定向, `2` 自由探索). `发布活动` opens `publish-activity` with the same club locked on the form.

`club-director` is the host console (teams, current node, hints / unlock / broadcast, pause / end). Entry: `活动导演台` on a game topic in the owner/admin project list (half sheet `选择场次`), and the primary button on `club-workbench` before that page redirects.

## Role × state

Pop-up names: action sheet = `P.openActionSheet` (dark card). Dialog = `P.openDialog`. Sheet = page `sheets` / `P.openSheet` (a textarea forces full screen). Toast = `P.toast`.

| Role | State | Screen | Pop-up |
| --- | --- | --- | --- |
| Visitor | `guest` | 概览, members locked, white pill 加入 (公开团) | Tap 加入: welcome sheet, then state `normal`. No apply form. |
| Visitor | `guest-review` | Same club family as 需审核, pill 申请加入 | Sheet 申请加入 (full screen, 60 字). Then dialog 申请已提交 → state `pending`. |
| Visitor | `pending` | Pill 等待主理人审核, disabled | None. |
| Visitor | `rejected` | Orange 申请未通过：本月名额已满，下月初再来吧. Pill 重新申请 | Same apply sheet as `guest-review`. |
| Member | `normal` | 帖文, composer, ⋯ instead of a visible 退出 | ⋯ is an action sheet (进入频道 / 生成俱乐部海报 / 举报 / 退出俱乐部). 退出 opens the quit sheet, then dialog 已退出俱乐部. 概览 → 举报俱乐部 pushes `report`. |
| Member | `member-nopost` | Composer hidden (`memberPostAllowed` off). Comment bar still there | Same as `normal`. |
| Member | `admin-removed` | Banner 你已不是这个俱乐部的管理员… 知道了 dismisses it. No 管理 tab. Composer stays | None on the banner. |
| Admin | `admin` | 管理 tab. 扫码, 出示二维码, 分享, 设置. Card 带好眼下这一场 + 现场名册与核销. No 结算, no 转让, no 发布主题. 导演台 only if `director` and the topic has `game` | 扫码: dialog 允许城瘾使用相机？ then sheet 扫码核销. 设置: settings sheet. 场次工具: action sheet. 导演台: sheet 选择场次. |
| Admin | `admin-scan` | Quick row is only 扫码, 分享, 设置 | Same camera dialog + scan sheet. |
| Admin | `admin-code`, `admin-checkin` | 出示二维码, 分享, 设置. No scan, no 现场名册 button | 出示二维码 pushes `club-group-code`. Settings sheet has 出示团码. |
| Admin | `admin-activities` | 扫码, 分享, 设置, 现场名册与核销, and 发布主题 / 发布活动. No 导演台 | 发布主题: sheet 发布主题. 发布活动: push `publish-activity`. |
| Admin | `admin-events` | 分享, 设置, 现场名册与核销, 场次工具 on each project. No publish, no scan, no 导演台 | 场次工具 action sheet. |
| Admin | `admin-roles` | 分享, 设置. Settings includes 成员管理 and 角色与权限 | Settings sheet. 权限 on a member pushes `club-roles`. |
| Owner | `owner` (stage invite) | Gear, 转让, 结算, 扫码, 出示二维码. Card 邀请商家 + grey 开一场. Timeline line | 邀请商家 opens the 可对接商家 fold + toast 选一家商家，进主页发起合作. 开一场 pushes `club-event-ops`. |
| Owner | `owner-publish` | Card 发布主题 only. Stats and project list hidden | Sheet 发布主题, then `publish-topic` with this club. |
| Owner | `owner-review` | Card 主题审核中. No button | None. Title already says the wait. |
| Owner | `owner-sale-review` | Card 开售审核中. No button | None. |
| Owner | `owner-run` | One white pill 开一场 (the mini-program hides the second one on this stage) | Push `club-event-ops`. |
| Owner | `owner-pending` | Card 查看邀请进度 + 开一场 | Primary opens 我发出的邀约. 开一场 → `club-event-ops`. |
| Owner | `owner-accepted` | Card 管理项目 + 开一场 | Primary pushes `club-topic-detail`. 开一场 → `club-event-ops`. |
| Owner | `owner-recruit` | Card 去招商, hint 外滩夜行档案, + 开一场 | Merchants fold + the same toast. 开一场 → `club-event-ops`. |
| Owner | `owner-price` | Card 确认终价 + 开一场 | Primary pushes `topic-pricing`. |
| Owner | `owner-contract` | Card 发邀约, hint 外白渡桥 还没有合作单，不能开售 | Merchants fold + toast (stand-in; see gaps). |
| Owner | `owner-coop` | Card 查看合作邀约, hint 有 1 条合作邀约待确认 | Opens 收到的合作邀约. |
| Owner | `owner-execution` | Card 活动运营 + 开一场 | Both go to `club-event-ops`. |
| Owner | `owner-loading` | Card 读取管理进度…, button disabled | None. |
| Owner | `owner-error` | Card 重试管理进度 | Sets state back to `owner`. |
| Owner | `manage-loading` | Full list skeleton. No stage card | None. |
| Owner | `manage-empty` | 1 名成员. Card 发布第一个主题. Empty 项目 / 成员 | Empty action 发布主题 uses the publish sheet. 邀请成员 uses the share sheet. |
| Owner | `manage-error` | Full error 管理数据没能加载 | 重新加载 returns to `owner`. |
| Owner | `manage-offline` | Invite card, plus 网络未连接. 扫码 and 开一场 disabled | Share and settings still open. |
| Host | `club-director` `not-started` | 准备总览, stations, signed-in teams, warn line | 开始准备: dialog 进入准备 / 开始准备, toast 已进入准备. 确认开局 toasts 还不能开始：外白渡桥的商家还没确认 until that confirm, then dialog 确认开局 / 开始活动 → state `live`. |
| Host | `live` | Teams, pills, leaderboard. 暂停本局 / 结束活动 sit under the list | Pills: sheets 手动放行 (full), 队伍进度, 角色分配, 现场事件, 定向广播 (full, 50 字), 暂停本站 (full, reason ≥ 2). 暂停本局 / 恢复本局: dialog 确认提交. 结束活动: dialog 结束这场活动？ / 再想想 / 结束活动. 隐藏榜单 / 显示榜单: dialog. |
| Host | `paused` | Banner 本局已暂停。玩家不能继续提交。 | 恢复本局 dialog, then state `live`. 结束活动 as above. |
| Host | `ended` | 活动复盘, 24 / 6 / 1:14, node completion, board | 复制复盘数据: toast 复盘数据已复制. |
| Host | `no-permission` | 当前身份不能主持这场活动 | Button 返回俱乐部 pushes `club-detail`. |
| Host | `offline` | Red banner. Pills disabled | 开始离线记录: dialog 开始记录 / 暂不开始, toast 已开始离线记录. |

Member and admin confirms that were already on the page stay: 删除评论 / 删除动态 / 转发 / 举报 use a centred dialog; 编辑动态 and 入会欢迎语 are full sheets; 榜单排序 and 编辑历史 are sheets; 临时封禁 and 移除 are danger dialogs.

## Review URLs

Phone chrome, cache-busted. Hash routing only carries `page` and `state`, so `clubId` is not in the URL. Publish-with-club is reached by tapping 发布主题 or 发布活动 on the club.

`http://127.0.0.1:8781/index.html?phone&v=1#/club-detail?state=STATE`

`http://127.0.0.1:8781/index.html?phone&v=1#/club-director?state=STATE`

Serve with:

`python3 -m http.server 8781 --bind 127.0.0.1 --directory /Volumes/iOS_Dev_Drive/chein-build/w11/proto`

During this check, port 8781 was already taken by another process (cwd `/private/tmp/claude-501/sm`, and it 404’d this prototype). Screenshots were taken from the same tree on port 8791, simulator `B9EDBC65-4D27-40CB-9521-A41ED05EAE35`. Start 8781 yourself for the URLs above.

Looked at in the simulator: `guest`, `pending`, `rejected`, `normal`, `member-nopost`, `admin`, `admin-scan`, `admin-activities`, `owner`, `owner-publish`, `owner-review`, `owner-run`, `manage-empty`, `admin-removed`, the owner project list (活动导演台 only on 寻宝猎人 · 豫园篇), and `club-director` `not-started` / `live` / `paused` / `ended` / `no-permission` / `offline`.

`node` `vm.Script` passed for every edited JS file, including `proto/i18n.js` and `proto/manifest.js`. `proto/build_manifest.py` had already picked up `club-director.js` (111 page modules). No new page file after that, so the manifest was not regenerated again.

## Not reproduced from the mini-program

- The mini-program deleted the standalone game-director page and folded the console into `topic-detail`. This prototype keeps the existing console on `club-topic-detail` and adds `club-director`, which the handoff asked for as its own page.
- `去招商` and `发邀约` open `/pages/topic/merchantinfo/merchantinfo` in the mini-program. There is no that page here, so those two stages open the in-page 可对接商家 fold and toast 选一家商家，进主页发起合作.
- `cy-timeline` is a one-line summary (发布主题 → 邀请商家 → 等待商家回应 → 商家已接受), not the collapsible component.
- Camera scan, live session payloads, multi-activity fetch, and merchant search beyond the existing name filter are sample data. Team names, station progress, and toasts such as 已进入准备 / 外白渡桥已暂停 / 已发送给 24 人 are prototype copy, not a server payload. The director title is fixed to 寻宝猎人 · 豫园篇.
- Broadcast and 暂停本站 are full screen because they contain a textarea (owner rule in `proto.js`). The mini-program shows them as editable modals.
- 暂停本局 / 恢复本局 use the generic ops dialog (确认暂停本局 / 将按本局规则核验并应用本次操作。请确认现场凭证与输入准确。 / 确认提交). 结束活动 uses the specific T2 copy.
- `club-workbench` still redirects to club detail after 1.6s, so the 活动导演台 button is only on screen for that interval. Open `club-director` directly to review it.
- No real network, no real clipboard check beyond the existing `B.copy` toast, no UI sound.
