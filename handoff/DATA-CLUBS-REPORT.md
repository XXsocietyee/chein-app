# DATA-CLUBS — club loop data layer (RSVP, calendar, meetup check-in, Local Legend, pick-up teams)

Branch `data/club-loop`, cut from `origin/native/launch-1217`; finished in the cloud on 2026-12-19 after the owner's
Mac froze mid-lane (last local commit `e52512518` was a WIP save of `Core/ClubLoopClient.swift`). Rules for the lane:
data layer, wiring and infrastructure only, **no new screens** (the club-loop pages wait for the owner's HTML
review), everything behind server switches from `POST /api/config/features` (default off), TEST backend only, zh + en,
no UI sounds, CheinDesign tokens, no Core types inside CheinUI.

Contracts: chengyin draft PRs (all still open drafts on 2026-12-19)

| PR | Branch | Doc | Switch |
|---|---|---|---|
| [#418](https://github.com/XXsocietyee/chengyin/pull/418) | `feature/club-loop-rsvp` | `docs/api/club-loop-rsvp.md` | `clubRsvp` |
| [#428](https://github.com/XXsocietyee/chengyin/pull/428) (stacked on #418) | `feature/club-loop-calendar` | `docs/api/club-loop-calendar.md` | `clubCalendarFeed` |
| [#426](https://github.com/XXsocietyee/chengyin/pull/426) | `feature/club-loop-checkin` | `docs/api/club-loop-checkin.md` | `clubMeetupCheckin` |
| [#422](https://github.com/XXsocietyee/chengyin/pull/422) | `feature/club-loop-legend` | `docs/api/club-loop-legend.md` | `localLegend` |
| [#419](https://github.com/XXsocietyee/chengyin/pull/419) | `feature/club-loop-pickup` | `docs/api/club-loop-pickup.md` | `pickupTeams` |

Each switch is `feature.flag.<key>` in `sys_config`, on only when the value is strictly `true`; a missing row is off
and every route answers `404` without a reason code. Pages and the prototype: `origin/proto/integrated-1218`
`proto/pages/zz-bets-clubs/{event,legend,pickup}.js` + `REFERENCES.md`.

## What landed

| Item | Files | Evidence |
|---|---|---|
| Codable DTOs for every request/response in the five docs (RSVP summary, guests page, share link, invite landing + guest reply, photo wall page/add/remove, calendar feed state/revoke/events, check-in result + refusal facts, leader view, medals, legend place/row/opt state/perk, pick-up list/create/join). Open enums keep unknown server values. | `Core/ClubLoopContracts.swift` | SOURCE_EXISTS, UNIT_TESTED (CoreTests, see CI) |
| `ClubLoopClient`: 27 calls covering every new route in the five docs (the ICS `GET api/club/calendar/feed/{token}` is fetched by Calendar itself, not the app). Every call checks its switch first and sends nothing while it is off; a `404` without a reason is treated as switch-off. China production host refused until the routes are on the reviewed list, so only the TEST backend is reached. Signed-in calls carry the session token; invite landing and guest reply are anonymous as in the contract. | `Core/ClubLoopClient.swift` | UNIT_TESTED |
| Envelope: `AjaxResult` → value; reason code from `data.reason`, `data.errorCode` or root `errorCode`; check-in refusal facts (`opensAt`, `distanceM`, `radiusM`); `401` → signed out; a write whose transport fails or returns a non-JSON 5xx is `unknown` (never retried blindly), a read is `offline`. | same | UNIT_TESTED |
| zh / en copy for every reason code in the five docs (52 codes), including the facts-driven ones (「19:30 开放签到」, 「距集合点 1.2 公里」). Server `msg` is never shown in English. | `ClubLoopMessage` in `Core/ClubLoopClient.swift` | UNIT_TESTED (`testEveryReasonCodeHasBilingualCopy`) |
| Idempotency: identical writes in flight share one request (double tap sends once); pick-up join keeps its `requestId` per team until the server answers, so a retry after an unknown outcome cannot take a second seat; RSVP is idempotent on the server (same answer = no change); calendar subscribe repeats return no token, so the client rotates only when it needs to show the link again. | same | UNIT_TESTED (`testPickupJoinReusesRequestIdAfterUnknownOutcome`, `testSubscribeOnceThenRotateForUrls`) |
| Check-in input rules from #426: coordinates validated, accuracy reported in whole metres and refused locally above the server's limit (nothing sent), group code normalised. | same | UNIT_TESTED |
| Teams max 4: pick-up create refuses `maxMembers` outside 2…4 before sending; list sizes clamped to 4; the regular team create already caps at 4 on the base (`L10TeamLimits`, commit `4adcfc673`). Both caps asserted equal. | `Core/ClubLoopClient.swift`, `CheinUI/Sources/L10Teams/L10PickupData.swift` | UNIT_TESTED (Core + CheinUI) |
| Flag keys `clubRsvp`, `clubCalendarFeed`, `clubMeetupCheckin`, `localLegend`, `pickupTeams` added to `LaunchFeatureFlags.knownKeys` (shared file, one line). | `Core/LaunchFeatureFlags.swift` | UNIT_TESTED |
| CheinData protocols + CheinUI value types (no Core types): `L08ClubLoopData` (RSVP, calendar + webcal hand-off, check-in through the app location service with accuracy, medals, legend row) and `L10PickupData`. | `CheinUI/Sources/L08Clubs/L08ClubLoopData.swift`, `CheinUI/Sources/L10Teams/L10PickupData.swift` | COMPILED (see CI) |
| Sample providers from the prototype data (外滩夜行 · 周五夜游, 慢慢走拍照队, 常客 · 小鹿 9 / 你 4 / 90 天). | same files | UNIT_TESTED (CheinUI tests) |
| Live providers + Core → CheinUI mapping; one shared `ClubLoopFlags` (one `POST /api/config/features` read per token, cached 5 min, any failed read = all off). Registered in `CheinDataLiveRegistry` (shared file, three lines). | `App/CheinDataL08ClubLoopLive.swift`, `App/CheinDataL10PickupLive.swift`, `App/CheinDataLiveRegistry.swift` | COMPILED (see CI) |
| **Existing club detail wired**: the live `club-detail` (`L08LiveClubDetail`) now reads, for its own event list (up to 6 events, sequential), the RSVP summary per event while `clubRsvp` is on and the club calendar subscription while `clubCalendarFeed` is on, into `L08DetailLive.loop`. With no provider or with the switches off it reads nothing. No block renders these facts yet. | `CheinUI/Sources/L08Clubs/L08LiveClubs.swift` | UNIT_TESTED (CheinUI: no provider, switches off = 0 reads, numeric ids only, read limit) |
| Compile fix done in the cloud: the lane's data struct `L08Face` clashed with the existing avatar view `L08Face` (CI run 50429158649, 16 errors). The data struct is now `L08RsvpFace`. The WIP commit's tuple change (`let reply: (Data, Int)`) is kept: it is the Swift 6 fix for assigning a destructured `try await` tuple to pre-declared lets. | `L08ClubLoopData.swift`, `App/CheinDataL08ClubLoopLive.swift` | COMPILED (see CI) |

## Not wired (needs the owner's HTML review first)

1. **Topic-detail member view** (`topic-detail` states `club-session` / `club-ended`). In the prototype this is a new
   block in a yellow dashed box tagged 「新增 · Bet 3」 (who's going, add to calendar, check-in, find teammates,
   invite friends, photo wall). It is new UI, so it is not built. `topic-detail` lives in `L02Discover`, which cannot
   see `L08Clubs`/`L10Teams`; when the block is approved, either move the block into `L08Clubs` (pushed from the club
   context, which is where `via=session` comes from) or add a small `L02ClubSessionData` protocol implemented in
   `App/` over the same `ClubLoopClient`. The data calls it needs all exist (`rsvp`, `reply`, `subscribeCalendar`,
   `checkIn`, `pickupBoard`, `joinPickupTeam`).
2. **Club detail rendering** of `L08DetailLive.loop` (RSVP chips on event cards, Subscribe pill): same review.
3. **Team pages**: the existing live team create / join / leave on the base already go to `/api/team/*` with the
   4-seat cap. Pick-up specific answers on those existing routes (`INVITE_EXPIRED` after the game starts,
   `ALREADY_IN_GAME_TEAM`, `PICKUP_MODE_FIXED` from `join-mode`, `invite.mode = PICKUP` from `team/info`) are still
   shown with the server's own `msg` by `CheinDataL10TeamsLive`; the zh/en copy for them exists in
   `ClubLoopMessage` and should be used once the team coordinator exposes the reason code (team lane).
4. New pages `club-event`, `club-calendar`, `meetup-checkin`, `station-legend`, `pickup-teams`: not built (HTML review).
   They should read `CheinData.resolve(L08ClubLoopData.self)` / `L10PickupData` and hide every entry while
   `isOn(...)` is false.

## Behaviour decisions

- The brief says `GET /api/config/features`; the backend route is `POST` (`ApiConfigController.features`). The existing
  `LaunchFeatureFlagsReader` (POST, strict JSON `true` only) is reused.
- A write that may have reached the server is never resent automatically; the page offers refresh/retry, and the
  pick-up join retry reuses its `requestId`.
- Calendar subscription opens the system Calendar subscribe sheet with the `webcal://` URL; there is no in-app screen.
- Location for check-in: one when-in-use fix via the existing app location service; no background location.
- Production: `ClubLoopClient` refuses the China production host until the routes are reviewed; flipping that is an
  owner decision after #418/#419/#422/#426/#428 are deployed.

## Tests

- `Tests/CoreTests/ClubLoopContractTests.swift`: 25 tests — every doc example decoded, switch off / signed out /
  production send nothing, invalid input sends nothing, reason codes and facts, unknown outcome vs offline, request-id
  reuse, 4-seat cap, every reason code has zh + en copy.
- `CheinUI/Tests/L08ClubsTests/ClubLoopContract.swift` (7) and `CheinUI/Tests/L10TeamsTests/PickupContract.swift` (3).

## CI

See the evidence table in the draft PR body for this branch (`cheinui-compile.yml` and `ios-tests-hosted.yml`
suites `core,cheinui` on the merged branch).

- Compile: **success** at `72bf1d585`, https://github.com/XXsocietyee/chein-app/actions/runs/50444350382 (the pre-cloud run 50429158649 had 16 errors from the `L08Face` clash)
- CheinUI package tests: **success** at `72bf1d585` (run 50444352268, job `cheinui`), including `ClubLoopContract` and `PickupContract`
- CoreTests: builds; 9 failures, all the base's B04 triage set (TopicPricing x6, ProjectEdit x3), fixed on crit/test-debt (#498, CoreTests green there); no `ClubLoop*` test fails
- Contract checks (Linux): 313 failing, the base's exact set
