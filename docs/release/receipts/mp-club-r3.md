# Receipt — mp-club (round 3, 2026-11-27)

Branch `mp/r3-club` from `origin/ui/combined-r7`. Scope: tab 俱乐部 (`pages/talent/list/index`) and the `pages/club/*` subpackage, player side (club owners and admins are players; merchant features left alone). The MP source is `origin/mp-source:chengyinhub-xcx`. Nothing was deployed.

The 21 MP pages were compared section by section, top to bottom, against their native screens. Two pages (talent/list, club/detail) were read in full by hand. The other 19 were split across three read-only diff passes, and each reported difference was then checked in code before it was fixed or skipped.

## Gates (last run, on head of branch)

| Gate | Result |
|---|---|
| `python3 tools/generate_project.py` | OK |
| `python3 tools/check_scaffold.py` | PASS (no FAIL lines; typography lint PASS) |
| `python3 -B tools/check_a11y_lint.py` | PASS: 0 new |
| `python3 -B tools/contract_ratchet.py --check` | 46 failing, baseline 46 (pass 42, after merging combined-r7), **new 0**, fixed 0 |
| `python3 tools/check_design_consistency.py` | PASS |

There is no Swift compiler in this environment. Edits are kept type-simple and reuse existing keys, components and patterns.

## Table: MP page → native view → differences → fixed?

| MP page | Native view | Difference (MP ref) | Status |
|---|---|---|---|
| talent/list | `App/ClubHomeView.swift` | The page title is 「发现」 (wxml:19, owner 2026-10-29); native showed 俱乐部. The tab bar item stays 俱乐部 (components/tabBar). This was left as an "owner decision" in fix-r11 A8-06, but the MP answers it. | **Fixed.** `cyRootHeader(.club, titleKey: "club.tab.title")` (new optional `titleKey` on `cyRootHeader`) |
| talent/list · nav | `App/ClubHomeView.swift` | MP 发现 has a 消息 bell with an unread badge in the nav bar (wxml P-13). Native 发现 has 查找俱乐部 + 分享 in the toolbar; messages are reached from 我的 only, and no other tab root has a messages button. | **Already present (re-checked pass 29).** Production wraps the club tab root in `SessionMessagingToolbarEntry` (`App/QuestifyApp.swift:427`, `App/SessionMessagingEntry.swift:66`): a signed-in player gets the `bell` + `IMUnreadEntryBadge` as the first trailing toolbar item, opening `SessionMessagingHome`, the same entry as the other tab roots (hand-off r1 PL-11). Hidden for guests, like the MP. Only the offline d4 fixtures mount `ClubHomeView` without it |
| talent/list · 帖文 | `ClubCommunityFeedView` | A guest's feed is 「登录后查看帖文」 + 登录, not a load failure (wxml:39). Native showed 加载失败 + retry. | **Fixed.** `onSignIn` is passed from ClubHomeView and the view shows a `ContentUnavailableView` with a sign-in button |
| talent/list · 俱乐部 | `ClubHomeView` list | Order matches: 创建俱乐部 → created → joined → nearby; empty, skeleton and error states match. The native inline 加入 pill on nearby rows is not on the MP `cy-club-card`. | Order: matches. Pill: **not changed** (deliberate earlier native addition; flagged for the owner) |
| club/detail · header | `ClubDetailView.swift` `ClubDetailHeader` | The MP header ends at the meta rows (type · N 名成员 / 入会方式). Native added a 「主理人 X · 城市」 line that the MP puts on 概览 (wxml:227-243). | **Fixed.** The host line was removed from the header (also matches the P17 identity header) |
| club/detail · 概览 | `ClubDetailView` overview | The facts grid 主理人 / 俱乐部类型 / 所在城市 under the intro, before 俱乐部勋章, was missing. | **Fixed.** New `ClubOverviewFacts`: 3 cells, value then small label, with a `ViewThatFits` fallback to `LabeledContent` rows (P12). Unknown values read 待补充 |
| club/detail · 帖文 | `ClubCommunityFeedView` (club mode) | MP order is pinned notice → 发帖 pill → posts/empty (wxml:97-158), with the pill above the empty state. Native used a toolbar compose button and put the empty state before the pinned notice. | **Fixed.** Inline composer row (「有什么新鲜好玩的分享吗？」, same gate, same id `club.community.compose`); the empty state now comes after the pill |
| club/detail · 帖文 loading | same | MP: `loading-label` 正在加载帖文. Native showed a bare spinner (P10). | **Fixed.** `ProgressView { Text("club.community.loading") }` |
| club/detail · 帖文 公告 (`components/club-pinned-notice`, `utils/club-pinned-notice.js`) | `ClubCommunityFeedView` (club mode) | MP: section 「公告 · 新人先看」 listing the newest ≤2 pinned 公告 (type 2), each a one-line summary with an unread dot (read ids kept on this device per club, last 50), 「（无文字内容）」 when empty, VoiceOver 「未读公告：…」. Native showed only the first pinned 公告 under a 「公告」 label, no unread state, 「—」 when empty. | **Fixed (pass 6).** `ClubPinnedNoticeReads` (same storage key `cy_club_notice_read_<clubId>`, newest-first, max 2, keep 50; catalogued in `docs/ops-safety/client-data-catalog.json`); a `Section` headed 公告 · 新人先看 with one row per notice (tint dot when unread, `.quaternary` when read, chevron, 44 pt), opening marks it read |
| club/detail · 活动 | `ClubPublicActivityListView` / `ClubActivityListContent` | Matches: cards, 已报名/节点/路线 stats, 发布 +, empty + 发布主题, 出示团码, 邀约承接. | Matches |
| club/detail · tabs / default | `Core/ClubDetailTabs.swift` | Matches: 帖文 / 活动 / 概览 (+管理), default 概览. | Matches |
| club/detail · join | `ClubActionPanel` | MP: a floating 加入 capsule only on 概览 (wxml:1028-1036), with 退出 in the meta row on every tab. Native: a 成员身份 section under the header on every tab. | **Partly fixed (pass 4).** Non-members see the 加入 / 申请加入 / 审核中 section on 概览 only; members keep 退出 on every tab. **Fixed (pass 16):** the floating capsule, see Pass 16 |
| club/detail · 概览 chat rows | `ClubDetailView` | The MP removed 进入群聊 from the club page (wxml:83). Native keeps chat / IM / channel rows on 概览. | **Not changed.** Earlier decision CLB-detail-14; flagged |
| club/topic-detail | `ClubGovernanceViews.swift` topicOverview | 未通过原因 must come before 核销 + 台账 (wxml:86 vs 96). | **Fixed** |
| club/topic-detail | same | 接下来 only when there are sessions (wxml:134); native showed a 还没有场次 placeholder. | **Fixed.** The section is hidden unless there are sessions or 管理场次 is allowed |
| club/topic-detail · 更多 | same | MP order (wxml:430-470): 剧情与玩法 → 结束活动 → 核销记录 → 场次管理 → 退出与暂停规则. Native was missing 剧情与玩法 and 核销记录, had 结束活动 last, and had stats/settings/enrollment first. | **Fixed.** MP order; stats/settings/enrollment follow as a second group |
| club/topic-detail | same | Hide 核销/主题/接下来 when the director is active and the topic ended (wxml:92, C-11 review state). | **Fixed (pass 3).** `directorReview` wraps those three blocks |
| club/topic-detail | same | Per-session 团码/run-control/集合时间 rows (MP has one director row); inline settings block in 更多; rules as a footbar half-sheet. | Rules **fixed (pass 32)**; per-session rows **fixed (pass 45)**; 更多 was already the one J9 half sheet (CLB-r9-topic-detail-02), so the inline settings block is **Already present** |
| club/topic-detail · 结束主题 (`components/cy/club-topic-end-confirm`) | `ClubGovernanceConsequence.endTopic` sheet | MP body 「停止售卖并把未核销的票原价退回。只是想让它不再露出的话，下架就够了。」, confirm 结束并退款, cancel 再想想. Native lines said 「未开始的场次全部取消…」/「已付款的报名自动退款，个别订单转人工处理」 and the confirm read 结束主题. | **Fixed (pass 6).** OpsR3 lines = the MP's two sentences (refund, then the 下架 alternative; symbols `arrow.uturn.backward.circle` / `eye.slash`), confirm 结束并退款 / End and refund. Manual-order counts still show in the result row. The 「主题名」 first line: **fixed (pass 8)**: the 更多 entry seeds `topicName` from the topic-setting read (MP `setting.topicName`, wxml:648); the form passes it to `ClubGovernanceConsequence.endTopic.sheet`, which shows it as the sheet's object line above the consequences (title stays 结束主题, CU-C-154). The draft keeps only the `cancellationEpoch` anchor, so the request body is unchanged |
| club/topic-story | `ClubGovernanceStoryView`, `ClubStoryViews.swift` | Missing-param 链接已失效 + 返回 (wxml:13). | Already present (`MPReviewedPageScreen` `club.story.missingTopic`, CLB-r9-topic-story-01) |
| club/topic-story | `ClubStoryViews.swift` `ClubStoryGameplayCard` | Extra orange "no answer" chip on play rows (MP: an unanswerable play just has no 查看答案 button). | **Fixed (pass 3).** Chip removed |
| club/topic-story | `ClubGovernanceViews.swift` answer sheets | Sheet title was 「答案 · node」; MP (wxml:117, CU-C-152) titles it 答案 and shows the play title as a wrapping sub line. | **Fixed (pass 3).** Title = 答案; play title (MP `data-title`) as a `.subheadline` secondary line, both the club and host answer sheets |
| club/topic-story | same | No template id: MP shows a dead 看看模板; native says 模板暂不可用. | **Kept** (native explains instead of a dead button; UI test pins the text) |
| club/badges | `ClubBadgeManagementView.swift` | Matches: list, 全部勋章 · N 枚, create, grant picker, states. | Matches |
| club/apply | `ClubGovernanceCommandForm` (hostApply) | Submit must read 成为俱乐部主理人 / 提交中… (wxml:164-165); native read 提交申请. | **Fixed** (existing keys `settings.becomeClubHost`, `gap.club.coopPool.submitting`) |
| club/apply | same | 上一步 button: the MP nav back steps back (js:212 `onBack` → `step - 1`); native is a sheet with 关闭 in the bar, so 上一步 carries that behaviour. | **Kept** (reason given) |
| club/apply | same | Extra required-fields footer; 状态 row on the done card; done-state loading/error + 可建俱乐部 row. | Footer: **kept** (pass 7 re-check: it carries the MP `*` required marks and the MP 联系方式仅用于审核 note, wxml:63-80, as a native footer, CLB-r10-nat-apply-03). Done state: **re-checked (pass 12): matches** MP wxml:168-186: 已生效 status, 主理人 name when present, 可建俱乐部 (allowance), then 创建我的俱乐部 (`ClubCreateMyClubLink`) |
| club/create | `ClubOperationsViews.swift` | 返回上一页 was missing on the no-permission and limit states (wxml:23, 27). | **Fixed.** Secondary `Button("team.page.goBack") { dismiss() }` |
| club/create | same | 创建资格未确认 needs primary 重新检查 + secondary 返回上一页 (wxml:16-18). | **Fixed (pass 2).** 重新检查 `.borderedProminent`, 返回上一页 `.bordered` |
| club/create | same | Extra step checklist on the intro; media above the step header on step 3; extra 上一步. | **Fixed (pass 12).** Intro = title + 开始创建 (pinned step bar) only, the R-steps checklist removed (MP wxml:34-37). Step 3: the 封面 / Logo section moved under the step header and above 名称 (MP wxml:57-97) through a `stepMedia` slot on `ClubOperationsProfileForm`; edit and the flat UI-test form keep it before the form. 上一步: kept (MP nav back steps back, js `onBack`) |
| club/enroll | `ClubEnrollmentView.swift` | The stale inline error's action should read 重试更新 (wxml:20). | **Fixed** (`club.enroll.retryUpdate`, also added to `ClubEnrollmentLocalizations.fragment.json`) |
| club/enroll | same | MP order is sub line → 正在更新报名名册… → stale error (wxml:17-20); native had the sub line last. | **Fixed (pass 2)** |
| club/enroll | same | Extra escrow line (pinned by `test_club_member_pages`); the ticket count comes from the rows instead of `tk.signups`; MP hides zero-signup tickets once any ticket has signups (js:421-422 `hideEmpty`), native listed them all. | **Fixed (pass 11).** Escrow 「报名费由平台担保托管」 removed (not in any MP page; pin flipped to assertNotIn). Count re-checked: MP `signups: regs.length` (js:397) = native `registrants.count`, matches. `visibleTickets` applies hideEmpty |
| club/enroll | same | The 已支付 · 可退款 · 截止 summary is one dot line in the MP (wxml:50-53); native shows three `LabeledContent` rows. | **Kept** (same fields, same order; native rows keep each value readable at large Dynamic Type and in English, P12) |
| club/checkin-detail | `ClubCheckinRailView` via `ClubGovernanceViews` | The server `errorText` should be the missing title / denied sub-line (wxml:13-16); native dropped it on the loaded path. | **Fixed.** `reason: failure?.message` |
| club/checkin-detail | same | Extra 已退款 note on the rail (MP: the rail is just unlit; the header status says 已退款). | **Fixed (pass 2).** Visible line removed; the sentence is now the rail's VoiceOver hint |
| club/group-code | `ClubGovernanceCommandForm` (issueGroupCode) | The no-permission exit should be 进入俱乐部管理 (goManage → detail tab=manage); native just dismissed. | **Fixed.** Reuses `ClubGroupCodeMissingLinkView.manageDestination` |
| club/group-code → `components/club-game-code-sheet` | `ClubGovernanceCommandForm` (issueGroupCode), `ClubGroupCodePresentation.swift` | MP sheet order: title 活动核验团码 → code card → 主题/场次名 under the code → 保存到相册 (wxml:9-24, group-code wxml:38-39). Native put the session name in the Section header above the card and never passed `sessionName`, so it read name → title → code. | **Fixed (pass 8).** The form passes `sessionName` (`ClubRoleActivityLabel.entry`) and drops the header; the presentation shows it under the code, before the expiry timer and 保存到相册. Error state (CU-C-148 one-line error + 重试) and the save path were already present (sweep: no group-code fixture in `docs/sweeps/latest/mp-club`) |
| club/detail · `components/cy/timeline`, club/settlement · `components/cy/fe-reference-range`, topic-detail · `components/club-director-*` (10 sheets) | management / director surfaces | Owner-stage timeline, settlement date range + 导出, and the live-run director sheets (ready, recap, chapter, team, role, incident, broadcast, end confirm). | **Done (passes 41-43)**: every director sheet follows its MP component; timeline and settlement range rows already present (passes 38-39) |
| club/join-requests | `ClubManagementView.swift` | Loading should read 正在加载入会申请 (wxml:11); the empty state is the title only (wxml:20). | **Fixed** (`club.joinRequests.loading`) |
| club/join-requests | `MPReviewedPageScreen.swift` | A link without `clubId` should show the missing-param state with 返回 (wxml:12). | **Fixed.** `MemberMissingLinkState` |
| club/join-requests | same | Native rows push a detail page and 通过/拒绝 go through a review sheet; the MP does both in one tap. | **Re-checked (pass 12): matches.** The MP does not act in one tap either: 通过 opens a named confirm modal and 拒绝 a named reason sheet (js:131-157, `confirmReview` / `askRejectReason`). Native rows already carry visible 拒绝 (`.bordered`) / 通过 (`.borderedProminent`) like the card (wxml:31-40), plus 申请于 and the join message. The row's detail push is kept (no MP section added or reordered) |
| club/roles | `ClubOpsGovernanceSections.swift` | The owner row is name + 主理人 only; there is no footer line (wxml:23-45). | **Fixed** |
| club/roles | same | No members → full-page 暂无成员 (wxml:19, js:364). | **Fixed.** `ContentUnavailableView` when there are no delegable members and no assignments |
| club/settlement | `ClubGovernanceViews.swift` settlement | The direct ledger is for the owner only (`summary.isOwner`, wxml:9). | **Fixed** |
| club/settlement | same | MP order puts the 已入账 card after the funds stages. The native funds section also carries the withdraw button that the MP shows under the card, so moving the card would split card and button (and `test_club_ops_customer` pins card-before-funds). | **Kept** (reason given) |
| club/event-ops | `ClubOpsEventView.swift` | With no topics and no series, the MP hides 重复方式 (wxml:178). | **Fixed** |
| club/event-ops | same | 当前身份不能运营活动 needs 返回 (wxml:15-16). | **Fixed (pass 3).** `.bordered` 返回 (`action.back`) on the denied `ContentUnavailableView` |
| club/event-ops | same | 本场名册 · N 人 as the roster title. | Already present (CLB-event-ops-02) |
| club/event-ops | same | Inline 日期清单 and 重复方式 forms instead of push rows. | **日期清单 fixed (pass 25)**; 重复方式 inline form still **Not done** (large: the create form lives in `ClubGovernanceCommandForm` with its own review/return flow) |
| club/notify | `ClubGovernanceCommandForm` (sendNotification) | 当前身份不能发通知 | Already present (`ClubOpsNotifyDeniedText`, a `ContentUnavailableView`) |
| club/notify | `ClubGovernanceCommandForm.swift` | A failed 预览受众 is inline 受众预览失败 + reason + 重试 (wxml:59-62); native showed the generic form error. | **Fixed (pass 3).** Dedicated section before any review, 重试 re-runs the preview (`club.notify.previewFailed`) |
| club/notify | same | 投递状态 is its own section with 刷新 / 刷新中… in the section head, then the five counts and 只重试失败项 (wxml:72-111); native mixed the counts and a 刷新 row into the generic 已提交 receipt section (a parallel pass-4 run had only retitled that section). | **Fixed (pass 5).** New `Section` headed 投递状态 (`club.notify.deliveryStatus` from the parallel pass-4 run, header trait) with a `.borderless` 刷新 button (`notifyRefreshButton`, same id `club.notify.refreshCampaign`) in the header; counts, 只重试失败项 and the refresh notice moved into it |
| club/notify | same | Extra review fact rows: after 预览受众 the MP shows only the preview card 「N 人」 (+ 该分群暂无成员 at 0, wxml:55-64); native repeated 受众/标题/内容 and 站内/订阅消息 as fact rows above it. | **Fixed (pass 7).** The notify review section is the preview summary + the send button only (title/content stay in the form above). Send-button wording 发送给 N 人 kept (deliberate CLB-notify-01 choice) |
| club/governance | `ClubGovernanceViews.swift` (.bans), `ClubOpsMemberActionCard.swift` | Full-page 暂无可治理成员 (wxml:18, js:403: no members and no bans). | **Fixed (pass 3).** The card reports its member count (`onLoaded`); no bans + 0 members shows a `ContentUnavailableView` instead of the records section |
| club/governance | same | Appeal mode: MP page title 封禁申诉 (js:224); native drew it as an in-content headline section. | **Fixed (pass 3).** Inline bar title via `pageTitleKey` (`club.gov.casesAppeal`); headline section removed (OWNER RULE 2) |
| club/customers | `ClubOpsCustomerViews.swift` | The count line sits as the list section header after the filter (native pattern; the count follows the filter); the filtered-empty CTA 查看全部客户 is a borderless button under the empty state, not inside it. | **Kept** (the CTA's fences are pinned in place by `test_club_customer_clear_filters`; moving it needs the clear closure threaded into the list view) |
| club/customer-detail | `ClubOpsCustomerViews.swift`, `ClubCustomerInlineEditor.swift` | In edit mode the editor replaces the card, the heading reads 编辑标签与备注 and 取消 sits in the heading (wxml:82-99). | **Fixed (pass 2).** The editor owns the 标签与备注 section; 取消 moved from a row into the header (VoiceOver: 取消编辑标签与备注) |
| club/payout-receiver | `ClubPayoutReceiverView.swift` | Binding needs a WeChat code (`PayoutReceiverBridge.payoutOpen`). | Blocked (WeChat/backend), not a view gap |
| club/edit | `ClubOperationsViews.swift` | 改为转让主理人 is only inside the dissolve confirm in the MP (scene-club-edit `cy-danger-confirm` alt, utils/danger-actions.js `club.dissolve.alt`); native shows a permanent row. | **Fixed (pass 17).** See pass 17
| club/edit · 解散 confirm (`utils/danger-actions.js` `club.dissolve`) | `ClubGovernanceConsequence` (dissolve) | MP lists three consequences: 全部成员会被移出俱乐部，同时失去群聊入口 / 俱乐部名下的活动与会员权益一并下架；已报名的不会自动取消，也不会自动退款 / 此操作不可撤销. Native had two lines, and the first said upcoming events close, which reads as if sign-ups were cancelled (the MP says they are **not** cancelled or refunded automatically). | **Fixed (pass 8).** OpsR3 `r3club.consequence.dissolve.line1-3` = the MP's three sentences (en + zh-Hans), symbols `person.2.slash` / `calendar.badge.minus` / `exclamationmark.triangle`. Title 解散「name」？: **fixed (pass 10)**: the edit page's `ClubDissolvedReturn` now carries `profile.club.name` through the blockers page into the form, and the sheet titles itself `club.gov.consequence.dissolve.titleNamed` (Dissolve “%@”? / 解散「%@」？); without a name it keeps 解散这个俱乐部？ |
| club/detail · 退出 confirm (`utils/danger-actions.js` `club.quit`) | `ClubActionPanel` confirmation dialog | MP: 退出「name」？, 重新进来时… line, three consequences, confirm 退出俱乐部. | Matches (pass 8 check): system confirmation dialog with 退出「name」？, the rejoin line and `ClubLeaveConsequences` (the MP's three sentences). The MP alt 只关掉群聊提醒 is not offered (no per-club mute in the native panel); flagged |
| club/workbench | `MPReviewedPageScreen.swift` redirect | MP error state 没能进入俱乐部管理 + 重试进入 + 返回俱乐部. | Already present (CLB-workbench-03, CLB-r11-workbench-01) |

## Pass 2: OWNER RULE 2 (navigation + one design system)

Scan of every `App/Club*.swift` player file:

- `.font(.system(size:))`, `.tracking`, `.kerning`, custom font names, `Color(red:)`, `LinearGradient`, custom `.shadow`: **none**.
- Club home (`ClubHomeView`) is a tab root: `cyRootHeader` sets `.navigationTitle` + `.navigationBarTitleDisplayMode(.large)` (title 发现).
- Pushed club pages: every file that sets a navigation title also sets `.navigationBarTitleDisplayMode(.inline)` (37 files, titles = inline count in each).
- Per-page styling found: the club list thumbnail was hand-built twice (`ClubHomeView`, `ClubDirectoryView`, radius 10). **Fixed:** one shared `ClubRowThumbnail` in `ClubComponents.swift` on the `CYRadius.md` token.

## P17 (club home order) where the MP allows

- Identity header: cover, logo + name, 「类型 · N 名成员 · 入会方式」, a face pile with +N, and 邀请成员 for owner/admin. The host/city line moved to 概览, so the header now reads like P17's identity header.
- "Next event card with countdown" and "pinned poll" between the header and the feed: the MP has neither on the club page. It has tabs, with 活动 as its own tab, so nothing was added.
- "Sticky primary action at the bottom": the MP's floating 加入 capsule on 概览 is native since pass 16 (`ClubActionPanel` `.floating`).

## Strings added (en + zh-Hans)

Fragment `docs/port/strings/mp-club-r3.json` and `Resources/Localizable.xcstrings`:

| Key | en | zh-Hans |
|---|---|---|
| `club.community.composerPrompt` | Anything fun to share? | 有什么新鲜好玩的分享吗？ |
| `club.community.signInToView` | Sign in to see posts | 登录后查看帖文 |
| `club.topic.more.story` | Story & play | 剧情与玩法 |
| `club.topic.more.ledger` | Check-in records | 核销记录 |
| `club.enroll.retryUpdate` | Try updating again | 重试更新 |
| `club.joinRequests.loading` | Loading join requests | 正在加载入会申请 |
| `clubR11.customer.cancelEditA11y` | Cancel editing tags and remark | 取消编辑标签与备注 |
| `club.notify.previewFailed` | Audience preview failed | 受众预览失败 |
| `club.gov.casesAppeal` | Ban appeal | 封禁申诉 |
| `r3club.consequence.dissolve.line1` (OpsR3, value changed) | Every member is removed from the club and loses the group chat. | 全部成员会被移出俱乐部，同时失去群聊入口 |
| `r3club.consequence.dissolve.line2` (OpsR3, value changed) | The club’s events and member perks are taken down. Existing sign-ups aren’t cancelled or refunded automatically. | 俱乐部名下的活动与会员权益一并下架；已报名的不会自动取消，也不会自动退款 |
| `r3club.consequence.dissolve.line3` (OpsR3, new) | This can’t be undone. A dissolved club can’t be restored. | 此操作不可撤销，解散后无法恢复这个俱乐部 |
| `club.notify.deliveryStatus` | Delivery status | 投递状态 |
| `club.gov.consequence.dissolve.titleNamed %@` | Dissolve “%@”? | 解散「%@」？ |
| `club.community.pinnedNoticesTitle` | Notices · Start here | 公告 · 新人先看 |
| `club.community.noticeNoText` | (No text) | （无文字内容） |
| `club.community.noticeUnreadA11y %@` | Unread notice: %@ | 未读公告：%@ |
| `club.community.noticeA11y %@` | Notice: %@ | 公告：%@ |
| `club.ops.locked.sub` | Only the host can set these | 仅主理人可设置 |

## Contract test pins updated (with reason)

- Pass 3: `test_club_ops_join_notify.test_appeal_mode_and_roles_title`: the appeal-mode title moved from an in-content headline to the inline bar title (OWNER RULE 2); the pin now checks the same `appealMode` gate in `pageTitleKey`.

- Pass 2: `test_club_ops_customer.test_detail_keeps_topic_route_edit_gate_and_hidden_amount` and the `operation == .customer` span hash in `test_club_leaderboard_member_navigation`: the inline editor now owns the 标签与备注 section (MP edit heading 编辑标签与备注 + 取消). The route, edit gate and hidden amount they guard are unchanged.

- `test_community_media_integration.test_club_public_entry_is_outside_governance`: the ClubHomeView feed call now also passes `onSignIn` (guest 登录后查看帖文). The public, non-governance entry it guards is unchanged.
- `test_club_detail_page_ready`: comment only. The pending key is now used by `ClubOverviewFacts` on 概览, not the header.

## Commits

1. 概览 facts row (主理人 / 俱乐部类型 / 所在城市) and the header trim.
2. 发现 title, club 帖文 composer pill + guest sign-in, topic-detail MP order.
3. Club ops pages: MP wording and gates (join-requests, enroll, checkin-detail, group-code, settlement, apply).
4. Roles, event-ops and join-requests MP states.
5. This receipt.
6. 创建俱乐部 no-permission / limit: 返回上一页.
7. 角色与权限 empty state 暂无成员.
9. Pass 3: topic-story answer sheet title + no-answer chip, event-ops denied 返回, notify 受众预览失败 + 重试.
10. Pass 3: governance 暂无可治理成员 full-page empty state; topic-detail director-ended review hides 核销/主题/接下来.
11. Pass 3: governance appeal-mode title 封禁申诉 in the nav bar.
12. Pass 4: merge combined-r7; club detail 加入 section on 概览 only.
13. Pass 4 (parallel run): notify receipt section titled 投递状态; 发现 message bell flagged.
14. Pass 5: merge combined-r7 (xcstrings: both sides' keys, 22 added); notify 投递状态 section with 刷新 in its header.
16. Pass 6: 结束主题 confirm in MP copy (结束并退款, 下架就够了).
15. Pass 6: merge combined-r7 (xcstrings: both sides' keys, 28 added); club 帖文 公告 · 新人先看 (≤2 pinned notices with unread dots).
17. Pass 7: merge combined-r7 (xcstrings: both sides' keys, 16 added); notify review = preview card only (MP wxml:55-64).
18. Pass 8: merge combined-r7 (xcstrings: combined is a superset; 35 keys take its newer values); 出示团码 card in MP order (code → session name → 保存到相册); 结束主题 confirm names the topic; 解散 confirm in the MP's three consequences.
20. Pass 10: merge combined-r7 (xcstrings: combined is a superset); 查找俱乐部 split into 你的俱乐部 / 发现 rows (P25); 解散 confirm titled 解散「name」？.
19. Pass 9: merge combined-r7 (xcstrings: combined is a superset); d4 club detail mounts the 帖文 feed (18:15 sweep); d4-badges / d4-stamps crash written up.
21. Pass 11: 报名名册 escrow line removed, hideEmpty tickets, team row colours.
22. Pass 12: merge combined-r7 (xcstrings: combined is a superset, plural variants); club fixtures follow the UI language; 创建俱乐部 intro without the checklist and 封面/Logo under the step-3 header; join-requests and apply done re-checked.
23. Pass 17: merge combined-r7; 改为转让主理人 moved into the 解散 confirm as the MP alternative (with its hint).
29. Pass 24: merge combined-r7; club join / apply / leave haptics for success, refusal and prepare failure.
28. Pass 23: merge combined-r7; club detail join action as a full-width bottom bar (01:20 sweep).
27. Pass 22: topic-detail director load states (empty / network / business error, a refused read no longer renders nothing).
26. Pass 21: merge combined-r7; apply note moved into an MP-style 申请加入 sheet, capsule always enabled (d4-detail).
25. Pass 19: merge combined-r7; declined club detail follows the MP (no red tag, reason line only, 重新申请 capsule in d4-detail).
24. Pass 18: merge combined-r7 (xcstrings: combined + our `club.ops.dissolve.transferHint`); club/edit full re-check, extra header row and admin note removed, locked card gets 仅主理人可设置.
8. Pass 2: shared club thumbnail, customer-detail edit heading, create check-failed 返回上一页, enroll order, check-in rail refund note.

## Sweep check (pass 7, build 070117595, `docs/sweeps/latest/mp-club/sheet-zh-Hans.jpg`)
Most tiles are the launch logo (coordinator 17:40: taken under load, ignore). Readable tiles: `d4-enroll` 报名名册 and `d4-members` 成员 look right (inline titles, grouped lists). `d4-channels` shows the category headers 「Announcements」/「Community」 in the Chinese UI, but those are channel-category names from `App/DesignFixtures/D4Fixtures.swift:108-109` (server data), not app copy. Re-check on the clean sweep.

## Pass 9: coordinator sweep 18:15 UTC (build 95b4643ab, `docs/sweeps/latest/mp-club/sheet-zh-Hans.jpg`)

| MP page | Native | Sweep finding | Status |
|---|---|---|---|
| `pages/club/detail` 帖文 tab (wxml:96-158, `/api/club/post/list`) | `App/ClubDetailView.swift:111-168`, fixture `App/DesignFixtures/D4Fixtures.swift` | `zh-Hans-d4-tab-posts.jpg`: 帖文 showed 「当前版本暂不可查看俱乐部帖子」. The view is right: with a community context it mounts `ClubCommunityFeedView` (MP post list, 公告 · 新人先看, composer pill, MP empty state). The d4 fixture never passed one, so the sweep hit the no-community fallback. | **Fixed (fixture).** `ClubCommunityFixture.context(identity:clubID:)` (offline transport, rows carry the requested club id); `d4-tab-*` and `d4-detail` pass it for viewer 701 / club 81. Re-check on the next sweep |
| `pages/talent/*` badge wall / stamp album (d4-badges, d4-stamps; also mp-roam `e2-stamp-album`, same `D4MeFixture(.stamps)`) | `D4MeFixture` → `ObjectBadgeWallView`, `RoamStampAlbumView` | App quits right after launch (home-screen tile), in both languages. | **Not done: not reproducible here** (no simulator in the cloud run). Checked statically: both cases resolve in `DesignFixtureRegistry.make` (lines 99, 103, 129); no `fatalError`/force-unwrap on the badge path; the only `try!` is `RoamExperienceFixtureReader.scope` (stamps only, constant input). Common to all three quitting fixtures (with mp-mine `e4-tickets`): `.cyHideTabBar()` + `cyPageTitle` on a fixture `NavigationStack` with **no** `AppSession` — new since 17:23, when design fixtures stopped building the production session (`5e2a0a57f`, mp-home). Needs the crash log from `xcrun simctl launch … --design-fixture d4-badges` (`~/Library/Logs/DiagnosticReports`). **Fixed by the coordinator in `1300a48db`** (palette `.accentColor` ↔ root `.tint` recursion); the 19:36 sweep renders both |

## Pass 10: P25 / P26 (design-principles e08794fe6)

| MP page | Native | Difference | Status |
|---|---|---|---|
| none (查找俱乐部 has no MP page; the MP searches clubs through unified search, and talent/list wxml:74 keeps one unsplit list on the tab root) | `App/ClubDirectoryView.swift` | `en-d4-directory.jpg`: every result was the same three-line row (name / style · city / N members) with an "Apply to join" pill, whether or not the viewer was already in the club. P25: the viewer's clubs are navigation, other clubs are a decision. | **Fixed.** Section 你的俱乐部 (`club.home.yours`; owner / joined): thumbnail, name, member count, chevron. Section 发现 (`club.home.discover`, header shown only when both sections exist): thumbnail, name, one secondary line (N 名成员 · description, else style · city, `.lineLimit(1)`) and one trailing `.bordered` `+ 加入` / 申请加入 (`.fixedSize()`, same ids `club.directory.<id>.join`); pending keeps 审核中. 我创建的俱乐部 (`ClubOwnedView`) uses the 你的俱乐部 row. Existing keys only. Talent/list tab root **not split** (MP UI-19 comment: 不再分「我的 / 附近」两段) |
| club/detail 帖文 (P26) | `ClubDetailView` 帖文 tab | Non-member must see real posts, never a "not available in this version" placeholder; one prominent Join. | Feed mounted in pass 9 (fixture). Join stays the 概览 加入 section (MP floating capsule is 概览-only); no second CTA on 帖文. Re-check on the next sweep |

## Pass 11: sweep 18:54 UTC (build 1300a48db, `docs/sweeps/latest/mp-club/sheet-zh-Hans.jpg`, `sheet-en.jpg`)
| Screen (shot) | Native view | Seen | Fixed? |
|---|---|---|---|
| club/enroll (`zh-Hans-d4-enroll.jpg`) | `ClubEnrollmentView` | Sub line followed by 「报名费由平台担保托管」 (not in the MP); the team row (title + 时间待定 · 已报名 8 人) drawn in tint blue / light blue because `.primary`/`.secondary` resolve against the Button's tint. | **Fixed.** Escrow row removed (see table); team Button `.tint(.primary)` so the title reads primary and the meta secondary, row highlight kept |
| club/detail 帖文 (`zh-Hans-d4-tab-posts.jpg`) | `ClubDetailView` | Still 「当前版本暂不可查看俱乐部帖子」. | Build predates pass 9 (`bb15728bd` mounts the feed in the d4 fixture); re-check on the next sweep |

## Pass 12: sweep 19:36 UTC (build 3568fe51b, `docs/sweeps/latest/mp-club/sheet-zh-Hans.jpg`, `sheet-en.jpg`) + Not done rows
| Screen (shot) | Native view | Seen / difference | Fixed? |
|---|---|---|---|
| club/detail 帖文 (`zh-Hans-d4-tab-posts.jpg`) | `ClubDetailView` | Shows the MP feed now (composer pill, post card). | ✓ re-checked (pass 9 fix landed) |
| club/detail, members, posts, channels, channel chat (`zh-Hans-d4-detail.jpg`, `-d4-members`, `-d4-tab-posts`, `-d4-channels`, `-d4-channel-chat`) | `ClubFixtureReader`, `ClubCommunityFixture`, `D4ChannelsHost` | Fixture data English in the Chinese UI (Fixture club 81, Offline sample club description, Fixture creator/type/city, Announcements / Community, club-news, Saturday route…), coordinator 19:50 "fixture data must follow the UI language". | **Fixed.** `ClubFixtureReader.designCopy` (set only by the D4 design fixture, so UI tests keep their English pins) and `ClubCommunityFixture.context(…, designCopy:)` pick zh-Hans copy when the UI is Chinese; channel categories, names, senders and messages use `tt(en, zh)` (the en golden-path pin "Saturday route…" is unchanged) |
| club/create intro + step 3 | `ClubOperationsViews.swift` | See table row club/create. | **Fixed** |
| club/join-requests, club/apply done | see table | Re-checked against the MP js/wxml. | Matches |
| club/detail (`zh-Hans-d4-detail.jpg`) | `ClubDetailView` | ~60 pt gap between the header card and the 帖文/活动/概览 bar. Not reproducible without a simulator (likely list section spacing around the tab-bar row). | **Fixed (pass 13)**, see below |

## Pass 13: sweep 20:11 UTC (build a250afd77, `docs/sweeps/latest/mp-club/sheet-zh-Hans.jpg`, `zh-Hans-d4-detail.jpg`)
| Screen (shot) | Native view | Seen / difference | Fixed? |
|---|---|---|---|
| club/detail (`zh-Hans-d4-detail.jpg`) | `ClubDetailView.pageHeader`, `ClubDetailTabBar` | Still ~55 pt of empty space between the header card and the 帖文/活动/概览 picker, and again under it. Cause: the app-wide 24 pt `listSectionSpacing` (CYScreenStyle) plus the clear picker row's default 44 pt row padding. The MP tabs sit right under the header (detail wxml:96-110). | **Fixed.** Header section and tab-bar section use `.listSectionSpacing(.compact)` (same per-section pattern as `ProjectEditView`); the picker row insets are `CYSpacing.xs` vertical / `CYSpacing.lg` horizontal. Re-check on the next sweep |
| club/detail, members, posts, channels (`zh-Hans-*`) | fixtures | Still English data in Chinese. | Build a250afd77 predates pass 12 (`09e019a4d`, not yet in `ui/combined-r7`); re-check once merged |

## Pass 14: contract cleanup (20:40) + sweep 20:45 UTC (build bb76e327c, `docs/sweeps/latest/mp-club/sheet-zh-Hans.jpg`, `sheet-en.jpg`)
| Item | Native | Seen / difference | Fixed? |
|---|---|---|---|
| Contract cleanup `/api/club/update` | `Core/ChannelDiscordMessaging.swift` `ClubTabAndAdminParityCatalog` (club.create_edit) | The catalog still listed the native-only name `api/club/update`. Every real call already goes to the MP route `POST /api/club/update-mine` (`ClubOperationsContracts.swift:135`, `RePoint03ClubUpdate`). | **Fixed.** The catalog row lists `api/club/update-mine` under `backendEndpoints` (a MATCH row in `backend_route_status.csv`); `api/club/update` is gone from the app's call literals (the missing→production adapter row in `ChinaReviewedRouteCapability` stays, pinned by `test_club_edit_page_ready`) |
| Contract cleanup `/api/im/poll/create-receipt` | `Core/GroupPollCoordinator.swift`, `GroupPollService.swift`, `BusinessRuntimeConfiguration.swift:162`, `App/GroupPollViews.swift`, `App/BeGapImDesk.swift:181` | Drop; use the `create` reply / `result`. | **Fixed (pass 20) in production:** the route is no longer granted (`ReviewedPlayerWriteLeases.beGapImRoutes` drops `.imPollCreateReceipt`), so `client.permits("api/im/poll/create-receipt")` is false, `canRecoverCreationReceipt` is false, the 只回读原投票创建请求 button never shows and a lost create reply reads as `poll.unknown` (the `create` reply / `result` read is the record, as in the MP). The BeGapImDesk tool's poll-receipt read is removed. The dormant service method, feature case and its unit tests stay until a compiler run can delete them together (left literal: `GroupPollService.swift:15`, `BusinessRuntimeConfiguration.swift:162`, acknowledged in `no_backend_allowlisted_routes.txt`). Earlier note: the receipt read is the relaunch recovery for an unanswered create (journal + draft + 6 permit checks) with ~20 Swift unit tests (`GroupPollOptionalRecoveryTests`, `NativeChannelHostIndependentReadGateTests`) built around it; removing it safely needs a compiler run. Next pass: gate `canRecoverCreationReceipt` off, read `result` instead, delete the receipt tests with the feature |
| club/enroll (`zh-Hans-d4-enroll.jpg`) | `D4ClubOpsFixture(.enroll)` | Topic row 「Fixture topic」 in the Chinese UI. | **Fixed.** The enroll fixture overrides the `.topics` read with 示例主题 when the UI is Chinese (en unchanged) |
| d4-badges (`zh-Hans-d4-badges.jpg`) | `ProfileFixtureReader.profileBadges` | Fixture city medal / Fixture achievement / Fixture identity / Synthetic unlock condition in Chinese. | **Fixed.** Names and conditions follow the UI language (same pattern as mp-roam's stamp album fixture); English unchanged for `RoamBadgeWallFlowTests` |
| club/detail (`zh-Hans-d4-detail.jpg`) | `ClubDetailView` | Header → tab bar gap still visible. | Build bb76e327c predates pass 13 (`3de78d3c3`); re-check after the next combined merge |

## Pass 15: sweep 21:09 UTC (build 405948d58, `docs/sweeps/latest/mp-club/sheet-zh-Hans.jpg`, `sheet-en.jpg`)
| Screen (shot) | Native view | Seen / difference | Fixed? |
|---|---|---|---|
| club/detail 帖文 (`zh-Hans-d4-tab-posts.jpg`, `en-d4-tab-posts.jpg`) | `ClubCommunityViews.swift` post tile action bar | The like button shows its name 「点赞或取消点赞」 and wraps to three lines; in English the row truncates to "Like / Com / Re / Shar". MP `components/cy/post-card/index.wxml:120-148`: the action row is icon-only 赞 / 评论 / 转发 / 分享 with the count beside the icon and nothing at 0 (`{{post.likeCount \|\| ''}}`); the spoken name sits in `aria-label`. | **Fixed.** New `actionCount` helper: icon + count when > 0, icon only at 0 (`.labelStyle(.iconOnly)`); 转发 / 分享 / ··· are icon-only labels. Spoken names stay (`accessibilityLabel` on like/comments, the Label title on the others); every control is ≥ 44 pt. The 收起评论 state keeps its text |
| club/detail (`zh-Hans-d4-detail.jpg`) | `ClubDetailView` | Header → tab-bar gap is gone (pass 13 landed). | ✓ re-checked |
| d4-badges, d4-enroll (`zh-Hans-d4-badges.jpg`, `zh-Hans-d4-enroll.jpg`) | fixtures | Fixture names still English in Chinese. | Build 405948d58 predates pass 14 (`67a8a927c`); re-check after the next combined merge |


## Pass 16: Not done row club/detail · join (floating 加入 capsule, P17)
No new coordinator finding for mp-club since 21:20 (latest sweep is still build 405948d58, checked in pass 15).
| MP page | Native view | MP sections | Optimizations / fix |
|---|---|---|---|
| `pages/club/detail` wxml:1028-1036, js:2530-2590 | `ClubDetailView.floatingJoin` → `ClubActionPanel(placement: .floating)` | Floating 加入 / 申请加入 / 重新申请 capsule on 概览 only, bottom-right, hidden for the owner and for members; greyed 等待主理人审核 when pending; guests sign in first (js:2531); apply asks for the required 60-char note (js:2537-2548) | **Fixed.** 概览 no longer draws the 成员身份 section under the header for non-members: the action is a `.borderedProminent` capsule (`.large`) in the List's bottom `safeAreaInset`, trailing like the MP; pending is the same capsule disabled. Status, the 申请留言 field + help/required/too-long text, progress, errors and the unknown-outcome readback sit in one `.regularMaterial` card above the capsule only when there is something to read. The same panel instance stays mounted after a join so the joined chip and the server readback stay visible (members then see nothing there; 退出 stays the page-end row on 概览 and the header row on the other tabs). Same confirmation dialog, identifiers (`club.action.join/apply/gated/signIn`, `club.application.message`) and request path as before, so `ClubActionFlowTests` keep their queries. Not copied: the scroll-to-hide animation (the capsule stays, P17 sticky action). Needs a look on the next sweep (no d4 fixture is a non-member yet) |


## Pass 17: Not done row club/edit · 改为转让主理人 (sweep 22:11 UTC, build 8fa84e4d3, `docs/sweeps/latest/mp-club/sheet-zh-Hans.jpg`, `sheet-en.jpg`)
Sweep check: all nine club tiles read in the UI language now (d4-badges, d4-enroll, d4-detail fixture data in zh). `d4-detail` still shows the 入会申请已拒绝 status with no capsule: build 8fa84e4d3 predates pass 16 (`603876c21`), re-check next sweep. `d4-stamps` grey discs belong to mp-roam (22:20 sweep, same `RoamStampAlbumView`).
| MP page | Native view | MP sections | Optimizations / fix |
|---|---|---|---|
| `pages/club/edit` + `components/cy/scene-club-edit` 危险操作, `utils/danger-actions.js` `club.dissolve` (alt `{ text: 改为转让主理人, hint: 把俱乐部交给别人打理，成员和内容都留着 }`), edit js:35-39 `goGovernance` | `ClubOperationsViews.swift` (危险操作 section), `ClubGovernanceCommandForm.transferInsteadAction`, `ClubGovernanceConsequence.sheet(alternative:)`, `ClubConsequenceSheet` | 危险操作 = 解散俱乐部 + its consequence line only; the transfer is the lighter alternative inside the dissolve confirm | **Fixed.** The permanent 改为转让主理人 row under 解散 is gone. The 解散「name」？ consequence sheet now shows 改为转让主理人 in its own section above the destructive confirm, with the MP hint as the section footer (`club.ops.dissolve.transferHint`, en + zh-Hans). Tapping it cancels the review, closes the dissolve form without dissolving, and pushes 成员治理 (governance, where the transfer lives) from the blockers page via `ClubDissolvedReturn.transferInstead` → `.navigationDestination(isPresented:)`. Only the edit page passes the callback, so other consequence sheets are unchanged |

## Pass 18: club/edit full page (no new coordinator finding; latest sweep is still build 8fa84e4d3, checked in pass 17)
| MP page | Native view | MP sections | Optimizations / fix |
|---|---|---|---|
| `pages/club/edit` → `components/cy/scene-club-edit/index.wxml` (whole page, not only 危险操作) | `ClubOperationsViews.swift` `ClubOperationsProfileForm.editSections` + edit page | MP order: load states (正在读取俱乐部资料 / missing-param / 暂无编辑权限 / 编辑资料没能打开 / 网络连接失败) → draft panel → 俱乐部形象 (头像, 封面) → 基础信息 (名称* 城市* 关键词 风格) → 俱乐部介绍 (200 counter) → 定位 (俱乐部类型, 活动倾向 as disclosure rows + half sheets) → 会员经营配置 (owner: 成员优先报名, 入会需要审批, 成员保留名额 个; admin: locked card) → 危险操作 (owner) → 保存修改. Native: all ✓ in MP order (draft recovery section, load states, 形象 → … → 危险操作, bottom save). Extra: a cover · name · city · 主理人/管理员 header row above the form (CLB-r10-nat-edit-01 cited an MP club head that the MP snapshot does not have; 头像/封面 already sit in 俱乐部形象), and a 「你是管理员 · 只能改展示信息」 line at the top of 基础信息 for admins (not on the MP page). Missing: the locked card's 「仅主理人可设置」 sub line (wxml:124) | **Fixed.** Header row removed (`clubIdentityHero`; `test_club_operations_contracts` no longer requires `PlayerFeedRemoteImage` in the edit UI, reason in the pin). Admin note removed; the locked card reads 只有主理人能改经营配置 → 仅主理人可设置 (`club.ops.locked.sub`, en + zh-Hans, one combined VoiceOver element) → 当前: … . Pins: `test_club_member_pages.test_edit_admin_note_and_locked_settings` now asserts the note is gone and the sub line present; `ClubEditAdminLockFlowTests` admin test renamed and asserts no note. Kept: 当前: with an ASCII colon (two string fragments pin it) |

## Pass 19: coordinator sweep 23:20 UTC (build b3b03703a, `docs/sweeps/latest/mp-club/zh-Hans-d4-detail.jpg`)
Merged `origin/ui/combined-r7` (xcstrings: combined + our `club.ops.locked.sub`).
| MP page | Native view | MP sections | Optimizations / fix |
|---|---|---|---|
| `pages/club/detail` declined applicant (wxml:82, 280-283, 342-345, 1028-1038) | `ClubDetailView.statusTags`, `App/DesignFixtures/D4Fixtures.swift` | MP for `myJoinStatus === 2`: no status tag; 「申请未通过：reason」 in secondary text under the header only when the server sent a reason; the locked 通过审核后可看成员名单 / 通过审核后可看贡献榜 lines stay (they are in the MP for every non-member of a 需审核 club); the one action is the floating 重新申请 capsule on 概览. Shot: red 「入会申请已拒绝」 tag in the header and no capsule (the d4 fixture passed no action coordinator, so the panel never mounted). | **Fixed.** Red rejected tag removed; the reason line is `.secondary` (MP `--cy-text-secondary`) and only drawn with a reason. d4-detail (visitor) now passes a synthetic `ClubActionCoordinator` (`D4ClubActionWriter`, never sends) so the 重新申请 capsule renders. Locked rows **kept** (MP content). Re-check next sweep |

## Pass 20: contract cleanup Not done row (no new coordinator finding for mp-club; sweep 23:50 is build 793c3190b, before pass 19)
| Item | Native | Fix |
|---|---|---|
| `/api/im/poll/create-receipt` (drop) | `App/ReviewedPlayerWriteLeases.swift` `beGapImRoutes`, `App/BeGapImDesk.swift` | Production grant and the desk caller removed; see the Pass 14 row. Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 52/52 new 0, design consistency PASS |

## Pass 21: coordinator sweep 00:20 UTC (build 283dd3b52, `docs/sweeps/latest/mp-club/zh-Hans-d4-detail.jpg`, `en-d4-detail.jpg`)
Merged `origin/ui/combined-r7`. Rest of the sheet re-checked in both languages: d4-directory, d4-tab-posts, d4-members, d4-badges, d4-stamps, d4-enroll, d4-channels, d4-channel-chat all render in the UI language, with no debug text and native titles.
| MP page | Native view | MP sections | Optimizations / fix |
|---|---|---|---|
| `pages/club/detail` join / apply (js:2530-2550 `onJoin`: approval clubs open `modal.show({ title: 申请加入, content: 给主理人说一句吧，比如你是谁、想跟哪种局（必填，60 字内）。, editable, placeholderText: 朋友推荐来的，想跟一次夜行, confirmText: 提交申请 })`; wxml:1028-1036 capsule) | `App/ClubActionPanel.swift` floating placement (`floatingBar`, new `applyForm`) | Shot: the 重新申请 capsule is greyed out (it stays disabled until the required note is filled), and the note field + help sit in a see-through `.regularMaterial` card over 成员 · 3 / 本团贡献榜, so the list text shows through the field. In the MP the capsule is always tappable and the note is asked in the modal. | **Fixed.** On 概览 the capsule (申请加入 / 重新申请, same id `club.action.apply`) is enabled and opens a `.sheet` (`.medium`/`.large` detents): inline title 申请加入 / 重新申请, the club name as the section header, the MP prompt line, the note `TextField` with the MP placeholder, 取消 (cancellation) and 提交申请 (confirmation, `admission.submit`, disabled while the note is empty or over 60 characters, with the too-long line in the footer). 提交申请 is the one confirmation, as in the MP: it prepares and sends directly, with no second dialog. The material card now shows only status, progress and errors. Join (open clubs), leave and the header/page-end placements keep the system confirmation dialog. New keys `club.application.prompt`, `club.application.placeholder` (en + zh-Hans). `ClubActionFlowTests` apply cases now go through the sheet (`openApplication` / `submitApplication`, ids `club.application.submit` / `club.application.cancel`). Re-check on the next sweep |

## Pass 22: Not done row topic-detail director (no new coordinator finding for mp-club; latest sweep f8574edab predates pass 21, so the 申请加入 sheet is re-checked on the next sweep)
The ten director sheets were compared by MP copy against native. 结束这场活动？ (`club-director-end-confirm`, wxml:343-348) already matches (`club.topic.directorEnd.*` alert). The chapter / team / role / broadcast / incident sheets still open the generic director page (`PlayDirectorView`), so that Not done row stays; first fix the director's own load states, which the MP keeps apart from the page body.
| MP page | Native view | MP sections | Optimizations / fix |
|---|---|---|---|
| `pages/club/topic-detail` director load states (wxml:159-171; director.js:378-385 `classifyLoadError`, 812-818) | `App/ClubTopicDirectorMount.swift` `ClubTopicDirectorEmbeddedMount` | MP: loading skeleton; `business-error` 导演台读取失败 + server sentence (default 活动导演台暂时无法打开) + 重新加载; `network-error` 网络连接失败 + 重新连接; `empty` (NOT_FOUND) 还没有可管理的活动局 + 先从俱乐部管理区开一场，再进入导演台。 Native drew only one 导演台加载失败 state for transport errors, and **nothing at all** when the server refused the read (`phase == "rejected"`), so the director block silently vanished. | **Fixed.** `loadState(phase:issue:)` maps the coordinator: `rejected(404)` → empty (server sentence or the MP sub line), other refusals → 导演台读取失败 + sentence + 重新加载, `failed` with `.unknownResult` (transport / non-2xx) → 网络连接失败 + 重新连接, other `failed` → 导演台读取失败. All `ContentUnavailableView`, `.bordered` retry (same id `club.topic.director.retry`). zh title now reads the MP 导演台读取失败. New keys `club.topic.director.empty`, `.emptySub`, `.network`, `.reconnect`, `.failedSub` (en + zh-Hans). Test `ClubTopicDirectorLoadStateTests` |

## Pass 23: coordinator sweep 01:20 UTC (build 907570051, `docs/sweeps/latest/mp-club/en-d4-detail.jpg`, `zh-Hans-d4-detail.jpg`)
Merged `origin/ui/combined-r7`.
| MP page | Native view | MP sections | Optimizations / fix |
|---|---|---|---|
| `pages/club/detail` join capsule on 概览 (wxml:1028-1036) | `App/ClubActionPanel.swift` `floatingBar` (mounted by `ClubDetailView.floatingJoin` in the List's `.safeAreaInset(edge: .bottom)`) | Shot: "Apply again" / 重新申请 is a centred capsule floating over the 概览 list and covers the "Club contribution this week" header. MP content unchanged: one 加入 / 申请加入 / 重新申请 action on 概览, greyed 等待主理人审核 when pending, guests sign in first. | **Fixed.** The action is now a bottom bar: full-width `.borderedProminent` capsule (`.large`) on `.bar` material with a top divider, extending under the home indicator; the list scrolls above it so nothing is covered. Status / progress / error lines sit above the button inside the same bar (the separate see-through material card is gone). The bar draws only when it holds something (`floatingHasContent`), so members and the owner get no empty strip. Same ids (`club.action.join/apply/gated/signIn`), apply sheet and confirmation dialog. Re-check on the next sweep |

## Pass 24: brief 01:40 "Next round" item 2 (motion and feedback); no open coordinator finding for mp-club (sweep a32387e9b predates pass 23, so the bottom bar is re-checked on the next sweep)
Merged `origin/ui/combined-r7` (a32387e9b). Every MP club page already has a row above, so this pass starts the 01:40 list.
| MP page | Native view | MP sections | Optimizations / fix |
|---|---|---|---|
| `pages/club/detail` 加入 / 申请加入 / 退出 (js `onJoin` / `onQuit`: success toast, failure toast) | `App/ClubActionPanel.swift` `submit` / `prepare` | MP content unchanged (same actions, same confirmations, same copy). Before: only a successful join / apply played a haptic; a successful leave, a server refusal and a failed prepare were silent. | **Fixed.** Leave acknowledged → `CYHaptics.success`; `.rejected` (join / apply / leave) → `CYHaptics.warning`; prepare failure (资格已变化 / 准备失败) → `CYHaptics.warning`. State changes keep the existing `.animation(reduceMotion ? nil : .default)`. Already present elsewhere: `.selection` on the detail tab bar and the create/edit type pickers, `.impact(.light)` on post likes, `.success` on the reward chip |
| `pages/club/detail` 帖文 + `components/cy/post-compose` (发帖, 评论, 点赞以外的 置顶 / 删除 / 举报: success toast, failure toast) | `App/ClubCommunityViews.swift` `ClubCommunityViewModel.confirm` | MP content unchanged. Before: confirming a post / comment / pin / delete / report in the review sheet was silent. | **Fixed.** The write landing (or queued for moderation) plays `CYHaptics.success`; a refused or unknown write plays `CYHaptics.warning` next to the existing notice. In the model, not the view, because `confirm` returns true for a failure too (the sheet closes and the notice shows) |
| `pages/club/join-requests` 通过 / 拒绝 (js:131-157, failure toast) | `App/ClubManagementView.swift` `confirm` | MP content unchanged. Success already played `CYHaptics.success`; a refused 通过 / 拒绝 (row marked failed) was silent. | **Fixed.** `.rejected` → `CYHaptics.warning` with the failed-row mark |

## Pass 25: Not done row club/event-ops 日期清单 (sweep 02:10 UTC, build 41374363f, `docs/sweeps/latest/mp-club/en-d4-detail.jpg`: pass 23 bottom bar renders full width under the list, nothing covered ✓)
Merged `origin/ui/combined-r7` (41374363f). No new coordinator finding for mp-club.
| MP page | Native view | MP sections | Optimizations / fix |
|---|---|---|---|
| `pages/club/event-ops` 日期清单 card (wxml:117-170) | `App/ClubOpsEventView.swift` `.series` section, new `ClubOpsEventSeriesInlineRows` | MP card: loading skeleton → 系列列表加载失败 + 重试 → 还没有系列场次 → per series 「主题 · 重复方式」 + 候补开启/关闭 with trailing 编辑未来场次 (tap = edit that series) → 日期清单（含已过去与已取消的场次） → 添加日期. Native: one 日期清单 push row; the series only showed after a push. | **Fixed.** The hub now reads the series list with the topics and draws it inline in the 日期清单 section (header 日期清单, footer rule 仅可修改无报名的未来场次): error line + `.bordered` 重试 (`clubOpsEvent.series.retry`), empty 还没有系列场次, else one `NavigationLink` per series (`ClubOpsEventSeriesRowView` + tinted 编辑未来场次, `ViewThatFits` stacks it under the title in long English / large type) opening the series detail where the edit lives (`clubOpsEvent.series.edit.<id>`), then 日期清单（含已过去与已取消的场次） opening the full list with the per-series date browser (same id `clubOpsEvent.open.series`). 添加日期 stays the 重复方式 row below (it opens the create form). The 发布主题 empty rule (`publishEmpty`) is unchanged. New keys `clubOpsEvent.series.allDates`, `.editFuture`, `.loadFailed` (en + zh-Hans). Needs a look on a sweep (no event-ops fixture yet) |

## Pass 26: brief 01:40 "Next round" item 3 (a design fixture per state); no open coordinator finding for mp-club (brief ends at the 02:20 sweep, nothing for mp-club)
Merged `origin/ui/combined-r7` (ad55acd94).
| MP page | Native view | MP sections | Optimizations / fix |
|---|---|---|---|
| `pages/club/event-ops` (日期清单 card, wxml:117-170) | `App/DesignFixtures/D4Fixtures.swift` `D4ClubOpsFixture(.eventOps)`, `DesignFixtureRegistry` | Pass 25 could not be checked on a sweep: no fixture reached `ClubOpsEventView`. | **Added** `--design-fixture d4-event-ops` (owner, one weekly series: 「示例主题 · 每周」 + 候补开启 + 编辑未来场次, then 日期清单（含已过去与已取消的场次）) and `d4-event-ops-empty` (no series: 还没有系列场次). Synthetic `ClubGovernanceFixtureAccess` data; topic name follows the UI language like d4-enroll. Coordinator: please add both to the mp-club sweep row |

## Pass 27: sweep 03:04 UTC (build ad55acd94, `docs/sweeps/latest/mp-club/sheet-en.jpg`, `sheet-zh-Hans.jpg`, `en-d4-channels.jpg`); no new coordinator finding for mp-club
Merged `origin/ui/combined-r7` (already up to date). Not done rows re-checked: 重复方式 inline form, topic-detail per-session rows and the director sheets stay large behaviour moves (the 重复方式 flow is two push levels: `.eventTopics` → `createSeries` form with its own review/return); the 消息 bell stays flagged.
| MP page | Native view | MP sections | Optimizations / fix |
|---|---|---|---|
| club channels list (app-only club workspace; no MP page) | `App/DesignFixtures/D4Fixtures.swift` `D4ChannelsHost` | Shot `en-d4-channels.jpg` / zh: the channel list has no navigation title at all (just 公告 / 社区 sections under an empty bar). Production `ClubChannelMessagingHostView` sets the inline title 「俱乐部名 · 频道」; the fixture mounted the inner view without it. | **Fixed (fixture).** Same inline title as production (`tt(en, zh)`), so d4-channels / d4-channel-chat show what players see |
| club channel conversation, announcement channel (`d4-channel-chat`) | `App/ClubChannelMessagingView.swift` | Shot: a member in the read-only 俱乐部动态 channel is asked twice to accept the channel rules (top 发言前请先阅读频道公约 + 查看公约 row and the bottom 请先在上方阅读并同意…后再发言) although they cannot post there at all. | **Fixed.** New `isReadOnlyForViewer` (announcement channel and no moderate permission): the rules gate row and the locked composer line are skipped there and the composer shows the existing 当前为公告频道，仅主理人与管理员可发布通知 line. Rules stay mandatory before posting in every channel the viewer can post in (`sendOptimisticChannelMessage` guard unchanged). Re-check on the next sweep |

## Pass 28: brief 01:40 "Next round" item 1 (P31 composer); no open coordinator finding for mp-club (sweep 04:00 build 733bfb368 predates pass 27, so the channel title / read-only channel fixes are re-checked on the next sweep)
Merged `origin/ui/combined-r7` (733bfb368). Checked `docs/sweeps/latest/mp-club/sheet-zh-Hans.jpg`, `sheet-en.jpg`: nothing new.
| MP page | Native view | MP sections | Optimizations / fix |
|---|---|---|---|
| club/detail 帖文 composer (`pages/square/components/cy/post-compose`, club mode; `index.js:87-98` `draftIdentity(memberId, clubId)`, `persist` on close, restore on show) | `App/ClubCommunityViews.swift` `ClubCommunityComposer`, new `App/ClubPostDraftStore.swift` | MP field order kept: text → images → 带上一次游玩记录 → 作为公告发布. MP keeps one local draft per member + club and restores it; native lost the words on Cancel / swipe-down. | **P31 applied.** The text field is focused on open (new post); 确认内容 / Review is `.borderedProminent` and stays disabled until there is content; Cancel with content asks 要保存为草稿吗？ → 保存草稿 / 不保存 (destructive) / 继续编辑 (`ClubPostDraftExitDialog`, a `ViewModifier` per the 03:50 compile rule); swipe-down saves like the MP `persist`; the draft (text + uploaded image refs) is keyed by account id + club id (guests keep nothing) and is cleared when the post goes to review. Edit mode (`ClubPostEditExitControl`) unchanged. New keys `club.community.draftTitle/.draftMessage/.draftSave/.draftDelete/.draftKeep` (en + zh-Hans). UI tests unchanged (cancel on an empty composer still closes at once). The new store is listed in `docs/ops-safety/client-data-catalog.json` (`tools/audit_client_ops_surfaces.py --check` PASS) |

## Pass 29: brief 01:40 "Next round" item 2 (motion and feedback) for the owner/admin governance forms; no open coordinator finding for mp-club (latest sweep is still 733bfb368, 03:49Z, before passes 27-28)
Merged `origin/ui/combined-r7` (93bff6dcd). Every MP club page has a row; the remaining Not done rows (重复方式 inline form, topic-detail per-session rows, director sheets) are behaviour moves through `ClubGovernanceCommandForm`'s review/return flow and stay queued. The 消息 bell row was stale and is now marked Already present (see the table).
| MP page | Native view | MP sections | Optimizations / fix |
|---|---|---|---|
| `pages/club/notify`, `roles`, `badges` (grant), `event-ops` (create/edit series, cancel date), `governance` (transfer, ban/unban), `edit` (dissolve), `topic-detail` (结束主题, settings), `group-code`, `customer-detail` (保存): every write goes through `wx.showToast` success / failure in the MP | `App/ClubGovernanceCommandForm.swift` `prepare` / `confirm` (the one review→confirm path all of these use) | MP content unchanged (same fields, review, confirm sheets and copy). Before: a confirmed governance write and a refused one were both silent; only club detail, posts and join requests (pass 24) gave feedback. | **Fixed.** An acknowledged write plays `CYHaptics.success`; a refused confirm, a failed prepare (validation / stale review) and an 结束主题 that left sessions uncancelled (form stays open with 「N 场没能取消」) play `CYHaptics.warning` next to the existing error line. Imperative `.play()` inside the async functions (no new closure on the long body, per the 03:50 compile rule and the 04:20 untyped-haptic gate: still 103 = baseline). State changes keep the existing animations / Reduce Motion fallbacks |

## Pass 30: sweep 04:46 UTC (build 13a6690eb, `docs/sweeps/latest/mp-club/sheet-en.jpg`, `sheet-zh-Hans.jpg`); no open coordinator finding for mp-club
Merged `origin/ui/combined-r7`. Passes 27-29 render as intended (channel titles, read-only announcement footer, composer card, 重新申请 bottom bar). One debug-looking line left on the sheets:
| MP page | Native view | MP sections | Optimizations / fix |
|---|---|---|---|
| `pages/talent/*` badge wall (d4-badges, en: locked badge reads "Synthetic unlock condition") | `App/ProfileFixtureSupport.swift` (fixture data for `ObjectBadgeWallView`) | MP shows the unlock condition under a locked badge; unchanged | **Fixed.** Fixture conditions read like MP copy in both languages: "Check in at 3 spots in one city" / 在同一城市打卡 3 个点位, "Collect every stamp in the city" / 集齐本城全部印章, identity statement "Explorer identity card" / 探索者身份卡. No test pins these strings (badge names stay as `RoamBadgeWallFlowTests` pins them) |

## Pass 31: sweep 05:15 UTC (build a4142df0d, `docs/sweeps/latest/mp-club/en-d4-enroll.jpg`, `en-d4-detail.jpg`, `sheet-zh-Hans.jpg`); coordinator 05:35: nothing new for mp-club
Merged `origin/ui/combined-r7` (7a7d2708a). Not done rows re-checked: 重复方式 inline form, topic-detail per-session rows and the director sheets stay queued (behaviour moves through `ClubGovernanceCommandForm`). Two visible layout items fixed from the sheets:
| MP page | Native view | MP sections | Optimizations / fix |
|---|---|---|---|
| `pages/club/enroll` (wxml:17 `.sub` 「俱乐部名 · N 个团」 under the 报名名册 title) | `App/ClubEnrollmentView.swift` | Order unchanged: sub line → 正在更新报名名册… → stale error → teams. The sub line sat alone in a grey inset card, which read like a disabled text field (both languages) | **Fixed.** Plain secondary page line under the title (clear row background, no separator, card-aligned insets); text, identifier `club.enroll.headerLine` and count unchanged |
| `pages/club/detail` 概览 `ov-facts` (wxml:227-243: 主理人 / 俱乐部类型 / 所在城市) | `App/ClubDetailView.swift` `ClubOverviewFacts` | Same three facts, same order. In English the HStack still fitted by wrapping "Fixture creator" over two lines (`.lineLimit(2)` let `ViewThatFits` shrink the cell) | **Fixed.** Value and label measure on one line at full width (`.lineLimit(1)` + `.fixedSize(horizontal:)`), so long values or large Dynamic Type fall through to the labelled `LabeledContent` rows instead of wrapping inside a third of the width (P12; same fix as the 18:15 Me-card note). zh short values keep the three cells |


## Pass 32: Not done row topic-detail (rules footbar); sweep 05:38 UTC (build 7a7d2708a, `docs/sweeps/latest/mp-club/sheet-en.jpg`, `sheet-zh-Hans.jpg`), no open coordinator finding for mp-club
Merged `origin/ui/combined-r7` (135f87720). Sheets: nothing new (the en d4-detail facts wrap is pass 31, after this build; en d4-enroll tile is the black warm-up frame). Header face pile + Invite on the member view kept: P17 asks for them.
| MP page | Native view | MP sections | Optimizations / fix |
|---|---|---|---|
| `pages/club/topic-detail` ⑦ 固定底部条 (wxml:321-339: ⓘ 退出与暂停规则 › note above the phase primary) + rules half sheet (wxml:676-683 `cy-scene-sheet variant="half"`) | `App/ClubGovernanceViews.swift` `topicPrimaryFooter`, `topicRulesNote`, `topicRulesSheet` | Native put 退出与暂停规则 as a pushed list row at the very end of the page, outside the bottom bar | **Fixed.** The bottom bar (system `.bar` material, `.safeAreaInset`) now holds a `.borderless` footnote note (info.circle · 退出与暂停规则 · chevron, 44 pt, id `club.context.openRules` kept) above the `.borderedProminent` phase primary; it shows even when there is no primary, like the MP. It opens `ClubOperatingRulesView` in a sheet with `.medium`/`.large` detents and a Close button. The end-of-page row is gone; the 更多 › 退出与暂停规则 push row stays (MP wxml:465 keeps it there too). Existing keys only (`context.rules.title`, `action.close`) |
## Pass 33: FUNCTION AUDIT 11-28 rows for mp-club (P1 before design work; `origin/audit/1128-functions:docs/audits/1128-functions.md`)
Merged `origin/ui/combined-r7`. Each loop: UI → service → firewall/grant → `us/r3-functional` route (all `.liveInProduction` in `ChinaReviewedRouteCapability`) → server code read back by the existing result state. No Swift compiler here; unit tests added for each request shape.

| Audit ID | MP source | Native fix (file:line) | Test |
|---|---|---|---|
| **P1-10** 置顶/取消置顶 locks the post | `pages/club/detail/index.js:2085-2110` `onTogglePin` → `POST /api/club/post/pin` `{id, pinned, version, requestId}` | `api/club/post/pin` added to `ReviewedProductionGateLeases.clubCommunityPaths` (`App/ReviewedPlayerWriteLeases.swift:624`), so the reviewed grant sends it and `ClubCommunityService` records the server outcome instead of `.unknownLocked`. Body already matches the MP (`Core/ClubCommunityContracts.swift:204-206`); moderator gate unchanged (`type == 2 && manager`) | `ReviewedChinaLaunchCompositionTests` asserts the grant names the path (the play grant still does not) |
| **P1-11** 移除成员 never sent | `pages/club/detail/index.js:3400-3430` `removeMember` → `POST /api/club/remove-member` `{clubId, memberId}` | Admitted on the club firewall (`MPFirstClubWriteRoute.governancePaths`) with the exact `ReadShape(ids: [clubId, memberId])` (`App/MPFirstClubApprovals.swift`), the body `ClubManagementService.perform(.remove)` sends; the owner-only `allows(.remove)` gate and the 移除 row in `ClubManagementView.swift:225` are unchanged | `MPFirstClubWriteRouteR10Tests.testAdmitsRemoveMemberOnItsExactBody` (exact body passes; missing/zero memberId, money key, reviewReason, string id refused) |
| **P1-12** owner reads refused by the firewall | MP `pages/club/stats`, `settlement`, `customers`, `event-ops`, `notify` | `api/stats/club`, `api/club/settlement/summary`, `api/club/crm/customers/list`, `api/club/event-ops/series/list`, `api/club/event-notification/audience-counts` admitted on their `ClubGovernanceRead.fields` bodies only (new `readShapes` rows). The "settlement" word ban keeps every other settlement path refused (`withdraw`, `mine`, `personal` bodies); only the summary read `{clubId}` passes (`settlementSummaryPath`) | `MPFirstClubWriteRouteR10Tests.testAdmitsOwnerReadsOnTheirExactBody` builds each body from `ClubGovernanceRead.fields` and checks the refusals |
| **P1-13** club posts can't carry images | MP post composer → `api/common/uploadOSS` (`bizType=club_post_image`) | `ReviewedProductionGateLeases.clubPostImageUpload(_:clubID:)` issues `ClubPostImageUploadApproval` (same OSS/CDN origins as the avatar upload, `nativePicker: true`, cached per viewer context + club); installed as `clubPostImageUploadApproval` in `installSocialWriteApprovals`, so `AppSession.selectClubPostImageUploadApproval` returns it, the picker shows, and the composition route at `AppCompositionRoot.swift:3337` admits the upload | `ReviewedChinaLaunchCompositionTests`: approval issued for club 3, picker on, stable, nil for club 0 |
| P2-4 create-club name check / like idempotency / comment receipts | `pages/club/create/index.js:264-290` `/api/club/name-check` | **Not done.** `/api/club/name-check` is absent from `ChinaReviewedRouteCapability` (so `offersFeature` returns `.unchecked` on production) and from the backend route CSV; needs the backend lane to confirm the route before it is listed. Like toggle and `post/operation/comment/*` stay as they are (dormant, no backend mapping) | n/a |

## Pass 34: planning audit `origin/audit/1128-plan` club gaps (no new coordinator finding for mp-club; latest sweep ffeef67c7 covers states/activity only; contract cleanup rows closed in passes 14/20)
Merged `origin/ui/combined-r7`. Club reads that existed as screens but were refused by `MPFirstClubWriteRoute` in Release, plus the merchant-leak gate.
| Plan ID | MP source | Native fix (file) | Test |
|---|---|---|---|
| **C-08** director console hidden (`topic-manage-stats`), 商家 / 报名参与者 sheets (`recruit/overview`, `crm/topic-customers`) | MP topic-detail/index.js:309,980,1048 | Admitted in `governancePaths` with exact `readShapes` (`{clubId, topicId}` + `activityId` id-or-null for stats; `filter` required for topic-customers), the `ClubGovernanceRead.fields` bodies (`App/MPFirstClubApprovals.swift`). `canDirect` / `canManageSessions` / `canViewVerify` now come from the real read | `MPFirstClubWriteRouteR10Tests.testAdmitsTopicDirectorReadsOnTheirExactBody` |
| **C-09** 查看答案 always fails | MP topic-story/index.js:285 | `api/club/topic-node-answer` `{clubId, topicId, nodeId}` admitted (both `ClubGovernanceRead.nodeAnswer` and `ClubNodeAnswerCall` bodies) | same test |
| **C-07a** occurrence browser never loads | MP event-ops | `api/club/event-ops/series/occurrences` `{clubId, seriesId}` admitted (`series/list` was P1-12) | same test |
| **C-19** 报名名册 refused by the "registration" word | MP enroll/index.js:373 | `topicRegistrationsPath` is the one "registration" path this firewall admits, exact `{clubId, topicId}`; every other registration path stays refused (test: `api/registration/info`, `api/club/registration/list`, extra keys) | same test |
| **#30** merchant sections leak into 管理 (C-01b, C-15) | merchant out of the first release | `App/ClubDetailView.swift`: 可对接商家 (`SessionClubMerchantProfileHost`) and 收到的邀约 (`ClubInvitationFeedbackEntry`) render only when `PlayerLaunch.merchantCenterEnabled` (false in Release; DEBUG/TEST unchanged so fixtures and UI tests keep them). `ClubLeadProgressEntry` stays. | n/a (compile-time flag) |
| C-08 owner stage 邀请商家 step, C-18 calendar mount, J-18 lead bar | — | **Closed (pass 86):** C-08/C-15 stage gated by `merchantEnabled` (`Core/ClubOwnerStageCopy.swift:102,156,177`); C-18 kept unmounted = MP parity (no MP page mounts `club-event-calendar.js`); J-18 fixed in pass 37. Was: **Not done.** Stage machine change (`Core/ClubOwnerStageCopy.swift`) needs the MP no-merchant stage decision; C-18 is a mount move (and `api/club/calendar/sessions` is not admitted; the MP mounts no calendar either, so it may be dropped); J-18 overlaps mp-journey (`playCapabilities`). C-07b and J-15: fixed in pass 35 |

## Pass 35: planning audit C-07b and J-15 (no new coordinator finding for mp-club; latest sweep ffeef67c7 covers states/activity only)
Merged `origin/ui/combined-r7` (clean). Level C (club admin) for the event-ops form.
| Plan ID | MP source | Native fix (file) | Test |
|---|---|---|---|
| **C-07b** cancel occurrence confirm was a sheet with two fixed consequence rows | `pages/club/event-ops/index.wxml:278-281` `cy-modal compact` 确认取消本场？ / 会下架本场、处理退款并终止候补。已核销的部分不退。 / 再想想 · 取消本场 (danger), no top bar, mask not dismissible | `App/ClubGovernanceCommandForm.swift`: the `cySheet` (List + toolbar) is now a system `.alert`: title `cancel.confirmTitle`, message `cancel.confirmBody` (the MP content line), `.cancel` 再想想 and `.destructive` 取消本场. The stale-review guard (`pending.id == review?.id`) and the `cancelConfirmReview` trigger are unchanged. Existing keys only; the consequence1/2 keys stay for the popups fixture | `test_club_ops_event.py` pins (trigger + guard) still hold |
| **J-15** director recap export refused | `PlayDirectorRecap` GET `api/game/session/recap/export?activityId` (BE `ApiGameSessionController.java:83`) | `App/ReviewedPlayerWriteLeases.swift`: added to `playRuntimeReadPaths` (GET, no body, play grant), so it also joins `playPaths` | `ReviewedChinaLaunchCompositionTests`: grant names the path, it is a runtime read, `isPlayGrantPath` true |

## Pass 36: planning audit C-13 (no new coordinator finding for mp-club; latest sweep 3348aa51f covers nav/activity only)
Merged `origin/ui/combined-r7` (8952067e9, second-wave fixes).
| Plan ID | MP source | Native fix (file) | Test |
|---|---|---|---|
| **C-13** 查看客户 gear count blank | `pages/club/detail/index.js:3565-3580` POST `/api/club/crm/customers/count` `{clubId}` (owner/admin only, `N 人`; silent on fail) | `App/MPFirstClubApprovals.swift`: `api/club/crm/customers/count` admitted in `governancePaths` with exact `readShapes` `ids: ["clubId"]` (the `ClubGovernanceRead.customerCount` body that `ClubDetailR8Mounts.swift:52` sends; `club.settings.customerCount` shows only when total > 0, as the MP) | `MPFirstClubWriteRouteR10Tests.testAdmitsOwnerReadsOnTheirExactBody`: built body passes; `clubId 0` and extra `filter` refused |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 52/52 new 0, design consistency PASS.

## Pass 37: planning audit J-18 / function audit P2-4 club-lead tools (no new coordinator finding for mp-club; latest sweep 3348aa51f covers nav/activity only)
Merged `origin/ui/combined-r7`. Level A surface (play), no visual change: the existing lead bar and lead section now reach the server.
| Plan ID | MP source | Native fix (file) | Test |
|---|---|---|---|
| **J-18 / P2-4** club-lead bar shows 网络状态暂未刷新 for every lead; start / chapter release / release-station / 改时间 / 全团结算 never sent | `pages/play/index.js:5604` GET `team-progress {activityId}`, `:5741` start, `:5845` release-station, `:5881-5882` unlock-chapter + receipt, `:5935` broadcast, `:5966` settle; `pages/club/topic-detail/index.js:530` edit-ops | `App/ReviewedPlayerWriteLeases.swift`: `team-progress` and `unlock-chapter-receipt` join `playRuntimeReadPaths` (GET, no body); new `clubLeadWritePaths` (start, unlock-chapter, release-station, edit-ops, settle) join `playPaths`; `.leader` joins `playCapabilities`. 全团结算 has its own lease branch: POST with a body, only where `ReviewedAreaSwitch.moneyPayments` opens (it redeems tickets into settlement). The server still admits only the activity's lead; `PlayExperienceCoordinator.performLead` keeps `lead.allows(action)` | `Fix1128bPlayReleaseCompositionTests.testReleaseLeaseAdmitsClubLeadBarAndToolsOnTheirShapes` (Release composition: `.leader` on, endpoints name each path, reads GET-only, writes need a body, settle GET refused); `ReviewedChinaLaunchCompositionTests` pins updated (the old "leader tools are host-only" pin and `release-station` in the closed-money list were the pre-J-18 decision) |
| P2-4 rest | `/api/club/name-check` | Still **Not done** (backend route unconfirmed), as in pass 33 | n/a |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 52/52 new 0, design consistency PASS.

## Pass 38: next page in area — club/detail 管理 `components/cy/timeline` (带队进度) + stale row 61 (no new coordinator finding for mp-club; latest sweep 3348aa51f covers nav/activity only)
Merged `origin/ui/combined-r7`. Row 61 re-checked: `components/cy/fe-reference-range` is **Already present** (`App/ClubFEReferenceSettlementHost.swift`: 开始/结束日期, 清除, 导出 → `/api/fe/reference-settlement/payer/export`, failure line), `club-game-code-sheet` and `club-pinned-notice` already have rows / implementations (pass 8, `ClubCommunityViews.swift:397`). The 10 director sheets stay Not done.
| MP page | Native | MP sections | Fix |
|---|---|---|---|
| `pages/club/detail` wxml:411 `cy-timeline` in 现在要做 + js:1557-1585 `buildLeadTimeline` | `Core/ClubLeadProgress.swift`, `App/ClubLeadProgressView.swift` | ① no timeline while `ownerStage === 'publish'` (第十轮 f3 第 4 项: 一站都没走,不画时间线) ② collapsed head = summary 「带队进度 · 当前站」 ③ every node: title, time (node 1 only), desc 已发布 N 个项目 / 先发布一个俱乐部项目 · 已发出 N 份邀请 / 选择一个项目，开始对接商家 · N 份等待商家回应 / 邀请发出后在这里等回应 · 商家已接受，可进入项目主办视图 | **Fixed.** ① `nodes` empty at `.publish` (only the 现在要做 card stays) ② `DisclosureGroup` label is `club.leadProgress.summary %@` with the current station (falls back to 带队四站 when no cursor) ③ each node shows the MP desc (subheadline, secondary) above the native done/doing/todo state line (footnote); invitation time row unchanged. 8 new keys (en + zh-Hans). Test: `ClubLeadProgressTests` publish case now asserts no nodes + `currentStationKey` station.0, pending case station.2 |

## Pass 39: ADA audit `origin/audit/1128-ada` d4-channel-chat (no new coordinator finding for mp-club; latest sweep 3348aa51f, `docs/sweeps/latest/mp-club/zh-Hans-d4-channel-chat.jpg`)
Merged `origin/ui/combined-r7`. Level B (club posts/channels). App-only club workspace (no MP page), so the content is unchanged; only the chrome and formats.
| Page | Native view | Before (shot) | Fix |
|---|---|---|---|
| club channel conversation (`d4-channel-chat`) | `App/ClubChannelMessagingView.swift` `channelTopBar`, `conversationColumn` | **Double header**: a second bar (list · channel name/「公告 · 只读」 · ···) under the navigation bar | **Fixed.** `channelTopBar` is now `@ToolbarContentBuilder`: list button `.topBarLeading` (compact only, id `club.channel.backToList` kept), channel name + subtitle as the `.principal` title (combined, header trait), ··· menu `.topBarTrailing` (ids kept). The conversation column has no extra bar; the channel list screen keeps the host title 「俱乐部 · 频道」 (OWNER RULE 2) |
| same | `channelTranscriptColumn` | In zh the read-only footer's grey `.bar` was narrower than the screen | **Fixed.** Composer bar `.frame(maxWidth: .infinity, alignment: .leading)` before `.background(.bar)`, so every composer state (rules-locked, read-only, text field) spans the width |
| same | `ChannelBurstGroupCard`, `Core/ChannelDiscordMessaging.swift` `formatDivider` | The divider and the first sender row both show the time; zh date is raw `11-07 09:00` | **Fixed.** The sender row shows its time only when the group has no divider above it (the divider is that message's time). zh dates read `11月7日 09:00` (same MP fields); en unchanged (`Nov 7, 9:00 AM`). `ChannelDiscordMessagingTests` pin updated |
| P2-4 rest | `/api/club/name-check` | — | Still **Not done** (backend route unconfirmed) |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 52/52 new 0 (pin `test_channel_names_not_cut_to_one_line` now expects the centred wrap), design consistency PASS.

## Pass 40: coordinator sweep 13:15 UTC (build 0446d1c4f, `docs/sweeps/latest/mp-club/en-d4-enroll.jpg`, `en-d4-directory.jpg`)
Merged `origin/ui/combined-r7` (xcstrings: both sides' keys kept). Club hero art with baked-in Chinese goes to Cursor K15 (`cursor/1128-l10n-art`), not taken here.
| MP page | Native view | Before (shot) | Fix |
|---|---|---|---|
| `pages/club/enroll` (level C) | `App/ClubEnrollmentView.swift` | MP order unchanged (sub line → refreshing → stale error → teams). A ~70 pt empty band sat above the sub line, and another between it and the first team | **Fixed.** `.listSectionSpacing(.compact)` + `.contentMargins(.top, CYSpacing.sm, for: .scrollContent)`: the sub line starts under the title and the team follows it directly |
| `pages/club/list` 找俱乐部 (level B) | `App/ClubDirectoryView.swift` | Empty band above the first row (the discover section always declared a header, empty when it was the only section); rows: 48 pt thumbnail clipped on its left edge and the wrapped meta line centred/indented ("   3 members · Offline") because a List squeezes a `Label` icon into its fixed icon column | **Fixed.** Discover section has no header when it is the only section (`discoverRows` helper); list `.contentMargins(.top, CYSpacing.sm)`. `ClubDirectoryCard` uses a plain HStack (thumbnail + leading VStack, `.multilineTextAlignment(.leading)`); ids, P25 trailing Join/Apply and the AX stacking unchanged. Same card fixes 我的俱乐部 (`ClubOwnedView`) |
| `pages/club/detail` 成员 (wxml:297-298 `member-name` + `member-meta`; level B) | `App/ClubMembersView.swift` `memberRow` (`en-d4-members.jpg`) | Four stacked lines per member (name / ☆ role / Lv.7 / Joined …) and the role icon pushed into the List's icon column with a wide gap; empty band above the club card | **Fixed (MP shape).** Name with the role tag inline (主理人/管理员 text, secondary), then one meta line `Lv.N · Joined date` (`ViewThatFits` stacks it when it does not fit, e.g. AX sizes). Texts, keys, identifiers `club.member.level/joined.*` and the date formatter unchanged; list `.contentMargins(.top, CYSpacing.sm)` |
| P2-4 rest | `/api/club/name-check` | — | Still **Not done** (backend route unconfirmed) |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 52/52 new 0, design consistency PASS.

## Pass 41: Not done row 61 (director sheets), first sheet: 定向广播 (no new coordinator finding for mp-club; latest sweep is still 0446d1c4f, handled in pass 40)
Merged `origin/ui/combined-r7` (xcstrings: theirs was a superset, all keys kept). All club/talent MP pages now have a row; only the director sheets were left, so they are taken one per pass.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/components/club-director-broadcast-sheet` (topic-detail wxml:403-412, `director.js:190-272, 1226-1367`; level C) | `App/PlayDirectorView.swift` `PlayDirectorCommandEditor` (broadcast branch), new `App/PlayDirectorBroadcastForm.swift` | ① 发给 + count (「N 人 · K 队」, else the scope label; never a made-up 0) ② 范围 chips 全部 / 队伍 / 角色 ③ target rows when scope ≠ 全部: title, 「N 人」, 已选 / 选择 (switching scope selects the first) ④ 内容* textarea, 50 字 + counter, MP placeholder ⑤ one primary 发送给 N 人 / 发送, disabled until recipients > 0 and text | **Fixed.** Before: a generic 指令 form (title + notice, 广播范围 menu picker, 广播内容 field, team/role menu pickers, 确认提交？ pill) under 导演台. Now titled 定向广播 with sections ①-⑤ in MP order: `LabeledContent` 发给, segmented scope `Picker`, plain-button target rows (44 pt, checkmark 已选, `.isSelected` trait), vertical `TextField` capped at 50 with an `n/50` footer, full-width `.borderedProminent` send (`.large`). Counts follow `broadcastRecipientCount` / `roleRecipientCount` (nil when the server did not send every count). The content is trimmed before sending. Kept: the review → confirm modal → `model.submit` path and `PlayDirectorProjection.allows` (same payload keys). Not copied: the per-person avatar strip (`targetType: MEMBERS`, `memberIds`), which `PlayDirectorCommand`'s payload whitelist does not admit, so group mode only (the MP's own fallback when the roster is incomplete). 16 new keys (en + zh-Hans, en plurals). No fixture yet (director pages have none) |
| 9 other director sheets (ready, recap, chapter, team, role, incident, chip-group, row-list, end-confirm) | `PlayDirectorView` | — | end-confirm already matches (pass 22); the rest stay **Not done**, next passes |
| P2-4 rest | `/api/club/name-check` | — | Still **Not done** (backend route unconfirmed) |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 52/52 new 0 (the 16 keys are also in `docs/play-experience-localizations.json` for the director source check), design consistency PASS (`.cyAdaptiveSegmented()` scope picker).

## Pass 42: Not done row 61 (director sheets): 章节控制 / 手动解锁 and 现场事件 (no new coordinator finding for mp-club; latest sweep is still 0446d1c4f, handled in pass 40)
Merged `origin/ui/combined-r7` (xcstrings: both sides' keys kept).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/components/club-director-chapter-sheet` (topic-detail wxml:351-364, `director.js:839-851, 1370-1411`; level C) | `App/PlayDirectorView.swift` `PlayDirectorCommandEditor` (unlock branch), new `App/PlayDirectorChapterForm.swift`; `Core/PlayDirectorRuntime.swift:91` | ① title 放行「章节」 · N 队在等 when one chapter is releasable, else 手动解锁章节 ② chapter rows: title (未命名 fallback) + 「N 队已完成本章，在等放行」 / 「还没有队伍完成本章」 (nothing when the server sent no count) ③ 现场原因（选填） textarea, 200 字, placeholder 写明放行原因 ④ one primary 放行 | **Fixed.** Before: the generic 指令 form (action title + notice, 章节 menu picker, required 原因 field, 确认提交？ pill). Now the sheet is titled from the MP `unlockText`, rows are plain-button list rows (44 pt, checkmark + `.isSelected` on the chosen one, first row preselected as `openManualUnlock` does), the optional reason sits in its own section with the MP irreversibility line (解锁后玩家立即可进入该章节的节点，不可撤回。) as footer and as the confirm-modal message, and the primary is a full-width `.borderedProminent` 放行 (`.large`). Payload follows director.js:1408: `{chapterId}` plus `reason` only when filled; `PlayDirectorCommand` now admits the bare `{chapterId}` (it required a reason, which the MP dropped on 2026-11-02 C-04). Test: `PlayDirectorPrefabTests.testDirectorUnlockChapterReasonIsOptional`. 10 new keys (en + zh-Hans; en plural for the waiting count) |
| `pages/club/components/club-director-incident-sheet` (topic-detail wxml:281-282, 414-422; `director.js:466-552, 667-760`; level C) | new `App/PlayDirectorIncidentForm.swift` (`PlayDirectorIncidentEditor`), entry in `PlayDirectorView.directorActionsSection` | ① 现场事件 entry, only when there are event rows ② event rows in MP order: 商家暂停 (站名 · 原因，预计 … 恢复 / 已绑备用方案 X · 未绑备用方案), 待核验积压 (站名 · N 条待商家核验), 待核验提交 / 任务驳回 (队 N · 站名 …, 驳回原因) ③ 处理方式: only what the row allows (恢复本站 / 暂停本站 / 驳回重交; 任务驳回 has none), preselected when there is one ④ 确认处理 primary ⑤ caption | **Fixed.** Before: three separate generic forms (暂停站点 / 恢复站点 / 驳回提交) with station / submission menu pickers, a free 预计恢复 text field and a fallback-plan picker. Now one 现场事件 sheet (`.half`/`.large`): selectable rows (checkmark + `.isSelected`), a segmented 处理方式 picker, an inline reason field for pause / reject (≥ 2 字, the MP modal's placeholder copy), `.borderedProminent` 确认处理, footer caption (the MP no-plan text for a station without an approved plan; 有多个备用方案，请到后台指定 and disabled when there are several). Payloads follow director.js: resume `{}` + nodeId (no modal, as the MP); pause `{reasonCode: ONSITE, reason, resumeEta: China time +30 min, the one plan}`; reject `{submissionId, reasonCode: ONSITE_REJECT, reason}`; pause / reject confirm in a `CYModal` titled 暂停本站 / 驳回重交 with 确认暂停 / 确认驳回. Every command still passes `PlayDirectorProjection.allows`. Tests: `Tests/AppUnitTests/PlayDirectorIncidentSheetTests.swift` (row order + modes, the three payloads, chapter reason). 29 new keys (en + zh-Hans) |
| 6 other director sheets (ready, recap, team, role, chip-group, row-list) + end-confirm | `PlayDirectorView` | — | end-confirm matches (pass 22); row-list / chip-group are the shared row and chip parts, now native list rows + segmented picker in the broadcast, chapter and incident sheets; ready, recap, team, role stay **Not done**, next passes |
| P2-4 rest | `/api/club/name-check` | — | Still **Not done** (backend route unconfirmed) |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS; `test_play_experience_contracts` + `test_play_director_prefab_contracts` OK (new playx keys also in `docs/play-experience-localizations.json`).

## Pass 43: Not done row 61 (director sheets): 准备总览 (ready), 活动复盘 (recap), 队伍进度 (team) and 角色分配 (role) re-checked against the MP (no new coordinator finding for mp-club; latest sweep is still 0446d1c4f, handled in pass 40)
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/components/club-director-ready` (topic-detail wxml:246-254; level C) | `App/ClubTopicDirectorMount.swift` `ClubTopicDirectorReadySection` | ① 准备总览 ② 节点状态 + 「N/M 站就绪」 + station rows ③ 队伍进度 + session status + team rows ④ no in-card primary (C-09: 开始活动 only in the bottom bar) ⑤ caption = write message or blockers | **Already present (re-checked).** All five in MP order since CLB-G13c; 联系商家 stays merchant-gated (K12) |
| `pages/club/components/club-director-recap` (topic-detail wxml:296-312, `director.js:280-305, 900-905`; level B) | `App/ClubTopicDirectorMount.swift` `recapSections`, new `ClubDirectorRecapTiles` / `ClubDirectorRecapMetric` | ① 活动复盘 + 显示/隐藏榜单 + 复制复盘数据 ② first three metrics as big tiles (value + unit over label) ③ 完成情况 rows (the rest) ④ 榜单 rows, or 暂无榜单记录 ⑤ 节点完成 rows | **Fixed.** Before: the three headline numbers were plain list rows; a metric without a value showed 「—」 (MP drops it; label fell back only to `label`, MP uses label/name/key); the 榜单 section vanished when empty. Now `recapMetrics` follows `recapMetricView` (label → name → key, value as text, dropped when either is missing), the first three render as a tile row (`.numericTitle` semibold monospaced digits, footnote unit/label, `ViewThatFits` stacks them at large Dynamic Type / long English), and 榜单 always shows with the existing `club.director.leaderboardEmpty` line. No new keys. Test: `Tests/AppUnitTests/ClubDirectorRecapMetricTests.swift` |
| `pages/club/components/club-director-team-sheet` (D5, topic-detail wxml:277, 366-370; index.js:939-962 `refreshTeamRows`; director.js:78-114 `teamView`, 162-188 `broadcastView`; level C) | new `App/ClubDirectorTeamSheet.swift`, entry in `ClubTopicDirectorToolsSection` | ① title 队伍进度, close only ② team rows: name (未命名队伍), issue or 「done/total 节点」, status (受阻/暂停/异常 in warning tone) ③ abnormal teams: 卡点节点 / 提示层级 / 最近有效事件 (「动作 · 结果 · 时间」), 待确认 when missing ④ 队伍协作 (only with broadcasts): content (广播内容更新中), target (name or 全部玩家/定向队伍/定向角色/指定玩家), delivery (已确认送达 / 发送未生效 / 发送中 / 已送达 / 部分送达 / 发送状态更新中) | **Fixed.** Before: the 队伍进度 tool pushed the whole generic director page (raw status codes, 「2 / 5」, raw `recentEvent.action`). Now it opens a read-only `.sheet` (`.medium`/`.large`, inline title, 关闭 as cancellation) with `LabeledContent` rows in MP order. MP `PENDING` → 「—」 reads 待确认 here (no bare dash). Row ids follow the MP (teamId, `m<memberId>` for an unteamed payer). 26 new keys (en + zh-Hans). Test: `Tests/AppUnitTests/ClubDirectorTeamSheetTests.swift` |
| `pages/club/components/club-director-role-sheet` (D6, topic-detail wxml:372-401; director.js:121-160 `roleView`/`roleMemberRows`, 317-334 `takeoverPayload`, 1062-1224; index.js:919-933 takeover candidates; level C) | new `App/PlayDirectorRoleForm.swift` (`PlayDirectorRoles`, `PlayDirectorRoleSections`), `roleBody` in `PlayDirectorCommandEditor`, `PlayDirectorView.listsAction` | ① title 角色分配 · 成员名 ② 选择成员 rows (name / 城瘾用户, role or 待分配; same team once one is picked) ③ 分配角色 options (the member's current role preselected, else the first) ④ 角色接管 rows (confirmed roles only) → 接管给 (same-team members without a role, first preselected) + 接管原因 (required, 200 字) + 取消接管 ⑤ one primary 确认分配 / 确认接管 | **Fixed.** Before: two generic forms (分配角色 / 接管角色) with team / member / role menu pickers, raw ids as fallback labels and a 确认提交？ pill. Now one sheet in MP order: selectable list rows (checkmark + `.isSelected`, 44 pt), `cyAdaptiveSegmented` role picker, takeover fields inline under the picked source, full-width `.borderedProminent` primary that stays disabled until the MP payload is valid. Payloads follow director.js: assign `{teamId, assignments:[{memberId, roleCode}]}`, takeover `{teamId, sourceMemberId, targetMemberId, reason}` (trimmed; confirmed source, role-less same-team target). TAKEOVER_ROLE has no separate entry while ASSIGN_ROLES is offered (the MP merges both in D6). 13 new keys (en + zh-Hans, also in `docs/play-experience-localizations.json`). Test: `Tests/AppUnitTests/PlayDirectorRoleSheetTests.swift`. **Row 61 (director sheets) is now done**: broadcast, chapter, incident (passes 41-42), ready, recap, team, role (this pass), end-confirm (pass 22), row-list / chip-group as native rows / segmented pickers |
| P2-4 rest | `/api/club/name-check` | — | Still **Not done** (backend route unconfirmed) |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 45: Not done row topic-detail (per-session rows); no new coordinator finding for mp-club
Merged `origin/ui/combined-r7` (xcstrings: both sides' keys kept; keys changed only on the integration side taken from it).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/topic-detail` ⑥ 接下来 (wxml:133-152) + HO-26 集合时间 (wxml:190-200, `index.js:439-455` `_opsTimeMatch` / `syncOpsTime`; level B) | `App/ClubGovernanceViews.swift` `contentTopicTail`, new `topicOpsTimeRow` | MP: 接下来 rows show only when · who · eta (+ kind); 团码 is the round action (wxml:63-80); 集合时间 is ONE row in the director block for the director's session, hidden when the topic has ended; the shared-run anchor lives in the director's generic ops | **Fixed.** Before: every session row in 接下来 carried three extra rows (发团码, 共享局控制, 修改集合时间), so a topic with 4 sessions drew 16 rows. Now 接下来 rows are when / who / eta + headcount only; one `LabeledContent` row 集合时间 · 「M月d日 HH:mm」 (push to the existing `ClubOpsTimeView`, id `club.context.editOps.<activityId>` kept, hint 修改集合时间) sits right above the embedded director, only for `scope.activityID` with `canDirect`, a parseable start and a topic that has not ended. 团码 stays on the round action; shared-run control stays on the director page (`PlayDirectorView` ROUTE section). New key `club.topic.opsTime` (en + zh-Hans) |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 46: Not done row club/event-ops 重复方式 (first part: topic dropdown + empty state); no new coordinator finding for mp-club (latest sweep c4e43841a covers mp-home / mp-roam)
Merged `origin/ui/combined-r7` (a7c956335; xcstrings: both sides' keys kept, club.* keys from this branch). The K19 lint (unguarded `import QuestifyCore`) caught `App/ClubDirectorTeamSheet.swift` and `App/PlayDirectorRoleForm.swift` from pass 43; both now use `#if canImport(QuestifyCore)`.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/event-ops` 重复方式 card (wxml:178-196, js:62-74 `topicDropdownLabel` CU-C-34) | `App/ClubOpsEventView.swift` `.recurrence` section, `topicLabel`; `Core/ClubOpsEventPresentation.swift` `ClubOpsEventTopicFact` | ① `cy-empty` 暂无可开场的主题 when the topics read answered empty ② 主题 dropdown always shown (not only with 2+ topics), each option 「名称 · 起止日期 · 自有/合作」 (未命名 / 日期未定 fallbacks) so two same-named topics can be told apart | **Fixed.** `ClubOpsEventTopicFact` now carries `startDate` / `endDate` (same parser as the occurrence clock) and `ownClub` (row `clubId` == this club); `rangeText(locale:)` gives 「12月1日–12月7日」 (en: "Dec 1–Dec 7"). The menu `Picker` shows whenever there is a topic; a confirmed empty read replaces the push row with the MP empty line (a failed read keeps the row, as before). 5 new keys `clubOpsEvent.recurrence.noTopic`, `clubOpsEvent.topic.unnamed/.dateUnknown/.own/.partner` (en + zh-Hans). Test: `ClubOpsEventPresentationTests.testTopicFactsCarryDateRangeAndOwnClubLikeMiniDropdownLabel`. The rest of the 重复方式 inline form (recurrence chips, first date, 场次数, 集合时刻, 默认负责人 on the hub instead of in the pushed create form) stays **Not done** |
| P2-4 rest | `/api/club/name-check` | — | Still **Not done** (backend route unconfirmed) |

## Pass 47: Not done row club/event-ops 重复方式 (second part: 添加日期 opens the form for the picked topic); no new coordinator finding for mp-club (latest sweep c4e43841a covers mp-home / mp-roam; no K50 `lane-layout` rows for club yet)
Merged `origin/ui/combined-r7` (543d9033b, clean).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/event-ops` 重复方式 card (wxml:178-238: 主题 dropdown → 重复方式 chips → 首次日期 → 场次数 / 日期清单 → 集合时刻 → 默认负责人, all on the hub; level C) | `App/ClubOpsEventView.swift` `recurrenceAddLink`; `App/ClubGovernanceViews.swift` `opensSeriesCreationOnLoad`, `openSeriesCreationOnLoad` | MP fills the form for the topic picked in the card. Native: after picking 主题 on the hub, 添加日期 pushed the topics list and the player had to find the same topic again and tap 重复方式 on its row (two picks, two levels) | **Fixed (step 2 of 3).** With a topic picked, 添加日期 pushes the topics read with `opensSeriesCreationOnLoad: true`; once the read has loaded and proves the topic (`ClubSeriesCreationReturn.Source.topics`, same checks as a row tap), the 重复方式 form sheet (chips, 首次日期, 场次数 / 日期清单, 集合时刻, 默认负责人, 容量与候补) opens for that topic, once per push (mirrors `opensStoryOnLoad`). Dismissing it leaves the topics list, where every topic keeps its own 重复方式 action; a created series still goes to its detail (`ClubCreatedSeriesDestinationOwner`). Without a topic list the row keeps the plain topics push. Same id `clubOpsEvent.open.eventTopics`, no new keys. Step 3 (the form fields drawn inline in the hub card instead of a sheet) stays **Not done**: it moves `ClubGovernanceCommandForm`'s review/return ownership onto the hub |
| P2-4 rest | `/api/club/name-check` | — | Still **Not done** (backend route unconfirmed) |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 48: next MP gap in area — club/event-ops 主题 facts under the dropdown (no new coordinator finding for mp-club; latest sweep c4e43841a covers mp-home / mp-roam; no K50 `lane-layout` rows for club)
Merged `origin/ui/combined-r7` (2b6ff8700, clean). Every `pages/club/*` and `pages/talent/*` MP page already has a row; the open rows are 重复方式 step 3 and P2-4 name-check.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/event-ops` 重复方式 card (wxml:196-198 `factsText` / `paymentNotice` under the 主题 dropdown; js:396-401 `sessionFactsText` C-17, js:581 C-02; level C) | `App/ClubOpsEventView.swift` `topicFactRows`; `Core/ClubOpsEventPresentation.swift` `ClubOpsEventTopicFact.price` / `.meetingPoint` / `.priceFact`, `ClubOpsEventTopicPrice` | ① 「票价 ¥X」 (或 「免费」 at 0) · 「集合点 …」, read-only, what the player sees at checkout ② the no-online-payment warning for a priced topic | **Fixed.** Before: the hub showed only the 主题 menu; the C-17 facts line existed nowhere in the app and the C-02 warning only inside the series form sheet. Now the picked topic's facts line (subheadline, secondary) and the warning label (`CYColor.warningText`, same key `club.eventOps.paymentNotice`) sit right under the 主题 picker in MP order, and follow the picked topic. Price uses the shared two-decimal `MoneyDisplay`. 3 new keys `clubOpsEvent.topic.price %@`, `.free`, `.meetingPoint %@` (en + zh-Hans). Test: `ClubOpsEventPresentationTests.testTopicFactsCarryPriceAndMeetingPointLikeMiniSessionFactsText` |
| club/event-ops 重复方式 step 3 (form inline on the hub) | — | — | Still **Not done** (moves `ClubGovernanceCommandForm` review/return ownership onto the hub) |
| P2-4 rest | `/api/club/name-check` | — | Still **Not done** (backend route unconfirmed) |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS, en strings: no new club rows.

## Pass 49: sweep 17:10 UTC (build 2fc0feb24, `docs/sweeps/latest/mp-club/sheet-en.jpg`, `sheet-zh-Hans.jpg`); no new coordinator finding for mp-club; no K50 `lane-layout` rows for club
Merged `origin/ui/combined-r7` (45264c9bf). Sheets: zh `d4-detail` renders clean; the en `d4-detail` tile is dimmed with a centred logo, the same launch-screen crossfade the coordinator flagged for mp-roam (15:50) and mp-states (17:30), not a club view (the zh tile of the same fixture is clean).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/talent/list` 俱乐部 tab club rows (`index.js:28` `logoUrl = c.logo ? … : '/images/d_logo.png'`; `components/cy/club-card`; level B) | `App/ClubComponents.swift` `ClubRowThumbnail` (used by `ClubDirectoryView` 查找俱乐部 and `ClubHomeView` rows) | Shot `en-d4-directory` / `zh-Hans-d4-directory`: a club with no cover/logo showed a generic `person.3` glyph on grey, while the same club's detail header shows the MP default logo (`ClubDetailCover … fallback: MPAsset.BrandLogo.dLogo`). | **Fixed.** The thumbnail's base layer is now the MP default club logo `MPAsset.BrandLogo.dLogo` (shown while the image loads, when there is none, or when it fails), so one club reads the same in the directory, club home and detail. Same 48 pt size, radius and order (cover, then logo); no new keys |
| P2-4 rest | `/api/club/name-check` | — | **Done (Cursor K40, `b6c470305`).** Admitted in `ChinaReviewedRouteCapability.swift:543-545` after the backend confirmed `ApiClubController` `POST /name-check`; tests `ClubPlayerFlowTests.testChinaNameCheckIsOfferedAndSendsTheTrimmedName`, `Fix1128bClubReadRouteTests.testReviewedDeploymentSendsCreateNameCheck` (`docs/release/receipts/cursor-k40-club.md`) |
| club/event-ops 重复方式 step 3 (form inline on the hub) | — | — | Still **Not done** (moves `ClubGovernanceCommandForm` review/return ownership onto the hub; step 2 already opens the form for the picked topic in one tap) |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 50: P42 loading skeleton on club reads; no new coordinator finding for mp-club (latest sweep is still 2fc0feb24 / 17:30 notes for mp-states and mp-nav); no K50 `lane-layout` rows for club
Merged `origin/ui/combined-r7`. Every `pages/club/*` / `pages/talent/*` page has a row, so this pass took the newest principle not yet applied in the area (P42, sweep 17:30).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/talent/list` wxml:67 `cy-skeleton type="card" count=3`; `pages/club/detail` wxml:27 `cy-skeleton type="detail" loading-label="正在加载俱乐部详情"`; members `type="list"` (`components/cy/skeleton`; level B) | new `App/ClubReadSkeleton.swift`; `App/ClubReadScreen.swift` first-load branch (club tab, 查找俱乐部, 我的俱乐部, members, club detail) | MP first load draws the page's own skeleton; native showed a centred spinner + 正在加载俱乐部… on every club read | **Fixed (P42).** First load now draws the page shape with `.redacted(reason: .placeholder)`: club lists = 3 inset-grouped rows (48 pt thumbnail fill + name + member line, same geometry as `ClubRowThumbnail` rows); club detail = 160 pt hero + name + meta + three intro lines (MP `detail` skeleton). No shimmer (Reduce Motion safe), no hit testing; VoiceOver reads the MP loading words once (`club.loading` / `club.detail.loading`), and the `<prefix>.loading` identifiers stay, so `AcceptClubDetailFlowTests` / `AcceptClubDirectoryFlowTests` markers keep working. Reload with content keeps the small top progress capsule. No new keys |
| club/event-ops 重复方式 step 3 (form inline on the hub) | — | — | Still **Not done** (moves `ClubGovernanceCommandForm` review/return ownership onto the hub; step 2 already opens the form for the picked topic in one tap) |
| C-08 owner stage 邀请商家 | — | — | Out of scope (merchant) |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS (silent spinner 0).

## Pass 51: coordinator sweep 18:30 UTC (build b954de71c, `docs/sweeps/latest/mp-club/sheet-zh-Hans.jpg`, club home 概览), P38; no K50 `lane-layout` rows for club
Merged `origin/ui/combined-r7` (5375df502).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/detail` 概览 (wxml:219-345) + 活动 `upcomingTopics` (wxml:210, js:369; level B, P38 "what's next") | `App/ClubDetailView.swift` `overviewNextActivity`; new `App/ClubNextActivityCard.swift`; `App/ClubPublicActivityListView.swift` / `SessionClubPublicActivityListView.swift` `nextOnly`; `Core/ClubActivityOverview.swift` `ClubNextActivity.pick` | MP 概览 order unchanged (简介 → 主理人/类型/城市 → 勋章 → 成员 → 贡献榜 → 治理). Sweep: 概览 was description-first with three label pairs and no "what's next" | **Fixed.** 概览 now opens with a 下一场活动 / "Next activity" card: a calendar tile (month in the page tint over the day in `.cyText(.numericTitle)`), the topic name (headline), weekday + time (or 进行中 · date when live) and the meeting point; tap opens the topic exactly like the 活动 tab card (same public-topics reader, same fresh-list check in `select`), and 全部活动 › switches to the 活动 tab. Data is the 活动 tab's own list (earliest non-ended topic; topics without a start come last); while loading, on failure, when unavailable or when empty it draws nothing, so the 活动 tab keeps the MP loading / 活动列表加载失败 / 暂时俱乐部还没有活动 states. AX sizes stack the tile above the text. 2 new keys `club.detail.next.title`, `club.detail.next.all` (en + zh-Hans). Test: `ClubNextActivityTests` (earliest current topic, ended skipped, no-start last, empty → no card) |
| same, face pile beside the member count for an applicant | `ClubDetailHeader.people` | MP `canSeeClubRoster` (js:509-515): owner / member, or a visitor of a **public-join** club (`joinPolicy == 0`). An applicant of a 需审核 club (the swept fixture: 通过审核后可看成员名单) does not see member faces in the MP | **Kept per MP** for 需审核 clubs. For public-join visitors the roster is already reachable (`ClubPublicRosterView`), but the header face pile still reads only the member directory: **Not done** (needs the public-roster avatars in `ClubDetailR8Mounts.loadMemberAvatars`) |
| club/event-ops 重复方式 step 3 (form inline on the hub) | — | — | Still **Not done** (moves `ClubGovernanceCommandForm` review/return ownership onto the hub; step 2 already opens the form for the picked topic in one tap) |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 52: pass-51 Not done row (face pile for public-join visitors); no new coordinator finding for mp-club since 18:30; no K50 `lane-layout` rows for club
Merged `origin/ui/combined-r7`.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/detail` header member count + faces (js:509-515 `canSeeClubRoster`: owner / member, or a visitor of a public-join club; level B, P6/P38) | `App/ClubDetailView.swift` `showsPublicFacePile`, `loadR8Mounts`, `pageHeader`; `App/ClubDetailR8Mounts.swift` `loadPublicMemberAvatars` | Sweep 18:30 (`mp-club/sheet-zh-Hans.jpg`, 概览): the member side had the face pile, a visitor did not | **Fixed.** A signed-in visitor of a 公开加入 club (the same gate as the existing 查看成员 → `ClubPublicRosterView` link: approved public roster for this identity + `ClubPublicRosterEligibility.mayRequest`) now gets the header face pile beside the member count, read from `ClubPublicRosterReader` members mode (first four faces, total = max(club count, roster)). Same key/cancel handling as the member read; a failed read draws nothing. 需审核 clubs stay faceless for applicants, as in the MP. No new keys |
| club/event-ops 重复方式 step 3 (form inline on the hub) | — | — | Still **Not done** (moves `ClubGovernanceCommandForm` review/return ownership onto the hub; step 2 already opens the form for the picked topic in one tap) |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 53: next P34/P38 gap in area — club header people line (no new coordinator finding for mp-club since 18:30; no K50 `lane-layout` rows for club)
Merged `origin/ui/combined-r7` (021045941). Not done rows re-checked: 重复方式 step 3 and P2-4 name-check unchanged (below).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/detail` header member strip (wxml:219-260 头像 + 成员数; js:509-515 `canSeeClubRoster`; level B, P34 (2) "people visible: face pile + social sentence", P38 face pile beside the count) | `App/ClubDetailView.swift` `ClubDetailHeader.peopleRow` / `peopleSentence` | Sweep 18:30 (`mp-club/sheet-en.jpg`, member-side d4-tab-posts): three small faces alone on a line under the meta line, no sentence, so the pile read as decoration | **Fixed.** The face pile now sits with a footnote social sentence in one row: 「示例主理人 和其他 2 人」 / "Fixture creator and 2 others" (first visible member + total − 1, total = max(club count, roster)); one member reads just the name. The sentence carries the total, so the pile drops its "+N" capsule when the sentence shows (kept when no name is known). Count changes roll with `.contentTransition(.numericText)`; VoiceOver reads faces + sentence as one element (same id `club.detail.header.people`). Same gate as before (members, owner, public-join visitors; 需审核 applicants see no faces, as in the MP). 1 new key `club.detail.people.withOthers %@ %lld` (en plural via substitution, zh-Hans) |
| club/event-ops 重复方式 step 3 (form inline on the hub) | — | — | Still **Not done** (moves `ClubGovernanceCommandForm` review/return ownership onto the hub; step 2 already opens the form for the picked topic in one tap) |
| P2-4 rest | `/api/club/name-check` | — | Still **Not done** (backend route unconfirmed) |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS, missing keys 0 (en-strings blocking 1 is pre-existing `BundleCommerce` retry, not club).

## Pass 54: sweep 19:44 UTC (build 5b16a41b8, `docs/sweeps/latest/mp-club/sheet-en.jpg`, `en-d4-directory.jpg`); no new coordinator finding for mp-club since 18:30; no K50 `lane-layout` rows for club
Rebased onto `origin/mp/r3-club` (pass 53). The 19:44 build has pass 52 (public face pile) but not pass 53 (people sentence); the sheet otherwise reads as before in both languages.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `components/cy/club-card` (used by `pages/talent/list` wxml:80-85; 查找俱乐部 has no page of its own; level B, P25, OWNER RULE 2 one list pattern) | `App/ClubDirectoryView.swift` `ClubDirectoryCard` (`.discover`) | MP card body: name → `_data` (N 位成员 · N 个近期团) → tags (clubType + keywords + tags, 免费加入 when not joined/owner, 成员优先报名); **no description**. Native directory rows showed 「3 名成员 · 离线示例俱乐部简介。」, cut off in en ("Offline sample club descri…", `en-d4-directory.jpg`), and no tags, unlike the 俱乐部 tab rows | **Fixed.** Secondary line = member count · type · city (no description); then the shared `ClubTabTagLine` (section `.nearby`: type/keyword tags + 免费加入), the same line the tab rows use, so both club lists read alike. Join / Apply trailing button unchanged |
| club/event-ops 重复方式 step 3 (form inline on the hub) | — | — | Still **Not done** (moves `ClubGovernanceCommandForm` review/return ownership onto the hub) |
| P2-4 rest | `/api/club/name-check` | — | Still **Not done** (backend route unconfirmed) |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 55: sweep 20:16 UTC (build 620ee83b0, `docs/sweeps/latest/mp-club/en-d4-detail.jpg`, `sheet-en.jpg`, `sheet-zh-Hans.jpg`); no new coordinator finding for mp-club; no K60 `lane-layout` rows for club yet
Merged `origin/ui/combined-r7` (b7285f659, fast-forward). The 20:16 build has pass 53 but not pass 54 (directory rows still show the description; re-check on the next sweep). Rest of the sheet reads as before in both languages.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/detail` header `profile-meta` (wxml:68-82, owner 10-28: two fixed lines, 「类型 · N 名成员」 then 入会方式 with the lock / check icon; js:491 `metaLine`; level B, P38 meta line) | `App/ClubDetailView.swift` `ClubDetailHeader.metaLine`, `joinPolicyKey` | Shot `en-d4-detail.jpg`: native joined all three into one line, which wrapped mid-phrase in English ("Fixture type · 3 members · / Approval required") | **Fixed.** Line 1 = type · member count (same id `club.detail.fact.memberCount`); line 2 = `Label` 需审核加入 / 公开加入 with `lock` / `checkmark.circle` (new id `club.detail.fact.joinPolicy`), subheadline secondary, as the MP's two chips. Existing keys, no new strings |
| club/event-ops 重复方式 step 3 (form drawn inline on the hub instead of a sheet) | `App/ClubOpsEventView.swift` → `ClubGovernanceCommandForm` sheet | Every MP field (主题 → 重复方式 → 首次日期 → 场次数 / 日期清单 → 集合时刻 → 默认负责人) is present in MP order, opened in one tap for the picked topic (pass 47), with the topic facts and payment notice on the hub (pass 48) | **Closed, kept as a sheet.** OWNER RULE 2: MP in-page form panels become native sheets; content, order and destinations already match. Moving the review/return ownership onto the hub adds risk with no visible MP difference |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 56: next MP gap in area — club activity calendar refresh row; no new coordinator finding for mp-club (latest sweep still 620ee83b0); no K50/K60 `lane-layout` rows for club
Merged `origin/ui/combined-r7` (8dccab524). Not done rows: only P2-4 name-check (backend route unconfirmed, unchanged). `club/badges` re-checked line by line against wxml (title + club-name subtitle, 创建勋章 owner-only, 全部勋章 · N 枚, row icon / name / desc / 颁发, 颁给谁？ picker with 勋章：X caption, 主理人 mark, empty / error / refresh-error states): matches.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/detail` 活动 tab (wxml:163-222; json `enablePullDownRefresh: true`, no refresh button) | `App/ClubEventCalendarView.swift` | List / 月历 switch, loading, error + 重试, activity rows / month grid, sessions link: all present in MP order | **Fixed.** Removed the extra in-list 刷新 row (`club.calendar.refresh`, unreferenced): the pushed `List` already has `.refreshable` and the error state keeps its 重试 (OWNER RULE 2, one refresh pattern; same as CLB-badges-06). No string changes |
| P2-4 rest | `/api/club/name-check` | — | Still **Not done** (backend route unconfirmed) |

Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 57: sweep 21:09 UTC (build 8dccab524, `docs/sweeps/latest/mp-club/sheet-en.jpg`, `sheet-zh-Hans.jpg`, tile `d4-directory`); no new coordinator finding for mp-club; no K50/K60 `lane-layout` rows for club
Merged `origin/ui/combined-r7` (8dccab524, clean). Not done rows: none left. The P2-4 name-check row that passes 50-56 still carried as Not done was closed in pass 49 (Cursor K40, `b6c470305`); dropped from the open list.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `components/cy/club-card` tag line (used by `pages/talent/list` wxml:80-85 and 查找俱乐部; tags wrap as whole tags; level B, P25) | `App/ClubTabParityViews.swift` `ClubTabTagLine.chipLayout` (shared by `ClubDirectoryCard` `.discover` and the 俱乐部 tab rows in `ClubHomeView`) | Shot `d4-directory` (en + zh-Hans): after pass 54 added the MP tag line to 查找俱乐部, the tags (level ☆, type, 示例 / 稳定 keywords, 免费加入) rendered as five narrow columns, one character per line ("Fix- / ture / type", 「免 / 费 / 加 / 入」), because the non-AX branch was a plain `HStack` squeezed beside the thumbnail and the Apply button | **Fixed.** The non-AX branch is now the club kit's flow layout `ClubR1WrapLayout(spacing: 6)`: each tag keeps its natural width and the next tag moves to a new line when the row is full (AX sizes keep the vertical stack). Same content, order and accessibility (`clubTab.tags.<id>`, combined). The shared layout itself is unchanged (mp-roam uses it too). Re-check `d4-directory` on the next sweep |

Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 58: sweep 21:09 UTC (build 8dccab524, `docs/sweeps/latest/mp-club/sheet-zh-Hans.jpg`, `sheet-en.jpg`, tile `d4-tab-posts`); no new coordinator finding for mp-club; contract cleanup rows (`/api/club/update`, `/api/im/poll/create-receipt`) already closed (passes 14/20)
Not done rows: none left.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/detail` header (wxml:68-82 `profile-meta`: 类型 · N 名成员 → 入会方式, then `join-review-reason`; level B) | `App/ClubDetailView.swift` `ClubDetailHeader` | Shot `d4-tab-posts` (owner view): the role line 创建者 / "Creator" sat flush left under the logo, outside the name / meta text column, so it read as a stray row between the face pile and 邀请朋友加入 | **Fixed.** `statusTags` (role / 已加入 / 审核中 / 管理员, and 申请未通过：reason) moved into the text column right after the join-policy line, before the face pile, matching the MP order (meta → join policy → review reason). Same keys, ids and AX stacking; the header invite button is unchanged. Re-check `d4-tab-posts` and `d4-detail` on the next sweep |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 59: sweep 22:30 UTC (build f2154c521, `docs/sweeps/latest/mp-club/en-d4-directory.jpg`); coordinator P1 "Find clubs layout regression" fixed first
Merged `origin/ui/combined-r7` (73d203359). Not done rows: none left.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/talent/list` `cy-club-card` (wxml:85: logo · name · member data · type/keyword tags · 免费加入, trailing 申请加入; level B) | `App/ClubDirectoryView.swift` `ClubDirectoryCard`, `App/ClubTabParityViews.swift` `ClubTabTagLine` | Shot `en-d4-directory`: each row came apart. The logo sat alone mid-row, ☆ and the person-plus icon sat on their own lines, Apply to join floated on another line, and the search field covered the next logo. Cause: pass 57 put the tags in `ClubR1WrapLayout`, which answers a nil/∞ width probe with an infinite width and the minimum probe with a zero width, so the row `HStack` squeezed the text column and stretched the row | **Fixed.** New `ClubTabTagFlowLayout` (club-only; the shared `ClubR1WrapLayout` is unchanged because Roam uses it) reports only the width it uses, treats a nil/∞ proposal as one line, centres each line and caps a tag wider than the row at the row width. The directory tag line is `.fixedSize(horizontal: false, vertical: true)`. Expected result: one row per club (logo, name, meta, tags wrapping whole, Apply pill on the same row). Re-check `d4-directory` in en and zh-Hans on the next sweep. |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 60: no new coordinator finding for mp-club (sweep c6cb00e69 predates passes 58/59; the 22:30 Find clubs P1 was fixed in pass 59); contract cleanup rows still closed; one-refresh-pattern re-scan of the club area
Merged `origin/ui/combined-r7` (c0c30b746). Not done rows: none left. Pass 59 `ClubTabTagFlowLayout` re-read for compile/logic (Void cache, nil/∞ proposal, row cap): OK.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/detail` 概览 成员 / 本团贡献榜 · 本周 expanded for public-join visitors (wxml:253-345; json `enablePullDownRefresh`; wxml:342 「每周一重置」小字已撤, rule 3) | `App/ClubPublicRosterView.swift` | Sort picker (综合 / 里程 / 配速 / 用时), loading, error + 重试, rows: all present | **Fixed.** Removed the toolbar ↻ 刷新 (pull-to-refresh and the error 重试 stay; OWNER RULE 2 one refresh pattern, as passes 56 / CLB-badges-06) and the 榜单每周一 0 点重置 footer the MP removed (the section title 本周 already says the period). No string changes |
| `pages/club/detail` 活动 tab → public topics page | `App/ClubPublicActivityListView.swift` `pageBody` | List, empty, issue + 重新加载, guest handoff: unchanged | **Fixed.** Removed the toolbar ↻ 刷新 (`club.publicTopics.refresh`, unreferenced by tests); `.refreshable` and the issue state's 重新加载 remain |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet new 0, design consistency PASS.

## Pass 61: sweep 23:19 UTC (build 6778563ac, `docs/sweeps/latest/mp-club/en-d4-directory.jpg`): Find clubs P1 still open after pass 59
The 6778563ac build contains pass 59 (`ac2c8d423`), and the en Find clubs rows are still split (logo, ☆ Fixture type, person icon and Apply to join each on their own line, the rows ~440 pt tall). So the custom flow `Layout` of `Label`s was the problem in the List row, not just how it reported its width.

| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/talent/list` `cy-club-card` tag line (wxml:85: 等级 · 类型/关键词 · 免费加入) on 查找俱乐部 and the 俱乐部 tab rows | `App/ClubTabParityViews.swift` `ClubTabTagLine` (used by `ClubDirectoryView.swift:170`, `ClubHomeView.swift:313`) | level ☆, up to 3 type/keyword tags, 免费加入, topic count: all present, MP order | **Fixed (level B).** The tag line is now ONE `Text` with inline SF Symbols (☆ / person.badge.plus / text.bubble) and " · " separators; it wraps whole words like the MP tag line and cannot split the row's `HStack`. Removed `ClubTabTagFlowLayout` and the AX `VStackLayout` branch (a single Text wraps at every size). Check on the next sweep: `d4-directory` en + zh-Hans, one row per club with Apply on the same line. |

| `pages/talent/list` card meta (人数 · 风格 · 城市) | `App/ClubFixtureSupport.swift:258` (d4-* fixtures) | meta line present | **Fixed (fixture copy).** The fixture club `style` read "An in-memory read-only example" / 本地只读示例, so Find clubs showed a sentence as the club style. Now "City walks" / 城市漫步, a real MP-style tag; no test pins the old text. |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet new 0 (46/46), design consistency PASS.

## Pass 62: no new sweep since 6778563ac (pass 61 handled `en-d4-directory`; re-check Find clubs on the next sweep); no Not done rows; every MP club page has a row; brief "Next round" item 2 + OWNER RULE 3 celebration "club joined" (mp-club owns it)
Merged `origin/ui/combined-r7`. No K50/K60 `lane-layout` rows for club.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/detail` 欢迎加入 sheet (wxml:1044-1062 `cy-sheet`; js:2597-2620 `buildWelcomeItems`: 主理人说 note → posts → events with sub-line 成员优先报名、成员价 (none for a merchant viewer) → overview; 知道了 / 去看活动; level A celebration per OWNER RULE 3) | `App/ClubMemberWelcomeSheet.swift`; new `App/ClubJoinCelebration.swift` `ClubJoinCelebrationMark` | All MP parts present in MP order. Bug: the member-price perk drew twice, once as its own Section from Core's `memberPricePerk` printed verbatim (「成员价 ¥…」 in **English** too) and once as a 4th step row; MP has it only as the events item's sub-line | **Fixed.** (1) Member price is now the events step's secondary sub-line via the localized `club.welcome.memberPrice %@` (Member price ¥12.50 / 成员价 ¥12.50), hidden for a merchant viewer as in the MP; the verbatim Section and the extra step are gone (same id `club.welcome.memberPrice`). (2) Celebration "club joined": the symbol's spring + bounce moved into `ClubJoinCelebrationMark`, which adds one short lantern `CYBurst` (32 particles, 1.15 s) behind it and the single `.success` haptic; Reduce Motion shows the symbol in place with no particles, Low Power / thermal draw nothing (`CYLightBudget` in `CYBurst`). The file name is a celebration surface for the `effect on clean page` gate; the welcome sheet itself stays clean. No new keys |

Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS (effect on clean page 0).
## Pass 63: no new coordinator finding for mp-club (latest sweep 6778563ac predates pass 61; Find clubs re-check waits for the next sweep); next page in area: owner 成员与活动概况
Rebased onto `origin/mp/r3-club` (twin pass 62). Not done rows: none left. Pass 61 `ClubTabTagLine` re-read (one `Text` built with `+`, inline `Image` symbols, no custom Layout): OK.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/detail` owner 成员与活动概况 (wxml:428-450: skeleton / cy-error 数据看板加载失败 + 重新加载 / 4 stats 项目 · 游玩人次 · 完成人次 · 完成率 / per-project rows / cy-empty 还没有可统计的项目数据; wxml:437-439 the scope small print was removed, owner rule 3; level C) | `App/ClubStatsOverviewView.swift` | Loading, 4 stats, project rows, empty: present | **Fixed.** ① The error state now reads 数据看板加载失败 / "Couldn't load the dashboard" with the reason as its description and 重新加载 as its one action (before: reason only, retry was a separate row) ② removed the always-on 刷新 row under the content (OWNER RULE 2, one refresh pattern: pull-to-refresh stays) ③ removed the 仅统计本俱乐部自办项目… / 完成率 = … footers the MP took out. Same ids (`club.statsOverview.error`, `.reload`). 1 new key `club.statsOverview.loadFailed` (en + zh-Hans) |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet new 0, design consistency PASS.

## Pass 64: coordinator sweep 11-29 00:30 UTC (build beb1e5567, `docs/sweeps/latest/mp-club/en-d4-directory.jpg`): mp-club P1 Find clubs rows
Merged `origin/ui/combined-r7`. The sweep shows pass 61 holding (one row per club, Apply on the club's own row) but the text column squeezed by the trailing pill: "3 members · City / walks · Fixture city", "Fixture type · Free / to join".
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/talent/list` `cy-club-card` (logo, name, 人数 · 风格 · 城市, tag line wxml:85, 申请加入 / 加入) on 查找俱乐部 (level B) | `App/ClubDirectoryView.swift` `ClubDirectoryCard` (`.discover`) | All present, MP order | **Fixed (P1).** Discover rows are now logo + full-width text column (name, meta, tag line), with the Join / Apply / pending action on its own line under the text, aligned with the club name (inset 48 pt thumbnail + `CYSpacing.md`; flush leading at AX sizes). The trailing fixed-width pill and its `Spacer` are gone, so the meta and tags wrap only at the row edge. "Yours" rows keep the trailing chevron. Same ids (`<row>.join`), no new keys. Check on the next sweep: `d4-directory` en + zh-Hans |
| `pages/talent/list` club cards on the 俱乐部 tab (附近俱乐部 with 加入 / 申请加入, 我的俱乐部 with 已加入 / 待审核; level B) | `App/ClubHomeView.swift` `clubRows` / `clubRowLabel` | All present, MP order | **Fixed (same pattern).** The tab rows had the same trailing pill beside a `Label` (place, member count and tag line squeezed, Label icon column). Now one row pattern with Find clubs: plain `HStack` thumbnail + full-width text column, the action (Join / Apply / spinner / Pending / Joined) on its own line under the text at the name's inset (flush at AX sizes). Same ids, no new keys. No sweep fixture covers the tab rows yet |


## Pass 65: no new coordinator finding for mp-club (latest sweep 7261f0bc4 predates pass 64; Find clubs re-check waits for the next sweep); no Not done rows; K50 page parity (re-plan 00:40) against `docs/mp-pages/pages/club/*` + `talent/list`
Merged `origin/ui/combined-r7`. Method: every "Visible copy" line of the 21 club/talent specs grepped against App/Core Swift + xcstrings; each miss checked in the MP wxml.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| K50 `pages/club/join-requests` | `App/ClubManagementView.swift` | Title, intro, loading, missing-param, business / network error, refresh, stale inline error, empty, request cards with 通过 / 拒绝, action error: present | **done.** The only spec line not in native copy is the refresh float 正在更新入会申请… (wxml:16); native uses the system pull-to-refresh spinner (OWNER RULE 2, one refresh pattern) |
| K50 `pages/club/badges` | `App/ClubBadgeManagementView.swift` | All sections present (pass 56) | **gap → fixed.** An unconfirmed create (MP wxml:54 cy-inline-error 创建结果未确认 · 我已确认) showed only the generic "original result unconfirmed" line; it now leads with the headline 创建结果未确认 / "Creation result not confirmed" when the unknown result follows a create (grants keep the plain line), combined for VoiceOver. 1 new key `clubR8b.badges.createUnknownTitle`. 正在确认勋章列表… refresh float: pull-to-refresh as above |
| K50 `pages/club/notify` | `App/ClubOpsJoinNotifyViews.swift`, `App/ClubOpsNotifySections.swift` | Loading, no-permission, network / error, audience, preview (loading / error / empty / ready), content, send status: present | **gap → fixed (MP copy).** No-permission title was 你没有发通知的权限; MP wxml:15 says 当前身份不能发通知 (en "Your role can’t send notices"; the delegate-permission explanation under it stays). Empty preview was a long sentence; MP wxml:65 says 0 人 · 该分群暂无成员 (en "No members in this group"). Same keys; the two contract tests that pin the zh values updated |
| K50 `pages/club/enroll` | `App/ClubEnrollmentView.swift` | Loading, denied, load failure, stale, teams, registrants, money: present | **done (merged state).** MP runs a separate permission read first (wxml:10-12, 暂时无法确认查看权限 · 重新检查); native has one read whose 403 shows the denied state and whose other failures show 报名名册加载失败 · 重新加载, so the player still gets one titled state with one retry |
| K50 `pages/club/event-ops` 本场管理 | `App/ClubOpsEventView.swift` | 本场已取消 + 原因, 取消本场, cancel incomplete: present | **done.** MP 重试取消本场 (wxml:67) belongs to the in-page cancel error; native submits the cancel in the pushed 取消本场 form, which keeps its own retry and readback (`ClubOpsEventCancellationReceipt` 重新读取) |
| K50 `pages/club/checkin-detail` 清退退款 | `App/ClubOwnerRefundPanel.swift` | Refund foot (canRefund only), unknown-result inline error with 重新查询, failed inline error with 重试, 清退并退款 action: present | **gap → fixed.** The two inline errors had no MP title: an unconfirmed refund now leads with 退款结果待确认 / "Refund result pending" (wxml:80) above the existing 不要重复提交 sentence and 重新查询; a refund that was not sent with a failure leads with 退款没有完成 / "Refund not completed" (wxml:82). 2 new keys `club.refund.unknownTitle`, `club.refund.failedTitle` |
| K50 `pages/club/apply` done state | `ClubGovernanceReadView(.hostStatus)` | Bootstrap error, form steps, done card (状态 / 主理人 / 可建俱乐部 / 创建我的俱乐部): present | **done (merged state).** MP reads the leader status twice (bootstrap, then done: wxml:171 主理人状态未确认 · 重新确认); native has one `.hostStatus` read, whose failure shows 主理人资格未确认 · 重新检查 |

Remaining K50 copy misses for the next run: `club/topic-detail` (主题设置获取失败, 暂时不能查看主题设置, 报名名单获取失败, 报名趋势获取失败, 这一档还没有人), `talent/list` feed states. `club/detail` 商家 / 合作邀约 / AI 策划 lines are **deferred-merchant**.

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 65b: K50 `pages/club/apply` post-submit done card (twin of pass 65; same hour)
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| K50 `pages/club/apply` done right after submit (js:407-411 `mode: 'done', doneState: 'ready'`, wxml:173-185: 已生效 → 主理人 → 可建俱乐部 · 最多 2 个 → 创建我的俱乐部) | `App/ClubGovernanceCommandForm.swift` `commandReceiptBlock` (hostApply) | The receipt after a successful 成为俱乐部主理人 showed 主理人 and 创建我的俱乐部 only | **gap → fixed.** Added 状态 · 已生效 (same `Label` as the status-read done card) above 主理人 and 可建俱乐部 below it (server `allowance` integer when the receipt carries one, else the MP copy 最多 2 个 / "Up to 2", existing key `club.host.done.limitValue`). Ids `club.host.receipt.status`, `club.host.receipt.allowance`; existing keys only |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 66: sweep 11-29 01:17 UTC (build b787844f1, `docs/sweeps/latest/mp-club/en-d4-directory.jpg`, `zh-Hans-d4-directory.jpg`): Find clubs P1 confirmed fixed; K50 topic-detail copy
Merged `origin/ui/combined-r7`. Not done rows: none new. The b787844f1 build contains pass 64: Find clubs now reads one row per club in both languages (logo, name, 3 members · City walks · Fixture city, tag line, Apply to join under the text, search field in its own inset). Only nit left: en "Free / to join" broke inside one tag.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/talent/list` `cy-club-card` tag line (wxml:85) on 查找俱乐部 / 俱乐部 tab | `App/ClubTabParityViews.swift` `ClubTabTagLine` | level, tags, 免费加入, topic count: present | **Fixed (en wrap).** Each tag keeps its words together (no-break spaces inside a tag), so the line wraps only at the " · " separators; level and 免费加入 resolve through `LocalizedStringResource` with the view locale. Re-check `en-d4-directory` on the next sweep |
| K50 `pages/club/topic-detail` 更多 · 主题设置 (wxml:476 cy-error 主题设置获取失败 + 重试) and 报名参与者 (wxml:582 cy-error 报名名单获取失败 + 重试) | `ClubGovernanceReadView(.topicSettings / .topicCustomers)` via `Core/ClubOpsJoinNotifyPresentation.swift` `ClubOpsPageFailureCopy` | Loading, denied note, list/form: present; the failure block was the generic 治理 headline | **gap → fixed.** Both reads now show the MP title ("Couldn’t load the topic settings" / "Couldn’t load the participant list") with the reason as the description and 重试 as the one action (`ClubOpsPageFailureSection`); denial and signed-out keep their own notes. 2 new keys in `ClubOpsGovernance` (en + zh-Hans); Core test pins them |

| K50 `pages/club/topic-detail` 主题设置 denied (wxml:475 cy-empty 暂时不能查看主题设置 + reason) | `App/ClubOpsGovernanceSections.swift` `ClubOpsGovernanceDeniedNote` | Denial showed the generic 当前权限不允许访问此内容 headline | **gap → fixed (pass 66b).** `.topicSettings` is now a covered denial: lock note titled 暂时不能查看主题设置 / "Topic settings aren’t available to you", the permission sentence under it, 返回. 1 new key in `ClubOpsGovernance` |

| K50 `pages/club/topic-detail` 报名参与者 sheet (wxml:579-641: stats → filter chips → cy-empty 还没有人报名 / 这一档还没有人 · 换个筛选试试 → rows → 定向广播 → 按参与日期 · 报名人数 trend with 报名趋势获取失败 + 重试 / 还没有带参与日期的报名) | `ClubGovernanceReadView(.topicCustomers)` (`App/ClubGovernanceViews.swift`), `App/ClubTopicDetailRows.swift` `ClubTopicCustomersEmpty`, `App/ClubParticipationTrendSection.swift` | All parts present, but the trend sat **above** the rows (out of MP order); every empty session showed a generic 暂无数据 tray; trend error read 参与人数读取失败。 | **gap → fixed (pass 66c).** ① Trend moved after the rows and 定向广播 (MP order). ② One empty state for the whole list: 还没有人报名 / "No one has registered yet", or with a filter on 这一档还没有人 · 换个筛选试试 / "No one in this group yet · Try another filter"; sessions without rows are no longer listed as bare headers (MP flattens rows). ③ Trend error 报名趋势获取失败 / "Couldn’t load the registration trend", empty without the trailing 。; the 按参与日期统计… footer the MP does not have is removed (the header already says 按参与日期). 3 new keys (Localizable, en + zh-Hans) |

| K50 `pages/talent/list` (spec visible copy: 登录后查看帖文 / 动态加载失败, 正在更新帖文, 还没有帖文, 正在更新俱乐部, 正在确认同城范围, 同城范围暂未确认, 还没有俱乐部, 本城还没有俱乐部, 发现, 获取通票, 创建你自己的俱乐部, 创建俱乐部) | `App/ClubHomeView.swift`, `App/ClubCommunityViews.swift`, `App/ClubReadScreen.swift`, `App/MPPassEntries.swift` | Every line has a key in use (`club.community.signInToView` / `.feedFailed` / `.updating`, `club.tab.updating`, `club.locality.loading` / `.unavailable`, `club.tab.empty` / `.empty.merchant`, `mp.pass.store.go`, `club.tab.createPrompt`, `club.ops.create`) | **done** |

K50: every `docs/mp-pages/pages/club/*` and `talent/list` spec is now checked (passes 65-66c); merchant-only lines in `club/detail` (商家 / 合作邀约 / AI 策划) stay **deferred-merchant**. Sweep b787844f1 sheets (`mp-club/sheet-en.jpg`, `sheet-zh-Hans.jpg`): badges, channel chat, channels, declined detail with the Apply again bar, Find clubs, enrollment roster, members, stamp album, member-side posts: no new visible issue.

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 67: no new sweep (latest still b787844f1, handled in pass 66); no Not done rows; K50 re-check of club pages with only an early row
Merged `origin/ui/combined-r7` (d70797fe2, clean). Not done rows: none. Every `docs/mp-pages/pages/club/*` page and `talent/list` now has a row; `pages/team/*` and `subpackageRoam/my-teams` belong to other lanes.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| K50 `pages/club/payout-receiver` (loading, 个人收款加载失败, 没有找到这个俱乐部 → back, 还没有自己的俱乐部 → create, 状态 / 原因 / 收款 rows, 同意并绑定 / 重新绑定, 解除绑定 when bound and canUnbind) | `App/ClubPayoutReceiverView.swift` | All present in MP order (bind needs the MP wx.login code: points to the MP, row 81) | **done** |
| K50 `pages/club/customers` (客户 count line, filters, 当前身份不能查看客户, 客户名单加载失败, 没有符合条件的客户 vs 还没有客户, 备注 mark, row → customer-detail) | `App/ClubOpsCustomerViews.swift` | All present (`Resources/ClubOpsCustomer.xcstrings`, `row.hasRemark`) | **done** (row 79 kept item unchanged) |
| K50 `pages/club/workbench` (loading, 没能进入俱乐部管理, 返回俱乐部) | `App/MPReviewedPageScreen.swift:1347-1375` | Present | **done** |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 68: sweep 11-29 01:51 UTC (build d70797fe2 = before pass 66, `docs/sweeps/latest/mp-club/sheet-en.jpg`, `sheet-zh-Hans.jpg`, `en-d4-directory.jpg`); no open coordinator finding for mp-club; no Not done rows; re-scan of club detail 概览
Merged `origin/ui/combined-r7` (678996ef1, clean). Shots: Find clubs is one row per club in both languages (00:30 P1 closed); only "Free / to join" still breaks inside the tag, which pass 66 (after this build) fixes, so re-check on the next sweep. Channels, channel chat, declined detail with the Apply again bar, enrollment roster, members, badges, stamp album, member-side posts: no new visible issue. No `k60-states` receipt or K50/K60 `lane-layout` rows for club yet.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/detail` 本团贡献榜 (js:1774-1808 `composeLeaderboard` + `decorateRank`, owner P-18 2026-10-27: the server lists only members with a score, CU-C-72; every other loaded member follows on the board at 0, 用时 「0分」 not 「—」; recomposed when the member list arrives later) | `App/ClubDetailR8Mounts.swift` `ClubInlineLeaderboardModel.fold(_:myMemberID:fill:)`, `ClubDetailR8MountModel.memberFill`; `App/ClubDetailView.swift` `loadInlineLeaderboard` | Sort menu, board, fold gap, empty / failed states, 查看完整榜单: present. Missing: the zero-filled members (a club where one person played showed a one-row board; a club where nobody played showed the empty tray instead of the member list) | **gap → fixed (level B).** The member read behind the header face pile now keeps every member (`memberFill`, reset on each key, public-roster path included); the inline board pads those not on the server list after it, ranked in order, at 0 (score / km / 0分, `zeroFill` rows), then folds as before (>6 rows: top 3 · 还有 N 人 · tail around me). `setFillMembers` recomposes a ready board when the members arrive after it, like MP js:1776. A scored row with no valid time keeps 「—」 (MP `decorateRank`). Existing keys only. Test: `ClubInlineLeaderboardZeroFillTests` (padding order/ranks/isMe, empty board lists members, fold after padding) |

## Pass 69: no new coordinator finding for mp-club (latest sweep d70797fe2, handled in pass 68); no Not done rows; k60-states `→ club` rows (matrix rows 4 and 25, P42 loading)
Merged `origin/ui/combined-r7` (5069e6a27).
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/talent/list` (俱乐部 tab; cy-skeleton while 正在确认同城范围 / 正在加载帖文; level B) — k60-states row 4 | `App/ClubHomeView.swift` locality, `App/ClubCommunityViews.swift` feed + post-detail + two list pages | Loading words unchanged (MP copy) | **Fixed (P42).** Page loaders are now `CYSkeleton` with the page's own loading words (`.row` for locality / lists, `.feedCard` for the feed; 正在更新帖文 kept on refresh) instead of a bare `ProgressView`. They pick up the redacted row shapes when k60-states F1 lands in `CYSkeleton`; same ids. The load-more row at the end of the feed stays a spinner (pagination, not a page loader). `ClubComponents.swift:144` avatar ring `Color.white.opacity(0.08)` (invisible in light) → `CYColor.borderSubtle` |
| `pages/club/detail` (本团贡献榜, 群聊入口, 成员 · 本周, 成员与活动概况 loading) — k60-states row 25 | `App/ClubDetailR8Mounts.swift:470`, `App/ClubChatEntryView.swift:78`, `App/ClubPublicRosterView.swift:127`, `App/ClubStatsOverviewView.swift:101` | Same | **Fixed (P42)**, same pattern (`.card` for the stats dashboard). `ClubComponents.swift:314` `.frame(height: 30)` is the decorative voice waveform (`accessibilityHidden`, no text inside), so it stays at AX5 |

## Pass 69b (twin run): club feed refresh line
| MP page | Native view | Fix |
|---|---|---|
| `pages/talent/list` + `club/detail` 帖文, `feedState === 'refreshing'` (正在更新帖文 above the rows still on screen) | `App/ClubCommunityViews.swift` `ClubCommunityFeedView` | **Fixed.** Pass 69 drew placeholder post cards for a refresh too, so skeleton cards sat above the real posts. A refresh now shows the labelled 正在更新帖文 line again; only the first load (no posts yet) uses `CYSkeleton(.feedCard)`. Identifiers `club.community.updating` / `.loading` kept |

Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 70: sweep 03:12 UTC (build 8b103a0d8, `docs/sweeps/latest/mp-club/sheet-en.jpg`, `sheet-zh-Hans.jpg`): Find clubs confirmed fixed, no new finding (zh d4-detail / d4-directory dimmed under the logo = the sweep timing artifact the coordinator named); no Not done rows; no new k60-states `→ club` rows; re-scan of the remaining club page loaders (P42)
Merged `origin/ui/combined-r7` (conflict in `ClubStatsOverviewView.swift`: kept pass 69's `CYSkeleton(.card)` and added ds-consistency run 67's `.listRowBackground(Color.clear)` so both rules hold).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/enroll` (报名名册 first load; cy-skeleton + 正在加载报名名册…; level C) | `App/ClubEnrollmentView.swift:109` | Unchanged (refresh over a loaded roster keeps 正在更新报名名册… + the rows, CLB-r9-enroll-01) | **Fixed (P42).** First load is `CYSkeleton(.row)` with the MP loading words; id `club.enroll.loading` kept |
| `pages/club/detail` 活动 summary section (loading) | `App/ClubDetailEventsSection.swift:40` | Unchanged (loading → 失败 / 暂无活动 / 进行中 · 已结束 · 即将开始 counts) | **Fixed (P42).** `CYSkeleton(.row)` (cy.state.loading words); id `club.detail.events.loading` kept for `test_club_detail_events_section` |
| club activity report (`pages/club/detail` 活动报告 topic picker first load) | `App/ClubActivityReportView.swift:154` | Unchanged | **Fixed (P42).** `CYSkeleton(.row)` on a clear row |
| club-lead progress (`pages/play` club-lead bar → 团进度) first load | `App/ClubLeadProgressView.swift:158` | Unchanged | **Fixed (P42).** `CYSkeleton(.card)`; id `club.leadProgress.loading` kept |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.
Kept as spinners: in-place busy/submit indicators (`ClubActionPanel`, `ClubHomeView` join, governance form submit, enroll expanded-team detail), which are action progress, not page loads.

## Pass 71: sweep 03:12 UTC (build 8b103a0d8, `docs/sweeps/latest/mp-club/sheet-en.jpg` frame 5 Find clubs); no new coordinator finding; no Not done rows
Merged `origin/ui/combined-r7` (086823036). Conflicts: club loaders (`ClubActivityReportView`, `ClubEnrollmentView`, `ClubLeadProgressView`) keep pass 70's `CYSkeleton` with ds-consistency's `.listRowBackground(Color.clear)`; other lanes' files and `Localizable.xcstrings` taken from combined (no club-only keys). Core failure list `docs/release/core-test-failures-1129.md` belongs to core-green (club pins there are money-switch tests, not club screens).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/talent/list` 查找俱乐部 / `pages/club/*` tag line (level · tags · 免费加入 · 主题数) | `App/ClubTabParityViews.swift` `ClubTabTagLine` (Find clubs + club tab rows) | Unchanged (MP tag order) | **gap → fixed (P0 layout, P52).** The single wrapping `Text` broke right after a separator, so en rows read "★ L2 Steady · Fixture type ·" with "Free to join" alone below. The line now uses `ViewThatFits`: all tags on one line → level + tags over free-to-join + topic count → one tag per line (AX sizes), so a " · " never ends a line. Same id `clubTab.tags.<id>`, combined for VoiceOver |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 72: no new sweep (latest still 8b103a0d8, handled in passes 70/71); no new coordinator finding for mp-club; no Not done rows; k60-states `→ club` rows 55, 57, 58, 59 (P42 loading)
Merged `origin/ui/combined-r7` (052f5c7b9, clean).
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/topic-story` first load (level C) — k60-states row 55 | `App/ClubGovernanceViews.swift:2609` | Unchanged (signed-out → loading → 失败 + 重试 → story) | **Fixed (P42).** `CYLoadingState` spinner → `CYSkeleton(.detail)` with 正在加载主题故事 words; id `club.story.loading` kept |
| `pages/club/event-ops` first load (`state === 'loading'`; level C) — row 57 | `App/ClubOpsEventView.swift:48,55` | Unchanged (denied / 链接已失效 / failure overlays keep their order) | **Fixed (P42).** The centred `ProgressView` overlay over an empty list is now a `CYSkeleton(.formSection)` row inside the List on a clear row; id `clubOpsEvent.loading` kept |
| `pages/club/badges` list load + 颁给谁？ member sheet (`state` / `membersState === 'loading'`; level C) — row 58 | `App/ClubBadgeManagementView.swift:22,80,193` | Unchanged | **Fixed (P42).** First load and the 颁给谁？ member list use `CYSkeleton(.row)`; a refresh over a loaded list keeps the in-place spinner. 2 new keys `club.badges.loading` (正在读取勋章… / Loading badges…), `club.badges.membersLoading` (正在读取成员名单… / Loading members…), same words as the ClubBadge table |
| `pages/club/join-requests` first load (`state === 'loading'`; level C) — row 59 | `App/ClubManagementView.swift:70` | Unchanged (正在加载入会申请 words) | **Fixed (P42).** `CYSkeleton(.row)` on a clear row; `:200` / `:426` stay (action progress, not page loads) |

## Pass 73: no new sweep (latest still 8b103a0d8, handled in passes 70/71); no new coordinator finding for mp-club; no Not done rows; contract cleanup rows closed (passes 14/20); k60-states `→ club` rows 4, 25, 55-59 all closed (passes 69, 70, 72)
Merged `origin/ui/combined-r7` (452279df3). Re-read `mp-club/sheet-en.jpg` and `sheet-zh-Hans.jpg`: badges, channel chat, channels, declined detail (重新申请 bottom bar; the locked 通过审核后可看成员名单 row stays, MP wxml:280-283 for every non-member of a 需审核 club, pass 19), Find clubs, enrollment roster, members, stamp album, member-side posts: no new visible issue. Level-B motion on Find clubs / owned / club tab already in place (`cyHeroSource` → `cyHeroDestination` zoom, `numericText` member count). No code change this pass.
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 74: no new sweep (latest still 8b103a0d8, handled in passes 70/71); no new coordinator finding for mp-club; no Not done rows; OWNER GOAL P0/P1 scan of club files (raw codes, English-only copy)
Merged `origin/ui/combined-r7` (already up to date).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/governance` ban rows (wxml:53 `封禁原因：{{activeBan.banReason}}`; level C) → channel roster 封禁名单（管理员） | `App/ClubChannelMessagingView.swift` ban row; new `Core/ChannelDiscordMessaging.swift` `ChannelBanReasonCopy` | Unchanged (nickname · 平台/俱乐部封禁 tag → reason → 解除封禁) | **gap → fixed (P0 copy).** The row drew `"\(reasonCode): \(reasonText)"`; server rows have no `reasonCode` (read defaults to `VIOLATION`) and the channel ban wrote `HARASSMENT: Banned by club administrator…` into `reason`, so zh admins saw "VIOLATION: HARASSMENT: Banned by club administrator for violating channel safety rules". Now the row reads 封禁原因：<sentence> / "Reason: <sentence>" like the MP: a leading machine code is stripped, the legacy English default shows in the reader's language, an empty reason falls back to a localized label for the code. New channel bans send the default sentence in the admin's language. Test `testBanReasonLineDropsCodeAndFollowsLocale` |
| `pages/club/detail` 帖文 video card (level B) | `App/ClubComponents.swift:358` `E3VideoCard` | Unchanged | **Fixed (a11y copy).** VoiceOver label was `Text(verbatim: "Play")` in both languages; now `messaging.video.play` (播放视频 / Play video), an existing key |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 75: no new sweep (latest still 8b103a0d8); no new coordinator finding for mp-club; no Not done rows; k60-states batch 4 `→ club` rows 112-116, 139 (P42 loading, locale copy, dead end)
Merged `origin/ui/combined-r7` (already up to date).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/edit` first read (level C) — k60-states row 112 | `App/ClubOperationsViews.swift:220` | Unchanged (正在读取俱乐部资料 → load states → form) | **Fixed (P42).** `ProgressView` → `CYSkeleton(.formSection, label: "club.ops.edit.loading")` on a clear row; id `club.ops.loading` kept. Create check (`:215` 正在确认创建资格) stays a busy indicator |
| `pages/club/customers` failure state (level C) — row 113 | `App/ClubOpsCustomerViews.swift:32` | Unchanged | **Fixed (locale).** `Text(verbatim: locale.pick(back, "Back"))` → `Text("action.back")` (返回 / Back); id `clubOps.failure.back` kept |
| `pages/club/group-code` / host apply 上一步 (level C) — row 114 | `App/ClubGovernanceCommandForm.swift:520` | Unchanged | **Fixed (locale).** `locale.pick("上一步","Back")` → existing key `publishModes.wizard.back` (上一步 / Back). Sessions-list spinner: `ClubGroupCodeSessionStep.swift` no longer exists in the tree; 生成中 in the code slot is the MP placeholder (kept) |
| owner funds / payout receiver (level C) — row 115 | `App/ClubPersonalFundsStagesSection.swift:17`, `App/ClubOwnerFundsView.swift:226`, `App/ClubPayoutReceiverView.swift:75` | Unchanged (money switches untouched) | **Fixed (P42).** First loads use `CYSkeleton(.row, label: "wallet.loading")` on a clear row; id `payoutReceiver.loading` kept; `:224/:293/:479` are sub-picker loads inside sheets (kept) |
| 群投票 original result (level C) — row 116 | `App/GroupPollOriginalResultView.swift:62-80,179` | Unchanged (read-only header → result / disabled / failed + reload) | **Fixed (P42 + P1 copy).** `loadingBlock` → `CYSkeleton(.row, label:)` on a clear row. The header, footer and reload button were Chinese `Text(verbatim:)` in both languages (and the footer was engineering wording); now `poll.original.readOnly` / `poll.original.footer` / `poll.original.reload`, en + zh-Hans |
| 频道引导 expired (level C) — row 139 | `App/NativeChannelOnboardingView.swift:119` | Unchanged | **Fixed (dead end).** The expired `ContentUnavailableView` now has one action, 刷新 (`messaging.refresh`) calling `flow.refresh()` inside `CYStateActions` (kit state-action size); id `channelOnboarding.expired.refresh` |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 76: no new sweep (latest still 8b103a0d8; its en-d4-directory dangling "·" was fixed in an earlier pass, `ClubTabTagLine` ViewThatFits); no new coordinator finding for mp-club; no Not done rows; no new k60-states `→ club` rows; OWNER GOAL P1 scan (engineering copy visible in Release)
Merged `origin/ui/combined-r7` (already up to date).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| 群投票 create retry (level C; MP `wx.showModal` 重试) | `App/GroupPollViews.swift:81` | Unchanged (重试同一投票 → confirm → same-key retry) | **gap → fixed (P1 copy).** The confirm dialog title was engineering text in both languages ("…same clientPollKey; a NOT_FOUND does not create a new poll…"), with literal-Chinese keys 确认重试原投票创建 / 取消. Now a visible title 重新发送这个投票？ / "Send this poll again?", a plain message (same question, options and deadline; no second poll), 重新发送 / "Send again" and the shared `action.cancel`. New keys `poll.retryCreate.confirmTitle/.confirmMessage/.confirm` (en + zh-Hans). Retry behaviour unchanged |
| `pages/club/edit` 入会欢迎语 (level C, owner) | `App/ClubWelcomeNoteEditor.swift` (editor, result states, 保存记录 history) | Unchanged (text → 0/200 footer → save confirm → result → history entry in club detail) | **gap → fixed (P1 copy).** Owners saw protocol wording: "UNKNOWN · original identity kept…", "Newer requests recover through their original receipt…", "this endpoint isn't approved for writes yet", "Original audit ID", the raw request UUID, "200 Unicode 码点". All 25 strings rewritten as plain owner copy in both languages (已保存 / 结果待确认 / 这次修改没有发出 / 刷新保存结果 / 我的欢迎语保存记录 …); the row shows a short 编号 (first 8 chars) instead of the UUID. States, gates, ids and recovery logic unchanged |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS, en strings 0 blocking.

## Pass 77: no new sweep (latest still 8b103a0d8); no new coordinator finding for mp-club; no Not done rows; no new k60-states `→ club` rows; OWNER GOAL P1 scan continued (engineering copy visible in Release)
Merged `origin/ui/combined-r7` (already up to date).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/roles` 角色与权限 (level C; MP: 当前委派 → 分配固定角色 only) | `App/ClubRoleAssignmentRecoverySection.swift`, `App/ClubRoleRevocationRecoverySection.swift` (mounted under the roles list in `App/ClubGovernanceViews.swift:1727`) | MP order unchanged (当前委派 → 分配固定角色); the two native history blocks are not MP sections | **gap → fixed (P1 copy).** Every owner saw two extra sections with protocol wording: "Historical receipts are separate from current roles. Unknown outcomes are never resent; old opaque intent markers remain locked." and, when the reader is off (the Release default), "Historical receipt reading is not configured for this scope."; rows drew the raw member id, raw role code (`EVENT_CHECKIN`), the request UUID and "Audit #…". Now the blocks are hidden unless this scope can read saved role changes (so the page matches the MP); when shown they read 我的角色分配记录 / 我的角色撤销记录 with 成员 #id, a role name (联合主理人 / 运营 / 现场负责人 / 核销员, MP fallback 角色), 已分配 / 已撤销 / 结果待确认 / 未发出, a short 编号 (first 8 chars) and 刷新. en + zh-Hans. Recovery logic, ids and gates unchanged |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 78: no new sweep (latest still 8b103a0d8); no new coordinator finding for mp-club; no Not done rows; k60-states batch 5 `→ club` rows 148-157 (F10 page spinners, F11 dead ends; club channel pages, level C)
Merged `origin/ui/combined-r7` (already up to date). Took k60-states F11 `RouteUnavailableState(title:)` byte-identical from `origin/mp/r3-k60-states` (29b08899b) so the club sites can use it before that branch merges (same text, merges clean).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| 频道打卡 + 打卡排行 — row 148 | `App/NativeChannelCheckinView.swift:12,14,162,209` | Unchanged | **Fixed.** Launch dead end → `RouteUnavailableState(identifier: "channel.checkin.unavailable", title: Text("d7.checkin.unavailable"))` (返回 when pushed); page loader + `.reading` notice + rank load → `CYSkeleton(.row, label: "d7.channelActivity.loading")` on a clear row. `.submitting` stays (action progress) |
| 接龙 — row 150 | `App/NativeChannelChainView.swift:13,15,199` | Unchanged | **Fixed**, same pattern (`channel.chain.unavailable`); 发送中 stays |
| 进度隐私 — row 151 | `App/NativeChannelProgressPrivacyView.swift:21,208` | Unchanged | **Fixed (P42).** Both loaders → `CYSkeleton(.row)` on a clear row |
| 频道欢迎 — row 152 | `App/NativeChannelWelcomeView.swift:17,141` | Unchanged | **Fixed.** Unavailable list → `RouteUnavailableState` with the page words (`channel.welcome.unavailable`, inline title kept); `NativeChannelWelcomeLoading` → `CYSkeleton` |
| 频道历史 / 进度榜 / 消息搜索 / 置顶消息 / 修订记录 / 频道管理 — rows 149, 153-157 | `NativeChannelHistoryView:124`, `NativeChannelProgressBoardView:316`, `NativeChannelMessageSearchView:111`, `NativeChannelMessagePinsView:109`, `NativeChannelMessageRevisionView:38`, `NativeChannelManagementViews:45` (`ncmLoading`, 3 callers) | Unchanged | **Fixed (P42).** First-load spinners → `CYSkeleton(.row)` with the same words on a clear row; history's load-more spinner over loaded rows stays |
| 通知会话 — row 158 | `App/NativeChannelNotificationConversationView.swift:25` | — | **Not done (waits on k60 F9 `CYSkeleton` labelText init):** its words live in the `NativeChannelNotification` table, and the combined `CYSkeleton` takes only main-table keys |
| In-Form `!flow.isCurrent` sections (checkin `:32`, chain `:41`, rank `:206`) | same files | — | Kept: a pushed page with the system back; replacing the Form body needs a compiler check (next pass) |
| rows 153 `:107,117` no-action hidden board, 154 P41 no-results, 157 `:95` no-channels 创建, 159 `copy()` strings, 180 `ClubGap*` | — | — | **Not done**, next passes |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 79: no new sweep (latest still 8b103a0d8); no new coordinator finding for mp-club; pass 78 Not done rows (k60-states 153, 154, 157, 159, 180)
Branch already contains `origin/ui/combined-r7` (452279df3).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| 消息搜索 no results — row 154 | `App/NativeChannelMessageSearchView.swift:96` | Unchanged | **Fixed (P41).** The empty state now quotes the keyword (没有找到包含「…」的消息 / "No messages contain “…”", `appQuoted`), gives one tip (换个词试试，或放宽日期和发送人筛选) and has one action 清除搜索条件 / "Clear filters" (clears keyword, sender and dates; id `ncm47.search.clear`). New `NativeChannelMessage` keys `search.empty.query/.tip`, `search.clear`, en + zh-Hans |
| 频道管理 no channels — row 157 | `App/NativeChannelManagementViews.swift:95` | Unchanged | **Fixed (dead end).** When `model.canCreate`, the empty directory shows 创建 (same sheet as the toolbar +; id `ncm.empty.create`); readers without create rights see the plain empty state |
| 俱乐部频道 page loader — row 159 | `App/ClubChannelMessagingView.swift:1324` | Unchanged | **Fixed (P42).** Full-page spinner → `CYSkeleton(.detail, label: "clubChannels.loading")` (new main-table key, en + zh-Hans); id kept. The 76 `copy(zh, en)` strings follow the in-app locale via `ChannelCopy.text(locale:)`, so they read correctly; moving them to the catalog is left (no user-visible gap) |
| MPGap club: 合作池 + 帖子引用 picker — row 180 | `App/MPGap/Club/ClubGapManageExtensions.swift:78,83`, `ClubGapRemainingViews.swift:65` | Unchanged | **Fixed.** Coop-pool load failure now has 重试 (`messaging.retry` → the existing `onRetry`; id `club.coopPool.retry`) instead of relying on pull-to-refresh; both loaders → `CYSkeleton(.row)` on a clear row. `ClubGapReferenceSettlementView:34` empty list is informational (no next step in the MP) — kept |
| 进度榜 hidden / empty — row 153 | `App/NativeChannelProgressBoardView.swift:107,117` | Unchanged | **Kept (no action in the MP).** Hidden is the board owner's choice and empty means no progress yet; the page has pull-to-refresh and the toolbar refresh, so neither is a dead end |
| 通知会话 — row 158 | — | — | Still **Not done (waits on k60 F9 labelText init)** |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 80: no new sweep (latest still 8b103a0d8); no new coordinator finding for mp-club; pass 78/79 Not done row 158 + new k60-states `→ club` rows 181-189 and H1 `ClubTerminalSessionView:272`
Merged `origin/ui/combined-r7` (already up to date). Took k60-states F9 (`CYSkeleton(variant:labelText:)`) + F12 (`.conversation`) byte-identical from `origin/mp/r3-k60-states` `App/DesignSystem/CYSkeleton.swift` (additive; merges clean), which unblocks row 158.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| 通知会话 — rows 158/189 | `App/NativeChannelNotificationConversationView.swift:25` | Unchanged | **Fixed (P42).** First load → `CYSkeleton(.formSection, labelText:)` with the page's own tabled words (the page is a preference form, so form geometry rather than chat bubbles) on a clear row |
| 频道审计记录 — row 181 | `App/NativeChannelAuditEntry.swift:55` | Unchanged | **Fixed (P42).** → `CYSkeleton(.row, label: "cy.state.loading")` on a clear row |
| 频道禁言 / 管理记录 — row 182 | `App/NativeChannelModerationEntry.swift:129` | Unchanged | **Fixed (P42).** Full-page spinner → top-aligned `CYSkeleton(.row)` with the page inset |
| 消息上下文 — row 183 | `App/NativeChannelMessageContextView.swift:83` | Unchanged | **Fixed (F12).** → `CYSkeleton(.conversation)` on a clear row |
| 频道聊天 entry — row 184 | `App/NativeChannelMessageEntry.swift:21,28,32` | Unchanged | **Fixed.** Both loaders → `CYSkeleton(.conversation, labelText: 正在加载频道消息…)`; the no-action unavailable state → `RouteUnavailableState(identifier: "channel.chat.unavailable", title:)` (返回 / Back) |
| 频道聊天 host + @提及 — row 185 | `App/NativeChannelMessageHostDestination.swift:41,55` | Unchanged | **Fixed.** Loader → `.conversation` skeleton; the mentions sheet's dead end → `RouteUnavailableState(identifier: "channel.mentions.unavailable", title:)` (返回 dismisses the sheet) |
| 我的频道状态 — row 186 | `App/NativeChannelPersonalStateEntry.swift:74` | Unchanged | **Fixed (P42).** → top-aligned `CYSkeleton(.row, label: "d7.channelActivity.loading")` |
| 我的进度记录 — row 187 | `App/NativeChannelProgressOwnHistoryView.swift:67` | Unchanged | **Fixed (P42)** loader → `CYSkeleton(.row)` on a clear row. `:28,:33` hidden / empty history kept (owner's choice / no progress yet, no MP action; pull-to-refresh present), as row 153 |
| 俱乐部活动结束 terminal — H1 | `App/ClubTerminalSessionView.swift:265,272` | Unchanged | **Fixed.** Loader → `CYSkeleton(.row, label: "club.terminal.loading")`; 页面内容已变化 dead end → `RouteUnavailableState(identifier: "club.terminal.changed", title:)` (the refresh button is hidden in that state, so 返回 is now the visible way out) |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 81: no new sweep (latest still 8b103a0d8); no new coordinator finding for mp-club; no Not done rows; k60-states batch 6 `→ club` rows 225-239 (P42 loading, P10 busy, dead end)
Rebased onto `origin/mp/r3-club` (pass 80); `origin/ui/combined-r7` already merged.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| 俱乐部场次日历 — row 225 | `App/ClubCalendarSessionRows.swift:73` | Unchanged | **Fixed (P42)** → `CYSkeleton(.row, label: "cy.state.loading")`. `:75` failure line kept: the section's 刷新 button (`:96`) is the retry, so not a dead end |
| 俱乐部运营时间 — row 226 | `App/ClubContextualViews.swift:102` | Unchanged | **Fixed (P10).** Busy row removed; 预览 shows `CYBusyLabel` while busy |
| 俱乐部版本分享 — row 227 | `App/ClubEditionsShareSection.swift:26` | Unchanged | **Fixed (P42)** → `CYSkeleton(.row)` |
| 俱乐部活动日历 — row 228 | `App/ClubEventCalendarView.swift:95` | Unchanged | **Fixed (P42)** → `CYSkeleton(.row)` (id `club.calendar.loading` kept) |
| 分账收款人 — row 229 | `App/ClubFEReferenceSettlementHost.swift:89` | Unchanged | **Fixed (P42)** → `CYSkeleton(.row)` on a clear row |
| 邀约反馈 + 详情 — row 230 | `App/ClubInvitationFeedbackView.swift:233,355` | Unchanged | **Fixed (P42)** list → `.row`, detail → `.detail` skeleton |
| 通知受众 — row 231 | `App/ClubNotificationAudienceView.swift:139` | Unchanged | **Fixed (P42)** → `CYSkeleton(.row, label: "club.loading")` |
| 参与趋势 — row 232 | `App/ClubParticipationTrendSection.swift:91` | Unchanged | **Fixed (P42)** → `CYSkeleton(.row, labelText:)` with the page's tabled words |
| 帖子讨论 — row 233 | `App/ClubPostDiscussion.swift:105` | Unchanged | **Fixed (F12)** → `.conversation` skeleton |
| 发起项目 / 公开活动 / 快速开场 — rows 234-236 | `ClubProjectLaunchView:152`, `ClubPublicActivityListView:256`, `ClubSessionQuickStartView:198` | Unchanged | **Fixed (P42)** → `CYSkeleton(.row, label: "club.loading")` (ids kept) |
| 编辑资料 facts — row 237 | `App/ClubTabParityViews.swift:182` | Unchanged | **Fixed (P42)** → `.formSection` skeleton with 正在读取俱乐部资料 |
| 终局场次 — row 238 | `App/ClubTerminalSessionView.swift:269` | Unchanged | **Fixed (dead end).** Failure `ContentUnavailableView` gains 重试 (`club.terminal.retry` → `flow.load()`) |
| 主题导演 — row 239 | `App/ClubTopicDirectorMount.swift:73` | Unchanged | **Fixed (P42)** → `.card` skeleton |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0 (`test_club_invitation_terms` detail-loader pin moved to the skeleton), design consistency PASS.

## Pass 82: no new sweep (latest still 8b103a0d8); no new coordinator finding for mp-club; no Not done rows; no new k60-states `→ club` rows (batch 7/8 lists hold none in the club area); re-scan of the remaining club page loaders (P42)
Merged `origin/ui/combined-r7` (already up to date).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/detail` 管理 project list first load (MP `cy-skeleton type="list" count="2"`, wxml:453) — level B | `App/ClubManagedProjectsSection.swift:140` | Unchanged | **Fixed (P42).** Labelled `ProgressView` → `CYSkeleton(.row, label: "club.projects.placeholder")` on a clear row; id `club.projects.loading` kept |
| `pages/club/enroll` expanded team 报名详情 loading (wxml:46) — level C | `App/ClubEnrollmentView.swift:348` | Unchanged | **Fixed (P42).** → `CYSkeleton(.row, label: "club.enroll.detailLoading")`; the 报名详情加载失败 · 重试 state under it unchanged |
| `pages/club/topic-story` answer sheet 正在取答案… (wxml:115) — level C | `App/ClubGovernanceViews.swift:677` | Unchanged | **Fixed (P42).** → `CYSkeleton(.row, label: "club.story.answer.loading")`, id `club.gov.loading` kept; `test_club_leaderboard_member_navigation` span re-pinned with a one-line reason |
Remaining club `ProgressView`s are busy buttons, refresh lines over loaded content, load-more rows and image placeholders (allowed by the recipe).

## Pass 83: no new sweep (latest still 8b103a0d8); no new coordinator finding for mp-club; no Not done rows; no new k60-states `→ club` rows (batch 8 is the latest); OWNER GOAL P2 Find clubs (P41)
Rebased onto `origin/mp/r3-club` (pass 82); `origin/ui/combined-r7` already merged.
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| 查找俱乐部 (no MP page of its own; `components/cy/club-card` rows; level B, P41) | `App/ClubDirectoryView.swift` empty states | Unchanged (rows, P25 sections) | **Fixed.** A name search with no match showed the same 未找到俱乐部 wall as an empty directory, with no way back but the search field's ×. It now quotes the name (没有找到与“…”相关的结果。 / No results for “….”, the home search key `globalSearch.emptyQuery`), keeps the tip 试试其他俱乐部名称，或清除搜索条件。 and has one large bordered action 清除搜索 / Clear search (`club.directory.clearSearch`: the key existed but was unused) that clears the field and reloads the full list. With no search, the empty directory reads 还没有俱乐部 / No clubs yet with no search tip. Same id `club.directory.empty`; no new keys |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS (`state action size`: the action carries `.controlSize(.large)`).

## Pass 84: no new sweep (latest still 8b103a0d8); no new coordinator finding for mp-club; no Not done rows; k60-states batch 8 `→ club` row 253
Merged `origin/ui/combined-r7` (already up to date).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| 频道 附件预览 — k60-states row 253 (MP `previewImage` on a channel image message; level C) | `App/NativeChannelAttachmentPreviewEntry.swift:51,60,81-89` | Unchanged (status line, image, load, clear) | **Fixed (dead end / dead control).** After a failed, expired, pending, unconfirmed or unavailable read the action now reads 重试 / Try again (new key `preview.retry`, en + zh-Hans) instead of 加载图片, so the failure line has its retry; 加载图片 stays for the first load. 未通过审核 and 不支持此文件类型 no longer show a load button that cannot change the result (OWNER RULE 2, no dead controls); 清除图片 stays. The single-image spinner stays (k60: acceptable, not a list) |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 85: no new sweep (latest still 8b103a0d8); no new coordinator finding for mp-club; no Not done rows; k60-states batch 9 (#270-#300) holds no `→ club` row (275 `ClubDetailEventsSection`, 288 `ClubDetailQuickActions` are ✓); OWNER GOAL P0/P1 audit of club + channel files
Merged `origin/ui/combined-r7` (clean).
| Audit | Scope | Result |
|---|---|---|
| Composed keys (`"prefix." + enum.rawValue`) show a raw key if a case is missing | 17 prefixes in `App/Club*.swift` (activity list status/category, calendar session state, check-in rail, topic status, lead notice, management action, settings consequences, ops ban/case status, refund phase, roster sort/unit/empty rank, gov choice/action) | **No gap.** Every enum case has a key with en + zh-Hans; topic `selfrun` maps to `running`, roster empty `pace` maps to `composite` (`ClubDetailRankingPort.emptyKey`, MP behaviour) |
| Chinese literal and dotted literal keys without a catalog entry / en | `App/Club*.swift`, `App/NativeChannel*.swift` | **None missing.** |
| Inline `copy(zh, en)` / `CYKitCopy(en, zh)` pairs with an empty or untranslated side | same | **None.** (`ClubCheckinRailView:121-123` reads reversed but `CYKitCopy` takes `(en, zh)`; catalog keys `club.checkin.state.*` resolve first) |
| Dead buttons, `fatalError`, force unwraps | same | **None reachable.** Only UIKit `init(coder:)` stubs and alert `.cancel` buttons |
| Fixture / example copy reachable in Release (P1) | same | **None.** `ClubOpsFixtureControls`, the discussion trace and the check-in previews are `#if DEBUG`; `club.ops.fixtureOnly` / `confirmFixture` need `writeAvailability == .syntheticOnly` (only `ClubOperationsSyntheticFixtures`); `club.refund.synthetic` needs `canDispatchOffline` (false in `ClubOwnerRefundApprovedAccess`) |
| P52 compact join rows beyond Find clubs | channel rules gate (`ClubChannelMessagingView:318`) | Already `ViewThatFits` (one line, else the button under the text). Coop list is merchant scope (out) |
No code change this pass. Next: re-check Find clubs and club home on the next sweep.

## Pass 86: no new sweep (latest still 8b103a0d8; en-d4-detail declined view re-read: 重新申请 bottom bar, face/meta lines OK); no new coordinator finding for mp-club; k60-states batch 9 is the latest (no `→ club` row); last stale Not done row (pass 34 C-08 / C-18 / J-18) closed
Branch `mp/r3-club` merged `origin/ui/combined-r7` (already up to date).
| Audit item | Native | Check | Result |
|---|---|---|---|
| Planning audit #30 / C-15 owner stage 邀请商家 (merchant reachable in Release, OWNER GOAL P1) | `Core/ClubOwnerStageCopy.swift:100-102,156-157,177` | `merchantEnabled = PlayerLaunch.merchantCenterEnabled`; with merchant off, `.invite` / `.pending` / `.coopInvite` are never chosen (stage falls to `.run`) | **Already fixed**, no change |
| C-18 club session calendar | `App/ClubDetailEventsSection.swift:56` → `ClubEventCalendarView` (not instantiated from any page) | MP `pages/club/utils/club-event-calendar.js` is mounted by no MP page (audit C-18 evidence) | **Closed as MP parity** (OWNER RULE: MP decides what is on a page); route stays admitted for later |
No code change this pass. Every club Not done row is now closed; next run re-checks Find clubs and club home on the next sweep.

## Pass 87: no new sweep (latest still 8b103a0d8; zh sheet re-read: badges, channel chat, channels, declined detail, Find clubs, roster, members, stamp album, member-side posts, no new visible issue); no new coordinator finding for mp-club; no Not done rows; k60-states batch 10 (#301-#332) holds no `→ club` row (324 `SessionClubPublicActivityListView` ✓); next MP club pages / components without a row. After this pass every `pages/club/*` page and component has a row except the director sheets already covered under the director console rows; next run re-checks Find clubs and club home on the next sweep
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/components/club-pinned-notice` (公告 · 新人先看 on 帖文; level B) | `App/ClubCommunityViews.swift:314,421-431,564-589` `ClubPinnedNoticeReads` / `pinnedNoticeRow` | ✓ title, newest pinned 公告 rows with unread dot, summary or （无文字内容）, tap marks read and opens; above the 发帖 pill (detail wxml:97) | Already in place (no row before this pass); no change |
| `pages/club/components/club-game-code-sheet` 出示团码 (code card → name → 保存到相册; error = sentence + 重试; level C) | `App/ClubGroupCodePresentation.swift` | ✓ code, session name, expiry timer, save (share sheet 存储图像), error state | **Fixed (P0 dead end).** When the issued code's image could not be read, the card showed only 团码二维码生成失败，请稍后重试 with no action. It now has the MP 重试 / Retry button (`clubR8b.retry`, VoiceOver 重新出码 / Issue a new code as the MP aria-label) that re-issues through the same `onReissue` path; hidden while busy (nil). New id `club.groupCode.imageRetry`; no new keys |
| `pages/club/settlement` personal view 俱乐部结算 (`?clubId=&personal=1`; level C) | `App/ClubPayoutReceiverView.swift` `ClubPersonalSettlementView.ready` | ✓ direct ledger / FE reference range → funds stages → 个人收款 → 已入账分润 → **联系平台客服提现** → 各场次结算 → 各主题结算; loading / 结算数据暂不可用 + 重新加载 / 还没有平台分润记录 | **Fixed (MP order).** The withdraw button and its hints (客诉期结束后可提现 / 仅主理人可发起提现) were the last section, below the topic rows; they now sit right under the 已入账分润 card as in MP wxml:31-51, and only when there are sessions or topics (the MP empty state has no withdraw button). Disabled unless the funds stages read a positive amount (unchanged). The club view (`personal` off) still renders 管理 → 俱乐部结算 (`ClubGovernanceReadView`). Other MP club components checked this pass: `cy/club-topic-end-confirm` (`ClubKit/ClubGovernanceConsequence.swift` `.endTopic`: 结束主题, 「name」, 下架就够了, 结束并退款 / 再想想, manual orders reported by `ClubTopicEndSummary`), `cy/timeline` (带队进度, `ClubLeadProgressView`), `cy/scene-club-edit` (= `pages/club/edit` rows), `cy/fe-reference-range` (`ClubFEReferenceSettlementHost`): present, no change |
| `pages/club/customer-detail` 客户 (owner / MEMBER_MANAGE; level C) | `App/ClubOpsCustomerViews.swift` `ClubOpsCustomerDetailContent`, `ClubCustomerInlineEditor.swift` | ✓ name (L1) + avatar, 累计实付 (无查看权限 when the server sends no amount, never ¥0), 拨打电话, 客户概览 (到店次数 / 待核销 / 已退款), 参与记录 (· 查看活动; 暂无参与记录), 标签与备注 with in-place 编辑 / 取消 | Present in MP order; no change |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 88: design review 11-29 (`docs/release/design-review-1129.md`, build be7df0d03 / TestFlight 15, Clubs "Needs polish"); no new sweep (latest still 8b103a0d8); no Not done rows; no new k60-states `→ club` row
Merged `origin/ui/combined-r7` (clean).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| 查找俱乐部 (`components/cy/club-card` rows; level B) — App Store screenshot `--appstore-screenshot clubs` (= `d4-directory`) | `App/ClubComponents.swift` `ClubRowThumbnail`, `ClubDirectoryView.swift:179`, `ClubHomeView.swift:303`, `ClubFixtureSupport.swift`, `DesignFixtures/D4Fixtures.swift` | Unchanged (rows, P25 sections, P52 join rows) | **Fixed (review: "club logos are the app mark").** Offline fixtures have no logo URL, so every row showed the MP default logo. `ClubRowThumbnail` now takes the club id and reads a fixture-only environment map `clubRowFixtureArt` (default empty; production never sets it, rows keep logo/cover URL → MP `d_logo` fallback). D4 fixtures hand it bundled MP club art (fe-night, club city camera, team race, street puzzle, gather). **Fixed (review: "directory looks sparse with two rows").** Screenshot mode only (`AppStoreScreenshotHarness` mounted): three more clubs (滨江跑团 / Riverside Run Crew, 街头解谜社 / Street Puzzle Society, 周末寻茶社 / Weekend Tea Trail) with their own style tags and believable member counts (128, 46, 312, 57, 23); detail admits the new ids. UI tests and the d4 sweep keep the pinned two clubs with 3 members |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 89: no new sweep (latest still 8b103a0d8); design review 11-29 Clubs item closed (combined's monogram fallback + pass 88 fixture art merged into one `ClubRowThumbnail`); no Not done rows; k60-states batch 11 `→ club` rows 352-357, 360 (P42 loading, F11 dead ends; channel entries, level C)
Merged `origin/ui/combined-r7` (conflict in `ClubRowThumbnail`: kept both, the name monogram under the fixture art / remote logo; club tab rows now pass the name too).
| k60-states row | Native | MP sections | Fix |
|---|---|---|---|
| 352 举报恢复 | `App/NativeChannelReportRecoveryEntry.swift:134` | Unchanged | **Fixed (P42).** First read → `CYSkeleton(.row, labelText:)` with the same tabled words, clear row |
| 353 / 357 频道通知 (频道 / 全局) | `App/NativeChannelNotificationChannelContextEntry.swift:21,33,34`, `App/NativeChannelNotificationEntry.swift:44,45,59,60` | Unchanged | **Fixed (P42 + F11).** Bare `ProgressView()` → row skeleton with the page's 正在加载 words; 不可用 dead ends → `RouteUnavailableState` (same words + 返回). Contract pin `test_i03_notification_blacklist_closeout` updated (same words, new view) |
| 354 频道管理 | `App/NativeChannelManagementEntry.swift:49` | Unchanged | **Fixed (P42).** Bare spinner → row skeleton; new key `loading` 正在加载频道… / "Loading channels…" (`NativeChannelManagement`) |
| 355 频道申诉 | `App/NativeChannelAppealEntry.swift:85,87` | Unchanged | **Fixed (P42 + F11).** First read → row skeleton on a clear row; session unavailable → `RouteUnavailableState` with 返回 |
| 356 频道进度 | `App/NativeChannelProgressEntry.swift:101,102` | Unchanged | **Fixed (P42 + F11).** Spinner → row skeleton, new key `d7.channelProgress.loading` 正在加载进度… / "Loading progress…"; closed → `RouteUnavailableState` |
| 360 邀请好友进频道 | `App/NativeFriendChannelInviteEntry.swift:50,214` | Unchanged | **Fixed (F11).** Conversation variant unavailable and channel closed → `RouteUnavailableState` (same words + 返回) |
| `pages/club/components/club-game-code-sheet` 选场次 step (gate scan, not a k60 row) | `App/ClubKit/ClubGroupCodeSessionStep.swift:46` | Unchanged | **Fixed (P42).** Full-page spinner → `CYSkeleton(.row)` with the same words, top-aligned. Other club/channel `page spinner` hits checked: `NativeChannelHistoryView:127` (load-more with rows shown), `NativeChannelManagementPermissionsView:23` (busy on a loaded form), `ClubPayoutReceiverView:483` (one section), `ChannelRedeemSheet:63` (shared `CYLoadingState` in a sheet), `NativeChannelAttachmentPreviewEntry:29` (one image, accepted in #253): kept |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS (page spinner 56).

## Pass 90: no new sweep (latest still 8b103a0d8); no Not done rows; k60-states `→ club` rows 229-239 and 253 re-checked in code (all already skeleton / retry); every `pages/club/*` and `pages/talent/*` MP page has a row; OWNER GOAL P0 re-scan of Club home + Find clubs at AX sizes
Merged `origin/ui/combined-r7` (conflict in `ClubRowThumbnail` memberwise order: took combined's `name:` then `clubID:`; `ClubHomeView.swift:303` call updated to match).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/talent/list` + 查找俱乐部 rows (`cy-club-card` logo; level B) | `App/ClubComponents.swift` `ClubRowThumbnail` (used by `ClubHomeView.swift:303`, `ClubDirectoryView.swift:179`) | Unchanged | **Fixed (P0, AX clipping).** The name monogram fallback is `.title2` inside the fixed 48 pt tile, so at AX1–AX5 the letter outgrew and was clipped by the tile. Capped at `.xxxLarge` (`dynamicTypeSize(...)`); the tile is decorative and VoiceOver-hidden, the name beside it still scales fully |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS (page spinner 56).

## Pass 91: no new sweep (latest still 8b103a0d8); no Not done rows; no new coordinator finding; `→ mp-club` pointers from other receipts re-checked (mp-nav `NativeChannelNotificationConversationView:25` already fixed in pass 87; mp-roam #177 `SharedRunControlSection` / `Entry`)
Merged `origin/ui/combined-r7` (conflict in `ClubRowThumbnail` again: kept this branch's version, which keeps the pass 90 `.xxxLarge` monogram cap that combined's side dropped; then, to stop the conflict recurring, switched to combined's memberwise order `name:` then `clubID:` in the struct and both calls; the only remaining difference from combined is the cap and the club tab row passing `name:`).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/topic-detail` director 组队进度 / 共享对局 (organiser panel; level C) | `App/PlayerParityBViews.swift:160` `SharedRunControlSection` (mounted in `PlayDirectorView.swift:134`), `:268` `SharedRunControlEntry` | Unchanged | **Fixed (P42, mp-roam #177 pointer).** First read of the panel was a bare `ProgressView` row → `CYSkeleton(.formSection, label: "cy.state.loading")`; the organiser probe row → `CYSkeleton(.row)`; both on a clear row, same words. `:378` (orient alternatives) is outside club, untouched |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS (page spinner 53).

## Pass 92: no new sweep (latest still 8b103a0d8); no new coordinator finding; no Not done rows; no new k60-states `→ club` rows (latest list ends at #360, all fixed); contract cleanup rows still closed; OWNER GOAL P0 scan of the club tab inline join
Merged `origin/ui/combined-r7` (155 commits, clean; the pass 90 `.xxxLarge` monogram cap survives).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/talent/list` 附近俱乐部 加入 / 申请 (inline join; level B) | `App/ClubHomeView.swift:283,328` `clubRowTrailing` | Unchanged | **Fixed (P0, duplicate state).** While an inline join ran, the row showed two spinners: a bare, unlabelled `ProgressView` in the pill's place and a second `ProgressView("club.action.working")` under the row (both keyed off the same `inlineJoin[club.id] == .working`). Now one labelled spinner (正在确认成员状态… / "Checking membership…") sits in the pill's place with the old identifier `club.home.join.working.<id>`; VoiceOver reads the words instead of a bare "in progress". Other club / channel `ProgressView` hits re-read (`ClubEnrollmentView:103` refresh over a loaded roster, `ClubReadScreen:113` refresh capsule, `NativeChannelAppealEntry:121` read/submit row, `ClubChannelMessagingView:1012` per-message send state): all labelled inline busy states, kept |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS (page spinner 50).

## Pass 93: no new sweep (latest still 8b103a0d8; en sheet re-read); no new coordinator finding; no Not done rows; k60-states list unchanged for club (ends #395, no new `→ club`); missing-key / en-string checks clean; OWNER GOAL P0 scan (dead controls, raw numbers shown as names)
Merged `origin/ui/combined-r7` (clean).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/detail` 成员 list (wxml:295-297 `item.nickname \|\| '城瘾玩家'`; level B) — shot `en-d4-members.jpg` row 3 "Member 704" | `App/ClubMembersView.swift:259` `memberName`, `App/ClubPublicRosterView.swift:216` `memberLink` | Unchanged (owner / admin / member rows, role tag, level, join date) | **Fixed (P0, wrong text).** A member with a blank nickname showed an internal id ("Member 704" / 成员 704) as the name. Now the MP default player name 城瘾玩家 / "Chein player" (existing key `clubOpsJN.join.playerFallback`, same as the join-request rows). Admin-only roster (`ClubRosterBucketContent:55`) and series lead picker (`ClubSeriesLeadPicker:175`) keep the member number as a secondary meta line on purpose (ops identification). Re-check `d4-members` on the next sweep |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS (page spinner 50).

## Pass 94: no new sweep (latest still 8b103a0d8); no new coordinator finding; no Not done rows; k60-states batch 12 `→ club` rows 398, 405, 415, 423, 430 (P42 loading, P10 busy, F11 dead ends, signed-out action)
Merged `origin/ui/combined-r7` (fast-forward).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/manage` 入会欢迎语 (owner editor; level C) — k60 #398 | `App/ClubWelcomeNoteEditor.swift` | Unchanged (text, limit footer, clear, save, saved / readback rows, save history) | **Fixed (P42 / P10 / signed-out).** First read was a bare `ProgressView()` shared with saving → `.formSection` skeleton with words (正在读取欢迎语… / "Loading the welcome message…") on a clear row; saving → `CYBusyLabel` on 保存 (title kept); `.revoked` now offers 登录 (`rootSignIn`, closes the sheet first) |
| `pages/club/manage` 频道 Webhook (channel admin; level C) — k60 #405 | `App/NativeWebhookManagementEntry.swift:297` `NativeWebhookStatusSection` | Unchanged | **Fixed (P42).** First load with no subscriptions yet → `CYSkeleton(.row)` with the same words on a clear row; the in-place busy row stays for actions over loaded rows. Identifier `webhook.loading` kept |
| `pages/club/manage` 结算明细 (director; level C) — k60 #415 | `App/ClubSettlementDetail.swift:297` | Unchanged (status, amount, breakdown, payment state, record ids, disclaimer) | **Fixed (P42 / P41).** Page loader `ProgressView("club.loading")` → `CYSkeleton(.row, label: "club.loading")`; a failure is now one `CYSectionFailure` with 重试 inside (forbidden stays text only, no retry); 刷新 shows only when there is no failure. Identifiers kept |
| `pages/club/channel` 频道会话 host (level C) — k60 #423 | `App/NativeChannelMessageConversationHost.swift:260` | Unchanged | **Fixed (F11 dead end).** Bare `ContentUnavailableView` → `RouteUnavailableState(identifier: "channel.chat.sessionUnavailable", title: d7.channelChat.sessionUnavailable)`, which adds 返回 when pushed / presented |
| `pages/club/topic-detail` 主理人答复 (host answer sheet; level C) — k60 #430 | `App/ClubStoryHostAnswer.swift:62` | Unchanged | **Fixed (P42).** `HStack { ProgressView(); Text }` → `CYSkeleton(.row, label: "club.story.answer.loading")` on a clear row; identifier kept |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS (page spinner 49).

## Pass 95: no new sweep (latest still 8b103a0d8; en sheet re-read, Find clubs / members items already fixed in code); no new coordinator finding; no Not done rows; k60-states list unchanged for club (batch 13 #398-#430 closed in pass 94); OWNER GOAL P0/P1 scan of the post comment panel against MP `pages/club/detail` wxml:135-148
Merged `origin/ui/combined-r7` (clean).
| MP page | Native view | MP sections | Fix |
|---|---|---|---|
| `pages/club/detail` 帖文 inline comments (wxml:135-148; level B) | `App/ClubPostDiscussion.swift` `ClubPostDiscussionPanel`; catalog `club.community.user` (also post author `ClubPostAuthorProfile:51`, `ClubCommunityViews:1515`, `ClubDetailR8Mounts:516`) | ✓ comment rows (name · text), 举报 on others' comments (`UGCSafetyMenuButton`), error + 重试, empty 还没有评论，来抢沙发; 删除 and the 写评论 bar live in 查看完整评论 (`ClubCommunityCommentsView`, one tap) | **gap → fixed (P0 wrong text / P1 copy).** (1) A blank nickname read 社区用户 / "Community member"; MP uses 城瘾玩家 for comments, members and the leaderboard (wxml:137,297,326) → catalog value now 城瘾玩家 / "Chein player" (same words as the members list, pass 93), covering all four sites. (2) The failure line said 加载失败，请刷新 next to a 重试 button → new key `club.discussion.loadError` 评论加载失败 / "Couldn't load comments" (MP cy-error title). (3) Removed the extra 刷新 row under the comments (MP has none; reopening the panel and closing the full sheet already reload; failure keeps 重试), OWNER RULE 2 one refresh pattern. Ids unchanged; fragment pin `docs/community-media-templates/catalogs/ClubCommunity.xcstrings` updated to the same words |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS (page spinner 51).

## For other lanes
- mp-mine: sweep 620ee83b0 `d4-badges` (我的徽章, `ObjectBadgeWallView` / `App/PlayRewardBadgeViews.swift:81`) still shows a toolbar ↻ refresh; the club pages use pull-to-refresh only (OWNER RULE 2, one pattern).
- mp-home / coordinator: `5e2a0a57f` (17:23) made design fixtures run without `AppSession`; the three fixtures that quit in the 18:15 sweep (d4-badges, d4-stamps/e2-stamp-album, e4-tickets) all touch that path, but no earlier clean sweep covered them, so this is a lead, not a cause. Please attach the simulator crash log to the next sweep so the owning lane can fix the exact line.
- ~~en-layout / fixtures: `D4Fixtures.swift:108-109` channel categories~~ fixed in pass 12.
- ~~mp-mine / mp-roam: d4-badges and d4-stamps~~ (badges fixed in pass 14; stamps fixed by mp-roam): d4-badges and d4-stamps (same readers as e5b-badge-wall / e2-stamp-album) still show English data in zh-Hans: `App/ProfileFixtureSupport.swift:50-52` (Fixture city medal, Synthetic unlock condition) and the `RoamExperienceFixtureReader` stamp names. `RoamBadgeWallFlowTests` pins "Fixture city medal" in English, so use a design-only flag like `ClubFixtureReader.designCopy`.

## Pass 96: no new sweep (latest still 8b103a0d8); no new coordinator finding; no Not done rows; k60-states list unchanged for club (ends #432; #352–#357 #360 re-checked in code: skeleton + `RouteUnavailableState` in place); k60 batch 14 "`Club*` ops sections" scan for bare in-section loaders (P42)

| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/roles` 分配固定角色 member/role pickers (level C) | `App/ClubRoleAssignmentPicker.swift:127` | Unchanged | **Fixed (P42).** Bare `ProgressView("club.loading")` → `CYSkeleton(variant: .row, label: "club.loading")`; id `club.rolePicker.loading` kept |
| `pages/club/series` 系列活动负责人 (level C) | `App/ClubSeriesLeadPicker.swift:101` | Unchanged | **Fixed (P42).** Same change; id `club.seriesLead.loading` kept |
| `pages/club/series` 场次列表 (level C) | `App/ClubSeriesOccurrenceBrowser.swift:264` | Unchanged (场次 rows; 刷新/重试 button already present) | **Fixed (P42).** List loader → `.row` skeleton; id `club.occurrences.loading` kept |
| `pages/club/members` 入会申请 / 成员 detail (level C) | `App/ClubManagementView.swift:210` | Unchanged | **Fixed (P42).** Form loader → `.row` skeleton on a clear row, shown only on the first read (`snapshot == nil`, same rule as the list at `:80`); a refresh no longer pushes a spinner row above the request detail (actions stay disabled while loading). Id kept |

## Pass 97: no new sweep (latest still 8b103a0d8); no new coordinator finding; no Not done rows; k60-states batch 14 row #470 `→ club` (low: first read in the series / role recovery sections)
Merged `origin/ui/combined-r7` (clean).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/series` create form · 原创建结果 recovery (level C) — k60 #470 | `App/ClubSeriesOriginalResultSection.swift:39` (in `ClubGovernanceCommandForm` `Form`) | Unchanged | **Fixed (P42).** Bare, unlabelled `ProgressView()` → `CYSkeleton(.row)` on a clear row with new words `seriesOriginal.loading` 正在核对原请求… / "Checking the original request…" (en + zh-Hans) |
| `pages/club/roles` 角色分配记录 / 撤销记录 (level C) — k60 #470 | `App/ClubRoleAssignmentRecoverySection.swift:24`, `App/ClubRoleRevocationRecoverySection.swift:24` (in `ClubGovernanceViews` `List`) | Unchanged | **Fixed (P42).** Labelled spinner → `CYSkeleton(.row)` with the same `roleAssign.loading` / `roleRevoke.loading` words on a clear row |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS (page spinner 50).

## Pass 98: no new sweep (latest still 8b103a0d8); no new coordinator finding; no Not done rows; k60-states list unchanged for club (ends #470, closed in pass 97); batch 15 "`Club*` ops sections" re-scan (P42)
Merged `origin/ui/combined-r7` (one conflict in `mp-states-r3.md`, another lane's receipt: kept both rows).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/manage` 入会欢迎语 · 保存记录 (level C) | `App/ClubWelcomeNoteEditor.swift:180` (`ClubWelcomeNoteOriginalHistory` form) | Unchanged (note, rows, 刷新) | **Fixed (P42).** Every read clears the rows first, so the labelled `ProgressView` was always a first-read page loader → `CYSkeleton(.row, labelText:)` with the same words on a clear row |
| Scan, no change | `ClubEnrollmentView:103` (refresh over a loaded roster, MP wxml:18), `ClubReadScreen:113` (tab 正在更新 capsule), `ClubOperationsViews:582` (submit status), `ClubActionPanel`, `ClubOwnerRefundPanel` (in-action busy) | — | Kept: these are refresh / in-flight indicators over loaded content, not first-read loaders |
Gates: generate OK, scaffold PASS, a11y 0 new, ratchet 46/46 new 0, design consistency PASS (page spinner 50).

## Pass 99: no new sweep (latest still 8b103a0d8); no new coordinator finding; no Not done rows; k60-states list unchanged for club (ends #470); K50 pages without a row, first: `pages/club/group-code` (spec `docs/mp-pages/pages/club/group-code/index.md`)
Merged `origin/ui/combined-r7` (clean).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| K50 `pages/club/group-code` 选择场次 / 暂无可带队的场次 / 缺少路线或场次信息 / 当前身份不能出码 + 进入俱乐部管理 (level C) | `App/ClubKit/ClubGroupCodeSessionStep.swift`, `App/MPGap/Club/ClubGapRound4Views.swift` `ClubGapGroupCodeSessionPickerView` | ✓ all MP states (selecting, empty, invalid, no-permission, code sheet 活动核验团码 → code → name → 保存到相册) and both navigation exits (`goManage` → detail tab=manage) | **gap → fixed (P0, Chinese in English UI).** The picker title used `cyPageTitle(verbatim: "选择场次")`, the empty state `ContentUnavailableView(String)` and the invalid / no-permission / 进入俱乐部管理 labels `LocalizedStringKey("<Chinese literal>")`, which have no catalog entry, so English showed Chinese. Now catalog keys `gap.club.groupCode.select` / `.empty` / `.invalid` / `.enterManage`, `club.gov.groupCode.noPermission`. en values aligned with the rest of the app: "Choose a session", "No sessions you can lead" |
| `components/cy/fe-reference-range` (club settlement 参考结算 date range; level C) | `App/MPGap/Club/ClubGapRound4Views.swift` `ClubGapFEReferenceRangeBar` (mounted by `ClubFEReferenceSettlementHost:103`) | Unchanged (开始/结束日期, 清除, 导出) | **Fixed (P0, Chinese in English UI).** Labels were verbatim `ClubRound4Copy` strings (开始日期 / 结束日期 / 清除 / 导出 / 未设置) → keys `gap.club.settlement.rangeStart/.rangeEnd/.rangeUnset` (new, en + zh-Hans) and the existing `.rangeClear/.rangeExport` |
| Scan, not changed | `App/MPGap/Club/ClubGapManageExtensions.swift` `ClubGapCoopPoolSection` (verbatim `ClubCoopPoolCopy`) | — | **deferred-merchant**: mounted only under `PlayerLaunch.merchantCenterEnabled` (`ClubDetailR8Mounts:238`); `ClubGapApplyCertImagesSection` has inline Chinese but is not mounted anywhere |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS (page spinner 50).

## Pass 100: no new sweep (latest still 8b103a0d8); no new coordinator finding; no Not done rows; k60-states list unchanged for club (ends #470); K50 page without any row: `pages/club/create` (spec `docs/mp-pages/pages/club/create/index.md`)
Merged `origin/ui/combined-r7` (clean).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| K50 `pages/club/create` 开场屏 → 步骤1 类型 → 步骤2 方向 (≤3) → 步骤3 资料 (名称 / Logo / 封面 16:9 / 简介) → 步骤4 城市 + 关键词 + 风格 → 底部 CTA (level C) | `App/ClubOperationsViews.swift` `ClubOperationsWorkspaceView` (target `.create`) + `ClubOperationsProfileForm.steppedCreateSections`, `ClubProfileMediaSection`, `ClubKit/ClubCreateKit.swift` `ClubCreateCityRow` | ✓ every MP section in order; states ✓ 正在确认创建资格, 创建资格未确认 + 重新检查 / 返回上一页, 登录后创建俱乐部, 请先成为俱乐部主理人 (→ apply, auto-open = MP redirect), 已达创建上限 + 管理我的俱乐部, 创建没有完成 + 去改名称, name / type / city field errors; n / 4 in the bar; 下一步 pinned bottom bar | **gap → fixed (P42).** The first create check (no snapshot yet) was a bare centred `ProgressView` → `CYSkeleton(.formSection, label: "club.ops.create.checking")` on a clear row (same words, same id `club.ops.loading`); re-checks over a loaded page keep the small spinner |
| Scan, no change | `App/MPGap/Club/ClubGapRemainingViews.swift` `ClubGapActivityAndScanActions` (verbatim `ClubScanCopy` 邀约承接 / 扫码核销), `ClubGapEventOpsExtrasSection` empty CTA, `ClubGapReferenceSettlementView` (verbatim `FEReferenceSettlementCopy`) | — | **deferred-merchant / unreachable**: 邀约承接 only when `PlayerLaunch.merchantCenterEnabled && viewerDomain == .merchant` (`ClubDetailView:190`); the only extras mount passes `showsEmptyPublishCTA: false` (`ClubOpsEventView:138`); `ClubGapReferenceSettlementView` is not mounted (the host uses the catalog `PayoutReceiver` table) |

## Pass 101: no new sweep (latest still 8b103a0d8); no new coordinator finding; no Not done rows; k60-states list unchanged for club (ends #470); K50 pages without a dedicated K50 row: `pages/club/roles`, `pages/club/topic-story`
Merged `origin/ui/combined-r7` (clean).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| K50 `pages/club/roles` 角色与权限 (loading skeleton → 链接已失效 / 当前身份不能管理角色 / 网络连接失败 / 角色管理暂时不可用 / 暂无成员 → 当前委派 (主理人 first, 撤销 inline) → 分配固定角色: 选择成员 → 角色 → 可见客户手机号 (EVENT_CHECKIN only) → 分配; level C) | `App/ClubGovernanceViews.swift` (`.roles`), `App/ClubOpsGovernanceSections.swift` `ClubOpsRoleSection`, `App/ClubGovernanceCommandForm.swift` (`.assignRole`), `App/ClubRoleAssignmentPicker.swift` | ✓ every state and section (passes 1, 64, 97 rows) | **gap → fixed (MP order).** The 可见客户手机号 switch rendered at the end of the form with the other generic flags, while its explanation footnote sat above it under the role picker. Now the switch is the row right after 角色 (MP wxml:60-64) with the footnote under it; it is excluded from the generic flag rows for `.assignRole` only. Same key `club.gov.field.customerPhoneVisible` / id `club.gov.input.customerPhoneVisible` |
| K50 `pages/club/topic-story` 剧情与玩法 (链接已失效 → 路线 timeline → 章节 chip → 本章剧情 → 本章玩法 → 查看答案 sheet; level C) | `App/ClubStoryViews.swift`, `App/ClubGovernanceViews.swift` story + answer sheet | ✓ (passes 3, 72, 82 rows) | **done.** Scan for Chinese in English: only the zh-gated 第N章 ordinal (en uses `club.story.chapter %lld`); no change |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS (page spinner 47).

## Pass 102: no new sweep (latest still 8b103a0d8); no new coordinator finding; no Not done rows; k60-states list unchanged for club (ends #470); every `pages/club/*` and `pages/talent/*` MP page has a row (club/edit, governance, customer-detail, settlement, detail covered by non-K50 rows); OWNER GOAL P2 scan of the design-consistency `page spinner` list for club files
Merged `origin/ui/combined-r7` (clean).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/settlement` 直接到账记录 first read (club scope; level C) | `App/ClubPayoutReceiverView.swift:483` (direct ledger section) | Unchanged (ledger rows, 加载失败 + 重试, count header, footer) | **Fixed (P42).** `CYLoadingState()` was a bare first-read page loader inside a List section → `CYSkeleton(.row, label: "wallet.loading")` on a clear row, same words as the payout page loader at :75 |
| Scan, not changed | `ChannelRedeemSheet:63`, `NativeChannel*` page spinners | — | Outside `pages/club/*` (channel / IM pages): left to mp-states / ds-consistency |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS (page spinner 46).

## Pass 103: no new sweep (latest still 8b103a0d8); no new coordinator finding; no Not done rows; k60-states batch 17 `→ club` hand-offs #550, #564
Merged `origin/ui/combined-r7` (clean).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| 俱乐部运营 页面失败 — k60-states #550 (level C) | `App/ClubOpsJoinNotifyViews.swift:118` | Unchanged (failure title, reason, 返回 or 重试) | **Fixed (copy).** The 返回 button used inline `locale.pick("返回", "Back")` → catalog `Text("action.back")` (返回 / Back); unused `locale` environment removed |
| `pages/club/group-code` 选择场次 empty — k60-states #564 (level C) | `App/MPGap/Club/ClubGapRound4Views.swift:192` `ClubGapGroupCodeSessionPickerView` | ✓ 选择场次 title, session rows, 暂无可带队的场次, 缺少路线或场次信息 + 进入俱乐部管理, 当前身份不能出码 + 进入俱乐部管理 | **Fixed (P41).** The empty state had no next step while invalid / no-permission offer 进入俱乐部管理; empty now carries the same `.bordered` 进入俱乐部管理 action (MP `goManage` → club management), same key `gap.club.groupCode.enterManage` |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS (page spinner 19).

## Pass 104: no new sweep (latest still 8b103a0d8); no new coordinator finding; no Not done rows; k60-states list unchanged for club (ends #564, closed in pass 103); OWNER GOAL P0/P1 scan (raw codes shown as text, dead controls, hard-coded Chinese) of club files
Merged `origin/ui/combined-r7` (clean).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/event-ops` 本场名册 候补 tab member meta (wxml:99 `dl.waitlist(item.state)`; `utils/wxs/display-label.wxs` WAITLIST; level C) | `App/ClubOpsEventInlineRoster.swift:54` (hub inline roster), `App/ClubRosterBucketContent.swift:60` (full roster page) | Unchanged (name, waitlist state or phone, call, 标记到场 / 更正未到) | **Fixed (P0, raw code as text).** Both rosters printed the server state verbatim (`WAITING`, `OFFERED`, `CLAIMED`) in both languages. New `ClubRosterWaitlistLabel` maps them like the MP: 候补排队中 / On the waitlist, 名额已发放，待支付 / Spot offered, awaiting payment, 已生成报名订单 / Registration order created; any other state → 候补中 / Waitlisted (MP fallback). 4 new keys in `ClubOpsEvent.xcstrings` |
| Scan, no change | disabled `Button {}` in `ClubActionPanel:339` (等待主理人审核), `ClubGovernanceViews:2396` (reviewing), `ClubRosterBucketContent:66` (更正 closed + reason line); `—` fallbacks for unknown names/counts | — | MP-mirrored disabled states with their reason shown; em dash only for unknown values with VoiceOver labels. No hard-coded Chinese literals outside `locale.pick`/fixtures |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 105: no new sweep (latest still 8b103a0d8); no new coordinator finding; no Not done rows; k60-states list unchanged for club (ends #564); open `→ mp-club` hand-offs from `ds-consistency-r3.md` (lines 3372, 3494)
Merged `origin/ui/combined-r7` (clean).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/topic-detail` director ops confirm (level C) | `App/ClubTopicGenericOpsSheet.swift:49` | Unchanged (fields, ledger, confirm alert with irreversible / apply notice + reason) | **Fixed (en grammar / OWNER RULE 2 copy).** The alert title was `Text("确认" / "Confirm: ") + Text(actionTitle)` (concatenated localized fragments) and its button 确认提交 repeated 确认. Title is now the action name alone; button `club.topic.genericOps.confirmSubmit` 确认 / "Confirm" (the system alert pattern: question-free title + one confirm verb). Unused key `club.topic.genericOps.confirmTitle` removed from the catalog |
| `pages/club/channel` list failure (level C) | `App/ClubChannelMessagingView.swift:1347` `ClubChannelMessagingHostView` | Unchanged (skeleton → failure + reason + 重试) | **Fixed (one failure wording).** 暂时无法加载频道 → 频道加载失败, the same words as `d7.channelManage.loadFailed` on the channel management page; en unchanged "Couldn't load channels" |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 106: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00, Core-test notes only); no Not done rows; k60-states list unchanged for club (ends #564); ds-consistency `→ mp-club` items closed in pass 105
Merged `origin/ui/combined-r7` (only club change: `ClubDirectLedgerSection` loader label `wallet.loading`, checked: the ledger load never sets `.empty`, so the skeleton always resolves).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| OWNER GOAL P0/P1 scan, all `App/Club*.swift` + `App/MPGap/Club/*` (146 files) | — | — | **No change needed.** No `.font(.system(size:))` / tracking; no bare Chinese `Text` literals without catalog en (`凭证图片 %lld`, `删除凭证图片 %lld`, `添加资质 / 案例图片…` all have en; that section is unmounted); no empty non-cancel button actions; `try!` / `[0]` sites all guarded; `ClubReadSkeleton` placeholder words are redacted and hidden from VoiceOver; every literal dotted key resolves in its table (`payoutAccount.title` etc. in `PayoutReceiver`) |
| `pages/club/components/cy/club-topic-end-confirm` (title 结束主题, 结束并退款 / 再想想, topic name as first body line, manualOrders shown) | `App/ClubGovernanceCommandForm.swift` `.endTopic` (review → confirm, `endTopicResultText`) | ✓ (pass 29 row) | Already present |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 107: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00); no Not done rows; k60-states open club hand-offs #550 / #564 re-checked in code (fixed in pass 103: `action.back`, group-code empty → 进入管理); OWNER GOAL P0 scan: integers shown through `%lld` keys
Merged `origin/ui/combined-r7` (clean).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/topic-detail` 场次 fallback, `pages/club/event-ops` 系列 row, `pages/club/governance` 封禁 / 角色 member fallback (level C) | `App/ClubGovernanceViews.swift:1630,2025,2304,2491`, `App/ClubOpsEventView.swift:400,408,409`, `App/ClubOpsGovernanceSections.swift:21` | Unchanged | **Fixed (P0, wrong number).** IDs went into `Text("key \(Int)")`, and SwiftUI formats an `Int` interpolation with the locale's grouping separator, so session / topic / series / member IDs ≥ 1000 read "场次 12,345", "Member #1,204". Each now interpolates `id.description` (plain digits); keys `club.gov.eventID`, `clubOpsEvent.series.topicID`, `clubOpsEvent.series.seriesID`, `clubOpsGov.memberNumber` move from `%lld` to `%@` (same en / zh-Hans values). Contract pin `test_club_ops_governance.py` updated (memberNumber is now a string argument; reason: grouping separator in IDs); `ClubGovernanceLocalizations.fragment.json` + `tools/build_club_governance_catalog.py` eventID row follow the catalog |
| `pages/club/detail` 发帖 local image picker / preview (level B) | `App/ClubPostImagePicker.swift:379,483` | Unchanged | **Fixed (P0, wrong number).** Pixel size `Text("\(w)×\(h)")` showed "4,032×3,024" and was looked up as a catalog key; now `Text(verbatim:)` ("4032×3024"); the VoiceOver label is unchanged |
| k60-contracts-c note: channel directory asks `with_unread=1` but the decoder has no unread field | `Core/NativeChannelManagementService.swift:265` | — | **Waiting on backend owner** (no MP page, spec or `docs/port` names the field; no invented API). Channel list shows no unread dots until the field name is confirmed |
| Scan, no change | club catalogs (24 `Club*` tables + `club*` keys elsewhere) | — | Every key has en + zh-Hans; no en value contains Chinese. Character counters (`n/300`, `n / 200`) left as they are (the MP itself mixes both) |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 108: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00); no Not done rows; k60-states list unchanged for club (ends #564); OWNER GOAL P0 scan continued: remaining IDs shown through `%lld` keys
Merged `origin/ui/combined-r7` (other lanes' receipts taken from combined; club changes checked: `ClubReadScreen` refresh capsule now labelled 正在更新… (`club.read.updating` in catalog), `ClubHostNodeAnswer` gains `hints` / `feedbackText`, already rendered by `ClubNodeAnswerContent`).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/event-ops` 本场名册 member meta, `pages/club/series-edit` 默认带队人 picker (level C) | `App/ClubRosterBucketContent.swift:55`, `App/ClubSeriesLeadPicker.swift:175` | Unchanged | **Fixed (P0, wrong number).** Member IDs ≥ 1000 read "用户 1,204" / "Member 1,204" (grouping separator from the `Int` interpolation). Now `member.id.description`; key `club.memberNumber` `%lld` → `%@` (same en / zh-Hans values) |
| `pages/club/topic-detail` director 通用操作 teams line (level C) | `App/ClubTopicDirectorOpsSections.swift:161` | Unchanged | **Fixed (P0, wrong number).** Same for team IDs ("队伍 1,005"); key `club.topic.genericOps.team` `%lld` → `%@`, `id.description` |
| Scan, no change | `ClubRoleHistoryCopy.member` (already `String(id)` / `%@`), generic-ops ledger lines (`String.init` / `%@`) | — | Already plain digits |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 109: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00); Not done rows unchanged (重复方式 inline form, `/api/club/name-check`); OWNER GOAL P0 scan: raw server dates shown as text
Merged `origin/ui/combined-r7` (conflicts only in other lanes' receipts: took combined's).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/enroll` 团摘要 报名截止 (level C) | `App/ClubEnrollmentView.swift:381` | Unchanged (已付款, 可退款, 报名截止, per-session money) | **Fixed (P0, wrong format).** The deadline printed the server civil text verbatim (`2026-10-10 12:30`) in both languages. Now `LocaleDisplay.civil(deadline, locale:)`, the same formatter the club activity rows use: zh keeps `2026-10-10 12:30`, en reads "Oct 10, 2026 at 12:30 PM" |
| `pages/club/topic-detail` 报名参与者 · 按参与日期 trend rows (level C) | `App/ClubParticipationTrendSection.swift:111` | Unchanged (date, 报名人数, error + 重试, empty) | **Fixed (P0, wrong format).** `participateDate` was shown raw (`2026-11-27`) in English; now `LocaleDisplay.civil` (en "Nov 27, 2026", zh unchanged; unparsable text stays as sent, so sparse/odd server dates are never dropped) |
| `pages/club/settlement` 个人资金 · 投诉期 可提现日期 (level C) | `App/ClubPersonalFundsStagesSection.swift:40` | Unchanged | **Fixed (P0, wrong format).** `availableDate` (`2026-10-08`) shown raw → `LocaleDisplay.civil` (en "Oct 8, 2026") |
| `pages/club/session-start` 选择主题 开始 / 结束日期 (level C) | `App/ClubSessionQuickStartView.swift:243,246` | Unchanged | **Fixed (P0, wrong format).** Raw server dates → `LocaleDisplay.civil` |
| `pages/club/terminal-session` 活动列表 date + VoiceOver label (level C) | `App/ClubTerminalSessionView.swift:353` `activityDate` | Unchanged | **Fixed (P0, wrong format).** Raw `startDate` → `LocaleDisplay.civil` (row text and spoken label share it) |
| Scan, no change | `ClubEditionsShareSection:78`, `ClubActivityListContent:142`, `ClubNextActivityCard:91`, `ClubManagedProjectsSection:35`, `ClubEnrollmentView:265` | — | Already locale-formatted (`LocaleDisplay.civil` / `ClubR4Date.day`). Kept raw on purpose: `ClubContextualViews:76` / `ClubInvitationFeedbackView:418` (labelled 服务器时间, the exact server value), `ClubTopicDetailRows:46` (server `timeText` display string) |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 110: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00); no Not done rows (the two rows pass 109 carried were already closed: 重复方式 in pass 48, name-check in pass 49); k60-states list unchanged for club (ends #564); OWNER GOAL P0 scan: English count text that reads wrong at 1
Merged `origin/ui/combined-r7` (conflicts only in other lanes' receipts: took combined's; no club file changed).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/customers/index` 客户行 待核销 N 张 / 核销 N 次 (level C) | `App/ClubOpsCustomerViews.swift:196-200`; catalog `ClubOpsCustomer` | Unchanged | **Fixed (P0, wrong text in en).** "1 tickets awaiting check-in" / "Checked in 1 times" → "Awaiting check-in: 1" / "Check-ins: 1" (with the topic and last-day variants); zh unchanged; `docs/release/ui-strings-pages-club-customers-index.json` mirrors it |
| `pages/club/event-ops` 场次 已退款 N 单 + 本场名册 · N 人 (level C) | `App/ClubOpsEventView.swift:145,525`, `App/ClubRosterBucketContent.swift:30`; catalog `ClubOpsEvent` | Unchanged | **Fixed (P0, wrong text in en).** "1 orders refunded" → "Refunded orders: 1"; "roster · 1 people" → "roster · 1" |
| `pages/club/detail` 管理 · 客户 count, `pages/club/notify` 受众 N 人 (level C) | `App/ClubDetailR8Mounts.swift:56`, `App/ClubOpsNotifySections.swift:11,57` | Unchanged | **Fixed (P0, wrong text in en).** "1 people" → the bare number next to its label (查看客户 / audience row), zh keeps N 人 |
| Scan, no change | `club.memberCount` (already singular key in `ClubMemberCountLocalization`), `club.calendar.dayCount` (plural variants), `clubOpsGov.days` (7 / 30 / 90 only), `club.calendar.day` (unused) | — | Reworded rather than plural variants: the club contract checks read `en.stringUnit` directly |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet new 0, design consistency PASS; club contract checks (member count, ops customer / event / governance / join-notify) OK.

## Pass 111: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00); no Not done rows; no open `→ mp-club` hand-offs (mp-nav / mp-roam pointers closed in passes 87 / 91, ds-consistency in 105); OWNER GOAL P0 scan continued: raw server dates on the governance pages
Merged `origin/ui/combined-r7` (conflicts only in other lanes' receipts: took combined's; no club file changed).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/governance` 封禁记录 row line, 封禁申诉 current ban, 申诉/举报记录 提交于 (level C) | `App/ClubOpsGovernanceSections.swift` `ClubOpsGovernanceCopy.time` / `.expiry` / `.banLine` (`ClubOpsBanSection`, `ClubOpsCaseSection`) | Unchanged (来源 · 时间 · 至… [· 仅平台可解封], reason, note) | **Fixed (P0, wrong format in en).** The ban time, 至 expiry and 提交于 time printed the server wall clock verbatim ("Submitted 2026-10-01 09:00", "Until 2026-10-31 09:00") in English. Now `LocaleDisplay.civil` (en "Oct 1, 2026 at 9:00 AM"; zh keeps `2026-10-01 09:00`, seconds dropped as the MP does); the views read `@Environment(\.locale)` |
| `pages/club/roles` delegated role ` · 至 MM-DD` (level C) | same file, `ClubOpsRoleSection.summary` | Unchanged | **Fixed (P0, wrong format in en).** "· until 10-31" → "· until Oct 31" via `LocaleDisplay.monthDay(month:day:)`; zh keeps the MP `至 10-31`; an unparsable value stays as sent |
| `pages/club/topic-detail` 调整开场时间 confirm (level C) | `App/ClubContextualViews.swift` `ClubOpsTimeView` alert message | Unchanged (date picker, 服务器时间 readback, confirm → save) | **Fixed (P0, wrong format).** The confirm alert body printed the request text with seconds (`2026-10-01 09:00:00`) in both languages. Now `LocaleDisplay.civil` (zh `2026-10-01 09:00`, en "Oct 1, 2026 at 9:00 AM"); the 服务器时间 readback row stays the exact server value on purpose (pass 109) |
| Scan, no change | `ClubManagedProjectsSection:278` (`startLabel(locale:)`), `ClubComponents:297` (caller-formatted), `ClubTopicDetailRows:46` (server display string), `ClubInvitationFeedbackView:418` (服务器时间) | — | Already locale-formatted or deliberately exact |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 112: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00); no Not done rows; no open `→ mp-club` hand-offs; OWNER GOAL P0 scan: raw server codes shown as text
Merged `origin/ui/combined-r7` (conflicts only in other lanes' receipts: took combined's; club changes checked: `E3FollowButton` state icons now hidden from VoiceOver, `ClubPublicRoster` catalog wording).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/terminal-session` 场次状态 row (level C) | `App/ClubTerminalSessionView.swift:302` | Unchanged (活动列表, 状态, 查看结算) | **Fixed (P0, raw code shown).** The status row printed the server code verbatim ("FINISHED" / "CANCELLED" / "RUNNING") in both languages. Now the MP director `statusText` labels via `ClubGovernanceReadView.sessionStatusKey` (已结束 / Finished, 已取消 / Canceled, unknown → 状态待确认); colour and symbol switches read the code case-insensitively, like the director mount |
| Scan, no change | `ClubAccessAndSettlementSectionView:176` `[code] title`, `ClubAndTeamCoopGovernanceSectionView:228` invariants | — | Not reachable: neither view is referenced anywhere in `App/` (audit scaffolds, left for the ds/cleanup lane) |
| Scan, no change | `ClubStoryViews.duration` `1h 30min`, `ClubAIDesignView:73` minutes, `ClubDetailR8Mounts:627` leaderboard time | — | Match the MP (`topic-story` `durationText` prints `h` / `min` in zh too) or already localized (`clubR8.lb.*`) |
Gates: scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 113: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00); no Not done rows; no open `→ mp-club` hand-offs; OWNER GOAL P0 scan: text that ignores the in-app language switch
Merged `origin/ui/combined-r7` (conflicts only in other lanes' receipts: took combined's; no club file changed).
The in-app switcher (`LanguageSwitcher` → `AppLanguageRuntime.active`) changes the language without a restart, but `String(localized:)` with no locale resolves in the process language. So after switching 中文 → English (or back), these club strings stayed in the old language.
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/detail` 加入 / 申请 / 退出 confirmation (level B) | `App/ClubActionPanel.swift:177,182,189,447` | Unchanged (club name, question, consequences, confirm) | **Fixed (P0, wrong language).** Dialog title, confirm button and message now `appLocalized(…, locale: CYKitCopy(locale:).resourceLocale)`, the same lookup the state kit uses |
| `pages/club/checkin-detail` missing / not visible / load-failed state (level C) | `App/ClubCheckinRailView.swift:114` | Unchanged | **Fixed (P0, wrong language).** Same lookup; the en fallback now matches the catalog ("doesn't exist", "isn't visible") |
| `pages/club/governance` workspace row one-line descriptions (level C) | `App/ClubGovernanceViews.swift:1395,1403` | Unchanged | **Fixed (P0, wrong language).** `subline` returns the catalog key and the row resolves it with `Text(LocalizedStringKey:)`, which follows the environment locale |
| `pages/club/customers` 记录 status label (level C) | `App/ClubOpsCustomerViews.swift:404` | Unchanged | **Fixed (P0, wrong language).** `Text(LocalizedStringKey(…), tableName: "ClubOpsCustomer")` instead of a process-language `String(localized:)` |
| `pages/club/detail` 带队进度 collapsed summary 「带队进度 · 当前站」 (level B) | `App/ClubLeadProgressView.swift:238` | Unchanged | **Fixed (P0, wrong language).** The station name now resolves with the view's locale (`@Environment(\.locale)` added) |
| Scan, no change | other `Club*.swift` (no `NSLocalizedString` / `localizedString(forKey:)`; remaining `String(localized:)` calls all pass a locale) | — | — |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS; the 42 contract checks that read these files pass.

## Pass 114: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00); no Not done rows; no open `→ mp-club` hand-offs (k60-states #550 / #564 closed in pass 103); OWNER GOAL P0/P1 scans: missing catalog keys, catalog gaps, Release-visible fixture text, sheets without a way out
Merged `origin/ui/combined-r7` (conflicts only in mp-roam / mp-states receipts: took combined's; club change: `ClubHostCertImagesSection` header a11y label, key present).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/topic-detail` director 通用运营 form sheet (director.js `genericOpsSheet`, level C) | `App/ClubTopicDirectorOpsSections.swift` `sheet(_:)` | Unchanged (action title, fields, 取消 / 确认并提交) | **Fixed (P0, blank sheet + lost input).** The sheet body was `if let control`; a revision change re-reads control and a failed read set it to nil, so an open form went blank (only swipe-down left) and the typed draft was gone. MP keeps `genericOpsSheet` and its draft when `_genericControl` is cleared. The sheet now keeps the control it opened with (`editingControl`) until a fresh read arrives; a stale revision is still refused by the server and shown in the form |
| Scan, no change | all `Club*.swift` / `ClubKit/*.swift` literal keys in `Text` / `Button` / `Label` / `LocalizedStringKey` / `appLocalized` (interpolations normalised to `%@` / `%lld`) | — | Every key in a catalog; dynamic families (`club.topic.genericOps.status/authority/action.*`) cover every code the views can produce |
| Scan, no change | `club*` / `clubR8*` / `clubSettlement*` catalog entries | — | none missing en or zh-Hans, no ASCII-only zh value, no CJK in en |
| Scan, no change | fixture / 示例 / test strings in club files | — | all inside `#if DEBUG` (`ClubCommunityFixture`, `ClubCheckinPreview`, governance fixture host, discussion probe) |
| Scan, no change | `.sheet` / `.fullScreenCover` in club files | — | apply form, director team sheet and generic ops sheet each have a cancellation toolbar item |

## Pass 115: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00); no Not done rows; no open `→ mp-club` hand-offs (ds-consistency's `ClubChannelMessagingView` 频道加载失败 already in code); OWNER GOAL P0 scan: loading flags that never clear, dead buttons
Merged `origin/ui/combined-r7` (conflicts only in other lanes' receipts: took combined's).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/edit` 编辑资料 sheet after the app goes to the background (level C) | `App/ClubOperationsViews.swift` `ClubOperationsWorkspaceView` (scenePhase handler, retry row), new `ClubOperationsVisitClosedRow`; catalog `club.ops.visitClosed`, `club.ops.visitClosed.reopen` | Unchanged | **Fixed (P0, dead control + endless skeleton).** Leaving the app retires the profile-draft visit on purpose (draft kept on device; a retired visit never reads or writes again, `ClubProfileDraftVisitTests`). Afterwards the sheet showed 重试, which called `load()` and returned at the visit guard: a button that did nothing. If the first read was still running, `loading` stayed true, so the skeleton never ended and no button showed. Now the background path clears `loading`, and a retired visit shows one line (「离开应用后，这个表单已关闭…」 / "You left the app, so this form was closed…") with a prominent 关闭 that dismisses; reopening 编辑资料 restores the kept draft. Test `Tests/ContractChecks/test_club_operations_visit_closed.py` |
| Scan, no change | every `x = true` busy/loading flag in `Club*.swift` / `ClubKit` without a reset within 40 lines | — | Remaining hits reset in a shared finish helper (`performFinishReadBack`, `ClubPostImagePicker` upload finish) |
| Scan, no change | `E3PostCard` like button toggles only local state | — | DEBUG design fixture only (`DesignFixtures/E3Fixtures.swift`); not reachable in Release |

## Pass 116: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00); no Not done rows; no open `→ mp-club` hand-offs; OWNER GOAL P0/P1 scan: dead ends into the club page, "not in this version" copy
Merged `origin/ui/combined-r7` (conflicts: mp-roam / mp-states receipts → took combined's; `Localizable.xcstrings` → combined's file plus this lane's two `club.ops.visitClosed*` keys).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/detail` opened from a members-only event (`pages/activity/baoming` `goGateClub`, js:895-904: "joining the club is the only way to unlock registration") (level B) | `App/ActivityDetailView.swift` `requiredClubDestination` (one composition line; the club page is this lane's) | Club detail unchanged (hero, tabs, 加入 / 申请, posts) | **Fixed (P0 dead end + P1 copy).** 「查看所属俱乐部」 opened `CoopRelationClubProfileHost`, a read-only profile with no action coordinator and no community: no 加入 / 申请 button, and the 帖子 tab said 「当前版本暂不可查看俱乐部帖子」. The player could not do the one thing the gate asks. It now opens the same `ClubDetailView` as search / deep links (session action coordinator, management, community, public roster), still fenced by the selection, signed-in account and both identities (stale → 「活动访问状态已变化」). Coming back to the event re-reads the gate (MP `onShow`), so 报名 unlocks after joining. `CoopRelationClubProfileHost` stays for the cooperation flow. Test `Tests/ContractChecks/test_activity_required_club_joinable.py` |
| Scan, no change | other `ClubDetailView(` call sites in Release | — | all pass `community: session.clubCommunityContext` (non-optional), so `club.detail.posts.unavailable` only shows for the cooperation read-only profile |
| Scan, no change | `Club*.swift` fixed widths (`E3LocationCard` / `E3VoiceCard` / `E3VideoCard` 240 pt) | — | DEBUG design fixtures only |
| Scan, no change | `Club*.swift` date formatters | — | all take the view locale and a fixed calendar / time zone |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 117: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00); no Not done rows; no open `→ mp-club` hand-offs (k60-states #550 / #564 closed in pass 103); OWNER GOAL P0 scan: destructive club actions that skip the MP confirmation
Merged `origin/ui/combined-r7` (already up to date).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/governance` banMember / unbanMember (js:440-520: 确认封禁 modal with the consequence line and a required 封禁原因; 解除封禁 modal with optional 复核说明), member removal (`pages/club/detail` js:3398) (level C) | `App/ClubChannelMessagingView.swift` `ClubChannelMemberRosterSheet` swipe actions + new `ChannelRosterModerationPrompts` | Unchanged (members by role, swipe 举报 / 拉黑 / 移除 / 封禁, 封禁名单 with 解除封禁) | **Fixed (P0, irreversible action on one tap).** In the channel 成员与身份组 sheet, one swipe tap on 封禁 called `POST /api/club/governance/ban` at once, which also ends the membership, with a canned reason the admin never wrote; 移除 removed the member with no question; 解除封禁 sent the English text "Unbanned by club admin" as the review note in both languages. Now 移除 asks first (consequence line, 取消 / 移出); 封禁 shows the MP copy 「封禁后对方立即失去成员身份与群聊入口；解封只恢复申请资格…」 with a required reason field, and 确认封禁 stays disabled until a reason is typed (MP `validate`); 解除封禁 asks with an optional 复核说明 that is sent as typed. Same native pattern as the club members list's consequence confirm. Prompts live in a small `ViewModifier` (compile rule 03:50). Test `Tests/ContractChecks/test_club_channel_roster_moderation_confirm.py` |
| Scan, no change | other `role: .destructive` buttons in `Club*.swift` / `ClubKit` | — | management join-review, event-ops cancel, director end, payout unbind, refund, draft discards each sit behind an alert / confirmation dialog / consequence sheet; `ClubWelcomeNoteEditor` 清空文本 and image / material remove are local edits before save |
| `pages/club/detail` channel chat context menus (level B) | `App/ClubChannelMessagingView.swift` message menu `onReportMessage` / `onBlockAuthor` / `onDeleteMessage` (:612-646), channel-row 举报该频道 (:533) | — | **Not done (next pass).** These act on the first tap: 撤回 / 管理员删除 is irreversible with no confirm, and the report paths send English `reason` / `detail` text ("Objectionable content", "Reported channel #…") with no reason choice, while the toolbar 举报当前频道 already offers the reason dialog. Next pass: confirm delete/recall; route both reports through the same reason choice |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 118: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00); Not done row from pass 117 (channel chat context menus); no open `→ mp-club` hand-offs
Merged `origin/ui/combined-r7` (clean).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/detail` channel chat context menus (MP `onReportPost` / `onReportComment` js:1857 / 2925: 确认举报？平台将尽快处理。; deletes behind a confirm) (level B) | `App/ClubChannelMessagingView.swift` new `ChannelMessageModerationPrompts` (message 举报 / 拉黑 / 撤回·删除), channel-row 举报该频道, toolbar report dialog | Unchanged (menu items, order) | **Fixed (P0, irreversible first-tap action + P1 English report text).** 撤回 / 管理员删除 now asks first ("频道里的所有人都将看不到这条消息，此操作无法撤销"); 拉黑 asks "拉黑 {name}？"; 举报该消息 offers the three reasons (垃圾广告或诈骗 / 骚扰或辱骂 / 违法或令人反感的内容) with the MP line, and sends the Chinese label instead of "Objectionable content". The channel-row 举报该频道 now opens the same reason dialog for that row's channel (not the open one) instead of sending "Reported channel #…"; the channel report `detail` strings are Chinese too |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 119: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00); no Not done rows; open `→ club` hand-offs from k60-states (#750, #716, #689)
Merged `origin/ui/combined-r7` (clean; adds Core test `K60ClubJoinCoopContractTests`, no club view change).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/apply` step 4 资质 / 案例图 (wxml:149-152) signed out (level C) | `App/ClubHostCertImagesSection.swift` | Unchanged (photo list, add, failed footer) | **Fixed (k60-states #689, F21 dead end).** With no uploader the footer said 登录后可以添加图片 above a disabled 添加 row and nothing to tap. The add row is now a 登录 / Sign in button (`rootSignIn.signedOutAction`, opens the sign-in sheet over the form; no button when the host has neither sheet nor tabs) |
| `pages/club/detail` channel chat · 查看附件 when the source is gone (level B) | `App/NativeChannelMessageAttachmentView.swift` | Unchanged | **Fixed (k60-states #716, F11 dead end).** Bare `ContentUnavailableView` → `RouteUnavailableState(identifier: "ncm47.attachment.unavailable", title: 此附件暂时无法打开。)`, which adds 返回 / Back when pushed |
| `pages/club/detail` channel composer · 提及成员 (level C) | `App/NativeChannelMentionEntry.swift` | Unchanged (成员 / 身份组 / @所有人, 应用, 清除) | **Fixed (k60-states #750).** First read showed a bare `ProgressView()`: now `CYSkeleton(variant: .row)` with a clear row background, only while nothing is loaded yet (load-more keeps `CYLoadMoreRow`'s spinner). The stale-context state (暂时无法提及成员) was a bare `ContentUnavailableView`: now `RouteUnavailableState` with 返回 |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS; `test_club_host_application_materials` OK.

## Pass 120: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00); no Not done rows; open `→ club` hand-off from k60-states #638 (still listed open at the batch-26 re-check)
Merged `origin/ui/combined-r7` (clean; mp-nav chat coupon card, no club view change).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/topic-detail` 报名参与者 filtered empty (wxml:594 `cy-empty`, level C) | `App/ClubTopicDetailRows.swift` `ClubTopicCustomersEmpty`, `App/ClubGovernanceViews.swift` (`.topicCustomers`) | Unchanged (sold / pending / verified facts, sessions, rows, 还没有人报名 / 这一档还没有人) | **Fixed (k60-states #638, P41).** With a status filter on and no rows the state said 换个筛选试试 with nothing to tap. It now carries a `.bordered` 清除筛选 / Clear filter that sets the filter back to 全部 (`.controlSize(.large)`, the state-action size; the picker's `onChange` re-reads). New key `club.topic.customers.clearFilter` (en + zh-Hans) |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 121: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00); no Not done rows; new `→ club` hand-offs from k60-states batch 26 (#850, #851)
Merged `origin/ui/combined-r7` (clean; Core contract tests and other lanes' receipts, no club view change).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/create` 创建资格 current-record section (level C) | `App/ClubCreateCurrentRecordSection.swift` | Unchanged (count row + "do not resubmit" note) | **Fixed (k60-states #850, copy).** The label and note were inline `locale … == "zh" ? … : …` strings; now catalog keys `r1club.create.currentRecord.label` / `.note` (en + zh-Hans) through `clubR1(_, locale)`, same words, same identifier |
| `pages/club/create` 步骤4 城市 + 选择城市 sheet (level C) | `App/ClubKit/ClubCreateKit.swift` `ClubCreateCityCatalog`, `ClubCreateCityRow`, `ClubCreateCityPicker` | Unchanged (当前定位, 热门城市, search, typed-city fallback) | **Fixed (k60-states #851).** The hot-city list read Chinese in English (上海 / 北京 …): rows and the chosen value now show `displayName` from the catalog (`r1club.create.city.name.*`: Shanghai, Beijing … / 上海, 北京 …) while the stored value sent to the backend stays the Chinese name; search also matches the English name ("hang" → Hangzhou). Missing-city tint `Color.red` → `CYColor.dangerText`, same as `ClubR1FieldError`. Keys added to `tools/build_design_r1_localizations.py` (catalog regenerated). Unit test `testCityPickerShowsHotCitiesInTheUILanguageButStoresChinese` |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS; `test_design_r1_club_merchant_kits` OK.

## Pass 122: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00); no open `→ club` hand-offs (k60-states batch 26 #850 #851 done in pass 121); stale Not done row P2-4 re-checked
Merged `origin/ui/combined-r7` (clean).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/create` 步骤3 名称 name check (js:264-290 `/api/club/name-check`, P2-4; level C) | `Core/ClubPlayerFlows.swift` `ClubNameCheck`, `ClubOperationsService.checkName`, `App/ClubOperationsViews.swift` `runNameCheck` | Unchanged (name field, 正在检查名称, taken line blocks 下一步, unchecked lets the wizard go on) | **P2-4 row closed: already wired** (route admitted in `ChinaReviewedRouteCapability`, live on `us/r3-functional`). **Fixed (en):** a taken answer without a server reason showed the MP fallback 俱乐部名称已被使用，请换一个 in Chinese in the English UI; it now reads `club.player.nameTaken` ("That club name is taken. Try another." / zh unchanged). A server-sent reason is still shown verbatim. Unit test `testNameTakenFallbackFollowsTheUILanguage` |

Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.

## Pass 123: no new sweep (latest still 8b103a0d8); no new coordinator finding (brief last changed 11-29 15:00); no Not done rows; no open `→ club` hand-offs (k60-states batch 27 holds none); OWNER GOAL P0/P1 scan: async writes without an in-flight guard, Chinese-only / engineering copy
Merged `origin/ui/combined-r7` (clean; Core contract tests, no club view change).
| MP page | Native view | MP sections | Result |
|---|---|---|---|
| `pages/club/payout-receiver` → `components/cy/fe-reference-settlement` 自由探索结算（参考） (wxml:2-40, js:53-113; level C) | `App/MPGap/Club/ClubGapReferenceSettlementView.swift`, `App/ClubFEReferenceSettlementHost.swift` | Title, MP sub line (added as the footer), range bar + 导出, rows with 标记已结清, empty line | **Fixed (P1 engineering copy + en, P0 double write + silent result).** ① With payout writes off the footer read 「结算打款操作仅在 TEST 环境开放」 in Release; it now shows the MP sub line 参考金额，平台不代收代付，由主办方与店铺线下结款 ("Reference amounts only…") always. ② Title, empty (MP 还没有自由探索核销), 标记已结清, 有异议, the 标记已线下结清？ alert and its 取消 were Chinese literals in English; now `PayoutReceiver` keys (8 new, en + zh-Hans). ③ 标记已结清 had no in-flight guard (MP `disabled="{{busy}}"`): the host now ignores a second settle while one runs and disables the button. ④ A failed or unconfirmed settle was silent; it now shows the MP toast text as a line: 已标记结清 on a confirmed reply, 结果未确认，请刷新后查看 otherwise, then re-reads the list |
| Scan, no change | other `Task { await … }` writes in `Club*.swift` without `.disabled` | — | `ClubBadgeManagementHost` guards with `working`; `ClubDetailR8Mounts` co-op apply is merchant-gated with `pendingTopicID`; `ClubGapBoardView` is a DEBUG fixture only (`CurFixtures2`); the rest are read retries |
Gates: generate OK, scaffold OK, a11y 0 new, ratchet 46/46 new 0, design consistency PASS.
