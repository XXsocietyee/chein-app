# Owner decisions 2026-12-19 (binding)

1. Activity detail, team events, official events and ¥0 activity sign-up are live in v1 (remove the "暂时无法…" unavailable gate outside previews).
2. Free-explore play is live in v1 for tickets already held (bought in the mini-program); no buy button in the app.
3. Merchant back-office stays in the mini-program for v1; 成为商家 opens an intro that links to the mini-program. The club director's merchant invitation stays in the app.
4. Orders are read-only in the app, plus 申请退款 under the 24-hour rule.
5. 提现 shows amounts and the counterpart's WeChat contact (payment model 09-15); no money moves in the app.
6. Story narration and voice audio are allowed as media the user starts; never autoplay. UI sounds stay banned (haptics only).
7. Keep monthly recap and impact month; hide anniversary.
8. Hide video bounty.
9. A wrong answer never passes; a prediction timeout is void with no reward.
10. Nearby games: map only.
11. Minors: keep the guardian authorisation flow (owner v4); unknown age is not adult.
12. **Appearance is fixed by role, not the system: player side always dark, merchant side always light.** Remove any in-app appearance switch. (Overrides NATIVE-RULES R7's "follow system appearance".)
13. Empty check-in topics 990052–990056 on production are the owner's/backend's to hide; QA tests TEST only.
14. Add test accounts: a clean player, a second player and the club owner (9003).
15. Enable community reads for the TEST environment now.
16. Publishing in the app: players publish posts; clubs publish topics and templates; **game import and AR model import are required**.

## Round 2 (owner "按推荐", 12-19) — conflicts found in the full document vault (plan §9.14 Q17–Q36)
17. Theme World in v1: only the near-term items V01–V05; World Home / Journal / Chronicle later.
18. Topics with stations the app cannot complete yet are hidden until those task types work.
19. D20 natural 20 / natural 1 auto success/fail is ON by default (10-26 decision).
20. Add a simple user-started audio player for node narration/voice.
21. Keep the play backpack (built 10-04).
22. Minors: under 14 blocked; 14–17 through the guardian authorisation flow; unknown age is not adult.
23. 提现 shows the counterpart's WeChat contact (decision #5), not the platform support WeChat.
24. Load failures show a native error state with retry (no 2-second auto-return).
25. Keep follow lists.
26. Refund window follows each ticket type as in the mini-program; update the legal page to match (replaces "flat 24 h" in #4).
27. Roam check-in feedback is a toast only (0917 no-failure rule).
28. Media: publish first, then review (10-27).
29. Merge the collection pages into one.
30. Club admins may redeem tickets; roster personal data is owner-only.
31. The live 导演台 (director desk) is in v1.
32. Orienteering uses the in-game map (12-17).
33. Ship the stranger-DM gate (App Review 1.2).
34. Shop NPC chat is not in v1.
35. Player withdrawal: display only, no money moves (as #5).
36. The app-ref AR玩法模板 doc is void; ignore it.

## Round 3 (owner 12-19, on the 施工-doc questions 1–23)
37. Game screen is a full-screen cover with Close on the leading edge, returning to 票夹 (Q1).
38. Release sign-up notice URL comes from the owner; self-play stays off in Release until then (Q2).
39. **Every game a player bought in the mini-program must be playable in the app.** No "play in the mini-program" fallback: the app must support all node task types those games use (Q3; supersedes the hide-topics part of #18 for owned tickets — hiding still applies to selling new ones until supported).
40. Refunds: the app shows the server's refundInfo (three tiers: full > 24 h before, 50 % within 24 h, none after start); legal text updated to match (Q4).
41. 提现 shows the organiser's / merchant's WeChat, never the platform's; no withdraw entry for players without a counterpart (Q5).
42. Age: keep the under-18 block until the legal text is updated to #22's bands (Q6).
43. Club admins may redeem tickets, with an audit record naming the admin (Q7).
44. Merchant invitations: backend adds the 5 states + 72 h expiry; withdrawn invitations are kept as WITHDRAWN (Q8).
45. Team/member location: separate opt-in, off by default, visible to team + host, deleted at session end (Q9).
46. **DM rules need a full backend implementation** (mutual follows, club mates, team mates, existing chats free; others one text-only request; minors club mates only) (Q10).
47. **Group chat extras are in v1 with full backend support: edit, recall, pin, search, slow mode** (Q11).
48. Publish-then-review: author sees the post at once, others after machine review passes (Q12).
49. Topics are published by club owners and admins only (Q13).
50. **Game import supports both linking external games and uploading packages; support as many external game types as feasible** (Q14).
51. **AR: support as many model formats and AR/external game types as feasible** (USDZ, GLB/glTF and more, converted server-side where needed), app limits 50 MB / 300k faces (Q15).
52. Season stamps stay Debug-only; v1 passport from existing data (Q16).
53. Nearby games = team recruiting on the map (Q17).
54. Merchant "make a collectible" stays in the mini-program for v1 (Q18).
55. Widgets: passport, % of city lit (fog cells), next event; remove the in-app widget-copy page (Q19).
56. Share links: chengyinhub.com for China; /app/*, /e, /t, /j; no share rewards; web RSVP off in v1; recaps and stamps private unless opted in (Q20).
57. Remove the background-music toggle; narration never auto-plays (Q21).
58. Do not start the weekly crew diary (Q22).
59. Recount the sitemap without creators; close the ~40 stale PRs #305–#434 on old bases (Q23).

## Round 4 (owner 12-19)
60. **City Monopoly (城市大富翁) is in scope with a real backend** (ownership, rent, 声望, seasons, sets, defence, buyout offers, deeds), following the 12-04 economy decisions in handoff/CITY-MONOPOLY-PLAN-1204.md §2. It is a separate game from 迷雾 (fog) — never mixed on one map.
