# G11 page-by-page audit (owner, 2026-12-01)

Owner: "You need to check each page one by one … At least all pages, except for channel pages, should have a structure basically consistent with the mini-program. And it's based on the experience you just summarized and the online design style links."

Your pages are the rows of docs/parity-g11/page-audit.csv (on origin/parity/g1-briefs) where `lane` = your lane. EVERY row must be done; none may be skipped.

For EACH page:
1. Read the MP page in the XXsocietyee/chengyin checkout: chengyinhub-xcx/<mini_path>.wxml/.js/.wxss plus the components it uses. Write down its STRUCTURE:
   - the sections in order (header, hero, tabs, lists, cards, footer action);
   - every pop-up it opens (sheet, modal, option sheet, toast) and what triggers each one;
   - its states (loading, empty, error, guest, disabled, done);
   - its primary and secondary actions.
2. Find the app screen: use `app_screen` in the CSV, or search App/ if the row is UNMAPPED. If an UNMAPPED page has no app screen at all, do NOT create one. List it under "missing (needs owner approval)" in your doc and move on.
3. Compare. The app's structure must BASICALLY MATCH the MP: same sections in the same order, same content and copy, same actions, same pop-ups (as the native equivalent, see DESIGN-MOTION-SPEC §5), same states. Exception: CHANNEL pages (subpackageB/*, pages/square/*) only need the design system, not structural parity.
4. Fix the app screen so its structure matches, built ONLY from the design system (App/DesignSystem, v2 + motion) and following docs/design-ref/DESIGN-MOTION-SPEC.md and DESIGN-LANGUAGE.md:
   - player pages dark, merchant pages light;
   - one button size; floating primary;
   - native sheet, fullScreenCover and stacked pop-ups;
   - progressive-blur photo cards;
   - chips with icons;
   - zoom card-to-detail;
   - motion tokens and the catalogue patterns where the page has those moments (section 6.3), with haptics.
5. Add a DEBUG screenshot fixture and a shot id for the page to the parity-shots harness (App/DesignFixtures/ParityShots*, .github/workflows/parity-shots.yml), so the next screenshot round covers it.
6. Record one row in docs/parity-g11/audit-<lane>.md: mini_path | app screen | structure diffs found | fixed | remaining | shot id.

Rules:
- No new pages or screens without owner approval.
- Content and business logic unchanged.
- Do not touch files of pages owned by another lane. If a shared component needs a change, change it in App/DesignSystem in a small, separate commit.
- Short expressions (CI's compiler times out on long ones).
- Refresh and check the CI ledger last.
- STATUS at the end.
- Never merge.

## Owner, 2026-12-01: "The app will not be available for merchants for the time being."
- The v1 app is PLAYER-ONLY. Rows with lane=excluded-no-merchant-v1 are not audited.
- Merchant entry points (role switch, merchant tab bar, merchant workbench links, "apply as merchant" or merchant-onboarding entries) are hidden in the Release build. Hide them, do not delete them: the code stays, like the v1-no-IAP gate (ReleaseCommerce.v1NoPurchase).
- Merchant pages do not need light-mode or design-system migration now.
