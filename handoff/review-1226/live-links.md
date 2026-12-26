# Batch 32 · page-to-server links (registration + Release route admission)

Commit read: `915faa21f8a1f10d139b1ccd22d7ddc74d08c8b8` (head of `ui/batch-1222-b32`, fetched 2026-12-26 UTC).
Method: git grep and reading only. `#if DEBUG` code and the pages closed in 1.0 (scan AR, pass purchase, dice play,
studio2-*, sc-*, game library, AI) are not counted. Status: **complete** (pushed per group; last push = final).

## (1) Registration

Where it runs: `App/QuestifyApp.swift:355` `NativeSessionRoot.init` calls `CheinDataLiveRegistry.register(session)`
(not under `#if DEBUG`) before `CheinAppRoot` builds any page; `App/CheinDataLiveRegistry.swift:11-58` calls every lane's
registration. Only `CheinDataFixtureWorldRegistration.install()` (line 53-56) is DEBUG. With no session (login screen)
`clear()` runs (`QuestifyApp.swift:63`) and pages use `CheinData.source(...)` → `.unavailable` in Release
(`CheinUI/Sources/CheinRoute/CheinData.swift:25-53`, `releaseSamplePages` is empty).

Resolved protocols with **no Release register call** (all checked for an honest fallback):

| Protocol | Module | Release fallback (file:line) | Honest? | Tap path in 1.0 |
|---|---|---|---|---|
| QuestCertSource | L05Journey | `QuestCertNotOpen` → "not open" (`L05Journey/QuestCertSource.swift:44-63`) | yes | none found (catalog/link only) |
| ClubArrivalSource | L08Clubs | falls through to `ClubArrivalLoop` over registered `L08ClubLoopData`, else `ClubArrivalOff` (`L08Clubs/ClubArrivalModel.swift:159-166`) | yes (covered) | — |
| MeetupAlbumSource | L08Clubs | entry hidden without provider (`L08Clubs/L08MeetupPages.swift:367`); page "not open" (`MeetupAlbumSource.swift:93-100`) | yes | entry hidden |
| InviteLogSource | L09ClubOffice | non-live phase, no sample in Release (`L09ClubOffice/InviteLogScreen.swift:48-70`) | yes | none found |
| StationCodesSource | L09ClubOffice | `StationCodesNotOpen` (`L09ClubOffice/StationCodesSource.swift:31-47`) | yes | none found |
| LeadGroupSource | L09ClubOffice | store `phase = .notOpen` (`L09ClubOffice/LeadGroupStore.swift:46-67`) | yes | none found |
| L15MinorData | L15Account | age-gate / minor-mode / guardian-auth show `CheinUnavailable`; Settings row hidden (`L15Account/SettingsScreen.swift:146-151`, `MinorScreens.swift:43-58,271-273`) | yes | entry hidden |
| L20RevealData | L20Play | `station-reveal` unavailable (`L20Play/Reveal.swift:52`); AR import = scan AR (closed) | yes | closed feature |
| U3GameImportData | L18Publish | "not open"; menu item only when `gameImportLive` (`L01Frame/Session.swift:928`) | yes | entry hidden |
| U3ChatPhotosData | L06Messages | 照片 entry hidden (`L06Messages/U3ChatPhotosView.swift:150-156`) | yes | entry hidden |
| L19GameReportSending | L19Games | `backendReady = false`, no register (`App/CheinDataL19ReportLive.swift:82-94`); About row hidden (`L15Account/AboutScreen.swift:203`) | yes | entry hidden |
| L21CabinetSource, L21ShopSource | L21Collect | sc-* | — | closed (sc-*) |
| Studio2PublicSource, Studio2ResultsSourceBox, Studio2VersionsSource, Studio2InviteSource | L18Publish | studio2-* | — | closed (studio2-*) |

**Part 1 result: no finding.** Every other protocol resolved by CheinUI has a Release register call (list below).

### Module table, question (1)

| Module | Protocols resolved | (1) Release register before page opens | Paths checked (2) |
|---|---|---|---|
| CheinRoute (shared seams) | 7 | all registered (Community, Safety, Usage, PassEntry, CityStampGate, DirectorAccess, L13 via orders) | 28 (safety 14, community 10, usage 4) |
| L01Frame | 3 | all registered (`CheinDataL01FrameLive.swift:693-694`, channel `CheinDataL06MessagesLive.swift:362`) | 21 |
| L02Discover | 2 | all registered (`CheinDataL02DiscoverLive.swift:398`, `CheinDataL02DiscoverSocialLive.swift:482`) | 30 (8 + 22 social) |
| L03RoamLive | 7 (via `l03Live`) | all registered (`CheinDataL03RoamLiveLive.swift:366-391`) | 36 (capture 1, place parts 8, roam live 15, walk 12) |
| L04Passport | 4 (via `l04Live`) | all registered (`CheinDataL04PassportLive.swift:531-537`, `CheinDataL03RoamLiveLive.swift:390`) | 22 (21 + city code 1) |
| L05Journey | 6 | yes, except QuestCertSource (honest "not open", no tap path) | ~30 |
| L06Messages | 4 | yes, except U3ChatPhotosData (entry hidden) | 34 (29 + 5 poll) |
| L07Discord | 0 | no data protocol; the live 频道 tab is `U3ChannelLiveRoot` (`L01Frame/Catalog.swift:243-245`); dc-* pages not traced (**unfinished**) | 0 |
| L08Clubs | 8 | yes, except ClubArrivalSource (covered by loop) and MeetupAlbumSource (entry hidden) | ~76 (admin 11, loop 19, clubs-admin 18, clubs ~27, director 1) |
| L09ClubOffice | 11 | yes, except InviteLog / LeadGroup / StationCodes (honest "not open", no tap path found) | 43 |
| L10Teams | 2 | all registered (`CheinDataL10TeamsLive.swift:616`, `CheinDataL10PickupLive.swift:83`) | 18 (teams 14, partial at app layer; pickup 4) |
| L11Checkout | 1 | registered (`CheinDataL11CheckoutLive.swift:22`) | 8 |
| L12Passes | 1 | registered (`CheinDataL12PassesLive.swift:14-15`) | 15 (purchase skipped) |
| L13Orders | 1 | registered (`CheinDataL13OrdersLive.swift:358`, outside DEBUG) | 11 |
| L14Wallet | 1 | registered (`CheinDataL14WalletLive.swift:317`) | 13 |
| L15Account | 10 | yes, except L15MinorData (entry hidden) | ~57 (profile 15, chats 2, settings ~24, devices 3, your data 8, password 3, support 2) |
| L16Growth | 1 | registered (`CheinDataL16GrowthLive.swift:481`) | 23 |
| L17Topics | 1 | registered (`CheinDataL17TopicsLive.swift:403`) | 25 |
| L18Publish | 8 | yes, except U3GameImportData (entry hidden) and studio2-* (closed) | ~51 (publish ~38, topic send 13) |
| L19Games | 7 | yes; L19GameReportSending only in DEBUG (About row hidden) | 19 (pet 2, city play 15, finish 1, report 1) |
| L20Play | 3 | yes, except L20RevealData (AR import, closed) | 4 |
| L21Collect | 3 | sc-* closed | — |

## (2) Release route admission

Gates read: `Core/ChinaReviewedRouteCapability.swift:58-130` (`admitsChinaProductionCall`: `.missing` refused first at :64,
money switch, forced-off, wired patterns, owner grants), `Core/ReleaseReviewedRouteAdmission.swift`, `App/AppCompositionRoot.swift:2673-2760`
(`guardedSend`), `App/ReviewedPlayerWriteLeases.swift`, `App/AppCompositionRoot+ReviewedRoutes.swift`. `composition.makeTransport()`
is the China reviewed transport, so only the capability gate applies to it; `guardedSend` adds the narrowed read/write branches.

### Group L16-L20, community, safety, usage (finished)

Paths checked: L16Growth 23 · L17Topics 25 · L18Publish ~38 · L18TopicSend 13 (+ shared editor) · L19CityPet 2 · L19CityPlay 15 ·
L19Finish 1 · L19Report 1 · L20Play 4 · Safety 14 · Community 10 · Usage 4. All admitted except below.

- **No fault** · L19 city channel (in-game 队伍/邀请/附近的人): `api/play/crew/{create,join,leave,status,phrases/send}`,
  `api/play/presence{,/leave}`, `api/play/invites{,/{id}/accept|decline|cancel}`, `api/play/people/{ref}/{block,report}` are in no
  admission set; `App/CheinDataL19CityPlayLive.swift:224` returns `.off` before sending. The player sees the channel hidden
  (`L19Games/L19CityPlay.swift:343-351` via :510; phrases `L19CityLobbyModel.swift:178` `.hideRow`). Honest hide. CERTAIN.
  Note for the lead: the whole feature is dark in Release until these routes get a grant.
- **No fault** · `POST api/support/ticket` (game report): admitted by the gate, but no sender registered in Release
  (`App/CheinDataL19ReportLive.swift:79-94`); About row hidden (`CheinApp/CheinAppRoot.swift:285`, `L15Account/AboutScreen.swift:203`). CERTAIN.
- **No fault** · `POST api/topic/edit-requests/{read,submit,resume-post-processing}` are `.missing`
  (`ChinaReviewedRouteCapability.swift:1967-1969`) but are dropped from the editor routes (`App/ReviewedPlayerWriteLeases.swift:1338`);
  the editor sends `api/topic/create|update` instead. Not reached. P3 cleanup: the same paths still sit in
  `creatorEditorAndOrderCenterOwnerGrant` with a comment saying production serves them. LIKELY stale comment.
- **No fault** · `POST api/activity/cancel` (money): button only when the money switch is open (`L17Topics/L17TopicsData.swift:700`).
- Not traced: L18 merchant pages (closed in Release, `PlayerLaunch.merchantCenterEnabled == false`); `ownedCoverSource`
  (`App/MPFirstPublishApprovals.swift:24,160`) builds the `.missing` `api/topic/cover/*` routes; no L16-L20 adapter calls it,
  other callers not checked.

### Group L08-L10 (finished; L10Teams app-side team leases partial)

Paths checked: L08ClubAdmin 11 · L08ClubLoop 19 · L08ClubsAdmin 18 · L08Clubs ~27 · L08DirectorEntry 1 · L09 Checkin 2 · Customers 4 ·
Director 5 · EventOps 13 · Governance 9 · ClubOffice 5 · LiveBoard 1 · Payout 4 · L10Pickup 4 · L10Teams 14.
All transports end in `ChinaReviewedProductionTransport.send` → `refuseUnwiredChinaProduction`
(`Core/ChinaReviewedRouteCapability.swift:2984-2986`, :940-958; wrapper installed at `App/RegionalLaunchConfiguration.swift:212-219`).

### Group L11-L15 (finished, except the registration sheet behind checkout and the silent passport-line reads in Settings)

Paths checked: L11Checkout 8 · L12Passes 15 · L13Orders 11 · L14Wallet 13 · L15AccountProfile 15 · L15Chats 2 · L15Settings ~24 ·
SignedInDevices 3 · PrivacyYourData 5 (+3) · LoginPassword 3 · SupportRequests 2.

## Findings

| # | Page id | Tap path | Call (file:line) | Gate (file:line) | Method path | Player sees | Smallest repair | Sev | Conf |
|---|---|---|---|---|---|---|---|---|---|
| F1 | club-roles (L08) | 俱乐部 tab → 俱乐部详情 → 管理 → 角色与权限 → 指派 / 撤销 (owner or roles permission; `L08Clubs/ClubDetail.swift:3195-3198`) | `App/CheinDataL08ClubsAdminLive.swift:121,131` → `Core/ClubRoleAssignmentRecovery.swift:47-49` (receipt after write), `Core/ClubRoleAssignmentOriginal.swift:58,122-129`, `Core/ClubRoleRevocationOriginal.swift:58` | marked `.liveInProduction` at `ChinaReviewedRouteCapability.swift:1283,1286` but absent from `wiredPatterns` (only assign/list/revoke at :2202-2204) and from every grant → refused :957 | POST `api/club/roles/assign-receipt`, POST `api/club/roles/revoke-receipt` | the write is sent and applied, then the receipt is refused: "结果未确认，请稍后刷新查看" (`L08Clubs/ClubRest.swift:543` via `L08OpPages.swift:321,361`); the journal entry stays UNKNOWN and later role writes for that member (or any EVENT_LEAD in that scope) are refused as locked (`Core/ClubRoleAssignmentJournal.swift:59`) | add both receipt paths to `wiredPatterns` next to :2202-2204 | P1 | CERTAIN |
| F2 | settlement (L09) | 俱乐部 tab → 俱乐部办公室 → 结算 | `App/CheinDataL09ClubOfficeLive.swift:83` → `Core/PayoutReceiverClient.swift:20,517` | only in `moneyAreaOwnerGrant` as `.payout` (`ChinaReviewedRouteCapability.swift:347`), payout off in Release → refused | GET `api/club-direct-merchant/club` | "直接付款记录暂不可用 · 重试"; retry can never succeed (`L09ClubOffice/SettlementScreen.swift:454-458`, set :223) | hide the 俱乐部直接付款 section while payout is off, or say "未开放"; or admit this read (no money moves) | P2 | CERTAIN |
| F3 | marketing (L15) | 我的 tab → 设置 → 营销消息与优惠券 → any switch | `App/CheinDataL15SettingsLive.swift:250-258` → `Core/AccountComplianceService.swift:331` (`client.result`) | in `backendAbsentGrantPaths` (`ChinaReviewedRouteCapability.swift:217`) → `isBackendMissing` refuses at :64; `offersResultRoute` itself says "It does not today" (`Core/MerchantMarketingConsentOriginal.swift:210-216`) | GET `api/merchant/crm/marketing-consents/result` | list loads, switches look usable; every toggle flips back with "营销同意状态未更新：网络超时，开关已还原" (`L15Account/MarketingScreen.swift:104-105`) — wrong cause | gate the switches on `offersResultRoute` (read-only list + "暂不支持修改"), or fix the copy | P2 | CERTAIN |
| F4 | privacy & location (L15) | 我的 tab → 设置 → 隐私与定位 (player with a past roam) | `App/CheinDataL15SettingsLive.swift:323` → `App/AppSession+MemberPopups.swift:40-46` (compositionTransport) | Core admits it, but `guardedSend`'s GET-with-query guard (`App/AppCompositionRoot.swift:2772`) has no branch for it: `admitsPlayerWriteQuery` (:2610-2616) does not list it and the dedicated branch is POST visible=false only (`App/ReviewedPlayerWriteLeases.swift:58-60,345-357`) | GET `api/roam/presence-visibility?sessionId=` | "定位设置加载失败，请重试"; retry fails again (`L15Account/PrivacyScreen.swift:860-866`) | admit the exact GET for the viewer's own session id in the roam grant | P2 | LIKELY |
| F5 | club badge board (L08) | 俱乐部 → 管理 → 徽章, after an uncertain create/grant | `App/CheinDataL08ClubsAdminLive.swift:408-413` → `Core/ClubBadgeManagementFlow.swift:101` | `.missing` at `ChinaReviewedRouteCapability.swift:1198`, refused :64 | POST `api/club/badge/original-receipt` | uncertain badge write never resolves ("needs review") | treat UNKNOWN as "refresh to check" without the receipt, or get the route | P3 | CERTAIN (refusal) |
| F6 | 票夹 (L13) | 我的 tab → 票夹 | `App/CheinDataL13OrdersLive.swift:178` → `Core/TicketWalletService.swift:139,173` | Core admits (`playerJourneyOwnerGrant`, :600); no `guardedSend` branch for the POST (seat rule `App/ReviewedProductionRoutes.swift:300-334` covers reads) | POST `api/play/seat-invitations/claim-phone` `{}` | seats offered to the player's phone are never claimed; silent by design | add the exact POST `{}` to the seat route rule | P3 | LIKELY |

Refused but honest (no fault): L08 club-loop routes (`api/club/event/*`, `api/club/calendar/*`, `api/club/lead/*`; refused at
`Core/ClubLoopClient.swift:428`) — pages show them only when the server `api/config/features` switch is on (`L08LiveClubs.swift:162,168`).
Risk note: that server switch and the Core allow-list are not tied together. `api/team/pickup/*` (no page). Payout bind/unbind (money
switch, controls hidden, `PayoutScreen.swift:306,334`). `api/platform-pass` without US storefront (pass tile hidden; pass closed).
`api/session/devices/*` (row hidden). `api/privacy/data-copy/*` (`/api/privacy/` backend-absent family :194; row only with a server switch,
then "暂不支持申请资料副本"). Also refused, not called by these adapters: POST `api/club/admission/receipt` (:1194, used by
`App/ClubActionOriginalRecoveryView.swift`; not traced).

### Group L01-L06 (finished at the Core gate; `guardedSend` followed fully only for the rows below and for nearby-team, roam, presence)

Paths checked: L01Frame 21 · L02Discover 8 · L02DiscoverSocial 22 · L03Capture 1 · L03PlaceDetailParts 8 · L03RoamLive 15 · L03RoamWalk 12 ·
L04CityCode 1 · L04Passport 21 · L05Journey (4 adapters) ~30 · L06Messages 29 + 5 poll. All pass the Core gate (community feed reads via
`ReleaseReviewedRouteAdmission`). Refusals are in the App transports:

| # | Page id | Tap path | Call (file:line) | Gate (file:line) | Method path | Player sees | Smallest repair | Sev | Conf |
|---|---|---|---|---|---|---|---|---|---|
| F7 | roam (walk, L03) | 漫游 tab → 开始漫游 → 让附近的人看到我 | `App/CheinDataL03RoamWalkLive.swift:261` → `Core/RoamLiveSessionController.swift:293-296` → `Core/RoamLiveService.swift:55-57`, over the `.liveRoam` wire (`App/AppSession.swift:6045-6050`) | `RoamLiveWriteTransport.acceptsLiveRoam` lists no presence (`App/AppCompositionRoot.swift:3958-3965`, applied :4007) although the approval grants it (`App/ReviewedPlayerWriteLeases.swift:1433-1435`) | POST `api/roam/presence` | banner "附近的人位置未同步" (`L03RoamLive/RoamWalkLiveView.swift:432-433`, text :43); nothing is ever sent | add `("POST","api/roam/presence")` (no query) to `acceptsLiveRoam`, or hide the toggle | P2 | CERTAIN |
| F8 | roam (walk, L03) | same toggle, switching on | `App/CheinDataL03RoamWalkLive.swift:356` → `App/AppSession+MemberPopups.swift:50-53` | the only branch for this path admits POST `visible=false` (`App/ReviewedPlayerWriteLeases.swift:58-60,345-357`) | POST `api/roam/presence-visibility` (visible=true) | toast "设置未保存，请稍后重试" (`RoamWalkLiveView.swift:799`, text :44) | decide with the owner whether "on" is allowed in 1.0; if not, hide the "on" direction | P2 | LIKELY |
| F9 | record-share (L04) | 护照 → 漫游记录 → 分享 → 有链接的人 | `App/CheinDataL04PassportLive.swift:706-724` → `App/RoamShareLinkRow.swift:101-107` | publisher nil: the live-write approval holds only `RoamLiveWriteTransport.writeApprovalPaths` (`App/AppCompositionRoot.swift:3943-3949`, `App/ReviewedPlayerWriteLeases.swift:1424`), and the `.writes` profile accepts only stamp/uploadOSS/city nodes (`AppCompositionRoot.swift:3973-3987,4005`) | POST `api/roam/share/snapshot` | "链接生成失败，请重试。" every time (`L04Passport/RecordShareSheet.swift:476-482`) | add the path to the approval and to `approvalPath(forWriteRelative:)`, or offer image-only share | P2 | CERTAIN |

No fault: `.missing` IM receipts (`api/im/read-receipt|read-state|mute-receipt|mute-state`, `api/im/poll/create-receipt`;
`Core/IMExpandedService.swift:303-332`) are never sent; group polls not configured, 投票 hidden (`App/CheinDataL06MessagesLive.swift:511-516`).
Handed to the dead-button review (not a route question): 收藏 → 取消收藏 on a saved post calls no route
(`App/CheinDataL02DiscoverSocialLive.swift:202-205`, `Core/ProfileFavoriteRemoval.swift:95-96`) and always shows "取消收藏失败".

## Complete list, P1 first

1. **P1 F1** club-roles: role assign/revoke receipts refused → write applied but shown "unconfirmed", member then locked. CERTAIN.
2. **P2 F2** settlement: direct-pay ledger read refused by payout switch, shown as retryable error. CERTAIN.
3. **P2 F3** marketing: every switch fails (result route backend-absent) with a wrong "network timeout" message. CERTAIN.
4. **P2 F7** roam: nearby presence POST never sent, "位置未同步" banner. CERTAIN.
5. **P2 F9** record-share: share link can never be made. CERTAIN.
6. **P2 F4** privacy & location: presence-visibility read refused, load error. LIKELY.
7. **P2 F8** roam: presence-visibility "on" refused, "设置未保存". LIKELY.
8. **P3 F5** club badges: `.missing` original-receipt, uncertain badge write never resolves. CERTAIN.
9. **P3 F6** 票夹: seat claim-phone POST has no composition branch, silent. LIKELY.

## Not finished

- L07Discord dc-* pages (no data protocol; not traced).
- `guardedSend` (`App/AppCompositionRoot.swift`, ~1,100 lines) was not walked branch by branch for every admitted path; Core-gate
  results are complete, composition results are complete only for the rows above, nearby-team, roam and presence.
- L10Teams app-side team leases; L11 registration sheet; L15 Settings passport-line reads; L18 merchant pages (closed); `ownedCoverSource`
  callers outside L16-L20; `App/ClubActionOriginalRecoveryView.swift` (`api/club/admission/receipt` refused).
- Nothing found that needed "ask in private".
