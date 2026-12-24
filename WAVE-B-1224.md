# Wave B, 12-24: four agents of ui-1

You do **one** section (A, B, C or D; your prompt names it). Read the common rules first, then only your section.

## Common rules
- Read `PAGE-STANDARD.md` and `NATIVE-D-28.md` on the branch `design/ui1-1222`.
- One branch, one draft PR, title starts with `[WIP]`. Push the first commit within 20 minutes. You may push to your own branch only. No merge into a batch.
- Every commit, merge commits too, has `[skip ci]`. No macOS run. No `project.pbxproj`, no `proto/`, no `dice/`.
- The approved HTML (`proto/pages` on `origin/proto/studio-1221`) is the visual spec. Native code handles structure and behaviour. No redesign.
- Texts: short product words, no explanations. A failed pull says 刷新失败，请重试 / `Couldn't refresh. Try again` (no full stop). Before you change a sentence, search for it in `proto/pages`, `Tests` and `CheinUI/Tests`.
- Colours: black, white, grey. Only icons, letter circles and theme pages (Christmas, the owner's games) have colour.
- Static checks, base against branch: contract ratchet, `check_design_names`, `check_duplicate_members`, `check_missing_return`, `check_missing_names`, `check_module_imports`, `check_native_rules --baseline`, `test_kit_haptics_only.py`. No count may rise.
- Nothing can be compiled there. Read every Swift change twice: types, optionals, exhaustive switches, main actor, imports, iOS 17 as the lowest version.
- PR text: a table with file:line, before, after, test; a line `Pictures: page-id page-id@state` (or `Pictures: none`); `Pictures-ax5:` where text sizes change; `## Shared entries` with one fenced json block (`{}` if none); "Open". Say plainly that nothing was compiled. CheinDesign changes: write "U10 lane".
- Last comment: `final: <full commit hash>` and what is open. Later comments of the owner's account that start with `**ui-1:**` are follow-up work for your branch.
- Public repository: no secrets, server addresses, personal data or names; no `@name`; no pictures of other apps.
- Commit trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`; PR text ends with `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.

## A. `ui/lane-back-1224`: one back in the play kit and growth lanes (batch 29)
Base and PR target: `ui/frame-stack-1224` (#1092, head 60e542989). There, pages opened from a tab are system pushes. The section "For other leads" of #1092 lists what the lanes still do wrong. Yours:
1. **L20Play.** Pages of an unframed L20 host swap in place (`L20Play/Catalog.swift` about 153 to 180, `L20Router`). Inside a stack the drawn back stands beside the system back, and the system back leaves the whole lane. Reached from the frame: `play-hub`, `station-reveal`. Best: the swapped pages become real pushes through `CheinLaneStack`, as the other lanes (see `L05Journey/Flow.swift`), with the drawn back hidden on a push. If a page cannot be pushed, use the smaller repair of #1092 (`Catalog.swift:179`: hide the system back while a swapped page is open, system back on the first page) and say why.
2. **L16Growth.** `L16Chrome.swift` about 1297: with a cover or dialog up on a pushed first page, the edge swipe pops the page. Add the gate the pushed pages already have at 1265.
3. Check every other lane of ours (L03, L04, L05, L15) for the same two faults on the first page of a push, page by page, and repair them. L06, L07, L17 belong to other leads: only write them under "Open".
4. Tests for each.

## B. `ui/kit-29-1224`: menus, share and sheets (batch 29, U10 lane)
Base and PR target: `ui/batch-1222-b28`.
1. **A menu opens at the control that was tapped.** `CheinActionsHost` (`CheinDesign/CheinPopupHost.swift`) shows the system `confirmationDialog` at the spot where it is mounted. In about 25 files it hangs on the page, so on iOS 26 the bubble points at the middle or the bottom of the page (seen in `journey-landing@directions`: it covers the page's main button). Mount the host on the control that opens it, or give the kit one small modifier that does this, and use it in **L01, L03, L05, L15, L16, L20**. For L02, L06, L07, L10, L11, L13, L14, L17, L18 write a list with file:line and the control, no change. Keep `bottomEdge` only where no control exists.
2. **Share with a single choice.** In the live app the share sheet often holds only 分享到… and 复制链接 (`CheinShareTargets`). Where the sheet has nothing else (no picture, no preview, no other choice), the tap on 分享 opens the system share sheet at once (`ShareLink`, or the kit's way); the system sheet has copy already. A sheet with a picture or a poster stays. Do it in the kit where possible, call sites in our lanes (L01, L03, L04, L05, L15, L16); list the others.
3. `CheinShareTargets.swift` about line 42 puts the whole link into the copy button's `accessibilityValue`; a referral link is then read aloud letter by letter. Say only the host name or nothing.
4. **One letter-circle palette.** `L01Frame/L01Channel.swift` (`letters`) and `L16Growth/L16G6Kit.swift` (`letters`) repeat the seven values of `CheinLetterColor`. Use the kit's list; the values stay exactly as they are. `L06Lists.groupColors` in `L06Messages/People.swift` may become one line that returns the kit's list. Adapt `test_letter_circle_contrast.py`.
5. `CheinPaperStamp`: an option `shadow: Bool = true`; `L17TkStamp` in `L17Topics/Topics.swift` (about 3617) repeats the kit only because the option is missing. Add the option; leave L17 as it is and note it.
6. Sheets of our lanes (L01, L03, L04, L05, L15, L16, L20) with a plain `NavigationStack` or without any way to close: use the kit's sheet root and Close on the leading side, unless the approved HTML shows a plain title closed by the grabber (then leave it). Check first: `L01Frame/Shell.swift` about 717, `L04Passport/L04SeasonKit.swift` about 167 (`L04RulesSheet`).

## C. `ui/journey-ways-in-1224`: ways into the walk lobby (batch 28)
Base and PR target: `ui/batch-1222-b28` (it has #1071 and #1083). Finish by 16:00 UTC.
1. After a player has claimed a seat on `journey-landing`, nothing leads to the lobby. Read what the old landing did after a claim (`JourneyLandingHost`, `MPParityRoute`) and what the approved HTML shows. If the server's answer names the registration, the page's existing main button after the claim opens `journey-seats` with it. If the claimed guest may not see the lobby (席位管理仅购票人可看), do not lead them there; use the way the old screen used. No new button.
2. **Report row 同行席位.** `L20JourneyReportLink.params` (`L20Play/Explore.swift` about 1382) passes only `activityId` and `topicId`. Pass `registrationId` when the caller knows it (plain digits). Check that the report never uses it to pick a run.
3. **`play-session` drops `registrationId`** (`L19RootParams`, `CheinAppRoot.swift` about 193). Read what the old play screen did with it. If the live play page has a use for it, let it through with a test; if not, write the reason under "Open". **`inviteCode` must not be passed to `play-session`.**
4. **Tickets of 同伴席位** in the wallet still open the old screen. Find the way in (`L13Orders`, the wallet's tap, `NativeSessionLinkIntake.swift`), and open `journey-seats` where the lobby can open. Change only the route, not the look of the wallet.
5. All other senders of `subpackageJourney/pages/seats`, `pages/report`, `pages/landing` and `pages/settle` in `App`, `Core` and `CheinUI/Sources`: a table with file:line and what opens today. Switch those that still open an old screen although the native page is live. `pub=1` links keep their public page.
6. A test for each way in: exact page and parameters; letters in an id are refused.

## D. `ui/english-ui1-1224`: English texts of our pages (batch 29)
Base and PR target: `ui/batch-1222-b28`. The app also launches in the US. The Chinese texts are final: **do not change any `zh`**.
1. Read every English text a player can meet in L01Frame, L03RoamLive, L04Passport, L05Journey, L15Account, L16Growth, L20Play and in the shared kit texts (CheinDesign, CheinRoute). `journey-settle` is done by #1082; leave its two files.
2. Repair what is wrong: word-for-word translations ("Checkout" for 结算 was one; it means the results of a walk), developer words, long explanations, wrong plurals (1 stops), wrong ordinals (1th), wrong names for the same thing on two pages, British and American spelling mixed (use American), missing English (Chinese shown in the English app). Sentence case, no full stop on titles, buttons and toasts.
3. First write a short word list into the PR text (Chinese term, one English term), from what is used most and what reads best: 漫游, 据点, 俱乐部, 主题, 活动, 玩法, 勋章, 印章, 邮票, 藏品, 护照, 战报, 结算, 通行证, 频道, 成长, 声望. Use it everywhere in our lanes. List texts of other leads' lanes that differ, no change there.
4. Texts must stay about as long as before; if one gets much longer, look for a shorter word, because buttons and tiles are narrow.
5. Search `Tests` and `CheinUI/Tests` for each old sentence and change the test with it. Copies of catalogue texts exist: search the whole repository.
6. Small commits per module, so that conflicts stay small. Merge the newest `ui/batch-1222-b28` before you finish.
