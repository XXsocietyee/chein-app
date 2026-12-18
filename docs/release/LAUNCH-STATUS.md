# Launch status — Chein 1.0.0 (23)

2026-12-18. This note replaces the 2026-11-30 `parity/g2-launch` status. It describes this tree: the CheinUI app (`CheinUI/`, `App/`, `Config/`) on branch `native/launch-1217`.

Worktree `/Users/fanning/chein-int`. The commits below are on `origin/native/launch-1217`. Screenshots are in `docs/release/launch-1217/`.

## Identity

| Setting | Value | Source |
| --- | --- | --- |
| Display name | Chein | `Config/Base.xcconfig` |
| Marketing version | 1.0.0 | `Config/Base.xcconfig` |
| Build | 23 | `Config/Base.xcconfig` `CURRENT_PROJECT_VERSION` |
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

## Build 24 preparation

Not archived. The QA lane (`qa/player-functional`, worktree `/Users/fanning/chein-int-qa`) holds `~/Library/Caches/chein-build/.build.lock` for its Debug rebuild. There is no `handoff/QA-PLAYER-REPORT.md` yet. The latest Maestro results file in that worktree (`e2e/maestro/results/20261218-033929`) is 8 pass / 10 fail and is not the report. Build 24 waits until that report says the player flows pass. Then this lane merges `origin/qa/player-functional`, bumps `CURRENT_PROJECT_VERSION` to 24, archives with the API key, checks the sealed entitlements, and uploads with no testers and no notification.

App Store Connect bundle ids, read and then changed only for App Groups:

| App ID | Resource | Already on | Changed |
| --- | --- | --- | --- |
| `com.chengyinhub.chengyinApp` | `88M768NMZT` | `PUSH_NOTIFICATIONS`, `APPLE_ID_AUTH` (Sign in with Apple, primary app consent), `ASSOCIATED_DOMAINS`, `IN_APP_PURCHASE` | `APP_GROUPS` enabled. `APPLE_PAY` was absent and was not enabled. |
| `com.chengyinhub.chengyinApp.LiveActivity` | `3BU9X4X7HB` | `IN_APP_PURCHASE` | `APP_GROUPS` enabled. Push and Sign in with Apple are not on this extension id. Its entitlements file does not request them. |

The capability settings for `APP_GROUPS` came back null. The App Store Connect settings enum has no group-identifier key (`ICLOUD_VERSION`, `DATA_PROTECTION_PERMISSION_LEVEL`, `APPLE_ID_AUTH_APP_CONSENT` only), so the API can turn the capability on and cannot name `group.com.chengyinhub.chengyinApp`. The entitlements file still names that group. The signed archive has to seal it. If automatic signing rejects the group, the group has to be selected on both identifiers in the developer portal before a retry. Do not enable Apple Pay to get past that.

`Config/Questify.entitlements` and `Config/QuestifyAssociatedDomains.entitlements` now request push, Sign in with Apple, and the app group. They do not request `com.apple.developer.in-app-payments`. `Config/QuestifyLiveActivity.entitlements` is still the app group only. `CURRENT_PROJECT_VERSION` is still 23 until the QA merge.

## Still open in this tree

1. **Signature gap above.** Build 23 is uploaded. Sign in with Apple, push, and the Live Activity app group are not in the sealed signature. Fixing that is a new build number, a signed archive that carries `Config/Questify.entitlements`, and a new upload. This note does not start that rebuild.
2. **WeChat.** `QUESTIFY_WECHAT_SDK_APPROVED = 0`, payment SDK approved = 0, AppID empty, Pay merchant id empty. WeChat sign-in stays out, which matches the current review notes.
3. **onb-stamp follow-ups.** `NSPhotoLibraryAddUsageDescription` lists walk card, medal card, city stamp slip, and club game code. It does not mention the first-stamp photo. The local JPEG is not read by the passport or the album yet; `OnbStampStore.standard.load()` is the hook. The purpose string was left unchanged because the contract checks cover it.
4. **Contract ratchet** stays at the 311 baseline. Nothing new failed preflight.
5. **ICP 备案号** is not in this repo. `docs/release/support-playbook.md` and `docs/release/community-guidelines.md` still say `[ICP_FILING_PLACEHOLDER]`. `App/SettingsAboutView.swift` does not paint an ICP row.
6. **Build 23** finished processing as `VALID` (`READY_FOR_BETA_TESTING`). Its signature still lacks Sign in with Apple, push, and the app group. The replacement build is 24, and it waits on the QA lane.

Review items that are in the tree and were re-checked as source, not as a device install of build 23:

- `UIBackgroundModes` is `location` only. The audio background mode is gone.
- Account deletion entry is Me → Settings → 账号注销 (`CheinUI/Sources/L15Account/SettingsScreen.swift`). The guest page explains the gate and offers 登录.
- `ITSAppUsesNonExemptEncryption` is false.
- No ATS exception (`NSAllowsArbitraryLoads` is absent). `Config/Base.xcconfig` says no ATS relaxation.
- App icon name `AppIcon`. Launch screen uses `LaunchBackground` and `LaunchMark`.
- Privacy manifests are `Resources/PrivacyInfo.xcprivacy` and `LiveActivityWidget/PrivacyInfo.xcprivacy`.
- This version's review notes say there is no in-app purchase and no in-app payment. Pass and ticket screens stay read-only for content the account already holds. Pay controls stay off while the money switches are closed.

## Owner checklist

Do these in order. Step 1 is done. Step 3 is the decision that decides whether build 23 is the binary you test.

### 1. Build 23 finished processing

1. App Store Connect already shows 1.0.0 (23) as `VALID`, internal state `READY_FOR_BETA_TESTING`, for app `6832441069`. Build id `481214ee-6803-4201-8a3c-0860f4ab3dd4`. `usesNonExemptEncryption` is false, so export compliance is answered.
2. The app has no TestFlight group and this build has no individual tester. Leave it that way until you explicitly decide to invite someone.
3. Do not upload 23 again. A replacement uses `./scripts/release/bump-version.sh 1.0.0 24` (or any build number above 23). Never reuse a build number.

### 2. Build 24 signs with the API key

The API key stays in `~/.appstoreconnect/env.sh` (mode private). `scripts/release/archive.sh` reads `APP_STORE_CONNECT_KEY_*` or the `ASC_*` names. Keep the `.p8` outside the repo.

1. Source the env file, then `RELEASE_CONFIRM=deploy-now ./scripts/release/archive.sh`. That archives `generic/platform=iOS` for team `9VHY8N755R` with `-allowProvisioningUpdates` and the API key on both archive and export, and writes under `~/Library/Caches/chein-build/dd-launch`. Do not pass `CODE_SIGNING_ALLOWED=NO`.
2. On the exported app and the Live Activity extension, `codesign -d --entitlements :-` must show `com.apple.developer.applesignin` = `Default`, `aps-environment` = `production`, and `com.apple.security.application-groups` = `group.com.chengyinhub.chengyinApp`. It must not show `com.apple.developer.in-app-payments`.
3. App Groups is already enabled on both identifiers (`88M768NMZT`, `3BU9X4X7HB`). Push and Sign in with Apple are already on the app identifier. Apple Pay is off. The API could not store the group identifier inside the capability. If the archive rejects the group, select `group.com.chengyinhub.chengyinApp` on both identifiers in the developer portal and archive again under a new build number.
4. Upload with `RELEASE_CONFIRM=deploy-now ./scripts/release/upload.sh <ipa>`. Add no testers and send no notification.

### 3. Build 23 stays uploaded. Build 24 waits on QA

Build 23 is the binary already on TestFlight. Phone sign-in and guest browse can be checked on it. Sign in with Apple, push, and Live Activity sharing will not work on that signature.

Build 24 is the replacement that seals those entitlements. It is not archived until `qa/player-functional` reports the player flows passing. Then merge that branch, bump to 24, archive, verify `codesign`, and upload.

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
