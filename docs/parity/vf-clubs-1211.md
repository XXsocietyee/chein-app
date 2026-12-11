# vf-clubs (cloud-1211) — per-row visual-fidelity tables

MP value → native before → native after, per page (18 rows of docs/cloud-1209/vf-clubs.md). Written by the lane's page workers; lead edits after their reports:

- **Lead change after review (v3 §5 one primary per screen):** state CTAs that the workers had made solid primary to mirror the MP pill (enroll 重新加载/重试 on load and team-detail failure, event-ops 3 state/empty CTAs, governance 提交申诉) were set back to `.cy(.secondary)`, because `tools/check_v3_standard.py` flags a second primary in those views. Where the tables below say "solid" for those CTAs, read secondary.
- Contract checks updated to the new MP order/styling: test_club_member_pages (locked current caption, answerNone key), test_club_ops_customer (settlement order funds → 已入账 card, no lock glyph), test_club_ops_governance (解封 role, indent-agnostic unban match).


---

## vf-clubs · governance worker (apply / checkin-detail / group-code / topic-detail / topic-story)

## pages/club/apply/index → App/ClubGovernanceViews.swift (.hostStatus)
| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| intro title | wizard-intro.wxss:20-23 page-title 58rpx / 800 | `.cyText(.display)` (56) default weight | `.cyText(.pageTitle, weight: .heavy)` |
| intro title top | apply.wxss:152 + wizard-intro:20 (48+16 rpx) | x8 | x8 (unchanged, = 64 rpx) |
| done badge 已生效 | apply.wxss:121-124 radius-sm 16rpx, pad 10/26, body 700, success on success-soft | CYStatusChip capsule caption + checkmark icon | text badge: body bold, success on success .14, 16rpx radius, 10/26rpx pad, no icon |
| done kv rows | apply.wxss:127-129 body key text2 / value 500 text, 16rpx pad, 1rpx top hairline | LabeledContent (system) | `hostDoneRow`: body text2 / body medium text, x2 vertical pad, hairline Divider on top |
| done card | .status-card pad space-4, card bg, radius-lg | CYGroupedSectionCard | same (matches) |
| bottom bar | club-apply-form.wxss:32-35 pad 16 top / 24 bottom + safe area | x2 / x2 | x2 top / x3 bottom |
| 4-step form | apply.wxml:62-160 | ClubGovernanceCommandForm (not my file) | unchanged |

## pages/club/checkin-detail/index → ClubGovernanceViews.swift (.checkin) + ClubOwnerRefundPanel.swift (+3-line split in ClubCheckinRailView.swift)
| metric | MP value | before | after |
|---|---|---|---|
| head (avatar/name/phone/status) | wxml:20-41 on the canvas, pad space-3 top | inside the one grouped card | on the canvas at page margin, x3 top |
| voucher card bg | wxss:31 `--cy-color-bg-raised` | Tone.card (#1C1C1E) | Tone.raised (#2A2A2C) |
| voucher card radius / pad | wxss:31 radius-lg / space-4 | Liquid card radius / x4 | CYDS.Radius.card / x4 |
| divider before rail | wxss:40 1rpx, margin space-4 | none | hairline Divider, x3 vertical |
| topic cover | wxss:33 234×160 rpx, radius-md | 59×40 pt, square | ClubMP.rpx(234)×rpx(160), radius inner |
| refund foot top | wxss:68 margin-top space-5 (48rpx) | stack gap x4 | x4 + x2 |
| refund error→button gap | wxss:69 space-3 | 12 pt | CYDS.Space.x3 |
| refund button | wxss:69-72 danger pill btn-h body 700 | .cy(.destructive) | unchanged (matches) |
| full-page states | wxml:12-16 | ClubCheckinRailView states | unchanged |

## pages/club/group-code/index → ClubGroupCodePresentation.swift (code sheet)
| metric | MP value (club-game-code-sheet) | before | after |
|---|---|---|---|
| title 活动核验团码 | scene-sheet .ss__title section-title 700, leading | headline centred | `.cyText(.sectionTitle)` leading, header trait |
| column gap | wxss:13 gap 28rpx | 8 pt | ClubMP.rpx(28) |
| card padding | wxss:14 0 40rpx 48rpx | none | rpx(40) sides, rpx(48) bottom |
| QR plate | wxss:19-27 518×516 rpx, #F8F8F8, radius-md | max 240 scaled, square white | max rpx(518)×rpx(516), white quiet zone radius inner |
| session name | wxss:52-57 body 500 text primary | subheadline secondary | body medium, text |
| countdown | not on screen (js:207 "不上屏") | 「%@ 后失效」 line | removed from screen; kept as VoiceOver value |
| save | wxml:21-27 24pt download icon in 88rpx hit, no label | labelled secondary capsule 保存到相册 | icon-only `arrow.down.to.line` 88rpx hit, label/hint for VoiceOver |
| error state | wxss:37-50, 83-91 centred body text2 + 64rpx raised pill 重试 info colour | leading text + secondary capsule | centred body text2, x4 gap, raised capsule label info |
| sheet type | cy-scene-sheet half | medium/large detents (unchanged) | unchanged |

## pages/club/topic-detail/index → ClubGovernanceViews.swift (.topicOverview)
| metric | MP value | before | after |
|---|---|---|---|
| cover height | wxss:11 480rpx | 300 pt | ClubMP.rpx(480) |
| merchant logo | wxss:47-53 128rpx radius-lg 6rpx ring | 44 pt radius inner | rpx(128), Radius.card, rpx(6) bg ring |
| topic name | wxss:73-76 44rpx 700 | pageTitle | sheetTitle |
| status | wxss:58-70 56rpx pill rgba(0,0,0,.6), 12rpx dot, label 500 | Label with SF circle, meta | pill: mediaScrim capsule, rpx(12) dot (running green / rejected red / reviewing amber / else text3), label |
| meta (date / verify) | wxss:77-79 25rpx text3 | meta text2 | meta text3 |
| chips | wxss:80-86 52rpx outline capsules label text3 | plain meta text row | outline capsules (ClubTopicHeadChip) |
| header container | on page (no card) | CYGroupedSectionCard | plain VStack at page margin |
| quick actions | wxss:92-100 104rpx interactive circles, 180rpx columns, 25rpx label 18rpx below | .cy(.secondary) capsule tiles | ClubTopicMPQuickRow: rpx(104) raised circles, rpx(180) columns, label under |
| 未通过原因 | wxss:101-108 danger-soft card radius-xl pad 38rpx, title 30rpx 700 danger, body 26rpx text | Section + red text | danger .14 card rpx(40) radius rpx(38) pad, bodyMedium bold danger + label text |
| section head | wxss:96-99 38rpx 700, trailing text3 link | Section header (system) | ClubTopicSectionHead: sectionTitle 700 + trailing link |
| 主题 card | wxss:121-126 elevated radius-lg pad 20/24/20/20 | bare NavigationLink row | card bg, Radius.card, rpx paddings |
| 接下来 card | wxss:132 elevated radius-xl pad 32rpx v | Section rows | card bg rpx(40) radius, x4 v padding, rows rpx(44) apart |
| session row | wxss:133-149 16rpx dot, when 30rpx 700, who 26rpx text3, eta label placeholder, kind chip 48rpx | system fonts | dot + bodyMedium bold / label text3 / meta text3; headcount on 48rpx raised capsule |
| 管理场次 | wxml:136-138 trailing link in section head | first row in list | trailing text3 link + chevron in the head |
| bottom bar, 更多 sheet, verify metrics, story card internals | — | unchanged (other files / not reached) | unchanged |

## pages/club/topic-story/index → ClubGovernanceViews.swift (ClubGovernanceStoryView) + ClubNodeAnswerContent.swift
| metric | MP value | before | after |
|---|---|---|---|
| chapter chips | wxss:162-178 pad 16/24rpx, label 400 (on 500), interactive / primary | book icon + label semibold, 32 pt min height | text only, label regular/medium, x3/x2 pad |
| 本章剧情 head | wxss:180-199 card-title 700 + trailing caption text3 (chapter title) | meta text2 eyebrow over cardTitle chapter | one row: cardTitle bold + trailing caption text3 |
| story card | wxss:201-226 raised radius-md pad 28rpx gap 20rpx; body text2; 展开全文 ▾ label 500 text | grouped card, body text, link-colour text button | raised radius inner rpx(28) pad, body text2, label medium text |
| 本章玩法 head | wxss:189 margin-top 44rpx, same head | meta text2 row | cardTitle bold + caption text3 count, rpx(44) top |
| play cards | wxss:227-290 radius-lg each, 24rpx apart, 88rpx equal capsules (看看模板 ghost if answer, 查看答案 solid) | one grouped card, text-link actions | one surface-strong radius-lg card per play, x3 apart; 看看模板 .secondary/.primary, 查看答案 .primary capsules |
| answer sheet node name | wxss:296-302 caption text3 | bodyCompact text2 | caption text3 |
| answer parts | wxss:310-322 caption 500 text3 label, 12rpx, raised radius-md block pad 26/28, 24rpx below | titled grouped cards | label + raised block (ClubNodeAnswerContent.part) |
| answer value | wxss:330-334 section-title 700 success | body semibold text | sectionTitle success |
| no-answer copy | wxml:128 这道题没有配答案 | 这道题还没有设置答案 | new key club.vf.story.answerNone (verbatim) |
| notice | wxss:335-343 warning-soft radius-sm pad 20/24 caption text | meta text2 | warning .14 plate rpx(16) radius, caption text |
| route tab stop cards | wxss:20-150 timeline + raised stop cards | grouped card with dividers (ClubStoryViews.swift) | unchanged (not my file) |

## page-map notes
- apply: `vf 12-11: intro title page-title 800; done card = MP st-badge (16rpx success-soft, body 700) + st-kv rows (body text2 / 500 text, hairline); bottom bar 16/24rpx. Remaining: MP hero photo not an app asset; 4-step form (ClubGovernanceCommandForm) not restyled; page title is the inline bar title, not cy-page-title.`
- checkin-detail: `vf 12-11: head on the canvas; voucher = one raised (#2A2A2C) radius-lg card with 234×160rpx cover, six rows, hairline, rail; refund foot 48rpx below, 24rpx gap. Remaining: rail dots/rows still drawn by ClubCheckinRailView (SF symbols, system fonts); divider between topic and rows not drawn; refund inline errors are text, not cy-inline-error.`
- group-code: `vf 12-11: code sheet = section-title 活动核验团码 leading, 518×516rpx light QR plate, body-500 session name, icon-only 88rpx download, no countdown on screen; error = centred text2 + raised info 重试 pill. Remaining: card still wrapped in the command form's grouped card; deep-link page (选择场次 / 团核销码 states) not touched.`
- topic-detail: `vf 12-11: 480rpx cover, 128rpx ringed logo, 44rpx name, MP status pill (dot on 60% black), text3 meta, outline chips, 104rpx round quick actions in 180rpx columns, danger-soft 未通过原因 card, section heads 700 with trailing 管理场次, elevated 主题 card and radius-xl 接下来 card with dot rows. Remaining: verify metrics (ClubTopicDetail+Port), story card internals (ClubTopicDetailRows), footbar 110rpx/36rpx CTA, header still stacked (not the MP absolute overlay on the cover).`
- topic-story: `vf 12-11: text-only chapter chips; 本章剧情/本章玩法 heads card-title 700 + caption text3; raised story card (body text2, 展开全文 label 500); one surface-strong card per play with capsule actions; answer sheet = caption labels over raised blocks, success section-title answer, warning-soft notice, 这道题没有配答案. Remaining: route tab still one grouped card with dividers (ClubStoryViews.swift); play cards are row cards, not the 496rpx photo card; tabs are segmented, not cy-tabs.`

## Not verified / outside my files
- No Xcode: compiles by construction only (APIs grepped: CYDS.Tone.raised/mediaScrim/fieldFocused, CYDS.Radius.card/inner, ClubMP.rpx, .cyPressable, CYButtonVariant, CYTextStyle cases).
- Outside my files: App/ClubCheckinRailView.swift (+4/-2 lines): `ClubCheckinDetailRows` gains `showsHead`/`showsVoucher` (default true) so the host can put the head on the canvas; cover frame 59×40 → ClubMP.rpx(234)×rpx(160) with radius inner.
- New key: club.vf.story.answerNone (keys/governance.json). check_scaffold aborts on the not-yet-added vf keys (expected).
- Gates: design_lint PASS, design_consistency PASS (hand divider 0), l10n PASS, locale_format PASS.

## Follow-up (lead round 2)
| item | MP value | before | after |
|---|---|---|---|
| hand dividers | — | 2 hits (Rectangle 0.5pt) | already `Divider().overlay(CYDS.Tone.hairline)`; gate hand divider 0 |
| customers filter | customers wxml:15-23 `.cus-chips` pill chips on canvas | segmented Picker in a grouped card | `ClubOpsCustomerFilterChips(selection: customerFilterBinding)` on canvas (ids/binding unchanged) |
| customers order | wxml:13-27 count → chips → search | chips → count (count is the list Section header) → bar search | unchanged order: chips still precede the count, because the count is drawn inside `ClubOpsCustomerListContent` (ClubOpsCustomerViews.swift). Needs that file to either drop its header or take a chips slot |
| settlement order | settlement wxml:9-97 ledger(+reference range) → funds → 个人收款 → settled card + withdraw → 各场次结算 → 各主题结算 | settled card → sessions → ledger(+range) → 个人收款 → funds/owner-only hint → topics | ledger(+range) → funds (stages + withdraw slot) → 个人收款 → settled card → owner-only hint → 各场次结算 → 各主题结算 |
| governance 解封 | governance wxss:33 `.row-act` label 600 title colour | `.inlineLink` blue text button | plain button, label semibold, Tone.text, 44pt hit |
| governance section gap | governance wxss:7 `.section` 40rpx | x4 (32rpx) | host stack ClubMP.rpx(40) when operation == .bans |
Notes: the reference range is still mounted only inside ClubDirectLedgerSection, so only owners see it; MP shows it to any summary viewer, and I did not add a new read for non-owners. In native the withdraw slot is inside ClubOwnerFundsSection, so it sits above the settled card. No new keys.

---

## pages/club/detail/index → App/ClubDetailView.swift (vf-clubs 12-11)

| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| Page top | nav spacer, cover begins **below** the nav bar (wxml:17) | ScrollView/List `.ignoresSafeArea(.top)`, hero behind the bar | cover below the system bar (ignoresSafeArea removed on both the scroll page and the 帖文 List) |
| Cover | 320 rpx, aspectFill, fade clear→38%→black .55 @68%→page black (wxss:34-60) | CYFullBleedHero 350 pt, progressive blur, caption over the photo | 320 rpx box with overlay cover + MP gradient (no blur) |
| Identity row | logo 112 rpx, radius md 24 rpx, brand fill, 6 rpx page-black ring, aspectFill; gap 20 rpx; row centred on cover edge (wxss:110-146) | logo 56 pt radius 12, raised fill, hairline, scaledToFit + padding, over the blur | 56 pt (scaled) radius rpx(24), CYColor.brand fill, rpx(6) bgPage ring, aspectFill; row lifted −56 rpx; px 28 rpx |
| Name | page-title 58 rpx 700, ellipsis (wxss:164) | .pageTitle | .pageTitle, textPrimary (unchanged size) |
| Share | 88 rpx circle, surface-subtle, glyph 36 rpx, right end of name row (wxss:148-162) | 44 pt circle, raised | rpx(88) circle, CYColor.bgSurfaceSubtle |
| Meta lines | 2 lines, margin-top 20 rpx, gap 12 rpx; chip = 38 rpx icon + 32 rpx regular primary text, gap 12 rpx (wxss:178-209) | bodyCompact / meta text at 0.88/0.84 opacity, lock/checkmark.circle label | two icon chips (person.2 / lock·checkmark), cardTitle regular, textPrimary, rpx gaps; 退出 at row end |
| Header face pile | none (wxml:43-88) | CYAvatarGroup + 「X 和其他 N 人」 row | removed (`people: []`) |
| Rejected reason | label 24 rpx, text-secondary (wxss:1139) | .font(.subheadline) .secondary | .cyText(.label), CYColor.textSecondary |
| Tab bar | cy-tabs px 32 rpx, right under profile (pb 8 rpx), 1 rpx border + 2 rpx `.feed-divider` (wxss:297-309) | CYTextTabBar px 16, 16 pt gap above, no divider | px rpx(32), gap 4 pt above, 2 rpx borderSubtle divider |
| 活动 head | `.ev-sec-head`: transparent rule + 「发布 +」 label 500 primary link at row end (wxml:206-210) | 「发布主题」 nav row in a grouped card | right-aligned 「发布 +」 text link (new key), a11y label 发布主题 |
| 概览 intro | `.ov-intro` body, line 1.4, text-secondary, page margins, no card (wxss:988) | grouped card, body primary | on page, body, textSecondary |
| 概览 facts | 3 surface-strong blocks, radius lg 32 rpx, pad 24/20/24/28 rpx, gap 32 rpx, centred value label-600 + micro label (wxss:999-1038) | inside a grouped card, left-aligned cardTitle + caption | MP blocks on page (ViewThatFits fallback kept) |
| 俱乐部勋章 | `.ov-badge-entry` 88 rpx, surface-strong, radius lg, px 28 rpx, label 600, arrow (wxss:1005) | grouped card with a system NavigationLink | MP bar with trailing chevron |
| 成员 head | `.ov-head` card-title 600 primary; 「邀请成员 ›」 caption 500 secondary; mb 32 rpx (wxss:1041-1066) | meta-semibold text2 | cardTitle primary; caption-medium secondary link; 16 pt gap |
| Member strip / locked | strip on page; `.ov-locked` elevated card radius lg, pad 32/28 rpx, centred label-600 secondary (wxss:1073-1120) | both inside a grouped card, locked as bodyCompact line | strip + 查看全部成员 row on page; locked = MP card |
| 身份未确认 notice | `.admin-tools-notice` danger-soft fill, danger caption, pad 16 rpx, radius sm (wxss:640) | grouped card, bodyCompact text2 | MP notice |
| 贡献榜 head | card-title 600 primary + 「综合 ▾」 caption 500 secondary (wxml:310-315) | meta-semibold text2 / meta | cardTitle primary / caption-medium secondary |
| 贡献榜 locked | `.ov-locked` card (wxml:344-347) | line inside the board card | MP locked card on page |
| 治理与安全 | `.overview-section` 28/32 rpx, 2 rpx bottom border; title body 700; 封禁申诉 accent + 举报俱乐部 warning inline label-700 text actions (wxml:352-360, wxss:438-458) | titled grouped card with two chevron nav rows (report red) | MP section: title + two inline text actions (brand / warningText), bottom border |
| 管理 quick acts | bare 5-col grid, pad 24/32/32 rpx; 98 rpx circle bg-interactive, 48 rpx glyph, gap 16 rpx, caption primary; 设置 = `more` glyph (wxss:468-484, wxml:393-396) | 3-col tiles with raised fill inside a grouped card; 44 pt circles; gearshape | MP 5-col (3 at AX sizes) bare grid, rpx(98) bgInteractive circles, caption labels (≤2 lines), `ellipsis` for 设置 |
| Floating 加入 | 68 rpx pill, px 32 rpx, label 700, bottom-right (wxss:211-244) | DS primary (52 pt) bottom-right | unchanged (DS button has one size; see gaps) |
| Copy | — | — | new key `club.vf.detail.publishLink` 发布 / Publish; all other copy reuses existing keys whose zh matches the MP verbatim |

Page-map note:
`vf 12-11: header now MP layout (320 rpx cover under the bar fading to black, 112 rpx brand-filled logo with page ring on the cover edge, name + 88 rpx share, two icon meta lines with 退出; no face pile); tab bar px 32 rpx + 2 rpx divider; 活动 「发布 +」 head link; 概览 intro/facts/勋章/成员 head/locked cards/身份 notice/贡献榜 head/治理与安全 drawn as the MP .ov-* blocks on the page; 管理 quick acts = bare 5-col 98 rpx circles. Remaining: event cards are rows inside one card (ClubActivityListContent / ClubPublicActivityListView, not .ev-card); joined viewers still get the ClubActionPanel 成员身份 card under the header on 帖文/活动/管理; floating 加入 is the 52 pt DS button not the 68 rpx pill; NOW / stats / projects / folds are shared components in grouped cards; member list rows, leaderboard rows and member strip live in ClubDetailR8Mounts / ClubGap*.`

## Not verified / left undone
- No compiler: Swift written against existing APIs only (CYColor.* MP tokens, ClubMP.rpx, cyText, LinearGradient stops). Contract checks referencing ClubDetailView: same 15 pre-existing failures before and after, no new ones (test_g8 header check now passes its people/Label asserts and stops at the pre-existing `onReportClub: nil,` assert).
- Gates: check_design_lint / check_design_consistency fail only on other workers' files (ClubOperationsViews.swift raw hex in a comment line 1811; ClubGovernanceViews.swift hand divider ×2); nothing in ClubDetailView.swift. check_l10n PASS, check_locale_format PASS.
- Gaps outside my file: ClubActivityListContent (event card = MP `.ev-card` 260 rpx cover, status pill on cover, 3-stat row), ClubActionPanel (default-placement 成员身份 section shown to joined members under the header; MP has nothing there), CYDSButtonStyle (no 68 rpx compact pill for `.join-float`), ClubBadgeManagementNavigationEntry uses `medal` glyph (MP star), catalog en "Ban Appeal" is Title Case (TRANSLATION.md wants sentence case: "Ban appeal").
- No edits outside App/ClubDetailView.swift.

---

## vf-clubs rows: club/create + club/edit (App/ClubOperationsViews.swift)

The page stays a SwiftUI `Form`, so the helper sections it embeds from other files (media, positioning pickers, welcome note, club data) keep working. It is now drawn with MP metrics: per-row backgrounds and insets, a flat page background, and no ambient glow.
No new catalog keys. Every string is an existing key (`club.ops.manage`, `club.ops.dissolve`, `club.host.requiredHint`, ...). keys/operations.json = {}.

Note: the MP pages wrap in `.theme-merchant` (light, #F3F4F4). Per the lane brief (player domain is dark-only) the native page keeps the dark ground and uses the MP *dark* token values (`page {}` block), as the MP wxss comments ("黑页上", "#1C1C1E 卡") describe.

## pages/club/create/index

| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| page ground | `--cy-bg-page` flat (create wxss:5) | `socialLiquidCanvas` (black + ambient glow) | `CYDS.Tone.bg` flat |
| page gutter | `--cy-page-x` 32 rpx (wxss:5) | system inset-grouped margin | `contentMargins(.horizontal, rpx 32)` |
| nav bar | back + `n / 4` (label 24 rpx, text-secondary), no title (wxml:6-10) | inline title 创建俱乐部 + `.secondary` count | title removed (iOS 18+, `toolbar(removing: .title)`), count `.cyText(.label)` text3 |
| intro | 建一个俱乐部 58 rpx / 800, bottom-aligned, 开始创建 under it (wxml:34-37, wizard-intro.wxss) | title2 bold in a grouped card row | `.pageTitle` heavy, clear row, pushed low (`containerRelativeFrame` 60 %), 开始创建 on the pinned bar |
| progress | 4 pill segments 8 rpx tall, gap 12 rpx, done/current white, rest white 8 %, margins 32/40 rpx (wxss .cc-progress/.cc-seg) | `CYStepProgressHeader` (第n步，共4步 + ring) | MP segment track (a11y label 第n步，共4步, same identifier) |
| step question | `.cy-h1` 58 rpx / 800, lh 1.25, mb 40 rpx (wxml:51) | title2 bold | `.pageTitle` heavy, 40 rpx under the track |
| step 1 type option | glass card rgba(28,28,30,.82), radius 24 rpx, padding 40×32 rpx, gap 24 rpx, 1 rpx subtle border, name 28 rpx/600, 40 rpx radio; selected = white card, black text, inverted dot (wxss .cc-opt/.cc-radio) | Settings checkmark list with SF icons | MP cards exactly (no icons, as MP) |
| step 2 directions | wrapping pills min-h 88 rpx, padding 20×32 rpx, gap 24 rpx, icon 32 rpx, text-body on glass; selected white/black (wxss .cc-chips/.cc-chip) | checkmark list | MP pills in `TemplateChipFlow` |
| 已选 n / 3 | under the pills, mt 32 rpx, label 24 rpx, text-secondary (wxml:75) | trailing in the step header | under the pills, `.label` text3 |
| step 3/4 fields | top label 24 rpx text-secondary + red `*`, input 96 rpx (textarea 180 rpx), radius 24 rpx, padding 28 rpx, empty #1C1C1E / filled #3B3B3D, 40 rpx between fields, error under the input (wxss .cc-field/.cc-input) | system LabeledContent rows + footer 俱乐部名称为必填 | MP top-label inputs (`Tone.card` / `Tone.fieldFocused` fills), `*` + VoiceOver hint 必填, name error under the name |
| city | input 城市* (wxml:111) | picker row in a grouped card | same picker row (behaviour kept) drawn as an MP input box |
| bottom CTA bar | padding 20 rpx / page-x / 24 rpx + safe area, `--cy-bg-card` ground (wxss .cc-bottom) | 12 pt / 16 pt padding, no ground | MP paddings, page-ground fill |
| success block | cy-empty lg success: check glyph 64 rpx text-secondary, title 36 rpx/600, sub 28 rpx, auto-width solid CTA (wxml:29-31, cy/empty wxss) | green check.circle.fill, headline, subheadline, full-width button, in a card | grey check, `.sectionTitle`, `.body` text3, auto-width primary, clear rows (no card) |
| copy | MP verbatim | unchanged (already MP) | unchanged |

vf 12-11: the create wizard now has the MP flat page, no nav title, the 8 rpx segment track, a 58 rpx / 800 question, glass type cards that turn white when picked, wrapping direction pills with 已选 n / 3 under them, top-labelled 96 rpx inputs with empty/filled fills and a red *, the MP bottom bar, and the cy-empty success block. Remaining gaps: the cover/logo block is the shared ClubProfileMediaSection (other file, grouped header), not the MP 16:9 cover with the overlapping logo; 城市 is still the city-picker row (now drawn as an input), not a typed field; there is no intro to progress morph animation; iOS 17 keeps the inline nav title.

## pages/club/edit/index (cy-scene-club-edit)

| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| page title | `cy-page-title` 编辑资料 58 rpx / 800 under the bare nav bar (edit wxml:7, page-title wxss) | inline nav title 编辑资料 | in-page `.pageTitle` heavy row, nav title removed on iOS 18+ |
| page ground | flat page (club-apply-form) | ambient-glow canvas | `CYDS.Tone.bg` flat |
| section label | `.sec-label` 24 rpx text-secondary, 8 rpx inset, 14 rpx bottom (club-apply-form.wxss:3-4) | system footnote header | `ClubEditSectionLabel` (`.label`, text3, textCase nil, 8/14 rpx) |
| card | bg-elevated #1C1C1E, radius 32 rpx, padding 8×32 rpx (scene wxss .cle .card) | system grouped row bg, default insets | `listRowBackground(Tone.card)`, 32 rpx side insets, subtle separator tint (radius stays the system inset-grouped radius) |
| form row | min-h 104 rpx, label 32 rpx / 500 primary, value 28 rpx text-body right-aligned, red `*` on 名称/城市 (club-apply-form .frow/.fl/.fi/.req) | system LabeledContent, footer 名称和城市为必填 | 104 rpx min rows, `.cardTitle` medium label + red `*`, `.body` text2 value, footer removed (VoiceOver hint 必填) |
| 俱乐部介绍 | textarea + 「n / 200」 inside the card (wxml:76-80) | field + counter in the footer | ~150 pt text area, counter right-aligned inside the card |
| 会员经营配置 switches | label only (wxml:131-142) | label + clubR1 explanation line | label only, `.cardTitle` medium |
| quota | 180 rpx right input + 个 in text-body, gap 10 rpx (scene wxss .operation-input) | 96 pt input, 4 pt gap | rpx 180 input, rpx 10 gap, `.body` text2 unit |
| admin lock card | title 28 rpx/600 text-body, sub 22 rpx tertiary, 当前 22 rpx text-body, padding 24×28 rpx (wxss .op-locked) | bodyMedium / meta secondary | MP sizes and colours |
| 危险操作 | red sec-label; danger-soft card radius 32 rpx, padding 28 rpx, gap 16 rpx; title 32 rpx/600 red; copy 24 rpx text-body; full-width outlined red pill 88 rpx, label 24 rpx/600 (wxml:146-156, wxss .danger-*) | grey header, trash Label row, footer consequence | MP danger card: red label, soft-red row, title + consequence + outlined pill (same id `club.ops.dissolve`, same pop-up) |
| bottom bar | padding 16 rpx / page-x / 24 rpx + safe, gradient transparent→page 30 % (club-apply-form .bottom) | 12 pt / 16 pt, no ground | MP paddings + gradient |
| section order | 形象→基础信息→介绍→定位→会员经营配置→危险操作 | same | same (app-only welcome/开放设置/数据 after) |
| states | skeleton 正在读取俱乐部资料 / 暂无编辑权限 / 编辑资料没能打开 (wxml:3-7) | already MP copy | unchanged |

vf 12-11: the edit page now opens on the MP 58 rpx 编辑资料 title, with flat ground, sec-label headers, #1C1C1E cards with 104 rpx rows (32 rpx / 500 labels, text-body values, red * on 名称/城市), the counter inside the 介绍 card, label-only switches, the MP lock card, the soft-red 危险操作 card with an outlined danger pill, and the gradient save bar. Remaining gaps: card corner radius is the system inset-grouped radius, not 32 rpx (still a Form); the 俱乐部形象 and 定位 rows come from ClubProfileMediaSection / ClubProfileChoiceControl in other files (unchanged); the dissolve pop-up order (blockers before confirm) is unchanged; switch on-colour is system green, not #0E9E73.

## Not verified / outside my files
- Not compiled (no Xcode). APIs used: `contentMargins(_:_:for:)`, `containerRelativeFrame(_:alignment:_:)`, `Text.foregroundStyle` (iOS 17), and `toolbar(removing: .title)` behind `#available(iOS 18, *)`. Repo types used: `TemplateChipFlow` (TemplateDetailXbChrome.swift), `ClubDirectionIcon`, `ClubMP.rpx`, `.cyPressable`, `.cy(_:fullWidth:)`.
- No edits outside App/ClubOperationsViews.swift. ClubCreateHostApplicationLink.swift is untouched.
- Gates: design lint, typography lint, design consistency, l10n and locale format all PASS with no new counts for this file.

---

## vf-clubs rows — customers / customer-detail / notify / settlement (worker "customers")

Files edited: App/ClubOpsCustomerViews.swift, App/ClubOpsNotifySections.swift, App/ClubOpsSettlementViews.swift, App/ClubNotificationAudienceView.swift. No edits outside them. New catalog keys: none (keys/customers.json is `{}`; every string reused an existing key).
Units: rpx -> pt via `ClubMP.rpx` (0.5 pt/rpx on 375 pt). "x1..x6" = CYDS.Space (MP space-1..space-5 after mp-tokens).

**Palette finding for the lead:** all four MP pages (and every pages/club/* page) wrap their content in `<view class="theme-merchant">`, which in tokens.wxss is the LIGHT merchant palette (page #F3F4F4, index.json backgroundColor #F3F4F4). The wxss headers cite dark Figma boards ("K1 客户 · 列表(暗)"), and the native host draws these pages on the dark player canvas. I matched against the dark (page{}) token values; whether club ops should go light is a lead / host decision (the canvas is owned by ClubGovernanceViews / ClubGovernanceCommandForm).

## pages/club/customers/index -> ClubOpsCustomerListContent / ClubOpsCustomerRowView
| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| count line | label, text-placeholder #9E9E9E (wxss .cus-count) | label, text3 | label, CYColor.textPlaceholder |
| filter chips | pill 68rpx visual/88 hit, 28rpx side pad, 20rpx gap, bg-interactive #4D4D4D / on = primary bg+fg, label 500 (wxss .cus-chip) | host segmented Picker | unchanged in host; new drop-in `ClubOpsCustomerFilterChips(selection:)` drawn to MP (host must swap, see below) |
| row pitch | avatar mt space-1, body pt space-1 / pb space-3, no gap (wxss .cus-row/.cus-body) | row pad 8 pt v + host gap 16 | row pad 0; host gap (32rpx) = MP pb space-3 + pt space-1 |
| avatar | 80rpx, body ml space-3 | 40 pt, gap x3, +4 top | 40 pt, gap x3, no extra top |
| name | card-title 32rpx 700 primary | cardTitle bold | same + textPrimary |
| name/备注 gap | space-1-5 (12rpx) | x1 | rpx(12) |
| 备注 tag | 2rpx × space-1 pad, radius-sm 16rpx, bg-raised, micro tertiary | 4 pt pad, radius inner 12, Tone.raised, text3 | rpx(2) × x1, radius rpx(16), CYColor.bgRaised, micro regular textTertiary |
| meta / sub | mt 12rpx, label, placeholder | spacing x1, label medium, text3 | spacing rpx(12), label regular, textPlaceholder |
| chevron | slide-arrow 28rpx, mt 20rpx, ml space-2, placeholder | meta, top x3, gap x3, text3 | caption, top rpx(20), leading x2, textPlaceholder |
| separator | 2rpx border-subtle from avatar right, under body pb space-3, none on last | 0.5 pt Tone.hairline at row bottom | max(0.5, rpx 2) CYColor.borderSubtle, offset space-3 under text, none on last |
| empty / filtered empty / errors | 还没有客户 / 没有符合条件的客户 + 查看全部客户 / 客户名单加载失败 + 重试加载 | already MP copy | unchanged |

## pages/club/customer-detail/index -> ClubOpsCustomerDetailContent and friends
| metric | MP value | native before | native after |
|---|---|---|---|
| head block | page-title name, 112rpx avatar top-right, .cd-last label placeholder | pageTitle, 56 pt avatar, text3 | same; last-interaction textPlaceholder regular |
| amount | mt space-4; label placeholder; value data-xl 64rpx 700, 12rpx below; locked = font-title 36rpx placeholder | each line a host-stack child (gap 16 + 16 top = 32 pt), text3 | one block: mt x4, spacing rpx(12), dataXL bold, locked sectionTitle textPlaceholder |
| phone | mt 12rpx, label placeholder, 88rpx call | host gap 16 + 8, text3 | rpx(12), textPlaceholder |
| section heading | label 500 tertiary, mt space-5 (48rpx), mb space-2 (wxss .cd-section) | Section header -> host gap 16 above and below | `ClubOpsCustomerSectionBlock`: 48rpx above (host gap + diff), x2 below, textTertiary |
| stat tiles | gap 20rpx; pad 28rpx × space-3; radius-lg; bg surface-subtle #141416; num sheet-title 44rpx 700; label caption placeholder | gap x3, pad 16×12, Tone.raised, numericTitle, text3 | gap rpx(20), pad rpx(28)×x3, CYColor.bgSurfaceSubtle, sheetTitle bold, textPlaceholder |
| record card | pad space-3×space-4, radius-lg, bg-elevated, gap 20rpx; date col 92rpx, day font-title 36rpx 700, month caption placeholder; title card-title 500; sub mt 12rpx; arrow 28rpx ml space-2 placeholder | gap x3, minWidth 46, numericTitle, text3, spacing x1/x2 | gap rpx(20), minWidth rpx(92), sectionTitle bold, textPlaceholder, sub rpx(12), arrow leading x2 |
| records empty | cy-empty title in 2rpx dashed border-strong, radius-lg | leading body text2, 1 pt dash | centred body textSecondary, rpx(2) dash, x6 pad |
| tag card (read) | pad space-3×space-4, radius-lg, bg-elevated; tags gap 12rpx; tag pad space-1×20rpx radius-sm bg-raised caption tertiary; remark caption tertiary | tags gap x2, pad x1×x2, radius 12 | gap rpx(12), pad x1×rpx(20), radius rpx(16), CYColor tertiary |
| editor tag input | 64rpx high, space-3 pad, radius-md, bg-raised, body | 52 pt Liquid field, focus fill | `ClubMPFieldChrome` rpx(64), x3, radius inner, bgRaised, body |
| 添加 | 64rpx pill, bg-interactive, label | 52 pt secondary button | `CYTextPill` (chip-height pill, 44 hit) |
| remark textarea | 160rpx, space-3 pad, radius-md, bg-raised | 52 pt min, Liquid field | rpx(160) min, x3 pad, bgRaised |

## pages/club/notify/index -> ClubNotificationAudienceView, ClubOpsNotifyContentFields, ClubOpsNotifyPreviewSummary, ClubOpsNotifyCampaignRows, ClubOpsNotifyAudienceRows
| metric | MP value | native before | native after |
|---|---|---|---|
| audience rows | `.row` 26rpx v pad, 20rpx gap, 1rpx hairline between, no stack gap | rows 12 pt apart (host card spacing), no hairline | one VStack(spacing 0), Divider between, rpx(26) pad, rpx(20) gap |
| row title / hint | body primary / caption tertiary, space-1 | system body, 2 pt | cyText body textPrimary / caption textTertiary, x1 |
| row count | caption tertiary, mr space-2 | caption tertiary | + trailing x2 |
| 已选 / 选择 | label tertiary; on = brand 700 | same | same |
| field label | label 600, --cy-text-secondary (= tertiary), * danger ml space-1, 12rpx over field | subheadline .secondary, 2 pt gap, 4 pt | cyText label semibold textTertiary, x1, rpx(12) |
| title input | 84rpx, 20rpx pad, 1rpx border-card, radius-sm 16rpx, bg-subtle rgba(255,255,255,.04) | 52 pt raised Liquid field r12 | `ClubMPFieldChrome.notify`: rpx(84), rpx(20), borderSubtle 1rpx, rpx(16), textPrimary .04 |
| content textarea | 240rpx, line-height 1.55 | 3–8 lines, 52 pt min | rpx(240) min, 5–8 lines |
| field error | cy-inline-error field, mt space-1 | .footnote | cyText caption dangerText |
| preview card | pad 20rpx, gap 12rpx, radius-sm, bg-subtle; count card-title 900 brand; note caption secondary(=tertiary) | pad 12, raised, numericTitle black, text2 | rpx(20), rpx(12), rpx(16), .04 fill, cardTitle black, textTertiary |
| delivery status rows | 5 `.row`s 26rpx, hairlines; title body primary; value label tertiary/primary/success/danger; 投递中 caption under 待投递 | LabeledContent rows 12 pt apart, system fonts | VStack(spacing 0) + Divider, rpx(26), body / label regular, same tints, 投递中 caption tertiary |
| outcome line | (toast in MP) | .headline | cyText cardTitle |

## pages/club/settlement/index -> ClubOpsSettlementSummaryCard, ClubOpsSettlementOwnerOnlyWithdraw
| metric | MP value | native before | native after |
|---|---|---|---|
| settled card | pad space-4, radius-md 24rpx, bg-elevated, page-x margin (wxss .settled-card/.section) | no card, no page inset | x4 pad, Radius.inner, CYColor.bgElevated, pageX inset |
| settled amount | data-xl 64rpx 800 numeric, 20rpx under label | data2XL (84rpx) | dataXL heavy monospaced, s2_5 spacing |
| label / unverified line | caption tertiary | same | same |
| 仅主理人可发起提现 | `.withdraw-hint` micro tertiary centred, under a disabled withdraw button | lock Label, .secondary | micro tertiary centred text, pageX (no dead button, as before) |

## page-map notes
- customers: `vf 12-11: count line, rows (no stack gap; 12rpx name/meta rhythm; 2rpx border-subtle line space-3 under text), 备注 tag, chevron and colours follow customers wxss; MP pill chip row built as ClubOpsCustomerFilterChips; gaps: host still draws the segmented Picker (and draws it above the count, MP order is count → chips → search), search is the nav-bar .searchable not the in-page cy-search, club pages are .theme-merchant (light) in the MP.`
- customer-detail: `vf 12-11: header/amount/phone in one block with MP offsets, .cd-section rhythm (48rpx above, 16rpx below), stat tiles (surface-subtle, sheet-title numbers), record cards (92rpx date column, 20rpx gap), tag chips, and MP-sized tag/remark inputs + 添加 pill; gaps: 编辑/保存/取消 and the edit heading live in ClubCustomerInlineEditor/host; light .theme-merchant palette not applied.`
- notify: `vf 12-11: audience list, delivery status and preview card now use the MP .row metrics (26rpx rows, hairlines, body/label type), MP fields (84/240rpx, 1rpx border, 16rpx radius, .04 fill) and the 12rpx label rhythm; gaps: host card (CYGroupedSectionCard) pads 16 pt and titles in meta instead of the MP 28rpx/0 card and body-700 section titles, preview still runs through the host review step.`
- settlement: `vf 12-11: 已入账分润 card is the MP settled-card (inset, elevated, radius-md, data-xl 800) and the owner-only hint is the MP micro centred line; gaps: host order (MP: direct ledger → reference range → funds stages → 个人收款 → settled card + withdraw → 各场次结算 → 各主题结算), the sessions section (ClubPayoutReceiverView) and topic rows are not MP-styled.`

## Needed host changes (not made: files owned by others)
1. App/ClubGovernanceViews.swift ~800-810: replace the `CYGroupedSectionCard { Picker(... customerFilterBinding) ... .cyAdaptiveSegmented() }` with `ClubOpsCustomerFilterChips(selection: customerFilterBinding)` (same keys/ids/binding); ideally after the count line (MP order count → chips → search).
2. App/ClubGovernanceViews.swift ~1562-1600 (settlement): reorder to the MP order above; settled card + withdraw before 各场次结算.
3. App/ClubGovernanceCommandForm.swift ~386-396 / ~705: MP section titles are body 700 primary outside the card (`.section-title`), card padding 0 × 28rpx; host uses CYGroupedSectionCard (meta semibold text2 title, 16 pt padding).
4. App/ClubPayoutReceiverView.swift `ClubSettlementSessionsSection`: system fonts, no card/inset (MP .topic-row: space-4 pad, radius-md, bg-elevated, name/amount card-title 800, meta micro tertiary).

## Not verified / gates
- No Xcode: compiled by construction only (all APIs grepped: CYColor.textPlaceholder/bgSurfaceSubtle/bgInteractive/bgRaised/bgElevated/borderSubtle/actionPrimaryBg/Fg, CYTextPill, CYListRowButtonStyle, CYHaptics.selection, ClubR1WrapLayout, cyText(_:weight:monospacedDigit:)).
- Gates: design lint reports 0 hits in my four files; the overall FAILs are in other workers' files (ClubOperationsViews raw hex in a comment, ClubGovernanceViews hand dividers, a stale ClubBadgeManagementView allowlist entry). l10n PASS, locale format PASS, no new keys.
- `ClubPP2FieldChrome` is now unused (kept, no call sites).

---

## vf-clubs rows: event-ops + enroll (worker "events")

Files edited: App/ClubOpsEventView.swift, App/ClubOpsEventFormFields.swift, App/ClubEnrollmentView.swift (only).
New keys: scratchpad/keys/events.json (4 keys; `主题` reuses `club.gov.field.topicName`).
Tokens: CYDS.* (re-pointed by mp-tokens) + `ClubMP.rpx(...)` for page literals. No `.font(.system(size:))`.

## pages/club/event-ops/index → App/ClubOpsEventView.swift (+ ClubOpsEventFormFields.swift)

| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| page container | `.page` black, sections `margin: space-4 page-x` (wxss:11-13) | inset-grouped `List` + liquid canvas | `ScrollView` + `VStack(spacing: CYDS.Space.x4)`, `pageX` sides, flat canvas (socialLiquidCanvas → cyLiquidCanvas, flat after mp-tokens) |
| page bottom padding | space-8 96 rpx + safe (wxss:11) | List default | `ClubMP.rpx(96)` |
| section title | font-title 36 rpx, 800, primary (wxss:14) | system List header (footnote caps, secondary) | `.cyText(.sectionTitle, weight: .heavy)` primary, header trait (`ClubOpsEventMPSectionTitle`) |
| card | margin-top 24 rpx, radius-md 24 rpx, bg-elevated, no outline (wxss:20) | system inset-grouped section | `ClubOpsEventMPCard`: `.padding(.top, x3)`, `CYDS.Tone.card`, `CYDS.Radius.inner` (= radius-md) |
| row | min-h 120 rpx, 0 32 rpx, gap 16 rpx (wxss:21) | system row ~44 pt | `ClubOpsEventMPRow`: `minHeight ClubMP.rpx(120)`, `x4` sides, `x2` gap |
| row title / meta / value | body primary / caption tertiary / label tertiary (wxss:24-27) | system body + Label icons, subheadline secondary | `.bodyCompact` text / `.caption` text3 / `.meta` text3, no glyphs |
| divider | 1 rpx border-card inset 32 rpx (wxss:30) | system separator | `Divider().overlay(hairline)` inset `x4` |
| 本场管理 rows | [本场名册 · 仅核销权限可见] / 主持小费 · 暂不可开通 / 取消本场 (wxml:33-77) | footnote Label w/ eye icon, LabeledContent, consequence subtitle, `calendar.badge.minus` Label | MP title/value rows; consequence line dropped on hub (1121); cancelled = 本场已取消 + 原因 + red value |
| 本场名册 title | section title 「本场名册 · N 人」 (wxml:85) | Label row with icon in a section | section title (still pushes full roster, small tertiary chevron) + inline roster 12 rpx below |
| 日期清单 card | series rows (title·recurrence, 候补 meta, value 编辑未来场次), `.row--sub` 72 rpx caption toggle, 添加日期 + plus (wxml:123-172) | NavigationLink rows w/ calendar icons, tint-blue 编辑未来场次, 添加日期 w/ hint line; footer 仅可修改… | MP rows; `.row--sub` 72 rpx caption row; 添加日期 title + trailing plus; addHint + footer removed |
| empty states | cy-empty: body 600 title, 48/32 rpx, solid CTA (cy/empty wxss) | ContentUnavailableView w/ icon, secondary CTA | `ClubOpsEventMPEmpty` (no icon), 发布主题 `.cy(.primary)` |
| 重复方式 | no card; field-label 24 rpx 600 text2 + red *; field-picker 84 rpx, radius-sm, 1 rpx border; section-note caption tertiary / warning (wxml:179-201, wxss:31-36,15-17) | List row `Picker(.menu)`, subheadline facts, warning Label w/ triangle; footer 最多排未来 90 天 | field label 主题 *, Menu-backed field box `rpx(84)` / `rpx(16)` / hairline, caption notes, warning caption w/o glyph; footer removed |
| 容量与候补 CTA | `.primary-cta` margin-top 28 rpx, cy-btn primary (wxml:269-271) | List row, clear background | `.cy(.primary)` full width, `.padding(.top, ClubMP.rpx(28))` |
| error / denied | cy-error retry = solid pill; no-permission: lock + title + solid 返回, no sub (wxml:16-19) | secondary buttons; denied had explanatory body | `.cy(.primary)`; denied body removed |
| form: 容量与候补 header | section title 36/800 (wxml:252) | meta semibold text2 | `ClubOpsEventMPSectionTitle` |
| form: waitlist switch | `.switch-row` 100 rpx, border-top hairline, body 700, no card (wxss:43-44) | card-filled Toggle 58 pt | Divider + Toggle, `rpx(100)`, `.bodyCompact` bold |
| form notes / payment notice | caption tertiary; warning caption (wxss:15-17) | meta text2; warning Label w/ triangle | caption text3; warning caption, no glyph |
| occurrence badges / meta (series browser) | caption: editable primary, locked secondary, cancelled danger (wxss:84-88) | subheadline Labels with icons, success/warning tints | caption words, no glyphs, MP colours |

vf 12-11: event-ops hub is now the MP page (black ScrollView of 36 rpx / 800 section titles over elevated radius-md cards of 120 rpx rows with inset hairlines, row title/meta/value type, solid state CTAs, cy-empty blocks, field-label + field-picker topic box, MP switch row in the series form); remaining gaps: inline roster chip tabs + member rows live in ClubOpsEventInlineRoster.swift (not restyled), capacity/offer fields stay in the pushed form (MP has them inline), roster title keeps a small chevron for the full-roster push, cy-page-title large title not drawn (inline nav title kept for tests/lint), MP root is `theme-merchant` (light) but the native page stays dark per lane brief.

## pages/club/enroll/index → App/ClubEnrollmentView.swift

| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| card gap | `.team` margin-bottom space-3 24 rpx (wxss:20) | 16 pt (x4) | `CYDS.Space.x3` |
| page top / bottom | sub padding-top space-1; page bottom space-5 48 rpx (wxss:5,13) | x3 / x8 | x1 / x6 |
| sub line | label 24 rpx, `--cy-text-secondary` (= tertiary) (wxss:13) | subheadline secondary | `.cyText(.meta)` text3 |
| 正在更新报名名册… | pill, 8/24 rpx, radius-pill, bg-elevated, caption tertiary, no spinner (wxss:17) | card with ProgressView + shimmer | centred `Capsule` `CYDS.Tone.card`, caption text3 |
| team card | bg-elevated, radius-lg 32 rpx, clipped (wxss:22) | CYGroupedSectionCard (inner spacing x3) | custom VStack, `CYDS.Tone.card`, `CYDS.Radius.card`, hairline full width |
| team head | padding space-4, press scale .99 (wxss:23-24) | plain button inside card padding | `.padding(x4)`, `CYPressScaleStyle(scale: 0.99)` |
| cover | 200 rpx, radius-sm 16 rpx (wxss:25) | 72 pt ScaledMetric, radius inner | `ClubMP.rpx(200)`, `ClubMP.rpx(16)` |
| team name / meta | 36 rpx 600 primary / body tertiary, 12 rpx gap (wxss:27-28) | headline / subheadline secondary | `.sectionTitle` semibold text / `.bodyCompact` text3, `rpx(12)` |
| arrow | arrow-right 32 rpx placeholder, rotated 90° closed / -90° open (wxss:29-30) | chevron.right/down swap, footnote | chevron.right `.cardTitle` text3, `rotationEffect(±90)` |
| team body | 0 space-4 space-1 padding, border-top (wxss:34) | in-card Divider + x3 spacing | Divider + `x4` sides + `x1` bottom |
| summary | one line 已支付 N 人 · 可退款 N 人 · 截止 X (wxml:52-55) | three LabeledContent fact rows | one Text line (`club.vf.enroll.*`), bodyCompact text2 |
| money rows | 8/16 rpx block + hairline; row 16 rpx; label body 500; tag caption tertiary; nums caption secondary (wxss:71-77) | subheadline/caption secondary | MP paddings; `.bodyCompact` medium; caption text3 tag; caption text2 numbers; hairline after |
| ticket | 24 rpx vertical, hairline between (wxss:36-37) | xs padding, no dividers | `x3` padding, Divider between tickets |
| ticket num | body 600 primary (wxss:40) | secondary | `.bodyCompact` semibold text |
| regs | 18 rpx top, rows 88 rpx min, 12 rpx v-pad, 16 rpx apart (wxss:42-45) | sm spacing | `rpx(18)`, `rpx(88)`, `rpx(12)`, `x2` |
| avatar / name | 56 rpx circle / label text2, 14 rpx left (wxss:47-48) | 46 pt / body primary | `rpx(56)` / `.meta` text2, `rpx(14)` |
| check-in word | caption, success / warning / secondary, no glyph (wxss:63-66) | subheadline Label with icon | caption Text, `CYColor.successText` / `warningText` / text3 |
| inline empties | cy-empty sm: caption 500 tertiary, centred, 16/24 rpx (cy/empty wxss:141-147) | subheadline secondary leading | `inlineEmpty` caption medium text3 centred |
| page empty | cy-empty fill lg kind=empty: 520 rpx art, title, club name, solid 返回 (wxml:30) | card + person.3 icon + secondary 返回 | on page, `CYEmptyIllustration` 260 pt, `.cy(.primary)` |
| load / denied / detail errors | cy-error: on page, solid retry pill; network = 网络连接失败 (wxml:12-27,48-49) | inside cards, secondary retry; detail always 报名详情加载失败 | on page, `.cy(.primary)`; detail failure distinguishes 网络连接失败 |

vf 12-11: enroll roster now matches MP metrics (24 rpx card gap, elevated radius-lg team cards with 200 rpx cover, 36 rpx name / body tertiary meta, rotating arrow, one-line paid/refundable/deadline summary, MP ticket/reg/money spacing and type, caption check-in words, floating-style refresh pill, on-page states with solid CTAs and MP empty art); remaining gaps: ticket name keeps `.font(.headline)` (pinned by Tests/ContractChecks/test_ui_workbench_navigation.py; MP is body 500), net amount not separately bold (one catalog line), loaded-roster stale error keeps the native card look, refresh pill sits in flow (MP floats), cy-page-title large title not drawn (inline nav title kept; UI tests read navigationBars["Enrollment roster"]), MP root is `theme-merchant` (light) but native stays dark per lane brief.

## Not verified / outside files
- No Xcode: compiled by construction only (APIs grepped: CYPressScaleStyle(scale:), cyText(_:weight:), CYEmptyIllustration(kind:size:), CYSectionFailure, ButtonStyle.cy(_:fullWidth:)).
- Gates: design lint PASS, design consistency PASS, l10n PASS, locale format PASS (unchanged counts for my files). check_scaffold stops at the catalog-key assertion listing `club.vf.eventOps.rosterCheckinOnly` (expected until the lead adds keys; also lists other workers' keys).
- Contract tests for my files pass (test_club_ops_event, test_club_enrollment_contracts, test_ui_workbench_navigation). Failing ones (test_club_ops_join_notify, test_club_member_pages, test_club_leaderboard_member_navigation) are on other workers' files.
- Shared structs in ClubOpsEventView.swift used by other pages were restyled to the MP row look: ClubOpsEventSeriesRowView (series list), ClubOpsEventOccurrenceBadgeText / MetaText (ClubSeriesOccurrenceBrowser). ClubOpsEventCapacitySection restyle shows in the pushed series form (ClubGovernanceCommandForm).
- No edits outside my three files.

---

## vf-clubs worker: ops (governance, roles, join-requests, badges)

Files edited: App/ClubOpsGovernanceSections.swift, App/ClubRoleAssignmentPicker.swift, App/ClubManagementView.swift,
App/ClubOpsJoinRequestSections.swift, App/ClubBadgeManagementView.swift. No edits outside these files.
New key (keys/ops.json): `club.vf.governance.appealNote` 申诉通过后解封，需重新入会 / "If your appeal is upheld, the ban is lifted and you can rejoin."

## pages/club/governance/index → App/ClubOpsGovernanceSections.swift (host App/ClubGovernanceViews.swift, ScrollView + LazyVStack)

| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| section container | `.section` margin 40rpx page-x (wxss:6) | `Section {} header:` inside a LazyVStack (no card, no page margin) | `ClubOpsGovMPSection`: page-x 32rpx side margin; host gap 32rpx (x4) between sections |
| section title | body 28rpx 700 text-title (wxss:8) | system Section header | `.cyText(.body, weight: .bold)`, Tone.text, header trait |
| ds-card | bg card #1C1C1E, card radius 32rpx, padding 0 28rpx, margin-top 32rpx (wxss:14) | none (bare rows) | `ClubOpsGovMPCard`: Tone.card, Radius.card, rpx(28) side padding, x4 under title |
| row | padding 26rpx 0, gap 20rpx, `.row + .row` 1rpx border-subtle (wxss:15-16) | VStack/HStack spacing 4/8 pt, no hairline | `clubOpsGovMPRow`: rpx(26) vertical, rpx(20) gap, hairline on rows after the first |
| row title / desc | body 28 text-title / caption 22 text-tertiary lh1.45 (wxss:18-19) | .headline / .footnote secondary | `.cyText(.body)` Tone.text / `.cyText(.caption)` Tone.text3 |
| status value | label 24, tertiary; ACTIVE danger, PENDING warning, tabular (wxss:21-24, 47) | .subheadline CYColor.dangerText/warningText/secondary | `.cyText(.meta, monospacedDigit:)` Tone.text3 / Tone.danger / Tone.warning |
| section empty | cy-empty sm: caption 22 500 tertiary, centred, 16/24rpx pad (暂无治理记录 / 暂无已提交工单) | .subheadline secondary left text | `ClubOpsGovMPEmpty` (same identifiers kept on the title) |
| report / appeal block | `.action-section` card padding 32rpx, title inside (wxss:10) | Section + header | `ClubOpsGovMPActionSection` (card, x4 padding, title inside) |
| report / appeal CTA | cy-btn primary, margin-top 24rpx (wxml:34,57; wxss:13) | host `.secondary` role = plain text button | `.buttonStyle(.cy(.primary))` applied over the host button, x3 above |
| appeal: no ban | cy-empty sm 当前没有可申诉的封禁 / 仅限期封禁可申诉 (wxml:39-42) | two text lines | `ClubOpsGovMPEmpty(title:sub:)` in the action card |
| appeal: ban card | ds-card row 封禁中的这条 + source·time·expiry + 封禁原因 (wxml:45-52) | plain VStack | ds-card row (title/desc styles) |
| appeal action note | caption 22 tertiary lh1.55, margin-top 16rpx: 「申诉通过后解封，需重新入会」 (wxml:54, wxss:12) | .footnote secondary 「申诉由平台裁决。申诉通过后解封，需重新入会。」 | `.cyText(.caption)` Tone.text3, x2 above; copy now MP verbatim (new key) |
| no-permission state | cy-empty no-permission fill lg: lock glyph box 240×180rpx, title 36 600, cta solid pill 88rpx 返回 (wxml:13-14; empty wxss) | ContentUnavailableView + secondary 52pt capsule | lock glyph (dataXL, text3) in 240×180rpx box, sectionTitle 600, reason body text3, solid accent capsule rpx(88) 返回, centred (also used by roles / topic settings denials) |
| ban / transfer on member list (.members route) | `.row-act--danger` / `--warning` label 600 (wxss:31-34) | cy secondary capsules (red label) | label 24 600 Tone.danger / Tone.warning text actions, rows in one ds-card; transfer hint as row-desc |

## pages/club/roles/index → App/ClubOpsGovernanceSections.swift (.roles) + App/ClubRoleAssignmentPicker.swift

| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| 当前委派 | section title + one ds-card, owner row first (wxml:22-45) | bare `Section` rows in LazyVStack | `ClubOpsGovMPSection` + `ClubOpsGovMPCard`, owner row then assignments with hairlines |
| owner row | row-title (owner name) + `row-value--primary` 主理人 label 24 title colour (wxml:26-30, wxss:21-22) | .headline / .subheadline | `.cyText(.body)` / `.cyText(.meta)` Tone.text |
| assignment row | name row-title nowrap; desc caption tertiary `summary · 撤销`; role name label title colour (wxml:32-42) | .headline / .footnote secondary / .subheadline | body / caption text3 / meta Tone.text, row padding rpx(26) |
| 撤销 link | `--cy-danger`, caption (row-desc size) (wxss:31) | plain button, .footnote (system colour) | `.cyText(.caption)` Tone.danger |
| 分配固定角色 | section title + 3-row picker card + cy-btn primary 分配 (wxml:49-78) | Section header + plain text button opening the form | section title + `.cy(.primary)` 分配 (the pickers stay in the assign form; see gaps) |
| picker rows (form) | `.row` 26rpx 0, gap 20rpx; title body; `.row-pick` label 24 tertiary + 28rpx arrow tertiary 8rpx apart (wxss:15,39-41) | title default font, value text2, chevron .footnote semibold .tertiary | body title Tone.text; meta value + caption-size chevron, Tone.text3, x1 apart; rpx(26) vertical padding |
| empty | cy-empty fill lg title 暂无成员, no glyph (wxml:18) | ContentUnavailableView + person.3 glyph | centred sectionTitle 600 text, no glyph (identifier kept) |
| no-permission | cy-empty lock fill lg 当前身份不能管理角色 + 返回 | ContentUnavailableView | same MP empty layout as governance (above) |

## pages/club/join-requests/index → App/ClubManagementView.swift (+ App/ClubOpsJoinRequestSections.swift)

| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| list shape | one `request-card` per request, 16rpx apart (wxss:13-14) | rows inside one grouped List section | requests-only page: clear List row background, each request its own card (Tone.card, Radius.card, x3 padding), row insets x1 top/bottom (= 16rpx gap), separators hidden |
| card padding / radius / bg | 24rpx / 32rpx / bg-elevated #1C1C1E (wxss:14) | system cell | x3 / Radius.card / Tone.card |
| row layout | avatar 88rpx, gap 20rpx, name+time, 拒绝·通过 on the same line (wxml:27-41, wxss:16) | avatar, name/time/message, chevron; buttons in a separate equal-width row under it | avatar, rpx(20) gap, name/time, buttons trailing on the same line; stacks only when it doesn't fit (ViewThatFits); no chevron |
| name | body 28 600 text-title (wxss:19) | .headline | `.cyText(.bodyMedium)` Tone.text |
| 申请于 time | caption 22 `--cy-text-secondary`, 8rpx under name (wxss:20) | .subheadline secondary | `.cyText(.caption)` Tone.text3, x1 |
| join message | body 28 text-primary lh-normal, full width, 16rpx under row, no bubble (wxss:22-26) | meta text2 in a raised bubble, 3-line clamp, inside the name column | `.cyText(.body)` Tone.text, full width, x2 above, no bubble, no clamp |
| row buttons | min-h 88rpx, 0 32rpx, radius 24rpx, label 24; 拒绝 outline 2rpx rgba(255,255,255,.16) text-body; 通过 solid #F8F8F8/#0A0A0A; 12rpx apart; 正在拒绝…/正在通过… while acting; disabled .4 (wxss:27-34, wxml:34-41) | Liquid 56pt capsules raised/secondary, equal width | `ClubOpsJoinRequestRowButtonLabel`: rpx(88), x4 side, Radius.inner, meta; outline white .16 rpx(2) Tone.text2 / solid Tone.accent on Tone.onAccent; rpx(12) gap; progress copy from `ClubOpsJoinRequestCopy.progressKey`; .4 disabled; CYPressable press |
| intro 「N 条待审」 | label 24 `--cy-text-secondary` (wxss:7) | meta .secondary | meta Tone.text3 |
| refreshing float | text pill 8/24rpx, bg-elevated, caption tertiary, no spinner (wxss:9) | ProgressView + label in cyGlass capsule, padding 8 | caption Tone.text3 text pill on Tone.card, x1/x3 padding (identifier kept) |
| row action error | cy-inline-error: soft box radius 24rpx, 16/24rpx, glyph, title body 600, sub caption text-secondary, 重试 pill label 600 88rpx (inline-error wxss) | danger body semibold + footnote + cy secondary capsule | danger-soft (.14) box, Radius.inner, x2/x3, warning glyph, bodyMedium title, caption sub Tone.text2, 重试 label-600 rpx(88) text action (identifiers kept) |
| empty | cy-empty fill lg title 暂无待审申请, no glyph (wxml:20) | CYEmptyState with glyph | centred sectionTitle 600 Tone.text, no glyph (requests-only page) |

## pages/club/badges/index → App/ClubBadgeManagementView.swift

| metric | MP value (file:line) | native before | native after |
|---|---|---|---|
| 创建勋章 | cy-btn primary (in-page, radius 24rpx, 88rpx) (wxml:19) | `.cyLiquid(.primary)` 56pt capsule | `.cy(.primary)` (CYDS in-page button) |
| section title | 全部勋章 · N 枚 body 28 700 title colour; card 32rpx under (wxss:7-8) | label text2, x3 gap | `.cyText(.body, weight: .bold, monospacedDigit:)` Tone.text, x4 gap |
| ds-card | padding 0 28rpx, card radius, card bg (wxss:8) | CYGroupedCard (8pt vertical pad, rows with own 16pt inset) | own card: rpx(28) side padding, Radius.card, Tone.card |
| badge row | padding 24rpx 0, gap 24rpx, hairline from text column (88rpx+24rpx) (wxss:13-14) | 8pt/16pt padding, no dividers | x3 vertical, x3 gap, hairline inset rpx(88)+x3 |
| badge icon | 88rpx tile radius 24rpx field-idle bg; image aspectFit; else cy-icon star 40rpx (wxss:15-16, wxml:29-31) | 44pt image / ClubBadgeArt crest | rpx(88) tile, Radius.inner, Tone.card bg, scaledToFit image, else the MC-30 crest art (ClubBadgeArt) at rpx(88) |
| name / desc | body title colour nowrap / caption tertiary 2 lines (wxss:18-20) | bodyCompact / label text2 | `.cyText(.body)` Tone.text / `.cyText(.caption)` Tone.text3 lineLimit 2 |
| 颁发 | text link label 24 700 accent (#F8F8F8), min 88rpx, padding-left 20rpx (wxss:21-22) | `.cy(.secondary)` capsule | label 700 Tone.text text action, rpx(88) min hit, rpx(20) leading |
| refreshing | text pill caption tertiary bg-elevated, no spinner (wxss:11) | ProgressView + label | caption Tone.text3 pill on Tone.card |
| inline error | cy-inline-error (data kind): info-soft box, radius 24rpx, title body 600, 重新加载 pill | red label + text button in a grouped card | info-soft (.14) box, Radius.inner, info glyph, bodyMedium title, label-600 rpx(88) action |
| empty | cy-state-shell kind empty 还没有俱乐部勋章 (MP empty art) | CYLiquidEmptyState medal glyph | `ClubMPEmptyState` (MP two-layer art) |
| 颁给谁？ sheet | cy-sheet title leading 36rpx 700; caption 勋章：X caption tertiary, 20rpx under; rows on the panel: avatar 72rpx, gap 24rpx, 20rpx pad, min 88rpx, hairline top; name body; 主理人 label tertiary (wxss:30-35) | centred sheetTitle + bodyCompact caption, rows in a grouped card | leading sectionTitle bold; caption Tone.text3 rpx(20) under; rows straight on the sheet with top hairline, rpx(20) pad, rpx(88) min, x3 gap, body name, meta 主理人 Tone.text3; .45 while busy; CYPressable |
| 创建勋章 sheet title | cy-sheet `.sh__title` leading 36rpx 700 | centred sheetTitle | leading sectionTitle bold |
| owner-only note | — | label text2 | caption text3 |

## Page-map notes

- pages/club/governance/index: `vf 12-11: 治理记录 / 我的平台工单 are MP section titles over one ds-card (28rpx pad, 26rpx rows, hairlines, body/caption text, danger/warning status text); report/appeal are action-section cards with the cy-btn primary; appeal note copy now verbatim; section and page empties/no-permission match cy-empty sm/lg. Gaps: 对成员执行 card lives in App/ClubOpsMemberActionCard.swift (not restyled); 解封 is the host's text-link style (blue, not title-colour bold); report mode lacks the 举报目标 row on the page; native keeps the 共 N 条 count lines.`
- pages/club/roles/index: `vf 12-11: 当前委派 is one MP ds-card (owner row first, name/summary · red 撤销/role name in MP sizes), 分配固定角色 title + cy primary 分配, 暂无成员 and no-permission are the MP lg empties; form picker rows use MP row-pick sizes. Gaps: member/role pickers + 可见客户手机号 live in the assign form (MP shows them inline on the page); picker sheets are CYPickerSheet (search field, no 已选/选择 marks).`
- pages/club/join-requests/index: `vf 12-11: each request is its own MP request-card (24rpx pad, 32rpx radius, 16rpx apart), avatar/name 600/申请于 caption with 拒绝 (outline) · 通过 (solid) 88rpx rounded buttons on the same line, message full-width body, refresh pill, MP inline-error and title-only empty. Gaps: avatar 40pt (MP 44pt; CYAvatarSize has no 44); approve/reject confirmation is still the layered review sheet (MP: centred modal / editable reject modal); intro line sits in the List header inset.`
- pages/club/badges/index: `vf 12-11: cy primary 创建勋章, 全部勋章 · N 枚 bold title over a 28rpx-padded ds-card, 88rpx icon tile (crest fallback kept per MC-30), body/caption text, 颁发 as a bold text link, hairline from the text column, refresh pill, MP inline-error, MP empty art; 颁给谁？/创建勋章 sheets have leading 36rpx bold titles and bare hairline rows. Gaps: no-art badges keep the MC-30 crest (MP: star glyph); sheets are native layered sheets (no ✕, per std tiers); member avatar 40pt (MP 36pt).`

## Not verified / left undone / host changes needed

- Swift not compiled (no Xcode). APIs used were grepped: `ClubMP.rpx`, `CYDS.Tone.{text,text2,text3,card,accent,onAccent,danger,warning,info,success,hairline}`, `CYDS.Radius.{card,inner}`, `CYDS.Size.{hairline,touch}`, `.cyText(_:weight:monospacedDigit:)`, `.buttonStyle(.cyPressable)`, `.buttonStyle(.cy(.primary))`, `CYOptionalAccessibilityIdentifier`, `ClubMPEmptyState`, `ClubMPAvatar`.
- On this branch CYDS still carries pre-MP values (e.g. Radius.card 16, Space x1..x8 4..32 pt); they match the MP rpx values at 375 pt once lane mp-tokens lands.
- Host changes needed in App/ClubGovernanceViews.swift (owned by another worker):
  1. `contentBans`: pass 解封 as a plain role (MP `.row-link` label 700 title colour) instead of `.inlineLink` (`.cy(.text)` blue); the section can then style it.
  2. Section spacing: the LazyVStack gap is x4 (32rpx); MP `.section` margin is 40rpx (`ClubMP.rpx(40)`).
  3. Roles: MP shows the member/role pickers + 分配 inline on the page; native opens the assign form (structure, not changed).
- App/ClubOpsMemberActionCard.swift (对成员执行 card, not in my list) still uses `Section` + system fonts inside the ScrollView host; it should use `ClubOpsGovMPSection` / `ClubOpsGovMPCard` / `clubOpsGovMPRow` from ClubOpsGovernanceSections.swift (rows: 选择成员 › / 选择期限 › / 封禁原因 (danger label 600) / 转让主理人 (warning)).
- Kept on purpose (behaviour / UI tests): 共 N 条记录 / 共 N 名成员 / 共 N 条工单 count lines (MP has none); join-request swipe actions; tap on a request still opens the detail page (no chevron now); badge confirm is CYFloatingDialog.
- Badge art: kept the MC-30 crest fallback (design_consistency_baseline allows it for this file); the MP uses a star glyph — swapping would need that baseline entry removed.
