# Pre-read u3 group 14 (1226)

First reader. Base for all PRs: merge base 69f322f0 (= origin/ui/u3-set13-1226 head, also reached from origin/ui/batch-1222-b34-app).
PRs above 1604 checked: 1605 (head ui/allin10-13-finish-1226) and 1606 (head ui/u2-1226e-pickup-scan) are not ui/u3-* and were skipped.


## PR 1594 — activity-detail: host row, reviews, cancel reason, ticket text, linked plays

- Head read: 0506a596853beedb4d9bb7f47130f4f20041b1a5 (branch ui/u3-allin14-event-1226)
- Base: 69f322f0 (merge base with origin/ui/u3-set13-1226 / origin/ui/batch-1222-b34-app)
- Size: 7 files, +853 / -25, 7 commits
- Verdict proposal: **FAULT**

Faults
1. CERTAIN, compile. `CheinUI/Sources/L11Checkout/L11LiveSample.swift:69-71` passes `hostMemberID:, plays:, reviews:` to `L11LiveActivity.init`, but the init declares `hostMemberID, reviews, cancelReason, hasOwnOrder, plays` (`L11CheckoutData.swift:186-187`). Swift requires labelled arguments in declaration order: "argument 'reviews' must precede argument 'plays'". The file is `#if DEBUG`, so every Debug build of CheinUI (CheinHost, package tests, previews) fails. Smallest repair: put `reviews: [...]` before `plays: [...]` in the sample call.
2. LIKELY, rule "times HH:mm in the place's zone". `App/CheinDataL11CheckoutLive.swift:350` hands the raw server `createTime` to the review row (`L11LiveReviews.swift:168-171` prints it as is). A full server time such as `2026-12-13 22:41:41` shows with seconds and unconverted. L17 topic reviews cut it to the day (`CheinDataL17TopicsLive.swift:831`). Smallest repair: the same `String(trimmed(row.createTime).prefix(10))`, or format it through `dateRange(..., .event, ...)`.
3. LIKELY, rule "editing sheets 取消". The review sheet (stars, text, photos) uses `.cheinSheetBar(..., close: tryClose)` (`L11LiveReviews.swift:237`), which draws the system Close. An editing sheet should take `.cheinSheetClose(t("取消", "Cancel"), action: tryClose)` (CheinPaperParts.swift:223) with `navigationTitle`.

Questions
- `deadline` (`CheinDataL11CheckoutLive.swift:319`) uses `.china` (always Beijing), while the session times on the same rows use `PlaceTimeLive.eventRange` (the place's zone). For an event outside China the two times on one row are in different zones.
- The new star picker is gold (`L11LiveReviews.swift:252`, `CheinPaper.gold` = palette warning). `CheinPaperStars` in base already uses gold, so the lead decides if the colour rule allows it.
- `reviewOpener` (L11LiveDetail.swift) reads `data.isSignedIn` once per render. If sign-in comes back without a re-render, the button still goes to login.

Checked, no finding: `.cancelled(canViewOwnOrders:)` exists in Core. `L11LivePhase.state` covers the new `.cancelledWithOrder`. The protocol's four new requirements have defaults (`L11LiveReviews.swift:45-50`), so test fakes still compile. Release: `api/comment/add` is in `contextualReviewPaths` (ReviewedPlayerWriteLeases.swift:1166), `api/common/uploadOSS` is admitted, and 写评价 and photos are hidden by `showsRoute` plus `writer.isConfigured`, as on L17. `/api/template/info` is `.liveInProduction`. `member-profile` is opened through `CheinRoute.canOpen`, and `template-detail` gets full params through the `.topics` root case. The account change during post is checked (`writer.session == expected`, and the account id is checked after upload). A second tap is stopped by `busy`.

Tests that must be green: QA201LiveEventDetailTests (testHostRowCarriesTheFirstCollaboratorsMemberID, testReviewRowsComeFromTheReadAndBlockedAuthorsStayOut, testCancelledEventCarriesReasonAndTheWayToTheOrder, testTicketDescriptionAndDeadline, testLinkedPlayTemplates, and the existing ones); Tests/ContractChecks/test_u3_allin14_event_1226.py; the L11 contract checks that read L11LiveDetail.swift (test_u3_l11_live_empty_states.py, test_u3_allin_events_1226.py, test_l11_look_events_1224.py, test_chein_switch_states.py).
Places to look: the CheinHost picture `activity-detail@live` changes (the sample now has reviews, plays and a host link); `L11LiveDetail.swift` cancelled branch (two L11Status variants).
Overlap: shares Tests/AppUnitTests/QA201LiveEventDetailTests.swift with 1597. git merge-tree is clean.

## PR 1597 — official-detail standings; official-organizer 扫描候选码

- Head read: 68e7f08b2f1890fb44a7aeeb84518ed32ec2ea04 (branch ui/u3-allin14-official-1226)
- Base: 69f322f0
- Size: 6 files, +557 / -2, 2 commits
- Verdict proposal: **FAULT**

Faults
1. CERTAIN, does not do what the commit says. `L11OfficialStandingsSection` (`CheinUI/Sources/L11Checkout/OfficialDetailView.swift:1249`) has no caller anywhere (git grep). `L11LiveOfficialBody` (`L11LiveDetail.swift:804-817`, the tasks, then 主办) does not place it, so 榜单, 奖励 and 全城点亮 never show, and `L11OfficialOpsLive.standings(eventID:)` (App/CheinDataLiveRegistry.swift) is App code with no caller except the test of its static mapping. Smallest repair: in `L11LiveOfficialBody.body`, after the `if !event.missions.isEmpty { ... }` block, add `L11OfficialStandingsSection(eventID: event.id)`. Then check that test_u3_allin14_official_1226.py asserts the placement.
2. LIKELY, layout. `ViewThatFits(in: .horizontal) { HStack { attendButtons } ; VStack { attendButtons } }` (`L11OfficialOps.swift:1943`): both CheinButtons are full width (`maxWidth: .infinity`, CheinComponents.swift:80), so the HStack always fits by squeezing and the VStack is never chosen. At large text the two labels truncate. `.fixedSize()` on them is forbidden. Smallest repair: always a `VStack(spacing: CheinRadius.s) { attendButtons }`.

Questions
- Colours: the rank-1 badge is gold, the 成长值 icon is coral, and the progress tint is coral (OfficialDetailView.swift new section). This is copied from the approved sample page (OfficialDetailView.swift:597-678 in base). The lead decides on the colour rule.
- `L11CodeScanCover` sets `missedLine` when it is closed without a code. This matches the MP fail line, but it also shows after a deliberate close.

Checked, no finding: VisionKit code is inside `#if canImport(VisionKit) && os(iOS)`, `.fullScreenCover` and `.navigationBarTitleDisplayMode` are inside `#if os(iOS)`, close is on the left (`.cancellationAction`), the scanner only fills the field and sends nothing, and the scanned code is ignored while `attendBusy`. NSCameraUsageDescription is in Config/Base.xcconfig. The standings read is the same public `officialEventReader.detail` as the page, with no new route.

Tests that must be green: QA201LiveEventDetailTests/testOfficialStandingsComeFromTheDecodedAnswer; Tests/ContractChecks/test_u3_allin14_official_1226.py.
Places to look: whether the section should also show for a guest (the comment says so, which needs the placement first).
Overlap: QA201LiveEventDetailTests.swift with 1594. Clean merge.
