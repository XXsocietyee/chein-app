# Pre-read 35 — run 2026-12-26 17:03 UTC (in progress)

First reader only. Verdicts are proposals for the review lead. Nothing compiled. Python contract checks were run where a block says so, on the PR head and on its base, and only new reds are reported.

- Base branches: origin/ui/batch-1222-b34 at c2c59fb38, origin/ui/batch-1222-b34-app at a28438c00 (contains b34).
- Left out: 1604 (ui/u3-allin14-records-1226), 1619 (ui/u3-allin15-chat-1226).
- At start the only new PR was 1605; 1606–1619 appeared during the run (blocks below).

## PR 1605
- Head: 86f8a7b8de8afcdac7e8a2ef33c71c2dc05b955f (ui/allin10-13-finish-1226)
- Base: eb92ed707 (ui/allin10-00-base-1226 = join of 1602 and 1601). Own change: 1 commit, 2 files, +21 −1.
- Proposal: OK
- Change: App/RoamSummaryCelebration.swift:26 cuts both ends of `finishedRouteTrack` with `RoamWalkShareTrim.trim(..., percent: defaultPercent)` before it becomes `CYRoamSummaryPayload.route`. A track that cannot be cut (fewer than 2 points, zero length) gives `[]`, so the card shows `cy.celebration.roam.noroute`.
- Compiles as far as reading tells: Core is compiled into the App target (the file already uses `RoamLiveSessionController` without an import); `trim(_:percent:)` returns `Result?` with `.track: [RoamHistoryPoint]`.
- Places to look:
  - `payload.route` also draws the on-screen route card (App/DesignSystem/CYCelebrationViews.swift:955-975), not only the share picture (:932). The player's own finish screen now shows the trimmed line, too. The commit names only the picture. LIKELY intended; lead decides.
  - The other share path from the finish screen (App/RoamFinishReportView.swift:100 → RoamHistoryShareView) was already trimmed by bb91d1384 (App/RoamHistoryViews.swift:716). With this commit every route that leaves the phone is cut.
- Tests: Tests/ContractChecks/test_finish_picture_trim_1226.py, test_walk_picture_trim_1226.py, test_roam_walk_live_1226.py pass (run). No Swift test covers the payload; CYCelebrationQueueTests do not build a route.
- Conflicts: none with 1588, 1603, 1604 (merge-tree clean).
