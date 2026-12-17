# Cloud data lanes (12-16) — wire every native page to real data, retire the old screens

The owner approved retiring the old Questify screens. The native UI (CheinUI) is now the app's only root
(branch `swift/cheinui-only`). But 103 page ids still open an **old screen** when signed in: CheinUI calls
`CheinSessionPage.path(for:)` (CheinUI/Sources/CheinRoute/CheinRoute.swift), the app answers with
`NativeSessionDestination` / `MPParityRoute.nativeEntry` / `MPReviewedPageScreen` / `Session…View` in
`App/QuestifyApp.swift`. Your job: make each of your lane's bridged pages show **its own native page with
real data**, so the bridge entry and the old screen can be deleted.

## Setup
- `git fetch origin '+refs/heads/swift/cheinui-only:refs/remotes/origin/swift/cheinui-only'`
- Branch `cloud/data-<LANE>[-<part>]` from `origin/swift/cheinui-only`. Draft PR into `swift/cheinui-only`. Never merge, never push to `swift/*`.
- You cannot compile (Linux). Keep every change type-checkable: explicit types, no clever generics, lane-prefixed names.

## Pattern (do exactly this)
1. **Find the old path.** For each bridged page id, find what the app opens today: follow `CheinSessionPage.path(for:)` → `NativeSessionDestination` / `MPParityRoute` in `App/QuestifyApp.swift` → the old view → which `AppSession` methods and `Core` readers/services it calls (tokens, request types, response types, error handling, paging, writes).
2. **Lane protocol** (in your lane module, file `Sources/<Lane>/<Lane>Data.swift`): `@MainActor public protocol <Lane>Data: AnyObject` with async methods returning **your lane's own value types** (reuse or extend your existing fixture structs; no Core types — Core is compiled into the app target, not visible to CheinUI). Use `CheinLoad<T>` (CheinRoute) for loading / empty / failed. Writes (submit, cancel, follow, pay intent…) are async methods returning a result enum.
3. **Page reads live data**: `CheinData.resolve(<Lane>Data.self)`; when `nil` (previews, CheinHost, tests) keep today's sample data, so every prototype state still renders. Map `CheinLoad` to the page's existing loading / empty / error states. Keep all prototype layout, motion, gestures, haptics, copy (zh + en).
4. **Live implementation in the app**: new file `App/CheinData<Lane>Live.swift` (top level of `App/`, so the project generator picks it up). `@MainActor final class <Lane>Live: <Lane>Data` built from `AppSession` and the same Core readers the old screen used, mapping Core responses into your lane types. Add `@MainActor enum <Lane>LiveRegistration { static func register(_ session: AppSession) { CheinData.register(<Lane>Data.self, <Lane>Live(session: session)) } }`. Do **not** edit QuestifyApp.swift — the integrator wires all registrations.
5. **Do not** edit `CheinRoute.swift`, `CheinDesign`, `CheinAssets`, `CheinApp`, or delete old App views. In the PR description list: page ids now fully native (to remove from `CheinSessionPage`), old views that are no longer needed, and anything you could not wire (with the reason).
6. Never touch production data. Writes go only through existing Core services; no new endpoints. Keep guest (signed-out) behaviour: pages that need sign-in show the prototype's signed-out state and the deferred sign-in, as today.
7. Commit per page: `data <LANE> <page-id>: <what is live now>`; push often.
8. **Compile until green (pre-build).** Open the draft PR early. Every push runs the `CheinUI compile check` workflow
   on a macOS runner (jobs `cheinui` and `app`). Read its result with
   `gh pr checks <PR>` and the errors with `gh run view <run-id> --log-failed | grep "error:"`; fix and push until both
   jobs pass. A PR is done only when the check is green.

## Assignments
- L01Frame (7): roam clubs post-feed template onb-stamp impact-month impact-memory 
- L02Discover (11): home-feed topic-list activity-list search search-results search-map square my-likes notifications notify-settings scan-entry 
- L03RoamLive (4): roam-start roam-map roam-nearby official-routes 
- L04Passport (7): roam-passport roam-history city-stamp tools-monthly-recap tools-goals tools-anniversary tools-export 
- L05Journey (6): journey-promo journey-xmas p3-badge-wall p3-stamp-album p3-stamp-camera p3-object-cards 
- L06Messages (3): im-list post-detail post-compose 
- L08Clubs (3): club-apply club-create club-enroll 
- L09ClubOffice (2): club-workbench club-settlement 
- L10Teams (2): team-join my-teams 
- L12Passes (9): market market-pass market-pass-order market-membership market-library market-gift pass-reveal participation-list participation-detail 
- L13Orders (7): order-list order-detail refund ticket-wallet ticket-detail coupon-wallet coupon-detail 
- L14Wallet (7): invoice-list invoice-apply invoice-detail invoice-titles invoice-title-edit points-history withdraw-history 
- L15Account (13): follow-list-followers user-profile-self profile-edit crop follow-list address-list address-edit settings about marketing privacy legal deregister 
- L16Growth (9): badges growth leaderboard video-bounty report-list report-detail complaint appeal invite 
- L17Topics (5): info-guide earnings income-detail earnings-analysis template-shelf 
- L18Publish (6): publish-template publish-activity publish-topic topic-pricing-partner topic-merchant-info topic-merchant-apply 
- L20Play (2): play-circle poi-challenge 

Split lanes (each part does only its pages; shared lane files: keep edits minimal and list them in the PR):
- **L02Discover-a**: home-feed topic-list activity-list search search-results search-map
- **L02Discover-b**: square my-likes notifications notify-settings scan-entry
- **L15Account-a**: follow-list-followers user-profile-self profile-edit crop follow-list address-list address-edit
- **L15Account-b**: settings about marketing privacy legal deregister

## Core tests lane (`cloud/data-core-tests`)
CI run 49552162858 on `02e942ee9` failed in `native (core)`: MistEngineTests (148, 265, 287), NearbyTeamTests 191,
OwnerDecisionGuardTests 168, MemberReportProgressC6ReadTests 282–283. (The `forge_*` / `raw_mutate` compile errors are
intended compile-failure checks — leave them.) `swift test` runs on Linux for the `QuestifyCore` package: reproduce,
fix the code or the outdated test (say which, and why), and keep the owner decisions in `handoff`/docs intact.

## State-gap lanes (`cloud/states-<area>`)
Some player-facing pages do not cover all their conditions even in the prototype. Example from the owner: the club
director console — 俱乐部管理 (`club-workbench`, only `normal`/`error`) and the club page's 管理 tab
(`proto/pages/clubs-a/detail.js` `managePane`, owner/admin only) have no loading / empty (no projects, no members,
no events) / offline / no-permission / signed-out / removed-admin conditions.
For your area: list every page and state the player can actually reach (roles, sign-in, network, empty data, failure,
permission, expired/removed objects, first use) and compare with the states the prototype defines
(`Proto.page({ states })` and the native `CheinPageSpec`). For each missing condition:
1. add it to the HTML prototype (`proto/pages/**`, same patterns as existing pages: `ui.skeleton`, `ui.empty`,
   `ui.offline`, `ui.noPermission`, state boxes with one forward action, owner rules in `handoff/docs/03-Owner-Decisions.md`);
2. add the same state to the native page (lane `pages`/`CheinPageSpec` + view);
3. list each added state in the PR with a one-line reason so the owner can approve the design.
Areas: **clubs** (L08 + L09 + L10: club detail incl. 管理 tab, workbench, members, office pages, teams);
**play** (L03, L05, L19, L20: roam, journey, games, play); **account** (L06, L11–L15: messages, checkout, passes,
orders, wallet, account); **create** (L16–L18 + L01/L02 roots: growth, topics, publish, home, discover).

## CI note (12-17 06:12Z)
The first version of `.github/workflows/cheinui-compile.yml` was invalid YAML (every run "failed" in 0 s with
"workflow file issue"). Fixed on `swift/cheinui-only` at 1bc6ebd7d. Run `git fetch origin swift/cheinui-only &&
git merge origin/swift/cheinui-only` on your branch and push; ignore any 0-second "push" failures from before that.
The real result is the `pull_request` run of "CheinUI compile check" (jobs `cheinui` and `app`).
**Queue (06:25Z):** macOS runners are limited (~4 at once) and 24 lanes share them; the check is now one job (`app`).
Do not wait for it longer than 20 minutes in total. If it hasn't finished by then, finish your work, write
"compile: pending" in the PR body, and end. The owner's session compiles the merged batch and sends errors back.

---

# Wave 2 (12-17) — no old screen left behind a signed-in page

State after wave 1 (all 24 PRs merged into `swift/cheinui-only`, app builds green):
- `App/CheinDataLiveRegistry.swift` registers every lane's provider for a signed-in session (already wired).
- `CheinSessionPage.nativeWhenLive` (CheinRoute.swift) lists the 89 ids whose native page reads live data;
  the central router `CheinRoutedPage` skips the old screen for them via `pathUnlessNative(for:)`.
  You may now **add your lane's ids to `nativeWhenLive`** (only that set; nothing else in CheinRoute.swift).
- Lanes still call `sessionPage(...)` / `CheinSessionPage.path(for:)` from inside their own catalogs, often with
  a *borrowed* id (e.g. L17 `topic-detail` → `topic-list`'s old screen, L16 `badge-3d` → `badges`,
  L08 `club-detail` / `club-members` / … → `pages/talent/list/index` or `pages/club/workbench/index`).

Your job, for your lane (same rules 1–8 as wave 1: lane protocol + live impl in `App/CheinData<Lane>Live.swift`,
register in your existing `<Lane>LiveRegistration`, no production writes, keep fixtures when nothing registered,
compile until green — but don't wait more than 20 minutes on the macOS queue, see the CI note above):

1. Find every path in your lane that still shows an old screen **when signed in with live data registered**
   (grep your lane for `sessionPage(` and `CheinSessionPage.path`). For each page reached that way, make the
   native page read live data and stop bridging, or write down why it can't be done yet.
2. The leftover ids below. Where a Core service already does it (uploads, editors, redeem codes), call it from
   your live provider; never invent endpoints.
3. PR body: a table `page id | now native? | Core path | what's not wired + why`.

| lane | leftover work |
|---|---|
| L01Frame | anything still bridged; `impact-memory`, `onb-stamp` — do NOT build, list only (owner decision) |
| L02Discover | `notifications` (+ any bridged page) |
| L03RoamLive | `roam-map`, `roam-start` live (walk start / map read paths the old roam screen uses) |
| L04Passport | `city-stamp` |
| L05Journey | anything still bridged |
| L08Clubs | `club-detail`, `club-members`, `club-mine`, `club-badges`, `club-edit`, `club-join-requests`, `club-roles`, `club-group-code`, `club-notify`, `club-transfer`, `club-ai-plan`, `club-topic-detail`, `club-topic-story` — whatever still opens the host club screens. Split into commits per page. Keep the states-clubs gap states (they are merged). |
| L09ClubOffice | `club-checkin`, `club-customers`, `club-customer-detail`, `club-event-ops`, `club-governance`, `club-payout` |
| L13Orders | `coupon-detail` redeem code (port `CouponCodeCoordinator` usage: permits, confirm, polling, QR) |
| L15Account | `crop` + avatar / photo uploads (the Core upload pipeline `ProfileAvatarDependencies`), profile-edit uploads |
| L16Growth | `video-bounty` with campaign params, `appeal` on bounty entries, borrowed ids (`badge-3d`, `collection-book`, `orient-score`, `character`) |
| L17Topics | `topic-detail`, `topic-tickets`, `template-detail`, `topic-preview`, `topic-template-detail`, `project-detail`, `info-detail`, `my-projects` |
| L18Publish | `publish-activity` cover upload, `publish-topic` submit via `ProjectEditCoordinator`, `topic-merchant-info`, `topic-merchant-apply`, `topic-pricing-partner` (pass ids through params) |
| L19Games | anything still bridged |
| L20Play | `play-session` and anything still bridged |

Branch `cloud/data2-<Lane>` from `origin/swift/cheinui-only`, draft PR into `swift/cheinui-only`.

**Wave 2 note (07:50Z):** when a call site bridges a page **as itself** (the id is the page's own id), use
`CheinSessionPage.pathUnlessNative(for:)` — it returns nil for ids in `nativeWhenLive` while live data is
registered, so the native page renders. Keep `path(for:)` only for borrowed ids. Found on the simulator: the
Posts/Clubs/Roam root tabs still showed the old Square screen because L01 used `path(for:)` (fixed in L01 Catalog).

---

# Wave 3 (12-17) — the pages wave 2 left

Wave 2 is merged (app builds green). Same rules as waves 1–2 (lane protocol, live impl in `App/`, fixtures
when nothing registered, add finished ids to `CheinSessionPage.nativeWhenLive`, use `pathUnlessNative` for a
page's own id, no production writes, don't wait >20 min on CI). Branch `cloud/data3-<name>`, draft PR into
`swift/cheinui-only`, table `page id | now native? | Core path | not wired + why`.

| routine | pages |
|---|---|
| L08-admin-a | `club-roles` (governance `.roles` + assignRole / revokeRole), `club-notify` (notificationPreview / sendNotification / retryNotification), `club-badges` (`clubBadgeHost` → ClubBadgeManagementFlow, keep its approval gate + request journal) |
| L08-admin-b | `club-edit` (ClubOperations `.club(id)` + `AppSession+ClubProfileMedia` logo/cover uploads; **dissolve stays behind the existing governance confirm, no new money paths**), `club-ai-plan` (ClubAIDesignFlow), `club-group-code` (pass `activityId` through params from the events page) |
| L03-walk | `roam-session`: the live walk on `RoamLiveSessionController` (start/pulse/pause/finish, consent, GPS track, presence, place visits, settlement, Live Activity). Port in steps; keep the old screen reachable behind a flag until each step compiles. |
| L18-merchant | `publish-topic` full submit through `ProjectEditCoordinator` (media, rewards, chapters), `topic-merchant-info` (`MerchantContentService.load(.project(topicID:))`), `topic-merchant-apply` (`MerchantContentCoordinator` review/confirm + photo uploads) |

Not in scope (owner decisions pending): `club-transfer` 48 h accept/withdraw flow, `impact-memory`, `onb-stamp`.

---

# CI-retire lane (12-17)

Commit b5040145e retired the old Questify screens: `SessionRootView` gone, 139 app files + 79 unit-test files
deleted, the 423 legacy UI tests replaced by `Tests/AppUITests/NativeShellSmokeUITests.swift`. The app target
builds green. Your job (branch `cloud/ci-retire`, draft PR into `swift/cheinui-only`):

1. Make the repo's CI tooling agree with the deletions: `tools/current_ci.py check`,
   `python3 -B -m unittest tools.tests.test_current_ci tools.tests.test_current_native tools.tests.test_export_current_ui_audit`,
   `tools/check_scaffold.py`, `tools/export_current_ui_audit.py` (`WANTED`), any manifests/declarations/docs
   listing deleted files, test classes or UI test methods. Remove entries for deleted things; do not re-add files.
   `.github/workflows/native-ios.yml` must plan with the one smoke UI test. Mark `parity-shots.yml` retired
   (its `ParityShotsUITests` is gone) — keep the file, make the job a no-op that explains why.
2. `Tests/ContractChecks/*.py` (`python3 -m unittest`): every check that asserts on deleted files/strings —
   delete the assertion if it guarded a retired screen; keep everything about Core, auth, privacy, money.
3. Unit-test target compile: tests that reference deleted app types. Remove only those test methods (or whole
   files when nothing else is left). Never delete Core tests that don't touch deleted App types.
   You can't compile Swift on Linux: grep each deleted type name (from `git show b5040145e --stat` + the
   deleted files' declarations) across `Tests/` and fix references. List anything uncertain in the PR body.
4. All the python checks above must pass locally before you finish. Don't wait on the macOS queue.

---

# Wave 4 (12-17) — Linux-side checks + state parity audits (no macOS needed)

Branch `cloud/w4-<name>` from `origin/swift/cheinui-only`, draft PR into it. Don't wait for macOS CI.

## contract-triage
`python3 -m unittest discover -s Tests/ContractChecks -p 'test_*.py'` currently: 331 failures / 413 errors of 6214.
Baseline: run the same at commit `5a5c0920b` (before the old-screen retirement, `git worktree add` it).
Fix only **regressions** (fail now, pass at baseline): if the check guarded a deleted old screen/file, delete
that assertion or test; if it guards Core/auth/privacy/money/production safety, keep it and fix the
reference. Then `tools/current_ci.py check`, its unit tests and `tools/check_scaffold.py` must pass (the
ci-retire branch started this; build on whatever is merged). PR body: regression list before/after, and the
pre-existing failures you left alone (count by file).

## parity-<area> (area = home+discover+messages | roam+play+passport | clubs+teams+office | account+orders+wallet+create)
For every page id in your area's lanes (`CheinUI/Sources/<Lane>/pages.txt` + `CheinPageSpec` states) compare
the prototype (`proto/pages/**`, `Proto.page({states, sheets, render, bind})`) with the native page:
1. every prototype state exists natively and renders the same content blocks (title, sections, buttons, copy zh+en);
2. every interaction in `bind` (tap targets, sheets, long-press menus, swipe actions, haptic names) exists natively;
3. live-mode: the page shows loading / empty / error / signed-out where the live provider can return them.
Fix gaps in CheinUI only (lane files; no CheinDesign/CheinRoute edits). Commit per page. PR body: table
`page | state/interaction | was | now`. Anything you can't decide → "owner" column.
