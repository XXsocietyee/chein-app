# Appearance (light / dark) per area — 2026-12-10

Lane `light-mode` (cloud-1209, wave 6). Source of truth for which screens follow the device appearance and which are
dark (or light) by design. Read with `chengyin-master-design-system-v3.md` §1, §3 and §9.2.

## What ships today (read from the code, not the brief)

The brief said "the app follows the system appearance". It does not: since G11 (`c760f1a7e`, 12-01) the role roots
force one appearance for the **whole window**, sheets included.

| Root | Where | Appearance |
| :--- | :--- | :--- |
| Player shell `roleTheme(.player)` (`cyPlayerRoot()`) | `App/QuestifyApp.swift` (tabs, onboarding, welcome) | **dark**, `window.overrideUserInterfaceStyle = .dark` (`App/Theme/RoleTheme.swift`) |
| Merchant console `roleTheme(.merchant)` | merchant root container | **light** |
| Creator authoring `cyCreatorAuthoringRoot()` | 主题编辑 / 玩法模板编辑 (67 call sites) | **light** (asks the shell arbiter, so the window turns light while it is on top) |
| Theme play `cyThemePlay(look)` | story reader, station sheet, games, HUD | the route look (STARDUST / WASTELAND / CITY dark, **PAPER light**) |
| Widgets / Live Activities | `LiveActivityWidget/` | Live Activities + board widgets **dark** (`activityBackgroundTint` black + `.colorScheme .dark`); the next-stop widget **follows the system** with system colours |

So the light-mode bug found on 12-10 (d2-home: white "Hi, Mia · Player · Shanghai" on near-white) was a **fixture**
artefact: `D2Fixture` used `themeDomain(.player)` (which follows the device) instead of the player role root, so a light
simulator showed a state that never ships. The header itself also hard-coded white over a page-coloured hero, which
would break the day the player root follows the system — both are fixed (see "Changes").

Changing the player policy to "follow the system" is an owner decision (v3 §1 says the player is forced dark; §9.2
forbids touching `CYDomainPalette.followsSystem`). This lane does **not** flip it. It makes the player screens correct in
both appearances, so the flip becomes one line (`ThemeDomain.player.colorScheme` / `RoleTheme.reviewScheme`) once the
owner wants it, and it lets light mode be reviewed today with `--appearance light`.

## Policy per area

| Area | Appearance | How it is enforced |
| :--- | :--- | :--- |
| Player shell: 首页, 发布/探索, 俱乐部, 广场, 我的, 票夹, 详情页, 设置, 搜索结果 | **follows the player root** (dark today); every colour is a `CYDS.Tone` token so it is also correct in light | role root; tokens |
| Play stage (topic play, story reader, in-play tools, HUD, native game kits) | **dark-only** (look-driven inside `cyThemePlay`; PAPER is a light *surface*, but the stage chrome stays dark) | `.preferredColorScheme(.dark)` / `.cyDarkOnlyScreen()` at the play root |
| Roam map (漫游), free exploration map, City Fog, city orientation run, stamp camera | **dark-only** | `.cyDarkOnlyScreen()` at the screen root |
| Roam pages that are plain lists (hub, passport history, finish report, official tasks) | follow the player root | tokens |
| City Monopoly (城市大富翁) board and its sheets | **dark-only** | `.cyDarkOnlyScreen()` at the board root |
| Channel / messages (频道) | **dark-only** (OLED channel design) | `NativeChannelScreenPresentation` `.preferredColorScheme(.dark)` |
| Search map explorer sheet | **dark-only** (map) | `GlobalSearchView` sheet `.preferredColorScheme(.dark)` |
| Dynamic-island toast, celebration stage, medal stage | dark capsule / stage in both appearances | `CYDS.Tone.onMedia` on a dark backing |
| Merchant console, creator authoring | **light-only** | role root / `cyCreatorAuthoringRoot()` |

### Dark-only roots in code

| Screen | Root |
| :--- | :--- |
| Topic play stage | `App/PlayExperienceView.swift` `body` → `.cyDarkOnlyScreen()` (look scopes below it still set their own scheme, so PAPER stays light) |
| Walk mode | `App/PlayWalkModeView.swift` |
| Live roam map | `App/RoamLiveSessionView.swift` (dark while the map shows; the finish report that replaces it follows the root) |
| Free exploration map / experience | `App/NativeR2/FreeExplore/NativeFreeExploreMapView.swift`, `App/FreeExplorationViews.swift` (`FreeExplorationExperienceView`) |
| City orientation run | `App/NativeR2/CityOrientation/CityOrientationRunView.swift` (dark when no look; a look sets its own scheme) |
| Stamp camera | `App/RoamStampCameraView.swift`, `App/RoamStampFramingCamera.swift` (`overrideUserInterfaceStyle = .dark`) |
| City Monopoly board, city roam root | `App/CityKit/CityMonoScreen.swift`, `App/CityKit/CityRoamRootView.swift` (pages pushed inside the city root are dark too) |
| Medal stage, badge unlock cover, stamp slam | `App/DesignSystem/CYMedalStack.swift`, `App/DesignSystem/CYCelebrationViews.swift` |
| Portfolio image viewer | `App/SocialPublicProfileView.swift` |
| Channel, search map sheet | already forced (`NativeChannelScreenPresentation`, `GlobalSearchView`) |

Native game kits (`NativeGameShell`) are **not** forced: each skin sets its own scheme and the kit is also embedded inside
station sheets.

## Rules for new code

1. On a surface that adapts (`CYDS.Tone.bg/card/raised`, `cyPageBackground`, List/Form, system materials, glass): use
   `CYDS.Tone.text / text2 / text3 / accent / onAccent / hairline`. Never `.white` / `Color.black`.
2. On media that is dark in both appearances (photo, video, board, map chrome, dark look): `CYDS.Tone.onMedia` /
   `onMedia2`, always over a dark backing: `.cyMediaScrim(.bottom|.top)` on the media, or `CYDS.Tone.mediaScrim`
   behind a small label. `mediaScrim` is black 60 %: white body text keeps 4.5:1 and `onMedia2` (82 %) keeps 4.5:1
   even on a pure-white photo.
3. A page-coloured hero (`CYFullBleedHero`) melts into `Tone.bg`, so its caption and any header on it use `Tone.text`;
   the top scrim is `Tone.bg`-tinted so the status bar (black in light, white in dark) stays legible.
4. Photo cards: `CYPhotoCard` and `CYProgressiveCardBlur(darkScrim: true)` / `CYProgressiveBlur(darkScrim: true)` keep the
   photo dark under the caption in both appearances, so their captions are `onMedia` / `onMedia2`. The default blur
   (`darkScrim: false`) melts into `Tone.bg`, so captions on it are `Tone.text`.
5. A screen that is dark by design calls `.cyDarkOnlyScreen()` once at its root (status bar and system controls follow).
6. Contrast: WCAG AA — 4.5:1 body, 3:1 large text (≥ 17 pt semibold / 24 pt regular).

## Reviewing light mode

- Real app (debug): launch with `--appearance light` (or `dark`). `RoleTheme.reviewScheme` makes the player and merchant
  roots render in that appearance; dark-only roots stay dark. Release builds ignore the argument.
- Design fixtures: `--design-fixture <id> --appearance light|dark`. By default a fixture now shows the appearance its
  shipping root gives it (`cyFixtureAppearance(_:)`), so player fixtures are dark and merchant/creator fixtures light,
  whatever the simulator setting; the argument overrides that for review.
- Screenshot flows: see the PR body for the flow script flag.
