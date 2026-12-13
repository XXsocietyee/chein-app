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
