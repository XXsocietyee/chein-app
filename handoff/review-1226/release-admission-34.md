# Release admission review, build 34 (in progress)

Material: origin/ui/batch-1222-b34-app at a28438c00, diff against origin/ui/batch-1222-b32, open PR heads 1592, 1593, 1601 (none of the three is joined into b34). Read only; no app file changed.

## Step 1: how a request is admitted in Release

- Every app request goes through `send` (App/AppCompositionRoot.swift:2626), which calls `guardedSend` (App/AppCompositionRoot.swift:2672). Under `#if DEBUG` only a log line is added on refusal (2627-2634); the gate is the same in Release.
- Order inside `guardedSend`:
  1. TEST host community reads and TEST host signed-in routes (2680, 2690): only on the TEST host, so they do not count for Release.
  2. Narrowed merchant scopes (2693-2706): when a merchant-only scope is active, everything else is refused.
  3. `ReleaseReviewedRouteAdmission` (2707-2712): needs China market, `productionGatesEnabled`, `playerWritesEnabled`, a signed-in viewer of role player, club or merchant (merchant workbench reads need merchant, except `api/merchant/access/me`), the viewer's own token (`sendSignedInRoute`, 2662). Per-route body rules: Core/ReleaseReviewedRouteAdmission.swift:287-344 (bodyless reads, blacklist JSON plus audit header, privacy analytics, one fixed click body, one-field `conversation_id` form).
  4. Guest community reads without Authorization (2714-2721).
  5. The early guard (2772): a request with a query string is refused unless one of the listed matchers accepts it.
  6. Per-route branches with approvals and grants after 2772 (phone, Apple, password, phone link, reward pledge, merchant scopes, and so on), using the issuers in App/ReviewedPlayerWriteLeases.swift, App/ReleasePlayerReadLeases.swift, App/MPFirstClubApprovals.swift and the production table in Core/ChinaReviewedRouteCapability.swift.
- App/AppCompositionRoot+ReviewedRoutes.swift: exact allowlists for orient, official, preset routes, host cancel (form rebuilt byte for byte, 86-115) and team report (121-124), plus nearby team reads (142-177).

## Open PR heads (not joined into b34)

- pr/1592, P2, CERTAIN (checked by me): 我的 → own profile → 帖文 calls `POST api/club/post/feed` with body `{"scope":"all","author":"me","limit":20}` (pr/1592:Core/MPGap/AccountPublish/AccountPublishGapModels.swift:476, caller pr/1592:App/CheinDataL15AccountProfileLive.swift:181-197). The only matcher, `ClubCommunityReadRoute` (pr/1592:Core/ClubCommunityReadRuntime.swift:92-100), wants exactly `scope` and `limit` (2 keys) without `beforeId`, so the request is refused and `selfClubPosts` returns nil. The player sees no club posts and no error. Smallest repair: admit `author:"me"` as its own exact body in `ClubCommunityReadRoute` and gate the call like the home feed, or leave the call out of Release.
- pr/1593, P3, LIKELY (helper finding, not rechecked): `prepOpen` (pr/1593:App/CheinDataL17TopicsLive.swift:1534) does not check the role. `GET api/play/setup` is admitted only through the player grant, which goes to player and club roles (App/ReviewedPlayerWriteLeases.swift:1107). A merchant account holding a ticket would see 开局前准备 · 加载失败 · 轻点重试 every time. Repair: hide the row for other roles. pr/1593 also admits `POST api/orient/safety/check` with exactly `{"topicId":N}` (pr/1593:App/AppCompositionRoot+ReviewedRoutes.swift:122), which closes the theme safety gap that b34 has.
- pr/1601: adds no route. The walk picture trim happens on the phone only.
- None of the three opens anything that must stay closed in 1.0. One fetch path in pr/1592 needs a privacy look: ask in private, CheinUI/Sources/L05Journey/JourneySettleLive.swift.
