LANE G10-polish. Branch: parity/g10-polish, from origin/parity/g1-integration. Doc: docs/parity-g10/polish.md.

Screenshot round 2 (contact sheets docs/parity-g10/shots-r2/ on origin/parity/g1-briefs) looks right: the four route looks now differ, paragraphs flow, and the games render. Fix these remaining visual defects:
1. Story reader (shots 06-09, every look): the floating dock (地图 / 线索册 / 提示) overlaps the footer. It covers the caption 「完成当前站点后，继续阅读后面的故事」 and half of the 「回到路线」 button. Reserve the dock's height (safeAreaInset(edge: .bottom) or equivalent) so nothing scrolls under it at the end of the content, at every Dynamic Type size. Compare with the MP story page's bottom padding.
2. Finish report (shot 18, dark): the bottom 「结算」 button is dark blue on near-black, which fails WCAG AA contrast. Use the same primary button style as the settle page (shot 17) or the MP's colours.
3. Grep the Release code paths for any user-visible string containing "FIXTURE". It must only ever come from DEBUG fixture data, never from production views.
Keep the changes small and native (docs/parity-g6/ADA-BAR.md). Refresh and check the CI ledger before pushing. STATUS at the end. Never merge.
