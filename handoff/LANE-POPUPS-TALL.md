# Lane: pop-up presentation rules + tall sheets (HTML prototype only)

Branch `proto/popups-tall` (based on `proto/popups-glass`, which is still waiting for owner review).
Worktree `~/chein-lanes/popups`. Change only `proto/`. Push to `origin proto/popups-tall` after every commit.
Do not edit `proto/dist`, `games/`, `inventory.json`. Never use `/Volumes/iOS_Dev_Drive`.

## Owner request (2026-12-18)

> "The pop-up should be the tall, full-screen style native to Apple. It also needs to support a variety of
> different states — for example, those posted by merchants, those created by clubs, or those specifying whether
> or not a guide/leader is required, etc."
> "For cases where there's a lot of content, we should use tall pop-ups — think of the full-screen style used by
> Revolut. Check Apple's official documentation regarding when to use bottom sheets, centered modals, or tall
> pop-ups; we need to ensure our design style remains consistent across the board."

Earlier pop-up rules still stand (memory `popup-glass-terms-rules`): grey terms pinned at the bottom above the
pills, white primary pill, glass centred card for alerts, no all-access passes, no UI sounds.

## 1. The rule (from Apple HIG: modality.md, sheets.md, alerts.md, action-sheets.md)

Every pop-up in the prototype must be exactly one of these six. Pick by content and task, never by taste.

| # | Type | Use it when | HIG basis | Shape |
|---|------|-------------|-----------|-------|
| A | **Centred alert** (`P.openDialog`) | Critical info that needs an answer now: an irreversible destructive confirm, a purchase/payment confirm, an error that blocks the task. Title ≤ 2 lines, short body, ≤ 2 buttons (3 max). Never scrolls, no lists, no forms except a single text field. | alerts.md: "Use alerts sparingly", "Avoid using an alert merely to provide information", "avoid displaying an alert that scrolls" | Glass centred card (popups-glass spec) |
| B | **Action sheet** (`P.openActionSheet`) | Choices about an action the person just started: share, report, more (…), discard/save draft, navigation app picker. ≤ 6 rows, never scrolls. Destructive row red, at the top. | action-sheets.md: "Use an action sheet — not an alert — to offer choices related to an intentional action", "Avoid letting an action sheet scroll" | Glass bottom card + grey Cancel |
| C | **Medium sheet** (bottom card, grabber, medium ↔ large detents) | Short contextual content that fits about half the screen: one info card (知道了), a small picker (≤ 6 options), quick toggles, a one-line input. Progressive disclosure: dragging or scrolling expands it to tall. | sheets.md: "consider supporting the medium detent to allow progressive disclosure" | Existing glass sheet, grabber |
| D | **Tall sheet** (large detent only, Revolut full-height) | **Any content-heavy pop-up**: details of an activity / session / topic / ticket / merchant / club, anything with a list > 6 rows, search + list pickers, forms and compose (review, report, apply, edit), member lists, rules/terms text, anything that would scroll at medium. | sheets.md: compose sheets in Messages and Mail "display only at full height"; "you might not want to support the medium detent if a sheet's content is more useful when it displays at full height" | See §2 |
| E | **Full-screen cover** | Immersive or multistep task where swiping away would lose context: camera / QR scan, photo & video viewer, verify / payment result, onboarding, multistep publish flows, in-game. Explicit × only (no swipe dismiss). | modality.md: "Consider using a full-screen modal style for in-depth content or a complex task"; sheets.md: "For complex or prolonged user flows, consider alternatives to sheets" | Existing `cover` |
| F | **Push (not a pop-up)** | Content with its own hierarchy / further navigation (full activity detail page, club home, profile). If a pop-up would need a back button inside it to go deeper more than once, it should be a pushed page. | modality.md: "avoid creating a modal experience that feels like an app within your app" | Normal page |

Shared rules (HIG + owner):
- One pop-up at a time. Opening a sheet from a sheet is allowed only as the iOS card stack (lower card scales
  down and dims, max 2 levels, mini-program P-6 precedent). Never an alert on top of another alert.
- Every sheet (C/D) supports swipe-down to dismiss and has a visible round ×. If the sheet holds unsaved input,
  swiping or × first shows an action sheet (B): 放弃修改 (red) / 保存草稿 / 继续编辑. (modality.md, sheets.md)
- Never Cancel + Done + Back all together (sheets.md).
- Primary action lives in a bottom dock pinned to the sheet (white pill), terms grey above it.
- Auto rule in `proto.js`: if a C sheet's content is taller than the medium detent, it opens as D (this partly
  exists — `formy` / scrollHeight check around proto.js:560–593; make it the single place that decides, and make D
  the new tall look below).

## 2. Tall sheet look (type D) — Apple large page sheet, Revolut-style

Study the owner's Revolut refs for the full-height style (IMG_1691 full-screen sheet, IMG_1699 search + list sheet,
IMG_1711 bottom card; in ~/Downloads — look only, NEVER copy into the repo or commit) and Apple's large detent:
- Sheet top sits just under the status bar (safe-area top + ~10px). The page behind scales to ~0.93, rounds its
  corners and dims (iOS card stack), so a sliver of the parent shows at the top.
- Top corners radius ~38px, dark surface (#1C1C1E / glass per popups-glass tokens), grabber.
- Header row: round × (36px, #2C2C2E) at the top-right (top-left only for covers, as now), optional secondary
  round button (… / share) at the left. Large left-aligned title (28px, 700) under it, optional grey subtitle;
  title collapses into a small centred inline title when the body scrolls (like iOS large titles).
- Body scrolls; bottom dock pinned (grey terms → white primary pill → optional grey/outlined secondary pill),
  with safe-area bottom padding.
- Motion: slides up with the spring already used by sheets; drag down follows the finger 1:1 with rubber-band,
  release past 25% height or with downward velocity dismisses. Respect reduced motion / reduced transparency.

## 3. Audit + convert every pop-up

1. Inventory every `sheets:` entry, `P.openDialog`, `P.openActionSheet`, `asheet:`, `data-sheet`, cover use in
   `proto/pages/**` and `proto/proto.js`. Write `handoff/POPUP-INVENTORY.md`: id, page, current type, content
   size, correct type (A–F) per §1, action taken.
2. Convert mismatches. Typical ones: info-only alerts → inline banner or C card; long alerts → D; lists/forms in
   C → D; deep multi-level sheets → F push; destructive confirms shown as sheets → A.
3. Do not change the content or layout *inside* pages that copy the mini-program; change only the container type.

## 4. States: one tall sheet, many variants (the owner's "merchant / club / leader" example)

Every content-heavy pop-up that shows an activity, session, topic signup, ticket or play start must render the
right variant for who published it and how it is run. Ground every label and rule in the mini-program
(`~/chengyin-promo/chengyinhub-xcx`, read-only): e.g. `pages/topic/components/project-host` (`hostOwnerType`
club vs merchant), `project-join` (merchant that took one stop), `pages/topic/utils/recruit-summary.js`
(`productType === 2` = free explore), `pages/club/enroll`, `pages/club/topic-detail` (集合时间 / 领队),
tests `play-lead-spectator-gate`, `play-free-explore-no-gather`, `play-lead-tools-entry-contract`,
`r10-f2-recruit-deadline`, `club-apply-state-contract`. Use the mini-program's words, not invented ones.

Variant axes (combine; expose each as `?state=` on the page that owns the sheet and list them in the review panel):
- **Publisher**: 官方 / 商家发布 (merchant logo + name, store address, 到店核销, ticket types, refund rule, contact
  shown only when the merchant has confirmed) / 俱乐部发起 (club name + badge, 负责人, members-only gate
  “加入俱乐部后报名”, club group channel) / 个人发起 if the mini-program has it.
- **Run mode**: 需要领队 (领队 name/avatar, 集合时间 + 集合点 with map action, “领队开局后才能开始”, spectator
  rule) / 无需领队 · 自由探索 (no gathering block at all, “随时开始”, own pace).
- **Status**: 报名中 / 名额将满 / 已满·候补 / 已报名 / 进行中 / 已结束 / 已取消 / 报名截止 (recruit deadline).
- **Viewer role** where the mini-program differs: player / club member / club leader / merchant.

Sheets that obviously need this (verify each and add others you find): the topic signup / checkout sheet
(`topic.js` sheets), club topic/event sheets (`clubs-b/club-topic.js`), activity quick actions
(`ticketing-a/activity.js`), play start / arrive (`gameplay/opt-play-arrive.js`, `play-session.js`),
team / lead (`gameplay/opt-play-team.js`). Sections that do not apply are omitted entirely, never shown empty.

## 5. Review page + marking

- Add a new review page `popup-rules` (area 核心 · 设计规范): the §1 table rendered as six rows, each with a
  “打开示例” button that opens a live example of that type, plus a variant switcher for the §4 states on one
  real tall sheet. Register it in `proto/pages/core/00-review-status.js` as `{kind:'new', status:'pending'}` so
  the left list shows the 新 · 待审 badge; mark every page whose pop-up type you changed as
  `{kind:'redesign', status:'pending', note:'弹层类型按 HIG 调整'}`.
- `build_manifest.py` after adding pages; add English for new strings to `proto/i18n.js` (one line
  `window.__EN={...};`, keep it valid).

## 6. Check + report

- `node -e` vm.Script syntax check on every edited JS file.
- Serve `proto/` on 127.0.0.1:8842 and check in a browser (Orca browser or headless) at phone width: each of the
  six types, the tall sheet at all §4 variants, swipe-dismiss, unsaved-input confirm, reduced motion. Do not boot
  extra simulators (the Mac is near its limit; two sims are already in use by other lanes).
- Write `handoff/LANE-POPUPS-TALL-REPORT.md`: what changed, the inventory summary, review URLs
  (`index.html?phone&v=<rand>#/<id>?state=..`), and open questions for the owner. Commit + push.
