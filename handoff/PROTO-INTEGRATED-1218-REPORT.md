# Prototype integration 12-18 — report (`proto/integrated-1218`)

Owner ask (12-18): "Incorporate all the new features and pages into the existing HTML files and mark them clearly so I
can make the necessary updates." Brief: `handoff/cloud-1218/PROTO-INTEGRATE.md` (branch `cloud/1218-briefs`).
HTML prototype only; only `proto/` and `handoff/` changed.

**Start here:** `proto/index.html#/whats-new-1218` — the first row in the review list. **12-19 round 3 (design standard):** `#/whats-new-1218?state=owner-1219d` and §§ “owner-1219e” (§7 components) and “owner-1219d” below. **12-19 round 2 + v4 alignment:** `#/whats-new-1218?state=owner-1219b` and §§ “owner-1219c” and “12-19 · owner review round 2” below. It has every new page, its
feature, why, what it replaces or extends, its entry, a link per state, and the open owner questions.

## 12-19 · owner-1219f-I · team invitation (lane I)

Brief: `handoff/PROTO-FULL-PASS-1219.md` § Team invitation (I); owner round 4 item 1: "The team invitation should appear as a
pop-up; there shouldn't be an invite button on the page itself." Source: `proto/pages/clubs-b/zz-invite-1219d.js` (rewritten),
`proto/pages/clubs-b/team.js` (three content controls removed), `proto/pages/zzz-integrate-1218/whats-new.js` (old links
remapped). Shots: `handoff/shots/owner-1219f-i/` (402×874, player dark, zh + `-en`). Whats-new: `#/whats-new-1218?state=owner-1219f` § I.

### I-1. Received — one sheet, presented over the context it arrives in

There is no invitation page any more. `team-invites` and `team-join` are unregistered at boot; their old deep links
(`#/team-invites?state=…`, `#/team-join?state=…`) redirect to the context state below. Every entry opens the same sheet
(`teamInviteCard`): C at the medium detent (inviter, message, the team stamp and both answers visible, the page behind still
visible), drags or taps to the large detent (session, chapter, members, club). Close in the cancellation position, ⋯ trailing
(view profile · mute her invites · report). Answers are pinned at the bottom.

| Arrives from | What the user sees first | Review link | Shot |
|---|---|---|---|
| Push notification | Glass banner drops over whatever is on screen (here: home); swipe up dismisses, auto-hides 6 s; tap → sheet over that page | `#/home?state=invite-banner` | `banner.jpg`, `banner-open.jpg` |
| 通知 | 林夏 邀请你加入 row → sheet over the list | `#/notifications?state=invite` | `notifications.jpg` |
| Chat | 林夏's message is an invite card (cover strip + 夜 seal, team, topic · session, seats 2/4, 查看) → sheet over the conversation; the card updates to 已加入 / 已婉拒 after answering | `#/im-chat?state=invite` · `invite-open` | `chat.jpg`, `chat-open.jpg` |
| Roam map | Avatar pin at the meeting point (外白渡桥北 · 19:30) with a glass label; the sheet opens at medium so the pin stays visible above it (HIG maps › keep the location visible) | `#/roam-map?state=team-invite` · `team-invite-open` | `map-pin.jpg`, `map-open.jpg` |
| 我的队伍 | 收到的邀请 group on top of 我的 (dot + word status) → sheet | `#/my-teams?state=invites` · `invite-open` | `my-teams.jpg`, `large.jpg` |
| Shared link / join code | 加入码 in the my-teams toolbar opens a one-field C sheet; a matching code (`CY-3SUHE`, 粘贴 fills it) replaces it with the invitation sheet (one sheet at a time) | `#/my-teams?state=join-code` · `join-code-error` | `join-code.jpg` |

Variants (all on my-teams): `invite-joined` (seal on the stamp, 查看队伍), `invite-expired` (stamp greyed with an 已过期
postmark, disabled 邀请已失效), `invite-full` (4/4, 队伍已满), `invite-ticket` (去买这一场的票 + 婉拒).

Signature moment (direction A "team joined"): 加入 → the sheet goes to large → the cinnabar 夜 seal stamps onto the team
stamp (stamp spring from 1.7×, 0.5 s ink bleed), my avatar drops into the empty seat (3/4), heavy haptic then success;
actions cross-fade to 查看队伍. No close-and-reopen.

### I-2. Sending — from the team's toolbar, one sheet with its own stack

Team detail (`#/team-detail`) toolbar: **+** opens 邀请队友; **⋯** has 分享队伍 · 队伍二维码与加入码 · 已发出的邀请 · n 待回复.
Removed from page content: the 邀请队友 / 二维码 pill row, the "空位 · 邀请" seat buttons (seats are now plain dashed
circles), the 队伍邀请码 card (the code is in the QR sheet), and the team-create success "邀请队友" pill (only 进入队伍
remains). Outside recruiting (running, ended, full…) the toolbar share shares the team instead of opening an invite flow.

The send sheet (D, large) navigates inside itself — Close on the root only, system back on pushed views, never both:
1. **邀请队友** — search · seat strip (探索者的队伍, the picked people drop into the empty seats, "还剩 n 个空位") · 推荐
   (一起玩过 n 次 · club) · 俱乐部成员 · 已发出 (待回复 / 已加入 / 已婉拒 / 已过期 as dot + word, 撤回 on pending → A alert) ·
   分享邀请链接. Pinned: 下一步 · n 人. `#/team-detail?state=invite-send` · `invite-sent` — `send.jpg`, `sent.jpg`
2. **Invitee profile** (tap any avatar, pushed inside the sheet) — avatar, city, 场 / 公里 / 一起玩过 as three big numbers,
   最近盖的印 (their passport seals), clubs (tappable), 查看完整主页. Pinned: 选为队友 / 取消选择. `invite-profile` — `send-profile.jpg`
3. **邀请设置** — 发给 (avatars, tappable), 场次 (checkmark list), 章节 (segmented, sliding thumb), 留言 (≤ 50, counter),
   对方看到的 (live preview of the received sheet, updates as you type). Pinned: 发送邀请 · n 人 → turns into ✓ 已发出 in
   place, then the sheet closes with a toast. `invite-send-2` — `send-details.jpg`, `send-preview.jpg`

### I-3. Before / after with the source of each part

| Part | Before (owner-1219e) | After (owner-1219f-I) | Source (§7 / reference) | Native |
|---|---|---|---|---|
| Received container | Centred glass card over a standalone `team-invites` page (`received-before.jpg`) | Sheet over the real context, medium → large, Close leading, ⋯ trailing | ChatGPT "Alex invited you" sheet; transitions.dev Modal open/close; affectui Permission Request | `.sheet` + `.presentationDetents([.medium, .large])`, `.cancellationAction` Close |
| Inviter + message | 80 pt avatar, bubble | 76 pt avatar with cinnabar ring (tappable → profile), balanced two-line bubble, "邀请你加入「队名」" | Finch goal-buddy invite (FROM + bubble); Runbuds "Let's run" | `AsyncImage` circle, `Text` in a bubble shape |
| Team | Photo strip with gradient | Perforated postage stamp, session printed as the stamp's value, tilted −1.2° | Direction A (covers framed as stamps); Discord server-invite card (cover + name) | `Image` in a custom `Shape` mask (content layer, class H) |
| Facts | Rows on the card | Inset group: 场次, 章节, 队员 avatars n/4, club row (tappable) | affectui Approval Card; bencho Avatar group | `Section` + `LabeledContent`, `NavigationLink` for the club |
| Answers | 婉拒 / 加入 inside the scroll | Pinned bottom: 婉拒 (tinted) + 加入 (white, trailing), expiry · time caption | affectui Decision Card; bencho Access request | `.safeAreaInset(edge: .bottom)`, `.buttonStyle(.glassProminent)` for 加入 |
| Joined | Green check overlay, close + reopen | 夜 seal stamps on the stamp, avatar drops into the seat, in place | Direction A "team joined" moment; transitions.dev Success check (replaced by the seal) | `.spring(response: 0.32, dampingFraction: 0.62)`, `.sensoryFeedback(.impact(weight: .heavy))` then `.success` |
| Entry · map | Glass card in the roam root content (`roam-before.jpg`) | Avatar pin with label on the roam map | kobra Region Map / Marker | `Annotation` in `Map`, sheet with `.presentationBackgroundInteraction(.enabled(upThrough: .medium))` |
| Entry · chat | none (`chat-before.jpg`) | Invite card message in the conversation | Discord invite embed | message cell → `.sheet(item:)` |
| Entry · push | none | Banner over any page | iOS notification banner | `UNNotificationContent` → open the sheet in the current scene (R14) |
| Entry · my teams | Separate 组队邀请 page with 收到 / 发出 tabs (`my-teams-before.jpg`) | 收到的邀请 group on 我的; sent list inside the send sheet | kobra Item + Badge | `Section` rows |
| Send trigger | 邀请队友 / 二维码 pills and "邀请" seats in team-detail content (`team-detail-before.jpg`) | Toolbar + and ⋯ only | NATIVE-RULES R1/§2 toolbar | `ToolbarItem(.topBarTrailing)` + `Menu` |
| Send · people | Rows + chosen chips; profile as a second sheet on top of the first | Seat strip, multi-select rows (cinnabar check), profile pushed inside the sheet | kobra Multi Select / Combobox; bencho Assignees / Selection list; Strava find friends | `NavigationStack` in the sheet, `List` with selection, `.searchable` |
| Send · details | Radio circles, custom segmented (`send-details-before.jpg`) | Checkmark list, segmented with sliding thumb, message + counter footer, live preview | kobra Textarea; affectui Stepper Form (in place); bencho Confirm send | `Picker(.segmented)`, `TextField(axis: .vertical)` + footer, preview view reused from the received sheet |
| Sent list | Tab on the 组队邀请 page | Section in the send sheet + ⋯ › 已发出的邀请 (scrolls to it) | kobra Item + Badge (dot + word); bencho Inline confirm | rows with `.swipeActions` / trailing 撤回 → `.alert` |

### I-4. Judged against the named invitation patterns (from the screenshots)
- **Runbuds "Let's run"** — the invite leads with the person and one clear yes. Matched: the inviter is the largest element,
  Join is the only white control. Runbuds shows the run's time big; ours prints it on the stamp and in the first fact row.
- **Finch goal-buddy** — FROM + the friend's words in a bubble before any details. Matched (bubble right under the name,
  balanced lines). Finch is softer and more illustrated; ours keeps photo + seal per direction A.
- **Discord server invite** — cover, name, member count, one Join. Matched in chat (the embed) and in the sheet (stamp +
  2/4 seats). Discord shows online counts; we show seats left, which is what a team invite needs.
- **ChatGPT "Alex invited you"** — a system sheet over the current screen, not a page, two answers at the bottom. Matched
  (medium detent, answers pinned). Weak spot: our sheet has more facts than ChatGPT's; they sit below the fold at medium.
- **Weak spots I see:** the serif face in the prototype is a 45-glyph subset — the seal can only use glyphs in it (夜 for
  this topic); the stamp tilt and perforation are custom content (class H) and need a Reduce Motion / Increase Contrast
  check on device; the map pin's position is fixed in the prototype (`Annotation` coordinates on iOS).

### I-5. Checks
- `node vm.Script` on `zz-invite-1219d.js`, `team.js`, `whats-new.js`: OK.
- Playwright, 402×874, every state of home, notifications, im-chat, roam-map, my-teams, team-detail and whats-new-1218 in
  zh, plus every invitation state in en (126 page × state loads): **0 errors from lane I**, no horizontal page scroll, last
  element reachable in page and sheet, no invite control in page content (only in `.nav`), top page = the context page,
  `team-invites` / `team-join` no longer registered. Flags left, not lane I: every `roam-map` state logs a 404 for
  `assets/r4-1219f/r4-serif.woff2` (lane R4 asset not committed); medium sheets without a dock (`join-code`, im-chat
  `review*`) have the kit's 8 px grab-blur overflow (`overflow-x: hidden`, not user-scrollable).
- Click paths run: banner tap → sheet; 加入 → seal → 查看队伍 → team-detail (member); 婉拒 → toast, list rows update; send:
  pick 2 → 下一步 → message updates the preview → 发送 → ✓ → toast; avatar → profile push → 选为队友 → back; 撤回 → alert → 已撤回.
- Rebased over R1, R2, R3, R5 and N commits; re-verified after each pull. Lane N's flow map already links these states.

### I-6. Open questions
1. R3 restyled `team-join` in the same hour; it is now unregistered (a share link or code lands on the invitation sheet over
   我的队伍). If the owner wants a full-page landing for links opened outside the app (universal link with no context),
   it should be the same sheet over home, not that page — confirm.
2. Withdraw uses an A alert over the send sheet (destructive confirm). OK, or a swipe action on the row only?
3. Mute ("不再接收她的邀请") is in ⋯ — is that a v1 feature on the backend?
4. Push-banner copy: title = inviter name, body = "邀请你加入「队名」" + their message. Owner to confirm the notification
   content policy (no sensitive text on the lock screen).

## 12-19 · owner-1219f-R1 · full restyle lane R1 (home-search, onboarding, core roots, widgets)

Brief: `handoff/PROTO-FULL-PASS-1219.md` lane R1, scheduled task `cloud-1219 proto-full R1`. Inputs read before editing:
NATIVE-RULES §0 / §1 / §2 (+ owner override: player dark, merchant light), DESIGN-STANDARD-1219 §1–§7, OWNER-DECISIONS-1219,
DESIGN-DIRECTION-1219 (direction **A 朱印** tokens, type, motion). `docs/sitemap-1219` exists on origin; parents and back are
lane N's `P.parents` (landed before this pass), so R1 did not touch `proto.js`.

**Review:** `#/whats-new-1218?state=owner-1219f` (new cooperative state — any lane adds rows with `P.wn1219f.add(lane, rows)`
from its own folder; `proto/pages/core/zz-wn-1219f.js`). Before / after shots: `handoff/owner-1219f-r1/<page>--<state>.jpg`
(four 402×874 panels: before zh · after zh · before en · after en). Every state after the pass:
`handoff/owner-1219f-r1/all-states-{zh,en}-{1..6}.jpg` (164 page × state, zh and en).

### What was built
- **A 朱印 skin for R1 pages** — `proto/pages/core/a1-skin-1219f.js`. Scoped to the R1 ids (`P.a1.ids`); merchant pages and
  merchant-role states are light (`P.a1.light`, or a page renders `P.a1.lightMark`). Tokens from DESIGN-DIRECTION §3 A (paper
  #15110D / card #231D17 / ink #F2EBDF / ink2 #B3A797 / cinnabar #FF6F61 / seal #B8281F; light: #F5F0E6 / #FFFDF8 / #1F1A15 /
  #B3202C). Re-maps the framework tokens, so every native part on these pages (lists, segmented control, chips, buttons,
  skeletons, empty states, banners) takes the A palette. The underline tabs become the iOS segmented control on R1 pages.
  Kit (patterns only): `seal` (朱砂方印), `stamp` (perforated postage-stamp cover), `head` (section header), `list` / `row`
  (inset-grouped, 56 / 72 pt rows, one-line subtitle, dot + word), `stats` (2–4 column big numbers), `cta` (one primary),
  `cuv` (ContentUnavailableView), `skel`. English for every new string is in the same file.
- **Tab roots rebuilt** — `proto/pages/core/zzz-a1-roots-1219f.js` (home, clubs, 发布 / template, me, login). `roam`,
  `channel` and `post-feed` roots are overwritten by the R4 and R3 lanes and were left to them.
- **home-search pages** — `proto/pages/home-search/zzz-a1-1219f.js` (rebuilds home-feed, topic-list, activity-list,
  merchant-intro, search, city-picker; restyles notifications, my-likes, notify-settings, scan-entry, search-results,
  search-map, square in place). `zz-discover.js`: push prompt is one line, duplicate ⚙ removed from 通知 toolbar.
- **Onboarding** — `proto/pages/onboarding/onboarding.js`: A canvas, cinnabar seal, serif moment titles, step pills removed,
  explanations cut to labels (zh + en).
- **Widgets** — copy only (`天色 · 自动`); the widget faces are system surfaces and keep their sky palettes.

### Before / after (every page in R1)
Class = NATIVE-RULES §0 (S system · H hybrid · C creative). Source = DESIGN-STANDARD §7 component (pattern only) and the
NATIVE-RULES §2 iOS equivalent.

| Page | Class | Before | After | Source |
|---|---|---|---|---|
| home | H | Mini-program text menu (推荐主题 EDITOR'S PICKS …), avatar in content, black | Toolbar: city menu, search, bell + badge. Focal: 冬季·老城 stamp book — big 5/12, 12 seals (earned red, rotated; open dashed), next stop row. One white 开始探索; 票夹 row. Then the 发现 sections. Signed out: all seals open, 登录 primary, 先逛逛 row. Locate = system location alert; privacy = bottom sheet (3 label rows + legal) | affectui Stat Card / boardui Playful widgets (focal number); direction A seal; iOS `.alert`, `.sheet` + `.presentationDetents`, toolbar `Menu` |
| home-feed | H | Full-height snap sections with English kickers, long paragraphs, pac-man card, confetti | 推荐主题 rail of perforated stamp covers (dot + word tag, one meta line); 附近 as 72 pt list; 季节限定 card (圣诞颂歌, seal 颂, serif title) + city chips; 发起 list (主题 / 俱乐部 / 商家); 发现 segmented feed, image-over-text cards, infinite load + inline retry row; splash = full-bleed ad with 跳过; promo = centred card + × below | kobra Item; affectui Card; transitions.dev Card resize (zoom source on cards); iOS segmented, `List(.insetGrouped)` |
| clubs | S | Underline tabs, image cards with chips, in-content 创建俱乐部 button, banners | System segmented; cover cards with a club seal, name, members, upcoming, dot + word; **创建 / 成为主理人 in the toolbar “+”**; 我加入的 / 附近 as inset lists; refreshing = “更新中…” under the title (Telegram); merchant role light, city error as a retry row | kobra Item, Badge (dot + word); iOS toolbar, segmented, `.refreshable` |
| template (发布) | H / S (merchant) | Glass folder tabs, auto carousel with blurred ambient, chips that filtered hidden rows, publish as a big button | Segmented 主题 / 玩法; featured perforated stamps; chips filter the A lists (empty → ContentUnavailable); 72 pt rows with price; **发布 in toolbar “+”** (主题 / 玩法模板 / 导入游戏 / 导入 AR 模型, owner decision 16). Merchant states light; locked / error notes as one row | kobra Filter Chips, Item; iOS segmented, toolbar `Menu` |
| me | H | Avatar row, two numbers, purple ring, video bounty | Centred avatar with seal, name, level · city; four big numbers (关注 / 粉丝 / 连续 / 印章); seal strip → stamp book; 票夹 primary; segmented 我的 / 成就 / 帖文 / 关于 with inset lists; **video bounty removed** (owner decision 8) | affectui Stat Card; bencho Avatar group (seal on avatar); iOS segmented, Form rows |
| login | S | Bordered fields, 登录 white, Apple secondary | Grouped form (手机号 / 验证码 + 获取验证码), error in the section footer; **Apple first (white)**, phone 登录 secondary; legal under the buttons | kobra Form / Input; iOS `Form`, `SignInWithAppleButton(.white)` |
| topic-list | S | 240 pt image cards, EDITOR'S PICKS kicker | Subtitle “上海 · 6 个主题”; filter chips; rows with perforated stamp thumbnails, one line, dot + tag, place, price trailing; refreshing / offline / empty / error as A states | kobra Item; affectui Card |
| activity-list | S | Search, chip tabs, 我发布的 / 邀约 links in content, status chips | Search field; segmented 进行中 / 即将上线 / 已结束 / 我的; **我发布的 / 邀约 in the toolbar ⋯**; cover cards with dot + word status, one meta line and one progress bar (全城点亮 37%); no-cover events show the event seal | affectui Progress Tracker (one bar), kobra Badge; iOS segmented, `.searchable` |
| merchant-intro | S (merchant → **light**) | Dark full-bleed shopfront art, 4-step in-app wizard with step pills | Light paper; photo hero, 成为商家 + one line; four benefit tiles (label only, detail in an alert); 入驻流程 3-step timeline; FAQ rows → alerts; **在小程序中申请** (WeChat code sheet) + 认领已有门店. Status states show the shop row + review timeline; has-clubs adds 俱乐部移交 rows. **Form states step1–4 / submitting / failed / success removed** (owner decision 3: application in the mini-program) | affectui Workflow Run Timeline; kobra Item; iOS `.sheet`, `.alert` |
| search | S | Bordered chips, category grid, big 在地图上找 button | Search field + filter; 最近 (clock tokens, 清除 → confirm), 热门 tokens, 类别 inset list with coloured icon squares, 在地图上找 row | iOS `.searchable` + suggestions / scopes; kobra Filter Chips |
| search-results | S | — | A palette, segmented-style chips, shorter empty copy (rebuilt layout kept) | kobra Item |
| search-map | H | — | Cinnabar map pins, warm caption bar (MapKit-style layout kept) | kobra Marker |
| city-picker | S | ✕ inside content next to the search field | **Close at the leading edge** of the nav bar; inset current-location card, hot-city capsules, A index tint | iOS `.cancellationAction`, `List` sections + index |
| notifications | S | In-content 全部标为已读 button + unread line, blue push card, ⚙ + ⋯ in toolbar | Telegram rows on A palette; 全部标为已读 / 通知设置 only in the toolbar ⋯; push prompt one line (打开推送 · 集合、开场和退款提醒); segmented filter; invitation row opens the invitation sheet over the list (lane I) | iOS `List(.plain)`, toolbar `Menu` |
| my-likes, notify-settings, scan-entry, square | S | — | A palette, segmented control, copy shortened (扫一扫 “对准城瘾码”, “30 米内”; notify-settings footer removed) | iOS Form / segmented |
| onb-hero / location / stamp / account | H / C | Cool blue-black, step pill row, paragraphs | Warm A canvas, serif moment titles, cinnabar seal, **no step pills**, one-line subtitles, account card copy cut to one line | direction A signature moment (seal drop) |
| widgets-gallery | H (system surface) | — | Copy only; widget faces keep their sky palettes | WidgetKit families |
| popup-rules | spec page | — | A palette only (spec content unchanged) | — |

### Copy removed (labels, not explanations)
Home: privacy paragraphs → three label rows. Feed: 成为商家 / 发布 / 圣诞 paragraphs, “往左滑选城”, EDITOR'S PICKS / NEARBY
kickers. Clubs: “创建你自己的俱乐部” row. Merchant: four benefit paragraphs, four step descriptions, FAQ answers inline.
Notifications: push card sentence, empty-state sentence. Onboarding: 11 sentences shortened (zh + en). Search: “只清除这台设备上
最近 10 条搜索记录” confirm text.

### Checks (12-19, after rebasing on R2–R5, N and I)
- `node vm.Script` on every edited file: OK.
- Playwright, every R1 page × state (164) at 402×874, zh and en: 0 page errors, 0 console errors, no horizontal scroll, last
  element reachable above the tab bar (one en overflow on `home?state=privacy` found and fixed).
- Back from every pushed R1 page lands on its lane-N parent, never home unless home is the parent: home-feed / topic-list /
  activity-list / merchant-intro / search / city-picker / popup-rules → 首页; search-results / search-map → search; square →
  search-results; my-likes / widgets-gallery → settings; notifications → presenting root; notify-settings → notifications;
  scan-entry → im-new; login → me; onb-location → onb-hero → … (onb-hero is the first-run cover, no back).
- Screenshots looked at against Telegram (rows, toolbar), NRC (one focal number), Strava (stats + map) and the §7 parts.

### Not done / open
- The §7 component sites were not opened from the cloud environment in this run; parts follow the §7 table by name plus
  Telegram / NRC / Strava (same as owner-1219e).
- search-results, search-map, square, my-likes, notify-settings, scan-entry were restyled in place (palette, segmented, copy),
  not rebuilt part by part. Widgets gallery and popup-rules kept their visuals.
- The A display face is the 45-glyph subset; other glyphs fall back to the system serif (DESIGN-DIRECTION §9 Q2).
- Owner questions: (1) merchant-intro is now light as the merchant's door — confirm, or keep the player intro dark until the
  account is a merchant? (2) Home large title: the passport card is the focal element and the bar shows “首页” inline — keep,
  or show the city as the large title?

## 12-19 · owner-1219e · §7 component catalog (parts rebuilt from the owner's component sites)

Brief: scheduled task `cloud-1219 proto-component-pass`. Waited for round 3 (`owner-1219d`, pushed 15:51 UTC) and built on it
(`c6abfcd0`). Branch `proto/integrated-1218`; only `proto/` and `handoff/` changed; pushed after every commit. Mini-program
`XXsocietyee/chengyin` master (`8026a0c9`), `chengyinhub-xcx`, read-only: every page keeps the structure, data and words it already
took from its mini-program page (cited per row below); only the parts were rebuilt. Index: **`proto/index.html#/whats-new-1218?state=owner-1219d`**
— six new rows on top of that section, titled 「§7 组件 · …」. Registry: every page below is `redesign` · `pending` · `12-19`
with a 「12-19 §7：…」 note (block `R7` at the end of `pages/core/01-review-1218.js`).

**The sites could not be opened.** affectui.com, boardui.com, kobra.systems, uiarc.dev, evilcharts.com, transitions.dev,
beui.dev, bencho.dev and inspora.design are all refused by this environment's network policy (HTTP 403 at the proxy for
curl; DNS refused for the fetch tool). I could not see any source component's layout, detail or motion. Each part below
follows the component **name** in the §7 table and my knowledge of that pattern; no code or assets were copied. Someone
with the sites open should compare each part with its source. If the environment allowlists these hosts, a short pass
can tune the details.

**NATIVE-RULES (owner, `4dd66ad3`, arrived mid-run) wins where it conflicts with §7.** Two parts were adapted to it. (1) Toasts
are one glass banner above the tab bar, shown for 4 s (rule: ≥ 4 s), not a dark HUD. (2) Form fields are inset-grouped rows,
like a Form section: the label is the header and the helper or error is the footer, with no borders or focus rings. Progress
ticks, the arc ring and the run timeline are used only on H-class screens (team status, event check-in) or as plain status.
On S-class screens (orders, invoices, appeals, guardian) the rows map to `List` + `LabeledContent`; see the Native column.

### E-1. Shared kit — `proto/pages/core/c7-kit-1219e.js` (`P.c7.*`)

| Part | Source (site · component) | What it does in the prototype | Native build (NATIVE-RULES §2) |
|---|---|---|---|
| Stat tiles | affectui · Stat Card, KPI; transitions.dev · Number pop-in; bencho · Rolling counter | Value + unit + label grid, optional dot, delta and meter; digits roll into place per column (staggered) | `Grid` of `Text` + `.contentTransition(.numericText())` |
| Arc ring | bencho · Arc ring; boardui · Playful widgets (activity ring) | 270° ring that draws in, value in the middle | `Gauge(.accessoryCircularCapacity)` |
| Progress ticks | bencho · Progress ticks; boardui · Agent progress | One segment per stop; done segments pop in left→right; the current one breathes | H-class: custom segments with `accessibilityValue` |
| Status badge | kobra · Badge (dot + word); boardui · pill badges | Dot + word, or a tinted pill; live pill pulses | `Label` with a coloured dot; row value |
| Avatar group | bencho · Avatar group; transitions.dev · Avatar group hover | Overlap −30 %, rim in card colour, +n, dashed empty seats; spreads apart on press | `HStack(spacing:-8)` of `AsyncImage` |
| Run timeline | affectui · Workflow Run Timeline; bencho · Progress tracker | Rail with ✓ / spinner / hollow / ✗ nodes, meta time right, body folds under its step | `List` rows / `DisclosureGroup` |
| Step tracker | bencho · Progress tracker, Step player | Horizontal; done ✓, current ring (colour per state), rail fills to current | Status only, not navigation: custom row or `ProgressView(value:total:)` |
| Ticket | bencho · Ticket | Facts on top, side notches + dashed tear line, code stub | Wallet-like card in a sheet (H-class) |
| QR | kobra · QR Code (dot ripple) | Round modules ripple in from the centre on draw / refresh | Core Image QR + `.transition` |
| List row | kobra · Item; affectui · Card | 44–56 pt media, title, badge · one line, trailing value / chevron, inset hairlines, 72 pt | `List` row / `LabeledContent` |
| Form field | kobra · Form, Input, Textarea; affectui · Form Field | Header label, grouped field, footer helper / counter / error (shake on invalid) | `Form` › `Section(header:footer:)` › `TextField` / `TextEditor` |
| OTP | kobra · Input OTP; affectui · OTP Input | 6 cells over one input, caret on the active cell, red + shake on invalid | One `TextField(.oneTimeCode)` with a monospaced cell overlay; **candidate named exception** (NATIVE-RULES §0) |
| Hold to confirm | bencho · Hold to delete | Fill grows while held, press scale, check on complete | `.onLongPressGesture` extra path; `.confirmationDialog` stays the default |
| Card → full screen | transitions.dev · Card resize | A ghost of the card grows to the screen, then the E cover appears | `.navigationTransition(.zoom)` / matched geometry |
| Modal open | transitions.dev · Modal open/close | Scale .94 + blur → sharp | System sheet animation |
| Success | transitions.dev · Success check | Circle pops, tick draws | `.symbolEffect(.bounce)` on `checkmark.circle.fill` + `.sensoryFeedback(.success)` |
| Toast | beui · Animated Toast Stack; transitions.dev · Toast open/close, Error state shake | Glass banner above the tab bar; newest in front, older ones tucked behind (max 3), 4 s; success tick draws; error dot + shake | One shared kit banner (§2 Toasts) |
| Empty state | affectui · Empty State | Icon tile on two faint rings; title / one line / action rise in turn | `ContentUnavailableView` |
| Skeleton | transitions.dev · Skeleton loader and reveal; affectui · Skeleton | Flat blocks with a sweeping shimmer | `.redacted(reason: .placeholder)` |

All toasts (`P.toast` and every `data-toast`), every `ui.empty` / `ui.error` / `ui.noPermission` state and every `.sk` skeleton in the
prototype now use the kit, so the change reaches every page.

### E-2. Before / after with the source of each part

Screenshots (402 × 874 @2x, JPEG): `handoff/shots/owner-1219e/<part>-before.jpg` (at `c6abfcd0`), `-after.jpg`, `-after-en.jpg`.

| Page · part | Mini-program base | Before (`c6abfcd0`) | After | Source (site · component) | Shot |
|---|---|---|---|---|---|
| 队伍状态 · stat row | `pages/play/index.wxml` leadbar (到场 n/m 人) | Three numbers counting up from 0 | Stat Cards: coloured dot by 在路上 / 已完成, meter under 到场 16/18, digits roll per column | affectui · Stat Card, KPI; bencho · Rolling counter | `team-status` |
| 队伍状态 · team cards | `pages/club/topic-detail/director.js` teamView (未出发 / 进行中 / 已完成, n/m 节点) | Name + time, dot + word, one bar, avatar stack | Name + status pill top-right (live pills pulse), 📍 stop + elapsed time **ticking every second**, 8 progress ticks (current one breathes), bencho avatar group | affectui · Running Now, Agent Fleet, Progress Tracker; boardui · Agent progress; bencho · Avatar group | `team-status` |
| 队伍状态 · card → cover | — | Sheet slides up | The card grows to full screen, then the E cover appears | transitions.dev · Card resize | — (motion) |
| 队伍状态 · cover stats | same | 3/8 · 1:12 · 8 as text | Arc ring 3/8 (blue running, green done) + two stat cards | bencho · Arc ring; affectui · Stat Card | `team-status-detail` |
| 队伍状态 · stops | done-stop cards (answers) | Numbered circles in a grouped list | Run timeline: ✓ done (green rail), spinner on the current stop, hollow numbered todo; time right; answers fold under the stop | affectui · Workflow Run Timeline; bencho · Progress tracker | `team-status-detail` |
| 组队邀请 · card | `pages/team/join` (接受邀请并加入, 邀请到期) | Big avatar, bubble, facts, stacked 加入 / 婉拒 | Kicker 「组队邀请 · 10 分钟前」; 婉拒 / 加入 side by side (primary trailing); members as avatar group with dashed empty seat; card pops in; **加入 → tick draws in the card** → 已加入 state | affectui · Decision Card, Approval Card; bencho · Access request; transitions.dev · Modal open/close, Success check | `invite-card` |
| 组队邀请 · list | — (new page) | Custom rows | Item rows, badge dot + word | kobra · Item, Badge | `invites-list` |
| 邀请商家 · merchants | 招商 drawer (pages/coop) | Horizontal rows, radio right, photo → merchant | Two-column product cards: photo 4:3 with ★ chip, name, distance · category; white ring + check when picked; ⓘ → merchant page; partner / invited as badge | kobra · Product Cards, Item; affectui · Decision Card (terms, unchanged) | `merchant-invite` |
| 队伍详情 · counts | `pages/team/detail` | Three small numbers | Stat cards with rolling digits, meter under 还可加入 | affectui · Stat Card; bencho · Rolling counter | `team-detail` |
| 我的模板 · rows | — (app only) | Custom rows | Item rows 72 pt, 56 pt media, badge · one line, hairline inset past the media | kobra · Item, Badge; affectui · Card | `my-templates` |
| 我的签到码 (C sheet → tall) | `pages/activity/components/event-attendance` (我的签到码, 号码布, 更换签到码) | Square QR, bib, grey paragraph, two links | Ticket: 到场签到 / 号码布 A-128 / date · place / 签到时间 + 集合; notches + tear line; dot QR that ripples in on every 30 s refresh; draining countdown bar; one caption; two equal buttons. Tall so the code is on screen when it opens | bencho · Ticket; kobra · QR Code (dot ripple); bencho · Progress ticks (countdown) | `checkin-code` |
| 票夹入场码 / 券码 | `subpackageMember/signup` | Square-module QR | Same dot-ripple QR (`B.qr` → `P.c7.qr`) | kobra · QR Code | — |
| 活动流程 报名 › 签到 › 开局 › 联系主办 | event-attendance | Pill row | Horizontal tracker | bencho · Progress tracker | `event-steps` |
| 订单进度 | `subpackageMember/components/cy/scene-member-order-detail` | Small dots + two-line text | Run timeline, ✓ / spinner / hollow, time right | affectui · Workflow Run Timeline | `order-progress` |
| 我的申诉 · rows | `subpackageMember/appeal-mine` | Rows with grey / orange tag chips | Item rows: badge (处理中 orange, 已采纳 green, 未采纳 grey) · one line | kobra · Item, Badge | `appeals` |
| 输入邀请码 (guardian) | — (new in v4) | One field with a floating label | 6-cell OTP, red + shake on an invalid code; guardian's generated code shown as the same 6 cells; subtitle shortened to 「监护人发给你的 6 位码」 | kobra · Input OTP; affectui · OTP Input | `guardian-code` |
| 发票抬头 | `subpackageMember/invoice-title-edit` (抬头名称, 税号) | Label-left table rows | Header label, grouped field, footer helper + counter (0/100, 0/20); an invalid save marks the field and shakes it | kobra · Form, Input; affectui · Form Field | `invoice-title` |
| 我的发票 · rows | `subpackageMember/invoice` | Large cards: tag, masked tax no., two meta lines, two buttons | Item rows: doc tile, 抬头 name, badge · 单位/个人 · date, amount right; 撤回申请 stays on the detail page; filters unchanged | kobra · Item, Badge | `invoices` |
| 成绩流程 | orient-score (结算 / 公示 / 争议) | Four bars | Horizontal tracker; steps still tappable (state / 我的申诉) | bencho · Progress tracker | `result-steps` |
| 到达申诉 · progress + 说明 | `play/index.js` appealArrivalFromSheet, `guard-appeal.js` | Four bars; plain textarea; bottom 「取消」 | Tracker with the current step coloured by state (red blocked / orange review / green re-check); Form Field textarea with 0/500 counter, footer error; bottom 取消 removed (× is in the toolbar) | bencho · Progress tracker; kobra · Textarea | `arrival-appeal` |
| 结束这一局 (hold) | `play/index` pause | Fill bar | Press scale + red gradient fill (behaviour unchanged) | bencho · Hold to delete | — |
| Empty / error / no permission (all pages) | — | Bordered box, round icon | Borderless; icon tile on two faint rings; title / line / button rise in turn | affectui · Empty State | `empty-state` |
| Skeleton (all pages) | — | Gradient shimmer | Flat blocks, light sweep | transitions.dev · Skeleton loader and reveal | — |
| Toasts (all pages) | — | One dark pill, 1.6 s | Glass banner stack above the tab bar, 4 s, tick / error dot + shake | beui · Animated Toast Stack; transitions.dev · Toast open/close, Success check, Error state shake | — |

Also fixed: in English, sheets with a hand-made × (`aria-label="Close"`) lost the glass button style. The CSS only matched
`关闭`, so the button showed as a grey square on 邀请商家 and similar sheets (`proto.css`). The toast classifier uses word
boundaries in English, so "successfully" no longer reads as "full" and is not treated as an error.

### E-3. Judged against NRC / Strava (from the screenshots)
- Team status reads like Strava's group activity: one focal number row, cards with one live value (the ticking time) and one
  progress line. The cover reads like NRC's run detail: a ring plus two big numbers, then the splits list (stops).
- Check-in code: matches a Wallet pass and the NRC event ticket. The code is on screen when the sheet opens, with only one caption under it.
- Lists (templates, appeals, invoices): 72 pt rows, one subtitle line, status as dot + word, no chips. This is the Strava activity-list rhythm.
- Still short of the bar: the invoice-title page leaves a black band under its content (pre-existing page background). The
  team-detail page still has two different card styles above and below the counts.

### E-4. Checks
- `node vm.Script` on every edited JS — pass; `build_manifest.py` → 138 modules.
- Sweep (headless Chromium, 402 × 874, `index.html?phone`, **zh + en**). It covered every state of the changed pages plus
  `whats-new-1218` (`normal`, `owner-1219d`, `owner-1219b`), `notifications`, `roam?state=team-invite`, `coupon-wallet` and `team-join`.
  Result: **124 checks (62 states × 2), 0 page errors, 0 horizontal overflow, last element reachable everywhere**. Earlier batch sweeps: 44 / 0 and 66 / 0.
- Flows by script, **24 / 24 pass (12 × zh + en), 0 page errors**:
  - team card → card resize → cover (ring + timeline)
  - the live timer ticks
  - a stop folds open
  - invite 加入 → success tick → 已加入 card
  - 婉拒 → success toast
  - pick a merchant product card
  - type `ab12cd` into the OTP → `AB12CD`, full state
  - invoice save with empty fields → field error
  - check-in ticket: QR dots drawn, countdown bar drains
  - appeal submit without text → footer error
  - three toasts stack (one error)
  - invoice filter hides rows
- Only console noise: `cdnjs.cloudflare.com` blocked (embedded `games/world`, pre-existing).

### E-5. Open questions
1. **Sites unreachable.** Please allowlist the nine hosts for this environment, or attach screenshots of the named
   components. Every part above follows the component name only.
2. **OTP cells on an S-class screen** (guardian code). NATIVE-RULES §0 lists age-gate / guardian forms as system-native. Keep
   the 6-cell OTP from §7 as a named exception (built as one `.oneTimeCode` `TextField`), or use a plain field?
3. **Error toasts.** NATIVE-RULES R10 forbids HUD toasts for errors. The kit marks them red and shakes them, but at least 34 call
   sites still raise errors as toasts (失败 / 不能 / 请先 …). Should a follow-up move them to inline footers / `.alert`?
4. **Progress ticks vs `ProgressView`.** Team cards use segmented ticks (one per stop; H-class). Keep them, or use a plain
   `ProgressView` as in NATIVE-RULES §2?
5. **Invoice list.** 撤回申请 moved off the row to the detail page (one action per row). OK?
6. New words not in the mini-program: 「组队邀请 · 10 分钟前」 kicker, 「监护人发给你的 6 位码」, 「签到仅记录到场 · 截图无效」, the
   invoice helpers 「与营业执照一致」 / 「15–20 位」 / 「统一社会信用代码」.

## 12-19 · owner-1219d · design standard round 3 (NRC / Strava bar)

Brief: scheduled task `cloud-1219 proto-design-round3`; binding standard `handoff/DESIGN-STANDARD-1219.md` (§§1–7, §7 arrived
mid-run in `e4e92c5f`). Branch `proto/integrated-1218`; only `proto/` and `handoff/` changed; pushed after every commit.
Mini-program read on `XXsocietyee/chengyin` master (`8026a0c9`), `chengyinhub-xcx`, read-only. Index:
**`proto/index.html#/whats-new-1218?state=owner-1219d`** (section 「12-19 第三轮 · 设计标准（NRC / Strava）· 已改」, 10 rows,
each with state links). Registry: new review group **第三轮 · 设计标准** (`P.reviewBets.r3`); `team-invites` is `new`, every
other touched page is `redesign`, all `pending`, date `12-19` (end of `pages/core/01-review-1218.js`).

**Reference sites (§6 / §7):** inspora.design, boardui.com, kobra.systems, uiarc.dev, affectui.com, bencho.dev,
evilcharts.com, transitions.dev and beui.dev could **not** be reached from this environment (the network policy rejects
every one of them, HTTP 403 at the proxy). The patterns below follow the component names in the §7 table, NRC and Strava
as I know them; nothing was copied. Please check them against the live sites.

### D-1. §4 redesigns — references used and source components per part

| Page | References (§5.1) | Part → source component (§7) |
|---|---|---|
| 队伍状态 `club-live-board` | NRC activity detail, Strava group activity, Uber Eats tracking | stat row → affectui Stat Card + transitions.dev Number pop-in (count-up); team cards → affectui Running Now / Progress Tracker, boardui Agent progress (one bar, dot + word); avatar stack → bencho Avatar group; card → E cover → transitions.dev Card resize (E fullScreenCover); map + member markers → kobra Region Map / Marker / Avatar; per-stop list → affectui Workflow Run Timeline (answers fold under each stop) |
| 收到的组队邀请 (card) | Runbuds "Let's run", Finch goal-buddy invite, Discord invite card, ChatGPT "invited you" sheet | inviter + quote → affectui Approval Card / Decision Card; facts rows → bencho Access request; open / close → transitions.dev Modal |
| 发出邀请 (D sheet) | Strava find friends, Discord invite people | people → kobra Multi Select + Combobox (search), bencho Assignees / Selection list; chosen row → kobra Filter Chips; steps in place → affectui Stepper Form (no pill row); message → kobra Textarea (counter); preview → bencho Confirm send |
| 对方主页 (layered C/D) | Strava athlete card | avatar + 3 big numbers → affectui Stat Card; clubs → kobra Item |
| 组队邀请 page | Strava notifications / requests | rows → kobra Item + Badge (dot + word); 撤回 → bencho Inline confirm (A alert) |
| 邀请商家 | Dianping / Airbnb shop cards, NRC settings rows | merchant cards → kobra Product Cards / Item; terms → affectui Card key-value rows; send → affectui Decision Card |
| 我的模板 | NRC / Strava lists | kobra Item, Badge (dot + word); affectui Card spacing |
| 队伍详情 seats | Strava club members | bencho Avatar group; counts → affectui Stat Card |

### D-2. What changed — before / after

Screenshots (402 × 874, @2x): `handoff/shots/owner-1219d/` — `<page>-before.png` / `<page>-after.png`, plus `-en` for the
English after shots.

| Page / area | Before | After | Review link |
|---|---|---|---|
| 队伍状态 `club-live-board` | Title 队伍与答题 + grey subtitle; three tabs 队伍 / 地图 / 答题; filter chips (wrapping to two rows); each team card had status pill, sentence, 7 dot-segments, a fold-out matrix, two pill buttons; member D sheet with matrix + grey privacy paragraphs | Title 队伍状态; live dot + topic (→ 活动详情); 3 big numbers (在路上 / 已完成 / 到场 16/18, count up); one list of team cards: name + elapsed time, status dot + word · 第 n 站 · 站名, one progress bar n/8, avatar stack + n 人 · 1 分钟前; tap → **E cover**: live map with every member's avatar, panel rising over it (name, status, 3 stats), 成员 rows 68 pt (→ profile, 队长 caption, 「1 分钟前 · 邮政大楼附近」, 未共享位置 in orange), 站点 rows with answers folded per stop (✓ / ✗ per member, 答案 caption), 路线 → 剧情与玩法; one caption 「仅本场导演和队长可见」 | `#/club-live-board`, `?state=team`, `?state=ended` |
| 收到的组队邀请 | `team-join` page (mini-program layout) only; no card, no message, no club link | Card from 通知 (new row), 组队邀请 list and the roam map pill: inviter avatar 80 + name + 邀请你加入, message bubble, team cover, 场次 / 章节 / 队员 3/4 rows, club row → club detail, white 加入 + 婉拒, expiry caption; states joined (查看队伍) / 邀请已失效 / 队伍已满 / 去买这一场的票. Opens as D when taller than the centred card allows (framework rule) | `#/team-invites?state=card` (`card-joined`, `card-expired`, `card-full`, `card-ticket`), `#/notifications`, `#/roam?state=team-invite` |
| 发出邀请 | `teamInvite` sheet = share card + copy link only | D sheet, two steps in place: search, 还剩 n 个空位, chosen avatars, 推荐 / 俱乐部成员 rows with checkboxes (limited to open seats), tap avatar → 对方主页 (layered; 37 场 / 102 公里 / 1 一起玩过, clubs → club, 查看完整主页, 选为队友), 分享邀请链接 row; step 2 (× stays at the leading edge, back chevron next to it): 发给…, 场次 radio rows, 章节 segmented control, 留言 ≤ 50 with counter, live 「对方看到的」 preview; 发送邀请 · n 人 | `#/team-invites?state=send`, `profile`, `send-2` |
| 组队邀请 (new page) | — | 收到 / 发出 segmented; rows 72 pt; sent statuses 待回复 / 已加入 / 已婉拒 / 已过期 / 已撤回 as dot + word; 撤回 → A alert; + → send flow. Linked from 队伍详情 「已发出的邀请 · 2 待回复」 | `#/team-invites?state=sent` |
| 邀请商家 (`club-director`) | Step pills 选商家 / 选站点 / 发出邀约, in-content 「‹ 上一步」, letter avatars, three steps, terms as a paragraph | Two steps in place; × fixed at the leading edge, back chevron next to it on step 2; merchant cards (photo, name, ★ rating · distance · category; photo → merchant page; partner / invited shown as dot + word); step 2 merchant row (→ merchant), 站点 radio rows (taken / invited dimmed with dot), 条款 3 key-value rows (合作方式 / 玩家权益 / 有效期至), 留言 ≤ 50, 发出邀约 | `#/club-director?state=merchant-invite`, `merchant-confirm` |
| 我的模板 | 16 pt margins, 62 pt rows, coloured chip, two-line grey reasons | 20 pt margins, 72 pt rows, status dot + word · one-line note (reasons shortened) | `#/my-templates` |
| 队伍详情 | Badge 「队长」 overlapping the avatar; four chips wrapping onto two rows | Seats: avatar + name + 队长 / 队员 caption (tappable → profile), empty seats 「空位 · 邀请」; counts as a 3-column number grid; expiry caption; 「已发出的邀请」 row; prototype demo button removed | `#/team-detail` |
| Every sheet (Close) | Mixed: × leading on most medium sheets and sheets with their own header, trailing on centred cards, full-screen covers and D sheets with a framework header (counts in D-3) | Owner rule updated mid-run (`298c68e7`, NATIVE-STANDARD-1219 → HIG sheets): Close in the cancellation position — **leading edge, same place on every sheet** — Done / ✓ and menus trailing; in a D sheet a back chevron sits right after the ×, so the × never moves between steps (`proto.css` `.sh-x` / `.cover-x` / `.tall-hd`, `clubs-a/00-shared.js` `.ios-sh`, custom headers of the new sheets). The first commit of this round (`f5515fc3`) had moved × to the trailing edge per the earlier §3 text; that is reverted | `#/settings` → 隐私与定位, `#/club-director?state=merchants`, `#/team-invites?state=send-2` |
| In-content back / close buttons | 「关闭」 / 「返回」 / 「返回上一页」 / 「上一步」 buttons at the bottom of 17 files' pages and sheets | Removed; dead-end states got a way forward: 去首页, 去俱乐部, 看看其他俱乐部, 回到俱乐部, 申请成为主理人, 重试, 取消 | e.g. `#/club-roles?state=no-permission`, `#/club-workbench?state=gone` |
| 发布活动 `publish-activity` | Step-pill row 活动内容 / 票务与合作 / …; bottom 「上一步」; success = text only (dead end) | Caption 「2 / 3 · 票务与合作」; nav back steps back; success → 查看项目 / 完成 | `#/publish-activity?state=step2`, `success` |
| Copy | 「原型 / 演示 / 模拟」 in labels and toasts (23 files); grey explanation paragraphs | Neutral action words; short labels: play hub cards (跟着故事，一站一站解锁 …), 6 家小店 · 30 天内任意顺序, 带成员走城市主题、办线下活动, 2 位玩家拍到同一年份才上图, 让信任的人知道你在哪, 默认不出现在「附近的局」, 金点：合作商家彩色版，核销后解锁, 每周日 21:00 更新, … | `#/play-hub`, `#/fe-play`, `#/stamp-set` |
| Entities | Club / merchant names as plain text on ~30 pages | `core/zz-entity-1219d.js`: plain-text club / merchant names become links (club → `club-detail`, merchant → `play-merchant`); pages that are the entity itself are skipped | `#/dc-events`, `#/user-profile`, `#/journey-report` |
| Bugs | `play-sensor` default state printed a raw JS error; `friend-profile` scrolled sideways; en pass crashed on a detached node (crew-diary / club-badges / club-enroll in en) | Fixed (default → list; hero scaled vertically only; null guards in `zz-en.js` and `proto.js translateTree`) | `#/play-sensor`, `#/friend-profile` |

### D-3. Audit numbers (headless Chromium, every page's default state + every page sheet, zh)

| Check | Before (`85b1a32e`) | After |
|---|---|---|
| Sheets with Close on the leading edge / trailing edge (all page sheets opened from the default state) | 196 / **104** (inconsistent) | 298 / **0** |
| Step-pill rows (sheets / flows) | 2 (`club-director` 邀请商家, `publish-activity`) | 0 (remaining `.stepper` = quantity steppers; onboarding progress dots kept) |
| In-content 返回 / 关闭 / 上一步 buttons (source grep) | 34 | 0 |
| 原型 / 演示 / 模拟 in visible strings (source grep) | 28 | 0 |
| Pages with horizontal scroll | 1 (`friend-profile`) | 0 |
| Terminal states with no action | 1 (`publish-activity?success`) | 0 |
| Page errors (default states + page sheets) | 0 | 0 |
| Long grey lines (≥ 40 chars at ≤ 14 px, default states + sheets) | 40 | 35 (the rest are legal / rules sheets, user posts, the review index) |
| Text under 11.5 px (text nodes) | 26 | 13 |

### D-4. Checks
- `node vm.Script` on every edited / new JS — all pass; `build_manifest.py` → 137 modules.
- Final sweep (headless Chromium, 402 × 874, `index.html?phone`, **zh + en**): every state of every page marked 第三轮 plus
  `whats-new-1218` (incl. `owner-1219d`) — **1 300 checks (650 states × zh + en): 0 page errors, 0 user-scrollable horizontal
  overflow, right page everywhere** (`publishkit` is the 发布 tab alias and lands on the root, as before). Reachability flagged
  4 states (`stamp-set` sheets ×2, `publish-activity` `tpl-error` / `collab-error` sheets); each was checked by screenshot after
  scrolling — all content is on screen (the flags came from a horizontal stamp row and a sheet still springing in). Pages
  changed after the sweep (`publish-activity`, `journey-xmas-city`, `play-sensor`, `settings`, `crew-diary`, `club-badges`,
  `club-enroll`) were swept again: 140 checks, 0 failures.
- Bugs the sweep found and fixed: the en pass crashed on a text node detached by the entity linker (`zz-en.js` flush and
  `proto.js translateTree` now skip null); `publish-activity` drew black labels on the dark backdrop (its light skin never
  applied) — it now uses the app's dark field style; the 圣诞寻树 route panel facts were explanatory sentences (shortened).
- Flows clicked by script (zh + en, **20 / 20 pass each, 0 page errors**): team card → E cover → stop folds → member → profile; notification → invite card → 加入 → 查看队伍;
  婉拒; roam pill → card; 邀请队友 → pick 2 (third blocked by seats) → avatar → profile → 选为队友 → 下一步 → 场次 / 章节 / 留言
  (preview updates live) → 发送 → 组队邀请 发出 → 撤回 alert → 已撤回; 邀请商家 → card → 下一步 → back → stop → 发出邀约.
- After the owner's Close-placement update (`298c68e7`): Close moved to the leading edge on every sheet (audit 298 / 0), the
  three stragglers fixed (`template-detail` preview, `merchant-intro` search sheets via `.pick-bar`), the new headers' × styled
  by class so it stays round in en; re-run: 20 / 20 flows zh + en, 36 sheet-state sweep checks zh + en — 0 failures; the
  sheet screenshots in `handoff/shots/owner-1219d/` were retaken.
- Screenshots of each redesigned page were looked at against NRC / Strava before committing (spacing, one focal element,
  dot + word status, × position, no grey paragraphs).

### D-5. Open questions
1. **Team-status scope:** positions and answers are shown to the director and leaders only; is the 到场 16/18 number the
   check-in count (mini-program 到场 n/m 人) or players in teams?
2. **Invitations:** personal message, chapter choice and invitee profile are new (mini-program: invite code / link only) —
   backend needs `team_invite` with `message`, `sessionId`, `chapterId`, `status` (pending / joined / declined / expired /
   withdrawn) and an expiry. Is the 24 h expiry right? May a player invite into a team whose session needs a ticket
   (card shows 去买这一场的票)?
3. **Merchant invitation message:** the mini-program 邀约承接 layer has no message field (coop invites have 邀请语 ≤ 100);
   here ≤ 50 to match the team invite. OK?
4. **team-join page** stays for deep links / codes (mini-program route); notifications and the map now open the card. Keep both?
5. **Entity links** cover the known clubs and merchants in mock data; people names are linked only where the page draws
   them as rows (team status, invites, team detail).
6. The §6 / §7 sites were unreachable here; a pass with them open may change details of the team cards and invite card.

## 12-19 · owner-1219c · aligned with the owner's v4 prototypes (what changed)

Brief: scheduled task `cloud-1219 proto-v4-align`. Built on round 2 (owner-1219b, `5d2e02ca`). Branch `proto/integrated-1218`;
only `proto/` and `handoff/` changed; pushed after every commit. The owner's v4 prototypes (2026-10-27, mini-program based) were
not visible to this task — the work follows the summary in the brief. Mini-program read on `XXsocietyee/chengyin` master
(`8026a0c9`), `chengyinhub-xcx`, read-only; its words are used wherever it has the item. Index: **`proto/index.html#/whats-new-1218?state=owner-1219b`**
(new section 「12-19 负责人 v4 原型对齐 · 已改」 on top, 7 rows with state links); new review group **v4 对齐 · 队伍 / 活动 / 未成年**
in the 新增 · 待审 list; registry marks in `pages/core/01-review-1218.js` (end of file): new pages kind `new`, changed pages kind
`redesign`, all `pending`, date `12-19`.

### C-1. Topic detail · 组队 / 开局前准备 / 参与品牌 (`topic-detail`, `topic-template/topic.js`)
- **Already there:** 组队 card with 已组 N 支队伍 / 还差 N 人 and 查看本场全部队伍; 开局前准备 row + sheet (可玩时段, three ticks,
  开始游玩 disabled until ready); **参与品牌** (外滩夜行俱乐部 → club-detail, 思南书局 / 老码头咖啡 → merchant) — unchanged.
- **Added:** team rows with start time · 集合点 in the mini-program format (`12/13 14:00 · 思南公馆南门`), 3/4, 还差 1 人 (hidden
  when full; a full 4/4 team added); header total = sum of missing places; bought → each team opens `team-detail`;
  「查看本场全部队伍 ›」 → `my-teams` 本场招募 (`{tab:'recruit'}`). Prep row words from the mini-program `_loadPrep` / `_buildPrep`:
  正在加载… / 开局前准备加载失败 · 轻点重试 / 夜间 20:00–06:00 开放 / 还有 2 项未勾选 / 已全部勾选 (updates live), plus a
  signed-out row (登录并购买后可查看, not in the mini-program). 开始游玩 runs the safety pre-check first (refused → neutral line
  按平台规则，现在不能开始这个主题。).
- States: `applied` (2 项未勾选), `prep-done`, `prep-night`, `prep-loading`, `prep-error`, `prep-refused`, `signed-out`.

### C-2. 我的队伍 (`my-teams`) and 队伍详情 (`team-detail`), `clubs-b/team.js`
- **Already there:** 已通过 / 审核中 / 带队 / 未通过 counts, 我的 / 附近招募 tabs; 5-node matrix, 全队已完成 n / 5, 本场队伍排名,
  退出队伍 / 解散 A alerts, 举报队伍. Mini-program basis: `subpackageRoam/my-teams` (本场招募: 已加入 · 进入队伍 / 可申请 · 申请加入,
  full teams not listed) and `pages/team/detail` (doneTaskIds, threshold ratio / activeCount / required).
- **Added:** the four counts are filter tabs; 本场招募 (session line, 已加入 → 进入队伍, 可申请 → 申请加入 → alert → 申请审核中,
  满员的队伍不列出), opened by `{tab:'recruit'}` or state `recruit`. Shared renderer **`P.teamMatrix`**: rows = members with
  队长 / 队员 / 我 / 不在岗 tags, columns = numbered nodes with a legend (fits 402 px), done / not done dots, a 全队 row (完成 or
  k/required), 「全队已完成 3 / 8 个节点」, rule 「当前在岗 3 人，每项需 2 人完成」 with required = ceil(ratio × 在岗), grey note that
  each `/api/play/arrive` adds the node to `members[].doneTaskIds`; a prototype demo link (林夏扫码到达第 4 个节点 → 4 / 8).
  Ranking sorted, out of /8. Grey note 「退队不退款，退票请到订单 · 去订单」 → order-list.
- **Leader / director view:** `club-live-board` (round 2) team cards and the member D sheet now use the same matrix (plus answers
  and location; a node counts as done for a member when arrived and not answered wrong).
- Fixed in passing: 撤回申请 / 申请 in 我的队伍 looked for `#dialog .btn.primary` (old dialog), so the list never updated; now uses the kit's `.rv-btn.pri`.
- States: team-detail `running-member` (new) + `running`, `ended`; my-teams `rows-ok`, `rows-wait`, `rows-lead`, `rows-bad`,
  `recruit`, `recruit-loading`, `recruit-error`, `recruit-empty`, `recruit-guest`.

### C-3. In-play menu and station card (`play-session`, `gameplay/play-session.js` + new `gameplay/zzz-1219c-play-menu.js`)
- **Already there:** tools-sheet rows 扫码到达, 暂停这一局 (tap only), 旅程手记, 入场码, 自动记录足迹 / 到点提醒 toggles, 同路的人
  (simple sheet), 队伍广播 (round 2); the 就在前方 stop sheet with the story. **Not reachable before:** the play screen is the
  embedded game, so the tools sheet could not be opened.
- **Added:** a glass **更多** pill (bottom-left over the game) opens the tools sheet, rebuilt in the mini-program's row order:
  队伍广播 (stays first), **联系主办 / 联系商家** (club for club topics, station merchant for free explore → A alert
  「拨打「外滩夜行俱乐部」的电话？」 → call sheet 呼叫 021 …; grey note 「拨号不代表已接听或救援已受理；不上传你的位置。」),
  同路的人 → **同行者榜** (rank, n 关 · time, 打个招呼, my row, empty), **暂停这一局** (tap < 180 ms pauses / resumes; hold 3 s fills a
  red bar 「还有 n 站未完成 · 松开取消」 and ends → play-recap), **队伍位置 3/4** (D sheet: dark map, stops, team markers, member list,
  实时 · 每 15 秒更新, consent note), 切换章节, 旅程手记 (→ journey-report), 我的权益 · 入场码, and the rest. Free explore variant:
  联系商家, 入场码, 旅程手记, 自动记录足迹, 到点提醒, no 队伍位置. **Station card:** 第 n 站 · 已完成, story, result,
  「去<下一站> ›」 (last stop: 去看本局结果 ›).
- States: `menu`, `menu-free`, `contact`, `team-pos`, `board`, `board-empty`, `holding`, `station`.

### C-4. Event flow 报名 → 签到 → 开局 → 联系主办 (`official-detail`, `ticketing-a/activity.js`)
- **Already there:** sign-up (立即报名 → 报名成功 → `joined`); 号码布 / 签到码 and the grey dial note only on the host console
  (`official-ops`). `meetup-checkin` is the club meetup check-in (different flow, untouched). Mini-program basis:
  `pages/activity/components/event-attendance` (集合与联系, 联系主办 · 拨打, 到场签到 18:30 开放 / 可签到 / 已签到 / 已截止,
  我的签到码, 号码布, 更换签到码 「旧码会失效，签到记录保留。」).
- **Added** on the player view: step strip 报名 › 签到 › 开局 › 联系主办; 集合与联系 (meeting point → navigation, 联系主办 · 城瘾官方 →
  A alert → 拨打, grey note); 到场签到 (status chip, window 12月20日 18:30 至 19:30 北京时间); **我的签到码** C sheet: QR, 号码布
  A-128, code redraws every 30 s with a countdown, 更换签到码 A alert; rule 「签到仅记录到场，不影响计时、成绩或奖励」; 开局 →
  play-session after check-in or after the window closes (开局不需要先签到).
- States: `checkin-soon`, `checkin-open`, `checkin-code`, `checked-in`, `checkin-closed`, `contact-host` (+ `joined`, `wait-start` show the sections).

### C-5. Arrival appeal and results (`play-arrive`, `orient-score`, `appeal`)
- **Already there:** `appeal` (我的申诉) matches `subpackageMember/appeal-mine` — 账号信誉 正常 / 受限 + explain sheet, 全部 / 处理中 /
  已有结论, loading / empty / error / signed-out / restricted; settings row 我的申诉; orient-score 结算本局, 计分申诉, 成绩争议 with
  争议提交截止时间; play-arrive `guard`, `appeal`, `appeal-sent`, `pending`.
- **Added:** play-arrive `blocked` (移动速度异常，本次到达未记录 / 如有误判可申诉; 申诉 · 扫码到达 · 先去下一站), C sheet
  **申诉这次到达** (4 reason chips + 1–500 text, validation), `appeal-sent` = 复核中, `reverify` (原局重验: 申诉已通过，请在本节点重新确认
  到达 → alert 重新现场核验 「仅本次获取当前位置；仍执行原现场条件和速度距离守卫，不补发奖励。」 → passed), `rejected`; step strip
  被拦下 / 申诉 / 复核 / 原局重验. orient-score 成绩流程 card 结算 → 公示 → 争议 → 我的申诉, states `public` (暂列), `disputed`,
  `final`. appeal lists a 到达申诉 row. Words from `play/index.js` (appealArrivalFromSheet, reverifyGuardArrival), `arrival-guard-view.js`, `guard-appeal.js`.

### C-6. New · 未成年模式 / 监护授权 (`member/zz-1219c-minor.js`; `core/roots.js` login; `member/settings.js`)
- **Already there:** nothing — the prototype's login went straight to 我的; the mini-program has no age gate, birth date or guardian
  flow (its 用户服务协议 §十: 「城瘾暂不面向未成年人提供注册和使用服务」).
- **Added:** `age-gate` after 登录 / 通过 Apple 登录: inline date wheel, live age from the birth date; 已满 18 周岁 → done;
  **未满 18 周岁 → guardian flow** (what the guardian authorises, three steps, 我已拿到邀请码 / 请监护人授权 / 先逛逛); 暂不填写 →
  `unknown` (not adult: browse and checkout ok, birth date needed before sign-up). `guardian-auth`: guardian enters the child's
  name + **birth date** (required; disabled if 18+) and relationship → 生成邀请码 (24 h, single use, 发给孩子 / 重新生成) → child
  enters the code → confirms seeing guardian (masked), birth date and the scope (**姓名 + 手机号，用于报名**; not location, photos,
  chats or payment), 不是我的监护人 A alert → both see the active record; guardian 撤销授权 A alert → `revoked`. `minor-mode` hub
  (settings row 「未成年模式」 added): status, 我是监护人, 我授权的孩子, rules incl. **下单付款不需要监护授权** and ends on the 18th birthday.
- States: age-gate `normal` `adult` `minor` `unknown` `submitting` `error`; minor-mode `normal` `minor` `minor-none` `unknown`
  `loading`; guardian-auth `guardian` `guardian-code` `guardian-active` `child-enter` `code-invalid` `child-confirm` `child-active` `revoked` `loading` `signed-out`.

### C checks
- `node vm.Script` on every edited / new JS: `manifest.js` (135 modules), `pages/topic-template/topic.js`, `pages/clubs-b/{team,club-live-board}.js`,
  `pages/gameplay/{play-session,zzz-1219c-play-menu,opt-play-arrive}.js`, `pages/ticketing-a/activity.js`, `pages/member/{growth,trust,settings,zz-1219c-minor}.js`,
  `pages/core/{roots,01-review-1218}.js`, `pages/zzz-integrate-1218/whats-new.js` — all pass.
- Per-lane sweeps (headless Chromium, 402×874, `index.html?phone`, zh + en; every changed state and the sheets opened on top):
  topic-detail 16, my-teams / team-detail / club-live-board 100, play-session 18, official-detail 18, play-arrive / orient-score /
  appeal / settings 32, minors 44 — 0 page errors, right page, no horizontal scroll, last element reachable.
- Flows clicked (zh + en, 0 errors): prep sheet tick → 已全部勾选 → 开始游玩; refused / retry; team row → team-detail; footer →
  本场招募; arrive demo 3 → 4 / 8; 申请加入 → 申请审核中; 退出队伍 alert; 更多 pill → pause / resume; 联系主办 → alert → 呼叫;
  队伍位置 sheet; station card → 去<下一站> ›; hold 3 s → play-recap; 出示签到码 → countdown → 更换签到码 → 模拟已扫码 → checked-in;
  blocked → 申诉 sheet (validation) → 复核中 → 原局重验 → passed; public → 提出成绩争议 → disputed → 我的申诉 row; login → age-gate →
  wheel → adult; guardian-active → 撤销授权 → revoked.
- Final combined sweep after the registry / whats-new edits (same rules; 75 states across the 15 changed pages incl. login, settings, whats-new-1218 `normal` / `owner-1219b` / `questions`): **150 checks (75 × zh + en), 0 failures**; whats-new owner-1219b shows the new section (7 rows) in zh and en and its state links open the right page.
- Only console noise: `cdnjs.cloudflare.com` blocked (embedded `games/world`, pre-existing).

### C open questions
1. **Minors vs. the service agreement:** the mini-program's 用户服务协议 §十 (and the privacy guide's minors section) says 城瘾 does not
   serve minors; the v4 guardian flow contradicts it. Which wording wins? Also: checkout needs no guardian authorisation while
   sign-up does — under PIPL under-14 data needs separate guardian consent; please confirm. Code lifetime (24 h, single use),
   auto-end at 18, revoke leaving orders untouched, and showing the age gate at first sign-in (not first sign-up) are this design's choices.
2. **Team progress rule:** ratio 50% (server-side in the mini-program) — confirm; 不在岗 members' nodes don't count; on
   club-live-board a wrong answer = node not done for that member.
3. **Check-in code:** refreshes automatically every 30 s (mini-program: 更换签到码 by hand only). Confirm interval; may 开局 happen
   before check-in? The flow is only on `official-detail` — add it to the club event page too?
4. **Contact host:** the mini-program never shows the phone number; here a call sheet shows it after 拨打. May the number appear?
   The 更多 pill sits bottom-left over the embedded game and may overlap the game UI on a real device.
5. **Appeals:** the 4 reason chips are new (mini-program: free text); 到达申诉 rows in 我的申诉 need `/api/orient/scoring/mine` to
   return guard appeals; the 公示 copy (「公示结束后名次和奖励才最终确定」) is inferred from 暂列 + the deadline line.
6. **Topic detail:** each team row opens 队伍详情 (mini-program: the whole card opens 本场招募); keep the signed-out 开局前准备 row?
7. **Not seen:** the owner's v4 files themselves — if any wording there differs from the mini-program words used here, the v4 wording should replace it.
8. Backend: no birth date / guardian / per-member position / player check-in-code rotation endpoints yet; contacts, members and board rows are mock.

## 12-19 · owner review round 2 (what changed)

Brief: scheduled task `cloud-1219 proto-review-2`. Branch `proto/integrated-1218`; only `proto/` and `handoff/` changed;
pushed after every commit. Index of the changes: **`proto/index.html#/whats-new-1218?state=owner-1219b`** (section
「12-19 负责人反馈 · 第二轮 · 已改」, one row per change with review links). Mini-program read on `XXsocietyee/chengyin`
master (`8026a0c9`), folder `chengyinhub-xcx`, read-only.

### R2-1. Recap video and every 9:16 / story export removed

- Deleted `sc-clip` (`pages/scan-collectible/clip.js`: 9:16 回顾片 + 3:4 卡片) and its share sheet `sc-share`
  (`scan-collectible/00-shared.js`). The three entries 「做一段回顾片」 are gone: `sc-find` collected / hidden (only
  「看看我的收藏」 is left), `sc-find` already (「看看收藏」), `sc-item` dock (removed; bottom padding reduced).
- `bp-share` (stamps, crew diary): the 9:16 · 快拍 / 3:4 · 帖子 picker is removed — one plain 3:4 image. Buttons
  「分享 3:4 卡片」 → 「分享图片」 (`stamp-set` detail / found hidden stamp).
- `game-recap` last page: the 9:16 / 3:4 export card, ratio picker, 保存图片 and 分享 are removed; the page ends with
  「回到本局结果」 (back to `play-recap`, which keeps its pre-12-18 share poster) and 「再看一遍」.
- `bc-share` (club event share): the 9:16 竖版 card and the 3:4 / 9:16 segmented control are removed — one 3:4 image.
- **Interpretation, please confirm:** the owner said "keep a plain share image only where it already existed before
  12-18". The stamp, diary and club-event pages are themselves 12-18 pages whose share sheet existed from their first
  version; I kept them as a **plain 3:4 image** (no video, no story ratio) rather than deleting share from those pages.
  If you want no share at all on 12-18 pages, it is a two-line change (remove the share buttons in `passport.js`,
  `recaps.js` crew-diary nav, `zz-bets-clubs` `X.share` callers).

### R2-2. 常客 / Local Legend removed

`station-legend` (`pages/zz-bets-clubs/legend.js`) deleted with its poi-detail row (it was injected by that file, so
`poi-detail` is back to its own layout), registry lines (`00-review-status.js`, `01-review-1218.js`), whats-new rows (EN
line) and the two open questions (merchant perk; poi-detail hook string). `REFERENCES.md` rows removed.

### R2-3. 活动导演台 · 商家 → D tall sheet + 邀请商家 (direct invitation)

`pages/clubs-b/club-director.js`. Mini-program read first: `pages/topic/components/project-host/index.wxml` (招商 drawer,
附近商家 layer, 邀约承接 layer), `pages/club/topic-detail/{index.wxml,director.js}`, `pages/coop/{list,invite-detail}`
and `pages/coop/shared/utils/merchant-official-channel.js` (status words). Words used are theirs.
- 商家 is now **type D** (`{ tall: true, title: '商家', sub: topic }`: large title, round ×, parent scales back, docked pill).
  Content, top to bottom: 已招站点 2/4 · 待处理申请 · 还没人接 (the drawer's three cells); **站点** — every stop with
  已承接 (merchant + contact) / 已邀请 (待对方确认) / an 「邀请商家」 pill; **收到的申请** with 确认; **定向邀请** —
  the invitation log with its state: **已邀请** (sent time, "8月30日招商截止前没回复就过期", 撤回 → type-A alert
  「撤回协作邀约？」), **已接受**, **已拒绝** ("对方已拒绝，可再邀其他商家。" + 再邀别人 while the stop is open),
  **已过期** (再邀一次), **已撤回**; contact rule note; dock 「邀请商家」 with the 招商截止 note.
- 「邀请商家」 opens the kit's **second card** (D, stacked): ① 选商家 — 附近商家 (or 为「站」找商家 when started from a
  stop row), 招商码 / 发给好友, search (live filter, empty state 附近暂时没有可以邀约的商家), partner / already-invited
  merchants disabled; ② 选站点 — only stops nobody takes and with no pending invitation; ③ **邀约承接** — merchant +
  stop, 这一站的合作方式 (tier + terms, read-only: "商家只能接受或拒绝，不能换档"), 有效期 = 招商截止; dock
  「发出邀约」 → 正在发出… → the card closes, the new row shows 已邀请 at the top and the stop turns 已邀请.
  Started from a stop row the stop is preset (pick merchant → send).
- Review states: `club-director?state=merchants` (sheet open), `merchant-invite` (second card, step 1),
  `merchant-confirm` (step 3).
- Difference from the mini-program: there the flow starts from the stop (站点 row → 招商 → 附近商家 → 邀约承接); the owner
  asked for pick merchant → stop → send, so the dock button starts with the merchant and the stop rows keep the
  mini-program order. The mini-program has no single "invitation log" on this drawer (statuses live in `pages/coop/list`);
  the 定向邀请 list brings them into the sheet.

### R2-4. Players can broadcast

New `pages/gameplay/zz-team-broadcast.js`; row added on top of the old in-play tools sheet (`play-session.js`).
- **Mini-program:** only the **leader** can broadcast — `pages/play/index.js` `leadBroadcast()` (cyModal 「队长广播」,
  placeholder 「对全队说一句…」), server `ApiClubLeadController /broadcast` ("只有队长可以广播", 200 characters, content
  check), shown to the team as 「队长：…」. The director's 定向广播 (`project-host` broadcastSheet / `club-director-broadcast-sheet`,
  50 characters, 已发出 / 会收到 / 这次没发 / 今天还能发 n 条, only while the session runs) is unchanged here.
- **No player broadcast exists in the mini-program**, so this is new, modelled on those two: **队伍广播** (type D):
  发给 我的队伍 (5 人) / 本场全部 (4 队 18 人); 50 characters with a counter; quick phrases; 本场还能发 n 条 / 会收到 n 人;
  limits **5 per player per session, 本场全部 at most once every 10 minutes**; after sending the mini-program's sent view
  (已发出 n 人 · 会收到 · 这次没发 · 本场还能发 + the quote, 完成). A received broadcast is pinned on the play screen
  (「广播 · 阿柚 · 二队」 + 回一句).
- **Where:** the prototype's play screen is the owner's embedded game (`core/zz-games.js` replaces `play-session` /
  `orient-world` with `games/world`, unchanged), so the mini-program's place (the tools sheet) is not reachable there.
  The entry is a glass 「广播」 pill drawn by the prototype over the game, next to its back button (like 开始导航).
  The tools-sheet row is also added for when the native play screen exists.
- **Director control:** club-director 更多 → **现场 → 允许队员广播** (on by default). When off, the player pill is greyed
  and opens a C sheet with the reason (state `play-session?state=broadcast-off`; toggling it in the director page
  also turns the player pill off in the same browser session).
- Review states: `play-session?state=broadcast` (compose open), `team-broadcast` (received broadcast pinned),
  `broadcast-off`.

### R2-5. New page · 队伍与答题 (`club-live-board`, director / leader)

New `pages/clubs-b/club-live-board.js`; entries: club-director live tools 「队伍与答题」 (first button) and the 队伍进度
sheet (new 现场看板 row). Registry `{kind:'new', status:'pending', date:'12-19', bet:'clubs'}` with a why box.
- **队伍**: filter chips 全部 / 未出发 / 进行中 / 已到站 / 完成 with counts; per team: status pill, where it is
  (在第 4 站 · 正在答题 / 去往第 3 站 · 约 4 分钟 / 在集合点 / 7 站全部完成), 7-segment progress (done / current),
  members (leader tag, last answer time, location shared / 未共享位置), 在地图上看 / 看答题.
- **地图**: the prototype's real-map approach — `GP.map` on the baked dark map `assets/gameplay/map-9914601-dark.jpg`
  with the route's 7 stops, numbered team markers coloured by status, member dots for the selected team (players who
  did not share are not drawn), 实时 · 每 15 秒更新 chip, team chips, a card for the selected team.
- **答题**: stop chips; the question and the answer (host only); totals 已答 / 答对 / 答错 / 未到; per team, per member:
  answer, 正确 / 错误 / 答错 · 可再答 / 已提交 (photo, free answer), time, 第 n 次. Tap a member → **D sheet**
  「<name>」 with status + location and the full 答题记录 (wrong answers show the right one).
- **Privacy (also in the why box and on the page):** positions only while the session runs, only for this session's
  director and leaders, only for players who agreed before starting (行踪轨迹 is sensitive personal information under
  PIPL — separate consent, can be turned off); none after the member leaves or the session ends (state `ended` shows a
  locked map, status and answers stay). Answers: "答案只给主办方和这一站的接待方看" (topic-story wording).
- States: `normal`, `map`, `answers`, `member`, `ended`, `loading`, `empty`, `error`, `no-permission`.
- **Mini-program basis / gaps:** team status words from `topic-detail/director.js` teamView (PREPARING 未出发,
  RUNNING 进行中, COMPLETED 已完成; the owner's 已到站 added), team progress n/m 节点 and the 队伍位置 n/m row in
  `pages/play/index.wxml`; the done-stop card "你的答案 …，答案 …" in play; 查看答案 in `topic-story`. The mini-program has
  **no per-member answer list and no live map of member positions** — both are new, designed from those pieces.

### R2-6. Pop-ups, registry, index

- Every new pop-up is on the A–F kit: 商家 D, 邀请商家 D (second card), 撤回 A, 队伍广播 D, 队员广播已关闭 C,
  成员答题记录 D. Kit fix in `proto.js`: a D sheet with a subtitle showed "title+subtitle" run together in the collapsed
  inline title; it now shows the title only.
- Registry (`01-review-1218.js`, end of file): `club-live-board` new · pending · 12-19; `club-director`, `play-session`,
  `sc-find`, `sc-item`, `game-recap`, `passport-sets`, `stamp-set`, `crew-diary`, `club-event`, `poi-detail` set to
  pending · 12-19 with a 「12-19 第二轮」 note (club-director stays kind `new`, the others keep their kind).
- `whats-new-1218`: new state `owner-1219b` and the round-2 section on top of `normal`; `club-live-board` appears in the
  俱乐部 · 聚会 group (EN line added). English for every new string (`L()` in the new code, 7 entries in `i18n.js`).
- `manifest.js` regenerated (133 modules).
- Side effect: the 队伍进度 sheet (club-director `teams`) got one more row (现场看板 → 队伍与答题), so the kit's auto rule now opens it
  as D instead of C (content taller than the medium detent).

### R2 checks

- `node vm.Script` on every edited / new JS: `proto.js`, `i18n.js`, `manifest.js`, `pages/core/{00-review-status,01-review-1218}.js`,
  `pages/zzz-integrate-1218/whats-new.js`, `pages/clubs-b/{club-director,club-live-board}.js`,
  `pages/gameplay/{play-session,zz-team-broadcast}.js`, `pages/scan-collectible/{00-shared,player}.js`,
  `pages/bets-passport/{_shared,passport,recaps}.js`, `pages/zz-bets-clubs/00-shared.js` — all pass.
- **Sweep** (headless Chromium, 402×874, `index.html?phone`, zh + en): every state of `club-director` (14), `club-live-board` (9),
  `play-session` (9), `sc-find` (10), `sc-item` (5), `game-recap` (6), `passport-sets` (5), `stamp-set` (11), `crew-diary` (6),
  `poi-detail` (10), `whats-new-1218` (10), `club-event` (7), `sc-collection` (6), plus 13 sheets opened on top (商家, 邀请商家,
  更多, 队伍进度, 成员, 定向广播, 成员答题记录, 队伍广播, 队员广播已关闭, play tools, bp-share ×2, bc-share) = **121 checks × 2
  languages = 242: 0 page errors, 0 wrong-page loads, 0 horizontal page scroll, last element reachable after scrolling, every D
  sheet has the kit header (large title + round ×) and scales the parent back.** Notes: the only console errors are
  `ERR_TUNNEL_CONNECTION_FAILED` on `play-session` (the embedded `games/world` asks cdnjs — pre-existing); C sheets report
  scrollWidth 8 px wider than the sheet but have `overflow-x:hidden` (cannot be panned — kit behaviour from 12-19);
  `passport-sets` 最近盖到 is an intended sideways scroller.
- **Flows clicked** (zh + en, 0 errors): 商家 → 邀请商家 (stacked card) → search (filter, empty state) → pick 幸会咖啡 → 下一步 →
  pick 第 4 站 → 下一步 → 上一步 → 下一步 → 发出邀约 → card closes, new 已邀请 row on top, stop 4 已邀请, toast; 撤回 → A alert
  → 撤回 → 已撤回, sheet stays; 收到的申请 确认 → stop taken; 更多 → 允许队员广播 toggles; 现场工具 队伍与答题 pushes the page;
  board: status filter, 在地图上看 (map tab, team selected), team chips, 看答题 (answers tab, team's last stop), stop chips,
  member row → D sheet; play screen 广播 pill → 队伍广播 → 本场全部 → quick phrase → 发送 → 已发出 view → 完成 → reopen
  (本场全部 locked for 10 minutes, 本场还能发 3 条); `broadcast-off` pill → C sheet with the reason.
- Screenshots looked at (not pixel-compared): 商家 top / scrolled, 邀请商家 step 1 (en) / step 3, board 队伍 (en) / 地图 /
  答题 / 成员 sheet (en), 队伍广播 (en), received broadcast pinned over the game.

### R2 not verified / open

- Real-device feel (spring, swipe on the stacked 邀请商家 card) only checked headless.
- The play screen is the embedded game; the 「广播」 pill sits over it at top-left (64 px from the left, beside the back
  button). On a real device it may overlap the game's own top bar — the native screen should put 队伍广播 in its 更多 sheet
  (the row is already in the prototype's tools sheet).
- `games/world` still requests a cdnjs script that this sandbox blocks (`ERR_TUNNEL_CONNECTION_FAILED` on every
  `play-session` state) — pre-existing, not part of this change.
- Player broadcast limits (50 characters, 5 per session, 10 minutes for the whole session) and the 已到站 status are this
  design's choice — the mini-program has no player broadcast and no 已到站 team state. Please confirm or give numbers.
- Server side not touched: the real API only allows the leader to broadcast (`ApiClubLeadController`), and there is no
  per-member live position endpoint; both need backend work before the native build.

## 12-19 · owner review feedback (what changed)

Brief: scheduled task `cloud-1219 proto-review-fixes`. Branch `proto/integrated-1218` (first fast-forwarded to
`origin/proto/integrated-1218-i18n`, `c2476a5ce`). Only `proto/` and `handoff/` changed; pushed after every commit.
Index of the changes: `proto/index.html#/whats-new-1218?state=owner-1219`.

### 1. Creators feature removed

Owner: *“we already have our own gameplay templates, stick to the previous page layout; we already have My Page”.*
- Deleted `mini-template`, `walk-record`, `template-fork`, `creator-page` (`pages/zz-bets-clubs/{mini-template,walk-record,creator}.js`),
  their registry entries (`00-review-status.js`, `01-review-1218.js`, feature `creators` in `P.reviewBets`), the whats-new rows
  and the open questions; `REFERENCES.md` rows and the lane header comments updated. `manifest.js` regenerated (133 modules).
- Entry rows removed: 发布 tab 迷你模板 / 边走边录, 我的 创作者主页, 主题详情 用这个模板.
- **发布 (`template`), 我的 (`me`), 主题详情 (`topic-detail`) are back to their pre-12-18 layout.** Checked by rendering each
  (zh + en; `template` normal / loading, `me` normal, `topic-detail` normal / loading) on this branch and on
  `origin/proto/popups-tall`: the screen text is identical. Two integration rows stay **outside** those default layouts:
  - 发布 **merchant view only** (`template?state=merchant…`) keeps the 招牌收藏品 row → `sc-merchant-home` (the collectible lane's only merchant entry);
  - 我的城市收藏 (`sc-collection`) moved from 我的 to a row on top of **收集册** (`collection-book`) — that is the other option of the open question “5th deck of 收藏册 vs row on 我的”.
- The clubs lane's `topic-detail` 新增 block (`via=session`, states `club-session` / `club-ended`) is the club-meetups feature, not creators, and stays.

### 2. 2026 城市年报 removed

`year-review` (page, CSS, registry, whats-new row, its 更多回顾 row on `tools-monthly-recap`) is gone. 本周城市日记 and 最近一局回顾 stay.

### 3. Seasonal stamps redesigned with the mini-program badge art

- **Art:** the stamps are now the owner's enamel pins from the mini-program badge wall — `chengyinhub-xcx/subpackageP3/pages/badge-wall/index/enamel-pin.js`
  + `glyphs.js` (copied unchanged to `proto/assets/badges/src/`, commit `c058481b`), the same renderer behind 开始在场 / 完成一程
  (`assets/xcx/badge-arrival.png`). `proto/assets/badges/build-badges.js` renders 46 WebP (360 px, ~1 MB total) with Playwright:
  12 stamps × {base = silver, not yet = the renderer's own line-art “locked” mode, merchant colour version = gold in the merchant's two
  colours}, hidden 夜雪·九曲桥 (幻彩 when found, “?” line art before), one cover pin per stamp book (started / not started), and the
  numbered reward pin (white card / gold card). Stamps have no glyph in `glyphs.js`, so each gets its place's first character in a ring
  (the badge wall's fallback is also a name-initial badge); characters use a 19-glyph subset of Noto Serif SC (OFL). Sources: `assets/badges/SOURCES.md`.
  Checked and not used: `pages/club/badges` (server `iconUrl`s, none public), `components/cy/badge` (a status pill),
  `album-intro/{stamp,medal}.png` (Fluent Emoji, not owner artwork), `member-medal-icon-contract` (medal icons come from `medalImg`
  on the server, fallback `subpackageMember/images/album/medal-3d.png` = Fluent Emoji). No OSS/CDN URL was needed.
- **`passport-sets`** (Garmin badges / WHOOP / Mindvalley / Tripadvisor patterns, no branding copied): dark radial background; season
  header = the set's pin large with a glow, 本季限定 · 上海, 冬季·老城, a 还剩 72 天 chip, thin progress 9 / 12, “再盖 3 枚…”; 最近盖到
  row of large pins (scrolls sideways); filter chips 全部 / 限时 / 常驻 / 已结束; each book as one big pin with its progress on the
  pin (9/12, 已集齐 in gold) — no cards, no borders. Ended books dim, a book not started is a line-art silhouette, signed-out shows
  every book as a silhouette and a 登录 button.
- **`stamp-set`**: big count 9 / 12 + time left + thin bar; the reward row shows the numbered pin; chips 全部 / 已盖 / 未盖
  (Garmin Earned / Available); the 12 pins on a staggered honeycomb (middle column offset), earned pins lit with a shadow, not-yet
  pins dim line art, a gold corner dot = merchant colour version available; 隐藏款 “?” silhouette with the clue. Tap → **stamp detail
  is a type-D tall sheet** (large title, round ×, share as the round secondary button, pinned dock): big pin (base + merchant side by
  side when there is a merchant version), earned date + how, merchant version row, **同一册的其他印章** row (Garmin related badges).
- **`stamp-earn`** / **`set-reward`**: same pins (press-in animation, base → merchant flip, numbered pin with #378 / 500).
  The p3-stamp-album card and the roam 季节印章 tile use the set pin too.
- All states kept: limited / always / ended, hidden (unknown / found), merchant colour version (locked / unlocked), numbered reward,
  sold-out, expired, signed-out, loading, empty, error. English added to `i18n.js` (55 strings).

### 4. Pop-ups: every one on the A–F kit

Full list (id · page · before → after) and per-sheet checks: **`handoff/POPUP-INVENTORY.md`**.
- **活动导演台 (`club-director`)**: all 11 sheets lose their own header / thin ✕ / geometry (`.sheet:has(.cdirect-sheet)` …) and use the
  kit: 成员 / 更多 / 退出与暂停规则 / 定向广播 / 角色分配 are D (large title, round ×, page behind scales back), 商家 / 出示团码 /
  章节控制 / 队伍进度 / 现场事件 are C; the primary pill (+ grey note) sits in the pinned dock; 定向广播 from 成员 is the kit's second
  card; **结束主题 / 结束活动 / 取消本场 are type-A alerts** (`P.openDialog`, red OK).
- **Kit (`proto.js`)**: page-drawn sheet headers are adopted (D: large title + round × + ‹ secondary + ✓/完成 → docked pill; C: the
  round × / centred title / ✓ header); a sheet returning `{ alert }` opens as A; alerts take an optional 3rd button; sheets never
  scroll sideways.
- **Other conversions**: clubs `B.dangerSheet` (退出 / 解散 / 移出 / 拒绝队伍, 结束活动 / 结束主题, 取消报名, 解除收款) C → A; publish
  flow sheets (template-editor, publish-topic, project-edit, publish-activity, game-import) own headers → kit; merchant-intro /
  search filters → kit D header; participation detail C → D; badge-wall badge → kit D; photo viewers (square, template, topic,
  journey, poi, channel image viewer) → E covers; publish preview D → E; character card (custom overlay) → D; discord lane glass +
  grabber → kit; 搜索报名人 title no longer scrolls above the sheet.
- Pages whose container changed are marked `{kind:'redesign', status:'pending', date:'12-19'}` (review panel 改版 · 待审).

### 5. Checks (12-19)

- `node vm.Script` on every edited JS: `proto.js`, `i18n.js`, `manifest.js`, `pages/core/00-review-status.js`, `01-review-1218.js`,
  `pages/bets-passport/{_shared,passport,recaps}.js`, `pages/zz-bets-clubs/00-shared.js`, `pages/zzz-integrate-1218/{entries,whats-new}.js`,
  `pages/clubs-b/{club-director,00-shared}.js`, `pages/clubs-a/{00-shared,ops}.js`, `pages/channel/{_shared,discord2}.js`,
  `pages/topic-template/{native,game-import,publish-template,publish-topic,template,topic,zz-opt}.js`,
  `pages/roam-journey/{p3,journey,roam}.js`, `pages/home-search/social.js`, `pages/ticketing-a/participation.js`,
  `assets/badges/build-badges.js` — all pass.
- **Pages** (headless Chromium, 402×874, `index.html?phone`, zh + en): every remaining 12-18 page in every state plus `whats-new-1218`,
  `club-director`, `template`, `me`, `topic-detail`, `collection-book`, `p3-stamp-album`, `p3-badge-wall`, `roam`, `team-detail`,
  `participation-list`, `tools-monthly-recap`, `play-recap` — **644 page-states: 0 page errors, 0 wrong-page loads, 0 horizontal
  scroll, last element reachable after scrolling** (only console output: Chromium's “Blocked call to navigator.vibrate” on 6
  states, a haptic without a user gesture in headless — harmless).
- **Pop-ups**: 361 sheets opened in zh and en (see the inventory): **0 clipped at the bottom (last element visible after scrolling),
  0 sideways scroll, every D has the kit header and scales the parent back, every C / D has the round ×, 0 errors.**
  Flows clicked: 成员 → 定向广播 (second card), 更多 → 结束主题 → A alert → OK (toast 主题已结束), 解散队伍 A alert with 3 buttons,
  channel image viewer as E.

### Not verified / open

- Real-device feel (spring, swipe-dismiss on the adopted headers) was only checked headless; screenshots were looked at, not compared
  pixel by pixel.
- `roam-session` sheets were not opened (the page freezes headless Chromium, also on 12-18).
- Pre-existing English gaps on pages this task did not touch remain (e.g. parts of `roam`, `me` error copy, `participation-list`
  route text, three `crew-diary` “Stamped 仓” lines — the single seal glyph is intentional).
- The badge art was rendered from the owner's renderer, but the stamp glyph (place initial in a ring) and the plate colours / shapes
  per stamp are this task's choice — please confirm or name the glyphs you want.
- `games/world/index.html` asks for a cdnjs script that this sandbox blocks (it is not one of the pages above).
- `proto/dist/` was not rebuilt (it was not rebuilt on 12-18 either; `python3 build_bundle.py` when needed).

## 12-18 integration (original report)

## 1. Merges

Branch `proto/integrated-1218` was cut from `origin/proto/popups-tall` (`24de39fd3`, pop-up rules A–F). Merged in order,
pushed after each merge:

| # | Branch | Head merged | Conflicts and how they were resolved |
|---|---|---|---|
| 1 | `proto/ar-3d-import` | `66e7156c9` | none (fast-forward content, merged `--no-ff`) |
| 2 | `proto/bets-passport-recaps` | `4e3b595c7` | `00-review-status.js`: kept both sides' entries. `i18n.js`: 3-way key merge (no clashing keys). `manifest.js`: regenerated. |
| 3 | `proto/bets-scan-collectible` | `de2ff5f1d` | `i18n.js`: 3-way key merge. **3 keys were translated differently** by passport and scan-collectible: 常驻 / 限时 / 隐藏款. The merge took scan-collectible's shorter wording (**Always here / Limited / Hidden**) over passport's (Always on / Limited time / Hidden stamp), because the dictionary is global and these words are rarity tags in one lane and section headers in the other. Change them in `proto/i18n.js` if you prefer passport's. `manifest.js`: regenerated. |
| 4 | `proto/bets-clubs-creators` | `b7c3bc6ab` | `i18n.js` 3-way merge; `manifest.js` regenerated |
| 4b | `proto/bets-clubs-creators` (late fix, re-fetched at the end) | `debbb5ffd` | `i18n.js` 3-way merge. The fix changes behaviour: **members keep the mini-program's 主题详情** (`topic-detail`, `via=session`), with a yellow dashed 新增 block (states `club-session` / `club-ended`). `club-event` is now only the one-screen invite page opened from a shared link. `team-create` is capped at 4. The integration follow-ups are in the same merge commit: the club-detail entries point to the member topic detail, and the registry keeps the lane's structured `why` object as `whyDetail` so its `#pp-why` box still renders (`zz-bets-clubs/00-shared.js` now reads `whyDetail`). |

**Other prototype branches from 12-17 / 12-18 (`git branch -r | grep proto/`):**

| Branch | Date | Merged? | Why |
|---|---|---|---|
| `proto/director-xcx` | 12-18 | no | Its code fix (club-director dialog observer loop) is **already in** `popups-tall`. The only remaining delta is 8 lines in `handoff/LANE-DIRECTOR-REPORT.md` (the click-through note), and the report doesn't say "pending owner review". |
| `proto/xcx-shots` | 12-17 | no | A screenshot-capture lane (mini-program reference shots in `proto/refs/xcx/`, no page code). It's 181 commits behind `popups-tall` and has no `LANE-XCX-SHOTS-REPORT.md` yet, so it isn't "pending owner review". Merge it on its own when the capture lane finishes. |
| `proto/player-html` | 12-12 | n/a | Old (v36); already fully contained in `popups-tall`. |

## 2. Marking

- **Registry:** `proto/pages/core/01-review-1218.js` adds fields to the 25 new pages, all still
  `{kind:'new', status:'pending', date:'12-18'}`:
  - `bet`: one of `passport`, `recaps`, `collectible`, `clubs`, `ar`, `popups` (`creators` removed 12-19);
  - `why`: one line;
  - `ext`: the page it replaces or extends;
  - `entry`: where its entry point is.

  It's a separate file so lane re-merges never conflict with it. Feature names are in `P.reviewBets`.
- **Left list (review panel, `proto.js`):**
  - `whats-new-1218` is pinned first.
  - There are two filter chips: **全部页面** and **新增 · 待审 (N)**. N = every `kind:'new'` page still pending; today that's 25 plus `club-director` from 12-17.
  - New pages are grouped under their feature. 12-17's `club-director` sits under "其他新页面（更早）".
  - Redesigns pending review are listed under their own head, 改版 · 待审.
  - The 当前页面 note now shows the feature, why, what it replaces or extends, and the entry.
- **Banner:**
  - Every new page shows a small orange top tag: **新 · <feature> · 待审** (English: "NEW · <feature> · pending review").
  - It appears in review mode only: shown at `index.html`, hidden at `index.html?phone` (clean screenshots), and shown again at `?phone&review=1`.
- **Entry points** are dashed in orange in review mode. Any element on an existing page that pushes to a new pending page gets the outline (generated CSS in `zzz-integrate-1218/entries.js`). That covers the entries added here and the ones the lanes added.

## 3. Entry points

Added in `proto/pages/zzz-integrate-1218/entries.js`. These are render wrappers; delete that file to drop them all.

| Existing page | New entry → page |
|---|---|
| `roam` · 漫游护照 tab | first tile **季节印章** → `passport-sets` |
| `collection-book` (收集册) | row **我的城市收藏** on top → `sc-collection` (12-19: moved off 我的; open question: 5th deck of 收藏册 vs row) |
| `club-detail` | rows above the tabs: **下一场聚会** → `topic-detail` (`via=session`, `club-session` member view with the lane's 新增 block → `meetup-checkin`, `pickup-teams`, `club-calendar`); **俱乐部日历** → `club-calendar`; **分享出去的邀请页** → `club-event` |
| `template` (发布 tab) | merchant view only (`?state=merchant`): **招牌收藏品** → `sc-merchant-home` → `sc-make`; the default 发布 tab is unchanged |
| `template-editor` | section **扫码 · 显形** under 参与方式 → `station-reveal` (note: on open this page auto-shows the 选择玩法 sheet, so close it to see the row) |
| `scan-entry` (扫一扫) | 4th button **显形 AR** → `ar-reveal` |

**Already wired by the lanes (now also dashed):**
- 集邮册 (`p3-stamp-album`) card → `passport-sets`;
- 月度回顾 (`tools-monthly-recap`) rows → `crew-diary`, `game-recap`;
- `play-recap` button → `game-recap`;
- `poi-detail` 常客 row → `station-legend`.

**In-page chains:**
- `passport-sets` → `stamp-set` → `stamp-earn` / `set-reward`;
- `sc-collection` → `sc-item` → `sc-find` → `sc-clip`.

## 4. Checks

- `node -e` `vm.Script` on every edited JS: `proto.js`, `manifest.js`, `i18n.js`, `pages/core/00-review-status.js`,
  `pages/core/01-review-1218.js`, `pages/zz-bets-clubs/00-shared.js`, `pages/zzz-integrate-1218/*.js`. All pass.
- **Headless Chromium (Playwright), 402×874, `index.html?phone`:**
  - Opened every new page in every state, zh and `lang=en`: 25 pages + `whats-new-1218` = **402 page-states**.
  - Results: 0 render errors, 0 page errors, 0 wrong-page loads, 0 horizontal scroll. The banner is hidden in clean `?phone`.
  - With `&review=1` the banner shows (zh 「新 · 护照 2.0 · 季节印章 · 待审」, en "NEW · Passport 2.0 · seasonal stamps · pending review").
  - The only console output is Chromium's "Blocked call to navigator.vibrate" on 6 states (sc-find collected / hidden, sc-make submitted, ar-reveal plane-placed / marker-tracked, stamp-earn earned). That's a haptic called without a user gesture in headless; it's harmless.
- **Entry points:** each of the 12 entries above was clicked in `?phone&review=1`. Each shows the dashed outline and pushes the right page.
- **CJK left in English mode:**
  - Mostly intentional single seal glyphs (园 / 香 / 城 / 收 …, as the lane reports say), plus quoted Chinese UI terms in the whats-new questions.
  - Real gaps (they come from `proto/ar-3d-import`, not from the merge): `station-reveal` states `uploading` (上传中), `converting` (正在把 USDZ 转成 GLB) and `approved` (扫中这一站后就能看到它) have untranslated dynamic strings.

## 5. Review URLs

Serve with `cd proto && python3 -m http.server 8842`. Review mode (panel, banner, dashed entries): `index.html#/<id>?state=<s>`. Clean phone shot: `index.html?phone#/<id>?state=<s>`; add `&review=1` to keep the marks. English: add `?lang=en`.

- Index: `http://127.0.0.1:8842/index.html#/whats-new-1218` (states: `normal`, `owner-1219b`, `owner-1219`, `passport`, `recaps`, `collectible`, `clubs`, `ar`, `popups`, `questions`)

### 护照 2.0 · 季节印章 · Passport 2.0 · seasonal stamps (4)

| Page | Why | Replaces / extends | Entry | Review links |
|---|---|---|---|---|
| `passport-sets` 季节印章 | 季节印章册列表（限时 / 常驻 / 已结束）；扩展集邮册和漫游护照，App 新增页 | p3-stamp-album · roam 漫游护照 | roam 漫游护照 → 季节印章；集邮册顶部卡片 | [`normal`](http://127.0.0.1:8842/index.html#/passport-sets?state=normal) · [`loading`](http://127.0.0.1:8842/index.html#/passport-sets?state=loading) · [`empty`](http://127.0.0.1:8842/index.html#/passport-sets?state=empty) · [`error`](http://127.0.0.1:8842/index.html#/passport-sets?state=error) · [`signed-out`](http://127.0.0.1:8842/index.html#/passport-sets?state=signed-out) |
| `stamp-set` 冬季·老城 | 一册 12 枚印章的进度、隐藏款、商家彩色版；扩展集邮册，App 新增页 | p3-stamp-album | passport-sets | [`normal`](http://127.0.0.1:8842/index.html#/stamp-set?state=normal) · [`complete`](http://127.0.0.1:8842/index.html#/stamp-set?state=complete) · [`complete-hidden`](http://127.0.0.1:8842/index.html#/stamp-set?state=complete-hidden) · [`ended`](http://127.0.0.1:8842/index.html#/stamp-set?state=ended) · [`signed-out`](http://127.0.0.1:8842/index.html#/stamp-set?state=signed-out) · [`loading`](http://127.0.0.1:8842/index.html#/stamp-set?state=loading) · [`sheet-base`](http://127.0.0.1:8842/index.html#/stamp-set?state=sheet-base) · [`sheet-merchant`](http://127.0.0.1:8842/index.html#/stamp-set?state=sheet-merchant) · [`sheet-empty`](http://127.0.0.1:8842/index.html#/stamp-set?state=sheet-empty) · [`sheet-hidden`](http://127.0.0.1:8842/index.html#/stamp-set?state=sheet-hidden) · [`sheet-hidden-found`](http://127.0.0.1:8842/index.html#/stamp-set?state=sheet-hidden-found) |
| `stamp-earn` 盖章 | 定位 + 扫站牌码盖章（免费），到店解锁彩色版；扩展城市印章盖章流程 | city-stamp（/subpackageRoam/citystamp） | stamp-set | [`locating`](http://127.0.0.1:8842/index.html#/stamp-earn?state=locating) · [`normal`](http://127.0.0.1:8842/index.html#/stamp-earn?state=normal) · [`scan`](http://127.0.0.1:8842/index.html#/stamp-earn?state=scan) · [`earned`](http://127.0.0.1:8842/index.html#/stamp-earn?state=earned) · [`merchant`](http://127.0.0.1:8842/index.html#/stamp-earn?state=merchant) · [`far`](http://127.0.0.1:8842/index.html#/stamp-earn?state=far) · [`already`](http://127.0.0.1:8842/index.html#/stamp-earn?state=already) · [`bad-code`](http://127.0.0.1:8842/index.html#/stamp-earn?state=bad-code) · [`loc-denied`](http://127.0.0.1:8842/index.html#/stamp-earn?state=loc-denied) |
| `set-reward` 集齐奖励 | 集齐奖励：编号徽章 / 明信片、取件码；仅 App | 仅 App | stamp-set | [`normal`](http://127.0.0.1:8842/index.html#/set-reward?state=normal) · [`claim-gold`](http://127.0.0.1:8842/index.html#/set-reward?state=claim-gold) · [`locked`](http://127.0.0.1:8842/index.html#/set-reward?state=locked) · [`claimed`](http://127.0.0.1:8842/index.html#/set-reward?state=claimed) · [`picked-up`](http://127.0.0.1:8842/index.html#/set-reward?state=picked-up) · [`sold-out`](http://127.0.0.1:8842/index.html#/set-reward?state=sold-out) · [`expired`](http://127.0.0.1:8842/index.html#/set-reward?state=expired) |

### 回顾 · 故事 · Recaps · stories (3)

| Page | Why | Replaces / extends | Entry | Review links |
|---|---|---|---|---|
| `game-recap` 本局回顾 | 本局故事式回顾，可导出 9:16 / 3:4；扩展本局结算页，App 新增 | play-recap | play-recap「看故事回顾」；月度回顾 | [`normal`](http://127.0.0.1:8842/index.html#/game-recap?state=normal) · [`stations`](http://127.0.0.1:8842/index.html#/game-recap?state=stations) · [`stamps`](http://127.0.0.1:8842/index.html#/game-recap?state=stamps) · [`photos`](http://127.0.0.1:8842/index.html#/game-recap?state=photos) · [`numbers`](http://127.0.0.1:8842/index.html#/game-recap?state=numbers) · [`persona`](http://127.0.0.1:8842/index.html#/game-recap?state=persona) |
| `crew-diary` 本周城市日记 | 俱乐部 / 好友小队的本周城市日记（足迹单独同意）；仅 App | 仅 App | tools-monthly-recap「更多回顾」 | [`normal`](http://127.0.0.1:8842/index.html#/crew-diary?state=normal) · [`friends`](http://127.0.0.1:8842/index.html#/crew-diary?state=friends) · [`empty`](http://127.0.0.1:8842/index.html#/crew-diary?state=empty) · [`not-sharing`](http://127.0.0.1:8842/index.html#/crew-diary?state=not-sharing) · [`loading`](http://127.0.0.1:8842/index.html#/crew-diary?state=loading) · [`signed-out`](http://127.0.0.1:8842/index.html#/crew-diary?state=signed-out) |

### 扫码收藏品 · Scan-to-collectible (6)

| Page | Why | Replaces / extends | Entry | Review links |
|---|---|---|---|---|
| `sc-merchant-home` 商家 | 商家首页新增「招牌收藏品」一行（邀请 / 审核 / 上线 / 暂停）；扩展小程序商家首页 | /pages/merchant/index（原型无此页） | 发布 · 商家身份（template?state=merchant） | [`none`](http://127.0.0.1:8842/index.html#/sc-merchant-home?state=none) · [`review`](http://127.0.0.1:8842/index.html#/sc-merchant-home?state=review) · [`rejected`](http://127.0.0.1:8842/index.html#/sc-merchant-home?state=rejected) · [`live`](http://127.0.0.1:8842/index.html#/sc-merchant-home?state=live) · [`paused`](http://127.0.0.1:8842/index.html#/sc-merchant-home?state=paused) |
| `sc-find` 找到收藏品 | 到店在 AR 里找到并收下收藏品；仅 App | 仅 App | sc-collection / sc-item | [`coaching`](http://127.0.0.1:8842/index.html#/sc-find?state=coaching) · [`low-light`](http://127.0.0.1:8842/index.html#/sc-find?state=low-light) · [`placed`](http://127.0.0.1:8842/index.html#/sc-find?state=placed) · [`object`](http://127.0.0.1:8842/index.html#/sc-find?state=object) · [`consent`](http://127.0.0.1:8842/index.html#/sc-find?state=consent) · [`collected`](http://127.0.0.1:8842/index.html#/sc-find?state=collected) · [`hidden`](http://127.0.0.1:8842/index.html#/sc-find?state=hidden) · [`already`](http://127.0.0.1:8842/index.html#/sc-find?state=already) · [`not-here`](http://127.0.0.1:8842/index.html#/sc-find?state=not-here) · [`ended`](http://127.0.0.1:8842/index.html#/sc-find?state=ended) |
| `sc-collection` 我的城市收藏 | 我的城市收藏：贴纸格子、未找到剪影、按区筛选；仅 App（放 收藏册 还是 我的 待定） | 仅 App（相邻 collection-book） | 我的 → 收集册下方 | [`normal`](http://127.0.0.1:8842/index.html#/sc-collection?state=normal) · [`district`](http://127.0.0.1:8842/index.html#/sc-collection?state=district) · [`empty`](http://127.0.0.1:8842/index.html#/sc-collection?state=empty) · [`loading`](http://127.0.0.1:8842/index.html#/sc-collection?state=loading) · [`error`](http://127.0.0.1:8842/index.html#/sc-collection?state=error) · [`signed-out`](http://127.0.0.1:8842/index.html#/sc-collection?state=signed-out) |
| `sc-item` 收藏品 | 收藏品详情：店铺、地址、第几位收藏者、可删除找到记录；仅 App | 仅 App | sc-collection | [`normal`](http://127.0.0.1:8842/index.html#/sc-item?state=normal) · [`hidden`](http://127.0.0.1:8842/index.html#/sc-item?state=hidden) · [`limited`](http://127.0.0.1:8842/index.html#/sc-item?state=limited) · [`locked`](http://127.0.0.1:8842/index.html#/sc-item?state=locked) · [`locked-hidden`](http://127.0.0.1:8842/index.html#/sc-item?state=locked-hidden) |
| ~~`sc-clip` 回顾片~~ | **removed 12-19 (round 2)** — page, its share sheet and every 9:16 export deleted | | | |
| `sc-make` 招牌收藏品 | 商家把招牌做成收藏品：扫描或导入模型 → 详情 → 预览 → 提审；仅 App | 仅 App | sc-merchant-home | [`intro`](http://127.0.0.1:8842/index.html#/sc-make?state=intro) · [`no-lidar`](http://127.0.0.1:8842/index.html#/sc-make?state=no-lidar) · [`ready`](http://127.0.0.1:8842/index.html#/sc-make?state=ready) · [`capturing`](http://127.0.0.1:8842/index.html#/sc-make?state=capturing) · [`low-light`](http://127.0.0.1:8842/index.html#/sc-make?state=low-light) · [`flip`](http://127.0.0.1:8842/index.html#/sc-make?state=flip) · [`processing`](http://127.0.0.1:8842/index.html#/sc-make?state=processing) · [`process-error`](http://127.0.0.1:8842/index.html#/sc-make?state=process-error) · [`import`](http://127.0.0.1:8842/index.html#/sc-make?state=import) · [`heavy`](http://127.0.0.1:8842/index.html#/sc-make?state=heavy) · [`blocked`](http://127.0.0.1:8842/index.html#/sc-make?state=blocked) · [`details`](http://127.0.0.1:8842/index.html#/sc-make?state=details) · [`rejected`](http://127.0.0.1:8842/index.html#/sc-make?state=rejected) · [`preview`](http://127.0.0.1:8842/index.html#/sc-make?state=preview) · [`submitted`](http://127.0.0.1:8842/index.html#/sc-make?state=submitted) |

### 俱乐部 · 聚会 · Club meetups (5)

| Page | Why | Replaces / extends | Entry | Review links |
|---|---|---|---|---|
| `club-event` 活动邀请页 | 分享链接打开的一屏活动邀请页（对方可能不是成员）：我去 / 打开俱乐部；仅 App，成员看活动仍用主题详情 | 不替换（成员用 topic-detail 新增块） | club-detail → 分享出去的邀请页 | [`normal`](http://127.0.0.1:8842/index.html#/club-event?state=normal) · [`going`](http://127.0.0.1:8842/index.html#/club-event?state=going) · [`paid`](http://127.0.0.1:8842/index.html#/club-event?state=paid) · [`full`](http://127.0.0.1:8842/index.html#/club-event?state=full) · [`ended`](http://127.0.0.1:8842/index.html#/club-event?state=ended) · [`cancelled`](http://127.0.0.1:8842/index.html#/club-event?state=cancelled) · [`error`](http://127.0.0.1:8842/index.html#/club-event?state=error) |
| `club-calendar` 俱乐部日历 | 订阅俱乐部日历（webcal），即将开始 / 往期，点一场进主题详情成员视图；仅 App | 仅 App | club-detail → 俱乐部日历；topic-detail 新增块 | [`normal`](http://127.0.0.1:8842/index.html#/club-calendar?state=normal) · [`subscribed`](http://127.0.0.1:8842/index.html#/club-calendar?state=subscribed) · [`empty`](http://127.0.0.1:8842/index.html#/club-calendar?state=empty) · [`loading`](http://127.0.0.1:8842/index.html#/club-calendar?state=loading) |
| `meetup-checkin` 到场签到 | 集合点 200 米内签到 →「亲临现场」章和奖牌；扩展小程序俱乐部签到 | 小程序 club/checkin-detail | topic-detail 新增块（club-session） | [`normal`](http://127.0.0.1:8842/index.html#/meetup-checkin?state=normal) · [`near`](http://127.0.0.1:8842/index.html#/meetup-checkin?state=near) · [`checked`](http://127.0.0.1:8842/index.html#/meetup-checkin?state=checked) · [`early`](http://127.0.0.1:8842/index.html#/meetup-checkin?state=early) · [`no-location`](http://127.0.0.1:8842/index.html#/meetup-checkin?state=no-location) · [`no-app`](http://127.0.0.1:8842/index.html#/meetup-checkin?state=no-app) · [`leader`](http://127.0.0.1:8842/index.html#/meetup-checkin?state=leader) |
| ~~`station-legend` 常客~~ | **removed 12-19 (round 2)** — page, poi-detail row, registry and questions deleted | | | |
| `pickup-teams` 找队友 | 本场公开队伍 2–4 人（后端上限 4），实名后加入陌生人队伍；组队本身仍用原页面 | team-detail / team-join（不替换） | topic-detail 新增块（club-session） | [`normal`](http://127.0.0.1:8842/index.html#/pickup-teams?state=normal) · [`unverified`](http://127.0.0.1:8842/index.html#/pickup-teams?state=unverified) · [`joined`](http://127.0.0.1:8842/index.html#/pickup-teams?state=joined) · [`leader`](http://127.0.0.1:8842/index.html#/pickup-teams?state=leader) · [`all-full`](http://127.0.0.1:8842/index.html#/pickup-teams?state=all-full) · [`ended`](http://127.0.0.1:8842/index.html#/pickup-teams?state=ended) · [`no-ticket`](http://127.0.0.1:8842/index.html#/pickup-teams?state=no-ticket) |

### 显形 AR + 3D 导入 · AR reveal + 3D import (2)

| Page | Why | Replaces / extends | Entry | Review links |
|---|---|---|---|---|
| `station-reveal` 显形 | 显形站 AR 设置 + 导入 3D 模型（GLB / USDZ）；扩展小程序 publish/temp 扫码 · 显形 | template-editor（/pages/publish/temp） | template-editor → 参与方式下方 | [`normal`](http://127.0.0.1:8842/index.html#/station-reveal?state=normal) · [`off`](http://127.0.0.1:8842/index.html#/station-reveal?state=off) · [`marker`](http://127.0.0.1:8842/index.html#/station-reveal?state=marker) · [`privacy`](http://127.0.0.1:8842/index.html#/station-reveal?state=privacy) · [`uploading`](http://127.0.0.1:8842/index.html#/station-reveal?state=uploading) · [`converting`](http://127.0.0.1:8842/index.html#/station-reveal?state=converting) · [`review`](http://127.0.0.1:8842/index.html#/station-reveal?state=review) · [`usdz`](http://127.0.0.1:8842/index.html#/station-reveal?state=usdz) · [`heavy`](http://127.0.0.1:8842/index.html#/station-reveal?state=heavy) · [`too-big`](http://127.0.0.1:8842/index.html#/station-reveal?state=too-big) · [`approved`](http://127.0.0.1:8842/index.html#/station-reveal?state=approved) · [`rejected`](http://127.0.0.1:8842/index.html#/station-reveal?state=rejected) · [`shared`](http://127.0.0.1:8842/index.html#/station-reveal?state=shared) |
| `ar-reveal` 显形 · AR | 玩家显形 AR：放在地上 / 认一张图，看不到时改叠图；替换 playkit 扫码叠图 | /pages/playkit cy-scan-ar（ar-gate） | 扫一扫 → 显形 AR | [`normal`](http://127.0.0.1:8842/index.html#/ar-reveal?state=normal) · [`plane-find`](http://127.0.0.1:8842/index.html#/ar-reveal?state=plane-find) · [`plane-found`](http://127.0.0.1:8842/index.html#/ar-reveal?state=plane-found) · [`plane-placed`](http://127.0.0.1:8842/index.html#/ar-reveal?state=plane-placed) · [`marker-find`](http://127.0.0.1:8842/index.html#/ar-reveal?state=marker-find) · [`marker-tracked`](http://127.0.0.1:8842/index.html#/ar-reveal?state=marker-tracked) · [`fallback`](http://127.0.0.1:8842/index.html#/ar-reveal?state=fallback) |

### 弹层规范 · Pop-up rules (1)

| Page | Why | Replaces / extends | Entry | Review links |
|---|---|---|---|---|
| `popup-rules` 弹层规范 | 六种弹层类型（HIG）和高弹层状态变体的规范页；仅原型参考 | 仅原型（规范页） | 审核列表 | [`normal`](http://127.0.0.1:8842/index.html#/popup-rules?state=normal) · [`v-platform`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-platform) · [`v-merchant`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-merchant) · [`v-club`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-club) · [`v-club-member`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-club-member) · [`v-club-hidden`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-club-hidden) · [`v-member`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-member) · [`v-free`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-free) · [`v-free-live`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-free-live) · [`v-live`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-live) · [`v-captain`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-captain) · [`v-soldout`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-soldout) · [`v-waitlist`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-waitlist) · [`v-applied`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-applied) · [`v-ended`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-ended) · [`v-cancelled`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-cancelled) · [`v-closed`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-closed) · [`v-owner`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-owner) · [`v-merchant-viewer`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-merchant-viewer) |


The open owner questions per feature are on `#/whats-new-1218?state=questions` (41 in total), copied from:
- `handoff/BET-PASSPORT-RECAPS-REPORT.md` (passport + recaps);
- `handoff/BET-SCAN-COLLECTIBLE-REPORT.md`;
- `handoff/BET-CLUBS-CREATORS-REPORT.md` (after the late fix);
- `handoff/PROTO-AR-3D-IMPORT-REPORT.md`;
- `handoff/LANE-POPUPS-TALL-REPORT.md`.

## Files changed by the integration (besides the merges)

- `proto/proto.js`:
  - review panel: chip filter, feature groups, pinned index, why note, review banner;
  - `body.rv-mode`;
  - `#/<id>?state=<s>` hash links now honour the state.
- `proto/proto.css`: review-mark styles.
- `proto/pages/core/01-review-1218.js`: bet / why / ext / entry for the new pages.
- `proto/pages/zzz-integrate-1218/whats-new.js`: index page.
- `proto/pages/zzz-integrate-1218/entries.js`: entry points and the dashed outline.
- `proto/pages/zz-bets-clubs/00-shared.js`: its `#pp-why` box reads `whyDetail`.
- `proto/manifest.js`: regenerated (136 page modules).


## owner-1219f-N — Navigation lane (real parents, flow map)

Owner 12-19 #3: "There's no back — every page just redirects to the home screen … I need to see exactly where each screen
fits in the app, how the user navigates between them, and where each is accessed from." Lane N is the only lane that
edits `proto/proto.js`.

### What changed (proto.js)
- **`P.parents`** — one table, every registered page → the page that presents it (7 tab roots; 4 review-only pages map to
  `''`). `P.chainOf(id)` = root › … › parent › page; also `P.tabOf(id)`, `P.parentOf(id)`, `P.presentKind(id)`.
  The owner's example is literal: `team-detail` = 俱乐部 › 俱乐部详情 › 我的队伍 › 队伍详情.
- **`P.nav.open(id, {state, params, sheet, via})`** builds the real stack (tab root, then each ancestor pushed without motion,
  then the page). Used by boot deep links (`#/<id>?state=…`), `hashchange`, the review panel registry, `?tour=`, and every
  `data-push` inside a review-only page (whats-new-1218 incl. state owner-1219f, flow-map, popup-rules, design-direction),
  so whats-new and registry links open on the flow path, not as a bare page over whatever was open.
- **In-app pushes keep the walked stack** (a profile opened from a post goes back to that post). When the walked stack
  differs from the canonical chain, the hash carries `&via=a,b,c` so a copied link reopens exactly that stack.
- **Pop-ups over their real parent**: links accept `&sheet=<name>` (parent stack first, then the sheet; never opened twice
  when the page state already opens it, e.g. lane I's `my-teams?state=invite-open`), and the hash shows the open sheet.
  A page may declare `present: 'sheet' | 'cover'` (+ `sheetOpts`): pushing it opens its body as a pop-up over the current
  page, and deep-linking it opens it over its `P.parents` parent. `P.notify({title, body, img, on})` is an iOS push banner over
  any page; tapping it runs its action (e.g. a sheet) over that page.
- **`P.aliases`** for redirect stubs that used to bounce: `ticket-detail` → `ticket-wallet` (no duplicate wallet in the
  stack) and `publishkit` → the 发布 tab (it used to `switchTab('home')`). Their bind redirects in ticketing-b /
  topic-template are now dead code (owners may delete).
- `P.nav.push(root)` switches tab instead of stacking a root page; new `P.nav.popTo(id)`, `P.nav.stack()`, `P.nav.tab()`.
- The review panel route line shows the live path (e.g. `俱乐部 › 俱乐部 › 我的队伍 › 队伍详情`).

### New page `#/flow-map` (pages/zz-nav/flow-map.js, direction A 朱印, dark)
- **地图 / Map**: tabs as snap columns; every page under its entry page with the presentation glyph (→ push, ⬒ sheet,
  ▣ full screen), the entry label (`P.entryLabels`: 右上角铃铛, 地图点位, 俱乐部详情 ⋯ · 管理, 任意页 · 未登录时 …) and the
  number of pop-ups the page owns. Tapping a node **plays its path**: it switches tab and pushes each page in turn, ending on
  the real stack (Back walks it home).
- **流程 / Flows** (`P.flows`): ▶ plays the whole flow; each step chip plays up to that step. Invitation received ×5
  (push banner, 通知, chat message, map pin, 我的队伍 — lane I's context states), send invitation (team detail toolbar), sign
  up and play, publish a post, publish topic / template, club director live board, merchant invitation, roam, passport.
- Shots: `handoff/shots/owner-1219f-N/` (flow map zh / en, clubs column, flows zh / en, every flow's end state, deep link
  team-detail, my-teams invite-open, team-detail invite-send).

### Verification (Playwright, 402×874, `?phone`, zh + en)
For every page in the registry: `P.nav.open(id)` → the stack must equal `P.chainOf(id)` and the selected tab must be the
chain's root. Then tap the page's visible Back (or `P.nav.pop()` where the page draws its own leading control) → the top
must be the parent from `P.parents`. "Lands on 首页 although 首页 is not the parent" is counted separately.

| | zh | en |
|---|---|---|
| pages tested | 245 | 245 |
| stack = canonical chain | 245 | 245 |
| Back lands on the real parent | 245 | 245 |
| Back lands on 首页 although 首页 is not the parent | 0 | 0 |
| tab roots (no Back) | 7 (+ `publishkit` stub → 发布 tab) | same |
| JS errors | 0 | 0 |

Fresh page loads (boot path; zh and en identical):

| link | stack | ok |
|---|---|---|
| `#/team-detail` | clubs › club-detail › my-teams › team-detail | ✓ |
| `#/club-live-board` | clubs › club-detail › club-workbench › club-director › club-live-board | ✓ |
| `#/stamp-earn` | roam › passport-sets › stamp-set › stamp-earn | ✓ |
| `#/im-chat` | channel › im-chat | ✓ |
| `#/invoice-title-edit` | me › settings › invoice-list › invoice-titles › invoice-title-edit | ✓ |
| `#/journey-settle` | roam › play-hub › theme-picker › play-session › journey-report › journey-settle | ✓ |
| `#/roam-record` | roam › roam-history › roam-record | ✓ |
| `#/sc-find` | me › collection-book › sc-collection › sc-item › sc-find | ✓ |
| `#/topic-template-detail` | template › template-detail › template-shelf › topic-preview › topic-template-detail | ✓ |
| `#/dc-role-edit` | channel › channel-chat › dc-channel-settings › dc-roles › dc-role-edit | ✓ |
| `#/flow-map` | home › flow-map | ✓ |

All 12 flows played to their real stacks in zh and en. The invitation flows end with `teamInviteCard` / `teamInviteSend` open
over notifications / im-chat / roam-map / my-teams / team-detail. Back from `team-detail` walks my-teams › club-detail › clubs.

Pages without a visible `data-back` draw their own leading control (取消, a confirm-before-leave dialog, `data-ca="back"`, or
none on a completion screen); their pop still lands on the parent: `post-compose`, `club-apply`, `club-create`, `club-edit`, `club-event-ops`, `play-nav`, `playkit-holder`, `onb-hero`, `roam-session`, `checkout-success`, `publish-activity`, `club-event`.

<details><summary>Per-page results (245 pages, grouped by tab root)</summary>


**首页 Home** — 46 pages

| page | stack built from the link | Back lands on | zh | en |
|---|---|---|---|---|
| `home` | home | — (tab root, no Back) | ✓ | ✓ |
| `activity-detail` | home › activity-detail | `home` | ✓ | ✓ |
| `activity-list` | home › activity-list | `home` | ✓ | ✓ |
| `city-picker` | home › city-picker | `home` | ✓ | ✓ |
| `club-apply` | home › club-apply | `home` | ✓ | ✓ |
| `design-direction` (review-only) | home › design-direction | `home` | ✓ | ✓ |
| `flow-map` (review-only) | home › flow-map | `home` | ✓ | ✓ |
| `home-feed` | home › home-feed | `home` | ✓ | ✓ |
| `merchant-intro` | home › merchant-intro | `home` | ✓ | ✓ |
| `popup-rules` (review-only) | home › popup-rules | `home` | ✓ | ✓ |
| `search` | home › search | `home` | ✓ | ✓ |
| `topic-detail` | home › topic-detail | `home` | ✓ | ✓ |
| `topic-list` | home › topic-list | `home` | ✓ | ✓ |
| `whats-new-1218` (review-only) | home › whats-new-1218 | `home` | ✓ | ✓ |
| `xmas-intro` | home › xmas-intro | `home` | ✓ | ✓ |
| `participation-detail` | home › activity-detail › participation-detail | `activity-detail` | ✓ | ✓ |
| `official-detail` | home › activity-list › official-detail | `activity-list` | ✓ | ✓ |
| `official-inbox` | home › activity-list › official-inbox | `activity-list` | ✓ | ✓ |
| `official-mine` | home › activity-list › official-mine | `activity-list` | ✓ | ✓ |
| `search-map` | home › search › search-map | `search` | ✓ | ✓ |
| `search-results` | home › search › search-results | `search` | ✓ | ✓ |
| `checkout` | home › topic-detail › checkout | `topic-detail` | ✓ | ✓ |
| `meetup-checkin` | home › topic-detail › meetup-checkin | `topic-detail` | ✓ | ✓ |
| `pickup-teams` | home › topic-detail › pickup-teams | `topic-detail` | ✓ | ✓ |
| `roam-map` | home › topic-detail › roam-map | `topic-detail` | ✓ | ✓ |
| `topic-merchant-info` | home › topic-detail › topic-merchant-info | `topic-detail` | ✓ | ✓ |
| `topic-tickets` | home › topic-detail › topic-tickets | `topic-detail` | ✓ | ✓ |
| `journey-landing` | home › xmas-intro › journey-landing | `xmas-intro` | ✓ | ✓ |
| `journey-promo` | home › xmas-intro › journey-promo | `xmas-intro` | ✓ | ✓ |
| `journey-xmas` | home › xmas-intro › journey-xmas | `xmas-intro` | ✓ | ✓ |
| `xmas-hunt` | home › xmas-intro › xmas-hunt | `xmas-intro` | ✓ | ✓ |
| `character` | home › activity-detail › participation-detail › character | `participation-detail` | ✓ | ✓ |
| `orient-score` | home › activity-detail › participation-detail › orient-score | `participation-detail` | ✓ | ✓ |
| `official-organizer` | home › activity-list › official-mine › official-organizer | `official-mine` | ✓ | ✓ |
| `square` | home › search › search-results › square | `search-results` | ✓ | ✓ |
| `checkout-success` | home › topic-detail › checkout › checkout-success | `checkout` | ✓ | ✓ |
| `coupon-wallet` | home › topic-detail › checkout › coupon-wallet | `checkout` | ✓ | ✓ |
| `participant-pick` | home › topic-detail › checkout › participant-pick | `checkout` | ✓ | ✓ |
| `participation-list` | home › topic-detail › checkout › participation-list | `checkout` | ✓ | ✓ |
| `citynode-code` | home › topic-detail › roam-map › citynode-code | `roam-map` | ✓ | ✓ |
| `poi-detail` | home › topic-detail › roam-map › poi-detail | `roam-map` | ✓ | ✓ |
| `topic-merchant-apply` | home › topic-detail › topic-merchant-info › topic-merchant-apply | `topic-merchant-info` | ✓ | ✓ |
| `journey-seats` | home › xmas-intro › journey-landing › journey-seats | `journey-landing` | ✓ | ✓ |
| `journey-xmas-city` | home › xmas-intro › journey-xmas › journey-xmas-city | `journey-xmas` | ✓ | ✓ |
| `coupon-detail` | home › topic-detail › checkout › coupon-wallet › coupon-detail | `coupon-wallet` | ✓ | ✓ |
| `poi-challenge` | home › topic-detail › roam-map › poi-detail › poi-challenge | `poi-detail` | ✓ | ✓ |

**漫游 Roam** — 45 pages

| page | stack built from the link | Back lands on | zh | en |
|---|---|---|---|---|
| `roam` | roam | — (tab root, no Back) | ✓ | ✓ |
| `city-stamp` | roam › city-stamp | `roam` | ✓ | ✓ |
| `official-routes` | roam › official-routes | `roam` | ✓ | ✓ |
| `p3-stamp-album` | roam › p3-stamp-album | `roam` | ✓ | ✓ |
| `passport-sets` | roam › passport-sets | `roam` | ✓ | ✓ |
| `play-hub` | roam › play-hub | `roam` | ✓ | ✓ |
| `roam-history` | roam › roam-history | `roam` | ✓ | ✓ |
| `roam-nearby` | roam › roam-nearby | `roam` | ✓ | ✓ |
| `tools-goals` | roam › tools-goals | `roam` | ✓ | ✓ |
| `official-route` | roam › official-routes › official-route | `official-routes` | ✓ | ✓ |
| `p3-stamp-camera` | roam › p3-stamp-album › p3-stamp-camera | `p3-stamp-album` | ✓ | ✓ |
| `stamp-set` | roam › passport-sets › stamp-set | `passport-sets` | ✓ | ✓ |
| `play-recap` | roam › play-hub › play-recap | `play-hub` | ✓ | ✓ |
| `roam-start` | roam › play-hub › roam-start | `play-hub` | ✓ | ✓ |
| `theme-picker` | roam › play-hub › theme-picker | `play-hub` | ✓ | ✓ |
| `roam-record` | roam › roam-history › roam-record | `roam-history` | ✓ | ✓ |
| `tools-anniversary` | roam › roam-history › tools-anniversary | `roam-history` | ✓ | ✓ |
| `tools-export` | roam › roam-history › tools-export | `roam-history` | ✓ | ✓ |
| `tools-monthly-recap` | roam › roam-history › tools-monthly-recap | `roam-history` | ✓ | ✓ |
| `set-reward` | roam › passport-sets › stamp-set › set-reward | `stamp-set` | ✓ | ✓ |
| `stamp-earn` | roam › passport-sets › stamp-set › stamp-earn | `stamp-set` | ✓ | ✓ |
| `roam-session` | roam › play-hub › roam-start › roam-session | `roam-start` | ✓ | ✓ |
| `city-fog` | roam › play-hub › theme-picker › city-fog | `theme-picker` | ✓ | ✓ |
| `free-explore` | roam › play-hub › theme-picker › free-explore | `theme-picker` | ✓ | ✓ |
| `monopoly` | roam › play-hub › theme-picker › monopoly | `theme-picker` | ✓ | ✓ |
| `orienteering` | roam › play-hub › theme-picker › orienteering | `theme-picker` | ✓ | ✓ |
| `play-kit` | roam › play-hub › theme-picker › play-kit | `theme-picker` | ✓ | ✓ |
| `play-session` | roam › play-hub › theme-picker › play-session | `theme-picker` | ✓ | ✓ |
| `theme-editor` | roam › play-hub › theme-picker › theme-editor | `theme-picker` | ✓ | ✓ |
| `crew-diary` | roam › roam-history › tools-monthly-recap › crew-diary | `tools-monthly-recap` | ✓ | ✓ |
| `game-recap` | roam › roam-history › tools-monthly-recap › game-recap | `tools-monthly-recap` | ✓ | ✓ |
| `p3-badge-wall` | roam › play-hub › roam-start › roam-session › p3-badge-wall | `roam-session` | ✓ | ✓ |
| `fe-play` | roam › play-hub › theme-picker › free-explore › fe-play | `free-explore` | ✓ | ✓ |
| `play-circle` | roam › play-hub › theme-picker › free-explore › play-circle | `free-explore` | ✓ | ✓ |
| `orient-world` | roam › play-hub › theme-picker › orienteering › orient-world | `orienteering` | ✓ | ✓ |
| `playkit-holder` | roam › play-hub › theme-picker › play-kit › playkit-holder | `play-kit` | ✓ | ✓ |
| `journey-report` | roam › play-hub › theme-picker › play-session › journey-report | `play-session` | ✓ | ✓ |
| `play-arrive` | roam › play-hub › theme-picker › play-session › play-arrive | `play-session` | ✓ | ✓ |
| `play-lead` | roam › play-hub › theme-picker › play-session › play-lead | `play-session` | ✓ | ✓ |
| `play-nav` | roam › play-hub › theme-picker › play-session › play-nav | `play-session` | ✓ | ✓ |
| `play-proof` | roam › play-hub › theme-picker › play-session › play-proof | `play-session` | ✓ | ✓ |
| `play-scan` | roam › play-hub › theme-picker › play-session › play-scan | `play-session` | ✓ | ✓ |
| `play-sensor` | roam › play-hub › theme-picker › play-session › play-sensor | `play-session` | ✓ | ✓ |
| `p3-badge-3d` | roam › play-hub › roam-start › roam-session › p3-badge-wall › p3-badge-3d | `p3-badge-wall` | ✓ | ✓ |
| `journey-settle` | roam › play-hub › theme-picker › play-session › journey-report › journey-settle | `journey-report` | ✓ | ✓ |

**俱乐部 Clubs** — 36 pages

| page | stack built from the link | Back lands on | zh | en |
|---|---|---|---|---|
| `clubs` | clubs | — (tab root, no Back) | ✓ | ✓ |
| `club-create` | clubs › club-create | `clubs` | ✓ | ✓ |
| `club-detail` | clubs › club-detail | `clubs` | ✓ | ✓ |
| `club-mine` | clubs › club-mine | `clubs` | ✓ | ✓ |
| `notifications` | clubs › notifications | `clubs` | ✓ | ✓ |
| `club-badges` | clubs › club-detail › club-badges | `club-detail` | ✓ | ✓ |
| `club-calendar` | clubs › club-detail › club-calendar | `club-detail` | ✓ | ✓ |
| `club-customers` | clubs › club-detail › club-customers | `club-detail` | ✓ | ✓ |
| `club-event` | clubs › club-detail › club-event | `club-detail` | ✓ | ✓ |
| `club-event-ops` | clubs › club-detail › club-event-ops | `club-detail` | ✓ | ✓ |
| `club-group-code` | clubs › club-detail › club-group-code | `club-detail` | ✓ | ✓ |
| `club-members` | clubs › club-detail › club-members | `club-detail` | ✓ | ✓ |
| `club-settlement` | clubs › club-detail › club-settlement | `club-detail` | ✓ | ✓ |
| `club-topic-detail` | clubs › club-detail › club-topic-detail | `club-detail` | ✓ | ✓ |
| `club-workbench` | clubs › club-detail › club-workbench | `club-detail` | ✓ | ✓ |
| `my-teams` | clubs › club-detail › my-teams | `club-detail` | ✓ | ✓ |
| `publish-activity` | clubs › club-detail › publish-activity | `club-detail` | ✓ | ✓ |
| `report` | clubs › club-detail › report | `club-detail` | ✓ | ✓ |
| `notify-settings` | clubs › notifications › notify-settings | `notifications` | ✓ | ✓ |
| `club-customer-detail` | clubs › club-detail › club-customers › club-customer-detail | `club-customers` | ✓ | ✓ |
| `club-roles` | clubs › club-detail › club-members › club-roles | `club-members` | ✓ | ✓ |
| `club-payout` | clubs › club-detail › club-settlement › club-payout | `club-settlement` | ✓ | ✓ |
| `club-checkin` | clubs › club-detail › club-topic-detail › club-checkin | `club-topic-detail` | ✓ | ✓ |
| `club-topic-story` | clubs › club-detail › club-topic-detail › club-topic-story | `club-topic-detail` | ✓ | ✓ |
| `club-ai-plan` | clubs › club-detail › club-workbench › club-ai-plan | `club-workbench` | ✓ | ✓ |
| `club-director` | clubs › club-detail › club-workbench › club-director | `club-workbench` | ✓ | ✓ |
| `club-edit` | clubs › club-detail › club-workbench › club-edit | `club-workbench` | ✓ | ✓ |
| `club-enroll` | clubs › club-detail › club-workbench › club-enroll | `club-workbench` | ✓ | ✓ |
| `club-governance` | clubs › club-detail › club-workbench › club-governance | `club-workbench` | ✓ | ✓ |
| `club-join-requests` | clubs › club-detail › club-workbench › club-join-requests | `club-workbench` | ✓ | ✓ |
| `club-notify` | clubs › club-detail › club-workbench › club-notify | `club-workbench` | ✓ | ✓ |
| `club-transfer` | clubs › club-detail › club-workbench › club-transfer | `club-workbench` | ✓ | ✓ |
| `team-create` | clubs › club-detail › my-teams › team-create | `my-teams` | ✓ | ✓ |
| `team-detail` | clubs › club-detail › my-teams › team-detail | `my-teams` | ✓ | ✓ |
| `club-live-board` | clubs › club-detail › club-workbench › club-director › club-live-board | `club-director` | ✓ | ✓ |
| `play-merchant` | clubs › club-detail › club-workbench › club-director › play-merchant | `club-director` | ✓ | ✓ |

**帖文 Posts** — 8 pages

| page | stack built from the link | Back lands on | zh | en |
|---|---|---|---|---|
| `post-feed` | post-feed | — (tab root, no Back) | ✓ | ✓ |
| `friend-profile` | post-feed › friend-profile | `post-feed` | ✓ | ✓ |
| `post-compose` | post-feed › post-compose | `post-feed` | ✓ | ✓ |
| `post-detail` | post-feed › post-detail | `post-feed` | ✓ | ✓ |
| `publish-topic` | post-feed › publish-topic | `post-feed` | ✓ | ✓ |
| `publish-map` | post-feed › publish-topic › publish-map | `publish-topic` | ✓ | ✓ |
| `template-editor` | post-feed › publish-topic › template-editor | `publish-topic` | ✓ | ✓ |
| `station-reveal` | post-feed › publish-topic › template-editor › station-reveal | `template-editor` | ✓ | ✓ |

**发布 Publish** — 11 pages

| page | stack built from the link | Back lands on | zh | en |
|---|---|---|---|---|
| `template` | template | — (tab root, no Back) | ✓ | ✓ |
| `publishkit` (stub → `template`) | template | — (tab root, no Back) | ✓ | ✓ |
| `my-templates` | template › my-templates | `template` | ✓ | ✓ |
| `sc-merchant-home` | template › sc-merchant-home | `template` | ✓ | ✓ |
| `template-detail` | template › template-detail | `template` | ✓ | ✓ |
| `game-import` | template › my-templates › game-import | `my-templates` | ✓ | ✓ |
| `publish-template` | template › my-templates › publish-template | `my-templates` | ✓ | ✓ |
| `sc-make` | template › sc-merchant-home › sc-make | `sc-merchant-home` | ✓ | ✓ |
| `template-shelf` | template › template-detail › template-shelf | `template-detail` | ✓ | ✓ |
| `topic-preview` | template › template-detail › template-shelf › topic-preview | `template-shelf` | ✓ | ✓ |
| `topic-template-detail` | template › template-detail › template-shelf › topic-preview › topic-template-detail | `topic-preview` | ✓ | ✓ |

**我的 Me** — 76 pages

| page | stack built from the link | Back lands on | zh | en |
|---|---|---|---|---|
| `me` | me | — (tab root, no Back) | ✓ | ✓ |
| `badges` | me › badges | `me` | ✓ | ✓ |
| `collection-book` | me › collection-book | `me` | ✓ | ✓ |
| `follow-list` | me › follow-list | `me` | ✓ | ✓ |
| `growth` | me › growth | `me` | ✓ | ✓ |
| `impact-month` | me › impact-month | `me` | ✓ | ✓ |
| `leaderboard` | me › leaderboard | `me` | ✓ | ✓ |
| `login` | me › login | `me` | ✓ | ✓ |
| `market` | me › market | `me` | ✓ | ✓ |
| `my-projects` | me › my-projects | `me` | ✓ | ✓ |
| `order-list` | me › order-list | `me` | ✓ | ✓ |
| `points-history` | me › points-history | `me` | ✓ | ✓ |
| `profile-edit` | me › profile-edit | `me` | ✓ | ✓ |
| `roam-passport` | me › roam-passport | `me` | ✓ | ✓ |
| `settings` | me › settings | `me` | ✓ | ✓ |
| `ticket-wallet` | me › ticket-wallet | `me` | ✓ | ✓ |
| `ticket-detail` (stub → `ticket-wallet`) | me › ticket-wallet | `me` | ✓ | ✓ |
| `video-bounty` | me › video-bounty | `me` | ✓ | ✓ |
| `badge-3d` | me › badges › badge-3d | `badges` | ✓ | ✓ |
| `p3-object-cards` | me › collection-book › p3-object-cards | `collection-book` | ✓ | ✓ |
| `sc-collection` | me › collection-book › sc-collection | `collection-book` | ✓ | ✓ |
| `impact-memory` | me › impact-month › impact-memory | `impact-month` | ✓ | ✓ |
| `user-profile` | me › leaderboard › user-profile | `leaderboard` | ✓ | ✓ |
| `market-gift` | me › market › market-gift | `market` | ✓ | ✓ |
| `market-library` | me › market › market-library | `market` | ✓ | ✓ |
| `market-membership` | me › market › market-membership | `market` | ✓ | ✓ |
| `market-pass` | me › market › market-pass | `market` | ✓ | ✓ |
| `market-pass-order` | me › market › market-pass-order | `market` | ✓ | ✓ |
| `project-detail` | me › my-projects › project-detail | `my-projects` | ✓ | ✓ |
| `order-detail` | me › order-list › order-detail | `order-list` | ✓ | ✓ |
| `crop` | me › profile-edit › crop | `profile-edit` | ✓ | ✓ |
| `about` | me › settings › about | `settings` | ✓ | ✓ |
| `address-list` | me › settings › address-list | `settings` | ✓ | ✓ |
| `appeal` | me › settings › appeal | `settings` | ✓ | ✓ |
| `complaint` | me › settings › complaint | `settings` | ✓ | ✓ |
| `deregister` | me › settings › deregister | `settings` | ✓ | ✓ |
| `info-guide` | me › settings › info-guide | `settings` | ✓ | ✓ |
| `invite` | me › settings › invite | `settings` | ✓ | ✓ |
| `invoice-list` | me › settings › invoice-list | `settings` | ✓ | ✓ |
| `legal` | me › settings › legal | `settings` | ✓ | ✓ |
| `marketing` | me › settings › marketing | `settings` | ✓ | ✓ |
| `minor-mode` | me › settings › minor-mode | `settings` | ✓ | ✓ |
| `my-likes` | me › settings › my-likes | `settings` | ✓ | ✓ |
| `onb-hero` | me › settings › onb-hero | `settings` | ✓ | ✓ |
| `privacy` | me › settings › privacy | `settings` | ✓ | ✓ |
| `report-list` | me › settings › report-list | `settings` | ✓ | ✓ |
| `widgets-gallery` | me › settings › widgets-gallery | `settings` | ✓ | ✓ |
| `sc-item` | me › collection-book › sc-collection › sc-item | `sc-collection` | ✓ | ✓ |
| `pass-reveal` | me › market › market-membership › pass-reveal | `market-membership` | ✓ | ✓ |
| `earnings` | me › my-projects › project-detail › earnings | `project-detail` | ✓ | ✓ |
| `income-detail` | me › my-projects › project-detail › income-detail | `project-detail` | ✓ | ✓ |
| `project-edit` | me › my-projects › project-detail › project-edit | `project-detail` | ✓ | ✓ |
| `published-coupons` | me › my-projects › project-detail › published-coupons | `project-detail` | ✓ | ✓ |
| `topic-pricing` | me › my-projects › project-detail › topic-pricing | `project-detail` | ✓ | ✓ |
| `refund` | me › order-list › order-detail › refund | `order-detail` | ✓ | ✓ |
| `address-edit` | me › settings › address-list › address-edit | `address-list` | ✓ | ✓ |
| `info-detail` | me › settings › info-guide › info-detail | `info-guide` | ✓ | ✓ |
| `invoice-apply` | me › settings › invoice-list › invoice-apply | `invoice-list` | ✓ | ✓ |
| `invoice-detail` | me › settings › invoice-list › invoice-detail | `invoice-list` | ✓ | ✓ |
| `invoice-titles` | me › settings › invoice-list › invoice-titles | `invoice-list` | ✓ | ✓ |
| `age-gate` | me › settings › minor-mode › age-gate | `minor-mode` | ✓ | ✓ |
| `guardian-auth` | me › settings › minor-mode › guardian-auth | `minor-mode` | ✓ | ✓ |
| `onb-location` | me › settings › onb-hero › onb-location | `onb-hero` | ✓ | ✓ |
| `blocked-users` | me › settings › privacy › blocked-users | `privacy` | ✓ | ✓ |
| `privacy-nearby` | me › settings › privacy › privacy-nearby | `privacy` | ✓ | ✓ |
| `social-privacy` | me › settings › privacy › social-privacy | `privacy` | ✓ | ✓ |
| `report-detail` | me › settings › report-list › report-detail | `report-list` | ✓ | ✓ |
| `sc-find` | me › collection-book › sc-collection › sc-item › sc-find | `sc-item` | ✓ | ✓ |
| `earnings-analysis` | me › my-projects › project-detail › earnings › earnings-analysis | `earnings` | ✓ | ✓ |
| `withdraw-apply` | me › my-projects › project-detail › earnings › withdraw-apply | `earnings` | ✓ | ✓ |
| `withdraw-history` | me › my-projects › project-detail › earnings › withdraw-history | `earnings` | ✓ | ✓ |
| `topic-pricing-partner` | me › my-projects › project-detail › topic-pricing › topic-pricing-partner | `topic-pricing` | ✓ | ✓ |
| `invoice-title-edit` | me › settings › invoice-list › invoice-titles › invoice-title-edit | `invoice-titles` | ✓ | ✓ |
| `onb-stamp` | me › settings › onb-hero › onb-location › onb-stamp | `onb-location` | ✓ | ✓ |
| `safety-share` | me › settings › privacy › privacy-nearby › safety-share | `privacy-nearby` | ✓ | ✓ |
| `onb-account` | me › settings › onb-hero › onb-location › onb-stamp › onb-account | `onb-stamp` | ✓ | ✓ |

**频道 Channel** — 23 pages

| page | stack built from the link | Back lands on | zh | en |
|---|---|---|---|---|
| `channel` | channel | — (tab root, no Back) | ✓ | ✓ |
| `channel-chat` | channel › channel-chat | `channel` | ✓ | ✓ |
| `dc-channel-create` | channel › dc-channel-create | `channel` | ✓ | ✓ |
| `dc-events` | channel › dc-events | `channel` | ✓ | ✓ |
| `dc-search` | channel › dc-search | `channel` | ✓ | ✓ |
| `dc-server-create` | channel › dc-server-create | `channel` | ✓ | ✓ |
| `im-chat` | channel › im-chat | `channel` | ✓ | ✓ |
| `im-list` | channel › im-list | `channel` | ✓ | ✓ |
| `im-new` | channel › im-new | `channel` | ✓ | ✓ |
| `channel-info` | channel › channel-chat › channel-info | `channel-chat` | ✓ | ✓ |
| `dc-channel-settings` | channel › channel-chat › dc-channel-settings | `channel-chat` | ✓ | ✓ |
| `dc-notify` | channel › channel-chat › dc-notify | `channel-chat` | ✓ | ✓ |
| `dc-server-profile` | channel › channel-chat › dc-server-profile | `channel-chat` | ✓ | ✓ |
| `dc-category-create` | channel › dc-channel-create › dc-category-create | `dc-channel-create` | ✓ | ✓ |
| `dc-calendar` | channel › dc-events › dc-calendar | `dc-events` | ✓ | ✓ |
| `dc-event` | channel › dc-events › dc-event | `dc-events` | ✓ | ✓ |
| `dc-event-create` | channel › dc-events › dc-event-create | `dc-events` | ✓ | ✓ |
| `dc-join` | channel › dc-server-create › dc-join | `dc-server-create` | ✓ | ✓ |
| `channel-create` | channel › im-new › channel-create | `im-new` | ✓ | ✓ |
| `scan-entry` | channel › im-new › scan-entry | `im-new` | ✓ | ✓ |
| `dc-roles` | channel › channel-chat › dc-channel-settings › dc-roles | `dc-channel-settings` | ✓ | ✓ |
| `ar-reveal` | channel › im-new › scan-entry › ar-reveal | `scan-entry` | ✓ | ✓ |
| `dc-role-edit` | channel › channel-chat › dc-channel-settings › dc-roles › dc-role-edit | `dc-roles` | ✓ | ✓ |

</details>

### Open items for other lanes
- **R3**: `club-detail` has no 队伍 row yet. The owner's chain 俱乐部详情 › 队伍 › 队伍详情 is in `P.parents`, so adding a
  `data-push="my-teams"` row on club detail makes the in-app path match the deep link.
- **R1 / R4**: `zz-games.js` still redirects in-app pushes `play-session` / `orienteering` → `orient-world` and
  `roam-start` → `city-fog`, while deep links open the real pages. If those redirects are final, move them into
  `P.aliases` (ask lane N) so links and taps agree. `im-list` / `notifications` redirect to the 频道 Messages panel, so
  `im-chat`'s parent is `channel`.
- **R lanes (en only)**: horizontal overflow seen in en on `team-create`, `free-explore`, `theme-editor`, `tools-export`, `market-library`, `income-detail`, `template-editor` (none in zh).
- **Lane I**: when flows were played back to back, the invitation push banner from `home?state=invite-banner` was still on
  screen several pages later; it may want to hide on navigation.
