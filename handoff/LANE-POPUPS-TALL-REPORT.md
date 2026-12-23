# Pop-ups v3: HIG presentation rules + tall sheets — report

**Branch:** `proto/popups-tall`. HTML prototype only (`proto/`). I did not edit `proto/dist`, `games/` or `inventory.json`. Every commit is pushed.

**Base:** the PR target `swift/cheinui-only` was 176 commits ahead and contains the review tracker `pages/core/00-review-status.js`, which the brief relies on. I merged it into this branch first (commit `148ba222d`), so this PR also carries the still-unreviewed Pops-ups v2 (`proto/popups-glass`) work.

**Merge conflicts:**
- `proto.css` and `i18n.js` keep both sides.
- `ticketing-a/participation.js` and `topic-template/publish-template.js` take the base version, because the base rewrote both pages. This drops two v2 agreement docks: the participation privacy sheet (the base removed that state) and the publish-activity step-3 dock.

**What I could not check:** the Revolut screenshots were not available. The tall sheet follows the written description in §2 and Apple's large-detent behaviour.

## What changed

### 1. One rule decides the container (`proto/proto.js`)
- **`presentAs()` picks medium (C) or tall (D) for every page sheet.** It is the only place that does.
  - **D:** forms and compose (a textarea or more than one field), search + list pickers, any search field, lists over 6 rows, `full` / `tall` sheets, and anything that turns out taller than the medium detent after render. An input sheet that grows past half the screen is also D.
  - **C:** everything else, including a single one-line input.
- **`openDialog()` (A) guards itself:**
  - An alert that only informs becomes the C 知道了 card. That means one button, not `danger`, not a `warn` / `error` icon, and no follow-up action.
  - Informative text over 120 characters opens as D.
  - Any alert that would fill more than 60% of the screen or scroll becomes D, with the same buttons docked.
  - `alert: true` forces A.
- **`openActionSheet()` (B):** the destructive row moves to the top. More than 6 rows opens a D list instead. `cancel` can now carry a label.
- **Card stack:** at most 2 levels. A third sheet replaces the top one. An alert never stacks on an alert, because there is a single dialog element.
- **Unsaved input:** typing in a sheet marks it dirty. After that, ×, a scrim tap, Esc and a swipe past the dismiss point all show the action sheet 放弃修改 (red) / 保存草稿 / 继续编辑 first. Search fields don't count as input.

### 2. Tall sheet look (`proto/proto.css`, end of file)
- **Position and shape:** the top sits at 62px, just under the status bar. Top corners are 38px. The surface is `rgba(28,28,30,.94)`, or solid `#1C1C1E` under Reduce Transparency.
- **Header:**
  - grabber, round × (36px, `#2C2C2E`) at the top right, and an optional round secondary button at the top left (`lead: {icon, label, on}`);
  - large left-aligned title (28/700) with an optional grey subtitle. Either pass `title` / `sub` in the sheet result, or the first `<h4>` is promoted;
  - once the body scrolls 34px, the title collapses into a small centred inline title on a glass header.
- **Dock:** existing `.dock-legal` docks are pinned. If a tall sheet ends with its primary pill (and only pills after it), those pills are lifted into the dock. The content is not changed.
- **Page behind:** it scales to 0.93, moves down 48px, rounds its corners and dims (`.phone.tall-on`). It follows the drag through `--tp`. A medium sheet dragged to large gets the same card stack.
- **Motion:**
  - drag follows the finger 1:1, with rubber-band resistance upward;
  - a tall sheet dismisses past 25% of its height or on a downward flick (> 700 px/s);
  - a medium sheet keeps its 45% threshold;
  - Reduce Motion removes the stack transition.
- **Medium-sheet headers:** the clubs-a header upgrade (`.ios-sh`) no longer rewrites tall sheets.

### 3. Review page `popup-rules` (area 核心 · 设计规范; new file `pages/core/zz-popup-rules.js`)
- **The six types:** the §1 table as six rows, each with 打开示例:
  - A: exit-club confirm;
  - B: share / report;
  - C: 退改规则 card;
  - D: activity detail;
  - E: verify cover;
  - F: push to `topic-detail`.
- **Unsaved-input demo:** a compose sheet (申诉这次判定).
- **One real tall sheet** (activity detail) with a variant switcher on four axes. Each preset can also be opened with `?state=v-*`.

### 4. Variants (wording from the mini-program only)

**Publisher.** The header is always `{name} 发布`, as in the mini-program.

| Publisher | What shows |
|---|---|
| 平台 | Uses the official status table (报名中 / 即将开始 / 进行中 / 已结束 / 已下线). |
| 商家 | 主办方 row with role 商家 and the shop logo. |
| 俱乐部 | 主办方 row with role 主理人; the club leader sees 发起人 · 主理人. Also shows 俱乐部会员权益: 优先报名已生效 for members, 部分名额优先留给会员 for others. A non-member's dock shows 入会后可报名 + 去加入俱乐部. |
| 俱乐部 · 只对成员可见 | A non-member sees only the gate 来自俱乐部的活动，加入后查看, with 去加入俱乐部 / 返回活动列表. |
| 个人发布 | Member avatar, no 主办方 row. |

**Run mode:**
- **城市定向:**
  - 固定路线, 按顺序到站，到一站解锁下一站, 全程 / 步行约 / 到店礼 facts, 中途可暂停，下次接着玩;
  - 集合点 row, with the aria-label 导航到集合点 and the text 查看地图;
  - when 进行中, the 队伍集合中 block: x/y 已到集合点, then 我到了 for members (with 等队长开始行程…) or 开始行程 for the captain.
- **自由探索:**
  - 没有固定路线, 有效期内按任意顺序去完 N 家，每家核销一次。;
  - stats for 有效期 / 参与商家 / 路线 不限 任意顺序 / 已参加;
  - 参与商家 · N 家, each with 到店礼 · … and 去看看 (去核销 once bought);
  - 场次: 集合点 · … with 场次内自由顺序，不带队;
  - 期间可随时开玩本主题/路线。…;
  - no gathering block.

**Status → dock:**

| Status | Dock |
|---|---|
| 立即报名 | 立即报名, with the 退改 rule (集合前… / 开始前…) grey above the pill |
| 已售罄 | 加入候补 |
| 候补排队中 | 退出候补 |
| 已报名 | 你已报名这场活动 + 查看我的报名 |
| 进行中 | 继续探索 (城市定向) or 到店打卡 (自由探索) |
| 已结束 | 查看足迹 |
| 已取消 | Banner: 活动已取消 / 该活动已被主办方取消 / 退款进度见对应订单详情. No pill, and the ticket section is left out. |
| 报名已截止 | 报名已截止 (disabled pill) |

**Viewer:**

| Viewer | What changes |
|---|---|
| 玩家 | Base case. |
| 俱乐部成员 | Passes the club gate and sees 优先报名已生效. |
| 队长 (while 进行中) | 队长带领中 · 工具在更多: 队伍位置 (城市定向 only), 扫成员票核销, 展示整团码, 解锁下一章节, 整团结算. |
| 发起人 · 主理人 | 取消活动并退款 → A alert. |
| 商家账号 | 立即报名 shows the toast 商家用户不可报名活动. |

**Sample content:** the names, places, prices and dates in the tall sheet are sample data, not rules: 外滩夜行计划, 老建筑咖啡, 外白渡桥北堍, 12月20日 and the gifts.

### 5. Review marks and i18n
- `popup-rules` is registered as `{kind:'new', status:'pending'}`.
- 16 pages whose pop-up type changed are marked `{kind:'redesign', status:'pending', note:'弹层类型按 HIG 调整'}`. For `play-session` and `club-detail`, which already had entries, the note was appended. The pages:
  - **sheet → C (one short input):** channel-info, post-compose, club-settlement, play-session, scan-entry, profile-edit, journey-seats, p3-object-cards, earnings;
  - **picker → D:** merchant-intro;
  - **info alerts → C / D:** club-detail, monopoly, my-likes, privacy, official-detail, topic-detail.
- 80 English strings were added to `i18n.js`. It is still one valid line.

### 6. Pre-existing bug fixed
`clubs-b/club-director.js` watched the dialog's class and called `classList.remove('cdirect-t2')` unconditionally. Chromium queues a mutation for every `remove()`, so the observer re-fired forever, and the page froze the first time any overlay closed after load. It now writes only when the class is present, the same pattern as `zz-flow.js`.

## Inventory summary (`handoff/POPUP-INVENTORY.md`)

All 306 page-defined sheets were opened in headless Chromium at 390×844, on the old commit and on this branch.

| Before → after | Sheets |
|---|---|
| C → C | 180 |
| D (old full) → D, now in the tall look | 107 |
| D → C (one short input) | 10 |
| C pick → D | 2 |
| centred card, unchanged | 1 |
| not measured | 6 |

- **Not measured:** the 6 `roam-session` sheets. That page freezes headless Chromium on both commits.
- **Alerts:** 17 inline alerts only inform. 12 of them now present as C (or D when long); the blocking warning and the follow-up-action ones stay A.
- **Per file:** the inventory also lists alert, action-sheet and cover counts per file.

## Checks
- **Syntax:** `node` `vm.Script` passes on every edited JS file (26 files, including `proto.js`, `i18n.js`, `manifest.js` and the new page).
- **Browser:** headless Chromium (Playwright) at 390×844 against `python3 -m http.server 8842 --bind 127.0.0.1 --directory proto`. No page errors.
  - **Six types:** A opens the dialog, B the action sheet, C a medium sheet, D a tall sheet with the card stack on, E a cover, and F pushes `#/topic-detail`.
  - **Variants:** all 18 `?state=v-*` presets open the tall sheet with the expected sections and dock (listed above). Sections that don't apply are absent, and the gate preset shows only the gate.
  - **Swipe-dismiss:** an 80px drag springs back; a 300px drag dismisses.
  - **Unsaved input:** × after typing shows 放弃修改 / 保存草稿 / 继续编辑. 继续编辑 keeps the sheet. A swipe past the threshold springs back and asks again. 放弃修改 closes everything.
  - **Alert routing:**
    - an informative alert becomes the 知道了 card;
    - long informative text opens tall;
    - a long destructive confirm opens tall with the docked pills;
    - a short destructive confirm and a `warn` alert stay A;
    - 7 action-sheet rows open a tall list with the destructive row first.
  - **Reduce Motion + Reduce Transparency:** the tall sheet is solid `#1C1C1E` with no blur, and the stack transition is 0s.
- **Not run:** the on-device simulator or the Orca browser. This was a cloud run, and the Revolut screenshots were not available.

## Review URLs
Serve `proto/` on 127.0.0.1:8842. The `v` value is anything that busts the cache.

- **Rules page:** `http://127.0.0.1:8842/index.html?phone&v=1218#/popup-rules`
- **Tall sheet variants** (`#/popup-rules?state=<preset>`):
  - publisher: `v-platform`, `v-merchant`, `v-club`, `v-club-member`, `v-club-hidden`, `v-member`;
  - run mode: `v-free`, `v-free-live`, `v-live`, `v-captain`;
  - status: `v-soldout`, `v-waitlist`, `v-applied`, `v-ended`, `v-cancelled`, `v-closed`;
  - viewer: `v-owner`, `v-merchant-viewer`.
  - Example: `http://127.0.0.1:8842/index.html?phone&v=1218#/popup-rules?state=v-club`
- **Existing sheets in the tall look:**
  - topic checkout: `http://127.0.0.1:8842/index.html?phone&v=1218#/topic-detail`, then 立即报名 → 去结算;
  - search + list: `http://127.0.0.1:8842/index.html?phone&v=1218&sheet=mi-claim#/merchant-intro`
- **v2 samples, still valid:** `?pop=dialog`, `?pop=asheet`, `?pop=done`, `?pop=verify` on any page.

## Open questions for the owner
1. **Some wording in the brief does not exist in the mini-program, so I did not use it:**
   - **需要领队 / 无需领队:** the mini-program says 城市定向 / 自由探索, and the play screen says 队长, not 领队.
   - **名额将满:** no near-full label exists; only 剩余 N 张 / 已售罄.
   - **随时开始:** the real line is 期间可随时开玩本主题/路线。…
   - **官方 badge:** the header is `{name} 发布` for every publisher.
   - **加入俱乐部后报名:** the real texts are 入会后可报名 and 来自俱乐部的活动，加入后查看.
   - **个人发起:** "个人发布" appears only in a code comment.

   Do you want new labels for any of these? If so, they need to be added to the mini-program first.
2. **Facts the brief expected that are not on the mini-program's player detail:**
   - 集合时间 (only in the club leader view);
   - merchant contact (only in host views, after confirmation);
   - store address (you removed it, V-22b);
   - recruit deadline (r10-f2 is the merchant recruitment deadline in the publish form).

   The player status uses 报名截止 / 报名已截止 instead. Should the prototype show any of these to players anyway?
3. **The existing page sheets** in `topic.js`, `club-topic.js`, `activity.js`, `opt-play-arrive.js`, `play-session.js` and `opt-play-team.js` were not rewired to the shared variant sheet, because their content copies the mini-program. They now get the tall look automatically. Should their contents be replaced with the variant sheet?
4. **Close-button position:** tall sheets put × top right, as the brief asks. Medium sheets keep the clubs-a header (× left, ✓ right) from earlier lanes. Unify medium sheets to × right as well?
5. **10 single-input sheets** (rename, nickname, 输入城瘾码, 提现…) went from full height to medium, per §1 "one-line input". Confirm.
6. **Copy written for this page (not from the mini-program):** the rules-page descriptions of the six types, and the 退改规则 card title in the C example. The tall sheet itself uses only mini-program strings plus sample data.
