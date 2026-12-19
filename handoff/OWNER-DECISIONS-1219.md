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
