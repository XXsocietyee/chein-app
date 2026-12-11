# vf 12-11 — tickets & purchase pages: visual fidelity with the mini-program

Lane `vf-tickets-purchase` (brief: `docs/cloud-1209/vf-tickets-purchase.md` on `cloud/1209-briefs`). 16 rows, 13 Swift files. Per slice: (1) MP value → native before → native after, (2) pop-up inventory, (3) page-map note, (4) gates and open items. MP paths are relative to `XXsocietyee/chengyin` master `chengyinhub-xcx/`. "base" = `parity/g11-integrated` at e48815043.

Slice gate notes below were taken while the other slices were still being edited; the final whole-tree gate run is in the PR body (every count equal to base).

## Slice activity-detail — pages/activity/detail/index → App/ActivityDetailView.swift

The MP page is a shell: cy-nav-bar (plain) + cy-page-title 活动详情 + `subpackageMember/components/cy/scene-play-activity-detail`.
The rows below cite that component (wxml = index.wxml, wxss = index.wxss). Token values in "after" are what CYDS carries once PR #294 lands.

### 1. Per-row metrics
| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| page bg | `--cy-color-bg-page` #000 (pages/activity/detail/index.wxss:3) | CYDS.Tone.bg | unchanged (CYDS.Tone.bg, flat) |
| nav | plain nav + page title 活动详情 (index.wxml:5-6) | inline title, transparent edge, hero under the bar (`ignoresSafeArea(.top)`) | inline title 活动详情 + cyTransparentEdgeNav. Content now starts below the bar; no full-bleed. Large titles are lint-banned on pushed pages |
| hero | inset card, radius-lg 32rpx, min-h 360rpx, surface-subtle under the cover, scrim 0→.78 from 25%, copy padding space-4, gap space-1 (wxss:161-167) | CYFullBleedHero 400/460pt full-bleed with progressive blur | inset card: CYDS.Radius.card, min 360rpx (rpx helper), CYColor.bgSurfaceSubtle, `.cyMediaScrim(.bottom, extent: .75)`, padding x4, gap x1, padded pageX |
| hero badge | cy-badge status (wxml:18) | CYStatusChip, or a custom glass capsule when ended | CYStatusChip for every state (ended = neutral); id `activity.detail.state` |
| hero title | page-title 58rpx / 700, #FFF (wxss:166) | `.display` | `.cyText(.pageTitle, weight: .bold)`, Tone.onMedia |
| hero date | caption 22rpx, opacity .86 (wxss:167) | `.meta` .85 + ExploreStartsInLine countdown | `.caption` .86. The countdown line is removed (the MP has none). The add-to-calendar button is kept |
| section rhythm | `.activity-section` margin-top space-4; title section-title 36rpx/700 text-primary, mb space-2 (wxss:172-173) | every block a CYGroupedSectionCard (#1C1C1E card, pad x4, small grey meta title) | VFActivityDetailSection: no card, `.sectionTitle` bold Tone.text, x2 under the title, stack spacing x4 |
| cancelled block | danger 1rpx border, danger-soft fill, radius-lg, pad space-3, gap space-1; title card-title 700 danger; reason body primary; sub caption secondary (wxss:168-171) | grouped card with an xmark Label in headline | matches the MP: CYColor.dangerSoft fill + dangerText 1rpx strokeBorder, radius card, pad x3. Subtitle keeps `.font(.footnote)` because test_g2_pages_player asserts it |
| meta card | surface-subtle, radius-lg; rows pad space-3, 1rpx border-subtle rule, body; key text2, value text-primary right-aligned (wxss:174-179) | CYGroupedSectionCard, no dividers, link-blue values, 分类 hidden when there is no category | VStack(spacing 0) on CYColor.bgSurfaceSubtle with radius card. Each row: pad x3, 1rpx Tone.hairline rule, min 44pt. 分类 always shows (`—` fallback). 集合点 link is primary ink and underlined. 查看路线 is primary ink + chevron |
| about | text body / text2 / leading normal, no card (wxss:180) | card, Tone.text | no card, `.body` Tone.text2 |
| people / plays / reviews | titled sections on the page | inside cards | VFActivityDetailSection (no card). Their inner rows are drawn by shared files I do not own (ActivityPeopleSection, ActivityAssociatedPlaysSection, ActivityReviewsSection) |
| ticket cards | pad space-3, 2rpx border-subtle, radius-lg, surface-subtle, gap space-2 (wxss:195-196) | rows inside one card, no borders | each ActivityTicketRow wrapped as an MP ticket card: pad x3, 2rpx hairline strokeBorder, radius card, CYColor.bgSurfaceSubtle |
| empty tickets | cy-empty sm 暂无票种 (wxml:102) | bodyCompact text2 | centred body text3 with x4 vertical padding |
| 写评价 | cy-btn secondary sm (wxml:108) | secondary CY button with a pencil icon | secondary CY button, text only |
| review note | — (MP hint lives in the form) | star Label | caption text3 (kept: the native-only points note) |
| action row | in flow after the last section, margin-top space-5, gap space-2; 分享 secondary (icon + 分享, btn-h, btn radius) + main button flex 1 (wxss:243-248) | pinned cyBottomCTA: glass share circle + pill | in flow at the end of the scroll: `.cy(.secondary)` Label 分享 (`activity.tile.share`, a11y label `activity.share`) + registrationAction at maxWidth. Spacing x2, top x6 total. The pinned bar and its 148pt bottom inset are removed |
| host cancel button | cy-btn variant=danger (wxml:150) | `.cy(.secondary)` with role destructive | `.cy(.destructive)` (solid danger with #294) |
| main button | cy-btn primary (wxml:151-153) | CYPillButton | unchanged CYPillButton. Inside a page it takes radius btn 24rpx via #294 |
| loading | cy-skeleton detail (wxml:2) | CYSkeleton(.detail) | unchanged |
| error | cy-error 活动详情无法打开 · 重新读取 (wxml:3) | ContentUnavailableView + CYStateActions | unchanged (copy already matches) |
| cancelled / missing / gate | cy-empty lg (wxml:5-10) | ContentUnavailableView variants | unchanged (copy already matches) |

### 2. Pop-up inventory (App/ActivityDetailView.swift)
| file:line | kind | tier before | after |
|---|---|---|---|
| 63 | guest LoginView `.cySheet` + large detent + grabber | T2 layered sheet | unchanged |
| 280 | signUpToast `.cyToast` | T5 island toast | unchanged |
| 282 | share composer `.cyCardSheet` + CYFloatingCard | §10.1 floating card | unchanged |
| 332 | review composer `.cyLayeredSheet([.large])` | T2 | unchanged |
| 734 | host cancel (city list) `.cyLayeredSheet` | T2 | unchanged |
| 940 | host cancel (footer) `.cyLayeredSheet` | T2 | unchanged. Its host button is now in the scroll flow, not the pinned bar |
| 306/319/338/351/355/365 | navigationDestination pushes | push | unchanged |

### 3. page-map.csv note
pages/activity/detail/index: "vf 12-11: MP inset hero card (radius-lg, 360rpx, scrim, page-title 700 / caption .86), flat titled sections (no grouped cards), surface-subtle meta card with 1rpx row rules and 分类 always shown, MP ticket cards (2rpx hairline), danger-soft cancelled card, in-flow action row 分享 (secondary) + main button, danger host-cancel button; ExploreStartsInLine dropped."

### 4. Gates / notes
- check_design_consistency PASS. check_v3_standard PASS (all 0). check_typography_lint PASS (raw text style 8, the same as base). check_l10n PASS (no new CJK literals, no new keys). check_locale_format PASS.
- check_design_lint FAIL comes from other files: PublisherLifecycleViews footer bar and RegistrationSheetView .borderless. None of its hits are in this file.
- check_a11y_lint FAIL: 66 hits repo-wide, none in this file.
- check_swift_syntax cannot run (missing tree-sitter dependency).
- ContractChecks that read this file: run on base and on this tree, the failure sets are identical. Base had 31 failed. The one new failure (test_g2_pages_player copy) is fixed. No new failures.
- New keys: none. The keys file is `{}`.
- Not verified: compilation, since there is no Xcode. APIs used were checked in the repo: cyMediaScrim, CYColor.bgSurfaceSubtle/dangerSoft/dangerText, CYDS.Tone.onMedia/hairline, `.cy(.destructive)`, `cyText(.pageTitle/.sectionTitle/.cardTitle, weight:)`, View.underline (iOS 16+). The rpx helper uses UIScreen.main.
- Left as is: the inner look of the shared section views (people avatars, review head score in data-xl, associated-play node cards, ticket "查看阵容" row). They live in App/ActivityPeopleSection.swift, ActivityReviewsSection.swift, ActivityAssociatedPlaysSection.swift and ActivityTicketRegistrantRows.swift, which are outside this slice. To finish the match: review head = score `.dataXL` + "N 条评价" caption text3 on one baseline row with 写评价 at trailing; comment cards = surface-subtle, radius-lg, pad space-3; associated plays = surface-subtle 104rpx node cards with an 88rpx radius-md thumbnail; host row = 72rpx avatar + name body 650 + role caption text3, no system Section headers.
- The city-orientation variant (`cityEventDetail`, NativeR2Flags) is untouched.

## Slice `registration` — MP pages/activity/baoming/baoming → App/RegistrationSheetView.swift

File changed: `App/RegistrationSheetView.swift` only (+350 / −177 lines vs base). No new keys (keys file `{}`).

### 1. Per-row table (baoming.wxss = W, baoming.wxml = X)

| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| Page bg | `--cy-color-bg-page` #000, no cards ("全部去掉灰卡", W:20-24) | black page with every section in a CYGroupedCard (#1C1C1E, 16 radius) | black page, **no cards**; rows sit on the page |
| Nav | cy-nav-bar title 结算 (X:10) | inline title `registration.form.title` = 结算 | unchanged (already MP) |
| Section title | `.sec-title` 36 rpx / 700 / primary, line 40 rpx (W:104-110) | 13 pt footnote medium, text2, with an SF icon (E1IconHeader) | `.cyText(.sectionTitle, weight: .bold)`, CYDS.Tone.text, no icon |
| Section gaps | title → rows `--cy-space-4`; section → section `--cy-space-7` 80 rpx (W:105) | 8 pt / 24 pt | 16 pt (Space.x4) / 40 pt (rpx 80) |
| First section top | `.set` margin-top `--cy-space-4` (W:31) | 8 pt | Space.x4 |
| Row (`.setly_li`) | 28 rpx primary, padding 24 rpx vertical, no lines (W:197-205, 239-243) | 17 pt body in card, 16 pt h-padding | `.bodyCompact` (28 rpx on #294), 12 pt vertical, 0 h-padding, no lines |
| 参与人信息 title | 36 rpx/700 + red `*` (`.form-required`) + arrow-right tertiary, whole line taps the popup (X:31-34, W:34-50) | icon header "参与人信息"; separate "已保存的参与人 >" row | title + danger `*` + tertiary chevron; tappable (opens the same sheet) when participants exist |
| Selected participant | name + phone, 28 rpx / 700, text-secondary, 32 rpx apart (W:62-73) | LabeledContent row with label, value right, chevron | name + masked phone left, bold, text2, Space.x4 apart, no label/chevron (a11y label kept) |
| 已报名 strip | success-soft bg, radius-md, 24/32 rpx pad, 28 rpx/600 success text + 22 rpx blue link (W:388-405) | card row: Label with seal icon (cardTitle) + NavigationLink row | one success.opacity(.14) strip, Radius.inner, text success semibold, link caption CYDS.Tone.link right |
| 活动信息 | no card; poster 160×120 rpx radius-sm; text 32 rpx right; name 32 rpx bold 2 lines; time / 集合点 / 地点 22 rpx text2 with tertiary poi icon (W:118-190) | #1C1C1E card, 16 pt padding, 72×72 poster, calendar/flag icons, venue in link blue | no card; 80×60 pt poster, 8 pt radius; 16 pt gap; cardTitle bold; date (no icon), meeting point + venue caption text2 with tertiary pin icon; venue still opens Maps |
| Fee deductions | `-¥` in text-secondary, never red (W:247-256) | primary | CYDS.Tone.text2 |
| 总计 | stacked: 24 rpx secondary label over 56 rpx / 800 amount (W:208-227) | LabeledContent row, cardTitle | stacked VStack: `.meta` text2 label, `.display` heavy amount |
| 候补状态 | status 28 rpx/600 (offered = success), text 22 rpx secondary, actions blue text links 28 rpx (W:430-458, 513-523) | plain texts, refresh = secondary pill, 退出候补/放弃名额 red buttons | status bodyCompact semibold (offered success), detail caption text2, 刷新状态 / 退出候补 / 放弃名额 = link-blue text buttons ≥44 pt (dialog still destructive) |
| 优惠码 row | label left, 60 rpx input ≤300 rpx right-aligned on surface-subtle radius-sm + 60 rpx pill 使用, error 22 rpx danger right (W:461-500) | full CYField with label + full-width 52 pt secondary button | MP row: label, 30 pt right-aligned field (white 8 %, 8 pt radius, max 150 pt, 32-char cap), 30 pt capsule 使用 (44 pt hit), error caption danger right |
| 优惠码 applied | `.pm-applied` surface-subtle radius-md card, 44 rpx success seal, 28 rpx/600 title, 22 rpx success saving, 56 rpx round ✕ (W:595-660) | seal icon + texts + xmark.circle.fill | MP card: white 8 % fill, Radius.inner, 22 pt success seal with check, success saving line, 28 pt round clear on white 8 % (44 pt hit) |
| Bottom bar | `.bmbottom` page-black, no top rule, 20 rpx top, `--cy-space-3` bottom (W:258-270, 300-304) | hairline Divider on top, 12/8 pt padding | no Divider, 10 pt top, 12 pt bottom |
| 商家暂停营业 | warning-soft strip, radius-md, 16/24 rpx, 24 rpx warning text centred (W:280-289) | warning Label with triangle icon, left | centred `.meta` warning text on warning.opacity(.18), Radius.inner |
| Consent | 22 rpx primary text (W:351-358) next to a circle check | text2 until checked | always primary (Toggle kept — UI tests read `switches["registration.form.consent"]`) |
| 合计 | amount 46 rpx / 800 on top, 合计 22 rpx secondary below (W:318-332) | 合计 above, numericTitle bold amount below | amount first `.sheetTitle` heavy (44 rpx on #294, nearest token), 合计 caption under, 2 pt gap |
| Pay CTA | cy-btn primary, flex 1 (X:387) | CYSubmitButton primary full width | unchanged |
| 选择参与人信息 sheet | cy-sheet; `.address-item` 112 rpx rows, 1 rpx border-strong under each, name 28 rpx/600 + phone 22 rpx text2, 40 rpx radio (filled primary + inverse dot) (W:75-82); footer primary 管理参与人信息 | rows in CYGroupedCard, checkmark.circle icons | flat rows, 56 pt min, white-16 % hairline, MP radio dot (`RegistrationMPRadioDot`); footer unchanged |
| 选择票种 sheet | cy-option-sheet: flat 112 rpx rows, divider, 28 rpx label, 40 rpx radio dot; disabled rows 40 % (option-sheet wxss) | stacked #1C1C1E cards, stroke when selected | flat 56 pt rows with hairline, bodyCompact title/price, MP radio dot, unavailable at 0.4 opacity |
| Loading / error / empty | cy-skeleton, cy-inline-error, cy-error fill, cy-empty 暂无可用票 / 报名已截止 | CYLoadingStateView / CYInlineError / ContentUnavailableView | unchanged |

### 2. Pop-up inventory (RegistrationSheetView.swift)

| file:line | kind | tier before | after |
|---|---|---|---|
| :225 `.cyLayeredSheet($showingTicketSheet)` 选择票种 | option sheet | T2 layered sheet | T2 (rows restyled flat, MP radio) |
| :226 `.cyLayeredSheet($showingParticipantSheet)` 选择参与人信息 | list sheet + footer | T2 | T2 (rows restyled flat) |
| :606 `.cyRevolutConfirmModal` 本单不可退 | confirm | T1 float card | T1 |
| :623 `.cyRevolutConfirmModal` 确认报名 | confirm | T1 | T1 |
| :636 `.cyRevolutConfirmModal` 退出候补? | destructive confirm | T1 | T1 |
| :656 `.cyRevolutConfirmModal` 支付结果待确认 | info confirm | T1 | T1 |
| :220 `.cyToast` | toast | T5 island toast | T5 |
| :2380/:2390/:2398 `.cySheet(item:)` order sheets | detail sheets | T2 (.large) | T2 |
| :2411 `.cyLayeredSheet($showingAddParticipant)` | form sheet | T2 | T2 |

No new sheets, overlays, alerts or close buttons.

### 3. page-map.csv note

vf 12-11: baoming → RegistrationSheetView: cards removed (sections on black, 36 rpx/700 titles, 40 pt between sections, 12 pt rows, no lines); 参与人信息 title with red * and chevron opens the sheet; participant shown as bold secondary name + phone; 已报名 success-soft strip; 活动信息 without card (160×120 rpx poster, caption meta with tertiary pin); deductions secondary; 总计 stacked big amount; waitlist links blue; 优惠码 MP inline field + pill and pm-applied card; bottom bar without rule, amount above 合计, 商家暂停营业 warning-soft strip; ticket/participant sheets flat rows with MP radio dot.

### 4. Gates, unverified, left undone

- Ran in this branch and base. No hit in RegistrationSheetView.swift for check_design_lint (after replacing `.borderless` with `.plain`), check_design_consistency, check_v3_standard (PASS, same counts), check_typography_lint, check_l10n (PASS, CJK total 1745 = base), check_locale_format, check_a11y_lint, check_a11y. check_design_lint FAILs overall because of OfficialOrganizerConsoleView / OfficialPrivateViews / PublisherLifecycleViews (other slices).
- Contract tests that read this file (tools/check_contextual_flows.py + 15 Tests/ContractChecks/*.py): failing set identical to base (the failures already in base: accessibility_hardening_wave ×6, activity_registration_parity_w2_06 ×2 errors, g8 official list, global_chrome ×3, baoming_baoming catalog, check_contextual_flows ContextualTopicPicker).
- check_swift_syntax could not run (tree-sitter wheel hash mismatch here). No Xcode: compile-checked by reading only (signatures confirmed: `.cyText(_:weight:monospacedDigit:)`, `.buttonStyle(.cyPressable)`, `CYDS.Tone.*`, `CYDS.Size.touch/hairline`, `CYDS.Radius.inner`).
- Kept by design: consent and 使用积分 stay `Toggle` (UI tests query `switches[...]`; std rule says native Toggle) while MP draws circle checks; promo 使用 pill is secondary (raised) not MP's solid white, to keep one solid primary per screen; 合计 amount uses `.sheetTitle` (44 rpx) because no token gives 46 rpx and fixed sizes are banned; promo "laser ticket / dust" animation (pm-ticket, pm-chip, digit roll) not ported (particles are banned).
- Surface-subtle (#141416) has no CYDS token; drawn as `Color.white.opacity(0.08)` (≈ #141414 on black). If #294 adds a `surfaceSubtle` token, swap these two uses.
- Outside-file changes needed: none.

## Slice official-list-detail (vf-tickets-purchase lane)

Files: `App/OfficialEventsBrowserView.swift`, `App/OfficialEventDetailView.swift` (only these two).
Helpers: `fileprivate func vfOfficialListRpx(_:)` / `vfOfficialDetailRpx(_:)` = rpx x 0.5 (375 pt design width).
After PR #294, CYDS.Space.x1/x2/x3/x4/pageX = MP space-1/2/3/4/page-x, so those tokens carry the MP values.
No new catalog keys (every string reuses an existing zh+en key); keys file is `{}`.

### 1. Per-row metrics

#### pages/activity/list/index -> App/OfficialEventsBrowserView.swift

| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| nav bar | `cy-nav-bar title="官方活动"` centred, no actions (wxml:10) | `.cyLargePageTitle` (large left title) | `.appNavigationTitle("official.title")` + `.inline` + `.cyTransparentEdgeNav()` |
| page bg | `--cy-color-bg-page` flat (wxss:3) | CYDS.Tone.bg | unchanged (CYDS.Tone.bg, flat) |
| search | `cy-search` hidden on 我的 (wxml:14) | system `.searchable` drawer | unchanged |
| filter tabs | `cy-tabs variant=chip`: text pills, 14rpx x 28rpx pad, label 24rpx 400/500, idle `--cy-color-bg-elevated`, on = action-primary bg/fg, 16rpx gap; `.oe-tabs` pad 24/16rpx (tabs.wxss:177-205, wxss:27) | `CYChip` with SF icons, no idle fill | file-local `OfficialEventsFilterPill`: no icon, 7x14 pt pad, `.meta` regular/medium, Capsule on CYDS.Tone.card / accent+onAccent, 8 pt gap, rail pad 12/8 pt, 44 pt hit |
| summary row | caption tertiary, links caption text-primary + arrow, 88rpx hit, links -space-2 trailing (wxss:13-24,29) | `.meta` text2, links tinted, `HStack(spacing:2)` | caption text3; links caption CYDS.Tone.text, 4 pt gap, 44x44 hit, `-x2` trailing, row centred, 4 pt below |
| list | `.oe-list` pad space-2 page-x; card gap space-3 (wxss:32-34) | gap 16 pt | gap x3 (12 pt), top x2 |
| card shell | `cy-card cy-card--media`: elevated bg, card radius, pad 0, overflow hidden (wxss:34) | `CYPhotoCard` 4:3 with blurred overlay caption | cover-on-top card: CYDS.Tone.card, CYDS.Radius.card, clip |
| cover | 4:3, `--cy-color-bg-surface-subtle`, cover-route fallback (wxss:36,45) | same art, inside photo card | 4:3 on `palette.bgSurfaceSubtle`, same E1CoverArt fallback |
| body | `.oe-body` pad space-3 (wxss:47) | overlay caption | pad x3 below cover |
| title | card-title 32rpx 700, flex (wxss:49) | `.cardTitle` semibold, lineLimit(2) | `.cardTitle` bold, wraps |
| status | `cy-badge type=status` soft capsule, info/success/neutral, play icon if live (wxml:57) | glass capsule label | `CYStatusChip(tone: .info/.success/.neutral, systemImage: play.fill)` (MP capsule once #294 lands) |
| subtitle | label 24rpx tertiary, mt space-1 (wxss:50) | `.meta` 85 % white | `.meta` text3, mt x1 |
| gap row | label 24rpx warning, label 700 + reason inline (wxss:51-52) | caption + triangle icon | `.meta` warning, bold label + reason inline, no icon |
| meta row | mt space-2, label 24rpx; time warning 600, facts tertiary (wxss:53-55) | onMedia2, only countdown coloured | time piece warning semibold, rest text3, mt x2 |
| collective | 6 pt pill track border-subtle, text-primary fill, caption text-primary pct (wxss:58-61) | system `ProgressView` | custom 6 pt Capsule track (hairline) + text fill, caption text |
| empty | `cy-empty fill size=lg`, no card (wxml:39) | CYEmptyState inside grouped card | CYEmptyState centred, no card |
| loading / error | cy-skeleton feed-card x3 / cy-error 活动列表没能打开 | OfficialReadScreen | unchanged (OfficialReadScreen) |

#### pages/activity/official-detail/index (+ components/event-attendance) -> App/OfficialEventDetailView.swift

| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| page bg | `.od-page`/`.od-scroll` `--cy-color-bg-surface` (wxss:15-16) | CYDS.Tone.bg | `palette.bgSurface` (domain palette of viewerDomain) |
| nav | overlay nav over hero, title on scroll | transparent edge nav, inline title on scroll | unchanged |
| hero | 454rpx photo, scrim transparent 42% -> overlay, category tag (glass, 4rpx) left + 城瘾官方 发起 pill (overlay, 4rpx, 30rpx logo) right; no title (wxml:24-36, wxss:31-41) | CYFullBleedHero 380 pt progressive blur with status, title (display), intro, category, countdown | 227 pt photo (`.cyMediaScrim` bottom 0.58), placeholder surface-strong + photo glyph, category on `palette.bgGlass` 2 pt corners, organizer on `palette.overlay`; title moved to overview |
| facts | full-bleed 164rpx band surface-strong; 208rpx cells; label/sub caption secondary; value sheet-title 700 / compact body; 1rpx text-disabled rules 64rpx at top 50rpx (wxss:45-52) | rounded card band, `.numericTitle`, Divider 44 pt, lineLimit(1) | full-bleed `palette.bgStrong`, min 104 pt cells, caption text2, `.sheetTitle` bold or `.body` bold (progress/duration/dates/scope), hairline rules 32 pt at 25 pt; no lineLimit |
| sections | `.od-section` full width, pad 28x26rpx, 2rpx border-subtle top rule; heading card-title 800, mb 18rpx (wxss:54-58) | CYGroupedSectionCard (floating rounded cards with page margins, meta caption headings) | file-private `OfficialDetailSection`: full width, 14x13 pt pad, 1 pt `palette.borderSubtle` top rule, `.cardTitle` heavy heading, 9 pt gap |
| overview | title section-title 800, copy body secondary 1.62, location strip 106rpx subtle, 4rpx corners, roads + 54rpx pin disc (wxss:56-71) | city card with 44 pt pin circle; title on hero | title `.sectionTitle` heavy, intro `.body` text2, 53 pt strip with two border-strong roads and 27 pt pin disc |
| 活动介绍 | rail of 332rpx cards, 332x260 square cover, title body 700, sub caption tertiary, gap 24rpx, bleeds right (wxss:73-81) | 62 % width rounded cards on card bg, 112 pt cover | 166 pt cards, 130 pt square cover, body bold / caption text3, 12 pt gap, rail bleeds 13 pt right |
| 详情信息 | heading + `.od-copy` body secondary | card, body text | section, body text2 |
| 我的活动任务 | head row heading + `.od-eligible` pill (subtle/tertiary; ok = success soft/success); `.od-note` boxes (label, subtle bg, 16rpx radius; danger soft for paused); `.od-task` rows 104rpx, 44rpx index disc, title body 700, subs caption tertiary, action caption secondary text, 2rpx dividers (wxss:83-100) | grouped card, sectionTitle, meta text lines, mission rows with `.headline` and icon Labels | MP head row + pill, `OfficialDetailNote` boxes, `OfficialDetailMissionRow` restyled to MP (22 pt disc, text action, no icons), 1 pt dividers between rows |
| 赛事榜单 | section + rows; 暂无成绩 as od-note | grouped card | OfficialDetailSection; empty = OfficialDetailNote |
| 活动奖励 | rows min 98rpx, pad 0 30rpx, 2rpx border-strong, surface bg, name body + gift icon right, gap 24rpx (wxss:102-104) | Labels with per-reward SF icons | bordered rows, body name, trailing `gift`, 12 pt gap |
| 集体进度 | no heading; value data-xl 800, label caption tertiary, count pill subtle (12x22rpx, label), track 12rpx subtle + text fill, tip caption tertiary (wxss:106-112) | card titled 集体进度, system ProgressView | no heading, `.dataXL` heavy, caption text3, count pill on surface-subtle, 6 pt track, caption text3 tip |
| 安全须知 | heading + consent + note | card with meta heading | section with od-heading; blocked line is an od-note |
| CTA bar | share 88rpx text-primary disc with inverse icon + pill CTA (text-primary/inverse, body 800); wait/ended subtle bg tertiary text; gap 4rpx (wxss:118-122) | `.cyFloatingPrimary` with `CYCircleButton` (dark 48 pt) + CTA; wait label raised bg, label text2 | `.cyFloatingPrimary` kept (MP footer bar after #294); share = 52/44 pt white disc, inverse glyph, `.cyPressable`; wait/ended = subtle capsule, `.body` heavy text3; 2 pt gap |
| recovery / unknown / offline cards | `.od-card` margin space-4, pad space-4, radius-sm, surface-subtle (wxss:89) | CYGroupedSectionCard | `OfficialDetailInsetCard` (x4 margin/pad, 8 pt radius, palette.bgSurfaceSubtle) |
| loading / error | cy-skeleton detail / cy-state-shell | OfficialReadScreen (+ ContentUnavailableView empty) | unchanged |

### 2. Pop-up inventory

| file:line | kind | tier before | after |
|---|---|---|---|
| OfficialEventDetailView.swift `.cyCardSheet(... expandable: true) { CYFloatingCard { CatalogShareCardView } }` | share composer (switches templates) | CYFloatingCard + .cyCardSheet (v3 §10.1) | unchanged |
| OfficialEventDetailView.swift `.cyToast(message: $signupNotice)` | island toast (MP showToast) | CY toast | unchanged |
| OfficialEventsBrowserView.swift | none (no sheet/alert/dialog) | - | - |

No `.sheet(`, `.fullScreenCover(`, `.alert(`, `.confirmationDialog(` or hand-made overlays in either file.

### 3. page-map.csv notes

- pages/activity/list/index: `vf 12-11: inline centred title; MP chip pills (text only, elevated idle / inverted on); caption summary + text links; oe-card rebuilt as cover-on-top media card (4:3, body pad space-3, MP status capsule, warning time, 6pt collective bar); empty state without card.`
- pages/activity/official-detail/index: `vf 12-11: flat surface page of full-width od-sections with hairline rules; 454rpx hero with category/organizer labels only (title moved to od-overview); full-bleed surface-strong facts band; MP location strip, activity-card rail, od-task rows, od-note boxes, bordered reward rows, headless collective block; white share disc + pill CTA bar.`

### 4. Gates, verification, open items

Gates (run in this branch, compared with base; neither file had hits before or after):
- check_design_lint: FAIL overall, but only from other lanes' files (OfficialOrganizerConsoleView, OfficialPrivateViews, PublisherLifecycleViews); 0 hits in my files.
- check_design_consistency / check_v3_standard / check_typography_lint / check_l10n / check_locale_format: PASS; 0 hits in my files.
- check_a11y_lint: same 66 pre-existing items as base; none in my files.
- check_swift_syntax: cannot run (tree-sitter dependency missing).
- Contract tests that read these files (14 files under Tests/ContractChecks): same FAILED set as base (all pre-existing, stale List/OfficialEventCard assertions), no new failures. test_category_roam_registration passed at base (5:40 run); not re-run.

Not verified / judgement calls:
- No Xcode: compile by construction only (APIs checked: CYStatusChip, CYDomainPalette members, cyMediaScrim, cyPressable, appNavigationTitle, CYAsyncImage).
- The detail bottom bar keeps `.cyFloatingPrimary` (after #294 it is the MP footer bar with pill buttons) instead of a hand-made bar, so its fill is the page bg, not `--cy-color-bg-surface`, and it has no top hairline.
- The recovery card stays under the hero (the MP draws it above everything; on iOS that spot is under the status bar of the full-bleed hero).
- Hero status / paused / countdown chips were dropped like in the MP; the countdown or status still shows as the 活动范围 fact sub, paused shows in 我的活动任务 and 参与情况.
- 活动介绍 cards have no 已验证 badge: OfficialDetailCard has no completion field.
- Outside files (not edited, for the owning lanes): `OfficialOrganizerEntryRow` (OfficialOrganizerConsoleView.swift) still draws a CYGroupedSectionCard for 主办控制台; to match MP it should be an od-section (heading, copy, 88rpx surface-subtle pill). `OfficialAttendanceSectionView` (PlayAreaPopupCloseSurfaces.swift) and `OfficialEventLeaderboardSection` (MPGap/.../TopicAndOfficialGapSections.swift) render their own rows inside my section wrapper.

## Slice official-private-organizer: vf 12-11 report

Files: App/OfficialPrivateViews.swift, App/OfficialOrganizerConsoleView.swift (no other files touched).
No new localization keys. All copy reuses existing catalog keys. Keys file: keys/official-private-organizer.json = `{}`.
Helpers: one `fileprivate enum` per file (`OfficialPrivateMP` / `OfficialOrganizerMP`) holding the `rpx()` helper (`@MainActor`, UIScreen width / 750) and the MP surfaces that no CYDS token covers: `--cy-color-bg-surface` #0A0A0B ≈ `Color.white.opacity(0.04)` and `--cy-color-bg-surface-subtle` #141416 ≈ `Color.white.opacity(0.08)`.

### 1. Per-row metrics

#### pages/activity/official-inbox/index → OfficialInboxView
| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| page bg / nav | #000, cy-nav-bar + cy-page-title flush (index.wxml:6-7, wxss .oi-page) | cyLiquidCanvas (glow until #294), large title | unchanged (flat once #294 lands), large title |
| card | .oi-card pad 32rpx, radius lg 32rpx, bg-surface #0A0A0B, mb 24rpx (wxss:39-44) | CYGroupedCard #1C1C1E, radius 16, pad 16/8 | pad CYDS.Space.x4, CYDS.Radius.card, surface #0A0A0B, 24rpx gap |
| head row | flex, gap 20rpx, top-aligned; title 32rpx 700; meta caption 22rpx text-tertiary, mt 8rpx (wxss:45-48) | ViewThatFits, title cardTitle semibold lineLimit(1), meta .meta text2 | HStack top, gap rpx(20); title cardTitle bold (wraps); meta caption text3 |
| status | .oi-status: neutral tag, caption, text2, bg subtle, radius sm (wxss:49-56) | CYStatusChip info/success/neutral hue | CYStatusChip neutral for every status |
| role note | label 24rpx lh1.6 text2, mt 16rpx | caption text2 | .meta text2, top x2 |
| scope box | flex space-between wrap, gap 16, pad 16, radius md, bg subtle, caption text2, mt 20rpx (wxss:57-67,79) | plain caption text3 row | inset box (subtle fill, Radius.inner, pad x2), space-between, stacks when it doesn't fit |
| paused | label size, text-primary (wxss:81) | caption warning colour | .meta text primary |
| summary | label lh1.6 text2 | caption text3 | .meta text2 |
| empty | cy-empty fill lg kind=empty: art 520rpx + section-title 600 title-colour (index.wxml:11) | CYLiquidEmptyState (symbol circle in card) | CYEmptyIllustration (MP art) 520rpx + sectionTitle semibold, centred, no card |
| loading / error | cy-skeleton list / cy-error | OfficialReadScreen (shared) | unchanged (not in my files) |
| action buttons | 拒绝 red / 接受职责 green, side-by-side pills 88rpx (wxss:70-74) | OfficialInviteResponseActions (stacked primary/secondary) | NOT changed: lives in OfficialActionViews.swift (outside slice) |

#### pages/activity/official-mine/index → OfficialPublishedView
| metric | MP value | native before | native after |
|---|---|---|---|
| section title .om-sec | body 28rpx 800 text-title (wxss:28) | .label text2 | .body heavy text |
| card .om-card | pad 24rpx, radius lg, bg-card #0A0A0B, mb 24rpx (wxss:29-34) | CYGroupedCard #1C1C1E pad 16/8 | pad x3, Radius.card, surface, 24rpx stack gap |
| row .om-row/.om-t | centred, gap 16rpx, title 32rpx 700 flex 1 | firstTextBaseline, cardTitle lineLimit(1) | centred HStack gap x2, cardTitle bold, no lineLimit |
| status | cy-badge status neutral | OfficialEventStatusLabel (hue + symbol) / caption text | CYStatusChip neutral (events + broadcasts) |
| .om-sub / .om-stat | mt 16, pad 16, radius md, bg card-2, label 24rpx text-secondary (stat 600) (wxss:37-47) | plain meta/caption lines | `OfficialPublishedInsetLine` box (subtle fill, Radius.inner, pad x2), stats/loading/fail lines all in the same box |
| .om-organizer | min-h 88rpx, pad 0 16, radius md, bg card-2, label 600 text-title, no icon (wxss:49-60) | blue link Label with slider glyph | inset row, .meta semibold text, min 88rpx (≥44pt), cyPressable |
| recover button | cy-btn sm secondary, mt 16 | .cy(.secondary) | .cy(.secondary) + top x2 |
| recover error | cy-inline-error kind=data | red caption lines | info-soft inline-error box (glyph, body 600 title, caption sub) |
| empty | cy-empty title only (no art): body 600, pad 48/32 | CYLiquidEmptyState with symbol | centred Text body semibold, pad x6/x4 |
| bottom | .om-bottom 96rpx | — | 96rpx spacer |

#### pages/activity/official-organizer/index → OfficialOrganizerConsoleView
| metric | MP value | native before | native after |
|---|---|---|---|
| page | #000, 32rpx sides, cards 24rpx apart, .oo-bottom 96rpx | Tone.bg, LazyVStack x4 gap, CYGroupedSectionCard (#1C1C1E) | gap x3, own .oo-card (surface #0A0A0B, Radius.card, pad x4, pageX), bottom rpx(96) |
| .oo-sec | body 800 text-title, 48rpx above / 16rpx below, outside the card (wxss:25) | card's own meta semibold text2 title | `organizerSection`: body heavy title outside the card, +x3 above, x2 below |
| sync line | caption text-secondary, min-h 88rpx, no icon | meta Label with icon | caption text3, min rpx(88) |
| head | title 32rpx 700; meta label lh1.5 text-secondary, mt 16; badge warning/neutral | cardTitle semibold, meta text2 | cardTitle bold; metaLine (.meta text3), x2 gaps; badge unchanged |
| publish card | meta lines (no icons), blockers danger, risks text-secondary, hint text-tertiary, primary btn mt 24 | Labels with glyphs, success/warn hues | plain meta lines, blockers danger, risks/hints text3, button +x1 (=24rpx) |
| pause | label 24rpx 700 text-title; chips wrap gap 16; textarea | meta medium text2, chips in horizontal ScrollView | .meta bold text, TemplateChipFlow(spacing x2) wrap |
| form error | cy-inline-error kind=error (danger-soft box) | red text lines | danger-soft inline-error box (glyph, body 600, caption sub) |
| result | .oo-result-ok: pad 24, radius lg, success-soft, title body 700 success; else cy-inline-error | Labels inside grouped card | success-soft box / info- or warning-soft inline-error; request id + copy + acknowledge kept |
| states | cy-state-shell loading/denied/error | CYSkeleton / ContentUnavailableView | unchanged |
| buttons | 发布 primary, 暂停 danger, 恢复 primary, recovery cy-btn primary ×3 | primary / destructive / secondary | unchanged (one primary per view, v3 §5) |

Coordinator request: `OfficialOrganizerEntryRow` (detailSection, on official-detail) was a CYGroupedSectionCard. It is now the MP `.od-section.od-section--divided` look: full width, surface fill, 28/26rpx inset, system Divider on top, heading cardTitle heavy, copy body text2, a `.cy(.secondary)` pill 打开主办控制台 with no glyph, 20rpx above. The identifier `official.organizer.entry.<id>` and the navigation stay the same. The OfficialEventDetailView comment "draws its own grouped card (page margins included)" is now stale. That slice should check whether its container adds side padding.

### 2. Pop-up inventory
| file:line | kind | tier before | after |
|---|---|---|---|
| OfficialPrivateViews.swift:274 | 安全恢复原投递 confirm (MP modal.show) | tier 1 cyFloatingDialog | unchanged |
| OfficialPrivateViews.swift:288 | refused-restore toast (app.tips) | island cyToast | unchanged |
| OfficialOrganizerConsoleView.swift:262 | cy-danger-confirm schedule/pause/resume | tier 1 cyFloatingDialog | unchanged |
| OfficialOrganizerConsoleView.swift:283 | stale-snapshot toast | island cyToast | unchanged |
| (OfficialActionViews.swift) | inbox accept/decline review sheet | cySheet + detents | outside slice |

### 3. page-map notes
- pages/activity/official-inbox/index: vf 12-11: oi-card on MP surface (pad 32rpx, radius lg), neutral status tag, scope inset box, paused/summary/role at MP sizes, lg empty with MP art; the accept/decline pills are still the OfficialActionViews layout.
- pages/activity/official-mine/index: vf 12-11: om-sec body 800, om-card pad 24rpx on bg-card, om-sub/om-stat inset boxes, plain om-organizer row, neutral cy-badge, title-only cy-empty, inline-error recover failure, 96rpx bottom.
- pages/activity/official-organizer/index: vf 12-11: oo-sec titles outside oo-cards, MP meta/hint/blocker colours without glyphs, wrapping pause chips, cy-inline-error form/result boxes, success-soft result, 88rpx sync line; od-organizer-entry on detail is now a divided full-width section.

### 4. Gates
- design_consistency, v3_standard, typography_lint, l10n (1745, the same as base), locale_format: PASS, with no hits in my files.
- design_lint: FAIL on files outside my slice only (PublisherLifecycleViews footer bar, TicketWalletView hex comment). I removed the hex values from my own comments.
- a11y_lint: 66 new / 66 current, with no Official hits.
- check_swift_syntax: could not run. The tree-sitter wheel hash does not match on this Python. I re-read the diff by hand instead.
- ContractChecks that grep these files: all pass, apart from test_official_event_contracts (2) and test_g4_closeout (2), which fail the same way on base. test_g2_pages_player fails on ActivityDetailView (another slice).
- Not verified: compile (no Xcode) and the rendered look. The #0A0A0B / #141416 surfaces are white-opacity approximations, because no CYDS token exists for them, before or after #294.
- Left undone or outside my files: OfficialActionViews.swift `OfficialInviteResponseActions` + `OfficialInboxActionButtonStyle`. The MP has 拒绝 (solid action-danger-bg) and 接受职责 (status-success fill, white text) side by side as equal pills, flex 1, min-h 88rpx, label 24rpx 700, with 正在提交 as a caption centred below. CYFilterChip unselected has no fill, while the MP .oo-chip uses bg card-2; this is left to the #294 chip mapping. OfficialReadScreen loading/error states are shared.

## Slice pricing-coupon-mgmt — report (vf 12-11)

Files: `App/PublisherLifecycleViews.swift` (PublisherPricingView + PublisherPartnerView only; other views untouched), `App/CouponManagementView.swift`.
New keys: none (keys file `keys/pricing-coupon-mgmt.json` is `{}`). Reused existing catalog keys: `merchantMarketing.coupons` (优惠券 / Coupons), `mpd.postGov.until %@` (至 %@ / until %@), `mp.pass.detail.kind` (类型 / Type).
rpx helpers: `vfPricingRpx` / `vfCouponMgmtRpx` (fileprivate, rpx × 0.5).

### 1. Per-row metrics

#### pages/topic/pricing/index → PublisherPricingView
| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| page bg / nav | `--cy-color-bg-page`, cy-nav-bar + cy-page-title 确认终价 (index.wxml:6-7) | Tone.bg, inline title | unchanged (already matched) |
| type switch | `cy-tabs variant="chip"` 有人带 / 无人带, pills 16rpx apart (index.wxml:19, tabs wxss:177) | CYTextTabBar underline tabs | two `CYFilterChip` pills, 16rpx gap |
| card | `.pg-card` padding 28rpx, radius lg 32rpx, bg surface, 20rpx apart (index.wxss:8) | CYGroupedSectionCard: title outside card (meta text2), 16pt padding, 16pt gaps | `PricingMPCard`: title inside (body 600 primary), 28rpx padding, CYDS.Radius.card, 20rpx gaps |
| 带队成本 fields | `.pg-fields` row, gap 16rpx (index.wxss:15) | stacked fields | side by side, 16rpx gap, 重新计算地板 secondary below |
| 最低价 | kicker caption in action colour + money 56rpx 700 (index.wxss:10-12) | card header + dataXL | caption kicker (Tone.accent) + `.display` monospaced |
| 你的终价 amount | `.pg-final` section-title 36rpx 700 action colour (index.wxss:18) | dataXL, text | sectionTitle bold, Tone.accent; slider tinted accent |
| range row | caption, text-tertiary (index.wxss:19) | meta, text2 | caption, text3 |
| fee rows | `.pg-fee` caption text2, net row primary 600, gap 8rpx (index.wxss:57-59) | bodyCompact LabeledContent | caption rows; 预计到手 semibold primary |
| reference | `.pg-reference` box: surface-subtle, radius md, 20rpx padding, caption; delta in action colour (index.wxss:20-21) | loose meta lines, delta in warning | boxed (Tone.raised, Radius.inner, 20rpx), delta accent |
| lineup row | min-height 88rpx, 12rpx v-pad, hairline between, name body 600, terms caption (index.wxss:33-39) | body name, bodyCompact terms, no separators | as MP; Divider() between rows |
| actions | `.pg-actions` sticky bottom on page bg: note (caption text2) → cy-inline-error → primary (index.wxml:103-110) | card at end of scroll: note (warning colour) → button → error | `.cyFloatingPrimary` bottom inset (CYFooterBar is design-lint banned): note (caption text2) → error → primary |
| loading / empty / error | cy-skeleton card / cy-empty missing-param / cy-error | CYSkeleton / CYEmptyState / CYEmptyState | unchanged |
| pop-ups | cy-modal-host confirm, cy-toast | cyFloatingDialog, cyToast, cyRevolutBottomInfoCard | unchanged |

#### pages/topic/pricing/partner/index → PublisherPartnerView
| metric | MP value | before | after |
|---|---|---|---|
| layout | flat page, `.pr-group` white card radius 32rpx, padding 12rpx, 32rpx gutter, sections 40rpx apart (pr-settings.wxss:31,58; partner/index.wxss:4) | `List(.insetGrouped)` | ScrollView + `PartnerMPGroup` cards, 40rpx section gaps |
| name row | name 36rpx 700 + 查看 › (secondary), padding 28/28/12 (pr-settings.wxss:141-160, index.wxss:43) | LabeledContent headline | sectionTitle bold + 查看 chevron text2, row is the NavigationLink |
| detail block | margin 28 + padding 20; desc 28rpx; kv 26rpx, key 168rpx text2, value right, map link info + › | List rows | padded block, bodyCompact kv rows (key minWidth 84pt), link in Tone.link + chevron |
| 合作条款 | sec-title 26rpx 600 text2 outside card; rows min 88rpx, label/value 30rpx; footnote 22rpx text2 | List section header/footer | meta-semibold header, body rows 44pt min, caption footnote |
| states | cy-empty 合作链接已失效 / cy-error / skeleton 合作信息加载中 / cy-empty 缺少合作方信息 | same components | unchanged components |

#### subpackageMember/coupon/coupon → CouponManagementView (list + 优惠券详情 sheet)
| metric | MP | before | after |
|---|---|---|---|
| page title | cy-page-title 优惠券 (coupon.wxml:7) | 我发布的优惠券 | `merchantMarketing.coupons` 优惠券 / Coupons |
| list order | stat card → coupon cards → empty (coupon.wxml:13-45) | + China-time caption row | caption row removed (sheet label carries it) |
| coupon card | bg card, radius lg, min 204rpx, padding 0 24 24, 20rpx apart (coupon.wxss:35-36) | CYGroupedSectionCard, 12pt gaps | own card: Tone.card, Radius.card, 204rpx min, 20rpx gaps |
| title / time | 36rpx bold 2 lines; time pill 40rpx, card-2 bg, caption (wxss:39-40) | cardTitle; plain caption text2 | sectionTitle bold lineLimit 2; caption pill on Tone.raised |
| status | pill hidden while 进行中, danger tone for 已失效/已停发 | CYStatusChip with icon | CYStatusChip, no icon |
| bottom row | desc 24rpx bold text-body; right: type body centered, `{n} 库存数` body 700 (wxss:44-48) | meta desc; LabeledContent 库存数 n | label-bold desc; type body; `n 库存数` body bold |
| sheet | cy-sheet 优惠券详情, panel bg surface, flat column 24rpx gaps (wxss:57-65) | grouped cards on page bg | flat column on Tone.card, 24rpx gaps |
| sheet body | icon 56rpx + name 36rpx 700; 类型 · 状态 caption text2; desc body; 有效期（北京时间）/ start / 至 end; stats box card-2 radius md 24rpx; 发布批次券码 caption + code 32rpx | cards with LabeledContent + chip | as MP; native-only extras (已核销, 领取限制, 金额, 币种) kept inside the stats box only when sent |
| sheet footer | danger 停发该券 + hint (coupon.wxml:79-82) | cyBottomCTA destructive + hint | unchanged |

#### subpackageMember/couponInfo/couponInfo → CouponManagementEditor
couponInfo no longer exists on chengyin master (PG-040; `tests/unit/coupon-creation-launch-closed.test.js` asserts the folder is gone, `coupon-form.js` `CREATION_ENABLED=false`). The only remaining MP create UI is the reward-selector create sheet (`pages/publishkit/components/reward-selector/index.wxml:49-103`, `.create-*` in its index.wxss:82-177); the editor is matched to that.
| metric | MP | before | after |
|---|---|---|---|
| layout | flat `.create-form`, fields 20rpx v-pad | 3 grouped cards | one flat column on Tone.card (sheet surface), 20rpx per field |
| label | body 28rpx 600 primary + red * 4rpx | label medium text2 | body semibold primary + danger * |
| inputs | 88rpx, 0 28rpx, 2rpx border-subtle, radius md, card-2 (wxss:99-170) | `.roundedBorder` | `CouponCreateFieldBox` (88rpx, 28rpx, 2rpx hairline, Radius.inner, Tone.raised) |
| date / 投放数 | range `开始 - 结束` + calendar icon; number + coupon icon | range + calendar | same + ticket icon in 投放数 |
| 类型 | label 类型*, picker field with value | 券类型 label beside a menu picker | `mp.pass.detail.kind` 类型 label above; picker in the field box |
| 说明 | textarea 128rpx, 20 × 28rpx padding | roundedBorder vertical field | boxed, 128rpx min |
| footer | one primary 发布优惠券 | cyBottomCTA primary 确认发布 | unchanged |

### 2. Pop-up inventory
| file:line | kind | tier before | after |
|---|---|---|---|
| PublisherLifecycleViews.swift:128 | cyToast success | 5 island toast | unchanged |
| PublisherLifecycleViews.swift:130 | cyFloatingDialog review confirm | 1 glass float | unchanged |
| PublisherLifecycleViews.swift:143 | cyToast warning | 5 | unchanged |
| PublisherLifecycleViews.swift:145 | cyRevolutBottomInfoCard 终价已确认 | 1 inset info card | unchanged |
| CouponManagementView.swift:179 | cySheet 优惠券详情 (detents medium/large, grabber, Done) | 2 layered sheet | unchanged (content restyled) |
| CouponManagementView.swift:192 | cySheet 创建优惠券 editor (large, grabber) | 2 | unchanged |
| CouponManagementView.swift:581 | cySheet discard confirm | 2 | unchanged |
| CouponManagementView.swift:589 | cySheet validity range editor | 2 | unchanged |

### 3. page-map.csv notes
- pages/topic/pricing/index: "vf 12-11: MP .pg-card cards (title inside, 28rpx pad, 20rpx gaps), chip type tabs, side-by-side 带队成本 fields, kicker+display floor, accent final price, boxed reference, lineup rows 88rpx w/ dividers, sticky .pg-actions footer (note → error → primary)."
- pages/topic/pricing/partner/index: "vf 12-11: List → flat page with MP .pr-group cards; name 36rpx bold + 查看›; MP detail block / kv rows; 合作条款 grey title, 88rpx rows, caption footnote."
- subpackageMember/coupon/coupon: "vf 12-11: title 优惠券; MP .david_tkb_li cards (204rpx, time pill, 库存数 row), caption row removed; 优惠券详情 sheet flat MP column on sheet surface with stats box."
- subpackageMember/couponInfo/couponInfo: "vf 12-11: couponInfo removed on MP master (creation closed); editor matched to reward-selector create sheet: flat .create-form, body-600 labels, 88rpx bordered card-2 fields, 类型 label."

### 4. Gates
- check_design_consistency PASS, check_v3_standard PASS, check_typography_lint PASS, check_l10n PASS (1745 CJK literals, unchanged; no new CJK in my files), check_locale_format PASS (yuan 14 ≤ baseline 15, unchanged). check_design_lint FAIL only for App/RegistrationSheetView.swift (another slice). check_a11y_lint: 66 pre-existing hits, none in my files. check_swift_syntax: parser dependency missing (cannot run). check_coupon_management.py: needs /home/user/app-audit (missing; pre-existing).
- Contract tests: all coupon_* and publisher_partner/cancellation/ownership pass; test_publisher_pricing_lifetime, test_w2_07, test_global_chrome_domain_contract, test_g4, test_k12, test_player_release_gate fail identically before and after (pre-existing, assertions about code not in my diff).
- Not verifiable: Swift compile (no Xcode); English field widths with the side-by-side 带队成本 fields on narrow screens.
- Outside-file needs: none.

## Slice coupon-wallet-qr — vf 12-11

Files: App/AccountCollectionCouponsView.swift, App/CouponCodeView.swift. No new string keys (keys/coupon-wallet-qr.json = {}).
The pt values below assume the 375 pt base width. CYDS values are the ones PR #294 gives them.

### 1. Per-row tables

#### subpackageMember/coupon-wallet/index → AccountCollectionCouponsView.swift
The MP page is a thin shell. It uses cy-scene-deep-link → scene-sheet `variant=page`, `theme=player` (utils/scene-registry.js:49), which renders scene-game-coupon-wallet.

| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| page bg / nav | bg-page #000, plain nav + page title 优惠券 (scene-sheet wxml:7-10, wxss:253) | cyLiquidCanvas + cyPageTitle(优惠券) | unchanged (canvas is flat under #294) |
| body padding | page-x, top space-2, bottom space-5 (scene-sheet wxss:268) | pageX / x2 / x6 | unchanged |
| tabs | 4 equal, gap space-1, padding space-1 0 space-3, 64rpx pill, label 24rpx 400 text2; on = action-primary bg/fg, no track (scene-game-coupon-wallet wxss:6-8) | CYSegmented (raised track, 44pt, semibold) | HStack of 4 plain buttons, gap x1, 64rpx capsule on accent / clear, `.label` regular, text2/onAccent; 44pt hit area with negative padding so the layout keeps the MP rhythm |
| tabs → content gap | space-3 | x4 (16) | x3 (12) |
| card gap | scene-card-gap = space-2-5 20rpx (scene-sheet wxss:90) | x3 12pt | rpx(20) 10pt |
| card padding | pad-y space-3-5 28rpx / pad-x space-4 (scene-sheet wxss:88-89) | 16 all sides | 14 / 16 |
| card radius | sheet-history-card-radius 32rpx | CYLiquid.cardRadius | unchanged (32rpx under #294) |
| card fill | comp-sheet-player-card #3A3A3C (tokens:718) | CYDS.Tone.card #1C1C1E | CYColor.sheetCard |
| card border (usable) | scene-card-border transparent overrides `.wallet-card--usable` | hairline 2× on usable | removed |
| name | card-title 32rpx 700 | cardTitle semibold | cardTitle bold (wallet only) |
| description | caption 22rpx text2 | bodyCompact | caption (wallet only) |
| foot action | caption, 600, text-primary + arrow 24rpx | label semibold | caption semibold |
| status badge | 40rpx tall, pad 0 18rpx, gap 8rpx, 24rpx icon, label 24rpx 500 (badge wxss:37-44) | pad 8/4, imageScale small | minHeight rpx(40), pad-x rpx(18), gap x1, icon caption, label |
| 导航 capsule | 64rpx, pad 0 space-3, bg-surface #0A0A0B, caption 600 (wxss:39) | 44pt raised capsule | 64rpx capsule on CYColor.bgSurface; hit area 44pt |
| loading / error / empty / login | skeleton card×3; cy-error; cy-empty title only | same | unchanged |

#### subpackageMember/coupon-qr/index (+ components/cy/qr-voucher) → CouponCodeView.swift

| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| page padding | space-5 / page-x (coupon-qr wxss:2-6) | 16 / pageX | x6 (24) / pageX |
| voucher container | panel straight on the dark sheet, no card (qr-voucher wxml:3) | CYGroupedCard | plain VStack, spacing x6 |
| voucher title | sheet title, section-title 700 (scene-sheet wxss:210-218) | .headline | sectionTitle bold, text |
| code card | white, padding space-5, radius-lg, max-width 600rpx (qr-voucher wxss:28-43) | white quiet zone padding 24, radius inner, around the image only | CouponVoucherCard: white, padding x6, Radius.card, maxWidth rpx(600) |
| QR size | 440rpx | 240pt | rpx(440) |
| centre logo | 96rpx white disc + 6rpx white ring, 56rpx black mark (wxss:186-203) | 48/28pt, accent/onAccent | rpx(96)/rpx(56) + rpx(6) ring, Color.white / Color.black |
| countdown | inside the card, caption, #64748B, +space-3 (wxss:206-210) | outside the card, footnote, secondary | inside the card, caption, black .6 |
| 刷新二维码 | ghost capsule, 72rpx, content width, +space-5 | .cy(.secondary), full width | .cy(.secondary, fullWidth: false) (still filled; there is no CY ghost style) |
| error state | no_data 240rpx at 0.9, gap space-4, text section-title 600, solid white 重试 pill +space-2, min-height 440rpx (wxss:84-140) | 64pt art, subheadline secondary, secondary full-width button | rpx(240) at 0.9, gap x4, sectionTitle semibold, `.cy(.primary, fullWidth:false)` +x2, minHeight rpx(440) |
| result card | cy-card pad space-4; name card-title 600; desc label text2 +space-2; 有效期至 caption text3 +space-3 (coupon-qr wxss:38-41) | CYGroupedCard (vertical padding only), headline / subheadline / footnote | horizontal x4 + vertical x2 inside the card (16 all round); cardTitle / label / caption text3 |
| result block | margin-top space-6; badge 120rpx success; text section-title 600 +space-4; sub label text3 +space-2; expired/invalid text2 | 60pt badge, .headline, footnote | top x8, rpx(120) badge, sectionTitle semibold, label text3; expired/invalid sectionTitle text2 |
| poll error | cy-inline-error network | footnote secondary Label | cyText(.meta) text2 (same Label) |
| not-mine / not-started / missing / login | cy-empty / cy-state-shell | CYEmptyState / MemberMissingLinkState | unchanged |

### 2. Pop-up inventory
| file:line | kind | tier before | after |
|---|---|---|---|
| AccountCollectionCouponsView.swift:124 | navigationDestination push (focused code) | push, not a pop-up | unchanged |
| CouponCodeView.swift | none. The MP voucher is a scene-sheet `full`; native renders it inline on the pushed page (behaviour kept) | — | — |

Neither file has a `.sheet`, `.alert`, `.confirmationDialog`, `.popover` or `fullScreenCover`.

### 3. page-map.csv notes
- subpackageMember/coupon-wallet/index: "vf 12-11: track-less MP tabs (64rpx pill, label regular, primary fill), player scene cards (#3A3A3C sheetCard, 28/32rpx pad, 20rpx gap, no usable border), bold name, caption desc and action, cy-badge status geometry, 导航 64rpx bg-surface capsule."
- subpackageMember/coupon-qr/index: "vf 12-11: voucher drops the grouped card; section-title bold heading; white code card (space-5 pad, radius-lg, 600rpx max) with a 440rpx QR, 96rpx logo disc and the countdown inside; content-width 刷新二维码; MP error state (240rpx art, section-title text, white 重试 pill); result card and result block in MP type and spacing."

### 4. Gates and open items
- My files have no hits in check_design_lint, check_design_consistency, check_v3_standard (PASS), check_typography_lint (PASS), check_l10n (PASS) or check_locale_format (PASS). check_a11y_lint fails on other files only (for example TopicXcxSections). check_design_lint fails only on OfficialOrganizerConsoleView, OfficialPrivateViews, PublisherLifecycleViews and RegistrationSheetView, which belong to other slices. check_swift_syntax could not run (missing parser dependency).
- Contract tests pass: test_owned_coupon_lifecycle, test_mp_nav_chat_coupon_wallet_card, test_public_merchant_featured, test_roam_featured_coupon_wallet and test_non_cash_reward_slice (31 passed). check_native_navigation_completion's coupon checks are unchanged; "verified receipt QR…" was already failing on base.
- Not verified: compiling (no Xcode). I checked by hand that braces and parens balance and that the API labels exist (`.cy(_:fullWidth:)`, `cyText(_:weight:monospacedDigit:)`, `CYColor.sheetCard` / `bgSurface`).
- Left as is: the nav title 优惠券出示 is kept. The MP shows a back button only, with the coupon name as the sheet title; removing the nav title would change navigation and a11y semantics. The MP's QR corner brackets are not drawn: they use text-primary #F8F8F8 on the white card, so they are effectively invisible in the MP. 刷新二维码 is a filled secondary, not a bordered ghost (no CY ghost style exists). The loading state keeps CYSkeleton rather than the MP spinner placeholder (std-common loading rule).
- Changes needed outside my files: none.

## vf-tickets-purchase · slice `orders-tickets` report

Files: App/ProfileOrdersView.swift, App/OrderLifecycleView.swift, App/TicketWalletView.swift (presentation only; no signature, identifier, data-flow or gated-write change). No new strings: every string the code uses already has a catalog key. Keys file: `keys/orders-tickets.json` = `{}`.
Unit rule: one `fileprivate` helper per file (`vfOrdersRpx` / `vfOrderInfoRpx` / `vfWalletRpx`, rpx x 0.5). Colour/type values use CYDS / cyText tokens; MP rgba values use `Color.white/black.opacity` (no hex).

### 1. Per-row metrics

#### MP subpackageMember/order/order → ProfileOrdersView (list: scene-member-order-history; detail: scene-member-order-detail)
| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| page bg / nav | theme-dark #000, cy-nav-bar + cy-page-title (order.wxml:3-9) | CYDS.Tone.bg, inline nav title | unchanged (large title on a pushed page is a gate violation, `pushed large`) |
| filter chips | cy-tabs chip, gap 16rpx, 14rpx vertical (tabs/index.wxss:156-205) | CYFilterChip, gap 4, vpad 4 | gap 8 pt, vpad 7 pt (chip look is CYFilterChip, re-skinned by #294) |
| chips → first card | space-4 (history wxss:12) | 12 | 16 (CYDS.Space.x4) |
| card surface | --cy-bg-card (#0A0A0B), 2rpx --cy-border-card, radius-lg 32rpx, pad 32rpx top/sides, 0 bottom (history wxss:33) | CYGroupedSectionCard #1C1C1E, radius Liquid, pad 16 all | white .04 on black, 1 pt hairline border, radius 16, pad 16 top/sides, 0 bottom (VFOrderHistoryCard) |
| card gap | space-5 48rpx (history wxss:33) | 12 | 24 (CYDS.Space.x6) |
| cover | 176rpx square, radius-md, bg-subtle (wxss:37) | 60 pt square, no radius | 88 pt, radius CYDS.Radius.inner, white .04 under |
| cover ↔ text | space-3 24rpx | 12 | 12 (rpx 24) |
| mode tag | 34rpx pill, bg-subtle, caption 800, info / success (wxss:45-46) | caption semibold text, grey / green | capsule 17 pt, white .04, caption heavy, CYDS.Tone.info / .success |
| state word | caption 600, colour per state, no chip (wxss:85-91) | OrderStatusChip (symbol + footnote) | caption semibold text in MP colour map (danger / info / success / text2 / CYColor.rare / text3) |
| title | font-title 36rpx bold, mt space-2 (wxss:52) | .headline | .cyText(.sectionTitle, .bold), top 8 |
| time / place | font-label, text-secondary, 24rpx icon, mt 12 / 8rpx (wxss:50-55) | .subheadline secondary, 16 pt icon | .cyText(.meta) text3, 12 pt icon, gap 3, top 6 / 4 |
| bottom row | 2rpx top border, space-1 vpad; label font-label text-body, amount font-display bold white (wxss:58-61) | no divider, .subheadline label, .numericTitle amount | 1 pt hairline 12 pt below content, 4 pt vpad, 44 pt min; label .meta text2, amount .numericTitle bold |
| card buttons | on the 实付款 row, right: orderbut1 outlined 148rpx × 56rpx (88rpx hit) radius-lg, orderbut2 solid white 160rpx, orderbut-play 52rpx pill surface-strong caption 600 (wxss:66-84) | 52 pt .cy(.destructive) / .cy(.primary) capsules under the card; OrderPillLabel (.body tint) | on the row (overlay, bottom-trailing): outlined 28 pt pill min 74 pt, white solid pill min 80 pt, 44 pt hit; 查看详情 pill 26 pt on CYDS.Tone.fieldFocused (#3B3B3D after #294), caption semibold. AX sizes keep the old stacked buttons |
| empty / filtered-empty / load-more | cy-empty lg (history wxml:24-27) | CYLiquidEmptyState (hairline-outlined), CYSectionFailure | unchanged (see "left undone") |
| detail hero | 474rpx; amount 80rpx 600 white; name font-title 600; pill micro 600 on rgba(0,0,0,.55), min-h 56rpx (detail wxss:26-74) | 250 pt; dataXL; cardTitle bold; caption on cyGlass capsule | 237 pt; dataXL semibold onMedia; sectionTitle semibold; micro semibold on black .55 capsule, min 28 pt |
| detail sections | `.sec-title` outside 34rpx 600 primary, mt space-5 / mb space-3; `.ocard` surface radius 40rpx pad-x 32rpx; `.orow` 28rpx vpad, label font-label 500 secondary, value font-label 500 primary right (detail wxss:383-420) | CYGroupedSectionCard (meta title text2, #1C1C1E, radius Liquid, LabeledContent system fonts) | VFOrderDetailSection: cardTitle semibold primary title, white .04 card radius 20, pad 16 × 14, rows 14 apart, `.meta` medium, LabeledContentStyle label text2 / value text right |
| state card | pad 28/32rpx, title font-body 600, tag caption 600, sub caption tertiary (wxss:422-445) | cardTitle / caption text2 / meta text2 | bodyCompact semibold / caption semibold text3 / caption text3 |
| 退款与客服 | cy-card, title inside font-body 700 (wxss:142-147) | title above card | title inside (bodyCompact bold) |
| 发票 | sec-title + ocard (wxml:217-237) | meta text2 title, CYDS.Tone.card radius card | same MP section look |

#### MP subpackageMember/orderinfo/orderinfo → OrderLifecycleView (scene-member-order-detail / order-center-entry)
| metric | MP value | native before | native after |
|---|---|---|---|
| page | odt-shell bg-page, overlay nav (orderinfo.wxml/.wxss) | cyLiquidCanvas, inline title | unchanged (glow removed by #294) |
| sections | as above (.sec-title / .ocard / .orow) | CYGroupedSectionCard | VFOrderInfoSection + VFOrderInfoRowStyle (same metrics as the detail row above) |
| hero amount / when / pill | 80rpx 600; label 500 muted; micro 600 pill tinted by statusTone | dataXL; meta; OrderStatusChip | dataXL semibold; meta medium text2; micro semibold capsule (CYDS.Tone.raised, word in warning / success / info) |
| state card | title font-body 600, sub caption tertiary | body semibold / meta text2 | bodyCompact semibold / caption text3 |
| 订单明细 rows | orow label/value 12 pt 500 | system LabeledContent | MP row style (also OrderLifecycleField) |
| 订单进度 | 22rpx dot (filled done, ringed current), title font-label 600, time caption secondary (wxss:136-145) | checkmark.circle.fill / circle SF symbols, body semibold, caption text2 | 11 pt dots (fill / 1.5 pt ring), meta semibold, caption text3 |
| 权益明细 / 退款与客服 | cy-card title inside | title above | title inside |
| danger action / pay CTA | sec-danger outlined 64rpx; primary-cta 88rpx | .cy(.destructive) / OrderRepaySection | unchanged (strokeBorder is forbidden in this file by test_design_token_unification) |

#### MP subpackageMember/signup/index → TicketWalletView
| metric | MP value (index.wxss) | native before | native after |
|---|---|---|---|
| page bg | blurred centre-ticket cover (blur 42rpx, saturate 1.15, scale 1.1, fade) + scrim .45/.35/.82/#050505 (:16-30, :210-212) | cyLiquidCanvas | TicketWalletDeckBackdrop: cover blur 21 pt, saturation 1.15, scale 1.1, cross-fade (CYMotion .smooth, reduce motion respected; hidden under Reduce Transparency), same 4-stop scrim; nothing when no cover |
| title | 票夹 44rpx 700 left (:214) | cyLargePageTitle | unchanged |
| deck card | 577 × 865rpx, radius 54rpx, dark gradient face (:221-241) | CYPeekCarousel with the list row as face, radius card | same carousel, radius 27 pt, face = TicketWalletDeckFace at 577:865 aspect |
| card face | go dot 62rpx top-right in type colour; centred title 48rpx 600, sub 21rpx 65 % white, tag; cover inset 27 from 288, radius 38, 65 %→.6 black fade; locked = grayscale + .55 (:253-276) | cover band + perforation + facts list | same layout in card units: arrow.up.right dot (success / CYCollectiblePalette.gold), sheetTitle semibold title, caption 65 % white sub-line, TicketWalletCardTag, cover with fade or MP route illustration; locked greys the whole card |
| count | 2 / 5 caption muted (:239) | carousel built-in | unchanged (design system) |
| start button | centred 460 × 104rpx white pill, play icon (:244-251) | full-width .cy(.primary) | .cy(.primary, fullWidth: false), min 230 pt total, centred |
| states | cy-state-shell loading / error / login / empty (wxml:30-53) | CYSkeleton / TicketWalletIssueView / ContentUnavailableView | unchanged |

### 2. Pop-up inventory
| file:line | kind | tier before | after |
|---|---|---|---|
| ProfileOrdersView.swift ~`.cySheet(item: $cardExit…)` (ordersChrome) | lifecycle sheet for card 取消 / 支付 | tier 2 native layered sheet (.cySheet detents medium/large) | unchanged |
| ProfileOrdersView.swift `.cyToast(message: $copyToast…)` | copy feedback | island toast | unchanged |
| ProfileOrdersView.swift `.contextMenu { cardExitButton }` | context menu | anchored menu (system) | unchanged |
| OrderLifecycleView.swift `.cySheet(item: review)` → OrderLifecycleReviewView | cancel / refund / pay confirm | tier 2 (.cySheet detents large) | unchanged |
| OrderLifecycleView.swift `.cySheet(item: paymentReturn)` | payment provider return | tier 2 (.cySheet large) | unchanged |
| TicketWalletView.swift `.navigationDestination(…)` ×3 | pushes, not pop-ups | — | unchanged |
No `.sheet(` / `.fullScreenCover(` / `.alert(` / hand-drawn ✕ / dimmed overlay in the three files.

### 3. page-map.csv notes
- subpackageMember/order/order: "vf 12-11: order cards on MP .orderbox_li (surface, 1px border, r16, 24pt gap, 88pt cover, mode pill, coloured state word, 18pt bold title, 12pt meta, divider + 实付款 row with outlined/white pills and 查看详情 pill on the row); chips gap 8/vpad 7; detail hero 237pt, MP .sec-title/.ocard/.orow sections, state card and 退款与客服 per MP."
- subpackageMember/orderinfo/orderinfo: "vf 12-11: MP .sec-title/.ocard/.orow sections (white .04 r20, 12pt rows label text2/value right), hero pill micro tinted by statusTone, state card fonts, 订单进度 dots; danger action stays .cy(.destructive)."
- subpackageMember/signup/index: "vf 12-11: deck face = MP v13 .wc__front (577:865, r27, go dot, centred title/sub/tag, inset cover r19 with fade, locked greyscale .55); blurred centre-cover backdrop with MP scrim; 开始游戏 centred 230pt pill."

### 4. Gates / verification
- check_design_lint: PASS for my files (the G11 FAIL is App/PublisherLifecycleViews.swift footer bar, another slice). check_design_consistency PASS. check_v3_standard PASS (0 new). check_typography_lint PASS. check_l10n PASS (CJK count unchanged; no new literals). check_locale_format PASS. check_a11y_lint: only the pre-existing TicketWalletView `fallbackCover` hit (same as base). check_swift_syntax: cannot run (tree-sitter dependency missing).
- Contract checks naming my files (26 pytest files + check_ticket_pending_order_navigation.py) compared with base: no new failure; test_g8_pages_wallet_orders::test_order_detail_sections_follow_mp and test_w2_04_orders::test_detail_state_card_and_sections now pass (they failed on base). Pre-existing failures are unchanged.
- Not verified: compilation (no Xcode). Points to watch: `CYPeekCarousel(... surface:, cornerRadius: ...)` uses the implicit memberwise init (same as the existing call); `LabeledContentStyle` structs (iOS 16+); `.cy(.primary, fullWidth: false)`.

### Left undone / notes
- Order list empty / filtered-empty still use CYLiquidEmptyState, which draws a hairline outline the MP cy-empty does not have (design-system component, other lane).
- MP 联系客服 · 复制订单号 as a side-by-side raised pair below the support card, and MP back-of-card entry code (flip) on the wallet: native keeps its rows / push to the detail (behaviour).
- MP order page large in-content title (cy-page-title) is not copied: pushed pages must keep the inline title (`pushed large` gate).
- Go-dot colours approximate MP #7CF0A0 / #E8C66A with CYDS.Tone.success / CYCollectiblePalette.gold (no raw hex allowed).
- No outside-file change needed.

