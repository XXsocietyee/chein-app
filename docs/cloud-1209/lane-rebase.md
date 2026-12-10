# Lane lane-rebase (cloud-1209, wave 3)
The lead merged merge-train batches 1–27 (≈140 Cursor PRs) and #241 (gameplay) onto `parity/g11-integrated`, and fixed their compile errors. These open lane PRs were based on the OLD base and now conflict:
#230 publish-pages, #231 strings-rest, #232 channels, #233 strings-play, #234 content-gaps, #236 roam-pages, #238 strings-roam-clubs, #239 wallet-rebased, #240 mist-rebased, #242 snapshots, and Cursor PRs #198, #164.

For EACH PR (in this order: 231, 238, 233, 234, 236, 230, 232, 239, 240, 242, 198, 164):
1. Check out its head branch, `git rebase origin/parity/g11-integrated` (or merge it in if the history makes rebase painful).
2. Resolve conflicts by keeping BOTH sides' intent: the base now carries the Cursor PRs' mini-program parity changes (structure, copy) and the lead's compile fixes; the lane carries zh/en strings, design-system fixes and features. Never drop a base change to make a lane change apply — re-apply the lane's intent on top of the base's version of the code.
   - `Resources/Localizable.xcstrings`: never hand-merge. Take the base version, then re-run that lane's `tools/add_*localizations*.py` scripts.
   - `tools/l10n_cjk_literal_baseline.json`: take the lower count per file.
   - `Questify.xcodeproj/project.pbxproj`: keep both sides' file entries.
3. After resolving, re-check the files the lane owns: any Chinese literal the base re-introduced in those files becomes a catalog key (zh-Hans + en, TRANSLATION.md). Then run the five gates + check_l10n + check_locale_format; counts must be ≤ the base's.
4. You cannot compile; be careful with Swift: argument order must follow the type's declared property order, closures passed as `() -> Void` must not return a Task (`_ = Task {}`), a `let` before a view in a computed property needs `return`, duplicate declarations from two sides must be merged into one.
5. Force-push the PR's own head branch (allowed for these PR branches only) and comment "lane-rebase: rebased on <sha>, gates: …".
Never merge; never push to parity/g11-integrated. Finish with one summary comment on PR #237 listing each PR: rebased / skipped + why.
