# G1-playkit-a — game kit components (group A) + playkit page shell

- **MP source of truth:** `XXsocietyee/chengyin` `master`, `chengyinhub-xcx/pages/playkit/` (checked out in this session).
- **App base:** `origin/ui/combined-r7` → branch `parity/g1-playkit-a`.
- **App path in scope:** the native shell (`NativeR2Flags.games`), i.e. `App/NativeR2/Games/*` + `App/PlayKitScreen.swift`; the legacy flag-off forms are listed where they differ but were not rebuilt.
- Copy is added to `Resources/Localizable.xcstrings` through `tools/add_g1_playkit_a_localizations.py` (zh MP-verbatim + en).

## Inventory

| MP file | App file(s) | Gaps found | Status |
|---|---|---|---|
| `pages/playkit/index` (placeholder page, `reLaunch` home) | — | No player surface; nothing to build | DONE |
| `components/playkit` (dispatcher: KIT_TYPES, terminal/canRetry gate, terminal panel template) | `Core/PlayKitScreenContracts.swift`, `Core/PlayAdvancedRuntime.swift`, `App/NativeR2/Games/NativeGameScreenHost.swift` | (1) Terminal panel 本次玩法已超时/本次玩法未通过 · 得分 · 已完成 N 项 · 再次挑战/重新开始本次玩法 + server `RETRY` missing; (2) `barter` / `mixer` kinds missing (other lanes' kits); (3) every kit action went through an extra 「提交这个答案？」 review sheet the MP does not have | see rows below |
| `components/play-stage` | `Core/PlayGameStage.swift`, `App/PlayGameStageViews.swift`, `NativeGameShell.swift`, `NativeGameHUD.swift` | Station line 「第N站 · 站名」 vs MP 「第N站」; nav title 「第 N 关」; no 限时 bar; verdict words 闯关成功/再想想 vs 通过/失败/时间到; 继续故事 vs 继续 outside the story | PARTIAL |
| `components/play-calibrate` | `NativeSensorCalibrationView` | Copy and 1.2 s / 2 s windows match | DONE |
| `components/play-countin` (3-2-1) | — | Overlay missing (timed ballshake, stopwatch, typein, deadline kits) | PARTIAL |
| `components/album-glass` + `utils/album-lens.js` | `CameraKits.swift` `CameraAlbumView`, `PlayKitAlbumView.swift` | VoiceOver label missing 「或轻点两侧」; no side-tap paging / wrap | see fix log |
| `components/cy` (spin-card) | `CameraKits.swift` `CameraObjectCardRevealView` | No drag turntable / tilt, no 拖动转一圈 / 照片没读出来 copy | PARTIAL |
| `components/cy-illus` | SF Symbols | Decorative only | DONE |
| `components/playkit-album` | `CameraKits.swift`, `PlayAdvancedView.swift`, `PlayAreaPopupCloseSurfaces.swift`, `Core/PlayKitQuestoContracts.swift` | Four upload/review status lines and CTA variants missing; no 「重新选择照片」; multi-step capture panel vs MP one-step pick+submit; no auto-close 1.2 s after done; review modal wording; R5 title forced to 相册 | see fix log |
| `components/playkit-accusation` | `NativeGameKitsC.swift` `NativeGameAccusationKit`, `PlayKitScreen.swift` | Second confirm sheet after 确认指认 (showed raw optionId); pending 结算确认中 vs 结果确认中; no 再想想 / tap / swipe to switch suspect; extra 还能错 counter; clue sheet lacks 线索 heading | see fix log |
| `components/playkit-ballshake` + `utils/play-shake.js` | `NativeGameSensorKit.swift`, `Core/PlayKitChallengeMachines.swift`, `PlayKitNativeSensorProvider.swift` | Two confirm sheets (start, submit) vs MP auto start/submit; tilt force 9.8× too strong; corner = 2 hits; 0.25 s gap vs 3.5 s; kicker/limit/figure copy; shake-to-start and kick missing; team (shared challenge) lines missing; attemptId not sent; Motion permission gate MP doesn't have | see fix log |
| `components/playkit-bingo` | `NativeGameSortKits.swift`, `Core/PlayKitScreenContracts.swift` | Copy matches; extra 结果 · 已记录 block at 9/9 | see fix log |
| `components/playkit-blindtaste` + `utils/playkit-steps.js` | `NativeGameKitsB.swift` `ChoiceBlindTasteKit` | Server hint shown (MP L02-161 hides it); steps sentence visible (MP: aria only); XP line never shown (`xpLabel` vs `xp`); solved kit doesn't show `lastKey`; extra 通过 / 不太对 lines and tries count; extra confirm; remount after wrong answer skipped tasting steps | see fix log |
| `components/playkit-branch` | `ChoiceKits.swift`, `NativeGameKitsB.swift` | Extra confirm (raw optionId readback); R5 `writable` ignored; no 限时 bar; ending opened 已记录/闯关成功 sheet instead of the neutral ending | see fix log |
| `components/playkit-classify` | `NativeGameSortKits.swift` | Extra confirm with raw `itemId: binId`; shell result block/sheet duplicated 全分对了 / 还有分错的… | see fix log |
| `components/playkit-coinflip` | `ChanceKits.swift` `ChanceCoinFlipKit`, `NativeGameKitsB.swift` | Extra confirm; result sheet covered the coin; 抛硬币 button vs tap anywhere; 正在抛… vs 翻着… + 2.2 s spin; 再摇一次 hint missing | see fix log |
| `components/playkit-compare` | `NativeGameKitsC.swift` `NativeGameCompareKit`, `Core/PlayCompareContracts.swift` | 就标这些 enabled with 0 marks; verdict line not cleared on edit; shell result contradicted 次数用完了，这次不扣生命; extra confirm; stricter label/time validation; extra tries counter | see fix log |
| `components/playkit-compass` | `NativeGameSensorKit.swift`, `Core/PlayKitAdditionalSensorMachines.swift` | iOS heading accuracy blocked alignment (MP ignores it on iOS); 0.25 s gap vs 0.5 s; extra confirm before submit; 向右转 vs 往右转; 开始找方向 vs 开始; read-fail line, win line, 这次的方向交上去了 missing; start button still shown when done | see fix log |
| `utils/sensor-contract.js` | `NativeGameSensorKit.swift` | Reward note matches; `withAttempt`/`freshAttempt` (attemptId) not ported | PARTIAL |
| `utils/media-denied.js` | `CameraKits.swift` | 去设置 vs 打开设置; title differs (iOS hint kept) | PARTIAL |
| `utils/submit-hold.js`, `group-thousands.js`, `gesture-physics.js`, `play-audio-level.js` | pending/busy gates, `.formatted()`, system edge swipe, `PlayKitQuietRun` | Equivalent | DONE |
| `utils/kit-draft.js` | — | Note/profile drafts not persisted (note/profile kits are lane B) | PARTIAL |
| `utils/keep-numerals.js` | — | `tidyText` not applied to reasons/terminal text | PARTIAL |
| `utils/barter-plan.js`, `d20-renderer.js`, `dailysign-poster.js`, `letter-pool.js`, `playkit-questo.js`, `scratch-progress.js` | owner kits | Belong to kits outside group A | n/a |

## Fix log
