# Cloud fidelity lanes (12-13)

You finish ONE SwiftUI lane of the 城瘾 (Chein) iOS app so it matches the approved HTML prototype **exactly** — every page, state, detail, animation, gesture and haptic. The owner's verdict on the current Swift: "still differs significantly; many details missing; pages, features and animations absent."

## Setup
- `git fetch origin '+refs/heads/swift/integrate-1212:refs/remotes/origin/swift/integrate-1212'`
- `git checkout -b cloud/fid-<LANE> origin/swift/integrate-1212`
- Edit ONLY `CheinUI/Sources/<LANE>/` (new files allowed there). Never edit `CheinUI/Sources/CheinDesign`, `Package.swift`, `proto/`, `handoff/`, `App/`, `Core/`, or another lane.

## Sources of truth
- Page list: `CheinUI/Tests/<LANE>Tests/Contract.swift`.
- Prototype per page: `grep -rn "id: '<page-id>'" proto/pages` → read render, bind, sheets and every state. Later modules in `proto/pages/**/zz-*.js` override earlier ones; `proto/pages/core/*.js` and `proto/proto.js`/`proto.css` hold shared behaviour (P.spring springs, P.haptic, sheets + sheet drag, velocity swipe-back, card zoom, long-press menus, swipe rows with undo, pull-to-refresh, toasts, Revolut pop-ups, capsule geometry, dock).
- English: `proto/i18n.js` + `proto/pages/core/zz-en.js` (real localisation).
- Rules: `handoff/AGENTS.md`, `handoff/OPEN.md`, `handoff/docs/03-Owner-Decisions.md` (if present), `CheinUI/README.md`.
- Tokens/components: `CheinUI/Sources/CheinDesign` (CheinMotion, CheinHaptic, CheinColor, CheinSpace, CheinRadius, Font.chein, CheinButton …). No raw colours/animations.

## Work, page by page, for EVERY page in the contract
1. Diff the prototype page against the Swift screen: missing states, sections, rows, sheets, pop-ups, empty/loading/error, copy (zh + en), layout/spacing — and above all MOTION + GESTURES: press feedback, spring transitions, sheet drag/detents, swipe actions, long-press lift menus, drag-to-reorder/delete, pull-to-refresh, zoom/shared-element, staggered entrances, haptic names.
2. Implement everything. Taps report outcomes; destructive actions confirm or offer 4 s undo; disabled actions show the reason; no blue text buttons; primary = white pill.
3. You cannot compile iOS here. Write valid Swift 6 / iOS 17 SwiftUI:
   - new helper types prefixed with your lane name; `fileprivate` when used in one file; never reuse a type name that exists elsewhere in the module (grep first);
   - explicit `return` in computed views/functions with more than one statement;
   - `CheinTextStyle` cases only: caption footnote subhead body title3 title2 title1 largeTitle;
   - `CheinSpace` members only: side cardGap sectionTop rowHeight fieldHeight cta hit titleToContent;
   - no `.frame(width:minHeight:)` (use minWidth/maxWidth/minHeight); no iOS-17-unavailable APIs.
   - keep Catalog page ids/states matching the contract test.

## Deliver
Commit often. Push `cloud/fid-<LANE>`. Open a DRAFT PR into `swift/integrate-1212` titled `fid <LANE>: match prototype`, body = per-page list of what was added. Never merge; never push to `swift/*`. Keep going until every contract page is done.

---

## Wave 2 (2026-12-13) — pictures, unfinished pages, cross-lane links

Wave 1 is merged into `swift/integrate-1212` and builds green for iOS. Start from the **current** `swift/integrate-1212` and work on a new branch **`cloud/fid2-<LANE>`** (draft PR into `swift/integrate-1212`; never merge, never push to `swift/*`).

What changed since wave 1 (use these, do not edit them):
- `CheinUI/Sources/CheinAssets` — every file of `proto/assets` is bundled. `CheinPicture("fe-night.jpg")` (path relative to `assets/`, exactly as the prototype writes it after `assets/`) is an aspect-fill, clipped picture view; `CheinAssets.exists(path)`. Your lane module already depends on it: add `import CheinAssets`.
- `CheinUI/Sources/CheinRoute` — `CheinRoutedPage(id:state:params:)` renders a page owned by another lane; `CheinRoute.canOpen(id)`. Your lane's "external/handoff/linked page" placeholder already routes through it. Any remaining place that shows a toast like "已打开…/Opened…" instead of opening another lane's page must push the real page (`CheinRoutedPage`) the way the prototype does.
- `CheinUI/Sources/CheinApp`, `CheinHost/` — app root and review host. Do not edit.
- `CheinUI/Sources/CheinDesign` — still frozen. Do not edit.

Tasks, in order, for every page in your lane's `pages.txt`:
1. **Pictures.** Find every `<img src="assets/…">`, `background:url(assets/…)`, `img: 'assets/…'`, `cover`, `avatar`, map tile (`map:assets/…`) the prototype page uses (page JS under `proto/pages/**`, fixtures in `proto/data.js`, CSS in `proto/proto.css`). Replace each gradient / SF-symbol / seeded placeholder that stands in for it with `CheinPicture("<same path>")`, same crop (aspect-fill unless the prototype uses contain), same corner radius, same scrims/gradients on top. Per-item pictures must follow the item's own fixture (e.g. 外滩夜行 → its own cover), not a seed index.
2. **Unfinished work.** Anything wave 1 left as WIP/TODO/"not ready" status boxes in your lane: finish it to the prototype.
3. **Re-diff** each page against the prototype (states, sheets, motion, gestures, copy zh+en) as in the main brief and fix what differs.

Compile safety rules from the main brief still apply (you cannot compile; keep changes type-checkable: explicit types in long expressions, no new top-level names that collide with other lanes — prefix with your lane id).
Commit small, push often, write a short PR summary listing pages touched and anything still open.

---

## Wave 3 (2026-12-13) — every page, one by one, to the end

Wave 2 is merged and builds green. Root tabs were verified on the simulator against the references. Wave 2 runs were short (~10 min); wave 3 must cover **every page id in your lane's `pages.txt`, in order, until the list is done** — do not stop after a few pages.

Branch `cloud/fid3-<LANE>` from the current `swift/integrate-1212`, draft PR into it (never merge, never push to `swift/*`).

For each page id, then each of its states and sheets (from `proto/manifest.js` / the page's `Proto.page({ states, sheets })`):
1. Read the prototype page (render + bind) and the native view side by side.
2. Fix every difference: layout and spacing tokens, copy (zh + en from `proto/i18n.js` / `zz-en.js`), pictures (`CheinPicture` with the prototype's exact asset path and the item's own fixture), states, sheets/pop-ups (presentation style per the main brief), gestures (swipe-back, drag, long-press), springs and haptics, cross-lane pushes (`CheinRoutedPage` with the prototype's params).
3. Commit per page: `fid3 <LANE> <page-id>: <what changed>`; push every few pages.

At the end, list in the PR description: pages done, pages with remaining gaps (and why).
Same compile-safety rules; same frozen modules (CheinDesign, CheinRoute, CheinAssets, CheinApp).

---

## Wave 4 (2026-12-13) — the pages wave 3 did not reach

Wave 3 is merged and builds green (133/210 pages done). Branch `cloud/fid4-<LANE>` from the current `swift/integrate-1212`; same per-page procedure, commit format `fid4 <LANE> <page-id>: …`, draft PR. Do **only** these pages, in this order, all of them:

- **L01Frame**: roam post-feed template channel login onb-location onb-stamp onb-account impact-month impact-memory safety-share privacy-nearby widgets-gallery 
- **L03RoamLive**: official-routes official-route 
- **L04Passport**: roam-history tools-monthly-recap tools-export 
- **L05Journey**: journey-landing journey-seats journey-promo journey-settle journey-xmas journey-xmas-city p3-badge-wall p3-badge-3d p3-stamp-album p3-stamp-camera p3-object-cards 
- **L06Messages**: im-new friend-profile blocked-users social-privacy channel-chat 
- **L09ClubOffice**: club-workbench club-checkin club-customer-detail club-settlement club-payout club-event-ops club-governance 
- **L12Passes**: market-pass-order market-membership market-library market-gift pass-reveal participation-list 
- **L15Account**: address-list 
- **L16Growth**: badges badge-3d growth leaderboard collection-book report report-detail 
- **L17Topics**: project-detail info-detail income-detail earnings-analysis topic-template-detail 
- **L18Publish**: template-editor publish-activity publish-topic project-edit publish-map topic-pricing topic-pricing-partner topic-merchant-info topic-merchant-apply 
- **L19Games**: monopoly city-fog orienteering play-session 
- **L20Play**: play-kit play-circle play-hub play-recap 

---

## Wave 5 (2026-12-13) — last remaining pages

Waves 3–4 merged and green (166/210). Branch `cloud/fid5-<LANE>` from current `swift/integrate-1212`; same per-page procedure; commits `fid5 <LANE> <page-id>: …`; draft PR. Do only these pages, all of them, in order:

- **L01Frame**: onb-location onb-stamp onb-account impact-month impact-memory safety-share privacy-nearby widgets-gallery 
- **L03RoamLive**: official-routes official-route 
- **L05Journey**: journey-landing journey-promo journey-settle journey-xmas p3-badge-wall p3-badge-3d p3-stamp-album p3-stamp-camera 
- **L06Messages**: im-new friend-profile blocked-users social-privacy 
- **L09ClubOffice**: club-workbench club-checkin club-settlement club-payout club-event-ops club-governance 
- **L12Passes**: market-library 
- **L16Growth**: badge-3d growth collection-book report-detail 
- **L18Publish**: publish-topic project-edit topic-pricing topic-merchant-info topic-merchant-apply 
- **L19Games**: city-fog orienteering 
- **L20Play**: play-circle 

---

## Wave 6 (2026-12-13) — fix what the screenshots show

Every page has now been rendered twice on the same iPhone 17 simulator, at the same size:
- `compare/proto/<page-id>.jpg` — the **approved prototype** in the simulator's Safari (truth; ignore the Safari toolbar at the very bottom and the fake 9:41 / Dynamic Island strip at the top).
- `compare/native/<page-id>.jpg` — the **native app** (CheinHost review app) on the same page.

They are on branch **`compare/1213`** (`git fetch origin '+refs/heads/compare/1213:refs/remotes/origin/compare/1213'` then `git show origin/compare/1213:compare/proto/<id>.jpg > /tmp/p.jpg` and Read the image). Branch `cloud/fid6-<LANE>[-<part>]` from current `swift/integrate-1212`; draft PR into it.

For each page id assigned to you, in order:
1. Open both images and list every visible difference: missing or extra elements, order, sizes, spacing, corner radii, fonts/weights, colours, pictures, icons, title style (large title vs inline), back-button style (bare chevron on plain ground, glass only over imagery), cards vs flat rows, button style, copy.
2. Fix each difference in the native code to match the prototype image (and the prototype source under `proto/pages/**` for exact values). If a native page is blank, crashes, or shows a placeholder/"opened …" text, that is the first thing to fix.
3. Commit per page: `fid6 <LANE> <page-id>: <differences fixed>`. If the two images already match, commit nothing and list the page as "matches" in the PR.

Notes: the native shots boot each page directly, so a page that is normally pushed may show without its back chevron only because nothing is under it — ignore that one difference. Known owner decisions still win over the prototype image: white primary buttons (no blue text buttons), solid black settings pages, no UI sounds. Same compile-safety and frozen-module rules as before (CheinDesign, CheinRoute, CheinAssets, CheinApp).

### Wave 6 assignments
Lanes not listed here do every page in their `pages.txt`. The four large lanes are split; each half does only its own pages:
- **L01Frame-a**: home roam clubs post-feed template me channel login onb-hero
- **L01Frame-b**: onb-location onb-stamp onb-account impact-month impact-memory safety-share privacy-nearby widgets-gallery
- **L07Discord-a**: dc-events dc-event dc-calendar dc-event-create dc-channel-create dc-category-create dc-channel-settings
- **L07Discord-b**: dc-server-create dc-join dc-search dc-notify dc-roles dc-role-edit dc-server-profile
- **L08Clubs-a**: club-detail club-members club-mine club-badges club-apply club-create club-edit
- **L08Clubs-b**: club-enroll club-join-requests club-roles club-group-code club-notify club-transfer club-ai-plan
- **L16Growth-a**: character orient-score badges badge-3d growth leaderboard video-bounty
- **L16Growth-b**: collection-book report report-list report-detail complaint appeal invite

Halves of one lane touch different pages but may share Chrome/helper files: keep shared-file edits minimal and say in the PR which shared lines you changed.
