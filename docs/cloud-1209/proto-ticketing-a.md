# Lane proto-ticketing-a — clickable HTML prototype of the player app (owner 12-11)
Owner: "You need to create all the pages for the player-facing side; every element must be interactive and clickable, covering all possible states… All pages — including channels and ticketing — must be fully functional: design themes, templates, visitor experiences, free exploration, urban orienteering, channel messaging, animations."
Repos (both checked out): XXsocietyee/chein-app branch `proto/player-html` (folder `proto/`: framework, README contract, inventory.json, refs/) and XXsocietyee/chengyin master (`chengyinhub-xcx/` = the mini-program source of truth).
Read `proto/README.md` completely (contract + API), `proto/pages/core/roots.js` (reference implementation) and `proto/inventory.json` (states per route), and open the `proto/refs/*.jpg` for your routes.

## You own
- **Page ids:** activity-detail, checkout, checkout-success, participant-pick, pass-reveal, market
- **Scope:** /pages/activity/*, /subpackagePass/*, /subpackageMember/signup/*, /subpackageMember/market/*, /subpackageMember/mycanyu*, /pages/topic/pricing* if not done by topic-template. The purchase flow must work end to end: pick session/ticket type, quantity stepper updates the total, participants sheet, coupon picker, pay (busy → success/failed/paying), sold out, closed, waitlist.
- Also implement any other player page under your route prefixes that appears in `inventory.json` or `chein-app/docs/parity/page-map.csv` (give it a sensible id in your area).

## Rules
- Only add files under `proto/pages/ticketing-a/` and `proto/assets/ticketing-a/` (per-lane CSS via a <style> element injected from your own JS with `.ticketing-a-` prefixed classes). Do NOT edit proto.js / proto.css / index.html / data.js / pages/core — if the framework blocks you, work around it in your files and note it in the PR.
- Every element clickable, every state present (README §4–5). Link to other lanes' ids freely.
- `node --check` every JS file; run `python3 proto/build_manifest.py`; open index.html via `python3 -m http.server` if you can and click through every page and state; fix every console error.
- Branch `cloud/1211-proto-ticketing-a` from origin/proto/player-html; draft PR into `proto/player-html` listing each page id → route → states → what each element does. Never merge; never push to proto/player-html.
