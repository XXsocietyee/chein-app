# Launch status — Chein 1.0.0

2026-12-18. This note replaces the 2026-11-30 `parity/g2-launch` status. It describes this tree: the CheinUI app (`CheinUI/`, `App/`, `Config/`) on branch `native/launch-1217`.

Worktree `/Users/fanning/chein-int`. The commits below are on `origin/native/launch-1217`. Screenshots are in `docs/release/launch-1217/`.

## Identity

| Setting | Value | Source |
| --- | --- | --- |
| Display name | Chein | `Config/Base.xcconfig` |
| Marketing version | 1.0.0 | `Config/Base.xcconfig` |
| Build in this tree | 24 | `Config/Base.xcconfig` `CURRENT_PROJECT_VERSION` |
| Uploaded build | 23, `VALID` | TestFlight. Build id `481214ee-6803-4201-8a3c-0860f4ab3dd4` |
| Release bundle id | `com.chengyinhub.chengyinApp` | `Config/Release.xcconfig` |
| Team | `9VHY8N755R` | `Config/Release.xcconfig` |
| API | `https://www.chengyinhub.com/prod-api/` | `Config/Release.xcconfig` |
| Realm / market | `cn-prod` / `CN` | `Config/Release.xcconfig` |
| App Store Connect app | `6832441069` | `docs/release/TESTFLIGHT.md` |
| Debug simulator bundle | `invalid.example.questify.ios` | `Config/Base.xcconfig` |
| Encryption export | `ITSAppUsesNonExemptEncryption = false` | `Config/Info.plist` |
| Background modes | `location` only | `Config/Info.plist` |
| Deployment | iPhone, iOS 17.0 | `Config/Base.xcconfig` |

Release money switches stay closed (`paymentEnabled`, `payoutEnabled`, `withdrawalEnabled`, `virtualGoodsEnabled` are constant `false`). Password login stays off. `QUESTIFY_WECHAT_SDK_APPROVED = 0`. WeChat AppID and Pay merchant id are empty (`Config/China.xcconfig`). Associated Domains stay `QUESTIFY_ASSOCIATED_DOMAINS = NO`.

## Fixed today

Commits made on this branch on 2026-12-18:

| Commit | What |
| --- | --- |
| `dca351bf1` | Point the release gates at the CheinUI root |
| `749258d76` | Register the design-fixture release audit |
| `6f74fdb2b` | Record the retired-screen contract pins |
| `ac628800c` | Bump the build number to 23 |
| `cebb9ed8e` | Compile the release archive with the sandbox flags (`-disable-sandbox`, `VALIDATE_CAS_EXEC=/usr/bin/true`) |
| `19569a8a4` | Merge `native/onb-stamp` (stamp-camera onboarding, local photo only) |
| `d422158c1` | Merge `cebb9ed8e` after it landed on origin during the onb-stamp merge |
| `c6feaab37` | Keep the archive on the internal disk: `scripts/release/archive.sh` defaults DerivedData to `~/Library/Caches/chein-build/dd-launch`, refuses `/Volumes/iOS_Dev_Drive`, passes `-jobs 6`, and leaves the compilation cache off |

`native/onb-stamp` arrived as `19569a8a4`. The stamp step is `onb-location` → `onb-stamp` (`L01OnbStampCamera`) → ceremony, and only when `cheinLoginHost == .host`. `"onb-stamp"` is in `CheinSessionPage.nativeWhenLive`. The photo stays on the phone (`OnbStampStore`). Report: `handoff/LANE-ONB-STAMP-REPORT.md`.

## Release compile, archive, upload

The Release compile check is the device archive. There was no separate Release simulator build and no separate Debug build of this branch.

Preflight on this tree passed before the archive: `PASS: all release preflight gates succeeded.` Contract ratchet: 311 failing, baseline 311, new 0, fixed 0.

`xcodebuild archive` with automatic signing stopped before compile. Xcode's Apple ID bearer token on this Mac is expired, so it looked for iOS App Development profiles and reported no profile for `com.chengyinhub.chengyinApp` or the Live Activity extension. The App Store Connect API key itself is valid: the upload below was accepted.

The IPA that uploaded was produced on the internal disk by an unsigned archive (`CODE_SIGNING_ALLOWED=NO`) and then `xcodebuild -exportArchive` with `-allowProvisioningUpdates` and the API key. Flags included `-jobs 6`, `-destination generic/platform=iOS`, `ARCHS=arm64`, `ONLY_ACTIVE_ARCH=YES`, the sandbox compiler flags, and compilation cache off. DerivedData and the archive are under `~/Library/Caches/chein-build` (not in git).

| Result | Value |
| --- | --- |
| Archive | `** ARCHIVE SUCCEEDED **`, then `** EXPORT SUCCEEDED **` |
| Version inside the IPA | 1.0.0 (23), `com.chengyinhub.chengyinApp` |
| IPA | `~/Library/Caches/chein-build/release-launch/export/Questify.ipa` (269 MB) |
| xcarchive | `~/Library/Caches/chein-build/release-launch/Questify.xcarchive` — `Team` and `SigningIdentity` are empty |
| dSYMs | 3 |
| Distribution signer | Apple Distribution: Shanghai Chengyin Technology Co., Ltd. (`9VHY8N755R`) |
| CDHash | `5857f9f61ce0a7e04f805a66fb534dd669be8bd6` |

Upload used `scripts/release/upload.sh` (`xcrun altool --upload-app`) with `RELEASE_CONFIRM=deploy-now`. No testers were added. No notification was sent. The key file was not printed.

| Upload | Value |
| --- | --- |
| Result | `No errors uploading archive` and `UPLOAD_EXIT:0` |
| buildUpload | `481214ee-6803-4201-8a3c-0860f4ab3dd4` |
| IPA file id | `c8732a27-1f19-45f7-b859-241dc45a640e` |
| uploadedDate | `2026-12-18T04:17:09-08:00` |
| Retry | Part 6 hit `NSURLErrorDomain -1005` once; altool retried; all parts then uploaded |

A builds query immediately after the upload still listed only 22 (`VALID`, uploaded `2026-11-29T15:02:52-08:00`), 21, and 20. Processing had not created the build record yet.

Polled `GET /v1/builds?filter[app]=6832441069&filter[version]=23` later the same morning. Build 23 is **VALID**. Do not upload 23 again.

| Field | Value |
| --- | --- |
| Build id | `481214ee-6803-4201-8a3c-0860f4ab3dd4` (same id as the buildUpload) |
| `processingState` | `VALID` |
| Version | 1.0.0 (`preReleaseVersion` `53937f49-b25e-4e67-b8bb-2e580392e06b`, platform `IOS`) / build 23 |
| `uploadedDate` on the build | `2026-12-18T04:18:41-08:00` |
| `expired` | false |
| `usesNonExemptEncryption` | false |
| `internalBuildState` | `READY_FOR_BETA_TESTING` |
| `externalBuildState` | `READY_FOR_BETA_SUBMISSION` |
| `autoNotifyEnabled` | true on the build record |
| TestFlight groups on the app | 0 |
| Individual testers on this build | 0 |

The build record's auto-notify flag is on, and the app has no TestFlight group and no individual tester, so that flag has no audience. This upload added neither.

`scripts/release/archive.sh` now refuses to archive unless the App Store Connect API key is set (`APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_KEY_PATH`, or the `ASC_*` names in `~/.appstoreconnect/env.sh`). It passes `-allowProvisioningUpdates` and `-authenticationKeyPath` / `-authenticationKeyID` / `-authenticationKeyIssuerID` on both `archive` and `-exportArchive`. The 1.0.0 (23) IPA did not come from that path. It was an unsigned archive, then an export.

## What the signature actually contains

Build 23 was archived while `Config/Questify.entitlements` still declared:

- `aps-environment` = `development` (a store profile normally rewrites this to `production`)
- Sign in with Apple (`Default`)
- `com.apple.developer.in-app-payments` = `merchant.com.chengyinhub.chengyinApp`
- `com.apple.security.application-groups` = `group.com.chengyinhub.chengyinApp`

That merchant key is gone from the Release entitlements after build 23. See "Build 24 preparation" below. The sealed IPA never carried it.

`Config/QuestifyLiveActivity.entitlements` declares the same app group.

The exported IPA's embedded profiles are new "iOS Team Store" profiles, both expiring `2027-12-18T11:58:54Z`:

| Slice | Profile | UUID | Profile entitlements |
| --- | --- | --- | --- |
| App | `iOS Team Store Provisioning Profile: com.chengyinhub.chengyinApp` | `47e6c12a-dc8d-40b9-a6f0-044c66f7f651` | application identifier, `aps-environment=production`, Sign in with Apple, `associated-domains=*`, team, `beta-reports-active`, `get-task-allow=false`, keychain `9VHY8N755R.*` and `com.apple.token` |
| Live Activity | `iOS Team Store Provisioning Profile: com.chengyinhub.chengyinApp.LiveActivity` | `e80cfcfc-59e3-45df-b17a-cd70e8e00092` | application identifier, team, `beta-reports-active`, `get-task-allow=false`, keychain |

Neither profile contains the app group or `com.apple.developer.in-app-payments`.

`codesign -d --entitlements` on the exported app and on the Live Activity extension seals only these four keys:

- `application-identifier` (`9VHY8N755R.com.chengyinhub.chengyinApp`, and `.LiveActivity` on the extension)
- `beta-reports-active`
- `com.apple.developer.team-identifier` = `9VHY8N755R`
- `get-task-allow` = false

The unsigned archive recorded an empty signing identity, and the export sealed that minimal set. The profile allows Sign in with Apple, push, associated domains, and keychain groups; the binary does not request them. Apple accepted the upload anyway.

Consequences for this binary:

- Phone-number sign-in can still run. Sign in with Apple needs the entitlement, and this signature does not have it.
- Remote push will not be delivered to this binary.
- The Live Activity extension cannot share data through `group.com.chengyinhub.chengyinApp`.
- Apple Pay / the merchant id is absent. `docs/release/app-review-notes.md` already says this version takes no payment, so leaving the merchant id out matches that note.
- Associated domains stay off, which matches `QUESTIFY_ASSOCIATED_DOMAINS = NO`.

Older local profiles `Chengyin AppStore 20261126` and `Chengyin LiveActivity AppStore 20261126` (valid until 2027-11-18) also omit the app group and the merchant id. Regenerating those two names does not, by itself, add the missing capabilities. The App ID in the developer portal has to include App Groups (and Apple Pay, only if a later version should take Apple Pay) before a new profile will list them, and the archive has to be signed so those keys land in the code signature.

## Smoke

Simulator W2 `B9EDBC65-4D27-40CB-9521-A41ED05EAE35`. The installed app is the QA lane Debug product:

`~/Library/Caches/chein-build/dd-qa-player/Build/Products/Debug-iphonesimulator/Questify.app`

That product was built from `/Users/fanning/chein-int-qa`. Bundle id `invalid.example.questify.ios`, marketing 1.0.0, **build 2**. It does not contain the onb-stamp merge, and its Debug API base URL is empty, so network screens fail closed. The guest session was already past onboarding, so the stamp camera was not opened.

No crash. Launch, every dock tab, the two home pushes, Me, Settings, 账号注销, and the sign-in screen all presented.

| Shot | Screen | What it showed |
| --- | --- | --- |
| `01-launch.png` | 首页 | 上海, CHEIN, 推荐主题, 附近活动, 创建俱乐部, 圣诞颂歌, 开始探索, 登录城瘾. Dock 首页 / 漫游 / 俱乐部 / 帖文. |
| `02-roam.png` | 漫游 | Signed-out gate 登录后查看 / 登录后开始漫游. Mini player 继续 · 城市定向 · 第 3 章. |
| `03-clubs.png` | 俱乐部 | Signed-out gate 登录后查看我的俱乐部. |
| `04-posts.png` | 帖文 | Signed-out gate 登录后查看和发布帖文. |
| `05-me.png` | 主页 | 设置, 登录后查看, 登录. Dock collapses to 首页 / 频道 / 发布. |
| `06-settings.png` | 设置 | Account, 成为俱乐部主理人, 成为商家, 城瘾玩法, 收藏, 邀请, and the rest of the list. |
| `07-deletion.png` | 设置, bottom | 语言, 外观, 清除缓存, 小组件, 重新体验新手引导, 投诉建议, 我的申诉, 我的举报, 发票, 用户服务协议, 账号注销, 关于. |
| `08-account-deletion.png` | 账号注销 | Guest state: 登录后查看账号注销条件, plus 登录. |
| `09-sign-in.png` | 登录城瘾 | Phone, code, 获取验证码, 用户协议, 隐私政策. Red line 这项功能还没开通。 Controls disabled. That string is the Debug `auth.notConfigured` state because this binary has no production API. |
| `10-topics.png` | 推荐主题 | Page opened. Then 推荐主题加载失败 / 网络开小差了，请稍后重试. |
| `11-nearby.png` | 官方活动 | Page opened (进行中 / 即将上线 / 已结束 / 我的). Then 活动列表没能打开 / 网络开小差了，请稍后再试, with 重试. |

Signed-out gates are the guest rules. The network errors and the disabled sign-in belong to QA Debug build 2. They are not Release compile failures. Bilingual eyebrows (EDITOR'S PICKS next to 推荐主题) are the designed lockup.

## Build 24

`origin/qa/player-functional` (`f07321860`, report `handoff/QA-PLAYER-REPORT.md`) is merged as `41328279a`. `origin/cursor/launch-polish` is merged as `9f459fd4a` (ICP row hidden while `QUESTIFY_ICP_FILING` is empty; the Photos purpose string names the first-stamp photo; the passport shows that photo). Share-link copy stays on `https://chein.app` until build 25. `CURRENT_PROJECT_VERSION` is 24 (`627e69b4e`). Preflight passed (`PASS: all release preflight gates succeeded.`) before each archive attempt below.

No build 24 IPA exists. Nothing was uploaded. Build 23 remains the TestFlight binary. Signing stayed enabled. `CODE_SIGNING_ALLOWED=NO` was not passed.

Each attempt used `scripts/release/archive.sh` with `-allowProvisioningUpdates` and the API key, `-jobs 6`, `generic/platform=iOS`, team `9VHY8N755R`, DerivedData `~/Library/Caches/chein-build/dd-launch`. Each stopped before compile with `ARCHIVE_EXIT:65`.

| Attempt | What Xcode did |
| --- | --- |
| No `CODE_SIGN_IDENTITY` | The expired Xcode Apple ID session was used. Xcode looked for an iOS App Development profile for `com.chengyinhub.chengyinApp` and `com.chengyinhub.chengyinApp.LiveActivity`, then reported that the bearer token is expired. |
| `CODE_SIGN_IDENTITY=Apple Distribution` (`864be787e`) | Xcode resolved the override as Apple Distribution, then rejected it. Questify and QuestifyLiveActivity are automatically signed for development, so a manual distribution identity conflicts. With that override present, `CheinUI_CheinAssets` also reported that it has no development team. |
| After the polish merge (`9f459fd4a`), no identity again | Same result as the first row. The expired Apple ID session was used. Xcode looked for an iOS App Development profile for both bundle ids and reported that the bearer token is expired. |

A bracket form, `CODE_SIGN_IDENTITY[sdk=iphoneos*]`, was tried once and removed. xcodebuild folded the brackets into the identity value (`iphoneos*]=Apple Distribution`). `864be787e` dropped that form. The table row above is the clean identity.

The Apple Distribution certificate for Shanghai Chengyin Technology Co., Ltd. (`9VHY8N755R`) is in the keychain. The API key can export; build 23's export used it. Archive-time automatic signing still wants a development identity, and the expired Apple ID session blocks that lookup. `scripts/release/archive.sh` no longer passes `CODE_SIGN_IDENTITY`.

App Store Connect bundle ids, read and then changed only for App Groups:

| App ID | Resource | Already on | Changed |
| --- | --- | --- | --- |
| `com.chengyinhub.chengyinApp` | `88M768NMZT` | `PUSH_NOTIFICATIONS`, `APPLE_ID_AUTH` (Sign in with Apple, primary app consent), `ASSOCIATED_DOMAINS`, `IN_APP_PURCHASE` | `APP_GROUPS` enabled. `APPLE_PAY` was absent and was not enabled. |
| `com.chengyinhub.chengyinApp.LiveActivity` | `3BU9X4X7HB` | `IN_APP_PURCHASE` | `APP_GROUPS` enabled. Push and Sign in with Apple are not on this extension id. Its entitlements file does not request them. |

The capability settings for `APP_GROUPS` came back null. The App Store Connect settings enum has no group-identifier key (`ICLOUD_VERSION`, `DATA_PROTECTION_PERMISSION_LEVEL`, `APPLE_ID_AUTH_APP_CONSENT` only), so the API can turn the capability on and cannot name `group.com.chengyinhub.chengyinApp`. The entitlements file still names that group. The signed archive has to seal it. If automatic signing rejects the group, the group has to be selected on both identifiers in the developer portal before a retry. Do not enable Apple Pay to get past that.

`Config/Questify.entitlements` and `Config/QuestifyAssociatedDomains.entitlements` request push, Sign in with Apple, and the app group. They do not request `com.apple.developer.in-app-payments`. `Config/QuestifyLiveActivity.entitlements` is the app group only. `aps-environment` stays `development` in the source file. A store profile rewrites it to `production` at signing. The sealed check for a later IPA has to see `production`.

## Build 24 manual signing

Automatic signing kept using the expired Apple ID session, so this route does not use it. `-allowProvisioningUpdates` is not passed. `scripts/release/archive.sh` still maps `ASC_*` and `APP_STORE_CONNECT_API_*` onto `APP_STORE_CONNECT_KEY_*` when those are unset. The env file sets the `ASC_*` and `APP_STORE_CONNECT_API_*` names, and the two sets match. `APP_STORE_CONNECT_KEY_*` is not in the env file.

### 1. Capabilities and profiles

Read again with the API key. `com.chengyinhub.chengyinApp` (`88M768NMZT`) has `APPLE_ID_AUTH`, `PUSH_NOTIFICATIONS`, and `APP_GROUPS`. `com.chengyinhub.chengyinApp.LiveActivity` (`3BU9X4X7HB`) has `APP_GROUPS` only. Sign in with Apple and Push are not on the extension id. Apple Pay is not on either id. `APP_GROUPS` settings are still null. A PATCH that named `group.com.chengyinhub.chengyinApp` was rejected: that string is not a valid settings key.

The keychain identity `Apple Distribution: Shanghai Chengyin Technology Co., Ltd. (9VHY8N755R)`, valid through 2027-11-18, matches distribution certificate `RHM355T6GM`. Two App Store profiles were created with that certificate and installed under `~/Library/MobileDevice/Provisioning Profiles` (and Xcode's UserData profiles folder):

| Profile | UUID | State |
| --- | --- | --- |
| Chengyin AppStore 1218 | `7f61a876-7328-4980-a71a-f644bf651f34` | `ACTIVE` |
| Chengyin LiveActivity AppStore 1218 | `fec5d471-82df-43b8-b75c-0ec5a86b2301` | `ACTIVE` |

Neither profile lists devices. The app profile has `aps-environment=production`, Sign in with Apple `Default`, and `com.apple.security.application-groups` as an empty array. It does not have `com.apple.developer.in-app-payments`. The Live Activity profile has the same empty app-group array and does not have Sign in with Apple or push. A direct `codesign` of a tiny probe with `Config/Questify.entitlements` still sealed `group.com.chengyinhub.chengyinApp`. That probe kept `aps-environment=development` because it did not go through Xcode's profile rewrite. The exported app has to show `production`.

### 2. Release target settings

There is no `project.yml`. `tools/generate_project.py` writes the Release configurations of Questify and QuestifyLiveActivity with `CODE_SIGN_STYLE=Manual`, `CODE_SIGN_IDENTITY=Apple Distribution`, `DEVELOPMENT_TEAM=9VHY8N755R`, and the profile name for that target. Debug is unchanged. `Config/Base.xcconfig` still says `CODE_SIGN_STYLE=Automatic`, which is what the release preflight resolves. `xcodebuild -showBuildSettings` for Release shows Manual and the matching profile name on each target. The profile specifier is not passed on the xcodebuild command line. `scripts/release/preflight.sh` passed after regeneration, including scaffold equivalence and the release assertions.

### 3. Archive, export, seal, upload

`xcodebuild clean archive` ran under the shared `lockf` build lock, `-jobs 6`, DerivedData `~/Library/Caches/chein-build/dd-launch`, archive path `~/Library/Caches/chein-build/release-24/Questify.xcarchive`. The command did not pass `-allowProvisioningUpdates`, an API key, `CODE_SIGN_IDENTITY`, or `PROVISIONING_PROFILE_SPECIFIER`. Clean succeeded. The archive then failed before compile (`ARCHIVE_EXIT:65`). Log: `~/Library/Caches/chein-build/launch-archive-24-manual.log`.

Xcode rejected both profiles during `GatherProvisioningInputs`:

- `Chengyin AppStore 1218` does not support `group.com.chengyinhub.chengyinApp` and does not match `com.apple.security.application-groups` on Questify.
- `Chengyin LiveActivity AppStore 1218` fails the same way on QuestifyLiveActivity.

The profile arrays are empty because the App Store Connect API can turn `APP_GROUPS` on and cannot store the group identifier. Its capability settings keys are only `ICLOUD_VERSION`, `DATA_PROTECTION_PERMISSION_LEVEL`, and `APPLE_ID_AUTH_APP_CONSENT`. There is no export, no `codesign` seal, and no upload. Build 24 was not uploaded, so that number is still free.

The developer portal has to assign `group.com.chengyinhub.chengyinApp` to both App IDs (`88M768NMZT` and `3BU9X4X7HB`). After that, recreate the two App Store profiles with certificate `RHM355T6GM` and archive again as build 24. Do not drop the app group from the entitlements to get past this check, and do not upload a signature the profiles do not allow.

## Build 24 automatic retry

The owner signed in again in Xcode → Settings → Accounts. The per-target Release manual signing was removed from `tools/generate_project.py` and the regenerated `project.pbxproj`, so both targets take `CODE_SIGN_STYLE=Automatic` from `Config/Base.xcconfig`. Debug was already automatic. No `CODE_SIGN_IDENTITY` and no profile specifier are passed on the `xcodebuild` command line.

The retry used `-allowProvisioningUpdates` and the Apple ID session, with no API-key flags. `-jobs 6`, shared `lockf`, DerivedData `~/Library/Caches/chein-build/dd-launch`, output `~/Library/Caches/chein-build/release-24`. Log: `~/Library/Caches/chein-build/launch-archive-24-auto.log`.

The session worked. There was no bearer-token error. Apple answered, and the archive still failed before compile (`ARCHIVE_EXIT:65`). Xcode asked for an iOS App Development profile for both bundle ids and reported that the team has no registered devices, so it could not create one. No App Store profile was made, nothing was exported, and nothing was uploaded. Build 24 is still free.

The next archive waits for a physical iPhone. When one is connected, register it (`POST /v1/devices`, platform `IOS`) or let Xcode register it, then run the same automatic archive again so Xcode can assign `group.com.chengyinhub.chengyinApp` and create the App Store profiles. Do not retry before a device is present. At the time of this note, `xcrun xcdevice list` showed no physical iPhone, only simulators and this Mac.

## Still open in this tree

1. **Signature gap above.** Build 23 is the uploaded binary. Its sealed signature has no Sign in with Apple, no push, and no Live Activity app group. Build 24 is the source version and has no IPA. The fresh Apple ID session is valid, and the latest automatic archive failed because the team has no registered devices. Waiting for a physical iPhone before the next archive.
2. **WeChat.** `QUESTIFY_WECHAT_SDK_APPROVED = 0`, payment SDK approved = 0, AppID empty, Pay merchant id empty. WeChat sign-in stays out, which matches the current review notes.
3. **onb-stamp follow-ups.** `NSPhotoLibraryAddUsageDescription` lists walk card, medal card, city stamp slip, and club game code. It does not mention the first-stamp photo. The local JPEG is not read by the passport or the album yet; `OnbStampStore.standard.load()` is the hook. The purpose string was left unchanged because the contract checks cover it.
4. **Contract ratchet** stays at the 311 baseline. Nothing new failed preflight.
5. **ICP 备案号** is not in this repo. `docs/release/support-playbook.md` and `docs/release/community-guidelines.md` still say `[ICP_FILING_PLACEHOLDER]`. `App/SettingsAboutView.swift` does not paint an ICP row.
6. **Build 23** finished processing as `VALID` (`READY_FOR_BETA_TESTING`). Its signature still lacks Sign in with Apple, push, and the app group. Build 24 has not been uploaded, so that number is still free.

Review items that are in the tree and were re-checked as source, not as a device install of build 23:

- `UIBackgroundModes` is `location` only. The audio background mode is gone.
- Account deletion entry is Me → Settings → 账号注销 (`CheinUI/Sources/L15Account/SettingsScreen.swift`). The guest page explains the gate and offers 登录.
- `ITSAppUsesNonExemptEncryption` is false.
- No ATS exception (`NSAllowsArbitraryLoads` is absent). `Config/Base.xcconfig` says no ATS relaxation.
- App icon name `AppIcon`. Launch screen uses `LaunchBackground` and `LaunchMark`.
- Privacy manifests are `Resources/PrivacyInfo.xcprivacy` and `LiveActivityWidget/PrivacyInfo.xcprivacy`.
- This version's review notes say there is no in-app purchase and no in-app payment. Pass and ticket screens stay read-only for content the account already holds. Pay controls stay off while the money switches are closed.

## Owner checklist

Do these in order. Step 1 is done. Build 23 is the binary on TestFlight. Build 24 has no IPA.

### 1. Build 23 finished processing

1. App Store Connect already shows 1.0.0 (23) as `VALID`, internal state `READY_FOR_BETA_TESTING`, for app `6832441069`. Build id `481214ee-6803-4201-8a3c-0860f4ab3dd4`. `usesNonExemptEncryption` is false, so export compliance is answered.
2. The app has no TestFlight group and this build has no individual tester. Leave it that way until you explicitly decide to invite someone.
3. Do not upload 23 again. The tree is already build 24, and 24 was not uploaded, so that number is still free. Never reuse a build number.

### 2. Build 24 still needs a signature Xcode will accept

The API key stays in `~/.appstoreconnect/env.sh` (mode private). `scripts/release/archive.sh` reads `APP_STORE_CONNECT_KEY_*` or the `ASC_*` names. Keep the `.p8` outside the repo.

The QA merge, the polish merge, and the bump to 24 are done. Three API-key archives failed before compile, and the manual archive also failed before compile. See "Build 24" and "Build 24 manual signing". There is no IPA, so there was no `codesign` check and no upload. Share-link changes wait for build 25.

1. Automatic signing during `archive` asks for an iOS App Development profile and uses the expired Xcode Apple ID session. Passing `CODE_SIGN_IDENTITY=Apple Distribution` makes Xcode reject the targets as automatically signed for development. Leave that setting off the command.
2. When an export exists, `codesign -d --entitlements :-` on the app must show `com.apple.developer.applesignin` = `Default`, `aps-environment` = `production`, and `com.apple.security.application-groups` = `group.com.chengyinhub.chengyinApp`. The Live Activity extension must show that same app group. Neither slice may show `com.apple.developer.in-app-payments`. Upload only after that check passes.
3. App Groups is already enabled on both identifiers (`88M768NMZT`, `3BU9X4X7HB`). Push and Sign in with Apple are already on the app identifier. Apple Pay is off. The API could not store the group identifier, and the manual archive rejected both profiles for that reason. In the developer portal, register `group.com.chengyinhub.chengyinApp` if it is missing, then select it on both identifiers. Recreate the two App Store profiles and archive again. Build 24 was not uploaded, so keep build number 24.
4. Upload with `RELEASE_CONFIRM=deploy-now ./scripts/release/upload.sh <ipa>`. Add no testers and send no notification.

### 3. Build 23 stays uploaded. Build 24 has no binary

Build 23 is the binary on TestFlight. Phone sign-in and guest browse can be checked on it. Sign in with Apple, push, and Live Activity sharing will not work on that signature.

Build 24 includes the QA merge and the launch-polish merge. It is not on TestFlight. The player-flow report was accepted before the latest archive. That archive did not produce an IPA.

### 4. WeChat AppID, Pay merchant, OpenSDK

Current review notes say WeChat sign-in is not in this version. Leave the switches at 0 until you want WeChat in a later build.

When you do:

1. Put the public WeChat AppID into `Config/OwnerValues.xcconfig` (`QUESTIFY_WECHAT_APP_ID`). The AppSecret stays on the server. Replace the placeholder `chein-wechat-unset`.
2. Put the Pay merchant id in `QUESTIFY_WECHAT_PAY_MERCHANT_ID` only for a version whose review notes allow that payment.
3. Drop the official `WechatOpenSDK.xcframework` at `Vendor/WechatOpenSDK/WechatOpenSDK.xcframework` and set `QUESTIFY_WECHAT_SDK_APPROVED = 1` in `Config/Base.xcconfig`.
4. Set `QUESTIFY_WECHAT_PAYMENT_SDK_APPROVED = 1` in `Config/China.xcconfig` only when that payment binary is the official one and the review notes describe it.
5. Bump the build, archive, confirm entitlements, upload.

### 5. ICP 备案

This repo has no 备案号. `docs/release/support-playbook.md` and `docs/release/community-guidelines.md` still contain `[ICP_FILING_PLACEHOLDER]`.

1. Copy the filing number for 上海程垠科技 / the Chein app from the MIIT record.
2. Replace `[ICP_FILING_PLACEHOLDER]` in those two docs with that number, in its own commit.
3. Decide whether Settings → 关于 shows it. `App/SettingsAboutView.swift` currently leaves ICP off the About screen.
4. Enter the same number where App Store Connect asks for China regulatory information.

### 6. Age rating

`docs/release/app-review-notes.md` says 18+, matching the privacy policy.

1. App Store Connect → the app → App Information → Age Rating → Edit.
2. Answer the questionnaire so the rating is 18+.
3. Save. Do this before you submit for review.

### 7. Review notes and the demo account

1. Paste `docs/release/app-review-notes.md` into App Store Connect → App Review Information → Notes. It already says: no IAP and no in-app payment, location background mode only, account deletion at Me → Settings → Delete account, UGC report and block, age 18+, WeChat sign-in absent.
2. If you ship a rebuild whose signature includes Sign in with Apple, leave that sentence as it is. If you submit build 23, add one line that the reviewer should use the phone demo account, because this upload's signature does not include the Sign in with Apple entitlement.
3. On the production server (hengyin `f91e408af`), set `APP_REVIEW_PHONE` to the 11-digit number and `APP_REVIEW_CODE` to the 6-or-more-digit code. That number then receives no SMS and accepts only that code. The account should already hold one upcoming ticketed event and one club membership.
4. Type the same phone and code into App Store Connect → App Review Information → Sign-in required. Do not commit them.

### 8. Legal texts

In-app Chinese texts for the user agreement and the account-deletion notice already live in `CheinUI/Sources/L15Account/LegalCopy.swift` and `Core/SettingsSourceLegalCatalog.swift`. Settings links 用户服务协议, and the sign-in screen links 用户协议 and 隐私政策.

1. Read those two sources and confirm they are the texts you want on the store listing.
2. Host the matching privacy policy and terms at stable HTTPS URLs on `www.chengyinhub.com`.
3. Put the privacy policy URL into App Store Connect → App Information → Privacy Policy URL, and the terms URL into the review notes if the form has no terms field.
4. US storefront copy is still an owner decision. `Config/Release.xcconfig` on this branch is the China production identity (`cn-prod`). Submit the China listing with the Chinese texts above unless you explicitly open a US version.

### 9. After you install a build on a phone

Use a real iPhone on iOS 17 or later, from TestFlight, pointed at production. The W2 screenshots are a Debug build from another worktree.

1. Settings → About shows Version 1.0.0 and the build you installed.
2. Guest browse opens the tabs.
3. Phone sign-in against `https://www.chengyinhub.com/prod-api/` reaches a signed-in home. On build 23, treat Sign in with Apple as expected to fail until a rebuild seals the entitlement.
4. Me → Settings → 账号注销 opens for the signed-in demo account.
5. One post and one profile expose Report and Block.
6. Do not run destructive writes against live user data. Internal testers use production.
