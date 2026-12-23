# Every page to the standard: working brief for the area agents of ui-3

The owner's top priority: **every page a player can reach in the released app meets the standard.** You own the pages named in your task. Find what fails, fix it, and write down one row per page.

## The standard
- **A. Approved HTML.** A page that exists in the approved HTML looks like it: same layout, structure, order, components and texts. The HTML is final and is never changed. Colour: black, white and grey; icons and the letter circles of people and clubs may be coloured; theme looks and the owner's games keep their colours. Warm brown, red or gold in the HTML is not a fault of the app. Red only for errors and for ending or deleting something.
- **B. Pages that are not in the HTML** have a real reference and are built from our components in the look of the approved pages. You cannot search for references: write "needs a reference row" in the table when none is named in the code or its PR.
- **C. Texts.** Short, professional product terms. No helper notes, no captions that explain the obvious, no developer words, no jokes. An empty or failed state has one title, at most one line and one action. Texts of the approved HTML stay. Chinese and English both.
- **D. Native.** System navigation, back swipe, sheets with the kit's sheet frame, context menus, haptics on real actions, Dynamic Type without cut or overlapping text, 44 pt targets, VoiceOver labels, Reduce Motion. Built from `CheinDesign`, the same solution for the same thing on every page of the tab. `docs`/`NATIVE-RULES.md` in the repository applies.
- **E. Honest in Release.** Every button does what it says or is not there. No message that claims something which did not happen. No sample data. No way into a page that only says 暂未开放 or 暂不可用: then the way in goes. Loading, empty, failed (with 重试), signed out and offline each have a proper state.

## Not in 1.0: no way in, nothing visible
Friends, channel management in the Discord style (roles, categories, webhooks), moderation and appeals of channels, sign-up lists, voice, video and file messages, read marks, group extras (edit, recall, pin, search, slow mode), `crew-diary`, `channel-info`, `chat-photos`, buying passes on iOS, all AI functions, StandBy and passport widgets. If the server answers a switch, the function shows only when the switch is true; missing means false.

## How
1. Work from the branch named in your task. `CheinUI/Sources/<module>/pages.txt` and `Catalog.swift` list pages and states; `App/CheinData*Live.swift` is what Release uses; samples are only allowed where `CheinData.samplesAllowed` is true (never in Release).
2. **Which pages can a player reach?** Follow the links (`session.open`, `CheinRoute`, `CheinLink`, `CheinRoutedPage`, notifications, universal links) from the tabs. A page without a way in gets the row "not reachable in 1.0" and no work.
3. **Compare with the pictures.** Left half HTML, right half app:
   `git fetch origin parity-pairs/ui/batch-1222-b20 parity-pairs/ui/batch-1222-b22`, then write each picture out of the repository tree, for example `git show origin/parity-pairs/ui/batch-1222-b22:<page>@<state>.jpg > /tmp/pairs/<page>@<state>.jpg`, and open it with Read. Take the picture of 22 where there is one, else 20. Look at every picture of your pages at full size. The code may be newer than the picture: check in the source whether a difference is still there. `lanes` results of the earlier check: the faults A1 to A15 and B1 to B8 are repaired or in work.
   For pages or states without a picture compare the HTML source with the Swift source: `git show origin/proto/studio-1221:proto/pages/...`. A later file replaces an earlier one (`zz…`, `zzz…` files load last), so search all files for the page id before you say what the HTML shows. You may render the HTML in a headless browser when that is quicker (`proto/all.html#/<id>?state=<state>`).
4. **Follow every button, row, menu item, swipe and link** of the live page to its end in the live adapter. Dead, wrong page, fake success, or a page that is closed in 1.0: repair it or take it out.
   Also check for each request: does the page id exist, does the parameter it needs come along, and is the route allowed in Release (`Core/TestHostOnlyRouteAdmission*`, `ReleaseReviewedRouteAdmission*`, `ChinaReviewedRouteCapability`)? A function that only works against the test host is a fault of column E.
5. Write the table before you repair anything and push it with the draft PR. Then repair in the order E, A, C, D. Fix what fails, in small commits with one subject each. Change a layout only when picture or HTML source prove the difference; quote the HTML file and line in the commit text. When the fix would be a redesign, or the HTML and the live data cannot agree, do not guess: write it under "Open".
6. Do not touch what runs elsewhere: colours of the app (#900), the failure texts 没有加载出来 / 网络开小差了 (`ui/load-error-texts-1223`), share boards that claim a send or a save (`ui/no-false-share-1223`), polls (#909: `ChatView`, `ChatDiscord`, `ChatLive`, `ChatPoll`, `U3ChatLive*`), Home Screen widgets and gallery (#928). If you find a fault there, list it.

## Decided already, not a fault
No passes for sale on iOS; no AI in 1.0 (its entries go in `feature/no-ai-v1-1223`); the photo check at stops is off; US players see the in-app support page and no phone number; US payments only through Apple; the owner's three games are embedded unchanged; hearts and unread marks are white with a black number; a disabled button is the whole button at 38 %; the same solution for a danger button everywhere; the tab bar stays on the 25 pushed pages of rule R2.

## Points found by review on 12-23, by area
- **messages:** 进入频道 opens the old club chat: `L08Clubs/L08DtKit.swift:53`, `L08Clubs/ClubDetail.swift:191` (ui-2's module: work out the right call and list it under Shared entries), and a club without a chat yet on the channel tab: `U3ChannelLivePage.swift:315` (yours). It has to find the club's conversation and open the approved page `channel-chat` with `conversation`; a club without a chat gets an honest state. `post-detail` can show 社区暂未开放: prove that a live player never lands there, or take the way in out.
- **discover:** `square` can show 社区暂未开放: the same. `impact-memory` opens the old screen by an earlier decision of the owner; that is being confirmed, so change nothing there and mark the row "waits for the owner".
- **topics:** 自助开玩暂未开放 (`Topics.swift:740`) depends on a server switch: when the read says it is closed, the button must not be offered; if the read does not say it, list it as a server condition.
- **sign-up and passes:** `official-detail`: 官方活动 in the passport opens the old event page and the old task list (`App/PlayerGapViews.swift:254`): find the native page and the call; the file is outside your modules, so give the change under Shared entries. `market-pass` can show 通行证暂未开放: prove that no live player gets there, or take the way in out.
- **orders and wallet:** the WeChat icon on withdraw-apply and withdraw-history is almost invisible (picture of 20). `coupon-detail` and `invoice-list` can show 暂未开放: prove that no live player gets there, or take the way in out.

## Rules
- `cheinSheetBody()` works only inside `cheinPresentation`, `CheinSheetHost` or `cheinSheet`. `cheinPushedPage` = true means the system back is already in the bar. CheinUI targets use Swift 5 mode, iOS 17, and never import Core types.
- Before you change a sentence, search the old one in `proto/pages` of `proto/studio-1221` and, word for word, in `Tests` and `CheinUI/Tests`. Tests are updated, never loosened. New host states go into the module's `host-states.txt`.
- Never invent a value: no value means the row is gone or says so.
- Push only the branch named in your task, early and after every step; merges, never rebase or force push. Draft PR early. You may edit the text of your own PR and comment on it.
- Never edit `CheinUI/Sources/CheinDesign`, `proto/`, `project.pbxproj`, strings tables, `CheinHostApp`, or shared registries, or another module than yours. List what you need there under "Shared entries" with file, find text and replacement.
- Linux only: SwiftUI cannot be compiled here. Read the source of every type and signature you call; a function or property with more than one statement needs `return`; both sides of a ternary have the same type; tests that call a static function of a view are `@MainActor`. Say in the PR that it was not compiled.
- No Mac CI, no `ci-mac` label, `[skip ci]` in every commit message. No `@name` in PR texts or comments (put states like `im-list@empty` in backticks).
- Public repository: no secrets, no personal data, no server addresses, no third-party screenshots.
- Tests for every behaviour you change. Checks before the end, each compared with the same run on the base: in `Tests/ContractChecks` `check_native_rules.py`, `check_default_styling.py`, `check_english_copy.py`, `check_plain_async_image.py CheinUI/Sources`, `check_missing_return.py`, `check_expect_traps.py`, `check_duplicate_members.py`; `python3 tools/check_release_sample_data.py`; then the contract suite the way `.github/workflows/contract-ratchet.yml` runs it (split it into parts and run them at the same time), and compare the lists of failing tests.
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. The PR body ends with `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.

## The PR text
1. **The table**, one row per page and reachable state:
   `| page@state | way in | HTML (file) | picture (batch) | A | B | C | D | E | fixed here |` with pass, fail or n/a. "pass" for A only when you looked at a picture or compared the source line by line; write which. After your fixes a repaired cell says "fixed, needs a new picture".
2. Counts: rows passed, fixed, open, not reachable.
3. "Open": what needs a decision, a server change or a reference, one line each.
4. Shared entries. Checks with results against the base. Not compiled.

When everything is done, comment "Ready for ui-3" with the head commit and the counts. Do not remove `[WIP]`. ui-3 answers with comments on the PR.

## Decision: impact-memory
- `impact-memory` (老城记忆) has its own agent on `ui/u3-impact-memory-1223`; the discover agent changes nothing there. Decided by the coordinator, 12-23 01:56 UTC: keep the page (approved look, honest empty state, no sample numbers) and HIDE its entry in Release until the server stores the data: the row 老城记忆地图 in `emptyBody` of `ImpactMonthPage` (`L01Frame/ImpactSafety.swift`) shows only where samples are allowed (`CheinData.samplesAllowed`), without leaving an empty list or gap, plus a contract test for it. This answers point 6 of that agent's task: the agent on `ui/u3-impact-memory-1223` does it.
This replaces every older line about impact-memory in this file.

## Order from the owner, 12-23 02:10 UTC
1. Finish every open row of your area (A to E, dead ends, old screens). Nothing else: **no new functions, no new pages, no redesign of an approved page.**
2. After that the coordinator looks at the whole app in one pass, HTML beside app, against the bar of an Apple Design Award. Only small improvements follow (spacing, type, motion, haptics, empty and loading states, consistency). When you see one, do not build it: one line under "Small improvements" in the PR text.
3. For that pass every reachable page is photographed in batch 27. Add a section **"Pictures for 27"** to the PR text: one line per reachable page with its main states (filled, empty, failed, and signed out or a sheet where the page has them), as `page@state`, and whether `host-states.txt` already has the state. Add missing main states there. The sample data behind these pictures must look real: plausible names, places, prices, dates and pictures, zh and en; no "test", no repeated rows, no grey boxes. Sample data still never reaches Release.

## Facts from the other leads, 12-23 02:16 UTC
- **`poi-detail` works live with the id of the city node (`poiId`) and only with that.** With a shop id it says 找不到这个节点. Places open `poi-detail` with their `poiId`; shops never do. This also holds for `search-map`: a place card opens `poi-detail` with the `poiId`, a shop card is no button unless a live page takes its id.
- Error wording of the whole app (#943): 网络异常，请稍后重试 / Network error. Please try again later. 加载失败 or X加载失败 / Couldn't load X. No 网络开小差了, no 没有加载出来.
- A menu item may open a second menu: the kit's host closes the first one before (#949). No workaround needed.
- A play button passes `activityId` or `topicId`, or it is not there.
