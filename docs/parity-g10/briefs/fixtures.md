LANE G10-fixtures. Branch: parity/g10-fixtures, from origin/parity/g1-integration. Doc: docs/parity-g10/fixtures.md.

The first screenshot run (contact sheets: docs/parity-g10/shots-r1/ on origin/parity/g1-briefs) rendered several screens wrongly because of the fixtures, not the product:
- 11-16 games (qa, sort, hangman, compass, photo check, scratch) show "当前任务已不可用 / 暂时无法确认" instead of the game. Give each one a complete synthetic kit payload that the real kit view accepts (read the kit's decoder and the MP kit component for the field set) so the actual game UI renders in its first interactive state, plus one result state for qa.
- 03 play map + HUD and 05 station half-sheet show the team rally screen instead. Make 03 show the play map with the HUD, and 05 show an opened station half-sheet with a story block, task and arrival state.
- 04 HUD: no "FIXTURE" debug text in the screenshot.
- 02 route detail: use Chinese sample place names like the rest (synthetic, no real data).
Then run the whole shot list through the same UI-test harness locally in your head: check each fixture against the declarations it uses. Keep it compiling and keep fixtures excluded from Release as the repo already does. Run the CI ledger refresh/check as in docs/parity-g3/ci.md before pushing. STATUS at the end. Never merge.
