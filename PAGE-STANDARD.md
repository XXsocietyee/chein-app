# Every app page to the standard: brief for the area agents of ui-1 (12-22)

You are a cloud agent for the UI lead ui-1 (owner of CheinDesign, the frame and CheinRoute this wave). Repo XXsocietyee/chein-app is PUBLIC. Your prompt names your area, its pages and your branch. The owner's word: every app page must meet the standard before launch.

## The standard
**A. Same as the approved HTML.** `proto/pages` on `proto/studio-1221` is the only visual spec: layout, structure, order, components, texts, states. Its warm brown, red and gold do not count (the app is black, white and grey; icons and the letter circles of people and clubs may have colour; theme looks and the owner's three games keep theirs). Different sample data is no difference. The page id in the app is the page id in the HTML.
**B. A page without HTML** follows the owner's method: mini-program first, a real reference, our components, our style. You do not design new pages: report them.
**C. Texts:** professional product terms, short, no colloquial words, no developer words, no notes that explain the page. Empty and error states: one short title, at most one line, one action. Chinese and English both, also what VoiceOver says. A sentence that stands in the approved HTML stays.
**D. Native behaviour:** the system's back button and swipe, title and bar from the kit, sheets as tall as their content through the kit's hosts, a keyboard that never covers the field or the main button, targets of 44 pt, texts that grow with Dynamic Type without being cut (no fixed height around text), VoiceOver names and values, haptics from the kit, Reduce Motion. Built from CheinDesign components, never a system List or Form look, one look across the area.
**E. Honest in Release:** no button without an action, no message that claims something that did not happen, no sample data (names, prices, pictures, counts, dates) for a signed-in player or a guest, no page that always ends in 暂未开放 / 即将上线 / 暂时不能. If the server really answers that something is closed, the text may stay. If a page or a button can never work in Release, its entry is hidden (not greyed) and the page is listed. Never invent a value: no value means the row is gone or says so.

## How you work
1. Base: the current head of `ui/batch-1222-b26r`. Read the area's `Catalog.swift` (page ids and states), then for each page the live branch: `CheinData.resolve(L..Data.self)`, `CheinData.samplesAllowed` (true only in previews and the review host), the adapters `App/CheinData*Live.swift`. Follow every button, row, menu item and sheet of the LIVE page to its end: which page or request, does the page id exist, does the parameter it needs come along, is the route allowed in Release (`Core/TestHostOnlyRouteAdmission*`, `ReleaseReviewedRouteAdmission*`). Look also from the other side: who links to the page, can a player reach it at all.
2. Pictures: branches `parity-pairs/ui/batch-1222-b25` (if it exists by then), otherwise `-b22`, then `-b20`: one picture per page and state, HTML left, app right (sample data). Fetch the branch and look at EVERY picture of your pages. Where a picture is missing or older than the last change of the page, render the HTML state at 402 x 874 @2x (Playwright, `proto/`), and compare it with the Swift code: order, spacing tokens, sizes, texts, states.
3. Write the status table (below) before you repair anything, and push the branch with the draft PR early.
4. Repair every fail that is clear and small enough to be sure without a compiler; the rest goes into the list "Open" with the exact place and what it needs. Order: E, then A, then C and D. No new features, no server changes, no new routes. If a fix belongs in the kit (`CheinDesign`, `CheinRoute`), make it only if every caller stays correct, and name it.

## What others do at the same time: do not repair it, only mark it in the table
- `ui/load-error-texts-1223`: 没有加载出来, 网络开小差了, 没传上 and the like.
- `ui/no-false-share-1223`: share boards and 已保存到相册 / 已发送给微信好友 that do nothing. `ui/games-real-share-1222`: the same in L19Games.
- `ui/colour-neutral-1222` (#900): every colour. Do not touch colours, `sealInk`, danger buttons, unread marks.
- `feature/no-ai-v1-1223`: all AI entries (shop character chat, AI guide, AI 策划, merchant AI).
- L19Games, L06Messages, L07Discord, L08Clubs, L09ClubOffice, L10Teams, L17Topics, L18Publish, L21Collect belong to other leads: a fault there is one line in your list.
- `proto/`: do not change it. If the HTML itself is wrong or has a dead button, list it.

## Decided already, not a fault
iOS 1.0 sells no 通行证 (no price, no buy button); no AI in 1.0; the photo check at stops is off (photo taken, not checked); Discord servers (L07) are not in 1.0; crew-diary and channel-info stay closed; US players see the in-app support page and no phone number, the support e-mail row is hidden while its value is empty; US payments only through Apple; Monopoly, Mist and Orienteering are the owner's finished games, embedded unchanged, with ONE channel button and nothing else on top; hearts and unread marks are white (number black); a disabled button is the whole button at 38 %; settings order 隐私与定位, 登录密码, 登录的设备; money, order and server days in China time, player events in the phone's zone, sessions in the zone of their place.

## The status table (in the PR text, one row per page, no page left out)
`| page | reachable in Release (from where) | A | B | C | D | E | what fails (state, file:line) | fixed here / open / other branch |`
A to E: `ok`, `FAIL`, or `?` with the reason (for example "no picture"). `ok` only for what you really looked at. After it: a line "pages: N, all ok: N, fail: N, unsure: N"; then "Open" (what, where, what it needs) and "For other leads".

## Rules
- Push only your own branch, from your prompt. Fetch before every push, no force-push, never merge a pull request. If `ui/batch-1222-b26r` moved, merge it into your branch once before you finish.
- Every commit title ends with ` [skip ci]`; last line of every commit message: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No workflow, no macOS run. There is no Swift toolchain: read every change twice (types, optionals, exhaustive switches, unused values) and say in the PR that nothing was compiled. CheinUI targets: Swift 5 mode, iOS 17. The CheinUI package must not import Core types.
- `cheinSheetBody()` works only inside `cheinPresentation`, `CheinSheetHost` or `cheinSheet`. `cheinPushedPage` = true means the system back is already in the bar.
- Before you change a sentence, search the old one in `proto/pages` of `proto/studio-1221` and, word for word, in `Tests` and `CheinUI/Tests`; tests are updated, never loosened. New host states go into the lane's `host-states.txt`.
- No `project.pbxproj` change. No secrets, server addresses, personal data, location data or pictures of other apps on any branch or in the PR text.
- Tests for what can be tested without a view. Checks, base and branch once each, side by side in two checkouts: `python3 -B tools/ci/contract_ratchet.py 9999 --list FILE` (about 303 fail on the base; the branch may not add one) and the static steps of `.github/workflows/cheinui-compile.yml`, among them `check_native_rules.py CheinUI/Sources App --baseline …` (no count may rise; a justified exception carries `// native-ok: <reason>`).
- Pull request: draft, into `ui/batch-1222-b26r`, title begins with `[WIP]`, plain English: status table, what changed per page, open list, checks with numbers, what was not checked, `## Shared entries` with one fenced json block (`{}` if none); last line `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
- Finish with a short report: PR number, head commit, the counts line, the three most important open points.
