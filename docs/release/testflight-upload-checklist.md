# TestFlight upload checklist · TestFlight 上传清单

Rewritten 2026-12-26 from the code on `ui/batch-1222-b34`. Every fact names its file. Older pages in
`docs/release` (`TESTFLIGHT.md`, `testflight-internal.md`, `release-checklist.md`) are history; where they differ,
this page and the named files win.

Who does each step: **[owner]** the account owner, **[lead]** the build lead, **[auto]** a script or workflow.
Nobody uploads, and no workflow is started for an upload, until the owner has said yes for this exact commit and
build number (step 6).

## 1. Pick the commit · 选定提交

- [ ] **[lead]** Write down the full commit hash to ship. Every later step uses this one commit; a new commit
      restarts at step 1.
- [ ] **[lead]** These must be green **on that commit** (a green run on an older commit does not count):

| Check | Where it runs | File |
|---|---|---|
| App compile (Debug, simulator) | job `app` of *CheinUI compile check*, or job `debug-build` of *iOS CI* | `.github/workflows/cheinui-compile.yml`, `.github/workflows/ios-ci.yml` |
| Release compile | job `release` of *Fixture world check* (also greps the product for fixture code); job `platforms` of *Current native checks* builds Release for a device | `.github/workflows/fixture-world-check.yml`, `.github/workflows/native-ios.yml` |
| Contract limit | *contract-check ratchet*: failures + errors at or below `RATCHET` | `.github/workflows/contract-ratchet.yml` |
| Core | job `core` (macOS) of *iOS tests (GitHub-hosted)*; `core-linux` is an early signal only | `.github/workflows/ios-tests-hosted.yml` |
| App tests, shards 01–04 | job `appunit`, schemes `QuestifyAppUnitTests-Shard01` … `-Shard04` (or Xcode Cloud *Release tests*) | `.github/workflows/ios-tests-hosted.yml`, `docs/ci/xcode-cloud-setup.md` |
| CheinUI | job `cheinui` of *iOS tests (GitHub-hosted)* | `.github/workflows/ios-tests-hosted.yml` |
| Pictures | *Host parity shots*, blank gate verdict green | `.github/workflows/host-parity-shots.yml` |

  Merges into `ui/batch-1222-b34` carry `[skip ci]`, and most of these workflows run only by dispatch or on other
  branches, so the build lead checks each one for the hash and asks before dispatching a Mac workflow.
- [ ] **[lead]** On a checkout of the commit, all of these print PASS (Linux is enough):
  `python3 -B tools/check_scaffold.py`, `tools/check_release_config.py`, `tools/check_release_preflight.py`,
  `tools/check_release_excludes.py`, `tools/check_release_sample_data.py`, `tools/check_design_fixture_release_exclusion.py`,
  `tools/check_privacy_manifest.py`, `tools/check_info_plist_usage.py`, `tools/check_l2_environment_configs.py`.
  `scripts/release/preflight.sh` runs most of them and stops the archive when one fails.

## 2. Version and build number · 版本号与构建号

- [ ] **[lead]** Read the pair: `python3 -B tools/bump_version.py` (prints `MARKETING_VERSION` and
      `CURRENT_PROJECT_VERSION` from `Config/Base.xcconfig`; today `1.0.0` and `24`).
- [ ] **[owner]** Decides the build number: one higher than the newest build in TestFlight (`docs/release/version-scheme.md`
      rules 4–6). The version stays `1.0.0`.
- [ ] **[lead]** For a Mac archive: commit the new number with
      `python3 -B tools/bump_version.py --apply --marketing 1.0.0 --build <n>`. The pair lives only in `Config/Base.xcconfig`;
      `tools/archive_unsigned.py` rejects a second assignment in a local xcconfig.
- [ ] **[owner]** For Xcode Cloud *TestFlight internal*: set App Store Connect → Xcode Cloud → Settings → Build Number
      above the newest TestFlight build. Xcode Cloud writes its own `CFBundleVersion`.
      **[auto]** `ci_scripts/ci_post_clone.sh` stops the run when that number is not above the committed
      `CURRENT_PROJECT_VERSION`.

## 3. Developer account: signing and capabilities · 开发者账号：签名与能力

All done by the **[owner]** in the Apple developer account; nothing of it is committed.

- [ ] App ID `com.chengyinhub.chengyinApp` (`Config/Release.xcconfig`) and the widget extension
      `com.chengyinhub.chengyinApp.LiveActivity` (`tools/generate_project.py`, `$(inherited).LiveActivity`) exist,
      under the team in `Config/Release.xcconfig` `DEVELOPMENT_TEAM`.
- [ ] Signing is automatic (`Config/Base.xcconfig` `CODE_SIGN_STYLE = Automatic`; `scripts/release/archive.sh`
      exports with `signingStyle` automatic; Xcode Cloud uses its cloud-managed certificate).
- [ ] Capabilities on the app ID, matching `Config/Questify.entitlements`:
      **Sign in with Apple**, **Push Notifications** (`aps-environment`), **App Groups** with
      `group.com.chengyinhub.chengyinApp`.
- [ ] Capability on the widget ID, matching `Config/QuestifyLiveActivity.entitlements`: **App Groups**, same group.
- [ ] **Associated Domains** is not needed: `Config/Base.xcconfig` has `QUESTIFY_ASSOCIATED_DOMAINS = NO`, so the
      build uses `Config/Questify.entitlements` (no `applinks`). Turn it on only together with that switch and the
      hosted AASA file.
- [ ] **WeatherKit** is not needed: `Config/OwnerValues.xcconfig` `CY_WEATHERKIT_ENABLED = NO`, no WeatherKit entitlement.
- [ ] **Declared Age Range** stays **out**. No entitlements file carries it, and nobody adds it, until the owner has
      switched the capability on for the App ID. The code asks the system only behind `canImport(DeclaredAgeRange)`
      and iOS 26 (`CheinUI/Sources/CheinRoute/CheinAgeRangeBridge.swift`); without the entitlement the age form is
      used (`App/CheinAgeGateLive.swift`). Adding it before the capability is on breaks signing.
- [ ] **[lead]** Do not commit a team change, certificate, profile or key, and discard any change Xcode makes to
      `Questify.xcodeproj` (it is generated by `tools/generate_project.py`). The repository is public.

## 4. Export compliance · 出口合规

- [ ] **[auto]** `Config/Info.plist` has `ITSAppUsesNonExemptEncryption = false`, so App Store Connect does not ask.
- [ ] **[owner]** If it asks anyway: only exempt encryption (HTTPS through the system, CryptoKit for the app's own
      local data); no proprietary algorithm. `Config/Info.plist` has no App Transport Security exception
      (`tools/check_info_plist_usage.py`).

## 5. Privacy manifest and permission texts · 隐私清单与权限说明

- [ ] **[auto]** `Resources/PrivacyInfo.xcprivacy` (app) and `LiveActivityWidget/PrivacyInfo.xcprivacy` (widget) are in
      the bundle (`tools/generate_project.py`). `tools/check_privacy_manifest.py`: tracking off, 17 collected data
      types, 3 required-reason API categories, all matched to the source.
- [ ] **[auto]** Permission texts: camera, location when in use, microphone, motion in `Config/Base.xcconfig`
      (`INFOPLIST_KEY_NS…UsageDescription`); add-to-Photos in `Config/Info.plist`. No Always-location key; background
      location only through `UIBackgroundModes` `location` during a walk or run the player started.
      `tools/check_info_plist_usage.py` checks each is used and translated (en, zh-Hans).
- [ ] **[owner]** App Store Connect App Privacy answers match the 17 types of the manifest.

## 6. What Release leaves out, and what stays off · Release 不包含与保持关闭的内容

- [ ] **[auto]** No sample data or fixtures: `tools/generate_project.py` puts design fixtures, `Resources/DebugFixtures`
      and `handoff/fixtures/fixture-*.json` in the Release `EXCLUDED_SOURCE_FILE_NAMES`; `tools/check_release_excludes.py`,
      `tools/check_release_sample_data.py` (no new finding over its baseline) and `tools/check_design_fixture_release_exclusion.py`
      read the Release projection; the *Fixture world check* `release` job greps the built product.
- [ ] **[auto]** No test server: `Config/Release.xcconfig` pins the production host and realm `cn-prod` after every
      include, so a local xcconfig cannot change them; the city-game test region is set for Debug only
      (`Config/Base.xcconfig`). The *Release Identity Gate* build phase (`tools/generate_project.py`) stops a Release
      build with an empty or placeholder host, realm or bundle id.
- [ ] **[auto]** Every payment off: `Core/ReleaseCommerce.swift` `v1NoPurchase = true` closes payment, payout,
      withdrawal and virtual goods in every Release build (`App/ReviewedAreaSwitch.swift`). Passes are not sold: pass pay
      sends only while payment is on (`Core/PlatformPass.swift`). Refunds of what a player already has stay open.
      The `Config/*.storekit` files are not in the generated project. WeChat and Alipay stay off
      (`QUESTIFY_WECHAT_SDK_APPROVED = 0`, empty `QUESTIFY_ALIPAY_APP_SCHEME`, `Config/Base.xcconfig`).
- [ ] **[auto]** Password sign-in is compiled out of Release (`App/LoginView.swift`). Topic self-play sign-up is hidden
      (`Config/Release.xcconfig` empties `QUESTIFY_SIGNUP_NOTICE_URL`).
- [ ] **[lead]** City games: open only in a TestFlight-channel archive (`RELEASE_CHANNEL=testflight` in
      `scripts/release/archive.sh`, or Xcode Cloud *TestFlight internal*, which marks the export internal-only).
      The committed `Config/Release.xcconfig` keeps `QUESTIFY_CITY_GAMES_PREVIEW = NO`.

## 7. Owner's yes, then archive and upload · 业主同意后再归档上传

- [ ] **[lead]** Send the owner: the commit hash, the build number, the list from step 1 with links, and the open
      points of this page.
- [ ] **[owner]** Says yes for that hash and build number. Without it, stop here.
- [ ] **[owner]** Either starts Xcode Cloud *TestFlight internal* on the commit (`docs/ci/xcode-cloud-setup.md`), or on
      the owner's Mac runs `scripts/release/archive.sh` with the TestFlight channel and then `scripts/release/upload.sh`
      (both refuse to run without their explicit confirmation variable).
- [ ] **[auto]** `scripts/release/archive.sh` / `ci_scripts/ci_post_xcodebuild.sh` stop when the archived app does not
      carry `QuestifyCityGamesPreview = YES` or lacks the `games` folder.
- [ ] **[auto]** App Store Connect sends "has completed processing"; the build shows under TestFlight → iOS Builds.

## 8. First tester: the owner alone · 首位测试者：仅业主

- [ ] **[owner]** Internal group with only the owner. No other tester, group or automatic distribution yet.
- [ ] **[owner]** On the first signed build: one real **Sign in with Apple**. Only after it works does anyone else
      get the build.

## 9. What to check on the phone first · 手机上先查什么

**[owner]**, in this order:

1. Install from TestFlight; the app is called **Chein** (`INFOPLIST_KEY_CFBundleDisplayName`); the usage-consent gate shows.
2. Settings → About: version 1.0.0 and the build number from step 2.
3. Sign in with Apple (real account), then sign out; phone-code sign-in; no password sign-in.
4. Permission prompts in the phone's language when used: location, camera, microphone, motion, add to Photos.
5. Start a roam walk, lock the phone two minutes: route keeps recording, location indicator shows, ending the
   walk stops it. The Live Activity shows on the Lock Screen.
6. No buy or pay button anywhere: passes, tickets that cost money, templates.
7. No merchant center, no AI, no sharing with nearby players.
8. City games open while signed in (TestFlight channel only).
9. Account deletion entry is in Settings (do not finish it on a real account).

## 10. How to go back · 如何回退

- [ ] **[owner]** A bad build: App Store Connect → TestFlight → the build → **Expire Build**. Testers keep the
      previous build only if it has not expired.
- [ ] **[lead]** Fix on a new commit or revert the merge on the branch (no force-push), then restart at step 1 with a
      build number higher than the expired one: a number cannot be used twice.
- [ ] **[owner]** To stop Xcode Cloud: disable the workflow (`docs/ci/xcode-cloud-setup.md`, "Turning it off").
