# Every app page to the standard: brief for the area agents of ui-1 (12-22)

You are a cloud agent for the UI lead ui-1 (owner of CheinDesign, the frame and CheinRoute this wave). Repo XXsocietyee/chein-app is PUBLIC. Your prompt names your area, its pages and your branch. The owner's word: every app page must meet the standard before launch.

## The standard
**A. Same as the approved HTML.** `proto/pages` on `proto/studio-1221` is the only visual spec: layout, structure, order, components, texts, states. Its warm brown, red and gold do not count (the app is black, white and grey; icons and the letter circles of people and clubs may have colour; theme looks and the owner's three games keep theirs). Different sample data is no difference. The page id in the app is the page id in the HTML.
**B. A page without HTML** follows the owner's method: mini-program first, a real reference, our components, our style. You do not design new pages: report them.
**C. Texts:** professional product terms, short, no colloquial words, no developer words, no notes that explain the page. Empty and error states: one short title, at most one line, one action. Chinese and English both, also what VoiceOver says. A sentence that stands in the approved HTML stays.
**D. Native behaviour:** the system's back button and swipe, title and bar from the kit, sheets as tall as their content through the kit's hosts, a keyboard that never covers the field or the main button, targets of 44 pt, texts that grow with Dynamic Type without being cut (no fixed height around text), VoiceOver names and values, haptics from the kit, Reduce Motion. Built from CheinDesign components, never a system List or Form look, one look across the area.
**E. Honest in Release:** no button without an action, no message that claims something that did not happen, no sample data (names, prices, pictures, counts, dates) for a signed-in player or a guest, no page that always ends in 暂未开放 / 即将上线 / 暂时不能. If the server really answers that something is closed, the text may stay. If a page or a button can never work in Release, its entry is hidden (not greyed) and the page is listed. Never invent a value: no value means the row is gone or says so.

## How you work
1. Base: the current head of `ui/batch-1222-b27`. Read the area's `Catalog.swift` (page ids and states), then for each page the live branch: `CheinData.resolve(L..Data.self)`, `CheinData.samplesAllowed` (true only in previews and the review host), the adapters `App/CheinData*Live.swift`. Follow every button, row, menu item and sheet of the LIVE page to its end: which page or request, does the page id exist, does the parameter it needs come along, is the route allowed in Release (`Core/TestHostOnlyRouteAdmission*`, `ReleaseReviewedRouteAdmission*`). Look also from the other side: who links to the page, can a player reach it at all.
2. Pictures: the newest are on `parity-pairs/ui/batch-1222-b25` (since 12-23), then `-b22`, then `-b20`: one picture per page and state, HTML left, app right (sample data). Fetch the branch and look at EVERY picture of your pages. Where a picture is missing or older than the last change of the page, render the HTML state at 402 x 874 @2x (Playwright, `proto/`), and compare it with the Swift code: order, spacing tokens, sizes, texts, states.
3. Write the status table (below) before you repair anything, and push the branch with the draft PR early.
4. Repair every fail that is clear and small enough to be sure without a compiler; the rest goes into the list "Open" with the exact place and what it needs. Order: E, then A, then C and D. No new features, no server changes, no new routes. If a fix belongs in the kit (`CheinDesign`, `CheinRoute`), make it only if every caller stays correct, and name it.

## What others do at the same time: do not repair it, only mark it in the table
- `ui/load-error-texts-1223`: 没有加载出来, 网络开小差了, 没传上 and the like.
- `ui/no-false-share-1223`: share boards and 已保存到相册 / 已发送给微信好友 that do nothing. `ui/games-real-share-1222`: the same in L19Games.
- `ui/colour-neutral-1222` (#900): every colour. Do not touch colours, `sealInk`, danger buttons, unread marks.
- `feature/no-ai-v1-1223`: all AI entries (shop character chat, AI guide, AI 策划, merchant AI).
- L02Discover, L06Messages, L07Discord, L11Checkout, L12Passes, L13Orders, L14Wallet (ui-3), L08Clubs, L09ClubOffice, L10Teams, L18Publish, L21Collect and quest-cert (ui-2), L17Topics (both), L19Games except play-story and play-chapter (games) belong to other leads: a fault there is one line in your list.
- `proto/`: do not change it. If the HTML itself is wrong or has a dead button, list it.

## Decided already, not a fault
iOS 1.0 sells no 通行证 (no price, no buy button); no AI in 1.0; the photo check at stops is off (photo taken, not checked); Discord servers (L07) are not in 1.0; crew-diary and channel-info stay closed; US players see the in-app support page and no phone number, the support e-mail row is hidden while its value is empty; US payments only through Apple; Monopoly, Mist and Orienteering are the owner's finished games, embedded unchanged, with ONE channel button and nothing else on top; hearts and unread marks are white (number black); a disabled button is the whole button at 38 %; settings order 隐私与定位, 登录密码, 登录的设备; money, order and server days in China time, player events in the phone's zone, sessions in the zone of their place.

## Faults that review has found already (code of batch 26r at e805eec98); repair them first, in the area that owns the page
- **roam, most important:** `poi-detail`: `L03Entry.resolve` answers `.missingPOI` for every hosted call (`L03RoamLive/L03Chrome.swift` ~391; the test `L03RoamLiveTests/Contract.swift` ~45 pins it). Merchants from the search, merchants on the search map and liked places open this page, so a player always ends on 找不到这个节点. The page must load the real place from the id it is given (look at how `place-card` and the App adapters read a place), with loading, not found and error states; the test then pins the right behaviour.
- **roam:** `roam-record`: a row in 漫游记录 opens the OLD record screen (`L04Passport/L04Chrome.swift` ~421). It must open the page of the approved HTML with the real record.
- **account:** `member-profile/<id>` opens the OLD profile (`App/QuestifyApp.swift` ~568) from posts, chats, club members and followers. Other players must see the profile page of the approved HTML (`user-profile`) with live data and the actions follow, message, report and block that work today. Nothing that works in the old page may get lost.
- **journey:** `journey-landing`, `journey-seats` and `journey-settle` always say 链接已失效 inside the app (`L05Journey/Flow.swift` ~43); `L19Games/L19Xmas.swift` ~321 pushes `journey-landing`; the report hides 结算 already.
- **frame:** `login`: the links to the agreements are underlined in the HTML, not in the app.
- **journey:** `journey-report@play-modules`: the list runs under the clock at the top.
- **play kit:** `play-kit`: 答案与容差都不下发 and 目标是商家配的，玩家改不得 are developer words. Replace them with a short product text or take the line out, and list the same lines of the HTML for me.
- **all:** `city-stamp`, `poi-challenge` and `complaint` can show 暂未开放: prove that a live player never lands there, or hide the way in.

## The status table (in the PR text, one row per page, no page left out)
`| page | reachable in Release (from where) | A | B | C | D | E | what fails (state, file:line) | fixed here / open / other branch |`
A to E: `ok`, `FAIL`, or `?` with the reason (for example "no picture"). `ok` only for what you really looked at. After it: a line "pages: N, all ok: N, fail: N, unsure: N"; then "Open" (what, where, what it needs) and "For other leads".

## Rules
- Push only your own branch, from your prompt. Fetch before every push, no force-push, never merge a pull request. If `ui/batch-1222-b27` moved, merge it into your branch once before you finish.
- Every commit title ends with ` [skip ci]`; last line of every commit message: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No workflow, no macOS run. There is no Swift toolchain: read every change twice (types, optionals, exhaustive switches, unused values) and say in the PR that nothing was compiled. CheinUI targets: Swift 5 mode, iOS 17. The CheinUI package must not import Core types.
- `cheinSheetBody()` works only inside `cheinPresentation`, `CheinSheetHost` or `cheinSheet`. `cheinPushedPage` = true means the system back is already in the bar.
- Before you change a sentence, search the old one in `proto/pages` of `proto/studio-1221` and, word for word, in `Tests` and `CheinUI/Tests`; tests are updated, never loosened. New host states go into the lane's `host-states.txt`.
- No `project.pbxproj` change. No secrets, server addresses, personal data, location data or pictures of other apps on any branch or in the PR text.
- Tests for what can be tested without a view. Checks, base and branch once each, side by side in two checkouts: `python3 -B tools/ci/contract_ratchet.py 9999 --list FILE` (about 303 fail on the base; the branch may not add one) and the static steps of `.github/workflows/cheinui-compile.yml`, among them `check_native_rules.py CheinUI/Sources App --baseline …` (no count may rise; a justified exception carries `// native-ok: <reason>`).
- Pull request: draft, into `ui/batch-1222-b27`, title begins with `[WIP]`, plain English: status table, what changed per page, open list, checks with numbers, what was not checked, `## Shared entries` with one fenced json block (`{}` if none); last line `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
- Finish with a short report: PR number, head commit, the counts line, the three most important open points.

## Play buttons need an id (review, 12-22 18:11 PST)
The play page needs `activityId` or `topicId` in the push (`CheinAppRoot`, `L19RootParams`); without one a real play shows 链接已失效. `TicketViews.swift:1084` does it right. For each button that opens it: pass the id the page already has, or hide the button in Release when there is none. Known places: `L16Growth/CharacterPage.swift:100` (开始游戏并建卡), `L05Journey/JourneySeats.swift:59`, `L01Frame/Shell.swift:293`, and in L20Play `Hub.swift:337`, `Team.swift:657`, `Fid5Circle.swift:39,60`, `Arrive.swift:170-185,825` if a live player reaches them.

## Save your work as you go (12-24)
All agents were stopped by a usage limit on 12-23 at 02:20 UTC, and what was not pushed was lost. So: commit and push after EVERY page you finish, not at the end, and keep the status table in the PR text up to date with each push. First look whether your branch and your PR exist already; if so, read the PR text and continue from there, never start again.
The owner's newest word (12-23): completing the UI comes first, everything else waits. No side work.

## Additions per area (12-24)
- **account:** the row 发票 in the settings (`L15Account/SettingsScreen.swift`) opens `invoice-list` also where invoices are closed. Show it only when `L15SettingsSource.data?.settingsHelpAvailable("invoice-list") ?? true`; the L15 live adapter answers false for `invoice-list` when `session.makeInvoiceLaunchPresentation() == nil` (the same check as `L13OrdersLive.invoicesOpen` in #948). US players never see the row.
- **journey:** found before the stop: the cell 同行邀请 on `xmas-intro` (`L19Games/L19Xmas.swift` ~321) pushes `journey-landing` without a token, so the page can never load; that cell belongs to games, so list the exact line for them, and make `journey-landing` / `journey-seats` / `journey-settle` read the token or registration id when it comes along (a real invitation link brings one, see `Core/CheinDeepLink.swift` and `Core/InboundLinkCatalog*.swift`). `crew-diary` has only sample entries (`L04Passport/ToolsPages.swift` ~138): closed in 1.0. `journey-report@play-modules` scrolls to its end only in the review host.
- **frame:** two points of review on #950: (1) sharing a post sends only the name 城瘾 and the app's own link (`L01Frame/Shell.swift`, opened from the feed); send the post's own link, as the feed's menu already builds it (`L01PostFeed.swift`, `pages/square/detail/index?id=`). (2) The rows 苹果地图 / 高德地图 / 腾讯地图 in `L01Frame/L01HomeFeed.swift` ~644 say 正在打开… and open nothing: open the real map address the way other pages do, and leave out an app that is not installed. #950 touches the same files; merge its head `261068bef` into your branch first.
- **profile of other players:** `L15Account/UserProfileScreen.swift` ~514 shares a post with the app's link: use the post's link in the same way. Merge the head of #950 (`261068bef`) into your branch first.
- **all:** a page no live player can reach is `closed in 1.0` in the table, with the proof; it needs no repair.

## Pictures for 27: show the live page (coordinator, 12-24, holds for every area)
A picture of the sample page proves nothing when the real app draws its own live view for the same page. For each such page add a picture state `<page>@live`: the REAL live view with scripted, real-looking answers (no real person, address or place data of a player), DEBUG only, never in Release. Examples: `channel` (`L01Frame/U3ChannelLiveSample.swift`, `Catalog.swift` ~184) and `im-chat` (`L06Messages/U3ChatLiveSample.swift`). Add the state to the lane's `Catalog.swift` and `host-states.txt`. In the PR text a section `Pictures for 27`: the `@live` states first (review judges these), then the sample states you changed.
