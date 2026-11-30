LAUNCH LANE G2-api-player. Branch: parity/g2-api-player. Doc: docs/parity-g2/api-player.md.

YOUR SCOPE:
API contract verification and fixes for the PLAYER side. Take every API call in the app's Core/ and App/ clients for: auth/login (WeChat, Apple, SMS, token refresh, logout, account deletion), user info and profile (/api/userInfo, role), home feed and discovery, search, activity list/detail/registration/quote/order, tickets and QR, orders, refunds, invoices, coupons, points, membership/passes (market/*), messages/IM, square, likes/favorites, invites, reports and appeals, and upload. Compare each one with the backend controller and the MP call: method, path, query/body names and types, required fields, the response fields used, error codes and messages, and pagination. Then find MP API calls in these areas that the app never makes. Fix the mismatches in the app.

COMMON RULES (apply to every G2 launch lane)

Goal (owner, 2026-11-30): the native iOS app is launching soon. Apart from the game-page UI, which the nine G1 lanes on branches parity/g1-* are handling, many parts of the app are unverified or unfinished compared with the WeChat mini-program. Verify and complete your scope so that every feature works exactly like the mini-program, in native SwiftUI style.

Repos (both are already checked out in this session):
- APP: XXsocietyee/chein-app. SwiftUI and Swift Package. The integration branch is `ui/combined-r7`; do not use `main`, which is 7,000 commits behind. Read README.md, docs/release/completeness-missing.md, docs/release/completeness-matrix.md, docs/release/LAUNCH-STATUS.md, docs/release/launch-readiness.md, and docs/mp-gap/*. These docs may be stale, so re-verify every row against the current tree before trusting it.
- MINI-PROGRAM and BACKEND, the source of truth: XXsocietyee/chengyin `master`. The mini-program is in chengyinhub-xcx/. The backend controllers (the real API contract) are in chengyinhub-admin/src/main/java/**/controller/api/, with services and mappers in chengyinhub-system/.

Method:
1. Verify. For every feature, page and API in YOUR SCOPE, trace the MP flow end to end: the page, its API call with method, path, params and body, the response fields it reads, and its states (loading/empty/error/locked/success/offline). Then trace the app's flow the same way. Check them against the backend controller. Think about real-phone behaviour: going to the background and back (scenePhase), stale drafts, double taps and double submits, retries after a network failure, logging out and in, and switching accounts. Write docs/parity-g2/api-player.md with a table: item | MP evidence (file:line) | app evidence (file:line) | backend evidence | verdict (OK / BUG / MISSING / PARTIAL / GATED-owner / BLOCKED-backend) | fix commit.
2. Fix. Fix every BUG, MISSING and PARTIAL row you can, most user-visible and launch-critical first. Match MP behaviour and the backend contract exactly: same endpoints, params, field names, validation rules, limits and Chinese copy (MP strings verbatim, added through the app's existing localization mechanism, with English translations kept or added). Use the app's existing DesignSystem/Theme components and its native patterns.
3. Keep it compiling. There is no Swift toolchain here, so be conservative: read the declarations of the types you use, match the existing initialisers exactly, and register new files the way recent commits did (for example `python3 tools/generate_project.py`). Run `python3 tools/check_scaffold.py` and the python contract checks under tools/ that relate to your files, and fix what fails. Add or update unit tests (Tests/CoreTests, Tests/AppUnitTests) for the fixed logic.
4. Commit in small steps with Chinese messages and a type prefix (feat/fix/test/docs). Push to your branch after every 2–3 fixes.

Hard limits:
- Work only on branch `parity/g2-api-player`, created from `origin/ui/combined-r7`. Never push to main, ui/combined-r7, mp/*, or parity/g1-*. Do not merge anything. If gh or the GitHub tools are available, open a DRAFT PR into ui/combined-r7 titled `[G2-api-player] …`.
- Do not edit game-page files owned by the G1 lanes: App/Play*, App/PlayKit*, App/Roam*, App/Template*, App/Journey*, App/Team*, App/GrowthCenter*, App/ObjectCard*, Badge*, Stamp* views. If you find a bug there, record it in your doc under "for G1" and leave it.
- Do not add pages or screens that have no MP counterpart. Building a missing page that mirrors an existing MP page is allowed; mark it MISSING-PAGE in your doc.
- The app repo is PUBLIC. Never commit secrets, keys, tokens, map keys, IP addresses or real user data. Do not turn on production capability gates, payments, withdrawals or live writes that are off by default. You may fix the code behind a gate, but record the gate flip as GATED-owner for the owner. Do not change signing, bundle IDs, App Store Connect settings or production backend URLs. Never call production servers.
- Keep edits to shared files (AppRouter, AppSession, AppCompositionRoot, localization catalogs, project.pbxproj) minimal and additive.
- Do not delete tests. Do not weaken fail-closed checks to make tests pass.
- Finish within this session. At the end, update docs/parity-g2/api-player.md with counts per verdict, the list of owner decisions needed, and a last line `STATUS: DONE|PARTIAL - <one-line summary>`, then commit and push.

Start: `git fetch origin ui/combined-r7 && git switch -c parity/g2-api-player origin/ui/combined-r7`.
