# Prototype integration 12-18 — report (`proto/integrated-1218`)

Owner ask (12-18): "Incorporate all the new features and pages into the existing HTML files and mark them clearly so I
can make the necessary updates." Brief: `handoff/cloud-1218/PROTO-INTEGRATE.md` (branch `cloud/1218-briefs`).
HTML prototype only; only `proto/` and `handoff/` changed.

**12-19 · forms, palette, symmetry:** § “owner-1219g” below, `#/whats-new-1218?state=owner-1219g`, `#/forms-kit`. **12-19 round 4 · R2:** § “owner-1219f-R2” below. **12-19 round 4 · R3:** § “owner-1219f-R3” below. **Start here:** `proto/index.html#/whats-new-1218` — the first row in the review list. **12-19 round 3 (design standard):** `#/whats-new-1218?state=owner-1219d` and §§ “owner-1219e” (§7 components) and “owner-1219d” below. **12-19 round 2 + v4 alignment:** `#/whats-new-1218?state=owner-1219b` and §§ “owner-1219c” and “12-19 · owner review round 2” below. It has every new page, its
feature, why, what it replaces or extends, its entry, a link per state, and the open owner questions.

## 12-19 · owner-1219g · forms (current Revolut patterns), one palette, symmetry

Brief: `handoff/FORMS-REVOLUT-1219.md` (binding; patterns from §3 and §5 = the CURRENT Revolut app from the owner's
screenshots, not Mobbin's older version), with `NATIVE-RULES.md` and `DESIGN-DIRECTION-1219.md` (A 朱印). Only `proto/`
and `handoff/` changed. New code: `proto/pages/zzzzz-forms-1219g/` (it loads after every lane):
- `00-kit.js`: the palette layer, the symmetry normaliser and the form kit `P.fk`.
- `05-en.js`: the English strings.
- `10-forms.js`: the 17 rebuilt forms.
- `20-gallery.js`: `#/forms-kit` and the whats-new section.

**Open in the prototype:** `#/whats-new-1218?state=owner-1219g` (10 rows with state links; also at the top of the normal
index) and the reference page **`#/forms-kit`** (registry: new · pending · 12-19). Every rebuilt form is marked
`redesign · pending · 12-19` with an owner-1219g note.

### 1 · One palette
- **Before:** the 23 club-operator pages were drawn in R3's light paper set (`P.r3.LIGHT`). These were the director,
  live board, workbench, check-in, customers, settlement, payout, event ops, governance, enroll, join requests, roles,
  group code, notify, transfer, AI plan, edit, create, apply, badges and club topic pages. The player-side club pages
  were dark, but some surfaces used neutral system greys (`#1A1A1C` skeletons, `rgba(118,118,128,…)` segmented tracks,
  search pills, steppers and toggles, and `#2C2C2E` sheet ✕), not the warm tokens.
- **After:** every player surface uses the same tokens as 首页 / 设置 (`--bg #15110D`, card `#231D17`, raised
  `#2E261F`, ink `#F2EBDF`, accent `#FF6F61`). The club operator pages are player side, so they are dark now.
- **Light pages:** only the true merchant pages stay on the A light set. These are merchant-intro, sc-merchant-home,
  sc-make, topic-pricing, topic-pricing-partner, topic-merchant-info and topic-merchant-apply.
- **Fills:** the neutral-grey fills are re-pointed to the warm `rgba(118,104,88,.24/.32)` fills that home already uses.
- **Code changes:**
  - `channel/00-r3-kit-1219f.js`: `r3.LIGHT` is now a sentinel list and the operator ids moved to `r3.DARK`.
  - `clubs-a/zz-r3-1219f.js`: the same list change.
  - `clubs-b/club-director.js`: removed the R3 light-sheet overrides and the paper fade.
  - `club-live-board.js`: uses the dark map.
- **Measured:** the page background of all 245 pages is `#15110D`, except the 7 merchant pages (paper) and the review
  canvases (design-direction, whats-new, flow-map). Channel, post-feed and orient-world were `#0A0A0B` before; they now
  use the token. Every cover-photo ambient now fades to the token instead of `#0A0A0B`, and the channel side panel uses
  the warm card tint. The blue that remains on channel / post-feed comes from the blurred cover photo, which is content.
- Shots: `handoff/shots/owner-1219g/palette-before.jpg` / `palette-after.jpg`. They show director · workbench ·
  club edit · settlement · live board · event ops · club detail · home · settings, 402×874.

### 2 · Forms rebuilt (pattern → our style)
Kit parts, all drawn with our tokens, type and radii:
- **Field:** filled capsule field, 58 pt tall, r29, no border. The empty label sits at body size. When focused or
  filled, a 13 pt floating label sits on top of the 17 pt value. The fill goes one step lighter on focus. A trailing
  ⓧ clear button shows while editing.
- **Helper and counter:** a helper on the left and a counter on the right, 6 pt below the field.
- **Inline error:** validation starts after the first blur. It shows a red-tinted fill, a red ⓘ and the message under
  the field. The primary button stays disabled until the form is valid. There are no alerts for field errors.
- **Picker field:** the field has a trailing chevron and opens a large sheet. The search pill and the round Close
  circle sit on one row. Rows show a trailing secondary code and a ✓ on the selection, and the sheet has an empty state.
- **Split fields:** equal columns (年 / 月 / 日, 小时 / 分钟, 宽 / 高). Focus moves on when a column is full.
- **One-time code:** 6 boxes in two groups of 3 with a dash. It auto-advances, accepts paste, auto-submits and shows
  the 重新发送 00:57 countdown.
- **Segmented choice, amount, switch row:** full-width segmented control; amount field with a leading ¥ and a decimal
  pad; a switch row in the same capsule shape.
- **Bottom dock:**
  - A white primary capsule and a muted secondary capsule below it at the same width.
  - Disabled is a grey capsule with a dim label. Loading replaces the label with a spinner and blocks a second tap.
  - The dock sits above the (drawn) keyboard.
- **Confirm card:** a centred glass card, r40, with the value line (flag + number), one legal line, a white 确认 and a
  grey 返回.
- **Info sheet:** title, 1–2 lines and 知道了.
- **Permission priming:** illustration, title, one line, then 开启 / 暂不.
- **Consent page:** grouped items (icon + title + body), document rows with chevrons, a legal line and 同意并继续.
- **Chrome:** back and help are round glass circles on forms (§5). Login uses the soft warm glow at the bottom.

Every form has the states **f-empty · f-focused (keyboard up) · f-filled · f-error · f-loading**. Its own states are
mapped onto them where they meant the same (e.g. normal → f-empty, submitting → f-loading, invalid → f-error).

| Form (page id) | Before | After | Own states mapped |
|---|---|---|---|
| Login (`login`) | Grouped rows 手机号 / 验证码 with inline 获取验证码, Apple, 登录 | 国家或地区 picker → +86 phone → confirm card → 6-box code (`code`, `code-error`, `code-loading`) → consent page (`consent`) | normal, submitting, error |
| Age gate (`age-gate`) | Year / month / day wheel | Three equal 年 / 月 / 日 fields, age helper, "2 月没有 31 日" error | normal, submitting, error |
| Guardian (`guardian-auth`) | 称呼 row + long date wheel; code boxes | 称呼 field + counter, split birth date, relation picker; child code in the kit OTP | guardian, child-enter, code-invalid |
| Participant info (`address-edit`) | Bordered label fields, 使用本机号码 row | Name, +86 phone with 本机号码 action, relation picker, default switch | normal, edit, invalid, submitting |
| Invoice title (`invoice-title-edit`) | Segmented + key–value rows | 单位 / 个人 segmented (personal hides 税号), name, tax ID check, email, default | normal, edit, submitting |
| Appeal reason (`play-arrive`) | Info card + 填写申诉 / 先不申诉 | Reason picker, note (min 6, counter), photos; 填写申诉 now opens it | — (entry from appeal) |
| Team create (`team-create`) | Grouped rows and a toggle | Session picker with time code, team name, size segmented 2 / 3 / 4, invite-only switch | normal, submitting, error |
| Club create (`club-create`) | Step 3 grouped fields | Cover / logo tiles, name ("已被使用" error), intro counter, city picker | step3, name-taken |
| Club edit (`club-edit`) | Light page, key–value rows | Dark; every field the same capsule; split 关键词 / 风格; type / focus pickers; switches; 解散 as a secondary-style button | normal, draft |
| Publish post (`post-compose`) | Threads composer | Post-to picker, body with 500 counter, photo tiles, who-can-reply picker, 存草稿 secondary | draft, submitting |
| Topic editor fields (`publish-topic`) | Inline title textarea | Name, intro, city, duration split, ¥ price amount (two-decimal error) | — (normal composer kept) |
| Play editor fields (`template-editor`) | Grouped editor rows | Name, type picker, rules (min 10), answer, points / hints split | draft, submitting |
| Game import (`game-import`) | Source rows + bordered fields | Link field with 粘贴 action and URL check, cover / screenshot, name, category picker, intro; 扫描二维码 secondary | normal, filled, reading, failed |
| AR model import (`station-reveal`) | Slider and number rows | File picker (size code, "超过 20 MB" inline error), name, placement segmented, size split, fallback switch | too-big |
| Merchant collectible (`sc-make`, light) | Details rows | File, name, story, rarity segmented, only-here switch, on the light merchant set | details |
| Merchant invite (`club-director`) | Two-step sheet | Merchant search picker with distance, stop picker, ¥ per-person price, note, confirm card before sending | merchant-confirm |
| Settings edit (`profile-edit`) | Row list → sub-sheets | Nickname (taken error, 30-day helper), bio counter, route and home-city pickers | editing, submitting, nick-error, save-taken, nick-checking |

- No postal-address form exists in the app. The mini-program's `addressinfo` page is the participant form
  (`address-edit`), so the "address" item in the brief is covered by that row.
- Shots for each form:
  - `handoff/shots/owner-1219g/<page>-before.jpg`: the original form, taken at `ef81a945a`.
  - `<page>-after.jpg`: zh, the five states left to right.
  - `<page>-after-en.jpg`: the same five states in en.
- `forms-kit-after(.jpg|-en.jpg)`: overview, field states, picker sheet, confirm card, info sheet, buttons, priming,
  consent.

### 3 · Symmetry
- **Side margin:** one 16 pt side margin (`--fk-m`) on every page. The shared classes (`.pad`, `.lt`, `.group`,
  `.field`, `.a1-*`, chips and rails, docks) are set in CSS.
- **Lane kits:** they hard-code 20 pt (r2, r3, r4, r5, clubs-b). A small normaliser runs after every render and on
  sheets:
  - Any block whose two side margins are both 20 becomes 16.
  - A full-width container whose two side paddings are both 20 becomes 16.
  - Card corners of 22 / 26 become the single card radius 20.
  - Review canvases are left alone.
- **Radii:** cards and groups r20; fields and buttons are capsules; sheets r38; the confirm card r40.
- **Form rhythm:** title → subtitle 8 → first field 24 → fields 12 apart → helper 6. Grids are equal columns.
- **Measured** (blocks with equal left and right edges, first state of every page): **983 blocks at 16 pt and 6 at
  20 pt, vs 124 and 869 before.** The other values are nested inside cards: 16 + inner padding.

### Checks (Playwright, 402×874)
- Every page × every state, zh and en: **2,270 states in zh and 2,270 in en** (245 pages plus `forms-kit`, including the
  new f-states). **0 page or console errors** and no render-error box.
- Horizontal scroll: every hit from the first pass was re-shot after a 1.3 s settle, and **0 remain**. The hits were
  the push animation caught mid-slide.
  - en `roam?state=offline` was flagged once and was clean on 5 later runs, on both builds.
  - Fixed in this pass:
    - `onb-location`: the full-bleed dock still had −20 margins inside a 16 pt page.
    - en `free-explore`: the “Change merchant” row was 20 pt too wide. This predates the pass; the row now wraps.
- **Back → real parent:** 0 mismatches. Every pushed page's back lands on its `P.parentOf` parent. `forms-kit`
  goes back to the whats-new index.
- **Last element reachable:** every form has the bottom dock and nothing under it. The same 15 states are flagged on
  the untouched baseline: roam passport ×2, post-feed ×6, channel ×5, set-reward and design-direction C home ×2. They
  are hidden horizontal panes or rails that the detector counts, so they are not new.
- `node vm.Script` passes on all four new files and the three edited lane files. `check_native_rules` was not run
  from the cloud.
- **Noted, not fixed:** one existing page requests `cdnjs.cloudflare.com` (blocked here, and blocked in China). It was
  there before this pass (README rule 7). Lane owner to remove.

### Open questions for the owner
1. Club operator pages (director, workbench, settlement …) are now dark like every player page, because the brief
   lists club-director among the pages to move onto the home / settings tokens. R3 had made them light as
   "merchant-like". Confirm that dark is right for 主理人 tools.
2. On forms, back is a glass circle (§5); elsewhere a plain dark page keeps the bare chevron (owner 12-12). Should
   every page use the glass circle?
3. post-compose and publish-topic keep their composer / step layout in `normal`; the kit form is in the f-states.
   Should the kit replace the normal state too?

## 12-19 · owner-1219f-R2 · full restyle lane R2 (topic-template, ticketing-a, ticketing-b)

Brief: `handoff/PROTO-FULL-PASS-1219.md` lane R2. Binding inputs read first: NATIVE-RULES (§0 S/H/C, §1, §2 pattern map,
§4 checklist; owner override: player dark, merchant light), DESIGN-STANDARD-1219 (§1–§7), OWNER-DECISIONS-1219,
DESIGN-DIRECTION-1219 (direction **A 朱印**). Scope: all **61 pages** in the three folders, **580 states**.
References per page (NRC, Strava, Telegram + the §7 component sources) are in the Source column of each table.
The §7 sites (affectui, boardui, kobra, uiarc, evilcharts, transitions.dev, beui, bencho, inspora) were not opened from
the cloud environment. Their patterns were rebuilt from the catalog component names plus NRC / Strava / Telegram; no code
or assets were copied.

**Open in the prototype:** `#/whats-new-1218?state=owner-1219f` → section “12-19 round 4 · R2” (10 rows with links to
every key state). Every R2 page in the registry is marked `redesign · pending · 12-19` with a one-line R2 note.

### What changed (all 61 pages)
- **Direction A, fixed appearance by role.** Shared kit `proto/pages/ticketing-a/00-r2-1219f.js` (`P.r2`). Player
  pages are dark: paper #15110D, card #231D17, ink #F2EBDF, cinnabar #FF6F61, seal #B8281F. Merchant pages are light:
  topic-merchant-info, topic-merchant-apply, topic-pricing, topic-pricing-partner and published-coupons in its merchant
  states (paper #F5F0E6, card #FFFDF8, ink #1F1A15, cinnabar #B3202C). The status bar and sheets follow the scheme of
  the top page. No appearance switch.
- **Signature (H pages).** Perforated stamp covers, cinnabar seals for progress, and a serif title for the page's one
  moment:
  - topic detail: 年 seal, six stop seals that turn red as you go;
  - activity / official event: sign up → check in → start → contact host as seals, a 到 seal on the check-in ticket;
  - checkout success: the event seal lands on the ticket;
  - ticket wallet: 通 seal on used tickets; coupons: 核 seal when redeemed, dashed when expired;
  - game import: 游 seal waiting for review; AR model import: 显 seal on approval.
  Seals land with the stamp spring; Reduce Motion turns it off.
- **System parts (S pages).** Inset-grouped lists with 64–72 pt rows, LabeledContent key–value rows, segmented controls,
  status as dot + word, one primary action in the bottom safe-area dock, ContentUnavailableView-style empty / error /
  signed-out / no-permission screens, and redacted skeletons for loading. Forms are inset-grouped rows with footer
  validation and no bordered inputs.
- **Copy.** Labels, not explanations. Grey paragraphs are gone; policy and legal text sits behind an ⓘ row that opens a
  sheet (refund 24-hour rule, invoice rules, check-in rules). There is no 原型 / 演示 / 模拟 text.
- **Presentation.** No back / 上一步 / 关闭 buttons in content.
  - Multi-step publish flows (publish-topic, project-edit, publish-activity) advance in place with no step pills. On
    step 2+ the top-left back goes to the previous step.
  - refund and coupon-detail used to be fake overlays with an × in content; they are now pushed pages with the system back.
  - ticket-detail used to redirect to the wallet and is now a real 入场码 page. R2 removes lane N's
    `P.aliases['ticket-detail']` from its own folder.
- **Owner decisions applied.**
  - #1: activity and official detail and ¥0 sign-up are live, with no unavailable gate.
  - #4: orders are read-only. A pending order says "pay in the mini-program". 申请退款 is offered only on not-started orders.
  - #5: 提现 shows the balance and the support WeChat (copy + QR sheet). The bank-card flow is removed, and the timeline
    ends with "App 内不发生转账".
  - #12: fixed dark / light by role.
  - #16: game import and AR model import are first-class flows.
- **Entities tappable.** Club → club-detail, merchant → poi-detail (no `merchant-detail` page exists), topic →
  topic-detail, order → order-detail, ticket → ticket-detail.
- **Fixes.**
  - topic-preview's bind threw `Cannot read properties of null (reading 'children')`; fixed.
  - template-editor opened its game picker over a child page on deep links; fixed.
  - The entries.js 显形 row on template-editor disappeared after each edit; it now stays.

### Before / after tables (Source column per part)
One table per page: Part | Before | After | Source (§7 site · component) | iOS equivalent, then a States line.
- `handoff/r2-1219f/topic-a.md`: topic-detail, topic-tickets, topic-pricing, topic-pricing-partner, topic-merchant-info,
  topic-merchant-apply, template-detail, topic-preview, topic-template-detail, template-shelf, my-templates, my-projects,
  project-detail, info-guide, info-detail, earnings, income-detail, earnings-analysis (18).
- `handoff/r2-1219f/topic-b.md`: publish-topic, project-edit, publish-map, publish-template, template-editor,
  publish-activity, publishkit, game-import, station-reveal, ar-reveal (10).
- `handoff/r2-1219f/ticketing-a.md`: activity-detail, official-detail, checkout, checkout-success, participant-pick,
  market, market-pass, market-pass-order, market-membership, market-library, market-gift, pass-reveal, official-inbox,
  official-mine, official-organizer, participation-list, participation-detail (17).
- `handoff/r2-1219f/ticketing-b.md`: order-list, order-detail, refund, ticket-wallet, ticket-detail, coupon-wallet,
  coupon-detail, points-history, withdraw-history, withdraw-apply, published-coupons, invoice-list, invoice-apply,
  invoice-detail, invoice-titles, invoice-title-edit (16).

Classes: S for lists, orders, invoices, checkout and the publish editors; H for topic / activity / official detail,
tickets and codes, earnings, checkout success and publish-map; C for ar-reveal (the camera view is kept; only the
chrome, copy and tokens changed).

### Screenshots
`handoff/shots/owner-1219f-R2/<page>-before.jpg` was taken at `c8c0a406e` (zh, 55 pages; the retired market pages were
not shot before). `<page>-after.jpg` (zh) and `<page>-after-en.jpg` (en) cover all 61 pages. All are 402×874, players
dark and merchants light. Every state in zh was also looked at during the rebuild.

### Checks
- `node vm.Script` passes on every edited JS file.
- Playwright, every page × every state at 402×874: **580 states in zh, 580 in en**.
  - **0 console errors**, no horizontal scroll, no render-error box.
  - The last element is reachable above the bottom action in every state.
  - The only flagged item is `publishkit`, which by design redirects to the 发布 tab.
- Back from every pushed page now lands on a parent, not home (lane N's stack). Parents R2 added to `P.parents` are
  only used where lane N has none.
- For lane N to check (`proto.js` P.parents; not R2's to change). They may follow a mini-program entry, but read wrong for the app:
  - `template-shelf → template-detail` and `topic-template-detail → topic-preview` are inverted. The shelf is the list,
    so it should be `template-detail / topic-preview → template-shelf`.
  - `participation-list → checkout` and `coupon-wallet → checkout` should be `me`.
  - `earnings` and `income-detail → project-detail` should be `me` and `earnings`.
  - `publish-topic → post-feed` should be the 发布 tab.
  - `activity-detail → home` should be club-detail.

### Left as is / open
- template-editor and publish-activity form states keep their original markup, re-toned and restyled as grouped rows.
  Both pages redraw that markup on every edit and their editor state is private to the source file. Their result,
  empty, loading and error states are rebuilt.
- Most publish-topic sub-sheets (details, stop, ticket, date) and the topic-detail buy / session / vote / prep sheets
  are the original markup, re-toned by the kit, not rebuilt.
- template-shelf's lower rails and filter chips are the original markup re-toned; the top, segment and featured rail
  are rebuilt.
- Some bind-generated dialog and toast text (official-inbox / official-mine dialogs, organizer validation) is still
  Chinese in `?lang=en`.
- my-projects keeps an underline tab row. It should become a segmented control in the next pass.

### Owner questions
1. Checkout shows 积分抵扣, 优惠码 and the 成员价 −¥10 row. Do these belong in the app checkout, given that the
   mini-program owns payments in v1?
2. ticket-wallet's 3D drag deck is now a snap-scrolling carousel of stamp cards (flip kept). Keep it?
3. Merchant links open poi-detail, because no merchant-detail page exists. Is that right?

## 12-19 · owner-1219f-R4 · full restyle lane R4 (gameplay, roam-journey, scan-collectible)

Brief: `handoff/PROTO-FULL-PASS-1219.md` lane R4 (scheduled task `cloud-1219 proto-full R4`). Branch `proto/integrated-1218`;
only `proto/pages/{gameplay,roam-journey,scan-collectible}`, `proto/assets/r4-1219f/`, `proto/manifest.js` (regenerated) and
`handoff/` changed; `proto.js` untouched. Index: **`#/whats-new-1218?state=owner-1219f`** → section R4 (7 rows with state links).
Registry: every R4 page `redesign · pending · 12-19` with a 「12-19f R4：…」 note.

**Direction A 朱印 on every page and state.** Player pages are A dark, the two merchant pages A light (owner decision #12).
How (`pages/gameplay/zzzz-r4-1219f.js`, shared by the three folders):
1. Tokens (DESIGN-DIRECTION §3 A) on each R4 screen and on the phone while an R4 page is on top, so sheets / dialogs /
   toasts opened from it match: paper `#15110D`, card `#231D17`, ink `#F2EBDF`, ink2 `#B3A797`, cinnabar `#FF6F61`, seal
   `#B8281F`, jade `#5FC2A4`; light: `#F5F0E6` / `#FFFDF8` / `#1F1A15` / `#B3202C`.
2. Warm neutral ramp: the lanes' stylesheets and inline styles used iOS greys; every *neutral* colour is mapped onto A's
   paper → ink ramp (light pages: inverted, cards white). Saturated colours (status, maps, art) stay. Game boards keep their
   own looks (class C).
3. Native parts (NATIVE-RULES §2): inset-grouped lists (26 pt corners, 20 pt margins, ≥ 56 pt rows), underline tabs →
   segmented control, chips → button toggles, white prominent button (ink in light), bottom dock in page colour, 28–32 pt
   sections, state boxes without borders (ContentUnavailableView).
4. Signature: the cinnabar seal kit `P.r4.seal / sealRow / stats / list / moment / stampIn`; moment titles in **Noto Serif
   SC Black** (subset, 80 KB, OFL, `proto/assets/r4-1219f/`).

Every page classified S / H / C (`P.r4.CLASS`). Class C (monopoly, city fog, orienteering, xmas, sensor games, 3D badge,
stamp camera, AR find, theme editor, roam session HUD) keeps its renderer and the owner's `games/` untouched; only chrome
changed.

**Reference sites:** affectui, bencho, kobra, transitions.dev (and the rest of §7) are refused by this environment's proxy
(HTTP 403, re-checked 12-19 18:45 UTC). Parts follow the §7 component *names*, NRC / Strava and Apple Maps; nothing copied.

### R4-1. Rebuilt pages — before / after with sources

Shots: `handoff/shots/owner-1219f-R4/<page>__<state>-before.jpg` (at `c8c0a406`), `-after.jpg`, `-after-en.jpg` (402 × 874,
every R4 page's default state, 171 files) + `_contact-before.jpg`, `_contact-after.jpg`, `_contact-after-en.jpg`.

| Page | Class | Mini-program base | Before | After | Source (site · component) | Shot |
|---|---|---|---|---|---|---|
| `roam-passport` 漫游护照 | H | pages/roam/index intro-passport | Four italic numbers, white 3D tiles row, photo trip row | Seal book card: 城市护照 (serif), 12 cinnabar seals 6×2 (7 stamped → poi detail, next dashed + pulse ×3 → 开始漫游, todo outline), 下一枚 row; 4-up NRC numbers (each tappable); 我的 inset list with the 3D icons; 去走走 perforated stamp cards. mist state: 96 pt %, districts as rows with dot + word tier, 今天的信 as seal rows. Same content in the 漫游 tab 护照 segment | bencho · Progress ticks → seals (A signature); affectui · Stat Card; kobra · Item; transitions.dev · Card resize (stamp → detail zoom) | `roam-passport__normal` |
| `journey-report` 本局战报 | H | subpackageJourney report | Route replay hero, grid, group rows, nodes list | Moment 六站全印 (serif) + kicker; six stop seals land in sequence (stamp spring, 60 ms, success haptic); 3-up 1:42 / 905 / 3 名; 本局 inset list; 节点 rows with seal lead and +pts; 结算 + 分享 dock | affectui · Workflow Run Timeline → seal row; affectui · Stat Card; transitions.dev · Success check / Number pop-in; kobra · Item | `journey-report__normal` |
| `play-recap` 本局回顾 | H | app-only | Cover photo, coloured mode tag, 3 numbers, pf-stamps chips | Serif title, mode kicker; shop / stop / checkpoint seals stamping (monopoly: one large 店 seal with the new property); 3-up numbers; one 本局 row; 漫游记录 + 再玩一局 | same as journey-report | `play-recap__normal` |
| `journey-settle` 结算 | H | subpackageJourney settle | Step dots, trophy medal glyph, italic rank | No step dots; one 印 seal (96 pt) lands; serif title; 3-up numbers; 纪念票根 / 排行榜 rows; 评价与分享 primary, 完成 text button | bencho · Ticket (stub row); affectui · Stat Card | `journey-settle__normal` |
| `roam-record` 本次漫游 | H | subpackageRoam session (ended) | Label/value table, hex medal tiles | Serif title + date; map card with glass 回放 button; 6-up numbers; 点亮的地点 / 解锁奖励 as seal rows (gold seal for medals); 分享足迹卡 dock | kobra · Region Map; affectui · Stat Card; kobra · Item | `roam-record__normal` |
| `official-routes` 官方线路 | S | subpackageRoam official-routes | Full-width image rows | Theme routes as a perforated stamp rail; 城市线路 inset list with outline seals; 更多主题 rows with thumbnails | kobra · Item; A stamp frame (DESIGN-DIRECTION §5) | `official-routes__normal` |
| `official-route` 线路详情 | H | subpackageRoam official-route | Title, numbered nodes on cards | Serif title, map card, 3-up 距离 / 时长 / 站点, stop rows with seals + stay (tap → navigation action sheet), 沿这条线路漫游 dock | kobra · Region Map; affectui · Progress Tracker → seals | `official-route__normal` |
| `poi-detail` 据点详情 | H | subpackageRoam poi-detail | Hero, sections with grey paragraphs, pill buttons, cards | Hero photo (→ E viewer); name + 营业中 dot + one line; place seal top-right (outline → stamped after the challenge); four Maps-style actions (收藏 / 导航 / 投一张 / 评价); challenge card with status dot; photo mosaic; 店铺 inset list; reviews as rows; 导航 + 开始挑战 dock | kobra · Product Cards / Item; affectui · Decision Card (challenge); Apple Maps place card | `poi-detail__normal` |
| `roam-history` 漫游记录 | S | subpackageRoam history | Italic 0.1 km, pill tools, map-thumb cards | 3-up numbers; three equal tool buttons; month-grouped 72 pt rows (km · time trailing) | kobra · Item; affectui · Stat Card | `roam-history__normal` |
| `roam-start` 开始漫游 | H | pages/play/index | Map with a hint chip, coloured icon rows | Map card (hint removed); route picker as seal rows with ✓ (selection haptic); settings + 出发前 groups; 开始漫游 dock | iOS inset list / Toggle; kobra · Item | `roam-start__normal` |
| `play-hub` 开始漫游 · 玩法 | H | pages/roam/index → 3 modes | Tall photo cards with English subtitles, quick-icon row | Three game cards: photo, ⓘ rules (glass), mode seal + serif title + one line, 开始 / 继续 capsule, last-played caption; live row; 更多 / 最近 inset lists | affectui · Card; kobra · Item | `play-hub__normal` |
| `journey-seats` 开局大厅 | H | subpackageJourney seats | 邀请 link inside content | Invite moved to the toolbar + (opens the invite sheet); palette pass | Lane I rule | `journey-seats__normal` |
| `roam` 漫游 tab (护照 segment) | H | pages/roam/index | MP passport tiles | Same seal-book passport; the root no longer un-hides the tab bar under pushed game covers | as roam-passport | `roam__normal` |
| `p3-badge-wall / p3-stamp-album / p3-object-cards` 收集册 | H | subpackageP3 | Small chips 勋章 / 邮票 / 藏品 | System segmented control; A palette | iOS Picker(.segmented); transitions.dev · Tabs sliding | `p3-stamp-album__normal` |
| `sc-merchant-home` 商家 | S | pages/merchant/index | Dark | A light: paper #F5F0E6, white cards, ink #1F1A15, ink primary (owner #12) | kobra · Item | `sc-merchant-home__none` |
| `sc-make` 招牌收藏品 | H | app-only | Dark throughout | A light for intro / details / import / submitted; capture, flip and 3D stage stay dark (camera); copy cut to labels | kobra · Form; affectui · Empty State | `sc-make__intro` |

### R4-2. Every other page in the group
| Group | Pages | What changed |
|---|---|---|
| S / H | free-explore, play-circle, play-merchant, play-arrive, play-proof, play-scan, play-lead, playkit-holder, fe-play, poi-challenge, theme-picker, journey-landing, journey-promo, citynode-code, city-stamp, roam-map, roam-nearby, tools-anniversary, tools-export, tools-goals, tools-monthly-recap, sc-collection, sc-item | A palette + native parts (lists, segmented, buttons, dock, sheets); copy cut to labels where it was an explanation |
| C | monopoly, city-fog, orienteering, play-session (HUD), play-nav, play-kit, play-sensor, xmas-intro, xmas-hunt, journey-xmas, journey-xmas-city, roam-session, p3-badge-3d, p3-stamp-camera, sc-find, theme-editor | Renderer unchanged; A palette on the surrounding chrome / sheets only; back top-leading; tools stay in sheets |

Copy pass (labels, not explanations): 24 lines over 34 characters cut, e.g. 「现在离老码头 612 米，超出了 300 米的开局范围…」 →
「离老码头 612 米 · 开局范围 300 米」; 「照片只用来判定这一站是否完成…」 → 「只用于判定本站 · 不公开 · 30 天后删除」; the
poi error showed a backend message (`参数[id]要求类型为 'Long'`) → 「这个节点暂时打不开」. English added for each.

Fixes found on the way: `theme-editor` threw on load (its 外观 segmented control lost `data-ed` after the kit markup changed;
pre-existing at `c8c0a406`); the 漫游 root re-showed the tab bar under pushed game covers when opened by deep link.

### R4-3. Checks
- `node vm.Script` on every edited file — pass; `build_manifest.py` regenerated.
- Sweep, headless Chromium 402 × 874, `?phone`, **every state of every R4 page: 563 states (zh)** — 0 horizontal
  scroll, 0 page errors from R4 code (a lane I collector error appeared on all pages mid-run; fixed by lane I in `da3d6e34`).
  Long grey lines (≥ 34 characters at ≤ 15 px): every explanatory one cut (24 lines); what is left are data lines (route meta 「走路 1.3 公里 · 约 36 分钟 · 3 棵树 · 含 1 处收费」, model size) and two source URLs on roam-nearby. 原型 / 演示 / 模拟 / 上一步: 0.
- "Last element below the phone" only on fixed-layout HUDs (orienteering / play-session nav, play-nav, xmas map) whose map
  canvas extends past the screen by design.
- English: default state of all 57 pages shot (`-after-en`); new strings in `P.r4.en`.
- Back from the deep-linked stack (lane N `P.parents`): 56 pushed pages tried, 52 land on their parent; `xmas-intro` →
  home is its real parent; `roam-session` and `play-nav` are HUDs with their own end/close (no back by design);
  `playkit-holder` is a redirect stub with no back.
- Judged against NRC / Strava: run result, recap and settle now have one focal element (the seal row moment) and a 3-up number
  grid like NRC's run summary; lists follow Strava's 72 pt rhythm; the passport reads as a single object, not a tile menu.

### R4-4. Not done / open
1. Deep rebuilds were made for the 16 pages in R4-1; the other 41 got the palette, native parts and copy pass, not a
   part-by-part rebuild (e.g. `journey-landing`, `tools-monthly-recap`, `free-explore`, `roam-nearby` still keep their
   mini-program layouts).
2. The 漫游 root's 开始漫游 carousel (green / blue cards) is the mini-program port; it should become the MapKit map with a
   bottom sheet per DESIGN-DIRECTION §0. Not changed (shared with lanes N / I).
3. Owner decision Q29 (merge the collection pages): 勋章 / 邮票 / 藏品 are one page with a segmented control here;
   `sc-collection` (我的城市收藏) is still separate — needs a call on where it sits.
4. The serif subset must be rebuilt when new moment text is added (`proto/assets/r4-1219f/SOURCES.md`).

## 12-19 · owner-1219f-R5 · full restyle lane R5 (member, bets-passport, impact)

Brief: `handoff/PROTO-FULL-PASS-1219.md` lane R5. Binding inputs read first: NATIVE-RULES (§0 S/H/C, §1, §2, §4; player
always dark), DESIGN-STANDARD-1219 (§1–§7), OWNER-DECISIONS-1219 (#7 keep monthly recap + impact month, #8 hide video
bounty, #11 minors / unknown age ≠ adult, #12 fixed dark, no appearance switch), DESIGN-DIRECTION-1219 (direction **A 朱印**,
dark column). Scope: every page and state in `proto/pages/{member,bets-passport,impact}` — **41 pages**, incl. settings,
appeals, reports, complaints, age gate and guardian flow, passport and stamps, recaps, impact. Orders and invoices live in
`ticketing-*` (lane R2) and were not touched here; their 设置 / 我的 entry rows are restyled.

**Review:** `#/whats-new-1218?state=owner-1219f` → section R5 (rows from `proto/pages/member/zzz-wn-r5.js`). Before /
after shots (402×874, zh; `-after-en` for key pages): `handoff/shots/owner-1219f-r5/<id>-before.jpg` / `-after.jpg`.
The before shots are from `c8c0a406e` (the brief commit), served side by side.

**Sites:** the §7 component sites could not be opened from the cloud environment (same as owner-1219e); every part
reproduces the named pattern, adapted to iOS, with NRC / Strava / Telegram as the bar. No code or assets copied.

### R5-1. Shared layer — direction A 朱印 on every R5 page

| File | What it does |
|---|---|
| `proto/pages/bets-passport/00-r5a-kit.js` | Dark A tokens (paper #15110D, card #231D17, ink #F2EBDF, ink2 #B3A797, cinnabar #FF6F61, seal #B8281F, jade #5FC2A4, gold #D9B54A; DESIGN-DIRECTION §3) and the iOS-equivalent skin for shared parts: `.group/.cell` → inset-grouped Form (26 pt corners, 56 pt rows, 20 pt margins); every `.seg` → Picker(.segmented); `.chips` → kobra Filter Chips; `.state-box` → ContentUnavailableView (no border); skeleton warm `.redacted`; white primary button. Helpers `P.r5.*`: `seal`, `seals` (progress as a seal row), `hero` (serif moment title), `stats` (NRC grid), `item/list` (kobra Item, 68 pt), `kv` (LabeledContent), `quote`, `tl` (Workflow Run Timeline with seal nodes), `sec`, `cta`, `empty`, `badge` (dot + word). |
| `proto/pages/member/zzz-r5a-apply.js` | Tags every R5 screen with `.r5a` as it enters the stack (so later re-registrations keep the skin), converts tab rows to segmented, and gives sheets presented over an R5 page the A surface. |

Player side is always dark (OWNER-DECISIONS #12), so only A's dark column is used; no appearance switch.

### R5-2. Passport (`bets-passport/passport.js`) — class H (system frame, badge art content)

| Page | Before | After | Source per part |
|---|---|---|---|
| `passport-sets` | Black page; red bar progress; chips; grey policy paragraph at the end; long guest sentence | Warm paper; serif 冬季·老城 moment title; big 9 / 12; the 12 stops as a cinnabar seal row (A signature) instead of a bar; 最近盖到 with 全部 ›; segmented 全部 / 限时 / 常驻 / 已结束; policy behind one 公平规则 row | Hero: affectui · Stat Card + DESIGN-DIRECTION A passport; seals: bencho · Progress ticks → `Gauge`-like seal row; filter: iOS `Picker(.segmented)` (transitions.dev · Tabs sliding); rule row: kobra · Item → `NavigationLink` row |
| `stamp-set` | Bar + sentence; chips; legend paragraph | Seal row with the next stop outlined in cinnabar; segmented 全部 / 已盖 / 未盖; 隐藏款 as section header; legend as a one-word caption with the gold dot | Same as above; pins grid unchanged (owner enamel art) |
| stamp sheet (D) | Three explanatory sentences | Short labels (`到店核销解锁`, `白卡 → 金卡 · 免费`); policy moved to 公平规则 | affectui · Decision Card rows → `LabeledContent` |
| `stamp-earn` (E) | Long heads (`正在确认你在不在站点`…); “free” line on success | Short heads (`你到站了` / `扫站牌码盖章`); on 盖好了 the 12-seal row stamps the new seal in with the stamp spring (drop from 1.6×), haptic `.success` | DESIGN-DIRECTION §6 “Stamp earned”; bencho · Step player; × leading (R3) |
| `set-reward` | Custom radio pill; stock bar + text; long terms; drawn 7×7 fake QR pass | Segmented 徽章 / 明信片; stock as 限量 / 已领 / 还剩 stat grid; one terms caption; pickup pass rebuilt as bencho Ticket + kobra QR stub (shop name tappable → poi-detail), status dot + word | affectui · Stat Card; bencho · Ticket; kobra · QR Code → CoreImage QR in a sheet |

Checks: 4 pages × 32 states × zh/en = 64 runs, 0 page errors, 0 horizontal scroll, last element reachable in every run, 0 Chinese strings left in English (new strings added to `window.__EN` from the page file).

### R5-3. Member · account, settings, trust, collection book (commit 2a46ed9cc)

Files: `proto/pages/member/{account,settings,trust,zz-opt}.js`. Shared A tokens come from the R5 kit (`.r5a`); page-only
parts are in the `r5-m1-css` block at the top of `settings.js`. English for new strings via `window.__EN` in
`settings.js` / `trust.js`. Shots: `handoff/shots/owner-1219f-r5/<id>-before.jpg` / `-after.jpg` (zh), `-after-en.jpg`
for settings, report-detail, invite, appeal, collection-book, user-profile.

| Page | Class | Before | After | Source (§7 component → iOS equivalent) | States checked |
|---|---|---|---|---|---|
| settings | S | grey round icons, no account header, 外观 row, sign-out as a grey pill, grey paragraph in 隐私 sheet | Telegram settings: account header row (avatar, 护照 · 9 枚印章 · Lv.4 → profile-edit), coloured rounded-square icons, trailing values, 外观 row removed (owner #12), shorter subs, 退出登录 as a centred destructive row; howto sheet copy cut to labels | Telegram Settings → `Form`/`Section`/`LabeledContent`/`Label` + kit SettingsIcon; kobra Item; destructive `Button(role:.destructive)` | 12 × zh/en |
| about | S | plain rows | tinted icon rows | Telegram Settings → `Form` | 2 × zh/en |
| marketing | S | 28 pt title + explanatory subtitle | title 营销消息, subtitle removed, per-merchant toggle sections | `Form` + `Toggle` | 6 × zh/en |
| privacy | S | grey sentence under title and under groups | one ≤18-char line; tinted toggle rows | `Form` + `Toggle`, footer text | 12 × zh/en |
| legal | S | doc | A paper, 20 pt margins, 44 pt section headers | `ScrollView` text + `DisclosureGroup` | 4 × zh/en |
| deregister | S | paragraph card | warning header (icon + 注销后无法恢复 + 注销须知 ›), 注销条件 group with jade check icons | `ContentUnavailableView`-style header; `Form` rows; kobra Item | 15 × zh/en |
| report | S | instruction sentence; step 2 had bottom 换个原因 (back-like) | 选择原因 list with checkmarks; step 2 shows 举报原因 as a value row (tap to change), one CTA 提交举报; results as ContentUnavailableView, success lands as a 讫 seal | kobra Item / affectui Empty State → `List` with checkmark, `LabeledContent`, `ContentUnavailableView` | 8 × zh/en |
| report-list | S | chip tags, two grey lines | inset list, status dot + word, one subtitle (date · due) | kobra Item + Badge → `List` + `Label(circle.fill)` | 5 × zh/en |
| report-detail | S | cards with grey lines, dot timeline | status card (title + dot badge), privacy footnote, 处理结论 card, 你的说明 as quote bubble, progress as seal timeline (受/理/查/结), 我的全部举报 row | affectui Workflow Run Timeline → `List` rows with leading state symbol; Finch quote bubble | 10 × zh/en |
| complaint | S | two separate groups with long placeholders | one group 活动 / 类型 (trailing values), short placeholder, 处理进展 list with dot badges and 刷新 link | kobra Form/Textarea → `Form`/`TextField`; kobra Item + Badge | 9 × zh/en |
| appeal | S | c7 list, 已经到底了 | 账号信誉 row with tinted icon + dot word; A list rows with dot badges | kobra Item + Badge → `List` | 6 × zh/en |
| invite | H | gradient card, pills | NRC hero +360 (rolling counter), avatar group, 3-up stats (已邀请 / 已到账 / 积分余额 → points-history), month sections, rows tap → user-profile, reward as trailing value | affectui Stat Card + bencho Rolling counter / Avatar group → `Grid` of `Text(...).monospacedDigit()`; kobra Item | 7 × zh/en |
| collection-book | H | white paper tiles with red squares | 4-up deck stats, per-deck section headers with n/total, seals as A cinnabar seals on card tiles (tap → stamp-set), locked = dashed seal | A seal (DESIGN-DIRECTION §1) + affectui Stat Card → `LazyVGrid` | 5 × zh/en |
| user-profile | H | bordered stat row | NRC stats grid (关注/粉丝 → follow-list), 成就 tab = passport card with seal row (→ stamp-set) + seal/badge rows, 关于 = quote + LabeledContent rows (club → club-detail) | affectui Stat Card; Finch bubble; kobra Item → `Grid`, `LabeledContent` | 7 × zh/en |
| follow-list | S | 16 pt margins | 20 pt margins, 70 pt rows, segmented | Telegram rows → `List(.plain)`, `Picker(.segmented)` | 5 × zh/en |
| address-list | S | name + phone on one line, bordered 编辑 pill | seal-initial avatar, name / masked phone two-line rows, 编辑 text button, short footer | kobra Item → `List` + `.swipeActions` (edit/delete) | 7 × zh/en |
| address-edit / profile-edit / crop | S | — | A tokens, 20 pt margins via kit (structure unchanged; already system rows) | `Form` / `PhotosPicker` crop | 11 / 15 / 7 × zh/en |

Checks (headless Chromium, 402×874): 19 pages, 154 states × zh + en = 308 runs; page errors 0 after fix (one pre-existing
`cpDone` crash when no topic was picked, guarded); horizontal scroll 0; last element reachable 308/308; every screen has
`.r5a`. Stray Chinese in en: only content glyphs (seal characters, merchant initials, person initials) and the legal
document body (pre-existing, not translated).

Not done / open: crop and profile-edit kept their structure (already system rows); legal document text is not translated;
back-to-parent for deep links depends on lane N's P.parents (pages here only push real parents).

### R5-4. Member · growth and minors (`member/growth.js`, `member/zz-1219c-minor.js`)

Commit `e8b0672b1`. Shots: `handoff/shots/owner-1219f-r5/<id>-before.jpg / -after.jpg` (+ `-after-en.jpg` for orient-score, badges, age-gate, guardian-auth).

| Page | Class | Before | After | Source (§7 component → iOS equivalent) | States checked (zh + en) |
|---|---|---|---|---|---|
| character 我的角色卡 | H | Five stacked grey cards: one per attribute plus a stars row and a paragraph per trait; "属性以当前已保存的记录为准" explanation | Topic kicker (opens topic-detail) + status dot+word; three-column stat grid (体力 72/100 · 勇气 3/5 · 线索 7/20, each opens the attr sheet); one inset list of meters (bar or ticks + "每局重置" dot); 本局 meters as ticks; traits as seal rows; help sheet = two label rows, not a paragraph | affectui Stat Card → `Grid` of value + label; affectui Usage Meter / bencho Progress ticks → `ProgressView` / `Gauge`; kobra Item → `List` rows; seal = A signature | 11 states |
| orient-score 本局计分 | H | Step dots + grey rule paragraph, bordered key-value table, buttons stacked in cards, five separate cards | NRC hero: 88 pt "60 分" (rolling counter), status dot, 4-col breakdown (+20 / +30 / +15 / −5); 成绩流程 as a seal timeline (算 · 示 · 议 · 终) with notice deadline as meta; 结算 as LabeledContent rows; 本场榜单 rows 68 pt → user-profile; 计分明细 rows with signed delta + 申诉 trailing; 申诉与争议 as two rows with dot+word; 结算本局 / 同步任务 as the bottom primary pair; pending = an inset list of the three sync actions | affectui Workflow Run Timeline → `List` rows with state symbols; affectui Stat Card + transitions.dev Number pop-in → `Text().contentTransition(.numericText())`; kobra Item → `NavigationLink` rows; primary → `.glassProminent` in `.safeAreaInset(.bottom)` | 14 states |
| badges 收集册 | H | Gradient tiles with coloured circles, gold ring, "城市邮票 · 6 枚" card with button inside | Segmented 勋章/邮票/藏品; one arc ring + "4 / 7 已点亮"; 3-col seal grid per group (earned = cinnabar seal, rare+ = gold seal, locked = dashed outline with the condition), seals drop in with the stamp spring 60 ms apart; badge sheet = 112 pt seal, serif name, rarity dot+word, two key-value rows, 查看 3D / 分享; stamps/items panes = one tappable row each | bencho Arc ring → `Gauge(.accessoryCircularCapacity)`; DESIGN-DIRECTION §6 stamp moment (transitions.dev Number pop-in pattern) → `.spring(0.32, 0.62)` + `.sensoryFeedback(.impact)`; kobra Item rows; `Picker(.segmented)` | 6 states + badge sheet |
| badge-3d 徽章 | C | Coin + grey caption + two buttons | Coin kept (RealityKit in native); serif name, rarity dot+word, one caption, 翻面 / 分享 pair | RealityKit view in system chrome; buttons `.bordered` / `.borderedProminent` | 4 states |
| growth 成长中心 | H | Avatar + "0 积分" line, flat rank bar, grey empty box | Person row (→ user-profile), 88 pt score, 4-col stats (badges → badges), 总积分榜 row → leaderboard, 我的徽章 section with 收集册 link and a ContentUnavailableView (dashed seal + 去探索); skeleton for loading, "—" + retry for error | affectui Stat Card → `Grid`; kobra Item → `NavigationLink`; affectui Empty State → `ContentUnavailableView` | 6 states |
| leaderboard 排行榜 | H | Small pill seg + chips in one row, podium with star, plain rank rows | `Picker(.segmented)` 周榜/总榜 + filter chips 积分/成长; podium with numbered seals (gold for 1st), rows 68 pt (rank · avatar · name · value · chevron → user-profile), my row pinned with an accent rim (→ growth); English names for the sample players | iOS segmented control; kobra Filter Chips → `Toggle(.button)`; kobra Item → `List` rows | 8 states |
| video-bounty 视频悬赏 | H (hidden v1, OWNER-DECISIONS #8) | Grey card with paragraph rules sheet | Light restyle only: campaign card with dot+word status and a 2-col stat (¥8 / ¥400); submission status dot+word; rules sheet = four label rows; segmented tabs | kobra Item / Badge; `Picker(.segmented)` | 10 states + appeal sheet |
| age-gate 你的生日 | S | Wheel loose on the page, two grey paragraphs; result states as grey cards with paragraphs | Title + ≤18-char subtitle; inset Form: wheel row + 年龄 LabeledContent (amber when under 18) + one footer line; results as a seal moment (成 jade / 少 cinnabar / ? dashed) + Form rows with dot+word (可以 / 需授权); 怎么授权 as a 3-step timeline; rules behind a 规则 row → sheet; primary in the bottom inset; unknown ≠ adult | `DatePicker(.wheel)` in `Form`; `LabeledContent`; `Label` + status dot; rules sheet `.sheet` with Close leading | 6 states + rules sheet |
| minor-mode 未成年模式 | S | Cards with paragraphs; before-shot showed a broken "function sub()" in the guardian rows | Inset-grouped Form: 我 (status row with dot+word + action row), 监护人 (我是监护人 / 我授权的孩子 1), 规则 row → sheet | Settings `Form` / `Section` / `NavigationLink` + `Label` icon squares | 5 states + rules sheet |
| guardian-auth 监护授权 | S | Bordered input, loose wheel, chip radio, paragraphs | Name as a Form text row; child DOB wheel in a Form with age row; relationship as segmented control; 授权内容 as rows (姓名 / 手机号 / 不包括); code = kobra OTP cells (large) + key-value rows + share / regenerate / confirmed rows; child-confirm reads like an invitation (guardian avatar + "王** 想为你授权"); record = seal + Form rows; revoke = A alert; steps advance in place (no step pills, no bottom back) | kobra Input OTP / affectui OTP Input → `TextField` + `.textContentType(.oneTimeCode)`; affectui Approval Card / Permission Request → C sheet / Form; `Picker(.segmented)`; `.alert` destructive | 10 states + rules sheet |

Checks (headless Chromium, 402×874, every state of the 10 pages in zh and en = 160 renders): 0 page errors, 0 horizontal scroll, last element reachable above the dock in all 160. Stray Chinese in en: only seal glyphs (场 算 护 …), which are content in direction A (DESIGN-DIRECTION §4) and are marked `translate="no" data-no-tr`. I looked at the screenshots and compared them with NRC (one big number, quiet rest), Strava (stats grid) and Telegram (settings rows). vm.Script parses both files.

Not done / notes:
- Back to parent comes from lane N's `P.parents`. These pages don't override back.
- badge-3d coin art is unchanged (class C). The gold coin doesn't use A tokens yet.
- video-bounty only got a light restyle because it's hidden in v1.
- Sample leaderboard players get English names inline. The board data in `00-base.js` was not edited because that file is out of scope.

### R5-5. Recaps, impact, safety (`bets-passport/recaps.js`, `impact/impact.js`, `impact/safety.js`; commit 467e34315)

| Page | Class | Before | After | Source per part (§7 component → iOS equivalent) | States checked |
|---|---|---|---|---|---|
| game-recap | H (E cover) | Coloured story slabs, ✕ trailing, numbered red squares on the route, chips for stats, grey persona paragraph | A paper story; ✕ **leading**, share trailing; route stops drawn as cinnabar seals with stop glyphs (渡 礼 厦 邮 仓 乍); stats grid with count-up; stations as a seal timeline; stamp slide links to the set (9/12 seal row → stamp-set); final slide = signature "Run finished": 6 stop seals + gold date seal stamp in 60 ms apart, persona in serif, 完成 / 再看一遍 / 分享 | Story bars: beui · Animated Toast Stack timing → `TabView(.page)`-style story in `.fullScreenCover` (Close `.cancellationAction`); stats: affectui · Stat Card + transitions.dev · Number pop-in → `Grid` + `.contentTransition(.numericText())`; stations: affectui · Workflow Run Timeline → `List` rows with leading seal; seals: DESIGN-DIRECTION A stamp moment → `Canvas` seal + stamp spring + `.sensoryFeedback(.impact(.heavy))`; share: bencho · Share pill → `ShareLink` | normal, stations, stamps, photos, numbers, persona |
| crew-diary | H | Chip pair for group, bordered rows, grey paragraph for 未分享 | Segmented 俱乐部/小队; cover collage card with tappable member stack (→ club-detail / my-teams) + 4-column stat grid; week strip with seal markers on active days; entries as 68 pt kobra Item rows (avatar → user-profile / 我 → me tab, photo trailing); 未分享 as one row → consent sheet; empty as seal ContentUnavailableView; 足迹分享 row with value, one-line footer | Group switch: iOS segmented → `Picker(.segmented)`; avatars: bencho · Avatar group → `HStack(spacing:-8)`; stats: affectui · Stat Card → `Grid`; rows: kobra · Item → `List` `NavigationLink`; empty: affectui · Empty State → `ContentUnavailableView` | normal, friends, empty, not-sharing, loading, signed-out |
| impact-month | H | Night photo bg, 104 pt number, white sparkline, bordered metric tiles, grey lede + note paragraphs, chips for walks, custom pill buttons | A paper; kicker 2026 年 12 月 · 上海 in cinnabar; one focal 112 pt number (count-up) + serif line "光顾了 4 家独立小店"; evilcharts-style daily bar card (cinnabar bars, grid, today ring); 3-col tappable stats (→ impact-memory / club-detail / roam-history); shops as Item rows (→ poi-detail / play-merchant) with one-line foot; heritage card with seal dots + seal timeline; club walks as rows; 本月路线 / 完整月度数据 rows; one primary 分享足迹卡 in the bottom inset. Share sheet: A card + one 分享 button (drawn WeChat/朋友圈/小红书 grid removed per R13) | Hero: affectui · Stat Card / NRC → `Text(.largeTitle)` scaled + `.numericText()`; chart: evilcharts bar → Swift Charts `BarMark`; stats: affectui · KPI → `Grid`; shops/club: kobra · Item → `List`; CTA → `.safeAreaInset` + `.glassProminent`; share → `ShareLink` | normal, first-month, empty, loading, error, signed-out (+ sheet impact-card) |
| impact-memory | H | Grey lede, yellow glow dots, 4 explanatory policy paragraphs, chip status | Map with your finds as small cinnabar seals, others as gold dots, pending as outlined seals; solid callout card; legend; segmented era filter; 3-col stats; decade bar chart card; contributions as Item rows (dot + word 已上图 / 待确认, year trailing); policy moved behind ⓘ (nav) / "贡献怎么被使用" row → sheet of 5 LabeledContent rows; 署名方式 row; destructive 撤回 row with alert | Map: kobra · Region Map / Marker → `Map` + `Annotation`; filter → `Picker(.segmented)`; chart: evilcharts bar → `BarMark`; list: kobra · Item + Badge → `List` + `Label(circle.fill)`; rules: kobra · Item → `LabeledContent` in a sheet; withdraw → `.alert` destructive | normal, mine-empty, loading, error (+ sheet imp-how) |
| safety-share | S | Centred badge + explainer, grey privacy paragraph, red SOS card with paragraph, glass message bubble | Compact header (jade shield + 分享实时路线); contact picker (selected ring + check); segmented duration with one-line note; 对方能看到 inset group with toggles (route locked); preview as quote bubble "X 会收到"; primary 开始共享 + one caption; 紧急情况 as a destructive 拨打 110 row (alert). Sharing: card with avatar, 58 分钟 big number, dot+word chips; 我已安全到达 / 延长 / 停止共享 (alert) | Picker: bencho · Assignees → horizontal `ScrollView` of `Button`s; duration → `Picker(.segmented)`; toggles → `Form` `Toggle`; preview: Finch bubble → `Text` in bubble; SOS → `Button(role:.destructive)` + `.alert`; manage: affectui · Stat Card → `Text(timerInterval:)` | normal, sharing, no-contacts (+ global sheet safety-share) |
| privacy-nearby | S | Long grey explanations under every option, custom radio circles, two paragraph cards for block/report | Fuzz comparison maps (你看到的 / 别人看到的) + one-line foot; who-can-see as inset list with trailing checkmark; 夜间 toggles with short values (21:00 – 06:00 / 任何时间); 举报与拉黑 as rows (黑名单, 我的举报, 拉黑与举报规则 → sheet of LabeledContent rows) | Who: iOS inline `Picker(.inline)` checkmark list; toggles → `Toggle`; rules → `LabeledContent` sheet; maps: kobra · Region Map → `Map` + `MapCircle` | normal, visible, signed-out (+ sheet sfy-rules) |

Checks: vm.Script parse OK on the 3 files; Playwright every page×state zh + en (56 runs): 0 page errors, 0 horizontal scroll, last element within 874 after scroll, 0 stray Chinese in en (English added via `window.__EN` at the top of each file). Shots: handoff/shots/owner-1219f-r5/{game-recap,crew-diary,impact-month,impact-memory,safety-share,privacy-nearby}-before/after.jpg, plus game-recap / impact-month -after-en.jpg.

Not done / notes: back-to-parent depends on lane N's P.parents (landed 2961415ae); game-recap ✕ uses data-back. The route has 6 stops in the data, so the finish moment stamps 6 stop seals + 1 date seal (not 8). The shared share sheet (`bp-share`, `_shared.js`) was then rebuilt in R5-2 as poster + one system Share button (R13). The pages' policy text now sits behind ⓘ sheets; owner may want final wording.

### R5-6. Checks (whole lane, after all R5 commits; headless Chromium 402×874, `?phone`, zh + `&lang=en`)

| Check | Result |
|---|---|
| `vm.Script` parse | every edited file in `member/`, `bets-passport/`, `impact/` parses |
| Page errors | 0 in 588 renders (every registered state of the 39 page ids, zh and en) plus the forks' own runs of sheets |
| Horizontal scroll | 0 |
| Last element reachable | yes everywhere. The only flags were growth and age-gate. On those pages the bottommost boxes are the hidden digit strips of the rolling counter and the date-wheel rows. Both sit clipped inside their own overflow containers, not in page content. |
| Back from a deep-linked page | 39 / 39 land on the real parent from lane N's `P.parents` (e.g. stamp-earn → stamp-set → passport-sets → roam; report-detail → report-list → settings; guardian-auth → minor-mode; impact-memory → impact-month), none on home unless the parent is a tab root |
| Chinese left in English | none in R5 content. Three things remain: seal glyphs (content in A, marked `translate="no"`), the 用户服务协议 legal body (never translated) and text from ticketing parent screens that lane N's real stacks leave under character / orient-score. |
| Looked at | every default state after the change (`handoff/shots/owner-1219f-r5/*-after.jpg`), judged against Telegram (settings, lists), NRC (one big number: orient-score 60, impact 23.4 km, invite +360, passport 9 / 12) and Strava (stats grid under the number) |

### R5-7. Judged against the references
- **Telegram**: settings, privacy, deregister, reports, appeals, address and follow lists are now plain inset-grouped
  forms with coloured icon squares, trailing values and dot + word status. Nothing hand-drawn remains where a system
  control exists.
- **NRC**: every H page has one focal element: the enamel pin + 9 / 12, the 60-point score, 23.4 km, +360, the
  podium. Everything else is quieter.
- **Strava**: stats sit as value + label grids under the hero (passport reward stock, orient-score breakdown, impact,
  crew diary, profile). There are no bordered tables.
- **Direction A**: progress is a row of seals everywhere it counts (passport, stamp-earn, recap finish, report timeline,
  appeals flow, badges). Red appears only on seals and progress.

### R5-8. Not done / open questions
1. `crop`, `profile-edit`, `address-edit` and `legal` kept their structure; they were already system rows and only take the A skin.
2. `badge-3d` coin art (class C) is unchanged and does not use the A tokens yet.
3. `video-bounty` is only lightly restyled because it is hidden in v1 (decision #8).
4. The recap route data has 6 stops, so the finish moment stamps 6 seals plus a date seal, not the 8 in DESIGN-DIRECTION.
5. The legal document body has no English.
6. Policy wording now sits behind ⓘ / 规则 rows (passport fair rules, impact memory, nearby privacy, minors). The owner may want to confirm the final text.
7. Orders and invoices belong to lane R2 (`ticketing-*`) and were not edited here.

## 12-19 · owner-1219f-R3 · full restyle lane R3 (clubs-a, clubs-b, zz-bets-clubs, channel)

Brief: `handoff/PROTO-FULL-PASS-1219.md` lane R3 (scheduled task `cloud-1219 proto-full R3`). Branch `proto/integrated-1218`;
only `proto/pages/{clubs-a,clubs-b,zz-bets-clubs,channel}` and `handoff/` changed (plus `proto/manifest.js` rebuilt). `proto.js` not edited.
Team-invitation sheets (`clubs-b/zz-invite-1219d.js`) are lane I's and were not touched; lane I's `team.js` changes were merged and kept
(no in-content 邀请 buttons). `team-join` and `team-invites` are no longer pages (lane I turned them into sheets), so R3 covers **58 pages,
500 states**. Index: **`proto/index.html#/whats-new-1218?state=owner-1219f`** → section 「12-19 第四轮 · R3」 (5 rows).

Inputs read before editing: NATIVE-RULES §0–§4 (owner override: player dark / merchant light), DESIGN-STANDARD-1219 §1–§7,
OWNER-DECISIONS-1219, DESIGN-DIRECTION-1219 (direction **A · 朱印** tokens, type, motion). `SITEMAP-PROPOSAL-1219.md` is not on this branch.
**The §7 component sites are still unreachable** from this environment (proxy 403, as in owner-1219e): every part follows the component
*name* in §7 and NRC / Strava / Telegram; no code or assets copied.

### F3-0. Shared kit — `proto/pages/channel/00-r3-kit-1219f.js` (`P.r3.*`)
- **Scheme by role.** Merchant / club-operator screens are **light** (A paper `#F5F0E6`, card `#FFFDF8`, ink `#1F1A15`, cinnabar `#B3202C`);
  player screens are **dark** (A warm paper `#15110D`, card `#231D17`, ink `#F2EBDF`, cinnabar `#FF6F61`). Scoped by `.screen[data-page]` and by
  `#phone:has(top screen)`, so the status bar, sheets (incl. tall / full sheets), action sheets and dialogs over a merchant page are light too.
  Framework layers that painted dark with `!important` (ambient gradient, `.group`, fields, skeletons, empty-state tiles) follow the scheme.
- **Light (23):** club-director, club-live-board, club-workbench, club-checkin, club-customers, club-customer-detail, club-settlement, club-payout,
  club-event-ops, club-governance, club-enroll, club-join-requests, club-roles, club-group-code, club-badges, club-notify, club-transfer,
  club-ai-plan, club-edit, club-create, club-apply, club-topic-detail, club-topic-story.
  **Dark (35):** club-detail (incl. owner / admin states: it is the public club page), club-members, club-mine, club-calendar, club-event,
  meetup-checkin, pickup-teams, team-create, team-detail, my-teams, im-*, channel-*, friend-profile, post-*, blocked-users, social-privacy, dc-*.
  Open question below on whether club-detail's owner states should switch to light.
- **Spacing:** 20 pt side margins, 30–32 pt section gaps, rows 52–72 pt, cards r20. **Primary button:** white on dark, ink on light, one per view.
  **Segmented control** in iOS style (track + raised thumb) for every in-page tab set that was underline tabs or chips.
- **Parts:** `r3.sec` (NRC section header), `r3.hero` (one focal number · affectui Stat Card), `r3.seal` / `r3.seals` (A signature seal; team
  progress n/8 · bencho Progress ticks), `r3.kv` (LabeledContent rows · kobra Item), `r3.dot` (kobra Badge dot + word), `r3.person` (Telegram row
  → profile). Seal drop uses the A *stamp* spring (1.6× → 1, 60 ms stagger), off under Reduce Motion.

### F3-1. Before / after per page (Source column = §7 site · component → iOS equivalent)
Shots (402 × 874, JPEG): `handoff/shots/owner-1219f-R3/<id>-before.jpg` (zh, before this lane), `<id>-after.jpg` (zh), `<id>-after-en.jpg`,
first state of every page; whats-new section `whats-new-r3(-en).jpg`. Every other state was shot and reviewed in zh + en during the sweep.
#### F3-1A. clubs-a (club detail, members, mine, apply, create, edit, enroll, join requests, roles, group code, badges, notify, transfer, AI plan)

Files changed: `00-shared.js`, `detail.js`, `forms.js`, `ops.js`, `zz-club3.js`, `zz-ev2.js`, `zz-fix.js`; new `zz-r3-1219f.js`
(manifest rebuilt → 141 modules). Team-invitation sheets not touched. No edits to proto.js / proto.css / the R3 kit.

Scheme: **dark** (direction A warm paper #15110D) = club-detail, club-members, club-mine (player side).
**light** (direction A paper #F5F0E6) = club-apply, club-create, club-edit, club-enroll, club-join-requests, club-roles,
club-group-code, club-badges, club-notify, club-transfer, club-ai-plan (club-operator side).

#### Lane-wide changes (all 14 pages)
| Part | Before | After | Source (§7 · iOS equivalent) |
|---|---|---|---|
| Colours | ~90 hard-coded dark values in the lane CSS (#F8F8F8 pills, #1C1C1E cards, white-alpha fills, purple/blue role pills, yellow badge discs) | All tokens (`--r3-card`, `--r3-fill`, `--r3-pri-bg/fg`, `--ink*`, `--line`, `--r3-seal`, `--r3-accent`); light pages are truly light | DESIGN-DIRECTION A tokens · semantic colours (R7) |
| Page background | Framework ambient layer (`.amb`, dark blue/brown gradient) painted over every page; proto.css `.screen .group{rgba(28,28,30,.92)!important}` | Ambient → page colour; groups → A card colour (scoped to the 14 pages in `zz-r3-1219f.js`) | `Color(.systemGroupedBackground)` |
| Sheets over these pages | Dark glass sheet over light operator pages (e.g. 解散前待处理) | Light paper sheet over light pages, warm dark over player pages; ✓ Done button ink instead of system blue | `.sheet` + `.presentationDetents`, `.confirmationAction` |
| Empty / error / skeleton | Black icon tiles and black skeleton blocks on light pages | Tiles and skeletons follow tokens | affectui · Empty State, Skeleton · `ContentUnavailableView`, `.redacted` |
| Spacing | 16 pt margins, 10 pt rows | 20 pt margins, 30 pt section gaps, member rows 68 pt, club rows 84 pt, badge/team rows 72 pt | NRC / Strava (DESIGN-STANDARD §2) |
| Step indicator (apply / create wizards) | 4-segment pill bar | One thin progress line in the accent + "n / 4" in the toolbar | `ProgressView(value:total:)` / `.navigationSubtitle` |
| Choice lists (经验, 能力, 类型) | Separate bordered cards with radio circles | One inset-grouped list, trailing ✓ (single) / filled circle (multi) | iOS selection list · `Picker(.inline)` / `List` + checkmark |
| Status pills | Blue "主理人" chip, purple role pills | Dot + word / seal-tinted role tag | kobra · Badge (dot + word) · `Label` + `circle.fill` |
| QR (团核销码) | Square-module QR | Dot-ripple QR from the §7 kit | kobra · QR Code · CoreImage QR |

#### Per page
| Page id · title | Class | Scheme | Before | After | Source (§7 · iOS) |
|---|---|---|---|---|---|
| club-detail · 俱乐部 (41 states) | H | dark | Underline tabs 帖文/活动/概览/管理; owner progress as "发布主题 → 邀请商家 → …" text arrows; long hints ("有了主题，成员才能报名…"); offline banner sentence; purple "现在要做" gradient | iOS segmented control for the four tabs; owner pipeline as 4 cinnabar **seals** (题 邀 候 成) + "邀请商家 · 2/4"; hints removed; "现在要做" = card with accent rule; offline "网络未连接 · 显示缓存"; admin-removed "你已不是管理员"; dissolved = one line; stats as bold tabular tiles | DESIGN-DIRECTION A seal (signature); affectui · Progress Tracker, Stat Card · `Picker(.segmented)`, `Grid` stat tiles |
| club-members · 成员 (7) | S | dark | Filter chips; a 举报 pill on every row; manage rows with three pills (权限 / 临时封禁 / 移除); "只展示成员公开资料。" footer | Segmented 全部 26 / 管理员 / 本月新加入; one trailing ⋯ per row → action sheet (查看主页 · 发消息 · 举报); manage rows keep 权限 + ⋯ (临时封禁 7 天 / 移出俱乐部, destructive); footer removed; whole row → friend-profile | Telegram list row; kobra · Item · `List` + `.contextMenu` / `.confirmationDialog` |
| club-mine · 俱乐部 (7) | S | dark | Two secondary pill buttons (创建俱乐部 / 成为主理人) above the list; blue 主理人 chip; "类型 · n 名成员 · 需审核加入" | Create stays in the toolbar +; 成为主理人 as the 我的 section's trailing link; 主理人 as dot + word; subtitle "26 名成员 · 公开加入"; empty states without explanations | kobra · Item, Badge · `List(.insetGrouped)`, toolbar `plus` |
| club-apply · 成为主理人 (13) | S (intro H) | light | Pill step bar; separate option cards; merchant-conflict paragraphs | Single progress line; inset-grouped choices with ✓; "商家与主理人不能共用一个账号"; intro hero unchanged (photo) | affectui · Stepper Form (steps in place) · `Form`, `ProgressView` |
| club-create · 创建俱乐部 (14) | S | light | Same wizard pattern; selected interest chips rendered white-on-white after tokenising (caught in review) | Inset list for 类型; chips selected = ink fill; empty / no-permission without explanations | kobra · Filter Chips · `Toggle(.button)` |
| club-edit · 编辑资料 (11) | S | light | Blue info banner + two pills ("放弃本机草稿，读取当前资料" overflowed in English); dissolve sheet dark with a two-sentence paragraph; "当前：公开加入 · 成员保留 4 个名额 / 仅主理人可设置" | Draft as an inset row (未保存的草稿 · 12月10日 22:41) + 恢复草稿 / 放弃草稿; dissolve sheet light, one line "逐笔处理后才能解散"; "公开加入 · 保留 4 个名额"; label/value rows no longer wrap the * | kobra · Form, Input · `Form` + `LabeledContent` |
| club-enroll · 报名名册 (8) | S | light | Dark cards | Light rows 84 pt, cover + one subtitle line | kobra · Item · `List` |
| club-join-requests · 入会申请 (9) | S | light | Blue #0A84FF 通过 pills; footer "通过后自动加入俱乐部频道"; long error/empty copy | 通过 = ink primary, 拒绝 = secondary; footer removed; "未能通过「小满」，请重试"; "仅主理人和管理员可审核" | bencho · Inline confirm; affectui · Approval Card · `List` + `.swipeActions` (approve / reject) |
| club-roles · 角色与权限 (8) | S | light | Footer "活动与现场权限按场次单独委派：在「项目 › 场次工具」里分配。" | Footer removed (event scope: "仅本场有效"); 撤销 as destructive mini button | kobra · Item · `Form` / `Picker` |
| club-group-code · 团核销码 (7) | H | light | Title 活动核验团码 ("Event group code verification" wrapped to two lines in English); square QR; printing footnote | Title 团核销码; dot-ripple QR in a card; footnote removed | kobra · QR Code; bencho · Ticket · CoreImage QR in a card |
| club-badges · 俱乐部勋章 (7) | S | light | Yellow-gradient discs | Cinnabar seal tiles; 72 pt rows | A seal; kobra · Item |
| club-notify · 群发通知 (9) | S | light | Disabled event-only audience chips shown with a footnote; bottom caption "站内通知会出现在成员的消息中心；不会发微信订阅消息"; selected chip invisible on light | Event-only audiences hidden outside event scope; caption removed; selected chip ink | kobra · Multi Select, Filter Chips, Textarea · `Toggle(.button)`, `Form` |
| club-transfer · 转让主理人 (9) | S | light | Orange warning banner + two footnotes; long failed / pending paragraphs | One footer "收入与结算账户一并转交"; failed "阿柚未实名，换一位成员"; pending "等待阿柚确认 · 48 小时内有效"; radios in accent | bencho · Inline confirm (destructive) · `.confirmationDialog` |
| club-ai-plan · AI 策划 (4) | S | light | Purple gradient hero "让 AI 帮你策划一场活动 / 说说人数…"; helper "越具体，方案越贴合"; generating subtitle | Hero and helpers removed — form starts with 活动想法; plan cards on A card colour; spinner in accent | kobra · Textarea; affectui · Card |

#### Checks
- `node vm.Script` on every edited file: pass. `build_manifest.py`: 141 modules.
- Sweep (`shotA.js` = `shot.js` with a full reload per item so sheets from a previous state do not leak), 402×874, every state of the 14 pages: **156 states × zh + en**. **Final: zh 156 / 0 errors / 0 overflow; en 156 / 0 errors / 0 overflow** (`A-after/result-{zh,en}.json`, `sweepA-{zh,en}.txt`).
- One mid-run sweep saw `Unexpected token '<<'` on club-detail states; it came from another lane's file being mid-edit at the time (no conflict markers in clubs-a); re-run clean.
- Fixed during review: English horizontal overflow on club-roles / club-group-code (large title max-width vs the kit's 20 pt margins) and club-edit draft buttons.
- Screens: `(cloud scratchpad) A-after/<id>--<state>--<zh|en>.jpg`; before: `(cloud scratchpad) before/`.

#### Open issues (for the coordinator / kit)
1. **Kit gap, affects every R3 page:** the framework's ambient layer `.amb>i` paints a dark gradient over `.screen` background, and proto.css forces `.screen .group{background:rgba(28,28,30,.92)!important}`; `.sheet.full/.tall` keep `rgb(28,28,30)`. With the kit alone, light pages render dark with dark cards and dark sheets. I fixed it for clubs-a only in `zz-r3-1219f.js` (scoped selectors); the same three rules should move into the kit so channel / clubs-b / zz-bets-clubs get them.
2. Same for the c7 kit's `.state-box .ico` (dark gradient, `!important`) and `.sk` (`#1A1A1C !important`) — fixed for clubs-a only.
3. The quick rows "下一场聚会 / 俱乐部日历 / 分享出去的邀请页" on club-detail come from `pages/zzz-integrate-1218/entries.js` (not in R3); their two-line subtitles are explanatory and should be shortened by that file's owner.
4. Back from deep links: club-detail etc. still open over `home` (lane N's P.parents).
5. Wizard back (club-apply / club-create step 2+) is a toolbar chevron that steps back in place — matches NATIVE-RULES (system back of a NavigationStack inside the flow); no bottom 上一步 exists.
#### F3-1B. clubs-b director · team status · club topic

Files: `proto/pages/clubs-b/club-director.js`, `club-live-board.js`, `club-topic.js` (no other file touched).
Scheme: all four pages are club-operator tools → **light**, direction A paper tokens from the R3 kit (`P.r3`, `--r3-*`).
Shots: `(cloud scratchpad) B-after/<id>--<state>--{zh,en}.jpg` (74 shots); before: `(cloud scratchpad) before/` (normal states).

| Page id · title | Class | Scheme | Before | After | Source (§7 site · component → iOS) |
|---|---|---|---|---|---|
| club-director · 活动导演台 (running / confirmed / selfrun / ended) | H | light | Dark Figma copy: purple gradient block as hero, grey stat tiles, a chip row of tools (队伍与答题 · 手动解锁章节 …), solid black bottom bar | Cover photo hero under a clear nav fading into paper; serif moment title (A display face); status dot + word on a card pill; four round quick actions on white; 核销 as one NRC stat card (36 pt numbers, hairline dividers); 主题 card; 接下来 timeline card; **现场** = inset-grouped list with icon squares and trailing values (队伍状态 4 队 · 队伍进度 3/4 完成 · 手动解锁章节 · 角色分配 2 人待分配 · 现场事件 · 定向广播); primary button ink-on-paper, bottom fades instead of a filled bar | affectui · Stat Card; kobra · Item; NRC run summary → `Grid` of `Text(.largeTitle).monospacedDigit()`; `List(.insetGrouped)` + `NavigationLink`; `.safeAreaInset(edge:.bottom)` button `.glassProminent` |
| club-director · preparing / recap / series | S | light | 16 pt kickers each with a grey explanatory line; grey number tiles; bordered rows | 22 pt section titles, no explanation lines; funnel as one stat card; inset-grouped rows 52–68 pt; 取消本场 as a red destructive row; 开始活动 blocked → centred alert “还有 1 个站点未准备” → opens 商家 (was a toast with a paragraph) | affectui · Stat Card; iOS `Form`/`LabeledContent`; `.alert` |
| club-director · sheets (成员 · 商家 · 更多 · 团码 · 规则 · 广播 · 章节 · 队伍进度 · 角色 · 现场事件) | S | light | Dark sheets, policy paragraphs under every toggle and row, code quotes in 规则 (“RefundPolicy 是唯一真源”, “回包…”, “服务端…”) | Light paper sheets (scoped override of the core `.sheet.tall/.full` dark `!important`); toggles are system switches (green, white knob); 更多 rows are labels + trailing values only; 规则 rewritten as short user rules (title + ≤ 18-char line), developer words removed; notes under 成员/商家/团码/广播/现场事件 removed or cut to ≤ 18 chars | iOS `Toggle`, `Form`, sheet `.presentationDetents`; kobra · Item |
| club-director · merchants / merchant-invite / merchant-confirm (邀请商家) | S (+ product cards) | light | Dark product cards; step header dark glass; long lines (“截止前没回复就过期”, “对方已拒绝，可再邀其他商家。”) | Light: product cards white, select ring + check in ink, rating chip on photo; step 2 merchant card tappable → merchant page; stops as radio rows; **terms as 3 key-value rows**; message field 0/50; Close leading + back (step 2) leading, no step pills, no bottom 上一步; status lines shortened (“8月30日前回复”, “对方已拒绝”, “未回复”); dock note “招商截止 8月30日” | kobra · Product Cards, Item; affectui · Decision Card; bencho · Confirm send → sheet `NavigationStack` (system back), `.cancellationAction` Close |
| club-live-board · 队伍状态 (normal / ended) | H | light | Dark cards, 8 grey/green progress ticks | Team cards on white: name + status pill (live pulses), 📍 stop + ticking time, **progress as 8 cinnabar seals** (stamped = stop glyph 外 礼 上 邮…, current = outlined in the accent, rest = ghost; drop-in “stamp” spring), avatar group + “4 人 · 1 分钟前”; stat row 在路上 / 已完成 / 到场 16/18 with meter | DESIGN-DIRECTION A seal; affectui · Running Now, Agent Fleet; boardui · Agent progress; bencho · Avatar group; transitions.dev · Card resize → custom seal row (content layer, `accessibilityValue` “3/8”) |
| club-live-board · team (E cover) | H | light | Dark map, black panel | Light Apple-Maps-style map (`map-9914601-light`), glass “实时 · 14:32” capsule, paper panel; ring + 用时/答对; members inset list (队长 as a seal tag) → profile; per-stop timeline with **seal nodes** (done = cinnabar square seal, current = outlined accent, rail in cinnabar), answers fold under each stop; caption “仅导演和队长可见” | kobra · Region Map, Marker, Avatar; affectui · Workflow Run Timeline; bencho · Arc ring → `.fullScreenCover` + `Map` + `Annotation`, `List` + `DisclosureGroup` |
| club-live-board · loading / empty / error / no-permission | S | light | Dark state boxes | Light empty-state tile (paper gradient, faint rings), light skeleton | affectui · Empty State, Skeleton → `ContentUnavailableView`, `.redacted` |
| club-topic-detail · 活动详情 (normal / reviewing / rejected / confirmed / preparing / selfrun / ended) | H | light | Black fade under the cover, black ring around the host avatar, dark status pill, white-outline chips, tool chips (手动放行 · 队伍进度 …) | Cover fades into paper; serif moment title; status pill card; chips hairline; **现场** inset list (队伍状态 3 队 → club-live-board, 手动放行, 队伍进度, 角色分配, 现场事件, 定向广播); notes cut to labels (暂无场次 · 暂未开售 · 外白渡桥商家未确认); end-session copy one line; CTA fade in paper | same as director; kobra · Item |
| club-topic-story · 剧情与玩法 (normal / play / empty / loading / error / missing-param) | S (+ story content H) | light | Underline tabs, white route rail, dark inputs | iOS segmented control 路线 / 玩法; hairline route rail; answer sheet banner paragraph → “仅主办方与接待方可见” | iOS `Picker(.segmented)`; affectui · Workflow Run Timeline |

States covered: club-director 14, club-live-board 7, club-topic-detail 10, club-topic-story 6 = **37 states × zh + en = 74 shots**.

Checks
- `node vm.Script` on the three files: pass.
- Sweep 402×874 `?phone`, zh + en, every state: **74/74, 0 page errors, 0 horizontal overflow**.
- Flows (script): 商家 → 邀请商家 → pick a product card → 下一步 → pick a stop → 发出邀约 → toast “已发出邀约” ✓; 队伍状态 card → card resize → E cover ✓; 导演台 › 现场 › 队伍状态 pushes club-live-board and system back returns to club-director ✓; 0 errors.

Open issues / for the lane owner
1. **Kit gap:** the core `.sheet.tall, .sheet.full { background:#1C1C1E !important }` (proto.css 1114 / 1172) beats the kit's `${PL} .sheet` rule, so every *tall/full* sheet over a light page stays dark. I fixed it only for my four pages (scoped `!important` block in club-director.js, plus light `.sk` skeleton, `.state-box .ico` and `.cta` fade). Recommend moving those rules into `00-r3-kit-1219f.js` keyed on `${PL}` so all LIGHT pages get them.
2. `club-topic-detail` uses `P.clubsB` shared rows/cards/stat3 from `clubs-b/00-shared.js` (worker C); their colours come from there.
3. The seal glyph uses the first character of each stop in zh and the stop number in en; A's serif face renders from system fallbacks on Linux (no bundled subset for these glyphs).
4. New zh strings got English in `club-director.js` (`Object.assign(window.__EN, …)`).
5. Not touched (other lanes): parent chain / deep-link stack (lane N), team-invitation sheets (lane I).
#### F3-1C. clubs-b ops · governance · teams

Files (only these): `proto/pages/clubs-b/00-shared.js`, `club-ops.js`, `club-ops2.js`, `team.js`. Not committed (parent commits).
Pages: 8 merchant (LIGHT, direction A paper) + 4 player (DARK, direction A warm dark). 155 states × zh + en.

#### Shared changes (00-shared.js — reach every clubs-b page, incl. worker B's topic pages)
| Part | Before | After | Source (§7 + iOS) |
|---|---|---|---|
| Page title `.clubs-b-pt` | 28 pt, 16 pt margin | 34 bold large title, 20 pt margin | iOS large title (`.navigationBarTitleDisplayMode(.large)`) |
| Section `.clubs-b-sec` | 20 pt, 22/9 gaps | 22 bold (.title2), 32/12 gaps | NRC section header |
| Cards / rows | 16 pt margin, r16, hard `rgba(255,255,255,…)` press | 20 pt margin, r20, `var(--r3-card)`, token press; rows ≥ 64 pt, 16/14 pt type, one-line ellipsis subtitle; `B.row({lead})` slot for media | kobra · Item; affectui · Card → `List(.insetGrouped)` + `LabeledContent` |
| Status `.clubs-b-badge` | tinted pills (dark-only colours) | dot + word (`--c` = green / orange / red / accent) | kobra · Badge (dot + word) → `Label` + `circle.fill` |
| Stat trio `.clubs-b-stat3` | three filled boxes | NRC grid: hairline top, 30 pt bold value, 13 pt label | affectui · Stat Card → `Grid` |
| Inputs, pickers, copy, wheel, mini buttons, call, inline errors | hard dark colours | tokens (`--r3-card`, `--r3-fill`, `--r3-pri-bg/fg`, `--green/--orange/--red`) | kobra · Form/Input → `Form` rows |
| New `B.hero(v, label, cur)` | — | one focal number (56 pt, currency small) | NRC run summary · affectui Stat Card |
| New `B.live(root)` | timers checked `root.isConnected` only | delayed state changes fire only while the screen is on top (no dialogs/toasts leaking onto the next page) | — |
| Ambient layer | core `.amb` painted `#0A0A0B` gradient behind every R3 screen → light pages showed dark | `.amb` paints `var(--bg)` on all R3 ids (built from `P.r3.LIGHT/DARK`) | — (should move into the kit) |
| `.lt` on clubs/team screens | `max-width: 100% − 32px` with the kit's 20 pt margin → 8 px horizontal scroll on long EN titles | `100% − 40px` | — (kit should own this) |
| §7 progress tracker in cards | c7 dark greys | tokens; current step = cinnabar accent, done = jade | bencho · Progress tracker |
| EN strings | — | `Object.assign(window.__EN, …)` for every new zh string | — |

#### Per page
| Page id · title | Class | Scheme | Before | After | Source (§7 site · component → iOS) |
|---|---|---|---|---|---|
| club-workbench · 俱乐部管理 | S | light | skeleton + "（站内管理已统一进俱乐部详情）" + two big buttons; error state had a bottom 「返回俱乐部」 button | Real page while the MP redirect runs (kept: MP `workbench` redirects to club detail › 管理 after 1.6 s): club row with cover → club detail, 「常用」 list (导演台 / 结算 / 客户); pick-club as rows with covers, explanation footer removed; bottom back removed; empty-state paragraphs cut | kobra · Item → `List` + `NavigationLink` |
| club-checkin · 核销详情 | S | light | avatar block, kv table inside a card, hand-drawn dashed rail | Customer row (tappable → 客户详情, call button), status dot + word + time, 「订单」 row with cover → activity, LabeledContent rows (refund strike-through kept), 「履约」 as §7 tracker (refunded = red dot line); 「已退款订单不展示号码」 → 「号码已隐藏」 | bencho · Progress tracker; kobra · Item, Badge → `LabeledContent`, `Label` |
| club-customers · 客户 | S | light | chips row, three-line rows, "没有更多了" | Search field first, iOS segmented control (全部 / 回头客 / 新客 / 有备注), one inset card of 72 pt rows with one subtitle line, status dot (待核销 / 备注) trailing | iOS `.searchable` + `Picker(.segmented)`; kobra · Item, Badge |
| club-customer-detail · 客户 | S | light | small 28 pt amount, boxed stats, record cards | Name + avatar, focal number ¥1,280 累计实付, §7 stat grid (rolling digits, orange dot on 待核销), records as one card of rows (date block, title, dot + word), tags editor unchanged | NRC focal number; affectui · Stat Card; kobra · Item |
| club-settlement · 俱乐部结算 | S (H for the stats) | light | ledger first, three filled boxes with long labels, ¥12,480 buried in a card, session row with 6 lines, topic cards with 4-line text, "金额以平台入账记录为准，前端不做计算" (dev copy) | Focal number ¥12,480.00 已入账分润 → stat grid 待结算 / 客诉中 / 可提现 (dot + rolling digits, tap → 资金阶段) → primary 联系平台客服提现 → 个人收款 row → 各场次 rows (one line + amount) → 各主题 rows (amount + dot) → 直接付款 → 自由探索 (policy behind ⓘ); 资金阶段 sheet is LabeledContent rows; dev footer removed | NRC; affectui · Stat Card; kobra · Item, Badge → `Grid`, `List` |
| club-payout · 个人收款 | S | light | rows + "只认服务端给的绑定状态，不在端上推断资金结果。" (dev copy) | Rows + one short line 「收入分账到你本人的微信」, stacked CTA | iOS `Form` |
| club-event-ops · 活动运营 | S | light | yellow rule paragraph, chips roster filter, pill seg | Roster filter = iOS segmented, rule = one line 「可更正至 12月15日 22:30」 + ⓘ dialog, member name → 客户详情, 「日期清单（含已过去与已取消的场次）」 → 「全部日期」, repeat-mode as iOS segmented, cancelled row = one line + dot | iOS `Picker(.segmented)`, `DisclosureGroup`; kobra · Badge |
| club-governance · 成员治理 | S | light | 3–4 line case rows, red text status, long section titles, explanation sub-lines | Ban rows with member mark + one line + dot status, case rows one line + dot, sections 「举报对象」/「当前封禁」, no-permission/empty paragraphs cut | kobra · Item, Badge → `List` |
| team-create · 发起组队 | S | dark | double title (nav large + 28 pt), grey policy subtitle and footer paragraph | One large title 「和队友一起出发」 + one ≤18-char line, short toggle captions, success paragraph cut (lane I owns the success CTA) | iOS `Form` + `Toggle` |
| team-detail · 队伍详情 | H | dark | title 「队伍详情」 + 20 pt team name + text numbers; matrix with developer note (`/api/play/arrive`, `members[].doneTaskIds`); blue highlights; group titles 13 pt | Team name as the large title, status dot + 招募方式, topic row with cover → topic detail, sections 22 pt; progress = row of 8 cinnabar **seals** (stop initials 外 外 礼 上 邮 四 乍 苏) + 3/8 number above the matrix; matrix dots = seal squares, tags in tokens, developer note removed (only shown with `note:true`), rank highlight in tokens; removed / disbanded copy cut to 「你的票仍然有效」. Invitation controls untouched (lane I d7e6daf5b merged by coordinator) | DESIGN-DIRECTION A seal; bencho · Progress ticks / Avatar group; affectui · Stat Card |
| team-join · 加入队伍 | H (invite context) | dark | icon circles, two text numbers | Team name large + topic line, real member avatars + dashed empty seats, §7 stat grid (成员 / 加入方式), code-entry helper paragraph removed | bencho · Avatar group; affectui · Stat Card |
| my-teams · 我的队伍 | S | dark | italic 900 numbers, custom grey seg, red error box, explanatory lobby footnote | Count tabs 30 pt bold tabular, seg drawn as the iOS segmented control (token track/thumb), error in tokens, lobby footnote removed, cards 16 pt padding | iOS `Picker(.segmented)`; kobra · Item |

States covered: all 155 in inv.json for these 12 pages (club-workbench 8, club-checkin 13, club-customers 9, club-customer-detail 11, club-settlement 11, club-payout 10, club-event-ops 15, club-governance 11, team-create 7, team-detail 18, team-join 20, my-teams 22).

#### Checks
- `node vm.Script` on all four files: pass.
- Sweep 402×874, `index.html?phone`, every state zh + en: **310 checks, 0 page errors, 0 horizontal overflow** (fixed on the way: settlement ⓘ hit area 2 px, team-detail invite-row width with 20 pt margins, EN large title 8 px).
- EN text scan of every state: no untranslated text left except seal glyphs and avatar initials (intended).
- Shots: `(cloud scratchpad) C-after/<id>--<state>--<zh|en>.jpg` (310); contact sheets `CA1.jpg` (merchant, light), `CA2.jpg` (team, dark), before `C-cur.jpg`.
- Judged against NRC/Strava: settlement and customer detail now lead with one big number then a stat grid (NRC run summary); lists are 64–72 pt rows with one subtitle and dot + word; team detail reads like Strava's group activity with the A seal row as the signature.

#### Open issues
1. **Kit (parent):** the `.amb` override and the `.lt` max-width belong in `00-r3-kit-1219f.js` for all R3 pages; I put them in clubs-b/00-shared.js (the `.amb` one is built from `P.r3` lists, so it already covers every R3 id).
2. Sweep artefact: `shot.js` reuses a tab and only changes the hash, so timer dialogs from one state could appear on the next shot. I guarded my pages with `B.live`; other lanes' pages may still leak. A sweep that reloads per state would be cleaner.
3. team-detail 「公开招募」 caption and the 入队申请 rows (sub + quote) sit in lane I's merged block / are applicant content — left as is.
4. Matrix (8 columns) kept on team-detail because the per-member progress is the section's purpose (≤ 8 columns rule); club-live-board (worker B) shares `P.teamMatrix` and now also gets the seal squares and no developer note.
#### F3-1D. zz-bets-clubs + channel messages / profile / posts

Scope: `proto/pages/zz-bets-clubs/{00-shared,event,pickup}.js`, `proto/pages/channel/{im-list,chat,friend-profile,post,threads,zz-messages}.js`
(`aa-poster.js` read, unchanged: poster art is already warm paper `#F4EFE6` / ink `#141416`, i.e. direction A content).
All ten pages are **player side → dark**, direction A warm paper dark via the R3 kit (`--bg #15110D`, card `#231D17`,
ink `#F2EBDF`, cinnabar `#FF6F61`, seal `#B8281F`). Not edited (owned by worker E): `channel/_shared.js` (chat bubbles,
conversation-row base CSS, composer, profile base CSS) — im-list / friend-profile / chat get **page-scoped overrides from
their own files** instead. References: Telegram (chats list, chat screen), NRC (profile numbers, one focal element),
Strava (club events list, group cards), Partiful / Luma (invite link), DESIGN-DIRECTION A (stamp cover, seal moment).
The §7 sites are not reachable from this environment (proxy 403, as in owner-1219e); parts follow the component names.

#### Before / after (402×874, zh + en; shots in `(cloud scratchpad) D-before`, `D-after`, flows in `D-flow`)

| Page id · title | Class | Scheme | Before | After | Source (§7 site · component → iOS) |
|---|---|---|---|---|---|
| club-event · 活动邀请页 | H | dark | Flat rounded cover with coloured tag pill; club row not tappable; 2-line legal/explanation under the CTA; guest rows dead | **Cover is a perforated postage stamp with the 「夜」 cinnabar seal** (direction A); status as dot + word on a glass chip; club row → 俱乐部详情 (chevron); place row → Maps; one ≤18-char caption per state (「回复即同意《用户协议》《隐私政策》」, 「开始前 2 小时提醒你」…); guests sheet rows → 个人主页; reply sheet copy cut to labels | affectui · Decision Card (invite), bencho · Avatar group; DESIGN-DIRECTION A stamp cover + seal → `.sheet` content, `Map` link, `NavigationLink` rows |
| club-calendar · 俱乐部日历 | S | dark | Coloured RSVP pills, webcal explanation paragraph, 50 pt rows | 72 pt rows, separators inset past the date tile, month in cinnabar, RSVP as dot + word (我去 green / 感兴趣 accent), subscribed = dot + 已订阅, paragraph removed, cancel-subscription is a destructive button, sheet subtitles cut | kobra · Item, Badge (dot + word); Strava club events list → `List(.insetGrouped)` + `LabeledContent` |
| meetup-checkin · 到场签到 | H | dark | Cool grey drawn map, green route, 3 paragraphs of rules, bordered stat box, round red stamp, bottom 「返回活动」 button (no-app) | Map recoloured to A (warm streets, jade check-in radius, cinnabar stop seal); leader stats as **affectui Stat Card** (9 已签到 with meter / 13 / 4); rules cut to one caption each (「只在签到时读取一次位置」, 「再带 3 场升银章」); **stamp earned = square cinnabar seal dropping from 1.6× with the stamp spring, resting at −6°** (A moment, Reduce Motion: no drop); checked-in people → profile; bottom back button removed | affectui · Stat Card, bencho · Rolling counter; DESIGN-DIRECTION A 「Stamp earned」 → `Map` + `MapCircle`, `.fullScreenCover`, `.sensoryFeedback(.success)` |
| pickup-teams · 找队友 | H | dark | Every card had a full-width white primary (4 primaries per view), tag chips, green-gradient "mine" card, 4-row safety list inline, explanatory banners | One focal card per team: name + n/size, 队长 → profile · ✓已实名 · tags as one line, seats + **trailing 「加入」 capsule**; full / in-team as dot + word; "mine" card is a jade hairline card with dot + word; safety rules moved behind a 「安全提示」 row (sheet); game card → 主题详情; ended summary as Stat Cards | boardui · Agent progress (pill/dot), bencho · Avatar group (seats), kobra · Item; Strava group cards → `List` sections, `.sheet` for safety |
| im-list · 消息 | S | dark | Inverse pill tabs, merchant strip as a bordered card with toggle + secondary button, coloured status chips, "左滑会话可…" hint line, 60 pt avatars | **iOS segmented control** (收件箱 / 发件箱), Telegram rows: 54 pt avatar, separators inset to the text (88 pt), 76 pt rows, status as dot + word (待确认 / 已接受 / 已拒绝), 官方 as accent word; merchant strip = inset-grouped section 「协作邀请」 (邀约提醒 toggle row + invite row with dot + chevron); hint removed (swipe stays) | Telegram Chats list (NATIVE-RULES §2.1); kobra · Badge → `List(.plain)`, `Picker(.segmented)`, `.swipeActions`, `Toggle` row |
| im-chat · 聊天 | S | dark | Text 「更多」 glass button, red 「加载更早消息」 link, 「返回消息列表」 / 「返回」 buttons inside empty states | ⋯ symbol in the toolbar (person + ⋯ group), neutral load-earlier link, empty/ended/no-permission states have no in-content back (system back only), missing → 「找不到这个会话」 | Telegram chat screen (principal title + subtitle, avatar trailing) → `ToolbarItem(.principal)`, `ContentUnavailableView` |
| channel-chat · 频道 | S | dark | (rendered by `_shared.js` / `discord.js`, worker E) | Takes direction A via the kit; load-earlier link neutral. Bubble/composer CSS untouched (worker E) | Telegram / Discord channel → same as im-chat |
| friend-profile · 主页 | H | dark | Two small centred stats with a divider, follow + white square ⋯, underline tabs, in-content 「返回」 on missing | **NRC profile numbers**: 关注 / 粉丝 / 帖文 left-aligned at 30 pt bold; ring in cinnabar; actions = 关注 (primary) + **私信** (secondary → im-chat) + glass ⋯; tabs are the iOS segmented control; missing state without in-content back | affectui · Stat Card; NRC profile; Telegram profile actions → `Grid` of `Text`, `Picker(.segmented)`, `Menu` |
| post-detail · 帖文 | S | dark | 「返回上一页」 buttons inside unavailable / missing / closed / gone; the bottom blur fade sat over short pages and blurred the empty-state title and the signed-out CTA | In-content back buttons removed; the fade only draws when the reply bar is present (fixes blurred titles and the hidden 「登录后参与评论」); fade colour is paper dark | Threads post detail → `ContentUnavailableView`, `.safeAreaInset(edge: .bottom)` reply bar + `.scrollEdgeEffectStyle(.soft)` |
| post-compose · 新建帖文 | S | dark | Review copy 「包含图片的帖文需要审核，通常 10 分钟内完成，通过后会出现在广场。」, edit hint 「编辑时只能修改正文，图片、地点和关联活动保持不变」 | 「通常 10 分钟内完成」, 「已出现在俱乐部帖文最上面」, 「只能修改正文」 | Threads composer → sheet `NavigationStack` with Cancel / 发布 |
| (channel root) 消息面板 rows (`zz-messages.js`) | S | dark | `#18181B` cards, blue unread dot, "左滑一行可…长按…" hint | Rows on `var(--r3-card)` (fallback kept for non-R3 screens), 68 pt, cinnabar unread dot, hint removed | Telegram list |

Shared (`00-shared.js`): section headers 22 pt bold with 32 pt gaps (NRC), 20 pt pads, faces / share sheet / targets on
tokens, share-sheet footer paragraph removed (「复制链接 · 网页可直接打开」), drawn map palette moved to direction A.

#### States covered
All 100 states of the ten pages (inv.json), each in zh and en: club-event 7, club-calendar 4, meetup-checkin 7,
pickup-teams 7, im-list 13, im-chat 20, channel-chat 13, friend-profile 8, post-detail 13, post-compose 8.

#### Checks
- `node vm.Script` on every edited file: pass.
- Sweep 402×874, `index.html?phone[&lang=en]`, **200 checks (100 states × zh/en): 0 page errors, 0 horizontal overflow**.
- Flows by script (zh + en, 9 each): stamp sheet after location dialog; 安全提示 sheet; 加入 → mine card; event guests → profile;
  event club row → club-detail; 私信 → im-chat; merchant invite row → sheet; im-list segmented pane switch; calendar row → topic-detail.
- **Sweep script bug (shot.js, parent's):** `page.goto` with only the hash changed is a same-document navigation, so the
  previous page stays alive and its timers / sheets leak into the next shot (stray 「生成时记录」 / 「选择路线」 sheets on
  unrelated states). `shotD.js` adds a random query param per item (full reload) and one context per worker. Use it (or
  the same fix) for the lane sweep.

#### Open issues
1. `channel-chat` bubbles, composer and role tags live in `_shared.js` / `discord.js` (worker E): only tokens apply here.
2. Medal art on meetup-checkin is still the gradient disc; should become the owner's enamel pins (`assets/badges`) when R5/passport settles the art.
3. The invite landing (club-event) is a web page (shared link) inside the phone frame; on iOS it maps to an App Clip / universal link → the same layout as a sheet.
4. Badge colours in the profile badges sheet are content art (kept as hex).
#### F3-1E. channel servers (dc-*) · social · group admin

Files: `proto/pages/channel/discord2.js`, `channel-admin.js`, `zz-social.js`, `_shared.js` (only the `.channel-qacts` spacing and accent).
`discord.js` and `zz-fix.js` are unchanged: they feed the core 频道 tab and worker D's chat. Scheme: all pages are player side,
**dark**, using direction A warm paper (R3 kit tokens). Every colour added here is a token with a fallback, so the shared
`.dce` / `.dcal` / `.dcx-inv` parts still render on the core 频道 root, which is outside R3.

**New shared part.** `CH.f` (discord2.js) is an iOS Form section: header label, grouped card, footer helper or error with a
counter, and red + shake on invalid. Its rows are an inline field, a text editor, and checkmark picker rows (one per
`data-group`). Source: kobra · Form, Input, Textarea; affectui · Form Field. Native: `Form › Section(header:footer:) ›
TextField / TextEditor / Picker(.inline)`.

It replaces the old floating-label `.field` boxes. On R3 screens their labels overlapped the inputs and the type cards (see
the before shots of 创建活动 and 创建频道). It also replaces the radio circles and the bordered blue type cards.

| Page id · title | Class | Scheme | Before | After | Source (§7 · iOS) |
|---|---|---|---|---|---|
| dc-events · 活动 | H | dark | Subtitle, 「今天 / 即将举行」 grey captions, blue chips, bottom 「在日历中查看」 button repeating the toolbar | Context line; 22 pt section headers 今天 / 即将举行 (the second has a trailing 日历 ›); event cards on one card surface, 150 pt cover, date and 今天 shown as glass-dark pills with a dot; 感兴趣 in cinnabar; bottom button removed; empty state is title + action only | affectui · Card; bencho · Avatar group; NRC events list · `List` of `NavigationLink` cards, toolbar calendar |
| dc-event · 活动详情 | H | dark | Gradient to a hard-coded #0A0A0B; blue 「今天」 chip; club and host as plain text; 34 pt avatar strip; 查看报名详情 as a secondary button | Cover fades into the page colour; status as dot + word; 28 pt title; **club → club detail** and **host → profile** are tappable; facts stay inset-grouped; 介绍 in 17 pt; interested people as one avatar-group row → 「感兴趣的人」 sheet (person rows → profile); 报名详情 is a grouped row | bencho · Avatar group; affectui · Card; kobra · Item · `List` + `LabeledContent`, `.sheet` |
| dc-calendar · 日历 | S | dark | Blue today and selection, 16 pt margins, 15 pt day header | Cinnabar today and selection, dot markers, 20 pt card, 22 pt day header, empty day = title + 在这天创建活动 | iOS Calendar month grid · `DatePicker(.graphical)` |
| dc-event-create · 创建活动 | S | dark | Floating labels overlapping fields; radio-circle location cards; two text inputs for date and time | Sections 地点 (checkmark picker with icons) / 名称 (counter, error + shake) / 时间 (开始 row with compact date and time capsules → picker) / 介绍 (editor) + options group | kobra · Form, Input, Textarea · `Form`, `Picker(.inline)`, `DatePicker(.compact)` |
| dc-channel-create · 创建频道 | S | dark | Bordered blue type cards; label overlapping the # field; category as a chip row with a 「新分类」 chip | 类型 checkmark picker (4 rows); 名称 with a # prefix, helper 「文字、数字和连字符」 and counter; 分类 as a value row → action sheet (categories + 新建分类); 私密频道 toggle with one short line | kobra · Filter Chips → `Menu`/`Picker`; Form Field · `Form` |
| dc-category-create · 创建分类 | S | dark | Floating label; long helper | 名称 section; toggle line 「新频道默认私密」 | kobra · Form · `Form` |
| dc-channel-settings · 频道设置 | S | dark | Floating labels; radio circles; a grey rule paragraph under 慢速模式 | 名称 / 主题 sections; rows 已标记消息 / 邀请 / 权限; 慢速模式 and 不活跃后隐藏 as checkmark pickers; paragraph removed; 删除频道 destructive row | Telegram channel settings · `Form`, `Picker(.inline)` |
| dc-server-create · 创建服务器 | S | dark | Explanatory subtitle; **emoji** template icons; centred 「已经有邀请了？」 + secondary button; a paragraph on step 2 | 选择模板 navigation rows with SF-style icons on coloured squares (plus / moon / camera / bike / sparkle / people); 已有邀请 → row 通过邀请链接加入; step 2 = icon upload + 名称 section + legal dock; step 3 = success check, no paragraph | Discord iOS create-server · `NavigationLink` rows |
| dc-join · 加入服务器 | S | dark | Explanatory subtitle; long example helper | 邀请链接 section (link prefix), footer 「例如 c1x7Kz」 or error + shake; 或者 rows | kobra · Input · `TextField` + footer |
| dc-search · 搜索 | S | dark | 6 underline tabs | Segmented control with 5 scopes (链接 merged into 文件); 64 pt result rows; empty = title only | iOS segmented · `.searchScopes` |
| dc-notify · 通知 | S | dark | Underline tabs; blue unread dot | Segmented 全部 / 提及; 72 pt rows with hairlines; cinnabar unread dot; empty = title only | Telegram / Discord notifications · `Picker(.segmented)`, `List` |
| dc-roles · 频道和身份组 | S | dark | Subtitle | Context line; 64 pt role rows (colour dot + name + count); category permission rows | Discord roles · `List` |
| dc-role-edit · 身份组 | S | dark | Floating label; white ring on the selected colour; footer 「改动只影响…」; member rows 「点按移除」 | 名称与颜色 section (field + colour swatches with a ring in the label colour); 权限 toggles; locked footer 「群主拥有全部权限」; member row → action sheet (查看主页 / 移出身份组 destructive) | kobra · Form · `Form`, `Toggle`, `.confirmationDialog` |
| dc-server-profile · 服务器个人资料 | S | dark | Explanatory subtitle | Avatar; 昵称 section with footer 「仅在 <server> 显示」; 简介 editor; 身份组 row | Form Field · `Form` |
| blocked-users · 黑名单 | S | dark | 36 pt rows; empty-state paragraph | 68 pt rows with 44 pt avatars and a 移出 button; one-line footer; empty = title only | Telegram blocked users · `List` + `.swipeActions` |
| social-privacy · 私信与帖文隐私 | S | dark | Web radio buttons | 谁可以私信我 as a checkmark picker; shorter toggle lines (注明出处, 关闭后打卡匿名) | iOS Settings · `Picker(.inline)`, `Toggle` |
| im-new · 新消息 | S | dark | 36 pt avatars, 16 pt margins; empty paragraph | 64 pt rows with 44 pt avatars; 20 pt search; empty = title + 去俱乐部 | Telegram new message · `.searchable` + `List` |
| channel-create · 新建群聊 | S | dark | Floating-label field; footer paragraph; **two** 创建 buttons (toolbar + bottom) | 群名称 section (counter, error + shake, 失败 banner); paragraph removed; commit only in the toolbar (`.confirmationAction`), busy state on it; friend picker unchanged | kobra · Form; bencho · Selection list · `Form`, toolbar Done |
| channel-info · 频道信息 | S | dark | 16 pt quick actions, orange on state | 20 pt quick actions on the card surface, cinnabar on state (rest already Telegram-like) | Telegram chat info · `Form` |
| sheet report-reasons (global) | S | — | Paragraph subtitle; long placeholder; long toggle sub | 「24 小时内处理」; 「补充说明（选填）」; toggle with no subtitle | `Form` in `.sheet` |

States covered: every state in `inv.json` for the 19 pages (58 states), plus `channel:normal` (the core root, as a regression
check).

Checks:
- `node vm.Script` passes on all six files.
- `shot.js` at 402×874, zh + en: **118 / 118, 0 page errors, 0 horizontal overflow**. Shots are in `(cloud scratchpad) E-after/`.
- The before shots are in `(cloud scratchpad) E-before/`, taken with the kit tokens only.

Open issues:
- The sweep reuses one tab and changes only the hash. A dialog that the `dc-channel-settings?state=delete-confirm` deep link
  opened stays on screen when the harness hashes to the next page. The pages themselves are fine. I added a guard so the
  delayed dialog opens only if channel settings is still on top. Re-shoot with a fresh tab if the shots matter.
- The date and time capsules on 创建活动 open action sheets as a stand-in for the system compact picker.
- I did not touch `discord.js` or the root sheets (`dc-server`, `dc-invite`, `dc-setup`). They belong to the core 频道 root,
  which is outside the R3 page list. The new card colours there fall back to the old values.
- dc-search merged 链接 into 文件 to meet the ≤ 5 segments rule.
### F3-2. Navigation — back from every pushed page (first state, after lane N's parent table)
Deep link `#/<id>`, then the nav-bar back; the page it lands on. `—` = no back button (the page opens as a sheet / form with Close in the
leading position, or is a redirect stub). No R3 page falls back to home.

| Page | Back lands on | Page | Back lands on |
|---|---|---|---|
| blocked-users | privacy | club-topic-story | club-topic-detail |
| channel-chat | channel | club-transfer | club-workbench |
| channel-create | im-new | club-workbench | club-workbench |
| channel-info | channel-chat | dc-calendar | dc-events |
| club-ai-plan | club-workbench | dc-category-create | dc-channel-create |
| club-apply | — | dc-channel-create | channel |
| club-badges | club-detail | dc-channel-settings | channel-chat |
| club-calendar | club-detail | dc-event | dc-events |
| club-checkin | club-topic-detail | dc-event-create | dc-events |
| club-create | — | dc-events | channel |
| club-customer-detail | club-customers | dc-join | dc-server-create |
| club-customers | club-detail | dc-notify | channel-chat |
| club-detail | clubs | dc-role-edit | dc-roles |
| club-director | club-workbench | dc-roles | dc-channel-settings |
| club-edit | — | dc-search | channel |
| club-enroll | club-workbench | dc-server-create | channel |
| club-event | — | dc-server-profile | channel-chat |
| club-event-ops | — | friend-profile | post-feed |
| club-governance | club-workbench | im-chat | channel |
| club-group-code | club-detail | im-list | channel |
| club-join-requests | club-workbench | im-new | channel |
| club-live-board | club-director | meetup-checkin | topic-detail |
| club-members | club-detail | my-teams | club-detail |
| club-mine | clubs | pickup-teams | topic-detail |
| club-notify | club-workbench | post-compose | — |
| club-payout | club-settlement | post-detail | post-feed |
| club-roles | club-members | social-privacy | privacy |
| club-settlement | club-detail | team-create | my-teams |
| club-topic-detail | club-detail | team-detail | my-teams |

Intended redirects (top page ≠ deep-linked page): `club-workbench` normal → club-detail 管理 (mini-program behaviour, now with a real page while it
runs), `club-create` redirecting → club-apply, `dc-events` calendar → dc-calendar.

### F3-3. Checks
- `node vm.Script` on every edited JS: pass. `build_manifest.py` → 153 modules.
- Sweep (headless Chromium, 402 × 874, `index.html?phone`, **full reload per state**, zh + en): **1000 checks (500 states × 2),
  0 page errors, 0 horizontal overflow**. Last element reachable everywhere except the club-detail join pill (guest / guest-review /
  pending / rejected), which hides while scrolling down by design (owner 10-22) and returns on scroll up.
- Flows by script (workers): merchant invite end to end → 已发出邀约; team card → full-screen cover; 导演台 › 现场 › 队伍状态 → back to the director;
  18 / 18 messaging / event / pickup flows (zh + en); dc forms: invalid save → footer error + shake; delete-confirm dialog opens only while its page is on top.
- whats-new `owner-1219f`: zh + en, 0 errors, R3 section present.
- Judged against the references from the shots: operator lists read like Strava club admin (72 pt rows, one subtitle, dot + word); settlement /
  customer detail lead with one NRC-scale number then a stat grid; team status = Strava group activity with the A seal row; messages = Telegram rows;
  dc forms = iOS Settings (header label, grouped card, footer).

### F3-4. Open questions / not done
1. **§7 sites unreachable** — same as owner-1219e; please allowlist or attach screenshots, then a short tuning pass.
2. **club-detail owner / admin states** stay dark (it is the player-facing club page with a management tab). Switch those states to light?
3. Rows on club-detail from `zzz-integrate-1218/entries.js` (下一场聚会 / 俱乐部日历 / 分享出去的邀请页) are outside R3; their subtitles still explain.
4. The core 频道 root's own sheets (server info, invite, setup) are outside R3 and still use the old dark tokens.
5. Check-in medals on meetup-checkin are still gradient discs; they should become the owner's enamel pins (`proto/assets/badges`).
6. 创建活动 date / time capsules open action sheets as a stand-in for the system compact `DatePicker`.
7. team-detail keeps the 8-column per-member matrix (its section's purpose, ≤ 8 columns), now drawn with seal squares.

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
