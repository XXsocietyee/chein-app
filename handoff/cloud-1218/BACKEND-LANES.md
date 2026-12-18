# Cloud backend lanes 12-18 — per-lane scope

Read `BACKEND-COMMON.md` first. Prototype pages live on chein-app branches; fetch them with
`git fetch origin '+refs/heads/proto/*:refs/remotes/origin/proto/*'` and read with `git show`.

## be-passport (bet ① passport 2.0 + bet ④ recaps) — branch prefix `feature/passport-` / `feature/recap-`
Prototype: `origin/proto/bets-passport-recaps` → `proto/pages/bets-passport/*`, `handoff/BET-PASSPORT-RECAPS-REPORT.md`.
- Seasonal stamp sets: set definition (window, region/city, stamps, hidden variants with reveal rule, completion
  reward), progress per member. Extend `roam_stamp` / badge tables where possible.
- Earn: base stamp free via arrival (server arrival check) + station code scan; one stamp per member per station
  (unique key); merchant colour version unlocked by a completed verification (核销) at that merchant.
- Set reward: numbered physical pin/postcard claims (#n/limit, atomic counter, sold-out), pickup code, merchant pickup
  verification, expiry.
- Recaps: per-game recap data (route trace summary without raw track, stations, stamps, time/distance, photos refs),
  weekly crew diary (club/friend group), yearly review aggregates; computed by a Quartz job into a recap table;
  share-image metadata only (images rendered client-side).

## be-clubs (bet ③ club loop) — branch prefix `feature/club-loop-`
Prototype: `origin/proto/bets-clubs-creators` → `proto/pages/zz-bets-clubs/{event,legend,pickup}.js`, report.
- Event RSVP (going / interested / can't) on existing club events (`club_event_*` / `official_event*`), public invite
  landing payload for a shared link (no login: cover, club, time, place, count + up to 8 avatars), post-event photo
  wall (moderated via existing audit queue).
- Club calendar: subscribable feed (ICS endpoint with an unguessable per-user token, revocable) + JSON list.
- Meetup check-in within radius at event time → "attended in person" stamp + leader medal levels.
- Local Legend / 常客: per station and per merchant, most visits in a rolling 90 days (from `member_visited_poi` /
  arrival records), nightly job + read endpoint; merchant can attach a perk.
- Pick-up teams: open teams of 2–4 for a game, join/leave, dissolve after the game, verified-identity flag; reuse
  `play_team*`.

## be-creators (bet ⑤ mini-templates + fork) — branch prefix `feature/mini-template-`
Prototype: `origin/proto/bets-clubs-creators` → `proto/pages/zz-bets-clubs/{mini-template,walk-record,creator}.js`.
- Mini template = 3–5 stops (question / photo task / scan) published through the EXISTING topic/template publish +
  review chain and `cms_topic_content_revision` (no parallel publisher). Validation in the existing validators.
- Walk-to-record: accept a simplified walk polyline (server-side simplification, no raw high-frequency track stored
  beyond the draft) and stops along it → draft.
- Fork: "use this template" copies a published revision into a new draft with `forked_from_revision_id`; credit chain;
  "running in N cities" counter.
- Creator page stats: templates, plays, completions, cities, forks.

## be-collectibles (bet ② scan-to-collectible) — branch prefix `feature/collectible-`
Prototype: `origin/proto/bets-scan-collectible` → `proto/pages/scan-collectible/*`, report; native decisions on
`origin/cursor/ar-creator` (`handoff/CURSOR-AR-CREATOR.md`).
- Merchant collectible item: name, story, rarity (common / limited window / hidden variant), merchant + location
  (this shop only), 3D asset (USDZ primary, GLB accepted; ≤ 50 MB; thumbnail image), status draft → review → live.
- Upload through the existing OSS upload channel and media review (`audit_task`, `MediaReviewController`); the
  thumbnail goes through image moderation.
- Player find + collect at the shop (server arrival check or shop code), one per member per item, "my collection"
  list with silhouettes, item detail; merchant dashboard counts (finds this week, collectors).
- Also confirm the existing station-reveal fields (`advanced.scan.arMode`, `modelUrl`) accept USDZ; propose the
  smallest change if not.

## be-platform (B06 analytics + L09 diagnostics endpoint) — branch prefix `feature/platform-`
- `biz_event_log`: add platform, app_version, region, revision_no, entry_channel, is_test_account (migration); test
  and internal accounts flagged and excluded from metrics views.
- SQL views for: real start, completion, second signup, second completion, refunds; mature cohorts at 7/28/56 days
  (only cohorts whose window has elapsed). Document formulas in `docs/questify-2026/METRICS.md`.
- `POST /api/app/diagnostics` for iOS MetricKit payloads (crash/hang diagnostics JSON, size-limited, rate-limited,
  stored with retention via the existing data-retention task); contract in `docs/api/diagnostics.md`
  (the iOS lane `crit/ci-baseline` keeps its client behind a flag until this exists).
