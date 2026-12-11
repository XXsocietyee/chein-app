# Lane proto-channel — clickable HTML prototype of the player app (owner 12-11)
Owner: "You need to create all the pages for the player-facing side; every element must be interactive and clickable, covering all possible states… All pages — including channels and ticketing — must be fully functional: design themes, templates, visitor experiences, free exploration, urban orienteering, channel messaging, animations."
Repos (both checked out): XXsocietyee/chein-app branch `proto/player-html` (folder `proto/`: framework, README contract, inventory.json, refs/) and XXsocietyee/chengyin master (`chengyinhub-xcx/` = the mini-program source of truth).
Read `proto/README.md` completely (contract + API), `proto/pages/core/roots.js` (reference implementation) and `proto/inventory.json` (states per route), and open the `proto/refs/*.jpg` for your routes.

## You own
- **Page ids:** channel-chat, channel-create, channel-info, im-list, im-chat, post-detail, post-compose, friend-profile
- **Scope:** /subpackageB/pages/* (IM), square post detail/compose, plus the app-only Channel. Messaging must WORK: typing + send appends a bubble with a send animation, a scripted reply arrives after ~1s with typing dots, long-press a bubble → context menu (copy/reply/recall/report), image/voice/location attachments via an action sheet, unread badges clear when opened, channel info (members, mute toggle, pinned notice, leave). Post compose: text, add images, topic tag, visibility, publish → appears in feed.
- Also implement any other player page under your route prefixes that appears in `inventory.json` or `chein-app/docs/parity/page-map.csv` (give it a sensible id in your area).

## Rules
- Only add files under `proto/pages/channel/` and `proto/assets/channel/` (per-lane CSS via a <style> element injected from your own JS with `.channel-` prefixed classes). Do NOT edit proto.js / proto.css / index.html / data.js / pages/core — if the framework blocks you, work around it in your files and note it in the PR.
- Every element clickable, every state present (README §4–5). Link to other lanes' ids freely.
- `node --check` every JS file; run `python3 proto/build_manifest.py`; open index.html via `python3 -m http.server` if you can and click through every page and state; fix every console error.
- Branch `cloud/1211-proto-channel` from origin/proto/player-html; draft PR into `proto/player-html` listing each page id → route → states → what each element does. Never merge; never push to proto/player-html.
