# G1-playkit-a — game kit components (group A) + playkit page shell

- **MP source of truth:** `XXsocietyee/chengyin` `master`, `chengyinhub-xcx/pages/playkit/` (checked out in this session).
- **App base:** `origin/ui/combined-r7` → branch `parity/g1-playkit-a`.
- **App path in scope:** the native shell (`NativeR2Flags.games`), i.e. `App/NativeR2/Games/*` + `App/PlayKitScreen.swift`; the legacy flag-off forms are listed where they differ but were not rebuilt.
- Copy is added to `Resources/Localizable.xcstrings` through `tools/add_g1_playkit_a_localizations.py` (zh MP-verbatim + en).

## Inventory

| MP file | App file(s) | Gaps found | Status |
|---|---|---|---|
| `pages/playkit/index` (placeholder page, `reLaunch` home) | — | No player surface; nothing to build | DONE |
| `components/playkit` (dispatcher: KIT_TYPES, terminal/canRetry gate, terminal panel template) | `Core/PlayKitScreenContracts.swift`, `Core/PlayAdvancedRuntime.swift`, `App/NativeR2/Games/NativeGameScreenHost.swift` | (1) Terminal panel 本次玩法已超时/本次玩法未通过 · 得分 · 已完成 N 项 · 再次挑战/重新开始本次玩法 + server `RETRY` missing; (2) `barter` / `mixer` kinds missing (other lanes' kits); (3) every kit action went through an extra 「提交这个答案？」 review sheet the MP does not have | DONE |
| `components/play-stage` | `Core/PlayGameStage.swift`, `App/PlayGameStageViews.swift`, `NativeGameShell.swift`, `NativeGameHUD.swift` | Station line 「第N站 · 站名」 vs MP 「第N站」; nav title 「第 N 关」; no 限时 bar; verdict words 闯关成功/再想想 vs 通过/失败/时间到; 继续故事 vs 继续 outside the story | DONE |
| `components/play-calibrate` | `NativeSensorCalibrationView` | Copy and 1.2 s / 2 s windows match | DONE |
| `components/play-countin` (3-2-1) | — | Overlay missing (timed ballshake, stopwatch, typein, deadline kits) | DONE |
| `components/album-glass` + `utils/album-lens.js` | `CameraKits.swift` `CameraAlbumView`, `PlayKitAlbumView.swift` | VoiceOver label missing 「或轻点两侧」; no side-tap paging / wrap | DONE |
| `components/cy` (spin-card) | `CameraKits.swift` `CameraObjectCardRevealView` | No drag turntable / tilt, no 拖动转一圈 / 照片没读出来 copy | DONE |
| `components/cy-illus` | SF Symbols | Decorative only | DONE |
| `components/playkit-album` | `CameraKits.swift`, `PlayAdvancedView.swift`, `PlayAreaPopupCloseSurfaces.swift`, `Core/PlayKitQuestoContracts.swift` | Four upload/review status lines and CTA variants missing; no 「重新选择照片」; multi-step capture panel vs MP one-step pick+submit; no auto-close 1.2 s after done; review modal wording; R5 title forced to 相册 | DONE |
| `components/playkit-accusation` | `NativeGameKitsC.swift` `NativeGameAccusationKit`, `PlayKitScreen.swift` | Second confirm sheet after 确认指认 (showed raw optionId); pending 结算确认中 vs 结果确认中; no 再想想 / tap / swipe to switch suspect; extra 还能错 counter; clue sheet lacks 线索 heading | DONE |
| `components/playkit-ballshake` + `utils/play-shake.js` | `NativeGameSensorKit.swift`, `Core/PlayKitChallengeMachines.swift`, `PlayKitNativeSensorProvider.swift` | Two confirm sheets (start, submit) vs MP auto start/submit; tilt force 9.8× too strong; corner = 2 hits; 0.25 s gap vs 3.5 s; kicker/limit/figure copy; shake-to-start and kick missing; team (shared challenge) lines missing; attemptId not sent; Motion permission gate MP doesn't have | DONE |
| `components/playkit-bingo` | `NativeGameSortKits.swift`, `Core/PlayKitScreenContracts.swift` | Copy matches; extra 结果 · 已记录 block at 9/9 | DONE |
| `components/playkit-blindtaste` + `utils/playkit-steps.js` | `NativeGameKitsB.swift` `ChoiceBlindTasteKit` | Server hint shown (MP L02-161 hides it); steps sentence visible (MP: aria only); XP line never shown (`xpLabel` vs `xp`); solved kit doesn't show `lastKey`; extra 通过 / 不太对 lines and tries count; extra confirm; remount after wrong answer skipped tasting steps | DONE |
| `components/playkit-branch` | `ChoiceKits.swift`, `NativeGameKitsB.swift` | Extra confirm (raw optionId readback); R5 `writable` ignored; no 限时 bar; ending opened 已记录/闯关成功 sheet instead of the neutral ending | DONE |
| `components/playkit-classify` | `NativeGameSortKits.swift` | Extra confirm with raw `itemId: binId`; shell result block/sheet duplicated 全分对了 / 还有分错的… | DONE |
| `components/playkit-coinflip` | `ChanceKits.swift` `ChanceCoinFlipKit`, `NativeGameKitsB.swift` | Extra confirm; result sheet covered the coin; 抛硬币 button vs tap anywhere; 正在抛… vs 翻着… + 2.2 s spin; 再摇一次 hint missing | DONE |
| `components/playkit-compare` | `NativeGameKitsC.swift` `NativeGameCompareKit`, `Core/PlayCompareContracts.swift` | 就标这些 enabled with 0 marks; verdict line not cleared on edit; shell result contradicted 次数用完了，这次不扣生命; extra confirm; stricter label/time validation; extra tries counter | DONE |
| `components/playkit-compass` | `NativeGameSensorKit.swift`, `Core/PlayKitAdditionalSensorMachines.swift` | iOS heading accuracy blocked alignment (MP ignores it on iOS); 0.25 s gap vs 0.5 s; extra confirm before submit; 向右转 vs 往右转; 开始找方向 vs 开始; read-fail line, win line, 这次的方向交上去了 missing; start button still shown when done | DONE |
| `utils/sensor-contract.js` | `NativeGameSensorKit.swift` | Reward note matches; `withAttempt`/`freshAttempt` (attemptId) not ported | DONE |
| `utils/media-denied.js` | `CameraKits.swift` | 去设置 vs 打开设置; title differs (iOS hint kept) | DONE |
| `utils/submit-hold.js`, `group-thousands.js`, `gesture-physics.js`, `play-audio-level.js` | pending/busy gates, `.formatted()`, system edge swipe, `PlayKitQuietRun` | Equivalent | DONE |
| `utils/kit-draft.js` | — | Note/profile drafts not persisted (note/profile kits are lane B) | DONE |
| `utils/keep-numerals.js` | — | `tidyText` not applied to reasons/terminal text | DONE |
| `utils/barter-plan.js` + `components/playkit-barter`, `components/playkit-mixer` (dispatcher kinds in no lane) | — before this lane | **MISSING-PAGE**: both kits absent from the app (a server-sent barter/mixer station could not be finished) — built in this lane | DONE |
| `utils/d20-renderer.js`, `dailysign-poster.js`, `letter-pool.js`, `playkit-questo.js`, `scratch-progress.js` | owner kits (lanes B/C) | Belong to kits outside group A; read only | n/a |

## Fix log

All fixes are on the native shell path (`NativeR2Flags.games`). Commit messages carry the detail.

| # | Area | Change | Files |
|---|---|---|---|
| 1 | Sensor rules | Compass: iOS heading accuracy no longer blocks alignment (MP `isLowAccuracy` reads only Android grades). Per-sensor gap limits: ballshake 3.5 s (`SENSOR_GAP_MS`), compass 0.5 s (`FRAME_GAP_MS`). Ball tilt converted to g (`GRAVITY` 0.05 px/frame² per g). A corner contact counts once per frame. | `Core/PlayKitAdditionalSensorMachines.swift`, `Core/PlayKitChallengeMachines.swift`, `App/PlayKitNativeSensorProvider.swift`, `Tests/CoreTests/PlayKitSensorStageTests.swift` (2 assertions updated for the MP rule) |
| 2 | Direct send | coinflip, blindtaste, branch, classify, compare, accusation, and ballshake/compass start and result are sent on the tap, like the MP. The extra 「提交这个答案？」 sheet (which showed raw IDs) is gone. Same review contract and offline write opt-in. | `NativeGameScreenHost.swift` (`NativeGameKits.directActions`, `nativeSubmitDirect`), `PlayKitScreen.swift` |
| 3 | Kits draw their own end | No shell verdict block or result sheet over coinflip / blindtaste / branch / bingo / classify / compare. No 还能错 or tries count on accusation / compare / blindtaste / coinflip. | `NativeGameScreenHost.swift` |
| 4 | Coinflip | No button: tap anywhere or shake. 翻着… plus a 2.2 s spin before the face settles (Reduce Motion skips it). 再摇一次 after it settles. VoiceOver hint 摇一摇手机，或点屏幕抛一次. | `ChanceKits.swift`, `NativeGameKitsB.swift` |
| 5 | Blindtaste | Server hint hidden (L02-161). Steps sentence is VoiceOver-only (fallback 玩法步骤：1 领小样,2 闭眼尝,3 作答). 答对 +N XP read from `xp`. A solved kit shows `lastKey`. The in-kit 通过 / 不太对 lines are dropped. A remount after a wrong answer restarts at 小样拿到了. | `NativeGameKitsB.swift`, `NativeGameScreenHost.swift` |
| 6 | Ballshake | Auto START after calibration. Auto submit on goal or timeout. 3-2-1 count-in for timed runs (620 ms per step, 260 ms fade, `N 秒后开始`). Shake-to-kick (26 m/s², 250 ms gap). Copy: 撞够 N 次 (only without a server kicker), N 秒内撞满 (whole seconds), N/ M 次, 撞满了, the MP interrupt lines. Team challenge: N/ M 次（本队）, 本次撞击 N · 提交后计入全队进度, 挑战次数已用完, 挑战已完成, 免费重试. No Motion & Fitness gate. Fresh `attemptId` sent with the result. | `NativeGameSensorKit.swift`, `PlayKitSensorChallengeView.swift`, `Core/PlayKitChallengeMachines.swift`, `Core/PlayAdvancedRuntime.swift`, `Core/PlayKitScreenContracts.swift` |
| 7 | Compass | START_CHALLENGE {game} at run start (catalog and input contract allow it). The acknowledgement doesn't interrupt the run. Auto submit with a fresh `attemptId`. Copy: 往右转 / 往左转, 开始, 这台设备还没报出方向，再试一次或先退出, 对准了，保持了 N 秒, 这次的方向交上去了, 把红箭头转到顶上的白线 while waiting. No fallback kicker. Start hidden once done. | same as 6 |
| 8 | Accusation | Pending 结果确认中. The kit owns the bottom bar (none while pending, 继续 at the end). Tap the card for the next suspect; swipe ≥ 40 pt (mostly horizontal) for next/previous, wrapping. Button 再想想. Clue sheet heading 线索. | `NativeGameKitsC.swift`, `NativeGameScreenHost.swift` |
| 9 | Compare | 就标这些 greyed with 0 marks. The verdict line clears when a mark changes. The end button reads 继续. | `NativeGameKitsC.swift`, `NativeGameScreenHost.swift` |
| 10 | Branch | Server `writable == false` greys the options and 确认选择. Timed rounds show the 限时 label in the shell header. | `ChoiceKits.swift`, `NativeGameKitsB.swift`, `NativeGameScreenHost.swift` |
| 11 | Album / album-glass | R5 title forced to 相册. Tap the left 30% / right 70% for previous/next, wrapping. VoiceOver 相册，左右滑动或轻点两侧切换. Bare glass before completion. Closes itself 1.2 s after finishing while open. | `CameraKits.swift`, `Core/PlayKitQuestoContracts.swift` |
| 12 | Terminal result | FAILED / EXPIRED, or a retryable COMPLETED challenge, shows 本次玩法已超时 / 本次玩法未通过, the answer, 得分 N, 已完成 N 项, the server reply and images. The button is 再次挑战 / 队长再次挑战 / 重新开始本次玩法 / 队长重新开始本次玩法 → `RETRY {}`, otherwise 关闭. A challenge retry's new session is accepted via `retrySourceSessionId` (MP `responseMatchesSession`). Ported `tidyText`. | `Core/PlayKitTerminalProjection.swift` (new), `Core/PlayAdvancedRuntime.swift`, `NativeGameScreenHost.swift`, `Tests/CoreTests/PlayKitTerminalProjectionTests.swift` (new) |
| 13 | play-stage | Station line shows 第N站 only. Nav title 第N站 · 玩法 (never 关). Result sheet verdict 通过 / 失败. | `PlayGameStageViews.swift`, `NativeGameShell.swift`, `NativeGameScreenHost.swift` |
| 14 | Copy | 36 MP-verbatim zh + en strings via `tools/add_g1_playkit_a_localizations.py`, mirrored into existing `*.fragment.json` keys. | `Resources/Localizable.xcstrings`, `Resources/PlayKitScreenLocalizations.fragment.json` |

| 15 | play-stage 限时条 | 限时 + bar + Ns counting down to the server `deadlineAt` (the same phone-clock reading the MP uses); 时间到 at zero; the server still judges | `NativeGameLimitBar.swift` (new), `NativeGameScreenHost.swift` |
| 16 | play-stage head | `stationIndex`: only stations with a map place are numbered, in route order across chapters. `storyLead`: hook → description (not the placeholder) → story, first sentence ≤ 40 + 「…」, skipped when equal to title/question. No head inline | `Core/PlayGameStage.swift`, `Tests/CoreTests/PlayGameStageTests.swift` (2 cases given coordinates for the MP rule, 1 new) |
| 17 | play-countin | 3-2-1 overlay for kits with a server deadline (sheet only, Reduce Motion skips), plus timed ballshake | `NativeGameLimitBar.swift`, `NativeGameSensorKit.swift` |
| 18 | Album | One pick (拍照 / 从相册选择) → upload → `SUBMIT_ALBUM`; status lines 照片审核中 / 照片未通过审核 / 网络或服务暂时异常… / 这张照片没能上传…; CTA 查看/重试审核 · 重试上传这张照片 · 重新提交照片 · 重新选择照片 + secondary 重新选择照片; review modal 审核批准后才会提交相册。/ 查看重试 | `PlayAdvancedView.swift`, `CameraKits.swift`, `Core/PlayKitQuestoContracts.swift` (`PlayKitAlbumUploadState`), `PlayAreaPopupCloseSurfaces.swift` |
| 19 | spin-card | Drag turntable (30 pt per frame), 拖动转一圈, VoiceOver 立体藏品卡 X, caption on the card, single-frame tilt ±11° (Reduce Motion off), broken photo X/这张卡 + 照片没读出来 | `CameraKits.swift`, `ObjectCardViews.swift` (additive `brokenTitle`) |
| 20 | Compare | Missing side label / row time render as nothing instead of failing the question | `Core/PlayCompareContracts.swift`, `NativeGameKitsC.swift`, `PlayCompareTests` (missing-time case updated to the MP rule) |
| 21 | Blindtaste | 按住，闭上眼 press-and-hold (3 → 好, 别睁眼，慢慢尝 / 尝好了，松手睁眼, early release = 偷看了？再闭一次眼); VoiceOver keeps the MP `onEyesTap` path | `NativeGameKitsB.swift` |
| 22 | Ballshake | One shake while idle = 开始; 提交本次撞击 mid-run in a team challenge | `NativeGameSensorKit.swift`, `PlayKitSensorChallengeView.swift`, `Core/PlayKitChallengeMachines.swift` |
| 23 | Coinflip | Confetti when the face settles (MP `burstKey`) | `ChanceKits.swift` |
| 24 | media-denied | 打开相机和相册 / 去设置 on the camera kits (iOS settings hint kept) | `CameraKits.swift` |
| 25 | kit-draft | Note / profile drafts kept per account + session + node, restored on reopen, cleared when done; only the player's own edits are saved | `Core/PlayKitDraftStore.swift` (new), `PlayKitScreen.swift`, `Core/PlayAdvancedRuntime.swift` (`draftScope`) |
| 26 | keep-numerals | `tidyText` also on the photo-check reason | `CameraKits.swift`, `PlayKitPersonalForms.swift` |
| 27 | barter / mixer (MISSING-PAGE → built) | New kinds with MP priority, catalog actions, input contracts, completion, capability declaration `game.barter` / `game.mixer`; native kits: goals, bag, X就不在背包里了, offers (A：用X换Y / 第N步), 撤回上一步, 就这样换, server reply or 还没换到X; mixer tracks + mute switches, 就是这一轨, red reply cleared on change, 复原前 / 复原后 with captions through the gated audio player | `Core/PlayKitBarterMixer.swift` (new), `Core/PlayKitScreenContracts.swift`, `Core/PlayAdvancedRuntime.swift`, `NativeGameBarterMixerKits.swift` (new), `NativeGameKitsC.swift`, `NativeGameScreenHost.swift`, `PlayKitScreen.swift`, `PlayKitBarterMixerTests` (new), `test_play_experience_contracts.py` (action delta + 2) |

## Notes on the closed rows

- **Album review states**: the app's media upload adapter returns no moderation status (`review_pending` / `assetId`), so 照片审核中 / 照片未通过审核 come from a server rejection that says so; network/unknown failures map to 重试上传这张照片, anything else to 重新选择照片.
- **限时条** reads the phone clock against `deadlineAt`, as the MP does; it never fails the round itself — the server's timeout decides, and the terminal panel shows 本次玩法已超时.
- **spin-card**: the 加载中 preload gate is not reproduced (the native loader loads one frame at a time); 拖动转一圈 shows as soon as a card has several frames.
- **Legacy flag-off screens** (`NativeR2Flags.games` off) were not rebuilt; barter / mixer show 暂不可用 there.
- **Not verified here**: no Swift toolchain. `check_scaffold`, `check_catalog_coverage`, `check_a11y_lint` and the related Python contract checks pass; Swift compile, unit tests and device behaviour (sensors, haptics, audio) need a macOS run. `tools/check_play_runtime_hosts.py` fails on the base branch too (`reviewedPhoto()` signature), unrelated to this lane.

STATUS: DONE - every group-A playkit row, the playkit shell (terminal RETRY, 限时条, count-in, station head) and the missing barter / mixer kits are aligned with the mini-program; Swift compile still needs a macOS CI run.
