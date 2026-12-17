# N2 — native club roles + 活动导演台 — report

Branch `cloud/native-n2` (cloud run, 2026-12-17), draft PR #481 into `swift/cheinui-only`.
Source of truth: `proto/pages/clubs-a/detail.js`, `proto/pages/clubs-b/club-director.js`,
`handoff/GROK-CLUB-ROLES-REPORT.md`. No Mac in the cloud: compile result comes from the
`CheinUI compile check` workflow on the PR (see the PR body for its status).

The owner has not approved this HTML yet, so the new pieces are small view structs that can be moved or
dropped on their own: `L08StageCard`, `L08StageLine`, `L08DirectorPick`, `L08PublishModes`
(`CheinUI/Sources/L08Clubs/L08Roles.swift`) and the `L09Dir*` parts (`L09ClubOffice/DirectorParts.swift`).

## Where things live

| Piece | File |
|---|---|
| Role model: `L08Role.kind / perms / stage / canPost`, `L08Perms` (ADMIN_PRESETS / OWNER_PERMS), `L08OwnerStage` (OWNER_STAGE copy) | `L08Clubs/Fixtures.swift` |
| 现在要做 card, timeline line, 选择场次 sheet, 发布主题 mode sheet | `L08Clubs/L08Roles.swift` |
| club-detail wiring (composer, events header, 团码, manager bar, 管理 tab, settings, 项目工具) | `L08Clubs/ClubDetail.swift` |
| `club-detail` states | `L08Clubs/Catalog.swift` |
| `club-director` page (in L09ClubOffice, next to `club-workbench`) | `L09ClubOffice/DirectorScreen.swift`, `DirectorParts.swift`, `Catalog.swift`, `pages.txt` |
| 活动导演台 primary on the workbench redirect shell | `L09ClubOffice/WorkbenchScreen.swift` |
| Tests | `CheinUI/Tests/L08ClubsTests/RolesContract.swift`, `CheinUI/Tests/L09ClubOfficeTests/Contract.swift` |

## States ported

### club-detail (added to `CheinPageSpec`)
`member-nopost`, `admin-scan`, `admin-code`, `admin-checkin`, `admin-activities`, `admin-events`, `admin-roles`,
`owner-publish`, `owner-review`, `owner-sale-review`, `owner-run`, `owner-pending`, `owner-accepted`,
`owner-recruit`, `owner-price`, `owner-contract`, `owner-coop`, `owner-execution`, `owner-loading`, `owner-error`.
The existing states (`normal` … `admin-removed`, `dissolved`) are unchanged.

| Role / state | Native now |
|---|---|
| `member-nopost` | Composer hidden (`L08Role.canPost`); comments still there. |
| `admin` | Quick row 扫码 / 出示二维码 / 分享 / 设置 (no 结算). Card 带好眼下这一场 + 现场名册与核销. 活动导演台 only on a game project (`L08Event.game`, fixture a3). No 发布. |
| `admin-scan` | Quick row 扫码 / 分享 / 设置; settings has 扫码核销. |
| `admin-code`, `admin-checkin` | 出示二维码 / 分享 / 设置; 出示团码 on each event; settings has 出示团码; no roster button. |
| `admin-activities` | 扫码 / 分享 / 设置, 现场名册与核销, 发布主题 + 发布活动 (events header, project list, 项目工具). No 导演台. |
| `admin-events` | 分享 / 设置, 现场名册与核销, 场次工具 per project. |
| `admin-roles` | 分享 / 设置; settings has 成员管理 + 角色与权限. |
| Owner stages | `L08StageCard` from `L08OwnerStage`: label + hint verbatim, timeline line for invite / pending / accepted, side 开一场 where `ownerCanOpenSession`, no button on review / sale-review, disabled on loading, 重试管理进度 returns to `owner`. Primary actions: publish → 发布主题 sheet; invite / recruit / contract → open 可对接商家 + toast; pending → 我发出的邀约 fold; coop → 收到的合作邀约 fold; accepted → `club-topic-detail`; price → `topic-pricing`; run / execution and 开一场 → `club-event-ops`. `owner-publish` hides stats and the project list. |
| `manage-offline` | Stage primary and 开一场 disabled (需要联网), 扫码 disabled, share and settings stay. |
| Owner 结算 / 转让 | Owner only (finance perm; manager bar). 入会申请 in the manager bar for owner and full admin only. |
| Settings sheet | Rows gated as `settingsSheet(c)`: 客户与项目 (customers / activities / 项目工具 / scan / code), 成员与权限 (入会申请, 成员管理, 角色与权限, 成员治理, 通知成员, 俱乐部勋章), owner-only 开放设置 + 经营, 编辑资料 for owner / full admin. Empty sections are hidden. |
| 项目工具 | 发布主题 / 发布活动 (publish), 开一场 → `club-event-ops` (owner), AI 策划 (full), 现场名册与核销 (events / activities). |
| 发布主题 sheet | Replaced the old 发布模板 sheet with the HTML's mode choice: 城市定向 · 顺序探索 (`mode=1`) / 自由探索 · 全点开放 (`mode=2`), foot 发布后归属「club」, then `publish-topic` with `clubId`, `id`, `mode`. |
| 发布活动 | `publish-activity` with `clubId` + `id`. |

### club-director (new page, `L09ClubOffice`)
States: `not-started`, `live`, `paused`, `ended`, `no-permission`, `offline`.

| State | Native |
|---|---|
| `not-started` | 准备总览, 节点状态 · 6/7 站就绪, signed-in teams, warn line. 开始准备 → confirm → toast 已进入准备. 确认开局 before that → warning toast 还不能开始…; after → confirm 开始活动 → `live`. |
| `live` | Teams (tap → 队伍进度), six pills, 排行榜 with 隐藏榜单 / 显示榜单 confirm (board dims + note). 暂停本局 → confirm → `paused`; 结束活动 → danger confirm (再想想) → `ended`. CTA row in the flow, not sticky. |
| `paused` | Banner 本局已暂停。玩家不能继续提交。 恢复本局 → confirm → `live`. |
| `ended` | 活动复盘, 24 / 6 / 1:14, 节点完成, 榜单; 复制复盘数据 copies and toasts. |
| `no-permission` | 当前身份不能主持这场活动 / 返回俱乐部 → `club-detail`. |
| `offline` | Red banner, pills and board toggle disabled, 开始离线记录 → confirm → toast. |

Sheets: 队伍进度, 角色分配, 现场事件 as half sheets; 手动放行章节, 定向广播 (50 字 counter, empty / >50 toasts),
暂停本站 (reason ≥ 2) as full-screen sheets because they hold a textarea. 现场事件 → 暂停本站 opens the pause sheet;
确认处理 stays disabled as in the HTML. Haptics only, no sounds.

Entries: 管理 tab → 活动导演台 on a game project → sheet 选择场次 (今天 14:00 · 已开始 → `live`,
12月20日 19:30 · 未开始 → `not-started`) → `club-director` with `clubId / topicId / activityId`.
`club-workbench` (fixture redirect shell) shows the white 活动导演台 primary → `club-director` `live`.

## Gaps (not done, and why)

1. **No live data for `club-director`.** The console reads sample rows only; there is no lane provider and no
   Core read for the session's teams / nodes / board was wired. It is not in `L09ClubOffice.livePageIDs` and has
   no `hostedDestination`, so a signed-in account gets the office's "此功能暂不可用" box instead of sample data.
   A live club's 活动导演台 keeps today's route (`club-topic-detail` with `director=1`); the 选择场次 sheet is
   fixtures only. Writes (start / pause / end, broadcast, unlock, roles, incidents) are toasts — no production writes.
2. **`publish-topic` / `publish-activity` drop the club.** `CheinAppRoot` (`CheinLane.publish`) passes only
   `name` / `color` to `publish-topic` and nothing to `publish-activity`, so `clubId` / `mode` don't reach L18.
   Out of this lane's folders; needs the integrator (forward `clubId`, `id`, `mode`) and L18 to lock the club on the form.
3. **Live roles are coarse.** The live provider still reports `owner` / `admin` / member states; scoped admin
   presets and owner stages need the server's permission flags and stage (`ownerStage`) mapped in
   `App/CheinDataL08ClubsLive.swift` and `L08LiveMap.roleState` (`L08Clubs/L08LiveClubs.swift`). Until then a live admin gets the full `admin` preset and a live owner the
   `invite` stage (as before).
4. **去招商 / 发邀约** land on the in-page 可对接商家 fold + toast (the mini-program opens merchantinfo; same
   stand-in as the HTML).
5. **Timeline** is the one-line summary, not the collapsible `cy-timeline` (same as the HTML).
6. The old 发布模板 sheet's 发布主题 → `createThemeSheet` path is now unreachable from club-detail (code kept;
   remove once the owner approves the new sheet).
7. `club-detail`'s `manage-empty` first-use pane is unchanged (it already matched the HTML).
