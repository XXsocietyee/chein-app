## Shared screens (lead)

MP: `XXsocietyee/chengyin` `feature/wave2-integrated-1130`, `chengyinhub-xcx/pages/playkit/**`, `pages/play/components/play-verdict`, `pages/play/look-tokens.wxss`, `pages/play/play-help.wxml`.
App: `App/NativeR2/Games/NativeGameShell.swift` (shell, skin, primary button, verdict sheet), `NativeGameScreenHost.swift` (dispatch, header, terminal), `NativeGameLimitBar.swift`, `NativeGameHUD.swift`, `NativeGameHintSheet.swift`, `App/PlayKitMistakeCooldownViews.swift`, `App/PlayGameStageViews.swift`.
Looks checked: default (no route look → per-kit MP skin) and one dark look (STARDUST · 黑, `--lk-bg #0A0A0A`), plus PAPER · 黄 as the light-look case (unit test).

### pages/playkit/index (分包占位页)

| MP | App | verdict |
|---|---|---|
| `index/index.wxml:1` empty `theme-dark playkit-holder`; `index.js:4-6` `wx.reLaunch('/pages/index/index')` — no player surface | No counterpart page (none needed: iOS has no subpackage placeholder) | NATIVE-EQUIVALENT (WeChat subpackage artefact; nothing a player can reach) |

SAME 0 · NATIVE-EQUIVALENT 1 · FIX fixed 0 · FIX blocked 0

### components/playkit (dispatcher + terminal panel)

| MP | App | verdict |
|---|---|---|
| `playkit/index.js` KIT_TYPES / priority, unknown type renders nothing | `Core/PlayKitScreenContracts.swift:5-16` `PlayKitScreenKind.priority`, `NativeGameKits.covers` (`NativeGameScreenHost.swift:20`) | SAME |
| `index.wxml:15-18` terminal panel in a `cy-sheet` with handle (inline: in the flow) | `NativeGameScreenHost.swift` `nativeTerminalSection` inside the shell list / sheet | NATIVE-EQUIVALENT (sheet with grabber = system sheet) |
| `index.wxml:3` title 本次玩法已超时 (EXPIRED) / 本次玩法未通过 | `nativeTerminalSection` `playkit.terminal.expired` / `.failed` | SAME |
| `index.wxml:6-10` detail · 得分 N (only > 0) · 已完成 N 项 (only > 0) · feedback · images | same order, `playkit.terminal.score` / `.units`, feedback, `artwork` | SAME |
| retry 再次挑战 / 重新开始本次玩法 only when `canRetry === true` (`index.js:75-76`), else close | `nativeBottomAction` terminal branch (`NativeGameScreenHost.swift`) | SAME |
| `index.js:37,57` LIGHT_KITS (estimate, countdown, stopwatch, diceroll, bingo) switch the status bar to dark text | `NativeGameSkin.colorScheme` light for those skins + `.toolbarColorScheme` (`NativeGameShell.swift` listBody) | SAME (fixed with the skin, see play-stage) |

SAME 5 · NATIVE-EQUIVALENT 1 · FIX fixed 0 · FIX blocked 0

### components/play-stage (frame every full-screen kit sits in)

| MP | App | verdict |
|---|---|---|
| `play-stage/index.wxml:8` `.st` full-screen stage, background `var(--bg)` from the kit's skin (`style/play-skins.wxss` estimate/guess/hidden/predict/bingo/draw/qa/qadark/branch/glass, `none` = qa dark) | before: system inset-grouped List colours for every kit | **FIX fixed** c9c8d4bb9 — `NativeGameSkin` (values 1:1) + `NativeGameSkin.name(for:)` from each kit's `skin="…"`; list background = skin bg, `.scrollContentBackground(.hidden)` |
| Skin ink / sub / accent drive text and controls (`.st { color: var(--ink) }`), skins never flip with the phone theme | before: system label colours following the phone's light/dark | **FIX fixed** — `NativeGameSkinScope`: `.foregroundStyle(ink)`, `.tint(accent)`, `.environment(\.colorScheme)` by skin luminance, nav bar `.toolbarBackground/.toolbarColorScheme`; `\.nativeGameSkin` environment for kit parts |
| In a themed route, `look-tokens.wxss:11` sets `--pk-embed-bg/ink/sub/soft/accent/ok` = `--lk-bg/--lk-ink/--lk-mute/ink@.1/--lk-a/success` over every skin | before: look applied to the play page only; kit sheet ignored it | **FIX fixed** — `NativeGameSkin.resolve(_:look:)` reads `\.cyThemeLook` (STARDUST · 黑 → #0A0A0A / #F2F2F0 / #9AA0AA / #E9E2D0; PAPER · 黄 → light) |
| `.st__tex` paper grain / survival vignette (`--lk-tex`) | not drawn on the kit stage | NATIVE-EQUIVALENT (the flat look colour carries the look; the play lane owns look textures on the story page; ADA bar: no gradient/texture on native r2 cards) |
| `.st__back` 退出 (aria 退出这个玩法), top-left | before: toolbar 关闭 | **FIX fixed** — `nativeGames.exit` 退出 + a11y 退出这个玩法 in the cancellation slot |
| `.st__head` 第N站 (ink, bold) + chapter (sub) + lead line (sub) | `PlayGameStageHeader` (`PlayGameStageViews.swift:21-55`): 第N站 · chapter · lead; station line used `.tint` | **FIX fixed** — station line now ink (`.primary`); with a red accent skin the tint read as an error |
| `.st__limit` 限时 + bar (fill `--ink`, track `--soft`) + `Ns`; deadline pinned, server re-read on expiry | `NativeGameLimitBar`: 限时 + ProgressView + `Ns`, 时间到 at 0; tint was brand, red ≤ 5 s | **FIX fixed** — fill = skin ink, no colour change near the end; track is the system track (NATIVE-EQUIVALENT) |
| `.st__tries` 还能错 + dots (ink filled, soft used) | `NativeGameHUD` pill 还能错 `left/cap` | NATIVE-EQUIVALENT (stat pill = one VoiceOver value, scales with Dynamic Type) |
| `.g-btn` bottom primary: 56 pt capsule, white `#F8F8F8` / `#0A0A0A` on every skin, look: `--lk-a` / `--lk-bg`; disabled = outline in `--sub`; press opacity .88 | before: `.borderedProminent` in the tint colour | **FIX fixed** — `NativeGamePrimaryButtonStyle` (fill/label/outline/shadow/press 0.88) in the bottom safe-area bar on the skin bg |
| `cy-play-countin` 3-2-1 (aria N 秒后开始) only when `limitSeconds > 0` or `countIn` (stopwatch) | `NativeGameCountInOverlay` (`NativeGameLimitBar.swift:41-71`), 620 ms steps, Reduce Motion skips; shown for server-deadline kits | SAME (stopwatch's own count-in is compared in the sensor section) |
| `cy-play-calibrate` label + bar + sub | `NativeSensorCalibrationView` (sensor kits) | SAME (copy and 1.2 s / 2 s windows; see sensor section) |
| `nudge()` light-red rim flash on a wrong answer (`.st__flash`, 420 ms fade, off under reduced motion) | before: error haptic + red line only | **FIX fixed** — `wrongFlashRim` in the shell (danger #E5484D rim + 8 % wash, 420 ms, skipped with Reduce Motion); haptic kept |
| `failByTime()` 1.5 s burn-away before 时间到 | none; the server judges the timeout, the phone never fails a round by itself | FIX blocked — the app intentionally has no local timeout verdict (server-authoritative), so there is no local moment to animate; 时间到 shows in the limit bar and the result word |
| entrance `.pe` stagger (peGo/peOn) | system push / sheet transition | NATIVE-EQUIVALENT |
| `doneTap` 轻点任意处继续 cue (owner: no 继续 button) | bottom-bar 继续 / 继续故事 button | NATIVE-EQUIVALENT (an explicit button is reachable by VoiceOver and Switch Control; same action) |

SAME 2 · NATIVE-EQUIVALENT 5 · FIX fixed 8 · FIX blocked 1

### play-verdict (result card)

| MP | App | verdict |
|---|---|---|
| `play-verdict/index.wxml` full-screen card, tap anywhere continues | `NativeGameShell.resultSheet`: `.medium/.large` sheet, 完成 + 继续故事 / 再来一次 | NATIVE-EQUIVALENT (system sheet; design-r2 P16 record layout is owner-approved) |
| win: 「通过」 stamp (no success colour when neutral, e.g. branch) | `NativeGameRewardBadge` seal + eyebrow 通过; branch owns its neutral ending (`NativeGameKits.ownsOutcome`) | NATIVE-EQUIVALENT (SF Symbol seal with bounce; Reduce Motion still) |
| `pv__text` the kit's `stage.win(text)` line (全找到了 / 一字不差 / 撞满了 / 最快 N 毫秒 …) | before: absent | **FIX fixed** — `NativeGameVerdictLine` + `verdictText` row under the title; kit-specific dynamic lines added by the kit sections |
| fail: 「失败」, or 「时间到」 when the limit ran out; always red (`.pv--fail .pv__word` danger) | before: eyebrow 失败 in secondary grey; never 时间到 | **FIX fixed** — `verdictKey(_:timedOut:)` (deadline passed → 时间到), word in `CYColor.dangerText` |
| fail light-red flash once | shell `wrongFlashRim` + error haptic | SAME |
| result images (≤ 3) / 「X会记住这件事」 | the play page's `CYPlayVerdictOverlay` shows author feedback images after the stop (play lane) | SAME (owned by G8-play) |
| date line, score roll-up, share (P16) | `resultHeader`, `ShareLink` | NATIVE-EQUIVALENT (owner-approved native r2 record; ADA bar 2) |
| `pv--closable` colours: page bg / ink from `--pk-embed-*` | sheet now on the same skin bg / ink (`NativeGameSkinScope`) | **FIX fixed** c9c8d4bb9 |

SAME 2 · NATIVE-EQUIVALENT 3 · FIX fixed 3 · FIX blocked 0

### Wrong-answer cooldown (`.pk-cd`, utils/mistake-cooldown.js)

| MP | App | verdict |
|---|---|---|
| `线索核对冷却中，N 秒后可再次提交` / `…再次作答` (qa, blindtaste) | `PlayKitCooldownNotice` `playkit.cooldown.noticeSubmit/Answer` | SAME |
| bar empties once a second, linear 1 s | `ProgressView` + `.linear(duration: 1)`; Reduce Motion steps | SAME |
| dark skins: bg `rgba(255,92,92,.12)`, border `.28`, text `#FFD2D2`, fill `#FF7676`; light skins (qa/estimate/bingo/draw/glass): `#7B1212` family | before: `CYColor.dangerText` for all | **FIX fixed** 803d9b815 — colours by skin luminance from `\.nativeGameSkin` |
| submit blocked while cooling (`cooldownBlocksSubmit`) | `nativePrepare` guard | SAME |

SAME 3 · NATIVE-EQUIVALENT 0 · FIX fixed 1 · FIX blocked 0

### Hint (play-help ladder inside a kit)

| MP | App | verdict |
|---|---|---|
| `play-help.wxml` title 提示, close × (关闭提示) | `NativeGameHintSheet` nav title 提示, 完成 | NATIVE-EQUIVALENT (sheet Done button) |
| 本局剩余免费 N 次 · layer rows · 充能解锁提示 · notice · 分数明细 · 跳过，继续剧情 · 这一站有问题 | same order (`NativeGameHintSheet.swift:26-55`) | SAME |
| confirm before a paid / free use; skip confirmed | `confirmationDialog`s | NATIVE-EQUIVALENT |
| entry: 提示 on the stage | toolbar 提示 (lightbulb) + hint island | SAME |

Detailed play-help copy is owned by G8-play. SAME 2 · NATIVE-EQUIVALENT 2 · FIX fixed 0 · FIX blocked 0
