You work for ui-3, a design lead of the iOS app 城瘾 / Chein. Repository: XXsocietyee/chein-app (public). One task, one branch, one PR.

Branch: `ui/u3-menus-pins-1224` (you are allowed to push this branch), created from the newest `ui/batch-1222-b29` (176ff00ac or later: #1129 and #1142 are in). PR base: `ui/batch-1222-b29`. Title: `[WIP] ui-3: menus open at their control, one drop pin, share in one step (batch 29)`. Open the PR within the first 15 minutes; its text starts with "Needs #1100 (kit 29) first". Batch 29 closes on 12-25 at about 07:00 UTC and review reads before that: aim to be ready within three hours.

The kit part comes from #1100 (`ui/kit-29-1224`), which is not in 29 yet: `cheinMenuSource()` and `CheinActionsHost` in `CheinUI/Sources/CheinDesign/CheinPopupHost.swift`, `CheinPin(style:)` in `CheinPin.swift`, `CheinShareNow` and `CheinButton.share(...)` in `CheinShareTargets.swift` / `CheinComponents.swift`. Read them on that branch, and read the text of #1100: its lists "Menus in other leads' lanes", "`mappin` in other leads' lanes" and "Share with a single choice in other lanes" are the start of your work, with file and line (the lines have moved a little). Write your code against that API; do not merge #1100 into your branch and do not copy its files. Once #1100 is in 29, merge 29 into your branch and check every call against the final names.

## 1. A menu opens at the control that was tapped
On iOS 26 a system action sheet is a bubble that points at its source. In our modules the host sits on the whole page, so the bubble opens in the middle of the page. Put `.cheinMenuSource()` on the control, outermost on the button, after its label and style.
Rows of the table in #1100 that are yours: L02, L06 `PeopleKit` and `ChannelViews`, L11, L13, L14, L17. For each one follow every way the menu is opened, not only the line in the table.
- A control that opens its menu only by holding (no tap) gets no mark.
- A control that leaves the screen before the menu opens gets no mark; name it in the PR text.
- A control in a list row with swipe actions: the mark must not take the tap from the row. Say how you made sure.
- Hosts that are already mounted on their control stay.
Not yours, change nothing: `L07Discord`, `L06Messages/ChannelAdmin.swift`, `ChatDiscord.swift`, `U3ChannelInfoManage.swift` (hidden in 1.0), `L17Topics/U3MyProjectsTemplates.swift`, `Projects*.swift`, `L17TopicsData.swift` (ui-2), L10, L18, L19, L21.

## 2. 我的模板 › ⋯ › 删除: the second question never opens
`L17Topics/MyTemplates.swift`, about line 241: the row's menu is a `.cheinActions` on the screen, and 删除 opens a second system pop-up from the same view while the first is closing. iOS drops the second one. Use `CheinActionsHost` for the menu and `CheinAlertHost` for 删除这个模板？ (they wait for each other), the way `L11Checkout/L11LiveShare.swift` does it since #1141. Then search all your modules for the same pattern: a menu row whose action opens another menu, alert or sheet on the same view through the plain modifiers (`.cheinActions`, `.confirmationDialog`, `.alert`). `L12Passes/MarketScreen.swift`, about line 68 (赠送 menu to 撤回), is one to look at. Repair what you find; the words stay.

## 3. One drop pin
The approved pages draw a filled drop with a round hole (`I('pin')`); we draw SF `mappin`, a ball on a needle. Replace it with `CheinPin(style:)` in the size of the text beside it:
L02 `MapCity.swift` (2), `L02SearchMapLive.swift` (4), `Chrome.swift`, `L02MCKit.swift` (3), `SavedNotify.swift`; L06 `U3PostEditor.swift`, `ChatView.swift`; L11 `OfficialDetailView.swift` (2), `LiveAddressSheet.swift`, `L11LiveDetail.swift` (2), `ActivityDetailView.swift`; L13 `CouponViews.swift`.
Where the symbol goes as a name into a small part of the module (state box, teardrop, `meta(...)`, `CheinPaperLeadIcon("mappin")`), let that part draw `CheinPin` for `mappin` and `Image(systemName:)` for every other name, as `L03Glyph` does on #1100. If the part belongs to the kit (`CheinPaperLeadIcon`), do not edit it: draw the pin at the place of use in the same frame, or list it. The colour stays the colour of the symbol today. `mappin.and.ellipse` is another symbol: leave it. Inside a system menu, a `Label` with a symbol name stays.

## 4. Share with a single choice
Places where the share sheet holds nothing but 分享到… and 复制链接 (list in #1100): L02 `Chrome.swift`, `SavedNotify.swift`; L11 `Chrome.swift`; L12 `Chrome.swift`; L13 `Screen.swift`; L17 `Sheets.swift`; and `L01Frame/U3ChannelLivePage.swift` (the channel page of ui-3; only the share line). There 分享 opens the system share sheet at once with `CheinShareNow` / `CheinButton.share`, the same text and the same link as today. **If the live view can show 发给朋友 or 发到聊天 in that sheet, or a poster, the sheet stays.** Check this per place in the live view and write the answer in the PR text. A link that is loaded first (short link from the server) must be there before the system sheet opens; if it is not, keep the sheet. A menu row cannot hold a system share button: leave those.

## What review checks (from their mail of 12-24)
1. 分享 carries the thing on the page: its link or its picture, and its name. Where a page has none of them, the button goes.
2. A bare `ShareLink` under a row or a card with press and hold also fires after the hold menu has opened (open point on #1100, L01 post feed). Keep the way through the module's own tap guard there (`consumeTap` / `suppressTap`), so a hold never opens the share sheet.
3. One menu per control: never two `.cheinActions` on one view. A row that opens a second question waits until the first is closed (`CheinActionsHost` or `CheinAlertHost`). Tests like those of QA-390 (`Tests/ContractChecks/test_event_report_opens_1224.py`, `CheinUI/Tests/L11CheckoutTests/SendToChat.swift`): one for 删除, one for 取消.
4. 取消 is the system's real Cancel (`cancel:` of the host, role cancel), never an ordinary row. Check it in every menu you touch.

## Rules
- No new element, text or colour; nothing moves on the page. No text is changed (another branch, `ui/u3-english-1224`, changes English words in the same files at the same time: keep your lines small, so that both merge).
- What a button does, what is sent to the server, prices, consent and payment gates stay exactly as they are. `CheinData.samplesAllowed` is false in Release: the live view is the one that matters.
- No edits in `CheinUI/Sources/CheinDesign`, `CheinRoute`, `App/`, `proto/`, `project.pbxproj`, `CheinUI/Package.swift`, shared route tables or string tables; list what you need from there in the PR text.
- iOS 17 is the minimum. One commit per point and module, push after each. One contract check per point in one new file in `Tests/ContractChecks`; if an existing check pins the old code, move it and say so. Every commit message contains `[skip ci]` and ends with
Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
- Run the contract suite with CI's discovery on your start commit and on your head: the same failing list. There is no Swift toolchain, so read every change twice (types, optional closures, `@ViewBuilder`, `@MainActor`, braces) and say plainly what was not compiled.
- No secrets, server addresses or real people's data. No Mac CI runs, no `ci-mac` label, no merge.

The PR text has one table per point (place, before, after, commit), what you left and why, and this line, which a script reads, exactly in this form, with the pages where the picture changes:
Pictures: search-map search-map@live activity-detail activity-detail@live official-detail official-detail@live coupon-detail post-compose
(add or remove pages so that it is true)
It ends with: 🤖 Generated with [Claude Code](https://claude.com/claude-code)
When finished, comment on the PR: "Ready for ui-3", the head commit, what you tested with the result, and anything you could not check. If ui-3 or review writes a comment on this PR later, that is part of this task: do it, push to the same branch and report again.
