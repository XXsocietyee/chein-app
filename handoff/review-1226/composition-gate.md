# Batch 32 · App composition gate (Release) for the live pages

Commit read: `915faa21f8a1f10d139b1ccd22d7ddc74d08c8b8` (head of `ui/batch-1222-b32`, fetched 2026-12-26 UTC).
Follows `handoff/review-1226/live-links.md` (branch `review/b32-live-links-1226`): its F1-F9 are not repeated; F2 was withdrawn.
Method: git grep and reading only. `#if DEBUG` code and the pages closed in 1.0 are not counted. Status: **in progress** (pushed per module group).

## The App gate, as read

Almost every service of `AppSession` is built on `composition.transport()` (`App/AppSession.swift:7166`, used from :7175),
a `CompositionHTTPTransport`; its `send` calls `guardedSend` (`App/AppCompositionRoot.swift:2672`) in Release too
(:2627-2639), and its `underlying` is `ChinaReviewedProductionTransport` (`App/RegionalLaunchConfiguration.swift:212-219`, via `AppCompositionRoot.swift:702-704`), so a call must pass **both** gates.

Order of `guardedSend` (Release, China, production gates and player writes on):

1. :2673 merchant-desk anchor scope; :2680/:2690 TEST-host-only admissions (not Release).
2. :2696-2706 narrowed merchant scopes (only when that scope is the transport's own).
3. :2708 `ReleaseReviewedRouteAdmission.admitsSignedInRoute` (`Core/ReleaseReviewedRouteAdmission.swift:36-126`, 228-272):
   signed-in, own token, role player/club/merchant → sent with no further check.
4. :2714 guest community reads (five `@Anonymous` routes, no Authorization).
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
