# r17 app: launch line (b18) vs our port: what to carry over

Compared: `ui/batch-1222-b18` @ `4346dc512` (contains `ui/batch-1222-r17c`, see its `handoff/BATCH-1222-R17.md`) against our frozen
`ui/batch-r17-1222` @ `f9f4c919a`. Read-only; nothing has been ported yet. Default is the launch version.

Screens (reachability from inside the app, per the b18 handoff and our lane tables):
- **P1** CheinUI L19 `play-session` (`L19LivePlay`): normal entry 开始游戏.
- **P2** the station page from P1 (`PlayLiveStationPage` → node page / `PlayAdvancedView` / native game shell).
- **P3** the old `PlayExperienceView`: 免费开玩 → 票夹 → `SessionPlayRuntimeView` (b18 A2), or 查看我的报名 → `AccountView` (A3).
- **P4** CheinUI pages outside play (topic detail, passport, my-projects).
- "links" = only from a universal link / push / QR.

Choice: **launch** = keep b18 as is; **ours** = take ours instead; **both** = keep b18 and add ours where b18 has no mount.

| # | Item | b18 has | Ours has | Players reach | Choice |
|---|---|---|---|---|---|
| 1 | L15 team layer | Original L15 on P3 only: pause + full-screen cover, 继续, follow the leader (+ `onLeave`), leader imposter switch, `/sync` and `/imposter` routes, director block (empty-Group trap: never loads) | Owner 12-22 version (476d4c23d, bc932085a): read-only progress list, `progress=1` only with the sheet open, pause / follow / station reporting / imposter switch / director resume removed, 全队投票 only when `accusation.teamVote` and leader, imposter block only when on; 队伍 chip on **P1** (4f6a45d91) and P3; station pages share the coordinator; director rows loaded by the mount | b18: P3. Ours: P1, P2 (team vote), P3 | **ours** (owner decision + P1) |
| 2 | L34 teammate signals / phrases | not ported | removed (ef699b748) | — | same: nothing |
| 3 | Team page phase 1 (detail layout, cover, button table, 移出, 解散 / 改为退出, QR + 下载, 回到游戏, topic-detail team card) | none | e440e1fbf, 8416386e1, dae67c15f, 8e8b74419 + contract and button tests | P4 (team detail, topic detail) | **ours** |
| 4 | L06 distance and way to the start, 你到了 | P3 (ChapterStoryView, punch sheet) | P1 (`l19Distance` / `l19Directions`, recovery page) + P3 | P1, P3 | **both** (add P1) |
| 5 | L09 answer cost, hint ladder v2 | P2 (help ladder panel, kit hint sheet) | P2 + P1 plain station 提示 (`l19HintPage`) | P1, P2 | **both** (add P1) |
| 6 | L10 walking lines / corridor voice | overlay only in `WalkingNavigationView` (links); editor entry via A5 | `PlayLiveWalkLines` on P1, on the launch line's own `PlayWalkingSync` (no second engine) | b18: links. Ours: P1 | **ours** for the play mount; editor entry: launch |
| 7 | L11 slots, closeHint, remember | ported (native games, A1) | ported + `SUBMIT_ACCUSATION` added to the direct-send list | P2 | **launch**; verify b18's direct-send list knows `SUBMIT_ACCUSATION` (ours found a second-review bug there) |
| 8 | L12 rating / grid / endings, D8 countdown | city finish summary (P3); JourneyReport (links) | `L19FinishRecordView` (P1), countdown on P1 | P1, P3 | **both** (add P1) |
| 9 | L13 character lines | companion line in the bubble; `ReactiveLineBubble` has no caller | lines on P1 arrival, P2 wrong answer, finale | P1, P2 | **ours** for P1/P2 mounts |
| 10 | L14 deduction kits | ported (P2) | ported (P2); unsettled write frees the buttons | P2 | **launch** (+ our busy-release fix if b18 lacks it) |
| 11 | L16 festival / heads-up / offline nodes cache | play layers on P3 | P1 + P3 | P1, P3 | **both** (add P1) |
| 12 | L16 city daily lesson | new view via `AccountView` (A3) | section on passport 探索目标 (P4), no new page | b18: A3. Ours: P4 | **ours** (no new screen; owner rule) |
| 13 | L16 author funnel | via the merchant branch of A5 | my-projects card menu → existing sheet (P4) | b18: merchants. Ours: P4 | **ours** |
| 14 | L17 remaining distance, no-code routes never scan | TopicXcxSections, play tools, wallet | P1 (`remainingMeters`, `hasStationCodes`) | P1, P3 | **both** (add P1) |
| 15 | L18 keepGoing neutral, team hint cooldown, flawless | native shell; flawless on JourneyReport (links) | P2 team hint rows, flawless on P1 finish | P1, P2 | **both** (add P1/P2) |
| 16 | L19 answer source kicker | NativeGameScreenHost | same + hangman page header | P2 | **launch** + our hangman header |
| 17 | L20 accent text | `cyLookAccentText`, no caller | uses existing `readableAccent` in the look preview (A5) | A5 | **ours** (small) |
| 18 | L21 offline city copy, thumbnails | ported (P3); thumbnails hidden by default | — | P3 | **launch** |
| 19 | L22 遇到问题 five choices + loop events | JourneyFeedbackSheet (links); builders without callers | one row on P1 through `L19GamesUsage` | b18: links. Ours: P1 | **ours** (P1). Open: the two 遇到问题 rows (L16 / L17) |
| 20 | L23 server-clock settle, safe messages, 60 s stale | ported, incl. its own "stop after the end state" (same as 34a0e610f) | ported | P2, P3 | **launch** |
| 21 | L24 pass saving, social proof; score only from 3 reviews, with the count | pass saving ported, prices gated off on iOS; no review threshold | d178bca28 (topic-detail) | P4 | **launch** + ours: review threshold and count (owner 12-22) |
| 21b | L17 difficulty on topic-detail (no row before) | not on the CheinUI page | 7c1933478 | P4 | **ours** (owner 12-22) |
| 22 | L25 look fields, fly-over, 圣诞 finale | ported with b18's look rules | `look` already read; no move | P3 | **launch** |
| 23 | L26 walk-through harness | ported | ported + P1 "one stop to go" assertion | tests | **launch** + our P1 assertion |
| 24 | L27 privacy texts | ported | — | system | **launch** |
| 25 | L30 launch doc | ported | updated §1.1 and review notes point at the P1 button | docs | **ours** (doc) |
| 26 | L31 km as sent | TopicXcxSections (old topic page) | CheinUI topic page + tickets (P4) | P4 | **both** (add P4) |
| 27 | L32 palettes, kraft primary | 21 rows, #DE6C72 圣诞 | 6 tiers changed, same check | all themed screens | **launch**; open: kraft #651E15 vs mini program #521811 (owner) |
| 28 | L33 offline last good read, low-power 10 m | P3 | P1 + P3 | P1, P3 | **both** (add P1) |
| 29 | L02 mixer / barter | already on the line (not ported) | gap fix: the clip with the missing track plays before answering | P2 | **ours** (gap fix only) |
| 30 | L08 D20 check resend | `PlayCheckRuntimeSection` only on P3 | also bound on the station page (P2) | P2, P3 | **both** (add P2) |
| 31 | L01, L03, L04, L05, L07 | ported | ported | — | **launch** |
| 32 | Support ticket `CK` numbers | has (`numberPrefixes`) | 1c9a2ccf8 | settings | **launch**; add our CK DTO test if b18 has none |
| 33 | Empty-Group fixes | traps in director block, 圣诞寻树 entry (unreachable host), egg bubble (P3) | fixed (8969b1fea, 6356d7547) + ratchet `check_empty_group_lifecycle.py` + `EMPTY-GROUP.md` | P3, director | **ours** |
| 34 | Duplicate official pages (`testEveryPageHasExactlyOneOwner`) | L02 copies still there (fails) | L11 only (df1ff1285) | — | **ours** |
| 35 | WP04 age test vs AgePolicy | 18eb088d5 | — | — | **launch** (take as is) |
| 36 | Round 1–4 test / compile fixes | L08 keypath fixed; no RunLayer tests; feedback test differs | CheinLoad import (n/a on b18), RunLayer `tap()`, L16 walking test, feedback `@MainActor` | — | **ours** only where the file exists on b18; recheck with tc17 |
| 37 | CI: Intel runners | `ios-tests-hosted.yml` has no `core_runner` / `uname -m` | 341af5620, bca26d31c | CI | **ours** (needs lead OK: CI file) |

## Port status on `ui/batch-r17-launch-1222` (owner 12-22)

| # | Commit | Note |
|---|---|---|
| 1 | f5c327148 | |
| 3 | abbe333a1 | |
| 4 | cace32a9d | |
| 5 | c52c90dc3 | |
| 6, 9 | 31b426adf | one commit: our L10 is built on L13 |
| 7 | — | launch already sends `SUBMIT_ACCUSATION` |
| 8 | b8d1a1ec6 | |
| 10 | — | launch already frees the buttons (`onChange(of: enabled)` in each kit) |
| 11, 14, 19 | 38bd7a3aa, fix 770f99ac3 | one source commit; 770f99ac3 = STUCK held, no-run report counts only when queued, run layer on the launch switch |
| 12 | 3c561d983 | b18's account entry removed |
| 13, 21, 21b | e4574afce | same L17 files |
| 15 | 8ba0fda95 | |
| 16 | 88044f79a | hangman header only |
| 17 | 77e595337 | |
| 23 | 65bfc26b4 | |
| 25 | 55df8ec8a | |
| 26 | 066a37d7d | |
| 28 | c8560c6af | |
| 29 | 492104647 | |
| 30 | a0b94a8e0 | |
| 33 | 16a3de50c | |
| 34 | 4d05c8f6f | |
| 36 | — | nothing left on the launch line |
| 2, 18, 20, 22, 24, 27, 31, 32, 35 | — | launch version kept |
| 37 | — | out until the lead agrees |
| — | 7ec65dc6d | Xcode project regenerated (new App files) |

Next, after OK: branch `ui/batch-r17-launch-1222` from the newest b18 (or the batch the lead names), port the **ours** / **both** rows
as a delta, check every changed module with tc17, run the ContractChecks, push with `[skip ci]`. Never push to `ui/batch-1222-*`.

## Where the player sees each row (checked at 08c7b414b)

P1 = `L19LivePlay` (开始游戏), P2 = station page, P3 = finish record / old play page, P4 = other CheinUI pages.
"Release: hidden" = behind `CheinUnservedFeature.playExtras` (and the China route list), so only a Debug build with
`--show-unserved-features` draws it.

| # | Where | Line |
|---|---|---|
| 1 | P1 队伍 chip on the progress line; P3 team host | `CheinUI/Sources/L19Games/L19LivePlay.swift:28`, `App/PlayExperienceView.swift:288` |
| 3 | P4 topic-detail team card → team page | `CheinUI/Sources/L17Topics/Topics.swift:624` |
| 4 | P1 distance line in the open stop; maps chooser at the start | `L19LivePlay.swift:203`, `:328` |
| 5 | P1 hint page and answer-cost line in the open stop | `L19LivePlay.swift:251`, `:364` |
| 6 | P1 walking lines over the page | `L19LivePlay.swift:83` |
| 8 | P1 countdown under the progress line; P3 rating and grid | `L19LivePlay.swift:34`; `L19FinishRecord.swift:213`, `:221` |
| 9 | P1 arrival / wrong-answer line in the open stop; P3 closing line; P2 wrong-answer bubble | `L19LivePlay.swift:269`; `L19FinishRecord.swift:246`; `App/PlayExperienceView.swift:2372` |
| 11 | P1 run layer under the progress line (heads-up, speed pause: always; clocks and festival line: Release hidden) | `L19LivePlay.swift:41` → `L19RunLayer.swift:214` |
| 12 | P4 护照 → 探索目标, a section (Release hidden) | `CheinUI/Sources/L04Passport/ToolsPages.swift:601` |
| 13 | P4 my-projects card menu row 节点漏斗 (Release hidden) | `CheinUI/Sources/L17Topics/Projects.swift:504` |
| 14 | P1 no code entry on a route without codes; distance left in the run layer | `L19LivePlay.swift:329`; `L19RunLayer.swift:204` |
| 15 | P3 零提示 · 全站满分; P2 team hint rows | `L19FinishRecord.swift:227`; `App/PlayExperienceView.swift:2422` |
| 16 | P2 hangman header | `App/PlayKitQuestoViews.swift:60` |
| 17 | P4 project edit look preview kicker | `App/MPGap/AccountPublish/ProjectEditLookPreview.swift:40` |
| 19 | P1 遇到问题 row at the end of the stop list (the only one on the page) | `L19LivePlay.swift:66` |
| 21 | P4 topic-detail score with review count (none below 3 reviews) | `Topics.swift:902`; rule `App/CheinDataL17TopicsLive.swift:407` |
| 21b | P4 topic-detail 难度 cell | `Topics.swift:983` |
| 26 | P4 topic-detail 全程 and ticket page km | `Topics.swift:980`, `:3439` |
| 28 | P1 offline banner with 重试; offline note in the open stop | `L19LivePlay.swift:51`, `:294` |
| 29 | P2 mixer clip before answering | `App/NativeR2/Games/NativeGameBarterMixerKits.swift:244` |
| 30 | P2 binding only; it draws the D20 card when the server returns an encounter (`api/play/encounter` is live) | `App/PlayExperienceView.swift:3549` |
| 33 | egg bubble and 圣诞寻树 entry hosts | `App/PlayJourneyContentViews.swift:295`, `App/MPGap/XmasHunt/XmasHuntEntry.swift` |
| 23, 25 | tests / launch doc only | — |
| 34 | removal (no page) | — |
