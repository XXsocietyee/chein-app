# Cloud lane: merge all new prototype pages into the main HTML prototype, clearly marked

Owner (2026-12-18): "Incorporate all the new features and pages into the existing HTML files and mark them clearly so
I can make the necessary updates."

Repo `XXsocietyee/chein-app`. Create branch `proto/integrated-1218` from `origin/proto/popups-tall` (the newest main
prototype with the A–F pop-up rules). Change only `proto/` and `handoff/`. Push after every merge.

1. Merge, in order, resolving conflicts (usual conflict files: `proto/pages/core/00-review-status.js`,
   `proto/i18n.js` (one line `window.__EN={...};` — merge keys, keep valid JS), `proto/manifest.js` (regenerate with
   `build_manifest.py`)):
   - `origin/proto/ar-3d-import`
   - `origin/proto/bets-passport-recaps`
   - `origin/proto/bets-scan-collectible`
   - `origin/proto/bets-clubs-creators` (it may get one more commit today; re-fetch and re-merge at the end)
   Also check `git branch -r | grep proto/` for other unmerged prototype branches from 12-17/12-18 and list them in
   the report (merge only those whose report says "pending owner review"; don't merge abandoned ones).
2. Marking (the owner must see at a glance what is new):
   - Every new page keeps `{kind:'new',status:'pending'}` in the review registry; add a `bet` field
     (`passport`, `recaps`, `collectible`, `clubs`, `creators`, `ar`, `popups`) and a one-line `why` (which approved
     feature it serves and whether it replaces/extends a mini-program page or is app-only).
   - In the left list, add a filter chip "新增 · 待审 (N)" and group new pages under their feature.
   - Add an index page `whats-new-1218` (first in the list) with a table: page, feature, why, replaces/extends which
     existing page, review link (`#/<id>?state=..`), and the open owner questions copied from each lane report.
   - On each new page show a small top banner "新 · <feature> · 待审" visible in review mode only (not in `?phone`
     clean screenshots unless `&review=1`).
3. Wire entry points: new pages must be reachable from the existing pages where they would live (passport from the
   roam/passport page, collection from profile, club event from club detail, mini-template from the publish entry,
   creator page from profile). Mark each added entry point with a dashed outline in review mode.
4. Checks: `node -e` vm.Script on every edited JS; if a headless browser is available (npx playwright), load
   `proto/index.html?phone` at 402x874 and open every new page + state in zh and en; else say so.
5. Report `handoff/PROTO-INTEGRATED-1218-REPORT.md` with the review URL list; open a draft PR
   `proto/integrated-1218` → `swift/cheinui-only` titled "Prototype: integrate 12-18 features (marked new/pending)".
