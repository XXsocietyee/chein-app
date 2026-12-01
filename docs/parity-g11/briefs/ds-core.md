LANE G11-ds-core. Branch: parity/g11-ds, from origin/parity/g1-integration. Doc: docs/parity-g11/ds-core.md.

Build the ONE design system in docs/design-ref/DESIGN-SYSTEM.md (on origin/parity/g1-briefs) into App/DesignSystem, reusing and consolidating what already exists there (CYButton, cySheet, CYThemeLook etc.); do not create a parallel kit.
Order, because other lanes will build on you:
1. FIRST (push within your first 45 minutes): the public API. Player/merchant scheme roots (player forced dark); colour, type and spacing tokens; CYButton with exactly 3 sizes (L/M/S) and 4 kinds; CYGlassIconButton; CYCard; CYRow; CYSectionHeader; CYChip/segmented; CYSheet (detents, grab bar, title + ✕, pinned footer buttons; per-look surfaces incl. STARDUST transparent jelly glass); CYModal; CYEmptyState (owner illustration style); CYSkeleton; CYToast; the look-token environment scoped to theme play only. Commit with the message `feat(ds): G11 设计系统 API v1` so other lanes can find it.
2. Then make the existing shared components use it, delete duplicate button/sheet styles, and switch the player root to forced dark and the merchant root to forced light.
3. Extend tools/check_design_lint.py as §5 says, with a baseline listing the current violations per file, so migration lanes can burn it down to zero.
4. docs/design-system.md: a usage guide with a short code sample per component.
Reference files: docs/design-ref/game-proto/ (look.js, page.css .gm-*, shared/shell.css), docs/design-ref/roam-proto/index.html (tokens --bg #000 / --s1 #1C1C1E / --s2 #2C2C2E, .group/.row, .pill/.spill, .sheet). Quality bar docs/parity-g6/ADA-BAR.md. No new pages. Keep it compiling (short expressions). Refresh/check the CI ledger before pushing. STATUS at the end. Never merge.
