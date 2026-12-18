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
- Update 12-18: the guest cloud run reached Maestro and stopped at "Your trial has not started yet". The owner
  needs to start the Maestro trial or plan; details are under "Guest run on Maestro Cloud" below.
- The signed-in journeys need a TEST-only backend change, because the backend has no fixed-code config; see
  "Backend: SMS login for the cloud" below.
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
2. **Maestro project id.** Not needed: the CLI picked the account's only project automatically. Set the
   `MAESTRO_PROJECT_ID` variable only if a second project is added.
3. **Dispatch.** No merge to `main` is needed. The first push run registered the workflow (id `459286789`),
   and dispatching it by id on the lane branch works. The cloud job takes the flows, `config.yaml` and the
   `cloud/` wrappers from the dispatched branch; input `ref` picks the app build.
   `gh workflow run 459286789 -R XXsocietyee/chein-app --ref cursor/maestro-cloud -f ref=qa/player-functional -f journeys=guest`
   (Dispatching by file name, `maestro-cloud.yml`, still returns 404 until the file is on `main`.)
4. **Guest run.** This needs only the API key. It was dispatched on 12-18; see "Guest run on Maestro Cloud" below.
5. **Signed-in journeys.** These need the TEST-only backend change in "Backend: SMS login for the cloud" below.
   After it is deployed to TEST, add the code with `gh secret set E2E_SMS_CODE -R XXsocietyee/chein-app` and run
   `gh workflow run 459286789 -R XXsocietyee/chein-app --ref cursor/maestro-cloud -f ref=qa/player-functional -f journeys=all`.
   Until then, keep `journeys=guest` in the cloud; the signed-in journeys stay on `run_all.sh` locally.
6. **Maestro Cloud plan.** The number of flows that run at once depends on the plan; 18 flows in parallel need a
   plan with enough concurrent devices. That is billing, so it is the owner's choice.

`community-post` publishes one short TEST post on every run, as it already does locally.

## Guest run on Maestro Cloud (12-18)

Run [50336057393](https://github.com/XXsocietyee/chein-app/actions/runs/50336057393) was dispatched by workflow id
with `journeys=guest` and `ref=qa/player-functional` (it built f07321860).

**Result: failed before any device ran.** The Maestro account has not started its plan. The CLI printed:

```
Using project: Project 1 (proj_01ma4q8vgtfdkach1ytwaf1s5v)
Uploading Flow(s)...
[ERROR] Your trial has not started yet
[INFO] Start your 7-day free trial with no credit card required!
[INPUT] Please enter your company name to start the free trial:
java.util.NoSuchElementException: No line found
```

It asked for interactive input, and CI has no input, so the step failed. Starting a trial or plan is an account
and billing decision, so I did not do it.

What the run did prove:

| Stage | Result |
| --- | --- |
| Build | Passed in 40 min with the DerivedData cache restored (the cold first run took 51 min) |
| Secret check | Passed: the API key secret is present |
| TEST-only guard | Passed |
| Maestro install | Maestro 2.12.0 installed |
| API key | Accepted |
| Project id | Resolved automatically (`Project 1`), so the `MAESTRO_PROJECT_ID` variable is not needed |
| Flow evaluation | `Evaluating flow(s)...` passed with the cloud wrappers and their `../` references |
| Upload | Started, then stopped at the trial prompt |

**Owner action:**
1. Sign in at <https://app.maestro.dev> with the account that owns the API key.
2. Start the trial or choose a plan. Choose one that allows enough parallel iOS devices; the trial is 7 days.
3. Re-run with:
   `gh workflow run 459286789 -R XXsocietyee/chein-app --ref cursor/maestro-cloud -f ref=qa/player-functional -f journeys=guest`

## Backend: SMS login for the cloud

I read `XXsocietyee/chengyin` read-only, as a shallow clone of `master` at e7bc5b7b in `/tmp`. Nothing was
changed, deployed, or pointed at production.

**Answer: no.** The TEST backend has no config switch for a fixed code or a test-phone allowlist. Neither a
`sys_config` key nor an environment variable does it. A code change is needed.

### What the code does today

The endpoints are `POST /api/sms/send` and `POST /api/login/phone` in
`chengyinhub-admin/.../web/controller/api/ApiLoginController.java` (lines 496 and 507). Both call
`chengyinhub-framework/.../web/service/SmsVerificationService.java`.

`send(phone, ip)`:
- It blocks while `CHENGYIN_RESTORE_MODE` is set (`RestoreDispatchGuard`).
- It needs complete SMS config:
  - environment variables `CHENGYIN_SMS_ACCESS_KEY_ID` and `CHENGYIN_SMS_ACCESS_KEY_SECRET`;
  - `CHENGYIN_SMS_SIGN_NAME`, or `sys_config` key `sms.aliyun.signName`;
  - `CHENGYIN_SMS_TEMPLATE_CODE`, or `sys_config` key `sms.aliyun.templateCode`.
- None of these keys changes the code or skips the limits.
- The limits are hard-coded constants:

  | Redis key | Limit |
  | --- | --- |
  | `sms_limit_phone_<phone>` | 1 send per phone per 60 s |
  | `sms_send_ip_window_<ip>` | 10 sends per IP per 60 s |
  | `sms_send_phone_day_<phone>` | 10 sends per phone per day |

- The code is always `SecureRandom`, 100000–999999. The only sender is `AliyunSmsCodeSender`; there is no
  stub or test profile.
- The code is stored as `sms_<phone>_code` for 5 minutes.

`verify(phone, code, ip)`:
- It allows 5 attempt slots per phone per 5 minutes (`sms_verify_attempt_phone_<phone>_<n>`) and 100 attempts
  per IP per 5 minutes.
- It checks the code with `compareAndDelete`, so a code works once.

There is also no captcha on this path. The RuoYi image captcha is used only by the admin console.

### Why no config workaround exists

- Pre-setting `sms_<phone>_code` in TEST Redis (for example with no TTL) does not help:
  - the first successful login deletes it;
  - every `获取验证码` tap overwrites it with a new random code.
- Even with one shared code, a full cloud run (16 logins of one phone within about a minute) still fails:
  - the 60-second lock means one send per minute;
  - the daily limit is 10;
  - each code works only once.

### What is already fine

- Concurrent sessions for one account are allowed. `AppLoginService.loginByMember` reuses the member's
  session epoch (`currentOrCreateEpoch`) and does not evict other tokens.
- Logout (`AppTokenService.delLoginAppUser`) deletes only that device's token.
- So 16 parallel sessions of 13900000004 do not knock each other out.

### Smallest TEST-only change (proposed, not applied)

One environment variable, read only in `SmsVerificationService`. When it is absent, which is the case on
production, behaviour is byte-for-byte unchanged.

| Key | TEST value | Production |
| --- | --- | --- |
| `CHENGYIN_SMS_TEST_FIXED_CODE` | `13900000004=<6 digits chosen by the backend owner>` | never set |

- For that one phone, `send` returns success without calling Aliyun and without touching the rate-limit keys.
- `verify` accepts the configured code without consuming it.
- Every other phone, and a wrong code for that phone, takes the existing path, including the attempt slots.

```java
// SmsVerificationService.java
private static final String TEST_FIXED_CODE_ENV = "CHENGYIN_SMS_TEST_FIXED_CODE"; // "<phone>=<6 digits>", TEST only

private String testFixedCode(String phone)
{
    String value = trimToNull(environment.getProperty(TEST_FIXED_CODE_ENV));
    if (value == null) return null;
    String[] parts = value.split("=", 2);
    return parts.length == 2 && parts[0].trim().equals(phone) && parts[1].trim().matches("^\\d{6}$")
            ? parts[1].trim() : null;
}

// send(): after the phone-format check, before loadConfiguration()
if (testFixedCode(phone) != null)
{
    return SendResult.success("验证码已发送");
}

// verify(): after the empty checks, before acquireAttemptSlot(...)
String fixed = testFixedCode(phone);
if (fixed != null && fixed.equals(code))
{
    return true;
}
```

Plus one unit test in `SmsVerificationServiceTest`, covering four cases:
- With the variable unset, send and verify behave as today.
- With it set, the configured phone sends without the sender being called and verifies the fixed code twice.
- A wrong code for that phone still uses a slot.
- Another phone is unaffected.

Rollout belongs to the backend owner, via the `chengyin-deploy` path: set the variable on the TEST container
only, then redeploy TEST. Then put the same 6 digits in the chein-app secret `E2E_SMS_CODE`. With no code
sent, the cloud run also stops using Aliyun SMS quota.

Fallback if that change is refused: a pool of 16 TEST player phones (one per signed-in journey) avoids the
per-phone limits. It still needs a readable code per phone from the cloud, so it is not smaller.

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

- No flow has run on a Maestro Cloud device yet, because the account's trial or plan has not started.
- The flow upload itself was not observed: the guest run passed flow evaluation, then stopped at the trial prompt.
- Whether `E2E_SMS_CODE` reaches the login script in the cloud. That needs the backend change and a
  `journeys=all` run.
- Warm-cache build time is now known: 40 minutes, against 51 for the cold first build.
- Xcode Cloud itself. No workflow was created and no build was started.
