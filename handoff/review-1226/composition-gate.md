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
