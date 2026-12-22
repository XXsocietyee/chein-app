# Merge queue 1224

## Merge queue M1 · wave-1224 · 2026-12-22 08:2x UTC

Scope: the 22 open non-draft, non-WIP PRs into `ui/preview-1220`. Skipped as drafts or WIP: #616, #615, #614, #613, #612, #607, #605, #579, #572, #571 (B1), #568, #565 (G2).

**Nothing merged.** No PR has all checks green yet; almost all runs are still queued on macOS runners. Every PR merges cleanly onto the current `ui/preview-1220` (GitHub `mergeable` and a local `git merge-tree` both agree), so no rebases were needed.

| PR | state | action |
|---|---|---|
| #622 V1 L01–L05 | clean · shots queued | Kept as the AX3 convention (`--state …+ax3`). Leave for the integrators. |
| #621 V4 L17–L21 | clean · shots queued | Leave for the integrators. |
| #620 V3 L11–L16 | clean · shots queued (new head) | **Pushed 1f78df77e**: removed the duplicate `HostTextSize` / `--look ax3` from `CheinHost/CheinHostApp.swift`. No shot spec used `--look ax3` / `~ax3`. Commented. |
| #619 V2 L06–L10 | clean · shots queued | Leave for the integrators. |
| #618 R16 fixes | clean · app queued | Leave for the integrators. |
| #610 AgePolicy | clean · app/appunit/cheinui/core queued | Leave for the integrators. |
| #609 S2 role audit | clean · app queued, shots running | Leave. Conflicts with #606 in `host-parity-shots.yml`, so whichever lands second keeps both sides. |
| #608 L2 legacy | clean · app queued | Leave for the integrators. |
| #606 S1 strings | clean · app cancelled, shots queued | Commented: its `text_size` input overlaps #622's `+ax3`. Conflicts with #609, #587 and #604. |
| #604 T1 journeys | clean · app ✅, journeys queued | Leave. pbxproj conflict with #606. |
| #602 F11 fixture world | clean · app/release/shots/tests queued | Leave for the integrators. |
| #601 F9 QA backlog | clean · app/shots queued | Leave for the integrators. |
| #600 K2 contract | clean · **core ❌** | Not merged. `TopicPricingPageReadyTests` fails on money formatting ("0" vs "0.00"). The PR doesn't touch those files, so the failure is likely pre-existing or on the base; needs a look. |
| #599 O6 perf | clean · app ✅, measure running, shots queued | Leave. Conflicts with #593 (`L19GameShell.swift`). |
| #593 O5 resilience | clean · cheinui/shots queued | Commented as a **duplicate** of #592's location-revoke handling in `PlayerGapViews.swift`. Keep #592, which is closer to the prototype's 停止共享. Also conflicts with #580 and #599. |
| #592 O9 location privacy | clean · core queued | Kept over #593 for the revoke behaviour. Leave for the integrators. |
| #591 O8 trading safety | clean · app/cheinui/core/shots queued | Leave for the integrators. |
| #589 O10 club loop | clean · cheinui/shots queued | Leave for the integrators. |
| #587 O4 play-kit a11y | clean · app/shots queued | Leave. Kits.swift conflict with #606. |
| #580 O2 story rules | clean · cheinui/shots queued | Leave. `L19GamesData.swift` conflict with #593 (adjacent fields). |
| #575 O3 my runs | clean · app ✅, cheinui/shots queued | Leave for the integrators. |
| #574 O1 roam start | clean · shots ✅, app queued | Leave for the integrators. |

Conflicts *between* PRs are adjacent additions, apart from #592/#593: #580×#593, #587×#606, #592×#593, #593×#599, #604×#606 and #606×#609. They will appear on whichever of each pair merges second.
