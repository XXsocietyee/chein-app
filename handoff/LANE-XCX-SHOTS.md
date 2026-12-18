# Capture every player page of the mini-program (owner 2026-12-17)

Owner: "Revert everything to the mini-program's design — do not implement your own custom designs. Any section lacking a
corresponding screenshot from the mini-program has issues." Your job: take the screenshots. Do NOT edit any page code.

## Setup (already done)
- WeChat DevTools (Nightly) is running, logged in, project window open for
  `/Users/fanning/chengyin-promo/chengyinhub-xcx` (lite mode). Privacy consent accepted, mini-program logged in as
  user 100096. Drive it with the `wechatide` CLI (`~/.local/bin/wechatide`; skill guide:
  `/Volumes/iOS_Dev_Drive/Applications/wechatwebdevtools.app/Contents/Resources/app.asar.unpacked/wechatide-skill/SKILL.md`
  and its `skills/` + `wechatide-tools/references/` — read them first). Useful tools: simulator_open_page,
  automation_navigate (reLaunch/navigateTo), automation_evaluate, automation_page_action (getData/setData/callMethod),
  automation_element_action (tap by selector), simulator_screenshot (pass `path`).
- Don't open the project in another window, don't import another project, don't upload/preview/publish.

## HARD RULES — production server
The mini-program talks to the PRODUCTION API. Owner allowed: **log in and look only**.
- NEVER trigger a write: no join / apply / signup / buy / pay / post / comment / like / follow / check-in / start a roam /
  create team / redeem coupon / delete / edit profile / settings changes. Don't tap primary action buttons that submit.
- To show a state that would need a write (e.g. roam session in progress, team joined, check-in done), render it
  WITHOUT the server: `automation_page_action setData` with data shaped exactly like the page's own JS sets it
  (read the page's .js to see the fields), or `automation_wx_api mock` of wx.request for that page only (restore after).
  Name such files `..__<state>__sim.jpg`.
- Opening sheets / pop-ups / tabs / filters that only read is fine (tap them or call the page's own open* method).

## What to capture
Source of routes: `/Users/fanning/chengyin-promo/chengyinhub-xcx/app.json`. Player pages only — SKIP `pages/merchant/**`,
`pages/coop/**`, `pages/topic/merchant*`, `pages/topic/pricing/**`. For each page capture: the normal state with real data,
then every distinct state/tab/pop-up the WXML has (wx:if branches: empty, loading skeleton, error, no-permission,
each tab, each role variant, each sheet/modal). Long pages: also capture scrolled positions (`__scroll1`, `__scroll2`)
so the whole page is covered. Find real ids for detail pages by reading list pages' data (getData) — e.g. club ids
from the club list, topic/activity ids from home/roam data.

**Order (commit + push after each batch):**
1. **Roam** (`pages/roam/index` — tabs 开始漫游 / 漫游护照 [already have roam__start.jpg, roam__passport.jpg], every
   passport tile + trip, the entry sheets, map screen, pace card, nearby banner, event overlay) and all of
   `subpackageRoam/*` (session, history, nearby, poi-detail, citystamp, my-teams, official-routes, official-route,
   citynode-code), plus the stamp album / badge wall / exploration goals / monthly recap pages reached from the passport.
2. **Clubs + 活动导演台**: `pages/club/*` — detail as visitor / member / admin / owner (find clubs where user 100096 has
   each role; if a role isn't available, render it with setData from the page's role fields, `__sim`), workbench,
   event-ops (this is the 活动导演台), members/customers, roles, join-requests, notify, governance, checkin-detail,
   badges, group-code, topic-detail, topic-story, settlement, enroll, apply, create, edit.
3. **My published content**: `subpackageA/pages/myproject` (every tab), `pages/activity/official-mine`,
   `official-inbox`, `official-organizer`, `pages/publish/*`, `pages/publishkit`, `pages/playkit`, published coupons.
4. **Tickets / wallet**: coupon-wallet, coupon-qr, coupon, signup, order, orderinfo, mycanyu, mycanyuinfo, topic tickets,
   invoices, points-history, tixianjilu, myinvite.
5. Everything else player-facing in `handoff/xcx-missing-1217.txt`, then pages whose existing `proto/refs/*.jpg` only show
   an error/empty state (get their normal state).

## Output
- Files: `proto/refs/xcx/<route-slug>__<state>[__sim].jpg`, route-slug = route with `/` → `-` minus `pages`/`index`
  (e.g. `subpackageRoam-session__normal.jpg`, `club-event-ops__normal.jpg`). Use `simulator_screenshot` with
  `optimize: true`.
- `proto/refs/xcx/INDEX.md`: one row per file — route, state, how it was reached (tap/selector/setData), and which
  prototype page id in `proto/pages/**` shows the same screen (grep `route:` in proto pages) or "none".
- Commit after each batch on this branch (`proto/xcx-shots`) and `git push -u origin proto/xcx-shots`.
- Finish with `handoff/LANE-XCX-SHOTS-REPORT.md`: counts per batch, pages that couldn't be reached and why.
