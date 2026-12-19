# QA-CROSSLANE-1219: cross-lane sample leaks in real flows (App Store 2.1)

Lane `qa-crosslane`, branch `qa/crosslane-1219` (from `origin/qa/sample-audit-1219`). It covers the "Unresolved" items in `handoff/QA-SAMPLE-AUDIT-1219.md` and open items 11 and 13 in `docs/questify-2026/RELEASE_SAMPLE_AUDIT.md`. There is one commit per item. No simulator or local xcodebuild was used. The compile check ran only through `cheinui-compile.yml`.

The rule used everywhere: the local sample may run only for a theme's 本地试玩 or where `CheinData.samplesAllowed` is true. That means a Debug build with no live session (previews, CheinHost, tests). Release and the signed-in TEST app never run it.

## Items

| # | Commit | What changed | Evidence |
|---|---|---|---|
| 1 | `0dbaf848a` | L19/L20: live builds never run the local sample game | COMPILED (CI) |
| 2 | `b7679db84` | L20 Arrive: no fake recognition outside previews | COMPILED (CI) |
| 3 | `d08c17cf7` | System share sheet instead of fake share toasts (L17, L11Checkout) | COMPILED (CI) |
| 4 | `0aaf30fc8` + fix `78fde54c3` | L16 report detail reads the report before drawing a frame | COMPILED (CI) |
| 5 | `5581712d0` | L18 publish-activity: live place search and signed-in self row | COMPILED (CI) |

### 1. L19Games / L20Play local games (`0dbaf848a`)

- `monopoly`, `city-fog` and `orienteering`:
  - With an `activityId`/`topicId` they open as `play-session`. That is the server-driven run (`L19LivePlay`, crit-play's `PlayExperienceCoordinator` path).
  - Without one they show `CheinUnavailable` with 返回.
  - `L19Games.localGames`, `L19Session.init`, `L19Root.page`.
- `play-session`:
  - The `#if DEBUG` exception that kept the local game with a live provider is gone.
  - With no scope, or no provider outside previews, the page shows the `missing-param` mask (链接已失效).
  - It starts in `loading` on init and on `go`, so no frame of the local game is drawn before the read.
- `xmas-intro` / `xmas-hunt`: when hosted outside previews, every state opens `journey-xmas` (L05 live page; the old xmas screen for guests).
- `play-hub`: hosted outside previews, it routes to `ticket-wallet`. Real plays start there, because 开始游戏 carries the scope.
- `play-kit`, `play-sensor`: `CheinUnavailable` outside previews (`L20Play.previewOnly`, router gate in `L20Play/Chrome.swift`). That file belongs to crit-play; the change is limited to the router, not the share sheet.
- `play-circle`: no code change was needed. It forwards `topicId` to `play-session`, which now always takes the live read or the mask.

Verify on the simulator (TEST, signed in):
- Home or 漫游 → 开始漫游 should open 票夹, not the hub with game cards.
- Open `monopoly` / `city-fog` / `orienteering` via the L20 hub link or a deep link with no topic: you should see 暂未开放.
- 票夹 → 开始游戏 should show the live station list, with no 本地试玩 tag.
- A theme picker → 试玩 should still run the local game. That is the theme preview.
- Christmas entry should open the journey-xmas page.

### 2. Arrive fake recognition (`b7679db84`)

- `play-scan`:
  - The shutter opens the real scanner sheet: `l20Scanner`, which is scan-entry's `NativeQRScanner`.
  - Without a camera, the sheet offers 手动输入.
  - The 0.9 s sleep-then-success runs only in previews, and so does the manual 确认到达 fake success.
  - A live code goes through the journaled `/api/play/checkin` (crit-play's path, unchanged).
- `play-arrive` and `play-proof` show `CheinUnavailable` outside previews. Their seal, random pending/pass and random photo score are all scripted.
- `play-scan` without the live provider (and not a preview) also shows `CheinUnavailable`.
- Real arrival is the L19 live-run stop sheet: 我已到达, which calls `/api/play/arrive`, plus 扫现场的码 and 输入现场编号.

Verify on the simulator:
- In a live run, open a stop and tap 扫现场的码: the camera scanner (or its fallback) should open, and no success should appear by itself.
- A direct `play-arrive` / `play-proof` link should show 暂未开放.

### 3. Share (`d08c17cf7`)

- New `CheinDesign/CheinShareTargets.swift`:
  - `CheinShareTargets` is a `ShareLink` carrying the page's text, plus the public link or image. WeChat, Moments and Messages come from the system sheet.
  - 复制链接 shows only while `CheinShareLink.base` (`QUESTIFY_SHARE_BASE_URL`) is set. It is empty today, so it is hidden.
  - `CheinPhotoSave` renders a view and saves it with add-only Photos access.
- L17:
  - The stage share sheet uses it, so the 微信好友 / 朋友圈 / 复制链接 / 生成海报 / 保存图片 toasts are gone.
  - Topic poster 分享到… now opens the same share sheet. Before, it was a toast menu for WeChat, Moments, 小红书 and the link.
  - Poster 保存到相册 renders the poster into Photos instead of sleeping and toasting.
  - The shelf context menu's 复制链接 copies the real link and is hidden while there is no base.
  - The unused fake `L17ShareSheet` is removed.
- L11Checkout: both share surfaces share the activity name. These are `Chrome.swift` `L11ShareSheet` and the sheet host's `.share`.
  - The activity itself is still L11's fixture when routed natively (audit item 14, L11 owner).
- L20: `Chrome.swift` `ShareSheet` was already the real `L20ShareActions` (crit-result), so nothing changed there.
  - The fixture poster sheets (CY-FE01) live only in `fe-play`, which hosted builds route to `order-list`.

Verify on the simulator:
- Topic detail → 分享 should open the iOS share sheet with "城瘾 · <title>".
- Topic detail → 分享海报 → 分享到… should open the iOS share sheet.
- 保存到相册 should ask for Photos access and save the poster.
- Activity detail → 分享 should open the iOS share sheet.
- No 复制链接 button should appear anywhere while the base URL is empty.

### 4. L16 report detail (`0aaf30fc8`)

`ReportDetailPage` starts in `loading` whenever a live provider is registered, or samples aren't allowed. It shows only the read report. It never builds the `L16Library.report(id:)` frame first, and the prototype entry appeal sheets don't open.

Release without a provider shows the error state.

The file is crit-safety's; the change is limited to the detail load gate.

Verify on the simulator: 举报记录 → a report should show a skeleton, then the real report, with no sample "r1" content flashing first.

### 5. L18 publish-activity (`5581712d0`)

- Place picker:
  - Live, the 活动地点 sheet is a search: a text field with a 350 ms debounce, showing results, 没有找到, 暂时用不了, or a hint.
  - It goes through the new `L18PublishData.l18SearchPlaces`. `App/CheinDataL18PublishLive.swift` backs it with `PublishingMapKitAdapter.playerPublishing` (Apple Maps local search), the same source the old `ActivityPublishingView` place picker used.
  - The picked name is sent as `addressName`. The wire has no coordinates.
  - The five fixed Shanghai places stay for previews only.
- Self row:
  - The host row shows the signed-in nickname (我 when it's empty) and the host-approved avatar thumbnail.
  - These come from a new `CheinDesign` environment value, `cheinMe`. It is set by L01's existing `cheinCurrentAccount` modifier, with one line in `L01Frame/L01CurrentAccount.swift`.
  - Previews keep 探索者 and the sample avatar.

This needs no HTML review: it wires an existing sheet to a real source. The owner may still want to see the search state in `proto/`.

Verify on the simulator:
- 发布活动 → 活动地点: type "武康路" and you should get Apple Maps results. Pick one and it appears in the field.
- The 合作者 box should show your own nickname and avatar with 主理人.

## QA-044: live topics with no chapters show sample content (`33a9b5a71`, compile fix `b086cdb62`)

- `L17Data` lists (chapters, projects, docs, guide templates, shelf games, themes, topics) fall back to samples only when `CheinData.samplesAllowed` is true, which means a Debug build with no live session. Otherwise an empty or unread live list stays empty. Lookups that took `[0]` of a list that can now be empty fall back safely.
- Topic detail for a live topic with no chapters:
  - The cover and poster line read 「城市 · 类型」 with no "0 章".
  - 节点介绍 and 章节 show 路线还在准备中.
  - The buy sheet's chips only show the live chapter count and hours. They no longer show the hardcoded 3 章 / 约 4 小时 / 3.2 公里 / 中途可暂停.
- Sample merchants, event copy, sessions, brands, teams, reviews and cast were already hidden when live on this branch. If TEST shows them, the build is from a branch without sample-audit's L17 live gating.
- How to verify: open a live topic that has no chapters. You should see no sample description, chapter cards or shops, and no "3 章".

## L10 team poster: sample code and promo (`f99b64289`, QA-037 family)

- `L10PosterSheet` (opened from 队伍详情 / 创建队伍) hardcoded:
  - the code `TEAM-7K3Q-9M`, with a QR and a seal;
  - the offer 新人首单立减 10 元;
  - a fake share list that copied the sample code;
  - a 保存到相册 that only waited and showed a toast.
- Outside a Debug build with samples (`CheinData.samplesAllowed`):
  - The code, QR, offer and seal are hidden.
  - 分享到… opens the system share sheet.
- 保存到相册 now renders the poster into Photos with `CheinPhotoSave` in every build.
- Hosted live team pages are `TeamDetailLiveView` / `TeamCreateLiveView`, which have no poster. This is the same routing as `native/launch-1217`, so the gate is a backstop.
- How to verify:
  - In a Release or live build, open any path that reaches 分享海报. You should see no TEAM- code or 立减 offer.
  - 分享到… should open the iOS share sheet.

## Checks

- Contract checks were run with `python3 -m unittest`, since pytest isn't installed:
  - `test_release_sample_pages` passes (12 tests).
  - Seven other suites that mention changed file names were also run. `test_cb50_error_catalog`, `test_design_system_component_contracts`, `test_global_chrome_domain_contract` and `test_native_presentation_reuse` fail on the same tests at the base `origin/qa/sample-audit-1219`, so none of the failures are new.
- Compile: see CI below.

## Not done / for other lanes

- L20 `fe-play` poster sheets still show fixture text in previews. They are unreachable when hosted.
- L17 image-viewer 保存图片 (`Templates.swift`) still toasts without saving. It isn't a share target.
- L17 broadcast and QR sheets are already replaced live by `L17SampleOnlySheet`.
- L11 activity fixture when routed natively: audit item 14, L11 owner.
- Owner: `QUESTIFY_SHARE_BASE_URL` is still empty, so every copy-link target is hidden.
- Owner (from crit-play): please confirm that the play hub goes to 票夹 and the hosted games are unavailable. The WebView game remains only for a theme's 本地试玩.

## CI

- The first run on `5581712d0` failed with one error: item 4's retry edit had also hit the report list page. `78fde54c3` puts that line back.
- The compile check is green on `78fde54c3`, which has all the code in this branch: https://github.com/XXsocietyee/chein-app/actions/runs/50472508655. Only this report changed after it.
- QA-044: the compile check is green on `b086cdb62`: https://github.com/XXsocietyee/chein-app/actions/runs/50482045743. The first run on `33a9b5a71` failed because the buy-sheet chips helper was in the wrong struct.
- L10 team poster: the compile check is green on `f99b64289`: https://github.com/XXsocietyee/chein-app/actions/runs/50486733163.
