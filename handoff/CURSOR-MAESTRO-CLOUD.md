# Cursor lane: run the player Maestro suite in the cloud (parallel)

Worktree `~/chein-cur-maestro`, branch `cursor/maestro-cloud` (from `origin/swift/cheinui-only`). Push after every commit.
Never use `/Volumes/iOS_Dev_Drive`. **Do not run xcodebuild or boot simulators locally** (the Mac is shared).

Goal (owner approved 12-17): run the 18 player journeys in `e2e/maestro/` on many cloud iOS simulators at once,
so the full functional pass takes minutes, not an hour on one local simulator. Maestro Cloud first.

## Work
1. Read `e2e/maestro/*.yaml` and the QA brief (`git show origin/qa/player-functional:handoff/LANE-QA-PLAYER.md`)
   and the newest flows on `origin/qa/player-functional` (the QA lane is fixing them; take its versions).
2. New workflow `.github/workflows/maestro-cloud.yml` (workflow_dispatch, input `ref`):
   - job 1 on `macos-26` (GitHub-hosted, same as `cheinui-compile.yml`): generate project, build the Debug
     **simulator** app (`CODE_SIGNING_ALLOWED=NO`, arm64), zip `Questify.app`, upload as artifact. Reuse the
     DerivedData cache pattern from `cheinui-compile.yml`.
   - job 2 on `ubuntu-24.04`: install Maestro CLI, `maestro cloud --api-key "$MAESTRO_CLOUD_API_KEY"
     --app-file Questify.app.zip --flows e2e/maestro/ --env E2E_TEST_HOST=<TEST host> ...` with the launch
     argument `--e2e-test-host https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech` (TEST backend only — never
     production). Pick a device/OS pair that `maestro cloud` lists for iOS. Fail the job on any failed flow and
     upload the results.
   - If flows rely on local-only pieces (Redis OTP bridge on the Mac, GPX files, `xcrun simctl` steps), list
     them and make cloud-safe variants or tag them `local-only` and exclude that tag in the cloud run.
3. Secrets needed: `MAESTRO_CLOUD_API_KEY` (owner must add it — do not create or guess one). Write the exact steps
   for the owner in `handoff/CURSOR-MAESTRO-CLOUD-REPORT.md`.
4. Validate YAML with `maestro check-syntax` if available, and actionlint if available. You cannot run the
   workflow without the secret; dispatch job 1 only (`gh workflow run ... `) to prove the build artifact works.
5. Also write `docs/release/XCODE-CLOUD.md`: the owner's 10-minute steps to enable Xcode Cloud for this app
   (App Store Connect → Xcode Cloud, workflow building `Questify` on `native/launch-1217`, archive + TestFlight
   internal), with the `ci_scripts/ci_post_clone.sh` it needs (generate project). Add that script.
