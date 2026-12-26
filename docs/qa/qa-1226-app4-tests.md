# QA 1226: what to test in app 4 (and batch 35)

Written from the diffs only. Nothing here was run on a device, a simulator or a server.

**The tester's app:** commit `a45a0c0cb`. **Read against it:**

| Part | What | State on 26 December, 17:30 UTC |
|---|---|---|
| A | #1575, #1582, #1585 | in `ui/batch-1222-b34` (`c2c59fb38`) |
| B | #1567, #1569, #1577 to #1581, #1583, #1584, #1586, #1587, #1589 to #1593, #1596, #1601, #1602, #1606, #1616 | joined as the "34 candidate" `bfa8cda6f`, not yet in the batch branch |
| C | set 14: #1594, #1597 to #1600, #1604, joined in #1632 (`a4dc8b6ab`, stands on B) | open |
| D | #1588, #1603, #1508, #1618 | open, **not** in #1632 |
| E | later work for 35 (#1605 to #1635, the rest) | open drafts, moving; read by description only, see the end |

**First ask the lead which commit app 4 was built from**, and skip the parts that are not in it. File and line below are at
`a4dc8b6ab` unless a pull request is named. #1589 and #1614 (texts for the store), #1618 (Core tests) and #1630 (CI) change nothing a player can tap.

**Marks.** `2A` two accounts · `IP` a real iPhone · `ROLE` club owner, organizer or author account · `MONEY` moves or asks for money ·
`TEXT` needs typed text: the test server refuses every typed text, so there only the refusal can be tested (words kept, a clear line, nothing stuck).

**Paths.** The dock has 首页 · 漫游 · 俱乐部 · 帖文 and the avatar = 我的. A second tap level (频道, 发布) opens after the avatar.
"Must not" lists server routes that a proxy log should not show.

---

## The 60-minute version

Do these in this order. They cover most of what can block a player or lose something.

| # | Min | Do | Good | Bad, stop and report |
|---|---|---|---|---|
| 1 | 5 | Signed in, close the app, flight mode, start, look at 首页 and 我的; network back on (T1) | same account all the time | signed out, or an empty 我的 that stays |
| 2 | 9 | Sign up for free event 1. **Without closing the app** sign up for free event 2 (T2) | both in 票夹 | event 2 says already submitted, or its button does nothing (see F1) |
| 3 | 13 | Special game: send an answer the server refuses, then a right one; then one with the network cut (T3) | refusal shown, next action goes through; cut network shows 查看结果 | the game stays grey, or the same answer counts twice |
| 4 | 8 | Play page: stop sheet, 提示, 游玩工具 and four tools, back (T4, T5) | every tool page has the name of its row; no 背景音乐 row, no music | a sheet without a way out; sound that starts by itself |
| 5 | 6 | Signed-up theme → 开局前准备 → tick all → 开始游玩 (T6) | play opens after one check | 网络异常 every time; play opens while the sheet says no |
| 6 | 7 | Chat: 加载更早消息 while account 2 sends pictures (T7) `2A` | older rows appear, the place is kept, button works again | the button stays dead |
| 7 | 6 | 漫游 → 寻找组队 → 地点玩法 → a theme and an event; 漫游记录 → a walk → save its picture (T8, T9) | right page opens; the line on the picture has no start and no end | wrong page; the full track on the picture |
| 8 | 6 | 帖文: menu, zoom a photo, 试玩, 改编 once (T10, T11) | no 发起投票; 改编 opens one new draft | two drafts; a poll editor |

If a step fails, go on with the next one: they do not depend on each other.

---

## 1. Could block a player or lose data

### T1 · Start with a busy or missing server (#1562 in #1592)
- **Changed:** a server that answers "not now" (408, 409, 429, 5xx) at start keeps the account shown and offers another try.
- **Path:** app start → 首页 → avatar.
- **Steps:** 1 signed in, close the app. 2 flight mode, start, wait 20 s. 3 network on, tap the retry line if there is one. 4 repeat with a very slow network.
- **Expect:** the account's name and avatar stay. After the retry the pages fill. A real 401 still signs out.
- **Must not:** any sign-in route by itself.
- **Data:** none. **Could break:** a truly expired sign-in that is now kept for too long.

### T2 · Two sign-ups in one app run (not changed by the diffs, but see F1)
- **Path:** 首页 → 官方活动 or an event card → 报名 → confirm; back; another event → 报名.
- **Steps:** as in the 60-minute list. Then close the app, start again, try event 2 again.
- **Expect:** one `POST api/registration/create` per event and two tickets in 票夹.
- **Data:** two free events open for sign-up, neither on the account. **Marks:** none (free only).

### T3 · Special games: a refusal no longer holds the player (#1603 part D, #1586, #1553)
- **Changed:** after an answered refusal (400, 403, 404, 409) the app asks for the receipt with the same key. Not executed → the player may act again. A timeout or 500 keeps the command, with 查看结果. Kits have one way on: 查看结果, 重试 or 重新加载.
- **Path:** 我的 → 票夹 → 开始游戏 → a stop with a special game → 特殊玩法.
- **Steps:**
  1. A game with choices: send what the server refuses (for example an action on a stop another phone already finished).
  2. Read the line, act again.
  3. Send, and cut the network in the same second. Network on → 查看结果.
  4. Word guess, deduction and album: the same, since their status line is new. In the album choose a photo, make the send fail, 查看/重试审核.
  5. A sensor game (`IP`): make the start fail, check that 开始 comes back.
  6. After step 3 close the app, open the stop again.
- **Expect:** step 1 `POST api/play/advanced/action`, then `GET api/play/advanced/receipt` with the same key, then `GET api/play/advanced/state`. The refusal stays readable until the next action; the next action has a new key. Step 3: no second action, only the receipt.
- **Must not:** a second `advanced/action` with a new key while the first result is unknown.
- **Data:** a run with choice, word guess, deduction, album, reaction and compass stops, all fresh.
- **Could break:** forks (岔路) use the same coordinator; a checked photo and MOD games are left out on purpose and must still show 查看结果. Without #1603 step 1 is expected to hold the player: that is the old fault.
- **Marks:** `2A` for the easy way to a 409, `IP` for sensors and photos.

### T4 · Stop sheet and hints (#1586)
- **Changed:** 开始导航 under the story of a stop not yet reached; the hint sheet has a title and Close; server words of a technical kind are filtered; `[手写]` and `{name|fallback}` no longer show.
- **Path:** as T3 → a plain stop's card.
- **Steps:** open an unreached stop, 开始导航, come back; 提示 → Close; 遇到问题; answer wrong; open a chapter with a hand-written note and one with the player's name in it.
- **Expect:** a wrong answer keeps the author's words. No raw key, path or brace anywhere. Closing 提示 asks nothing of the server.
- **Must not:** `api/play/help/use` when 提示 is only opened and closed.
- **Data:** a route with a hint ladder, a hand-written note, a fork without a title. **Could break:** hint sheet inside the city orientation page, which draws its own bar (two Close buttons).

### T5 · Tools of a play, and no music (#1582, #1586)
- **Changed:** 背景音乐 is gone and no track starts by itself. A tool page is named as its row. Failed and empty tools have words and 重新加载. Christmas tree book says "都点亮了" only when the whole route is shown.
- **Path:** play page → 游玩工具.
- **Steps:** open every row once; cut the network and open 背包 → 重新加载; Christmas run: 树册 at the start and at the end. Listen on a theme and on a stop that used to have music; play a chapter's recording by tapping it.
- **Expect:** silence until the player taps a recording; other apps' music keeps playing until then. 重新加载 reads the play again (`api/play/nodes`) once.
- **Data:** a theme with its own track, a Christmas run. **Could break:** the chapter recording (it used to lower the music), the team row and team news (one host view was rebuilt).
- **Marks:** `IP` for the sound with other apps.

### T6 · 开局前准备 of a real theme (#1593)
- **Changed:** the author's own items and hours instead of samples; 开始游玩 asks the server first.
- **Path:** 首页 → 推荐主题 → a theme the account is signed up for → 我的旅程 → 开局前准备.
- **Steps:** 1 tick some, close, open again. 2 tick all, 开始游玩. 3 cut the network, 开始游玩. 4 close the sheet while it is asking. 5 a theme outside its hours. 6 a theme without items and hours. 7 sign out and in with another account, same theme.
- **Expect:** `GET api/play/setup` on the page; one `POST api/orient/safety/check` per start with the topic id only. Refusal: a neutral line, the button stays off until the theme is opened again. Step 3: says so, starts nothing. Step 4: nothing opens. Step 6: no row; the way in is 票夹. Step 7: no ticks of the other account.
- **Must not:** the play page before the check answered.
- **Data:** themes with items, with night hours, and with neither, all signed up. **Could break:** the wallet's way into the play; a merchant account may see 加载失败 here.

### T7 · Chat: older messages, quotes (#1591)
- **Changed:** 加载更早消息 is free again when a new message came in while it was loading.
- **Path:** avatar → 频道 → 消息 → a chat with more than one page.
- **Steps:** scroll to the top, 加载更早消息, and in the same moment account 2 sends a picture. Do it five times. Then a chat whose last message holds `<` or `&`.
- **Expect:** the row being read stays in place; the button works each time; the list shows `<`, not `&lt;`.
- **Must not:** the same older page twice in a row for one tap.
- **Data:** a chat with 60 or more messages. **Marks:** `2A`, pictures instead of words because of `TEXT`.
- **Could break:** jumping to the newest message when one arrives.

### T8 · Walks: picture and history (#1601, #1592)
- **Changed:** the saved picture leaves out the first and last tenth of the walk. A failed later page keeps the walks already read. A month with a first theme completion opens 路线.
- **Path:** 漫游 → ticket row → profile (护照) → 漫游记录 → a walk → share → save; and 护照 → 漫游记录 → 月度回顾 → 路线 → earlier months.
- **Steps:** save the picture of a real walk and compare it with the map; try a walk of two points; read many months back.
- **Expect:** no start and no end on the picture. A track that cannot be cut is not drawn. The month list goes back three years and only the chosen month is read.
- **Data:** a finished walk of more than 500 m; a month whose first theme was completed. **Marks:** `IP` for a new walk.
- **Could break:** the shared link and its page, which use the same cut. **This is a privacy point: a full line on the picture is a stop sign.**

### T9 · Nearby (#1592, #1602)
- **Changed:** themes and events stand beside places; new kinds in the chips; 举报队伍 on a team; a part that failed says so while the rest stays.
- **Path:** 漫游 → 寻找组队 → 地图 / 列表 → 地点玩法, 商家.
- **Steps:** tap a theme, an event and a place; change the range to 1 and 20 km; choose a kind, then a range where it does not exist; open a team → 举报 → a reason → Close without sending.
- **Expect:** `api/roam/hangout/nearby`, `api/team/nearby` and the places read; theme → theme page, event → event page, place → place page.
- **Must not:** `api/team/report` before 提交. **Data:** a theme, an event, a shop and a team of another player within 3 km.
- **Could break:** pins and list disagree; the count beside a chip. **Marks:** `IP` or a set location; `2A` for the team.

### T10 · 改编 and 试玩 on a post (#1599 in #1632)
- **Changed:** a post with a theme shows 试玩; a post of a template also 改编, which copies the theme **with one tap and no question**.
- **Path:** 帖文 → a post with a theme card; and the post's own page.
- **Steps:** 试玩, back. 改编 once. Back, 改编 twice fast. Once as a guest. Once with the network cut, then again.
- **Expect:** one `POST api/template/topic-template/use` per tap; the editor opens on the new draft. After an unclear answer the next tap checks and does not copy again. Guest: sign-in, nothing sent.
- **Data:** a post linked to a theme template, one linked to a plain theme. **Could break:** the tap on the card header.
- **Leaves behind:** drafts in 我的项目.

### T11 · Posts (#1587, #1591, #1592)
- **Changed:** no 发起投票. A double tap zooms on the point tapped. A comment whose re-read fails keeps the post. A post without a club shows no 城市漫游. Reposts name who reposted.
- **Path:** 帖文 → a photo; → a post.
- **Steps:** double tap in a corner, drag to all edges, pinch, zoom out, swipe to the next photo, drag down to close. Comment (`TEXT`): the refusal keeps the words.
- **Expect:** no black area beside a zoomed photo; after zooming out, swiping works.
- **Data:** a post with three photos, a repost, a post without a club. **Could break:** closing by drag, paging.

### T12 · Create a club with cover and logo (#1569)
- **Changed:** step 3 takes a cover (16:9) and a logo (square), uploaded before the club is created.
- **Path:** 俱乐部 → ＋ 创建俱乐部 → step 3.
- **Steps:** choose both; go back and forth between the steps; replace one; create. Then again and leave the page after the upload. Then one with the network cut at 创建.
- **Expect:** one `POST api/common/uploadOSS` per picture, one create. The new club has both pictures. After an unclear create the app does not send a second one by itself.
- **Data:** an account that may host and has a free place. **Marks:** `ROLE`, `TEXT` (the name).
- **Could break:** F6; creating without a picture must work as before.

### T13 · Theme editor (#1580)
- **Changed:** clear rule, look, team play, merchants, club lead; on Free Explore the visit method of a stop, which is **saved at once**.
- **Path:** 我的 → 项目 › 管理 → a theme → 编辑.
- **Steps:** 1 open an existing theme, change nothing but one new setting, 更多 › 保存草稿, close the app, open again: everything else is as before. 2 "at least N stops", then delete stops until fewer than N are left, save. 3 the look 末世 with weather and time per chapter; then move the chapters. 4 a Free Explore stop without a place: GPS. 5 the same draft on the mini-program.
- **Expect:** only the changed values differ. Step 4: a clear line. The visit method goes through `POST api/topic/free-explore/visit-config`.
- **Must not:** a publish route when only a draft is saved.
- **Data:** an own draft for each product with settings made in the mini-program. **Marks:** `ROLE`; choose controls, not words, because of `TEXT`.
- **Could break:** settings the page cannot show, silently reset. This is the data-loss point of this pull request.

### T14 · Template editor (#1567)
- **Changed:** 分支剧情, a third hint (备用答案), 时长.
- **Path:** 我的 → avatar menu 发布 → 我的模板 → an own template → edit.
- **Steps:** open an own template made in the mini-program and save without a change; compare. Then open one with a deeper story (more than one step before an ending).
- **Expect:** the deeper story is locked and unchanged after saving. Two choices at least. **Marks:** `ROLE`, `TEXT`.

---

## 2. Main tabs and the pages behind them

### T15 · Home, 我的 and 漫游 in general (#1592)
- **Changed:** relative times ("3 天后开始"), a short city button on narrow screens, 继续漫游 when a walk is unfinished, teams nearby on the ticket, public themes when no event is near, a second try for a failed picture.
- **Path:** the four tabs and the avatar. **Steps:** each tab, pull to refresh, tap one card per section; 漫游 with an unfinished walk; 漫游 in a city without events.
- **Expect:** a theme card in 附近活动 opens the theme page, not the event page. A broken picture is asked for once more, not for ever.
- **Could break:** the bar on a small iPhone; Beijing time against the phone's zone. **Data:** an unfinished walk (`IP`).
- **Quick check:** flow `01-main-tabs.yaml`.

### T16 · Event page, reviews, linked plays (#1594 in #1632)
- **Changed:** host opens a profile, linked plays, ticket text and deadline, reason of a cancel with a way to the order, 评价 with 写评价.
- **Path:** 首页 → an event. **Steps:** tap the host, a play, 评价; 写评价: stars, a photo, close (it asks), post.
- **Expect:** `api/common/uploadOSS` per photo, one `api/comment/add`. Reviews of blocked people are not listed.
- **Known to fail in a release build:** posting (F2). **Data:** a past event the account joined; a cancelled one with an order. **Marks:** `TEXT`, `2A`.

### T17 · Official event and organizer scan (#1597 in #1632)
- **Changed:** 榜单, 奖励, 全城点亮 on the live page; 扫描候选码 in the console.
- **Path:** 首页 → 官方活动 → an event; its 主办控制台 → 到场.
- **Steps:** pull to refresh. Scan (`IP`): first time allow; on another phone refuse; scan a code; close without a code.
- **Expect:** the scanner opens on the **first** try, fills the field and sends nothing. **Must not:** a check-in route before 核验到场签到.
- **Marks:** `ROLE`, `IP`. **Could break:** a black scanner after the first permission question.

### T18 · Orders, wallet, participation, gifts (#1591, #1598, #1604)
- **Changed:** an unpaid order says 此版本暂不支持在 App 内支付; invoice number and 查看申请; 我的队伍 on a ticket; 出示核销码 only for a confirmed sign-up; 定向成绩 on a finished record; 查看 after a gift opens the order.
- **Path:** 我的 → 订单 › 全部 → an order; → 票夹 → a ticket → 我的队伍. **参与详情:** end of a play → 我的参与 → a record.
- **Steps:** one order of each state; sign out while the wallet loads, then in with another account.
- **Expect:** tickets show before the team line; no team of another account.
- **Must not:** `api/registration/pay`. **Data:** unpaid, paid, cancelled, waitlist, invoiced orders; a ticket whose holder has a team; a finished orienteering record.
- **Marks:** `2A` for the account change, `MONEY` only to look at.

### T19 · Theme page: partners, author, hand over (#1578)
- **Path:** 推荐主题 → a theme with a club and shops. **Steps:** tap club, shop, author. As the author of a Beta theme: 作者管理 → open both questions, 取消.
- **Expect:** club page, shop sheet, member page. A row that cannot open has no arrow.
- **Only with a throw-away theme:** 转为正式主题 (`api/topic/beta/graduate`) and 移交 (`api/topic/transfer-to-club`): the old theme goes off sale, a new draft opens. **Marks:** `ROLE`.
- **Could break:** the owner section of another account after a change of account.

### T20 · My projects and templates (#1579, #1591)
- **Path:** 我的 → 项目 › 管理 → 主题 / 活动 / 模板; avatar menu 发布 → 我的模板.
- **Steps:** a refused theme → 审核记录 → all rounds; 申诉 → add and remove a picture → 取消. 另存为模板 once. 提交广场 once. 删除 on a throw-away template; the same with the network cut.
- **Expect:** `api/audit/timeline`; one `api/template/topic-template/save-as`; after an unclear answer the list is read again and the page does not claim a result.
- **Must not:** `api/audit/appeal` twice: each item can be appealed only once. **Data:** a refused theme, event and template. **Marks:** `ROLE`, `TEXT` for the appeal.

### T21 · Club page: posts, calendar, session sheet (#1575, #1581, #1585)
- **Changed:** edit, pin, delete and history of real posts; a post's theme row; calendar numbers; the session sheet has Close and 重试.
- **Path:** 俱乐部 → a club → a post's ⋯; → 日历; → 导演台 with several sessions.
- **Steps:** delete → 取消, then delete; pin and unpin an announcement; edit a post that a second phone changed meanwhile; 历史.
- **Expect:** `api/club/post/delete|pin|update|history`. The changed post is not overwritten: 没有保存，已重新读取帖文. A member sees none of this on other people's posts.
- **Data:** a club with posts by owner and member, one edited. **Marks:** `ROLE`, `2A`, `TEXT` for edits.
- **Could break:** the announcement above the posts now shows only a **pinned** one.

### T22 · Settings and privacy (#1616, #1592)
- **Changed:** no AI 对话记录, no 附近的人位置分享.
- **Path:** 我的 → 设置 → all the way down; 隐私与定位. **Steps:** open each page once, English and Chinese.
- **Expect:** no request for the chat records. Withdrawing the roam location still works and stops a running walk (`IP`).
- **Do not** go past the first page of 账号注销. **Quick check:** flow `02-settings-privacy.yaml`.

### T23 · Own profile (#1592)
- **Path:** 我的 → the name → 帖文. **Changed:** club posts among the own posts; tabs from links; limits 24 and 140.
- **Expect:** club posts open the club. **Known to fail in a release build:** they are missing (F3). **Marks:** `TEXT`.

---

## 3. The rest

| Test | Changed (pull request) | Path | Do and expect | Marks, data |
|---|---|---|---|---|
| T24 | Near-stop reminder (#1590) | play page → 游玩工具 → 到点提醒 | Walk to the next stop: one light tap and one line, once per stop, never two in a minute. Row only with location already allowed. Switch off, leave the page, lock the phone: the location sign goes out. **During a roam walk the walk must go on after leaving the play page.** No route may carry this position | `IP`, two stops 200 m apart |
| T25 | Location text (#1590) | first location question, 设置 → 隐私与定位 | Chinese and English name the reminder and team sharing, not nearby players | `IP`, fresh install |
| T26 | After the ticket ran out (#1586) | 票夹 → old ticket → play → 查看已解锁章节 | Only reached chapters; sign out closes them; no button when nothing is kept | ended ticket, also of an activity |
| T27 | Score appeal (#1586) | orienteering score → 申诉漏记任务 | Stop chosen by name. Fail one, change the words, send: the page says the new words were not sent. `api/orient/scoring/appeal`, then the ledger is read again | `TEXT`, ended run |
| T28 | Journey 结算 (#1592) | end of a play → 旅程报告 → 结算 | Back goes one step, not out; rating and thanks; own place on the board; medal picture | finished run, `TEXT` for the review |
| T29 | City stamp (#1592) | 漫游 map drawer → 今日城市签 | Make the exchange fail, retry: no second `api/roam/stamp/create`. Change the words after that: a new stamp is made, as in the mini-program | `IP` camera |
| T30 | Goals, export (#1592) | 护照 → 探索目标; 漫游记录 → 导出 | Cancel question says it cannot be undone; pending state survives leaving | an open goal |
| T31 | Growth, board, badges (#1592) | 我的 → 成长中心, 排行榜, 勋章 | Points open the history; own row marked; avatars load | account with points |
| T32 | Reports and complaint (#1592) | 设置 → 我的举报, 投诉建议 | New reasons; times as 20:14; list of old reports. Accepted complaints: see F4 | `TEXT` |
| T33 | Places (#1592) | 漫游 → a place | 待核销 opens the code; a closed place says so; reviews count | place with a waiting redemption, shop |
| T34 | Open settings, welcome note (#1569) | 俱乐部 → own club → 编辑资料 → 开放设置 | Each switch sends one request; fails → goes back. **Turn 公开可见 on again** | `ROLE`, `TEXT` |
| T35 | Host application photos (#1569) | 俱乐部 → 成为主理人 | Up to 9; one failed photo blocks sending and says so; remove, retry | `TEXT`, account that is no host |
| T36 | Deposit refund retry (#1569, #1588) | own club → 编辑资料 → 解散 → open items | Read the rows and open the question, 取消. Sending (`api/coop/deposit/refund/retry`) **only with the lead** | `ROLE`, `MONEY` |
| T37 | Theme console (#1577) | own club → 管理 → 项目 → a theme | 客户 with filter, phone only where allowed; 置顶, 只对成员可见 and back; 剧情 and 答案 not for a plain leader | `ROLE`, `2A`, sold theme |
| T38 | Director console (#1584) | own club → 导演台 → running session → 场次控制 | Pause and resume. 默认结局收尾 and 取消本局 only on a throw-away session: they end every team's run | `ROLE`, `2A`, `TEXT` reason |
| T39 | Find teammates (#1583, #1606) | event page → 找队友 → join code → 扫码 | First tap asks for the camera. Refused: 相机未开启 → 去设置. Back from Settings after location: the list reads again | `IP`, camera never asked |
| T40 | Team page (#1583, #1575) | 漫游 → 我的队伍 → a team → ⋯ | Phone set to 12-hour time shows 下午7:30. 举报队伍 only for others' teams, 取消 | `2A` |
| T41 | Club notice retry (#1583) | own club → 通知 | A failed retry says so and keeps the count | `ROLE`, failed campaign |
| T42 | Group code, bans (#1575) | session tools → 团核销码; club governance → bans | No doubled title; the end date of a ban is readable | `ROLE` |
| T43 | Library template report (#1591, #1593) | 模板 → a library template → ⋯ → 举报 | The report sheet opens; Close. Not on an own template | second account's template |
| T44 | Scan (#1591) | 我的 → 扫一扫 | A ticket link and the roam link of this app open their page; the same path on another domain does not | `IP`, printed codes |
| T45 | Older roam place code (#1591) | no path from the tab bar found; old place page by link | Code comes from the server | place with a code |
| T46 | Collectibles (#1583) | no path from the tab bar found (not searched to the end) | The shop link opens that shop | |
| T47 | 位置 in the chat (#1508) | none: hidden by its release gate | ＋ in a chat must **not** show 位置 | |
| T48 | Share links (#1600) | saved place, theme template → share | Only where a share address is set for the build; otherwise no button | |
| T49 | English and largest text (#1591, #1592 and most others) | language English, then text size to the maximum: all pages of T15, T16, T18, T22 | No Chinese in our own words, no cut amount, every button reachable | 20 minutes, small iPhone |
| T50 | VoiceOver, Reduce Motion (#1592) | 首页, 订单, a sheet with a toast | A toast is read and can be closed | `IP` |

---

## Faults

Proven by reading. "Known" = another 1226 review found it first; the lines were read again here.

| # | P | Fault | File, line | Tap path | Smallest repair |
|---|---|---|---|---|---|
| F1 | **P1** | After one successful sign-up every **other** event is refused as already submitted until the app is restarted. The success stays in `records` and `holdsFocus` counts it. Not new: the file is the same in `a45a0c0cb`. Known (untested-34, J1). A device must confirm what the player sees | `Core/RegistrationCoordinator.swift:191`, `:259`, `:351` | 首页 → event 1 → 报名 → success → event 2 → 报名 | in `holdsFocus` let only `.submitting` hold; change the test that expects the block |
| F2 | P2 | 写评价 of an event can be filled in, but `api/comment/add` has no branch in the app's own release gate, so it is never sent; the page says not confirmed or not posted. #1594 puts this button on every event page | `Core/ContextualOperationProduction.swift:219`, refused at `App/AppCompositionRoot.swift:3750` | 首页 → event → 评价 → 写评价 → 发布 | an exact branch for this body, or hide 写评价 where it is closed. Known (release admission, 1) for themes |
| F3 | P2 | Own club posts never show on the own profile: the read sends `author`, the reviewed route takes only `scope` and `limit`. No error is shown | `Core/ClubCommunityReadRuntime.swift:99`, caller `App/CheinDataL15AccountProfileLive.swift:181` | 我的 → name → 帖文 | take `author: "me"` as its own exact body. Known (release admission, 7) |
| F4 | P2 | An accepted complaint is told as not confirmed: the server answers with a number, the app takes only an object. Not new | `Core/CooperationFlowService.swift:206` | 设置 → 投诉建议 → 提交 | accept a positive number. Known (#1609, 6) |
| F5 | P3 | 查看申请 shows on an order with an invoice even where invoices are closed for the player, and leads to a closed page | `CheinUI/Sources/L13Orders/OrderDetailView.swift:727`, `:827` | 我的 → 订单 → order | draw the row only when `invoicesOpen`. Known (preread set 14) |
| F6 | P3 | Create club: if an uploaded picture is no longer valid when 创建 is tapped, the app drops all pictures, says not sent, and still shows them. The next tap creates the club **without** them, silently | `App/CheinDataL08ClubAdminLive.swift:563-566`, then `CheinUI/Sources/L08Clubs/ClubForms.swift:2858-2867` | 俱乐部 → ＋ → step 3 → 创建 twice | give this case its own answer and clear the two tiles |
| F7 | P3 | Organizer scan with camera access refused says that no code was read and shows no way to Settings; the team scan (#1606) does it right | `CheinUI/Sources/L11Checkout/L11OfficialOps.swift:2134-2139` | 主办控制台 → 到场 → 扫描候选码 | the alert of #1606 |

One security finding, details to the lead.

### Suspicions, not proven

- **S1** Organizer scan: the scanner is started in the first view update and never again if that start fails (`L11OfficialOps.swift`, `L11CodeScannerView`). A black camera on the first use would be this. T17.
- **S2** Reminder and roam walk share one location tracker. Releasing the reminder's hold while a walk runs should not touch the walk; only a phone can show it. T24.
- **S3** #1603 after a timeout: if the server can say "not executed" for a key it is still working on, a new action could count beside the old one. T3, step 3, with a slow network.
- **S4** Own profile without posts shows the loading bars until the club read ends, which can be the full network timeout. T23.
- **S5** Organizer console: the two buttons 扫描候选码 and 核验到场签到 may be squeezed instead of stacked at large text. T17 with T49.

---

## Part E: later work for 35, by description only

These drafts were still moving during this run. **Their diffs were not read.** Tests to add when they are joined:

| Pull request | Test |
|---|---|
| #1617, #1621, #1622, #1623, #1625, #1628, #1634 games | T3 to T5 again; a question with a picture or a sound; 换个方式开局; a failed round starts again; scored run and Christmas hunt after a refusal; team backpack; end of a play |
| #1627 | nothing to see; T5 again |
| #1605 | the picture of the old finish screen has no start and end (no path from the tab bar) |
| #1608 | 旅程报告 of a run that is refused; photos by swiping; share |
| #1610, #1612 | covers in Nearby, photos of a place, names of walks, passport cards |
| #1611 | report → case number; unknown result and try again; a text of 2000 characters. A first reader found a fault: see `handoff/review-1226/preread-35.md` on its branch |
| #1613 | every kind of link, app closed and open: member with tab, invitation, place, Christmas city, agreement |
| #1615 | small buttons close to each other: the right one answers |
| #1619 | system cards with several buttons; a long notice stays open; 重新发送 says its result |
| #1620 | Christmas cities and their themes |
| #1626 | avatar by camera (`IP`), refusals of the account pages |
| #1629, #1631, #1633, #1635 | home and sign-in, wallet texts, discover with a failed read, 消息 invitations |
| #1607, #1609 | reports of other readers with their own faults; use them as an extra list |

---

## Flows

`e2e/maestro/qa-1226-app4/`, seven read-only flows. **Not run on a device or simulator.**

| Flow | Opens | Needs |
|---|---|---|
| `01-main-tabs.yaml` | four tabs, 我的, 频道 | signed in |
| `02-settings-privacy.yaml` | 设置, privacy page, and that the two removed rows are absent | app with #1616 |
| `03-roam-pages.yaml` | 护照, 漫游记录, 月度回顾, 探索目标, 官方线路, 附近 | location allowed before |
| `04-growth-pages.yaml` | 成长中心, 排行榜, 收集册, 我的举报, 我的申诉, 投诉建议 | |
| `05-orders-messages.yaml` | 我的订单, 票夹, 我的参与, 我的收藏, 消息, 推荐主题 | |
| `06-author-lists.yaml` | 我的项目, 我的模板, 模板货架 | |
| `07-detail-pages.yaml` | a theme, an event (with 评价), a club | `TOPIC_ID`, `EVENT_ID`, `CLUB_ID` |

`maestro test -e TEST_HOST=... e2e/maestro/qa-1226-app4/01-main-tabs.yaml`. Flows 02 to 07 use `--open-page`, which only DEBUG builds have.

**Checked:** `python3 -I e2e/maestro/qa-1226-app4/check_flows.py <ref>` on `c2c59fb38` and on `a4dc8b6ab`: 11 files parse, 70 identifiers, texts and page ids stand in the code, 0 problems. The script also fails on any command that is not on its read-only list and on any tap outside eight named controls.
**Not shown by this:** that a text is on the screen at that moment, that it is the only one, or that a page's live state shows it.

## Not covered

- Dice story play, Monopoly, Mist and Orienteering as finished games, and merchant pages: left out as asked.
- No route list was compared with a server log; expected routes come from the code.
- Tests and sample files in the diffs were not reviewed. #1592 (about 8,000 changed lines) and the ui-2 pull requests were read as changed lines, without always opening the whole file around them.
