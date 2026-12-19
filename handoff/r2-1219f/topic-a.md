# R2 owner-1219f · topic-a — topic / template / project / earnings pages

File: `proto/pages/topic-template/zzz-r2-1219f-a.js` (loads after zz-opt.js; event.js wraps topic-detail afterwards and still inserts its club block).
Direction A · 朱印: player pages dark, merchant pages (topic-pricing, topic-pricing-partner, topic-merchant-info, topic-merchant-apply) light.
Sources: §7 catalog sites could not be opened from the cloud environment; patterns reproduced from the catalog names + NRC / Strava / Telegram.
Kit = `P.r2` (pages/ticketing-a/00-r2-1219f.js), §7 kit = `P.c7`. Pages that hold private live state in their source file (pricing, merchant-apply, my-projects, my-templates, template pages) are rebuilt from values read out of their own render, so the source file's delegated actions (data-ttact / data-pr / data-pj / data-ttset / data-mtmenu …) keep driving them.

### topic-detail · 主题详情 — class H
| Part | Before | After | Source (§7 site · component) | iOS equivalent |
|---|---|---|---|---|
| Cover | Full-screen Ken Burns photo + welcome deck, second gallery hero | Perforated stamp cover (paper border, edge holes) + 年 seal stamping in, kicker, serif moment title, one line, publisher + rating | Direction A signature (stamp + seal); affectui · Card | content view under clear nav, `.matchedTransitionSource` from topic card |
| Status | Coloured banners (已购 / 售罄 / 截止 / 登录) | One dot + word line with trailing link (票夹 / 登录) | kobra · Badge (dot + word) | `Label(…, systemImage: "circle.fill")` |
| Offline | System offline banner over cover | Inline row 网络未连接 | affectui · Empty State (inline) | inline status row |
| Stats | 6-cell horizontal strip with dividers | 3-column value + label grid (站点 / 全程 / 时长) | affectui · Stat Card | `Grid` of `Text` |
| Route | Progress rail with dots + chest | 沿途印章: 6 stop seals (思 周 音 世 和 塔), filled = stamped; tap → 路线 | A seals; bencho · Progress ticks | custom content (Canvas seal) |
| My trip | tto-mine strip (zz-opt) | Inset list: 开局前准备 (6 states) · 我的门票 · 游玩记录 | kobra · Item | `List(.insetGrouped)` + `NavigationLink` |
| Tabs | Underline tabs 详情/剧情/路线 | Segmented control | iOS segmented; transitions.dev · Tabs sliding | `Picker(.segmented)` |
| Sessions | Bespoke cards | List rows: name, time · meeting point, price + 余 n 席 dot | kobra · Item + Badge | `List` rows, `LabeledContent` |
| Teams | Card with faces | Rows: team, time · meeting point, avatar stack + empty slots, 还差 n 人; 本场全部队伍 row | bencho · Avatar group; kobra · Item | `List`, `HStack(spacing:-8)` avatars |
| Partners | Merchant photo cards + lineup circles | One list: club → club-detail, merchants → poi-detail (no merchant-detail id exists) | kobra · Item | `NavigationLink` rows |
| Reviews | Big card, bars, report link | Big 4.8 + stars + count + 写评价; 2 reviews, spoiler blur; 全部 → tall sheet | affectui · Card; bencho · Emoji reactions (n/a) | sheet with `List` |
| Notes | 出发前 bullet box | ⓘ 购买须知 row → sheet | DESIGN-STANDARD §1 (rules behind ⓘ) | `.sheet` |
| Story | Fan of cards, flip cards | Story text, chapters as disclosure rows (3rd locked when not bought), characters row → tt-char sheet | affectui · Workflow Run Timeline (fold-out) | `DisclosureGroup` |
| Route pane | SVG map, numbered node cards, dashed walk labels | Paper map card with seal stops → roam-map; per-chapter timeline (done / current / todo), walk distance as trailing meta | affectui · Workflow Run Timeline; kobra · Region Map | `Map` card + `List` timeline |
| Action | White pill + bookmark + share squares | Bottom dock: ♡ glass + primary (¥39 · 购买 / 开始游玩 / 20:00 开放 / 加场时提醒我 / 看看其他主题) | — | `.safeAreaInset(edge:.bottom)` + `.glassProminent` |
| Club block (event.js) | 新增 · Bet 3 tagged block | Same block, tag hidden, aligned to 20 pt | — | — |

States: normal (buy) · route (路线 tab, scrolled to it) · loading (skeleton) · error (retry) · missing-param (链接已失效 → 首页) · signed-out (dot + 登录, prep row → login, buy → login) · sold-out (dot 已售罄, 加场时提醒我) · ended (dot 已截止, 看看其他主题) · applied (已购, 2/6 seals, prep row, 开始游玩) · offline (inline row, buy → toast) · prep-done / prep-night / prep-loading / prep-error / prep-refused (row text + CTA per state; refusal note in the prep sheet) · club-session / club-ended (event.js club block).

### topic-tickets · 主题票 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Ticket | Photo strip 76 pt, expands to 188 pt | Stamp ticket per topic (serif name, place), one expands | bencho · Ticket | `List` of cards, `DisclosureGroup` |
| Body | Grey paragraph + 4 stats + white pill | Description line, 4-col stat grid, 选择这张 | affectui · Stat Card | `Grid` + button |
| Title | 主题 | Large title 主题票 + count line | — | `.navigationTitle` large |
States: normal (first open) · open (一猫三主 open).

### topic-pricing · 确认终价 — class S (merchant, light)
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Mode | Segmented in card | Segmented 有人带 / 无人带 | iOS segmented | `Picker(.segmented)` |
| Price | Card with range + stepper | Focal ¥49.00, floor line, slider + stepper, floor / max caption | affectui · Stat Card, Usage Meter | `Slider` + `Stepper` |
| Fees | Fee rows + blue reference box | KV rows: 平台服务费 / 预计到手 / 同城参考 | kobra · Item | `LabeledContent` |
| Cost | Two boxed inputs + secondary button | Form rows (right-aligned inputs), inline error, 重新计算最低价 | kobra · Form, Input | `Form` + `TextField` |
| Pending / partners | Cards | Inset lists → partner page | kobra · Item | `List` |
| Action | 3 stacked buttons in saved | Dock: 确认终价并提交审核; saved → 查看项目 + 重新调整, status dot | — | bottom toolbar |
States: normal · loading · error · missing-param (→ 我的项目) · submitting (busy, auto → saved) · saved.

### topic-pricing-partner · 合作方 — class S (merchant, light)
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Partner | Card with 查看 link | Row (icon, name, one line) → club-detail / profile sheet | kobra · Item | `NavigationLink` |
| Terms | KV card + grey foot | KV rows (结算方式 / 分成比例 / 锁定) | kobra · Item | `LabeledContent` |
| Split | Labelled colour bar + legend | Thin split bar + KV legend (amount · %) | evilcharts · stacked bar | Swift Charts `BarMark` stacked |
| Back button | 回到定价调整终价 in content | Removed (nav back) | DESIGN-STANDARD §3 | system back |
States: normal · loading · error · missing-param (→ 回到定价).

### topic-merchant-info · 承接邀请 — class H (merchant, light)
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Hero | Dark photo + glass status pill + 3D star | Stamp cover (chapter photo) + 钟 seal, kicker 邀请你承接, serif title, status dot + dates | A signature; kobra · Badge | content header |
| Reject reason | Red box | One list row (warn icon + one line) | affectui · Decision Card | `List` row |
| Quick actions | Square icon tiles | 4 round actions | NRC action row | toolbar / buttons |
| Supply | Box with grey lines + small buttons | KV rows; 承接中: list (填写实际供给 / 暂停新售 / 退出供给) | kobra · Item | `LabeledContent`, `Toggle` |
| Check-ins | Bordered 3-col metrics | Value + label grid | affectui · Stat Card | `Grid` |
| Content | Underline tabs, guide paragraphs + images | Segmented 站点 / 任务向导: list rows → template-detail; numbered timeline → poi-detail | affectui · Workflow Run Timeline | `Picker(.segmented)` + `List` |
| Action | Sticky bar | Dock per state: 接受邀请 + 婉拒 / 扫码核销 / 申请承接其他章节 / 修改并重新提交 | affectui · Approval Card | bottom toolbar |
States: normal · loading · error · missing-param · signed-out · no-permission · done · closed · rejected.

### topic-merchant-apply · 商家报名 — class S (merchant, light)
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Target + shop | Orange gradient card + shop card | One inset list: stop (chapter photo) + your shop → poi-detail | kobra · Item | `List` |
| Form | Bespoke boxed rows | Inset form: 承接地点 (sheet) · 承接说明 (textarea + counter) · 现场照片 · 日期 (sheet) · 每日时段 (sheet) · 限定人数; errors as footers | kobra · Form, Textarea; affectui · Form Field | `Form` + `Section(footer:)` |
| Action | Sticky bar | Dock 提交报名 / 保存修改 (busy while submitting) | — | `.confirmationAction` |
| Success | Green circle check card | 承 seal stamping in + title + KV summary + 查看承接进度 | transitions.dev · Success check | result view |
| Not merchant | state-box | Empty view with 了解成为商家 | affectui · Empty State | `ContentUnavailableView` |
States: normal · loading · error · signed-out · not-merchant · missing-param · submitting · success · review.

### template-detail · 玩法模板详情 — class H
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Header | Blurred bg + hand-drawn nav + square cover | System clear nav (original right buttons), stamp cover → viewer, seal, kicker, serif title, stars | A signature | clear nav + content |
| Status | Own row with pill + button | Dot + word line + trailing action (重新上架 / 去修改 / 我的模板 / 登录) | kobra · Badge | status line |
| Stats | 3 bordered tiles | Value + label grid | affectui · Stat Card | `Grid` |
| Tabs | Underline tabs | Segmented 详情 / 能力 | iOS segmented | `Picker(.segmented)` |
| Body | 3D-icon section heads, clamps, 更多 | Text, rules as seal-numbered steps, KV, tag buttons → shelf, chips, creator quote, ⓘ 关于玩法模板 | affectui · Card; kobra · Filter Chips | `List` / `Text` |
| Capabilities | Chip rows | KV + rows 节点预览 / 评价 → sheets | kobra · Item | `LabeledContent` |
| Action | Fill button + share | Dock: share glass + 应用 / 继续编辑 | — | bottom toolbar |
States: normal · loading · error · missing-param (→ 模板货架) · signed-out · mine · off-shelf · rejected.

### topic-preview · 主题模板预览 — class H
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Deck | Welcome hero (zz-opt) with chapter deck | Fan of 3 stamps (tap rotates) + seal | transitions.dev · Card resize (pattern) | custom content |
| Title / inside | Checklist on photo | Serif title, 包含 list, chapter timeline | affectui · Workflow Run Timeline | `List` |
| Action | Two stacked buttons | Dock: 详情 glass + 用这个模板 | — | bottom toolbar |
| Bind | Threw `Cannot read properties of null (reading 'children')` at template.js:618 | Replaced (guarded deck rotate) — 0 errors | — | — |
States: normal · loading · error · missing-param.

### topic-template-detail · 主题模板详情 — class H
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Header | Blur bg + custom nav | Stamp cover + seal, kicker 模式 · 作者, serif title, one line | A signature | clear nav |
| Stats | Tiles | 章节 / 站点 / 总时长 grid | affectui · Stat Card | `Grid` |
| Story | Clamped paragraph + numbered blocks | Numbered timeline | affectui · Workflow Run Timeline | `List` |
| Stops | Photo grid | List with stop seals → template-detail | kobra · Item | `List` |
| Capabilities | Tiles + KV with 待补充 rows | KV summary + 采用条件 (placeholder rows dropped) | kobra · Item | `LabeledContent` |
States: normal · loading · error · missing-param.

### template-shelf · 模板货架 — class H (browse)
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Top | Icon segmented + search pill + colour glow | Large title, toolbar search + 我的模板, segmented 主题 / 玩法 | iOS segmented; Telegram toolbar | `.toolbar`, `Picker(.segmented)` |
| Featured | Photo cards rail + dots | One featured stamp with seal + serif title, stamp rail; games: square stamp rail | A imagery | `ScrollView(.horizontal)` `.viewAligned` |
| Filters / rails | Original | Original (template.js bind), 20 pt margins | kobra · Filter Chips | toggle chips |
States: normal · loading · empty (发布一个) · error.

### my-templates · 我的模板 — class S (DESIGN-STANDARD §4)
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Tabs | Custom pill tabs | Segmented (state per segment) with counts | iOS segmented | `Picker(.segmented)` |
| Rows | kobra Item 72 pt, dot + word | Kept, on R2 card, 20 pt margins, one-line subtitle | kobra · Item, Badge | `List` rows + `.swipeActions` |
| Add | Grey button under list | Dock 发布玩法模板 / 导入游戏 | — | bottom toolbar |
States: normal · favorites · imported · empty · loading · error · signed-out.

### my-projects · 我的项目 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Tabs | Wide seg | Segmented 主题 / 活动 / 模板 | iOS segmented | `Picker(.segmented)` |
| Cards | Big cards with red pending dot, status text, ··· | 68 pt rows: cover, title, dot + status · place; ··· menu; template ops as small tinted buttons | kobra · Item, Badge | `List` + `.contextMenu` |
| Empty | Illustration | Empty view with publish action | affectui · Empty State | `ContentUnavailableView` |
| Sync / cap | Text bars | Spinner line 正在同步 / caption 仅显示最近 200 条 | — | `.refreshable` |
States: normal · templates · activities · activities-plain · loading · empty · error · refreshing · capped · signed-out · no-permission · tpl-loading · tpl-error · tpl-denied.

### project-detail · 项目主页 — class H
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Hero | Full-bleed photo + status pill | Stamp cover + seal, serif title, status dot (→ audit sheet) + dates | A signature | content header |
| Banner | Coloured banners | One row with tinted action (继续编辑 / 申诉 / 查看) | affectui · Decision Card | `List` row |
| Actions | Square tiles | 5 round actions | — | buttons |
| Metrics | Bordered 3-col | Value + label grids (概览, 售卖) | affectui · Stat Card | `Grid` |
| Sign-ups / progress / audit | Custom rows, step dots | List rows with dot + word; c7 timelines | affectui · Workflow Run Timeline | `List` |
| Rules | Expanding bar button | ⓘ 哪些内容还能改 | DESIGN-STANDARD §1 | sheet |
States: normal · review · rejected · draft · loading · error · empty · no-permission.

### info-guide · 城瘾玩法 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Modes | Rows with 去看看 buttons | Inset list rows | kobra · Item | `List` |
| Games / docs | Cards with 开始 buttons | List rows; errors / empties as single tappable rows | affectui · Empty State | `List` |
States: normal · loading · empty · error · tpl-error · docs-error · tpl-empty · docs-empty.

### info-detail · 玩法详情 — class S (article)
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Article | Title + meta + share link | Title, date, 17 pt body, share in toolbar | — | `ScrollView` + `Text` |
| More | Group | Inset list | kobra · Item | `List` |
States: normal · loading · missing-param · unavailable · error (all forward actions, no 返回).

### earnings · 账户收益 — class H
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Balance | Centered number | One big number (count-up), label above | affectui · Stat Card; transitions.dev · Number pop-in | `Text(...).contentTransition(.numericText())` |
| Actions | Circles | Round actions (提现 primary) | — | buttons |
| Chart | — | 6-month bars, current month in accent, tap a bar → value | evilcharts · Bar chart | Swift Charts `BarMark` |
| Ledger | Custom rows with tag chips | List rows: icon, title, type · date, signed amount | kobra · Item | `List` |
States: normal · loading · empty · error · signed-out · no-permission.

### income-detail · 收益明细 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Tabs | Seg + seg | Segmented 收益 / 分佣 + segmented 全部 / 创作 / 品牌 / 主办分润 | iOS segmented | `Picker(.segmented)` |
| Rows | Badge letter rows | List rows with signed amount (jade for income) → dialog | kobra · Item | `List` |
| Host share | Card + button + group | Big number, tinted button, list with dot + word | affectui · Stat Card | `List` |
| Load more | Secondary pill | Plain 加载更多 → rows append, 没有更多了 | — | pagination |
States: normal · brand · empty · error · capsule-empty · loading · signed-out · no-permission · profit-empty · profit-denied · profit-error · profit-login.

### earnings-analysis · 分析 — class H
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Chart | Track bars | Rounded bars, accent current month, header value updates on tap | evilcharts · Bar chart | Swift Charts |
| Sources | Rows with thin bars | List rows with one progress bar each → income-detail | boardui · Agent progress | `ProgressView(.linear)` |
States: normal · loading · empty · error · signed-out.
