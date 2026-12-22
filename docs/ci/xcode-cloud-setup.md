# Xcode Cloud setup

The only Xcode Cloud setup page. Xcode Cloud is the **second place to compile** when GitHub has no free Mac. GitHub's Linux jobs still run the Core tests, the contract ratchet and the shard check; `.github/workflows/cheinui-compile.yml` stays the main compile.

The repository **`XXsocietyee/chein-app` is public**. Nothing here needs a secret, a certificate, a profile or an API key, and none may be added. No workflow starts on pull requests: a stranger's pull request must not spend our hours.

## Before the first workflow

- App Store Connect → Xcode Cloud → Settings → **Repositories**: give Xcode Cloud access to `XXsocietyee/chein-app`. (Access was recorded for an older repository only.)
- **Old workflows**: disable `chein - 城瘾` (`rc/*`) and `PR tests` (pull requests into `parity/g11-integrated`) if they still exist. They predate these scripts and `PR tests` starts on pull requests.
- **Build number** (only for *TestFlight internal*): App Store Connect → Xcode Cloud → Settings → **Build Number** → *Next Build Number*: set it above the newest build in TestFlight. Xcode Cloud writes its own number into the archive (`CFBundleVersion`), not `CURRENT_PROJECT_VERSION` from `Config/Base.xcconfig`. `ci_post_clone.sh` stops the run before compiling when `CI_BUILD_NUMBER` is not above the committed `CURRENT_PROJECT_VERSION` (and above `CHEIN_MIN_BUILD_NUMBER`, if that variable is set).

## The three workflows

Create each in Xcode (Integrate → Manage Workflows → **+**) or App Store Connect → Xcode Cloud → Manage Workflows → **+**. The **name must be typed exactly**: the scripts read it from `CI_WORKFLOW`. Any other or missing name behaves like *Batch compile*.

Common to all three: **Environment** → Xcode Version **Latest Release**, macOS Version **Latest Release**, **Clean off**. Every variable below is plain text: leave *Secret* unchecked.

### 1. `Batch compile`

| Field | Value |
| --- | --- |
| Name | `Batch compile` |
| Description | `Questify for the simulator, build only` |
| Environment variable | `XCODE_XCCONFIG_FILE` = `/Volumes/workspace/repository/ci_scripts/ci-simulator-arch.xcconfig` (arm64 only; halves the compile) |
| Do **not** set | `CODE_SIGNING_ALLOWED` (the scripts sign this build ad hoc) |
| Start Conditions | delete the default; **+ Branch Changes** → *Custom Branches* → `ci/xcode-cloud` (exactly this one branch). *Auto-cancel Builds* **on**. No *Pull Request Changes*, no *Tag Changes*. |
| Actions | one: **+ Build** → Platform **iOS**, Scheme **Questify**, Destination **Any iOS Simulator Device**. Remove every other action. |
| Post-Actions | none |

Start it by pushing to `ci/xcode-cloud` (that branch is created by the owner, not by these scripts).

The simulator app is signed **ad hoc** (`CODE_SIGN_IDENTITY=-`, team from `Config/Release.xcconfig`), the same overrides the GitHub `app` job passes on its second pass, so QA can install it over an older build and keep the keychain. `ci_post_clone.sh` writes them into `Config/Local.xcconfig` and the GLTFKit2 project of the temporary checkout; no workflow field is needed. If that build fails because of signing, add the variable `CHEIN_SIM_SIGNING` = `none`: the app is then built with no signature, as before.

### 2. `Release tests`

| Field | Value |
| --- | --- |
| Name | `Release tests` |
| Description | `QuestifyAppUnitTests in 4 shards, Core tests, contract ratchet` |
| Environment variables | `XCODE_XCCONFIG_FILE` = `/Volumes/workspace/repository/ci_scripts/ci-simulator-arch.xcconfig`; `CODE_SIGNING_ALLOWED` = `NO` |
| Start Conditions | none, started by hand (Integrate → **Start Build**, pick the branch). If the editor will not save without a condition, add **Branch Changes** → *Custom Branches* → a branch nobody pushes, e.g. `ci/manual-only`. |
| Actions | four: **+ Test** → Platform **iOS**, Scheme **`QuestifyAppUnitTests-Shard01`**, Test Plan the scheme's default, Destination **Simulator → iPhone 17**, OS **Latest Release** (if absent, the newest non-Pro iPhone; never *Recommended iPhones*). Repeat for **`-Shard02`**, **`-Shard03`**, **`-Shard04`**. No Build action, no Test action on `Questify` or `QuestifyAppUnitTests`. |
| Post-Actions | none |

### 3. `TestFlight internal`

| Field | Value |
| --- | --- |
| Name | `TestFlight internal` |
| Description | `Signed Release archive for internal TestFlight (city games open)` |
| Environment variables | none. Do **not** set `XCODE_XCCONFIG_FILE` or `CODE_SIGNING_ALLOWED` (post-clone stops on the first). Optional: `CHEIN_MIN_BUILD_NUMBER` = the newest TestFlight build number, if it is higher than the committed one. |
| Start Conditions | none, started by hand (as for *Release tests*). |
| Actions | one: **+ Archive** → Platform **iOS**, Scheme **Questify** (its Archive configuration is **Release**), *Deployment Preparation* **TestFlight (Internal Testing Only)**. |
| Post-Actions | **+ TestFlight Internal Testing** → group *Internal Testers*. |

Signing stays on: Xcode Cloud signs with its cloud-managed certificate. The archive matches `RELEASE_CHANNEL=testflight ./scripts/release/archive.sh`: `ci_post_clone.sh` adds `QUESTIFY_CITY_GAMES_PREVIEW = YES` to the temporary checkout's `Config/Release.xcconfig` (the committed file keeps `NO`), and *Internal Testing Only* is the `testFlightInternalTestingOnly` export flag. `ci_post_xcodebuild.sh` stops the run if the archived app does not carry `QuestifyCityGamesPreview = YES` or has no `games` folder (the same two checks as `archive.sh`). Run *Release tests* (or the GitHub checks) first: this workflow does not repeat them.

## What each script does

| Script | Batch compile (and unknown names) | Release tests | TestFlight internal |
| --- | --- | --- | --- |
| `ci_post_clone.sh` | runs `tools/generate_project.py` (warns when the committed project differed), writes `ci-simulator-arch.xcconfig`, ad-hoc signing in files | generate, arch xcconfig, `CODE_SIGNING_ALLOWED=NO` in every project and xcconfig (`tools/xcode_cloud_prepare.py`) | generate, build-number check, `tools/check_release_config.py`, testflight channel; signing untouched |
| `ci_pre_xcodebuild.sh` | nothing | once, before Shard01's build-for-testing: contract ratchet + shard check (warnings only) | nothing |
| `ci_post_xcodebuild.sh` | after a failed build only: unique `file:line: error: text` lines at the end of the log, from `CI_RESULT_BUNDLE_PATH` via `xcresulttool`; never changes the result | the same, and once, after Shard01's build-for-testing: `swift test` (QuestifyCoreTests, result printed, not enforced) | the same, and after the archive: check `QuestifyCityGamesPreview = YES` and the `games` folder |

Every script runs under `/bin/sh`, never runs git, reads no secret, and is safe to run twice. Exported variables do not reach Xcode Cloud's later `xcodebuild`, so every setting is written into files of the temporary checkout. Do not run them on your own checkout. `Tests/ContractChecks/test_xcode_cloud_ci_scripts.py` runs them for each workflow name with fake `CI_` variables and stub tools.

## Hours (25 free compute hours a month)

Not measured yet; take these as a guess until the first runs show the real numbers in App Store Connect → Xcode Cloud → **Usage**.

| Workflow | Per run | Note |
| --- | --- | --- |
| Batch compile | ~15–25 min (one arm64 Debug build) | ~60 runs would use the whole month; push to `ci/xcode-cloud` only when GitHub has no Mac |
| Release tests | ~60–90 min (each shard compiles the app and tests on its own, then ~4 min of tests) | a few per month |
| TestFlight internal | ~25–40 min (Release archive, whole-module optimisation) | per internal build |

## Turning it off

- One workflow: Manage Workflows → right-click the workflow → **Disable Workflow** (or delete it). *Batch compile* also stops starting when nobody pushes to `ci/xcode-cloud`.
- All of Xcode Cloud: App Store Connect → Xcode Cloud → Settings → remove the repository access (or disable every workflow).
- Removing `ci_scripts/` from the repository does **not** turn Xcode Cloud off; builds would then use the committed signing settings, without these checks and without the TestFlight channel.

## Not seen at Apple yet

No workflow above has run. Unverified: whether ad-hoc signing builds in Xcode Cloud's Build action, whether the result bundle is readable in `ci_post_xcodebuild.sh`, whether the editor accepts a workflow with no start condition, whether *iPhone 17* and an Xcode with the iOS 26+ SDK are in the pickers, and whether cloud-managed signing registers the Live Activity extension's identifier by itself.
