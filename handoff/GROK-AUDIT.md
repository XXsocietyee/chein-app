# Grok audit lanes (2026-12-17): every mini-program page, pop-up and state is in the HTML prototype

Owner: "Verify the various states of the mini-program and ensure that the HTML covers every page, including all
pop-ups and different operational states. If anything is missing, add it to the HTML."

You work in your own checkout (the path in your prompt), on the branch already checked out (`proto/audit-<lane>`).
Edit only `proto/` (page files under `proto/pages/**`, `proto/i18n.js`, new page files if a page is missing; then run
`python3 build_manifest.py` inside `proto/`). No Swift changes. Commit on your branch; do not push. End commit
messages with `Co-Authored-By: Grok <noreply@x.ai>`.

## Sources
- Mini-program (the spec): `~/chengyin-promo/chengyinhub-xcx/` — `app.json` lists every page; each page has
  `index.wxml / index.js / index.wxss` and uses components under its folder or `components/`.
- Prototype: `proto/pages/**` — each page is `P.page({ id, route, states, sheets, render, bind })`; `route` is the
  mini-program path it copies. `proto/inventory.json` maps refs. Primitives: `P.openActionSheet`, `P.openDialog`,
  page `sheets` + `P.openSheet(name)`, `P.toast`, `P.undoToast`, `P.ui.empty/error/signedOut/noPermission/offline/
  skeleton`, `P.nav.push/setState`. Deep link: `index.html?phone#/<page-id>?state=<state>` and `&sheet=<name>`.

## Method (for every mini-program page in your lane)
1. Read the wxml + js. List:
   - **states**: every condition that changes what the page shows (loading, error, empty, offline, signed-out,
     no-permission, role (owner/admin/member/visitor), status values (pending/paid/refunding/expired/…), first use,
     limits reached, feature flags that are on in production);
   - **pop-ups**: every `cy-sheet`, custom popup/sheet component, `wx.showModal`, `wx.showActionSheet`,
     `wx.showToast/showLoading`, picker, half/full sheet, dialog — with its own states (e.g. confirm → submitting →
     success/failure);
   - **operations**: each button/tap and every outcome (success, failure, validation error, needs login, needs
     permission, rate-limited).
2. Find the prototype page with that `route` (grep `route:` in `proto/pages`). Compare. Mark each item
   covered / partial / missing.
3. Add what is missing to the HTML: new `states`, new `sheets`, dialogs/action sheets wired from the real buttons,
   and new pages if a mini-program page has no prototype page at all (copy its layout/content with native iOS
   controls, as the rest of the prototype does). Keep existing behaviour; don't restyle what's there.
4. zh copy verbatim from the mini-program; English into `proto/i18n.js` (it is ONE line `window.__EN={...};` —
   parse with Python json, merge, re-dump `ensure_ascii=False`, write utf-8).

## Owner rules (must follow)
Native iOS controls (segmented, inset-grouped lists, sheets with grabber, action sheets, alerts); buttons not swipes;
white primary pills + grey secondary; Revolut-style pop-ups (dark card, icon, bold title, grey text, full-width
white then grey pills); forms open full screen; a sheet with switching content follows the content height; no UI
sounds (haptics via `P.haptic`); no Google Fonts/CDN/network; no placeholder text like "lorem"; brand 城瘾/Chein.

## Verify
- `node -e "new (require('vm').Script)(require('fs').readFileSync('<file>','utf8'))"` for every edited JS file.
- Serve your proto: `python3 -m http.server <your port> --bind 127.0.0.1 --directory <your checkout>/proto`
  (background) and spot-check new states in YOUR simulator (udid in your prompt):
  `xcrun simctl openurl <udid> "http://127.0.0.1:<port>/index.html?phone&v=<random>#/<page>?state=<state>"`,
  `xcrun simctl io <udid> screenshot /tmp/<lane>-<page>-<state>.png`, then look at the image.

## Deliverable
`handoff/AUDIT-<LANE>.md`: a table `mini-program page | prototype page id | state / pop-up / operation |
was (covered/partial/missing) | now`, plus pages you could not do and why. Commit it with your HTML changes.

## Lanes
| lane | mini-program pages |
|---|---|
| G1 home & discovery | main `pages/*` from app.json `pages` (5), `pages/square`, `pages/search2`, `pages/searchmap`, `pages/topic` (6), `pages/templatedetail` (3), `pages/activity` (7) |
| G2 play | `pages/play` (4), `pages/playkit`, `subpackageRoam` (9), `subpackageJourney` (5), `subpackagePass`, `subpackageP3` (7), `subpackageTools` (4). Note: another agent is adding map turn-by-turn navigation in play maps — don't build navigation; audit everything else. |
| G3 create / publish | `pages/publish` (4), `pages/publishkit`, `subpackageA` (7), `subpackageB` (2) |
| G4 member & commerce | `subpackageMember` (29) |
| G5 profile & settings | `pages/address`, `pages/addressinfo`, `pages/shezhi` (3), `pages/gerenziliao`, `pages/userinfo`, `pages/mylike`, `pages/crop`, `pages/privacy`, `pages/agreement`, `pages/deregister`, `pages/team` (2) |
| G6 merchant & coop (report only) | `pages/merchant` (29), `pages/coop` (6): write the coverage table only — do NOT add HTML; the owner decides if merchant tools belong in the player app. |
(`pages/club` (20) is covered by another agent.)
