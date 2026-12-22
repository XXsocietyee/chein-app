# Parity harness (12-20)

Side-by-side check of every native page against the approved HTML prototype (UI-STANDARD-1220 §6 "Still" gate).

- `handoff/parity-ref-1220/all/<page-id>.jpg` — every prototype page (246, normal state), rendered at 402×874 from
  proto/integrated-1218 (+1219 forms). `index.json` lists page ids, titles and all 2,178 states.
- `render-refs.js <outdir> [ids]` — re-render references (Node + playwright-core + chromium headless shell; prototype
  served on http://127.0.0.1:8870). Run outside a sandbox that blocks Chrome.
- `parity-shoot.sh <outdir> <id[:state]>...` — launches CheinHost (`--page <id> --state <state>`) on the review
  simulator and screenshots each page after it settles. Edit `U=` for your simulator.
- `compose.js <refdir> <nativedir> <outdir>` — one image per page: reference left, native right.

Native pages missing entirely (prototype ids with no CheinUI page, 12-20): whats-new-1218 popup-rules passport-sets
stamp-set stamp-earn set-reward game-recap crew-diary club-live-board design-direction age-gate minor-mode
guardian-auth sc-merchant-home sc-make sc-find sc-collection sc-item official-inbox official-mine official-organizer
station-reveal ar-reveal publishkit club-event club-calendar meetup-checkin pickup-teams flow-map orient-world.
