LANE G6-perf (Apple Design Award quality). Branch: parity/g6-perf. Doc: docs/parity-g6/perf.md.

SCOPE:
Performance and stability: cold-start path (defer non-critical work), scroll performance (lazy stacks, image downsampling and caching, no main-thread decoding), memory on long sessions (map and roam), no force unwraps or fatalError on player paths, Live Activity/Dynamic Island polish for an active route run (existing LiveActivityWidget target only). Add measurable checks where possible (XCTest metrics or unit tests) and record numbers.

Read docs/parity-g6/ADA-BAR.md on origin/parity/g1-briefs first (`git show origin/parity/g1-briefs:docs/parity-g6/ADA-BAR.md`); it is your quality bar. Base: branch from origin/parity/g1-integration. COMMON RULES as in the G2 lanes (`git show origin/parity/g1-briefs:docs/parity-g2/briefs/api-player.md`, the section after 'COMMON RULES'), except for the base branch. The lanes still running own App/PlayExperienceView*, App/PlayHUD*, App/PlayInPlayTools*, App/PlayKit* and App/Journey*: for issues in those files, record them under 'for owners' with the exact fix instead of editing. Write docs/parity-g6/<lane>.md: screen | issue | bar item | fix | commit. Push every 2-3 fixes. Do not stop until every screen in scope is audited and every issue is fixed or recorded. End with `STATUS: DONE|PARTIAL - ...`. Never merge.

