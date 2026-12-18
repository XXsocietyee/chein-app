# Cloud lane: compliance policy drafts (docs only)

Repo `XXsocietyee/chein-app`, branch `docs/compliance-1218` from `origin/swift/cheinui-only`; write only under
`docs/compliance/`. These are drafts for the owner and counsel — mark every legal conclusion "需律师确认". Chinese
first, English second in each file. Sources: cite primary URLs (CAC, MIIT, Apple, FTC, court documents).

1. `LOCATION-PRIVACY.md` (K03): what location data is collected (arrival fixes, roam fog cells geohash7, presence,
   team trail), purpose, separate consent texts (CN PIPL 行踪轨迹 sensitive; US precise geolocation), retention table
   (raw fixes, fog cells, arrival records, presence 5 min), deletion paths, no sale/sharing, sensitive-place blocklist,
   no-location mode (QR / text), under-14 / under-13 rules.
2. `STATION-PLACEMENT.md` (K06): rules modelled on the Pokémon GO nuisance settlement (N.D. Cal. 2019): ≥40 m from
   single-family homes, park hours, no private land, complaint channel with 95% resolved in 15 days, group-size
   warning, review checklist for creators; insurance types to quote.
3. `OFFLINE-EVENTS.md` (K07): 1,000+ participant permit (大型群众性活动安全管理条例, 20 days ahead), safety plan
   template, weather cancellation, refund terms, leader duties, Civil Code arts 1198/506 notes; US equivalents.
4. `APPLE-CN-COMPLIANCE.md` (K01): step list for ICP number, App Store Connect AIGC declaration (answer "no AI in CN
   v1"), Security Assessment on the national platform; deadline 2027-01-31; what evidence to upload.
5. `AIGC-FILING.md` (K08): filing (备案) vs registration (登记) for an app calling a filed model (DeepSeek, DashScope),
   provider authorisation letter, labelling under GB 45438-2025, what the app must display.
Open a draft PR to `swift/cheinui-only`.
