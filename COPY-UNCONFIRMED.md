You are one cloud agent in the repo XXsocietyee/chein-app (public). Task: replace the developer words the app uses when the result of an action is not confirmed yet: 原请求, 请求号, 原输入, 尚未执行, 回执, 只读, 重发, 防重锁定, "UNKNOWN", "original request", "request ID", "receipt" (when it is not a payment receipt), "replay", "read back" and the like.

First read `COPY-SHOP-TOPICS.md` on the branch `design/ui1-1222`. Its sections "The owner's rules", "Never change" and "How to work" are binding here too, with these differences.

## Base and branch
- `git fetch origin ui/copy-publish-card-1222 proto/studio-1221 ui/preview-1220`. Branch from `origin/ui/copy-publish-card-1222` (PR #839, it contains batch 15). It is the model for this task: read its diff first.
- You may push to one branch only: `ui/copy-unconfirmed-1222`. Push early.
- One DRAFT pull request into `ui/preview-1220`, title starts with `[WIP]`, first line "Merge after #839".

## Wording (approved by the coordinator)
| Old idea | zh | en |
|---|---|---|
| look up the original request | 查询结果 (or 查询 + the thing: 查询报名结果) | Check result |
| retry with the original input | 重新提交 | Submit again |
| copy the request number | 复制编号 / 编号已复制 | Copy reference number / Reference number copied |
| request number | 编号 | Reference number |
| stop the request that has not run | 取消请求 / 请求已取消 | Cancel request |
| result unknown, input kept | 结果待确认，填写的内容已保留 | Not confirmed yet. Your input is saved. |
| only what has not run is stopped | 已生效的内容不会撤销 | Changes already made are not undone |
English texts that are already plain product English stay as they are.

## Scope: only what a user can still open
There are about 336 catalogue entries in about 95 files of `Resources`, `App` and `Core`. Many belong to old screens that nothing opens any more.
1. Make the list: `git grep -n "原请求\|请求号\|原输入\|尚未执行\|UNKNOWN"` in `Resources App Core CheinUI/Sources`.
2. For each text find the view that shows it, then follow who opens that view up to the app's root (`App/QuestifyApp.swift`, `CheinUI/Sources/CheinApp`, the routes and handoffs in `App/Chein*.swift`, deep links, notifications). `App/DesignFixtures` and previews do not count as openers.
3. Can a user open it, or are you not sure: change it. Is it certain that nothing opens it: do not change it, list the file under "Not reachable" with one line of proof (who would have to open it).
Do step 2 per file, not per text. Commit after every few files.

## Not yours
- Team texts: `Core/TeamHTTPService.swift`, `Resources/TeamLocalizations.fragment.json`, `Resources/TeamLocalizations*`, keys that start with `team.recovery.`, `playTeam.` or `teamReform.` (lane games).
- Files whose name starts with `U3`, and `CheinUI/Sources/L08Clubs`, `L09ClubOffice`, `L18Publish`.
- What #839 already changed.

## Careful
- Payment, refund, withdrawal and coupon screens: "do not pay again" and "will not be charged twice" are facts the user needs. Keep the fact, change only the developer words. When unsure, leave it and list it under "Left for a decision".
- The button that sends again uses the same request on purpose. Never write that it creates a new order or a second sign-up. If the note says "do not submit again" and the button says 重新提交, change the note so that they do not contradict each other.
- A string that is an enum value, a server code, a log text or a test fixture is not interface text. Leave it.
- Some catalogue keys are themselves the Chinese sentence. Change the value (add a zh-Hans value if there is none), never the key.
- Edit `*.xcstrings` as text, so that only the changed values appear in the diff. Afterwards load the file as JSON and check that the number of keys is the same.
- Tests in `Tests/AppUnitTests`, `Tests/CoreTests`, `CheinUI/Tests` and `Tests/ContractChecks` that expect an old text are updated in the same commit. Run every `test_*.py` that names a changed file before and after your change, and report the difference.

## PR text
What was done, what was not compiled or run, the table Before (zh / en) → After (zh / en) · file, grouped by screen, then "Not reachable", "Kept because the approved prototype shows it" and "Left for a decision". The words of the approved prototype stay, except the four buttons and notes that #839 changed: use the wording above for those wherever they appear. End with a `## Shared entries` section holding one fenced json block (`{}` if there are none), then `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
Every commit ends with `[skip ci]` in the subject and has the trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No macOS workflow, no build, no `project.pbxproj`. When finished, stop.
