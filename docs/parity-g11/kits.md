# G11-kits: mini-game (playkit) screens on the design system

Branch `parity/g11-kits`, from `origin/parity/g11-ds` (`74c868fba`, API v1), with DS v2 (`aeb4d6fcc`) merged in.
Spec `docs/design-ref/DESIGN-SYSTEM.md`, usage guide `docs/design-system.md`. Content, copy, identifiers and flows are unchanged; only the system under them moved.

## 1. Screens

Lint count = `tools/check_design_lint.py` G11 hits in the file, before → after.

| Screen | Before | After | Lint |
|---|---|---|---|
| Stage frame (`NativeGameShell`) | Bottom action: own 56 pt capsule style (`NativeGamePrimaryButtonStyle`); look read from the environment only | Bottom action: DS L primary (`.cy(.primary, .l)`, spinner through `isLoading`); the stage enters `cyThemePlay(look)`, so every DS part inside takes the route look; the bottom bar reads the skin's light / dark | 6 → 0 |
| Verdict / result card (`NativeGameShell.resultSheet`) | `NavigationStack` + `List` sheet, 完成 and share in the toolbar, 再试一次 / 继续 as system buttons in a list row | `CYSheet` (grab bar, title + ✕, half / full, look surface in theme play: STARDUST jelly glass). 继续 (primary M), 再试一次 (secondary M), 完成 pinned at the bottom; score as the DS stat number; share as a text button in the body | in the row above |
| Retry | system `.bordered` large button in the result list | secondary M, pinned in the verdict sheet | in the row above |
| Permission / sensor missing (`NativeGamePermissionView`) | system prominent + bordered | primary M + secondary M | in the row above |
| Submit confirm (`PlayKitScreen` review) | `NavigationStack` + `Form`, 取消 in the toolbar, 确认 as a system button in a row | `CYSheet`, 确认 (primary M) and 取消 (secondary M) pinned | 2 → 0 |
| Discard unsaved answer (`PlayKitScreen`) | system `confirmationDialog` | `CYSheet`, 放弃 (destructive M) and 继续编辑 (secondary M) pinned; the kit closes after the sheet has gone | in the row above |
| Recovery row (`NativeGameScreenHost`, `PlayKitScreen.recovery`) | system bordered / unstyled buttons | secondary M (核对 / 重试), text M (刷新), secondary M (terminal 关闭) | 2 → 0 |
| Photo, scan, album, object card (`CameraKits`) | 28 system styles, capsule shapes and tints; scan reply bubble forced light | primary / secondary L and M, text M; album 完成相册 / 返回 are L primary / secondary; card pager S; reply bubble through `nativeGamePaper` | 30 → 0 |
| Coin, dice, draw deck, journey check (`ChanceKits`) | borderless + own fonts; system prominent / bordered | text L for 换一张 / 就这张 (deck ink kept), text M 回到牌堆; journey 掷骰 / 判定 primary L, 重掷 secondary L, 继续 text M | 10 → 0 |
| Daily sign slip, branch (`ChoiceKits`) | slip and share image forced light; borderless links | slip ink through `nativeGamePaperInk`; 撕不下来 text S; the address stays an inline link (`.plain`) | 4 → 0 |
| QA, price pair, estimate, note (`NativeGameAnswerKits`) | picture and price cards as system prominent / bordered buttons | `NativeGameChoiceCardStyle` (DS): raised card, accent fill when selected, look shape in theme play; radio dot `.plain` | 5 → 0 |
| Hidden object, blind taste (`NativeGameKitsB`) | system buttons | secondary M (重试图片), primary L (尝好了) | 3 → 0 |
| Compass, shout, quiet, steps (`NativeGameSensorKit`) | system bordered | secondary M (跳过) | 1 → 0 |
| Sort, match, classify, bingo, silent order (`NativeGameSortKits`) | QR card forced light; borderless 认输; bingo cell help as `NavigationStack` + `List` sheet | QR on `nativeGamePaper`; 认输说话 text S in its orange; bingo cell help is a `CYSheet` with 知道了 pinned | 3 → 0 |
| Accusation (`NativeGameKitsC`) | system `confirmationDialog` for 最终指认; clue as `NavigationStack` + `List` sheet | both are `CYSheet`: 确认指认 (primary M) / 再想想 (secondary M) pinned; clue with 收起 pinned | 0 → 0 |
| Legacy accusation and letter pool (`PlayKitQuestoViews`) | `PlayKitCenteredPanel` with its own detents, buttons in the scroll body; system letter keys | `PlayKitCenteredPanel` draws through `CYSheet` with a pinned footer; letter keys secondary S, 清空 secondary L, 提交 primary L | 5 → 0 |
| Legacy forms: true / false, image guess, profile, note, photo, scan, estimate wheel, reasoning, DIY name, slow task (`PlayKitNewGameForms`, `PlayKitPersonalForms`, `PlayKitQuestionForms`, `PlayKitReasoningForms`, `PlayKitLegacyViews`) | 23 system styles | primary L for the kit's submit, secondary M / L for options and steps, secondary S for preset chips | 23 → 0 |
| Cooldown (`PlayKitCooldownNotice`), HUD, limit bar, count-in, timed kits, barter / mixer | already on DS tokens, no system button styles | unchanged | 0 → 0 |

Total in the lane's files: 94 → 0 (system button style 88 → 0, light background 6 → 0). Tree: 2,064 → 1,970.

## 2. Design-system additions (`App/DesignSystem/CYGameSkin.swift`, no new file)

| Item | Why |
|---|---|
| `NativeGameChoiceCardStyle` | A selectable answer card is not a button, so the three button sizes do not fit it. One implementation, look-aware. |
| `nativeGamePaper(_:in:)`, `nativeGamePaperInk()` | Game artwork on its own paper (receipt slip, QR card, scan reply bubble). Replaces the three forced-light scopes in kit files. |
| Removed `NativeGamePrimaryButtonStyle` | The 56 pt capsule was a fourth button size. |

## 2b. Owner verdicts (DESIGN-SYSTEM.md §6, 2026-12-01) and DS v2

DS v2 (`feat(ds): G11 设计系统 v2（业主审阅）· 原生优先`, `aeb4d6fcc`) is merged into this branch. §6 overrides the sizes named in the table above (M / S there are now all 52 pt).

| §6 rule | In the kits | State |
|---|---|---|
| 1. One button size (52 pt), full width or equal pair | Every kit button uses the one size: no `.m` / `.s` and no `size:` argument is left in the lane's files (82 `.cy(…)` call sites). Stand-alone buttons are full width; only inline text links, preset chips and the hangman mode link stay hug-width. Letter-pool keys are key tiles (`NativeGameChoiceCardStyle`); card pager, sort arrows and the camera overlay close are 44 pt `CYGlassIconButton`s. | Done |
| 1. Text link blue, no underline | 17 call sites use the `.text` kind, which v2 draws as the blue link. The daily-sign 撕不下来？点这里 link keeps the underline the mini-program gives it. | Done (one underline kept, see §4) |
| 2. Native glass | The 11 raw materials in kit files (dice value, coin card, jigsaw badge, sort row, camera overlay labels, count-in backdrop, price tag) are `.cyGlass(in:)`. | Done |
| 3. Floating bottom primary | The shell's bottom action has no bar or background behind it. | Done |
| 4. Floating sheets, no ✕ | All kit pop-ups are the v2 native `CYSheet`: verdict, submit confirm, discard, accusation, clue, bingo help, and upload / skip-photo / reload confirm (`PlayKitConfirmSheet`). The ignored `onClose:` arguments are removed. Every sheet has a pinned Cancel / Done except the verdict when 继续 is offered (继续 and swipe close it). | Done |
| 7. No stroke on theme cards and pop-ups | Stroke removed from the answer card style and the cooldown notice; pop-up surfaces are v2's. Kit artwork (bingo pieces, dashed photo frame, selected-picture ring) keeps its drawing. | Done |
| 8. PAPER aged, SURVIVAL minimal metal, CYBER refined | Come from the v2 pop-up surface; kits draw none of their own. | Done by merge |
| 10. Glowing pill toast for completed / sent | Not applied: DS v2 has no glowing toast (its `CYToast` has a plain success tone). A pass still announces through the island status. | Open, needs a DS component |

Further screens moved after the first pass: journey check reopen, daily-sign save retry, profile previous, strike-through restore, barter undo, image-guess reveal, compare reload, accusation next suspect, sensor skip / stop, stopwatch pause / abort, camera overlay open / settings / close, spatial settings, silent-order start, legacy image retry.

Lint in the lane's files, all kinds including v2's: 105 → 0 (system button style 88, light background 6, raw material 11). Tree after the merge: system button style 1,953, light background 13, raw material 65, button size 6, footer bar 10, option sheet 11.

## 3. Checks run here

| Check | Result |
|---|---|
| `python3 tools/check_design_lint.py` | PASS; baseline lowered with `--update` (only this lane's 16 files changed in it) |
| `python3 tools/check_design_consistency.py` | PASS; one stale `allowed` entry removed (`CameraKits.swift` raw radius) |
| `python3 tools/check_scaffold.py` | PASS |
| `python3 -B tools/current_ci.py refresh --base 24bc3b29… --required-since 2c2b9d74…`, then `check` | `CURRENT_LEDGER_WRITTEN`, `PASS_CURRENT_SOURCE_LEDGER` |
| 25 contract checks that read the kit sources (`Tests/ContractChecks/test_playkit_*`, `test_compare_game_contract`, `test_global_chrome_domain_contract`, …) | Same result as on the base: 22 OK, 3 failing before and after (`test_play_experience_contracts`, `test_playkit_camera_presentation`, `test_reasoning_feedback_lifecycle`) |
| `tools/check_a11y_lint.py`, `tools/check_l10n.py` | Fail the same way on the base tree (2 and 25 problems, none introduced here) |
| Swift build, unit tests, UI tests, screenshots | **Not run**: no macOS / Xcode in this container and no CI workflow triggers on this branch |

## 4. Not done / open

| Item | Why |
|---|---|
| Swift compile | Written with short expressions and read back by hand only. Needs a CI or parity-shots run on this branch. |
| Screenshots of the `shots-game-*` fixtures | The fixtures (`ParityShotsGameHost`, `ParityShotsHangmanHost`) still build the same `PlayKitScreen` API; no fixture was changed. They were not rendered here. |
| Light kit skins (qa light, estimate, bingo, draw, glass, album) | Kept. They are the mini-program's own stage skins and only apply when the route has no look. On a light skin the DS primary is the black pill (light tokens), not the MP white capsule. Owner call if stages without a look should be dark only. |
| Hint sheet (`NativeGameHintSheet`) | Belongs to lane G11-play (hint sheet is in its scope). Untouched. |
| Verdict overlay (`CYPlayVerdictOverlay`) | Presented by `PlayExperienceView` (lane G11-play). Untouched. |
| Camera, scan and spatial purpose prompts | Still system `confirmationDialog`s: their action opens the camera or a picker, and a second presentation cannot start while a sheet is closing. Photo skip, upload and compare reload are now sheets. |
| 撕不下来？点这里 underline | §6.1 says text links have no underline; the mini-program underlines this one. Kept as content; one line to drop if the owner wants it gone. |
| Row-style choices | Option rows, suggestion rows, clue rows and rule rows are tappable list rows, not buttons, so the button size does not apply to them. |
| Result sheet body | The kit's own result rows (`outcome`) are list sections reused in the sheet's scroll body, so they read as plain rows there, not as a grouped card. |
| Share on the result | Moved from the toolbar into the sheet body as a text button (the DS sheet has no toolbar). |

STATUS: DONE, NOT COMPILED - every mini-game screen in the lane is on the design system v2: one 52 pt button size, blue text links, native glass, a floating bottom primary, and native floating sheets without ✕ for the verdict, submit confirm, discard, accusation, clue, bingo help and the upload / skip-photo / reload confirms. The stage is look-scoped with `cyThemePlay`, theme cards carry no stroke, and the lane's files are at 0 design-lint hits (105 before, v2 kinds included). DS v2 is merged; Python gates and the CI ledger pass. Open: the glowing pill toast (no DS component yet), camera and scan purpose prompts (still system dialogs), light kit skins on routes without a look (owner call). Unverified: Swift compile, tests and screenshots (no macOS here, no CI on this branch).
