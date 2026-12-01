## Sort group (G8-kits): sort · classify · match · bingo · silentorder · compare · barter · mixer · scratch · jigsaw

MP truth: `chengyinhub-xcx/pages/playkit/components/<name>/index.{wxml,wxss,js}` (feature/wave2-integrated-1130).
Drawing path: `NativeGameShell` via `NativeGameScreenHost.nativeControls` (flag on). Stage skin, verdict overlay,
退出, 第N站, 限时, 还能错 dots, count-in, nudge and done-tap belong to the shell, so those rows say "shell, see the lead section".
MP paths below are relative to `pages/playkit/components/`.

### playkit-sort
App: `App/NativeR2/Games/NativeGameSortKits.swift` (`nativeSortSection`, `nativeReasoningFeedbackLine`, `nativePromptIsHeading`), host prompt heading `NativeGameScreenHost.swift` `nativeHeaderSections`.

| MP | App | verdict |
|---|---|---|
| stage skin `qadark`, 退出, done-tap after a pass (playkit-sort/index.wxml:3) | shell | SAME (shell skin, lead) |
| `so__prompt` big heading, sheet-title 800 (index.wxml:6, wxss:224) | it was a grey secondary line under the header. Now a `.title2.bold` header line (`nativePromptIsHeading`) | FIX fixed |
| rows `so__row`, numbered `index + 1`, italic heavy numerals in --sub (wxml:17, wxss:238-246) | `.title3.heavy.italic` monospaced, secondary | SAME |
| row picture `so__img` 72rpx (wxml:18, wxss:248) | it was 48 pt. Now 36 pt | FIX fixed |
| label clamped to 2 lines, weight 600 (wxss:249-259) | it had no line limit. Now `.lineLimit(2)`, semibold | FIX fixed |
| grip bars, drag to reorder (wxml:20, js:149-192) | List `.onMove` with system drag handles plus VoiceOver 上移/下移 actions | NATIVE-EQUIVALENT (system reorder, works with VoiceOver) |
| tap one row then another to swap, tap the same row again to cancel (js:194-205) | `nativeSortTap` | SAME |
| picked row: ink inset ring, numeral turns ink (wxss:265-266) | it used the accent ring and a grey numeral. Now an ink (`.primary`) ring and an ink numeral | FIX fixed |
| passed: every row success-soft, success numeral (wxss:275-276) | it only turned the numeral green. Now `CYColor.successSoft` row background, `successText` numeral, plus a checkmark that does not rely on colour alone | FIX fixed |
| a wrong answer marks no single row, only one overall line (wxml:9-10) | same | SAME |
| `so__fb` 全排对了 / 次数用完了，这次不扣生命 / 还没排对，挪一挪再交 (wxml:25-27) | same copy | SAME |
| `so__fb` colours: success or danger text on a soft tint, bold (wxss:277-285) | it was an icon and a warning colour. Now bold text on `successSoft` / `dangerSoft` | FIX fixed |
| 线索核对冷却中 bar, button `N 秒后重试` (wxml:28-36) | `cooldownNotice` / `cooldownTitle` | SAME (shell / G5) |
| button 就这个顺序 / 提交中…, hidden after a pass or once finished (wxml:34-37) | `nativeReasoningSubmit`, busy state | SAME |
| no 还能错 pill (playkit/index.wxml:256-260 passes no max-tries) | `nativeHUD` skips sort | SAME |
| re-entry after a pass uses `lastOrder` (js:118-122) | `nativeSortIDs` | SAME |
| submit goes out straight from the tap (js:207-215) | `directWriteKinds` holds `.sort` | SAME |

Count: SAME 10 · NATIVE-EQUIVALENT 1 · FIX fixed 6 · FIX blocked 0

### playkit-classify
App: `NativeGameSortKits.swift` (`nativeClassifySections`, `nativeClassifyCard`), palette `App/DesignSystem/CYSortKitPalette.swift`.

| MP | App | verdict |
|---|---|---|
| skin `qadark`, no done-tap (playkit-classify/index.wxml:3) | shell | SAME (shell skin, lead) |
| `cf__prompt` heading (wxml:6) | `nativePromptIsHeading` | FIX fixed (shared with sort) |
| card pile: top card on paper #E6E3E4 with ink #111114, `n / total` in italic #6f6f78, label weight 900, two smaller and fainter cards behind it (wxml:9-15, wxss:55-74) | it was a plain list row with `n / total` as the section header. Now `nativeClassifyCard`: paper face, ink, italic count inside the card, two back cards (scale .92/.84, opacity .5/.25) | FIX fixed |
| ghost card flies into the bin, hidden under reduced motion (wxml:16, wxss:91,131) | none. The bin count changes and a selection haptic plays | NATIVE-EQUIVALENT (no decorative flight; list update plus haptic) |
| bins: label plus italic count; tap a bin to drop the top card (wxml:20-24) | bin buttons `label · count`, VoiceOver 把这一张放进「X」，里面已有 N 条 | SAME |
| chips inside each bin; tap one to take it back; all green after a pass (wxml:25-29, wxss:118) | one section per bin with take-back rows; the pass icon was `.green`, now `CYColor.successText` | FIX fixed |
| 还有 N 条没分 (wxml:34) | `playkit.classify.leftLine` | SAME |
| fb 全分对了 / 还有分错的，点小标签拿回来重放, success or danger (wxml:35-37) | same copy and colours | SAME |
| cooldown bar and 秒后重试 (wxml:38-46) | shell / G5 | SAME |
| 分好了 enabled only when every item is placed, hidden after a pass (wxml:44-47) | input contract requires every item; hidden when complete | SAME |
| sent straight from the tap (js onSubmit) | `directActions[.classify]` | SAME |

Count: SAME 7 · NATIVE-EQUIVALENT 1 · FIX fixed 3 · FIX blocked 0

### playkit-match
App: `NativeGameSortKits.swift` (`nativeMatchSection`, `nativeMatchDotColor`), `NativeGameScreenHost.swift` `directActions`.

| MP | App | verdict |
|---|---|---|
| skin `qadark`, done-tap after a pass (playkit-match/index.wxml:3) | shell | SAME (shell skin, lead) |
| `ma__prompt` heading (wxml:6) | `nativePromptIsHeading` | FIX fixed |
| two columns of cards; tap left then right (or right then left) to link, tap a linked card to unlink (wxml:8-37, js onTapLeft/onTapRight) | one menu Picker per left item lists the right items; 请选择… unlinks; a right item can only be linked once | NATIVE-EQUIVALENT (menu picker: one control per pair, VoiceOver reads it, no drawn line to aim at) |
| one colour per pair from the 6-colour palette, on the anchors and the line (wxss:90-119) | it had no colour. Now a dot before each left label in the pair colour (`CYSortKitPalette.matchPairs`, in pair order), --sub at half strength before a link | FIX fixed |
| after a pass every anchor and line is success green (wxss:121) | the dot and the picked value were tinted `.green`. Now `CYColor.successText` | FIX fixed |
| fb 全连对了 / **还有没连对的，点一下解开重连** (wxml:39-41) | the retry line said 改一改再交. Now `playkit.match.fb.retryUnpair` with the MP wording | FIX fixed |
| fb colours (wxss:123-131) | shared `nativeReasoningFeedbackLine` | FIX fixed (with sort) |
| cooldown (wxml:42-45) | shell / G5 | SAME |
| 连好了 enabled only once every left item is linked (wxml:48-51) | input contract `rows.count == left.count` | SAME |
| sent straight from the tap (js onSubmit) | it went through the confirm sheet. Now `directActions[.match] = SUBMIT_MATCH` | FIX fixed |

Count: SAME 3 · NATIVE-EQUIVALENT 1 · FIX fixed 6 · FIX blocked 0

### playkit-bingo
App: `NativeGameSortKits.swift` (`nativeBingo`, `nativeBingoCell`, `NativeGameBingoCellFace`, `NativeGameBingoRibbon`), `CYSortKitPalette`.

| MP | App | verdict |
|---|---|---|
| skin `bingo`, limit-seconds (playkit-bingo/index.wxml:1-3) | shell | SAME (shell skin, lead) |
| `bg__q` title, no subtitle (wxml:5-8) | shell title, no how-to line | SAME |
| ribbon only once earned: 九格全亮 · X / 连成一条线 · X (wxml:12, js ribbon) | same rule | SAME |
| ribbon look: pink #fc7ebd, ink #111114, black border and wall, weight 900, centred (wxss:105-117) | it was a tinted Label with a gift icon. Now `NativeGameBingoRibbon` with the MP colours | FIX fixed |
| 3×3 checkerboard of thick pieces: pale `--lk-ink`/`--lk-bg`, dark `--lk-ctl`/`--lk-ink`, black border, 3 px corners, solid wall (wxss:61-79) | it used bordered or prominent system buttons. Now `NativeGameBingoCellFace`: (row+col)%2 shade, look override through `@Environment(\.cyThemeLook)` | FIX fixed |
| lit cell `#3fd2d2`/`#00363a`, pressed down; line cells `#fc7ebd`/`#5c0030` (wxss:81-87) | same colours, a shorter wall and a 3 pt drop; the animation is off under Reduce Motion | FIX fixed |
| icon check / qr-scan / play, 扫码 picks scan (wxml:21, js kind) | `checkmark` / `qrcode.viewfinder` / `play.fill` | SAME |
| name and how (default 走到即亮) (wxml:22-23) | same | SAME |
| 已完成 n / 9 (wxml:27) | `playkit.bingo.filledCount` | SAME |
| tap an unlit cell: panel with title, scan or play body, 知道了 (wxml:30-35, js onCell) | medium-detent sheet, same copy, 知道了 | NATIVE-EQUIVALENT (system sheet instead of a bottom panel) |
| medium haptic on a new line or a full board (js) | `.sensoryFeedback(.impact(.medium))` on the line count | SAME |
| one column at large type | app only (accessibility size) | NATIVE-EQUIVALENT |

Count: SAME 7 · NATIVE-EQUIVALENT 2 · FIX fixed 3 · FIX blocked 0

### playkit-silentorder
App: `NativeGameSortKits.swift` (`nativeSilentOrder`, `NativeGameSilentOrderClock`).

| MP | App | verdict |
|---|---|---|
| half sheet or inline embed (playkit-silentorder/index.wxml:1-7) | shell sheet or inline | SAME |
| eyebrow 沉默点单 · 店员见证制 by default, title (body.wxml:3-4) | shell `nativeDefaultEyebrow`, title | SAME |
| `pk-desc` rule: body size, secondary (body.wxml:5, playkit.wxss:31-36) | it was `.headline`. Now body, secondary | FIX fixed |
| QR on a fixed white 150 pt tile, 132 pt image, VoiceOver 见证码，请店员扫描 (body.wxml:7-9, wxss:12-24) | it was loose artwork up to 220 pt with no label. Now a white 150 pt tile, a 132 pt code and `playkit.silent.qrA11y` | FIX fixed |
| 见证码生成中 inside the tile (body.wxml:10) | it was a ContentUnavailableView. Now the line inside the white tile | FIX fixed |
| caption 见证码 · 店员猜中后扫这里 (body.wxml:12) | `playkitLegacy.silent.qrCaption`, centred | SAME |
| clock 已表演 MM:SS: italic 900, orange `--cy-color-playkit-silent` (body.wxml:15, wxss:45-54) | it used the default colour. Now italic black weight, `CYDomainPalette(.game).playkitSilent` | FIX fixed |
| 认输说话 →: orange text, VoiceOver 认输说话，结束本次沉默点单, medium haptic, closes (body.wxml:16-18, js onGiveUp) | it was a red bordered destructive button. Now a plain orange text button with a 44 pt target; same label, haptic and close | FIX fixed |
| the clock resumes from `elapsedSeconds` and pauses in the background (js observers/pageLifetimes) | `seed` / `resume` / `stop` on scenePhase | SAME |

Count: SAME 4 · NATIVE-EQUIVALENT 0 · FIX fixed 5 · FIX blocked 0

### playkit-compare
App: `App/NativeR2/Games/NativeGameKitsC.swift` (`NativeGameCompareKit`), `Core/PlayCompareContracts.swift`.

| MP | App | verdict |
|---|---|---|
| skin `qadark`, no tries (playkit-compare/index.wxml:3) | shell; HUD skips compare | SAME (shell skin, lead) |
| `so__prompt` heading (wxml:6) | `nativePromptIsHeading` | FIX fixed |
| per side: small grey label, then rows in the given order (wxml:8-10, wxss:41) | Section header plus rows | SAME |
| row: the year in the sort numeral column (italic, ink while marked), the event text, 2 lines (wxml:17-18, wxss:43-44) | the year sat above the text as a caption. Now a leading italic heavy column (ink when marked), semibold text, 2 lines | FIX fixed |
| marked: `is-pick` ink ring; after a pass the marked rows are success-soft (wxml:12) | it showed a check only. Now the ink ring row background, success-soft after a pass, check in `successText` | FIX fixed |
| tap to toggle; locked once passed or finished (js onToggle) | same; also locked when the question changed (`stale`) | SAME |
| fb 全标对了 / 次数用完了，这次不扣生命 / 还没标对，再对照一遍 (wxml:23-25) | `statusSection`, same copy and colours | SAME |
| 继续 after a pass or once finished, otherwise 就标这些, disabled until something is marked (wxml:28-35) | shell continue `playkit.hangman.continue`; `primaryAction` | SAME |
| sent straight from the tap | `directActions[.compare]` | SAME |
| app only: 题目有变化 + 载入上次提交的标记 recovery | native recovery for a changed question | NATIVE-EQUIVALENT |

Count: SAME 6 · NATIVE-EQUIVALENT 1 · FIX fixed 3 · FIX blocked 0

### playkit-barter (+ utils/barter-plan.js)
App: `App/NativeR2/Games/NativeGameBarterMixerKits.swift` (`NativeGameBarterKit`, `NativeBarterIcon`), plan `Core/PlayKitBarterMixer.swift`, cooldown `Core/PlayKitG5KitParity.swift`.

| MP | App | verdict |
|---|---|---|
| skin `qadark`, tries = maxTries, used = attempts (playkit-barter/index.wxml:2-4) | shell HUD reads `maxTries` | SAME (shell skin, lead) |
| `bt__title` heading (wxml:6) | the shell drew the title and the kit drew it a second time as a headline. The kit copy is removed | FIX fixed |
| goals: ✓ green on success-soft when met, ✗ grey while open, red on danger-soft only after the server judged this plan (wxml:8-13, wxss:63-78, barter-plan.js view) | the icons were filled circles or an empty circle, with no tint. Now `checkmark` / `xmark`, success or danger text on a soft row, grey while open | FIX fixed |
| bag wraps across lines; 背包 only spoken (wxml:15-21, wxss:81-91) | it scrolled sideways under a visible 背包 header. Now an adaptive grid with no header and a 背包 accessibility label | FIX fixed |
| `bt__lost` X就不在背包里了 in --sub (wxml:22, wxss:107) | it used the warning colour. Now secondary | FIX fixed |
| offer card: key in an ink ring, dashed with the step number once used, give icon · give → get icon · get, dimmed to .38 when it cannot be used (wxml:24-39, wxss:148-180) | it was a plain number with no icons and the same look in every state. Now a ringed key (dashed with the step when used), small SF Symbol icons, .38 opacity when off | FIX fixed |
| tapping a used or blocked card: toast 这一步已经换过了 / 背包里还没有「X」(所需物品) (js onPick) | the button was disabled and said nothing. Now the tap shows the MP line under the cards | FIX fixed |
| 撤回上一步, off after a pass (wxml:41-43) | bold list button | NATIVE-EQUIVALENT (list button instead of underlined text) |
| `bt__wrong`: lastFeedback, or 还没换到X, bold danger (wxml:45, barter-plan.js wrongLine) | same rule, now bold | FIX fixed |
| cooldown: notice, button `Ns 后可重试`, spoken `N 秒后可提交` (wxml:46-54) | none (barter was not in the cooldown kinds). Now `PlayKitMistakeCooldownSource.kinds` holds `.barter`; the kit shows `playkit.cooldown.retryShort` / `a11ySubmit`; the notice comes from the shell | FIX fixed |
| 就这样换, hidden after a pass, sent straight away (wxml:52-54) | `primaryAction`, `directActions[.barter]` | SAME |
| re-entry shows `lastOrder` (js observer) | `onAppear` restore | SAME |
| pass: stage.win('') shows 通过 with no extra line | shell verdict | SAME (shell) |

Count: SAME 4 · NATIVE-EQUIVALENT 1 · FIX fixed 8 · FIX blocked 0

### playkit-mixer
App: `NativeGameBarterMixerKits.swift` (`NativeGameMixerKit`, `NativeMixerWave`).

| MP | App | verdict |
|---|---|---|
| skin `qadark`, tries = maxTries, used = 0 after a pass (playkit-mixer/index.wxml:4-5) | shell HUD | SAME (shell skin, lead) |
| `mx__title` heading (wxml:7) | the title showed twice (shell and kit). The kit copy is removed | FIX fixed |
| row: square dot (filled when picked), name, decorative wave; the picked row is bold ink on --soft, other rows --sub (wxml:10-22, wxss:71-94) | it used radio circles in the accent colour. Now an 8 pt square dot, bold ink label, soft row background, other rows secondary | FIX fixed |
| wave: ink bars at .82, .22 when muted with a dashed --sub strike (wxss:95-99) | it used tint bars and a solid strike. Now ink at .82/.22 with a dashed strike | FIX fixed |
| on/off switch plus a 静音 tag; a switch also picks the row and clears the red line (wxml:23-28, js onSwitch) | native `Toggle` plus 静音; same side effects | NATIVE-EQUIVALENT (system switch) |
| picking or switching plays a 1.8 s audio preview of the track (js `_previewTrack`) | none | FIX blocked: `PlatformAudioPlayback` plays a URL only after explicit consent to that exact source (`approveSelectedMedia`), so automatic previews are not allowed, and the server's mixer view sends no per-track audio (only id / label / muted) |
| `mx__fb` lastFeedback in `--accent` (wxml:32, wxss:108) | it used danger red. Now semibold in the stage tint (the shell sets `.tint` to the skin accent) | FIX fixed |
| wrong: soft red edge glow for 0.5 s, no shake (wxss:110-120) | it played an error haptic only. Now the track rows flash `dangerSoft` and fade out over 0.5 s (no animation under Reduce Motion), plus the haptic | FIX fixed |
| cooldown notice, `Ns 后可重试`, spoken `N 秒后可提交` (wxml:33-36, 55-58) | none. Now `.mixer` is in the cooldown kinds and the kit shows retryShort / a11ySubmit | FIX fixed |
| 就是这一轨: enabled only when the picked track is on, hidden once finished (wxml:55-58) | `primaryAction`, `canConfirm` | SAME |
| pass: 通过 stamp, tap to continue, then the 复原前 / 复原后 card (js onStampTap) | shell verdict, then `comparison` | SAME (shell) |
| 复原前 / 复原后 segments that play / stop, a waveform with a play head, captions (wxml:38-52) | segmented Picker plus `PlatformAudioHost` player, caption below | NATIVE-EQUIVALENT (system player with its own progress; the caption stays readable) |
| 这段音频放不出来 toast on an audio error | the `PlatformAudioHost` error state | NATIVE-EQUIVALENT |

Count: SAME 3 · NATIVE-EQUIVALENT 3 · FIX fixed 6 · FIX blocked 1

### scratch (cy-scratch + utils/scratch-progress.js)
MP `scratch` is a sub-component used by `playkit-slowtask` (body.wxml:25, threshold 0.4, label 今日进度) and `playkit-dailysign` (index.wxml:60, cover-color #C9CDD3). It is not a playkit kind. App counterpart: `App/DesignSystem/CYScratchCard.swift`, progress `Core/CYScratchProgress.swift`.

| MP | App | verdict |
|---|---|---|
| content always on screen under the cover (scratch/index.wxml:2-4) | the content is in a ZStack under the Canvas | SAME |
| cover fill `coverColor \|\| #8C8C8C` (index.js `_prepare`) | it used `CYNight.ink2` and could not be set by the caller. Now a `coverColor:` parameter defaulting to `#8C8C8C` | FIX fixed |
| `threshold` property default 0.55; bad values fall back to 0.45 (index.js properties; scratch-progress.js shouldReveal) | the init default was 0.45. It is now 0.55, and `clampThreshold` keeps the 0.45 fallback | FIX fixed |
| brush 16, destination-out erase (index.js `_erase`) | radius 16, `.destinationOut` stroke | SAME |
| progress from a sampled grid of cleared cells, 32-alpha tolerance (scratch-progress.js) | `CYScratchProgressTracker` grid, stride 16 | SAME |
| a light haptic every 5 moves, medium on reveal (index.js) | `.scratchRub` (120 ms throttled bucket), `.scratchReveal` | NATIVE-EQUIVALENT (throttled by time, not by move count) |
| VoiceOver 擦开看看：label (wxml:13-14) | `playkit.scratch.peekLabel` | SAME |
| 直接揭示 pill at the cover's bottom right, VoiceOver 直接揭示：label (wxml:15-17) | `CYPillButton` under the card, same label and hint | NATIVE-EQUIVALENT (44 pt button that does not hide the content) |
| reduced motion: no cover at all (index.js observer) | `isRevealed` includes reduceMotion | SAME |
| content is the bare slot (callers style it) | content in a glass card with a 140 pt minimum height | NATIVE-EQUIVALENT (the slowtask and dailysign lanes own the surrounding card) |

Count: SAME 5 · NATIVE-EQUIVALENT 3 · FIX fixed 2 · FIX blocked 0

App-only kinds: `.scratchCard` (`NativeGameScratchKit`) and `.jigsaw` (`NativeGameJigsawKit`, both in NativeGameKitsC.swift, legacy `PlayKitNewGameForms.swift`) have no MP component. MP `playkit-view.js` KIT_PRIORITY (lines 26-55) does not list `scratchCard` / `jigsaw` / `trueFalse` / `imageGuess`, so the server never sends them to the MP. They are left unchanged and reported to the lead.

### jigsaw
The MP has no jigsaw kit. There is no `playkit-jigsaw` component, nothing in KIT_PRIORITY, and the only 拼图 string in the repo is a template-art label (`utils/template-art.js:23`). Nothing to compare. The app's `NativeGameJigsawKit` is app-only (see above).

Count: SAME 0 · NATIVE-EQUIVALENT 0 · FIX fixed 0 · FIX blocked 0

### Sort group summary

| screen | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|
| playkit-sort | 10 | 1 | 6 | 0 |
| playkit-classify | 7 | 1 | 3 | 0 |
| playkit-match | 3 | 1 | 6 | 0 |
| playkit-bingo | 7 | 2 | 3 | 0 |
| playkit-silentorder | 4 | 0 | 5 | 0 |
| playkit-compare | 6 | 1 | 3 | 0 |
| playkit-barter | 4 | 1 | 8 | 0 |
| playkit-mixer | 3 | 3 | 6 | 1 |
| scratch | 5 | 3 | 2 | 0 |
| jigsaw (no MP) | 0 | 0 | 0 | 0 |
| **total** | 49 | 13 | 42 | 1 |

Shared-file edits: `NativeGameScreenHost.swift` (the prompt heading in `nativeHeaderSections`, `directActions[.match]`) and `Core/PlayKitG5KitParity.swift` (cooldown kinds gain `.barter`, `.mixer`).
Strings: `tools/add_parity_g8_kits_sort_localizations.py`. Test: `PlayKitG5KitParityTests.testCooldownCoversBarterAndMixer`.
