# Lane: scan-to-collectible AR stations (bet 2) — HTML prototype

Read `/Users/fanning/chein-lanes/briefs/FIVE-BETS-COMMON.md` first. Branch `proto/bets-scan-collectible`, based on
`origin/proto/ar-3d-import` (which already has the creator AR settings, 3D import how-to and player AR reveal pages —
read `handoff/PROTO-AR-3D-IMPORT-REPORT.md` there). Owner rule: AR is app-only and app-first (better than the
mini-program is fine). Native AR is being built on branch `cursor/ar-creator`; keep the HTML consistent with its
decisions: USDZ app format (GLB converted), in-app Object Capture on LiDAR iPhones, warn at 100k faces / 2048 px,
block at 300k / 4096 px / 50 MB, no AI image-to-3D models in v1.

Add:
- **Merchant flow: "Make your signature item a collectible"**: intro → scan with Object Capture (or import) → name,
  story line, rarity (common / limited window / hidden variant), where it can be found (this shop only) → preview in
  AR → submit for review → live. Merchant dashboard row: finds this week, collectors.
- **Player find flow**: at the shop, reveal in AR (Apple Store "Placing an object" pattern), collect → added to "My
  city collection" (grid with silhouettes for not-yet-found, filters by district) → item detail with the real place,
  merchant, date found.
- **Reveal clip export**: after collecting, an auto-made 9:16 clip storyboard (camera move, model appears, stamp
  overlay, city + shop name) and a 3:4 card; share sheet (all regions). No reward for sharing.
References: Apple Store placing an object https://mobbin.com/flows/31620620-6440-4eec-9e3f-bef7655257c3 ; IKEA view in
room https://mobbin.com/flows/d11e87bc-df4f-45d5-9dd9-31ae313542d5 ; Best Buy item chips
https://mobbin.com/flows/78314d65-b432-45df-a988-a3eeb0f39236 ; IKEA scanning flow (intro → capture → processing →
error) https://mobbin.com/flows/f6698e22-1ee6-4c36-a0a0-84df71c0c3bc ; CapWords sticker result
https://mobbin.com/flows/64d167d2-7622-4104-838d-e0fdb471fe96 ; Karen X. Cheng #3DReveal (reveal edit style).

Report: `handoff/BET-SCAN-COLLECTIBLE-REPORT.md`. Port: 8853.
