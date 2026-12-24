You work for ui-3, a design lead of the iOS app 城瘾 / Chein. Repository: XXsocietyee/chein-app (public). One task, one branch, one PR.

Branch: `ui/u3-native-orders-1224` (you are allowed to push this branch), created from the newest commit of `ui/u3-dead-ends-b-1224` (#1064, it changes the same files). PR base: `ui/u3-dead-ends-b-1224`, so the PR shows only your work. Title: `[WIP] native behaviour: orders, tickets, coupons (batch 28)`. Open the PR within the first 15 minutes. Its text starts with "On top of #1064". When you finish, merge the newest `ui/u3-dead-ends-b-1224` into your branch once more. Batch 28 closes today at 19:00 UTC and review reads before that, so finish early and leave out what does not fit instead of rushing it.

## What to repair
The faults are written down in `handoff/review-1222/native-behaviour-ui3b-1224.md` on branch `ui/u3-native-audit-b-1224` (`git show origin/ui/u3-native-audit-b-1224:handoff/review-1222/native-behaviour-ui3b-1224.md`): what the player meets, file and line, the smallest repair. Read `handoff/NATIVE-RULES.md` and that report first. Line numbers are from `356f2834e`; find the place again. If a finding is wrong, say why in the PR and leave the code.

Do these numbers of that report, in this order, with these decisions:
- **3** (联系客服 › 投诉建议 / 在线客服): close the sheet, then open the page.
- **30** (coming back must not swap the shown list for the skeleton).
- **28**, **29** (pull to refresh). On ticket-detail the pull reads the order facts again and gets a new code the same way the refresh tap does.
- **24** (refund: the order card is a button), **25** (banner symbol hidden from VoiceOver).
- **11**, **12**, **13**, **14**, **15** (largest text). For the four filter segments use the kit `CheinPaperSegmented` only if it looks the same at normal size; otherwise the layout switch.

Your files: `CheinUI/Sources/L13Orders` and their tests. Do not edit other files.

## Rules
- **Behaviour and accessibility only.** At normal text size every page looks exactly as before: the approved HTML (branch `proto/studio-1221`, `proto/pages`) is the only visual spec. No new element, text, colour or spacing beyond what a row asks for. The changes for the largest text apply only when `dynamicTypeSize.isAccessibilitySize` is true.
- The player gets the live view (`CheinData.samplesAllowed` is false). Repair that one; sample pictures stay as they are.
- **Sheets:** never a sheet on top of a sheet. A choice inside a sheet is pushed in the sheet's own `NavigationStack` (system back) or is a system `Menu`; its row keeps the approved look. Unsaved input asks before a swipe down loses it, through the kit guard (`isDirty:` / `cheinDirtyGuard`).
- **Pull to refresh:** `.refreshable` awaits the page's real read. What is shown stays while it reads and after a failed read; a failed pull shows one short line 加载失败 / Couldn't load in the way the page already reports things. No success message.
- **Largest text:** `AnyLayout` that stacks, no line limit there, nothing cut and no fixed height around text. Use the pattern the report names.
- Haptics only through the kit (`cheinHaptic`, `CheinHaptic`), VoiceOver texts in both languages, short professional words, black, white and grey, red only for errors.
- Use what the kit has. No edits in `CheinUI/Sources/CheinDesign`, `proto/games`, `project.pbxproj`, `CheinUI/Package.swift`, shared route tables or string tables; list what you need from there in the PR text.
- iOS 17 is the minimum. Put `.task`, `.onAppear` and `.navigationDestination` on a container that is always drawn, never inside a lazy stack or a condition.
- One commit per number, push after each. For each number one small contract check (or Swift test where the rule is pure) that fails when the fault comes back; if an existing check pins the old code, move it and say so. Every commit message contains `[skip ci]` and ends with
Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
- Run the contract suite with CI's discovery on the parent and on your head: the same failing list. There is no Swift toolchain, so read every change twice (types, optional closures, `@ViewBuilder`, braces) and say plainly what was not compiled.
- No secrets, server addresses or real people's data. No Mac CI runs, no `ci-mac` label, no merge.

The PR text has one table (number, page, what a player gets now, commit) and these two lines, which a script reads, exactly in this form with page ids that exist in `Catalog.swift` or `host-states.txt`:
Pictures: order-list@live order-detail@live refund@live refund@closed ticket-wallet@live ticket-detail@live coupon-wallet@live coupon-detail@live
Pictures-ax5: order-list@live order-detail@live refund@live refund@closed ticket-wallet@live ticket-detail@live coupon-wallet@live coupon-detail@live
It ends with: 🤖 Generated with [Claude Code](https://claude.com/claude-code)
When finished, comment on the PR: "Ready for ui-3", the head commit, what you tested with the result, and anything you could not check.
