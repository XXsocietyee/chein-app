# crit-sample report (L12 + B02 audit)

Branch: `crit/release-sample` (from `origin/native/launch-1217`).
Audit: `docs/questify-2026/RELEASE_SAMPLE_AUDIT.md`.
Contract check: `Tests/ContractChecks/test_release_sample_pages.py` (12 tests).

Evidence levels: **SOURCE_EXISTS** (code in place), **CONTRACT** (source contract check passes), **COMPILED** (CI `cheinui-compile.yml` green), **RUNTIME** (exercised on a device or simulator against TEST). No item reached RUNTIME: local builds and simulators are out of scope for this lane.

COMPILED: [cheinui-compile run 50385675489](https://github.com/XXsocietyee/chein-app/actions/runs/50385675489) green on `4adcfc673`.

Contract checks (`python -m pytest Tests/ContractChecks -q`): 319 failed / 5730 passed / 62 skipped locally. All 319 failures also fail on `origin/native/launch-1217` (same ids, re-run on the base tree), so this branch adds none; the new 12 tests pass.

| Item | Change | Evidence |
|---|---|---|
| Release sample gate | `CheinData.samplesAllowed` (false outside DEBUG), `releaseSamplePages = []`, `showsSample`, `source(_:page:)` → `.unavailable`; shared `CheinUnavailable` (zh/en, CheinDesign tokens, CheinHaptic) | CONTRACT, COMPILED |
| Audit: resolve fallbacks | All 27 resolved protocols have Release providers; the nil→sample branch is DEBUG-only. 14 bypass leaks listed with decisions | SOURCE_EXISTS |
| Template editor save/publish | Live `publish-template` / `template-editor` host the app template authoring flow (/api/template/draft, /api/template/publish); native editor never fakes 草稿已保存 | CONTRACT, COMPILED |
| Game import | Hidden in Release (publish menu, My Templates footer); page shows `CheinUnavailable` | CONTRACT, COMPILED |
| My Templates 收藏/导入的 | Hidden in Release (no read endpoint) | CONTRACT, COMPILED |
| Director console | Live club event detail no longer shows 活动导演台 (no endpoint) | CONTRACT, COMPILED |
| Team create | `TeamCreateLiveView`: owned team-open registrations, server sizes (≤ 4), /api/team/create via `TeamCoordinator`, invite code from /api/team/info | CONTRACT, COMPILED |
| Team leave | `TeamDetailLiveView`: /api/team/info (membership required), leave with L10Dialog confirm → /api/team/quit | CONTRACT, COMPILED |
| Team ready | Not shown in live: no backend endpoint | SOURCE_EXISTS |
| Team size cap | `L10TeamLimits.maxMembers = 4`; sample create sizes 2…4; L13 team sheet `[2, 3, 4]` | CONTRACT, COMPILED |
| Mini player | Hidden in Release | CONTRACT, COMPILED |
| Unknown play-kit id | `CheinUnavailable(.updateApp)` instead of QuizKit (minimal touch in crit-play's L20Play) | CONTRACT, COMPILED |
| Order payment method | Live uses server `paymentTypeLabel`; row hidden when absent; neutral 实付 / 交易单号 | SOURCE_EXISTS, COMPILED |

## Cross-lane touches (minimal, called out in commit messages)

- `CheinUI/Sources/L20Play/Kits.swift`, `Models.swift` (crit-play): unknown kit → update-app state.
- `CheinUI/Sources/L08Clubs/ClubDetail.swift`: director capsule hidden live (not report/block).
- `docs/questify-2026/RELEASE_SAMPLE_AUDIT.md`: new file in the ci-owned docs folder, requested by the task.

## Left for other lanes (see audit Part B rows 11–14)

- crit-play: play session, 25 practice kits, Arrive fake scan (`L20Play/Arrive.swift recognize()`).
- crit-safety: report/block toasts.
- crit-result: play share sheet, deep links.
- L11 owner: native checkout/activity detail when routed without a session path (pay sheet already blocked live; free tickets still reach `showSuccessPreview`).

## Prototype review

The team pages wire the existing `team-create` / `team-detail` prototypes to real endpoints, so they did not go through a separate `proto/` review. `CheinUnavailable` is the existing unavailable pattern, shared.
