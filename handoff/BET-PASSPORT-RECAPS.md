# Lane: passport 2.0 + recaps (bets 1 and 4) — HTML prototype

Read `/Users/fanning/chein-lanes/briefs/FIVE-BETS-COMMON.md` first. Branch `proto/bets-passport-recaps`.

## Bet 1 — fair stamp passport with seasonal scarce stamps
Extend the existing passport/stamp pages (find them in `proto/pages/**`, mini-program `pages/roam`/passport is the base;
also the onboarding stamp `onb-stamp`). Add:
- **Seasonal stamp sets** (e.g. 冬季·老城 12 stamps) with progress ring, set completion reward, hidden variant
  (隐藏款) shown as a silhouette until found; time-limited sets show the window.
- **How a stamp is earned:** at the station via GPS + scan code (free base stamp). **Merchant colour version** unlocked
  by any purchase at that merchant (到店核销) — show both states on the stamp detail.
- **Numbered physical pin/postcard** for completing a set, picked up at a partner merchant: claim flow with number
  (#123/500), pickup code, merchant address; sold-out state.
- **Stamp detail** (tall sheet): artwork, where/when earned, set it belongs to, merchant version, share (3:4 card).
- Fairness copy: "Base stamps are always free" (owner-approved principle; scalpers/paid stamps are the pain point).
References (open them): metro stamp books & queues https://news.bjd.com.cn/2024/08/16/10869143.shtml ;
Pikmin Bloom postcards tiers https://www.pikminwiki.com/Postcard ; Me+ achievement badges grid
https://mobbin.com/flows/f94f8095-915b-4e44-8f83-d04f5dd63f72 ; Imprint badges
https://mobbin.com/flows/42ee0e0a-4449-4de2-9845-e8396cd7605d ; Vestiaire badge progress
https://mobbin.com/flows/9469274e-ebb0-48f5-b897-991d77c09c40 ; Apple Fitness awards (system look for earned/unearned).

## Bet 4 — recaps
- **Per-game recap** right after finishing (full-screen cover, story-style pages, 15–30 s): route map trace, stations,
  stamps earned, photos, time/distance, "your city personality" line; export 9:16 and 3:4.
- **Weekly crew diary** ("本周城市日记"): auto album for a club or friend group: who went where, photos, fog %
  gained, new stamps.
- **Yearly 年报 / Year in Review**: story sequence like Spotify Wrapped: fog % per district, top stations, stamps,
  clubs, distance, firsts; share cards; replay.
References: Spotify Wrapped stories https://mobbin.com/flows/3a08d9f8-11f6-480b-8ea9-958f0fc65108 ; Letterboxd Year in
Review https://mobbin.com/flows/b548392f-baef-4382-acf3-3f9deb8d6cc3 ; Strava Year in Sport (web);
Pikmin Bloom weekly lookback https://www.pikminwiki.com/Pikmin_Bloom_interface ; Retro weekly recap
https://www.fastcompany.com/91462432/retro-photo-sharing-app .
No reward for sharing; sharing uses the system share sheet.

Report: `handoff/BET-PASSPORT-RECAPS-REPORT.md`. Port: 8851.
