# Xcode Cloud: archive `native/launch-1217` to TestFlight (internal)

About 10 minutes in App Store Connect. This adds a second Xcode Cloud workflow next to the existing
build + test workflow **chein - 城瘾** (`docs/release/xcode-cloud-setup.md`, branches `rc/*`), which stays as it is.
Nothing here needs a secret in the repository: Xcode Cloud signs with cloud-managed certificates for team
**9VHY8N755R**.

| Item | Value |
| --- | --- |
| App | 城瘾 / Chein, App Store Connect app id `6832441069` |
| Bundle ID (Release) | `com.chengyinhub.chengyinApp` (+ `.LiveActivity` extension), `Config/Release.xcconfig` |
| Repository | `XXsocietyee/chein-app` |
| Branch | `native/launch-1217` |
| Scheme / action | `Questify` / Archive (Release configuration) |
| Distribution | TestFlight, internal testing only |
| Workflow name | `TestFlight internal` (must contain `TestFlight`, see below) |

## What the repository does: `ci_scripts/ci_post_clone.sh`

Xcode Cloud runs the script from the branch it builds:

1. `python3 tools/generate_project.py` regenerates `Questify.xcodeproj`. When the committed project is current
   this changes nothing; it was checked to be a no-op on `native/launch-1217` (9283ba2fe) with Python 3.9.
2. Workflow name contains `TestFlight`: it stops there, so signing stays on and the archive is signed for
   App Store Connect.
3. Any other workflow (the existing **chein - 城瘾** test workflow): it disables signing on the temporary checkout and
   writes the simulator architecture xcconfig, exactly as before.

`ci_pre_xcodebuild.sh` and `ci_post_xcodebuild.sh` act only on the `build` action, so the archive skips them.

The script must be on `native/launch-1217` before the first build: merge branch `cursor/maestro-cloud` (or cherry-pick
its `ci_scripts: post-clone …` commit) into `native/launch-1217`.

## Owner steps

1. **Connect the repository.** The Xcode Cloud product was connected to `liboyang42-cpu/chengyin-app`, which has no
   `native/launch-1217` branch. App Store Connect → Apps → 城瘾 → **Xcode Cloud** → **Settings** → **Repositories**:
   add `XXsocietyee/chein-app` (install or extend the Xcode Cloud GitHub app on the XXsocietyee account and grant that
   repository). If the product cannot take a second primary repository, create the new workflow from Xcode with this
   repository open (Product → Xcode Cloud → Create Workflow) and pick it there.
2. **Build number.** Xcode Cloud sets `CFBundleVersion` to its own build number. Xcode Cloud → **Settings** →
   **Build Number** → set **Next Build Number** above the highest build already in TestFlight (the branch's
   `CURRENT_PROJECT_VERSION` is 23, so use at least 24).
3. **New workflow.** Xcode Cloud → **Manage Workflows** → **+**.
   - **General**: name `TestFlight internal`. Leave "Restrict editing" as you prefer.
   - **Environment**: Xcode = newest release in the list (Xcode 26 or later; the app uses the iOS 26 SDK);
     macOS = recommended. **Clean** = on. Add **no** environment variables (do not copy `CODE_SIGNING_ALLOWED` or
     `XCODE_XCCONFIG_FILE` from the test workflow; they would turn signing off).
   - **Start Conditions**: remove the default, add **Branch Changes** → Custom Branches → `native/launch-1217`,
     Auto-cancel builds = on. (Or Manual only, if every push should not ship to TestFlight.)
   - **Actions** → **+** → **Archive** → platform iOS, scheme `Questify`,
     **Deployment Preparation** = **TestFlight (Internal Testing Only)**.
   - **Post-Actions** → **+** → **TestFlight Internal Testing** → choose the internal group
     (`docs/release/testflight-internal.md`).
   - **Save**.
4. **Start Build** on `native/launch-1217` (Xcode Cloud → the workflow → Start Build → branch `native/launch-1217`).
5. When it finishes (about 20–40 minutes): TestFlight → the build appears for the internal group.
   `ITSAppUsesNonExemptEncryption` is `false` in `Config/Info.plist`, so no export-compliance question.

## If the archive fails

- **Provisioning / capability error**: the Release entitlements are Push Notifications (`aps-environment`),
  Sign in with Apple, and App Group `group.com.chengyinhub.chengyinApp` (app), and the same App Group for
  `com.chengyinhub.chengyinApp.LiveActivity`. In Certificates, Identifiers & Profiles, enable those capabilities on
  both App IDs (create the `.LiveActivity` App ID if missing), then **Rebuild**.
- **`ci_post_clone.sh` not found / signing disabled**: the branch does not have the new script yet (step "What the
  repository does"), or the workflow name does not contain `TestFlight`.
- **Duplicate build number** on upload: raise Next Build Number (step 2) and rebuild.

## Backend

The Release archive talks to production (`Config/Release.xcconfig` → `www.chengyinhub.com`), with payments and
other money writes compiled off. Functional testing does not use this build: it uses the Debug simulator build
against the TEST host (`.github/workflows/maestro-cloud.yml`, `e2e/maestro/run_all.sh`).
