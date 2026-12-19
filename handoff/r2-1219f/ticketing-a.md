# R2 · ticketing-a — page rebuilds (owner-1219f)

File: `proto/pages/ticketing-a/zzz-r2-1219f.js` (loads after the folder's page files; replaces each `render`, keeps `states`,
sheets and the original actions; where an original action wrote old markup it is replaced in this file:
`A.refreshCo`, `A.refreshPick`, `pp-tick`, `pay`, `pay-go`, `consent-alert`, `pk-*`, `pass-buy`, `gift-claim`, `input:code`).
Own CSS prefix `r2ta-` (the topic-template agent already uses `r2a-`). Checked: every state zh, normal state en,
0 console errors, scrollWidth 402 everywhere, last element reachable above the bottom action.
Flow checked by clicks: activity-detail → pick 双人票 → checkout → participants sheet → pay sheet (Apple Pay) → result seal → checkout-success; official-detail check-in ticket → code sheet (30 s refresh) → 刷新签到状态 → checked-in.

### activity-detail · 活动详情 — class H
| Part | Before | After | Source (§7 site · component) | iOS equivalent |
|---|---|---|---|---|
| Hero | full-bleed photo + gradient + badge | perforated stamp cover, 夜 seal, status dot · category kicker, serif title, date | direction A stamp; kobra · Badge (dot + word) | content layer under clear nav bar; hero title glides into the inline title |
| Stats | 4-row key/value table | 已报名 / 评分 / 起价 grid | affectui · Stat Card | `Grid` of value + label |
| My trip (joined / ended) | none | 报 · 验 · 夜 · 终 seals (1 or 4 stamped, stamp-in) | bencho · Progress tracker as seals | content (H) |
| When and where | table rows | inset list: date + deadline, meeting point (action sheet: map / Apple Maps / copy), topic route → topic-detail | kobra · Item | `List(.insetGrouped)` + `confirmationDialog` |
| About | grey paragraph | body text (real copy) | — | `Text` |
| Organizer / host | custom row | avatar row → friend-profile / merchant-intro | kobra · Item, Avatar | `NavigationLink` row |
| Going | 8 initials + count | avatar group 5 + “+13” → sheet of people | bencho · Avatar group | `HStack(spacing:-8)` + sheet |
| Play templates | cards | image rows → template-detail | kobra · Item | `NavigationLink` rows |
| Tickets | bordered cards with expand | radio list (price trailing, “剩 6 张”, sold-out dot, passed dimmed); sold out → waitlist dialog | kobra · Item + Badge | `List` selection with checkmark |
| Reviews | score + cards | big 4.8 + stars, avatar rows with stars/time; 写评价 in section header; review sheet restyled | affectui · Stat Card, kobra · Item | `List` + sheet `Form` |
| Owner cancel | inline red form | sheet: reason field + ⓘ rules + destructive button | affectui · Form Field, bencho · Inline confirm | sheet + `.alert(role:.destructive)` |
| Bottom action | share + 立即报名 (disabled until pick) | one primary “报名 · ¥68” (price follows the pick); share moved to ⋯ menu | — | `.safeAreaInset(edge:.bottom)` + `.glassProminent` |
States: normal (pick + sign up), joined (seals 1/4, 查看报名), sold-out (加入候补 → checkout sold-out), ended (seals 4/4, 查看足迹), cancelled (inline status → refund), owner (取消活动并退款 → sheet), gate (members-only CUV → club), loading (skeleton), error, empty (CUV → activity-list), missing-param (CUV), no-tickets (inline status + disabled CTA), cancel-blocked (inline status 重新检查 + owner CTA), review-failed (inline retry row in reviews).

### official-detail · 官方活动 — class H
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Hero | full-bleed photo, chips | stamp cover 3:2, 夜 seal, status dot · 城瘾官方 · 城市探索, serif title, 12.01–12.31, location → roam-map | direction A stamp | content under clear nav |
| Inline status | disabled-button reason line | one status row per state (paused / settling / offline / invalid / blocked / ended / soon / wait-start) | kobra · Badge | `LabeledContent` row |
| Stats | horizontal scroll table | 参与 / 任务 or 我的进度 / 剩余 | affectui · Stat Card | `Grid` |
| Event steps | c7 horizontal stepper | 报 · 签 · 开 · 联 seals, current ringed in cinnabar | bencho · Progress tracker (as A seals) | content (H) |
| Check-in | row + grey lines | bencho Ticket: bib A-128, window, meet; stub = QR (open) / lock (soon, closed) / 到 seal stamped (checked-in); tap → code sheet; rules behind ⓘ | bencho · Ticket, kobra · QR Code | sheet with `CIQRCodeGenerator` image |
| Code sheet | c7 ticket on grey | same ticket on A card, draining 30 s bar, 更换签到码 / 刷新签到状态 as list rows | bencho · Ticket, kobra · QR Code | `.sheet` + `.presentationDetents` |
| Meet and contact | rows + grey disclaimer | 导航 / 拨打 rows; dial disclaimer behind ⓘ | kobra · Item | `List` + `Link(tel:)` |
| Highlights | cards | horizontal stamp strip | direction A stamp | `ScrollView(.horizontal)` `.viewAligned` |
| Tasks | numbered rows | timeline with seal nodes, status dot + word, topic-miss warn node | affectui · Workflow Run Timeline | `List` rows with state symbols |
| Leaderboard / rewards | table rows, emoji | avatar rows + rank badge; reward rows (medal / sparkle) → alert | kobra · Item | `List` |
| Collective | % + bar + grey text | big 37% + bar + ⓘ rules | affectui · Usage Meter | `ProgressView(.linear)` |
| Organizer, recovery, policy | card with paragraphs | host-console row; recovery action rows + ⓘ; safety checkbox row | kobra · Item | `List` |
| Bottom action | share + CTA + reason | one primary per state (报名, 出示签到码, 开局, disabled labels) | — | `.safeAreaInset` button |
States: all 32 — normal, joined, ended, loading, error, refreshing (live dot), missing, unavailable, network, data (CUVs), paused, settling, offline, invalid, soon, wait-start, unsupported, theme, explore, blocked, policy, recovery, organizer, collective, collective-plain, topic-miss, checkin-soon, checkin-open, checkin-code (opens code sheet), checked-in (到 seal stamps on the ticket), checkin-closed, contact-host (call alert).

### checkout · 结算 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Notices | “每单 1 张票” paragraph, coloured banners | status rows only when needed (submit-failed, already, pay-unavailable, nonrefundable, member price); one-ticket and refund rules behind one ⓘ | kobra · Badge, Item | `LabeledContent` / ⓘ sheet |
| Activity | thumbnail block | image row → map action sheet | kobra · Item | `NavigationLink` row |
| Participants | header + text list + error box | section with n/need, person rows → picker sheet, “选择参与人” row (red when missing) | kobra · Item | `List` + sheet |
| Waitlist | card with paragraphs | rows: status, 加入候补 (tinted), 刷新状态, 退出候补 / 放弃名额 (red); 15:00 countdown kept | kobra · Item | `List` |
| Price | table with radio | ticket row (→ ticket sheet when several), 积分抵扣 system toggle, 优惠码 row → sheet, total row (big) | kobra · Item | `List` + `Toggle` + sheet `TextField` |
| Family ages | select rows | rows with menu pickers + ⓘ rules | kobra · Form | `Picker(.menu)` |
| Consent | radio line in the dock | checkbox row; shakes red when missing | affectui · Form Field | `Toggle(.checkbox-like)` row |
| Bottom | sum + 付款 | one primary “付款 ¥68” / “免费报名” / disabled label | — | `.safeAreaInset` |
| Pay sheet | WeChat / Apple Pay radios + 确认支付 + 取消支付 link | big amount, Apple Pay / 微信支付 radio rows, system white Apple Pay capsule (or 微信支付 button); Close ✕ is the cancel | NATIVE-RULES §2 Pop-up purchase | `PayWithApplePayButton` |
| Result sheet | ring icons | spinner → 成 seal stamps in + serif 支付成功; fail = red ✕ + 好 | transitions.dev · Success check | sheet |
States: normal, unchecked, no-participant, participant-error (retry row), free (¥0 → 免费报名), loading, error, submit-failed, paying, failed, pending (dialog), nonrefundable, sold-out, waitlist, offered, closed (CUV 看看其他场次), already, gate, missing-param, quote (spinner, auto → normal), quote-refused (CUV), price-changed (dialog), pending-order (dialog), pay-unavailable, family, member-discount.

### checkout-success · 支付成功 — class H (signature moment)
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Moment | green check ring + confetti | serif 支付成功 / 报名成功, the activity seal stamps onto the ticket | direction A stamp moment | content + `.sensoryFeedback(.success)` |
| Ticket | white stub card | bencho Ticket (ticket type × n, name, time · meeting, guests, entry) with QR stub → ticket-detail | bencho · Ticket, kobra · QR Code | `NavigationLink` |
| Order | group cells | LabeledContent rows (copy no., paid → order, guests, meeting point) | kobra · Item | `LabeledContent` |
| Actions | 5 stacked buttons | 接下来 list (teammates, calendar, share) + one primary 查看票夹 | — | `List` + bottom button |
States: normal, free.

### participant-pick · 参与人 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| List | radio rows + edit | checkmark rows, edit pencil trailing | kobra · Item | `List(selection:)` |
| Counter / max | banner | one footer line | — | section footer |
| Add | secondary button | accent 新增参与人 row + nav “+” | kobra · Item | toolbar `+` |
| Form sheet | bordered fields | inset label/field rows, inline error, 保存, red delete row | kobra · Form, Input | `Form` + `TextField` |
| Confirm | button | primary 确认 · n/need | — | bottom button |
States: normal, max, empty (CUV + add), loading, error.

### market · 通行证 (retired) — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Title | 通行证（已退役） | 通行证 (已退役 only in the review title) | — | large title |
| Balance | gold gradient card | stats: 积分 320 → points history, pass status | affectui · Stat Card | `Grid` |
| Tabs | seg | segmented control 可购买 / 我的订单 / 礼品 | iOS segmented | `Picker(.segmented)` |
| Products | cards | 证 seal row (30-day pass), image rows with price, 更多 rows | kobra · Item | `List` |
| Orders / gifts | cells | rows with status dot + word + date, amount trailing | kobra · Item + Badge | `List` |
States: normal, loading, error, empty (per tab CUV), signed-out.

### market-pass · 通行证详情 (retired) — class H
Hero stamp + 通 seal; inline status (unavailable / requote / checkout); kv 通票; 给谁用 segmented (gift); playable works rows; price kv; bottom: points (glass) + 支付 ¥69 (primary). Gift-done sheet: stamp + 礼 seal, 发给好友 / 稍后再发. Purchase goes straight to pass-reveal (old gold overlay removed).
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Pass art | gold 3D card | stamp cover + seal | direction A | content |
| Facts / price | table rows | LabeledContent | kobra · Item | `LabeledContent` |
| Buy | two stacked buttons + note | glass points + primary pay | — | bottom bar |
States: normal, gift, signed-out (登录后购买), unavailable, requote, checkout, loading, error, missing-param (CUV → market).

### market-pass-order · 通行证订单 (retired) — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Summary | first table row | big ¥19.90 + item + status dot | affectui · Stat Card | header |
| Refund progress | text rows | timeline 提交 → 审核 → 退回 | affectui · Workflow Run Timeline | `List` timeline |
| Order facts | rows | LabeledContent (copy order no., 申请复核 → chat) | kobra · Item | `LabeledContent` |
| Refund form | inline field + 取消 button | step 2 in place, nav back chevron → normal, reason field with counter, 提交申请 | affectui · Stepper Form, Form Field | `NavigationStack` step |
States: normal (ⓘ 24-hour rule, 申请退款), pending (close timer, 取消订单 red row, 继续付款), refund-form, refunding, refunded, refund-rejected, loading, error, missing-param, signed-out.

### market-membership · 城瘾30天通行证 (retired) — class H
Key sprite framed as a stamp, 证 seal stamps in when active; stats + bar (18/30 天); plan radio rows (最划算 badge); includes kv; consent + 开通 in the bottom inset.
States: normal, active, not-open (CUV), merchant (CUV → merchant-intro), loading, error.

### market-library · 游戏主题库 (retired) — class S/H
Segmented 全部 / 城市定向 / 自由探索; 2-column grid of stamp covers with title, one line, dot + word (¥0 可玩 / 需通行证) → topic-detail.
States: normal, loading, empty, error.

### market-gift · 领取礼品 / 兑换码 (retired) — class H
Gift: stamp + 礼 seal, from 阿柚, serif title, kv, 领取; claimed: 领 seal stamps in, 查看; code mode: big centred field + 兑换 (enabled on input); redeemed: 兑 seal stamps in.
States: normal, claimed, failed (CUV), unknown (status row), code, missing-param.

### pass-reveal · 通行证开场 (retired) — class C
Owner's key frames kept; gradient re-toned to paper → cinnabar, 钥 seal over the eyebrow, serif headline, system primary button, 跳过 kept.
States: normal (animation), active, merchant (CUV).

### official-inbox · 官方活动邀约 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Invite card | text blocks + role paragraph | role seal (协/商/主) row, status dot, 职责 / 时段 / 名额 rows, one summary line, 拒绝 (tinted) + 接受职责 (primary) | affectui · Decision Card | sheet-free `List` section |
| Role notes | paragraph per card | one ⓘ 角色说明 | — | info sheet |
| Withdraw / organizer | button / grey text | red row / one footer line | kobra · Item | destructive row |
States: normal, loading, error, empty (CUV), signed-out, refreshing (live dot), submitting (busy buttons), action-error (red dot + 重试).

### official-mine · 我发布的 — class S
Events: image rows with status dot → official-detail; 主办控制台 row. Notices: card with megaphone row, 3-stat grid (128 / 40 / 3), ⓘ all 8 delivery numbers, 安全恢复原投递 row (dialog); stats state shows all 8 numbers; recover-error red dot.
States: normal, loading, error, no-permission (R.noPerm), empty (CUV → publish-activity), refreshing, recover-error, stats.

### official-organizer · 主办控制台 — class S
Event row → official-detail; 发布: check status row + 发布活动 action row (disabled with reason in the row); 暂停: four cards with filter chips + note field, red 暂停活动 row; paused: risk note + 恢复活动; 联络与签到: kv, code field, 扫描 / 核验 / 保存 rows, ⓘ notes. Privacy sheet restyled (rows + 同意并继续 / 暂不同意).
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Pause presets | grey chips | filter chips, single-select per group | kobra · Filter Chips | `Toggle(.button)` / `Picker` |
| Actions | stacked buttons | action rows (accent / red) | kobra · Item | `Button` rows in `Form` |
States: ready, loading, missing, denied, error, account, blocked, unknown, paused, form-error, submitting, success, recovery.

### participation-list · 我的参与 — class S
Segmented filter; rows with cover, name, type · date, status dot; tap → detail sheet (stamp, title, 报名凭证 / 完整详情 / 我的角色卡). The old in-content back/✕ header in the sheet is gone (framework Close).
States: normal, detail (sheet), loading, empty (CUV → activity-list), filter-empty, refreshing, error, signed-out.

### participation-detail · 参与详情 — class H
Stamp hero + 圣 seal; stats 用时 / 名次 / 印章; 角色与成绩 rows (侦 seal → character, orient-score, free-explore in links); route timeline (5 stops) + prize row; 现场与自助 rows (核销码 ticket sheet, 扫场地码, 修改报名信息, 联系客服, red 取消报名); ⓘ leave rules; one primary (开始游戏 / 去修改 / 核验扫码).
States: normal, completed, soon, cancel, modify, host, links, entry-error, loading, error, missing-param, cancel-confirm (alert), cancelled (CUV → order).
