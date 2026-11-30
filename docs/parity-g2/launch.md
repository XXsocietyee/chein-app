# G2-launch: App Store launch readiness (CN first, then US)

Branch `parity/g2-launch` from `origin/ui/combined-r7` at `f2dec317e`. MP and backend: `XXsocietyee/chengyin` `master` at `fa8a9d00`.
Date 2026-11-30. No Swift toolchain in this environment: nothing was compiled, run on a simulator or sent to any server.
Checks run: `tools/check_scaffold.py` (PASS), `tools/check_release_config.py` (PASS), `tools/check_release_preflight.py`
(FAIL on the base, PASS after the fix below), `tools/check_account_deletion_path.py` (PASS), and the 87 contract checks under
`Tests/ContractChecks/` that read the edited files (86 OK; `test_club_operations_contracts.py` fails to import the
missing `flutter_source` module, which also fails without these changes).

The earlier App Review audit `docs/release/receipts/release-readiness-r3.md` (runs 1–25) is still the detailed source
for each guideline. This file re-checks every row of the G2-launch scope against the current tree. It lists only what
changed or what this lane found.

## Table

| # | item | MP evidence | app evidence | backend evidence | verdict | fix commit |
|---|---|---|---|---|---|---|
| 1 | Info.plist purpose strings (camera, location when-in-use, microphone, motion, photo add) | n/a | `Config/Base.xcconfig:29,64,69,72`, `Config/Info.plist` `NSPhotoLibraryAddUsageDescription`, `Resources/InfoPlist.xcstrings` (en + zh-Hans for all 5 keys + display name) | n/a | OK | — |
| 2 | Keys not needed: calendar (`EKEventEditViewController` only, `App/ActivityAddToCalendar.swift:63`), photo read (PhotosPicker), Face ID, contacts, tracking, Bluetooth | n/a | grep of `App`, `Core`: no `requestFullAccess`, `LAContext`, `CNContactStore`, `ATTrackingManager`, `CBCentralManager` | n/a | OK | — |
| 3 | PrivacyInfo.xcprivacy + required-reason APIs | n/a | `Resources/PrivacyInfo.xcprivacy` (17 collected types; UserDefaults CA92.1/1C8F.1, file timestamp C617.1/3B52.1, boot time 35F9.1); `LiveActivityWidget/PrivacyInfo.xcprivacy` (1C8F.1). No disk-space or keyboard API in code | n/a | OK | — |
| 4 | Account deletion reachable in-app | `pages/shezhi/shezhi.wxml:34` 账号注销 → `pages/deregister` | `App/AccountComplianceViews.swift:195` destructive row; `App/SettingsView.swift:513` search entry; enabled by `isAccountComplianceEnabled` (`App/AppCompositionRoot.swift:631`), true in the Release CN composition | `ApiAccountDeregistrationController` `/api/user/deregister/{precheck,apply,cancel,status}` | OK (WeChat-only account path: GATED-owner, see O-5) | — |
| 5 | Sign in with Apple wherever WeChat/third-party login is offered (4.8) | MP is WeChat-only (not on iOS) | Only WeChat surface: `App/LoginView.swift:137-146`; Apple button on the same screen; WeChat gate needs `appleAlternative` (`App/AppSession+AppLinks.swift:33-37,64`) | `ApiLoginController.java:583` `/login/wechat/app`, `:723` `/login/apple` | OK | — |
| 6 | UGC: report | `subpackageMember/components/cy/report-sheet`, IM chat `subpackageB/pages/im/chat/index.wxml`, profile `cy/profile/index.js:1964` | Report sheets: square, club posts/comments, members, merchant reviews, IM (`Core/IMConversationSafety.swift:29`), `App/CommunityMemberReportSheet.swift` | `/api/community-trust/reports/*`, `/api/im/report`, `/post/report` | PARTIAL → GATED-owner: owner decided some screens have no report button (topic detail, topic reviews, activity reviews, club post discussion comments, member avatars; `docs/release/community-guidelines.zh-Hans.md:49`). This conflicts with 1.2 "report on all UGC". See O-3 | — |
| 7 | UGC: block | IM chat 拉黑 `subpackageB/pages/im/chat/index.js:1045`; profile 屏蔽 removed by user decision CU-M-43 (`cy/profile/index.js:2013`) | IM chat block/unblock `App/MessagingHistoryView.swift:294`, `App/IMConversationSafetyViews.swift:36`; square-detail block says "not available" | `ApiImController.java:232` `/api/im/block`, `/unblock` | OK for 1.2 (block exists in IM); square/profile block = MP parity, GATED-owner | — |
| 8 | UGC: filter | n/a | n/a | `SensitiveWordMatcher.java`, `SensitiveContentLibraryImpl.java` (server-side filtering) | OK | — |
| 9 | IAP vs external payment: platform pass ¥39/30d, ¥299/yr | `subpackageMember/utils/platform-pass.js:84`; XPAY | Shown, not sold: pass transport is read-only (`App/MPParityPassSession.swift:350`), `PlatformPass` writes throw | `/api/platform-pass/orders/{no}/pay` | OK (not sold) / GATED-owner for IAP (O-1) | — |
| 10 | IAP vs external payment: self-play route ticket ¥29.9 (new purchase) | `pages/topic/utils/checkout-view.js:15`; XPAY `utils/checkout/selfplay-xpay-pay.js:64` | `selfPlayExternalCheckoutApproved` defaults false (`Core/BusinessRuntimeConfiguration.swift:75`), so `App/TopicSelfPlaySaleGate.swift:10` closes the sale | `CmsRegistrationServiceImpl` self-play pass | OK (not sold) / GATED-owner for IAP (O-1) | — |
| 11 | IAP vs external payment: **re-pay of an unpaid self-play pass order** | MP pays it by XPAY only | **BUG**: order detail showed WeChat/Alipay re-pay for every pending order (`App/OrderLifecycleView.swift:175`), including `purchaseKind` 2. Fixed: `OrderInAppRepayPolicy` (`Core/OrderLifecycleContracts.swift:286`) hides re-pay for self-play passes until virtual goods are on and shows 「App 内暂不支持支付」 | `RegistrationCheckoutServiceImpl.java:344-347` refuses the app channel only for XPAY-routed orders; merchant-owned (JSAPI) self-play still gets WeChat APP pay params | BUG → fixed | `61f8b913e` |
| 12 | IAP vs external payment: group/school pass via registration, redeem codes, explore pass | `market/pass` group checkout, `/api/channel/redeem` | `App/PassMarketViews.swift:818`, `App/ChannelRedeemSheet.swift:160` | `/api/marketing/group-checkout/*`, `/api/channel/redeem` | GATED-owner (owner 11-29 decision: real-world seats; review notes) | — |
| 13 | Guided / activity tickets (real-world, 3.1.3(e)) | `pages/activity/baoming` WeChat Pay JSAPI | WeChat Pay APP; off until AppID + merchant ID + SDK (`Config/China.xcconfig`, `QUESTIFY_WECHAT_PAYMENT_SDK_APPROVED = 0`) | `/api/registration/pay/app` | GATED-owner (O-2): paid tickets cannot be paid in the CN build today | — |
| 14 | Workshop paid templates | not sold in MP | StoreKit 2 only, behind `virtualGoodsEnabled` (false) `App/AppSession.swift:1751` | `ApiWorkshopAppleIapController` | OK (off) | — |
| 15 | Export compliance | n/a | `Config/Info.plist:13` `ITSAppUsesNonExemptEncryption = false` (HTTPS + OS crypto only) | n/a | OK. `LAUNCH-STATUS.md` still said "unset"; corrected | docs |
| 16 | ATS | n/a | No `NSAppTransportSecurity` key; `http://` media is upgraded or dropped (`App/TicketWalletView.swift:337`, `App/PlayBackgroundMusic.swift:36`, `App/RoamStampPhotoStrip.swift:23`) | API host https | OK | — |
| 17 | Deep links / universal links / AASA | MP share paths | `chein://` scheme in `Config/Info.plist`; `QUESTIFY_ASSOCIATED_DOMAINS = NO` (`Config/Base.xcconfig:57`); AASA draft `docs/release/aasa.json` (app ID `9VHY8N755R.com.chengyinhub.chengyinApp`) | No AASA served by the backend repo | GATED-owner (O-4) / BLOCKED-backend (AASA hosting) | — |
| 18 | Push | MP uses subscribe messages | `App/RemotePushRegistrationClient.swift:12` registers only when the upload is admitted; `Core/DevicePushTokenUpload.swift:16` is false; `aps-environment` in entitlements | No `/api/device/push-token` controller exists | BLOCKED-backend (push off at launch; local notifications only) | — |
| 19 | Crash-free launch paths | n/a | `fatalError`/`try!`/`preconditionFailure` scan of `App`, `Core`, `LiveActivityWidget`: only previews, `#if DEBUG` fixtures, constant regexes and generated theme tokens. Dynamic URLs built with `guard let` | n/a | OK (static scan only; no device run) | — |
| 20 | Offline / airplane-mode launch | n/a | `App/AppSession.swift:7446` bootstrap keeps the saved credential on a network error and offers a retry; `sessionOfflineBanner` on every root. Before the fix a signed-in user who launched offline saw the welcome wall; now a returning user opens on the tabs as a guest with the retry | n/a | PARTIAL → fixed with #22 | `411925bb7` |
| 21 | First-run onboarding + launch consent | `app.js:482` `wx.onNeedPrivacyAuthorization` privacy popup; entry page `pages/index/index` (`app.json:3`) | `App/WelcomeView.swift` first run (创建账号 / 先逛一逛); `usageConsentLaunchGate` (`App/QuestifyApp.swift:936`) | `/api/compliance/consents` | OK | — |
| 22 | Guest-browse rule: no login on open, login pop-up on writes | `app.js:268-278` `requireLogin` on writes; home opens for guests | **BUG**: `onboarding.completed.v1` was written but never read, so every cold launch without an account showed the welcome wall. Fixed: `WelcomeGuestLaunch.startsAsGuest()` (`App/WelcomeView.swift:340`, `App/QuestifyApp.swift:296`). Writes already ask through `requestSignIn` (`App/QuestifyApp.swift:477`) and `PlayerJourneySignInSheet` | n/a | BUG → fixed | `411925bb7` |
| 23 | CN production composition admits sessions | n/a | `Config/Release.xcconfig` → base `https://www.chengyinhub.com/prod-api/`, realm `cn-prod`, bundle `com.chengyinhub.chengyinApp`, market CN → `ReviewedMarketLaunch.admitsShippedChina` (`Core/RegionalConfiguration.swift:152`) true → `reviewedComposition` → `validate` (endpoint string and storage scope equal) → `.reviewed`. Covered by `Tests/AppUnitTests/ReviewedChinaLaunchCompositionTests.swift` and `tools/check_release_preflight.py` | Release build phase script blocks empty URL/realm/placeholder bundle | OK | — |
| 24 | Release preflight check | n/a | `tools/check_release_preflight.py` still required the old storefront-market Stripe gate that P1-3 (`7332e1b33`) removed by design. Updated: Stripe must stay behind `RegistrationPayBridge.paymentsOpen` and must not key off the deployment market; eligibility comes from order currency + `paymentChannels` | n/a | BUG (stale check) → fixed | `61f8b913e` |
| 25 | Background modes | n/a | `UIBackgroundModes = audio, location` (`Config/Info.plist:26`); nothing plays audio in the background (release-readiness r3 #6) | n/a | GATED-owner (O-6) | — |

## Capability gates and feature flags (owner decision list)

| gate / flag | where | default in Release CN | launch needs |
|---|---|---|---|
| `productionGatesEnabled` (Apple + SMS sign-in, legal catalog, account deletion, wallet/orders/favorites/coupons reads) | `App/RegionalLaunchConfiguration.swift:93` | on | keep on |
| `playerWritesEnabled` (non-money player writes) | `App/RegionalLaunchConfiguration.swift:94` | on (owner 11-12) | keep on |
| `ReleaseMoneyWriteSwitch` payment / refund / host-cancel refund | `App/ReviewedAreaSwitch.swift:82-87` | on for any installed host | on, but no provider until O-2 |
| payout / withdrawal | same | on | owner confirms (withdrawal support WeChat id `QUESTIFY_WITHDRAW_SUPPORT_WECHAT_ID` is set) |
| `virtualGoods` | same, `Core/ChinaReviewedRouteCapability.swift:2725` | **off** | O-1: StoreKit products + server verification before any digital sale |
| `selfPlayExternalCheckoutApproved` / `selfPlayPayment` | `Core/BusinessRuntimeConfiguration.swift:75` | off | stays off on iOS (IAP instead) |
| merchant writes, password login, external games | `ReviewedAreaSwitch.testHostOnly` | off on production | keep off |
| `PlayerLaunch.merchantCenterEnabled` | `Core/PlayerLaunch.swift:13` | off | keep off for the player launch |
| `NativeR2Flags` freeExplore / storyFlow / games (on), freeExploreMapHome (off) | `App/NativeR2/NativeR2Flags.swift` | as listed | none |
| `QUESTIFY_WECHAT_APP_ID`, `QUESTIFY_WECHAT_PAY_MERCHANT_ID`, `QUESTIFY_WECHAT_SDK_APPROVED`, `QUESTIFY_WECHAT_PAYMENT_SDK_APPROVED` | `Config/OwnerValues.xcconfig`, `Config/China.xcconfig`, `Config/Base.xcconfig:53` | placeholder / empty / 0 / 0 | O-2 (WeChat login + pay) |
| `QUESTIFY_ALIPAY_APP_SCHEME` | `Config/Base.xcconfig` | empty (Alipay off) | optional |
| `QUESTIFY_ASSOCIATED_DOMAINS` | `Config/Base.xcconfig:57` | NO | O-4 |
| `CY_WEATHERKIT_ENABLED` | `Config/OwnerValues.xcconfig` | NO | optional |
| `QUESTIFY_CITY_GAME_REGION` | `Config/Base.xcconfig` | empty in Release | owner sets when a production board exists |
| `DevicePushTokenUpload.compositionAdmitsUpload` | `Core/DevicePushTokenUpload.swift:16` | false | backend endpoint first |

## Owner decisions needed

- **O-1 (3.1.1)** Digital goods (platform pass ¥39/30d and ¥299/yr, self-play tickets ¥29.9, seat packs, bundles) stay unsold on iOS until StoreKit products exist and the server verifies Apple transactions (`docs/release/storekit-products.md`). Launch without them, or build IAP first.
- **O-2** WeChat Open Platform AppID, WeChat Pay merchant ID and the OpenSDK binary. Without them the CN build cannot pay for real-world tickets and has no WeChat sign-in (Apple + SMS only).
- **O-3 (1.2)** Report buttons: the owner decided some screens have no report entry (topic detail, topic reviews, activity reviews, club post discussion comments, member avatars). App Review may ask for report on all UGC. Recorded as a conflict; not changed here.
- **O-4** Associated domains: host the AASA (`docs/release/aasa.json`) on `www.chengyinhub.com`, enable the capability on the App ID, then set `QUESTIFY_ASSOCIATED_DOMAINS = YES`. Needed for universal links and the WeChat SDK universal link.
- **O-5 (5.1.1(v))** WeChat-only accounts are told to bind a phone or use the mini program to delete (release-readiness r3 #8). Needs WeChat re-auth before WeChat sign-in is turned on. Also the backend should revoke Sign in with Apple tokens on deletion (r3 #11).
- **O-6 (2.5.4)** Remove `audio` from `UIBackgroundModes` or ship a background narration player.
- **O-7** ICP 备案 number and age rating (r3 #5, #12); US legal texts (r3 #4).
- **O-8** Push notifications: needs a backend device-token endpoint and an APNs key; launch without remote push or build it.

## For G1

Nothing found in `App/Play*`, `App/Roam*`, `App/Template*`, `App/Journey*`, `App/Team*`, `App/GrowthCenter*`, `App/ObjectCard*`, badge or stamp views in this pass. The crash scan found no runtime `try!`/`fatalError` there.

## Round 2 (2026-11-30 21:00, owner: "work from the docs")

### launch-readiness.md §5 owner to-do, items without an owner-only credential

| # | item | result | commit |
|---|---|---|---|
| 4 | Version 1.0 | Already `MARKETING_VERSION = 1.0.0`, `CURRENT_PROJECT_VERSION = 2` in `Config/Base.xcconfig:6-7` (Lane T `177fcaf04`; `tools/bump_version.py` reads it back). `version-scheme.md` noted. The next upload raises the build (`--apply --marketing 1.0.0 --build 3`); that is the owner's upload step | `ccefa8722` (doc) |
| 5 | Trim privacy manifest (User ID, Purchase History, Email, Physical Address) | Checked in code, none trimmed. User ID: account id in `Core/AnalyticsEventClient.swift` `actorScope member:<id>`. Purchase History: registration orders created in the app (`Core/RegistrationContracts.swift`). Physical Address: participant edit sends `province`/`detailAddress` (`Core/ParticipantForm.swift:48`). Email: the registration wire carries `email` (`Core/RegistrationContracts.swift:233`) and the MP sends `userInfo.email` (`pages/activity/baoming/baoming.js:1454`); the fail-closed `Tests/ContractChecks/test_privacy_manifest_contract.py` pins it. A trial removal failed that check, so it was reverted rather than weakening the check. The 11-08 "over-declaration" list is out of date | — |
| 8 | Location-permission wording | The MP has its own wording, `app.json` `permission.scope.userLocation.desc` 「用于确定首页城市、到点打卡判定与漫游足迹记录」. It now leads `NSLocationWhenInUseUsageDescription` (zh verbatim + en) and the priming card. The background and nearby-sharing disclosure that follows stays. `test_app_store_privacy_launch_contracts`, `test_wp11_session_location` and `test_runtime_dependency_wiring` pass. `check_personal_location_share.py` has the same 3 failures before and after | `ccefa8722` |
| 9 | Register `chein://` | Already registered (`Config/Info.plist` `CFBundleURLTypes` `chein`). Neither the MP, nor the backend, nor a website emits `chein://` (grep of `XXsocietyee/chengyin`: 0 hits). The app's own widget and Live Activity emit it (`Core/QuestWidgetBoard.swift:110-122`, `chein://ticket/<id>`, `chein://mp/...`), and a widget URL needs a scheme the app owns. **Keep registered**; no change | — |
| 10 | Club-event Today card needs a backend start-date field | The MP home (`pages/index/index`) has no Today card. The app card (`App/HomeFeedView.swift:22`) has no ticket or club-event source wired, so it shows "Start a roam". **Proposed default:** keep it unwired (no MP counterpart, no backend field requested). Wiring the ticket wallet later is optional | — |
| 12 | Camera QR scanner | Now built: `App/NativeQRScanner.swift` (also `CityOrientationPunchSheet`, `CameraKits`). The MP scans with `wx.scanCode` on 8 pages (club detail, official detail/organizer, event attendance, playkit scan, POI detail, participation detail, profile). **Proposed default:** ship the native scanner for the same entries. The to-do is out of date | — |

`docs/release/app-store-pack.md` §2: PROPOSED values added where public evidence exists: support phone 15229020419 and copyright `西安吾令文化传媒有限公司` (both from the MP privacy and agreement texts, already in `Core/SettingsSourceLegalCatalog.swift`). Privacy, support and terms URLs: no hosted page exists, so none is invented. ICP number: none. Commit `d6ce9efd1`.

### Remaining non-OK rows: why each stays open

| row | why it cannot be closed in this repo |
|---|---|
| #6 report coverage | Owner decision (no report entry on 5 screens). Changing it would add buttons the MP does not have |
| #7 square/profile block | MP removed 屏蔽 there too (CU-M-43). IM block meets 1.2 |
| #9, #10 IAP | Needs App Store Connect products and server Apple-transaction verification (owner console + backend) |
| #12 group passes / redeem codes | Owner decision 11-29 (real-world seats, review notes) |
| #13 WeChat pay/login | Owner values: AppID, merchant ID, SDK binary |
| #17 universal links | AASA must be hosted on `www.chengyinhub.com` (backend deploy) and associated domains enabled on the App ID (console) |
| #18 push | No backend device-token endpoint; APNs key is a credential |
| #25 background `audio` | The MP declares the same `requiredBackgroundModes` (`app.json`: location, audio), and the owner kept it (r3 #6). Owner decides between a background narration player and removing the mode |

## Counts

OK 15 · BUG 3 (all fixed: #11, #22, #24) · PARTIAL 2 (#6 → GATED-owner, #20 → fixed) · MISSING 0 · GATED-owner 7 (#6, #7 partly, #9/#10 IAP, #12, #13, #17, #25) · BLOCKED-backend 2 (#17 AASA hosting, #18 push).

STATUS: PARTIAL - audit done; 3 bugs fixed, MP location wording adopted, owner to-dos #4/#5/#9/#10/#12 resolved or proposed, app-store-pack PROPOSED values added; remaining rows need owner console/credentials or backend (IAP, WeChat values, AASA, push, report coverage, background audio).
