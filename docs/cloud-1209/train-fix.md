# Lane train-fix (cloud-1209, wave 2)
The lead has merged train batches 1–17 (87 PRs) onto `parity/g11-integrated`. 53 more open PRs (batches 18–27 in `docs/merge-train/plan-20261209.md` + `prs-20261209.csv` on branch `cloud/1209-merge-triage`) apply cleanly but each ADDS gate hits (design lint, design consistency, locale format, l10n Chinese literals, or a scaffold break). Your job: make every one of them gate-clean so the lead can merge them as-is.

For each PR in batches 18–27 (order: 18, 19, 20 … 27), and also #89 and #151 (catalog-only conflicts):
1. Check out its head branch, rebase it onto current `origin/parity/g11-integrated` (resolve `Resources/Localizable.xcstrings` conflicts by re-running that PR's `tools/add_*_localizations.py` on the new base instead of hand-merging JSON).
2. Fix every hit the CSV's `gate_regressions` column lists for it, plus anything the five gates report after the rebase:
   - Chinese literals → catalog keys with zh-Hans + en (COMMON brief rules, TRANSLATION.md at repo root for the glossary);
   - locale-format hits → `LocaleDisplay`;
   - design-system hits → v3 tokens/components (radii `CYRadius.*`, `.cyText`, semantic colours, `.sheet`+detents or `CYFloatingCard`). Only use the baseline's `allowed` map for genuine full-screen game/map chrome, with a reason;
   - #92: add its 3 `Core/*.swift` files to `Questify.xcodeproj/project.pbxproj` like neighbouring Core files;
   - #91: add the missing English plural for `topicPurchase.people`.
3. Run the five gates (+ check_l10n, check_locale_format); counts must be ≤ the base's. Force-push the PR's own head branch (allowed for this lane only, only those PR branches), and comment on the PR: "train-fix: rebased on <sha>, gates: …".
Do NOT merge anything, do NOT push to parity/g11-integrated. Skip #78, #82 (the lead handles them). If a PR is beyond a mechanical fix, comment why and move on. Finish with a summary PR comment on the merge-triage PR #237 listing each PR: fixed / skipped + reason.
