# QA-PLAY-1219: wallet play start (QA-060) and free self-play on topic detail (QA-059)

Lane `qa-play`, branch `qa/play-1219` (from `origin/qa/p0-1219`). Evidence: `~/Desktop/Questify-2026-v2/QA/TEST-STATUS.md` §2d,
shots `QA/shots/r3b-*`. One commit per item. No simulator or local xcodebuild; compile through `cheinui-compile.yml`, tests
through `ios-tests-hosted.yml` (GitHub-hosted). TEST backend only; DB reads on `cy_e2e_r2` were read-only.

| Item | Commit | What changed |
|---|---|---|
| QA-060 (P1) | `2ba77b7d4` | 票夹 → 开始游戏 starts the scoped play; 返回 pops to 票夹; one back chevron |
| QA-059 (P1) | `2fdb7f3a1` | Topic detail offers ¥0 self-play (免费开玩) and lists live sessions in 选择场次 |

## QA-060: 票夹 → 开始游戏

Root cause, three parts (the ticket row itself is valid: 992240, owner_type 1 / topic 992001, paid, not expired):

1. `CheinAppRoot` routed `.games` with empty params, so the wallet's `topicId` / `activityId` never reached `play-session`;
   `L19PlayScope.from(params:)` was nil and the page showed 链接已失效 with no `/api/play/*` call.
   Fix: `L19RootParams.filter` passes `topicId` / `activityId` to `play-session` only.
2. Back at the L19 lane's root called `CheinRoute.exitRoute()` (the outer frame → 首页).
   Fix: `L19Session.leave`, set by `L19Stage` while the lane is a pushed page (`isPresented`), dismisses that page.
3. The system back button showed next to the lane's own chevron. Fix: `navigationBarBackButtonHidden(isPresented)`.

Also: the L13 redeemed-result 开始游戏 now merges the ticket's `play` scope into its params.
Tests: `CheinAppTests/PlayTests` (scope reaches play-session; back at a pushed root leaves through the pushing lane),
`AppUnitTests/TicketWalletPlayEntryTests.testSelfPlayPassOpensItsTopic` (the 992240 row → `.topic(992001)`).

## QA-059: free self-play on topic detail

Topic 992001 on TEST: `self_play = 1`, `self_play_price = 0.00`, lifecycle 3. The L17 detail never read self-play, and the
App's self-play flow was hard-gated on `selfPlayExternalCheckoutApproved` (always false) with no route grants and no
consent document. Coordinator decision: option A plus the read side of C; no new UI, no backend change.

- Read side (`App/CheinDataL17TopicsLive.swift`, `L17TopicsData.swift`): `L17LiveTopic.selfPlayPrice` (nil unless
  `selfPlay == 1`) and `tickets` (`L17LiveTicket`); cached on a detail read only (list rows don't clear them).
- Topic detail CTA (`Topics.swift`): when the live detail's self-play price is ¥0 the existing CTA reads 免费开玩 / Play free
  and presents the App's `SessionTopicSelfPlayView` (TopicSelfPlaySheet: quote → consent → `registration/create`, no
  payment step for ¥0) as a real `.sheet` (its own NavigationStack, so no nesting). Signed out → login. The provider hook
  `l17SelfPlayPage(topicID:)` returns nil unless `AppSession.topicSelfPlayFlow` can be built.
- 选择场次 (live): lists the detail's sessions read-only (name, time, price, remaining / 已售罄); the 场次暂未开放 empty state
  stays for topics with none. v1 still sells no session in the app.
- Gate: `TopicSelfPlaySaleGate.flowApproved` — `selfPlay == 1` and (external checkout approved **or** price == 0). Paid
  self-play is unchanged (needs the approval, and its pay step stays behind `ReleaseMoneyWriteSwitch`).

### Lease change (for the owner)

`ReviewedProductionGateLeases.sessionDependencies` now, for **player / club only** (`socialRole`):

- issues `selfPlaySignupRoutes()`: `topicSelfPlayRead` (`api/topic/info-to-user`, `api/registration/info`),
  `topicSelfPlayCreate` (`api/registration/create`), `topicSelfPlayConsentRead` (`api/compliance/consents/latest`),
  `topicSelfPlayConsentWrite` (`api/compliance/consents`). **No `topicSelfPlayPay` / `registration/pay/app`.** All four
  paths are already `liveInProduction` in `ChinaReviewedRouteCapability`; none is a money route.
- passes `signupDocument: SignupNoticeDocumentProvider.configured()`.

`selfPlayExternalCheckoutApproved` and `selfPlayPayment` stay false; `externalCheckoutApproved: false` is untouched.
The create body is still pinned by `TopicSelfPlayRuntimeTransport` (`payChannel` "APP" is accepted by the backend for a ¥0
order; it only picks the SDK for paid ones).

### Consent document (coordinator answer B)

- Version: the server stamps `compliance.doc-versions.activity_host_data_sharing` (v2.1) on every AGREE and exposes it
  nowhere else. The provider pins `v2.1` and `LatestSignupNoticeDocument` raises it to a newer version on the user's latest
  AGREE (`consents/latest`). The flow still requires the AGREE readback to carry exactly that version, so a server bump
  fails closed (consent error), never a silent mismatch.
- URL: new Info.plist key `QuestifySignupNoticeURL` (`QUESTIFY_SIGNUP_NOTICE_URL`). Base (Debug / tests) =
  `api/agreement/get?type=activity_host_data_sharing`, resolved against the session's https API base (TEST host);
  Release.xcconfig = empty → no document → self-play hidden in production.
- **Owner TODO:** supply the official https notice URL for `activity_host_data_sharing` and set it in Release.xcconfig.

Tests: `AppUnitTests/ReleaseCommerceNoPurchaseTests` (¥0 enabled without checkout approval; paid / ¥0.5 stay closed;
selfPlay = 0 hidden; routes issue no payment and pass catalog validation; empty URL hides the flow; version pick),
`L17TopicsTests/SelfPlay.swift` (free offered, paid not, none hidden, a list row keeps the detail's self-play and sessions).

## Checks

- `check_no_nested_navigation_stack.py`: ok. `tools/check_test_shards.py`: 0 errors.
- Contract modules reading the touched files (192): same failing set as before the change (AppSession line cap held at 7977).
- CI: compile https://github.com/XXsocietyee/chein-app/actions/runs/50497540089 ; hosted tests (cheinui, appunit 02/04)
  https://github.com/XXsocietyee/chein-app/actions/runs/50497543733

## Left

- Owner: official signup-notice URL (above). On TEST the CTA appears for 992001 in Debug builds; Release hides it.
- Not verified on a device (no simulator in this lane).

## CI results

- Compile (`cheinui-compile.yml`, run 50497540089): success.
- Hosted (run 50497543733): cheinui success (PlayTests, L17 SelfPlay), appunit 01 / 03 success. 02 and 04 fail only in
  tests outside this change; `ReleaseCommerceNoPurchaseTests` (02) and `TicketWalletPlayEntryTests` (04) pass. The
  failures are production-host switch / grant assertions (`ReviewedAreaSwitchTests`, `PlayGapOwnerGrantTests`,
  `BeGapMerchantSwitchTests`, `ReviewedChinaLaunchCompositionTests`, …) — pure host functions this branch does not
  touch; the branch has no `Core/` or `ReviewedAreaSwitch` change over `qa/p0-1219`, whose
  `ChinaReviewedRouteCapability` differs from the last full appunit baseline (integrate/data-1219).

## Native rules (NATIVE-RULES.md, merged from origin/native/launch-1217)

R1 follow-up (`L19 pushed root`): the pushed L19 page from 票夹 now keeps the **system back** at top-leading (pops to 票夹,
edge-swipe works) and draws no hand-drawn chevron there: `CheinBackButton` reads the new `cheinSystemBack` environment
(CheinDesign) and renders nothing while L19Stage sets it (`isPresented && model.stack.isEmpty`). The system back is hidden
only on an in-lane step (`isPresented && !model.stack.isEmpty`), where the lane's existing back steps the lane — that
in-lane chrome is pre-existing R1 debt (L19 draws its own top bar everywhere), not new. The L19 live-stop and scanner sheets
reset the flag. The redeemed-result and L17 changes add no chrome.

`check_native_rules.py` on every touched UI file: all violation / adoption counts unchanged vs `qa/p0-1219` (no new
violations). Whole tree vs `native-rules-baseline.json` fails on counts this branch does not touch (geometry_reader,
tap_gesture_not_button, hardcoded_color from the base). `check_no_nested_navigation_stack.py`: ok.

§4 checklist, touched screens (L19 pushed root; L17 topic detail CTA + 选择场次 list; self-play opens the existing
TopicSelfPlaySheet unchanged):

| # | L19 pushed root | L17 topic detail / 选择场次 |
|---|---|---|
| 1 ★ system back, no chevron | Y at root (in-lane steps: pre-existing N) | n.a. (unchanged chrome) |
| 2 ★ sheet Close/Done | n.a. | self-play = existing TopicSelfPlaySheet (unchanged) |
| 3 ★ one sheet at a time | Y | Y (system `.sheet`, own presentation) |
| 7 ★ no custom header/chips/toast | pre-existing L19 top bar | pre-existing L17 chrome; new rows are static text |
| 8 ★ / 10 ★ glass, colours | Y (no change) | Y (CheinDesign tokens only) |
| 12 ★ fonts | Y | Y (`.chein` text styles) |
| 17 ★ tappables are Buttons | Y | Y (CTA unchanged; session rows not tappable) |
| 23 back returns to entry | Y (to 票夹) | Y |
| 24 ★ copy | Y | Y (免费开玩 / Play free, 免费 / Free) |
| 26 zh + en | Y | Y |
| 31 ★ VoiceOver | Y | Y (session row combined) |

Mini-program issues found: none.
