# Column D: native behaviour of every ui-1 page (batch 28, 12-24)

You are a cloud agent of the UI lead ui-1. Read `PAGE-STANDARD.md` on this branch first (rules, checks, how to push, PR form). This file says what is different. Your prompt names your half and your branch.

**Base:** `origin/ui/batch-1222-b27` (356f2834e or newer). **PR:** draft, into `ui/batch-1222-b27`, title `[WIP] Native behaviour: <your half>`.

## The seven checks
Read the LIVE page (the code a signed-in player or a guest gets), its sheets included. Each check is `ok`, `FAIL` with file:line, or `-` when the page has nothing of the kind.

1. **Back.** Pushed pages use the system's back button; the edge swipe works (no hidden bar without the kit's swipe, no drag gesture at the left edge that eats it). A page with unsaved input may ask first. Sheets have their close button where the kit puts it.
2. **Sheets.** Height follows the content through the kit's hosts (`cheinSheet`, `cheinPresentation`, `CheinSheetHost`), no fixed detent that cuts text or leaves a big empty area, long content scrolls, pull down closes unless something is being sent.
3. **Largest text (AX5).** Every text style scales. No fixed height around text, no `lineLimit(1)` on a text the player must read in full, rows with two columns stack, the main button stays reachable, nothing is limited with `dynamicTypeSize(...)` except pure decoration (stamps, seals, map pins).
4. **VoiceOver.** Every button that shows only an icon or a picture has a name in both languages. State is a value or trait (chosen, on, count), not only a colour. Decoration is hidden. A card with one action is one element. A custom slider, rating or drag has an adjustable action or a button that does the same.
5. **Haptics.** Only through the kit (`cheinHaptic`, `CheinHaptics`), which obeys 触感反馈. PR #1058 repairs the direct calls; only list what it does not cover.
6. **Keyboard.** The field in use and the main button stay visible, a scroll or a tap outside closes the keyboard, the return key does the right thing, the right keyboard type and content type are set.
7. **Pull to refresh.** Every page whose list or numbers come from the server and can change while the player is away has `.refreshable`. It reads again and keeps the shown content while reading; a failed read keeps it too and says 加载失败 once. Not on: forms, settings switches, pages with one fixed record, pages inside a running play, full-screen maps, sheets.

## What you do
1. Write the table for ALL pages of your half first and push it in the PR text: `| page | 1 | 2 | 3 | 4 | 5 | 6 | 7 | D | what fails (file:line) | fixed here / after #PR |`. `D` is `pass` only when no check fails.
2. Then repair, one page per commit, pushed at once. Order: 1, 6, 4, 3, 2, 7.
3. **Files that another open branch changes:** `git diff --name-only 3abe46617 origin/<branch>` for `ui/std-roam-open-1224`, `ui/std-poi-parts-1224`, `ui/links-next-1224`, `ui/journey-invite-live-1224`, `ui/kit-28-1224`, `ui/dead-ends-account-1224`, `ui/dead-ends-frame-1224`. Look again before every repair. Do not edit such a file: put the row in the table as `after #<PR>` with the exact change needed.
4. No look changes: spacing, colours, texts and order stay as in the approved HTML. New VoiceOver names are short and professional, in Chinese and English.
5. A repair in `CheinDesign` or `CheinRoute` only when every caller stays right; otherwise list it.
6. A test for each kind of repair that can be tested without a view, or one source guard per rule for your pages (for example: pages with a server list have `.refreshable`).

## Halves
- **A, branch `ui/native-d-a-1224`:** modules L01Frame, L03RoamLive, L04Passport. Pages: home, roam, clubs, post-feed, template, me, login, onb-hero, onb-location, onb-stamp, onb-account, invite-resume, safety-share, privacy-nearby, roam-start, roam-session, roam-map, roam-nearby, poi-detail, official-routes, official-route, place-card, roam-passport, roam-history, roam-record, city-stamp, citynode-code, tools-monthly-recap, tools-goals, tools-anniversary, tools-export, passport-sets, stamp-set, stamp-earn, set-reward.
- **B, branch `ui/native-d-b-1224`:** modules L05Journey, L15Account, L16Growth and the play kits in L20Play. Pages: journey-report, journey-landing, journey-seats, journey-promo, journey-settle, journey-xmas, journey-xmas-city, p3-badge-wall, p3-badge-3d, p3-stamp-album, p3-stamp-camera, p3-object-cards, game-recap, profile-edit, crop, user-profile, follow-list, address-list, address-edit, settings, login-password, about, marketing, privacy, consent-record, legal, deregister, signed-in-devices, my-data-copy, support-requests, age-gate, minor-mode, guardian-auth, app-update, character, orient-score, badges, badge-3d, growth, leaderboard, video-bounty, collection-book, report, report-list, report-detail, complaint, appeal, invite, play-story, play-chapter, play-kit, play-arrive, play-scan, play-proof, play-lead, play-sensor, play-merchant, play-circle, play-hub, play-recap, fe-play, free-explore, poi-challenge, playkit-holder, station-reveal, ar-reveal.

`play-story` and `play-chapter` are being changed by the games lead: check them, repair nothing there. `channel`, `im-*`, `impact-*` and widgets belong to ui-3.

## End
Last push: the full table, the line `pages: N, D pass: N, fail: N, after another PR: N`, what was not checked, `## Shared entries` with one json block. Then a comment on your PR with the head commit and that line.

## Rules since 07:30 UTC (read these last, they win)
- **Batch 28 closes on 12-24 at 19:00 UTC.** Push early. Write "final: <commit>" in the PR text by 17:00 UTC; what is not done by then goes into "Open".
- **Base of half B:** `origin/ui/batch-1222-b28`, PR into `ui/batch-1222-b28`. It holds 27 and everything approved so far.
- **Finished branches are yours to build on.** #1060 `ui/dead-ends-frame-1224` (8e9d739be), #1056 `ui/dead-ends-account-1224` (bcf0c148b) and #1058 `ui/kit-28-1224` are final. Merge them into your branch (commit title with [skip ci]); after that you may repair the files they change, so their rows no longer wait. Still moving: #1057 roam, #1063 place page, #1066 links, #1071 journey invitations. When one of them says "final", merge it too and do its rows.
- **A page that shows 此功能暂不可用 or 暂未开放 in the released app** gets `closed in 1.0` in the D column, with the line that closes it. Then look for a button in the live app that still leads there and list it: that button is a dead end.
- **Pictures.** One line in the PR text, alone on its line, exactly in this form: `Pictures: page-id page-id@state page-id@live`, with the pages you changed. A second line `Pictures-ax5: page-id@live` names the pages to be photographed at the largest text size: every page where you repaired check 3 and every page you could not judge by reading (`?` in check 3). Write both lines without the backticks. Do not leave a `?` in the table without either a picture in that line or the question that has to be answered.
- **Half B also:** the 分享 button in the head of a player's profile (`L15Account/UserProfileScreen.swift` ~265) shares the general app link. A share must carry the thing on the page. Use the profile's own public link when one exists that parses back (`pages/userinfo/userinfo?userId=`, as the link table and `PublicContentShareLink` / `CheinShareLink` build links); if none exists, the live page draws no 分享.
