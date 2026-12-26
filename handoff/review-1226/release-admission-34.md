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
