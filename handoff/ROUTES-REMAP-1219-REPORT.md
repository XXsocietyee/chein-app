# Lane routes-remap-1219: report

2026-12-19. iOS branch `routes/remap-1219` from `origin/native/launch-1217` (`24e160208`). Backend read-only: chengyin
`origin/master` `9e7fa9e7`. Inventory: chengyin `feature/be-missing-routes-docs`
`docs/questify-2026/MISSING-ROUTES.md` (73 rows typed REMAP or STALE). No backend was called. No production access was used.

## Outcome

| | rows |
|---|---|
| REMAP done (call site moved to an existing served route) | 9 |
| STALE flipped to `.newBackendOnly` (on master, not production-live) | 3 |
| REJECT (the existing route behaves differently; remapping would change what the user sees) | 50 |
| NOT-A-CALL (prefix, display string, deny-list or audit literal; nothing is sent) | 11 |
| **Total** | **73** |

The inventory's "use instead" column was often wrong. Examples:
- `/api/club/join-requests` is the organiser's pending-list read, not an apply.
- `registration/create` is a paid signup, not a waitlist join.
- `v2/purchased` lists paid licences only, not free claims.

Most v1.1/later REMAP rows are request/receipt/replay protocols (requestId-keyed read-back, post-processing resume).
The backend has no equivalent for these, so they are BUILD in practice. The inventory should reclassify them.

**v1 impact:** nothing here changes the China 1.0.0 surface.
- The club gap board (`ClubGapBoardView`) is built only in `App/DesignFixtures`.
- The three STALE rows stay refused on production until the deploy.
- The two v1-blocker REMAPs that were not done (`/api/ugc/block`, `/api/user/sms/send`) are not network calls.

## Capability table rule used

- **Remapped call site with no literal left anywhere:** the row is removed (precedent: CB93, uncatalogued adapted paths).
  This applied to `/api/club/join-requests/apply` only. The old path is in no grant, so it is still refused.
- **Remapped call site whose literal remains in doc catalogs, specs or owner grants:** the row stays `.missing`, with a
  `routes-remap-1219:` comment naming the new route. That keeps `isBackendMissing` refusing the old path.
- **STALE:** `.newBackendOnly`, the table's state for "served by a newer backend, not production `014fc0d8`".
  `admitsChinaProductionCall` still refuses these, because they are not in `wiredPatterns` or any grant.
  Flip them to `.liveInProduction` (and wire them) only after the production deploy.
- **Pinned counts:** `callSiteCount` 996→995, `liveInProduction` 647, `newBackendOnly` 0→3, `missing` 349→345.

## Rows changed

| # | Old iOS route | v1 | Now | Contract (chengyin master) | Table row | Tests |
|---|---|---|---|---|---|---|
| 1 | `/api/club/join-requests/apply` | v1-blocker | `POST /api/club/join` | `ApiClubController.join(@RequestBody Club)`; `{id, joinMessage}`; reply `{code:200,msg:"申请已提交，等待主理人审核",data:{state:"pending"}}` | removed | `LeadV1BlockerRemapTests` (4), `K60ClubGapContractTests` apply ×2 |
| 2 | `/api/club/admission/receipt` | v1-blocker | STALE | `ApiClubController` `@PostMapping("/admission/receipt")` | `.newBackendOnly` | `LeadV1BlockerRemapTests.testStaleReceiptRowsAreNewBackendOnlyAndStayClosed` |
| 3 | `/api/club/roles/assign-receipt` | v1.1 | STALE | `ApiClubRoleController` `/roles/assign-receipt` | `.newBackendOnly` | same |
| 4 | `/api/club/roles/revoke-receipt` | v1.1 | STALE | `ApiClubRoleController` `/roles/revoke-receipt` | `.newBackendOnly` | same |
| 5 | `/api/club/activity/cancel` | v1.1 | `POST /api/club/event-ops/waitlist/cancel` | `ClubWaitlistRequest{activityId,ticketId}` JSON (sample adds `ticketId`) | `.missing` + comment | `ClubRemapTests`, K60 |
| 6 | `/api/club/activity/detail` | v1.1 | `POST /api/club/event-ops/occurrence/status` | `ClubEventScopeRequest{clubId,activityId}` → `ClubEventCancellationStateVO` | `.missing` + comment | `ClubRemapTests`, K60 |
| 7 | `/api/club/activity/join` | v1.1 | `POST /api/club/event-ops/waitlist/join` | `ClubWaitlistRequest{activityId,ticketId}` → `ClubWaitlistEntry`; refusal 409 | `.missing` + comment | `ClubRemapTests`, K60 |
| 8 | `/api/club/events` | v1.1 | `POST /api/club/event-ops/series/list` | `{clubId}` → list of `ClubEventSeriesView` | `.missing` + comment | `ClubRemapTests`, K60 |
| 9 | `/api/club/events/Checkin` | v1.1 | `POST /api/club/event-ops/attendance/correct` | `ClubAttendanceCorrectionRequest` (same 7 fields) | `.missing` + comment | `ClubRemapTests`, K60 |
| 10 | `/api/club/events/save` | v1.1 | `POST /api/club/event-ops/series/create` | `ClubEventSeriesRequest` (same 12 fields, requestId idempotent) | `.missing` + comment | `ClubRemapTests`, K60 |
| 11 | `/api/club/notices` | v1.1 | `POST /api/club/event-notification/audience-counts` | `ClubEventCampaignRequest{clubId}` → `{counts:{…},activityScoped}` | `.missing` + comment | `ClubRemapTests`, K60 |
| 12 | `/api/club/notices/send` | v1.1 | `POST /api/club/event-notification/send` | `ClubEventCampaignRequest` → `ClubEventCampaign` | `.missing` + comment | `ClubRemapTests`, K60 |

All 9 remap targets are `.liveInProduction` and in `wiredPatterns`.

`App/ReviewedPlayerWriteLeases.swift` `ClubGapProductionLease` drops the 9 dead old paths and adds none. That lease is
the general China player-write lease. Adding event-ops/notification writes there would have admitted new player
writes, so I left them out.

## Rows not changed (and why)

### v1-blocker
- **`/api/ugc/block`: REJECT.** A moderation dashboard string, not a call. `Adapt5ModerationEndpointTests` pins an
  earlier decision: `/api/im/block` is IM-only and must not be presented as a content block.
- **`/api/user/sms/send`: NOT-A-CALL.** A literal in the fail-closed high-risk deny-list
  (`RegionalHighRiskWriteRoute`); this is the auth area. SMS sign-in already uses `/api/sms/send`.

### Club (REJECT: no requestId replay or receipt read on the backend)
- `/api/club/event-ops/series/original-result`
- `/api/club/open-settings/welcome-note-receipt`
- `/api/club/post/operation/`, `/api/club/post/operation/comment/`, `/api/club/post/operation/receipt`
- `/api/club/badge/original-receipt`
- `/api/club/workbench`: `/club/home` and `/recruit/overview` are not a club-scoped workbench.

### IM (all REJECT except one)
- `/api/im/mute-receipt`, `/api/im/read-receipt`: bare `success()`, no receipt.
- `/api/im/mute-state`, `/api/im/read-state`: the conversation list lacks the message ids and receipt that the flow needs.
- `/api/im/unread-summary`: a single int, versus by_tab/mention/by_channel.
- `/api/im/notify-log`, `/api/im/notify-pref`: the community inbox and its three booleans are different data.
- `/api/im/message/context`: no anchor window.
- `/api/im/poll/create-receipt`: replaying create would make a read-only recovery screen write.
- `/api/im/message`: NOT-A-CALL, prefix of BUILD children.

The plain read and mute paths already use the live `/api/im/read` and `/api/im/mute`.

### Creator / publish (all REJECT except two)
- **`/api/activity/create-requests/*` (3), `/api/project/state-requests/*` (3), `/api/template/author-requests/*` (2):**
  envelope, receipt and resume protocols. The suggested routes are plain writes or other reads (`/project/my` is a list;
  `author-info` is a profile).
- **`/api/topic/cover/*` (5):** owner-bound versioned cover assets. `uploadOSS` plus `topic/update` gives a public URL,
  which changes who can see the cover.
- **`/api/topic/edit-requests/*` (3):** TEST-host-only E2E through `TestHostOnlyRouteAdmission`. Left untouched.
- **NOT-A-CALL:** `/api/common/uploadOSS/receipt` (runtime matcher only), `/api/topic/cover` (prefix).

Possible follow-up design (not a remap): send `requestId` on `/api/activity/publish` and `/api/template/*`, and read
back through `GET /api/author-write/receipt`. That route has no `marks` row yet.

### Play / team / home / misc (all REJECT or NOT-A-CALL)
REJECT:
- `/api/friend/team-invite/{landing,mine,picker}`: seat invitations and team QR are a different feature.
- `/api/team/original-request`: no friend-offer actions in `TeamEventCommandService`.
- `/api/growth/leaderboard/anonymous`: privacy hold. The served leaderboard sends real nicknames and avatars.
- `/api/native/home`, `/api/native/home/return`: the private home point and restore protocol, versus the topic
  project page.
- `/api/play/advanced/time-window`: needs serverNow, next open/close, timezone and version.
- `/api/play/city-orientation/{,answer,receipt}`: a different session model with no answer check.
- `/api/play/route-action`: a replay of one action row.
- `/api/registration/original-event`: audit events, not registration fields.
- `/api/coupon/command-receipt`: a merchant command receipt, versus a player coupon read.

NOT-A-CALL:
- `/api/marketing/product`: prefix. The live L12 call is `GET /api/marketing/product/{id}` and is unaffected.
- `/api/official/v2/events`: prefix for `/{id}/publish-check`.
- `/api/merchant/insight`, `/api/merchant/poi/detail`: audit and display constants. The real call already uses
  `/api/ai/merchant/insight`.

### Workshop (all REJECT or NOT-A-CALL)
- `/api/workshop/owned/{list,detail,package}`: REJECT. Free claims; `v2/purchased` is paid-only
  (`WorkshopMapper.licenses` `paid_at is not null`) with a different schema.
- `/api/workshop/owned`, `/api/workshop/owned/`: NOT-A-CALL, prefixes.
- `/api/workshop/purchased/install`: NOT-A-CALL, money prefix. Paid install already uses `v2/purchased/install/*`.

## Follow-ups for the owner / inventory
1. Reclassify the 50 REJECT rows from REMAP to BUILD in `MISSING-ROUTES.md`, using the reasons above.
2. Optional cleanup: drop the NOT-A-CALL prefix rows from `marks`, or mark them as prefixes.
3. Stale Python checks: `test_growth_source_contract.py:20` and `test_g4_known_gaps.py:63` expect
   `/api/growth/leaderboard/anonymous` to be live, but the table marks it `.missing`. These were not touched.
4. After the next production deploy, flip the 3 STALE rows to `.liveInProduction` and wire them.

## Verification
- Compile check: `cheinui-compile.yml` on `routes/remap-1219` @ `08955b08c`: **success** (runs 50431776112, 50431763790),
  first try, no fixes needed. That workflow builds the app (App/Core/CheinUI). The XCTest targets, including the new
  `Tests/CoreTests/RoutesRemap1219/*`, are not built by it and were not run.
- `Tests/ContractChecks` (Python): 319 failed / 5722 passed on both the base branch and this branch, with the same
  failure set, so nothing new.
