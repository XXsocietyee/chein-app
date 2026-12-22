You own ONE feature of XXsocietyee/chein-app (PUBLIC repo). The design is approved. Build it in the HTML prototype, then natively in SwiftUI.

FIRST fetch branch proto/ui2-specs-1222 and read these five files in handoff/ui2-1222/ completely: AGENT-RULES.md, R2-RULES.md, R3-RULES.md, R4-RULES.md, R5-RULES.md. They are binding: files, branches, checks, PR format, server facts. Then open r5-phones.html from the same folder in Chromium and operate your section. Its script can be ported.

YOU MAY: create and push the branches proto/ui2-pickup-teams-1222 and ui/pickup-teams-1222, open one draft PR from each (into proto/integrated-1218 and ui/preview-1220), comment on these two PRs, and push fixes to these two branches when a review comment asks for them. Nothing else: no merge, no other branch, no ready-for-review.
PUSH EARLY: push the branch after the first file and after every step. A session can stop at any time.

YOUR FEATURE: find teammates, section #tm (phones 1 to 3). Page id pickup-teams. Branches proto/ui2-pickup-teams-1222 and ui/pickup-teams-1222.

BEHAVIOUR
1. Every team is a round table seen from above. The number of seats is the size (2 to 4). The leader's seat is white with the first letter of the name, other taken seats are grey, free seats are empty rings, the next free one has a plus. The team's name stands on the table, the distance under it. Full tables are dim and cannot be opened. Tables stand in two columns, the right one a little lower.
2. Tap a table: it comes to the middle, the others go away. 还差 N 人, <leader>带队 · distance, one button 加入. 加入 sends the request: my own face sits down on the free seat in black and white with a dashed ring, 等<leader>同意, button 不等了 (withdraw). Only when the server says yes my face gets its colour, the table lights up, the faces of the others appear, 你在这一队了, with 群聊 and 叫朋友. If the leader said no: 这一队没有同意, back to the tables. When the page opens again, a waiting request is still shown at its table.
3. My own team: the join code on the table, faces around it, 还差 N 人, requests as a row <name>想加入 with yes and no, then 群聊 and 叫朋友 (share the code or the QR picture).
4. Start a team: 2, 3 or 4 people, the seats move around the table; the name is typed on the table; 附近的人能看到 and 只要实名的人; button 发起.
5. Top right: 输入加入码 (six characters or scan). With a friend's code one is in at once. ⋯ holds 安全提示, 举报, and 退出 or 解散 (ask first; say that the ticket stays valid).
6. Not verified: say it when the person taps 加入, not with a banner. The four safety sentences of the old page stay as they are.
7. After the game: the lamp over the table is off, 散了, the faces stay with 加好友. Time and distance only if the server sent them.
States: normal, unverified, joined, leader, all-full, ended, no-ticket (existing), plus table, asking, refused, start, code, wrong-code, empty, no-area, loading, error, signed-out.

NATIVE NOTES
- Today's page is PickupTeamsView in L10PickupTeams.swift with L10TeamsData. Keep its data loading, routes and sheets for the code, the scanner and safety; replace the list, the card and the banner. New views in new files, the smallest possible change in the old one.
- Live data has no faces, no tags and no verified mark for a nearby team: do not show them. The sample team tags go away.
- L10TeamsData may not have withdraw, applications and handle yet. Look first in this module and in the team detail page. If the call exists, use it. If not, add it to the protocol with a default that says "not available" and leave the control out while it is not available; list it in the PR body. The same for 只要实名的人.
- Start a team: if the module's create call takes name, size and who can see it, send it from this sheet. If it needs more, open the existing team-create page with these values already filled in.
- The table is one view with size, taken, me and state as input; the seat positions come from one function (4: the corners, 3: a triangle, 2: opposite). Test it.
- Tests: positions, every server answer to its state, no colour before the yes, one request while one is running, a full table cannot be asked, the words for one, two and three missing people in both languages.

FINISH: the HTML page completely first (every state next to the drawing at 402x874, Reduce Motion, no console errors), draft PR; then the native page, draft PR. Run Tests/ContractChecks/check_default_styling.py and check_native_rules.py with their baselines; both must pass without a new baseline entry. No project.pbxproj, no ci-mac label, no Mac runs. Nothing is compiled here: say so, and re-read every API signature you use. In each PR body: what you checked, what you could not check, what the server must deliver. End with a short report (branches, PR numbers), then keep watching both PRs for review comments and answer them with a push.
