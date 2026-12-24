You work for ui-3, a design lead of the iOS app 城瘾 / Chein. Repository: XXsocietyee/chein-app (public). One task, one branch, one PR.

Branch: `ui/u3-look-orders-1224` (you are allowed to push this branch), created from the newest commit of `ui/u3-native-orders-1224` (#1088, it changes the same files and another agent still works on it). PR base: `ui/u3-native-orders-1224`, so the PR shows only your work. Title: `[WIP] orders, tickets and coupons like the approved HTML (batch 29)`. Open the PR within the first 15 minutes, its text starts with "On top of #1088". When you finish, merge the newest `ui/u3-native-orders-1224` into your branch once more. Batch 29 closes tomorrow, 12-25, about 07:00 UTC and review reads before that: aim to be ready within two hours.

The approved pages are on branch `proto/studio-1221` in `proto/pages` (orders, tickets and coupons: `ticketing-a`, the newest layer of a page wins); look up the exact value or word there before you change one.

## What to repair (`CheinUI/Sources/L13Orders`; line numbers are those of batch 28 and may have moved)
1. **Failed pages say what failed, in the approved page's own words.** Bare 加载失败 titles in `StateKit.swift` (`ordersError`, `orderError`, about line 26, `couponsError`), `Copy.swift` (`walletError`, `couponError`). Take the title of each page's own error in the approved HTML (order-list 订单加载失败 and so on); if a page has none there, 加载失败 stays. Second line everywhere 检查网络后重试, symbol `wifi.slash`, one button 重试, all through the state view this module already uses. A refusal by the server keeps the server's own sentence.
2. **`CouponViews.swift`, `retryPrompt` (about line 661):** it draws its own block with an orange warning triangle and a small line. Use the module's state view.
3. **Missing cover** (missing, still loading or failed): the dark card colour `CheinPaper.card` with the symbol in `CheinPaper.ink2`, as the other modules do since today. `Pictures.swift` about line 59, `TicketViews.swift` about 1251 and 1255. The place of the entry code while it is not ready (about 1361) keeps its look.
4. **Switched-off button.** One fade of the finished button, `.compositingGroup().opacity(CheinButton.disabledOpacity)`, never on the label and never a second time over a kit style that already fades `.disabled` (`CheinDockButtonStyle`, `CheinButton`, `CheinCapsuleButton`). `CouponViews.swift` about line 677 and any other main button you find. 46 % is deliberate, see the comment at `CheinButton.disabledOpacity`.
5. Look through the rest of the module for the same four faults and for `CheinColor.destructive` on something that is a state and not an error.

Your files: `CheinUI/Sources/L13Orders`, their tests, and one new file in `Tests/ContractChecks`.

## Rules
- The approved HTML is the only visual spec. Change only what this brief names. No new element, text or colour. Black, white and grey; red only for errors.
- The player gets the live view (`CheinData.samplesAllowed` is false in Release). Repair that one, and the sample view where it is the same code.
- Use what the kit has (`CheinUI/Sources/CheinDesign`). No edits there, in `proto/games`, `project.pbxproj`, `CheinUI/Package.swift`, shared route tables or string tables; list what you need from there in the PR text.
- Nothing may be cut at the largest text size: no fixed height around text, `minHeight` instead.
- What a button does, what is sent to the server, prices, refunds, entry codes and their countdown stay exactly as they are.
- iOS 17 is the minimum. One commit per point, push after each. One small contract check per point that fails when the fault comes back; if an existing check pins the old code, move it and say so. Every commit message contains `[skip ci]` and ends with
Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
- Run the contract suite with CI's discovery on the parent and on your head: the same failing list. There is no Swift toolchain, so read every change twice (types, optional closures, `@ViewBuilder`, braces) and say plainly what was not compiled.
- No secrets, server addresses or real people's data. No Mac CI runs, no `ci-mac` label, no merge.

The PR text has one table (page, approved, app before, what changed, commit), a list of what the search in point 5 found (also "nothing found"), and this line, which a script reads, exactly in this form:
Pictures: order-list@error order-detail@live ticket-wallet ticket-wallet@qr-error ticket-detail coupon-wallet coupon-detail coupon-detail@unavailable refund published-coupons
It ends with: 🤖 Generated with [Claude Code](https://claude.com/claude-code)
When finished, comment on the PR: "Ready for ui-3", the head commit, what you tested with the result, and anything you could not check. If ui-3 or review writes a comment on this PR later, that is part of this task: do it, push to the same branch and report again.
