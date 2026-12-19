# Pop-ups v2 (glass) + remove all-access passes — HTML prototype (owner 2026-12-17)

Checkout: this folder (sparse: `proto/` + `handoff/`), branch `proto/popups-glass`. Edit only `proto/`. Commit on this
branch (don't push). Owner reviews the HTML before any native work.

## 1. Remove all-access pass elements
Owner: "Avoid using things like all-access passes or similar elements." Remove from the player UI every 通行证 / 通票 /
全通 / 畅玩卡 style product, badge, tab, banner, CTA and order type — e.g. 城瘾30天通行证, 外滩夜行 7 日通票, 上海通票,
获取通票, 票务 · 通行证, 通行证订单, 通行证详情 — in `proto/pages/**` (grep: 通行证|通票|全通|畅玩卡|通行证订单). Where a page
was ONLY about passes (market pass tab/detail/order, pass-reveal), remove the entry points and leave the page reachable
only from the review panel, marked retired in its title; where passes were one item among others (market, orders,
account rows, journey, topic, threads), drop the pass items and keep the rest (topic tickets / single-topic purchase
stay). Keep layouts tidy after removal (no empty sections). Update English in `proto/i18n.js` only for new copy.

## 2. Pop-up language (Revolut references — owner's screenshots; describe, don't copy them)
Owner: "The pop-up design is still off; the privacy terms should be placed at the bottom — gray and anchored. The
centered pop-up itself should have a transparent, glass-like aesthetic."
Apply to the shared primitives in `proto/proto.js` + `proto/proto.css` (`openDialog` centred card, `openActionSheet`
bottom card, page `sheets`, forms) so every page inherits it:
- **Centred dialog = glass**: translucent dark card (backdrop blur ~30px, rgba(30,30,32,.55) with a subtle top
  highlight and 1px inner border rgba(255,255,255,.08)), radius ~36, the blurred page visible through it; centred
  title (bold) + grey body; full-width white primary pill, then grey (#5A5A5C) secondary pill.
- **Bottom info card** (one action): grabber, centred bold title, grey body, one white pill "知道了"; same glass.
- **Full-screen verify / result sheet**: round × top-left, big centred icon, big centred title, grey body, actions
  pinned at the bottom: white pill + outlined dark pill (1px #3A3A3C border, transparent).
- **Search + list picker sheet**: search field (round, dark) with a round × beside it, list rows (name left, code /
  value right, grey), 62px rows, no separators, the first row highlighted.
- **Form fields**: stacked dark field cards (#1C1C1E, radius ~22) with the label INSIDE the card above the value,
  counters / "选填" under the card in grey, validation = red-tinted field (#3A1212) + red line with ⓘ icon under it.
- **Terms / privacy / agreement text**: always at the BOTTOM, small, grey, pinned above the action pills (fixed,
  doesn't scroll with content), links in the same grey with underline — never mid-page or inside the content. Fix
  every page that shows agreement / privacy / 服务条款 / 隐私 / 用户协议 text (login, sign-up, consent gate, purchase,
  apply forms, deregister …).
Respect existing rules: white primary pills, no UI sounds (haptics via `P.haptic`), Reduce Motion, no Google/CDN.

## Verify + report
`node -e "new (require('vm').Script)(require('fs').readFileSync('<file>','utf8'))"` per edited JS. Serve
`python3 -m http.server 8840 --bind 127.0.0.1 --directory <this folder>/proto` and check a few pages in the iOS
simulator 2337B386-AC5F-4417-B8B8-012A8DB888BD (`xcrun simctl openurl … "http://127.0.0.1:8840/index.html?phone&v=<random>#/login"`,
`xcrun simctl io … screenshot <file>`). Write `handoff/LANE-POPUPS-GLASS-REPORT.md` (what changed, pages touched,
review URLs incl. ?pop=dialog / ?pop=asheet, removed pass items) and commit.
