# CRIT-PLAY report: server-authoritative play (L11, L05 client, L04)

Lane `crit-play`, branch `crit/play-server` (from `origin/native/launch-1217`). Packages L11 (main), L05 (client), L04 (pending / recovery).

## Outcome

A real play opened from the shipped CheinUI app now runs on the existing server-authoritative runtime (`Core/PlayExperienceCoordinator` + `PlayArrivalService`) through CheinData live providers. When a live provider is registered, the phone does no local scoring. Arrive, answer and in-play scan each go request → journal → receipt → readback. An unknown outcome shows "待提交确认" and is settled from its original receipt, never re-sent.

Before this branch, `play-session` for a live play rendered the WebView theme-world game (`L19GameShell`, labelled 本地试玩) with local JS scoring and `solveStop` +30. `play-scan` faked recognition (`recognize()` slept 0.9 s and then showed success). No shipped entry passed an `activityId`/`topicId` to `play-session`, so the real runtime could not be reached at all.

## Changes

| Item | Files | Evidence |
| --- | --- | --- |
| L19 live run (native, server-driven): progress, station cards, stop sheet (arrive / scan / code / answer / options), read-only and pending/confirmed banners, pull to refresh | `CheinUI/Sources/L19Games/L19LivePlay.swift` (new), `L19Model.swift`, `L19Root.swift`, `L19GamesData.swift`, `L19LivePlayGate.swift` | COMPILED (local `swift build --target L19Games`) |
| No local scoring: `solveStop` / `recordKit` only score without a provider, or in a theme's 本地试玩 preview (no real play behind it). Release hides the local game for any other unscoped play-session (`missing-param` mask). | `L19Model.swift` | COMPILED |
| Live provider using `session.playExperience(for:)` (account-scoped recovery file, write leases); commands map to `L19CommandOutcome` (confirmed / rejected / pending / unavailable); falls back to the read-only `PlaySessionReader` when no coordinator | `App/CheinDataL19GamesLive.swift` | COMPILED (CI) |
| Arrival carries `accuracy`, `locationTimestamp`, `isSimulatedBySoftware`, `coordSystem` (the last two only on context-bound arrivals); `RoamDeviceFix.simulatedBySoftware` comes from `CLLocation.sourceInformation`; journaled evidence keeps it (old journals still decode) | `Core/RoamExperienceCoordinators.swift`, `Core/RuntimeLocationProjection.swift`, `Core/PlayExperienceService.swift`, `Core/PlayRecoveryStorage.swift`, `Core/PlayArrivalService.swift`, `App/RuntimeNativeLocationProvider.swift`, `Core/PlayExperienceCoordinator.swift` and one `Tests/CoreTests/PlayExperienceTests.swift` match | COMPILED (CI) |
| Location denied: the stop sheet keeps 扫现场的码 and 输入现场编号 next to 我到了 (QR / text path) | `L19LivePlay.swift` | COMPILED |
| In-play scan uses the real scanner: `L19` stop sheet and `play-scan` use scan-entry's `NativeQRScanner`; the code goes through the same journaled `/api/play/checkin`. `play-scan` without a station (`nodeId` + scope) says to open it from a stop card. Sample copy ("老码头 · 第 3 站") is only shown without a provider. | `CheinUI/Sources/L20Play/Arrive.swift`, `L20PlayData.swift`, `App/CheinDataL20PlayLive.swift` | COMPILED (local `swift build --target L20Play` + CI) |
| Ticket "开始游戏" passes the vetted `activityId`/`topicId` (same rule as the old `TicketWalletPlayEntry.entry`) | `CheinUI/Sources/L13Orders/Fixtures.swift`, `TicketViews.swift`, `App/CheinDataL13OrdersLive.swift`. These are **L13 lane files**: one defaulted field, one params merge, one mapper. The commit message says so. | COMPILED (CI) |
| 待提交确认 / 已确认 states, HTML first for owner review | `proto/pages/gameplay/play-session.js` states `submit-pending`, `submit-confirmed` (manifest rebuilt) | SOURCE_EXISTS, **owner review needed** |
| Maestro flow: 票夹 → 开始游戏 → each station (arrive, answer) → 已通关, against the TEST host; opt-in in `run_all.sh` via `E2E_INCLUDE_PLAY_LOOP=1` (it writes real TEST progress) and `E2E_PLAY_ANSWER` | `e2e/maestro/play-server-loop.yaml`, `e2e/maestro/run_all.sh` | SOURCE_EXISTS (not run: no simulators in this lane) |

## CloudB3RootModifier: deleted

It was never applied anywhere under `CheinAppRoot` (zero references). The environment values it set (`playThemePresentationReader`, `playEmergencyLocationProvider`, `imReviewAuditReader`, `imReportProgressUnread/Refresh`, `aigcFilingNumber`, `squareRouteMap`) are read only by legacy App screens that the CheinUI root does not host. Applying it would have done nothing for CheinUI. Its one real side effect, installing the sweep writers, never ran either. As a result `ChallengePOIWriterFactory.isLive` was always false, and `poi-challenge` could never submit.

- `installSweepWriters` is split. `installChallengePOIWriter(for:)` now runs from `L20PlayLiveRegistration.register`, still gated by role, market and the regional route table.
- `installMyProjectMutator(for:)` (host cancel = refund) is kept unchanged but **not called**. It belongs to the L17 lane and touches money, so turning it on is their call.
- `CloudB3SessionBridge` stays; `L20PlayLive` uses `emergency(for:)`.

## For other lanes and the owner

1. **Backend (chengyin)**: `/api/play/arrive` reads `accuracy` and `locationTimestamp` today. It ignores the new form fields `isSimulatedBySoftware` (`"true"`/`"false"`) and `coordSystem` (`"gcj02"`). The client sends them only when the advance is context-bound. The backend lane must read them to enforce anything.
2. **Owner decision 22 conflict**: decision 22 said play-session is the embedded theme-world game. L11 (plan v2, 2026-12-18) says no local scoring. Resolution here: a real play (ticket with scope) gets the native server-driven run; the WebView game stays only for a theme's 本地试玩 preview and DEBUG. Please confirm.
3. **L13**: the ticket scope change touches L13 files; please keep `play:` when refactoring `L13Ticket`.
4. **L17**: `installMyProjectMutator` is available but not installed by the CheinUI root.

## Not done / blocked

- **Device retest (offline, kill during submit, replay)**: not done. This lane may not run simulators or devices. The code path for kill/replay is the coordinator's journal (`load()` settles an unknown journal by its original action id). Evidence for these cases is SOURCE_EXISTS only.
- **Maestro run**: not executed (same reason). It needs a TEST player with a usable topic registration.
- **Contract checks**: pytest is not installed on this Mac, so I ran the 20 play/roam-related checks with `python3 -m unittest`. 17 pass. 3 fail on files this branch does not touch: `test_g4_closeout_cl01_cl02` (OwnerDecisionGuardTests line citation), `test_roam_audit_p1_location_maps` (roam views), `test_c02_world_party_character` (`Core/CharacterCardReadback.swift` sha). I couldn't confirm against a base worktree because the host disk is full (about 600 MB free).

## CI

Last compile check green on `f6caec3` (all code in this branch): https://github.com/XXsocietyee/chein-app/actions/runs/50395117845. Only this report changed after it.
