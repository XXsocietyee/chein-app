# Running the test suites off the Mac: Xcode Cloud "PR tests" + GitHub-hosted fallback

Two ways to run `QuestifyAppUnitTests` without the lead's Mac. Both use the same four shared shard schemes, so results are comparable.

| | Xcode Cloud "PR tests" | GitHub Actions `ios-tests-hosted.yml` |
| --- | --- | --- |
| Starts | automatically: pushes to `parity/g11-integrated` and PRs into it | manually only (Actions → *iOS tests (GitHub-hosted)* → Run workflow) |
| Free budget | 25 compute hours / month | ~200 macOS minutes / month (private repo; 2000 min at the 10× macOS rate) |
| Runs | Build `Questify` + 4 parallel Test actions | 4 parallel matrix jobs |
| Output | Xcode Cloud report in Xcode / App Store Connect | `xcresult-QuestifyAppUnitTests-ShardNN` artifacts + job summary |

The existing workflow **chein - 城瘾** (`rc/*`, scheme `Questify`) and `.github/workflows/ios-ci.yml` (self-hosted `xcode-27`) are unchanged. Background on signing, GLTFKit2 and the arch xcconfig: `docs/release/xcode-cloud-setup.md`.

## What is already in the repository

- **Shared schemes** (`Questify.xcodeproj/xcshareddata/xcschemes/`): `Questify`, `QuestifyAppUnitTests` (whole target), `QuestifyAppUnitTests-Shard01` … `-Shard04`. Xcode Cloud only sees shared schemes; these are.
- **Shard plans** (`xcshareddata/xctestplans/QuestifyAppUnitTests-Shard0N.xctestplan`): each plan *skips* the other shards' classes, so a new class never silently disappears (it runs in all four until regenerated).
- **`tools/check_test_shards.py`**: fails if any XCTest class under `Tests/AppUnitTests` (including subclasses of in-tree test bases) is in no shard, if its file is not in the project, or if a shard scheme/plan is missing or not shared. `--strict` also fails on stale plans (a class in more than one shard). Today: 983 classes, 239 / 246 / 252 / 246 per shard, 0 errors, 0 warnings.
- After adding or renaming a test class: `python3 tools/generate_project.py`, then commit the four `QuestifyAppUnitTests-Shard0N.xctestplan` files (and the pbxproj only if your change needs it).
- **`ci_scripts/`** (Xcode Cloud runs these automatically; nothing to configure):
  - `ci_post_clone.sh` – disables code signing on the CI checkout and writes `ci_scripts/ci-simulator-arch.xcconfig`. `Vendor/GLTFKit2` is vendored in git (no submodule, no package fetch), so no vendor setup is needed. The app has no Swift Package dependencies.
  - `ci_pre_xcodebuild.sh` – on the `Questify` Build action only: contract ratchet + shard coverage, both warning-only.
  - `ci_post_xcodebuild.sh` – on the `Questify` Build action only: `swift test` (QuestifyCoreTests). Never fails the build.

## Xcode Cloud: create the "PR tests" workflow (owner clicks, Xcode 27)

Prerequisite to check first: the Xcode Cloud product (`1efa6d8b-…`) was recorded with repository access for **`liboyang42-cpu/chengyin-app` only**. The branch `parity/g11-integrated` lives in **`XXsocietyee/chein-app`**. Either grant Xcode Cloud access to `XXsocietyee/chein-app` (App Store Connect → Xcode Cloud → Settings → Repositories / GitHub app installation for the XXsocietyee account), or make sure `parity/g11-integrated` and its PRs exist in the repository the product is connected to. Workflows can only start on the product's primary repository.

1. Open `Questify.xcodeproj` in Xcode 27 on a checkout of `parity/g11-integrated` (pull first so the shard schemes are present).
2. **Integrate → Manage Workflows…** (older menu: *Product → Xcode Cloud → Manage Workflows…*). Select the product **Questify / chein**, click **+** (Create Workflow).
3. **General**
   - Name: `PR tests`
   - Description: `QuestifyAppUnitTests in 4 shards + Questify build, on parity/g11-integrated and PRs into it`
   - Repository: the one from the prerequisite above.
   - *Restrict Editing*: optional (on keeps others from changing it).
4. **Environment**
   - Xcode Version: **Latest Release** (Xcode 27.x). If it is not listed, pick the newest listed and note it; the project needs the iOS 26+ SDK.
   - macOS Version: **Latest Release**.
   - Clean: **off** (lets Xcode Cloud reuse derived data between builds and saves compute).
   - Environment Variables → **+** (both *not* secret):
     | Name | Value |
     | --- | --- |
     | `CODE_SIGNING_ALLOWED` | `NO` |
     | `XCODE_XCCONFIG_FILE` | `/Volumes/workspace/repository/ci_scripts/ci-simulator-arch.xcconfig` |
5. **Start Conditions** – delete the default *Branch Changes* condition, then add two:
   - **+ → Pull Request Changes**: Source Branch **Any Branch**; Target Branch **Custom Branches → `parity/g11-integrated`**. *Auto-cancel Builds*: **on**.
   - **+ → Branch Changes**: **Custom Branches → `parity/g11-integrated`**. *Auto-cancel Builds*: **on**.
   - In each condition, under **Files and Folders**, choose *Don't start a build if all changed files are in* → add `docs`, `design-reports`, `e2e`, `fastlane` (saves budget on docs-only changes). Optional.
6. **Actions** – remove any default action, then add five. All Required to Pass.
   - **+ → Build**: Platform **iOS**, Scheme **Questify**. (Also runs the core `swift test` via `ci_post_xcodebuild.sh`.)
   - **+ → Test**: Platform **iOS**, Scheme **`QuestifyAppUnitTests-Shard01`**, Test Plan: the scheme's default (`QuestifyAppUnitTests-Shard01`). Destination: **Simulator**, **Specific Device → iPhone 17**, OS **Latest Release**. (If *iPhone 17* is not in the list, choose the newest non-Pro iPhone; do not pick *Recommended iPhones*, which runs several devices and multiplies compute.)
   - Repeat **+ → Test** three more times, identical except Scheme **`QuestifyAppUnitTests-Shard02`**, **`-Shard03`**, **`-Shard04`**. Xcode Cloud runs the actions in parallel.
   - Do **not** add a Test action for scheme `QuestifyAppUnitTests` or `Questify` (that would re-run every class a second time).
   - No Archive, no Analyze.
7. **Post-Actions**: none. (Remove any default Notify/TestFlight post-action.)
8. **Save**. Do not click *Start Build* unless you want to spend budget now; the next push / PR into `parity/g11-integrated` will start it.

The same steps work in App Store Connect → Apps → Chein → **Xcode Cloud → Manage Workflows → +**, with the same field names.

### Budget (25 free compute hours = 1500 min / month)

Each Xcode Cloud Test action compiles the app and test bundle for testing on its own before it runs, and the Build action compiles again. So one run costs roughly

`Build(B) + 4 × (B_test + ~4 min tests)`

None of these were measured from here. Assuming B ≈ B_test ≈ 10 min (incremental, Clean off): ≈ 10 + 4 × 14 = **~66 compute-minutes → ~22 runs / month**. A cold build of 20 min gives ~116 min → ~12 runs / month. Auto-cancel and the docs filter matter. To save more: drop the Build action (the 4 Test actions already compile; you lose only the core `swift test` and the warning-only checks), or start only on **Pull Request Changes** and remove the Branch Changes condition. Usage: App Store Connect → Xcode Cloud → **Usage**.

## GitHub Actions: `.github/workflows/ios-tests-hosted.yml` (manual)

- Trigger: **Actions → iOS tests (GitHub-hosted) → Run workflow**. Inputs: `runner` (default `macos-latest`), `shards` (e.g. `02,04` to re-run only failing shards; empty = all).
- Job `shard-coverage` (ubuntu, free-ish minutes) runs `tools/check_test_shards.py` first; a class in no shard stops the run before any macOS minutes are spent.
- Job `appunit` – matrix `01…04`, each:
  1. selects the newest `/Applications/Xcode*.app` (`sudo xcode-select -s`). If it is **older than Xcode 27**, the job prints a warning annotation + step summary ("Xcode too old — tests NOT run") and ends **green without testing** (neutral). Re-run with a newer `runner` label in that case.
  2. picks **iPhone 17** on the newest installed iOS simulator runtime (else another iPhone 17 model, else the newest iPhone).
  3. restores/saves `DerivedData` in the Actions cache, keyed by Xcode version + hash of `Package.resolved` (none today), `Package.swift`, `Questify.xcodeproj/project.pbxproj` and the GLTFKit2 project.
  4. `xcodebuild test -scheme QuestifyAppUnitTests-ShardNN` with `CODE_SIGNING_ALLOWED=NO ARCHS=arm64 ONLY_ACTIVE_ARCH=YES` on the command line (reaches the GLTFKit2 subproject too).
  5. uploads `results/QuestifyAppUnitTests-ShardNN.xcresult` + the full log as artifact `xcresult-QuestifyAppUnitTests-ShardNN` (14 days), and writes a pass/fail count to the job summary.
- Budget: a fresh checkout makes most sources look newer than the cached products, so expect a near-full compile in each job (~10–20 min, not measured) + ~4 min of tests: **~60–100 macOS minutes per full run → ~2–3 full runs / month** on the free tier. Use the `shards` input to re-run only what failed.

## Not verified from the cloud agent

- No Xcode in this environment: neither workflow was run, and no build/test time was measured.
- Whether `macos-latest` currently ships Xcode 27 (if not, the jobs end neutral as described), and whether the Xcode Cloud picker lists Xcode 27 / an *iPhone 17* destination.
- Whether the Xcode Cloud product is connected to `XXsocietyee/chein-app` (see the prerequisite).
