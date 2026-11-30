LANE G4-closeout. Branch: parity/g4-closeout. Doc: docs/parity-g4/closeout.md.

SCOPE:
Implement packages CL-01 (OPT close-out: ALREADY-DONE citation tests and DROP absence checks, 22 rows) and CL-02 (condition packages EXT-01…09, EXT-11, D-09 and the WP-R roll-ups, 16 rows) exactly as specified in docs/release/completeness-next.md §CL-01/§CL-02. These are mostly tests plus the evaluator rule. Then re-run the completeness evaluator described in completeness-matrix.md 'Status rules' and refresh completeness-matrix.md / completeness-missing.md with the honest current counts.

Source of truth for this lane: the app's OWN launch plan, docs/release/launch-readiness.md, docs/release/completeness-next.md, docs/release/completeness-missing.md, docs/owner-handover/SUPPLEMENT.md and docs/release/receipts/*, on origin/ui/combined-r7. Owner 2026-11-30: "The app also clearly outlines its launch plan. Don't wait for me; just start working according to the documentation." Where a package depends on a PROPOSED owner decision (SUPPLEMENT.md §Refresh 3 / completeness-next.md), implement the PROPOSED default. Record each decision you relied on in your doc under "Decisions used (proposed defaults)", so the owner can override it later.

The mini-program/backend source of truth is the XXsocietyee/chengyin checkout (master; check feature/wave2-integrated-1130 for newer behaviour).

COMMON RULES: identical to the G2 lanes. Read them with `git show origin/parity/g1-briefs:docs/parity-g2/briefs/api-player.md` (the section starting "COMMON RULES") and follow them, with your own branch/doc names substituted. Summary: work only on your branch from origin/ui/combined-r7; never merge or push elsewhere; PUBLIC repo (no secrets, IPs or real data); gates that are off stay off; no new pages without an MP counterpart; do not edit the G1 game-view files (App/Play*, PlayKit*, Roam*, Template*, Journey*, Team*, GrowthCenter*, ObjectCard*); Chinese commits with a type prefix; push every 2–3 fixes; close each matrix row the way completeness-matrix.md "Status rules" requires (land the change plus a test that cites the row id). Finish with a doc whose last line is `STATUS: DONE|PARTIAL - …`. Do not stop early: work until every row in your scope is closed or has a concrete BLOCKED reason.

Start: `git fetch origin ui/combined-r7 && git switch -c parity/g4-closeout origin/ui/combined-r7`.
