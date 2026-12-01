# G3 content-render：App 与小程序内容渲染对齐审计

- 车道：G3-content-render，分支 `parity/g3-content-render`（基于 `origin/ui/combined-r7`）
- MP 基准：`XXsocietyee/chengyin` 的 `feature/wave2-integrated-1130`（2129db13，比 master fa8a9d00 新）；仅 wave2 才有的功能会单独标出
- App：`App/`、`Core/`。本车道对 `App/Play*`、`App/PlayKit*`、`App/Roam*`、`App/Template*`、`App/Journey*` 只读，那些视图的修复以下面的 fix spec 形式交给 G1 车道

## 总表

| # | 项目 | 结论 | 本车道已修（Core） | 剩余工作（视图车道） |
|---|---|---|---|---|
| 1 | 故事块 text/line/cap/node，`node` 不渲染 | **DIFFERENT** | — | 投影层要保留 `voice`，`cap` 要进流，`line` 不截断到 300 字；NR2 的台词行去掉头像，名字改放左侧页边 |
| 2 | 块 `voice` 旁白 + 两个开关 旁白/背景音乐 | **MISSING**（块旁白）/ **DIFFERENT**（开关键名、文案、各自管哪些音频） | — | 旁白控制器；按账号存键 `play.voiceOn.<member>` 和 `play.musicOn.<member>`。注意：0.3 只用于章节音乐片段（`chapter.audioUrl`）；主题音乐降到 0.1、站点音乐降到 0.14；走廊 beat 降为 ×0.25 |
| 3 | corridorBeats 行走同步（仅 wave2） | **MISSING** | ✅ 已解码 `PlayExperienceDocument.corridorBeats` | 触发引擎（LANDMARK/PROGRESS/DWELL）+ 字幕卡 |
| 4 | mistakeCooldownSec 冷却条 / hintChallenge 充能（仅 wave2） | **MISSING**（8 个 kit 全部缺）；barter/mixer 在 App 里没有渲染器 | ✅ `PlayNodeExtras.mistakeCooldownSec` + `PlayMistakeCooldown.seconds` | 冷却条、充能光球、摇一摇 |
| 5 | 提示阶梯 hint1/hint2/hintLadder | **SAME**（阶梯）/ **DIFFERENT**（没有阶梯时的 hint1/hint2 旧路径） | — | 旧提示的入口条件、`n/total` 计数、文案、揭晓答案的条件 |
| 6 | 指南针 / photoCheck / branch / qa.table / remoteFallbackImage | 指南针 ≈SAME，photoCheck SAME，branch SAME，**qa.table MISSING**，**remoteFallbackImage MISSING** | ✅ 已解码 `remoteFallbackImage`（站点 extras + kit 参考图依次回退） | 证据表 kit、`查看实景参考图` 入口 |
| 7 | `[手写]` 段落标记 | **MISSING** | ✅ `StoryHandwriting.paragraph(s)` 纯函数 | 故事流调用它，并加手写字体（Long Cang） |
| 8 | look 样式 / 地图样式 / 字体 | **DIFFERENT**，其中 P0：服务端下发的键是 `look`，App 却读 `look_json` | ✅ 改为先读 `look`，`look_json` 兜底 | 色表 5 处过时（BLUE 已改松绿），`storyFont`，按 look 选地图样式 |
| 9 | 结算页 endingQuote / 展品 / 珐琅 3D 奖章 | 展品 SAME，珐琅展厅 SAME；奖章栈 **DIFFERENT**；endingQuote、finishMedal* **MISSING** | — | 见第 9 项 fix spec（`PostGameReport` 解码可在下一轮 Core 做） |
| 10 | media-asset 解析、img_url、business_time、坐标 | 坐标 SAME；图片链 **DIFFERENT**（未过滤 `media-asset:` 原始引用）；营业时间 **DIFFERENT**（全天 00:00-23:59 应隐藏） | — | 见第 10 项 fix spec |
| 11 | 其余 MP 读取而 App 忽略的字段 | 见第 11 项表格 | 部分（见上） | 见第 11 项表格 |

## 本车道已落地的 Core 修复

提交在本分支（`fix(core): …`），测试在 `Tests/CoreTests/PlayContentRenderParityTests.swift`：

1. `Core/PlayContracts.swift` `PlayNodesResult.init(from:)`：主题 look 先读 `look`（`PlayNodeQueryApplication.java:819` 写的是 `data.put("look", …)`，MP 读的是 `pages/play/index.js` 里的 `_applyLook(d.look)`），再用 `look_json` 兜底。**修之前，所有带主题的路线在 App 里都显示成默认外观。**
2. `Core/PlayContentRenderParity.swift`（新文件）：
   - `PlayCorridorBeat.parse`：移植 `utils/walking-sync.js:46-81` 的默认值，radiusM 35、bearingTolerance 55、dwellSec 45、progressMin 0.5；
   - `StoryHandwriting`：移植 `pages/play/utils/story-font.js` 的 `handPara`/`handParas`；
   - `PlayMistakeCooldown.seconds`：移植 `pages/playkit/utils/mistake-cooldown.js` 的 `cooldownSecondsFor`，上限 30，轻松档 3 秒，电影/深度档 8 秒。
3. `Core/PlayExperienceContracts.swift`：
   - `PlayExperienceDocument.corridorBeats`：先取根级，没有再取 `chapters[0]`；
   - `PlayNodeExtras.mistakeCooldownSec` 和 `PlayNodeExtras.remoteFallbackImage`。
4. `Core/PlayKitScreenContracts.swift` `PlayKitReferenceImage.keys`：依次取 `referenceImage`、`referenceImageUrl`、`remoteFallbackImage`。

⚠️ 本次执行环境没有 Swift 工具链，上述 Core 改动和测试**没有经过编译和运行**，需要在 CI/Xcode 上跑 `swift test --filter PlayContentRenderParityTests` 确认。

## 下一轮可做的 Core 解码缺口（视图车道依赖它们）

- `Core/ChapterStoryContracts.swift` `ChapterStoryProjection.segments`：带上块的 `voice`、`cap` 段，并在投影时调用 `StoryHandwriting.paragraphs`
- `Core/CloudB3Readers.swift` `PlayThemeLookTokens`：
  - 补 `storyFont`、`map`、`transition`、`textFx`、`times`；
  - 未知 style 时按 MP 回退为 STARDUST；
  - 不再强制把 palette 设为 DEFAULT
- `Core/PostGameReport.swift`：补 `endingQuote`、`finishMedalImg`、`finishMedalName`，及别名 `quote`、`medalImg`、`medalName`
- `Core/PlayStationImage.swift`：过滤 `media-asset:` 原始引用，并加上章节首图回退
- `Core/PlayHelpLadder.swift`：补 `hintChallenge` 和 `needsCharge`
- `Core/ContentContractV1.swift` `validateQA`：证据表允许 2–12 个选项
- 声音偏好的键名迁移到 `play.voiceOn.<member>` / `play.musicOn.<member>`

---

## Parity audit: items 1, 2, 3, 7 (MP wave2 vs iOS app)

MP reference: `chengyinhub-xcx` (wave2). Older master: `chengyinhub-xcx`.
App: `chein-app`. This audit was read-only.

Paths below are relative to the repo root: `chengyinhub-xcx/...` for the MP and `App/...` or `Core/...` for the app.

### Summary

| # | Item | Verdict | Where the gap is |
|---|------|---------|------------------|
| 1 | Story block types text/line/cap/node | **DIFFERENT** | Core projection: `voice` is never read, `cap` is pulled out of the flow, `line` is cut at 300 chars. App views: NR2 line row draws an avatar and a bold name above the line. |
| 2 | Block `voice` playback + two switches 旁白 / 背景音乐 | **MISSING** (block voice) / **DIFFERENT** (switches, keys, copy, what each switch covers) | Core: projection drops `voice`. Core prefs use the legacy keys. App: no narration controller. The sheet shows 背景音乐 / 旁白自动播放 / 减少动态效果. Nothing reads the narration preference. |
| 3 | corridorBeats walking sync | **MISSING** (wave2-only in MP) | Core: `PlayNodesResult`, `PlayChapter` and `PlayExperienceDocument` do not decode `corridorBeats`. App: no engine and no caption. |
| 7 | `[手写]` paragraph marker | **MISSING** | Core projection keeps the marker in the text, so the reader sees `[手写]` literally. App: no handwriting font. |

Note on the brief's "music ducks to 0.3": in the MP, 0.3 is only the **chapter music clip** (`chapter.audioUrl`, normal 1.0 → 0.3). Theme and station BGM duck to **0.1 / 0.14** (from 0.25 / 0.35). When the corridor beat is the only thing ducking, the factor is **×0.25**. The app's `PlayBackgroundMusic` already matches the 0.1 / 0.14 values.

---

### Item 1: Story block types

#### MP implementation (wave2; the same logic is on master)

Story flow builder: `chengyinhub-xcx/pages/play/index.js` `openChapterFull()`, lines 4224–4420.

- `voiceOf(b)` at **index.js:4246-4247**. It reads `b.voice` (a string), trims it, runs `secureOwnMedia` and requires `https://`. It produces `{ narrationVoice: url, voiceKey: chapId + '|' + (b.key || url) }`. A `media-asset:<id>` value is not https, so the MP ignores it. The backend signs block voice: `AppMediaSchema.isBlockVoice` (`chengyinhub-system/.../AppMediaSchema.java:29-31`) covers text/cap/line, and `ChapterFlowCompiler.putVoice` (:106-110) stores it.
- `push(t, cond, literal, who, b)` at **index.js:4248**:
  - splits the content on `/\n+/`
  - runs `handPara()` on each trimmed paragraph (see item 7)
  - applies `applyStoryVars` (story vars) and `keepNumerals`
  - pushes `{kind:'text', text, hand, mood, odd, cond, who}`
  - `who` appears on the first paragraph only
  - the voice goes on the **first produced paragraph only**
- **cap**
  - `open`: **index.js:4282**. Every `cap:'open'` block is pushed first, as ordinary paragraphs with `push(b.content, condOf(b), false, '', b)`, so voice and `[手写]` apply. All open caps are used, not just the last one.
  - `end`: **index.js:4369** collects them. **index.js:4385** pushes them at the end, and only if the loop walked the whole stream (`i >= blocks.length`, meaning no truncation at an unfinished node or unpicked branch).
  - Styling is the same as body text: `.chfull__para` plus `cy-story-hand` (or `cy-story-note` for `[手写]`). There is no special caption style.
- **node**: **index.js:4291-4329**. A node never becomes its own paragraph.
  - An unfinished or unknown node **truncates** the flow (`break`). It first places the inline kit (`kind:'kit'`), the inline check (`kind:'journeyCheck'`), or a story-game entry when `_isStoryGame(n)`. Otherwise it places nothing.
  - A done node inserts `n.story` (the station note) through `push`, then the arrival-reading log (`_arrivalReadingFor`) and the stored story voices (`pushVoices`).
- **text**:
  - `optional === true`: **index.js:4317-4330**. A collapsible 延伸阅读 card (`kind:'optional'`, `who` is the subtitle, `peek` falls back to the first 18 chars plus `…`).
  - Otherwise: **index.js:4331-4336**. `level` sets a temporary `odd` (0..3), then `push(b.content, condOf(b), false, b.who ? String(b.who) : '', b)`.
- **line**: **index.js:4360-4366**. It goes through `_castBlock` → `lineItem` (`chengyinhub-xcx/pages/play/utils/cast-play.js:69-76`):
  - `content` has story vars (`applyVars`) applied, then `{玩家}/{身份}` (`castVars`), then `handPara`
  - `who` = cast name from `speaker` (`'player'` → the player's name or 你). Without a `castConfig`, `who` is empty.
  - `voice` (a boolean for the ▶︎ play-this-line button) = `lineHasVoice`: `b.audioUrl` or the cast preset voice (cast-play.js:61-66)
  - `lineKey` = `b.key`
  - After that, index.js:4365 copies `narrationVoice` / `voiceKey` from `b.voice` onto the item. **The text is not truncated.**
- Rendering: `chengyinhub-xcx/pages/play/index.wxml:259` and **:356**.
  - Each item is one `.chfull__para`.
  - Class `cy-story-hand`, or `cy-story-note` when `item.hand`, plus `chfull__para--who` when `who` is set.
  - The speaker is `<view class="chfull__who">` in the **left margin**, tappable (`openCastCard`) only when `whoId` is set.
  - Optional `chfull__vrow` play button (`aria-label="播放这一句{{dur}}"`) and a `chfull__remember` line.
  - Styles:
    - `.chfull__para` 34rpx / line-height 1.95 (`pages/play/index.wxss:445`)
    - `.chfull__who`: absolute in the left margin, 26rpx, weight 400, line-height 66rpx, opacity .84, PingFang/system font (`pages/play/cast-play.wxss:6-7`)
  - The cast-play header comment (cast-play.js:4-5) states the contract: **no bubbles, no message cards, no avatars in the text**. The name is small and light in the left margin, and there is no 「某某：」 prefix.

**Block JSON keys the MP reads, by type:**

| Type | Keys |
|------|------|
| all | `type`, `key` (voiceKey / lineKey / branch key), `when` + `condLabel` (preview-only cond label) |
| text | `content`, `who`, `optional`, `level`, `voice` |
| line | `content`, `speaker`, `audioUrl`, `key`, `voice` |
| cap | `cap` (`open` / `end`), `content`, `voice` |
| node | `nodeId` |
| other (context) | image/audio `url`, `altText`; gallery `images[].url`, `altText`; dream `title`, `images[].url`, `images[].line`; mood `mood`; reveal `content`, `who`; odd `level`; voice `who`, `content`; thought `thoughtKey`; branch `key`, `options[].to`, … |

The MP does **not** read `avatar`, `img` or a per-block `speaker` on text blocks. Avatars come only from the cast config, on the cast card.

#### App implementation

- Decoding: `Core/PlayExperienceContracts.swift:119-124` builds `ChapterStoryDocument(raw:)` (`Core/ChapterStoryContracts.swift:19-31`). It keeps `blocks` as raw `[PlayWireValue]`, so **no field is lost at decode time**. The gap is in the projection.
- Projection: `Core/ChapterStoryContracts.swift` `ChapterStoryProjection.segments(...)`, lines 171–309.
  - `paragraphs()` (:185-199) splits on `.newlines`, trims, and puts `who` on the first paragraph (`.line(.named(who))`). It does **no `[手写]` handling** and reads **no `voice`**.
  - **text** (:236-250): reads `content`, `who`, `optional`, `level`. Same as the MP. It ignores `voice` and `when`/`condLabel` (the latter is fine, preview only).
  - **line** (:251-260): reads `content`, `speaker`, `audioUrl`, `key`. It **truncates to 300 chars** (`content.prefix(300)`), which the MP does not do. It ignores `voice` and does no `[手写]` handling.
  - **cap** (:281): `case "cap": break`. Caps never enter the flow. Instead, `ChapterStoryDocument.openingLine` / `closingLine` (:14-18) take only the **last** cap of each kind (`blocks.last`), with no story-var fill, no `[手写]` handling and no voice:
    - The opening line becomes the gate subtitle (`App/ChapterStoryView.swift:202`) and the NR2 opener (`App/ChapterStoryView.swift:304`).
    - The closing line goes into the chapter footer when progress shows done == total (`App/ChapterStoryView.swift:403`, `:414-418`).
  - **node** (:224-235): an unknown or locked node returns, which matches the MP truncation. An unfinished node **always appends `.game(nodeID:)`** before returning. The MP adds an entry only for an inline kit, inline check or story game, otherwise nothing. The app falls back to a `NavigationLink` "chapterStory.play" (`App/ChapterStoryView.swift:553-575`). For a done node it adds voices plus `node.storyText`, which matches the MP.
- Views: `App/ChapterStoryView.swift:465-560` `segmentBody`.
  - `.text` → `NR2NarrationText` (`App/NativeR2/Story/NR2StoryReaderParts.swift:36-45`, `.cyText(.body)`). This path is on by default: `NativeR2Flags.storyFlow` defaults to true (`App/NativeR2/NativeR2Flags.swift:20`).
  - `.line` with storyFlow on → `NR2RoleLineRow` (`NR2StoryReaderParts.swift:48-80`). It draws a **32pt avatar** (`NR2CastAvatar`), or a `person.crop.circle` placeholder for named speakers, then the **name in subheadline bold above the line**. This contradicts the MP's margin-name, no-avatar contract.
  - Legacy path `ChapterStoryLineView` (`App/CastViews.swift:62-100`): margin name in `.caption` `.tertiary`, 72pt margin. This one matches the MP.

#### Verdict: DIFFERENT

#### Fix spec (item 1)

1. **Core: `ChapterStoryProjection.segments` (`Core/ChapterStoryContracts.swift`)**
   1. `cap`: replace `case "cap": break` (:281) with the MP behaviour.
      - Before the loop, run `paragraphs(block["content"].text, prefix: "cap.open.\(i)")` for **every** `type=="cap" && cap=="open"` block, in order. Do this after the cover segment and before the first block (MP index.js:4282).
      - Collect `cap=="end"` blocks. After the loop, only when it finished without an early `return` (MP `i >= blocks.length`, index.js:4385), append their paragraphs.
      - Change the early `return result` statements in the node and branch cases into a `break` out of the labelled loop with a `truncated = true` flag, so end caps are appended only when the loop was not truncated.
      - Remove the cap from the gate, opener and footer, or keep `openingLine` only as the gate subtitle if product wants it. The MP gate does not use it: the MP chapter card uses `chapDesc` (index.js:1945-1957).
   2. `line`: remove `String(content.prefix(300))` (:259). The MP does not truncate.
   3. Carry `voice` (needed for item 2). Add `public var narrationVoice: String? = nil` and `public var voiceKey: String? = nil` to `ChapterStorySegment` (:69-75), next to `alt`.
      - Set them only on the **first** segment produced by a text, cap or line block whose `block["voice"]` is a non-empty string.
      - `voiceKey = "\(chapter.chapterID)|\(block["key"].text ?? voice)"` (MP index.js:4247).
      - Change `append`/`paragraphs` to accept an optional voice and attach it once.
   4. `[手写]`: see item 7. This needs `hand: Bool` on text/line segments.
   5. Optional: for an unfinished node, append `.game` only when the node has inline or advanced content. This is a product call; the app's current NavigationLink fallback is a deliberate addition.
2. **App: `NR2RoleLineRow` (`App/NativeR2/Story/NR2StoryReaderParts.swift:48`)**. Drop the in-text avatar and the bold above-line name. Use the margin layout of `ChapterStoryLineView`: caption size, regular weight, secondary at about 0.84 opacity, level with the first line, tappable only for cast members. The cast card keeps the avatar.

---

### Item 2: Block `voice` playback and the two switches 旁白 / 背景音乐

#### MP implementation (present on master too; wave2 adds pause/resume and `playClip`)

- Preferences: `chengyinhub-xcx/pages/play/utils/sound-prefs.js:1-35`.
  - Keys: `play.voiceOn.<member>` (旁白) and `play.musicOn.<member>` (背景音乐), **per account**. `keyOf(base, member)` gives `base + '.' + member`, or `base` when there is no member.
  - Values are booleans in wx storage. **Missing or unreadable means on** (`voice !== false`).
  - Migration: when `play.musicOn.<member>` is unset, it is seeded as `play.narrationOn !== false && play.bgmOn !== false` (legacy keys) and written back immediately. 旁白 always defaults to on.
- What each switch covers (sound-prefs.js:3-5, index.js:52-53):
  - **旁白** = every human voice: block `voice` on text / line / cap, plus the station voice guide (`node.audio`).
  - **背景音乐** = all music: theme loop (`topicAudioUrl`), the chapter music clip (`chapter.audioUrl`, now classed as music, not narration), and station BGM.
- UI copy: `chengyinhub-xcx/pages/play/index.wxml:521-530`, in the 游玩工具 sheet. Two `drow` switch rows titled **背景音乐** and **旁白**, with `aria-role="switch"` and matching aria-labels.
  - A row appears only if `musicAvailable` / `narrationAvailable` (index.js:5066, :5175).
  - `hasMusic(d)` (index.js:60-62) = `topicAudioUrl` or any `chapter.audioUrl`.
  - `hasVoice(d, nodes)` (index.js:56-58) = any `node.audio` or `storyNarration.hasStoryVoice(chapters)`, meaning any text/cap/line block with a non-empty `voice` (story-narration.js:140-143).
  - The next row is 减少动态效果 (unchanged).
- Toggles: index.js:4588-4608.
  - `toggleThemeBgm`: writes `music`. On → `_startThemeBgm`. Off → stop station and theme BGM, and pause the chapter clip if it is playing.
  - `toggleNarration`: writes `voice`, calls `_storyNarration.setOn(on)` (off stops immediately), and pauses the station voice guide if it is speaking. The two switches never affect each other.
- Narration controller: `chengyinhub-xcx/pages/play/utils/story-narration.js:13-137`.
  - One dedicated `InnerAudioContext` per page, with `obeyMuteSwitch=false`, so voice plays through the mute switch.
  - `reveal(list)`: each block key is spoken once (a `seen` set). Keys are marked seen even while the switch is off, so turning it on starts from the next block.
  - New fresh items pre-empt the current item and the queue. Several items revealed at once play in order. Only `https://` URLs are accepted.
  - `pause()` on page hide (index.js:1332). `resume()` on a quick return when the story is still open (index.js:889-894; wave2 only). `stop()` on closing the story (index.js:~4669). `destroy()` on unload.
  - A failed play is skipped silently, with no toast.
- Reveal trigger: index.js:2082-2086, in the scroll measure. A paragraph with `narrationVoice` counts as read when `rect.bottom > box.top + 80 && rect.top < box.bottom - 40`, and the chapter gate or another full-screen layer is not covering it.
- Ducking (instant volume set, no fade, no pause), index.js:46-51 and 4456-4465:
  - `BGM_VOLUME = { theme: 0.25, station: 0.35 }`
  - `BGM_DUCKED = { theme: 0.1, station: 0.14 }`
  - `CLIP_VOLUME = { normal: 1, ducked: 0.3 }`: the chapter music clip (`_audio` with key `'chapter'`) drops to 0.3 while voice plays (`_clipVolume`, :4609-4611)
  - `_duckBgm(source,on)` counts by source (`storyVoice`, `chap`, `guide`, `corridor`)
  - The narration duck callback (index.js:4619-4627) also stops a cast line voice (`_castStopVoice`) and pauses a non-chapter `_audio` (station guide), so two voices never overlap.
  - `audio-session.js:8-9, 56-57`: kind `ambient` (BGM) obeys the mute switch, kind `voice` does not.

#### App implementation

- Preferences: `Core/ChapterStoryContracts.swift:101-120`.
  - `PlatformNarrationAutoplayPreference` key `"play.narrationOn"` and `PlatformBGMPreference` key `"play.bgmOn"`, both default true, global (not per account). These are the MP's **legacy** keys.
- Sheet: `App/MPGap/PlayRoam/PlayToolsAndLeadSheetView.swift:253-260`. Three toggles: `playTools.pref.bgm` = "背景音乐", `playTools.pref.narration` = **"旁白自动播放"** (`Resources/Localizable.xcstrings:174819-174850`), and reduce motion. All three are shown unconditionally (no availability gate).
  - Bound from `App/PlayExperienceView.swift:85-87, 831-832` and `App/FreeExplorationViews.swift:254-255, 349`.
  - An extra `NarrationAutoplayToggle` ("platform.audio.autoplay") also sits inside the chapter view (`App/ChapterStoryView.swift:380, 607, 880-889`). Its comment says "read by playback when P2 wires `autoplaySelectedNarration`". **No playback code reads `PlatformNarrationAutoplayPreference`** (grep shows only `@AppStorage` bindings).
- Music: `App/PlayBackgroundMusic.swift:12-117`. Volumes 0.25 / 0.35, ducked 0.1 / 0.14, duck counted by source (`duck(_:_:)` :113-117). This **matches** the MP.
  - Duck callers: `App/PlatformConsumerViews.swift:27-31` (the manual chapter/guide audio player) and `App/ChapterVideoCover.swift:64-104`.
  - The chapter `audioURL` is treated as **narration** (`Core/PlatformChapterAudioBridge.swift:4-15` `narrationURL`) and played manually after an approval dialog. The MP now classes it as music under 背景音乐, ducked to 0.3.
- Block voice: **not implemented**. `ChapterStoryProjection` never reads `block["voice"]`, and there is no reveal-driven narration controller (grep for `narrationVoice`, `voiceKey`, `["voice"]` in App/Core story code finds nothing). Line `audioUrl` plays only on tap (`CastVoiceButton`), the same as the MP's ▶︎ button.

#### Verdict: MISSING (block voice auto-narration) / DIFFERENT (switch keys, per-account scope, copy 「旁白自动播放」 vs 「旁白」, what each switch covers, rows not gated by availability, chapter clip classed as narration and not ducked to 0.3)

#### Fix spec (item 2)

1. **Core: new `PlaySoundPreferences`.** Replace or wrap `PlatformNarrationAutoplayPreference` and `PlatformBGMPreference` in `Core/ChapterStoryContracts.swift:101-120`. Port `sound-prefs.js`:
   - `voiceKey(member) = "play.voiceOn." + member` and `musicKey(member) = "play.musicOn." + member`; the bare key when there is no member.
   - `read(member)`: voice = `stored != false`. If music is unset, music = `(play.narrationOn != false) && (play.bgmOn != false)`, written immediately.
   - `write(member, .voice | .music, on)`.
   - Member = the current account id, the same identity `PlayExperienceCoordinator.identity` uses.
2. **App sheet (`App/MPGap/PlayRoam/PlayToolsAndLeadSheetView.swift:253-260`)**:
   - Two switches only, in MP order: **背景音乐**, then **旁白**. Change the zh-Hans value of `playTools.pref.narration` from 「旁白自动播放」 to 「旁白」. English: "Narration".
   - Show 背景音乐 only if `topicAudioURL` is non-empty or any chapter has `audioURL`.
   - Show 旁白 only if any node has a guide audio, or any chapter block of type text/cap/line has a non-empty string `voice`.
   - Remove `NarrationAutoplayToggle` from the chapter view (`App/ChapterStoryView.swift:380, 607`). The MP has no in-story toggle.
3. **App: new `@MainActor final class StoryNarrationController`** (one per play page, e.g. owned by `PlayExperienceCoordinator` or the chapter view). Port `story-narration.js`:
   - One `AVPlayer`/`AVAudioPlayer` on an `AVAudioSession` `.playback` / `.spokenAudio` (plays with the mute switch on).
   - `seen: Set<String>`, `queue`, `reveal([(key, url)])` with pre-empt and ordered queue, `pause`/`resume`, `stop`, `setOn`, `playClip` (needed for corridor beats).
   - Accept only URLs that pass `PlayBackgroundMusic.playableURL(_:approvedHosts:)`. Skip silently on error.
   - On the first start call `PlayBackgroundMusic.shared.duck("storyVoice", true)`; on idle call it with `false`.
   - While speaking, stop any cast line voice and pause the station guide player.
4. **App: reveal trigger in `ChapterStoryView`.** For each segment with `narrationVoice`, fire `reveal` when it becomes visible (`onAppear`/`onScrollVisibilityChange`, using the MP thresholds 80pt from the top and 40pt from the bottom) and the gate is not showing. Pause on `scenePhase != .active`. Stop on leaving the chapter.
5. **Chapter music clip**: reclassify `chapter.audioURL` as music. Gate it by 背景音乐. While `storyVoice` is ducking, set its player volume to **0.3** (normal 1.0). Make the station voice guide follow 旁白.

---

### Item 3: corridorBeats walking sync (wave2 only; absent on master: `utils/walking-sync.js` does not exist there and `corridor` has 0 hits in master `pages/play/index.js`)

#### MP implementation

- Engine: `chengyinhub-xcx/utils/walking-sync.js:1-211`. There is no `pages/play/utils/walking-sync.js`. Tests: `chengyinhub-xcx/tests/unit/walking-sync-and-ux.test.js:17-134, 234-256`.
- **Beat schema after `parseCorridorBeats`** (walking-sync.js:46-81). The input may be an array or a JSON string. A beat with no text, no fallback and no audio is dropped.

| Field | Source keys | Default / rule |
|-------|-------------|----------------|
| `id` | `id` | `'beat_' + index` |
| `triggerType` | `triggerType` (upper-cased) | `LANDMARK`, `PROGRESS`, or `DWELL`; anything else → `LANDMARK` |
| `text` | `text` ‖ `subtitle` ‖ `content` ‖ `line` | trimmed |
| `fallbackText` | `fallbackText` ‖ `fallbackSubtitle` | |
| `audioUrl` | `audioUrl` ‖ `voice` | |
| `lat`, `lng` | `lat`, `lng` | numbers |
| `radiusM` | `radiusM` | **35** (if missing or ≤ 0) |
| `bearing` | `bearing` | degrees |
| `bearingTolerance` | `bearingTolerance` | **55** |
| `dwellSec` | `dwellSec` | **45** |
| `progressMin` | `progressMin` | **0.5** |
| `speaker`, `bgmCue` | `speaker`, `bgmCue` | strings; `bgmCue` is parsed but unused |

  - The backend whitelist (`chengyinhub-system/.../AdvancedGamePublicProjection.java:977-1030` `projectCorridorBeats`; `AdvancedGameRuntimeServiceImpl.java:3719-3758`) also passes `title`, `prompt`, `landmark`, `distanceMeters`, `distance`, `progress` and `triggerMeters`. The MP does not use these.
  - The backend validator caps the list at 32 beats (`ThemeRuntimeConfig.java:247-254`).
- **Server delivery**: `chengyinhub-admin/.../PlayNodeQueryApplication.java:855-860, 1271-1320`.
  - `journey_story_json.corridorBeats` is merged with the node templates' `advanced_config_json.corridorBeats`, de-duplicated by `id`, and media-signed (`audioUrl`, `voice`).
  - It is emitted as root `data.corridorBeats`, and also as `chapters[0].corridorBeats` when the first chapter is not `chapterLocked`.
- **Client beat source**: `_initWalkingSync(chap)` (index.js:4082-4101). Priority order:
  1. `chap.corridorBeats` ‖ `chap.corridor_beats`
  2. root `d.corridorBeats` (stored at index.js:5044, 5165)
  3. the first `nodes[i]` that has `corridorBeats` ‖ `corridor_beats` ‖ `advancedConfig.corridorBeats` ‖ `previewKit.corridorBeats`
  - It rebuilds only when the signature `[chap.id, len, firstId]` changes. Called from `openChapterFull` (:4231) and after loads (:5088, :5186).
- **Trigger logic**: `createWalkingSync().update(fix)` (walking-sync.js:138-187), fed by the foreground play-location handler (index.js:5976 → `_onWalkingLocation`, :4102-4132).
  - Inputs: lat/lng, heading (`loc.direction` ‖ `loc.heading`), and `progress = doneCount / max(1,total)`.
  - If the heading is missing or < 0 and the user has moved **≥ 6 m** since the last fix, the heading = the bearing of that movement.
  - Dwell anchor: resets when moved **> 12 m**. `dwellSec = (now - anchor.at)/1000`.
  - `LANDMARK`: haversine distance to (`lat`,`lng`) **≤ radiusM**.
  - `PROGRESS`: `progress ≥ progressMin`.
  - `DWELL`: `dwellSec ≥ dwellSec`.
  - Each beat fires **once** (a `fired` set). The first hit in array order is returned, at most one per fix.
  - Direction-safe line, `resolveBeatLine` (:83-90): if the heading is within `bearingTolerance` of `bearing` (or either is unknown), use `text ‖ fallbackText`. Otherwise use `fallbackText`; if there is none, strip direction words from `text` with the regex `/(?:在?你的?)?(?:左手边|右手边|左侧|右侧|左边|右边|左手|右手|正前方|前方|身后|背后)[，,、\s]*/g`, then strip leading punctuation.
- **Display** (index.js:4115-4122, wxml `index.wxml:2061-2064`, wxss `index.wxss:2269-2271`):
  - Caption card `.corridor-cue`: fixed position, `top: calc(contentTop px + 148rpx)`, left/right page gutter, elevated background, strong border, radius-lg, popover z-index.
  - Optional speaker line (caption size, weight 700, secondary colour, letter-spacing .06em) above the body text (line-height 1.5).
  - Auto-hides after **7000 ms**. Tap dismisses it (`dismissCorridorCue`). `aria-live="polite"`, aria-label **「关闭走廊字幕」**.
- **Audio**: plays only if `hit.audioUrl` is set and `narrationOn !== false` (旁白 switch).
  - `_duckBgm('corridor', true)` then `_narration().playClip({key:'corridor:'+id, url: secureOwnMedia(audioUrl), onEnd → _duckBgm('corridor', false)})`.
  - When the corridor beat is the only duck source, music goes to `normal × DUCK_RATIO 0.25` (theme 0.0625, station 0.0875; walking-sync.js:6, 112-116).
  - With other sources active, music uses `BGM_DUCKED`.
  - `walkingSync.ensureAudioPlaysInSilentMode(wx)` runs on page load (index.js:668).
- `timeOfDayOpener` (walking-sync.js:92-99; morning, noon, dusk and night lines) is exported and tested but **not used by any page**.

#### App implementation

- None. `grep -ri "corridor|walkingSync|beats|dwellSec|progressMin|bearingTolerance"` across App/ and Core/ finds only an unrelated merchant `Beat` (`Core/MerchantOperationsContracts.swift:545`).
- Decoding: `PlayNodesResult.CodingKeys` (`Core/PlayContracts.swift:342-348`) and `PlayChapter.CodingKeys` (`Core/PlayContracts.swift:239`) have no `corridorBeats`. `PlayExperienceDocument.init(from:)` (`Core/PlayExperienceContracts.swift:110-134`) holds the raw value but does not extract it.

#### Verdict: MISSING (Core decoding plus engine plus UI)

#### Fix spec (item 3)

1. **Core decoding**:
   - In `PlayExperienceDocument.init(from:)` (`Core/PlayExperienceContracts.swift:110`), add `public let corridorBeats: [CorridorBeat]`, parsed from `raw["corridorBeats"]`.
   - In `ChapterStoryDocument.init(raw:)` (`Core/ChapterStoryContracts.swift:19`), add `corridorBeats`, parsed from `raw["corridorBeats"]`.
   - Both should be lenient: malformed input gives `[]` and never fails the route.
2. **Core: new `Core/WalkingSync.swift`**, a 1:1 port of `utils/walking-sync.js`:
   - `CorridorBeat` with the fields and defaults in the table above
   - `haversineM`, `bearingDeg`, `angleDiffDeg`, `isBearingAligned` (default tolerance 55)
   - `resolveBeatLine` with the exact `DIR_PHRASE` regex
   - `WalkingSync.update(lat:lng:heading:accuracy:progress:now:) -> Hit?` with the 6 m heading fallback, the 12 m dwell anchor and the fire-once set
   - `duckVolume(normal, ducked)` with ratio 0.25
   - Port the unit tests from `tests/unit/walking-sync-and-ux.test.js:17-134, 234-256`.
3. **App wiring** in `PlayExperienceCoordinator` / `PlayExperienceView`:
   - Pick beats in priority order: chapter, then root, then node.
   - Rebuild on the signature `(chapterID, count, firstID)`.
   - Feed it from the existing foreground play location stream, the same fixes that drive arrival distance. This must be foreground only, the same as MP `foregroundOnly: true`.
   - Pass `progress = doneCount / max(1, total)`.
4. **App UI: `CorridorCueView` overlay** on the play page.
   - Speaker in caption bold secondary, text in body.
   - Auto-dismisses after 7 s, tap dismisses, VoiceOver label 「关闭走廊字幕」, and an `.accessibilityAddTraits(.updatesFrequently)` / announcement for the polite live region.
   - Audio only when 旁白 is on, through `StoryNarrationController.playClip(key: "corridor:\(id)")` from item 2.
   - Duck source `"corridor"`. Extend `PlayBackgroundMusic.duck` so that when the only active source is `"corridor"`, volume = normal × 0.25 (theme 0.0625, station 0.0875).

---

### Item 7: `[手写]` paragraph marker (present on master and wave2)

#### MP implementation

- `chengyinhub-xcx/pages/play/utils/story-font.js:16-40`. Regex **`HAND_MARK = /^\[手写\][ 　]?/`**: the marker at the start of a paragraph, optionally followed by one ASCII or full-width space.
  - `handPara(text)`: no marker → `{text, hand:false}`. Marker → `{text: rest.trim(), hand:true}`. **Marker only → `null`**, and the paragraph is dropped.
  - `handParas` splits on `/\r?\n+/`.
  - The marker is per paragraph, after splitting on newlines and trimming, so a multi-paragraph block can mix normal and handwritten paragraphs.
  - The same file is copied byte-for-byte to `pages/publish/utils/publish/story-font.js` (editor preview).
- Applied in:
  - `push()`, which covers text blocks, cap open/end, done-node `story`, arrival logs and the legacy `description` (index.js:4248)
  - line blocks (`cast-play.js:71`)
  - the chapter card / intro paragraphs (index.js:1947, 1957; rendered at index.wxml:987)
- Style:
  - `item.hand` gets class **`cy-story-note`** instead of `cy-story-hand` (index.wxml:259, :987).
  - `.cy-story-note { font-family: 'CyStoryHand', -apple-system, "PingFang SC", "Noto Sans SC", sans-serif; }` (`pages/play/index.wxss:1879`). The comment says: 「段首「[手写]」的信件 / 便条:不跟路线 storyFont,固定手写体」.
  - It is not overridden by `.story-font--song/kai/hei/bold`, which only re-style `.cy-story-hand` (:1937-1941).
  - `CyStoryHand` is Long Cang (SIL OFL 1.1), loaded with `wx.loadFontFace` from `storyFontUrl = 'https://chengyin-oss.oss-cn-shanghai.aliyuncs.com/static/fonts/longcang-v21.ttf'` (`utils/config.js:63`, about 5.15 MB). When the font fails to load, the system font is used.
  - Size and line-height are the same as body text (`.chfull__para` 34rpx / 1.95).
  - The literal `[手写]` is never shown.

#### App implementation

- None. There is no `手写` handling in App/ or Core/ (the only hit is an unrelated template name, `Core/TemplateAdditionalSamplePreview.swift:78`).
- `ChapterStoryProjection.paragraphs()`, `line` (`Core/ChapterStoryContracts.swift:185-199, 251-260`) and `openingLine`/`closingLine` (:14-18) pass the text through as is. **The reader sees the literal `[手写]`.**
- The app has no story or handwriting font and no route `storyFont`.

#### Verdict: MISSING (Core projection gap plus a missing App style)

#### Fix spec (item 7)

1. **Core**: add `static func handPara(_ s: String) -> (text: String, hand: Bool)?` to `ChapterStoryProjection`, using the regex `^\[手写\][ 　]?`. Marker only → nil (drop the paragraph).
   - Apply it in `paragraphs()` per trimmed paragraph, before `fill()`, the same order as the MP (handPara, then vars).
   - Apply it in the `line` case to the trimmed content.
   - Apply it in cap paragraphs (after the item 1 cap fix).
   - Carry the flag on the segment: add `public var hand: Bool = false` to `ChapterStorySegment`. A flag is simpler than new `Content` cases, because `.text` and `.line` both need it.
2. **App views**: `NR2NarrationText` (`App/NativeR2/Story/NR2StoryReaderParts.swift:36`), the `.text` legacy branch (`App/ChapterStoryView.swift:467`), `ChapterStoryLineView` (`App/CastViews.swift:62`) and `NR2RoleLineRow` all take `hand: Bool`.
   - When true, use `Font.custom("LongCang-Regular", size: <body size>, relativeTo: .body)`, falling back to the body font if the font is not registered.
   - Either bundle Long Cang (OFL; keep the attribution) or download it once from the same `storyFontUrl` and register it with `CTFontManagerRegisterGraphicsFont`. Do not show the marker in either case.
   - Keep the same size and line spacing as body text.

---

### Core decoding gaps

| Gap | Struct / function | Fix |
|-----|-------------------|-----|
| Block `voice` (text / cap / line) | Not dropped at decode: `ChapterStoryDocument.blocks` keeps the raw `PlayWireValue` (`Core/ChapterStoryContracts.swift:26-30`). Dropped in **`ChapterStoryProjection.segments`** (:171-309), and `ChapterStorySegment` (:69-75) has no field for it. | Add `narrationVoice`/`voiceKey` to the segment and fill them in the projection. |
| `cap` blocks | `ChapterStoryProjection.segments` :281 `break`. `ChapterStoryDocument.capLine` keeps only the last cap and does no vars / 手写 / voice. | Put caps in the flow (item 1 spec). |
| `[手写]` | `ChapterStoryProjection.paragraphs` / `line` case. | Add `handPara` and a `hand` flag. |
| `corridorBeats` | Never decoded: `PlayNodesResult` (`Core/PlayContracts.swift:312-374`, CodingKeys :342-348), `PlayChapter` (`Core/PlayContracts.swift:227-251`, CodingKeys :239), `PlayExperienceDocument.init(from:)` (`Core/PlayExperienceContracts.swift:110-134`), `ChapterStoryDocument.init(raw:)` (`Core/ChapterStoryContracts.swift:19-31`). | Decode leniently (item 3 spec). |
| Sound prefs | `PlatformNarrationAutoplayPreference` / `PlatformBGMPreference` (`Core/ChapterStoryContracts.swift:101-120`) use the legacy global keys `play.narrationOn` / `play.bgmOn`, not `play.voiceOn.<member>` / `play.musicOn.<member>`. | Port `sound-prefs.js` (item 2 spec). |

---

## Parity audit — items 4, 5, 6 (MP wave2 vs SwiftUI app)

MP root = `chengyinhub-xcx` (feature/wave2-integrated-1130). Older master = `chengyinhub-xcx`.
Backend = `chengyinhub-{system,admin}`. App = `chein-app`.

**Wave2-only (not on master):** `mistakeCooldownSec` (all paths), `hintChallenge` / charge orb, `remoteFallbackImage`.
On master, `play-help-panel.js:193` still shows a confirm for free rows: `'本次免费查看'`. The app copies that master behaviour.
**Already on master:** the `qa.table` evidence table, compass, photoCheck and branch.

---

### 4. mistakeCooldownSec cooldown bar + hintChallenge shake / tap-to-charge

#### 4a. MP behaviour — cooldown

**Server projection**
- Each kit segment and the `playKit` root get `mistakeCooldownSec`, clamped to **0..15**:
  - `AdvancedGameRuntimeServiceImpl.java:3658-3663` (`putExperienceMetadata`)
  - called per kit at `:2914` blindTaste, `:3212` qa, `:3271` sort, `:3300` match, `:3329` classify, `:3338` barter, `:3397` mixer, `:3619` hangman, `:3653` kit root
- Public projection does the same: `AdvancedGamePublicProjection.java:907-912`.
- The save validator rejects values outside 0..15 (`AdvancedGameConfigValidator.java:471-476`) with `"<label> mistakeCooldownSec 须为 0 至 15 的整数"`.
- Legacy node view `/api/play/nodes`, `PlayNodeQueryApplication.java:1208-1247`, reads in this order:
  1. root `advanced_config_json.mistakeCooldownSec`
  2. otherwise the first *enabled* section in `qa, sort, match, classify, barter, mixer, hangman, blindTaste` (`:1203-1205`)
  3. clamps to 0..15
- Enforcement is client-side only. The server never rejects a submit during the cooldown.

**Client resolve**
- `pages/play/utils/playkit-view.js:138-146` `cooldownOf(seg, view)` reads `seg.mistakeCooldownSec`, then `view.playKit.mistakeCooldownSec`, then `view.mistakeCooldownSec`, else 0.
- `Number`, then `>0 ? min(30, floor(n)) : 0`.
- Wired into kits at `:168` (blindTaste), `:613` (hangman), `:666` (qa), `:849` (sort), `:869` (barter), `:905` (mixer), `:917` (match), `:928` (classify).

**Timer**
- `pages/playkit/utils/mistake-cooldown.js:23-44` `startCooldown`:
  - light haptic
  - `total = clamp(0..30, floor(sec))`
  - `cooldownLeft = total`, `cooldownPct = 100`
  - a 1 s interval decrements: `pct = round(left/total*100)`; at 0 it clears
- It is cleared on a correct answer, on hide and on detach.
- qa has an identical inline copy: `playkit-qa/index.js:30-45`.

**Trigger:** a server-judged wrong answer while the kit is not finished or exhausted. Submit is blocked while `cooldownLeft > 0`.

**UI**
- Red notice box `.pk-cd`, then text, then a 6rpx bar `.pk-cd__bar` / `.pk-cd__fill` with `transform: scaleX(pct/100)` and a 1 s linear transition.
- Styles: `pages/playkit/style/play-surface.wxss:154-158`. Colours: bg `rgba(255,92,92,.12)`, border `rgba(255,92,92,.28)`, text `#FFD2D2`, track `rgba(255,255,255,.14)`, fill `#FF7676`.
- Notice copy (verbatim):
  - sort, match, classify, barter, mixer, hangman: `线索核对冷却中，{N} 秒后可再次提交`
  - qa, blindTaste: `线索核对冷却中，{N} 秒后可再次作答`
- CTA while cooling down:
  - sort, match, classify: `{N} 秒后重试`; aria `冷却中 {N} 秒`
  - barter, mixer, hangman, blindTaste: `{N}s 后可重试`; aria `{N} 秒后可提交` (blindTaste: `{N} 秒后可确认`)
  - qa: the CTA is disabled; aria `冷却中 {N} 秒`

**Legacy gamePlay (non-kit station, vm 1/3)**
- `pages/play/index.js:7619-7626`: after `r.data.answerWrong` it calls `_startPlayCooldown(cooldownSecondsFor({mistakeCooldownSec: g.mistakeCooldownSec, difficulty: g.difficulty, enabled: g.mistakeCooldownSec !== 0}))`.
- `pages/play/utils/mistake-cooldown.js:3-14` `cooldownSecondsFor`:
  - an explicit value ≥0 gives `min(30, floor)`
  - `enabled === false` gives 0
  - an empty difficulty gives 3 when `enabled === true`
  - `light | easy | 1 | 轻松` gives **3**
  - `movie | hardcore | medium | hard | 2 | 3 | 电影 | 深度` gives **8**
  - anything else gives 3 when `enabled === true`
- **Result: a legacy station gets a 3 s or 8 s cooldown by default unless the author sets `mistakeCooldownSec: 0`.**
- Timer: `index.js:4133-4151`. Gate: `index.js:7554`.
- UI, `index.wxml:1374-1377`: `线索核对冷却中，{N} 秒后可再次提交` plus a bar. CTA at `:1408`: `{N} 秒后重试`.
- Node fields come from `index.js:5307` (`n.mistakeCooldownSec ?? advancedConfig.mistakeCooldownSec`) and `:7142`.

#### 4b. MP behaviour — hintChallenge (charge ritual)

- It is **not per kit**. It lives in the hint-ladder panel (`/api/play/help`), which shows on any kit: `index.wxml:44` `helpHere.on`. It also shows on the legacy gamePlay `提示` link (`index.wxml:1393`).
- Server: `PlayHelpApplication.java:107-112` adds a root `hintChallenge`. `PlayHelpUsagePolicy.withHintChallenge` (`:168-180`) copies it onto every usable, free, non-SKIP layer. The whitelist projection is in `AdvancedGamePublicProjection.projectHintChallenge` (`:1033-`):
  - `enabled:false` gives null
  - `kind` falls back to `type`
  - `target` falls back to `count`
  - `targetTaps` is derived
  - `prompt` is kept
- The per-kit `hintChallenge` is also projected onto segments and the kit root (`AdvancedGameRuntimeServiceImpl.java:3664-3694`). The MP picks it up in `playkit-view.js:583-588` (seg, then playKit, then view) as a fallback.
- Validator, `AdvancedGameConfigValidator.java:485-516`: object; `enabled` bool; `kind` matches GAME_ID; `target` and `targetTaps` 0..10000; `prompt` ≤200 characters.
- Client, `pages/play/utils/play-help-panel.js`:
  - `project()` `:41-73` keeps `rootChallenge` and `row.hintChallenge = layer.hintChallenge || rootChallenge`.
  - `tapHelpRow` `:261-281`: a **free** row with `row.hintChallenge` **or** `data-charge==='1'` starts the charge. `play-help.wxml:12` sets `data-charge='1'` for every free row. **So every free row charges on wave2, configured or not.** The old confirm modal is gone.
  - A cost row keeps the modal: title `row.label`, content `查看将消耗 {cost} 积分`, confirmText `查看`.
  - `_startHintCharge` `:204-237`:
    - challenge source: row, then panel root, then kit (`playKit.kit.hintChallenge`), then `advancedPlay.node.advancedConfig.hintChallenge`
    - `targetTaps = target ?? targetTaps`; `>0 ? min(12, floor) : 6`
    - `prompt = challenge.prompt || '摇一摇手机或轻点光球 ' + targetTaps + ' 次充能'`
    - accelerometer `interval:'ui'`; shake when `sqrt(x²+y²+z²) >= 1.85` g and at least 260 ms since the last one
    - each shake counts as one tap
  - `tapHintChargeOrb` `:238-256`: `progress = min(100, round(taps/target*100))`. Each tap calls `vibrateShort` (light, or medium at 100). At 100 it stops the sensor and calls `_helpUse(row)` directly, with no confirm.
  - `cancelHintCharge` / `closeHelpPanel` stop the sensor (`:187-203`, `:257-260`).
  - UI, `play-help.wxml:27-35`:
    - header `充能解锁提示 · {label}`
    - orb that scales `0.35 + 0.65*p/100` with `{p}%` inside
    - aria `轻点信号球充能，当前进度 {p}%`
    - subline `{prompt}`, default `摇一摇手机或轻点光球 6 次充能`
    - cancel `取消`, aria `取消充能`
- `utils/play-shake.js` (|a|-sum > 26/9.80665 g, 900 ms gap, shared hub) serves coin, dice, ballshake and spin-card only. It is **not** used by hintChallenge.

#### 4c. Per-kit table

| Kit | MP cooldown (wave2) | MP hintChallenge | App renders kit? | App cooldown | App hintChallenge/charge |
|---|---|---|---|---|---|
| qa | YES: `playkit-qa/index.js:217,669`; wxml `:155-158` (作答) | YES (help panel, kit-agnostic) | YES: `App/PlayKitScreen.swift:218` → `PlayKitQuestionForms.swift:4 qaForm` | **MISSING** | **MISSING** |
| sort | YES: `playkit-sort/index.js:98`; wxml `:28-36` | YES | YES: `PlayKitScreen.swift:249` → `PlayKitReasoningForms.swift:4` | **MISSING** | **MISSING** |
| match | YES: `playkit-match/index.js:119`; wxml `:42-50` | YES | YES (reasoningForm) | **MISSING** | **MISSING** |
| classify | YES: `playkit-classify/index.js:94`; wxml `:38-46` | YES | YES (reasoningForm) | **MISSING** | **MISSING** |
| barter | YES: `playkit-barter/index.js:100`; wxml `:46-54` | YES | **NO**: no `PlayKitScreenKind.barter` (`Core/PlayKitScreenContracts.swift:5-11`), no action (`Core/PlayAdvancedRuntime.swift:48-68`), `game.barter` not declared (`Core/PlayContentCompatibility.swift:110-112`), so the server 409s the run | n/a | n/a |
| mixer | YES: `playkit-mixer/index.js:146`; wxml `:33-57` | YES | **NO** (same as barter) | n/a | n/a |
| hangman | YES: `playkit-hangman/index.js:169,204`; wxml `:54-65` | YES | YES: `App/PlayAdvancedView.swift:215` → `PlayKitQuestoViews.swift:12 PlayKitHangmanView` | **MISSING** | **MISSING** |
| blindTaste | YES: `playkit-blindtaste/index.js:68`; wxml `:36-57` (作答) | YES | YES: `PlayKitScreen.swift:254` → `PlayKitLegacyViews.swift:35 blindTasteBody` | **MISSING** | **MISSING** |
| legacy gamePlay (vm 1/3) | YES, **default 3/8 s** | YES (panel) | YES (PlayExperienceView) | **MISSING** | **MISSING** |

The app has no matches for `mistakeCooldownSec`, `hintChallenge`, `冷却` or `充能` anywhere in App/ or Core/.
`CMMotionManager` exists only in `App/PlayKitNativeSensorProvider.swift`, `App/PlayNativeDeviceProvider.swift`, `App/DesignSystem/CYTilt.swift` and `CYOnboardingLight.swift`. None of these is wired to hints.

#### 4d. Core vs App gap

- **Advanced kits — Core keeps the field.** `PlayAdvancedState.playKit` holds the raw `PlayWireValue` (`Core/PlayAdvancedRuntime.swift:31`). `PlayKitScreenProjection.segment` is raw (`Core/PlayKitScreenContracts.swift:33-35`). So `segment["mistakeCooldownSec"]` and `state.playKit["mistakeCooldownSec"]` are readable.
  - Root `view.mistakeCooldownSec` and `view.hintChallenge` are **not** kept. `PlayAdvancedState.init` (`:20-36`) copies only named keys. This is minor: the server puts these on the segment and the playKit root, not the view root.
  - A typed helper is missing. **Fix (Core):** add `PlayKitMistakeCooldown.seconds(segment:playKit:) -> Int` in `Core/PlayKitScreenContracts.swift`, matching `cooldownOf`: seg → playKit → 0; `Int`, `>0 ? min(30, floor) : 0`. Add a small `PlayKitCooldownClock` value type (total, left, pct; `pct = round(left/total*100)`; tick 1 s).
- **Legacy node — Core drops the field.** `PlayNodeExtras` (`Core/PlayExperienceContracts.swift:136-166`, `init(raw:)` `:157-166`) does not read `mistakeCooldownSec` or `remoteFallbackImage`. `PlayNode` CodingKeys (`Core/PlayContracts.swift:106-113`) has `difficulty` and `advancedConfigJson` but not these two fields.
  - **Fix (Core):** add `public let mistakeCooldownSec: Int?` (`raw["mistakeCooldownSec"].tolerantInteger`, clamp 0...15) and `public let remoteFallbackImage: String?` (trimmed, non-empty) to `PlayNodeExtras`.
  - Add `PlayMistakeCooldown.seconds(explicit: Int?, difficulty: String?, enabled: Bool) -> Int`, porting `cooldownSecondsFor` exactly: explicit ≥0 gives `min(30, n)`; `enabled == false` gives 0; empty difficulty gives 3; light/easy/1/轻松 gives 3; movie/hardcore/medium/hard/2/3/contains 电影/深度 gives 8; else 3. Call it with `enabled = explicit != 0`.
  - MP fallback order: node `mistakeCooldownSec`, then `advancedConfigJson.mistakeCooldownSec`.
- **hintChallenge — Core drops the field.**
  - `PlayHelpProjection.project` (`Core/PlayHelpLadder.swift:139-175`) never reads `view["hintChallenge"]` or `layer["hintChallenge"]`.
  - `PlayHelpRow` (`:92-124`) has no such field.
  - `needsConfirmation` (`:122`) returns true for `.free`, so free rows confirm with `playHelp.confirm.free` = `本次免费查看`. That is master behaviour.
  - **Fix (Core):** add `public struct PlayHintChallenge: Equatable { targetTaps: Int /* min(12, floor(target ?? targetTaps)) if >0 else 6 */; prompt: String? }`. Add `hintChallenge: PlayHintChallenge?` to `PlayHelpRow`, filled from `layer.hintChallenge ?? view.hintChallenge`, plus `PlayHelpProjection.hintChallenge` (root). Add `var needsCharge: Bool { !pending && state == .free }`. Wave2 charges every free row; the default target is 6.
  - Charge state machine (Core, testable): `taps`, `target`, `progress = min(100, round(taps*100/target))`, and `ingestAcceleration(x,y,z,t)` that counts a tap when `sqrt(x²+y²+z²) >= 1.85` g and `t - last >= 0.26 s`.
  - App views (`App/PlayHelpLadderPanel.swift:308-312 tap(_:)`, `App/NativeR2/Games/NativeGameHintSheet.swift:229`) are read-only for this audit. A follow-up needs them to show the orb (`充能解锁提示 · {label}`, `{p}%`, prompt default `摇一摇手机或轻点光球 {N} 次充能`, `取消`). It should use the existing `CMMotionManager` provider at a UI update rate and call `model.use(level)` at 100 % with no confirm. Haptic: light per tap, medium at completion.

---

### 5. Hint ladder: hint1 / hint2 / hintLadder

#### MP precedence
1. **Server ladder first.** `loadHelpLadder()` (`play-help-panel.js:159-174`) calls `GET /api/play/help?runId&nodeId`.
   - With `enabled:true` the panel is used and the legacy entries are switched off: `setData({canHint:false, canReveal:false})` at `:171`.
   - On failure or `enabled:false` the legacy entries stay.
   - The dock uses the same order: `index.js:4061-4065` `onDockHint`: panel, then `useHint`, then toast `当前关卡暂无提示`.
2. **Publish-time backfill** (`PublishedHelpDefaults.java:41-95`). City-orienteering themes (`product_type=1`) with judged nodes (vm 1/2/3, or qa/hangman/... enabled) are covered.
   - With no ladder, one is built: `hint1` → L1 TEXT, `hint2` → L2 TEXT, answer present → L3 ANSWER, then L4 SKIP. All `cost:{points:0}`.
   - An existing ladder gets ANSWER (if missing) before SKIP, and SKIP last.
   - So hint1/hint2 usually reach the player through the ladder.
3. **Ladder rows** (`play-help-panel.js:41-73`):
   - Rows keep author order.
   - `SKIP` becomes its own bottom row.
   - Renderable types: `TEXT IMAGE LETTER DIGIT ANSWER POOL_TRIM` with labels `文字提示 / 图片提示 / 首字 / 一个数字 / 答案 / 去掉干扰字`; skip is `跳过，继续剧情`.
   - States and their action text:
     - review: `重看`
     - gated: `需先看上一层` (previous non-skip layer not unlocked)
     - free: `免费` (`free===true` or `costPoints===0`)
     - cost: `{n} 积分`
     - unavailable: `暂不可用`
   - Free counter `本局剩余免费 {n} 次` only when `remainingFreeUses` is a non-negative integer.
   - Skip confirm: title `跳过这一关`, content `这一关记 0 分`, confirm `跳过` (red).
   - Errors: `积分不足，本层未解锁`, `结果待确认`, `本层暂不可用`.
   - **No time-based or mistake-count unlock rules exist** in the MP or in the Java code. Unlocking is sequential (gated) plus free/cost plus the run-wide `hintFreeUsesPerRun`.
4. **Legacy (no ladder)**, `index.js:7138-7157`, `7663-7770`:
   - **Plain hint1/hint2** (not locked, not puzzle-scoring):
     - `canHint = !!(hint1||hint2)`
     - button `看提示（{shown||1}/{count}）`, shown at `index.wxml:1394`
     - reveals `[hint1, hint2].filter(Boolean)` locally, one at a time (hint2-only works)
   - **hintLocked:**
     - label `{hintCost}积分`
     - modal title `解锁提示`, content `解锁本节点提示需 {cost} 积分，确认解锁？`, buttons `解锁` / `再想想`
     - `POST /api/play/hint/unlock`, then shows the first hint at once
   - **puzzleScoring (mode 1):**
     - `POST /api/play/puzzle/hint {level}`
     - label `puzzleHintLabel(used,count)` = `{next}/{total} · −{cost} 分`, where caps 100→70→40 give −30 per hint (`puzzle-hint-label.js:7-20`)
     - `canReveal` once all hints are used
   - **Reveal** `实在解不出，揭示答案` (`index.wxml:1395`) appears when `canReveal && !helpPanel.enabled`. `canReveal` also turns on after **2 server-judged wrong answers** when `reveal || puzzleScoring` (`index.js:7629`).

#### App
- Ladder: `Core/PlayHelpLadder.swift:139-175` matches MP `project()`: same states, gating, SKIP handling and `remainingFreeUses`. Precedence matches: `App/PlayExperienceView.swift:1723` shows legacy only when `!helpEnabled`. **SAME**, with these exceptions:
  - free rows ask for a confirm (master copy `本次免费查看`); wave2 uses the charge instead (see 4)
  - `POOL_TRIM` is hidden unless `poolTrimEnabled` (`:151-154`); the MP always renders it
  - `hintChallenge` is dropped
- Legacy: `App/PlayExperienceView.swift:1723-1724` shows `legacyHintSection` **only if `hintLocked == true || puzzleScoring == true`**.
  - **MISSING:** plain hint1/hint2 progressive reveal (`看提示（n/total）`). Core already decodes `hint1`/`hint2` (`Core/PlayExperienceContracts.swift:138-139,159`), so this is an App-view-only gap.
  - **DIFFERENT:** the puzzle-scoring label is `看提示（%lld/2）` with a hard-coded `/2` (`PlayExperienceView.swift:1920,1933`; xcstrings `playx.hints.requestLevel`). The MP uses `{next}/{hintCount} · −{cost} 分`.
  - **DIFFERENT:** the hintLocked button reads `获取提示` with a `所需积分` row. The MP label is `{cost}积分`, the modal says `解锁本节点提示需 {cost} 积分，确认解锁？`, and the buttons are `解锁` / `再想想`.
  - **DIFFERENT:** reveal `揭晓答案` is always visible under puzzleScoring (`:1939-1947`). The MP shows `实在解不出，揭示答案` only after all hints are used or after 2 wrong answers.
  - `Core/PlayExperienceService.swift:170` guards `level in 1...2`. That is fine for the server's two levels.
- Authoring (Core): `TemplateHintLadderAuthoring.swift:21` handles root keys `hintLadder` and `hintFreeUsesPerRun`. `ContentContractV1.validateDocument` (`:319-346`) does not validate `mistakeCooldownSec`, `hintChallenge` or `remoteFallbackImage`.
  - The server validator enforces 0..15, the object shape, and https/≤512 respectively. Optionally mirror these in Core with the server's Chinese messages: `mistakeCooldownSec 须为 0 至 15 的整数`, `hintChallenge 必须是对象`, `hintChallenge.target 须为 0 至 10000 的数字`, `hintChallenge.prompt 不能超过 200 字`, `兜底图地址必须是 https 链接或站内路径`.

---

### 6. Compass / photoCheck / branch / qa.table / remoteFallbackImage

#### Compass — mostly SAME
- MP kit fields, `playkit-view.js:1002-1013`:
  - `kicker`, `bearing` (→ component `target`), `tolerance||15`, `holdSeconds||3`, `hint`, `done`
  - `canSkip` / `skipped` (server only)
  - `attemptId` and `rewardCeiling` via `sensor-contract.kitFields`
- MP component (`playkit-compass/index.js`):
  - EMA smoothing α 0.35 with a 45° snap
  - first-frame timeout 3 s, frame gap 500 ms, drift fallback 20 s, then `readfail`
  - turn copy `往右转 N°` / `往左转 N°`
  - authored `hint` box `提示 {hint}` (`index.wxml:40`)
  - submit `{bearing}` plus `attemptId` when present (`sensor-contract.withAttempt`)
- App: `Core/PlayKitAdditionalSensorMachines.swift:40-113` `PlayKitCompassRun` (same tolerance/hold defaults, continuous needle, low accuracy), `App/PlayKitSensorChallengeView.swift`, action `SUBMIT_COMPASS` plus report/skip (`Core/PlayAdvancedRuntime.swift:51,95-117`). Gaps:
  - **DIFFERENT (App):** the kicker is the static `playkit.compass.kicker` (`PlayKitSensorChallengeView.swift:125`). The author's `seg.kicker` and `seg.hint` are not shown.
  - **DIFFERENT (Core):** `PlayKitInputContract` compass requires `keys == ["bearing"]` (`Core/PlayKitScreenContracts.swift:411`), so `attemptId` cannot be sent.
    - Fix: allow an optional `attemptId` (positive safe integer, from `segment["attemptId"]`), as in MP `withAttempt`.
  - No EMA smoothing (cosmetic).

#### photoCheck — SAME (minor gaps)
- MP: `buildPhotoCheck` (`playkit-view.js:326-370`) passes title, shotNote, maxTries, fallback `retake`, tries, passed, flagged, degraded, lastReason, lastUrl, photoVerified, rewardCeiling, frameUrl/frameOpacity (default 40), mode (`''` / `CARD` / `RECORD`), cardTitle, cardStyle `foil`.
- App: `App/PlayKitPersonalForms.swift:178-197` covers shotNote, frameUrl, lastUrl, retry plus lastReason, the remaining counter, flagged, CARD mode and RECORD mode (`Core/PlayExperienceContracts.swift:173-190`, `PlayKitScreenContracts.swift:350-360`).
- **Minor MISSING (App):** the `photoVerified` note `照片已核验` and the `XP_BADGE_ONLY` note `本机成绩：只记探索值与徽章，不发券或积分` on this form (MP `sensor-contract.js`). Core keeps them raw, so this is view-only.

#### Branch — SAME (core flow)
- MP: `playkit-view.js:703-717` uses `currentStep.{title, body, options[{id,label}], terminal}`, `limitSeconds` from `deadlineAt`, the R5 feedback branch, and `faceDownRitual`.
- App: `App/PlayKitQuestionForms.swift:49-63` covers title, body, options → `CHOOSE {optionId}`, ended, and the waiting state.
- Gaps:
  - no `faceDownRitual` (no match in the app)
  - no branch countdown, because `PlayAdvancedState.remainingSeconds` deliberately returns nil (`Core/PlayAdvancedRuntime.swift:39-42`)

#### qa.table evidence table — MISSING (exists on master and wave2)
- Server: `QaEvidenceTableSupport.java`.
  - Shape: `qa.table = {columns[2..5] (≤12 chars), rows[2..12]{id, cells[]} (cells ≤24)}`, `qa.rules[0..6]{k(≤3), t(≤30)}`.
  - PICK and single-select only. Options map 1:1 to rows by id, in order (2..12 options).
  - A wrong answer writes `lastRule` (1-based).
  - Capability key `qa.table` (`ContentCapabilityRequirements.java:165`). **A client that does not declare it gets 409 before start.**
  - Runtime projection: `AdvancedGameRuntimeServiceImpl.java:3173-3179`.
- MP: `playkit-view.js:631-634` passes table, rules and lastRule (PICK only). `playkit-qa/index.js:49-72` `tableSpec` draws the table only when ≥2 columns, ≥2 rows, rows == options and ids match in order; otherwise it falls back to plain options.
  - Strikes are kept per (sessionId, nodeId) in a module map, capped at 40.
  - `_paintTable` `:336-364`: the wrong row gets `is-wrong`; the rule hot = `lastRule`, and the hot rule opens automatically.
  - `onStrike`: tapping a row toggles the strike; striking the selected row unselects it. `onRestoreAll`. `onRule` expands or collapses.
  - Copy (`index.wxml:63-100`):
    - header column `选`
    - cue `点行划掉 · 点右侧圆圈选中`
    - `全部恢复`
    - row aria `{col：cell，…}，点一下划掉` / `，已划掉，点一下恢复`
    - rule aria `规则 {k}：{t}` + `，没对上`
    - radio aria `选这一行：{label}`
- App:
  - no table rendering (`qaForm`, `PlayKitQuestionForms.swift:4`)
  - `PlayClientCapabilities.features = ["hangman.pool","qa.letterPool","role.views"]` (`Core/PlayContentCompatibility.swift:104-105`) correctly leaves out `qa.table`, so such runs are **refused (fail-closed)**, not rendered wrong
  - **Core bug blocking a future fix:** `ContentContractV1.validateQA` (`Core/ContentContractV1.swift:459-460`) rejects PICK with options outside `2...4` (`选项数量不合法`), but a table allows 2..12. Fix: when `qa.table` is an object, allow `2...12` and require `options.count == table.rows.count`, ids in the same order, columns 2..5, rules ≤6, and `multi != true`. Messages to copy from the server: `证据表须为 2 至 5 列`, `带证据表的问答只能单选`, `规则只能和证据表一起使用`, `证据表只能用于选项问答`.
  - Runtime segment data is kept raw (`segment["table"]`, `["rules"]`, `["lastRule"]`). Add Core `PlayQaEvidenceTable(segment:options:)`, mirroring `tableSpec`, plus an in-memory strike store keyed by `[sessionID, nodeID]` with cap 40. Only after the App view exists, add `"qa.table"` to `features`.

#### remoteFallbackImage — MISSING (wave2 only)
- Server:
  - Validator (`AdvancedGameConfigValidator.java:479-481`): https or site-relative path, ≤512 characters, on the root or any of the 8 sections.
  - Runtime per segment and playKit root: `AdvancedGameRuntimeServiceImpl.java:3696-3697` (signed `playMediaUrl`).
  - Node view: `PlayNodeQueryApplication.java:1225-1226,1254-1270` reads the root, then the first enabled section.
- MP:
  - (a) Kits qa and hangman: `referenceUrl = seg.referenceImage || seg.remoteFallbackImage || playKit.remoteFallbackImage || view.remoteFallbackImage` (`playkit-view.js:148-154`, `playkit-questo.js:52-57`). Link copy `看不清？查看资料图` (`playkit-qa/index.wxml:21`, `playkit-hangman/index.wxml:14`).
  - (b) Legacy gamePlay: `index.wxml:1396` shows when `game.remoteFallbackImage || game.qImg || game.photo`, with copy `现场被围挡/找不到？查看实景参考图继续` (aria `现场被围挡或找不到，查看实景参考图继续`). `openRemoteFallback` (`index.js:4066-4074`) uses `wx.previewImage`. The node value is `secureOwnMedia(n.remoteFallbackImage || n.referenceImage || advancedConfig.remoteFallbackImage)` (`index.js:5308`).
- App:
  - **Core drops the field (kits):** `PlayKitReferenceImage.keys = ["referenceImage","referenceImageUrl"]` (`Core/PlayKitScreenContracts.swift:501-508`).
    - Fix: change `source(in:)` to `source(in segment:, playKit: PlayWireValue = .null)` with the order `referenceImage`, `referenceImageUrl`, `segment.remoteFallbackImage`, `playKit.remoteFallbackImage`. Callers `App/PlayKitScreen.swift:179` and `PlayKitQuestoViews.swift:55` would pass `state.playKit`; the existing one-arg overload already covers the segment-level key.
  - **Core drops the field (legacy node):** `PlayNodeExtras` has no `remoteFallbackImage` (`Core/PlayExperienceContracts.swift:136-166`). Add it, with the fallback `remoteFallbackImage`, then `referenceImage`, then `PlayNode.advancedConfigJson.remoteFallbackImage`.
  - App view (follow-up): a link `现场被围挡/找不到？查看实景参考图继续` on the legacy task card that opens a full-screen image. MP order: `remoteFallbackImage`, then `questionImg`, then the node `photo`.

---

## Parity audit: items 8 to 11 (MP wave2 compared with the iOS app)

MP = `chengyinhub-xcx` (branch feature/wave2-integrated-1130). Master = `chengyinhub-xcx`.
BE = `chengyinhub-*`. App = `chein-app`.
This was a read-only audit. No files were edited in either repo.

---

### HEADLINE (P0): the app never receives `look_json` on the play screen

- BE `chengyinhub-admin/.../web/service/play/PlayNodeQueryApplication.java:819` sends the topic look as **`data.put("look", cmsTopicMapper.selectLookJsonById(tId))`**. The value is the raw `cms_topic.look_json` string. Master does the same (`.../PlayNodeQueryApplication.java:813`). `ApiTopicController.java:1149` also uses the key `look`.
- MP reads `d.look`: `pages/play/index.js:5027` (`that._applyLook(d.look)`) and `:5166`. Then `pages/play/utils/play-look.js:33-41` runs `normalizeLook`.
- App `Core/PlayContracts.swift:364` declares `case lookJSON = "look_json"`, and `:390` calls `PlayThemeLookTokens.read(c, .lookJSON)`. **No server payload has this key.** So `themeFacts.look` is always nil. `App/CloudB3Production.swift:21` then produces `CYThemeLook == nil`, and every themed route renders the legacy look.
- **Fix (Core, safe):** in `PlayNodesResult.CodingKeys`, add `case look` and keep `lookJSON = "look_json"` as a fallback. Read it as `PlayThemeLookTokens.read(c, .look) ?? PlayThemeLookTokens.read(c, .lookJSON)`. `read` already accepts a JSON string or an object (`Core/CloudB3Readers.swift:70-79`). Also fix the doc comments at `PlayContracts.swift:342` and `CloudB3Readers.swift:45`. Add a decode test that uses `"look":"{\"style\":\"CYBER\",\"palette\":\"RED\"}"`.

---

### Item 8: look_json styles, tokens, map style and font

#### 8a. Style and palette token table: **DIFFERENT** (5 of 20 combinations)
MP source: `pages/play/look-tokens.wxss:18-46` (JS mirror at `pages/play/utils/look-colors.js:4-9`). Master is identical, so this is not specific to wave2.
App source: `App/DesignSystem/CYThemeLook.swift:80-103` (`CYThemeLook.table`). This file is in App/DesignSystem, which is NOT on the read-only list.

I diffed the two tables programmatically. Every other combination matches exactly, including `legacyColors` (MP `LEGACY` `#F1C94B/#F5F5F2/#1F1F21`) and the neon overrides.

| style × palette | MP file:line | App line | token: MP → App |
|---|---|---|---|
| STARDUST × BLUE | look-tokens.wxss:20 | CYThemeLook.swift:83 | bg `#0E1914`←0E1A33, ink `#F2F4EF`←F5F8FF, mute/b `#A6B4AB`←A9BBE0, a `#DCE8D2`←CFE0FF, card `#202B26`←202C43, pop `#2D3732`←2E3950, ctl `#37413C`←384258, dim `#B5C1B9`←B4BAC6 |
| PAPER × BLUE | :26 | :88 | bg `#1A2620`←1C2A44, ink `#EEEBDF`←EEF0EA, mute/b `#A9B3A6`←A2ADBF, card `#2B362F`←2D3A51, pop `#37413A`←39465B, ctl `#404A43`←424E62, dim `#B7BEB1`←B3B9BC (a `#E8C66A` same) |
| PAPER × YELLOW | :28 | :90 | mute/b `#5F5544`←7D715C |
| PAPER × WHITE | :29 | :91 | mute/b `#66615A`←7A756C |
| SURVIVAL × BLUE | :32 | :93 | bg `#111A14`←0B1626, ink `#EAF0E6`←EAF3FB, mute/b `#95A392`←8FA6BD, card `#232B25`←1D2837, pop `#2F3831`←2A3544, ctl `#38413A`←333E4C, dim `#A6B2A3`←ACB5BF (a `#FFB35C` same) |
| CYBER × BLUE | :40 | :98 | bg `#06120D`←06101C, ink `#E4F4EA`←E2F1FF, mute `#7FA08E`←7E93AC, card `#18241F`←18222E, pop `#25312B`←25303C, ctl `#2E3B35`←2E3945, dim `#93B1A0`←A4B2BF (a `#2DE2E6` / b `#FF3B6B` same) |

Why they differ: on 2026-11-24 the owner said "不用蓝,BLUE 槽改松绿" (wxss comments on lines 20/26/32/40). The BLUE slot became pine green, and the paper light palettes got a higher-contrast mute. The app still has the old blue values.
- **Fix:** replace the six `.init(...)` rows above with the MP hex values exactly as listed.
- **Copy:** `Resources/Localizable.xcstrings` key `mpd.look.palette.blue` is "蓝"/"Blue". MP `theme-look.js:50` says `['BLUE','绿']`. Change it to zh-Hans "绿", en "Green". The publish key `fixr8.look.palette.blue` is already 绿.

#### 8b. Fonts: **DIFFERENT / MISSING**
MP `look-tokens.wxss`:
- STARDUST (:18): `--lk-fd:"Songti SC","STSong","Noto Serif SC",serif; --lk-fw:600; --lk-ls:.03em; --lk-fs:"Xingkai SC","Kaiti SC","STKaiti",cursive; --lk-fm:"Songti SC",serif`
- PAPER (:24): fd as above; `fw:900; ls:.02em; fs:"Kaiti SC","STKaiti",serif; fm:"Courier New",Courier,monospace`
- SURVIVAL (:30): `fd:-apple-system,"PingFang SC","Helvetica Neue",sans-serif; fw:700; ls:.12em; fs:-apple-system,"PingFang SC"; fm:Menlo,"SF Mono",monospace`
- CYBER (:36): fd as SURVIVAL; `fw:800; ls:.08em; fm:Menlo,"SF Mono"`
- Button rules: `.look--paper .lk-btn` uses fd 700 (:63), survival uses fm with .14em (:64), cyber primary uses fm with .18em at weight 700 (:65).

App `CYThemeLook.swift:64-74` maps these as titleDesign serif (stardust, paper) or default, with weights semibold/black/bold/heavy. That is a close approximation. Gaps:
- **No story font (`--lk-fs`).** Stardust's Xingkai or Kaiti body and paper's Kaiti body are not mapped. Number mono (`--lk-fm`) is not exposed.
- **`look_json.storyFont` is MISSING (the "one font").** MP `theme-look.js:45-47,109,115` defines `STORY_FONTS` HAND/SONG/KAI/HEI/BOLD with default HAND. The root class is `story-font--<x>` (:147). CSS is at `pages/play/index.wxss:1937-1941`:
  - SONG = `"Songti SC","STSong","Noto Serif SC",serif`
  - KAI = `"Kaiti SC","STKaiti","KaiTi","Noto Serif SC",serif`
  - HEI = `-apple-system,"PingFang SC","Noto Sans SC",sans-serif`
  - BOLD = HEI + weight 900 + italic + letter-spacing -.01em
  - HAND = family `CyStoryHand`, downloaded at runtime (`pages/play/utils/story-font.js:14`, loadFontFace global) from `utils/config.js:63` `storyFontUrl: 'https://chengyin-oss.oss-cn-shanghai.aliyuncs.com/static/fonts/longcang-v21.ttf'` (Long Cang, SIL OFL 1.1). If the load fails, it falls back to system fonts.
  - Paragraph marker `[手写]` at the start of a paragraph forces the hand font (`story-font.js:18-30`, class `.cy-story-note`).
  - App: grepping for `storyFont`, `CyStoryHand` or `LongCang` finds them only in the publish editor (`App/MPGap/AccountPublish/AccountPublishR8Mounts.swift:517-555`). There is no runtime font, and no .ttf in Resources.
  - **Fix:** (Core) decode `storyFont` (see 8d). (App/DesignSystem) add `CYThemeLook.storyFont` and a `Font` resolver that maps SONG→`.serif` (Songti SC), KAI→`Font.custom("Kaiti SC")`, HEI→`.default`, BOLD→`.default.weight(.black).italic()`. For HAND, download the same OSS ttf once and register it with `CTFontManagerRegisterFontsForURL`, falling back to system. Story views under App/Play* are read-only, so wiring the font into those views is a follow-up.

#### 8c. Map style per look: **MISSING**
- MP `utils/map-style.js:33-42` `kindForLook`: `look.map` (white/black/paper/2077) wins. Otherwise PAPER with `params.paper==CARD`→black, PAPER→paper, CYBER→2077, everything else→black. `play-look.js:44-53` `_applyMapLook` applies it to the play map. Route and ring accent come from `paletteAccent` (`map-style.js:117-124`): dark RED `#FF5A4E` / BLUE `#5AC8FA` / YELLOW `#FFD60A`; light RED `#B3261E` / BLUE `#0B57D0` / YELLOW `#8A6100`. DEFAULT/WHITE keep the original line colour.
- App: `Core/MPGap/PlayRoam/PlayRoamGapModels.swift:189-212` `FreeMapKind` exists only for roam (`App/RoamLiveSessionView.swift:72`). Nothing on the play side maps look→kind.
- **Fix (Core):** add `FreeMapKind.forLook(style:paperParam:map:) -> FreeMapKind` that implements the rule above. Add `PlayMapAccent.color(palette:light:)` with the hex table. Needs 8d first so that `map` and `params.paper` are decoded.

#### 8d. look_json fields the app drops (Core decoder): **DIFFERENT**
MP normalizer `pages/play/utils/theme-look.js:99-128` returns `{style, params{per style}, transition, storyFont, palette?, map?, textFx?, times?}`.
App `Core/CloudB3Readers.swift:47-99` `PlayThemeLookTokens` and its `Wire` (:92-98) decode only `style`, `palette`, `neon` (from params or the top level), `params.climate` and `params.volatility`.
- Dropped: `storyFont`, `map`, `transition`, `textFx`, `times[]` (SURVIVAL), `params.density/drift/tone` (STARDUST), `params.paper/grain/stamp` (PAPER), `params.edge` (SURVIVAL), `params.current/glitch` (CYBER).
- Semantics differ in two places:
  - (i) For a non-empty look whose style is unknown or missing, MP falls back to **STARDUST, not legacy** (`theme-look.js:101`; legacy only when raw is falsy, `play-look.js:35`). The app returns nil (legacy), `CloudB3Readers.swift:57-58`.
  - (ii) When the palette is absent, MP keeps it absent so each chapter's `atmospherePreset` paints (`play-look.js:55-57`, `.look--x .atmosphere--y` rules in the wxss). The app forces `"DEFAULT"` (`CloudB3Readers.swift:62`), so the chapter palette can never show through.
- **Fix (Core):**
  - Extend `Wire` with `storyFont, map, transition, textFx: String?`, `times: [String]?`, and `params` with `density, drift, tone, paper, grain, stamp, edge, current, glitch`.
  - Validate each against the MP domain lists (`theme-look.js:11-55`, defaults per style).
  - Make `palette` an optional `String?` (nil when absent) and add `paletteOrDefault`.
  - Treat a present but unknown style as STARDUST.
  - `App/CloudB3Production.swift:21` and `CYThemeLook.init` keep compiling if `palette` is passed as `$0.palette ?? nil`. `CYThemeLook.init` already defaults nil to `.black`.

---

### Item 9: finish screen (endingQuote, exhibits, enamel medal)

#### 9a. Theme finish medal stack: **DIFFERENT**
- MP `pages/play/utils/finish-medals.js:27-56` `buildFinishMedals` builds the stack in this order:
  1. The theme pass medal from `/api/play/nodes` `reward.finishMedalName/finishMedalImg`, only when allDone, sub `'通关 · 主题徽章'`, glyph flag. The image is borrowed from a theme-bag medal or a node `medalImg` with the same name.
  2. Theme-bag MEDAL items (`themeMedals`, :11-25; skip the `legacy_` prefix), sub `'主题勋章'`.
  3. Node medals actually won this run (`medalRank>0`, node done), name defaulting to `'专属徽章'`, sub `'第 N 名 · 节点奖牌'` or `'节点奖牌'`.
  - Wired at `pages/play/index.js:9539`, rendered at `index.wxml:1513-1515` (`cy-finish-medals`). `pickEndingMedal` (:61-64) is the hero medal for the run-complete screen. `index.js:5051` reads `_themeReward = d.reward`.
- App `App/PlayExperienceView.swift:1245-1268` `finishMedalScreen` builds medals from `PlayRewardSection.medals(in: model.reward)` (:2122-2131). That is only the **last answer receipt** (`medalName/medalImg` plus `newBadges`). It has no theme pass medal from `/nodes`, no theme-bag medals and no rank text.
- **Core gap:** `PlayNodesResult` (`Core/PlayContracts.swift:321-401`) does not decode `reward` (`{finishMedalName, finishMedalImg, finishCoupon}`, sent at BE `PlayNodeQueryApplication.java:820-833`).
- **Fix (Core):** add `public let themeReward: PlayThemeReward?` with `finishMedalName: String?`, `finishMedalImg: String?`, `finishCoupon: PlayWireValue?`, all lenient. Add `PlayFinishMedals.build(allDone:reward:themeBag:won:nodes:) -> [Item{key,name,img,sub,glyph}]` that ports `finish-medals.js` with the copy verbatim: `通关 · 主题徽章`, `主题勋章`, `专属徽章`, `第 \(rank) 名 · 节点奖牌`, `节点奖牌`. App view wiring is a read-only follow-up.

#### 9b. Settle report endingQuote and 3D medal image (wave2 only): **MISSING**
- BE `PlayerRunReportVO.java:66-70`: `finishMedalImg`, `finishMedalName` ("主题通关 3D 金属勋章图与名称"), and `endingQuote` (only after a pass; always null while in progress). None of these exist on master.
- MP `subpackageJourney/utils/journey-view.js:94-96`:
  - `medalImg: data.medalImg || data.finishMedalImg`
  - `medalName: data.medalName || data.finishMedalName`
  - `endingQuote: data.endingQuote || data.quote`
- MP settle hero `subpackageJourney/pages/settle/index.wxml:18` shows the medal image in place of the trophy. `index.js:129-224` routes it through `app.getImgUrl`, then falls back to `/api/play/nodes` `reward.finishMedalImg`.
- MP ticket poster `subpackageJourney/utils/share-card.js:20-22`: `medal` sliced to 16 characters, `quote = endingQuote.trim().replace(/\s+/g,' ').slice(0,44)`.
- MP play route card `pages/play/utils/route-card.js:86-88`: medal sliced to 16, `ending` to 18, `quote` to 48, from `life.summary || ending.opener || cast row line` (`index.js:10051`).
- App `Core/PostGameReport.swift:18-56` (`PostGameRunReport`, decode at :84-) has none of these three fields. `App/PlayerJourneyReadBindings.swift:1196-1222` therefore cannot pass them, and `App/JourneyReportViews.swift:1396` `JourneyShareCard` draws neither medal nor quote. The app has no route share card at all.
- **Fix (Core, safe):** add `finishMedalImg: String?` (`medalImg ?? finishMedalImg`), `finishMedalName: String?` (`medalName ?? finishMedalName`) and `endingQuote: String?` (`endingQuote ?? quote`, trimmed, whitespace collapsed). Add a `shareQuote` helper capped at 44 characters. Journey views are read-only, so view wiring is a follow-up.

#### 9c. Exhibits: **SAME**
MP `pages/play/components/cy/theme-records/index.wxml:32` `card.exhibits` ↔ app `Core/PlayThemeRecords.swift:66,105` and `App/PlayThemeRecordsView.swift:119`. Journey ending exhibits: `Core/JourneyNarrativeContracts.swift:196,209` and `App/JourneyNarrativeView.swift:240`.

#### 9d. Enamel 3D medal (`medalStyle`): **SAME for the showroom, DIFFERENT for in-play data**
- MP `subpackageP3/pages/badge-3d/index.js:31,76` (glow/pin/enamel, default enamel) ↔ app `Core/ObjectCardContracts.swift:76-77` with the same default, and the SceneKit showroom at `App/ObjectBadgeWallParityViews.swift:71-84,298-365`. These match.
- In play, MP `index.js:5296` keeps `medalStyle: n.medalStyle || 'glow'` per node and puts it on the `medal` popup (`:8037`). The `woo` popup (`index.wxml:1751-1762`) does not yet branch on style.
- App `PlayNodeExtras` (`Core/PlayExperienceContracts.swift:136-170`) does not decode `medalStyle`. Low impact today. **Fix:** add `medalStyle = raw["medalStyle"].text ?? "glow"`.

---

### Item 10: media references, images, audio, station fields

#### 10a. `media-asset:<id>` resolution: **SAME model (server resolves) but the app's filtering is DIFFERENT**
- Neither client resolves `media-asset:N`. BE resolves it: `AppMediaReferenceGuard.visibleUrl / publishedPlayUrl` (`chengyinhub-system/.../support/AppMediaReferenceGuard.java:111-160`) caches per request and returns `approvedUrl(id)` for APPROVED, an owner preview, or "". `PlayNodeQueryApplication.java:1333-1347` `projectPlayMediaUrl` is applied to corridor beats and remoteFallbackImage. Station `imgUrl` (:293) and chapter `imgArr` (:754) are sent as stored, so a raw `media-asset:756` can reach clients (MP comment `station-image.js:33-34`).
- MP rule: **never display a `media-asset:` ref; fall through the chain.**
  - `pages/play/utils/station-image.js:35-41` `isDisplayable`/`firstImage` (chain: station `imgUrl` → chapter `imgArr` → chapter `cover` → first block image → `topicCover` → texture, :57-66, :80-92, :118-126)
  - `utils/cast-config.js:39-40` (avatar initial)
  - `pages/playkit/utils/playkit-questo.js:9`
- MP URL normalisation:
  - `app.js:566-576` `getImgUrl`: paths starting with `/` pass through; `http(s)://` is upgraded to https and must pass `config.isTrustedAssetUrl`; anything else is prefixed with `assetBaseUrl || config.baseImgUrl`.
  - `utils/wxs/img.wxs` `secure` / `pages/play/index.js:287` `secureOwnMedia` upgrade only `http://chengyin-oss.oss-cn-shanghai.aliyuncs.com/` and `http://www.chengyinhub.com/`.
  - Audio (`audioUrl`, `questionAudio`, chapter video and poster) goes through `secureOwnMedia` (`index.js:5268,5295,5350`).
- App:
  - `Core/PlayStationImage.swift:97-101` `splitPlain` and `list` **do not drop `media-asset:` refs**. `station(...)` (:56-61) therefore picks a `media-asset:756` station image as tier `.station`. The image fails to load, and the chain never falls through to the chapter image or route cover.
  - `PlayChapter.images` (`Core/PlayContracts.swift:249`) uses the same resolver.
  - `PlayThemeCoverResolver` (`App/PlayThemePresentation.swift:36-40`) returns nil instead of falling through.
  - In contrast, `Core/TopicChapterCards.swift:38-41` (`isDisplayable`) and `Core/UGGameplay.swift:311-314` do filter.
  - `secured()` (`PlayStationImage.swift:89-95`) matches MP's own-host https upgrade.
- **Fix (Core, safe):**
  - In `PlayStationImageResolver.splitPlain` (and the array branch of `list`), add `.filter { !$0.lowercased().hasPrefix("media-asset:") }`, or reuse `TopicChapterCards.isDisplayable`.
  - Extend `chapterImages(for:in:)` (:82-85) to append the chapter's first `image` block URL. `ChapterStoryDocument` already has the blocks.
  - In `Core/ChapterStoryContracts.swift:23`, the `cover` split uses only `","`. MP splits on `/[,;]/` (`index.js:5341`) and filters refs, so switch to `PlayStationImageResolver.list(...).first`.
- No app-side resolver endpoint is needed. `api/media/asset/{id}` (`Core/OwnMediaStatus.swift:60-88`) is owner-only, which matches MP.

#### 10b. Station `img_url`: **SAME** apart from 10a. F07 `imgHidden` is handled (`PlayStationImage.swift:68-73` ↔ MP `index.js:5235-5236`).

#### 10c. `business_time`: **DIFFERENT**
- MP `pages/play/utils/play-open-state.js:25-43`: the server `openStatus` wins. **All-day `^\s*0?0:00\s*[-~—–至]\s*(23:59|24:00)\s*$` shows nothing.** Otherwise `geo.bizWindowState` (`utils/geo.js`, regex `(\d{1,2}):(\d{2})\s*[-~—至]\s*(\d{1,2}):(\d{2})`, overnight wrap) gives 营业中/已打烊. The sheet meta line drops `00:00-23:59` from `address · biz` (`index.js:6566`).
- App `Core/PlayStoreDayPresentation.swift:138-153` `PlayStoreDayOpenText` ports the window correctly but has **no all-day suppression**. Views show the raw `businessTime` (`App/PlayNodeDetailView.swift:126`, `App/FreeExplorationViews.swift:447,526,677`), so "00:00-23:59" appears on every street POI.
- **Fix (Core):**
  - In `resolve`, after the openStatus check, return nil when the text matches `#"^\s*0?0:00\s*[-~—–至]\s*(23:59|24:00)\s*$"#`.
  - Add `public static func displayHours(_ raw: String?) -> String?` that returns nil for the same all-day pattern (MP `index.js:6566` uses `^\s*00:00\s*[-–~至]\s*23:59\s*$`), so views can use it later.

#### 10d. Coordinates: **SAME**
BE `CmsTopicNode.longitude/latitude` are separate String columns (`CmsTopicNode.java:69-73`), sent as `longitude`/`latitude`. There is no combined `"lng,lat"` string on the play payload. MP uses `Number(n.longitude)||0` and `Number(n.latitude)||0` (`index.js:5241`). App `PlayNode` uses `c.playCoordinate(.latitude/.longitude)` (`Core/PlayContracts.swift:124`, which accepts a Double or numeric String and rejects non-finite values; :471-474). Alt stations use separate keys too (`PlayContracts.swift:476-497`). One difference: MP maps missing coordinates to 0, the app maps them to nil. The app is stricter, which is fine.

---

### Item 11: keys the MP reads that the app ignores

Sources: MP `pages/play/index.js` `normNode` (:5216-5310), chapter card builder (:5330-5352), root reads (:5023-5060), `finish-medals.js`. BE key list from `PlayNodeQueryApplication.java`.
App sources: `PlayNodesResult` / `PlayNode` / `PlayChapter` (`Core/PlayContracts.swift`), `PlayExperienceDocument` / `PlayNodeExtras` (`Core/PlayExperienceContracts.swift:97-170`), `ChapterStoryDocument` (`Core/ChapterStoryContracts.swift:20-28`). I grepped for both camelCase and snake_case spellings.

| key (payload) | MP file:line | App file:line / status |
|---|---|---|
| `look` (root, raw look_json) | index.js:5027 → play-look.js:33 | **MISSING**: app reads `look_json` (PlayContracts.swift:364). See headline |
| `look.storyFont/map/transition/textFx/times/params.*` | theme-look.js:99-128 | **MISSING**: CloudB3Readers.swift:92-98 Wire |
| `reward{finishMedalName,finishMedalImg,finishCoupon}` | index.js:5051, finish-medals.js:36-40, index.js:3877 | **MISSING**: PlayNodesResult |
| `vitalsOn` | index.js:5054, :197-199 | **MISSING** |
| `runKey` | index.js:5038 | **MISSING** (routeState.sessionID used instead) |
| `corridorBeats` / `corridor_beats` (root, chapter, node) | index.js:5045, 4083-4089, 5309, 5347 | **MISSING** (no grep hit in Core or App) |
| `historyNodes` | index.js:2866 (`_historyNodes`) | **MISSING** |
| `myRole` (root /nodes) | index.js:560, 2926-2948 | Only decoded from the advanced view (Core/PlayAdvancedTeamProjection.swift:48), not from /nodes |
| `vars`, `storyVoices`, `compatibility`, `publishedConfigVersion`, `contentSnapshotVersion` | index.js:5027, 8506, 8513 | SAME: PlayExperienceContracts.swift:126-133 |
| `topicCover`, `topicAudioUrl`, `topicAiGenerated`, `productType`, `altStations`, `runStartMode`, `perkOnly`, `puzzlePersonalBest`, `storyUnlocked/Total`, `leadSpectator`, `expiresAt` | index.js:5023-5060 | SAME: PlayContracts.swift:362-399 |
| node `doneAt` | index.js:5243, finish-route-recommendation.js:23 | **MISSING**: `PlayFinishRouteRecommendation.swift:28` passes `doneAt: nil` |
| node `arrivedAt` | index.js:5246 | **MISSING** on PlayNode |
| node `medalStyle` | index.js:5296, 8037 | **MISSING** in PlayNodeExtras (medalName/medalImg present :165) |
| node `coupon` (public coupon projection) | index.js:5298, 3877 | **MISSING** (only couponId) |
| node `optionMedia` | index.js:5273, 7121 | **MISSING** on the play side (authoring only: Core/TemplateChoiceOptionMedia.swift) |
| node `mistakeCooldownSec` (or advancedConfig.mistakeCooldownSec) | index.js:5307, 7142 | **MISSING** |
| node `remoteFallbackImage` (or `referenceImage`, or advancedConfig) | index.js:5308, 4068 | **MISSING** |
| node `audioDuration` | index.js:5295 (`audioDur` `N″`) | **MISSING** (audioUrl in extras :164) |
| node `supplyState` | index.js:5306 | SAME: Core/PlayStoreDayPresentation.swift |
| node `hint1/hint2/hintCost/hintLocked/hintCount/puzzleScoring/puzzleHintLevel/puzzleScoreCap/usedHints/sensorConfig/storyImg/medalName/medalImg/couponId/merchantId` (cms_member_template) | index.js:5280-5296 | SAME: PlayExperienceContracts.swift:157-168 |
| node `advancedConfigJson` (template advanced_config_json) | index.js:5219 | SAME: PlayContracts.swift:170 (raw PlayJSONValue) |
| node `businessTime/openStatus/imgUrl/imgHidden/description/longitude/latitude/storyText/fragmentText/cardHookLong/visit*` | index.js:5229-5304 | SAME: PlayContracts.swift:106-188 |
| chapter `rewardText` | index.js:5348 (chapter end card) | **MISSING** on PlayChapter/ChapterStoryDocument |
| chapter `totalTime` (seconds → `N 分钟`) / `totalMileage` (`Nkm`) | index.js:5342-5343 | **MISSING** on the play side (decoded in topic detail Core/TopicContracts.swift:207,391) |
| chapter `category` | index.js:5335 | **MISSING** |
| chapter `cover` (fallback when imgArr is empty) | index.js:5341, station-image.js:89 | **MISSING** |
| chapter `faceDownRitual` / `face_down_ritual` | index.js:5347 | **MISSING** |
| chapter `opening/complete/ready/locked` | index.js:5331-5333 | not on PlayChapter (opening via routeState.opening) |
| chapter `atmospherePreset`, `blocks`, `description`, `audioUrl`, `videoUrl`, `videoPosterUrl`, `imgArr`, `chapterLocked` | index.js:5345-5352 | SAME: ChapterStoryContracts.swift:25-28, PlayContracts.swift:240-251 |
| report `endingQuote`, `finishMedalImg/medalImg`, `finishMedalName/medalName` | journey-view.js:94-96 (wave2 only) | **MISSING**: Core/PostGameReport.swift |
| `theme_state_key` / `themeStateKey` | MP reads only in publish (`pages/publish/fabu/theme-route-names.js:54-78`, `/api/topic/state-keys`) | Editor: app Core has state-key readers (NativeAttributeAuthor*, ProjectAttributeBinding). Not a play gap |
| `product_role` / `productRole` | MP never reads it (BE-only, `TopicSaleFinalizationServiceImpl.java:242`) | N/A |
| `journey_story_json` / `journeyStory` | MP reads only in the editor (`pages/publish/fabu/index.js:3138,3200,7925`; `/api/topic/detail` `ApiTopicController.java:1154`). The play side gets only the projections `corridorBeats`, ending/exhibits via theme-records, and `endingQuote` | Editor: Core/ProjectEditStoryContract.swift and ProjectEditRichStoryContract.swift. Play: see corridorBeats and endingQuote rows |

---

### Core decoding gaps that are safe to fix (no App/Play*, PlayKit*, Roam*, Template* or Journey* view edits)

1. **`Core/PlayContracts.swift:364,390` `PlayNodesResult`:** read `look` (fallback `look_json`). This is P0 because every themed route currently renders as legacy.
2. **`Core/CloudB3Readers.swift:47-99` `PlayThemeLookTokens` / `Wire`:** add `storyFont`, `map`, `transition`, `textFx`, `times`, all `params.*`. Make `palette` optional (no forced DEFAULT). Treat a present but unknown style as STARDUST.
3. **`App/DesignSystem/CYThemeLook.swift:83,88,90,91,93,98`:** BLUE→pine-green tables and paper yellow/white mute (exact hex in 8a). This is App/DesignSystem, not on the read-only list. Also `Localizable.xcstrings` `mpd.look.palette.blue` should be 绿/Green.
4. **`Core/PlayStationImage.swift:97-101`:** drop `media-asset:` refs in `splitPlain` and `list`. **`:82-85`:** add the chapter's first block image. **`Core/ChapterStoryContracts.swift:23`:** split cover on `,;` and filter refs.
5. **`Core/PlayContracts.swift` `PlayNodesResult`:** add `themeReward` (`reward.finishMedalName/finishMedalImg/finishCoupon`), `vitalsOn`, `runKey`, `corridorBeats`, `historyNodes`, all lenient. Add a Core `PlayFinishMedals.build` that ports `finish-medals.js` with the copy verbatim.
6. **`PlayNode`** (`PlayContracts.swift:106-188`): add `doneAt` (then pass it at `Core/PlayFinishRouteRecommendation.swift:28`), `arrivedAt`, `optionMedia`, `mistakeCooldownSec` (fallback `advancedConfig.mistakeCooldownSec`), `remoteFallbackImage` (fallback `referenceImage`, then advancedConfig), `audioDuration`, `coupon`, `corridorBeats`. **`PlayNodeExtras`** (`PlayExperienceContracts.swift:136-170`): add `medalStyle` (default "glow").
7. **`PlayChapter`** (`PlayContracts.swift:227-253`): add `rewardText`, `totalTime`, `totalMileage`, `category`, `cover`, `corridorBeats`, `faceDownRitual`.
8. **`Core/PostGameReport.swift:18-56,84`** `PostGameRunReport`: add `finishMedalImg`, `finishMedalName`, `endingQuote` (with `medalImg`/`medalName`/`quote` aliases).
9. **`Core/PlayStoreDayPresentation.swift:141`:** add all-day suppression to `PlayStoreDayOpenText.resolve`, plus a `displayHours` helper.
10. **`Core/MPGap/PlayRoam/PlayRoamGapModels.swift:189`:** add `FreeMapKind.forLook(...)` and a palette accent table (8c). Depends on #2.

App-view follow-ups (read-only here): story font on the story flow, the finish medal stack and its copy, the settle hero medal and ticket quote, the route share card (absent from the app; MP `pages/play/utils/route-card.js` + `index.js:10043-10060`), all-day hours in `App/PlayNodeDetailView.swift:126` and `FreeExplorationViews.swift`, and the chapter-atmosphere palette fallback.

---

STATUS: PARTIAL - 11 项审计全部完成并附 fix spec；Core 已修 look 键（P0）、corridorBeats、mistakeCooldownSec、remoteFallbackImage、[手写] 解析（本环境无 Swift 工具链，未编译未运行测试）；视图层缺口（块旁白、冷却/充能、证据表、手写字体、色表、结算奖章）待 G1 车道按 fix spec 实施
