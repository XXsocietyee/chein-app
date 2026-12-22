# Fixture world (DEBUG only)

Testers can exercise every domain of the app on a simulator **without seeded backend data**. A Debug build launched
with `--fixture-world` swaps each domain's data source for a local fixture file. Nothing is sent to a server for the
swapped domains; writes (cancel, refund, join, post, withdraw…) succeed in memory and reset on relaunch. Domains that
are not swapped stay on the live data source (TEST backend only).

Release builds contain none of this: the loader, the lane providers and the app registration compile under
`#if DEBUG` only, and the JSON files are Debug-only resources (`tools/generate_project.py` lists them in the Release
`EXCLUDED_SOURCE_FILE_NAMES`). See **Release proof** below.

## Launch arguments

| Argument | Values | Default | Effect |
|---|---|---|---|
| `--fixture-world` | — | off | Turns the fixture world on: gameplay (`Resources/DebugFixtures/gameplay-fixture-1220.json`, GP-A) **and** every domain below. |
| `--fixture-role <role>` | `member`, `leader`, `director`, `merchant` | `member` | Who the tester is. Each file's `roles.<role>` block is merged over its top level. |
| `--fixture-domains <a,b>` | comma list of the domain names below | all | Swap only these domains; the rest stay live. Unknown names are ignored. |
| `--look <value>` | `themeN` or `fam.pal.font.tN` | — | Gameplay only (unchanged, see `L19LaunchLook`). |

Examples:

```sh
# Everything from fixtures, as a plain member
xcrun simctl launch booted invalid.example.questify.ios --fixture-world
# Club director (主理人): club admin, office, settlement, withdrawals
xcrun simctl launch booted invalid.example.questify.ios --fixture-world --fixture-role director
# Merchant console, only the merchant + notifications domains swapped
xcrun simctl launch booted invalid.example.questify.ios --fixture-world --fixture-role merchant --fixture-domains merchant,notifications
# Leader with only clubs and events from fixtures
xcrun simctl launch booted invalid.example.questify.ios --fixture-world --fixture-role leader --fixture-domains clubs,events
```

The Debug bundle id is `invalid.example.questify.ios` (Config/Base.xcconfig).

In Xcode: Product › Scheme › Edit Scheme › Run › Arguments › *Arguments Passed On Launch*, add the same values
(Debug configuration). Maestro / XCUITest: pass them as launch arguments.

## Domains and files

One file per domain, `fixture-<domain>-1224.json` in this folder. Each is a JSON object; an optional `roles` object
holds per-role overrides (`member`, `leader`, `director`, `merchant`), merged key by key over the top level.

| Domain | File | Replaces (lane protocol → fixture provider) | Covers | Role differences |
|---|---|---|---|---|
| `clubs` | `fixture-clubs-1224.json` | `L08ClubsData` → `L08ClubsFixtureData`, `L08ClubAdminData` → `L08ClubAdminFixtureData` | 5 clubs, 20 member rows, posts, events (recruiting / live / ended / unknown counts), board, join requests, role board, notify, badges, enrolment, profile edit, dissolve blockers, AI plan, group codes | member: plain member of 2 clubs, one application pending, no tools · leader: admin of 9001 + 活动负责人, roster / requests / roles / notify · director: owner (主理人) of 9001 + 9002, every tool, 9001 dissolve blocked · merchant: host status merchant, owns merchant club 9004, no roles / badges / dissolve |
| `events` | `fixture-events-1224.json` | `L12PassesData` → `L12PassesFixtureData` | activity registration records in every state (not started, in progress, completed, pending payment, cancelled, expired, refunding, refunded, manual refund, non-refundable, unknown), market, pass orders, membership, library, gift / redeem (`FIXTURE-OK` succeeds) | member normal membership · leader / director active membership · merchant: merchant membership, no participations |
| `orders` | `fixture-orders-1224.json` | `L13OrdersData` → `L13OrdersFixtureData` | 11 orders across all 9 statuses (incl. 3-seat order), 7 票夹 tickets, 5 coupons (usable, not started, used, expired, void); cancel / refund change state in memory; entry codes `FIXTURE-<id>` | merchant: 我的订单 no-permission state |
| `merchant` | `fixture-merchant-1224.json` | `L09ClubOfficeData` + `L09PayoutData` + `L09EventOpsData` → `L09ClubOfficeFixtureData`, `L14WalletData` → `L14WalletFixtureData` | owned clubs, settlement summary, ledger (all five statuses), funds, payout bind / unbind, event-ops hub, withdrawals (all statuses, two pages), invoices, points | member / leader: no office · director: 1 club, 3 withdrawals · merchant: 2 clubs, payout bound / paused, 6 withdrawals |
| `social` | `fixture-social-1224.json` | `L06MessagesData` → `L06MessagesFixtureData`, `CheinCommunityData` → `CheinCommunityFixtureData`, `L02DiscoverSocialData` (square, saved) → `L02DiscoverSocialFixtureData` | DMs, groups, club channels, system, merchant, message request, muted / unread; post detail with comments; compose / edit; likes, comments | leader / director: club admin channels · merchant: customer DMs, posts go to review |
| `notifications` | `fixture-notifications-1224.json` | `L02DiscoverSocialData` (notices) → `L02DiscoverSocialFixtureData` | 互动 / 活动 / 系统 notices, read and unread, mute / hide / read in memory | leader / director: join request and settlement notices · merchant: merchant-side notices (withdrawal, settlement, new order, refund request) |
| `passport` | `fixture-passport-1224.json` | `L04PassportData` → `L04PassportFixtureData`, `L05JourneyData` → `L05JourneyFixtureData` | summary, history, monthly recaps (2026-10…12), anniversary, goals in every state, export steps, city stamps; stamps (paged), badges wall, objects, promo, xmas | none |
| `roam` | `fixture-roam-1224.json` | `L03RoamLiveData` → `L03RoamLiveFixtureData` (walk and map surface stay live) | official routes + detail, 6 past roams (history), nearby places, nearby teams in every status, apply to team | none |

Known limits: chat threads open the lane's unavailable page (no fixture chat view); ids inside notification targets
are invented and don't match the other files; `L08LiveEvent` has no full / waitlist / cancelled field, so club events
show only recruiting / live / ended; `L12LiveRecord` has no waitlist / review state.

## How it works

- `CheinUI/Sources/CheinRoute/CheinFixtureWorld.swift` — argument parsing (`CheinFixtureWorld.requested/role/domains`),
  the role merge (`CheinFixtureWorld.document(json:role:)`), a lenient JSON tree (`CheinFixtureNode`) and
  `CheinFixtureInstall.run`, which loads each requested domain file from the app bundle (top level or
  `DebugFixtures/`).
- `CheinUI/Sources/<Lane>/<Lane>FixtureData.swift` — one provider per lane data protocol, mapping the file into the
  lane's own value types. Lanes resolve providers through `CheinData` exactly as they do the live ones, so no page
  changes and nothing looks different: only the data source moves.
- `App/CheinDataFixtureWorld.swift` — after the live providers are registered for a session, registers the fixture
  providers over them for the requested domains (`CheinDataLiveRegistry.register`). The app has a session as a
  guest too, so no sign-in is needed.

## Tests

- Loader: `CheinUI/Tests/CheinRouteTests/CheinFixtureWorldTests.swift` (arguments, role merge, domain filter, bundle
  lookup, every file parses for every role, no unmasked phone numbers or non-`example.com` hosts in any file).
- Providers: `CheinUI/Tests/<Lane>Tests/<Lane>FixtureDataTests.swift` load the real files from this folder.
- CI: `.github/workflows/fixture-world-check.yml` (`tests` job).

## Release proof

`.github/workflows/fixture-world-check.yml` (`release` job) builds the Questify scheme in **Release** and runs
`tools/ci/check_release_fixture_free.sh` on the product. It fails if the `.app` holds any `fixture-*-1224.json` /
`gameplay-fixture-*.json` / `DebugFixtures/`, or if any binary or resource in it contains a fixture launch argument
(`--fixture-world|role|domains`), a fixture file name, a `CheinFixture*` type or any `L<nn>…FixtureData` provider.
Locally: build Release, then `tools/ci/check_release_fixture_free.sh <DerivedData>/Build/Products/Release-iphonesimulator/Questify.app`.

## Data rules (public repo)

All data is invented: placeholder names (测试玩家A, Fixture 店长, 示例俱乐部), masked or obviously fake phone numbers,
no home addresses, places only at public landmarks (外滩, 人民广场, 豫园, 西湖断桥) or synthetic points near them,
image URLs empty or `https://example.com/…`. `CheinFixtureWorldTests.fixtureFilesHoldNoRealContactData` enforces the
phone and host rules.
