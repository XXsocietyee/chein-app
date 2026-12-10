# Lane test-fix (cloud-1209, wave 5)
The lead ran the full `QuestifyAppUnitTests` suite on `parity/g11-integrated` (≈ e699ee35b + #246) on an iOS 27.2 simulator: 8310 tests, 157 failures (42 unexpected), ~95 distinct failing tests. Every failure message is in `docs/cloud-1209/test-failures-20261210.txt` on this branch (file:line + assertion). Most come from today's merge train (≈140 Cursor "align with the live mini-program" PRs), the cloud lanes, and two switches turned ON by default today (`NativeR2Flags.gameplayPieces`, `NativeR2Flags.mistV2` — roam host tests may now see Mist v2).

For EACH failing test decide, from code + git history (`git log -p` on the test and the code it exercises), which case applies, and act:
A. **Real regression** — the app now does something the test rightly forbids. Release/v1 gates are sacred: merchant center OFF (`PlayerLaunch.merchantCenterEnabled`), no purchase (`ReleaseCommerce.v1NoPurchase`), money writes off, password login off, merchant/role/write grants never widened by an entry intent, composition only admitting reviewed routes. Fix the CODE, not the test.
B. **Intended behaviour change** — a merged PR deliberately changed behaviour (mini-program parity, owner decision) and the test encodes the old behaviour. Update the test to the new behaviour, and cite the PR/commit in a comment.
C. **Test-environment issue** — e.g. the test assumes a default-off flag (mistV2 / gameplayPieces) — set the flag explicitly in the test's setUp/tearDown rather than changing app defaults.
Never delete a test or wrap it in XCTExpectFailure to make it pass. If unsure between A and B, treat it as A.
You cannot run Xcode: reason carefully, keep edits minimal, and make sure Swift compiles by construction.
Deliver: branch `cloud/1209-test-fix` from current `origin/parity/g11-integrated`, draft PR with a table: test → case A/B/C → what changed → evidence (commit/PR). Gates must pass. Never merge.
