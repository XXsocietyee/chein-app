# App Privacy labels: Chein / 城瘾 1.0 (draft)

Draft for the owner, not filed in App Store Connect. These rows reflect what the Release build of `crit/safety` (from `native/launch-1217`) collects, checked against the code. The privacy manifest (`Resources/PrivacyInfo.xcprivacy`) declares the same types. Where this draft differs from the manifest, the row says so. The earlier full answer set is `docs/release/app-privacy-answers.md`.

## Tracking

**No.** There is no ad or attribution SDK, no `AdSupport`, no `ATTrackingManager` and no `NSUserTrackingUsageDescription`. `NSPrivacyTracking` is false and `NSPrivacyTrackingDomains` is empty. No crash or analytics SDK (Firebase, Sentry, Bugly, UMeng and similar) is linked.

## Data linked to the user

All of these rows are linked to the account and not used for tracking. The purpose is App Functionality unless the row says otherwise.

| Apple category › type | Collected because | Evidence |
|---|---|---|
| Contact Info › Phone Number | SMS sign-in (+86 / +1), the account-deletion SMS code, event registration | `Core/AuthChannelService.swift`, `App/CheinDataL15SettingsLive.swift` (deregister send code) |
| Contact Info › Name | Profile nickname; the real name on event registration forms | `Core/RegistrationContracts.swift` (`realName`), profile edit |
| Contact Info › Email Address | Optional field on some registration forms | `Core/RegistrationContracts.swift`. Sign in with Apple can also return a relay email. |
| Contact Info › Physical Address | Saved addresses (address list, live) for event kits | `Core/ParticipantForm.swift` (`detailAddress`), `address-list` / `address-edit` pages |
| Location › Precise Location | Check-ins, roam route recording (including in the background during a walk the player started), nearby places and teams, home city | `NSLocationWhenInUseUsageDescription` in `Config/Base.xcconfig`; `UIBackgroundModes` = `location` only; `App/SessionBackgroundLocationTracker.swift`. Permission is When In Use only; Always is never requested. |
| User Content › Photos or Videos | Post, club post, stamp and profile photos the player chooses to upload | `api/common/uploadOSS`; `PHPickerViewController`; the camera only when the player takes a photo |
| User Content › Audio Data | Voice messages and play-task clips, uploaded only after the player confirms | `NSMicrophoneUsageDescription`; sound-peak games measure on device without uploading |
| User Content › Other User Content | Square posts and comments, club posts, topic content, chat messages, report descriptions | Community, club, IM and community-trust endpoints |
| User Content › Gameplay Content | Play submissions, scores, stamps, badges | Play and growth endpoints |
| User Content › Customer Support | Live support chat and reports filed by the player | About → Contact us; `api/community-trust/reports/submit` |
| Identifiers › User ID | Account ID on every signed-in request | Session token |
| Identifiers › Device ID | App Attest assertion for step-based check-ins (not the advertising ID) | `App/AppAttestStepAssertionProvider.swift` |
| Purchases › Purchase History | Read-only order and ticket history from the server | `order-list`, `ticket-wallet`. No purchase is made in the app. |
| Search History | Search queries sent to the search endpoint | `search`, `search-results` (live) |
| Health & Fitness › Fitness | Step counts from `CMPedometer`, read only when the player views a walking activity and turns steps on | `App/IPhonePedometerProvider.swift` (`enabled: approval.stepsEnabled`). Owner check: confirm whether step counts are sent to the server. If they stay on the phone, delete this row (data processed only on device is not "collected"). |
| Usage Data › Product Interaction | First-party events such as `signup_submit` and `roam_route_story_shown`, sent only after the player turns on 隐私与定位 › 使用数据 (off at first) and only when the deployment grant admits `api/analytics/events/batch` | `Core/AnalyticsEventClient.swift`, `Core/MiniProgramAnalytics.swift`, `Core/PrivacyAnalyticsPreference.swift`. **Purpose: App Functionality, Analytics and Product Personalization** (the server updates an interest profile for recommendations from these events). The manifest lists all three. Enter the same three in App Store Connect if the production grant is on; delete the row if it is off. |
| Other Data | Club and event application answers | Manifest row `OtherDataTypes`; keep it while application forms collect free-form answers. |

## Not collected

| Apple type | Why not |
|---|---|
| Coarse Location | No separate coarse fix is sent; nearby lookups use the precise fix. |
| Contacts | No `Contacts` framework or address-book read. |
| Payment Info | No payment in v1; no card fields. |
| Health | No HealthKit. |
| Sensitive Info | Not requested. |
| Browsing History | No browser. |
| Crash, Performance, Other Diagnostics | No crash or metrics SDK. Owner check: confirm that App Store Connect's own crash reports are the only crash data. Apple's reports do not need a label. |
| Advertising Data | No ads. |
| Emails or Text Messages (the person's own) | Not read. |

## Data used for safety features (K02 / L14)

- **Report**: the target (post, comment, club post, club, event, topic or member ID), the policy reason code, a short description, and a request ID. This is Other User Content and Customer Support, linked.
- **Block**: the blocked member ID goes to `api/im/block`. The phone also keeps the IDs blocked on that phone and their display names in `UserDefaults`, per account. That local copy powers the 黑名单 list and hides content before the server's filtered feed returns.
- **Age question**: the answer is stored only on the phone (`questify.ageGate.adult.v1` and, after a decline, `questify.ageGate.declined.v1` in `UserDefaults`). It is not sent to the server, so it is not collected.
- **System age range** (US storefront): kept in memory while the app runs. It is not stored, logged or sent, so it is not collected.

## Differences from the manifest to resolve before filing

1. Product Interaction needs the Analytics purpose if the analytics grant is on in production.
2. Fitness can be dropped if step counts never leave the phone.
3. Search History and Gameplay Content are in the manifest and stay.
