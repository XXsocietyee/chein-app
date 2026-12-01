## Chance group (G8-kits): coinflip · diceroll · random · branch · musiccorner · dailysign · blindtaste

MP truth: `chengyinhub-xcx/pages/playkit/components/playkit-<name>/index.{wxml,js,wxss}` (feature/wave2-integrated-1130),
`pages/play/utils/playkit-view.js` (segment → kit), `pages/playkit/components/playkit/index.wxml` (bindings),
backend `AdvancedGameRuntimeServiceImpl.java` (which fields exist). App path: `NativeGameShell` →
`NativeGameScreenHost.nativeControls` → `NativeGameKitsB.nativeControlsB` / `nativeKitSubmitB`.

Colours: coinflip, diceroll (d6), random and dailysign paint their **own** field in MP. Their values now live in
`App/DesignSystem/CYChanceKitPalette.swift` (copied 1:1 from the wxss) and read `@Environment(\.cyThemeLook)` where the
MP reads `var(--pk-embed-*, fallback)` / `var(--lk-*, fallback)`. Everything else is the stage skin (shell, lead).

Kicker rule found here: `playkit-view.js:948-970` binds `kicker: seg.kicker || ''` and the backend only puts `kicker` when
the merchant wrote one (`putText`), so the component defaults (抛一次，认结果 / 掷到几就做第几件事) never show. Only d20 has
an explicit fallback in the wxml (`kicker || 'D20 检定'`).

### playkit-coinflip

App: `App/NativeR2/Games/ChanceKits.swift` `ChanceCoinFlipKit` (l.15), `ChanceCoinFace` (l.164); bar: `NativeGameKitsB.swift` `case .coinFlip` (no button).

| MP | App | verdict |
|---|---|---|
| `index.wxml:1` stage, 退出 | shell | SAME (shell, lead) |
| `index.wxss:220-221` field `var(--pk-card-bg, var(--pk-embed-bg, #000))`, ink `var(--pk-embed-ink, #f2f3f5)`; inline transparent | row background `coinField(look)` / ink `coinInk(look)`; inline clear | FIX fixed (was default list row, tinted symbol) |
| `index.wxml:5` kicker `{{kicker}}` (= `seg.kicker \|\| ''`) | kicker only when the server sends one, caption heavy, opacity .5 | FIX fixed (showed default 抛一次，认结果 as section header) |
| `index.wxml:7-15`, `wxss:232-266` silver knurled coin, faces.js: heads = name/action on the rim + logo relief, tails = code | `ChanceCoinFace`: conic silver stops, key light, rim shade, relief rings; heads name + action + seal mark, tails `qrcode` | FIX fixed (was sun / moon SF symbol in tint) · engraving NATIVE-EQUIVALENT (SF Symbols for the logo / code art) |
| `wxss:241` idle spin 9 s around X with −9° tilt; Reduce Motion still | `TimelineView` idle turn, `rotation3DEffect` −9° Y; Reduce Motion static | FIX fixed |
| `index.js:108-125` flip 6–8 turns over 2.2 s `cubic-bezier(.2,.62,.14,1)` around the horizontal axis, lands heads 0° / tails 180° | `settle(old:next:)` animatable angle, same curve and turns | FIX fixed (was a symbol replace + pulse) |
| `cf__big` 正面还是反面？ / 翻着… / face label | same keys | SAME |
| `cf__lab` before: `正面 · 动作\n反面 · 动作`; spinning: empty; after: the action | same, in the field | FIX fixed (a separate always-on faces list stayed after the flip) |
| `cf__hint` 摇一摇手机 → 再摇一次, always visible | same, always | FIX fixed (hidden when disabled) |
| tap anywhere / shake, aria 摇一摇手机，或点屏幕抛一次 | `onTapGesture` + `cyOnShake`, hint, button trait, `accessibilityAction` | SAME |
| `cy-celebrate` burst + medium haptic on settle | `CYBurst(.confetti)` + success haptic | SAME |
| no verdict screen (settled event only) | `NativeGameKits.ownsOutcome` | SAME |

SAME 5 · NATIVE-EQUIVALENT 1 · FIX fixed 6 · FIX blocked 0

### playkit-diceroll (d6 full screen / d6 inline / d20) + utils/d20-renderer.js

App: `ChanceKits.swift` `ChanceDiceRollKit` (l.216, `d6Body` l.250, `d20Body` l.335), `ChanceDiceTapTarget` (l.423), `ChanceDie` (l.443); `App/DiceD20View.swift` `DiceD20CanvasView` (port of d20-renderer.js); bar `NativeGameKitsB.swift` `case .diceRoll`; shake `App/DesignSystem/CYDiceGestures.swift` `cyOnShake`.

| MP | App | verdict |
|---|---|---|
| `wxss:32-34` floor `var(--pk-embed-bg, radial #f6eaea → #f3f0ee → #f1f1ef)`, ink `var(--pk-embed-ink, #2a2540)`; inline `dzi` same (`:164-165`) | `EllipticalGradient(diceFloorStops)` or look bg; `diceInk(look)` | FIX fixed (was list row + tint) |
| `wxss:61-89` die #f8f6f3, pips #2a2540 on a 3×3 grid, shadow; `dz__sh` floor shadow | `ChanceDie` (MP `PIPS` layout), ellipse shadow (full screen) | FIX fixed (was `die.face.N.fill` in tint) |
| `index.js:288-304` before the roll each die shows 1 | 1-pip die × `diceCount` | FIX fixed (was empty squares) |
| `dz__k` `{{kicker}}` (= `seg.kicker \|\| ''`) | only the server kicker | FIX fixed (default 掷到几就做第几件事 shown) |
| `index.js:177-202` roll 900 ms (`dz-roll`), sum hidden until the dice stop; Reduce Motion instant | `tumble(old:next:)` 720° spin 0.9 s, sum hidden while `rolling` | FIX fixed |
| `dz__sum` display, `dz__sub` 摇一摇，把骰子扔出去 / task / 摇到 N / `a + b，两颗只比大小` | same keys | SAME |
| `dz__hint` 摇一摇手机 / 再摇一次 (full screen, always) | same, always (full screen only) | FIX fixed (hidden when disabled) |
| full screen: **no button**, tap the floor, aria 摇一摇手机，或点屏幕扔一次 | floor is the tap target (`ChanceDiceTapTarget`), hint `playkit.dice.tapHint`; `nativeKitSubmitB` returns nil | FIX fixed (had a 掷骰子 bottom button) |
| inline: 掷骰子 / 掷出去了…, aria 摇一摇手机，或点这里掷骰子 | bar button, `accessibilityLabel` `playkit.dice.inlineA11y` | FIX fixed (aria) |
| shake in both d6 layouts (owner 2026-11-10), none in d20 | `cyOnShake` d6 only | SAME |
| d20 skin `qadark` | shell skin | SAME (shell skin, lead) |
| `wxml:13` title `kicker \|\| 'D20 检定'` | title2 bold header | SAME |
| `wxml:14-18` meta: 优势 · 取高 / 劣势 · 取低 / 普通 · `DC n` · `加值 ±n` in `--sub` | one caption row, skin `sub` | FIX fixed (was LabeledContent rows with an invented 掷法 label) |
| `wxml:20-21` 3D D20 canvas (tumbles while rolling, settles on the kept face) | `DiceD20CanvasView` with `rolling` / `animationStart` | FIX fixed (was SF `dice` / bare numbers) |
| stage aria 二十面骰旋转中 / 本次骰点：… / 立体二十面骰 | `playkit.d20.a11y.*` | FIX fixed |
| `wxml:23-24` 骰子暂时无法显示。重试显示 (canvas init failure) | SwiftUI `Canvas` cannot fail to mount | NATIVE-EQUIVALENT |
| `wxml:26-29` outcome hidden until the die lands: total + result text; 检定成功 / 失败 only in the aria | total `dataXL` + text after the 1.2 s (+0.6 s two dice) settle; aria `总分 N，检定成功/失败` | FIX fixed (visible 检定成功 label, 合计 row, shown before landing) |
| `wxml:19` 试玩，不计成绩 (`preview`, always false in play) | — | SAME (not reachable) |
| `wxml:32-35` 掷 D20 / 正在掷骰… / 继续 (closes) | bar | SAME |

SAME 6 · NATIVE-EQUIVALENT 1 · FIX fixed 13 · FIX blocked 0

### playkit-random

App: `ChanceKits.swift` `ChanceRandomKit` (l.476, `fan` l.577, `cardFace` l.622, `detailSection` l.655); `App/DesignSystem/CYDrawCardArt.swift` (art.js).

| MP | App | verdict |
|---|---|---|
| `index.wxml:1` stage skin `draw` around the deck | shell skin | SAME (shell skin, lead) |
| `index.js:74,81-84` field rotates `THEMES` by card position: #0b6adc / #d99a16 / #c5372f; in a theme look bg / `--lk-card` / `--lk-pop`; `.dk` ink `var(--pk-embed-ink, #fff)` | `deckTheme(current, look:)` row background, `deckInk(look)` | FIX fixed (no field, system card) |
| colour wipe .95 s (Reduce Motion: swap) | `.animation(.easeInOut(0.95))` on the field, nil with Reduce Motion | NATIVE-EQUIVALENT (cross-fade instead of the elliptical clip wipe) |
| `dk__deckname` caption, opacity .7, on the field | same, in the field | FIX fixed (was a section header) |
| `wxss:44-79` three-card fan: −2.2°; +5 % / −2 % 2° .985; +9 % / −4 % 5.5° .97; card `var(--lk-card, #e6e3e4)`, ink `#111114`, shadow | `fan(_:current:)` same transforms, `cardFace(look)`, `cardInk(look)`, `cardShadow` | FIX fixed (was a paged `TabView` of system cards) |
| `dk__tag` 这一关 / 还没翻开 in `--lk-dim #3c4043` on `--lk-ctl #e0dede` | same | FIX fixed |
| `dk__h` title; `dk__line` body large, 5 lines; `dk__art` whole or a corner mark | same | SAME |
| drag: card follows 30 %, sinks 2 %, tilts −2.2 → +4.8°; left past 22 % = 换一张, right = 就这张 | `DragGesture` with the same damping and `swipeRatio` 0.22 | FIX fixed (right swipe went to the previous card) |
| fold-out of the leaving card (`dk-fold`) | fan re-orders with a 0.9 s `timingCurve(.5,.05,.25,1)` | NATIVE-EQUIVALENT |
| `dk__act` 换一张 (left, chevrons) / 就这张 (right) in field ink | borderless buttons in field ink, 44 pt, VoiceOver labels | FIX fixed (bordered / prominent system buttons) |
| face-down card → DRAW (server picks the content) | `open(_:)` → `submit("DRAW")` | SAME |
| haptics light (next) / medium (open) | `.sensoryFeedback` light on `current`, medium on `opens` | SAME |
| `dk__detail` paper `var(--lk-card, #f1f0f0)` / ink `#1f1f1f`; pill 这一关; title; rule in the field colour; body `--lk-dim`; 回到牌堆 (aria 收起详情) | `detailSection(_:theme:)` same colours / order / a11y | FIX fixed (info chip, system colours, no rule) |
| opening on a drawn card shows its detail; a new draw opens it | `onAppear` / `onChange(drawn.count)` | SAME |

SAME 6 · NATIVE-EQUIVALENT 2 · FIX fixed 9 · FIX blocked 0

### playkit-branch

App: `App/NativeR2/Games/ChoiceKits.swift` `ChoiceBranchKit` (l.10); bar `NativeGameKitsB.swift` `case .branch`.

| MP | App | verdict |
|---|---|---|
| `index.wxml:4` skin `branch`, 限时 bar (`limitSeconds`) | shell skin + `NativeGameLimitBar` | SAME (shell skin, lead) |
| `br__q` title, display size, weight 900 | `.title.weight(.black)` | FIX fixed (was `.headline`) |
| `br__story` body, section-title size, line-height 1.85, line breaks kept | `.title3`, `lineSpacing(8)` | FIX fixed (was `.body`) |
| options = hairline rows `n` + label; pick, can change; selected row soft + ink; `is-off` after confirm / not writable | inline `Picker` rows `n · label` (checkmark = selected), disabled when not writable / busy | NATIVE-EQUIVALENT (system single-choice list, VoiceOver selected state) |
| single option (feedback 继续) confirms on tap | button row → `CHOOSE` | SAME |
| 确认选择 only with > 1 option and not ended, disabled without a pick / not writable | bar `nativeKitSubmitB` | SAME |
| no options and not ended: nothing extra | nothing extra | FIX fixed (removed invented 前面的路还没有分岔，稍等片刻。 state) |
| `br__end` 结局 | `playkit.branch.endMark` | SAME |
| end: `stage.win(body, { neutral: true })` neutral verdict overlay | branch is in `ownsOutcome`: no shell verdict | FIX blocked — shell-level (neutral verdict overlay with the body line); reported to lead |
| `faceDownRitual` page overlay | — | FIX blocked — page-level (play page lane, see docs/parity-g5/kits.md #21) |

SAME 4 · NATIVE-EQUIVALENT 1 · FIX fixed 3 · FIX blocked 2

### playkit-musiccorner

App: `ChoiceKits.swift` `ChoiceMusicCornerKit` (l.80); player `App/PlatformConsumerViews.swift` `PlatformAudioHost`; eyebrow `NativeGameScreenHost.nativeDefaultEyebrow`.

| MP | App | verdict |
|---|---|---|
| half sheet (`cy-sheet`) / inline block | shell list / embedded | SAME (shell) |
| `pk-eyebrow` 治愈音乐角 (kit.eyebrow never set → default) | shell `playkit.music.eyebrow` | SAME (shell) |
| `pk-pill--ok` 到点 when `arrived` — `playkit-view.js:774-785` never sets it | not drawn | FIX fixed (app showed 到点 from `raw.arrived`) |
| `pk-title` | shell header | SAME |
| player card: play/pause (aria 播放/暂停店主的歌单), 17 waveform bars, `trackName · pos / dur` | track row (default 店主的歌单) + duration, `PlatformAudioHost` play / pause / progress / retry | NATIVE-EQUIVALENT (system audio controls; waveform → progress) |
| `pk-desc` hint fixed 坐下来，听完这一首 (`playkit-view.js:784`) | always `playkit.music.hint` | FIX fixed (server `hint` could replace it) |
| `mc__track` progress | inside `PlatformAudioHost` | NATIVE-EQUIVALENT |
| `--cy-color-playkit-music` purple accents | system tint / skin | NATIVE-EQUIVALENT (purple is a restricted token in the app design contract) |
| 继续 (secondary, closes, never judged) | bar 继续 (`dismiss`) | SAME |

SAME 4 · NATIVE-EQUIVALENT 3 · FIX fixed 2 · FIX blocked 0

### playkit-dailysign + utils/dailysign-poster.js

App: `ChoiceKits.swift` `ChoiceDailySignKit` (l.124, `tearGesture` l.220, `slip` l.273); bar `NativeGameKitsB.swift` `case .dailySign`; scratch `App/DesignSystem/CYScratchCard.swift`.

| MP | App | verdict |
|---|---|---|
| `ds__nav` close + 今日城市签 / date | shell toolbar + slip head | SAME (shell) |
| 「纸的世界」 colours: paper #FFFFFF, ink #17191C, ink2 #5B6169, faint #8A9099, dashed rule #D7DAE0, poem block #F5F6F8 — same in every theme | `CYChanceKitPalette.slip*`, row background paper, light scheme, dashed `rule` | FIX fixed (was system background / `.secondary`, dark in dark mode) |
| printer + slot + stub (decor) | — | NATIVE-EQUIVALENT (decorative metal art; the slip itself carries the content) |
| `index.js:96-113` 出票中 1.5 s → 按住小票，往下拉; Reduce Motion / claimed start torn | `open()` same timings and skip rule | FIX fixed (app always started torn) |
| drag down: paper follows ×0.7, tilts ≤ 9°, ≥ 80 pt tears (medium haptic), else springs back | `tearGesture`, `tearDistance` 80 / `dragDamp` 0.7 | FIX fixed |
| 撕不下来？点这里 (aria 直接撕下小票) | footer button, 44 pt | FIX fixed |
| `ds__lock` 先撕下来 over the scratch until torn (cover #C9CDD3, text #6E747D) | lock block in `slipCover` / `slipCoverInk` | FIX fixed |
| slip rows: 出发 address (opens map) + time · 签号 NO. 0000 + 你是第几位 · 留签人 / 留于 defaults · photo + `X 拍的` · 留给你的一句 | same order and keys | SAME |
| `cy-scratch` cover `#C9CDD3`, threshold .55 → 刮开今日签文 | `CYScratchCard(coverColor: slipCover)` threshold .55 (also the flag-off `PlayKitDecisionProgressViews.swift` ticket) | FIX fixed |
| barcode (seeded by serial) | — | NATIVE-EQUIVALENT (decor, aria-hidden in MP) |
| 收下这张签 after reveal → `CLAIM_DAILY_SIGN {}`; then 出发 (closes, not inline) | bar | SAME |
| 保存到相册 / 生成中… / 签卡生成失败，再试一次 (canvas poster) | `ShareLink` of an `ImageRenderer` slip (Save Image), retry on failure | NATIVE-EQUIVALENT (system share sheet saves to Photos without a custom permission flow) |

SAME 3 · NATIVE-EQUIVALENT 3 · FIX fixed 7 · FIX blocked 0

### playkit-blindtaste

App: `NativeGameKitsB.swift` `ChoiceBlindTasteKit` (l.218), `BlindTasteEyesClosedView`; bar `case .blindTaste`; cooldown shell `nativeSubmit`.

| MP | App | verdict |
|---|---|---|
| skin `qadark` | shell skin | SAME (shell skin, lead) |
| `g-kicker` 闭眼味觉师 · 盲品 | shell `playkit.blind.eyebrow` | SAME (shell) |
| title `title \|\| 闭上眼，尝一口，猜猜是哪一种` | shell title / `playkit.blind.title` | SAME |
| steps 领小样 · 闭眼尝 · 作答 lit up to the stage (`--ink` on, `--sub` off); aria = steps sentence | same, skin ink / sub | FIX fixed (system primary / secondary) |
| cups: glass with tea `#c8a25e → #8a6326`, italic letter in `--sub` | cup symbol filled with the tea gradient, italic heavy letter in skin sub | FIX fixed (grey symbol) · glass art NATIVE-EQUIVALENT |
| cups lift one by one (decor) | — | NATIVE-EQUIVALENT |
| 小样拿到了 → stage 1 | button | SAME |
| 按住，闭上眼 hold: lids close, 3 → 好, 别睁眼，慢慢尝 / 尝好了，松手睁眼; early release = 偷看了？再闭一次眼 | press-and-hold with the same count and lines (black panel); VoiceOver `onEyesTap` path full-screen | NATIVE-EQUIVALENT (in-place black panel instead of full-screen lids so the finger keeps the hold) |
| 刚才那杯是哪一种？ rows `key label`, aria 选择 A …; 确认选择; locked when solved | inline Picker + bar 确认选择 | NATIVE-EQUIVALENT (system single-choice list) |
| cooldown 线索核对冷却中… / `Ns 后可重试` | shell `nativeSubmit` cooldown | SAME (shell) |
| `bt__foot` 答对 +N XP in status success | footer in `NativeGameSkin.success` | FIX fixed (colour) |

SAME 6 · NATIVE-EQUIVALENT 4 · FIX fixed 3 · FIX blocked 0

### Group summary

| screen | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|
| playkit-coinflip | 5 | 1 | 6 | 0 |
| playkit-diceroll (+ d20-renderer) | 6 | 1 | 13 | 0 |
| playkit-random | 6 | 2 | 9 | 0 |
| playkit-branch | 4 | 1 | 3 | 2 |
| playkit-musiccorner | 4 | 3 | 2 | 0 |
| playkit-dailysign (+ dailysign-poster) | 3 | 3 | 7 | 0 |
| playkit-blindtaste | 6 | 4 | 3 | 0 |
| **total** | 34 | 15 | 43 | 2 |

Strings: `tools/add_parity_g8_kits_chance_localizations.py` (11 keys; 按住小票，往下拉 reuses `roamSub.w208.stamp.tearHint`).
Tests: `Tests/AppUnitTests/ChanceKitPaletteTests.swift` (palette fallbacks / look mapping, MP gesture thresholds).
Not verified here: no Swift toolchain — compile, unit tests and device feel (3D flip, drag-to-tear, deck drag inside a `List`) need a macOS run.
