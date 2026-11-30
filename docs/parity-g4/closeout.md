# G4-closeout: CL-01 and CL-02 close-out

Lane brief: `origin/parity/g1-briefs:docs/parity-g4/briefs/closeout.md`. Branch `parity/g4-closeout`, cut from `origin/ui/combined-r7` `f2dec317e`. Scope: `docs/release/completeness-next.md` §CL-01 (22 rows) and §CL-02 (16 rows). Mini-program and backend reference: XXsocietyee/chengyin `master` `fa8a9d00` and `feature/wave2-integrated-1130`.

## What was found

An earlier lane (`ui/cur-cl-01` / `ui/cur-cl-02`, merged into `3ac970ec2`) had already landed both acceptance tests: `Tests/CoreTests/OPTTriageClosureTests.swift` and `Tests/CoreTests/ConditionPackageClosureTests.swift`. It had also landed the CL-02.R evaluator rule (`tools/completeness_rollups.py`, with `Tests/ContractChecks/test_completeness_rollups_cl02r.py`), and all 38 matrix rows were already DONE. `completeness-next.md` and `completeness-missing.md` still listed every row as MISSING. This lane re-verified each row on the current tree, because `ui/combined-r7` has moved a long way since `3ac970ec2`.

- **The assertions still hold.** There is no Swift toolchain here, so I ported every source-text, route-constant and absence-grep assertion from the two XCTest files to Python. I also checked the Swift-only constant assertions by hand against their declarations: `PlatformPass` gift and library paths, the `JourneyLoopSource` `giftClaim` / `issueReferral` cases (money: true), `MiniProgramPageLink` reviewed pages, the `CheinDeepLink` landing key whitelist (`k`/`t`/`aid`/`tid`), `G6CapabilitySource.paths` / `hiddenPaths`, the `TopicPricingXcx` routes, `OrderLifecycleAction.refund`, and the `UnifiedOPT…` EXT-10 disposition `排除…`. All of them pass.
- **Drift: stale citations.** Every `Tests/CoreTests/OPTTriageClosureTests.swift:N` citation was off by about one line (a test was inserted above them). The evidence lines for EXT-02, -04, -05, -06 and -07 pointed at unrelated code (for example `App/PassMarketViews.swift:151`, which is now `var platformCodeEnabled`). All 38 rows now cite the current lines.
- **Drift: headline counts.** The refresh 5 headline in `completeness-matrix.md` said 1783 DONE / 518 IN-PROGRESS, but its own row-group table and the CSV say 1789 / 512. The CSV is the source of truth, so the matrix headline now says so.
- **Mini-program evidence.** `pages/publish/temp/r5-editor.js`, `utils/discover-store-card.js`, `pages/club/topic-detail/index.wxml` and `utils/location/bg-tracker.js` exist on both chengyin refs. The mini-program has no `api/cart` and no `储值` call site. `crowdfund` appears only in a docs file field name (`is_crowdfunding`), not in mini-program code. This agrees with the DROP rows.

## Rows

Test A = `Tests/CoreTests/OPTTriageClosureTests.swift`, B = `Tests/CoreTests/ConditionPackageClosureTests.swift`, P = `Tests/ContractChecks/test_g4_closeout_cl01_cl02.py` (new; it re-runs A and B's assertions and checks each row's citation line).

| row | package | kind | citing test (current line) | verdict | commit |
|---|---|---|---|---|---|
| `OWN-OPT-001` | CL-01 | ALREADY-DONE | A:71 | DONE (re-verified) | citations refreshed |
| `OWN-OPT-003` | CL-01 | ALREADY-DONE | A:88 | DONE | 〃 |
| `OWN-OPT-070` | CL-01 | ALREADY-DONE | A:96 | DONE | 〃 |
| `OWN-OPT-071` | CL-01 | ALREADY-DONE | A:112 | DONE | 〃 |
| `OWN-OPT-012` | CL-01 | ALREADY-DONE | A:123 | DONE | 〃 |
| `OWN-OPT-013` | CL-01 | ALREADY-DONE | A:130 | DONE | 〃 |
| `OWN-OPT-061` | CL-01 | ALREADY-DONE | A:139 | DONE | 〃 |
| `OWN-OPT-020` | CL-01 | ALREADY-DONE | A:149 | DONE | 〃 |
| `OWN-OPT-021` | CL-01 | ALREADY-DONE | A:155 | DONE | 〃 |
| `OWN-OPT-030` | CL-01 | ALREADY-DONE | A:164 | DONE | 〃 |
| `OWN-OPT-031` | CL-01 | ALREADY-DONE | A:174 | DONE | 〃 |
| `OWN-OPT-033` | CL-01 | ALREADY-DONE | A:196 | DONE | 〃 |
| `OWN-OPT-040` | CL-01 | ALREADY-DONE | A:206 | DONE | 〃 |
| `OWN-OPT-041` | CL-01 | ALREADY-DONE | A:218 | DONE | 〃 |
| `OWN-OPT-051` | CL-01 | ALREADY-DONE | A:228 | DONE | 〃 |
| `OWN-OPT-053` | CL-01 | ALREADY-DONE | A:238 | DONE | 〃 |
| `OWN-OPT-080` | CL-01 | ALREADY-DONE | A:248 | DONE | 〃 |
| `OWN-OPT-081` | CL-01 | ALREADY-DONE | A:255 | DONE | 〃 |
| `OWN-OPT-002` | CL-01 | DROP (absence) | A:265 | DONE | 〃 |
| `OWN-OPT-011` | CL-01 | DROP (absence; cart refusal list only) | A:273 | DONE | 〃 |
| `OWN-OPT-023` | CL-01 | DROP (absence) | A:301 | DONE | 〃 |
| `OWN-OPT-050` | CL-01 | DROP (absence, same as D-02) | A:310 | DONE | 〃 |
| `OWN-D-09` | CL-02 | citation | B:19 | DONE | 〃 |
| `OWN-EXT-01` | CL-02 | DROP (absence) | B:107 | DONE | 〃 |
| `OWN-EXT-02` | CL-02 | DROP (absence) | B:113 | DONE | 〃 (evidence lines fixed) |
| `OWN-EXT-03` | CL-02 | DROP (absence) | B:119 | DONE | 〃 |
| `OWN-EXT-04` | CL-02 | keep gift / drop crowdfunding | B:50 | DONE | 〃 (evidence lines fixed) |
| `OWN-EXT-05` | CL-02 | keep signed referral / no query attribution | B:67 | DONE | 〃 (evidence lines fixed) |
| `OWN-EXT-06` | CL-02 | keep pass library, pricing, revenue / drop derivative licensing | B:90 | DONE | 〃 (evidence lines fixed) |
| `OWN-EXT-07` | CL-02 | DROP via WP-10 `OWN-D-08.c` | `OwnerDecisionGuardTests.swift:251` | DONE | 〃 (evidence line fixed) |
| `OWN-EXT-08` | CL-02 | DROP (absence) | B:125 | DONE | 〃 |
| `OWN-EXT-09` | CL-02 | DROP (absence) | B:130 | DONE | 〃 |
| `OWN-EXT-11` | CL-02 | DROP (absence) | B:135 | DONE | 〃 |
| `OWN-22.1` | CL-02 / WP-R | roll-up | `tools/completeness_rollups.py`; P | DONE (9/9 children satisfied) | 〃 |
| `OWN-22.2` | CL-02 / WP-R | roll-up | 〃 | DONE (1/1) | 〃 |
| `OWN-十三` | CL-02 / WP-R | roll-up | 〃 | DONE (11/11) | 〃 |
| `OWN-十一` | CL-02 / WP-R | roll-up | 〃 | DONE (3/3) | 〃 |
| `OWN-十四` | CL-02 / WP-R | roll-up | 〃 | DONE (1/1) | 〃 |

Counts: 38 rows in scope. 38 DONE, 0 BLOCKED, 0 open.

## Evaluator re-run

- `python3 tools/completeness_rollups.py`: all 15 roll-up rows (including 22.1, 22.2, 十三, 十一, 十四 and their nested 十三-NN, 十六, 十七, 十八, 十一-16) are satisfied under CL-02.R. No row changed status.
- `python3 -m unittest Tests/ContractChecks/test_completeness_rollups_cl02r.py Tests/ContractChecks/test_g4_closeout_cl01_cl02.py`: 7 tests, OK. I checked that P fails when a citation line is wrong.
- `python3 tools/check_scaffold.py`: PASS.
- `python3 tools/current_ci.py check` already fails on the base commit `f2dec317e` ("Current source or test inventory changed without manifest audit"; known as `TESTFAIL-10`). That failure is not caused by this lane. I did not refresh the 10 MB shared manifest.
- Matrix counts (CSV, current tree): **1789 DONE, 512 IN-PROGRESS, 477 MISSING, 2778 total.** The open rows by group are POP 580, SMOKE 387, API 15, TPL 4 and PAGE 3. Of the 169 rows in the `completeness-missing.md` refresh 2 snapshot, 165 are DONE. Four are still IN-PROGRESS, all outside this lane: `PAGE-pages/club/payout-receiver/index`, `API-/api/club/personal-receiver/bind`, `PAGE-pages/play/index` and `API-/api/merchant/share-code`.

## Decisions used (proposed defaults)

Each of these comes from `docs/owner-handover/SUPPLEMENT.md` §Refresh 3 / `completeness-next.md` and is **PROPOSED**. The owner can override any of them. Only the rows that cite a decision change if it is overridden.

1. **CL-02.R:** a roll-up child in `IN-PROGRESS (production off …)` counts as satisfied. This closes 22.1, 22.2, 十三, 十一 and 十四 while host tip (十六-12) and the OTA code (十六-13) stay off in production.
2. **D-09:** native scope is the mini-program `app.json` minus WeChat-only features. Flutter is not built (EXT-10).
3. **DROP EXT-01** (role rooms and host transfer), **EXT-02** (offline map tiles), **EXT-03** (stored value and member card), **EXT-08** (embedded script engine), **EXT-09** (points expiry) and **EXT-11** (external API client, CRDT and crowd adjudication).
4. **EXT-04:** keep the single-buyer gift and drop crowdfunding. **EXT-05:** keep the signed referral token, with no multi-level distribution and no attribution read from a query parameter. **EXT-06:** keep the pass library, publisher pricing and the author revenue read, and drop derivative licensing. The workshop paid install stays in WP-05.
5. **EXT-07** closes with WP-10 `OWN-D-08.c`: no long-term NPC memory, no paid memory slot and no AI feature on by default.
6. **OPT-002 / 011 / 023 / 050 DROP:** the 509-lead review is backend and mini-program work. No cart writes (the mini-program has no `/api/cart`). Content-chain migration is backend work. No club dues.

## Owner decisions needed

None are blocking. The six proposed defaults above are the only decisions this lane relied on.

## Files changed

- `docs/release/completeness-matrix.csv` / `.md`: citations refreshed on the 38 rows, plus a G4 re-count note and column.
- `docs/release/completeness-next.md`: CL-01 and CL-02 rows marked DONE.
- `docs/release/completeness-missing.md`: a current-status block added above the refresh 2 snapshot.
- `Tests/ContractChecks/test_g4_closeout_cl01_cl02.py`: new.

STATUS: DONE - all 38 CL-01/CL-02 rows re-verified DONE on ui/combined-r7 f2dec317e; citations refreshed, Python mirror test added, honest counts 1789/512/477 (2778)
