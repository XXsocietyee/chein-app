# DATA-INTEGRATE-1219 — data + crit lanes into one branch

Branch `integrate/data-1219`, cut from `origin/native/launch-1217` (`24e160208`). Nine draft PRs merged in the
order given, pushed after every merge. Nothing was pushed to `native/launch-1217`; this branch goes in through one
draft PR. No local xcodebuild, no simulators: compile and contract checks ran in GitHub Actions only.

## What was merged / dropped

| Order | PR | Branch | Result | Merge commit | Notes |
|---|---|---|---|---|---|
| 1 | [#494](https://github.com/XXsocietyee/chein-app/pull/494) | data/passport-recaps | merged, clean | `9ab3f8ad5` | No recap video / story export existed. The `RecapShare.ratios` field (`"916"`, `"34"`) is the server's static share-card shape list, so it stays. |
| 2 | [#497](https://github.com/XXsocietyee/chein-app/pull/497) | data/club-loop | merged, then **Local Legend removed** | `972850a0d`, `c33e7590f` | Conflict in `Core/LaunchFeatureFlags.swift` (both lanes added flag keys); I kept both sets. Removed in a follow-up commit: `LocalLegend*` DTOs, the `legend*` client calls (`api/legend/*`), `L08LegendRow` / `L08LegendPlaceKind`, `legendRow` on the `L08ClubLoopData` protocol, the sample and live provider, the CheinUI and Core tests, the `localLegend` flag key and the `ClubLoopFeature.localLegend` / `L08ClubLoopFeature.localLegend` cases. RSVP, calendar, check-in, medals and pick-up teams are unchanged. |
| 3 | [#495](https://github.com/XXsocietyee/chein-app/pull/495) | data/creators-collectibles | merged, then **creators removed** | `b85ab4220`, `396ba0086` | Flags conflict again; I kept both sets. Removed: `Core/CreatorMiniTemplateContracts.swift` (mini template, walk-record, fork lineage, creator stats), `Core/WalkTrackSimplifier.swift`, `CheinUI/Sources/L18Publish/L18CreatorStudioData.swift`, `App/CheinDataL18CreatorStudioLive.swift` and its registration, the `miniTemplate` flag key (`miniTemplateKey`), the 28 `miniTemplate.*` zh/en strings (from the JSON and `Localizable.xcstrings`), and the `MiniTemplateContractTests` / `WalkTrackSimplifierTests` classes. Kept: collectibles (#425) and the AR upload work (10 MB limit, USDZ / `.reality` behind `collectibles` / `arRevealFields`, `parseReceipt`). Two types collectibles depended on now live in `CollectibleContracts.swift`: `CreatorCoordSystem` became `CollectibleCoordSystem`, and the usable-fix check became `CollectibleLocation.isUsable`. Renamed `App/AppSession+CreatorsCollectibles.swift` to `AppSession+Collectibles.swift` (`CollectiblesCopy`) and the test file to `CollectiblesContractTests.swift`. The shared `FeatureAPIClient` tests now call collectible endpoints. |
| 4 | [#496](https://github.com/XXsocietyee/chein-app/pull/496) | crit/share-links | merged | `0c68daae5` | Flags conflict: I added `shareLinks` and `platformMetrics` and dropped the duplicates. The 9:16 option in `L20Share.swift` is a static image that was already on the base, so it stays (owner: keep plain share images). No video export path. |
| 5 | [#498](https://github.com/XXsocietyee/chein-app/pull/498) | crit/test-debt | merged, clean | `4a2334073` | Adds the contract ratchet workflow (309). |
| 6 | [#491](https://github.com/XXsocietyee/chein-app/pull/491) | crit/safety-blocklist-server | merged, clean | `90aad3259` | |
| 7 | [#492](https://github.com/XXsocietyee/chein-app/pull/492) | crit/metrickit-upload | merged | `c75a9292c` | Flags conflict: I added `appDiagnostics`. `handoff/IOS-FOLLOWUPS-1219-REPORT.md` was added by both #491 and #492, so the file now holds both reports one after the other (blocklist first, then MetricKit). |
| 8 | [#488](https://github.com/XXsocietyee/chein-app/pull/488) | crit/apple-nonce | merged, clean | `47b4ab57e` | Adds a grant set, not a catalog row, so it does not change the route-count pins from #493. |
| 9 | [#493](https://github.com/XXsocietyee/chein-app/pull/493) | routes/remap-1219 | merged, clean | `0e4c507f6` | |
| – | – | – | project regenerated | `9585de352` | `tools/generate_project.py` adds the new sources and #491's `CheinServerBlocklistContractTests` to the shard plans. `tools/check_test_shards.py` now reports 0 errors and 0 warnings; before, it reported 1 error. |

Recap video (owner drop): no 9:16 video or story-export code landed in any of the nine branches. I searched for
AVAssetWriter, AVAssetExport, `.mp4` and recap video, and found nothing to remove.

Final `LaunchFeatureFlags.knownKeys` additions: `passportSets`, `recapStories`, `clubRsvp`, `clubCalendarFeed`,
`clubMeetupCheckin`, `pickupTeams`, `collectibles`, `arRevealFields`, `shareLinks`, `appDiagnostics`,
`platformMetrics`. The dropped keys `localLegend` and `miniTemplate` are not in the list, so a server `true` for
either is ignored.

## Evidence

| Check | Result | Level |
|---|---|---|
| Contract checks (`contract-ratchet.yml`, Linux) at `9585de352` | ran 6062; 245 failures + 64 errors = **309 vs ratchet 309**, no new failures. https://github.com/XXsocietyee/chein-app/actions/runs/50475317895 | CI_RUN |
| `tools/check_test_shards.py` | 905 classes, 0 errors, 0 warnings | LOCAL (Python, reads files only) |
| CheinUI / app compile (`cheinui-compile.yml`) at `9585de352` | see "CI compile" below | COMPILED |
| Removals | Searched `App`, `Core`, `CheinUI` and `Tests` for `legend`, `api/legend`, `MiniTemplate`, `WalkTrack`, `L18CreatorStudio`, `CreatorCoordSystem` and `miniTemplate`. No dropped-feature references are left; the matches that remain are unrelated (map legends, `L04Legend`, game copy). | SOURCE_EXISTS |

CoreTests and AppUnitTests are not built by the compile workflow, so the edited test files (`ClubLoopContractTests`,
`ClubLoopContract`, `CollectiblesContractTests`) are SOURCE_EXISTS only. The hosted test workflow runs on the owner's
self-hosted runner, so I did not dispatch it.

## Left for the owner / release lane

- Merge the draft PR into `native/launch-1217`, then close the nine lane PRs as merged through this branch.
- Lane reports `handoff/DATA-CLUBS-REPORT.md` and `handoff/DATA-CREATORS-REPORT.md` still describe Local Legend and
  creator mini templates as built. This report replaces them for those items.
- Backend follow-ups from the kept lanes still apply: passport/recap production admission, collectibles and
  `arRevealFields` flag, `/api/native/blacklist/*` and `/api/app/diagnostics` production catalog flips.

## CI compile

`cheinui-compile.yml` at `9585de352` (all nine merges + drops + regenerated project): **success** —
https://github.com/XXsocietyee/chein-app/actions/runs/50475310801. Two earlier dispatches (`396ba0086`, `0e4c507f6`)
were cancelled by the workflow's per-ref concurrency when the next one was queued; the green run covers both.
