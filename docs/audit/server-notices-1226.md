# Server notices and cards: what the app shows and opens (1226)

- App: `ui/batch-1222-b32` at `915faa21f8a1f10d139b1ccd22d7ddc74d08c8b8`
- Server: `origin/master` at `58136441b6a28c0437c4f24fb12252725851df17`
- Read-only check. No code changed. Paths are relative to each repo.
  Server paths start under `chengyinhub-system/src/main/java/com/chengyinhub/business/`.

## How the app reaches these notices (1.0)

- All server notices land in one system chat ("城瘾小助手", `sys_<memberId>`):
  `ImServiceImpl.java:1508-1542`.
- The messages tab (`U3ImListView.swift:468-475`) and the home bell
  (`L01HomeA1.swift:154` → `CheinDataL02DiscoverSocialLive.swift:246-282`)
  both open the live chat `im-chat` (`L06ChatView` + `U3ChatLive`).
- The live chat turns each message into a bubble in
  `App/CheinDataL06MessagesLive.swift:1110-1152`
  and `CheinUI/Sources/L06Messages/U3ChatLive.swift:1578-1620`.
  - Type 1 text → a bell "notice" row. Tap only expands it (`ChatView.swift:619-650`).
  - Type 3 card → title + `sub` + `meta` only (`CheinDataL06MessagesLive.swift:1150-1151`).
    `result` (outcome, reason, followUp, ids) is not shown.
  - A card opens a page only if it has `topicId` (`ChatLive.swift:223-224`).
- The older detail screen (`MessagingMessageDetailView` + `IMCardAction`,
  `Core/IMExpandedContracts.swift:157-200`) can open activity / topic / post targets,
  but neither 1.0 entry above uses it.

## 1. Faults, worst first

| # | Sev | What the member sees | Server | App | Fix in | Suggestion |
|---|-----|----------------------|--------|-----|--------|------------|
| 1 | P2 | "场次取消通知 …已取消。请在「我的票夹」查看订单状态" as plain text. No tap to the ticket wallet or the activity. | `service/impl/TeamGroupServiceImpl.java:727-734` (type 1, extra `type=ACTIVITY_CANCELLED, activityId, topicId`) | `App/CheinDataL06MessagesLive.swift:1121`; `CheinUI/Sources/L06Messages/U3ChatLive.swift:1583-1584`; `ChatView.swift:619-650` | APP | Read `extra.type` for system text; add "查看票夹" / "查看活动" (the logic exists in `Core/IMChatCardReport.swift:67-76`). |
| 2 | P2 | Club event notice (title + text). No tap to the event, even when `activityId` is sent. | `service/impl/ClubEventNotificationTransactionService.java:114-115, 220-223` | same as #1 | APP | Same as #1: open `activity-detail` for `CLUB_CAMPAIGN` with `activityId`. |
| 3 | P2 | Team leader gets "收到新的入队申请"; members get "入队申请已通过" / "你已被移出队伍" / "队伍已解散". No team name. No tap. | `notify/InAppNotifyChannel.java:46-51` (card `teamStatus`, `teamTitle`, `statusText`, no `title`/`sub`, no team id); senders `service/impl/PlayTeamServiceImpl.java:294,314,344,367,385,503` | `Core/MessagingContracts.swift:314-315` (only `title`/`sub`; falls back to content); `teamTitle` is read nowhere | SERVER + APP | Server: add `title`, `sub` (team name) and `teamId`. App: open the team page for `teamStatus`. |
| 4 | P2 | Merchant CRM campaign card shows only its title. The message body is not shown. Merchant name not shown. | `service/impl/MerchantCrmNotificationAdapter.java:22-30` (body only in `content`, no `sub`) | `Core/MessagingContracts.swift:314-315`; `CheinDataL06MessagesLive.swift:1151` | SERVER | Put the body in `sub` (as `sendBroadcast` does at lines 44-49). Or app: use `content` as `sub` when `sub` is missing. |
| 5 | P2 | Media takedown card: only "内容已下架". No reason, which file, or what to do. | `service/impl/AppMediaAssetService.java:249-255` (flat `{bizType,bizId,reason,followUp}`, no `title`/`sub`/`result`) | `Core/MessagingContracts.swift:309-316` (reads `sub` and `result` only) | SERVER | Build it with `SystemNoticeCard.json(...)` like the other takedowns. |
| 6 | P2 | Review / report / appeal result card: title + one line. No "查看当前原单" for a post or topic. | `service/impl/AuditTaskServiceImpl.java:1206-1229` (`result.bizType`, `result.bizId`) | `CheinDataL06MessagesLive.swift:1150-1151` (topicID nil); `ChatLive.swift:223-224`. The logic exists unused in `Core/IMChatCardReport.swift:98-112` | APP | Map `result.bizType` COMMUNITY_POST / TOPIC to the post / topic page in the live chat. |
| 7 | P3 | Takedown and review cards never show what to do next ("请更换图片后重新提交…", "提供审核任务编号…"). The task number they mention is never shown. | `service/support/SystemNoticeCard.java:53-66`; `AuditTaskServiceImpl.java:1217` | `CheinDataL06MessagesLive.swift:1151` (`result.followUp`, `result.taskId` dropped) | APP | Show `result.followUp` and the task number as a third line. |
| 8 | P3 | "报名成功" card has no theme name or time. Tap opens the theme. | `service/impl/RegistrationCheckoutServiceImpl.java:506-509`; sent at `CmsRegistrationServiceImpl.java:3814` | `CheinDataL06MessagesLive.swift:1148-1149`; title from `U3ChatLive.swift:1625-1627` | SERVER | Add `title`/`sub` (theme name, time) to the signup card. |
| 9 | P3 | A route that is no longer public shows "路线暂不可用" but still opens the topic page on tap. | `service/impl/ImServiceImpl.java:298-308` (keeps `topicId` when not visible) | `CheinDataL06MessagesLive.swift:1146`; `ChatLive.swift:223-224` | APP | Do not pass `topicID` when the route projection is unavailable. |
| 10 | P3 | Organizer money / sign-up notices ("活动分润已到账", "有新报名", "终价已锁定") open nothing. | `service/support/OrganizerMoneyNotice.java:36-56` (`result.bizType` ACTIVITY / TOPIC, `bizId`) | `CheinDataL06MessagesLive.swift:1151` | APP | Open the activity / topic from `result` (same as #6). |
| 11 | P3 | Guard-appeal result uses internal words: "仍有效原局可重新现场核验…不补记完成或奖励". | `service/impl/AuditTaskServiceImpl.java:1196-1197` | shown as `sub`, `CheinDataL06MessagesLive.swift:1151` | SERVER | Rewrite in plain words. |

No P1 found: every money or cancellation notice says the fact in its own text.

## 2. All kinds and their result

Result is for the 1.0 live chat. "Text" = type 1 bell row; "Card" = type 3 card.

| Kind (sender) | Shape | When | Result | Server | App |
|---|---|---|---|---|---|
| Activity cancelled by organizer | Text + `type=ACTIVITY_CANCELLED` | organizer cancels a session | NO TARGET (#1) | `TeamGroupServiceImpl.java:727-734` | `CheinDataL06MessagesLive.swift:1121` |
| Club event / club notice campaign | Text + `type=CLUB_CAMPAIGN` | club sends a notice | NO TARGET (#2) | `ClubEventNotificationTransactionService.java:114, 220` | same |
| Team status (6 texts) | Card `teamStatus` | team join / leave / leader / disband | SHOWN WRONG + NO TARGET (#3) | `InAppNotifyChannel.java:46-51` | `MessagingContracts.swift:314` |
| Sign-up success | Card `signup` + `topicId`, or generic title/sub | paid sign-up | OK (opens theme); P3 #8 | `RegistrationCheckoutServiceImpl.java:506-509` | `CheinDataL06MessagesLive.swift:1148`; `ChatLive.swift:223` |
| Review / report / appeal result | Card title/sub/result | admin decides | SHOWN, NO TARGET (#6, #7) | `AuditTaskServiceImpl.java:1206-1229` | `CheinDataL06MessagesLive.swift:1151` |
| Hangout closed after report | same card | report upheld on a hangout | OK (nothing to open) | `AuditTaskServiceImpl.java:1177-1189` | same |
| Appeal withdrawn | Card title/sub/result | appeal cancelled | OK | `AuditTaskServiceImpl.java:460-472` | same |
| Community appeal accepted | Card, deadline in `sub` | appeal filed | OK | `CommunityPostServiceImpl.java:1275-1285` | same |
| Image / text takedown | Card `SystemNoticeCard.imageTakedown` | content safety hit | OK text; P3 #7 | `WxContentSecurityServiceImpl.java:1655`; `CommunityPostServiceImpl.java:1483` | same |
| Media file takedown | Card, flat fields | media safety hit | SHOWN WRONG (#5) | `AppMediaAssetService.java:249-255` | `MessagingContracts.swift:309-316` |
| Organizer money / new sign-up / price locked | Card title/sub/result | settlement, ticket bought, price lock | OK text; NO TARGET P3 #10 | `OrganizerMoneyNotice.java:36-56, 72-81` | same |
| Platform pass refund reviewed | Card title/sub/result | admin reviews refund | OK | `platformpass/PlatformPassService.java:871-883` | same |
| Official broadcast (in-app) | Card title/sub/`bcId` | official notice | OK (text is the message) | `OfficialBroadcastServiceImpl.java:346-352`; `OfficialBroadcastDeliveryService.java:56-58` | same |
| Official notice via notify channel | Text title + sub | `OFFICIAL_BROADCAST` event | OK | `InAppNotifyChannel.java:24-27` | `CheinDataL06MessagesLive.swift:1121` |
| Refund done | Text with amount | refund event | OK | `InAppNotifyChannel.java:75-81` | same |
| After-sale taken over by platform | Text with amount | merchant 24 h timeout | OK | `InAppNotifyChannel.java:91-96` | same |
| Merchant CRM campaign | Card `merchantCrmCampaign` | merchant sends campaign | SHOWN WRONG (#4) | `MerchantCrmNotificationAdapter.java:22-30` | `MessagingContracts.swift:314-315` |
| Merchant CRM broadcast | Card `merchantCrmBroadcast` title/sub | merchant broadcast | OK | `MerchantCrmNotificationAdapter.java:42-51` | same |
| Account deletion failed | Text | deletion fails | OK | `AccountDeregistrationServiceImpl.java:307-309` | same |
| Game session broadcast | Text + `gameSessionId` | in-game broadcast | OK (plain text) | `GameSessionRuntimeServiceImpl.java:3989-3992` | same |
| Theme route broadcast | Text + `topicRouteSessionId` | theme route event | OK (plain text) | `service/support/ThemeBroadcastService.java:28-30` | same |
| Complaint progress / result | Text title + body | complaint advanced / closed | OK | `CoopComplaintServiceImpl.java:99, 144`; `ComplaintCloseReporterNotice.java:56` | same |
| Supply withdrawn (topic owner) | Text title + body | chapter supply withdrawn | OK | `MerchantOfferServiceImpl.java:677-678` | same |
| Route card projection | Card `route` | route shared in chat, read later | OK; P3 #9 | `ImServiceImpl.java:281-308` | `CheinDataL06MessagesLive.swift:1144-1147` |
| Unknown card type | any type 3 | future kinds | OK: plain card with title or content; empty → "请更新后查看这条消息" | — | `MessagingContracts.swift:309-319`; `U3ChatLive.swift:1618-1619` |
| Unknown message type | any | future kinds | OK: same safe fallback | — | `CheinDataL06MessagesLive.swift:1124-1130` |

Time: notices carry no time field that the app shows raw.
Message times are parsed in `CheinDataL06MessagesLive.swift:333-352`.
Deadline text in the appeal card is formatted by the server (`CommunityPostServiceImpl.java:1275`).

## 3. Kinds behind a switch that is off in 1.0

Merchant center is off in Release (`Core/PlayerLaunch.swift:13`).

- Chapter takeover invitation "章节承接邀请 … 请在主题承接进度中接受或拒绝邀请":
  text only, no target; the page it names is merchant-side.
  Server `service/support/ChapterApplicationInviteNotice.java:47, 63`.
- Merchant approved: text only. Server `MmsMerchantServiceImpl.java:224`.

## 4. What I could not check

- Push: the server builds no app push payload (no APNs sender found).
  So push-tap routing of server notices could not be checked.
- Share links: the server builds no share links. App link routing was not in scope here.
- Waitlist offers: no member notice is sent by the server
  (`ClubWaitlistServiceImpl.java` sends none). Nothing to check in the app.
- Invitations to teams / clubs: no server system message found for them;
  the app reads them from their own lists (not checked here).
- Whether the field name `extraJson` reaches the app unchanged: left to audit/server-calls-1226.
- Whether the activity page opens for a cancelled, unpublished activity: there is no tap to it today.
- Server time zone for the appeal deadline text: not visible in code.
