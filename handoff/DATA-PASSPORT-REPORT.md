# DATA-PASSPORT — passport seasonal sets + recap stories (data layer)

Branch `data/passport-recaps` from `origin/native/launch-1217`. Owner 2026-12-19: data layer, wiring and
infrastructure only, **no new screens** (the pages wait for owner HTML review). Everything is behind the server flags
`passportSets` / `recapStories` from `POST /api/config/features`, which default to off.

Contracts read via `gh` (repo not cloned): chengyin [#424](https://github.com/XXsocietyee/chengyin/pull/424)
`feature/passport-seasonal-sets` `docs/api/passport.md` + `ApiPassportController` / `ApiPassportMerchantController` /
`PassportService` / `PassportRewardService`; [#430](https://github.com/XXsocietyee/chengyin/pull/430)
`feature/recap-stories` `docs/api/recap.md` + `ApiRecapController` / `RecapService` / `RecapCalculator`.
Field meaning cross-checked against chein-app `origin/proto/integrated-1218:proto/pages/bets-passport/{passport,recaps}.js`.

## What landed

| Item | Files | Evidence |
|---|---|---|
| Codable DTOs for every response and request body in both contracts (sets list/detail, earn, merchant code, rewards, claim, my claims, shop/forfeit/gift, merchant colour-unlock / pickup lookup / redeem, recap GAME/WEEK/YEAR, games list, crew diary, footprint consent, photo choice, location-history delete). Open enums keep unknown server values. | `Core/PassportRecapContracts.swift` | SOURCE_EXISTS, UNIT_TESTED (stubbed) |
| `AjaxResult` envelope decoder: `errorCode` → `PassportRecapError.rejected(code, rawCode, context)`; `data` context (`distanceM`, `radiusM`, `colourEarnedAt`, `readyAt`); `UNAUTHORIZED`/401 → `.signedOut`; transport/garbage → `.outcomeUnknown` | same | UNIT_TESTED (stubbed) |
| Error-code → user copy, zh + en, for all 32 codes in both contracts and service sources (incl. `BAD_REQUEST`, `UNAUTHORIZED`, `IDEM_REUSED`); `msg` from the server is never shown. Persona code → copy. | same (`PassportRecapCopy`) | UNIT_TESTED (stubbed) |
| API client for all 22 endpoints, token from session, member-scoped | `Core/PassportRecapClient.swift` (`PassportRecapClient`) | SOURCE_EXISTS, UNIT_TESTED (stubbed) |
| Idempotency: `earn` (`idemKey`), `claim` (`idemKey`), footprint consent (`requestId`). Key held per member × station / set / choice until the server definitely answers; a lost answer replays the same key; a settled answer releases it; choosing the opposite consent drops the pending key. App store survives relaunch (UserDefaults). | `PassportRecapIdempotency`, `PassportRecapDefaultsKeyStore` | UNIT_TESTED (stubbed) for the ledger; App store SOURCE_EXISTS |
| Flag gating: nothing is sent unless the row's flag is on. Flags cached per member for 5 min; a failed read is all-off and not cached. | `PassportRecapRoutes.admits`, `PassportRecapLiveBridge.currentFlags` | UNIT_TESTED (stubbed) for the gate |
| Flag keys `passportSets`, `recapStories` added to `LaunchFeatureFlags.knownKeys` (shared file, two keys) | `Core/LaunchFeatureFlags.swift` | UNIT_TESTED (stubbed) |
| Route capability rows: 22 rows, all `.newBackendOnly`, live only behind the flag; China production refused while `PassportRecapRoutes.productionAdmitted = false`. Kept outside `ChinaReviewedRouteCapability.marks` so the pinned counts (996 / 647 / 0 / 349 / 680) don't move. | `PassportRecapRoutes` | UNIT_TESTED (stubbed) |
| CheinData provider protocols + CheinUI value types (no Core types): `L04SeasonPassportData`, `L04SeasonShopDeskData` (merchant `merchant:verify` side), `L04RecapStoriesData`; `L04SeasonWrite` (`done/pending/signedOut/off/rejected(issue)`), `L04RecapPeriod` (`ready/notReady(readyAt)`); `L04SeasonSource` resolves live or sample | `CheinUI/Sources/L04Passport/L04SeasonData.swift` | SOURCE_EXISTS, TYPECHECKED (stubbed CheinRoute/CheinDesign) |
| Sample providers from the prototype data (冬季·老城 9/12, hidden 九曲桥, #378 / 500, 外滩夜行计划, W51 diary, 2026 年报) | `CheinUI/Sources/L04Passport/L04SeasonSample.swift` | SOURCE_EXISTS, TYPECHECKED (stubbed) |
| Live providers + Core → CheinUI mapping; registered in `CheinDataLiveRegistry` (shared file, one line) | `App/CheinDataPassportLive.swift`, `App/CheinDataLiveRegistry.swift` | SOURCE_EXISTS; COMPILED pending CI (below) |
| Unit tests: every JSON example in both docs decoded verbatim (13 examples + derived list/null-trace cases), error codes + context, unknown codes, idempotent replay, flag-off/signed-out/production send nothing, invalid input sends nothing, every client call hits exactly one row | `Tests/CoreTests/PassportRecapContractTests.swift` (33 tests) | UNIT_TESTED (stubbed) |

### Evidence notes

- **UNIT_TESTED (stubbed)**: the 33 tests passed locally with `swift test` in a throwaway package that contains only the
  three Core files above plus stubs for `APIConfiguration`, `HTTPTransport`, `AuthRequestBuilder`,
  `ChinaReviewedRouteCapability.normalized/targetsChinaProduction/mark/admits` and `ReviewedMarketLaunch`. They have not
  run inside the full `QuestifyCoreTests` package: that runs only in `ios-ci.yml` on the self-hosted `xcode-27` runner,
  which I did not dispatch (owner Mac).
- **TYPECHECKED (stubbed)**: `swiftc -typecheck -swift-version 5` with stubs for `CheinCopy` / `CheinData` / `CheinLoad`.
- Contract checks run: `test_cb97_payment_gating` OK; `test_cb50_error_catalog` has one failure that is pre-existing on
  the base (offender `App/DesignFixtures/GameplayPiecesFixtures.swift`, not touched here).
- **COMPILED**: CI compile `cheinui-compile.yml` — see the run URL at the end.

## Behaviour decisions

- The brief says `GET /api/config/features`; the backend is `POST` (`ApiConfigController.features`). The existing
  `LaunchFeatureFlagsReader` (POST, exact JSON `true` only) is reused via `AppSession.g6FeatureFlagsReader()`.
- Live providers follow the same China-runtime-only rule as G6 (`context.market == .china`); the US host is not invented.
- `L04SeasonWrite.pending` = outcome unknown; the page should offer 重试, which replays the same key (no double stamp,
  no second claim number).
- Unknown reward tiers are dropped from lists rather than shown under the wrong card.
- `NOT_READY` on week/year is a page state (`.notReady(readyAt:)`), not a failure.

## Open items / for the owner

1. **Pages** (`passport-sets`, `stamp-set`, `stamp-earn`, `set-reward`, `game-recap`, `crew-diary`, `year-review`,
   `bp-consent`, `bp-share`) need owner HTML approval before they are built natively. They should read
   `L04SeasonSource.passport/.recaps/.shopDesk` and hide every entry while `…Enabled()` is false.
2. **Persona copy is provisional** (owner question 6): NIGHT_WALKER 夜行收藏家, EARLY_BIRD 早起观察家, STATION_HOPPER
   跳站达人, LONG_HAULER 长途行者, STAMP_COLLECTOR 印章收藏家, EXPLORER 城市探索家. The prototype also shows 弄堂考古家,
   which has no server code.
3. **Production**: flip `PassportRecapRoutes.productionAdmitted` only after #424 / #430 are deployed and approved.
4. Merchant side (`L04SeasonShopDeskData`) has no page owner yet; it belongs with the merchant desk lane.
5. Plate-code scanning and the one-shot location fix for `stamp-earn` are page work (camera + CoreLocation); the data
   call takes the fix and the code as input.
6. `reveal_rule_json` is server-only; the client only reads `hidden.activeNow`.

## CI

Compile check (`gh workflow run cheinui-compile.yml --ref data/passport-recaps`): after merging `origin/native/launch-1217` and the cloud fixes:
- compile **success** at `9dad15b6a`: https://github.com/XXsocietyee/chein-app/actions/runs/50444163719 (first run 50429351231 had 1 error, `cheinCopy` is now `nonisolated`)
- CoreTests (`ios-tests-hosted.yml` core) at `9dad15b6a`: https://github.com/XXsocietyee/chein-app/actions/runs/50444165645 — builds; 9 failures, all the base's B04 triage set (TopicPricing x6, ProjectEdit x3; fixed on crit/test-debt); no `PassportRecap*` failure
- Contract checks (Linux): 313 failing, the base's exact set (the 3 new ones fixed in `f7f5aba04`)
