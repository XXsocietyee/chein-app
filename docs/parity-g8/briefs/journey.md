LANE G8-journey (MP vs app comparison). Branch: parity/g8-journey. Doc: docs/parity-g8/journey.md.

SCOPE:
Template/topic detail and preview, 出发前, the settle/finish and report pages, seats, team detail/join, roam (all pages), collect (growth, leaderboard, badges incl. enamel/3D, stamps, object cards, tools pages, pass reveal). App files: App/Template*, App/Journey*, App/Team*, App/Roam*, GrowthCenter*, ObjectCard*, Badge*, Stamp*.

Owner, 2026-12-01: "Are you sure you want them to be exactly the same? A comparison is needed." The target is NOT pixel-identical: the same content, copy, order, rules, flows, states, theme looks and colours as the mini-program, built natively on iOS (docs/parity-g6/ADA-BAR.md). This lane produces the evidence that this holds, screen by screen, and fixes what does not.

Base: branch from origin/parity/g1-integration (all earlier lanes are merged there). MP truth: XXsocietyee/chengyin origin/feature/wave2-integrated-1130 (the newest; fall back to master). For EVERY screen in scope:
1. MP side: read the .wxml/.wxss/.js and list, in order, every visible element: sections, titles, Chinese copy (verbatim), buttons, icons, states (loading/empty/error/locked/done/offline), colours and fonts per route look (STARDUST/PAPER/SURVIVAL/CYBER: read pages/play/look-tokens.wxss, play-look.js and theme-look.js), spacing hierarchy, and motion.
2. App side: the same list from the SwiftUI view (file:line).
3. Compare row by row and give each difference a verdict: SAME, NATIVE-EQUIVALENT (an intended iOS-native rendering of the same thing; name the native control and why it is better on iOS), or FIX (content, copy, order, state, colour, rule or flow differs).
4. Fix every FIX row in the app (Chinese copy verbatim; colours and fonts from the same look tokens; no new pages).
Write docs/parity-g8/<lane>.md as one section per screen with a 3-column comparison table | MP | App | verdict |, plus a summary table (screens, SAME, NATIVE-EQUIVALENT, FIX fixed, FIX blocked). End with `STATUS: DONE|PARTIAL - …`.
COMMON RULES as in the G2 lanes (`git show origin/parity/g1-briefs:docs/parity-g2/briefs/api-player.md`, the section after 'COMMON RULES'), except for the base branch. Do not edit files another G8 lane owns (see scope). Push every 2-3 fixes. Do not stop until every screen in scope is compared. Never merge.
