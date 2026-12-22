# ui-1 lanes, 2026-12-22 — read this first

You own ONE lane below. The design is finished and approved: open `ui1-roam/index.html` on this branch (`design/ui1-1222`). Copy it; do not redesign it. The phones there are real HTML/CSS/JS, so read exact sizes, colours, copy and motion from the code. Each section ends with a table that says what every module does.

Get the files without switching branch: `git fetch origin design/ui1-1222 && git archive FETCH_HEAD | tar -x -C /tmp/spec` (make `/tmp/spec` first).

## Steps
**A. Prototype.** Branch `proto/ui1-<lane>` from `origin/proto/studio-1221`. Build the page in `proto/`, using the prototype's own page registration, tab bar, sheets, zh/en strings and state list (normal, loading, empty, error, signed out where it applies). Rebuild `proto/dist` and `manifest.js` the way that branch does it. Open a draft PR into `proto/studio-1221`, title `[WIP] ui-1 <lane> prototype`.

**B. Native.** Branch `ui/new-ui1-<lane>` from `origin/ui/preview-1220`. Build the same page in SwiftUI. Open a draft PR into `ui/preview-1220`, title `[WIP] ui-1 <lane>`. Do B even if A has a small open point.

Read before B: `handoff/NATIVE-RULES.md`, `handoff/AGENTS.md`, and on `origin/native/launch-1217` `handoff/UI-STANDARD-1220.md` (with §9) and `handoff/UI-RETRO-1220.md`. If they disagree with the approved phones on looks, the phones win; on behaviour, system controls and accessibility, the rules win.

## Rules for every lane
- Black, white and grey only. Red only for errors. Photos and the owner's games keep their colour.
- Never touch: `CheinUI/Sources/CheinDesign`, `proto/games`, `project.pbxproj`, `Tests/ContractChecks/*baseline.json`, other lanes' files. The city games (Monopoly, Mist, Orienteering) stay byte-identical.
- If CheinDesign lacks something, write it privately in your own file and list it in the PR under "For U10".
- Do not edit shared files (route registry, `CheinRoute`, `CheinAppRoot`, CheinHost, `pages.txt`, `Catalog.swift`, `.xcstrings`, Info.plist). List each needed entry in the PR body under the exact heading `## Shared entries`, as ONE fenced json block:
  `[{"file":"<repo path>","after":"<one exact existing line, unique in that file on ui/preview-1220>","insert":"<exact code, complete and compilable>"},{"file":"<path to .xcstrings>","key":"<key>","zh-Hans":"<text>","en":"<text>"}]`
  New page ids, string keys and type names start with the page name.
- Live data only. A value the server does not send is left out, never shown as 0 and never invented. Sample data only inside `#if DEBUG`, `#Preview` or CheinHost fixtures.
- iOS 17 is the minimum; guard newer APIs. You have no Xcode, so read the real declarations of every type you call (`git grep`) before you use it.
- Tap targets 44 pt. Dynamic Type must reflow (check the largest accessibility size in code: no fixed heights around text). VoiceOver labels on icon buttons. Reduce Motion: no springs, jump to the end state. Haptics, never sounds. Buttons, not hidden swipes, for every action.
- Close is always leading (`.cancellationAction`), never top right (owner, 12-19). No Back button at the bottom.
- Every string in zh-Hans and en, in the style the file already uses.
- No macOS CI: do not start or re-run workflows, no empty commits, no `ci-mac` label. Every commit message carries `[skip ci]`. Run the Linux checks: `python3 Tests/ContractChecks/...` that cover your files, plus `check_native_rules.py` and `check_default_styling.py` with `--baseline`.
- The repo is PUBLIC: no secrets, tokens, real people's data, or screenshots of other apps.
- Backend: read-only knowledge of routes that the app already calls. Do not call any server.
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. PR bodies end with `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
- Before you finish, compare your page with the phone module by module and write the differences in the PR under "Compared with the design". If something could not be done or checked, say so there. "Not compiled" must be stated.

## Lanes

### roam-tab — phones A1 and A2 (`漫游` tab)
Native: `CheinUI/Sources/L01Frame/L01Roam.swift` (`RoamPage`) and its helpers; put new views in new files (`L01RoamTickets.swift`, `L01RoamSeasonStrip.swift`) and keep the edit in `L01Roam.swift` small, because other open PRs touch it. Prototype: the `roam` tab root and its passport pane (`proto/pages/core/roots.js`, `proto/pages/roam-journey/passport.js`, `proto/pages/bets-passport/passport.js`).
- A1: the mini-program's ticket row (perforated tickets, page dots). Tickets: 开始漫游, 城市定向, 城市大富翁, 寻找组队, 我的队伍. 开始漫游 opens what it opens today. 城市定向 opens page id `orienteering`, 城市大富翁 opens `monopoly`, each straight into the game.
- 城市定向 and 城市大富翁 show ONLY when `CheinCityGames.previewBuild` is true. In an App Store build the row is the mini-program's three tickets, numbered NO.01–NO.03. `CheinCityGames` comes from PR #630 (`ui/games-testflight-1222`): if it is not on `ui/preview-1220` yet, merge that branch into yours and write "merge after #630" at the top of the PR. Add a small test for both cases.
- A2: the mini-program passport (percent, today's letter, four totals, three picture tiles) plus the season strip under the totals. The strip shows earned and open stamps from the stamp data the app already reads and opens the stamp album page; no data → no strip. The old red seal book is not shown any more on this tab.

### place-card — phone A3 (sheet that replaces the `roam-map` page)
New file `CheinUI/Sources/L03RoamLive/PlaceCardSheet.swift`. A system sheet with a grabber, Close leading, share trailing, name in the middle, three equal buttons (路线, 电话, 收藏), one row of facts (walking time, distance, opening), a flat dark MapKit map with the walking line, then address and meeting time.
- Input is one place (name, coordinate, address, optional phone, opening text, photo, meeting time). Rows and buttons without a value are left out. 收藏 only where the app already has a favourite call for that kind of place.
- Walking line and time: `MKDirections`, walking. No location permission → show the pin only, no request pop-up. Offline or failed → pin only.
- 路线 opens a system menu: Apple 地图, 高德地图 (only when installed; the URL scheme goes in Shared entries for Info.plist).
- Find every place that opens `roam-map` (native and prototype), list them in the PR with what each should pass, and switch the ones inside your own lane's files. For files owned by others, list the exact one-line change.

### team-panel — phones B1 and B2 (what the app adds over the 城市定向 game)
Native: `CheinUI/Sources/L19Games/L19PlayMenu.swift`, `L19GameShell.swift`. PR #631 (games lead) edits `L19GameShell.swift`. Best base: `origin/ui/games-b3-ready-1222` (#630 + #631 on batch 2, already merged and compiling); if you started from `ui/games-embed-1222`, merge it in. Write "merge after #631" at the top of your PR. Prototype: `proto/pages/core/zz-games.js` (`pinStart`), `proto/pages/gameplay/zz-team-broadcast.js`, `zzz-1219c-play-menu.js`.
- The game already has theme choice, navigation in the Dynamic Island, pause, chapters, journal, vouchers, track recording and arrival alerts. Remove the app's copies: the 开始导航 button, the app's turn-by-turn sheet and island over THIS game, and the repeated rows in 更多. Do not remove navigation from Monopoly.
- Keep what the owner asked for on 12-19 and the game lacks: 队伍广播 (50 characters, 5 per player and session, whole session once per 10 minutes, director can switch it off), 队伍位置, 联系主办 / 联系商家, 同行者榜, hold 3 s to end. They move into one round 队伍 button at the bottom left and one sheet. Without a team the sheet has only 联系商家 (when a number exists) and hold to end.
- Proof that the copies overlap: with the game embedded, the app's island hides the game's own island text, 开始导航 covers the companion button and 广播 covers the title. So hide the app's in-app island for Orienteering / play-session only. The real Live Activity (lock screen, other apps) and Monopoly stay as they are.
- Agreed with the games lead: in `L19GameShell.swift` edit only `L19GamePlayHUD` and the one `islandLive` condition. The branch is rebased on #631 after batch 3. Keep the `onNav` callback and `webLive`: turn data must still reach the real Live Activity. The review-only nav states use the same island view, so hide it by page and do not delete it.
- A received message shows for 6 s above the button, tap opens the sheet, light haptic. Keep every existing rule, server call and test for broadcast.
- Pages `play-nav`, `theme-picker` and `theme-editor` are retired: list every link to them and the replacement; do not delete the files in this PR.

### run-report — phones C1 and C2 (本局战报)
Native: `CheinUI/Sources/L05Journey/JourneyReport.swift` (`JourneyReportPage`); new views in new files (`JourneyReportRoute.swift`, `JourneyReportScrubber.swift`). Prototype: `journey-report` in `proto/pages/roam-journey/journey.js`.
- Keep all fields and states of the current page (it follows the mini-program): result, nodes done, time, score, rank, hint deduction, bag, memory, seats, node list with photos, 结算 and 分享, in-progress, legacy, loading, error, signed out, missing.
- The new part is the top: a flat dark map of the walked route and a ruler with one mark per stop. Dragging follows the finger 1:1, release settles on the nearest stop with a spring that keeps the finger's speed and can be caught again, with one light haptic per stop. Map marker, photo, name and time change together. VoiceOver: the ruler is an adjustable control ("第 3 站，慎成里…，14:26"). Also give it previous / next through that control.
- Route source, in this order: the saved track, else a walking route between the stops' coordinates, else only the stops. No coordinates at all → no map; the page starts with the title and the three numbers.
- Times come from the memory timeline (本局回忆) moments. No time → show only the stop number.
- Pages `play-recap` and `game-recap` are retired: list every link and point it to `journey-report`; do not delete the files in this PR.
