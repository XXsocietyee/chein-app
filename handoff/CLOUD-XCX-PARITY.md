# Rebuild prototype pages to match the mini-program EXACTLY (owner 2026-12-17)

Owner: "Revert everything to the mini-program's design — do not implement your own custom designs." The HTML prototype
(`proto/`) must show each page exactly as the WeChat mini-program shows it: same sections, order, components, copy,
spacing rhythm, cards, tabs, icons, pop-ups and states. Clean and minimal, like the mini-program. No ideas from Nike Run
Club / Revolut / X references, no extra sections, no invented features. If the prototype has something the mini-program
page doesn't, remove it from that page.

## Ground truth (in this order)
1. Screenshots from the mini-program: `proto/refs/xcx/*.jpg` + `proto/refs/xcx/INDEX.md` (a capture lane is adding them
   right now on branch `proto/xcx-shots` — run `git fetch origin proto/xcx-shots && git checkout origin/proto/xcx-shots -- proto/refs/xcx`
   every ~10 minutes to pull new ones; do NOT commit changes to proto/refs/xcx yourself) and older `proto/refs/*.jpg`.
2. The mini-program source (read-only): `the second checkout of XXsocietyee/chengyin (branch feature/promo-code-fx), folder chengyinhub-xcx` — the page's `.wxml` (structure,
   wx:if states, copy), `.wxss` (sizes in rpx: 750rpx = 375pt, so px = rpx/2; colours, radii, fonts), `.js` (data shapes,
   tabs, sheets), and the components in `components/cy/*` it uses.
3. If a screenshot for a state is missing, build it strictly from (2). Never fill gaps with your own design — list them
   in your report instead.

## Rules
- Edit only `proto/`. Keep the prototype framework (`P.page`, states, sheets, `P.openSheet` etc.) and the review panel.
  Each page keeps its id + route; add states so every wx:if state of the mini-program page is reachable from the panel.
- Keep standing rules: white primary pills, no UI sounds, no Google/CDN fonts, Chinese copy as in the mini-program,
  English only in `proto/i18n.js` for new strings (one-line `window.__EN={...};` — add keys, don't reformat).
- In `proto/pages/core/00-review-status.js`, add/replace each page you rebuild with
  `{ kind: 'redesign', status: 'pending', date: '12-17', note: '按小程序还原：<route>' }`.
- Verify: `node -e "new (require('vm').Script)(require('fs').readFileSync('<file>','utf8'))"` per edited JS,
  `python3 build_manifest.py` in proto/, then serve `python3 -m http.server <port> --bind 127.0.0.1 --directory proto`
  and compare against the screenshot (headless: open the page with a headless browser if available, else review the rendered HTML/CSS carefully).
- Commit per page on branch cloud/xcx-parity and open a draft PR into swift/cheinui-only. Finish with `handoff/<LANE>-REPORT.md`: page →
  screenshots used → states covered → gaps (states with no screenshot).

## Your pages (LANE = CLOUD-XCX-PARITY)
Every prototype page that already has an older mini-program screenshot in `proto/refs/*.jpg` (A*, B*, C*, D*, F* — the
filename names the mini-program page and state), EXCEPT pages owned by the three local lanes: roam / subpackageRoam /
passport / stamp / badge / growth / monthly-recap (XCX-ROAM), pages/club/* (XCX-CLUB), myproject / official-* /
publish* / playkit / coupons / signup / order / mycanyu / invoice / points / tixian / myinvite (XCX-MINE).
For each: find the prototype page (grep `route:` in proto/pages), compare with the screenshot(s) + WXML/WXSS, and fix
every difference so it matches exactly (layout, sections, copy, states). Remove anything the mini-program page doesn't
have. Report as handoff/CLOUD-XCX-PARITY-REPORT.md.
