Replaced by APP-STORE-SUBMISSION.md on 2026-12-22. Kept for history.

# Screenshot plan — Chein 1.0.0 (2026-12-10)

Ten App Store screenshots per language, in store order, for the 6.9" and 6.1" iPhone slots. Each one maps to an existing DEBUG design fixture (`--design-fixture <id>`), so it renders without a network, an account or a real city walk. No PNG is committed. The list tells the story in the order a new player meets the app: find something to play → play it on the street → the city games → rewards → people.

The captions are the overlay text for each frame. Tone per `TRANSLATION.md`: warm, short, verbs first.

## Slots and devices

| Slot | Simulator | Pixels (portrait) | Required? |
|---|---|---|---|
| 6.9" | iPhone 16 Pro Max (or 17 Pro Max) | 1320 × 2868 | Yes. ASC scales it down for 6.5" and 6.3" when those are empty |
| 6.1" | iPhone 16 (or 15) | 1179 × 2556 | Optional. Upload only if the 6.9" text looks small when scaled |

Languages: `zh-Hans` (store locale zh-Hans) and `en` (store locale en-US). 10 shots × 2 slots × 2 languages = 40 PNGs.

Output path for fastlane deliver (gitignored): `fastlane/screenshots/{zh-Hans|en-US}/{NN}_{slot}_{id}.png`, e.g. `fastlane/screenshots/en-US/03_69_fog.png`. deliver assigns the slot from the pixel size; the `NN_` prefix keeps the order.

## Launch arguments

```
--design-fixture <fixture id>
-preferences.language <en|zh-Hans>
-AppleLanguages (<en|zh-Hans>)
-AppleLocale <en_US|zh_Hans>
```

The 8-shot harness `--appstore-screenshot <id>` (`App/DesignFixtures/AppStoreScreenshotHarness.swift`, `tools/render_appstore_screenshots.py`) already covers shots 1 and 10 and the old tab set. To render this plan with the script, the integrator adds the new rows to `AppStoreScreenshotHarness.shots` (one line each, same shape) and to `docs/release/appstore-screens.md`; this lane did not edit that Swift file because it belongs to another lane.

Before capturing, set the status bar: `xcrun simctl status_bar booted override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3`.

## The ten shots

| # | id | Fixture (`--design-fixture`) | What the frame shows | en-US caption | zh-Hans caption |
|---|---|---|---|---|---|
| 1 | home | `d2-home` | Home feed: topics and activities near you | Find a story in your city | 在你的城市找一个故事 |
| 2 | story | `shots-story-stardust` | A topic chapter in the Stardust look, story text over the map | Every street has a chapter | 每条街都是一章 |
| 3 | fog | `roam-fog-engine` | City Fog lifting along a walked roam route | Walk to lift the City Fog | 走一走，拨开城市迷雾 |
| 4 | square | `d2-square` | The Square feed: what other players are up to | See where everyone's walking | 看看大家在哪儿走 |
| 5 | orienteering | `shots-play-map` | City orienteering map with stops and the HUD | Race the stops with your team | 和队友冲刺城市定向 |
| 6 | game | `shots-game-photo` | A mini-game at a stop (photo check) | Play a game at every stop | 每一站都有小游戏 |
| 7 | badge | `celebration-badge` | Badge celebration after a check-in | Check in, earn badges | 打卡，收集徽章 |
| 8 | passport | `ia-passport` | Passport with stamps and badges | Your passport keeps it all | 护照收好每一步 |
| 9 | tickets | `e4-tickets` | Ticket wallet with an event ticket | Tickets in your wallet | 门票都在票夹里 |
| 10 | clubs | `d4-directory` | Club directory | Join a club, walk together | 加入俱乐部，一起出发 |

Alternates if a frame does not look right on the final build:

| Replaces | Fixture | Why it is a good stand-in |
|---|---|---|
| 2 story | `shots-story-paper` | Same chapter in the Paper look (light) — use it if two dark frames sit side by side |
| 3 fog | `shots-roam-fog` | Same engine via the parity host |
| 4 square | `shots-game-qa` | A second mini-game, if the Square looks empty |
| 5 orienteering | `d2-play` | The play screen the 8-shot harness already renders |
| 6 game | `shots-game-qa` | Quiz game; less camera UI |
| 7 badge | `celebration-root-badge` | Badge through `.cyCelebrationRoot()` |
| 8 passport | `g-passport` | Passport on the parity transport |
| 10 clubs | `shots-club_home` | Club home on the parity host, if the directory looks empty |

`xmas-route` (Christmas Tree Hunt) is a seasonal topic: use it only in a December promotional set, never in the base set.

## Checks before upload

- [ ] Every frame is from the archived 1.0.0 build's look (same tokens and fonts), in both languages; no English left in a zh-Hans frame and no Chinese in an en frame except place names.
- [ ] No frame shows a price, a buy or pay button, a withdrawal, or a bank card (1.0 sells nothing; Guideline 3.1.1).
- [ ] No frame shows a DEBUG label, "Unknown design fixture", or a fixture title bar. The `g-*` fixtures (`g-passport`) carry a gap title; prefer `ia-passport`.
- [ ] No real person's name, face, phone number or exact home location. Fixture data is synthetic.
- [ ] Captions fit one or two lines at the 6.1" size; English is 1.5–2× longer than Chinese.
- [ ] Shot 3 (City Fog) and 5 (city orienteering) match what the review notes describe, so App Review sees the same features.

## City Monopoly (not in the base set)

City Monopoly is off in Release builds: `QUESTIFY_CITY_GAME_REGION` is empty outside Debug (`Config/Base.xcconfig:36-38`), so the reviewer would see "City Monopoly is not open in this build." Screenshots must not show a feature the build does not have (Guideline 2.3). When the owner sets a reviewed region for Release, replace shot 4 with `city-board` (alternates `city-property-open`, `city-dice-won`), captions "Claim the city in City Monopoly" / 「城市大富翁，把城市占下来」.
