# Cursor lane: native pop-up presentation kit (A–F)

Worktree `~/chein-cur-kit`, branch `cursor/popup-kit` (from `origin/swift/cheinui-only`). Push after every commit.
Never use `/Volumes/iOS_Dev_Drive`. **Do not run xcodebuild locally** (the Mac is shared with the launch + QA lanes).
Compile check: push, then `gh workflow run cheinui-compile.yml --ref cursor/popup-kit` and read the run's error
step (`gh run view --log-failed`); fix until green. Do not merge into anything; the owner reviews first.

## Rule (owner 2026-12-18, from Apple HIG)
Read `handoff/LANE-POPUPS-TALL.md` on `origin/proto/popups-tall` (`git show origin/proto/popups-tall:handoff/LANE-POPUPS-TALL.md`)
— §1 table A–F and §2 tall-sheet look are the spec. The HTML version is being built on `proto/popups-tall`
(check `proto/proto.js` / `proto/proto.css` there for the exact tokens once they land and match them).

## Work
1. **Kit (additive only — CheinDesign is frozen except new kit files):** `CheinUI/Sources/CheinDesign/CheinPresentation.swift`
   - `CheinPresentationKind` enum A alert, B actionSheet, C medium, D tall, E cover (F = push, not a modifier).
   - View modifiers: `.cheinAlert(...)` (system `.alert` with the glass look only where SwiftUI allows; otherwise
     system alert as-is), `.cheinActions(...)` (`confirmationDialog`), `.cheinSheet(isPresented:kind:.medium)`
     (`presentationDetents([.medium,.large])`, grabber visible), `.cheinTallSheet(...)` (`.large` only, round ×
     36pt top-right, large left title that collapses to an inline title on scroll, bottom dock slot pinned with
     safe-area padding, grey legal text slot above the primary white pill), `.cheinCover(...)` (fullScreenCover,
     × top-left, no swipe dismiss).
   - Dirty-state guard: `isDirty` binding → `interactiveDismissDisabled(isDirty)` and swipe/× shows a
     confirmationDialog 放弃修改 (destructive) / 保存草稿 / 继续编辑.
   - Reduced motion / reduce transparency respected (solid #1C1C1E instead of material). Use existing tokens in
     `CheinTokens.swift`; no new colours unless the HTML defines them.
2. **Inventory:** `handoff/POPUP-NATIVE-INVENTORY.md` — every `.sheet`, `.fullScreenCover`, `.alert`,
   `.confirmationDialog`, `presentationDetents` site in `CheinUI/Sources` and `App/` (≈300 files): file:line,
   what it shows, current type, correct type per the A–F rule, why.
3. **Migrate** the mismatches on this branch using the kit (content stays as is; change only the container).
   Content-heavy sheets (activity/session/ticket/merchant/club detail, lists > 6 rows, forms, search pickers,
   terms) → D. Info-only alerts → inline banner/toast. Commit per feature folder (L02…L20).
4. Report `handoff/CURSOR-POPUP-KIT-REPORT.md`: kit API, counts per type before/after, anything ambiguous for the owner.
