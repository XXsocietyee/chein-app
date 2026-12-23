# 城印 player prototype (HTML) — lane contract

The owner wants **every player-facing page** of the app as a clickable HTML prototype before the SwiftUI port:
the **mini-program's layout and content**, but **every element drawn as its native iOS 26 component**, plus the
owner's own app design. **Every element must work**, and **every state** must be reachable from the review panel.
Covered: pages, channels and messaging, ticketing, design themes, templates, the play experience, free exploration,
city orienteering, and animations.

Open `index.html` (serve the folder with `python3 -m http.server`). Run `python3 build_manifest.py` after adding page files.
`python3 build_account_link.py [out.html]` writes the phone-linking journey as one self-contained file (review panel: 手机号绑定 / Phone linking). Do not commit the result.

## Non-negotiables
1. **Layout = the mini-program.** For each page, read `chengyinhub-xcx/<route>.wxml/.wxss/.js` on XXsocietyee/chengyin
   master, plus the components it uses. Use the same sections, order, content and copy (zh-Hans verbatim), the same
   cards and image treatments, and the same sizes (rpx → px = rpx × 402 / 750). The mini-program screenshot for each
   state is `refs/<file>.jpg` (see `inventory.json`); the review panel shows it next to the phone.
2. **Controls = native iOS 26**, never mini-program widgets:
   - nav bar with Liquid Glass circle buttons and a back chevron;
   - segmented controls for in-page tabs;
   - native search field, inset-grouped lists, toggles and steppers;
   - sheets with a grabber, action sheets, alert dialogs, and toasts below the island;
   - native pickers: a date wheel or a list sheet.

   Use the classes in `proto.css` and the helpers in `Proto.ui`.
3. **Owner design overrides**: the tab bar (already in `index.html`): left 首页·漫游·俱乐部, right avatar → 频道·发布·我的.
   City Monopoly and Channel keep their own components where the mini-program has none.
4. **Everything clickable.** Every button, card, row, chip, tab, avatar and icon does something real:
   - pushes the right page, or switches tab;
   - opens a sheet, action sheet or dialog, or shows a toast;
   - flips the page state (e.g. 提交 → submitting → success), toggles (like, follow, switch), or edits local state (typing a message appends it, a stepper changes the price total).

   No dead elements. Use the declarative attributes below, or `bind()` for richer behaviour.
5. **All states.** Every state listed for the route in `inventory.json`, plus every state the page's JS can actually
   show: loading/skeleton, empty, error + retry, signed-out, no-permission, offline, submitting, success/failure, sold out,
   expired, ended, under review, rejected… Name them with the keys in `Proto.stateNames`, or add new ones.
   Set `refs: {state: 'A02-index-skeleton'}` when a mini-program shot exists.
6. **Motion**: native springs (`var(--spring)`), push/pop (framework), sheet and dialog springs, press scale .96,
   skeleton shimmer, list insert animations. Gameplay keeps its own animations from the game prototype.
   Respect reduced motion.
7. **No external network.** No CDNs or web fonts (blocked in China). Images: copy the mini-program's own assets
   (`chengyinhub-xcx/**/images`, `art/covers`, …) into `assets/<your-lane>/`, resized to ≤ 600 px wide JPG/WEBP, ≤ 150 KB each.
8. Each page file is plain ES2019 (no modules or build), wrapped in `(function(P){ … })(window.Proto);`.

## Page module API
```js
P.page({
  id: 'club-detail',               // canonical id (see registry below)
  title: '俱乐部',                  // nav title
  area: '俱乐部',                   // group in the review panel
  route: '/pages/club/detail/index', // mini-program route, or null for app-only
  states: ['normal','loading','empty','error','signed-out'],
  refs: { normal: 'C01-club-detail-normal' },
  tabbar: false,                   // pushed pages hide the tab bar unless true
  nav: { title: '…', clear: true, right: [{ icon:'ellipsis', label:'更多', on:{ asheet:{ items:[{t:'分享',sheet:'share'},{t:'举报',push:'report'},{t:'退出俱乐部',destructive:true,dialog:{title:'退出俱乐部？',danger:true,ok:'退出',then:{back:''}}}] } } }] },
  sheets: { join: (ctx) => '<h4>加入俱乐部</h4>…' },
  render: ({ state, params, ui, data, icon, esc }) => '<div>…</div>',
  bind: (root, ctx) => { /* optional: live behaviour such as chat send, steppers, timers */ },
});
```
Declarative attributes (on any element; values are strings or JSON):
- `data-push="page-id"` with `data-params='{"id":"t1"}'` (optional `data-pstate="loading"`)
- `data-tab="home|roam|clubs|publish|me|channel"`, `data-back`
- `data-sheet="name"` (page `sheets` or app-wide `Proto.sheets`; add `data-full` for a full-height sheet)
- `data-asheet='{"title":"…","items":[{"t":"分享","sheet":"share"},{"t":"删除","destructive":true,"dialog":{…}}]}'`
- `data-dialog='{"title":"…","msg":"…","ok":"确定","danger":true,"then":{"state":"success"}}'`
- `data-toast="已复制"`, `data-state="error"`
- `data-toggle="已关注"` (toggles `.on`), `data-busy` with `data-busy-then='{"push":"checkout-success"}'` (spinner, then action)
- `data-close` closes overlays.

Helpers:
- `ui.seg(items, sel, pane)` + `ui.pane(pane, i, html, sel)`
- `ui.chips`, `ui.cell({icon,title,sub,value,toggle,on})`, `ui.group(cells,title,foot)`
- `ui.skeleton('list'|'cards'|'detail'|'profile')`, `ui.empty({icon,title,detail,action})`, `ui.error()`, `ui.signedOut()`, `ui.noPermission()`, `ui.offline()`
- `icon(name,size)`: see `Proto.icons` (add more by assigning to `Proto.icons.name = '<path…/>'`).

Navigation: `P.nav.push(id,params)`, `P.nav.pop()`, `P.nav.switchTab(tab)`, `P.nav.setState(s)`, `P.toast(t)`.

## Page id registry (link to these; implement the ones your lane owns)
| area / lane | ids |
|---|---|
| core (done) | home, roam, clubs, template, me, channel, login |
| home-search | home-feed, search, search-map, notifications, city-picker, square, my-likes, topic-list, activity-list |
| topic-template | template-detail, topic-detail, topic-pricing, publish-topic, publish-template, my-projects, project-detail, project-edit, template-editor |
| ticketing | activity-detail, checkout, checkout-success, participant-pick, ticket-wallet, ticket-detail, pass-reveal, coupon-wallet, coupon-detail, market, order-list, order-detail, refund, invoice-apply, invoice-list, invoice-detail, invoice-titles, points-history, withdraw-history |
| clubs-a | club-detail, club-apply, club-create, club-edit, club-members, club-join-requests, club-roles |
| clubs-b | club-events, club-governance, club-badges, club-checkin, club-settlement, club-group-code, team-create, team-detail, my-teams |
| member | profile-edit, settings, legal, privacy, deregister, address-list, address-edit, follow-list, report, report-list, complaint, appeal, invite, character, orient-score, badges, growth, video-bounty |
| roam-journey | roam-start, roam-session, roam-map, roam-passport, roam-history, poi-detail, official-routes, official-route, citynode-code, city-stamp, journey-*, p3-*, tools-* |
| gameplay | play-session, play-merchant, poi-challenge, free-explore, orienteering, theme-picker, theme-editor, xmas-intro, xmas-hunt, monopoly, city-fog |
| channel | channel-chat, channel-create, channel-info, im-list, im-chat, post-detail, post-compose, friend-profile |
| merchant-intro | merchant-intro (one player-facing explainer page; merchant console is out of scope) |

If you need a page another lane owns, link to its id anyway. The framework shows a toast until that lane lands.
