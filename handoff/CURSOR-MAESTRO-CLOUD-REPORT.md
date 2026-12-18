# Cursor lane report: player Maestro suite on Maestro Cloud

Branch `cursor/maestro-cloud` (pushed). No xcodebuild or simulator ran on the Mac; the only build ran on a
GitHub-hosted `macos-26` runner. TEST host only. No secret was created or guessed.

## Result

- `.github/workflows/maestro-cloud.yml` is ready. Its build job ran green: run
  [50306950227](https://github.com/XXsocietyee/chein-app/actions/runs/50306950227) built `qa/player-functional`
  at e1a53d5ca in 51 min (cold cache), and the cloud job was skipped as intended.
- The artifact `Questify-sim-app` (`Questify.app.zip`, 377 MB) was downloaded and checked: zip intact,
  `invalid.example.questify.ios` (the flows' `appId`), `iphonesimulator`, arm64, iOS 17.0+, SDK
  iphonesimulator26.5, Live Activity extension embedded, `--e2e-test-host` override compiled in.
- The cloud job has not run, because `MAESTRO_CLOUD_API_KEY` is not set. The signed-in journeys also need the
  backend change in "Owner steps" below.
- `maestro check-syntax` (Maestro 2.12.0) passes on all 39 flow files: 19 journeys, 18 cloud wrappers and
  2 subflows. actionlint 1.7.12 is clean, and every `run:` script passes `bash -n`.
- `ci_scripts/ci_post_clone.sh` now generates the project, and `docs/release/XCODE-CLOUD.md` has the owner's
  TestFlight steps (see "Xcode Cloud" below).

## How the cloud run works

Job 1, `build`, runs on `macos-26`:
- It checks out input `ref` (default `qa/player-functional`, because the flows need that lane's accessibility
  ids) and generates the project.
- It builds Debug for the iOS Simulator (arm64, `CODE_SIGNING_ALLOWED=NO`), using the same DerivedData cache
  key pattern as `cheinui-compile.yml`.
- It checks the app, then zips it and uploads it.

Job 2, `cloud`, runs on `ubuntu-24.04`:
1. It fails with a clear message if a secret is missing.
2. It runs a TEST-only guard: no flow may name `chengyinhub`, and every `launchApp` must pass
   `--e2e-test-host https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech` (the guard checks 20 of 20 today).
   I tested it locally on the real flows, including a case with a production host injected.
3. It installs Maestro 2.12.0 and runs this command:

   ```
   maestro cloud --app-file Questify.app.zip --flows e2e/maestro/ \
     --device-model iPhone-17 --device-os iOS-26-2 --device-locale zh_CN \
     --exclude-tags local-only -e E2E_TEST_HOST=… -e E2E_PHONE=13900000004 [-e E2E_SMS_CODE=…] \
     --format JUNIT --output maestro-report.xml
   ```

4. The job fails if `maestro cloud` exits non-zero, if the JUnit report has any `<failure>` or `<error>`, or if
   no report is written.
5. It writes a per-flow table to the step summary and uploads the report, the log and `~/.maestro/tests`.

Notes on the run settings:
- **Device:** `iPhone-17` / `iOS-26-2` is listed by `maestro list-cloud-devices`. It matches the local lane's
  iPhone 17 and the runner's iOS 26 SDK. Both are inputs, and `iOS-27-2` is also listed.
- **Inputs:** `ref`, `journeys` (`all` or `guest`), `device_model`, `device_os`, and `run_cloud` (off means
  build only).

### Why there are cloud wrappers

The local design does not carry over to the cloud. Locally, `run_all.sh` runs `login` once and the other 15
signed-in journeys reuse that keychain (`clearState: false`). In Maestro Cloud, every flow starts on its own
fresh device.

`e2e/maestro/config.yaml` therefore points the cloud run at `e2e/maestro/cloud/`. That folder holds one
two-line wrapper per journey:
- `guest`: `permissions` and `guest-browse` run unchanged.
- `session`: `login.yaml` runs first, then the journey. There are 16 of these, including `login` itself.

The QA lane's flow files are untouched. `run_all.sh` runs single files, so it ignores `config.yaml`.

### Local-only pieces and their cloud replacements

| Local piece | Used by | Cloud handling |
| --- | --- | --- |
| SMS bridge on `127.0.0.1:18120`, which reads TEST Redis over `ssh work` | `login`, `merchant-ops-payout` | `scripts/get_sms_code.js` already uses `E2E_SMS_CODE` when it is set. The workflow passes it from a secret, and no flow edit is needed. This needs a fixed TEST code (see "Owner steps"). |
| SMS rate-limit clearing before login (`read_test_sms_code.sh --clear-limit`, over ssh) | `login` | No cloud equivalent. The backend must not rate-limit the test phone (see "Owner steps"). |
| GPX walk streamed with `xcrun simctl location start` | `roam` | The cloud run uses `roam.yaml`'s own `setLocation` (a fixed point in Shanghai). The walk is not streamed. The flow does not assert any movement, and `结束漫游` is optional. |
| `simctl log stream` for `[E2E]` lines, and failure screenshots | all | Maestro Cloud records video, screenshots and logs per flow in its console. |
| Shared keychain across flows | 15 signed-in journeys | The wrapper runs `login.yaml` first. |
| Merchant phone 13900000002 | `merchant-ops-payout` | Not in the cloud set, because it is not a player journey. The `local-only` tag is excluded, so future flows can opt out the same way. |

## Owner steps

1. **Maestro Cloud API key.** Sign in at <https://app.maestro.dev>, then go to Settings → API keys → create a
   key. Add it to GitHub with:
   `gh secret set MAESTRO_CLOUD_API_KEY -R XXsocietyee/chein-app`
   (paste the key when prompted). You can also add it under repo Settings → Secrets and variables → Actions →
   New repository secret.
2. **Maestro project id.** Maestro 2.x uploads may ask for it. Copy it from the project's settings in
   app.maestro.dev, then run:
   `gh variable set MAESTRO_PROJECT_ID -R XXsocietyee/chein-app -b <id>`
   It is a variable, not a secret.
3. **Make the workflow dispatchable.** GitHub only dispatches workflows that exist on the default branch
   (`gh workflow run` returned 404). Merge `.github/workflows/maestro-cloud.yml` into `main`; the rest of the
   branch is not needed there.
   - Until then, a push to `cursor/maestro-cloud` that edits the workflow file runs the build job only. That
     is how run 50306950227 ran.
   - Once the file is on `main`, dispatch with `--ref cursor/maestro-cloud`. GitHub then runs that branch's
     copy of the workflow, and the cloud job takes the flows, `config.yaml` and `cloud/` wrappers from it.
     Input `ref` still picks the app build. Dispatching from `main` works only after the whole branch is merged.
4. **First cloud run, guest only.** This needs only the API key:
   `gh workflow run maestro-cloud.yml -R XXsocietyee/chein-app --ref cursor/maestro-cloud -f ref=qa/player-functional -f journeys=guest`
5. **Signed-in journeys.** This is a backend decision for the TEST stack only. Production must not change.
   - Give the player test phone `13900000004` a fixed verification code on TEST.
   - Exempt that phone from the per-minute and daily send limits (`sms_limit_phone_*`,
     `sms_send_phone_day_*`). Up to 16 cloud devices request a code within the same minute.
   - Confirm that TEST allows several concurrent sessions for one account, and that logout ends only that
     device's token. `account-export-deletion` signs out at its end and never confirms deletion.

   Then add the code with `gh secret set E2E_SMS_CODE -R XXsocietyee/chein-app`, and run
   `gh workflow run maestro-cloud.yml -R XXsocietyee/chein-app --ref cursor/maestro-cloud -f ref=qa/player-functional -f journeys=all`.
   - If the backend cannot do this, keep `journeys=guest` in the cloud. The signed-in journeys then stay on
     `run_all.sh` locally.
   - The alternative would be a pool of TEST player accounts, one per journey, which needs backend work.
6. **Maestro Cloud plan.** The number of flows that run at once depends on the plan; 18 flows in parallel need a
   plan with enough concurrent devices. That is billing, so it is the owner's choice.

`community-post` publishes one short TEST post on every run, as it already does locally.

## Xcode Cloud

`docs/release/XCODE-CLOUD.md` gives the owner's steps for a new workflow, `TestFlight internal`. It builds
branch `native/launch-1217`, scheme `Questify`, with Archive → TestFlight (Internal Testing Only) and an
internal-group post-action. It also covers the build number (start at 24 or above) and what to do if the
archive fails.

`ci_scripts/ci_post_clone.sh` now runs `python3 tools/generate_project.py` first. For a workflow whose name
contains `TestFlight` it stops there, so signing stays on. The old script turned signing off on every
workflow, which would break any archive. Every other workflow keeps the earlier unsigned behaviour.

Both paths were run in a throwaway worktree under `/tmp`:
- The TestFlight path produced no diff.
- The test path produced the same five Config and project edits plus the xcconfig as before.
- The generator is a no-op on `native/launch-1217` (9283ba2fe) under Python 3.9.6.

Two things for the owner:
- The Xcode Cloud product was connected to `liboyang42-cpu/chengyin-app`, which has no `native/launch-1217`
  branch, so `XXsocietyee/chein-app` must be connected first. This is step 1 of the doc.
- This branch must be merged into `native/launch-1217` so the new post-clone script is there. At minimum,
  that means the `ci_scripts` commit.

## Commits (all pushed)

| Commit | What |
| --- | --- |
| f40c018f5 | Take the QA lane's flows (`origin/qa/player-functional` fa6029f9e) |
| 6a276c149 | `e2e/maestro/config.yaml` and the 18 cloud wrappers (they run the flows from the commit the workflow is dispatched on; keep this branch merged with the QA lane's flow fixes) |
| 9543c7856 | `.github/workflows/maestro-cloud.yml` |
| 5566a2183 | Push trigger for the build job until dispatch is available |
| 6563e0f3b | QA lane's `account-export-deletion` fix (e1a53d5ca) |
| d4a570d97 | `ci_scripts/ci_post_clone.sh` |
| 2af9b5268 | `docs/release/XCODE-CLOUD.md` |

## Not verified

- No flow has run on Maestro Cloud, because there is no API key yet.
- Two behaviours are taken from Maestro's documentation and not yet observed: that the `cloud/*` selection in
  `config.yaml` uploads the `../` files the wrappers reference, and that `E2E_SMS_CODE` reaches the script in the
  cloud. The first guest run (step 4) will confirm both.
- How long a warm-cache build takes. The first build was 51 minutes because GitHub caches are per branch. Later
  runs on the same branch reuse the cache, and `cheinui-compile` warm runs take about 15–45 minutes.
- Xcode Cloud itself. No workflow was created and no build was started.
