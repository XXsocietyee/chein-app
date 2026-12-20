# Questify iOS — Feature walkthrough plan

> **2026-12-19 change note (docs lead):** moved from `QA/` to `03-测试/` (pointer left). Rows whose expected result
> contradicted OWNER-DECISIONS-1219 were updated in place and tagged "(12-19: OD #n)": §1 items 1/3/6/7, §2.1 minor,
> P02, P10, P14, P26, P27, P30, P42, P46, S14, V33, §6 evidence (fixed scheme per role), and a status line above the
> §7 table (all Q1–Q16 answered; the Recommendation column is historical). Implementation docs that turn each family
> into build steps: `02-施工/` (index `DOCS-INDEX.md`). TEST-STATUS stays in `QA/` and is not edited here. Original:
> `_archive/2026-12-19/Questify-2026-v2/QA/FEATURE-WALKTHROUGH-PLAN.md`.

| Field | Value |
|---|---|
| Date | 2026-12-19 |
| Author | QA planner (Claude) |
| App | Native iOS (SwiftUI), `~/chein-int-qa` @ `a0569f154` (qa/parity-1219, read only) |
| Backend | **TEST only** (`--e2e-test-host`, instabox host in TEST-STATUS). Never production, never `--debug-use-production`. |
| Inputs | Audit pack `QA/audit-docs/` (18 files, annotated today), doc 16 §9 (36 flow families), docs 10–15, code route inventory (CheinUI lanes L01–L20 + App), owner refs `refs/obsidian-app-ref/` (cited as *file, date*), `TEST-STATUS.md` (33 rows × 8 dims, QA-000…QA-060), `UNBLOCK-PLAN.md`, Maestro `e2e/maestro/qa-matrix/` (branch `origin/qa/matrix-1219`, r02–r33), fixtures `~/Library/Caches/chein-build/qa-fixtures.env`; **12-19:** full vault `refs/obsidian-all-docs/` (1,086 files, graded in `refs/REF-INDEX.md`) → §9 (V01–V94) and §10 |
| Binding rules | `~/chein-lanes/briefs/NATIVE-RULES.md` (§0 S/H/C, §3.3 A–F, §4 checklist) |
| Does not edit | `TEST-STATUS.md` (tester owns it). New results go there as matrix cells; this plan only says what to run. |

## 1. What changed the plan (read first)

Facts from the code inventory that decide what can be tested at all:

1. **L11Checkout is unavailable in the live app.** `activity-detail`, `official-detail`, `checkout`, `checkout-success`, `participant-pick` render the "暂时无法…" page outside previews (`CheinUI/Sources/L11Checkout/Catalog.swift`, `handoff/QA-SAMPLE-AUDIT-1219.md:50`). Every route into an activity (`chein://activity/<id>`, home/search cards, club events, order detail, official inbox) ends there. Team mode needs an activity (fixture 992031), so **team, official events and activity sign-up are blocked by the app, not only by fixtures** → open question Q1. *(12-19: OD #1 — they are live in v1; this is now a build gap tracked in `02-施工/01-游玩主链-play-loop.md`, not a scope question.)*
2. **L07Discord is preview-only**; 频道 opens `im-list` when live. Discord-style servers/roles are out of v1 QA.
3. **L20 play pages are partly preview-only.** Live redirects: `play-hub`→ticket-wallet, `play-arrive/scan/proof/merchant`→participation-list, `play-lead`→my-teams, `play-recap`→roam-history, `fe-play`/`free-explore`→order-list (`L20Play/Catalog.swift:30-63`). The live run is `L19 play-session` (server-driven). Free explore has no live play page → Q2. *(12-19: OD #2 — free-explore play for held tickets is in v1, no buy button.)*
4. **L19 local games** (monopoly, city-fog, orienteering) run only in previews or a theme's 本地试玩; Christmas hunt redirects to `journey-xmas`.
5. **Merchant and coop are hidden in Release** (`Core/PlayerLaunch.swift`, `merchantCenterEnabled` true only in DEBUG/TEST). In Debug they are reachable through `chein://mp/pages/merchant/...` and the merchant account → Q3.
6. **No purchase on iOS v1**: `Core/ReleaseCommerce.swift v1NoPurchase = true`; `MPCommerceGate` purchases/claims/payout all false. Payment, payout, withdrawal and pass sale are tested only as **"must not be offered"**. *(12-19: OD #1 #4 #5 #26 — ¥0 sign-up, read-only orders + 申请退款 per ticket type, and 提现 display with the counterpart's WeChat are in scope; no money moves.)*
7. **No minor/guardian flow exists.** Only the age gate (under-18 blocked) and the MINOR_SAFETY report reason → Q11. *(12-19: OD #11 #22 — target is <14 blocked, 14–17 guardian authorisation, unknown age ≠ adult; tests below expect the target and fail today.)*
8. **Server feature flags** (`Core/LaunchFeatureFlags.swift`: communityPost*, shopNpc*, roamNpc*, clubMembership, externalGames, userInvoice, freeExploreBundle…) are all off if the read fails, so a "missing" entry can be a flag, not a bug. Record the `/api/config/features` response at the start of every batch.

## 2. Conventions

### 2.1 Roles and TEST accounts

| Role | Account | Notes |
|---|---|---|
| guest | signed out (fresh install / `--reset-onboarding`) | cloud macOS runs are guest-only |
| player | 13900000004 = member 9004 玩家小城 | **not a clean player**: admin (role 1) of club 7001. Doc 10 lesson: identity pollution changes what pages show. A clean player is needed for P-group "pure player" checks (fixture need N1) |
| team member | 9004 as captain + a 2nd player to join | 2nd clean player account needed (N2); UNBLOCK-PLAN's 13900000002 is the merchant and should not be used as a player |
| club owner | member 9003 (owner of 7001) | phone not in fixtures (N3) — needed for approve/reject, roles, transfer, governance |
| club admin | 9004 in club 7001 (QA_CLUB_ADMIN) | |
| club member / non-member | 9004 in 7003 (member), 7004 (not joined), 7006 (joinable) | other member 9001 玩家一号 |
| merchant | 13900000002 = member 9002 (merchant role on TEST) | Debug only; run last (signs the player out) |
| minor | fresh install → age 13 (blocked) and age 15 (guardian flow) per OD #22 | guardian flow not built yet (12-19) |

### 2.2 Fixtures (from `qa-fixtures.env`, verified 2026-12-19 06:45 PST)

`QA_TOPIC_PLAY=992001` (外滩钟声 · 老城寻踪三章, self-play ¥0, 3 chapters) · `QA_TOPIC_NOCHAPTER=993056` · `QA_REG=992240` (self-play registration, 票夹 card) · `QA_ACTIVITY=992031` / ticket 992041 (team mode, ¥0, **ended until `test-qa-fixtures.sh` re-dates it**) · `QA_CLUB_ADMIN=7001` · `QA_CLUB_SHARE=7003` · `QA_CLUB_NONMEMBER=7004` · `QA_CLUB_JOINABLE=7006` · `QA_OTHER_MEMBER=玩家一号` · `QA_DM_NAME=沪上寻踪搭子` · `QA_INVOICE_ORDER=992105` (¥39).

Missing fixtures (ask the coordinator, owner runs scripts on TEST): **N1** clean player phone · **N2** 2nd player for team join / club approval · **N3** club-owner 9003 phone · **N4** future team-mode activity (re-dated 992031) + `QA_TEAM_REG` from `qa-api-fixtures.sh` · **N5** station answers/codes of 992001 (`QA_PLAY_ANSWER`, `QA_PLAY_CODE`, `QA_PLAY_SCAN_CODE`) · **N6** a free-explore ticket bought in the mini-program on TEST · **N7** a TEST merchant with a recruiting topic + a redeemable ticket/coupon code · **N8** community-read admitted on TEST (row 6) · **N9** a nearby hangout near the sim GPX · **N10** a club with an approval-mode join and a pending application.

### 2.3 Where it runs

| Code | Meaning |
|---|---|
| **SIM-L** | Local logged-in simulator (Questify-iPhone17-Lane2), Debug, TEST host, SMS bridge |
| **CLOUD-G** | Grok cloud macOS simulator, **guest only** (no SMS bridge, no keychain session) |
| **DEV** | Real iPhone only (doc 07 iOS items): GPS walking, background location, camera/QR, ARKit/Object Capture, Sign in with Apple, push, Photos, share to WeChat, haptics, Live Activity, performance |
| SIM-L+DEV | Logic on the simulator, device pass for the hardware part |

### 2.4 Evidence levels (doc 16 §3 adapted)

`STATIC` (code exists) < `SIM_LOCAL` (sim, no server effect) < `TEST_READBACK` (sim + TEST + readback) < `DEVICE`. A lower level never stands in for a higher one. A feature is "done" only at the level named in its *Where* column.

### 2.5 Behaviour assertion codes (doc 05 + doc 08, anti-fake-green)

Each feature row lists the codes it must prove. Screenshots never prove these.

| Code | Assertion | How |
|---|---|---|
| **R** | Real server effect: the write exists on TEST after a cold relaunch | readback via the page after relaunch **and** API/`e2elog.sh` request log |
| **G** | Permission gate holds; name the gate | wrong role / 2nd account / signed out → blocked state, no request or 403 shown as a human message |
| **$** | Money shown as exact string (`¥0.00`, `¥39`); no placeholder amount on error; 0 not "—" | compare with API field; W-CONTRACT / 真机走查 10-27 |
| **E** | Empty and error states: title + action (`ContentUnavailableView`), retry really refetches, error ≠ empty, 403 ≠ empty | `--e2e-force-offline`, empty fixture, bad id |
| **D** | Double submit / replay produces one server record (idempotency) | double-tap, retry after timeout |
| **U** | Unknown outcome: submit lost → "待提交确认", never fake success/failure | `--e2e-force-offline` during submit |
| **B** | Back / close really exits: system back pops, sheet close keeps the page, deep link back lands where expected | Maestro `back` + assert page |
| **X** | No sample / hard-coded data in a live signed-in flow | compare with API (row 32) |
| **T** | Date/time correct in Asia/Shanghai and in PST (sim clock) | run twice with different sim TZ |
| **S** | Session/identity: no leak across logout or account switch; expired token returns to login with context | logout → other account |
| **P** | Permission prompt at first use with specific purpose string; denial has a path | fresh install, deny |

## 3. Feature inventory

Columns: **Family** = doc 16 §9 id (F01–F36) and/or source doc · **Entry** = how a user reaches it in the native app (page id) · **Role** · **Fix** = fixtures · **Steps → expected** (mini-program behaviour / doc acceptance) · **Assert** = §2.5 codes · **Where** = §2.3 · **Cover** = TEST-STATUS row + Maestro flow, `partial`, or **not covered**. Legacy flows in `e2e/maestro/*.yaml` predate the CheinUI switch (legacy App retired 12-17) and are listed only as hints.

### 3.1 Player (P)

| ID | Feature (family · source) | Entry | Role | Fix | Steps → expected | Assert | Where | Cover |
|---|---|---|---|---|---|---|---|---|
| P01 | Launch, consent, privacy sheet (F02) | cold launch | guest | — | fresh install → 隐私保护 sheet → open 隐私保护指引 → 同意并继续 → home; 暂不同意 → guest home; sheet not swipe-dismissable and shows no grabber | B, P | CLOUD-G | row 1 · no rNN flow (legacy `permissions.yaml`) |
| P02 | Age gate (F01) | 登录城瘾 | guest / minor | — | A alert after push settles → under 14 → 暂时无法注册 + 返回; 14–17 → guardian authorisation flow (V33); 18+ → form; unknown age is not adult; decline remembered (QA-010 owner decision) *(12-19: OD #11 #22)* | G | CLOUD-G | row 4 · r04-age-gate |
| P03 | Phone/SMS login (F01) | login | guest→player | 13900000004 | empty/7-digit phone → 请输入 11 位手机号; 获取验证码 → countdown; wrong code → 验证码错误或已过期; right code → `/api/login/phone` 200 → home; toast auto-dismisses | R, S, D | SIM-L | row 2 · r02-login-sms |
| P04 | Sign in with Apple | login | guest | sandbox Apple ID | button ≥ 44 pt, white on dark, above the fold; relay email accepted | R, S | DEV | row 3 · r03-siwa |
| P05 | Guest browsing, sign-in deferred to join/publish (NATIVE-RULES §3.20) | any tab signed out | guest | — | browse home, topics, clubs, roam without sign-in; join/sign-up/post asks to sign in and returns to the same page after | G, B | CLOUD-G | partial (rows 1, 5) · legacy `guest-browse.yaml` |
| P06 | Home feed + hero, menu (F06) | 首页 | guest/player | — | hero, 推荐主题, nearby activity card ("附近暂无" empty card always shown, 真机走查 10-27 P-xx); topics without time show 长期开放 | E, X | CLOUD-G + SIM-L | row 5 · r05-home-search |
| P07 | Search, results, filters, search map, city picker (F07) | 首页 → 搜索 / city chip | guest | — | 上海 → tabs 全部/主题/俱乐部 with server counts; chip switch shows only the last request (doc 08 P1-04); no result → 没有找到 + 换个关键词; 筛选 sheet; search map pins follow list; pinyin/initials match | E, D | CLOUD-G | row 5 · r05 (search-map, city-picker **not covered**) |
| P08 | Topic list + topic detail, chapters, merchants, report (F36/F10) | 推荐主题 → topic | guest/player | 992001, 993056 | live chapters/description from `/api/topic/info-to-user`; 0 章 topic has no empty headings; ⋯ → B sheet → 举报 → reason → `/api/topic/report`; sticky CTA clear of back | R, X, B | CLOUD-G (view) + SIM-L (report) | row 8 · r08-topic-detail |
| P09 | Story paywall for no-ticket viewers (*B7 主题剧情付费墙, 08-28*) | topic detail | guest/player w/o ticket | 992001 | only chapter 1 shown, later chapters as skeleton placeholders (not blurred real text); **no buy CTA on iOS v1** (ref says "¥99 随时开玩") | G, X | CLOUD-G | **not covered** |
| P10 | Activity list / activity detail / official detail (F10) | 首页 menu → activity-list; `chein://activity/<id>` | guest/player | 992031 | list tabs 进行中/即将/已结束 with real data; detail shows sessions, price, nodes count matching play data (PLY-12); no "暂时无法…" page outside previews *(12-19: OD #1)* | E, X, T | SIM-L | **not covered** — L11 unavailable live (§1.1) |
| P11 | Official events inbox/mine (F10; *35问 F21-4, 09-15*: players free sign-up + check-in, no money) | L02 official-inbox | player | — | list official events; free sign-up; no refund logic | R, E | SIM-L | **not covered** (legacy `discover-activity-signup.yaml`) |
| P12 | Sign-up ¥0 / self-play, sessions, participants (F11) | topic → 立即报名 | player | 992001, 992031, N4 | live sessions from server (no sample dates/prices); participants from address list; ¥0 → registration → ticket in 票夹; free flow never mentions payment/refund (PLY-03) | R, D, X, $, T | SIM-L | row 9 · r09-ticket-path (QA-059, QA-016) |
| P13 | Ticket wallet, ticket detail, dynamic code (F12) | 我 → 我的票夹 | player | 992240 | 票夹 lists 992240; detail shows code (refreshes); paging beyond page 1 (doc 09 L09-004) | R, E, T | SIM-L | row 28 · r28-wallet |
| P14 | Orders, order detail, cancel/refund request (F12; *35问 #1/#7, 09-15*) | 我 → 我的订单 | player | 992105 | list by status; detail 订单号/票种/集合点/`¥0.00`; cancelled order has no 再次报名; refund request rule: the refund window of that ticket type as in the mini-program (theme ticket until meetup, session ticket until −24 h, free-explore until expiry — confirm against `RefundPolicy`), and the legal page states the same; only the affected ticket refunds *(12-19: OD #26 replaces the flat 24 h)* | R, $, D, U | SIM-L | partial (row 28; refund **not covered**) |
| P15 | Coupons wallet / detail / QR (F13) | 我 → 优惠券 | player | TEST coupons | 待使用/已使用/已过期 tabs; not-yet-valid coupon says 还没到可用时间; 出示核销码 | E, T | SIM-L | row 28 · r28 |
| P16 | Complaint, appeal, my reports, report detail (F12; L16) | 设置 → 帮助与反馈 | player | ended topic | complaint topic list includes topics ended > 7 days; submit only with topic + reason ≥ 5 chars (doc 05 A1–A3); appeal row opens | R, G, D | SIM-L | partial (row 23 opens rows; submit **not covered**) |
| P17 | Invoices + titles (L14; flag `userInvoice`) | 设置 → 帮助与反馈 → 发票 / order | player | 992105 | apply invoice for eligible order; history shows 992623 CANCELLED; title add/edit | R, D, $ | SIM-L | **not covered** |
| P18 | Team create / join / leave / my teams (F16) | ticket → 组队; `chein://mp/.../team/join` | player + 2nd player | N2, N4 | captain creates (needs future team-mode ¥0 registration); code/link join; capacity 2–4; leave; finished team chat read-only | R, G, D | SIM-L | row 10 · r10-team (blocked by N4 + §1.1) |
| P19 | Play: start / resume server run (F14) | 票夹 → 开始游戏 | player | 992240 | `play-session` opens the run (`/api/play/...`); exit and re-enter returns to the same beat (*模组化落地规划, 09-16*) | R, B | SIM-L | row 11 · r11-play-start (QA-060) |
| P20 | Play: arrive by location (F15) | in run | player | 992240 + sim GPS | `set_sim_location` to station → arrive accepted by server; before arrival no actions allowed; GPS drift message in-world | R, P | SIM-L + DEV | row 12 · r12-play-arrive |
| P21 | Play: node templates (19, see §3.5) (F15; *节点玩法模板, 09-09*) | in run | player | N5 | each template: wrong answer never passes, two result screens only, timed plays 3-2-1 and keep counting in background, retries = options−1 | R, D, U | SIM-L (+DEV for sensors) | partial (row 13 · r13-play-answer covers text/options/code) |
| P22 | Play: in-run scan, AR overlay scan (F15/F18; *AR扫码显形kit, 09-22*) | in run → 扫码 | player | N5 | 输入编号 path on sim; wrong code → 这个码不是这一站的; overlay image fails → station still completes; camera denied → 去设置 | R, P | SIM-L + DEV (camera) | row 14 · r14-play-scan |
| P23 | Play: unknown outcome (待提交确认) | in run | player | 992240 | `--e2e-force-offline` during submit → pending state, no fake result; online → confirms once | U, D | SIM-L | row 15 · r15-play-pending |
| P24 | Finish → result / celebrate / leaderboard entry (F17) | run end | player | finished run | result from server record; no sample stats; share card | R, X | SIM-L | row 16 · r16-play-finish |
| P25 | Free explore: card pack, card detail, 到店三步, shop perk redemption (F18; *自由探索游玩页, 09-07/09-09*; *获客联盟, 08-12*) | 票夹 → free-explore ticket | player | N6, N7 | pass → 6-grid cards; detail F1–F5 (perk section hidden if none); arrival scan → proof photo → merchant code; one redemption per seat; expired seats blocked | R, D, G, T | SIM-L + DEV | **not covered** — live redirects to order-list (§1.3, Q2) |
| P26 | Story game (profile, D20, luck reroll) (*通用故事游戏, 09-21*) | in run | player | story topic on TEST | D20: 1d20+mod ≥ DC, natural 20 auto-success / natural 1 auto-fail ON by default (off per topic) *(12-19: OD #19)*; retries never double-deduct 精力/幸运; exit/re-enter keeps position | R, D | SIM-L | **not covered** |
| P27 | Shop NPC chat (flag `shopNpcChat`, default off) | free-explore card → shop | player w/ paid reg | N6 | **not in v1 (12-19: OD #34)** — assert no entry anywhere (card, shop, deep link) | G | SIM-L | **not covered** (flag off → expect no entry) |
| P28 | Roam: start, map, fog, pause, end (F19; *漫游四模式, 09-09*) | 漫游 tab → 开始漫游 | player | GPX | 开始前确认 (location purpose, 让附近的人看到我 off); fog lights shops within 30 m; one button start⇄pause, long-press 3 s ends; ×/end confirm; Reduce Motion stops map motion | R, P, B | SIM-L (GPX) + DEV (30-min walk, kill/relaunch ≤ 10 s loss) | row 19 · r19-roam (QA-034/035/051) |
| P29 | Roam POI detail, city-node code, stamp swap (F20) | map pin / 漫游护照 | player | GPX | POI card keeps location visible (sheet over map); 投一张换一张 → anonymous approved stamp; empty "还没有可以换的" | R, E | SIM-L + DEV (camera) | partial (row 19) |
| P30 | Roam history, passport, record, tools (monthly recap, goals, export; anniversary hidden — 12-19: OD #7) (F21) | 漫游护照 | player | finished roams on TEST | history survives reinstall (QA-051); stats numbers not dashes; export opens share | R, E | SIM-L | partial (row 19; tools **not covered**, see Q7) |
| P31 | Nearby games 组局 (*漫游附近的局, 09-05*; *漫游四模式, 09-09*) | roam → 附近 (roam-nearby) | player | N9 | map pins only (09-09 ruling); pin → half sheet 举报 / 加入这个局; join idempotent, cap 200; ≤ 3 active per creator; blocked users' games hidden; empty → wider radius suggestion | R, G, D, E | SIM-L | **not covered** |
| P32 | Stamp camera / album / badge wall / 3D badge / object cards (F22) | 漫游护照 → 收集册 | player | TEST stamps 51 | album, badges (lit then locked), object cards rename; 3D badge not black | R, E | SIM-L + DEV (camera, 3D) | partial (row 19) |
| P33 | Growth center, leaderboard, character, orient score, collection book (F23 minus creators) | 我 → 成长 | player | — | real points/XP; rank from server; no creator content | X, E | SIM-L | **not covered** |
| P34 | Invite / referral / gift / seat landing (L05 journey) | `chein://referral/<t>`, `chein://seat/<t>` | guest/player | token on TEST | landing shows inviter; guest asked to sign in; no purchase | G, B | CLOUD-G + SIM-L | partial (row 18) |
| P35 | Square posts: feed, detail, compose, like, comment, report, block author (F08; *广场帖文MVP, 09-09*) | 帖文 tab | guest (read) / player | N8 | latest feed for guests; compose full-screen, 0/8000, draft restore; report → reason; 拉黑作者 hides author everywhere incl. deep links; deleted post gone everywhere | R, G, D, E | SIM-L | row 6 · r06-square-posts (blocked N8) |
| P36 | My likes / favourites (F08) | 我 → 收藏 | player | — | card shows topic name (PLY-11); unlike removes | R, E | SIM-L | **not covered** |
| P37 | Messages: list, DM, report, block, blocklist (F24) | avatar → 频道 → 消息 | player | 沪上寻踪搭子 | real last-message times; send one ping → readback after relaunch; long-press → 回复/举报/拉黑; reactions send a request; 黑名单 unblock | R, G, D | SIM-L | rows 21, 7 · r21-messages, r07-blocklist |
| P38 | Group chats / channels (L06 channel-*; *群聊系统, 09-10*) | 消息 → 新建 / club 进入频道 | player | club 7001 channel | text + image; reply; edit ≤ 15 min, recall ≤ 2 min; announcement, pin, search; finished team chat read-only; no voice/video | R, G | SIM-L | partial (row 20 QA-057; rest **not covered**) |
| P39 | Notifications list + settings (L02) | 首页 → 通知 | player | — | system notices (报名成功 etc.) open their target; toggles persist | R, B | SIM-L (+DEV push) | **not covered** |
| P40 | Me, user profile, follow/fans, other-member profile (F03) | 我 / club member | player | 9001 | 关注/粉丝 lists load (QA-025); other member: 关注, 举报, 拉黑 | R, G, E | SIM-L | row 22 · r22-profile |
| P41 | Profile edit, avatar crop/upload, addresses (F03; L15) | 设置 → 个人资料 | player | — | save → readback; upload timeout has failure state; unsaved changes confirm on swipe-down; participant address add/delete once (doc 08 P1-07) | R, D, U | SIM-L | **not covered** |
| P42 | Settings, language, about, legal, marketing, privacy, clear cache, logout (F04) | 我 → ⚙ | player | — | zh⇄en live; no in-app 外观 switch; player pages stay dark when the simulator is set to light (12-19: OD #12); logout → re-login keeps nothing of the old session | S, B | SIM-L | row 23 · r23-settings |
| P43 | Account deletion entry (F05) | 设置 → 账号注销 | player | — | consequences, 七日冷静期, consent + SMS required; **never submit** | G | SIM-L | row 24 · r24-deletion |
| P44 | Pass market, participation list (L12; no sale) | 帖文 → 上海通票 | player | — | 通行证暂未开放, no price, no 首发价; past orders view only | X, $ | CLOUD-G + SIM-L | row 29 · r29-pass |
| P45 | Points history (L14) | 我 → 积分 | player | — | server list, 0 not "—" | $, E | SIM-L | **not covered** |
| P46 | Video bounty (L16) | 我 → video-bounty | player | — | **hidden in v1 (12-19: OD #8)** — assert no entry from 我, search or deep link | G | SIM-L | **not covered** |
| P47 | Share: posters, ShareLink, save to Photos | club/topic/result share | player | 7003 | system share sheet opens; save asks Photos permission and file exists | R, P | SIM-L + DEV | row 17 · r17-share (QA-036) |
| P48 | Deep links + universal links | `--debug-open-url` | guest/player | 993056, 7006 | each `chein://` form lands on its page; bad id → 链接已失效 + 返回; unknown → 无法打开此页面; back → 首页 | B, E | CLOUD-G | row 18 · r18-deeplinks |
| P49 | AR player 显形 (AR app-first) | in run AR station | player | AR station on TEST | coaching overlay, Reset, XP/badge only (never coupons) | R, P | DEV | row 25 · r25-ar-player |
| P50 | Christmas journey (journey-xmas, journey-xmas-city) | home menu / theme | player | — | pages load live data; no sample | X | SIM-L | **not covered** |
| P51 | Home scanner 扫一扫 | 我 → 扫一扫 | player | CY-QA00 | 扫码/相册/输入编号; non-城瘾 code rejected without a request | G | SIM-L + DEV | partial (row 14 note) |
| P52 | Widgets, Live Activity, App Intents (*小程序做不到而App能做, 08-20*) | Home Screen / Lock Screen | player | active run | Live Activity shows next point/distance; off → in-app hint; intents roam/stories/passport open | P | DEV | **not covered** |
| P53 | Monthly impact / impact memory (L01 impact-month) | 我 | player | — | real stats; see Q7 | X | SIM-L | **not covered** |

### 3.2 Club (C)

| ID | Feature (family · source) | Entry | Role | Fix | Steps → expected | Assert | Where | Cover |
|---|---|---|---|---|---|---|---|---|
| C01 | Clubs tab, directory, my clubs (F27; F25 directory part) | 俱乐部 tab | guest/player | — | `/api/club/home`, `/api/club/list`; joined/not-joined/own cards | E | CLOUD-G + SIM-L | row 20 · r20-clubs |
| C02 | Club detail tabs 帖文/活动/概览 (F27) | club card | member/non-member | 7001, 7003, 7004 | posts load incl. repost rows (QA-026); events list plain, no ended events, empty "暂时俱乐部还没有活动" (*真机走查, 10-27*); contribution board | E, X | SIM-L | row 20 |
| C03 | Join public club, welcome, leave (F28) | 7006 → 加入 | player | 7006 | `/api/club/join` → welcome sheet → leave A alert → membership gone after relaunch | R, D, B | SIM-L | row 20 |
| C04 | Approval join: apply, owner approve/reject, reapply (F28; doc 11) | non-member → 申请 | player + owner | N3, N10 | message limit equals saved limit (C28-03); owner sees request; reject → player sees reapply; approve → member | R, G | SIM-L | **not covered** |
| C05 | Club host application / create club (F26) | 我 → 申请主理人 / club-create | player | N1 | apply form; merchant cannot host (`L08HostRole`); name check | R, G | SIM-L | **not covered** |
| C06 | Club edit (F27) | 管理 → 设置 | owner/admin | 7001 | edit with unsaved changes → confirm dialog not hidden (C28-01); save readback | R, G | SIM-L | **not covered** |
| C07 | Members, member report, member profile (F27) | 概览 → 成员 | member | 7001, 9001 | report needs reason, not offered on own row (QA-027) | R, G | SIM-L | row 20 |
| C08 | Roles: delegate, revoke, transfer owner (L08 club-roles / club-transfer) | 管理 → 角色 | owner | N3 | delegate 9004 → can review requests; revoke → entry gone; confirm names the member (C28-05); transfer never on 7001 without owner OK | R, G | SIM-L | **not covered** |
| C09 | Join requests handling (F28) | 管理 → 入会申请 | owner/admin | N10 | approve/reject; back returns to club (QA-056) | R, G, B | SIM-L | row 20 |
| C10 | Group code (团码) and on-site check-in (L08 group-code, L09 club-checkin) | 管理 | owner/admin | N4 | issue code; check-in list; scan redemption once | R, D, G | SIM-L + DEV (scan) | **not covered** |
| C11 | Club notify (segmented in-app notice) | 管理 → 通知 | owner/admin | 7001 | send to segment; recipients see it; *35问 #30*: no CRM broadcast | R, G | SIM-L | **not covered** |
| C12 | Club posts: compose, comment, like, report, pin, long-post expand | 帖文 tab of club | member/admin | 7001 | long post 展开 shows full text (C28-02); send button readable (C28-06); composer no sample identity (QA-028) | R, G, X | SIM-L | partial (row 20) |
| C13 | Club channel (进入频道) | club ⋯ | member | 7001 | opens the club chat | R | SIM-L | row 20 (QA-057) |
| C14 | Workbench, director desk 导演台, club topic detail/story (L09, L10; *俱乐部端重做, 09-02*) | 管理 → 工作台 / 导演台 | owner/admin of session | N4 | topic states 审核中…已结束; 开始准备 → 开始活动 → 结束活动 with centred confirm; redemption tiles; director sheets | R, G | SIM-L | **not covered** |
| C15 | Event ops: series, capacity, waitlist, cancel occurrence | L09 club-event-ops | owner | N4 | cancel shows signed-up count, refund amount, waitlist; EVENT-only roles cannot cancel (doc 14) | R, G, $ | SIM-L | **not covered** |
| C16 | Customers CRM list/detail | L09 club-customers | owner/admin | 7001 | phone masked by role; tags/notes save | R, G | SIM-L | **not covered** |
| C17 | Club settlement / payout | L09 club-settlement / club-payout | owner | 7001 | amounts shown (0 not "—", 待核算 when unsettled); **提现 = popup with host WeChat ID, no money movement** (*收款模型, 09-15* §0/§3); iOS v1 payout off | $, G | SIM-L | **not covered** (Q5) |
| C18 | Governance: ban/unban, reports, appeals | L09 club-governance | owner/admin | 7001 | visible to owner/admin only; ban blocks rejoin | R, G | SIM-L | **not covered** |
| C19 | Dissolve club + blockers (F29) | 管理 → 解散 | owner | 7001 | blockers list loads; **never dissolve** a fixture club | G | SIM-L | **not covered** |
| C20 | Club share poster | club ⋯ → 生成俱乐部海报 | member | 7003 | real stats only (QA-037); share sheet (QA-036) | X | SIM-L + DEV | row 17 |
| C21 | Club badges, AI plan | club-badges, club-ai-plan | member/owner | 7001 | load live data or are hidden | X, E | SIM-L | **not covered** |
| C22 | Report a club as non-member | 7004 ⋯ | player | 7004 | ⋯ present, reason required (QA-048) | R | SIM-L | row 20 |
| C23 | Club enroll (报名管理) | club-enroll | owner | N4 | roster of a club session | R, G | SIM-L | **not covered** |

### 3.3 Merchant (M) — Debug only; Release hides merchant/coop (§1.5)

| ID | Feature (family · source) | Entry | Role | Fix | Steps → expected | Assert | Where | Cover |
|---|---|---|---|---|---|---|---|---|
| M01 | 成为商家 intro / apply; player→merchant upgrade (F30; doc 15 §2.2; *身份单值, 08-12*) | 设置 → 成为商家 | player | N1 | opens merchant intro (not 推荐主题, QA-041); apply form; 7-day cooling-off warning; **never execute on 9004** | G | SIM-L | row 30 · r30-merchant part 1 |
| M02 | Merchant workbench / home (F30, F32; doc 15 §5) | merchant account | merchant | 13900000002 | brand summary, income, 待核销/扫码待确认; no 我的参与 module; player account cannot stay here (doc 05 B5) | G, $, E | SIM-L | row 30 · r30 part 2 |
| M03 | Brand center, decor, gallery, perks, AI role, hours (F31; *商家装修, 09-12*) | workbench | merchant | 9002 | save failure keeps draft; unsaved changes confirm; public page matches | R, D | SIM-L | **not covered** |
| M04 | City node / shop node create (F31) | workbench | merchant | 9002 | create node with location | R | SIM-L | **not covered** |
| M05 | Topic recruitment, merchant apply/info, hosting states (F36; *商家报名流程, 09-03*) | topic → 申请承接 | merchant | N7 | states pending/rejected/confirmed/running/ended with doc copy; mode=1 城市定向, mode=2 自由探索 (doc 15 §2.4); not-merchant → no-permission | R, G | SIM-L | **not covered** |
| M06 | Scan redemption 核销 (F18, F34; doc 08 P1-06, doc 09 L07-001) | workbench → 扫码 | merchant | N7 | redeem once; repeat scan returns original record; wrong-seat rejected; returning from camera keeps the result | R, D, G | DEV | **not covered** |
| M07 | Ledger, order detail, batch detail (F34) | workbench → 台账 | merchant | 9002 | orders/redemption/after-sale/settlement separable; amounts exact; unsettled 待核算 | $, E | SIM-L | **not covered** (legacy `merchant-ops-payout.yaml`) |
| M08 | Earnings, income, withdraw (F34; *收款模型, 09-15*) | workbench → 收益 | merchant | 9002 | 提现 → popup with counterpart WeChat ID; no bank form; v1 payout off | $, G | SIM-L | **not covered** (Q5) |
| M09 | Coop center, list, invite, candidates, nearby, finance (F35) | workbench → 合作 | merchant | N7 | invite inbox accept/reject = shop review (*35问 #32*); list loads (doc 16 F35 bug was MP-only) | R, G, E | SIM-L | **not covered** |
| M10 | Marketing + AI advisor (F32; *AI店铺参谋, 08-20*) | marketing tab | merchant | 9002 | facts render even if AI fails; once/day cache 生成于 HH:mm; quota message | E | SIM-L | **not covered** |
| M11 | Customers, relation, discover CRM (F33) | workbench | merchant | 9002 | list masked phone; call/copy via authorised endpoint (*35问 F15*) | G | SIM-L | **not covered** |
| M12 | Published coupons (L13) | workbench → 优惠券 | merchant | 9002 | empty state with 发布优惠券 | E | SIM-L | **not covered** |
| M13 | Publish activity / topic / pricing (F36; L18) | 发布 | merchant/club | 9002 | edit after sale: text/media only, time/place locked (*35问 #15*); sale ≤ 30 days before meetup | R, G, T | SIM-L | **not covered** (Q16) |
| M14 | Node template editor (19 templates config) (*节点玩法模板, 09-09*) | publish → node | merchant | 9002 | required fields red-star; preview disabled "还有 N 处必填没写" | G | SIM-L | **not covered** (Q16) |
| M15 | Game import 导入游戏 (owner 12-17: own entry) | L01/L17 → game-import | merchant/club | — | own entry, not inside 玩法模板 | R | SIM-L | **not covered** |
| M16 | AR model import USDZ/GLB + Quick Look (template author) | `--ui-template-authoring` | author | qa-cube.usdz | document picker → model → Quick Look | R | SIM-L | row 26 · r26-ar-import |
| M17 | AR Object Capture | template author | author | LiDAR iPhone | capture → model | R | DEV | row 27 · r27-object-capture |
| M18 | After-sale / refund handling, merchant staff RBAC (doc 14) | workbench | merchant owner/staff | 9002 | Finance role adds evidence only; staff roles limit pages | G | SIM-L | **not covered** (check if native exists) |

### 3.4 System (S)

| ID | Feature | Entry | Role | Steps → expected | Assert | Where | Cover |
|---|---|---|---|---|---|---|---|
| S01 | Tab shell, dock, avatar expand (F01) | all | all | system TabView visible on pushes; dock avatar no presence dot as guest | B | CLOUD-G | rows 1, 5 |
| S02 | Offline / network states | `--e2e-force-offline` | all | inset banner, cached lists, 重试连接; error copy not "网络" for client refusals (QA-019) | E | CLOUD-G | row 31 · r31-offline |
| S03 | Release sample-data gate | Release build | all | no sample constants on any live page (QA-016/020/028/030/037/038/042/044) | X | SIM-L (Release) | row 32 · r32-sample-gate |
| S04 | Pop-ups A–F | all | all | kit matches job; close leading; one modal at a time; toasts dismiss ≤ 2 s | B | SIM-L | row 33 · r33-popups |
| S05 | Account switch, no leak | logout → merchant → player | player/merchant | no previous identity entries, drafts or caches | S | SIM-L | partial (r30, r23 QA_LOGOUT) |
| S06 | Token expiry → re-login with context (doc 08 P3-02) | expired token | player | back to login, then same page | S | SIM-L | **not covered** |
| S07 | Host gating: Debug→TEST, Release never TEST | launch | — | QA-001 verified; Release check | S | SIM-L | partial (QA-001) |
| S08 | Push notifications + tap routing (`MPNotificationTapRouter`) | lock screen | player | kill app → trigger (e.g. 报名成功) → push → tap opens the target | R, B | DEV | **not covered** |
| S09 | Permissions at first use: location, camera, photos, mic, motion, notifications | first use | player | purpose strings zh+en; deny → path to Settings | P | SIM-L + DEV | partial (legacy `permissions.yaml`) |
| S10 | Background location + footprint deletion (*小程序做不到而App能做, 08-20*) | roam | player | separate consent; off really stops; 清除我的足迹 deletes rows but keeps XP/badges | R, P | DEV | **not covered** |
| S11 | Accessibility sweep (VoiceOver, AX5, xSmall, Reduce Motion/Transparency, Increase Contrast) | every screen | all | per §6 gates G4–G6 | — | SIM-L (+DEV VoiceOver) | A column of rows 1–33 |
| S12 | Localization zh/en | every screen | all | no truncation, en strings present | — | CLOUD-G + SIM-L | L column |
| S13 | Performance (cold launch, scroll, map) | device | all | Instruments/MetricKit on device; sim numbers rough | — | DEV | P column |
| S14 | Minor / guardian | age gate | minor | target: <14 blocked, 14–17 guardian authorisation, unknown ≠ adult (12-19: OD #22); today only the under-18 block exists | G | CLOUD-G + SIM-L | row 4 |

### 3.5 Play templates sub-inventory (P21) — *节点玩法模板, 09-09*; free-explore variants *自由探索九个玩法, 09-06*

Common expected result: server judges (`/api/play/advanced/action`, version CAS + idempotencyKey) → replay returns the same result (D); answers never in the client payload; two result screens (win / 时间到 / 失败); wrong never passes (Q9); a capability that is unavailable says so. Whether each template has a native renderer in L19/L20 (24 kit types in `L20Play/Kits.swift:118-141`) must be confirmed per template at run time; a template with no renderer is a finding, not a skip.

| Template | Sim / device | Key expected result |
|---|---|---|
| qaText 文字问答 | sim | case/space-insensitive; Chinese input not truncated (doc 12 Top 3); wrong clears input |
| qaPick 选项问答 | sim | tries = options−1; 再试一次; wrong never re-submits (doc 12 Top 3) |
| qaShot 拍照打卡 | device (camera) | upload passes; never issues coupons |
| branch 分支剧情 | sim | no right/wrong; ending from server |
| estimate 猜数字 | sim | one submission; out-of-range rejected (rule conflict Q9) |
| pricePair 猜图/价格连击 | sim | prices revealed per pair |
| hidden 找东西 | sim | tap targets; hint after 10 misses |
| predict 竞猜 | sim | bet = pass; result later (close/reveal times shown) |
| random 抽卡 | sim | server draw |
| bingo 九宫格 | sim | topic-level fill from events |
| steps/walk 计步 | device (Motion) | CMPedometer, Motion permission |
| react 变色就点 | sim | false start < 120 ms |
| shake 弹球 | device | calibration, haptic per wall hit, hold-to-play fallback |
| quiet 安静挑战 | device (mic) | peak over threshold = lose; frames never uploaded |
| countdown | sim | haptic at zero; background keeps time |
| stopwatch 精准停表 | sim | scored by offset |
| coin 抛硬币 | sim (+device shake) | no re-flip |
| dice 掷骰子 | sim (+device shake) | sum only for two dice |
| scan 扫码参与 (+ OVERLAY) | sim (输入编号) + device | scan = complete; reply text/voice/image |
| Free-explore extras: 照片猜物, 两真一假, 扫码领券 | sim + device | one coupon per person; out of stock visible |

### 3.6 Doc 16 §9 families → plan ids

| Family | Plan ids | Family | Plan ids |
|---|---|---|---|
| F01 launch/session/roles | P02, P03, S01, S05–S07 | F19 roam start/fog/end | P28 |
| F02 privacy/agreements | P01, P42 | F20 POI / city-node code | P29 |
| F03 me/profile/avatar | P40, P41 | F21 roam history/session | P30 |
| F04 settings/about | P42 | F22 stamps/badges/3D | P32 |
| F05 deregister | P43 | F23 creator/growth/invite/leaderboard | P33, P34 (**creator centre dropped**) |
| F06 home feed | P06 | F24 IM | P37, P38 |
| F07 search/map | P07 | F25 talent list/search | C01 (club directory); **creator search dropped** |
| F08 square/favourites | P35, P36 | F26 club apply/create | C05 |
| F09 template shelf / my templates | M14, M16 (**player mini-templates dropped**) | F27 club detail/edit/members | C01, C02, C06, C07, C12 |
| F10 activities/official | P10, P11 | F28 club enroll/group code/requests | C03, C04, C09, C10, C23 |
| F11 sign-up/address/checkout | P12, P41 | F29 dissolve/report/workbench compat | C14, C19 |
| F12 participation/orders/refund/complaint | P13, P14, P16 | F30 merchant apply/profile/switch | M01, M02, S05 |
| F13 coupons | P15, M12 | F31 city node / decor | M03, M04 |
| F14 play entry/load | P19 | F32 workbench/marketing/AI | M02, M10 |
| F15 node tasks/answers/hints | P20–P23, §3.5 | F33 customers/relation | M11 |
| F16 team | P18 | F34 ledger/earnings/withdraw | M07, M08 |
| F17 celebrate/leaderboard | P24, P33 | F35 coop centre | M09 |
| F18 merchant node play / redeem | P25, M06 | F36 publish/topic ops/pricing | P08, M05, M13, M15 |

Native-only additions with no doc 16 family: P04, P05, P09, P26, P27, P31, P44, P45, P46, P47, P48, P49, P50, P51, P52, P53, C08, C11, C13–C18, C20–C22, M16–M18, S02–S04, S08–S14.

## 4. Inventory counts

| Group | Features | Covered by a matrix row + flow | Partial | Not covered | Device-only |
|---|---|---|---|---|---|
| Player | 53 | 25 | 10 | 18 | 3 (P04, P49, P52) |
| Club | 23 | 8 | 1 | 14 | 0 |
| Merchant (Debug) | 18 | 4 | 0 | 14 | 2 (M06, M17) |
| System | 14 | 8 | 3 | 3 | 3 (S08, S10, S13) |
| **Total §3** | **108** | **45** | **14** | **49** | **8** |
| Vault additions §9 (12-19) | 94 (V01–V94) | 0 | 0 | 94 | 1 (V24); 24 more need SIM-L + DEV |
| **Grand total** | **202** | **45** | **14** | **143** | **9** |

§9 native status: yes 14 · partial 54 · preview-only 3 · absent 10 · unknown 9 · method rows 4. Where: SIM-L 65 · SIM-L + DEV 24 · SIM-L + CLOUD-G 3 · DEV 1 · scope-only 1 (V06).

New fixtures for §9: N11–N16 (§9.0.2). New owner questions: Q17–Q36 (§9.14).

"Covered" means a TEST-STATUS row and an `rNN` flow exist (most are still ⛔/⬜ in the matrix; coverage ≠ pass). A further 14 features need a device pass on top of the simulator (`SIM-L + DEV`), and 19 play templates sit under P21 (7 need a device).

## 5. Run order and batches

### 5.1 Priority order

1. **Gate checks (once per build):** S07 host, `/api/config/features` snapshot, S03 sample gate (Release). A failure here invalidates everything after it.
2. **P0 money/identity/safety:** P03, P02, P12 (¥0 only, no payment copy), P14 refund rule, P43, S05, P16 report/complaint, P35/P37 report + block (App Review 1.2 safety).
3. **Core player loop (largest blocked area):** P13 → P19 → P20 → P21 → P22 → P23 → P24 (needs QA-060 fix + N5).
4. **Discovery:** P06–P10, P48, P01, P05 (guest, cloud).
5. **Club core:** C01–C03, C07, C09, C12, C13, C22, then owner-side C04, C06, C08 (needs N3).
6. **Roam:** P28–P32, P31 (needs N9).
7. **Social and me:** P36–P42, P45, P47.
8. **Club office:** C10, C14–C19, C23.
9. **Merchant (Debug, run last; signs the player out):** M01, M02, M05, M07–M12, then M03, M04, M13–M15, M18.
10. **Device sweep:** §5.4, plus the §9.13 DEV additions.
11. **Vault additions (§9.13), in this order:**
    1. L-V0 sweeps: run right after step 1, because they invalidate page-level results.
    2. L-V3 orders / not-offered: with step 2.
    3. L-V1 play runtime gap: with step 3.
    4. L-V6 roam: with step 6.
    5. L-V4 two-account: after step 7.
    6. L-V5 club owner: with step 8.
    7. L-V7 owner walkthrough items.
    8. L-V8 cross-surface: after step 9.
    9. L-V2 story/generic gameplay and L-V9 minors: only after Q18 / Q22 are answered.
    10. L-Z gap run: last, before the cross-cutting passes.
12. **Cross-cutting passes:** en (L), AX5 + VoiceOver (A) on every screen touched above; score each screen with §6.

### 5.2 Local logged-in batches (SIM-L, one simulator at a time, ≤ 2 sims per machine-load rule)

| Batch | Account | Features | Flows | Pre-req |
|---|---|---|---|---|
| L-A gates + login | 13900000004 | S07, P03, P02 (re-check), P42, P43 | r02, r04, r23, r24 | SMS bridge |
| L-B tickets + play | 13900000004 | P12, P13, P14, P15, P19–P24, P51 | r09, r11–r16, r28 | QA-059/QA-060 merged; N4, N5 |
| L-C team | 13900000004 + N2 | P18 | r10 | N2, N4, Q1 |
| L-D clubs (admin view) | 13900000004 | C01–C03, C07, C09, C12, C13, C20, C22 | r20, r17 | — |
| L-E clubs (owner view) | N3 (9003) | C04, C06, C08, C10, C11, C14–C19, C21, C23 | not covered → new flows | N3, N10 |
| L-F roam | 13900000004 + GPX | P28–P32 | r19 | N9 for P31 |
| L-G social + me | 13900000004 | P35–P41, P45, P47, P16, P17, P33, P36, P50, P53 | r06, r07, r21, r22 | N8 for P35 |
| L-H merchant (last) | 13900000002 | M01–M15, M18, S05 | r30 | Debug; N7 |
| L-I author | none | M16 | r26 | `--ui-template-authoring` |
| L-J clean player | N1 | P09, P10, P11, P25–P27, M01 part 1, C05 | not covered | N1, N6, Q1, Q2 |
| L-K Release gate | 13900000004 (Release build) | S03, S07 | r32 | Release build installed by coordinator |

### 5.3 Cloud guest batches (CLOUD-G, Grok macOS, no login)

| Batch | Features | Flows / launch args |
|---|---|---|
| G-1 first launch | P01, P02, S01, S14 | `--uitesting-usage-consent-pending`, `--reset-onboarding`; r04 |
| G-2 discovery | P05, P06, P07, P08 (view), P09, P34, P44, C01 | r05, r08, r29 (view parts) |
| G-3 links + offline | P48, S02 | r18, r31 (`--debug-open-url`, `--e2e-force-offline`) |
| G-4 en + AX passes of G-1…G-3 screens | S11, S12 | `-AppleLanguages (en)`, `QA_CTSIZE=…AccessibilityXXXL`, `--uitesting-reduce-motion`, `--uitesting-dark` |

### 5.4 Device-only list (DEV, real iPhone; one tester, TEST host)

P04 Sign in with Apple (sandbox Apple ID) · P49 AR player 显形 · P52 Live Activity / widgets / App Intents · M06 merchant scan redemption incl. camera return · M17 Object Capture (LiDAR) · S08 push + tap routing · S10 background location + footprint deletion · S13 performance.
Device part of mixed rows: P20 real arrival walk · P22 camera scan + AR overlay · P25 到店三步 · P28 30-min roam, kill/relaunch · P29/P32 stamp camera, 3D badge · P41 avatar from camera · P47 share to WeChat + save to Photos · P51 camera scan · C10 check-in scan · S09 permission prompts · P21 sensor templates (qaShot, steps, shake, quiet, coin/dice shake, scan).

## 6. Unified per-screen score (merges doc 01 §6, doc 06, NATIVE-RULES §4)

One score per screen (or per pop-up kit instance), filled by the tester after the walkthrough step for that screen. It replaces doc 01's 8-dimension 100-point table and doc 06's IM-specific table; both stay in the pack as references.

### 6.1 Step 1 — gates (pass/fail, no points)

A screen that fails any gate is reported as **No-Go** regardless of points. Gates come from doc 01 §6.1 (adapted), NATIVE-RULES §4 ★ items, and the native release rules.

| Gate | Source | How it is checked |
|---|---|---|
| G1 Core task completes and the result is real (TEST readback) | 01 §6.1-1, 05 | W column + server readback (API / e2elog) |
| G2 No dead end: deep link, empty, denied permission, offline, server error, double submit all have an explanation and a way out | 01 §6.1-2/8, 05 C/D | S column; `--e2e-force-offline`; deny permission once |
| G3 Destructive / irreversible actions confirm and name the object | 01 §6.1-3, 03 | `.confirmationDialog` / `.alert` with destructive role |
| G4 VoiceOver completes the screen's task; every control labelled | 01 §6.1-4 (iOS only), ★31 | VoiceOver pass notes (5–10 lines) or Accessibility Inspector audit |
| G5 Status not by colour alone; contrast 4.5:1 / 3:1 | 01 §6.1-5/6, #11, #32 | grayscale screenshot + Increase Contrast |
| G6 AX5 and xSmall: no clipping/overlap of the task | 01 §6.1-6, ★13 | `xcrun simctl ui <udid> content_size accessibility-extra-extra-extra-large` |
| G7 Permissions at first use with a specific purpose string; denial has a path | 01 §6.1-7, §3.19 | fresh install; deny; Settings path |
| G8 Native structure ★: system nav/back (★1), sheet close at leading + Done at confirmation (★2), one modal at a time (★3), system TabView (★4), no custom look-alikes (★7) | NATIVE-RULES §4 | U column; `check_native_rules.py` for the touched files |
| G9 Glass/colour/type ★: no glass in content (★8), no hard-coded colours (★10), no `.system(size:)` (★12) | NATIVE-RULES §4 | code check (`check_native_rules.py`) — code reviewers, not the simulator tester |
| G10 Hit targets ★17: `Button`/`NavigationLink`/`Menu`, ≥ 44×44 pt, press state | ★17 | snapshot_ui frame sizes |
| G11 Copy ★24: no explanatory paragraphs, no 原型/演示/模拟/engineering words | ★24, 02 §3 | read every string in zh + en |
| G12 No sample / hard-coded data in a live signed-in flow; Debug talks to TEST only | matrix row 32, QA-001 | compare with TEST API response |

### 6.2 Step 2 — points (100 = 5 × 20, deduction only)

Doc 06 rules unchanged: start every dimension at 20; deduct only for findings that survive adversarial verification (a second look, a second run, or a second agent); **P0 −8, P1 −3, P2 −1**; one finding deducts once from its most relevant dimension; a dimension stops at 0; every deduction cites a screenshot or file:line **and** the rule it breaks (NATIVE-RULES item number, HIG page, or doc 01 P-criterion). "Doesn't feel polished" without a rule is not scored.

| Dimension (20) | What it absorbs | Rules cited |
|---|---|---|
| D1 Navigation & structure | doc 01 P01–P03 (value, wayfinding, closed loop); doc 06 D1 | NATIVE-RULES #1–#7, #23; §3.1, §3.3 |
| D2 Layout & type | doc 01 P09; doc 06 D2 | #12–#16; §3.4, §3.5, §3.7 |
| D3 Accessibility & colour | doc 01 P10–P14; doc 06 D3 | #8–#11, #31–#33; §3.6, §3.22 |
| D4 Interaction, feedback & trust | doc 01 P04, P06, P07, P15, P17, P18; doc 06 D4 | #17–#22, #25, #27–#30; §3.9, §3.12, §3.19, §3.20 |
| D5 States & copy completeness | doc 01 P05; doc 06 D5; doc 02 §3 four states + four write states | #20, #24–#26; §3.10 |

Doc 01's "performance" (P16) is not a per-screen point dimension: it is measured per flow on a real device (P column of the matrix) and reported separately. Doc 01's "meaningful innovation" (5 pts) is dropped from the per-screen score; it belongs to the owner's product review, not QA.

### 6.3 Step 3 — verdict per screen

| Result | Verdict |
|---|---|
| Any gate failed | **No-Go** (list the gate) |
| All gates pass, ≥ 95, 0 P0, 0 P1 | **Ship** (doc 06 stop line) |
| All gates pass, 80–94 | **Ship with fixes** (P2 list goes to a lane) |
| All gates pass, < 80 | **Rework** |

Evidence per scored screen (NATIVE-RULES §4, scaled for QA): the side's fixed scheme (player dark / merchant light, OD #12) × zh + en at default size (2 shots) + 1 shot with the simulator in the other appearance, AX5 zh, xSmall en, VoiceOver notes, and for H/C screens Increase Contrast + Reduce Transparency + Reduce Motion. The matrix columns map: U ⇐ D1/D2/G8/G10, A ⇐ D3/G4–G6, S ⇐ D5/G2, C ⇐ G11/G12, L ⇐ zh/en shots.

Who scores: the simulator tester scores D1–D5 and G1–G8, G10–G12 from the running app; code reviewers run `check_native_rules.py` for G9. A second agent re-checks every P0/P1 deduction before it counts (adversarial verification).

## 7. Open questions for the owner

Only where the docs and current decisions conflict, or where the current state cannot be told from code and docs. Each has a recommended answer.

**Status 12-19: all answered** in `00-决策/OWNER-DECISIONS-1219.md` (#1–#16, same numbering; see §8). The Recommendation column below is the pre-decision text — where it differs (Q11, Q12, Q16), the decision wins.

| # | Question | Why it is open | Recommendation |
|---|---|---|---|
| Q1 | Is **activity detail / activity sign-up** (team-mode activities, official events) in iOS v1? | L11Checkout shows "暂时无法…" in the live app; the team fixture and official free check-in (*35问 F21-4, 09-15*) both need it | **Yes**: make activity detail + ¥0 sign-up live (no paid checkout). Without it P10, P11, P18 and matrix row 10 cannot pass |
| Q2 | Is **free explore play** (card pack, 到店三步, shop perks) in iOS v1? | Live `fe-play`/`free-explore` redirect to order-list; refs specify a full App page (*自由探索游玩页_App同步, 09-09*); no purchase on iOS | Yes for tickets bought in the mini-program (play + redeem in the app, no buy button); otherwise hide the free-explore entry and mark P25–P27 out of scope |
| Q3 | Are **merchant / coop pages** in iOS v1? | Release hides them (`PlayerLaunch`), Debug shows them; docs 14/15 describe full merchant flows | v1 = player + club only; merchant tested in Debug as non-blocking. 成为商家 on Release should open an intro that sends merchants to the mini-program (fixes QA-041) |
| Q4 | Paid orders bought in the mini-program: can players **request refunds in the app**? | No purchase on iOS v1; refund rules exist (*35问 #1, #7*); doc 07 has 双人票/四人票 checks | Show paid orders read-only plus 申请退款 following the 24 h rule; skip doc 07 multi-ticket purchase checks until purchase ships |
| Q5 | What does **提现 / payout** show on iOS? | `ReleaseCommerce` closes payout; *收款模型 09-15* §0 says every 提现 shows the counterpart's WeChat ID (offline settlement) | Show amounts + the WeChat-ID popup (copy/return), no money movement; no bank form |
| Q6 | Is **story/chapter audio and voice guidance** allowed under "no UI sounds"? | Refs have chapter audio, voice guides, voice replies; *模组化规划 09-16* wants route audio **auto-play** | Allowed as user-started media playback (NATIVE-RULES §3.9 `native-ok: media playback`); **no auto-play** |
| Q7 | Do **monthly recap / anniversary / impact-month** count as the dropped year-end review? | Pages exist (L04 tools, L01 impact-month); year review and recap video were dropped | Keep monthly recap and impact-month (not year review); hide anniversary unless you want it |
| Q8 | **Video bounty** (L16, reachable from 我) — keep? | Creator-adjacent; creators were dropped (*35问 #31* also: no creator growth) | Hide in v1 |
| Q9 | Play rules: does a **wrong answer ever pass**; what happens when a **predict** times out? | *节点玩法模板 09-09*: wrong never passes; *自由探索九个玩法 09-06*: estimate/price-streak always pass, predict timeout once "all bettors win" and once "void" | Use the later 09-09 rule (wrong never passes) and **void without reward** on timeout; backend to match |
| Q10 | **Nearby games (组局)** design: list + create button + group chat (*09-05*) or map-only (*漫游四模式 09-09*)? | Conflicting refs | Map-only per 09-09; join = group chat (no payment) |
| Q11 | **Minors**: is the under-18 hard block enough, or is a guardian flow needed? | No guardian flow in code; QA-010 (decline not remembered) open | Hard block in v1, remember the decline for the install; no guardian flow |
| Q12 | **Theme**: app follows system appearance (NATIVE-RULES §3.6) vs "player always dark, merchant always light" (*App对齐小程序_总规划 09-14* D10); Settings still has a 外观 switch | Two binding-looking rules | NATIVE-RULES wins: follow system, remove the in-app 外观 switch (game looks stay as content themes) |
| Q13 | **Production shelf**: doc 12 says production home sells empty check-in topics 990052–990056 at ¥19.90 | QA may not touch production | You (or the backend lane) hide them on production; QA verifies only on TEST |
| Q14 | **TEST accounts**: can we get a clean player, a second player, and the club-owner (9003) phone? | 9004 is a club admin; 13900000002 is a merchant; no owner login → 14 club features untestable | Yes: add N1–N3 to `qa-fixtures.env` |
| Q15 | **Community read on TEST** (row 6, `notConfigured`) | Already in UNBLOCK-PLAN; still blocks P35 | Admit community read for TEST/Debug now |
| Q16 | **Publishing in the app** (publish topic/activity, node template editor) after creators were dropped — who publishes on iOS? | L18 publish screens and template editor exist; *35问 #31* and the creator drop remove player authoring | Clubs and merchants publish in the mini-program for v1; iOS keeps game import (12-17) and AR model import (row 26) only |

## 8. Answers to Q1–Q16

The owner answered Q1–Q16 on 12-19 in `QA/OWNER-DECISIONS-1219.md` (#1–#16, same numbering). Three answers differ from the recommendation above:

- **#11:** keep the guardian authorisation flow, and treat unknown age as not adult (see Q22).
- **#12:** appearance is fixed by role, not by the system (player dark, merchant light).
- **#16:** clubs publish topics and templates in the app, and both game import and AR model import are required.

## 9. Additions from the full vault (12-19)

The rows above came from the 18-file audit pack and parts of the 51-file curated set. On 12-19 all **1,086** vault files in `refs/obsidian-all-docs/` were indexed and graded. The index is `refs/REF-INDEX.md` (A 78 · B 226 · C 540 · D 242). This section adds **94 rows, V01–V94**, for feature families that §3 was missing or only covered thinly. §3 had **0** rows for 主题世界.

How to read the rows:
- Columns follow §3. The assertion codes are from §2.5.
- *Native has it?* was checked read-only against `~/chein-int-qa` at `a0569f154`.
  - **absent**: no live code.
  - **preview-only**: the page or kit exists but is not live.
  - **partial**: some of it is built or wired.
  - **yes**: present and live.
  - **unknown**: needs TEST data or a run to tell.
  - Hits only in `App/*` are the legacy target, retired 12-16/12-17. They count as absent unless the row says the view is reachable from the live `play-session`.
- Source paths are relative to `refs/obsidian-all-docs/`:
  - `修/` = `城瘾/小程序/修复交接材料/`
  - `DZ/` = `城瘾/文档整理_20260711/`. That folder date is **not** the doc date.
- Rule order when docs disagree:
  1. OWNER-DECISIONS-1219 (cited "OD #n")
  2. the 09-17 owner decisions (`修/拍板实施_0917/第二轮拍板40条_实施清单.md`, cited "0917 #n")
  3. later dated docs
  4. earlier docs

  Open conflicts are listed in §9.14 as Q17–Q36.

### 9.0 Family summary

| Family (source, date) | Rows | Native app today | Where |
|---|---|---|---|
| 主题世界 near-term items: story fields, in-world arrival, theme outcome and fallback text, clue locks, runtime contract (*模板游戏融入主题 / 施工方案, 09-09*) | V01–V05 | partial (story/lock fields mapped). Absent: fallback text, clue/Echo, node audio | SIM-L |
| 主题世界 World Home / Journal / Chronicle (*产品与系统分析 + 施工方案, 09-09*) | V06 | **absent** (no `/api/worlds` client; `L19ThemePicker` only picks a visual look) | scope Q17 |
| 主题商业网络, player side (*核查报告 + 施工方案, 09-09*) | V07 | **absent**; v1 test = no commerce terms and no buy button | SIM-L |
| VEX 插件库 plays → node templates (*通用模组库*) | V08 | partial (kits preview-only; staff-confirm path redirects live) | SIM-L + DEV |
| 通用故事游戏: 建档, D20, 精力/幸运, 序章, authoring (*09-21*) | V20–V23 | **absent live** (D20 kit preview-only; L18 editor partial) | SIM-L |
| Advanced play runtime, city-orienteering runtime, character card (*08-22, 10-22*) | V26, V31, V32 | **absent live** (Core + legacy App only); character page partial | SIM-L + DEV |
| Generic gameplay (10-08…10-10), 极寒最后的灯光 (10-04), theme attributes (09-21), 现场感 kits (09-22), 预制人生 (09-17/18) | V73–V87 | mostly partial, in legacy `App/*` views; live reach unverified | SIM-L (+DEV) |
| 物品拍照生成3D object cards (*09-22*) | V24, V25 | capture/reveal **absent live**; album **yes** (`L05Journey/AlbumObjects.swift`) | DEV + SIM-L |
| 双玩法全链路验收, player/leader side (*09-30…10-04*) | V60–V72, V88, V89 | partial; director desk **preview-only**; hard-coded team code | SIM-L (+DEV) |
| 真钱真机验收 in iOS v1 form + cross-surface loop (*09-16; 06-02*) | V41, V90 | partial / yes (app side) | SIM-L + DEV + MP |
| Coupons, marketing opt-in, game-code coupon, invoices (*0917; 10-22*) | V56, V57, V59, V34 | yes, plus 1 copy finding (V56) | SIM-L |
| 合作个人核销 (club 团码) + club↔merchant invites + host/staff edge cases + role gates | V42, V43, V48, V49, V93 | yes / partial | SIM-L + DEV |
| 人的意外场景 H001–H065 | V35–V38, V45–V47, V50 | partial | SIM-L |
| Roam memory, footprint share, cross-device resume, no-failure check-in, official-event missions, stamp minting | V27, V52–V54, V91, V92 | partial. **V91 risk:** hard-coded festival card with local 去完成 | SIM-L + DEV |
| 真机走查 10-26…11-06 owner items | V11–V17 | partial | SIM-L |
| IM extras, AI label, leaderboard rule, unread badge, stranger-DM gate, minors, follow lists, sign-out | V18, V19, V28–V30, V33, V51, V58 | mixed. Stranger-DM gate and guardian flow **absent** | SIM-L |
| 弹窗合同验收, failure-as-empty sweep, machine-review photo | V44, V94, V55 | partial | SIM-L + CLOUD-G |
| 全产品问题_现码验收总表 / 51组 / 132-page sweep / 有数据态 walkthrough | V39, V40, V09, V10 | method rows | SIM-L + CLOUD-G |

Native status over the 94 rows: yes 14 · partial 54 · preview-only 3 · absent 10 · unknown 9 · method 4.

### 9.0.1 Code findings from the vault pass

These came out while checking the code. They go to lanes, not to the owner.

1. **Live play completes only arrive/answer/scan.** Any other task type dead-ends with "这一站的玩法要在现场按提示完成" (`CheinUI/Sources/L19Games/L19LivePlayGate.swift:87`). This affects P21/§3.5, P26 and V20–V26, V73–V87. See Q18.
2. **Hard-coded festival card on the roam map.** `L03RoamLive/RoamSessionView.swift:403-420` + `L03Model.swift:521` draw a hard-coded "外滩夜行节 · 集体进度 68%" card, and its 去完成 marks tasks done on the device. Rule X/R. It must go before official events ship (OD #1).
3. **Hard-coded team code.** `L10Teams/Support.swift:1664` (12-19 re-check: now line 1682, preview branches only; live shows the server `inviteCode`) sets `teamCode = "TEAM-7K3Q-9M"`, used by `TeamCreateView.swift:257/264/344`. Rule X; check whether it reaches the live team page.
4. **Director desk wiring contradicts its own test.** `club-director` is asserted not live (`CheinUI/Tests/L09ClubOfficeTests/Contract.swift:46`), yet `L08Clubs/ClubDetail.swift:2352` routes to it. See Q31.
5. **Coupon threshold text survives.** "满 50 元可用" is still in `L13Orders/Copy.swift:493` (used by `L13PublishedCoupons.swift:45`). This is against 0917 #6.
6. **Sample content in data files.** 预制人生 sample content sits in `L17Topics/Data.swift:307` and `L13Orders/Fixtures.swift:253`. The fixed timeline time `L13Copy.dec12_1931` is shown by `OrderDetailView.swift:661`. Run the S03 sample gate against these.
7. **No audio player.** CheinUI has no `AVPlayer`/`AVAudioPlayer`, but OD #6 allows user-started narration. See Q20.
8. **提现 shows the platform support WeChat.** `CheinDesign/CheinComponents.swift:430-442` and `L14Wallet/L14Copy.swift:231` show it, while OD #5 says the counterpart's WeChat. See Q23.

### 9.0.2 New fixtures

These add to §2.2 N1–N10.

- **N11:** a story topic on TEST with 建档 + 序章 + a D20 node + 精力/幸运, and 4 stations / 8 chapters.
- **N12:** an objectCard node, plus an account holding cards in ≥ 2 categories.
- **N13:** a node with an advanced config (timer/random/branch), plus a branching topic with ≥ 2 finished runs.
- **N14:** an orienteering topic with prepare/safety items.
- **N15:** an official event with 1–3 missions, one mission point near the sim GPX, and collective progress on.
- **N16:** two topics sharing one template, with different value-domain names (the 换皮 test).

Rules for destructive tests (V67): never cancel the originals 992240/992105; make per-run copies with `qa-api-fixtures.sh`.
### 9.1 Theme world 主题世界 + theme commerce network 主题商业网络 + VEX mods

Sources: 城瘾/城瘾主题世界_产品与系统分析 / 施工方案与TODO / 模板游戏融入主题_核对与补充方案 (all 2026-09-09); 城瘾/城瘾主题商业网络_产品与系统核查报告 / 施工方案 / TODO (09-09); 城瘾/VEX插件库/通用模组库 (undated). The walkthrough plan had **0** rows for these. V01–V05 apply to the existing L19 runtime whatever the scope answer; V06–V07 need Q17.

| ID | Feature (source file, date) | Entry | Role | Fix | Steps → expected (from the doc) | Anti-fake-green | Where | Native has it? | Plan overlap |
|---|---|---|---|---|---|---|---|---|---|
| V01 | 主题世界 P0.5: node story projection (*模板游戏融入主题 §2.1/改动 A, 09-09*) | 票夹 → play-session (L19) | player | 992001 + a node with `storyText`/`audioUrl`/`unlockAfterNodeId` on TEST | Open a node before arrival → only hook text; after arrival → `storyText`/`storyImg` and `photoRequireDesc` shown; locked node shows lock reason and cannot be acted on; `answerReveal`/`feedbackText` appear only in the answer response | R, X, G — negative control: before arrival/answer no story/answer field visible; compare with `/api/play/nodes` payload; locked node sends no action request | SIM-L | **partial**: `L19GamesData.swift:83` maps `storyText`→`story`, `locked`/`lockReason` exist; node audio absent | P19, P21 |
| V02 | 主题世界 P0.5: at-arrival screen is in-world, not a spec sheet (*模板游戏融入主题 改动 B, 09-09*) | arrived station sheet (`L19LiveStopSheet`) | player | 992001 | After arrival the station shows: who asks (hook/NPC line) → one imperative task line → one action button; 时长/人数/难度/所需材料/编号步骤 not shown in-place (rules folded under 看不懂？) | X — screenshot diff + string search: none of 时长/人数/难度/所需材料 on the arrived sheet | SIM-L | **partial** (stop sheet has task steps; check strings) | P21 |
| V03 | 主题世界 P0.5: theme-specific outcome + fallback copy (*模板游戏融入主题 改动 C, 09-09*; *施工方案 §6.4 error model, 09-09*) | in run | player | node with theme override; closed-shop / bad-code fixture | Wrong answer → theme override copy (not template default); closed shop / damaged QR / GPS drift → FALLBACK path with its own copy, never "网络错误"; error kinds kept apart: retryable network, version conflict, prerequisite unmet, place unavailable, release retired, verify failed, upgrade needed | E, U — each forced error shows a distinct message; `--e2e-force-offline` ≠ "place unavailable" | SIM-L | **absent** for fallback/closed-shop copy; rejected banner only (`L19LivePlay.swift:68`) | P21, P23 |
| V04 | 主题世界 P0.5: clue-gated nodes + Echo (*模板游戏融入主题 改动 D, 09-09*; *产品与系统分析 §5.3, 09-09*) | in run | player | a topic with route-state / `outcomeCode` branch on TEST | Without clue X the dependent node is locked; after node A yields clue X the node opens and its opening line references it; one choice changes the next NPC line / next node | R — kill app + relaunch keeps the consequence (server readback); replaying the same actionId adds no reward | SIM-L | **absent** (no choice/branch/Echo in L19 live; legacy `App/` has route-state code only) | P21 (branch template) |
| V05 | 主题世界 client runtime contract (*施工方案 §6.4 + §9, 09-09*) | in run | player + 2nd account | N2 | Logout / account switch → no previous run state reused; choices, redemptions and timed rewards need online confirm (no optimistic pass); deep link carries only world/deployment/invite ids; cross-device conflict refreshes the authoritative run and never auto-replays an irreversible choice; unknown block / old client → upgrade or fallback message, never blank or fake complete | S, D, U, B | SIM-L (+DEV two devices) | **partial** (play-session is server-driven; no explicit version-conflict UI found) | P19, P23, S05 |
| V06 | 主题世界 World Home / Journal / Chronicle / Debrief (*施工方案 §6.1, G4, 09-09*; *产品与系统分析 §11, 09-09*) | none | player | — | World home answers what is happening / who am I / what can I play today; journal shows clues, trust, next lead; debrief shows consequence before points/badges | — (scope check only) | — | **absent** (no `/api/worlds` client; `L19ThemePicker` is a visual look picker, not a World) | — (Q-V1) |
| V07 | 主题商业网络 player side (*核查报告 §6.2/§0.1 + 施工方案 §6.7, 09-09/09-10*) | topic / play node with a merchant offer | player | — | Player sees role names and story reason, never 佣金/归因/评分/合同 terms; a paused merchant node is replaced by a backup or safe fallback that says what changes; any offer shows price, seller, place, refund rule, digital vs offline; on iOS v1 **no buy CTA** | X, $, G — string scan for 佣金/分润/评分/归因 on player pages; no purchase button | SIM-L | **absent** (no `network-map` / contextual offer client); merchant side stays in MP (OD #3) | P25, P44, M05 |
| V08 | VEX 通用模组库 plays → node templates (*通用模组库, undated*) | in run (merchant node) | player | a merchant node using a staff-judged mod | Mods map to existing templates: 不许看表/反应慢才赢 → stopwatch; 三分钟计步 → walk; 盲盒任务骰子 → dice; 找错图/隐匿主题 → hidden; 价格错觉机 → sort/pricePair; staff-judged mods (闭眼味觉师, 沉默点单) complete only by merchant confirm, never by the player alone | G, D — player cannot self-pass a staff-judged node; one confirm = one record | SIM-L + DEV | **partial**: kits `stopwatch/walk/dice/sort/hidden` in `L20Play/Kits.swift:118-141` (preview); merchant-confirm path is `play-merchant` → redirected live | P21, §3.5 |

### 9.2 Story game, D20, 预制人生, theme attributes, generic gameplay runtime

Sources: 通用故事游戏_施工与验收 (09-21), D20游戏模板 (09-21), 预制人生5kit (09-17/09-18), 主题属性与游戏互相影响 (09-21/22), 现场感三件套kit (09-22), 高级玩法配置系统 (08-22), 通用玩法完整处理落地方案 + 全面缺口与页面归属复核 (10-09), generic-gameplay-ownership-player-audit (10-10), 极寒最后的灯光 (10-04), 实施文档二 F1/F2 (10-22). **Key code fact:** the live run (`L19LivePlay`) completes only arrive/answer/scan (`App/CheinDataL19GamesLive.swift:224`); every other task shows "这一站的玩法要在现场按提示完成" (`L19LivePlayGate.swift:87`) and cannot finish. L20 kits are preview-only (`L20Play/Catalog.swift:57`). This also affects P21/§3.5 → Q18.

| ID | Feature (source file, date) | Entry | Role | Fix | Steps → expected (from the doc) | Anti-fake-green | Where | Native has it? | Plan overlap |
|---|---|---|---|---|---|---|---|---|---|
| V20 | Story game · character profile 建档 (*通用故事游戏_施工与验收, 09-21* §验收 1–2, "原型建档逐题增量") | in run → story station (`play-session`) | player | story topic on TEST with 建档 + 4 stations/8 chapters (new fixture **N11**) | 建档 shows summary → one question per screen with 上一题 → avatar last → single submit; going back keeps earlier choice; required text/choice defaults (text optional, choice required); after submit the chapter text contains the entered name ("你好，小满。"); inline vs fullscreen both return to the same story position; exit + re-enter does not reset progress | R (answers read back after cold relaunch), B (fullscreen close returns to chapter), D (double submit = one record), X (no fixture name), plus: button never overlaps input at AX5 (doc measured input bottom vs button top) | SIM-L | **Absent live** — task falls to `.other` banner; legacy `App/SessionPlayRuntimeView.swift` only | P26 (deepens) |
| V21 | Story game · D20 check, advantage/disadvantage, luck reroll (*通用故事游戏, 09-21*; *实施文档二, 10-22* F2/C-4) | in run → D20 station | player | N11 with a D20 node (DC easy/medium/hard) | roll = 1d20 + template modifier ≥ author DC; advantage/disadvantage roll twice; white check allows one 幸运 reroll, red one; reroll never rewrites a settled result; result breakdown shows skill/modifier; nat 20/nat 1 behaviour follows the topic's `natAuto` (see conflict C-G2-1) | R (roll result from server, not client), D (retry/offline never deducts 幸运 twice), U (lost response → 待提交确认), plus: replaying the same request returns the same roll | SIM-L | **Preview-only** — `L20Play/Kits.swift:1532 D20Kit` (play-kit previewOnly); author side `App/MPGap/AccountPublish/ProjectEditD20Sheet.swift`, `Core/ProjectEditD20Rules.swift` (legacy) | P26 |
| V22 | Story game · 精力/幸运 state, opening chapter 序章, non-location play blocks (*通用故事游戏, 09-21* 开局/非地点玩法 增量) | topic → start run | player | N11 with opening chapter + 1 play block without location | run opens with 序章 (number 0, gold particle numerals) before chapter 1; play blocks inside text start in place without GPS; 精力/幸运 initial values from topic; costs and rerolls deducted only by the server; locked chapter text / hidden state / other players' private answers never appear in responses; finishing all 8 chapters reaches one of 6 endings | R, D, X, plus: inspect `/api/play/...` payloads for locked text (spoiler leak = fail) | SIM-L | **Absent live** (no 精力/幸运 HUD in `L19LivePlay`; `L19PlaySession.swift:543` luck row is the local-game preview) | P19, P26 |
| V23 | Story game authoring on phone (*通用故事游戏, 09-21* §验收 1; OWNER-DECISIONS-1219 #16 clubs publish topics/templates) | 发布 → topic editor (L18 `TemplateEditorScreen`) | club owner | club 7001 + N3 | phone creates/configures/saves/reopens/previews/submits a story topic without code: opening card, chapters, profile, D20, 精力/幸运 toggles; save → reopen shows same blocks with stable keys after reorder; preview starts at 序章 | R (draft read back after relaunch), D (reorder keeps keys), U (save lost → draft kept) | SIM-L | **Partial** — L18 editor has D20 copy (`L18Publish/TemplateEditorScreen.swift`); live save path not confirmed | M13, M14 |
| V26 | Advanced play runtime: timer, weighted draw, branch, leaderboard, multiplayer roles, topic N/M completion (*高级玩法配置系统_系统设计, 08-22*; *第九轮补跑, 09-13* 高级随机与分支) | in run → advanced node | player (+2nd player for roles) | N5 + node with `advanced_config_json` (**N13**) | start → server session; timer 10 s–24 h, timeout = FAILED; draw without replacement, replay returns same draw; branch options only to existing steps, reaches terminal; after advanced part completes, node still needs its base validation (answer/photo/scan/GPS); old version action rejected; topic "complete N of M nodes" finishes when N reached; leaderboard by elapsed/score | R, D (replay = same result), U, G (no eligibility → refused), plus: kill app mid-timer → re-enter shows server remaining time, not restarted | SIM-L | **Absent live** — `Core/PlaySharedPlanAdvancedTransport.swift`, legacy `App/PlayAdvancedView.swift`; live → `.other` | P21 (§3.5 random/branch/countdown) |
| V31 | City orienteering runtime (*实施文档二, 10-22* F1 T-25…T-42) | ticket → orienteering run | player / team | TEST orient topic (**N14**) | prepare → acknowledge safety items → start (no circular dependency); re-enter never restarts clock; out-of-sequence point rejected; photo pending does not pass; changing system time does not change score; score ledger re-computable; one reward per settlement; minors not in night events; SOS available regardless of reputation; appeal a gate event | R, D, T (sim clock change), G, plus: score equals server `_centi` sum | SIM-L + DEV (real walk) | **Absent live** — `Core/OrientSessionService.swift` (prepare/start/abandon) used only by legacy `App/OrientLobbyTeamsView.swift`; L16 `orient-score` page exists | P19–P24 |
| V32 | RPG character card + check breakdown (*实施文档二, 10-22* F2 T01–T05, C-1) | 我 → 成长 → 角色卡 (`character`) | player | N11 | not created → template card; `persistScope=topic` keeps values across runs, `run` resets; check result shows skill value and situational modifiers; DC only easy/medium/hard | R, X, E (no-permission state for topics not joined) | SIM-L | **Partial** — page `L16Growth/CharacterPage.swift` (states incl. 无权查看); no `character` read in `L16GrowthData` live protocol → verify data source | P33 |
| V73 | **Value domains renamed** (HP/Luck/action count/items) shown everywhere by the theme's frozen names; no hard-coded 保温/燃料/寒冬 (GP §2.1, §16 换皮; 10-09) | play HUD, receipts, result card | player | 2 TEST topics with same template, different names | topic A shows 保温储备, topic B 水分储备; error, receipt and card read the same names | X (no literal resource names in code/UI), R | SIM-L | partial — author: `App/NativeConditionAuthorFieldForm.swift` (hpName/luckName); player HUD: `App/PlayHUD.swift`; CheinUI L19 shows fixed "幸运 3" / "8 / 10" in `L19PlaySession.swift:542-543` (local game) | P26 |
| V74 | **Zero-value policy**: block only / zero-challenge (team total across phones restores to N once, free unlimited retries, per-run cap, non-physical alternative offered) / legacy end (GP §2.1 "归零挑战"; F05 10-10) | in run, value hits 0 | player ×2 | TEST topic with zero-challenge | at 0 only open actions allowed (chat, clues, vote); two phones' submissions summed; replay/offline retry not double-counted; failure costs nothing; cap reached → reason; sensor challenge only in this slot | R, D, U | SIM-L (+DEV sensor) | partial — `App/NativeZeroHPAuthorView.swift`, `Core/NativeZeroHPAuthorDraft.swift`, `App/PlayHUD.swift` rescue; player command path per F05 unverified | P26 |
| V75 | Shared-tool economics: pay one of two cost sets, no switch/double charge on replay; trade only when both teams at the node; vote decides ending (fallback ending if none passes); full-bag rewards claim/discard with no unreachable pending (GP §13; GAP A05/A06; 10-09) | in run tools | player teams | TEST multi-team topic | per §13 rows "任选一组费用", "投票决定结局", "满包任务/章/事件/末章", "两队竞争最后一次使用" | R, D, G | SIM-L ×2 | unknown — `vote/投票` strings only | — |
| V76 | Player wiring defects F01–F07 (10-10): check via Advanced action; album completion submit; empty feedback segment doesn't intercept main play; **server time limit only** (none = untimed; re-entry keeps deadline); zero-steps recovery command; vote tool from standalone template; configured pass/fail reply shown | in run | player | TEST template per F-id | each F-id's acceptance in the EN audit "Correction order and acceptance evidence" | R, U, X | SIM-L | unknown per F-id; timed kits `App/PlayKitTimedChallengeView.swift` | P21 |
| V77 | **Theme HP/Luck ↔ game** (TA 09-21/22): first wrong per node free, then `mistakeTier` damage; only `check` + 7 judged actions (QA/sort/match/classify/compare/pricePair/hiddenObject) deduct HP; scan/note/profile never write `sys.passed`; photoCheck never deducts | in run | player | TEST topic with tiers | answer wrong twice at one node → HP −0 then −tier; diceRoll/coin/timed kits never change HP; next stop advantage when `sys.passed=1` | R, X | SIM-L | partial — author `App/NativeConditionAuthorFieldForm.swift` (`sys.passed`, `mistakeTier`) | P21, P26 (owner #9) |
| V78 | **Generic backpack**: badges (collect only) vs items (use one, negative effect confirms), capacity "已用/容量", discard = delete (no re-claim loop), auto-wear once/persistent, double-tap and two devices use last item once (JH §3–4; B/G/U groups, 10-04) | in run → 背包 | player | TEST topic with backpack | full bag → prompt, not overwrite; client cannot change +N; consumed item not shown as held | R, D, U, X | SIM-L | partial — `App/PlayThemeBackpackView.swift` (via `App/PlayInPlayTools.swift:558`); CheinUI L19 backpack is the local game only | conflict C1 |
| V79 | **Replay + history isolation**: 继续本局 / 查看结果 / 再玩一次 → new run resets values, inventory, nodes, dice; old result cards viewable; history card never re-rewards (JH §6, R01–R07) | finish → 再玩一次 | player | finished TEST run | new run starts clean; prior badges in collection but not counted for this run's ending | R, X | SIM-L | partial — `L19Games/L19PlaySession.swift:696` 再玩一次 (local game); live path unknown | P24, P30 |
| V80 | **Generic ending**: normal, goal-not-met, failed midway, quit each give a fixed server result; repeat end returns the same; author edits / rotation don't change old results (JH §7, E01–E06) | run end | player | TEST topic with endings | 4 ending kinds; failure not shown as success | R, D | SIM-L | partial — `L19Games/L19FinishRecord.swift` (`endingQuote`) | P24 |
| V81 | **Generic result card**: screen and saved image read the same server result; badge count = real; failure card says "结束时"; share excludes home location/private data; render failure retry keeps text result (JH §8, C01–C07) | finish → 结果卡 → 保存/分享 | player | finished TEST run (success + failure) | as listed | R, X, P (Photos) | SIM-L + DEV | partial — `L19FinishRecord.swift` (XP, medal, stamps) + `App/CheinDataL19FinishLive.swift` | P24, P47 |
| V82 | Theme events / auto broadcast for single player (JH §4.6, T01–T06): server-triggered once per run; replays/redelivery don't re-grant; event log visible in run | in run | player | TEST topic with event | event fires at condition; reopen shows same; manual broadcast permission not opened to players | R, D | SIM-L | partial — broadcast strings in L20/L19 | — |
| V83 | **现场感 kits**: photoCheck framing overlay (`frameUrl`), compass heading (no permission prompt), shout (mic permission, calibration, alternative) (KIT3, merged 09-22) | node with each kit | player | TEST templates | compass passes within heading tolerance standing still; shout passes over calibrated threshold; mic denied → path to Settings + alternative; frame overlay misaligned → fail, retry | R, P, U | DEV (sensors, mic, camera); SIM-L for denial paths | **yes (partial)** — `App/PlayKitSensorChallengeView.swift`, `L20Play/Kits.swift` compass, editor `L18Publish/TemplateEditorScreen.swift` | P21 (§3.5 add rows) |
| V84 | **预制人生 kits + editor features**: profile 建档 (4 questions + avatar), note 留言 (read others' notes, like, no score), typeIn timed typing, photoCheck judged by server vision model, story variable `{名字}`, dream block, end-of-stop branch map; embed vs full-screen per kit (PL 09-17/18) | story topic run | player | TEST 预制人生 topic (four-stop trial) | answers judged on server; note visible to next player; branch map shows taken/untaken paths, red-check nodes "？？？" | R, X (no seeded sample notes) | SIM-L (+DEV camera) | partial — `App/ChapterStoryView.swift` (story vars), L20 note kit, L18 profile editor; **X risk**: 预制人生 sample content in `L17Topics/Data.swift:307`, `L13Orders/Fixtures.swift:253` | P26 |
| V85 | Story shell: ticket opens straight into story; radar toggles story ↔ map in one session (PL 09-20) vs **09-22 ruling: city orienteering opens as a card pack, no 开始主题/出发前/GO screen, no map, no bottom tool row** (PLAY22) | 票夹 → 开始游戏 | player | 992001 | per owner answer to conflict C3 | B, X | SIM-L | partial — L20 card pack; L19 story | P19 |
| V86 | Chapter completion rules: ALL / any N / mutually exclusive / extra tasks advance only when met; correct after reordering/copy (GAP A08; GP §13) | in run | player | TEST topic with ANY_N | unmet → reason; met → next chapter; reopen persists | R | SIM-L | unknown | P19, P21 |
| V87 | 伏笔 / 思维阁 thoughts: obtain → fulfilled by real walking distance (server-side steps; client step count rejected), reopen keeps; obtained twice refused (68L STORY01/04; 10-04 log "伏笔真实配置…客户端步数拒信通过") | in run | player ×2 | TEST topic with 伏笔 | obtain once, fulfil after distance, cross-run isolated | R, D | SIM-L + DEV (motion) | partial — `App/ChapterStoryView.swift`, `App/PlayInPlayTools.swift` mention 伏笔 | P26 |

### 9.3 Object photo → 3D card 物品拍照生成3D

Source: 城瘾/小程序/物品拍照生成3D_施工与验收 (09-22) v4 §3, §7.2.

| ID | Feature (source file, date) | Entry | Role | Fix | Steps → expected (from the doc) | Anti-fake-green | Where | Native has it? | Plan overlap |
|---|---|---|---|---|---|---|---|---|---|
| V24 | Object card capture → cutout reveal (*物品拍照生成3D, 09-22* v4 §3.1–3.2, §7.2) | in run → objectCard station (photoCheck mode=CARD) | player | TEST topic with objectCard node (**N12**); 5 real objects: black / reflective / transparent / busy background / plain | in-page camera: corner frame, "把物品放进框里", hints 居中·光线·清晰, big shutter, album left, close right; camera unavailable → system picker; after approval: 处理中 → background dissolves to particles → object floats → name (AI, ≤12 chars) + category (8 fixed) + 地点 (station) → "已收进藏品册"; "3D 生成中" when queued; cutout fails → photo card, no error popup; Reduce Motion → no particles; shutter→float time ≤ review time + 4 s | R (card in album after relaunch), P (camera purpose string, deny path), X (name not fixture), plus: failure tiers really degrade (turn off network after approval → photo card, not spinner forever) | DEV (sim cannot reach play page per doc §7.2; sim only for album) | **Absent live** — `Core/PlayObjectCardReceipt.swift` + legacy `App/PlayObjectCardRevealView.swift`, `App/NativeR2/Games/CameraKits.swift`; L19 live task → `.other` | P21 (qaShot), P32 |
| V25 | Object album 藏品册 (*物品拍照生成3D, 09-22* §3.3) | `p3-object-cards` (漫游护照 → 收藏册 → 藏品) | player | account with ≥ 3 cards in 2 categories (N12) | category filter lists only categories that have cards; pile = latest 40 dropped, rest in grid; tap → half sheet: turntable (READY, drag to rotate, no white flash) / cutout sticker with "3D 生成中" / photo card; rename persists; empty, filtered-empty, error, signed-out states | R (rename after relaunch), E (error ≠ empty; `cat-failed`), X, plus: Reduce Motion → static pile | SIM-L (+DEV for turntable smoothness) | **Yes** — `CheinUI/Sources/L05Journey/AlbumObjects.swift`, live `App/CheinDataL05JourneyLive.swift:169` | P32 (object cards rename) |

### 9.4 Dual-play full-chain acceptance 双玩法全链路验收 (09-30 … 10-04) — player / club-leader side

Sources: 双玩法修复与全链路验收落地清单 (09-30), 全链路验收交接 + 剩余70项 (10-02), 指定27项完成审计 + 续修交接 + 下一轮待测清单_68项 (10-03), 剩余68项逐项接续 + 自由探索实测与交接 (10-04), 自由探索_扫码_身份_伏笔_环境续测 (10-03), 小程序上线合并盘点 (10-20/21), 35问 (09-15). Merchant-side ledger items (FREE01–10, UI01–03, EXIT05/06, REL*) stay in the mini-program (OD #3) and are not added.

| ID | Feature (source file, date) | Entry | Role | Fix | Steps → expected (from the doc) | Anti-fake-green | Where | Native has it? | Plan overlap |
|---|---|---|---|---|---|---|---|---|---|
| V60 | Order shows **完成 at the first legal scan**, not at finish; play continues (0930 §2 "订单完成"; 68L SCAN01, 10-03) | 票夹 → ticket → play; 我的订单 → order detail (L13) | player | 992240 + N5 scan code | first successful scan → order list, detail, 参与页, 票夹 and 完成 filter all show completed; first-scan time persisted; remaining nodes still playable; other unused orders unchanged; refund eligibility still from server `refundInfo` | R (relaunch readback of `firstSuccessfulScanAt`), X (timeline time not a fixture — `L13Copy.dec12_1931` appears in `OrderDetailView.swift:661`) | SIM-L + DEV | partial — `L13Orders/OrderDetailView.swift:639` "首次扫码成功" step bound to `redeemedAt` | P13, P22, P24 |
| V61 | Opening the scanner, GPS arrival, cancel or bad code **never** count as first scan (68L SCAN05; 0930 §2) | in run → 扫码 | player | 992240 | open scan + cancel; grant GPS + enter geofence; scan bad code → reopen order each time: no completed mark; then a legal scan → completed | R (order unchanged after each negative step), G | SIM-L (+DEV GPS) | partial — scanner exists (P22); no test asserts the negative | P20, P22 |
| V62 | Wrong shop / no ticket / someone else's ticket / expired / cancelled / paused / used code rejected with no state change (68L SCAN02, SCAN03) | in run → 扫码; 扫一扫 | player | N5, ended 992031 | each case → server refusal with an actionable next step; order, route progress, rewards, stock unchanged; free-explore not forced into route order | R (before/after readback), G (server, not hidden button), E | SIM-L + DEV | partial — P22 covers wrong code only | P22, P51 |
| V63 | **Club-led topic: merchant scanning a player ticket is refused → "请扫领队出示的团码"; leader's 团码 redeems once** (0930 重要流程, 10-01) | team / 我的队伍 → 团码; club ⋯ → 团码 | player + club leader | N2, N4 | leader shows team QR → redeem once; repeat → "已核销"; player ticket at merchant → refused with leader hint | R, D, X (code must come from server) | SIM-L + DEV (camera) | partial / **X risk** — `L10Teams/Support.swift:1664 static let teamCode = "TEAM-7K3Q-9M"` used by `TeamCreateView.swift:257/264/344`; live path `App/SessionTeamCreateView` | P18, C10 |
| V64 | **Director desk run control**: prepare → start (no story roles for ordinary route) → all/team broadcast → pause/resume a station → show/hide leaderboard → end → recap/export (68L ROUTE02–ROUTE08; 0930 §重要流程) | 俱乐部 → 管理 → 导演台 (`club-director`) | club owner/admin of the session | N3, N4 | start only when stations ready, else explain what is missing; broadcast counts/recipients correct, repeat sends once, partial failure shown; pause keeps progress, other sessions unaffected; leaderboard toggle offered when the command is allowed (doc found `canToggleLeaderboard=false` bug); after end no progress writes; recap = SQL | R, G, D, U | SIM-L | **preview-only** — `L09ClubOffice/DirectorParts.swift` has broadcast/pauseStation/hide-show board, but `CheinUI/Tests/L09ClubOfficeTests/Contract.swift:46` asserts `club-director` is not live while `L08Clubs/ClubDetail.swift:2352` routes to it | C14 (expand) |
| V65 | Two-player team progress + leaderboard readback (68L ROLE03, ROUTE05; 0930 10-01: A 2/2, B 1/2 equal to SQL) | team → 进度 / 排行 | player ×2 + leader | N2, N4 | two real players in one team; each reads same board; team progress equals server; leader projection matches | R (2nd account readback), S | SIM-L ×2 sims | partial — L20 leaderboard copy; team live via `App/CheinDataL10TeamsLive.swift` | P18, P24 |
| V66 | Member leaves / absent / leader handover / team dissolve (68L EXIT09, ROUTE09) | 我的队伍 | player ×2 | N2, N4 | no run left without a responsible leader; roles re-read at once; paid / scanned / redeemed tickets handled per rule; player knows whom to contact | R, G, S | SIM-L | partial — L10 leave/dissolve UI | P18 |
| V67 | **¥0 unredeemed ticket exits directly** (no manual-refund wait), seat released, ticket unusable after; check cash **and points** (68L EXIT01; 0930 §2 玩家退出) | 订单 → 取消/退出 | player | QA_REG 992240 (copy, never the original) | cancel ¥0 ticket → confirm names the ticket → done without 人工退款 state; ticket gone from 票夹; points-paid ticket not treated as free | R, D, $ (`¥0.00`; points shown), U | SIM-L | partial — L13 RefundView/cancel | P12, P14 |
| V68 | Free explore **any order, any count** (not fixed 4 shops / 4 chapters); progress and perk recorded once; **claim ≠ redeem** (68L FREE11–13; 10-04 log "一店两章/一店一章"; 自由探索实测 10-04) | 票夹 → free-explore pass | player | N6, N7 | play chapter 2 before 1; pass shows "2章·1家"; perk claim then merchant redeem are two facts; repeat claim/scan/redeem refused; reopen shows same | R, D, X (no fixed 6-grid of 4) | SIM-L + DEV | partial — `L20Play` card pack (`Models.swift` 卡包); live `fe-play` redirects to order-list (plan §1.3; owner decision #2 makes it live) | P25 |
| V69 | Required merchant exits → **new sign-ups stop**, held tickets stay valid; optional exit does not stop sale (68L EXIT03, EXIT04) | topic detail / 立即报名 | player | TEST topic with exited supplier | stale detail page and new entry both refuse sign-up with reason; existing ticket still in 票夹 | R, G (server refusal, not hidden button), E | SIM-L | unknown — needs TEST data | P12 |
| V70 | Reschedule / closure / weather / unplayable on site → player learns where, whom, when (68L EXIT10; 35问 R9-38 "联系平台，人工退款") | order detail / notification | player | TEST cancelled session | notice + new time or contact-platform path; no automatic per-station refund | R, B, T | SIM-L | unknown | P14, P39 |
| V71 | Slow / failed / late responses: qualification 10 s timeout, 401/500, lost submit, **late reply from the previous account after a switch**; error page keeps retry, never bounces home after 2 s, 403 ≠ "missing director" (68L FAULT03, ROLE04, UI05) | sign-up, ticket, play submit, director | player / leader | `--e2e-force-offline`, account switch | retry after reopen yields one order / one deduction; switched account never shows the old account's writable data | U, D, S, E | SIM-L | partial — S02/S05 exist; late-reply case not covered | S02, S05, P23 |
| V72 | Dates and counts: China date/weekday across days (no "Los Angeles one day short"); total stops vs recruited-effective stops shown separately (68L UI04) | topic detail, ticket, order, director | all | sim TZ = PST and Asia/Shanghai | same date/weekday under both TZs; "总N / 已招M" not forced equal | T, X | SIM-L | partial | T assertion (all) |
| V88 | Release-blocker regressions found 10-21 (MG): order cancel confirm after leaving the page must not send; IM send-unknown checks receipt by `client_message_id` before retry; route turned private invalidates cached cards; roam end with unconfirmed cells resumes upload under the original session; badge not shown while delivery is DUE | 订单 / 消息 / 漫游 end | player | 992105, DM, GPX | each case: no stray request, one message, private route hidden, cells uploaded, badge only after delivery | U, D, R, X | SIM-L | partial — `Core/OrdinaryIMSendReceipt.swift` (client_message_id); others unknown | P14, P37, P28, P32 |
| V89 | Edit after sale: text/images/audio editable, **time and place locked**; delisted route invisible to public incl. buyers' public detail (35问 #15, #20, 09-15) | club → 发布/编辑 topic (owner #16 clubs publish) | club owner | N4 topic with sales | time/place fields disabled with reason; delist → deep link shows 链接已失效 | G, R, B | SIM-L | unknown — L18Publish | M13, P48 |

### 9.5 Real-money / device, orders, coupons, cross-surface loop 真钱真机验收

Sources: 修复交接材料/worktree收口_0915/真钱真机验收清单_5条 (09-16), 拍板实施_0917 (coupon, consent, game-code rules), 路线图与测试计划 §C4 (06-02, adapted), 实施文档二 F7 (10-22). iOS v1 sells nothing (OD #1/#2/#4): money items are asserted as **not offered** plus read-only paid orders and the refund request.

| ID | Feature (source file, date) | Entry | Role | Fix | Steps → expected (from the doc) | Anti-fake-green | Where | Native has it? | Plan overlap |
|---|---|---|---|---|---|---|---|---|---|
| V41 | **Real-money / device acceptance, iOS v1 form** (`修/worktree收口_0915/真钱真机验收清单_5条.md`, 09-16, CR-318/320/322) | topic detail, pass market, activity detail, `order-detail`, `refund`, 扫一扫 | player | an order paid in the mini-program on TEST (N6-like), a ticket inside / outside the −24 h window, a verified ticket | (1) No buy/pay CTA on any page (topic, activity, pass, free-explore) — OD #1/#2/#4. (2) Paid order from MP shows exact amount, 报名号, refund deadline. (3) 申请退款 before meetup −24 h → "已受理/退款处理中"; status reaches 已退款 only after the reconcile job (doc: wait 30–45 min, never assert on the first screen); after −24 h → refund offered no longer, reason shown; verified ticket → "已核销报名不可退款". (4) Scan a non-城瘾 QR → "二维码格式错误"-class rejection, never success. (5) Roam far from POI → "离得有点远/还差 X 米", no write | $ exact string vs API; R (cold relaunch readback, refund status from server, not local); G (verified ticket blocked); U (offline submit → pending); negative control: foreign QR must fail | SIM-L (1–3) + DEV (4–5 camera/GPS) | Partial: refund block `CheinUI/Sources/L13Orders/OrderDetailView.swift:268-280`, route `refund` (`CheinRoute.swift:54,137`); purchase gate `Core/ReleaseCommerce.swift` | P12, P14, P22, P28, P44 |
| V90 | Cross-surface closed loop: app player ↔ mini-program merchant (*路线图与测试计划.md* §C4, 2026-06-02, adapted to OWNER-DECISIONS #1/#3/#4) | 票夹 / 订单 in app; merchant scan in the mini-program | player (app) + merchant (MP DevTools or a phone running the MP) | N4 or 992240, N7 (TEST merchant with a redeemable ticket) | 1) player signs up ¥0 in the app → ticket in 票夹; 2) merchant redeems that ticket in the MP; 3) relaunch the app cold → ticket shows 已核销/used with the MP redemption time, dynamic code no longer offered; 4) for a paid MP order: 申请退款 within the 24 h rule → status changes in the app **and** the MP order list. Any broken step = No-Go (doc: "任一步断 = 不能上线") | R (readback on both surfaces after relaunch), D (second scan by the merchant returns the original record and the app still shows one redemption), T (redemption time in Asia/Shanghai) | SIM-L + MP (WeChat DevTools / device) | Yes on the app side (L13 orders, L14 wallet ticket detail); the merchant side is MP-only by decision #3 | P13, P14, M06 (merchant scan is now an MP step, not an app step) |
| V56 | **Coupon display rules** (0917 #6–#8; `修/拍板实施_0917/券_删门槛停发婉拒日期.md`, 09-16) | 我 → 优惠券; reward previews | player | TEST coupons incl. stopped/expired | No "满 X 可用" threshold text anywhere; validity shown to the **day**; a coupon the merchant stopped issuing is not shown as obtainable; expired coupons show 已失效 under 全部 | X, T | SIM-L | Finding: threshold copy still in native sample `CheinUI/Sources/L13Orders/Copy.swift:493` used by `L13PublishedCoupons.swift:45` (merchant sample; check player coupon detail too) | P15, M12 |
| V57 | **Opt-in to a merchant's messages after order/redemption** (0917 #40; `修/拍板实施_0917/营销同意入口.md`, 09-17) | order detail (权益已核销), settings → 营销消息 | player with an order from an active merchant | 992105 or N6 | Optional row, **default unchecked**; ticking saves via the consent endpoint; failure shows inline reason + 重试 reusing the same requestId; once consented the row disappears for that merchant; unsubscribe in settings; no row when no eligible merchant | R, D (retry = one record), G (403 for a merchant with no paid relation) | SIM-L | Yes: `CheinUI/Sources/L13Orders/Session.swift:67,112,315` (`L13Consent`), `CheinUI/Sources/L15Account/MarketingScreen.swift` | P41/P42 (new) |
| V59 | **Game-code coupon goes to the scanning player** (0917 #6; `第二轮拍板_俱乐部统计撤销冲回验票券.md`, 09-17) | in run → 扫码 merchant's one-time game code | player | N5/N7 game code | Player scans the merchant's one-time code via `/api/play/checkin` → coupon lands in the **player's** wallet (not the merchant's); replay of the same code → no second coupon | R (coupon in wallet after relaunch), D | SIM-L (输入编号) + DEV | Yes: `/api/play/checkin` `CheinUI/Sources/L20Play/L20PlayData.swift:11,108` | P22 |
| V34 | Invoices: titles with masked tax ID, merged multi-order application (*实施文档二, 10-22* F7 T-21…T-23) | 订单 / 设置 → 发票 (L14 invoices) | player | 992105 (+ 2nd eligible order) | list; title add/edit shows tax ID masked after save; one application may merge several eligible orders; state readback | R, D, $ (amount equals sum of orders) | SIM-L | **Yes** — L14 invoices live (`App/CheinDataL14WalletLive.swift:7`) | P17 (deepens) |

### 9.6 Coop personal redemption 合作个人核销, club ↔ merchant, director/host edge cases, role gates

Sources: 修复交接材料/合作个人核销_真实事务验收 (08-18), 合作邀请_差异表 (09-15), H场景审查 H001–H065 (09-15), E类P1_暂停接待 (09-17), 上线前审查 A3 (08-09).

| ID | Feature (source file, date) | Entry | Role | Fix | Steps → expected (from the doc) | Anti-fake-green | Where | Native has it? | Plan overlap |
|---|---|---|---|---|---|---|---|---|---|
| V42 | **Coop personal reception / club group-code redemption** (`修/合作个人核销_真实事务验收.md`, 08-18; `真钱真机验收清单_5条.md` §6.3 step 9) | club detail → 管理 → 出示团码 (`ClubGroupCodePage`) | club owner/admin (app) + merchant (MP scanner) | N4 session with an active coop order; capacity-1 package | Owner shows 团码 → merchant scans in the MP → "已记录接待该团"; capacity 1 with two registrations redeemed concurrently → exactly one succeeds; after the club exits the work package, redeem is rejected; repeat scan of the same registration returns the original result and writes nothing new | D (one `coop_group_member_verify` row after double scan), R (owner sees 已接待 after relaunch), G (non-admin member cannot open 团码) | SIM-L (code display) + DEV (MP phone scans) | Yes (club side): `CheinUI/Sources/L08Clubs/L08OpPages.swift:535` `ClubGroupCodePage`, `Core/ClubGroupCodePort.swift`; merchant scan stays MP (OD #3) | C10 |
| V43 | **Club ↔ merchant collaboration invitations (club side stays in app, OD #3)** (`修/worktree收口_0915/合作邀请_差异表.md`, 09-15; `合作页弹窗合同补口_报告.md`, 09-15; H018/H033 receiver cancel in `H场景审查_H001-H033.md`) | club detail (owner) → 我的合作 / 可对接的活动 / 收到的合作邀约 / 我发出的邀约; topic timeline 邀请商家 | club owner + merchant (MP) | N3, N7 | Owner invites a merchant from a topic → merchant sees it in MP bell → accept/reject reflected in 我发出的邀约 after relaunch; either side can cancel a pending invite (receiver-side cancel added 09-16); reject reason readable by owner | R, G (admin without coop right sees read-only), D (double send → one invite), E (empty pool says why) | SIM-L | Yes: `CheinUI/Sources/L08Clubs/ClubDetail.swift:1997-2038,2911`, timeline `L08Clubs/L08Roles.swift:84-91`; live wiring unverified | M09 (merchant side, MP) — club side **new** |
| V48 | **Host cannot serve** — H019–H026 merchant cannot fulfil, H020/D-01 pause station without backup plan, HO-26 change meetup time (`H场景审查_*`; `修/拍板实施_0917/E类P1_暂停接待与城市定向集合时间.md`, 09-17) | 导演台 → 现场事件 → 暂停本站; club event ops | club owner/admin; player in run | N4 | Director pauses a station (no backup plan required) → players in run see the station as paused with a reason, not an error; director can change the meetup time → players see the new time and the refund window follows it | R (player readback), G (member cannot pause), T (new meetup time in Asia/Shanghai) | SIM-L | Partial: `CheinUI/Sources/L09ClubOffice/DirectorScreen.swift:39` (暂停本站 sheet); meetup-time edit not found | C14, C15 |
| V49 | **On-site staff mistakes** — H027 verifier removed, H038/H039 wrong redemption, H041 staff absent, S17 (`H场景审查_H034-H065.md`, 09-15; `错核撤销入口_修复报告.md`, 09-16) | club event ops 名册 | club admin | N4 | Roll-call correction is append-only with a reason ("已更正 X 为未到"), allowed until 48 h after the correction window, not on cancelled sessions; a wrong commercial redemption is reversed only by the platform (admin) — the player's ticket/coupon then shows usable again; points clawback only if the admin ticks it (0917 #4) | R, G, D (replayed correction = one record) | SIM-L | Yes (roster): `CheinUI/Sources/L09ClubOffice/EventOpsScreen.swift:670,736,1113` | C10, C15 |
| V93 | Server role-boundary negative controls (*上线前审查_20260809/A3_鉴权与越权.md* R1–R3 + role table; *A5_合规隐私与内容安全.md* R3; *R_重拍与今日改动复查_可优化清单.md* R1) | club office (L09), club-enroll, led-session play, club detail, club channel | club admin 9004 in 7001, owner N3, outsider N1, ex-member | 7001, N3, N1, N4 led session | as **admin**: scanning a player ticket is refused (only the owner redeems); the paid roster (`/api/club/topic-registrations`) is refused or returns a narrow VO with no phone, email, address, trade number or ticket code; showing 团码 and deleting others' posts/comments still work. As **outsider**: arrive / team-progress for a led session they did not join → refused, nothing written. **Public club detail** payload has no owner phone. **Ex-member**: after leaving or removal, the club channel history can no longer be read (relaunch, then open the channel through a deep link) | G (name the gate); inspect the response body in `e2elog.sh`, not just the UI — the doc's point is that the UI hid fields the network still sent; X | SIM-L (2–3 accounts) | App surfaces exist (L09 CheckinScreen/CustomersScreen, L08 club-enroll, L06 channels); the gates are server-side and shared with the MP | C07, C09, C10, C13, C16 — but see the conflicts file: the plan gives admins more than the 08-09 rule allows |

### 9.7 Human-change scenarios 人的意外场景 (H001–H065)

Sources: CodexCLI交接_2026-09-13/补充报告已读快照/人的意外场景 (09-13); 修复交接材料/worktree收口_0915/H场景审查_H001-H033 + H034-H065 (09-15); 0917 #3 (no reschedule in v1).

| ID | Feature (source file, date) | Entry | Role | Fix | Steps → expected (from the doc) | Anti-fake-green | Where | Native has it? | Plan overlap |
|---|---|---|---|---|---|---|---|---|---|
| V35 | Human-change scenarios, player run (*人的意外场景, 09-13* H001–H010) | ticket / run | player | 992240, N4 | H001 change mind → cancel ¥0 (no refund wording); H003 wrong session → cancel + sign up again, seat released; H005 late 30 min still enters; H006 no-show listed; H007 leave mid-run → re-enter resumes (0917 #17); H008 refuse a task → not counted complete, rest kept; H009 partial done + refund request → refused as whole, case opened; H010 separated from team → shared progress rule shown | R, U, B, plus: "未完成部分不冒充完成" — progress count matches server | SIM-L | Partly (cancel in L13; resume via L19; refuse/skip absent) | P12, P14, P19 |
| V36 | Human-change scenarios, team (*人的意外场景, 09-13* H011–H017) | team (L10) | captain + member | N2, N4 | captain leaves → auto hand-over; kicked member cannot re-enter silently; last-seat race gives one seat; disband invalidates old invite; switch team keeps one membership (same person not in two teams unless rule says) | R, G, D | SIM-L | L10 teams (team blocked by N4/Q1) | P18 |
| V37 | Human-change scenarios, club host (*人的意外场景, 09-13* H030, H031, H035, H044, H063–H065) | club office (L09) | club owner | N3, N4 | leader absent → cancel session with reason; owner transfer → old owner loses rights; host cancels own event → each sign-up closed and notified; reschedule with no sign-ups → old version rejected; weather / venue / road cancellation reasons reach players | R, G, plus: player side shows new state after relaunch | SIM-L | L09 event ops (not covered) | C08, C15 |
| V38 | Human-change scenarios, content/social (*人的意外场景, 09-13* H050–H056) | 帖文, 消息 | player + 2nd | N8 | edit post; delete post → old shared link and open page refuse likes/comments (F06); unfollow updates lists; leave/removed from group → history read-only; withdraw/reject invite | R, G, B | SIM-L | L02/L06 (partial) | P35, P37, P38 |
| V45 | **Player change of plans** — H001 refund before start, H002 reschedule, H003 wrong session, H004 transfer, H006 no-show, H065 road blocked (`修/worktree收口_0915/H场景审查_H001-H033.md`, `_H034-H065.md`, 09-15; 0917 #3) | `order-detail` / ticket detail | player | tickets inside/outside −24 h | H001: self-service refund until meetup −24 h (session ticket) / until meetup (theme ticket). H002–H004: **no reschedule, swap or transfer in v1** (0917 #3: via support) → only 申请退款 or 联系客服; never a dead button. H006/H065: support path visible (帮助与反馈/投诉), no promise of automatic refund | G (no 改期/转让 control on activity tickets), E (support path reachable from the ticket), $ | SIM-L | Partial: refund route exists; no reschedule for activity tickets (only free-explore perk 改期 in preview `CheinUI/Sources/L20Play/Explore.swift:1688`) | P14, P16 |
| V46 | **Mid-run exits** — H007 leave and re-enter, H008 refuse a task, H010 separated from team, S12 refuse photo/GPS (`H场景审查_H001-H033.md`; `51组` S12) | in run (`play-session`) | player | 992240 | Leaving mid-run and re-entering returns to the same beat; refusing a task (GPS/photo denied) gives no reward and no fake completion, with a skip/continue path where the template allows; a separated teammate keeps their own progress | R (server beat after relaunch), U, P (denied permission path) | SIM-L | Yes (server run): `CheinUI/Sources/L19Games/L19GamesData.swift:210` | P19, P20, P23 |
| V47 | **Team edge cases** — H011 captain leaves, H012 unpaid member, H013/H014 add/remove, H015 switch team, H016 disband, H017 split (`H场景审查_H001-H033.md`, 09-15; `51组` S11) | `team-detail`, `my-teams` | captain + 2nd player | N2, N4 | Captain leaving hands over or disbands with a confirm naming the team; add/remove within 2–4; switching team leaves the old one; disband ends team chat read-only; H017 split has **no exit** (doc) → app must not offer one | R, G, D, B | SIM-L | Yes: `CheinUI/Sources/L10Teams/TeamDetailView.swift`, `MyTeamsView.swift` | P18 |
| V50 | **Support / dispute visibility** — H061 support silent, H036 reward dispute, H018/H033 (`H场景审查_H034-H065.md`; `H缺口方案表_待拍板_20260916.md`, 09-16) | 帮助与反馈 → 投诉 / 我的申诉 | player, club owner | ended topic | Complaint shows 已受理/处理中/结论 states from server; no SLA countdown is promised (none exists); a club owner has no in-app reward dispute → contact support path only | R, E, X (no invented deadline) | SIM-L | Partial: routes `complaint`, `appeal` `CheinUI/Sources/CheinRoute/CheinRoute.swift:48,124,133` | P16 |

### 9.8 Roam additions

Sources: 漫游探索记忆 (08-23), 0917 decisions #17/#22 + 漫游_无失败态 (09-16/17), 官方活动玩家端_漫游活动叠层 (07-22), 漫游集邮 rulings (07-17).

| ID | Feature (source file, date) | Entry | Role | Fix | Steps → expected (from the doc) | Anti-fake-green | Where | Native has it? | Plan overlap |
|---|---|---|---|---|---|---|---|---|---|
| V27 | Roam exploration memory across sessions/devices (*漫游探索记忆, 08-23*; 0917 decision #22 in *全产品修复_实时交接*) | 漫游 tab map (`roam-session`), 漫游护照 | player | account with past roams on TEST; 2nd simulator or reinstall | earlier lit tiles show on the map before walking; survive cold relaunch, reinstall and sign-in on another device; sign out → sign in as another account shows only that account's fog; offline keeps last local fog; sync failure shows error, never "从未探索"; discovered places listed per account on server | R, S (no fog leak across accounts), E (sync error ≠ empty) | SIM-L (two sims) | **Partial** — Core has `RoamTileMemoryReadAccess.swift`, `PersonalFogLedger.swift`; CheinUI live map fog = current walk's tiles only (`App/CheinDataL03RoamLiveLive.swift:282`) | P28, P30 |
| V52 | **Footprint share card opens that footprint** (0917 #17; `修/拍板实施_0917/第二轮拍板_足迹直达跨设备续玩.md`, 09-17) | 漫游护照 → 记录 → 分享足迹卡; shared link | player + guest viewer | finished roam with track | Share publishes a privacy-trimmed snapshot (route shifted, time to the hour) behind a random token; the link opens route replay + distance/time/shops/XP **without sign-in**; visibility private → no link (card only); revoke/delete → link shows gone; publish failure says the link is not ready | R (GET snapshot as guest), G (other endpoints still 401), S (no sharer identity in the payload), E (dead link page) | SIM-L (share) + CLOUD-G (open as guest) | Partial: states `share-private/share-nolink/share-fail` `CheinUI/Sources/L04Passport/RecordPage.swift:29-31`, `L04Copy.swift:145`; publisher `Core/RoamShareSnapshotPublisher.swift` | P30, P47 |
| V53 | **Cross-device game resume** (0917 #22, same report) | 票夹 → 继续游戏 on a second device | player | 992240 run in progress | Start a run on sim A, sign in with the same account on sim B → the run continues at the same beat; finishing on B is reflected on A after refresh | R, S (one active session; no duplicate rewards), D | SIM-L (two sims: Lane2 + W2) | Unverified: server-driven run `L19Games/L19GamesData.swift`; no explicit active-session listing found | P19 |
| V54 | **Roam check-in has no failure state; discovered places per account** (`修/拍板实施_0917/漫游_无失败态迷雾存储审核过滤.md`, 09-16/17) | 漫游 live map → 打卡 | player | GPX near a shop | Too far (> 100 m + 30 m GPS tolerance) → no request, button disabled with "还差 X 米"; server/network failure → card closes with one toast, photo kept, no retry banner stuck; discovered POIs come from the server per account (same after reinstall / other device) | R (discovered list after reinstall), U, X (no failure card) | SIM-L (GPX) + DEV | Partial: "还差 X 米" `CheinUI/Sources/L03RoamLive/RoamWalkLiveView.swift:62-64` | P28, P29 |
| V91 | Official-event missions on the roam map + collective progress (*归档_20260803/状态终审_原04/官方活动玩家端_漫游活动叠层与任务卡交互规范_20260722.md*; background *Questify官方活动系统_产品设计报告_2026-07-08.md*) | official-detail (L11, made live by OWNER-DECISIONS #1) → 去漫游完成任务 → roam map overlay | player | an official event on TEST with 1–3 missions (fixture **N15**, new), GPX for the mission point | detail shows story, scope, my missions (n/3) and optional collective progress; first 去漫游 shows a half-sheet task overview, and only 开始本场活动 binds the event context; the map overlay (top bar + task drawer) can be collapsed; mission states NOT_STARTED → NEARBY → PENDING_REVIEW → VALID / REJECTED / UNAVAILABLE; the end-of-roam summary lists each mission's result; with no event active, roam shows no event UI | **No button-made progress**: tapping a mission never marks it done; progress changes only after a server VALID evidence (readback after relaunch); PENDING never counts as a reward; REJECTED says the rule (outside the area), never "网络"; an ended or paused event stops accepting completions; one event context per session | SIM-L (GPX) + DEV (walk) | **Partial, and risky.** `L11Checkout/OfficialDetailView.swift:115-157` has `collective` / `collective-plain` states. `L03RoamLive/RoamSessionView.swift:403-420` + `L03Model.swift:521-524` render a hard-coded "外滩夜行节 · 集体进度 68%" card whose 去完成 marks tasks done locally (`live.eventDone[index] = true`) — exactly what the spec forbids. Confirm whether this card shows in the live session (S03 sample gate); if it does, it is an X + R finding | P10, P11 (detail/inbox only); P28 (roam) |
| V92 | Stamp minting rules (*归档_20260803/状态终审_原03/漫游集邮_总览与TODO_20260717.md* rulings; acceptance *漫游集邮玩法_系统设计与完整TODO_2026-07-17.md* §15) | 漫游护照 → 城市邮票 camera; roam end | player | TEST account with an active roam, GPX | 自由拍 = plain stamp (no location limit); 盖销拍 = postmarked stamp, **one per member per geohash7 cell ever**: a second postmark in the same cell is refused with a clear message; the photo comes from the camera, not the album, for postmarks; the album keeps the scattered-collage layout; a stamp still in review is not shown as obtained; 投一张换一张 gives an anonymous approved stamp once per created stamp | D (double tap, kill + relaunch mid-upload, retry → one stamp, `api/roam/stamp/create` idempotent; exchange reuses the created stamp); R (stamp is in `api/roam/stamp/list` after reinstall); P (camera/location denied → path to Settings); privacy: the uploaded JPEG has no GPS EXIF (download it and check with `exiftool`) | SIM-L (album/exchange) + DEV (camera, real cell) | Yes: `L04Passport/L04CityStampCamera.swift:67` (re-encodes to JPEG, dropping EXIF), `L04Passport/CityStampPage.swift:820`, `App/AppSession.swift:4482-4490` (create + exchange) | P29 (exchange), P32 (album) — neither states the one-per-cell, idempotency or EXIF checks |

### 9.9 Owner device walkthrough 真机走查 (10-26 … 11-06) items not in §3

Sources: 城瘾/真机走查修复实施文档_20261027, 真机走查问题（玩家版） (screenshots 10-26…11-06), 走查2 (~10-29).

| ID | Feature (source file, date) | Entry | Role | Fix | Steps → expected (from the doc) | Anti-fake-green | Where | Native has it? | Plan overlap |
|---|---|---|---|---|---|---|---|---|---|
| V11 | Pages, not pop-ups (*真机走查修复实施文档 G-1, 10-27*) | 我的订单 → order detail; 优惠券; 邀请好友; 漫游历史; 营销消息与优惠券 | player | 992105, TEST coupons | Each opens as a pushed full page with system back, not a half sheet; roam history is full-screen with a map card per roam (NRC style), not black | B — Maestro `back` returns to the list; sheet detents absent | SIM-L | **partial**: `order-detail`, `coupon-detail`, `roam-history` are page ids (L13/L04); check presentation | P13, P14, P15, P30, P34 |
| V12 | Player never sees merchant identity/errors; avatar & name sync (*真机走查 G-4/G-5, P-50, 10-27*) | 我, 消息, 模板 | player (account that once applied as merchant) | N1 + a player with an old merchant row | No BIZ badge, no "商家身份无效或权限不足" toast/banner on player pages; avatar/name change shows on home, 我, profile, messages after save without relaunch | S, X — network log: player pages call no merchant endpoints | SIM-L | to verify (no BIZ badge grep hit in L15) | P40, P41, S05 |
| V13 | Roam fixes (*真机走查 P-26/P-31/P-32/P-35/P-38, 10-27*) | 漫游 tab | player | GPX, N9 | 附近活动 block always present (empty card when none); map menu only 附近正在走的人 / 玩法说明 / 设置, scrollable; settings has a 迷雾 switch; place search ignores fog and can navigate; summary × closes back to roam home (never a post composer); 全部 = no distance limit | B, E | SIM-L | **partial**: fog toggle `L03RoamLive/L03Model.swift:438-442,757`; search/fog and × target to verify | P28, P29, P31 |
| V14 | Collections merged (*真机走查 P-30 + version3, 10-27/11-06; 走查2*) | 漫游护照 → 收集册 | player | TEST stamps | Badge wall, stamp album and object cards are one page: lit items on top, locked below; no wall/list toggle; no grey card backgrounds; 时光胶囊 removed | X | SIM-L | **partial**: separate ids `badges`, `p3-badge-wall`, `p3-stamp-album`, `p3-object-cards`, `collection-book` (L16/L05) | P32 |
| V15 | Play-run owner feedback v3 (*真机走查（玩家版） version3, 11-06*) | 票夹 → play-session | player | 992240 | Location prompt shown when entering the game, not on 开始任务; 开始游戏 only from 票夹 (order detail has none); finished run can scroll back through played story; chapter switch jumps to that chapter showing cleared state; in-run hints never inside story text; coin/dice shake works on device; empty backpack uses the grid empty state | P, B, R | SIM-L + DEV (shake) | **partial**: start button in `L13Orders/TicketViews.swift:1874`; no chapter switch/back-scroll in `L19LivePlay.swift` | P19, P21 |
| V16 | Club detail by role (*真机走查 P-14/P-16/P-18/P-19, 10-27*) | club-detail | member vs admin | 7003 (member), 7001 (admin) | Events: single list, no calendar, no ended events, empty "暂时俱乐部还没有活动"; contribution board lists members with 0 when no data; 治理与安全/封禁申诉/举报俱乐部 only for owner/admin | G, E | SIM-L | **yes**: governance gated by `role.manage` (`L08Clubs/ClubDetail.swift:1568`); board locked until joined | C02, C07, C18 |
| V17 | Unified post composer + UGC media (*真机走查 P-20/P-21/G-3, 10-27*; *广场帖文专业版, 09-12*) | 帖文 / club 帖文 / 我 | player | N8 | All compose entry points open the same full-screen composer with a draft strip; image upload shows progress / cancel / retry; uploaded media publishes then is reviewed (machine-review fail still blocks); post with an unsupported old media still opens (bad media skipped, no whole-page error) | R, U, D | SIM-L | **partial**: `post-compose` in L06Messages; progress/cancel to verify | P35, C12 |

### 9.10 IM, posts, safety, account, compliance

Sources: 群聊系统 (09-09), IM频道群聊恢复 (09-20), 实施文档一 N-02/N-04/D-14 (10-22), 实施文档二 F7 (10-22), 0917 decisions, 法律文件 v2 05/15 (07-12).

| ID | Feature (source file, date) | Entry | Role | Fix | Steps → expected (from the doc) | Anti-fake-green | Where | Native has it? | Plan overlap |
|---|---|---|---|---|---|---|---|---|---|
| V18 | Group-chat extras (*群聊系统, 09-09*; *IM频道群聊恢复, 09-20*) | 消息 → channel-chat | member / admin | 7001 channel | Channel directory grouped 主题/俱乐部/队伍 (server order, archived read-only); @mention + notification level 全部/仅提及/免打扰 1h/8h/关闭; announcement + pin; admin-only and slow mode refuse sends server-side; single-choice poll one vote per person; failed send keeps draft and retries with same id | R, D, G | SIM-L | **partial**: announcement/pin/mute/mention present in L06; **no poll, no slow mode, no client message id** | P38 |
| V19 | AI content label + legal copy (*15_AI生成服务与内容标识规则 + 05_账号注销须知, 07-12*) | shop NPC / AI plan / topic story; 设置 → 账号注销 | player | — | Any AI-generated text/image shows a visible "AI 生成" label and can be reported; deletion page lists conditions (no open orders, balance 0), consequences, SMS verify, 7-day cooling-off revocable by logging in, done within 15 working days | X, G | SIM-L | **partial**: "AI 生成" strings in `L15Account/SettingsScreen.swift`, `L10Teams/TopicStoryView.swift`; P43 page exists | P27, P43, C21 |
| V28 | Topic leaderboard rule (*实施文档一, 10-22* N-02 / D-13) | run finish → leaderboard (P24); L16 `leaderboard` | player ×2 | 2 finished runs on one branching topic (N13) | one board per topic; branching topic ranks "reached an ending" first, then total time; linear topic unchanged; ties by time, then same rank; every completion type (scan/photo/play) counts as progress | R, X, plus: board order compared with server times | SIM-L | **Partial** — L16 growth leaderboard live (`App/CheinDataL16GrowthLive.swift:90`); L20 run board preview | P24, P33 |
| V29 | IM unread badge after moderation (*实施文档一, 10-22* N-04) | avatar → 频道 → 消息 | player + 2nd player | N2 | other player sends a message that moderation blocks → conversation badge and tab badge decrease without opening the chat; unblock restores | R, plus: badge count equals server unread after relaunch | SIM-L | Badge path in L06 (verify) | P37 |
| V30 | Stranger DM gate + channels/friends are App-only (*实施文档一, 10-22* §7 D-14, §8) | profile of non-friend → 私信 | player + 2nd player | N1, N2 | a stranger's first DM follows the gate rule (request/limit) instead of free messaging; mini-program has no channel system — App owns it | G, plus: 2nd account receives at most the gated request | SIM-L | **Absent** (no stranger gate in CheinUI/Core grep; L07Discord preview-only) → owner question | P37, P38 |
| V33 | Minor mode + guardian authorisation (*实施文档二, 10-22* F7 T-24; OWNER-DECISIONS-1219 #11) | 登录 → age step | minor + guardian | fresh install; guardian phone | **Age bands per OD #22 (12-19), replacing the 10-22 F7 bands (<8 / 8–15 / 16–17):** under 14 cannot register; 14–17 need guardian authorisation (invite code from guardian → minor confirms, OWNER-V4-REFS §C); unknown age ≠ adult; no purchase exists on iOS v1; authorisation binds minor, guardian, purpose (PURCHASE vs INFO_PROCESS), policy version, expiry; SMS code alone is not proof | G, S, plus: authorisation record readable after relaunch; refusal leaves account in restricted state | SIM-L | **Absent** — only the under-18 block; no guardian flow in code | P02, S14 |
| V51 | **Follow / fans lists** (0917 #18 "不做"; `问题状态总账_0917.md` A-16) | 我 → 关注/粉丝 | player | 9004 | Per 0917: lists not built → numbers not tappable. Native has `follow-list` and plan P40 tests it → owner to decide (conflict C-G3-3); test whichever is decided | R, E | SIM-L | Yes: `CheinUI/Sources/CheinRoute/CheinRoute.swift:56,86-87` | P40 |
| V58 | **Sign-out failure is not faked** (0917 #16; `第二轮拍板_首页搜索退出重试过期换单.md`, 09-17; `51组` S42 other-device logout) | 设置 → 退出登录 | player | — | Offline sign-out → "退出没有完成，请重试", still signed in; online retry → signed out and the old token is rejected server-side | S, U | SIM-L | Yes: `CheinUI/Sources/L15Account/SettingsScreen.swift:218-240` | P42, S05 |

### 9.11 Pop-up contract 弹窗合同验收, states, photo review

Sources: 修复交接材料/worktree收口_0915/弹窗合同_盘点 + 弹窗合同_验收记录 (09-15), 上线前审查 A4/A6 + 核查报告_空态簇真伪 (08-09), 拍板实施_0917/游玩_只机审 (09-17).

| ID | Feature (source file, date) | Entry | Role | Fix | Steps → expected (from the doc) | Anti-fake-green | Where | Native has it? | Plan overlap |
|---|---|---|---|---|---|---|---|---|---|
| V44 | **Pop-up contract acceptance** (`修/worktree收口_0915/弹窗合同_盘点.md` + `弹窗合同_验收记录.md`, 09-15) | every page with a confirm, load failure or permission gate | all | `--e2e-force-offline`, a 500 on a list, a non-member club id | Doc rules: ≤ 2 buttons (secondary left, primary right); destructive confirms name the object; page **load** failure shows the reason and leaves (MP: 0-button sheet, auto-back after 2 s; native: see conflict C-G3-2); permission denied never renders restricted data (request blocked or list empty, overlay stays); a read-only load failure reports **once** (no toast + inline both); write failures keep their message; "支付结果待确认"-type notices are never auto-dismissed; refresh failure after a successful load keeps the user on the page | E (error ≠ empty; reason text visible), G (no PII/list rows on screen when denied — check `snapshot_ui` text), single-report assertion (count toasts = 0 when inline error shown), B (auto-back lands on source page) | SIM-L | Partial: kinds A–E `CheinUI/Sources/CheinDesign/CheinPresentation.swift:10-21` (alert ≤ 3 buttons), `CheinUnavailable.swift`, toasts `CheinToastStack.swift`; no 2 s auto-back | S04 (adds negative controls) |
| V94 | "Failure shown as empty" sweep (*上线前审查_20260809/A4_静默失败与错误处理.md* R4–R7, *A6_状态完整性与契约健康度.md* R2–R6/Y5–Y7, *核查报告_空态簇真伪_20260809.md* criteria) | my projects (L17 Projects), 发现商家 / nearby merchants, club roster (club-enroll), square post → link a finished activity, participant edit (L15 addresses), leaderboard (L16), official route preview (L03 official-route) | player / club owner | `--e2e-force-offline`, a bad id, a 403 account | for each screen, force (a) network failure, (b) 403, (c) a real empty: three different states; failure has 重试 that refetches; 403 says no permission with a way back; a real empty explains why and offers one action; a filter-zero result may recover through the filter still on screen (allowed) | E with three-way separation per screen; a retry must issue a new request (request log); no "没有可邀商家" / "还没有…" text on a failed request | CLOUD-G (offline) + SIM-L (403) | Screens exist (L17 `Projects.swift`, L16 leaderboard in `L16GrowKit.swift`, L03 `official-route` states loading/error/notfound/no-nodes); behaviour unverified | E code is global in the plan; this names the screens where the MP actually got it wrong |
| V55 | **Photo nodes: machine review only** (0917 #16; `修/拍板实施_0917/游玩_只机审恢复历史留言.md`, 09-17) | in run, qaShot station | player | N5 | Photo submit completes the station at once and grants the reward once; there is no 审核中 state; re-submit is an idempotent receipt; host's history of a past session is read-only | D (one reward), X (no 审核中 copy), R | SIM-L + DEV (camera) | Consistent: no 审核中 strings in `L19Games`/`L20Play` (grep) | P21 (qaShot) |

### 9.12 Whole-product acceptance and walkthrough methods as rows

Sources: 全产品问题_现码验收总表 (09-13), 全产品修复_51组验收对照 (09-13), Obsidian_Vault 2026-08-28 UI 视觉走查·132页, 2026-08-29 有数据态 UI 走查. Mapping S01–S51 → plan ids is in §10.3.

| ID | Feature (source file, date) | Entry | Role | Fix | Steps → expected (from the doc) | Anti-fake-green | Where | Native has it? | Plan overlap |
|---|---|---|---|---|---|---|---|---|---|
| V39 | 51-group acceptance (*全产品问题_现码验收总表, 09-13*) — groups that apply to the native app | many | all | per group | S01 open scope: every unopened feature has no entry (creators/IP world/shop excluded); S12 exit/refuse task; S25 chapter edits vs in-flight players keep their version; S26 every task type start→ending; S30 native picker/camera/large-image return; S31 audio per entry + background/lock/interrupt (user-started only, owner #6); S34 device GPS/fog alignment; S35 search/city/nearby privacy; S37 footprint share; S38 posts media/drafts; S39 share/QR cold+warm start, expired links; S40 IM multi-device/exit states; S41 notifications really delivered; S42 login/phone/device sessions; S44 deregistration; S45 stamps/rewards reversal; S47 interruption per write; S49 device/perf; S50 first-time use by real users (no guidance) | per group: never "200 + empty list" as pass; never local fixture as production fact | SIM-L / DEV / owner | mixed — map each S to plan ids in §10 | P01–P53, S02–S13 |
| V40 | **51-group cross-product acceptance scope** (`修/全产品修复_51组验收对照.md`, 09-13; triage `修/worktree收口_0915/S执行组分诊_S01-S26.md` + `_S27-S51.md`, 09-13/15) | all | all | — | Use the S01–S51 list as the coverage checklist: each group gets "native id(s)" or "n/a + reason" (mapping table below). Doc rule: a group passes only with code + normal path + failure path + permission + end-state readback; "not launched" groups (IP world, creators, shopping) are checked only for **entry isolation** (no entry anywhere) | X (no entry to unlaunched features), R per mapped row | SIM-L + CLOUD-G + DEV | n/a (method) | all rows; adds S01 entry-isolation check to S03 |
| V09 | 132-page route sweep → native 216-page sweep (*UI 视觉走查·132页, 08-28*) | every page id in `CheinUI/Sources/*/pages.txt` (216) | guest + player | per-page params | Open each registered page serially (deep link or catalog); one screenshot each; 0 capture failures, 0 blank; params-missing pages show a proper empty/error state; privacy/permission sheets not covered by camera/canvas layers | E, B — MD5 of every shot unique except documented redirects; `snapshot_ui` element count > threshold or explained; any duplicate batch is re-shot | SIM-L + CLOUD-G | n/a (method); page registry exists (216 ids) | S11, S04 |
| V10 | 有数据态 (worst-case data) walkthrough (*有数据态 UI 走查, 08-29*) | 18 data-heavy pages: topic detail, club detail, im-list, leaderboard, sign-up, template detail, orders, square feed, coupon wallet, celebrate, merchant ledger/customers… | player | worst-case fixtures | Feed each page long names, long addresses, ¥128,560.80-size amounts, unread 99+/128, 3-image posts, 6 coupons with a long name → no overflow past 390 pt, status tags never stacked vertically, no duplicate total rows, encrypted phone (`v1:` ciphertext) never shown | X, $ — geometry check: no element right edge > screen width; ciphertext regex absent | SIM-L (previews / fixture host) | n/a (method) | S11, P13, P15, C02 |

### 9.13 Batches for the additions

The batches below slot into §5. They follow the same machine-load rule: at most 2 sims, one logged-in sim per batch.

| Batch | Account(s) | Rows | Pre-req |
|---|---|---|---|
| L-V0 sweeps, once per build after §5.1 gates | guest + 13900000004 | V09 (216-id route sweep), V94, V44, S03 + finding 9.0.1-2/3/5/6 sample checks | — |
| L-V1 play runtime gap | 13900000004 | V01–V05, V08, V55, V60–V62, V46 | N5; Q18 decides whether non-arrive/answer/scan stations are expected to pass or to be blocked |
| L-V2 story / generic gameplay | N1 (clean) | V20–V23, V26, V73–V87 | N11, N13, N16; Q18, Q19, Q21 |
| L-V3 orders / money-not-offered / coupons | 13900000004 | V41 (sim part), V56, V57, V59, V34, V67, V45, V35 | per-run copies of 992240/992105 |
| L-V4 two-account social + team | 13900000004 + N2 | V29, V30, V36, V38, V47, V53 (sim A Lane2 + sim B W2), V65, V66, V71 (account-switch late reply), V18 | N2, N4 |
| L-V5 club owner | N3 | V42, V43, V48, V49, V37, V63, V64 (if Q31 = live), V89, V93 (+ admin 9004, outsider N1) | N3, N4, N10; Q30 |
| L-V6 roam | 13900000004 + GPX | V27 (2 sims), V52 (share) + CLOUD-G (open link as guest), V54, V91, V92, V13 | N15 |
| L-V7 owner walkthrough items | 13900000004 | V11, V12, V14–V17, V19, V28, V51, V58 | Q24, Q25 |
| L-V8 cross-surface | 13900000004 + MP merchant (DevTools or phone) | V90, V42 (MP scan), V41 refund readback after the reconcile delay (30–45 min) | N7 |
| L-V9 minors | fresh install | V33 | Q22 (age bands) |
| L-Z gap run (§10 M5) | per row | every §3 + §9 row still `not covered`, run once without fixing | — |
| DEV additions | device | V24 (object capture, 5 objects), V83 (compass/shout/frame), V41 #4–5 (foreign QR, far-from-POI), V54, V87 (伏笔 walking), V92 (postmark camera + EXIF), V81 (save result card), club real-person end-to-end (§10 M12), unguided first use per role (§10 M13) | build sha + TEST host pinned |

### 9.14 Owner questions from the vault

These continue §7. Each one is a case where a vault doc conflicts with OWNER-DECISIONS-1219 / the plan, or where docs conflict with each other. Answered conflicts are not repeated; G-file notes keep the full list.

| # | Question | Side A (doc, date) | Side B (doc / decision, date) | Recommendation |
|---|---|---|---|---|
| Q17 | Is **主题世界** (World Home / Journal / Chronicle, Echo, seasons) in iOS v1? | *主题世界 施工方案, 09-09*: "App 主阵地", 0/7 stages built | OD-1219 silent; no native World client | v1 = only the near-term items V01–V05 on the existing runtime; V06 after v1 |
| Q18 | May a v1 topic contain a station the app cannot complete (D20, photo, object card, advanced, sensor kits)? | *节点玩法模板 09-09*, *通用故事游戏 09-21*, *物品拍照 09-22*, *高级玩法 08-22* specify them | Live run completes only arrive/answer/scan (§9.0.1-1) | Either make the L20 kits live in `play-session`, or hide such topics from the app's 票夹 with a clear message. Do not ship a dead end |
| Q19 | D20 natural 20 / natural 1 | *通用故事游戏 09-21* + plan P26: not automatic | *实施文档二 10-22* C-4 (decided 10-26): `natAuto` **on** by default, off per topic | Use the 10-26 rule; P26 updated by V21 |
| Q20 | Node / chapter **audio** in v1? | OD #6 allows user-started narration; *模板游戏融入主题 改动 E 09-09* wants node audio | CheinUI has no audio player | If yes, it is a build gap; if no, hide every audio affordance |
| Q21 | Theme **backpack** (items with HP/Luck effects) in v1? | *35问 #25 09-15*: "不做" | *极寒最后的灯光 10-04* + *通用玩法 10-09*: backpack built (legacy `App/PlayThemeBackpackView`) | Hide in v1 unless the generic-config runtime ships live (Q18) |
| Q22 | Minor rules: which ages, which features need guardian consent? | Plan P02/S14: under-18 hard block; *实施文档二 10-22* F7: <8 / 8–15 / 16–17; *14_未成年人规则 07-12*: <14 blocked, 14–17 guardian | OD #11: keep the guardian flow; unknown age ≠ adult (C-3 10-27 "minor mode off" is overridden) | Confirm one band set (recommend F7 10-22) and what consent unlocks (sign-up, location, posts); then P02/S14 change and V33 is tested |
| Q23 | 提现 popup: **whose** WeChat? | Owner 09-15 (`修/…/提现改弹客服微信_报告`): platform support WeChat, as built in MP and app | *收款模型 09-15* + OD #5: counterpart's WeChat | Confirm OD #5 wording; if counterpart, say what shows when they have none |
| Q24 | Load failures: 2-second auto-return sheet, or error page with 重试? | Owner 09-15 (`修/…/弹窗合同_盘点`): no failure pages, 0-button sheet, auto-back after 2 s, ≤ 2 buttons | NATIVE-RULES 12-18 A–F + plan §2.5 E: error state with retry | Native 12-18 rules win (retry, no auto-navigation); keep ≤ 2 buttons on alerts |
| Q25 | Follow / fans lists | 0917 #18: "不做" | App has `follow-list`; P40 / QA-025 test it | Keep (already built) |
| Q26 | Refund window per ticket type | Code (`RefundPolicy`, recorded 09-16): theme ticket until meetup, session ticket until −24 h, free-explore until expiry | OD #4: "24-hour rule" | Confirm the per-type rule; P14/V41 test each type. The public legal page (*10_订单支付与退款规则 v2.1, 07-12*: full refund until meetup) must also change |
| Q27 | Roam check-in: toast-and-close vs §2.5 U pending state | 0917 (`漫游_无失败态`, 09-16/17): no failure state, one toast | Plan §2.5 U | Roam check-in follows 0917 (U not applied); play stations keep U |
| Q28 | UGC media: publish then review, or review before public? | *真机走查修复 10-27*: publish first, review after (a machine-review fail still blocks) | *广场帖文专业版 09-12*: approved before public | 10-27 (newest owner words) |
| Q29 | One merged 收集册 page (badges + stamps + object cards)? | *真机走查 P-30 / version3 11-06 / 走查2* | App has 5 separate page ids | Yes, merge |
| Q30 | May a delegated club **admin** redeem tickets and see participant phones? | 08-09 rule (*上线前审查 A3*): admin only deletes posts/comments and shows 团码; redemption and paid roster are owner-only | Plan C09/C10/C16, *俱乐部端重做 09-02* role lists | Owner-only for redemption and roster PII unless you say otherwise; V93 asserts the refusal |
| Q31 | Is the live **导演台** (start / broadcast / pause station / end) in v1? | *俱乐部端重做 09-02*, *双玩法 09-30* make it the leader console | `club-director` preview-only, but ClubDetail routes to it | If yes, it needs a live data lane (V64); if no, hide the entry |
| Q32 | City-orienteering opening: card pack with no map (09-22), story ↔ map radar (09-20), or in-game Apple-Maps-style map (owner 12-17)? | *play页_去地图去底栏 09-22*; *预制人生 交接 09-18/20* | Owner 12-17 game-nav rule | Card-pack opening + the 12-17 in-game map (newest) — confirm |
| Q33 | Stranger-DM gate, channels, friends are "App-only" (*实施文档一 D-14, 10-22*) — in v1? | D-14 | Plan §1.2: L07 preview-only; no gate in code | Ship the stranger-DM gate in v1 (App Review 1.2); channels/friends later |
| Q34 | Shop NPC chat in v1? | Plan P27 (flag `shopNpcChat`) | `修/…/E功能族与D独立能力审查 09-16` E18: backend writes an empty persona, so chat never works | Out of v1; P27 asserts no entry |
| Q35 | Player balance withdrawal | *35问 #4 09-15* + *口径冲突 #3 09-17*: withdraw to WeChat change | OD #5: no money moves in the app | Show the amount + contact only on iOS (same as OD #5) — confirm |
| Q36 | `refs/obsidian-app-ref/01-…/城瘾App_AR玩法模板_施工文档_2026-09-22.md` is void by its own header (replaced by *AR扫码显形kit 09-22*) | — | — | Mark it superseded (done in REF-INDEX); P22/P49 already follow the kit |

## 10. Test methods adopted from the vault (12-19)

Each method below names its vault source and how it maps onto our process. "Adopt" says what changes in how we run.

### 10.1 Methods

| # | Method | Source (file, date) | What it does | Our mapping (SIM-L / CLOUD-G / DEV / Maestro) | Adopt |
|---|---|---|---|---|---|
| M1 | **Full route sweep with stale-frame and route-readback checks** | Obsidian_Vault *UI 视觉走查·132页 (08-28)*; DZ/05 *小程序全量截图核查结果 (08-05)*; *全站截图计划 (07-26)*; *证据覆盖审计 Wave2 (08-02)* | Opens every route once. Hashes every shot: a duplicate means the state was never entered. Flags blank shots (dominant colour > 0.995 and ≤ 3 colours, negative-controlled). Checks the page shown is the page requested. Normal states must not show empty/error. Builds a route × evidence coverage table | SIM-L + CLOUD-G: 216 page ids from `CheinUI/Sources/*/pages.txt` via `--debug-open-url`; `screenshot` + `snapshot_ui`. A post-run script does md5 compare, blank detection, title/page-id match and element count. **Catches the L20 live redirects** (play-hub → ticket-wallet etc.) that would otherwise pass as "page loads" | Yes: once per build (batch L-V0); manifest stored next to `QA/shots/` |
| M2 | **Worst-case data-state walkthrough** | *有数据态 UI 走查 (08-29)* | Per-page fixtures with long names and addresses, ¥128,560.80-size amounts, 99+ unread, many items, ciphertext phone. Geometry checked against screen width | Previews / fixture host + `break-ui` skill; on TEST where data exists; geometry from `snapshot_ui` frames | Yes for 18 data-heavy pages (V10). A page that cannot render the fixture is blocked, never pass |
| M3 | **Four-state coverage per page** (loading / empty / error / no-permission) and the failure-as-empty sweep | *W-EMPTY (08-28)*; *核查报告_空态簇真伪 (08-09)*; *上线前审查 A4/A6 (08-09)* | Each state proved by a visible branch; 403 ≠ empty; filter-zero ≠ empty; retry issues a new request | `--e2e-force-offline`, empty fixture, wrong role; request log shows the retry | Yes: E becomes three-way per screen (V94) |
| M4 | **Fixed-id item ledger, four states** (完整通过 / 部分验证 / 发现问题 / 未验证), a written pass criterion per item, partial never rounded up; **completion audit with 接续条件** | DZ/04 *双玩法下一轮待测清单_68项 (10-03)*, *指定27项完成审计 (10-03)*, *修复与全链路验收落地清单 (09-30)* | Toast, HTTP 200, screenshot or unit test alone never close an item. Every blocked item names the exact account, data or approval it waits for | Proposed for TEST-STATUS (tester owns it): cells use ✅ / ◐ / ❌ / ⬜; every ⛔ names its N-id or Q-id | Yes (proposal to the tester) |
| M5 | **Dark run / gap run**: run what was never run; skipped = fail | `修/worktree收口_0915/暗测试真跑_报告 (09-16)`; *第九轮_空白业务补跑 (09-13)* | 197 never-executed tests run for real; reds classed as test schema / test rot / real bug; "empty list + 200 is not a pass" | Run every r02–r33 Maestro flow once on the current build before trusting any ✅. Classify failures as app bug / flow rot / fixture. Batch L-Z runs every `not covered` row once without fixing | Yes |
| M6 | **Negative control for every gate**: a check counts only if it can go red | *城瘾P1-2_六个P0串行验收记录 (07-26)*; *上线前审查 A6 (08-09)*; `修/合作个人核销_真实事务验收 (08-18)` (mutant must fail); *主题世界 施工方案 §9 (09-09)*; *预制人生 5kit §1 (09-17)* | Inject the old bug or break the precondition → the test must fail → restore → pass. A6 lists real false greens | Every new rNN flow gets one deliberate negative run (wrong account, valid id for bad id, online for offline); record "neg-control ✓/✗" beside the flow. The Anti-fake-green column of §9 lists each row's negative step | Yes |
| M7 | **Real-money / real-device checklist with observables** | `修/worktree收口_0915/真钱真机验收清单_5条 (09-16)`; DZ/00 *支付链路10步回归清单 (07-26)*; *问题状态总账_0917* G class | Cost order (¥0 first); pin build + money destination; each step names what must be seen (field / log line / row) and "if not seen, the chain broke at…"; refund final state asserted only after the reconcile job (30–45 min) | DEV batch §5.4 + L-V8. iOS v1 sells nothing: keep refund request (OD #4), scan with a foreign-QR negative, far-from-POI roam, push, Photos, SIWA. Readback via API/e2elog instead of SQL | Yes (pattern); pay/payout = "must not be offered" |
| M8 | **Pop-up contract inventory** | `修/worktree收口_0915/弹窗合同_盘点 + 弹窗合同_验收记录 (09-15)`; DZ/04 *弹窗体系收编 (09-01)* | Every dialog / load failure / permission gate listed by page with button count, blocking, return target. Three negative controls: error ≠ empty, a failure reported once (inline **or** toast, not both), and no restricted rows rendered when denied | S04 / r33: build the same inventory for native (page id × kind A–F × buttons × return target) from `snapshot_ui`; force errors with `--e2e-force-offline` / bad ids; check the accessibility tree has no list rows when denied | Yes (V44); button / auto-back rule per Q24 |
| M9 | **Human-change scenario register** (H001–H065) and **capability chains** (D01–D22) | *人的意外场景 (09-13)*; `修/H场景审查_H001-H065 (09-15)`; *全产品独立能力查漏 (09-13)* | Each scenario judged normal exit / support only / no exit. Each chain traces who starts, decides, executes, accepts, gets paid and owns after-sale. A flow that ends at "联系客服" with no visible case state is a dead end | Rows V35–V38, V45–V50 with two accounts on SIM-L. Gate G2 (no dead end) now also fails a flow that ends at 联系客服 / 人工处理 without a visible case status | Yes |
| M10 | **51-group acceptance scope** (S01–S51) | *全产品问题_现码验收总表 (09-13)*; `修/全产品修复_51组验收对照 (09-13)`; S triage (09-13/15) | Groups are scope units, not bug counts. A group closes only with code + normal path + failure path + permission + end-state readback. Unlaunched scopes (IP world, creators, shopping) are checked only for **entry isolation** | §10.3 maps every S-group to plan ids or "n/a + reason"; a group closes only when all its rows pass at their *Where* level. S01 isolation added to S03 | Yes |
| M11 | **Evidence layering and version pinning** | *物品拍照 §7.3 (09-22)*; *实施文档一 (10-22)*; DZ/04 *续测结果 (10-03)*; *0930 §3* | Code ≠ CI ≠ merge ≠ deploy ≠ device readback ≠ release. Record request host, backend build, client build and account before any verdict | §2.4 levels plus a **RELEASE** level (TestFlight build). Every batch records app `git rev-parse`, TEST host, TEST backend build id and `/api/config/features` | Yes (mandatory per batch) |
| M12 | **Two real accounts + late-reply / account-switch check** | DZ/04 68L ROLE03/04, FAULT03 (10-03); *0930* | Two players + leader on separate real sessions, each reading back on their own. A slow response from the old account after a switch must be ignored | Two sims (Lane2 + W2) with N1/N2; Network Link Conditioner delay, then logout → login | Yes (V53, V65, V71; added to S05) |
| M13 | **Per-page fixed order + operation record line** | DZ/04 *0930 §1* | Entry + identity → full page → list every control → tap each → cancel/back/error → close and reopen → other identity or server readback. One record line per action: item, identity, entry, control, target, before/after, cancel/error, readback, verdict | Template for new rNN Maestro flows: `launchApp` → assert page → tap each control → `back` → `launchApp clearState:false` → readback; e2elog per action | Yes |
| M14 | **真伪 triage of findings** before they count | DZ/05 *核查报告_* (08-09: only 4 of 25 player P0s were real); *vault代码端核验 (08-06)* | Each finding is labelled: A real defect / B test artifact (wrong fixture, sample shot, wrong role) / C already fixed / D intended design. Doc gap lists are checked against code before they are trusted | §6.2 adversarial verification: the second agent labels A–D before a deduction; only A deducts. Every "Native has it?" cell is grep-checked, with the grep itself self-checked against a known symbol | Yes |
| M15 | **Six launch-review headings with an explicit "未覆盖" list** | DZ/05 *上线前审查_20260809 A1–A6 + R* | Release gates / money / auth-role / silent failures / privacy-content safety / state completeness + test health; each lists blocking, non-blocking, checked-OK and **not covered** | The release summary uses these six headings; every batch report ends with a "未验证 / not verified" section; "not covered" never counts as pass | Yes |
| M16 | **换皮 (reskin) test for generic features** | DZ/04 *通用玩法完整处理落地方案 §13/§16 (10-09)* | A generic feature passes only when a second theme reuses it with names, numbers and text changed in config | Run V73–V81 on both N16 topics | Yes (when Q18 makes those kits live) |
| M17 | **Owner device walkthrough → numbered fix list** | 城瘾/*真机走查问题（玩家版/商家版）(10-26…11-06)*; *真机走查修复实施文档 (10-27)* | The owner annotates device screenshots; each item is numbered G/P/M/E; infrastructure causes are separated from code bugs; each fix is verified with dark + light shots and API readback | DEV pass on TestFlight: start by recording build number + host (关于). Items are logged as QA-xxx by the tester | Yes |
| M18 | **Real first use** (S50) and **field trial** | `51组` S50 (09-13); *主题世界 施工方案 GATE-1 (09-09)* | Each role completes key tasks with no guidance; misunderstandings recorded. The theme-world field trial (≥ 10 players, frozen thresholds) is product research | One unguided device session per role before release, notes only, not scored. The field trial is out of QA unless Q17 brings theme world into v1 | Light |
| M19 | **Legal-claim ↔ app fact check** | 合规 *城瘾法律文件终审报告 (07-12)* | Each statement in the privacy policy / deletion notice is checked against the product | P01, P42, P43, S09, S10: purpose strings, background-location toggle, deletion copy (*05_账号注销须知*), AI label (*15_AI生成服务*) | Yes |
| M20 | **Club real-person end-to-end smoke** | `修/拍板实施_0917/问题状态总账_0917` G class (09-17) | A real person walks owner creates club → session → sign-up → check-in → director tools → settlement view → merchant invite | DEV batch once N3 exists (L-V5 + device) | Yes |

Not adopted:
- Mini-program-only gates: WeChat package size, privacy-guide popup, automator / DevTools tricks.
- The rpx typography lists (replaced by Dynamic Type).
- Mocked request-layer filled states (`修/整体检查_0916/填充态模拟数据`) are kept only as a check on payload field names. They are never evidence for R.

### 10.2 How the methods change §5 and §6

- **§5.1 gate checks** add: TEST backend build id (M11) and the route sweep L-V0 (M1).
- **§6.1 gate G2** also fails "ends at 联系客服 with no case state" (M9).
- **§6.2 adversarial verification** uses the A–D 真伪 label (M14).
- **New Maestro flows:** need one negative run (M6) and follow the fixed order (M13).
- **Batch reports** end with a "not verified" list under the six M15 headings.

### 10.3 51 groups (S01–S51, *全产品问题_现码验收总表* / *51组验收对照*, 09-13) → plan ids

| Group | Native mapping | Group | Native mapping |
|---|---|---|---|
| S01 entry scope (IP world, creators, shopping not launched) | V40 isolation + S03 | S27 template lifecycle | M14, M16 (clubs publish, OD #16) |
| S02 version ↔ backend | §5.1 gates + M11 | S28 activity NPC | out (creators dropped) |
| S03 full paid chain | n/a iOS v1 → V41 "not offered" | S29 NPC chat service | P27 → Q34 |
| S04 host / coop reward chain | C17 amounts, V42 | S30 picker / camera / big image | S09, P41 |
| S05 refund × revenue share | P14 read-only, Q26 | S31 audio entries + interruptions | OD #6, Q20 |
| S06 deposit refund | n/a (no deposit on iOS) | S32 upload review / retry | P41, P35 (U), V17 |
| S07 bank / WeChat payout | n/a → C17 / M08 popup, Q23 | S33 visual / keyboard / covers | S11 |
| S08 platform income | n/a | S34 device location + fog | P28 DEV, V27 |
| S09 channel callbacks | n/a client | S35 search, city, nearby | P07, P31 |
| S10 reschedule / swap / no-show | V45 | S36 placement claim / road change | V48 |
| S11 paid team | P18 (¥0), V47 | S37 footprint ↔ shop | V52, P30 |
| S12 mid-run exit / refuse | V46 | S38 post media / drafts | P35, V17 |
| S13 merchant cannot serve | V48 | S39 share + QR consumption | P47, P48, V52 |
| S14 club cannot continue | C14, C19, V48 | S40 IM full states | P37, P38, V18 |
| S15 change terms after sign-ups | V89 | S41 notification delivery | S08 |
| S16 weather / venue / lost contact | V45, V70 | S42 login / phone / devices | P03, S06, V58 |
| S17 staff mistakes | V49 | S43 agreement version | P01 re-consent on new version |
| S18 support timeout / disputes | V50 | S44 deregistration | P43 (never submit), V19 |
| S19 merchant onboarding | MP (OD #3) | S45 reward correction, stamps | V49, P32, V92 |
| S20 four staff roles | MP (OD #3) | S46 admin console | out (web) |
| S21 recruitment → CRM | MP; club CRM C16 | S47 interruptions per write | U on every write row |
| S22 data reconciliation | C16 / C17 numbers = API | S48 concurrency / jobs | D on every write row |
| S23 rewards & reviews | P15, P24 | S49 device / perf | S13 |
| S24 topic fields / drafts | M13 | S50 real first use | M18 |
| S25 chapter changes in-flight | P19, V86 | S51 real value | out of QA (owner review) |
| S26 all task kinds / endings | P21, P26, V80, Q18 | | |
