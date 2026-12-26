# Batch 32 · App composition gate (Release) for the live pages

Commit read: `915faa21f8a1f10d139b1ccd22d7ddc74d08c8b8` (head of `ui/batch-1222-b32`, fetched 2026-12-26 UTC).
Follows `handoff/review-1226/live-links.md` (branch `review/b32-live-links-1226`): its F1-F9 are not repeated; F2 was withdrawn.
Method: git grep and reading only. `#if DEBUG` code and the pages closed in 1.0 are not counted. Status: **complete** (pushed per module group; last push = final). Module groups were read in parallel by five readers; every finding row below was re-read at both ends before it was written here.

## The App gate, as read

Almost every service of `AppSession` is built on `composition.transport()` (`App/AppSession.swift:7166`, used from :7175),
a `CompositionHTTPTransport`; its `send` calls `guardedSend` (`App/AppCompositionRoot.swift:2672`) in Release too
(:2627-2639), and its `underlying` is `ChinaReviewedProductionTransport` (`App/RegionalLaunchConfiguration.swift:212-219`, via `AppCompositionRoot.swift:702-704`), so a call must pass **both** gates.

Order of `guardedSend` (Release, China, production gates and player writes on):

1. :2673 merchant-desk anchor scope; :2680/:2690 TEST-host-only admissions (not Release).
2. :2696-2706 narrowed merchant scopes (only when that scope is the transport's own).
3. :2708 `ReleaseReviewedRouteAdmission.admitsSignedInRoute` (`Core/ReleaseReviewedRouteAdmission.swift:36-126`, 228-272):
   signed-in, own token, role player/club/merchant → sent with no further check.
4. :2714 guest community reads (five anonymous-annotated routes, no Authorization).
5. **Early query gate :2772** — a request with a query string is refused (`notConfigured`) unless one of the listed
   routes claims it, or `admitsPlayerWriteQuery` (:2608-2616: `api/v1/community/*`, `api/friend/*`, theme state,
   media attribution, orient receipt, creator editor reads, any play-grant path, creator feedback/tickets, external game,
   trust reports/mine).
6. Branch chain :2813-3737 (auth, project/edit, coupon, profile/roam read leases, club, play, workshop, content detail,
   compliance, merchant/MP-first, team, player read `ReviewedPlayerReadRoute` :3722 (POST, no query, 16 paths),
   player write lease :3725 (`App/ReviewedPlayerWriteLeases.swift:34-216`), support ticket :3730, last: guest POST
   home reads :3733).
7. :3738 every non-auth request must carry the current viewer's own token (a guest: none).

Rules in the player write lease that refuse calls the Core gate admits:
- a non-GET with a query (:42); `api/roam/presence`, `api/club/roles/*`, `api/merchant/*`, `api/mod-commerce*` (:57, :69);
- **a POST with an empty body** (:187) unless the path is `api/roam/share/revoke`, `api/activity/publish_precheck`,
  a bodiless play-tag write (:163), `api/user/player-code` (:185), official participation (:522), or community;
- a GET is admitted only for a path in one of the grants (:171-182) and, with a query, only past step 5.

Special transports beside it: `RoamLiveWriteTransport` (:3942-4018: profiles `.writes` stamp/uploadOSS/city nodes,
`.liveRoam` reveal/finish/poi/shop/nearby + GET session/pois, `.privateTools`), the welcome-note dispatch (:3929),
city arrival / orientation receipt transports (:2563-2604).

## Group L01-L04 (finished)

Release build assumed as composed by `App/RegionalLaunchConfiguration.swift:44-77` (China, reads homeAndSearch, manualMap,
publicMapLayers, publicTopicTemplate, officialPublicEvent, playNodesAndRouteState; productionGates and playerWrites on;
official public source selected at :29-36). Most services ride `CompositionHTTPTransport.guardedSend`
(`App/AppSession.swift:7166`); roam live / passport tools / private tools ride `RoamLiveWriteTransport`
(`App/AppCompositionRoot.swift:1756-1800`), which goes straight to the Core gate.

### Module tables

| Module | Calls followed | Admitting branch (count) |
|---|---|---|
| L01Frame | 19 | `reads` POST fallback (club/list, topic/list, activity/list, category/list) 5 · PublicTopicTemplate catalog 1 · PublicPlayTemplate list 1 · ReviewedPlayerReadRoute (club/home, medal/badge wall) 2 · ReleaseReviewedRouteAdmission / guest community (feeds LATEST, feeds with authorId) 2 · ReviewedProductionFormMutationRoute (user/public-info) 1 · passport tools (monthly recap, RoamLiveWriteTransport.privateTools) 1 · passportHistory 1 · growth normal read 1 · OwnedOrderReadRoute 1 · MessagingHistoryReadRoute 1 · ticketWalletList 1 · albumMetadata 1 · AccountComplianceCompositionRoute (consents/latest) 1 |
| L02Discover | 12 | home feed via `reads` fallback 3 · officialPublicEvent (events, events?city) 2 · **none for GET api/official/my-events (A1)** · search via `reads` fallback + PlayerContent category 5 · manualRead (city nodes, GET with query) 1 · `reads` (activity page) 1 |
| L02DiscoverSocial | 14 | community v1 via ReleaseReviewedRouteAdmission 3 · favorites (favoriteList/favoriteTopic) 2 · MessagingHistoryReadRoute 1 · acceptsInboxRead (im/read) 1 · ReviewedProductionFormMutationRoute (im/mute, im/delete) 2 · social coordinator / unlike / removal not re-walked (5, see earlier F-notes) |
| L03Capture | 1 | player write `grant.profile` (common/uploadOSS) 1 |
| L03PlaceDetailParts | 3 | roam reader merchant detail 1 · player write GET `grant.play` (city/nodes/merchant/{id}) 1 · POST shop/visitors (play) 1 |
| L03RoamLive | 12 | ReviewedOrientOfficialRoute (preset route list/info, signed in) 2 · ReviewedOfficialPresetRoutePublicRead (guest) 2 · RoamLiveWriteTransport .writes (city node favorite) 1 · tileMemory 1 · nearby team (earlier reader) 4 · roam reader 2 |
| L03RoamWalk | 9 | RoamLiveWriteTransport .liveRoam (reveal, finish, poi/discover, shop/visit, map/nearby, GET session, GET pois) 7 · presence (earlier F7/F8) 2 |
| L04CityCode | 1 | ReviewedProductionFormMutationRoute (verify/citynode/issue) 1 |
| L04Passport | 15 | passportHistory 3 · privateTools (recap, anniversary, goals, export) 7 · growth 1 · RoamLiveWriteTransport .writes (stamp create/exchange, uploadOSS) 3 · share (earlier F9) 1 |

### Findings

| # | Page id | Tap path from a tab | Call (file:line) | Refusing gate (file:line) | Method path | Player sees | Smallest repair | Sev | Conf |
|---|---|---|---|---|---|---|---|---|---|
| A1 | activity-list (L02) | 首页 tab → 官方活动 (`L01Frame/L01HomeA1.swift:407`, `L01HomeFeed.swift:227`) → 我的 tab, signed in | `App/CheinDataL02DiscoverLive.swift:63,84` → `App/GlobalSearchLinksAndTemplates.swift:465-474` (`PlayerContentMPContract.officialMyEvents`, `Core/PlayerContentMPContract.swift:311-313`) over `compositionTransport` (`App/PlayerContentSessionGlue.swift:25-33`) | Core admits it (`ChinaReviewedRouteCapability.swift:1709,2489`). In `guardedSend` no branch names it: `OfficialPublicEventReadRoute` takes only events, events/{id}, active-for-roam (`Core/OfficialPublicEventReadSource.swift:6-36,92-96`); not in `ReleaseReviewedRouteAdmission`, not in any player-grant path set (`App/ReviewedPlayerWriteLeases.swift:759-1040`), so the GET reaches the last `else`, which needs POST (`App/AppCompositionRoot.swift:3733-3736`) → `notConfigured` | GET `api/official/my-events` | 我的 tab shows "活动加载失败 · 重试" (`L02Discover/TopicActivity.swift:625-628`, flag set from `mineFailed`, `CheinDataL02DiscoverLive.swift:72`); retry fails the same way; the public list still loads | admit the exact bodiless signed-in GET (e.g. add it next to `api/official/active-for-roam` in the play grant, or to `ReleaseReviewedRouteAdmission.signedInRawRoutes` + `bodylessReads`) | P2 | CERTAIN |

No other refusal found in L01-L04 beyond F4, F7, F8, F9 of the earlier report.

Checked and not a fault:
- `square` page by id (`CheinDataL02DiscoverSocialLive.swift:38`) sends the legacy POST `api/creativesquare/info`, which
  `guardedSend` admits only through the favorites selection (`AppCompositionRoot.swift:3125-3142`). No live page opens
  `square` with an id: 我的点赞 opens L06 `post-detail` when live (`L02Discover/SavedNotify.swift:605-612`), and search
  never returns posts (`GlobalSearchKind` is topic, activity, club, merchant, `Core/SearchMapContracts.swift:3`).
- Guests: club list, home feed, templates, official events, preset routes and community feeds all have a guest branch
  (`reads` fallback needs only `isPublicTemplateViewer`, `AppCompositionRoot.swift:775-780,3733-3736`).
- Empty-body POSTs: none in these adapters. Every form here is built with `makeFormRequest`, which always writes a closing
  boundary (`Core/AuthRequestBuilder.swift`), and the JSON reads send `{}`.

### Not finished (L01-L04)
- Social write coordinator (like / follow), topic unlike and favorite removal in L02DiscoverSocial were not walked again
  in `guardedSend`. The removal dead button is already handed on in the earlier report.
- Growth reads ride `growthNormalReadTransport`. I did not read that wrapper.
- `GET api/official/can-publish` (same reader) is called on other pages, not on L01-L04. It likely has the same gap as A1. Not verified.

## Group L08-L09 (finished)

Every adapter in this group sends through `AppSession.compositionTransport` (`App/AppSession.swift:7166`, also `runtimeHTTPTransport` at `:2030`), so `guardedSend` applies. There are two exceptions. Club governance writes go through `ClubGovernanceProductionTransport` (`Core/ClubGovernanceProduction.swift:121-139`), which only narrows the request and then sends through the same composition transport. The welcome note goes through `sendClubWelcomeNoteOriginal` (`App/AppCompositionRoot.swift:3879-3927`), which does not pass through `guardedSend`.

Branches that admit these calls (`App/AppCompositionRoot.swift`):
- **RR**: `ReleaseReviewedRouteAdmission` signed-in route, :2708.
- **CA**: club join/quit/admission receipt, :3351.
- **ROLE**: role assign/revoke, :3393 / :3405.
- **PT**: `ClubPublicTopicsRoute`, :3417. It also takes `api/club/detail {"id"}`, because `clubPublicTopics` issues a grant for every club once player writes are on (`ReviewedPlayerWriteLeases.swift:745-752`). Guests are included: `isPublicTemplateViewer`.
- **ROS**: `ClubPublicRosterRoute`, :3425.
- **CCR**: `ClubCommunityReadRoute`, :3437.
- **SCD**: `SignedInContentDetailReadRoute`, :3643. It takes the multipart `api/topic/info-to-user {id}`.
- **MPC**: `MPFirstClubWriteRoute`, :3700. It needs JSON, or multipart for its form paths, plus `readShapes` (`App/MPFirstClubApprovals.swift:89-353`).
- **PRR**: `ReviewedPlayerReadRoute`, :3722.
- **PWL**: player-write lease, :3725.
- **AUTH**: `api/userInfo` via `CNAccountSessionService.accepts`, :2813. No body and no Content-Type, as `AuthRequestBuilder.make` builds it for `.userInfo`.

| Module | Calls followed | Admitting branch (count) |
|---|---|---|
| L08ClubAdminLive | 11 (club-ai-plan not counted: AI closed) | PRR 1 (`club/my {}`), PT 1 (`club/detail`), ROS/MPC 1 (`club/members`), PWL 1 (`uploadOSS`), MPC 5 (`access/me`, `update-mine`, `dissolution-blockers`, `dissolve`, `verify/groupcode/issue` form), SCD 2 (`topic/info-to-user` overview, and as the group-code review read) |
| L08ClubsAdminLive | 12 | MPC 8 (`roles/list`, `access/me`, `members`, `audience-counts`, `event-notification/send`, `retry`, `status`, badge list/create/grant on `ClubBadgeManagementRoute` shapes), ROLE 2 (assign, revoke), PRR 1 (`club/my`), welcome-note transport 1. F1 (role receipts) and F5 (badge receipt) are already listed |
| L08ClubsLive | 27 | AUTH 2, MPC 13 (`publisher/identity/status {}`, `become-leader`, `name-check`, `create`, `topic-registrations`, `access/me` ×3, `ban`, `cases/report` + `cases/mine`, `join-requests`, `approve`/`reject`/`remove-member`), PRR 2 (`club/home {}`, `club/my {}`), PT 3 (`club/detail`, `club/topics` ×2), ROS 1 (`leaderboard {id,sortBy}`), CCR 1 (`post/list`), CA 2 (join/quit; the X-Club-Admission headers are always sent in Release because `ordinaryAdmissionApprovalRevision` is set), RR 1 (`club/chat`). Growth level read left to L16 |
| L08ClubLoopLive | 3 (+ loop client) | PRR 1 (`config/features`, POST with no body and no Content-Type: `flatFields` → `[]`), MPC 2 (`access/me`, `calendar/sessions {clubId,month}`). `api/club/event/*` and `lead/*` are refused in Core and hidden behind the feature switch (earlier reader) |
| L08DirectorEntryLive | 2 | MPC 1 (`access/me`), PT 1 (`club/topics`) |
| L09ClubOfficeLive | 2 | PRR 1 (`club/my`). Settlement/funds not counted: page closed, payout off (F2 withdrawn) |
| L09ClubOfficeCheckinLive | 2 | MPC 2 (`access/me`, `crm/checkin/detail {clubId,registrationId}`) |
| L09ClubOfficeCustomersLive | 5 | MPC 5 (`access/me`, `customers/list {clubId,filter,keyword,pageNum,pageSize}`, `customers/detail`, `tag-remark` + its review read) |
| L09ClubOfficeDirectorLive | 5 | PWL 4: GET `game/session/view?activityId&perspective=CLUB` (`clubDirectorView`, `PlayDirectorGate.admitsClubView == true`), POST `game/session/command` (`directorCommandBody`), GET `game/session/receipt?…` and GET `game/session/recap/export?activityId` (`playRuntimeReadPaths`, early query gate via `isPlayGrantPath`). SCD 1 (`activity/info` hero) |
| L09ClubOfficeLiveBoard | 1 | PWL 1 (same CLUB view) |
| L09ClubOfficeEventOpsLive | 12 | MPC 11 (`access/me`, `event-ops/topics`, `series/list`, `members`, `occurrence/status`, `roster`, `series/occurrences`, `series/detail`, `series/create`, `update-future`, `attendance/correct`). `event-ops/cancel`: not sent; `canCancel` is false while `hostCancelRefund` is off (`CheinDataL09ClubOfficeEventOpsLive.swift:234`, `ClubMPFirstGovernance.moneyOpen`) — honest hide |
| L09ClubOfficeGovernanceLive | 8 | MPC 8 (`cases/mine`, `governance/list`, `members`, `ban`, `unban`, `owner/transfer`, `cases/report`, `cases/appeal`) |
| L09ClubOfficePayoutLive | — | closed (payout off, controls hidden) |
| ClubActionOriginalRecoveryView | 1 | CA admits POST `api/club/admission/receipt` (receipt shape, no headers; `Core/ClubOrdinaryAdmissionRoute.swift:22-26`). The refusal is in Core (`.missing`, earlier reader), not in the App gate. The view sits only in the legacy `App/ClubDetailView.swift:282` |

### Findings (App gate, L08 + L09)

None new. I followed every call above to a branch that admits it in a Release China build: production gates and player writes on, money switches all off (`Core/ChinaReviewedRouteCapability.swift:2903-2908`).

Points checked and found to pass:
- No call in this group sends a POST with an empty body. Club reads send `{}`, and `config/features` sends no body at all, which `ReviewedPlayerReadRoute` accepts.
- GETs with a query are limited to the play-director reads, and `isPlayGrantPath` lets them through.
- Guest `api/club/detail` is admitted by PT. Guest `club/home`, posts and governance return "sign in" before sending.

### Not finished (L08 + L09)

- The Core side of `api/club/admission/receipt` (refused as `.missing`). App admits it, but the live 俱乐部 page (`L08ClubsLive.clubAction`) maps an uncertain join to `.unknown`. Whether later joins stay locked behind the ordinary-admission journal was not traced.
- `ClubCommunityReadRoute` canonical bodies for `post/list` paging: checked for page 1 only.
- The club media asset review (GET `api/media/asset/{id}`, ownMedia branch). It looks unreachable because `ClubProfileMediaApproval` is built without `assetRead`, but that was not confirmed.
- The growth-center level read inside the members list (L16 lane).

## Group L05, L06, L15, devices, your data, safety, community (finished)

Release build assumed: China, `productionGatesEnabled`, `playerWritesEnabled`. Gate = `CompositionHTTPTransport.guardedSend`
(`App/AppCompositionRoot.swift:2672-3760`) unless a row names another transport.

### Module tables

| Module | Calls followed | Admitting branch (count) |
|---|---|---|
| L05Journey (`CheinDataL05JourneyLive`) | 9 | `playRead` (`api/play/nodes?topicId|activityId`, one query item, :3489) 1 · `albumMetadata` (stamp list POST multipart, :3035) 1 · `passportHistory` 1 · `ReviewedPlayerReadRoute` (medal/badge wall, object-card list) 3 · official route list / finish-route reader on their own readers 2 · journey source (below) 1 |
| L05 invite / seats / settle | ~20 | not on `guardedSend`: `playerJourneySource` rides `composition.makeTransport()` (`App/ReviewedPlayerJourneyLeases.swift:35-39`), Core gate only (covered by the earlier reader) |
| L06Messages | ~34 | `ReleaseReviewedRouteAdmission` early branch (`api/im/send`, `api/club/chat`, community reads with query) ~8 · `ReviewedProductionFormMutationRoute.accepts` (`api/im/read` plain, `api/im/mute`, `api/im/delete`, `api/im/report`, `api/im/block|unblock|start`; `App/ReviewedProductionRoutes.swift:224-283`) 7 · `MessagingHistoryReadRoute` (conversations, messages) 2 · player write `covers(profile)` (`api/common/uploadOSS`) 1 · final `reads` list (`api/topic/list`) 1 · group poll / route share / photos hidden (no fault, known) |
| L15AccountProfile | ~17 | early `ReleaseReviewedRouteAdmission` (`GET api/user/follow-list` with query, `POST api/user/update`) 3 · `ReviewedProductionFormMutationRoute` (`api/user/follow/action`, `api/user/public-info`, `api/im/start`) 3 · `publicInfo` / participant reads 3 · `auth` branch (`smsSend`, `userInfo`) 2 · profile grant (`uploadOSS`) 1 · **refused: phone link 2 (B1)** |
| L15Chats | 2 | NPC chat data reader (shop NPC, AI area): not traced |
| L15Settings (incl. passport line) | ~26 | passport line: growth overview on `GrowthNormalReadTransport` (`App/GrowthNormalReadCompositionTransport.swift:16-24`) 1, stamp count `albumMetadata` 1, fallback local history 0 calls · `auth` (`api/user/info`) 2 · `appleNonceAuth` (delete nonce, same form as sign-in, `Core/AuthChannelService.swift:334-345`) 1 · `ReviewedPlayerReadRoute` (`api/club/home`, `api/club/detail` JSON, deregister blockers) 2 · `AccountComplianceCompositionRoute` (deregister status/precheck/apply/cancel, consents, data copy) ~9 · `ownMedia` 1 · early community (`me/enforcements`, appeals) 2 · player-write `roamPresenceDisableAllowed` 1 · `makeTransport()` (feature flags, Core only) 2 · F3/F4 known |
| SignedInDevices | 3 | row hidden (known, no fault) |
| PrivacyYourData | ~6 | early `ReleaseReviewedRouteAdmission` (`privacy/analytics/state` `{}`, `/set`) 2 · usage consent read transport (`makeUsageConsentReadTransport`) 1 · analytics batch player write (play grant) 1 · flags `makeTransport()` 1 · data-copy row (known) |
| Safety | ~14 | `ReviewedProductionFormMutationRoute` (`api/im/block|unblock`) 2 · player write `covers(reports)` (topic/template/comment/creativesquare/club post/team report; `App/ReviewedPlayerWriteLeases.swift:923-932`) ~8 · early (`v1/community/reports`, `community-trust/reports/submit`, blacklist list/unblock/settle) ~4 |
| Community (`CheinDataCommunityLive`) | ~8 | early signed-in / guest community reads 3 · player write square grant with `requestId` body (POST/DELETE `api/v1/community/...`) 3 · **refused: old-square detail/comments and `api/comment/delete` (B2)** |

### Findings

| # | Page id | Tap path | Call (file:line) | Gate (file:line) | Method path | Player sees | Smallest repair | Sev | Conf |
|---|---|---|---|---|---|---|---|---|---|
| B1 | profile-edit (L15), phone link | 我的 tab → 编辑资料 → 手机号 → 绑定手机号 (shown only when `api/config/features` sends `accountLink: true`, `App/AppSession+PhoneLink.swift:33-36`; `CheinUI/Sources/L15Account/ProfileEditScreen.swift:111,530-534`) | `App/CheinDataL15AccountProfileLive.swift:43-45` → `Core/AccountPhoneLink.swift:96-105,108-111,128-145` (urlencoded body, own token) over `runtimeHTTPTransport` (`App/AppSession+PhoneLink.swift:10`) | Core admits (`accountPhoneLinkGrant`, `Core/ChinaReviewedRouteCapability.swift:118,264`), but no `guardedSend` branch names either path (not in `ReleaseReviewedRouteAdmission.signedInRawRoutes`, not in any `makePlayerGrant` set `App/ReviewedPlayerWriteLeases.swift:1112-1137`, not in `ReviewedProductionFormMutationRoute`) → final `else` `App/AppCompositionRoot.swift:3733-3736` throws `notConfigured` | POST `api/account/phone/link`, POST `api/account/phone/link/confirm` | the SMS code is sent and arrives (`smsSend` is admitted), then after 确定: toast "手机号绑定暂不可用" and the row disappears (`Core/AccountPhoneLink.swift:156`, `Core/AccountPhoneLinkFlow.swift:307,325`, `ProfileEditScreen.swift:582-584`). The flow can never work in Release once the server switch is on; the same flow is reused from checkout (`start == .checkout`, `AccountPhoneLinkFlow.swift:302`) | add the two exact POSTs (urlencoded, own token, no query) to `ReleaseReviewedRouteAdmission.signedInRawRoutes`, or to the player profile grant | P2 | CERTAIN |
| B2 | post-detail (L06), old-square post | 我的 tab → 设置 → 我的收藏 (`CheinUI/Sources/L15Account/SettingsScreen.swift:66`) → 帖子 → an old square post (marked `generation=legacy`, `CheinUI/Sources/L02Discover/SavedNotify.swift:613`) | `App/CheinDataL06MessagesLive.swift:80-95` → `session.squareReader` (root transport, `App/AppSession.swift:5078`) → `Core/SquareService.swift:82-85,141-143` (multipart `{id}`, `{owner_type,owner_id,pageNum,pageSize}`) | `ProfileFavoriteDetailRoute` matches (`Core/ProfileFavoritesReadRoute.swift:64-79`), so the `favoriteDetail` branch runs and needs `profileFavoriteSelection` (`App/AppCompositionRoot.swift:3125-3133`); the root transport has none (only `scopedForProfileFavorite`, `AppCompositionRoot.swift:1271-1275`, used by `AppSession.swift:4901-4904`) → `notConfigured` | POST `api/creativesquare/info`, POST `api/comment/list` (and, once open, POST `api/comment/delete` from `CheinDataCommunityLive.swift:65-67` → `Core/SocialActionContracts.swift:287-293`, which no `guardedSend` branch names) | "动态加载失败 · 重试"; retry fails the same way (`notConfigured` → `.network`, `CheinDataL06MessagesLive.swift:148-153`; `CheinUI/Sources/L06Messages/PostViews.swift:162,1348`). New community posts in the same list open fine | read the legacy post through `session.makeProfileFavoriteDetailReader(selection)` (the old screen's scoped reader) in `postDetail(community: false)`; for the comment 删除 either admit `api/comment/delete` (multipart `id`) or hide 删除 on old-square comments (`offersDelete` returns true for them, `CheinDataL06MessagesLive.swift:131-132`) | P2 | CERTAIN (read refusal); LIKELY (delete, follows only once the read is fixed) |

No fault found (checked both ends):
- Settings passport line (`CheinDataL15SettingsLive.swift:84-105`): stamp count is the `albumMetadata` branch (POST multipart, no query; access issued in Release, `AppCompositionRoot.swift:554`); level rides `GrowthNormalReadTransport` (its own route check, L16 owns the detail).
- Settings 注销 Apple nonce (`CheinDataL15SettingsLive.swift:578-583`): `AccountDeleteAppleNonce.request` builds the same form as `builder.make(.appleNonce)`; admitted by `appleNonceAuth` when Apple sign-in is approved, and the delete-by-Apple path is only offered for Apple accounts.
- L06 read/mute: the chat page uses the plain `IMMutation.read` / `.mute` (fields exactly `conversation_id[,muted]`), which `ReviewedProductionFormMutationRoute` rebuilds byte for byte. The reviewed `performOrdinaryRead` / `performOrdinaryMute` (extra `read_to`, `request_id`) would be refused by the same canonical check, but `imExpandedWriter` (`AppSession.swift:6298-6303`) never turns those on. Note for the lead: `channelHostWriter` (`AppSession.swift:2790-2812`) does turn on `ordinaryMuteRequestEnabled` / `ordinaryReadRequestEnabled`; if a live channel page uses it, its mute and read-cursor bodies fail `ReviewedProductionRoutes.swift:270-282`. Not traced to a 1.0 page (L07 / dc-* scope).
- Community comment/post delete, likes, bookmarks (v1): DELETE/POST with a `requestId` body, admitted by the square grant (`ReviewedPlayerWriteLeases.swift:96-101`).

### Not finished (L05, L06, L15)
- L15Chats NPC chat data (shop NPC, AI area) not traced.
- L05 official-route list and finish-route reader transports read only at the call site; `playRead` admission depends on `playReadConfiguration` being issued in Release (`ReviewedPlayerWriteLeases.swift:1863-1878` issues it for player and club roles, so a merchant account sees the journey report without stops) — LIKELY fine, not followed further.
- `channelHostWriter` mute/read bodies (see note above) not tied to a page.

## Group L10-L14 (finished)

Release deployment read: `App/RegionalLaunchConfiguration.swift:62-78,106-107` (China, `productionGatesEnabled` and
`playerWritesEnabled` true, reads incl. `homeAndSearch`, `officialPublicEventCatalogAndDetail`, `contentDetails = .activityAndTopic`).
Almost every L10–L14 service rides `AppSession.compositionTransport` (`App/AppSession.swift:2030`) → `guardedSend`. Passes, points
and invoices use `composition.makeTransport()` (Core gate only), so they are out of scope for the App gate.

### Module tables

| Module | Calls followed | Admitting branch (count) |
|---|---|---|
| L10Teams | 15 | `TeamReadRoute` `api/team/my`, `api/team/info` (id / invite code) (3) · `ReviewedNearbyTeamReadRoute` GET `nearby?lat&lng&radius`, POST `applications`, `my-applications` (3) · player-write branch `teamCommandPaths` with 32-hex `requestId`: `api/team/command` join/quit/kick/disband/join-mode, `/query`, `/cancel` (3), `api/team/create` via `teamCreateBody` (1) · `ReviewedNearbyTeamWriteRoute` apply / withdraw (2) and command `handle` (1) · `OwnedOrderReadRoute` list + `registration/info` (team-create source) (2). **Not sent at all:** applicants read and handle (see D1). |
| L10Pickup | 3 | `api/team/pickup/*`: refused at the Core gate, page shows "off" (`ClubLoopMapping` → `L10PickupFail.off`), behind the server `pickupTeams` switch. No fault (known). |
| L11Checkout | 9 | `SignedInContentDetailReadRoute` `api/activity/info`, guest (nil token) and signed in (2, incl. sheet refresh `RegistrationSheetView.swift:2052`) · `officialPublicEventReadSelection` official detail (1) · player-write `playPaths` `api/official/signup-command{,/query,/cancel}` (3) · player-write `registrationWaitlistPaths` + `waitlistScopeBody` `api/club/event-ops/waitlist/{status,join,cancel}` (counted in sheet) · host cancel preview/cancel: closed (`hostCancelAccess` nil while `ReleaseMoneyWriteSwitch.hostCancelRefundEnabled` off, button hidden) (2, no fault). |
| L11 sign-up sheet | 10 | `AccountComplianceCompositionRoute` POST `api/compliance/consents` AGREE (sorted JSON) (1) · `ReviewedPlayerReadRoute` `api/registration/quote` (flat JSON) (1) · player-write `registrationCreateBody` free `api/registration/create` (1) · `OwnedOrderReadRoute` `registration/info` read-back + `registration/list` uncertain-order check (2) · waitlist status/join/cancel (3) · participants `api/user/address/{list,info,action,delete}` via the dedicated `ProfileParticipantTransport` (`App/AppCompositionRoot.swift:2281`) (1 group) · coupon usability uses `makeTransport` (Core only) (1). Payment readiness: section not drawn while payment closed (`RegistrationPaymentReadinessSection.swift:31`). Free sign-up path is admitted end to end. |
| L12Passes | 2 (+ Core-only) | `ReviewedPlayerReadRoute` `api/registration/my-joined` (no body) (1) · `OwnedOrderReadRoute` `registration/info` (1). Product, orders, gifts, redeem, library: `PlatformPassReadOnlyTransport(makeTransport())` — Core gate only. Purchase closed. |
| L13Orders | 11 | `OwnedOrderReadRoute` list (paged) / detail (3) · `ReviewedProductionFormMutationRoute.accepts` `api/registration/cancel` `{id}` (1), `api/coupon/qr-token`, `api/coupon/status` (2) · `ticketWalletList` branch (1) · `ReviewedOrientOfficialRoute` read via `ReviewedTeamLobbyAndSeatsReadRoute` GET `seat-invitations/mine` (1) · player-write `api/verify/dyncode/issue` (registrationId [+seatNo]) (1) · `ProfileOwnedCouponReadRoute` `api/coupon/myrecvlist` (list and by id) (2). Refund: `canDispatch` false while `ReleaseMoneyWriteSwitch` refund is off → "此版本暂不支持该操作，请联系客服" (`CheinDataL13OrdersLive.swift:620`) — says so, no fault. |
| L14Wallet | 2 (+ Core-only) | `WalletHistoryReadRoute` `api/withdrawal/list` urlencoded page (1) and `api/user/info` contract (1). Points ledger and invoices: `makeTransport` (Core only). |

### Findings

| # | Page id | Tap path from a tab | Call (file:line) | Refusing gate (file:line) | Method path | Player sees | Smallest repair | Sev | Conf |
|---|---|---|---|---|---|---|---|---|---|
| D1 | team-detail (my-teams, L10) | 漫游 tab → 我的队伍 (`L01Frame/L01Roam.swift:1024`) → a team you lead that is recruiting (公开招募) → 队伍详情 | `App/CheinDataL10TeamsLive.swift:498-506,520-522` → `App/MPGap/AccountPublish/AccountPublishR8Mounts.swift:18-19`, `AccountPublishGapViews.swift:318-319` | App-side: `AccountPublishContractLane.isInstalled` is false in every build — its only `install(session)` call was removed in b5040145e ("Retire the old Questify screens"); no caller remains (`AccountPublishGapViews.swift:285`). `applicantsAdmitted` is false, so `teamApplicants` returns nil and `handleApplicant` returns `.notSent` before any request. Both routes would pass the App gate (`ReviewedNearbyTeamReadRoute` POST applications, `ReviewedNearbyTeamWriteRoute.acceptsContractHandle`) and the Core gate. | POST `api/team/applications` `{teamId}`, POST `api/team/command` action `handle` | The 我的队伍 row shows the pending count / unread badge (read through the nearby lane, `CheinDataL10TeamsLive.swift:70`), but on 队伍详情 the 入队申请 block never appears (`CheinUI/Sources/L10Teams/TeamLiveViews.swift:636,825`). The leader cannot approve or decline; players who applied stay "待审核" until the application expires. Nothing else in 1.0 sends `handle` (no other `L10TeamsData` method). | Install the lane on the production session again (`AccountPublishContractLane.install(session)` where `CheinDataLiveRegistry.register` runs), or give `L10TeamsLive` its own sender over `session.runtimeHTTPTransport` | P1 | CERTAIN |

Note for the other readers (outside L10–L14): the same uninstalled lane also gates `App/AccountComplianceViews.swift:67-162`, `App/MemberHomeHeader.swift:334,504` and `App/MPGap/AccountPublish/AccountPublishR8Mounts.swift:734,985`; check whether those are live 1.0 pages.

No other L10–L14 call that passes the Core gate is refused by the App transports. Checked closely: GET with a query (`api/team/nearby`, `seat-invitations?registrationId`) both have an early-gate admission; POST with an empty body (`api/registration/my-joined`, `api/team/my-applications`) are admitted by `ReviewedPlayerReadRoute` / `ReviewedNearbyTeamReadRoute`, not by the player-write rule that needs a body; guest calls (activity detail, official detail) are admitted by `SignedInContentDetailReadRoute` / `officialPublicEventReadSelection`.

### Not finished (L10-L14)

- Request bytes were matched to the route checks by reading the builders, not by running them; byte-exact canonical checks (`TeamCreateWriteBody`, `ProfileParticipantRoute` list with no body / no Content-Type, withdrawal urlencoded body) were read, not executed.
- L11 official sign-up bodies (`PlayerGapService` signup-command) were followed to the player-write branch by path and non-empty body only.
- L12 / L14 / invoice calls that use `makeTransport()` were not re-walked (Core gate only, covered by the earlier reader).
- G6 promotion section in the sign-up sheet: no `g6Capabilities` environment on the L11 sheet, so I took it as hidden; not traced further.

## Group L16-L20 (finished)

Release build assumed: China, `productionGatesEnabled`, `playerWritesEnabled` (`App/RegionalLaunchConfiguration.swift:60-78`).
"guardedSend" is `CompositionHTTPTransport.guardedSend` (`App/AppCompositionRoot.swift:2672`); the early query gate is the
`guard ownMedia || ...` at `App/AppCompositionRoot.swift:2772`; the player-write lease is
`ReviewedProductionFormMutationRoute.acceptsPlayerWrite` (`App/ReviewedPlayerWriteLeases.swift:34`).

| Module | Calls followed | Admitting branch (count) |
|---|---|---|
| L16Growth | 12 | `GrowthNormalReadTransport` (own transport, `App/GrowthNormalReadCompositionTransport.swift:16`; center, play/growth, my-completed: 3); leaderboard: `offersLeaderboard` false for the anonymous contract, entry hidden (`Core/GrowthCenterService.swift:21-28`) (1, no send); profile badges via ReviewedPlayerReadRoute `api/badge/wall-v2` (1); invite history `ProfileInviteHistoryReadRoute` (1); report progress / score appeal: dedicated `make*Transport` (2); complaint topics / mine: `ReleaseReviewedRouteAdmission` (2); complaint report: `wp06PartialPageDecision` (`ReviewedPlayerWriteLeases.swift:1036`) (1); video bounty: `composition.makeTransport()`, Core gate only (`App/VideoBountySession.swift:228`) (1 service) |
| L17Topics | 16 | topic list / detail (guest and signed in): final `else` `reads` list and `SignedInContentDetailReadRoute` (2); template home / list / info: `PublicPlayTemplateReadRoute` (3); topic-template list / info: `PublicTopicTemplateReadRoute` (2); wallet: `WalletHistoryReadRoute` (1); my projects `api/project/my`: ReviewedPlayerReadRoute (1); own shelf / own template: `TemplateShelfReadRoute` (2); guide docs (1, ProfileGuideReadRoute); author-myinfo: play grant (1); **refused: theme history (1, E1), template draft copy (1, E2)**; self-play start: registration branch (1) |
| L18Publish + L18TopicSend | ~20 at the App gate | publish precheck: empty-body exception + `publishingDecision` (1); publishing reads / writes: `ProjectEditCompositionRoute` or `publishingDecision` (~8); place-country: `ProjectEditCompositionRoute.placeCountry` (1); visit-config GET: play grant (1); publication check / status: `ProjectExactReadRoute` (2); owned clubs `api/club/my`: ReviewedPlayerReadRoute (1); partner read `api/club/detail`: ReviewedPlayerReadRoute (1); template draft / publish: dedicated `makeL18TemplateWriteSend` (`AppCompositionRoot.swift:2258`) (2); categories `api/common/dict` branch (1); cover / identity: dedicated transports (2) |
| L19Games / Finish / CityPlay / Report / CityPet | ~18 | nodes / route-state: `PlayReadRoute` branch (2); team-progress, contact, run-session, advanced/*: `playRuntimeReadPaths` + `isPlayGrantPath` query pass (5); leaderboard: `playFinishAndProfilePaths` GET (1); tag revoke: bodiless tag write (1); lead broadcast / arrive: play grant form POST (2); run save / answer / arrive: play grant (≥4); finish report and city play: `composition.makeTransport()`, Core gate only (`App/ReviewedPlayerJourneyLeases.swift:35-39`) (2); report: DEBUG only (no Release sender); city pet: L05 readers (other group) |
| L20Play | 4 | node detail GET `api/city/nodes/{id}`: manual-map branch (`AppCompositionRoot.swift:3527`) when a roam area is selected (1); photo: `RoamLiveWriteTransport` `.writes` uploadOSS (1); complete: play-write roamExtras `api/city/nodes/{}/complete` multipart (1); re-read (1) |

Findings (both ends read):

| # | Page id | Tap path | Call (file:line) | Gate (file:line) | Method path | Player sees | Smallest repair | Sev | Conf |
|---|---|---|---|---|---|---|---|---|---|
| E1 | topic-detail (L17) | any theme card → 主题详情, signed-in player who has played it | `App/CheinDataL17TopicsLive.swift:325` → `Core/TopicService.swift:81-86` (GET built at :96-101, query `topicId`, `limit`, optional `beforeSessionId`) | Core admits it (`ChinaReviewedRouteCapability.swift:1804`, :2584), but guardedSend's early query gate has no branch for it: not in `admitsPlayerWriteQuery` (`AppCompositionRoot.swift:2608-2616`), not a play-grant path (only `api/play/history` is, `ReviewedPlayerWriteLeases.swift:866-875`), not `PlayReadRoute` (nodes / route-state only) → `notConfigured` at `AppCompositionRoot.swift:2772` | GET `api/play/theme/history?topicId=&limit=` | the 游玩记录 row and its menu item never appear; a failed read is silent by design (`CheinUI/Sources/L17Topics/L17Runs.swift:123-140`, `Topics.swift:495-500`); 战报 card (`api/play/theme/card`, same gap) unreachable | add `api/play/theme/history` and `api/play/theme/card` (GET, no body) to the play grant read paths (`playRuntimeReadPaths`) | P3 | CERTAIN |
| E2 | template-detail (L17) | 我的 → 我的项目 → 模板 → own template → 更多 → 复制为新模板 → 确认 | `App/CheinDataL17TopicsLive.swift:381-383` → `Core/ProjectEditSharedTemplate.swift:90-106` → `Core/PlayerCapabilityClient.swift:106-110` over `compositionTransport` (`App/PlayerCapabilityHost.swift:7-10`) | Core admits `/api/template/draft` (wired, `ChinaReviewedRouteCapability.swift:2664`); no guardedSend branch names it: not in any player-write grant set (only the dedicated `makeL18TemplateWriteSend`, `AppCompositionRoot.swift:2258-2262`), so the request ends in the final `else` (`AppCompositionRoot.swift:3733-3736`) → `notConfigured`. The source read `author-myinfo` passes (play grant). | POST `api/template/draft` (JSON copy payload) | "结果未确认，请到我的项目查看" (`CheinUI/Sources/L17Topics/Templates.swift:148`); nothing was created, so 我的项目 shows no copy; every retry ends the same | send the copy through the 创建玩法 write approval (`makeL18TemplateWriteSend` with the draft path), or add `api/template/draft` JSON POST to the player-write lease | P2 | CERTAIN (gate) / LIKELY (tap path reach) |

Related, not verified on the page end: the project editor's bound-template "另存副本" and `postDraft` (`App/NativeSessionServices.swift:86-101`) use the same
`playerCapabilityClient` POST `api/template/draft` and meet the same refusal.

No fault (checked):
- `POST api/activity/publish_precheck` with an empty form body: explicit empty-body exception (`ReviewedPlayerWriteLeases.swift:187`) and `publishingDecision`.
- L16 leaderboard: anonymous contract `.missing`, entry hidden (`Core/GrowthCenterService.swift:21-28`).
- L19 city channel, game report: already known (earlier report).
- `api/play/content-manifest` GET (no App admission) has no live caller (`PlayOfflinePackModel` is never built).

### Not finished (L16-L20)
- L18 publish: per-field body shapes of `ProjectEditCompositionRoute` vs the topic send envelope were not compared byte by byte; dedicated transports
  (cover, publisher identity, template authoring) taken as admitting by construction.
- L19 PlayExperienceService: not every capability (`.journey` dispatch, director console, orient) walked; director console is club-only and was skipped.
- L20 node detail with no roam area selected (deep link / scan entry): `api/city/nodes/{id}` then has no branch (manual-map needs a selected area);
  entry paths into poi-challenge without an area were not traced.
- L17 wallet / earnings pages (`WalletHistoryReadRoute`) taken as admitting by route name; body shapes not compared.

## Complete list, P1 first

Every call here passes the Core gate but is refused, or never sent, on the App side in a Release build.

1. **P1 D1** team-detail (L10): the leader's 入队申请 block never appears and approve or decline is never sent.
   `AccountPublishContractLane` is never installed, because its only install call went in b5040145e. Applicants stay pending. CERTAIN.
2. **P2 A1** activity-list (L02), 我的 tab: GET `api/official/my-events` has no `guardedSend` branch. The tab shows "活动加载失败 · 重试". CERTAIN.
3. **P2 B1** profile-edit (L15), 绑定手机号 (shown when the server switch is on; the same flow is reused from checkout):
   POST `api/account/phone/link` and `/confirm` have no `guardedSend` branch. The SMS code is sent, then "手机号绑定暂不可用". CERTAIN.
4. **P2 B2** post-detail (L06), old-square post opened from 我的收藏: `api/creativesquare/info` and `api/comment/list` need the
   favorite selection, and the root transport has none. The page shows "动态加载失败 · 重试". CERTAIN. The 删除 of a comment
   (`api/comment/delete`) would be refused next. LIKELY.
5. **P2 E2** template-detail (L17), 复制为新模板: POST `api/template/draft` over the general transport is refused. The page
   shows "结果未确认". CERTAIN at the gate, LIKELY for the tap path.
6. **P3 E1** topic-detail (L17), 游玩记录: GET `api/play/theme/history` (and `theme/card`) is refused at the early query gate.
   The row is silently missing. CERTAIN.

Nothing needed "ask in private".

## Not finished (whole run)

- L07Discord dc-* pages: not traced. A note for whoever takes them: `channelHostWriter` turns on mute and read bodies that
  `ReviewedProductionFormMutationRoute` would refuse (group L05/L06/L15 above).
- Other users of the uninstalled `AccountPublishContractLane` (`App/AccountComplianceViews.swift:67-170`,
  `App/MemberHomeHeader.swift`, `App/MPGap/AccountPublish/AccountPublishR8Mounts.swift`): no 1.0 tap path checked.
  The L15 Settings adapter uses the coordinator, not these views.
- `GET api/official/can-publish`: same reader as A1, but called only from `App/OfficialEventsBrowserView.swift:223`.
  No live 1.0 tap path checked.
- L20 node detail opened with no roam area selected (deep link or scan): `api/city/nodes/{id}` may have no branch. Not traced.
- Request bodies were matched to the byte-exact checks by reading them, not by running them. L18 topic-send bodies were
  not compared field by field.
- L15Chats NPC chat (AI area) and the L19 director, orient and journey dispatch paths were not walked.
