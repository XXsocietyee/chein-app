Replaced by APP-STORE-SUBMISSION.md on 2026-12-22. Kept for history.

# App Privacy answers — Chein 1.0.0 (2026-12-10)

The answers to paste into App Store Connect → App Privacy (the "nutrition label") for the player app. They come from `Resources/PrivacyInfo.xcprivacy` on `parity/g11-integrated` (42acbde8e) and a scan of `App/`, `Core/` and `LiveActivityWidget/`. Not filed yet; the owner enters them.

This file replaces the scattered tables in `app-privacy-answers.md` (and its addenda) and section 4 of `app-store-pack.md` for this submission. Where they disagree, this file is newer.

## 1. Tracking

| Question | Answer | Evidence |
|---|---|---|
| Do you or your third-party partners use data from this app to track users? | **No** | `NSPrivacyTracking = false`, `NSPrivacyTrackingDomains = []` in all three manifests (app, `LiveActivityWidget/`, `Vendor/GLTFKit2/`) |
| App Tracking Transparency prompt | Not shown | No `ATTrackingManager`, `AdSupport`, `ASIdentifierManager` or `NSUserTrackingUsageDescription` |
| Third-party SDKs that collect data | None | The only vendored code is GLTFKit2 (3D model loader, no collection). No ad, crash, analytics or attribution SDK. Maps, WeatherKit, Sign in with Apple and APNs are Apple services. |

## 2. Data collected

Every row: **collected = Yes, linked to the user = Yes, used for tracking = No, purpose = App Functionality only.** Nothing is used for Third-Party Advertising, Developer's Advertising or Marketing, Analytics (as an ASC purpose), Product Personalization, or Other.

> Why "Product Interaction" is App Functionality and not Analytics: the manifest declares it that way. If the owner prefers the stricter reading, tick **Analytics** as an extra purpose for that one row in ASC and add `NSPrivacyCollectedDataTypePurposeAnalytics` to the manifest in the same change, so the two stay identical.

| ASC category › type | Manifest key | What leaves the device, and why (player benefit) | Code evidence |
|---|---|---|---|
| Contact Info › Name | `Name` | Real name on registration and on participant forms for events | `Core/RegistrationContracts.swift` (`realName`), `Core/ParticipantForm.swift` |
| Contact Info › Email Address | `EmailAddress` | Optional email on registration; the Sign in with Apple relay address | `Core/RegistrationContracts.swift` (`email`) |
| Contact Info › Phone Number | `PhoneNumber` | Phone sign-in and the SMS code | `Core/AuthChannelService.swift` (`sendSMSCode`, `loginWithPhone`) |
| Contact Info › Physical Address | `PhysicalAddress` | Address on a participant form, only when the event asks for it | `Core/ParticipantForm.swift` (`detailAddress`) |
| Health & Fitness › Fitness | `Fitness` | Step count from `CMPedometer` for a walking activity (not HealthKit; no reward) | `App/IPhonePedometerProvider.swift`, `NativeStepContract` |
| Location › Precise Location | `PreciseLocation` | Arrival check-ins, roam route and City Fog reveal, city orienteering distance, City Monopoly on-site claims, opt-in nearby presence | `App/SessionBackgroundLocationTracker.swift`, `RoamLiveService.presence`, check-in readers |
| Other Data › Other Data Types | `OtherDataTypes` | Resident ID number, only for a host who registers as a publisher (China real-name rule) | `Core/PublisherIdentityRegistration.swift` (`idCard`) |
| User Content › Photos or Videos | `PhotosorVideos` | Photos for play tasks, city stamps, posts, avatar, place claims | `api/common/uploadOSS`, `ProfileAvatarUpload` |
| User Content › Audio Data | `AudioData` | Voice messages, NPC voice, role recordings, sound-task clips (each after a confirm) | IM voice upload, `MerchantNPCVoiceUpload` |
| User Content › Gameplay Content | `GameplayContent` | Play runs, answers and endings, so progress survives a reinstall | `Core/PlayRuntimeGap.swift` (`api/play/run-session/save`), `api/play/ending` |
| User Content › Customer Support | `CustomerSupport` | Play feedback and complaints you send | `Core/JourneyLoopSource.swift` (`api/play/feedback/submit`), profile complaint flow |
| User Content › Other User Content | `OtherUserContent` | Club channel and chat messages, Square posts, comments, topics you publish | `NativeChannelMessageService` (`api/im/message/edit`) |
| Identifiers › User ID | `UserID` | Account id that ties your passport, tickets and badges to you | `Account` (`id` / `userId`), session token |
| Identifiers › Device ID | `DeviceID` | App Attest key id on step requests (anti-cheat); **not** the advertising id | `App/AppAttestStepAssertionProvider.swift` |
| Purchases › Purchase History | `PurchaseHistory` | Read-only list of tickets and registrations your account already holds. 1.0 sells nothing. | ticket wallet and order-history readers |
| Search History › Search History | `SearchHistory` | Search terms for unified, chat and place search | `api/search/unified`, `api/im/search`, `api/map/place-search` |
| Usage Data › Product Interaction | `ProductInteraction` | Allow-listed first-party events; `actorScope = member:<id>`, no anonymous id | `Core/AnalyticsEventClient.swift` (`api/analytics/events/batch`) |

Total: 17 types, all in `Resources/PrivacyInfo.xcprivacy`. The ASC form and the manifest must list the same 17.

### Not collected (answer "No" / leave unticked)

| Type | Why |
|---|---|
| Coarse Location | No separate coarse fix is sent; nearby presence uses the precise row |
| Contacts | No `Contacts` framework, no address-book read |
| Health | No HealthKit |
| Payment Info / Credit info | 1.0 takes no payment of any kind (owner 2026-12-01, `ReleaseCommerce.v1NoPurchase`) |
| Sensitive Info | Not collected as a category; the resident ID is declared under Other Data Types |
| Emails or Text Messages (the content of the user's email/SMS) | Not read |
| Browsing History | No in-app browser history is sent |
| Advertising Data | No ad SDK |
| Crash Data, Performance Data, Other Diagnostic Data | No crash or metric SDK, no `MXMetricManager` |
| Other Usage Data | Covered by Product Interaction only |

### Notes the owner should keep in mind

- **Background location** is the same Precise Location row. `App/SessionBackgroundLocationTracker.swift` sets `allowsBackgroundLocationUpdates` only while a roam walk or city orienteering run the player started holds it, with the blue indicator; authorization stays When In Use (no `requestAlwaysAuthorization` anywhere). Apple has no separate type for it.
- **Push token**: `App/RemotePushRegistrationClient.swift` registers only after upload is admitted. Apple does not treat an APNs token as a collected identifier; no row is needed.
- **Over-declared on purpose**: Email Address, Physical Address and Purchase History are declared although the 1.0 flows rarely send them. Over-declaring passes review; under-declaring does not. Trim only after checking the production service, and change the manifest in the same commit.
- **Live Activity extension** collects nothing of its own (its manifest has an empty collected list).

## 3. Required-reason APIs (manifest only, not part of the ASC form)

| Category | Reasons | Evidence |
|---|---|---|
| User Defaults | `CA92.1`, `1C8F.1` | App settings and consent; the app-group widget store `group.com.chengyinhub.chengyinApp` |
| File Timestamp | `C617.1`, `3B52.1` | Own temp/container files (`App/IMVoiceDevice.swift`); user-picked documents (`App/TemplateAudioDocumentPickerAdapter.swift`) |
| System Boot Time | `35F9.1` | `ProcessInfo.systemUptime` for in-app elapsed time |
| Disk Space, Active Keyboards | not declared | Not used |

## 4. Permission strings checked for this release (`Resources/InfoPlist.xcstrings`)

| Key | zh-Hans | en | Explains the player benefit | Note |
|---|---|---|---|---|
| `NSLocationWhenInUseUsageDescription` | translated | translated | Yes: home city, arrival check-ins, roam route; says when background recording runs and stops | Long but accurate; matches the background-mode answer above |
| `NSCameraUsageDescription` | translated | translated | Yes: QR scan, play-task and stamp photos, AR | Mentions merchants; harmless, merchant tools share the binary |
| `NSMicrophoneUsageDescription` | translated | translated | Yes: voice messages, NPC voice, sound tasks | |
| `NSMotionUsageDescription` | translated | translated | Yes: step count for a walking activity, no reward | |
| `NSPhotoLibraryAddUsageDescription` | translated | translated | Yes: save walk card, medal card, stamp slip, club code | |
| Photos (read) | — | — | Not needed | Every pick goes through `PhotosPicker` / `PHPickerViewController` (out of process) |
| Calendar | — | — | Not needed | `App/ActivityAddToCalendar.swift` presents `EKEventEditViewController`, which on iOS 17+ needs no calendar permission |
| Notifications | — | — | Not a plist string | `UNUserNotificationCenter.requestAuthorization` uses the system text |
| Tracking (`NSUserTrackingUsageDescription`) | — | — | Not needed | No tracking |

No string was missing a language and no new permission key is needed, so `Resources/InfoPlist.xcstrings` is unchanged in this lane.
