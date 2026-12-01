# G10-looks — route looks on the story reader

- **Lane:** G10-looks · branch `parity/g10-looks` (from `origin/parity/g1-integration`). Never merged.
- **Brief:** `docs/parity-g10/briefs/looks.md` on `origin/parity/g1-briefs`.
- **Evidence:** screenshot run 46611205825, contact sheets `docs/parity-g10/shots-r1/` on `origin/parity/g1-briefs` (shots 04, 06-09).
- **MP truth:** `XXsocietyee/chengyin` `origin/feature/wave2-integrated-1130`, `chengyinhub-xcx/pages/play/`: `look-tokens.wxss`, `index.wxml:172, 255-260`, `index.wxss:445, 475, 617-624, 1685-1689, 1878-1879, 1932-1941`, `utils/play-look.js:33-41, 55-57`, `utils/theme-look.js:98-128`, `utils/story-font.js`.
- **No Swift toolchain here.** Nothing was compiled or run on a simulator. Every declaration used was read; the dispatched CI is the compile and test check.

## 1. Why the four looks rendered the same

The shot fixture did supply a look (through an injected reader), and the background did change: the four default palettes are near-black (`#0A0A0A`, `#1D1B18`, `#0E1012`, `#0B0B0F`), which is why they read as "the default dark style", also in light mode. A default-palette look is dark in the MP too. Everything else on the surface stayed the same because of four product defects.

| # | Defect | Where | Effect |
|---|---|---|---|
| 1 | **Look not passed on the play path.** The look decoded from `/api/play/nodes` was only handed to the facts store by `PlaySessionReader` (`onNodes`, used by the activity detail page). The play page and the reader load through `PlayExperienceCoordinator`, which never fed the store. | `App/AppSession.swift:1294`, `App/CloudB3Production.swift`, `App/ChapterStoryView.swift`, `App/PlayExperienceView.swift`, `App/FreeExplorationViews.swift` | A run opened without the activity page having read the nodes first (continue from home, relaunch, deep link) found no facts and drew the legacy look. A look the author changed later stayed stale. |
| 2 | **Look scope outside the domain screen.** `.cyThemeLook` wrapped `.cyDomainScreen`, whose own `.tint` sits closer to the content and wins. | `App/ChapterStoryView.swift` `body` | The look accent never reached the reader's controls (toggle, buttons stayed system blue in every shot). |
| 3 | **Story font never applied.** `Text.cyText(.body).font(storyFont)`: `cyText` sets its font closer to the Text, so the outer `.font` lost. | `App/NativeR2/Story/NR2StoryReaderParts.swift` `NR2NarrationText`, `App/ChapterStoryView.swift` r1 text case | `look.storyFont` (SONG / KAI / HEI / BOLD) and the 「[手写]」 face never showed. |
| 4 | **Reader parts ignored the look.** The chapter title used a fixed system bold; kicker and stats used system secondary; cards used the domain card. | `NR2ChapterOpener`, thought / voice cards, reveal bubble | Title family, weight and tracking, mute colour and card colour did not follow the look. |

The decode itself was correct: `PlayThemeLookTokens.read` takes `look` as a JSON string or an object, falls back to `look_json`, and normalises like `theme-look.js normalizeLook`.

## 2. What changed (product path)

| Change | File |
|---|---|
| `PlayThemePresentationFacts.resolve(result:reader:)`: the facts of the `/api/play/nodes` response the page is showing come first (MP `_applyLook(d.look)` on every nodes read). The session reader only fills what the response lacks. `PlayThemePresentationFacts(server:)` and `CYThemeLook(tokens:)` are the single mapping; the facts store uses the same one. | `App/PlayThemePresentation.swift`, `App/CloudB3Production.swift` |
| The reader, the play page and free exploration resolve their look through it. | `App/ChapterStoryView.swift`, `App/PlayExperienceView.swift`, `App/FreeExplorationViews.swift` |
| The look scope now sits inside the domain screen, so ink, accent (`tint`) and light / dark scheme of the look win on the story surface. | `App/ChapterStoryView.swift` |
| `CYStoryLookBar`: inside a look the navigation bar takes the look ground and the look's scheme (MP `.chfull__cap` is the atmosphere colour). A 白 or 纸本 · 黄 palette keeps a dark, readable title. | `App/DesignSystem/CYStorySurface.swift` |
| `CYStorySurface` (bg, ink, mute, accent, card, control, scheme, story face) is the testable token set of the story surface. | `App/DesignSystem/CYStorySurface.swift` |
| `cyStoryParagraph`: the story face set on the Text itself, 17 pt, MP line height 1.95 (as Dynamic Type scaled line spacing), look ink, survival text shade (`.look--survival .lk-story`). Used by narration, role lines and the r1 text case. | `CYStorySurface.swift`, `NR2StoryReaderParts.swift`, `ChapterStoryView.swift` |
| `CYStoryFont.Face` (HAND / SONG / KAI / HEI / BOLD): unknown or missing is HAND; a 「[手写]」 paragraph is always HAND (`.cy-story-note`). Font names are tried in the MP font-family order; a missing Song / Kai face falls back to the system serif, a missing hand face to the system face, as the MP list does. BOLD is black italic; the MP −.01em letter spacing (0.17 pt) is left to the system spacing (design-consistency rule: no custom tracking). | `App/DesignSystem/CYChapterFlip.swift` |
| Chapter opener: title takes `.lk-title` (look family, weight, tracking; cyber accent). Kicker, opening line and stat labels take `--lk-mute`. | `NR2StoryReaderParts.swift` |
| Thought / legacy voice cards use the look card (`.lk-card`) inside a look; the reveal bubble uses the look card colour. | `ChapterStoryView.swift` |

## 3. Paragraph boxes

Cause: `chapterSegmentRow` applied `.cyThemeEdge(...)` to every segment. With the native r2 reader on it passed `mood: nil`, which still drew a 0.5 pt stroke with the look's card radius around each paragraph, divider and button (rounded for stardust, square for the others, as in shots 06-09).

MP `.chfull__para` is flowing text: no border, no background (`index.wxss:445`). Fix:

| MP | App now |
|---|---|
| No box around a paragraph | The stroke overlay is removed from the story stream (both readers). |
| 17 px, line height 1.95 (`:445`) | `cyStoryParagraph`: body 17 pt, line spacing 13 pt at the default size, scaled with Dynamic Type. |
| Paragraph gap `--cy-space-5` 48rpx (`:1685`) | Column spacing 24 pt in the native r2 reader (r1 keeps 28 pt). |
| Text margins 96rpx left, 64rpx right (`:1686`) | Text paragraphs 48 pt / 32 pt from the screen edge. A line with a speaker keeps its name in the left margin. Wide blocks keep the page inset. |
| `.chfull__divider`: 1 px hairline, 40 % wide, centred, 12 px above and below (`:475`) | `CYStoryDivider`, same measures, ink at 20 % inside a look. |
| Native text | SwiftUI `Text`, selectable, Dynamic Type. |

## 4. HUD debug rows

"Play HUD · FIXTURE" and "转向 ±15° · FIXTURE" are not product code. They were in `App/DesignFixtures/R4PlayFlowFixtures.swift` (`r4-play-hud`): the file is `#if DEBUG`, the directory is in Release `EXCLUDED_SOURCE_FILE_NAMES`, and `tools/check_design_fixture_release_exclusion.py` audits its symbols (result in section 7). No Release build contains them. `PlayHUDNextStopCard` and `PlayHUDBar` hold no debug text.

For the screenshot: `r4-play-hud` (shot 04) no longer shows the label or the rows; the panel shows the synthetic route name. The two turn rows moved to a separate DEBUG fixture `r4-play-hud-turn`, without the word FIXTURE. Lane G10-fixtures has the same item for shot 04, so the two branches may touch the same lines.

## 5. Screenshot fixture

`shots-story-*` no longer injects a reader. Each fixture puts `look` into the synthetic `/api/play/nodes` reply as the server sends it (the look_json as one JSON string), so the shot exercises decode → resolve → story surface:

| Shot | `look` | Expect |
|---|---|---|
| 06 stardust | `{"style":"STARDUST","storyFont":"KAI"}` | `#0A0A0A` ground, `#F2F2F0` ink, serif title, Kai face |
| 07 paper | `{"style":"PAPER","palette":"YELLOW","storyFont":"SONG"}` | light `#E6DCC4` ground, `#2B241A` ink, `#A3281D` accent, heavy serif title, Song face, light bar |
| 08 survival | `{"style":"SURVIVAL","params":{"climate":"CLEAR","volatility":"CALM"},"storyFont":"HEI"}` | `#0E1012` ground, `#FF8A3D` accent, tracked bold title, system face |
| 09 cyber | `{"style":"CYBER","params":{"neon":"CYAN_PINK"},"storyFont":"BOLD"}` | `#0B0B0F` ground, `#2DE2E6` accent and title, black italic face |

The chapter also has one 「[手写]」 paragraph.

## 6. Tests

`Tests/AppUnitTests/G10StoryLookTests.swift` (13 tests): nodes JSON with `look` as string and as object → surface tokens for the four styles; light palettes; cyber neon; `normalizeLook` fallbacks (unknown style, `look_json` key, absent and empty look, nil result); look without palette takes the chapter palette; the response wins over the session reader and the reader fills a response without a look; server facts map 1:1; story font faces; 「[手写]」 always HAND; font candidates by availability; column metrics; survival shade.

## 7. Checks run here

| Check | Result |
|---|---|
| `python3 tools/check_design_fixture_release_exclusion.py --write` | PASS: Release excludes 79 design-fixture sources; no audited fixture symbol in the Release projection (the removed `ParityShotsLookReader` left the audit list). Release itself was not compiled. |
| `python3 tools/generate_project.py` | Regenerated: 4279 native sources, 888 app-unit sources; the new source and test file are registered. |
| `python3 tools/check_design_consistency.py` | PASS (a first run flagged the BOLD −.01em tracking; removed). |
| `python3 tools/check_scaffold.py` | PASS (exit 0). |
| `python3 -B tools/current_ci.py refresh --base 24bc3b29… --required-since 2c2b9d74…` then `check` | `CURRENT_LEDGER_WRITTEN`, then `PASS_CURRENT_SOURCE_LEDGER` (native methods 29 890). The shallow clone first lacked the base commits; they were fetched by sha. |
| `python3 -B -m unittest tools.tests.test_current_ci tools.tests.test_current_native tools.tests.test_export_current_ui_audit` | 101 tests OK. |
| Swift build, `G10StoryLookTests`, screenshots | **Not run** (no macOS / Xcode here). |

## 8. Not done / for the owner

| Item | Why |
|---|---|
| Hand face file | `LongCang-Regular` is not in the app bundle, and iOS does not ship Songti SC or Kaiti SC by default. Until a font file is bundled, HAND shows the system face (the MP does the same when its online font fails to load) and SONG / KAI show the system serif. Bundling Long Cang (SIL OFL 1.1) needs an owner decision on app size. |
| Stardust · 黑 story ink | MP story text reads `--atmo-text` (`#FFFFFF` for stardust · 黑) while `--lk-ink` is `#F2F2F0`. The app uses the look ink, as the brief names the look tokens. The other 19 style × palette pairs have the same value in both. |
| Per-look text reveal, survival `times` tint, paper / cyber texture layers | Already listed as open in `docs/parity-g8/play.md` (E13, E26). Not in this brief. |
| `PlayReaderHUD` (top stack over the story) | Keeps its own HUD styling; not restyled per look here. |
| Bottom dock over the end-of-chapter button (shots 06-09) | The dock overlaps the 返回 button at the end of a short chapter. Layout issue outside this brief. |

STATUS: DONE, NOT COMPILED - the three brief items are fixed in code and the unit tests are written. The look from `/api/play/nodes` now reaches the story reader on every entry path and restyles ground, ink, accent, card, title and story face; paragraphs are flowing text with MP spacing; the HUD debug rows are DEBUG-fixture-only and gone from the screenshot fixture. Python gates pass (fixture exclusion, design consistency, scaffold, ledger check, 101 tool tests). Unverified: Swift compile, the 13 new tests and the re-shot screens need the lead's CI and parity-shots run. Open for the owner: bundling the Long Cang hand font (until then HAND looks like the system face, SONG / KAI like the system serif).
