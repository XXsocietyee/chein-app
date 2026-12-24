You work for ui-3, a design lead of the iOS app 城瘾 / Chein. Repository: XXsocietyee/chein-app (public). One task, one branch, one PR.

Branch: `ui/u3-english-1224` (you are allowed to push this branch), created from the newest `ui/batch-1222-b29` (batch 28 is closed; #1103, #1104, #1106 and #1108 are in 29 already). The first thing you do is to merge the newest heads of the open branches that change the same files and go into 29 before you, as far as they are not in 29 yet: `ui/u3-look-orders-1224` (#1129), `ui/u3-wallet-seats-1224` (#1136), `ui/u3-post-replies-1224` (#1137). One merge commit each; name the hashes in the PR text. PR base: `ui/batch-1222-b29`. Title: `[WIP] ui-3: one English word per term in discover, messages, events, passes, orders, wallet and themes (batch 29)`. Open the PR within the first 15 minutes; its text starts with "On top of #1129 #1136 #1137". When you finish, merge the newest 29 and the newest heads of those branches once more. Another branch, `ui/u3-menus-pins-1224`, changes symbols and menu marks in the same files at the same time: change only the texts, so that both merge. Batch 29 closes on 12-25 at about 07:00 UTC and review reads before that: aim to be ready within three hours.

## What to do
The app uses two or three English words for the same thing. #1101 (`ui/english-ui1-1224`) did this for the pages of ui-1; read its word list and its section "Other leads' lanes that differ from the word list". You do the same for these modules under `CheinUI/Sources`, one commit per module:
`L02Discover`, `L06Messages`, `L07Discord`, `L11Checkout`, `L12Passes`, `L13Orders`, `L14Wallet`, and `L17Topics` **without** the project pages of ui-2 (`Projects.swift`, `ProjectsFid*.swift`, `U3MyProjects*.swift`, `L17ProjectsLiveSample.swift`, `L17TopicsData.swift`: list what you see there, change nothing).

| Chinese | English |
|---|---|
| 登录 | sign in (never log in); 未登录 signed out |
| 主题 | theme (never topic) |
| 据点 | spot (never stronghold, base, hub) |
| 站点 / 节点 | stop |
| 活动 | event |
| 本局 / 对局 | run |
| 街区 / 区 | block / district |
| 勋章 | badge |
| 印章 / 邮票 | stamp |
| 票夹 | ticket wallet |
| 藏品 | collectible |
| 通行证 | pass |
| 频道 | channel |
| 主理人 / 主办方 | host / organizer |
| 队长 | captain |
| 城市迷雾 | City Fog |
| 夜行安全 | Night safety |
| 结算 of a play | results; 结算 of money keeps a money word |
| 战报 | recap |

American spelling (color, organizer, favor, canceled, center). Two exceptions: a proper name keeps its own spelling (Jing An Kerry Centre, Grand Theatre), and in one module "cancelled / canceled" must be one of the two, so take "canceled" everywhere. Buttons and titles in sentence case. No full stop at the end of a title, a button or a toast.

## How
- Look at every English text of these modules once, not only at the hits of a search: `CheinCopy(zh:en:)`, `Text`, accessibility labels, toasts, the small copy helpers of a module (`l02ops("…", "…", lang)`). Change it when the word list, the spelling or the case differs, or when the English does not say what the Chinese says. Short and professional, the length of the Chinese; no explanations.
- **Only English literals change.** No Chinese text, no identifier, no route name (`topic-list`, `topicId` stay), no key, no text that is sent to or compared with the server, no layout.
- Texts pinned by tests, by the review notes or by a string table: search `Tests`, `CheinUI/Tests`, `App`, `Core`, `tools`, `QA` for the old sentence before you change it. Move a test that only pins the wording; leave a text that something outside our code quotes, and list it.
- English that is longer than before must not be cut at the largest text size: no new `lineLimit`, no fixed height.
- Error words are settled, do not change them: title …加载失败 "Couldn't load …", second line 检查网络后重试 "Check your connection and try again" on the pages that have it (refund: "No money has moved. Check your connection and try again"), 网络异常，请稍后重试 "Network error. Please try again later." in `L06Messages`, 刷新失败，请重试 for a failed refresh.

## Rules
- No edits in `CheinUI/Sources/CheinDesign`, `CheinRoute`, `proto/`, `project.pbxproj`, `CheinUI/Package.swift`, shared route tables or string tables; list what you need from there in the PR text.
- One new contract check in `Tests/ContractChecks` that fails when one of the banned words (log in, topic for 主题, stronghold, organiser and the other British spellings, City Mist) comes back in an English text of these modules. Comments and identifiers do not count.
- Every commit message contains `[skip ci]` and ends with
Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  Push after each module.
- Run `tools/check_english_copy.py`, `check_missing_names`, `check_design_names` where they exist, and the contract suite with CI's discovery on the merged start and on your head: the same failing list. There is no Swift toolchain, so read every change twice (quotes, escapes, `\(…)` in the text) and say plainly what was not compiled.
- No secrets, server addresses or real people's data. No Mac CI runs, no `ci-mac` label, no merge.

The PR text has the hashes you merged, the number of texts per module, what you left and why, and this line, which a script reads, exactly in this form:
Pictures: none
It ends with: 🤖 Generated with [Claude Code](https://claude.com/claude-code)
The full table (file:line, before, after) goes into comments on the PR, one per module. When finished, comment on the PR: "Ready for ui-3", the head commit, what you tested with the result, and anything you could not check. If ui-3 or review writes a comment on this PR later, that is part of this task: do it, push to the same branch and report again.
