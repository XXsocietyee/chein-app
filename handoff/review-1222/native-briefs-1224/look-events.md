You work for ui-3, a design lead of the iOS app 城瘾 / Chein. Repository: XXsocietyee/chein-app (public). One task, one branch, one PR.

Branch: `ui/u3-look-events-1224` (you are allowed to push this branch), created from the newest commit of `ui/u3-native-signup-1224` (#1089, it changes the same files and another agent still works on it). PR base: `ui/u3-native-signup-1224`, so the PR shows only your work. Title: `[WIP] event and official pages like the approved HTML (batch 29)`. Open the PR within the first 15 minutes, its text starts with "On top of #1089". When you finish, merge the newest `ui/u3-native-signup-1224` into your branch once more. Batch 29 closes tomorrow, 12-25, about 07:00 UTC and review reads before that: aim to be ready within three hours.

## Where the faults come from
The pictures of batch 27 were compared with the approved HTML. The pairs (left the approved page, right the app) are on the branches `parity-pairs/ui/batch-1222-b27` and `parity-pairs/ui/batch-1222-b27-p2`, one JPG per page and state in the root folder, for example `git show "origin/parity-pairs/ui/batch-1222-b27-p2:invoice-apply.jpg" > /tmp/x.jpg`. For `@live` states the left half is empty: compare with the normal state of the same page. The approved pages are on branch `proto/studio-1221` in `proto/pages`; look up the exact value there (font size, gap, opacity) before you change a number.

## What to repair
1. **checkout-success:** the title 支付成功 / 报名成功 is 32 pt, approved 40 (`.r2-moment{font-size:40px}`). `CheckoutSuccessView.swift`, about line 82. It still grows with the text size.
2. **activity-detail@live-ended, official-detail@live-joined:** the button that cannot be pressed is faded twice (54 of 255 grey instead of 102), its word can hardly be read. `L11DockButton` in `Chrome.swift` plus the style under it.
3. **activity-detail@live, official-detail@live:** an event without a cover shows a large light grey block. `L11PaperHero`.
4. **official-detail@live:** 1284 → 1,284 (`L11LiveDetail.swift`, about line 502; the same number format as elsewhere in the module), and the date row sits 8 pt closer to the line above than approved.
5. **official-inbox:** the sentence on the handover row is 要换主办，先邀请对方接受，再由你转交, approved 转交主办需先邀请对方接受. It is in `L11OfficialOps.swift` (about line 348) and once more in `CheinUI/Sources/L02Discover/OfficialOps.swift` (about line 210); change both, nothing else in the second file. Keep the English in the same length.
6. **official-organizer:** the 补充说明 field is one line high, approved two (64 pt).

## Then the same faults on the other pages of your files
- **Switched-off main button.** Approved: `.r2-btn[disabled]{opacity:.4}`, which fades the button as one picture: the word stays black on 40 % white. In SwiftUI `.opacity` on the label fades fill and word one by one, and a button style may fade it a second time. Find every main button in your files that can be switched off and make it one fade of 40 %, `.compositingGroup().opacity(0.4)` on the finished button, once.
- **Missing cover.** A cover that is missing, still loads or failed is a light grey block on the black page. It must be the dark card colour (`CheinPaper.card`, as 我的模板 draws it) with the symbol in `CheinPaper.ink2`. Find every place in your files that puts `CheinColor.secondaryFill` or another light fill behind a picture.
- **Empty, error, signed out.** Every page shows these states the same way: symbol, bold title, at most one line, one button. Find every state in your files that is only a line of small grey text or draws its own box, and use the state view the other pages of the module use. The words stay, except: an error says what failed (…加载失败), then 检查网络后重试, then 重试.

Your files: `CheinUI/Sources/L11Checkout` and the one sentence in `CheinUI/Sources/L02Discover/OfficialOps.swift`. Not `App/`, their tests, and one new file in `Tests/ContractChecks`.

## Rules
- The approved HTML is the only visual spec. Change only what this brief names. No new element, text or colour. Black, white and grey; red only for errors.
- The player gets the live view (`CheinData.samplesAllowed` is false in Release). Repair that one, and the sample view where it is the same code.
- Use what the kit has (`CheinUI/Sources/CheinDesign`). No edits there, in `proto/games`, `project.pbxproj`, `CheinUI/Package.swift`, shared route tables or string tables; list what you need from there in the PR text.
- Nothing may be cut at the largest text size: no fixed height around text, `minHeight` instead.
- What a button does, what is sent to the server, prices, consent and payment gates stay exactly as they are.
- iOS 17 is the minimum. One commit per point, push after each. One small contract check per point that fails when the fault comes back; if an existing check pins the old code, move it and say so. Every commit message contains `[skip ci]` and ends with
Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
- Run the contract suite with CI's discovery on the parent and on your head: the same failing list. There is no Swift toolchain, so read every change twice (types, optional closures, `@ViewBuilder`, braces) and say plainly what was not compiled.
- No secrets, server addresses or real people's data. No Mac CI runs, no `ci-mac` label, no merge.

The PR text has one table (page, approved, app before, what changed, commit), a list of what the search on the other pages found (also "nothing found"), and this line, which a script reads, exactly in this form:
Pictures: checkout-success activity-detail activity-detail@live activity-detail@live-ended official-detail official-detail@live official-detail@live-joined official-inbox official-organizer checkout@live participant-pick@live
It ends with: 🤖 Generated with [Claude Code](https://claude.com/claude-code)
When finished, comment on the PR: "Ready for ui-3", the head commit, what you tested with the result, and anything you could not check. If ui-3 or review writes a comment on this PR later, that is part of this task: do it, push to the same branch and report again.
