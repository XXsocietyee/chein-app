# R2 · ticketing-b (owner-1219f)

File: `proto/pages/ticketing-b/zzz-r2-1219f.js` (replaces render/nav/bind of each page; original page files untouched).
Owner rules applied: orders are read-only in the app plus 申请退款 under the 24-hour rule (no 去支付 / 取消订单 buttons);
提现 shows amounts and the counterpart's WeChat contact, no money moves in the app.
Shots: 150 zh states + 17 en normal states at 402×874, 0 console errors, no horizontal scroll, last element reachable.

### order-list · 我的订单 — class S
| Part | Before | After | Source (§7 site · component) | iOS equivalent |
|---|---|---|---|---|
| Title + toolbar | Custom `.ticketing-b-lt` title, no toolbar | System large title, toolbar 发票 button → invoice-list | — | `.navigationTitle` large + `ToolbarItem` |
| Filter | 9 scrolling chips | Segmented 全部 / 进行中 / 已完成 / 售后 | iOS segmented; transitions.dev · Tabs sliding | `Picker(.segmented)` |
| Order rows | Bordered cards with mode tag, address, amount line, 2 buttons each | Inset-grouped rows by month: cover, title, one-line time; trailing amount + dot-and-word status; tap → order-detail | kobra · Item, Badge (dot + word); affectui · Card | `List(.insetGrouped)` + `NavigationLink` |
| Row actions | 取消订单 / 立即支付 / 取消并退款 in every card | None (read-only); refund lives on order-detail | Owner decision #4 | — |
| Partial | Red banner | Inline warning row with 重试 | beui · Toast stack (inline) | inline status |
| Loading / empty / error / signed-out / no-permission | ui.* boxes | R.skeleton / R.empty(去发现) / R.error / R.signedOut / lock ContentUnavailableView | affectui · Skeleton, Empty State | `.redacted`, `ContentUnavailableView` |
States: normal (all orders by month, filters live), loading, empty, error, partial (warning row + list), signed-out, no-permission.

### order-detail · 订单详情 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Header | 237 pt photo hero with pill | Row header: cover, kicker (mode · host), title, time; status dot + word with one line ≤18 chars | kobra · Item, Badge | `LabeledContent` header, `Label` + circle.fill |
| Focal number | Amount on the photo | Stats grid 实付 / 张票 / 积分抵扣 (返还 when refunded) | affectui · Stat Card | `Grid` of `Text` `.monospacedDigit()` |
| Progress | c7 timeline | Workflow Run Timeline: created → paid → check-in → refund review / closed / play | affectui · Workflow Run Timeline | `List` rows with state symbols |
| Stops (in-progress / done) | Bordered boxes 已收集 | Three cinnabar seals (off = dashed), last stamps in on done; reward as LabeledContent | A 朱印 seals (H content) | custom content in a `Section` |
| Order / payment / refund / invoice / attendee | Grey 12 pt rows in cards | Inset-grouped key-value rows; 主办方 → club-detail, 集合点 → map menu, 入场码 → ticket-detail, 申请开票 / 查看申请 → invoice pages | kobra · Item | `LabeledContent` / `NavigationLink` |
| Team | Card with explanatory paragraph + toggle | One row 叫上队友 → team-create (one-line subtitle) | kobra · Item | `NavigationLink` |
| Messages consent | Custom checkbox + paragraph | Toggle row, footer validation (saving / 没有保存成功 · 重试) | kobra · Form | `Toggle` + `Section(footer:)` |
| Rules | Inline refund paragraphs | ⓘ 退款规则 → sheet | DESIGN-STANDARD §1 | info button → sheet |
| Actions | Red outline cancel button, 联系客服/复制 pair, 去支付 | One bottom dock: 入场码 primary + 申请退款 / 取消报名 secondary (24 h rule); 查看记录 on done; 联系客服 on manual; ⋯ menu for 联系客服 / 复制订单号 | bencho · Inline confirm (via refund page) | `.safeAreaInset` + `.glassProminent`, `Menu` |
States: normal (圣诞颂歌 free, completed), pending / paying (待支付 · pay in mini-program, no pay button), free (取消报名), in-progress (seals 1/3), done (seals 3/3 + 查看记录), expired, wallet-expired, refunding (review timeline + refund rows), refunded, closed, cancelling (退款处理中 disabled), non-refundable (dot 不可退款, entry code only), manual (客服 row + CTA), invoice-ing, invoice-blocked (footer), consent-failed (footer error + retry), loading (skeleton), error, failed, denied (切换账号), signed-out, missing-param (查看全部订单), stale (warning row + retry).

### refund · 申请退款 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Presentation | Fake centred modal page with × top-right and 取消 button | Pushed form page, back chevron only | NATIVE §2 Forms | `Form` in `NavigationStack` |
| Order | — | Row with cover, title, time, amount | kobra · Item | `LabeledContent` |
| Amount | Paragraph | Stats 原路退回微信 / 积分返还 | affectui · Stat Card | `Grid` |
| Reason | — | Radio list (checkmark) | kobra · Form | `Picker(.inline)` |
| Rules | 3 icon rows | Footer “开场 24 小时前可申请” + ⓘ 退款规则 | DESIGN-STANDARD §1 | footer + info sheet |
| Confirm | Red button | Primary → destructive alert, then submitting | bencho · Inline confirm | `.alert` destructive |
States: normal (paid refund), free (取消报名), unpaid (ContentUnavailableView 这笔订单还没付款), submitting (disabled button, then status → refunding, toast, pop).

### ticket-wallet · 票夹 — class H
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Frame | Full-bleed blurred photo, hand title | System large title + toolbar 订单 | — | `NavigationStack` |
| Deck | 3D card deck with pointer drag | Snap-scrolling carousel of ticket cards (keyboard ←/→ too), side cards scaled | transitions.dev · Card resize | `ScrollView(.horizontal)` + `.scrollTargetBehavior(.viewAligned)` |
| Card face | Dark card with photo | A stamp cover (perforated, paper border), kicker, title, dot + word; side notches; 通 seal on finished | bencho · Ticket; A 朱印 stamp + seal | custom content |
| Flip → code | Flip to white back with QR | Flip (kept) to a bencho Ticket with kobra dot-ripple QR (生成中 → code); finished shows a 通 seal stamping in; 订单 / 全屏 links | bencho · Ticket; kobra · QR Code | `rotation3DEffect`, CoreImage QR |
| Team chip | Floating glass chip | Inset row 我的队伍 → team-detail | kobra · Item | `NavigationLink` |
| Start | Custom shining white button + burst | R.cta 开始游戏 / 查看记录 (hidden for locked / seat tickets) | — | `.glassProminent` |
States: normal, loading (card skeleton), empty (seal 票 + 去发现), error, signed-out, flipped (圣诞颂歌 back with 通 seal), qr-error (code error + 重新生成), locked (退款中 card, grey stamp, no CTA), focus-loading (skeleton + 正在找到这张票), focus-missing (ContentUnavailableView + 重试).

### ticket-detail · 入场码 — class H
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Page | Empty page that popped itself and pushed the wallet | Real code page: tilted stamp cover over a bencho Ticket (kicker, title, 票种 / 有效期), QR stub | bencho · Ticket; kobra · QR Code; A stamp | sheet/page with CoreImage QR, brightness boost |
| Refresh | — | 60 s countdown + draining bar; QR redraws with ripple | transitions.dev · Number subtle change | `Text(timerInterval:)`, `ProgressView` |
| Used / locked | — | 通 seal stamps in (finished) / dashed 退 seal (refunding) | A seal | custom content |
| Order link | — | Row → order-detail | kobra · Item | `NavigationLink` |
States: normal (params id / order; finished and locked tickets show their seal).

### coupon-wallet · 优惠券 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Filter | Custom pill tabs | Segmented 全部 / 待使用 / 已使用 / 已过期 | iOS segmented | `Picker(.segmented)` |
| Coupons | Cards with desc, address, 导航, footer | Rows: icon, name, merchant; trailing dot + word; every row → coupon-detail in its state | kobra · Item, Badge | `List` + `NavigationLink` |
States: normal, loading, empty (seal 券), error, signed-out, no-permission.

### coupon-detail · 核销码 — class H
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Presentation | Fake bottom sheet page with × | Pushed page with back chevron | NATIVE §3.3 | push |
| Code | White card QR with corner marks | bencho Ticket (merchant kicker, name, 有效期, 券号) + kobra dot QR stub, countdown bar, 刷新 tinted button | bencho · Ticket; kobra · QR Code | CoreImage QR |
| Results | Green check badge / grey text | 核 seal stamps in (used); dashed 期 / 废 seals (expired / void); clock (not-started) | A seal | custom content |
| Shop | — | Row → map menu | kobra · Item | `Menu` |
States: normal, loading (stub skeleton), error (stub error + 重试), poll-error (warning row + 刷新), used, expired, unavailable, not-started, not-mine, missing-param, login-pending, revoked (seal 撤), disabled (联系客服).

### points-history · 积分明细 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Focal | — | 1,240 当前积分 big number (rolling) | affectui · Stat Card; bencho · Rolling counter | `.contentTransition(.numericText())` |
| Filter | Chips | Segmented 全部 / 获得 / 使用 | iOS segmented | `Picker(.segmented)` |
| Rows | Bordered cards | Month headers + inset rows: reason, time; trailing +10 (jade) and 余额 | kobra · Item | `List` sections |
| More / end / refresh-fail | Text button / toast | Plain 加载更多 → 没有更早的记录了; warning row with 重试 | — | inline |
States: normal, income, loading, empty (seal 分), error, signed-out, income-empty, expense-empty, more, end, refresh-fail.

### withdraw-history · 提现记录 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Summary | — | Stats 累计到账 / 处理中 | affectui · Stat Card | `Grid` |
| Rows | 提现到银行卡 + coloured text | 提现到微信 rows: WeChat icon, date; trailing amount + dot-and-word (处理中 / 已到账 / 未成功 · 已退回) | kobra · Item, Badge | `List` |
States: normal, loading, empty (去提现 = back to 提现), error, more (加载更多 appends 2 rows), more-error (footer error + 重试), signed-out, no-permission.

### withdraw-apply · 提现 — class S (owner #5)
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Balance | Gradient card | Big ¥320.00 可提现 + stats 待结算 / 累计收益 | affectui · Stat Card | `Grid` |
| Info box + 3 numbered steps | Blue info box + hand-drawn steps | Contact row 城瘾客服 · 微信号 chein-kefu (copy) + numbered Workflow timeline (添加微信 → 核对 → 客服转账，App 内不发生转账) | affectui · Workflow Run Timeline; kobra · Item | `List` rows |
| Stages | Row → sheet | ⓘ 资金阶段 → sheet | DESIGN-STANDARD §1 | info sheet |
| CTA / sheet | 联系客服提现 → text sheet | CTA → sheet with WeChat QR (kobra dot QR), WeChat ID, 复制微信号, 在 App 内留言 | kobra · QR Code | `.sheet` with QR |
States: normal, cs (sheet opens), loading, error, empty (¥0.00 + ContentUnavailableView), signed-out.

### published-coupons · 发布的优惠券 — class S (merchant states light)
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Summary (merchant) | Two tiles | Stats 累计领取 / 累计核销 / 核销率 | affectui · Stat Card | `Grid` |
| Batches | Cards with grey pills | Rows: icon, name, type · 已领 n/m; trailing dot + word (发放中 / 已结束 / 已失效 / 已停发) | kobra · Item, Badge | `List` |
| Detail sheet | Paragraphs + red button + caption | Title, dot + type, stats 已领取 / 剩余, one progress bar, key-value rows (批次券码 copies), destructive row 停发 → alert, footer line | boardui · Agent progress; kobra · Item | `.sheet` + `LabeledContent` + `.alert` |
States: normal, merchant (light), loading, empty (seal 券), error, bad-response, signed-out, denied (→ 我的优惠券), denied-merchant (light, 切换账号), stopped, stop-failed / stop-unknown (warning row), detail (sheet opens).

### invoice-list · 我的发票 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Filter | Chips | Segmented 全部 / 处理中 / 已开具 / 已驳回 / 已撤回 | iOS segmented | `Picker(.segmented)` |
| Rows | c7 items | Rows: 抬头, 单位/个人 · date; trailing amount + dot status | kobra · Item, Badge | `List` |
| Bottom | 管理抬头 + 申请开票 pair | Toolbar 抬头; one CTA 申请开票 | — | toolbar + `.glassProminent` |
| Recovery | Grey card | Warning row with 查询 / 再查 | — | inline |
States: normal, loading, empty, filter-empty, error, signed-out, unavailable, unknown, notfound.

### invoice-apply · 申请开票 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Title | Header + card | Section 抬头: row → picker sheet (radio rows + 管理发票抬头) | kobra · Form, Combobox | `Picker` / `.sheet` |
| Orders | Radio rows in grey groups | Section per issuer with 全选 trailing; multi-select rows with check circles; blocked group dimmed + footer | kobra · Multi Select | `List` edit-mode selection |
| Amount | Two rows | LabeledContent 已选订单 / 合计 + footer | kobra · Form | `Section(footer:)` |
| Errors | Grey cards at bottom | Warning row at the top with the fix action | kobra · Form validation | inline |
States: normal, loading, error, signed-out, unavailable, no-title (新增抬头 row + red footer), empty, submitting (then back to list), failed, max, unknown.

### invoice-detail · 发票详情 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Header | Grey notice card | Big amount + dot status + one line | affectui · Stat Card | `Text` largeTitle |
| Progress | — | Timeline 提交 → 开具中 / 驳回 / 暂停 / 撤回 → 开具 | affectui · Workflow Run Timeline | `List` |
| Info | Grey rows | Key-value rows (驳回原因, 抬头, 税号, 开票单位 → club, 发票号 copy) | kobra · Item | `LabeledContent` |
| Actions | Stack of outline buttons | Destructive row 撤回申请 → alert; 联系客服 row; CTA 重新申请 on rejected | — | `.alert`, rows |
States: normal (开具中), issued, rejected, paused, cancelled, cancel-pending (warning row + 刷新), loading, error, signed-out, unavailable, missing-param.

### invoice-titles · 发票抬头 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Rows | Name + 编辑 text button + × delete | Rows: icon, name, type · masked tax ID, 默认 tag; tap → edit (delete lives in edit) | kobra · Item | `List` + `NavigationLink` |
| Add | Bottom button | CTA 新增抬头 | — | `.glassProminent` |
States: normal, loading, empty, error, signed-out, unavailable, unknown (warning row, rows locked).

### invoice-title-edit · 新增 / 编辑抬头 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Fields | Bordered c7 fields with labels above | Segmented type; inset rows label + right-aligned field (no borders); footer helper / validation | kobra · Form, Input | `Form` + `TextField` + `Section(footer:)` |
| Default | Toggle card | Toggle row | — | `Toggle` |
| Delete | (on list) | Destructive row → alert (edit only) | — | `.alert` destructive |
States: normal, edit, loading, error, signed-out, unavailable, submitting (then back to titles), failed (footer error), unknown (warning row, locked).
