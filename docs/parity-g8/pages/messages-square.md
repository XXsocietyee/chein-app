# G8-pages · messages-square (消息列表 / 聊天 / 广场帖文 / 广场帖子详情)

MP = `chengyinhub-xcx` @ `origin/feature/wave2-integrated-1130` (source of truth). App = this worktree (`parity/g8-pages`).
Prior flow/API parity: `docs/parity-g2/pages-player.md` (im/list, im/chat, square/detail, talent/list rows) — verified, not redone.
Strings: `tools/g8_pages_strings/messages-square.json` → `Resources/Localizable.xcstrings` (Localizable table only).
Contract check: `Tests/ContractChecks/test_g8_pages_messages-square.py`.

Verdicts: SAME · NATIVE-EQUIVALENT (iOS-native rendering of the same thing) · FIX fixed (changed in this lane) · FIX blocked (reason).

## 消息列表 (subpackageB/pages/im/list/index → App/MessagingHomeView.swift + App/IMInboxViews.swift)

Look/theme: no route look; platform `theme-dark` (`theme-merchant` for merchant viewers, im/list/index.wxml:1) → app `.themeDomain(merchantChrome ? .merchant : .player)` (MessagingHomeView.swift:40).

| MP | App | verdict |
|---|---|---|
| nav-bar 居中标题「消息」+ 三角返回 (index.wxml:9, json navigationBarTitleText) | `.cyPageTitle("messaging.title")` 消息 + system back (MessagingHomeView.swift:39) | NATIVE-EQUIVALENT: NavigationStack title + system back instead of cy-nav-bar |
| enablePullDownRefresh (index.json) | `.refreshable` on MessagingReadScreen (MessagingComponents.swift:285) | NATIVE-EQUIVALENT: system pull-to-refresh |
| cy-tabs fill wide 收件箱 / 发件箱 (index.wxml:11, js:318-321) | segmented Picker 收件箱 / 发件箱 (MessagingHomeView.swift:45-57) | NATIVE-EQUIVALENT: UISegmentedControl is the iOS two-tab switch |
| 收件箱 badge = unmuted unread **+ pending received invites** (js:315-319) | badge = unmuted unread only (MessagingHomeView.swift:152, MessagingInboxUnreadKey) | FIX blocked: the invite strip is an environment-injected view (`imCoopInviteStrip`, IMCoopInviteStripView.swift) with its own coop read; its pending count is not published to the inbox (g2 decision b7321672c kept it on the strip) |
| 预测待答 / 待公布答案 cell, merchant with pending only (wxml:19-20, js:330-355) | `predictionEntry()` host slot (MessagingHomeView.swift:58) | SAME |
| 正在刷新消息 floating status while a refresh keeps the list (wxml:22-24) | system refresh spinner during pull; quiet re-read on return shows none (MessagingComponents.swift:285-297) | NATIVE-EQUIVALENT: `.refreshable` spinner is the iOS refreshing indicator |
| 没刷新成功，显示的是之前的消息 + 重试 inline error above rows (wxml:27, js:186) | MessagingRefreshKeptNotice im.list.refreshKeptFailed + 重试 (MessagingComponents.swift:74-90, 329-333) | SAME |
| 邀请暂时没读到 + 重试 invite inline error (wxml:29) | invite strip owns its read/error (IMCoopInviteStripView.swift) | SAME (g2 row; strip-owned) |
| merchant 协作邀请 card strip + 邀约提醒 switch (wxml:33-77) | `coopInviteStrip()` received / sent (MessagingHomeView.swift:61,67) | SAME (strip component, other lane's file) |
| player invite rows 合作邀请 · 邀请你合作 / 你发出的邀请 (wxml:78-91) | same strip in both boxes (MessagingHomeView.swift:61-71) | SAME |
| loading cy-skeleton list ×6 (wxml:94) | CYSkeleton(variant: .row) messaging.loading (MessagingComponents.swift:276-279) | SAME |
| signed out: cy-empty no-permission 登录后查看消息 + 登录 (wxml:98-99) | MessagingIssueView 登录后查看消息 + 登录 button (MessagingHomeView.swift:31; MessagingComponents.swift:49-61) | SAME |
| error: cy-error 加载失败 · errorMsg · 重试 (wxml:100) | failureTitleKey messaging.list.loadFailed 加载失败 + server text + 重试 (MessagingHomeView.swift:99; MessagingComponents.swift:323-326) | SAME |
| empty 收件箱: 还没有消息 + 去发现找人 (when community readable) (wxml:103-108) | messaging.empty.all 还没有消息 + im.inbox.emptySquare 去发现找人 (MessagingHomeView.swift:235,248) | SAME |
| empty 发件箱: 还没有发出的邀请 (wxml:106) | im.list.box.outboxEmpty 还没有发出的邀请 (MessagingHomeView.swift:69) | SAME |
| one flat conversation list, no group headers (wxml:111-158) | was 今天 / 昨天 / 更早 day Sections → one Section (MessagingHomeView.swift:122-128) | FIX fixed: day headers removed, flat list in server order |
| group chats (type 4) never shown in the inbox (js:308-311 `isVisible`) | `.all` keeps type 4 rows (MessagingHomeView.swift `MessagingSegment.rows`) | FIX blocked: app-native group chats (group polls `GroupPollFixture.swift:19`, club channels `NativeChannelSpace`) are reached from this inbox; hiding them is an owner/product call |
| row avatar 112rpx circle, `/images/d_profile.png` fallback (wxml:137-142) | 56pt circle, MPAsset dProfile fallback (IMInboxViews.swift:99-118) | SAME |
| system row: bell in `--cy-info` on `--cy-bg-card-2` disc (wxml:138-140, wxss:51-55) | was bell.fill secondary on systemFill → bell.fill CYColor.infoText on CYColor.bgRaised (IMInboxViews.swift:103-111) | FIX fixed: MP info colour |
| system row name 城瘾小助手, else nickname / 城瘾消息 (js:141) | IMConversationTitlePolicy 城瘾小助手; name fallback by kind (MessagingComponents.swift:348-363) | SAME |
| name bold subtitle, 1 line ellipsis (wxss:59-63) | `.font(.headline).lineLimit(1)` (IMInboxViews.swift:132-135) | SAME |
| 官方 tag type 3: `--cy-color-status-info` on info-soft, radius-sm (wxml:146, wxss:103-110) | was plain secondary caption → caption2 semibold CYColor.infoText on CYColor.infoSoft rounded CYRadius.sm (IMInboxViews.swift:159-168) | FIX fixed: MP chip colours |
| muted bell mark, text-tertiary (wxml:147, wxss:117-121) | `bell.slash` secondary (IMInboxViews.swift:170-174) | NATIVE-EQUIVALENT: bell.slash is the iOS "muted" glyph (Messages/Mail) |
| time top-right: 刚刚 / N分钟前 / HH:mm / 昨天 / 周X / M月D日 (js:388-403) | IMInboxTimeLabel (IMInboxViews.swift:22-49, Core/IMInbox.swift:160-170) | SAME |
| preview: [图片] / card text / last text (js:379-385) | MessagingPreview always 打开会话查看消息 (MessagingComponents.swift:379-384) | FIX blocked: Core decoder drops `lastMsgText/lastMsgType` because the list read has no recall provenance (Core/MessagingContracts.swift:108-113, IMInbox preview policy `redactedPlaceholder`); a safety/owner decision |
| unread badge `unread > 0` only, red `--cy-danger` pill, white digits, 99+; muted = grey pill (wxml:152, wxss:71-77,125-127) | was brand-tinted text, em dash for unknown, extra avatar dot → CYUnreadBadge `.danger` / `.muted` (IMInboxViews.swift:150-153) | FIX fixed: red pill, nothing for 0/unknown, avatar dot removed |
| row tap → chat (js:589-598) | NavigationLink → MessagingHistoryView (MessagingHomeView.swift:198-204) | SAME |
| swipe-left 标已读 / 免打扰·恢复提醒 / 删除 (wxml:115-124) | `.swipeActions` + `.contextMenu` im.full.read / im.full.mute·unmute / 删除 (MessagingHomeView.swift:206-209, 266-291) | NATIVE-EQUIVALENT: system swipeActions |
| 标已读 / 免打扰 act at once with toast 已开启免打扰 (js:455-470, 540-584) | confirm sheet IMConversationRowActionsView (MessagingHomeView.swift:168-175) | FIX blocked: row writes go through the reviewed IMExpandedCoordinator prepare/confirm (governance lease); an instant write needs owner approval |
| 删除 three-stage cy-danger-confirm (wxml:162, js:480-510) | IMSafetyReviewView confirm (MessagingHomeView.swift:182-188) | NATIVE-EQUIVALENT: system confirmation sheet |
| no search field | `.searchable` 搜索 (MessagingHomeView.swift:189) | FIX blocked: app-only addition kept by the earlier native pass; removing a feature is an owner call |
| no 全部已读 entry | toolbar 全部已读 (MessagingHomeView.swift:140-150) | FIX blocked: app-only addition (IMConversationReadAll); owner call |
| list renders all rows | 30-row window + 加载更多会话 (MessagingHomeView.swift:129-133) | NATIVE-EQUIVALENT: lazy paging of the same list |
| re-read on return / foreground (js:54-65) | MessagingReadScreen onAppear + scenePhase (MessagingComponents.swift:289-297) | SAME |
| blocked members' rows hidden (safety) | UGCBlockedFilterContainer (MessagingHomeView.swift:195) | SAME |
| row fly-in motion (wxss:139-147, wxml:78 cy-fly-in) | List insert animation | NATIVE-EQUIVALENT: system list row transitions |

## 聊天 (subpackageB/pages/im/chat/index → App/MessagingHistoryView.swift + App/ChatMessageBubble.swift + App/MessageActionComposer.swift)

Look/theme: no route look; platform `theme-dark` / `theme-merchant` (im/chat/index.wxml:1) → `.themeDomain(.player)` (MessagingHistoryView.swift:314).

| MP | App | verdict |
|---|---|---|
| nav-bar: empty title, 城瘾小助手 for system notice (wxml:9) | inline title: avatar + conversation name (MessagingHistoryView.swift:275-305) | NATIVE-EQUIVALENT: iOS inline principal title (Messages pattern) |
| 更多 pill → cy-option-sheet 举报这条消息 / 举报对方 / 拉黑·解除拉黑 / 隐藏会话; read-only = 隐藏会话 only (wxml:10-12, 248; js:17,180,378) | toolbar Menu im.chat.more 更多 with the same four rows (MessagingHistoryView.swift:268; IMChatMoreMenu 850-890) | NATIVE-EQUIVALENT: toolbar Menu instead of a drawn option sheet |
| no separate info entry | 聊天信息 toolbar entry (MessagingHistoryView.swift:255-262) | NATIVE-EQUIVALENT: the composer `+` controls page (图片/位置/路线) needs a reachable home; same controls |
| chat-hero conversation name, not for system notice (wxml:16-18) | hero name (MessagingHistoryView.swift:370-376); was also shown for 城瘾小助手 → hidden for system notice | FIX fixed: no hero on the notice conversation |
| system: 我的举报 entry + red badge (wxml:25-30) | IMReportProgressEntry (MessagingHistoryView.swift:201) | SAME |
| 加载更早消息 / 正在加载更早消息 / 更早消息没有加载 · sub · 重试 (wxml:31-35) | messaging.earlier / loadingEarlier / ChatEarlierFailure (MessagingHistoryView.swift:377-397) | SAME |
| loading cy-skeleton list ×4 (wxml:38) | ChatHistoryLoading CYSkeleton (MessagingHistoryView.swift:179, 914-933) | SAME |
| missing link: cy-empty missing-param → 链接已失效 + 返回 (wxml:39; cy/empty js:39) | was 这个会话打不开 → mp.common.linkExpired 链接已失效 + 返回 (MessagingHistoryView.swift:1048-1052) | FIX fixed: MP title |
| closed: 这个组局已结束 + 返回消息列表 (wxml:40) | messaging.closed + im.chat.returnToList (MessagingHistoryView.swift:182-190) | SAME |
| denied: 这个会话无法打开 + 返回消息列表 (wxml:41) | im.chat.denied + im.chat.backToList (ChatHistoryStatus) | SAME |
| error: 消息加载失败 · reason · 重试 (wxml:42) | messaging.loadFailed + server text + 重试 (ChatHistoryStatus) | SAME |
| empty: 还没有消息, no sub (wxml:43) | was 还没有消息 + hint (平台通知会出现在这里 / 发送第一条消息…) → title only (MessagingHistoryView.swift:406, ChatHistoryEmpty) | FIX fixed: hint removed |
| system notice card: bell icon `--cy-info` on info-soft disc, 城瘾小助手, time = fmtAbs (wxml:48-58, wxss:265-273) | noticeCard: was secondary bell on quaternary + raw wire `createdAt` → CYColor.infoText on CYColor.infoSoft, IMChatDividerLabel(fmtAbs) (MessagingHistoryView.swift:738-760) | FIX fixed: MP colours and HH:mm / 昨天 HH:mm / M月D日 HH:mm |
| notice text 3-line clamp, tap to expand (wxml:56, wxss:271-272) | full text in the card; tap opens message detail | NATIVE-EQUIVALENT: full text plus detail push (no clamp toggle) |
| centred time divider only for cards / notices (wxml:62) | was centred divider for every message → cards & notices only (MessagingHistoryView.swift:419-426) | FIX fixed |
| my bubble: time above, right-aligned; inverse solid fill (wxml:144-151, wxss:75,78) | was raw wire time under the last bubble of a run → burst time above (IMChatDividerLabel) (MessagingHistoryView.swift:779-794); fill CYChat.sent = actionPrimaryBg (ChatMessageBubble.swift:9-12) | FIX fixed: time placement + format |
| their bubble: avatar + 「对方名 · 时间」 above, elevated fill (wxml:159-167, wxss:70,73) | name (once per run) · burst time above; avatar at run tail; bgRaised fill (MessagingHistoryView.swift:765-794) | FIX fixed (name · time line); NATIVE-EQUIVALENT for run grouping (one avatar/name per run, iMessage grouping) |
| 5-minute burst rule for time (js:466-468) | IMInboxTime.dividers 5 min (Core/IMInbox.swift:183-192) | SAME |
| image message: inline image (wxml:148,164) | messaging.imagePlaceholder label (MessagingMessageDetailView.swift:256-259) | FIX blocked: deliberate no external image fetch in the transcript (privacy note in MessagingMessageContent); owner decision |
| location card 导航过去 (wxml:71-82) | MessagingCardContent location + im.card.navigate 导航过去, tap opens Maps (MessagingMessageDetailView.swift:296-306; MessagingHistoryView.swift messageRowLink) | SAME |
| route / signup card: topic cover + name + N km · N 个点, 报名成功 flag, 路线暂不可用 / 票已放进票夹 fallback (wxml:85-114) | card label + title only (MessagingMessageDetailView.swift:307-312) | FIX blocked: needs a per-card topic read (`topicCache`, /api/topic/info) inside the transcript; new read path, not a copy fix |
| generic card: info icon, title, sub, meta, buttons / 查看详情 / 查看生成时记录 / 查看当前原单 (wxml:121-141) | MessagingCardContent generic + MessagingInlineCardAnswers (MessagingMessageDetailView.swift:313-317; MessagingHistoryView.swift:430-440) | SAME |
| sending spinner beside my bubble (wxml:152) | ghost text flies from the field, spinner inside the send button (MessageActionComposer.swift:174-205; IMInboxViews.swift IMSendFlight) | NATIVE-EQUIVALENT: send-in-flight on the send control (Messages) |
| failed bubble at 70% + warning icon, tap = resend (wxml:147,153-155) | issue row 服务器未接受这条消息 / 发送结果未知 + 重试原消息 confirm (MessageActionComposer.swift:127-137) | FIX blocked: MessageActionCoordinator holds one pending send with outcome-unknown recovery; an optimistic failed bubble needs a coordinator change |
| disabled tip line per state: 消息加载中… / 组局已结束，不能继续聊天 / 消息加载失败，点上方「重试」再试 / 不能在这个会话发消息 (js:93-99, wxml:184) | was one generic 请先成功加载此会话再发送消息。 → sendBlockedReasonKey per state (MessagingHistoryView.swift:134-147; MessageActionComposer.swift `blockedReasonKey`) | FIX fixed: MP copy per state |
| blocked: 你已拉黑对方，无法发送消息 / 对方暂不可联系，无法发送消息 (js:377) | im.chat.blockedByMe / im.chat.peerUnavailable (MessagingHistoryView.swift:212-218) | SAME |
| read-only: 城瘾小助手不接收回复 in the input bar (wxml:207) | im.reply.systemNotice bar (MessagingHistoryView.swift:203-210) | SAME |
| composer `+` → 发送 sheet 图片 / 位置 / 路线 (wxml:196, 246) | `+` Menu 图片 / 位置 / 路线 (+ 投票 in polls) (MessageActionComposer.swift:141-158) | NATIVE-EQUIVALENT: system Menu instead of an option sheet |
| placeholder 不可回复 / 发消息… / 会话不可用 (wxml:198) | message.send.placeholder.* (MessageActionComposer.swift:113-117) | SAME |
| send circle arrow, grey idle / solid primary with text (wxml:200-204, wxss:110-112) | arrow.up circle, secondary idle / CYChat.sent filled (MessageActionComposer.swift:185-205) | SAME |
| 8 s polling while visible (js:1188-1252) | pollWhileVisible 8 s with backoff (MessagingHistoryView.swift:327-345) | SAME |
| mark read after first page (js:865) | markReadAfterFirstPage (MessagingHistoryView.swift markReadAfterFirstPage) | SAME |
| 生成时记录 sheet (wxml:210-225) | MessagingMessageDetailView review rows (im.full.currentOriginal 查看当前原单) | SAME (g2 row) |
| 选择路线 picker sheet 搜索路线 / 没有找到路线 (wxml:228-244) | IMConversationControlsView route picker (composer `+` → 路线) | SAME (IMExpandedViews.swift, g2 row) |
| 举报对方 member report sheet (wxml:250) | CommunityMemberReportSheet (MessagingHistoryView.swift IMChatMoreMenu) | SAME |
| privacy gate (wxml:252) | app-level privacy consent before sign-in | NATIVE-EQUIVALENT: iOS app consent flow, not per page |

## 广场 · 发现 · 帖文 feed (pages/talent/list/index feed tab + components/cy/post-card → App/ClubHomeView.swift + App/ClubCommunityViews.swift)

Look/theme: no route look; platform `theme-dark` / `theme-merchant` (talent/list/index.wxml:2).

| MP | App | verdict |
|---|---|---|
| page title 发现 (wxml:19) | system large title club.title 发现 (ClubHomeView.swift:50-52) | NATIVE-EQUIVALENT: navigation large title |
| bell 站内消息 with unread count top-left (wxml:12-16) | IMUnreadEntryBadge on the tab toolbar (IMInboxViews.swift IMUnreadEntryBadge) | SAME (g2 row) |
| top tabs 帖文 / 俱乐部, opens on 俱乐部 (wxml:27, js:70-71) | segmented Picker, default `.club` (ClubHomeView.swift:49,57-73) | NATIVE-EQUIVALENT: segmented control |
| 通票 store card 获取通票 (wxml:32-39) | MPPassExploreCard (ClubHomeView.swift:80-82) | SAME |
| loading cy-skeleton card ×3 (wxml:40) | CYSkeleton(.feedCard) 正在加载帖文 (ClubCommunityViews.swift:413) | SAME |
| refreshing: 正在更新帖文 (wxml:43) | ProgressView club.community.updating (ClubCommunityViews.swift:408) | SAME |
| error 动态加载失败 · sub · 重试 (wxml:41) | club.community.feedFailed + 重试 (ClubCommunityViews.swift:421-430) | SAME |
| signed out: 登录后查看帖文 + 登录 (wxml:41) | guestState club.community.signInToView + club.signIn (ClubCommunityViews.swift:419, 563-575) | SAME |
| empty 还没有帖文 (wxml:51) | club.tab.feed.empty (ClubCommunityViews.swift:611) | SAME |
| pull to refresh (json enablePullDownRefresh) | `.refreshable` (ClubCommunityViews.swift:497) | NATIVE-EQUIVALENT |
| reach bottom loads more (js:237) | load-more row onAppear (ClubCommunityViews.swift:464-473) | SAME |
| card: 「某某 转发了」 line above the avatar, no time (post-card wxml:9) | was `%@ 转发` + a civil repost time → `%@ 转发了`, time row removed (ClubCommunityViews.swift:676-680) | FIX fixed |
| card head: avatar (tap → profile) + 「+」 follow (post-card wxml:10-19) | ClubPostAuthorProfile avatar + name (push profile) + ClubGapFollowAuthorButton (ClubCommunityViews.swift:777-785) | SAME |
| avatar image `memberAvatar` (post-card wxml:12) | default face only (ClubPostAuthorProfile.swift:50) | FIX blocked: `ClubCommunityPost` carries no `memberAvatar` (Core/ClubCommunityContracts.swift:7-22) |
| nickname / 城瘾玩家 fallback (post-card wxml:24) | club.community.user 城瘾玩家 (ClubPostAuthorProfile.swift:51) | SAME |
| verified mark, Lv.N badge, author / notice badge (post-card wxml:25-28) | none | FIX blocked: the club feed contract has no `rz` / `memberLevelId` / `authorBadge` fields (Core/ClubCommunityContracts.swift:7-22) |
| meta line 俱乐部名 · 刚刚 / N 分钟前 / N 小时前 / N 天前 / M月D日 under the name (post-card wxml:30-35, js:17-30) | was club entry above the author and a civil timestamp under the text → meta row `source · SquareXcxRelativeTime` under the author (ClubCommunityViews.swift:787-797; ClubPostDiscussion.swift:63) | FIX fixed: order + relative time |
| 未通过审核 · 仅自己可见 audit line (post-card wxml:43) | none | FIX blocked: no post `status` / `lifecycle` on the club feed contract |
| body text, 6-line clamp with 展开 (post-card wxml:44-48) | ClubPostDiscussionBody full text, tap toggles the inline discussion (ClubCommunityViews.swift:806) | NATIVE-EQUIVALENT: full text in a self-sizing List row |
| completion share / feed play card (post-card wxml:57-95) | SquareCloudStravaBlock + ClubPostReferenceView + ClubPostPlayPreview (ClubCommunityViews.swift:799-811) | SAME |
| images: single at ratio, multi horizontal strip, tap = full screen, double-tap like (post-card wxml:101-118) | ClubPostImageGallery (ClubCommunityViews.swift:807) | SAME |
| action row 赞·n / 评论·n / 转发·n / 分享 (post-card wxml:120-149) | tileActions like / comments / repost / ShareLink (ClubCommunityViews.swift:820-866) | SAME |
| community-source posts (no club): like/comment/share still interactive; repost hidden (post-card wxml:139) | read-only count row (ClubCommunityViews.swift:814-819) | FIX blocked: a community-source like/comment writes through the square SocialActionCoordinator, which the club feed tile does not hold |
| card tap → post detail (talent/list wxml:48 bind:detail) | 查看详情 text button (ClubCommunityViews.swift:881-888) | NATIVE-EQUIVALENT: an explicit row button (a List row with several buttons cannot be one tap target) |
| no 编辑历史 on the feed card | 编辑历史 for version > 0 (ClubCommunityViews.swift:890-897) | SAME (g2 CLB-detail-17: MP shows it for edited posts on club pages) |
| ··· more (owner edit/delete, report) only where `show-more` | Menu 动态操作 + UGCSafetyMenuButton (ClubCommunityViews.swift:867-910) | NATIVE-EQUIVALENT: system Menu; report/block per App Store UGC rules |
| card fade-in / like burst motion (post-card wxml:122-126) | CYSocialCountLabel numeric roll + heart swap (ClubCommunityViews.swift actionCount) | NATIVE-EQUIVALENT |

## 广场帖子详情 (pages/square/detail/index → App/SquareDetailView.swift + App/SquareComponents.swift)

Look/theme: no route look; platform `theme-dark` / `theme-merchant` (square/detail/index.wxml:1) → `.cyPushedChrome(domain: .player)` (SquareDetailView.swift:201).

| MP | App | verdict |
|---|---|---|
| nav-bar custom back, title 动态 (wxml:6, json) | inline title square.detail 动态 + system back (SquareDetailView.swift:202) | NATIVE-EQUIVALENT |
| loading cy-skeleton detail (wxml:9-11) | CYSkeleton(.detail) 正在加载动态… (SquareDetailView.swift:79-82) | SAME |
| error 动态加载失败 · detailError · 重试 + 返回上一页 (wxml:12-15) | SquareDetailIssueView failed + server text / 服务暂时无法提供这条动态 / 网络异常… + 重试 + 返回上一页 (SquareDetailView.swift:1011-1076) | SAME |
| gone 链接已失效 + 返回 (wxml:16-18) | mp.common.linkExpired + common.back (SquareDetailView.swift:1031,1066-1068) | SAME |
| missing 没有找到这条帖文 + 返回上一页 (wxml:19-21) | square.detail.notFound + 返回上一页 | SAME |
| closed 社区暂未开放 + 返回上一页 (wxml:22-24) | square.detail.closed + empty art (SquareDetailView.swift:1029,1046-1048) | SAME |
| empty 这条帖文暂不可用 + 返回上一页 (wxml:25-27) | square.detail.unavailable | SAME |
| head: avatar (tap → popover 关注 / 访问个人主页) (wxml:33-35, js:146-148) | SquarePostContent avatar Menu avatarMenu.follow / avatarMenu.profile (SquareComponents.swift:106-121; SquareDetailView.swift:467-480) | NATIVE-EQUIVALENT: system Menu anchored on the avatar instead of cy-popover |
| name; `@name` when the post has a play cover (wxml:37-38) | name only (SquareComponents.swift:124-126) | FIX blocked: the `hasPlayCover` projection is not on SquarePost; the shared head is also the list card's |
| time formatTimeDifference: N天前 / N时N分前 / 刚刚 (wxml:42, js:1121-1149) | was the card's single unit (N小时前, absolute date after 7 days) → detailFormat N天前 / N时N分前 / N时前 / N分前 (SquareXcxPostCard.swift:118-141; SquareComponents.swift:136) | FIX fixed |
| 关注 button for others' text posts (wxml:44) | fixr3.square.follow 关注 (SquareComponents.swift:98-102,139) | SAME |
| ··· 帖文操作 sheet: 收藏 / 编辑 / 删除 / 举报 (wxml:47-49, post-actions wxml:3-34) | toolbar Menu social.actions: 编辑 / 删除 / 举报 / 屏蔽用户 (SquareDetailView.swift:208-212, 518-562) | NATIVE-EQUIVALENT: toolbar Menu; 屏蔽用户 is the App Store UGC block |
| no badges / address / club / reference / progress rows in the detail head (wxml:32-99) | list-card fact rows (Lv / 地点 / 俱乐部 / 关联 / 进度 / 已完成) were shown → `listFacts: false` on the detail (SquareDetailView.swift:99; SquareComponents.swift:144-170) | FIX fixed |
| text (wxml:55) | contents with text selection (SquareComponents.swift) | SAME |
| completion share card (wxml:57-76) | SquareDetailCompletionCard (SquareDetailView.swift:102-104) | SAME |
| feed play card 看看模板 / 试玩 (wxml:78-89) | SquareDetailPlayCard (SquareDetailView.swift:105-107) | SAME |
| photo strip, tap = preview (wxml:92-98) | NativeMediaGalleryEntry (SquareDetailView.swift:111-116) | SAME |
| actions: 点赞·n / 评论·n / 收藏 / 转发 (share) (wxml:101-117) | postActions like / comment / bookmark / share (SquareDetailView.swift:400-457) | SAME |
| signed-out viewer still sees the action row (login on tap) (wxml:101-117) | signedOutPostActions (SquareDetailView.swift:380-398) | SAME (g2 7fab8757a) |
| comments loading skeleton (wxml:123) | CYSkeleton(.row) (SquareDetailView.swift:177-179) | SAME |
| 评论加载失败 + 重试 (wxml:124) | fixr3.square.commentsFailed (SquareDetailView.swift:162-165) | SAME |
| 还没有评论 (wxml:125) | square.xcx.noCommentsTitle (SquareDetailView.swift:183-187) | SAME |
| comment list has no section title | Section 评论 header (SquareDetailView.swift:154) | NATIVE-EQUIVALENT: grouped List section header |
| 该评论已删除 placeholder (wxml:129) | square.xcx.commentDeleted (SquareDetailView.swift:566-567) | SAME |
| comment row: avatar + 「+」 follow, name, time, text (wxml:130-150) | liveCommentRow avatar + follow badge, name, time, text (SquareDetailView.swift:593-612) | SAME |
| comment time formatTimeDifference (js:1209) | was card format → detailFormat (SquareDetailView.swift:606) | FIX fixed |
| comment actions: 点赞·n, 回复 icon, 举报, 删除 (own) (wxml:151-166) | like, 回复, 举报, 删除 inline + ⋯ 屏蔽 (SquareDetailView.swift:613-682) | SAME |
| 正在加载更多评论… / 更多评论加载失败 / 评论没有刷新 (wxml:171-173) | mpr3.square.detail.loadingMoreComments / fixr3.square.moreCommentsFailed / square.comments.refreshFailed (SquareDetailView.swift:166-182) | SAME |
| reach bottom loads more comments | 加载更多评论 row onAppear (SquareDetailView.swift:189-194) | SAME |
| bottom bar: own avatar + 留下你的评论 input (wxml:181-204) | safeAreaInset bar avatar + 留下你的评论 button → reviewed editor (SquareDetailView.swift:228-248) | NATIVE-EQUIVALENT: tap opens the system editor sheet instead of an inline input |
| 回复评论 sheet 回复评论 / 完成 (wxml:207-227) | editor `.comment(postID:commentID:)` sheet (SquareDetailView.swift:627-633) | NATIVE-EQUIVALENT: same reviewed editor sheet |
| 选择举报原因 / 提交举报 (wxml:247-248) | SquareReport sheet (reportTarget) | SAME (g2 row) |
| 删除 → 已删除 · 你的推文已被删除 (danger-actions club.post.delete done) | square.xcx.delete.postDone 已删除，你的推文已被删除 (SquareDetailView.swift:83-86) | SAME |

## For other lanes

- IM coop invite strip (`App/IMCoopInviteStripView.swift`): publish the pending received-invite count so the 收件箱 badge can add it (MP im/list js:315-319).
- Core messaging contract (`Core/MessagingContracts.swift:108-113`): conversation preview text is redacted; MP shows [图片] / card text / last text. Needs an owner decision on recall provenance.
- Club community contract (`Core/ClubCommunityContracts.swift`): add `memberAvatar`, `rz`, `memberLevelId`, `authorBadge`, `status/lifecycle` to the feed post so the card head and audit line match cy-post-card.
- MessageActionCoordinator: optimistic failed bubble with tap-to-resend (MP im/chat wxml:147-155).

SUMMARY | 消息列表 | SAME=17 | NATIVE=9 | FIXED=4 | BLOCKED=6
SUMMARY | 聊天 | SAME=18 | NATIVE=7 | FIXED=8 | BLOCKED=3
SUMMARY | 广场 | SAME=14 | NATIVE=7 | FIXED=2 | BLOCKED=4
SUMMARY | 广场帖子详情 | SAME=23 | NATIVE=6 | FIXED=3 | BLOCKED=1
