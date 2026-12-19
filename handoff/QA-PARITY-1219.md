# QA-PARITY 12-19 (lane qa-parity): native pages to the HTML prototype + QA-045…052 and R2 leftovers

Branch `qa/parity-1219` from `origin/qa/round2-1219`; merged `origin/qa/p0-1219` at its green merge commit `2517c9129`
(qa-fixes + round2 + roam-map; clean merge, no conflicts). Round 2 of this lane merged `origin/qa/p0-1219` again at
`c61554043` (QA-015, crosslane `CheinLaneStack` nav-bar work; clean) and then `f343e2d65` (QA-051), and
`origin/qa/native-popups-1219` at `991412948` (A–F pop-up kit) and then `03bead730`; conflicts are listed in §6. Source: `QA/TEST-STATUS.md` §4 and
the `QA/parity/<page>-proto.png` / `-native.png` pairs; prototype `origin/proto/integrated-1218:proto/pages/…`.

No local xcodebuild, no simulator. Evidence levels:
- **COMPILED**: `cheinui-compile.yml` green on this branch (run URL at the end).
- **SOURCE_EXISTS**: the code is in the branch; not run on a device or simulator.
- None of this was exercised on TEST; every "how to verify" step below is for the next QA round.
- Contract checks (`Tests/ContractChecks`) run in CI (`contract-ratchet.yml`, limit 309), results in §6.

Every live value comes from an existing CheinData provider or Core reader. Where the server sends nothing, the page shows
"—" or the prototype's empty state; no sample values are shown on live pages.

## 1. Pages

| Page | What changed | Still missing, and why | How to verify (TEST, 13900000004) |
|---|---|---|---|
| me (主页) | New live layout `L01MeLive` replaces the plain list: avatar with ✎ (profile-edit), name, `Lv.N 城市探索者`, `city · 连续探索 N 天`, 关注 / 粉丝 counters, white 票夹 pill (`me.tickets`), 我的 / 成就 / 帖文 / 关于 tabs, 我的订单 cover cards, ⌗ QR (扫一扫) glass button next to ⚙. Data: `publicProfile` + `growthCenter.overview` + first `profileOrderHistory` page, through the new `L01FrameData.l01Profile()`. Maestro `wallet.yaml` / `play-server-loop.yaml` now tap `me.tickets`. | Memoji: TEST account has no avatar (default glyph). 帖文 tab is a link to the public profile, not an inline list: L01 has no per-member post reader. Counters / city / bio the server omits show "—". | 我的 → layout matches `parity/me-proto.png`; 关注/粉丝 show numbers, 我的订单 shows order covers, 票夹 pill opens the wallet. |
| roam-passport | 连续漫游 N 天 streak card (Lv, EXP, weekday chips Mon–Sun, Asia/Shanghai) on the pushed page and on the 漫游 → 漫游护照 pane; stats row reads server `roamPassportHistoryReader.summary()` (trips / shops / days / km) via `l01Passport()` / `l04Summary()`. | No next-level EXP target in the growth read, so the bar shows this week's walked days. A value not sent reads "—". The 12-17 pushed-page chrome (back + share instead of tab switch) was not changed. | 漫游 → 漫游护照: streak card present, 漫游 / 探店 / 活跃日 / 公里 show the server numbers (QA-051 account: ≥ 1 漫游). |
| roam-history | Summary block (km, N 次漫游, N 家店, 用时) from the server summary, shown even with no device walks; server history pages merged into the run list (device walks within 60 s are not duplicated); 那年今日 / 月度回顾 / 导出 are icon + label pills (export glyph `square.and.arrow.down`). | 用时 is "—" unless a device walk exists (the summary sends no duration). The month map card is not built: the history read has no route geometry. | 漫游记录 after reinstall: lists the 12-19 roam (QA-051 overlap), summary numbers match the passport. |
| order-detail | 订单进度 timeline in live from real times (signupDate → paidAt / 免费报名成功 → per status: wait / cancelled / refunding / refunded / manual / redeemedAt); hero uses the order's server cover (`ProfileOrder.coverURL`) or a plain surface, never bundled art; section titles bold `title3` white. | Steps whose time the server omits are not drawn. | 我的 → 订单卡 → 详情: 订单已创建 + 免费报名成功 with times, cover = the topic photo. |
| topic-list | Core `TopicSummary` / `TopicDetail` take the first entry of a comma-joined `imgUrl` (then `imgArr`, `picUrl`), which is why TEST cards were grey; chips = 全部 + server categories (`searchMapReader.categories()` via `l02SearchEntry()`); cover plate = category, else product type (城市定向 / 自由探索); meta pill = categories, else `N 个点位`; place pill = district (上海市黄浦区… → 黄浦区). | "4 小时" duration: the list row sends no time. Price 免费 vs ¥39 起 is TEST data. Chip filtering is on the loaded page (no category query param in `l02FeedPage`). | 推荐主题: covers show, chips list the server categories, each card has plate + pill + district. |
| roam | Rebuilt root to the 12-17 prototype (`xcx-roam-root.js`): avatar top-left (opens 我的), large title, three mode tickets 开始漫游 NO.01 (`roam.startPin`, Maestro id kept) / 打开地图·寻找组队 NO.02 (roam-nearby) / 我的队伍 NO.03 (my-teams) with page dots; 附近活动 / 本城推荐 band with fold chevron; prototype empty card 附近暂无活动 · 打开地图寻找附近活动; the fake map POI pins and the pin / map glass buttons are gone. | 本城推荐 has no live source: it shows the empty card "本城推荐暂未开放". 附近活动 cards depend on TEST events (none nearby → empty card). Live tickets are no longer on the root (the prototype moved them out). | 漫游 tab: avatar, 3 coloured tickets, band with tabs + chevron; Maestro `roam.yaml` still taps `roam.startPin`. |
| im-list | 收件箱 N / 发件箱 segmented control (inbox = received rows, 发件箱 = sent messages and invites, empty → 还没有发出的邀请); QA-052 time fix (below). | Last-message preview: `MessagingConversation` drops `lastMsgText` on purpose (no recall/status provenance; recalled text could leak), so rows keep the type label (私信 / 群聊). Needs a backend status field or an owner decision. Search field kept (native extra). Unread badge colour (P3) not changed. Back chevron: im-list is a dock root. | 消息: segmented control on top; times read HH:mm / 昨天 / 周X / M月D日 of the real last message. |
| topic-detail | QA-045, QA-050, QA-018 (below); hero eyebrow uses the city (上海) from the address instead of the full address; chapter card time = server chapter `totalTime` (seconds → minutes), else the stops' sum; live chapter cards use the chapter picture (`imgArr`) or the topic cover, never the bundled sample art they showed before. | Title wrapping is TEST data. QA-046 and QA-014 came in with the p0 merge (qa-fixes versions). | 992001: eyebrow 上海 · 城市定向 · N 章, chapter cards show 约 N 分钟 ≠ 0 and real pictures. 993056: cover photo instead of the flag. |
| club-detail | QA-047 / 048 / 049 (below). | 【公告】 bar: already built (`posts.first(where: notice)`, live `type == 2`); the TEST club has no announcement post, so nothing to show. 下一场聚会 / 俱乐部日历 / 分享出去的邀请页: 12-18 new, pending owner review — skipped. Member type label 俱乐部 vs 兴趣社群 is data. | 城瘾跑团 (admin): ⚙ and ⋯ side by side in the hero row, both reachable after scrolling. |
| home | No change. | 成为商家 row: hidden on purpose by the owner's commit `d3293f986` (contract test in `CheinUI/Tests/L01FrameTests/Contract.swift`; p0's QA-041 hides it in settings too) — **owner decision**, not reverted. The 推荐主题 › + 搜索/通知 row is the live stand-in while the live home has no feed (commented in `L01Home.swift`). Memoji is TEST data; live-activity pill appears only during a run. | — |
| ticket-wallet | Removed the extra ⋯ (prototype has none); 订单 / 优惠券 / 发票 stay reachable from 我的 and 设置 → 发票. QA-021 came in with the p0 merge (`max(titleToContent, safeTop + 12 − 92)`). | Designed empty state (full-bleed ticket deck) does not exist in the prototype for the empty case. | 我的 → 票夹: no ⋯, 票夹 title clear of the back chevron. |
| settings | No change needed: the native shot was scrolled — `AccountLargeTitle(设置)` is at the top and collapses into the inline bar on scroll. | 帖文处置与申诉 row is a native extra (P3). | 我的 → ⚙ at the top: large 设置 under the back chevron. |
| search-results | Topic and activity rows now carry their server categories (first two) as tag chips (`Core/SearchMapService.swift`, `App/GlobalSearchLinksAndTemplates.swift`); the subtitle line is the intro / address as before. | "· 5 小时" duration: search rows send no time. 玩法模板 / 帖文 type counters: no such search lanes in the source. 筛选 pill is a native extra. | 搜索 上海: cards show category chips under the title. |
| login | 登录 + 通过 Apple 登录 pinned in a bottom dock (`safeAreaInset`, rides above the keyboard) with the legal line above them. | Apple button stays the white Apple-guideline pill (flag for owner). Placeholder already reads 请输入手机号 (the QA shot had a number typed). | 登录: buttons at the bottom, legal line right above. |
| deregister | 我已阅读并理解注销后果 moved into the bottom dock above 确认申请注销 (the button was already docked). | The three checklist rows stay replaced by one server line (QA-042, R2 verified) — owner to confirm. The prototype shot draws its dock at the top (Safari capture glitch). | 设置 → 账号注销: checkbox + confirm pinned at the bottom. |

## 2. Issues

| Issue | Fix | Evidence |
|---|---|---|
| QA-045 | `L17LiveTopic.coverURL` / `L17LiveChapter.coverURL` from `TopicDetail.imageURL` / chapter `imgArr`; cached in `L17LiveCache.covers`; `L17TdArt` loads https pictures with `AsyncImage` (glyph only on failure). | SOURCE_EXISTS → COMPILED with the final run |
| QA-046 | Already fixed by qa-fixes (via the p0 merge): honest line 这个主题还没有公开的章节和节点 under 节点介绍. | COMPILED (p0 run 50476625429) |
| QA-047 | ⚙ moved from the fixed safe-area row into the hero row beside ⋯, so they never stack when scrolling. | SOURCE_EXISTS → COMPILED with the final run |
| QA-048 | ⋯ shown to every non-owner, members or not; for non-members it lists 生成俱乐部海报 + 举报 (退出 / 进入频道 only when joined). | same |
| QA-049 | Likely cause: `/api/club/quit` 200 ended as `outcomeUnknown` in `ClubActionCoordinator` (toast 结果未确认, page unchanged). Now an unknown outcome re-reads the club; if the server says not joined, the page drops to guest / guest-review (加入 shows, ⋯ menu shrinks, composer hides). | same |
| QA-050 | First fix: the L17 sheet scroll view hid iOS 26's scroll-edge blur for ⋯ menus (`l17NoEdgeBlur`). After the native-popups merge the hand-built sheet pile is gone and L17 ⋯ menus are the system `CheinActionsHost` (no custom scroll view), so the modifier was dropped with it. | COMPILED on the merge head; re-check on device |
| QA-052 | `lastMsgAt` arrives as `2026-11-14T00:28:32.000+08:00`; `ISO8601DateFormatter` without `.withFractionalSeconds` failed, so every row fell back to `distantPast` (1月1日). Preview: see im-list above. | same |
| QA-014 (reopened) | p0 kept the qa-fixes version (nav edge at one row + ground tint over the material); R2 tested the ui-polish version. Not changed further here. | COMPILED (p0 run) |
| QA-021 (reopened) | p0 merge: `max(CheinSpace.titleToContent, safeTop + 12 − 92)` floor. | COMPILED (p0 run) |
| QA-005 leftover | The sign-in consent prompt (`LoginView.LoginConsentPrompt`) no longer uses `cySheet` (which forces `.presentationDragIndicator(.visible)`); it sets its detents and `.hidden` itself. | SOURCE_EXISTS → COMPILED with the final run |
| QA-018 leftover | The open ticket card's header art never draws the placeholder flag under the title/address (`showsSymbol: false`); with QA-045 it shows the server cover. | same |
| QA-040 partial | p0 merge `31fe78b9d`: back chevron scales with Dynamic Type (no xxxLarge cap), dock glyph names hidden from VoiceOver. Not changed further here. | COMPILED (p0 run) |

## 3. Skipped (not this lane)

- 12-18 new pages pending owner review: club-detail 下一场聚会 / 俱乐部日历 / 分享出去的邀请页, passport-sets, sc-*,
  club-event, meetup-checkin, pickup-teams, creator pages, recaps.
- Owner decisions flagged above: home 成为商家, deregister checklist rows, Apple button style, im-list previews.

## 4. Files touched outside the lanes' own UI

- `Core/TopicContracts.swift` (cover = first image of the field; `imgUrl` keeps precedence, so `TopicTests` /
  K60 fixtures still hold), `Core/SearchMapService.swift` (tags on topic/activity rows).
- New protocol requirements have `public extension` defaults (`L01FrameData.l01Profile/l01Passport`), so other
  conformers compile unchanged; new struct fields have init defaults.

## 5. Backend wishlist (fields the prototype draws that no endpoint sends)

Field names below are proposals for the backend; the pages already show "—" / the prototype empty state until they exist.

| Field | Endpoint | Page |
|---|---|---|
| `nextLevelExp` (EXP needed for the next Lv) | `api/growth/center` (overview) | roam-passport streak card progress bar, me `Lv.N` |
| `totalDurationSeconds` (all roams) | `api/roam/passport/summary` | roam-history 用时, roam-passport stats |
| per-record route geometry (encoded polyline or point list) | `api/roam/passport/history` | roam-history month map card |
| `totalTime` (topic duration, seconds) on list rows | `api/topic/list` | topic-list "4 小时", search-results "· 5 小时" |
| `lastMsgText` + a recall / moderation status (`lastMsgRecalled` or `lastMsgStatus`) so the preview can be shown safely | `api/im/conversations` | im-list last-message preview |
| city filter (`cityCode`) with `recommend=1` | `api/topic/list` | roam 本城推荐 band |
| per-type result counts (玩法模板 / 帖文) | no search lane exists; new search endpoint or count fields | search-results type counters |

Client-side follow-ups (the backend already supports them, not wired in this lane):
- topic-list chip filter: `TopicQuery.categoryID` (`api/topic/list`) exists but `l02FeedPage` does not pass it, so chips filter the loaded page only.
- me 帖文 tab inline list: L01 has no per-member post reader (link to the public profile instead).

Data, not fields (TEST account / club): avatar, club 【公告】 post (`type == 2`), nearby events.

## 6. Compile, merges, contract checks

- `cheinui-compile.yml` on `5d9c60a94` (pages me … ticket-wallet): green —
  https://github.com/XXsocietyee/chein-app/actions/runs/50479285247
- Run on code head c490774c7 (all of the above + first p0 merge): green —
  https://github.com/XXsocietyee/chein-app/actions/runs/50484356470
- `3ac14073d` (p0 `c61554043` + native-popups `991412948`): **failed** —
  https://github.com/XXsocietyee/chein-app/actions/runs/50490235702. The auto-merge dropped code both sides kept
  (L14Route layout helpers, L16Settle / L16EdgeBack) and left 3 `.l11SheetHeader()` calls whose drag relay
  native-popups removed; fixed in `574c0cc36`: green — https://github.com/XXsocietyee/chein-app/actions/runs/50493840475
- **Final code head `fc8840951`** (+ p0 `f343e2d65` QA-051, + native-popups `2801893c0`): green —
  https://github.com/XXsocietyee/chein-app/actions/runs/50499674772. Later commits: the native-popups report and this
  report only (docs).

Merge conflicts with p0 `f343e2d65` (QA-051), both intents kept:
- L04 `CheinDataL04PassportLive.swift` history: p0's QA-051 version (every server page, `serverOnly` dedupe, read
  failure handling) replaces this lane's single-page merge.
- L01 passport: both sides added `L01LivePassport` + `l01Passport()`; kept one (this lane's superset with optional
  trips + streak / level / EXP for the parity streak card), reading the summary and the growth center; p0's
  summary-only duplicate dropped. Roam stats keep p0's explicit `km` case.
- L11 share sheet (native-popups `2801893c0`): p0's `CheinShareTargets` (system share) over the toast-only targets.

Merge conflicts with native-popups `991412948` (both intents kept):
- L07 `Catalog.swift`, L08 `Chrome.swift`: the kit overlays (invite/setup, `l08Pop`, `cheinSheet` share) sit inside p0's
  `CheinLaneStack` chrome; `.cheinOwnsNavigation()` stays on the L07 system sheet.
- L08 `ClubDetail.swift`: native sheet stack with `CheinPresentationKind` (welcome = medium, which covers QA-029's
  "fits" intent; `fitsContent` removed); QA-047/048/049 unchanged.
- L17 `Chrome.swift`: kit hosts replace the sheet pile (QA-050 note above); `L17ShareSheet` kept.
- L01 `L01Roam.swift`: the parity root keeps no city sheet (the prototype has none).

Contract checks (`contract-ratchet.yml`, Linux, limit 309; the workflow and the 3 contract-test refreshes were
cherry-picked from `crit/test-debt` `f19804bf2` / `430641df5` / `bbb2b60fa` because this branch had no ratchet job):
- `b664337c7`: first run 310, one new failure `test_settings_native…test_every_localization_fragment_value_is_installed`
  (QA-004 from p0 renamed zh 隐私政策 → 隐私保护指引 in the catalog only); fixed in the fragment JSON → 309, green —
  https://github.com/XXsocietyee/chein-app/actions/runs/50489703577 (failing: https://github.com/XXsocietyee/chein-app/actions/runs/50489330345)
- `3ac14073d` (after native-popups): 308, green — https://github.com/XXsocietyee/chein-app/actions/runs/50490238502
  (native-popups fixed `test_accessibility_hardening_wave…test_remove_requires_confirmation_and_row_label`).
- `574c0cc36`: 308, green — https://github.com/XXsocietyee/chein-app/actions/runs/50493843715
- `fc8840951` (final code head): 308, green, same list — https://github.com/XXsocietyee/chein-app/actions/runs/50499678554
- The `RATCHET` value was left at 309 for the owner of the workflow to lower.

## Round 3 (task_4d3e0e71b67b) — QA-044…058, unassigned issues, rows 6/22

Merged first: `origin/qa/crosslane-1219` (L10 poster) at `57a4c98c7`, `origin/native/launch-1217` (NATIVE-RULES + checker)
at `4d2b25302`. `native-popups` (`03bead730`) and `p0` (`f343e2d65`) were already in. Round 3 ran on p0 `c61554043`,
which predates the native-popups merge, so some round-3 findings were already fixed here (noted per item).

| Item | Commit | What changed |
|---|---|---|
| QA-044 | `f3188444f` | 路线 tab with no chapters: `ContentUnavailableView` 路线还在准备中 (no 0/0, no sample route, no 固定路线). |
| QA-014 | `c9de23812` | Topic detail bar is a `safeAreaBar` + `.scrollEdgeEffectStyle(.soft)` on iOS 26 (inset below 26); the hand-painted material behind it is gone. |
| QA-048 | `9b3036d0c` | ⋯ item reads 举报俱乐部 (destructive). ⋯ for non-members was already on this branch. |
| QA-057 | `98a558651` | 进入频道 opens the club group chat: session page `club-chat/<id>` → `SessionClubChatView` → `POST api/club/chat`. Guests get 加入后可进入频道 and no request. |
| QA-052 | — | Time: already fixed here (`withFractionalSeconds`; round 3 ran p0 without it). Preview: **not changed**, see below. |
| QA-054 | `7a94087c2` | Already a system action sheet here (native-popups). Its 苹果地图 / 高德地图 rows now open Apple Maps / `iosamap://` (toast 未安装高德地图 if missing) instead of a toast. |
| QA-058 | `618069124` | Block / unblock / report confirm: each consequence once (keys were added twice), message = content line only. Chat ⋯ is icon-only, so 更多 no longer overlaps the first timestamp. |
| QA-025 | `f863807af` | 关注 / 粉丝 are counts only in live mode, as in MP `cy-profile` `pc-stats`. `/api/user/follow-list` has no controller (`.missing`), so the list could never load. |
| QA-027 | `2b56db1c3` | Member 举报 asks for the facts (required; MP governance `promptAndSubmitCase`) in a system alert with a text field and sends them as the report reason. The self row is matched by member id (`viewerMemberID`) and has no 举报. |
| QA-028 | `7636a3bf8` | Live post composer shows the account nickname and a neutral avatar (no 探索者 / memoji) and drops the toast-only 添加到帖文. ¥58.00 and the club composer row were already live-gated here. |
| QA-030 | — | Already fixed (`57465e6b0`, in the round-3 build): the 通行证 row shows only while purchases are on or a pass is held. |
| QA-036 | `2294d9249` | Live club share sheet = one system `ShareLink` with 在城瘾搜索「…」加入俱乐部 (links stay hidden). Live post / event long-press keeps only 分享 + 举报 / 预览 (收藏, 复制链接, 不感兴趣 were toast-only). Poster save / share were already real. |
| QA-041 | — | Already fixed (`ee4415ed9`, in the round-3 build): 成为商家 hidden in the player app. |
| QA-040 | — | p0 is merged; round 3 verified bubbles / push. Still open from round 2: small back chevron at AX-XXXL, expanded dock exposes icon names. |
| Row 22 | `405dba924` | Live club member rows (overview, members page) open the member's live profile: session page `member-profile/<id>` → MP `pages/userinfo/userinfo?userId=` → `SocialPublicProfileView` (follow, 举报, 拉黑). |
| Row 6 | — | **Not fixed.** See below. |

QA-052 preview: Core drops `lastMsgText` on purpose (four contract tests pin it to nil). The backend builds it from
the latest message the reader can see, but the summary query only excludes `status = 2` (blocked); a recalled
message (`STATUS_RECALLED = 1`) would still be the preview. Nothing in the backend writes status 1 today, so the
risk is latent. Backend wish: exclude `status = 1` in `selectMyConversationSummaries` (or send `lastMsgStatus`); then
flip `MessagingConversation` to keep the preview and update the four tests.

Row 6 (community feed): I traced `GET api/v1/community/feeds/LATEST?limit=30` through `CompositionHTTPTransport`.
On a reviewed China deployment with player writes (TEST), it clears the early query gate (`admitsPlayerWriteQuery`)
and the community GET branch of `acceptsPlayerWrite`, and `ClubCommunityReadRoute` (POST club paths only) does not
claim it. The same code was in `c61554043`. I could not find the refusing branch without a run. Next step: one TEST
run with the Debug `[E2E] composition refused …` line for that request.

Mini-program issues found (not edited):
- `subpackageB/pages/im/list` shows `lastMsgText` as the preview; with the backend query above, a recalled message
  would show its text there.

Native rules: `python3 Tests/ContractChecks/check_native_rules.py CheinUI/Sources App --baseline
Tests/ContractChecks/native-rules-baseline.json` → **PASS** (no regressions, no improvements; baseline unchanged).
Close / Cancel stays leading per NATIVE-RULES, which supersedes DESIGN-STANDARD's × top-right.

§4 checklist for the touched screens (topic 路线 / top bar, club detail + members, club chat entry, order map
chooser, DM safety sheets + ⋯, post composer, Me stats, club share sheet). Y / N / n.a.:
1 Y · 2 Y (system alert / action sheet / existing sheets) · 3 Y · 4 n.a. · 5 n.a. · 6 Y · 7 Y (share panel → `ShareLink`)
· 8 Y (material behind the L17 bar removed on 26) · 9 Y · 10 Y · 11 n.a. · 12 Y · 13 not verified (no simulators) ·
14 Y · 15 Y · 16 Y · 17 Y (stats are no longer buttons, so no false affordance) · 18 Y (member rows → profile) · 19 n.a.
· 20 Y (`ContentUnavailableView` on 路线) · 21 Y · 22 Y · 23 Y (pushes via `navigationDestination`) · 24 Y · 25 Y ·
26 Y (zh + en strings for every new label) · 27 n.a. · 28 Y · 29 n.a. · 30 n.a. · 31 Y (⋯ keeps its label, live
avatar hidden next to the name) · 32 n.a. · 33 n.a.
Screenshot / recording evidence is not attached: local simulators are off-limits on this lane.

CI on code head `f863807af`:
- compile green — https://github.com/XXsocietyee/chein-app/actions/runs/50513338882
- contract ratchet green at 308 (same failing list as before) — https://github.com/XXsocietyee/chein-app/actions/runs/50512939302
