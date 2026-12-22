# App Store submission: Chein / 城瘾 1.0

One file for the person who fills in App Store Connect. Checked on 2026-12-22 against `ui/preview-1220` at `ab92f222b`. The points about password sign-in, phone model, guest reading and game import were read in batch 20 (`ui/batch-1222-b20` at `ef835e659`), which is not in `ui/preview-1220` yet. Server facts come from the `master` branch of the server repo (the deployed line), read the same day.

**Do not submit yet.** The open points are in the owner's own list, outside this repo. Parts 4 and 8 moved there.

**Updated 2026-12-22, evening, after the owner's decisions:** 1.0 goes out in mainland China and the United States together. The US sells a month pass and a year pass through Apple's In-App Purchase. China sells nothing in the app. The first US routes are published right after Apple's approval.

**Open question for the owner:** a review of this file says the passes may be meant for the US **and** China. Until the owner answers, parts 1, 3, 5 and 7 keep "US only". Do not create the passes in App Store Connect before that.

How to read this file:

- Text in a grey box is ready to copy.
- `File:line` is the evidence. Line numbers are from the commit above.
- **OWNER** means only you can do it. **LAWYER** means a lawyer must confirm it. **UNKNOWN** means it could not be proven from the code.
- Nothing here was entered in App Store Connect. No build was made. No phone or simulator was used.

---

## 1. App information

| Field | Chinese (zh-Hans) | English (en-US) | Evidence or note |
|---|---|---|---|
| Name | `城瘾` | `Chein` | Same as the name under the icon: `Config/Base.xcconfig:10`, `Resources/InfoPlist.xcstrings` |
| Subtitle (30 max) | `走到哪，亮到哪` | `Walk the city. Light it up.` | OWNER approves. No price, no other brand. |
| Primary category | 旅游 | Travel | Proposal. OWNER chooses. |
| Secondary category | 社交 | Social Networking | Proposal. The app has a public feed and chat. |
| Bundle ID | `com.chengyinhub.chengyinApp` | same | `Config/Release.xcconfig:6` |
| Version | `1.0.0` | same | `Config/Base.xcconfig:6` |
| Build | `24` in the code now | same | `Config/Base.xcconfig:7` |
| Device | iPhone only, iOS 17 or later | same | `Config/Base.xcconfig:3`, `:5` |
| Price | 免费 | Free, with In-App Purchases in the US | Two passes, US only. See part 5. |
| Seller | 上海城瘾科技有限公司 | Shanghai Chengyin Technology Co., Ltd. | Business licence, 2026-12-22. App Store Connect shows the name of the developer account; both must match. |
| Copyright | `2026 上海城瘾科技有限公司` | `2026 Shanghai Chengyin Technology Co., Ltd.` | Proposal |

**Do not choose Games as a category without legal advice.** Apple says a game needs an approval number to be sold in mainland China. The app contains location play, so ask the lawyer whether this rule applies in any case.

**Version scheme.** The version changes only for a new public release. The build number goes up by 1 for each upload and never goes back (`docs/release/version-scheme.md`). `docs/release/LAUNCH-STATUS.md` says build 23 was uploaded. Check in App Store Connect which number was used last. If 24 is used, raise the number first with `scripts/release/bump-version.sh`.

### Store text

Proposal, checked against the code. It leaves out the three HTML games, push messages and voice messages, because the App Store build does not offer them. Only the English text names the passes. Both store pages can be read in every country, so the English text says where they are sold.

Description, Chinese:

```text
城瘾把城市变成一张地图，你走到哪，它亮到哪。

开始漫游，走一走，经过的格子会点亮。看看附近的地点、主题和活动。印章、徽章和走过的路，都收在护照里。

加入俱乐部，看看广场上大家在哪儿走，和一起玩的人聊天。

不登录也可以先逛逛。想保存护照时，再用 Apple 或中国大陆手机号登录。

位置只在你使用相关功能时读取。你开始的漫游在锁屏后仍会记录，系统会显示定位标志；暂停或结束后停止。只有你开启共享，附近的玩家才能看到你的大致位置。

城瘾目前只面向 18 周岁及以上的用户。需要 iOS 17。
```

Description, English:

```text
Chein turns your city into a map that lights up where you walk.

Start a roam and the tiles you pass light up. Look around for places, topics and events. Your passport keeps your stamps, badges and walks.

Join a club, see where others are walking in the Square, and chat with the people you play with.

You can look around without an account. To keep a passport, sign in with Apple or a mainland China phone number.

Your location is read only when you use a feature that needs it. A roam you started keeps recording when the screen is locked, and iOS shows the location indicator. It stops when you pause or finish. Nearby players see your rough location only if you turn on sharing.

Chein Pass (United States): a one-time purchase for 30 or 365 days that opens self-play routes. It does not renew.

Chein is currently for people 18 and older. Requires iOS 17.
```

Keywords, Chinese: `漫游,护照,徽章,盖章,城市,俱乐部,地图,探索,路线,散步`

Keywords, English: `map,passport,stamps,badges,clubs,explore,local,routes,events,roam`

### Age rating

Apple's current list of questions was read on 2026-12-22 (App Store Connect Help, "Age ratings values and definitions"). The question about shared location is now part of it.

| Question | Answer | Why |
|---|---|---|
| Parental controls | No | None in the app |
| Age assurance | OWNER | The app only asks once whether you are 18 (`CheinUI/Sources/L01Frame/L01Login.swift:88-94`). It does not check. Apple's examples are stronger checks, so **No** is the careful answer. |
| Unrestricted web access | No | The web view loads the app's own game files (`CheinUI/Sources/L19Games/L19GameShell.swift:33-46`). No free browser was found. |
| User-generated content | **Yes** | Square, clubs, topics |
| Social media | **Yes** | The Square is a public feed with likes and comments. This matches Apple's definition. |
| Social media disabled for under 13 | No | The adult question is not Apple's age range check |
| Messaging and chat | **Yes** | Direct and group chat |
| Shared location | **Yes** | Nearby players can see you if you turn it on: `App/CheinDataL03RoamWalkLive.swift:111-113`, server route `api/roam/presence` |
| Advertising | No for ad networks | No ad code was found. OWNER: say Yes if merchants pay to be shown. |
| Profanity, horror, alcohol, drugs | OWNER | Depends on the stories and events that are live on the server. The code cannot prove it. |
| Dating and relationships | No | No dating feature found |
| Medical information; health or wellness | No | None found |
| Suggestive themes, sexual content, nudity | No | None by the app. Reports cover user content. |
| Violence, weapons | OWNER | Depends on the stories that are live |
| Gambling, simulated gambling | No for the App Store build | The dice game City Monopoly is closed there |
| Contests | **Yes, infrequent** | Leaderboards and badges. OWNER: "frequent" if contests are held all the time. |
| Loot boxes | No | Nothing random is sold |

**Then choose a higher rating: 18+.** The answers alone give at least 13+, because of "Social media". The app and its terms say 18 and older (`Core/AgePolicy.swift`, `Core/SettingsSourceLegalCatalog.swift:42`). The store must say the same.

### Content rights

Answer: **Yes, the app contains third-party content.** It shows user posts, merchant pictures, maps, icons and fonts. OWNER: confirm that you have the rights.

### Export compliance

- `Config/Info.plist:14` says `ITSAppUsesNonExemptEncryption = false`. App Store Connect then does not ask at each upload.
- The app uses HTTPS from iOS.
- It also uses Apple's CryptoKit. AES-GCM encryption protects unsent drafts and files on the phone (`Core/PlayDurableRecovery.swift:291`, `Core/IMFileJournal.swift:80`, `Core/ContentDraftDurableJournal.swift:188`). Curve25519 checks a signature (`Core/ExternalGameImport.swift:322`). SHA-256 makes checksums.
- All of these are standard methods from iOS. No own or secret encryption method was found.
- The setting looks right. OWNER: you are responsible for this statement to Apple. Ask if you plan to sell in France, which has its own rule.

---

## 2. App Privacy

**Tracking: No.** No ad code, no advertising ID, no tracking question. `Resources/PrivacyInfo.xcprivacy:5-8`.

Apple's word "collect" means: the data leaves the phone and is kept longer than needed to answer the request.

Every row marked Yes is **linked to the person** and **not used for tracking**.

| Apple data type | Answer | Purpose | What happens | In the app | Server route |
|---|---|---|---|---|---|
| Phone number | Yes | App Functionality | Sign-in with an SMS code, account deletion, event sign-up | `Core/AuthChannelService.swift:49-50` | `api/sms/send`, `api/login/phone` |
| Name | Yes | App Functionality | Real name on an event form; Apple may send a name at sign-in | `Core/RegistrationContracts.swift:205`, `Core/AuthChannelService.swift:53` | `api/registration/create`, `api/login/apple` |
| Email address | Yes | App Functionality | The server keeps the address that Apple sends at first sign-in, if there is one | `Core/AuthChannelService.swift:51` | `api/login/apple` |
| Physical address | Yes | App Functionality | Saved addresses, if you add them | `Core/ParticipantForm.swift:11` | `api/user/address/action` |
| Precise location | Yes | App Functionality | Walked map cells, check-ins, visited places, optional sharing. Details below. | `Core/RoamLiveService.swift:25`, `App/SessionBackgroundLocationTracker.swift:43` | `api/roam/reveal`, `api/roam/checkin`, `api/roam/presence`, `api/play/arrive` |
| Coarse location | No | – | The weather request sends the middle of a cell of about 5.5 km. The route only answers it. No separate stored rough location was found. | `Core/MapSearchPlayerService.swift:101-125` | `api/map/weather` |
| Photos or videos | Yes | App Functionality | Only pictures you choose or take | `Core/ProfileAvatarUpload.swift:144` | `api/common/uploadOSS` |
| Audio | Yes | App Functionality | Sound tasks in play upload a clip | `Core/PlayPhotoEvidence.swift:21-30` | `api/common/uploadOSS` |
| Gameplay content | Yes | App Functionality | Saved runs, answers, endings | `Core/PlayRuntimeGap.swift:614` | `api/play/run-session/save`, `api/play/ending` |
| Other user content | Yes | App Functionality | Posts, comments, chat, club and topic texts | `Core/IMSendReceiptMerge.swift:10` | `api/im/send` and the community routes |
| Customer support | Yes | App Functionality | Reports and play feedback | `App/CheinDataSafetyLive.swift:36`, `Core/JourneyLoopSource.swift:367` | `api/v1/community/reports`, `api/play/feedback/submit` |
| User ID | Yes | App Functionality, Analytics | Account number, also on each usage event | `Core/AnalyticsEventClient.swift` (`actorScope`) | all signed-in routes |
| Purchase history | Yes | App Functionality | Orders and tickets the account already has. In the US also passes bought through Apple: Apple's purchase number, price, currency and dates. | `CheinUI/Sources/L13Orders/OrderDetailView.swift` | order and ticket routes, `api/platform-pass/apple/transactions` (new) |
| Search history | Yes, to be safe | App Functionality | The words you search for are sent. Whether they are kept is UNKNOWN. | `Core/MPGap/PlayerContent/PlayerContentRound2Service.swift:12` | `api/search/unified` |
| Product interaction | Yes | **Analytics**, App Functionality | Usage events: page opened, search sent, play started and so on. Only after consent and sign-in. | `App/PlayerParityBViews.swift:23-45` | `api/analytics/events/batch` |
| Other data types | Yes | App Functionality | Chinese ID card number, only when a host registers to publish | `Core/PublisherIdentityRegistration.swift:30` | `api/publisher/identity` |
| Fitness (steps) | Declared, but **not collected in this build** | App Functionality | The step reader exists but is never switched on: `App/ReviewedPlayerWriteLeases.swift:1805` does not pass a value for it | `App/IPhonePedometerProvider.swift:17` | none |
| Other data types: phone model and iOS version | **Yes** | App Functionality | Every sign-in (Apple, SMS code, password) sends the model name (for example "iPhone 17") and the iOS version, for the list of signed-in devices. Not the name you gave your phone, and no device number. | `SignInDeviceFields` in `Core/AuthChannelService.swift` (PR #718, batch 20) | the sign-in routes; the list needs server PR #470 |
| Device ID | Declared, but **not collected in this build** | App Functionality | The device check is part of the same switched-off step feature | `App/AppAttestStepAssertionProvider.swift` | the enrolment route is marked missing: `Core/ChinaReviewedRouteCapability.swift:1626` |
| Crash, performance, other diagnostics | **No for this build** | – | iOS crash reports are kept on the phone. The upload stops because its route is not allowed. | `App/PlatformTelemetryWiring.swift:41-49` | `api/app/diagnostics` (not on the deployed server) |
| Push token | Not collected | – | The app never asks Apple for one: the upload route is not allowed | `Core/DevicePushTokenUpload.swift:17` | none |
| Payment info, contacts, health, browsing history, sensitive info, ads data | No | – | Not found in what the build can send | – | – |

For the first submission, keep Fitness and Device ID ticked, so that App Store Connect and the app's privacy file say the same. Saying too much is allowed; the two must match. Remove both in one code change later.

### Location in detail

| Use | Leaves the phone? | Seen by others? |
|---|---|---|
| Home city | The setting says it is matched on the phone and never uploaded (`CheinUI/Sources/L15Account/PrivacyScreen.swift:654`) | No |
| Nearby places and teams | Yes, the position is sent with the search | No |
| Check-in at a place | Yes. The server keeps the place you visited. | No |
| Roam walk | Yes. The server keeps the map cells you walked, linked to the walk. | No |
| "Let people nearby see me" | Yes, about every 30 seconds while it is on. Off by default. | Yes. The server rounds to three decimals, about 100 metres. Apple counts three decimals as **precise**. |
| Sharing with your team | **Not working today.** The app calls `api/team/area/*`; the deployed server does not have it (server PR #466 is an open draft). | No |
| Sharing with one chosen person | **Closed.** The route is marked missing (`Core/ChinaReviewedRouteCapability.swift:1451`). | No |

### Compared with the privacy file in the app

`Resources/PrivacyInfo.xcprivacy` lists 17 types. Two do not happen in this build: Fitness (`:139`) and Device ID (`:151`). Diagnostics are not listed, which is right **only while the upload stays closed**. If the server flag `appDiagnostics` and the route are opened, add Crash Data, Performance Data and Other Diagnostic Data to both places first. Mark them linked, because the upload carries the person's sign-in.

Phone model and iOS version (PR #718, batch 20) belong to Other Data Types. That type is already in the privacy file (`:218`), linked and for App Functionality. The answer in App Store Connect stays the same, but the note above that entry names only the ID card number. Batch 20 does not change that note; add the phone model and iOS version to it in a later code change. The privacy policy must name them too.

User ID lists only App Functionality (`:25`). Usage events also carry it, so add Analytics there in the next code change. Until then, tick both in App Store Connect.

### Where older files disagree

| Topic | Older answer | Right today |
|---|---|---|
| Product interaction | `app-privacy-20261210.md`: App Functionality only, and it says the privacy file agrees | **Analytics and App Functionality.** The privacy file has both (`:211-212`). `PRIVACY-LABELS.md` is right. |
| Purposes | `app-privacy-answers.md` and `app-store-pack.md`: only App Functionality for everything | Wrong for Product interaction |
| Crash data | All three say no crash code exists | The code exists since PR #649. The upload is closed. The answer stays No for now. |
| Fitness | All say collected; `PRIVACY-LABELS.md` asks the owner to check | Not collected in this build |
| Device ID | All say collected | Not collected in this build |
| Background location | `app-privacy-answers.md`: this build does not use it. `app-store-metadata-checklist.md`: no background mode | Wrong. It is used: `Config/Info.plist:41` |
| Shared location | `AGE-RATING.md`: No. `app-store-pack.md`: Yes, if you choose it | **Yes** |
| Voice messages | `PRIVACY-LABELS.md` and `app-privacy-20261210.md`: uploaded | The voice route is marked missing (`Core/ChinaReviewedRouteCapability.swift:1440`). Audio is still collected through sound tasks. |
| Chat evidence | Several name `api/im/message/edit` | That route is marked missing (`:1386`). Chat uses `api/im/send`. |
| Number of data types | `app-store-metadata-checklist.md`: 12. `app-store-pack.md`: 12 | 17 in the privacy file |
| Shared storage reason `1C8F.1` | `app-privacy-answers.md`, English part: not used | Used by the widgets. The privacy file is right (`:237`). |
| Background audio | `app-store-pack.md`: used for stories | Not declared. Only location (`Config/Info.plist:41`). |

---

## 3. Review notes for Apple

Paste this only when the check under **Before pasting** is done.

```text
WHAT THE APP DOES
Chein is a city walking and events app. People walk a city, light up a map, collect stamps and badges, join local clubs and find events at real places. Languages: Simplified Chinese and English.

ADULTS ONLY
The app is for people 18 and older. The first sign-in action on a device asks "Are you 18 or older?". Choosing "under 18" closes sign-in on that device.

LOOK AROUND WITHOUT AN ACCOUNT, FROM ANY COUNTRY
On first launch the app shows a privacy notice. You can decline and still look around. Home, search, topics, official events, the city map and the Square (posts and comments) can be read without an account. Posting, liking, commenting and messaging need sign-in. You do not need to be in China to read them.

SIGN IN
Use the review account in the App Review Information fields. Other people sign in with Apple, or with a mainland China (+86) phone number and an SMS code. [PASSWORD SENTENCE: choose one below] There is no WeChat sign-in in this version.

ROUTES AND PLACES
Routes are made for real places. Today they are in Chinese cities. The first routes in the United States are published right after approval; they are content on our server and need no app update.
You can open and read every route from your desk: Home, choose a route. Story, stops and map are shown without being there. Checking in at a stop needs you to be near it, so a route cannot be finished from outside the city. The attached video shows a complete run.
Starting a roam works anywhere with location allowed: Roam tab, start a roam, then walk outside.

PERMISSIONS
Location (While Using): home city, nearby places, check-ins, on-site play and recording a roam. The app never asks for "Always".
Camera: scan a code, take a photo for a task, stamp, post or profile, or view an AR scene.
Microphone: record a sound task or measure loudness in a sound game, after a tap.
Photos (add only): save a card or picture when you choose to. Choosing a photo uses the system picker.
Motion and Fitness: the step feature is not offered in this version, so this question should not appear.
Notifications: this version does not register for push.

BACKGROUND LOCATION (2.5.4)
Location is the only background mode. It runs only during a roam or city orienteering run that the person started, with the iOS location indicator. A roam stops when it is paused or finished, or on sign-out. To test: Roam tab, start a roam, lock the screen and walk.

SHARING LOCATION
Off by default. During a roam, "Let people nearby see me" shows a rough position to nearby players after a separate consent. It can be turned off at any time.

IN-APP PURCHASES (UNITED STATES STOREFRONT ONLY)
Two non-renewing passes: 30 days and 365 days. A pass opens the self-play routes on our server, in every city, for the account that bought it. It is valid for its whole time and does not renew.
Where: Me > Pass. Choose a plan, tap Buy. "Restore Purchases" is on the same page. Please sign in with the review account first; the pass belongs to the account and is there again after signing in on another device.
Please test with the sandbox. Our server accepts sandbox purchases for the review account.
On other storefronts the app sells nothing. Tickets in the app are for events at real places and cannot be bought in this version.

NOT AVAILABLE IN THIS VERSION
The app file contains three small HTML games: City Monopoly, City Mist and City Orienteering (the HTML version). They are not available in this version. A link to one of them shows "Not available yet". No server setting switches them on; that needs a new version of the app, which we would submit for review.
Importing outside games is also not available in this version.

USER CONTENT (1.2)
Report: use the "..." menu on a post, comment, club, topic or chat. Block: in the same menus. Blocked content is hidden at once. The list of blocked people is under Messages > "..." > Blocked. Texts and pictures are checked by the server, and reports go to our team.

ACCOUNT DELETION (5.1.1)
Me > Settings > Delete account. The person confirms with an SMS code or with Apple. There is a 7-day period to change your mind.

CONTACT
Me > Settings > About > Contact us shows the support phone number.
```

**Password sentence.** Use the version that matches the server switch `passwordSignIn` on the day of submission, and remove the words in square brackets:

- Switch off: `There is no password sign-in in this version.`
- Switch on: `Members with a +86 number who set a password in Settings can also sign in with that number and password.`

Do not change the switch while Apple reviews the app, or the note becomes wrong.

Sign-in fields: **the owner enters a review account in App Store Connect.** Never put it in this repo.

Give the review account some content before review: one club, one event ticket, one chat, one finished route run. Do not give it a pass, or the reviewer cannot buy one.

**Without GPS.** The App Store build has no demo mode that plays a route without being there. The three HTML games can be played without GPS, but they are closed in this build. So the reviewer can read routes and see a finished run in the review account, and the video shows play. Attach a video of 2 to 3 minutes from a real phone: open a route, walk to two stops, answer, finish, buy a pass in the sandbox, restore it.

**Before pasting**, check every sentence against the final build and the owner's list of open points, once on a phone.

Older review notes that are no longer right:

| File | What is wrong |
|---|---|
| `app-review-notes.md` | Says +1 phone sign-in works, team location sharing works, and live support chat works |
| `app-store-review-notes.md` | Says version 0.1.0, no server address, no review of real content possible |
| `app-store-pack.md` | Says background audio is used. Its Chinese description says the app does not track in the background; a roam does record in the background. |
| `cb42-app-store-copy.md` | Says iPad app, five tabs, no location in the background |
| `cb17-app-review.md`, `release-checklist.md` | Describe an old build with no server address |
| `ugc-1.2.md` | Describes the old screens. The blocked list from the server is not live yet. |

---

## 5. Mainland China and US stores

| Need | Mainland China | United States | Who |
|---|---|---|---|
| ICP filing number for the app | Needed. The app name and company must match the filing. The value is empty now (`Config/OwnerValues.xcconfig:19`). | – | OWNER |
| Game approval number | Needed if the app counts as a game | – | LAWYER |
| AI service filing | Ask. The app shows a number only if the server sends one. | – | LAWYER |
| Privacy policy web address | Needed, Chinese | Needed, English | OWNER, LAWYER |
| Terms of use | Your own terms or Apple's standard licence | Same. The English draft in `docs/legal/` is not approved. | OWNER, LAWYER |
| Support web page | Needed. It must open and show how to reach you. | Same, in English | OWNER |
| Phone sign-in | +86 works | +1 is **not** offered: the server accepts only mainland numbers. Use Sign in with Apple. | Server release later |
| Purchases | Off | **On:** month pass and year pass, only through Apple's In-App Purchase. Tickets to real events may not be sold that way (3.1.3(e)); in 1.0 they are not sold in the app. | See "The two passes" |
| Routes | Live | Published by the owner right after approval | OWNER |

### Availability

- Choose **mainland China and the United States**, nothing else for now. "All markets" means these two; every other country would need its own check of texts, age rules and content.
- Release: choose **"Manually release this version"**. After approval, publish the US routes first, then release the app in both countries. Customers then never see an empty US.

### The two passes

Create them in App Store Connect as drafts and submit them **together with the version**. A product ID cannot be used again once it is deleted.

| Field | Month | Year |
|---|---|---|
| Type | Non-Renewing Subscription | Non-Renewing Subscription |
| Reference name | Chein Pass 30 days | Chein Pass 365 days |
| Product ID | `com.chengyinhub.chengyinApp.pass.month` | `com.chengyinhub.chengyinApp.pass.year` |
| Availability | United States only | United States only |
| Price | USD 5.99 | USD 39.99 |
| Display name (English, US) | `30-Day Pass` | `365-Day Pass` |
| Description (English, US) | `Opens self-play routes for 30 days.` | `Opens self-play routes for 365 days.` |
| Review screenshot | The pass page with this plan chosen | The same |
| Review note | One-time purchase, no renewal. Sign in with the review account. | The same |

Also needed: an In-App Purchase key (stays on the server, never in this repo), and one web address on our server for Apple's messages about purchases and refunds, for production and for sandbox.

**European Union.** If you choose any EU country, declare your trader status first. Apple removes apps without it. If you do not need the EU now, leave those countries out.

No web address is written here, because none for the policy, terms or support is in the repo. This check could not open your website: its network rules block it.

---

## 6. Screenshots and preview

Apple's rule on 2026-12-22 (App Store Connect Help, "Screenshot specifications"):

| Set | Size, portrait | Needed? |
|---|---|---|
| iPhone, Dynamic Island, medium | 1206 × 2622 or 1179 × 2556 | Apple's summary says at least one is required. Its table says scaled larger pictures are used if this set is missing. **Upload it.** |
| iPhone, Dynamic Island, large | 1320 × 2868, 1290 × 2796 or 1260 × 2736 | Upload it too |
| iPhone, Face ID, large | 1284 × 2778 or 1242 × 2688 | Only if the large Dynamic Island set is missing |
| iPad | – | Not needed. iPhone-only app. |

Use 1 to 10 pictures for each size, without transparency. Do each set in Chinese and in English. A preview video is optional; it may only show the app itself. The older files `appstore-screens.md` and `screenshot-plan-20261210.md` name only the 6.9-, 6.5- and 6.1-inch sets, and one calls 6.1-inch optional.

| Order | Screen | Chinese caption | English caption | Real or sample |
|---|---|---|---|---|
| 1 | Roam map with lit tiles | 走到哪，亮到哪 | Walk the city. Light it up. | A real test walk, away from anyone's home |
| 2 | Home | 看看城里有什么 | See what's in your city | Real, public topics and events |
| 3 | Topic detail | 每条街都有故事 | Every street has a story | A real, live topic |
| 4 | Passport | 护照收好每一步 | Your passport keeps it all | An own test account |
| 5 | Clubs | 加入俱乐部，一起出发 | Join a club, walk together | A real club that agreed |
| 6 | Square | 看看大家在哪儿走 | See where everyone's walking | Own posts, or written permission |

**Must not show sample data as real:** Square, clubs, chat, event lists, numbers of people, ratings and leaderboards. The old plan uses built-in sample screens (`--design-fixture`) with invented people and events. They are fine for layout tests, not for the store.

**Do not show:** prices, pay buttons, the pass page, the three HTML games, push messages, a person's face, name, number or home. Do not show map screens where an "unavailable" message is visible.

---

## 7. Release switches

| Switch | App Store build | TestFlight | Set in the code now |
|---|---|---|---|
| `RELEASE_CHANNEL` | `app-store` | `testflight` | `app-store` if nothing is set (`scripts/release/archive.sh`). A TestFlight build made this way cannot be submitted. |
| `QUESTIFY_CITY_GAMES_PREVIEW` (three HTML games) | NO | YES | NO, `Config/Release.xcconfig:15`; YES only through the channel above |
| `v1NoPurchase` (no buying, payout, withdrawal) | true | true | true, `Core/ReleaseCommerce.swift`. The US passes get their own list of countries and do not change this switch. |
| Passes sold on iOS | US storefront only | US storefront only | false everywhere, `CheinUI/Sources/L12Passes/L12PassesData.swift:334`. The server switch for Apple passes decides as well: first the review account, after the US routes are live everyone. |
| Sign-in with phone number and password | OWNER decides | Same | No build switch. The button appears only for +86 and only when the server sends `passwordSignIn: true` (PR #848, batch 20: `App/AppSession+PasswordSignIn.swift`). The review notes must match. |
| Old sign-in with username and password | Off | Off | Off outside Debug, `App/AppSession.swift:1094` |
| Import game | Hidden | Shown | Follows `QUESTIFY_CITY_GAMES_PREVIEW` (PR #823, batch 20: `CheinUI/Sources/CheinRoute/CheinRoute.swift`, `gameImportLive`) |
| Outside games | Off | Off | Off, `App/ReviewedAreaSwitch.swift` (`externalGames`) |
| Teen access | Off | Off | Off, `App/CheinAgeGateLive.swift:10-15`, `Core/AgePolicy.swift` |
| `QUESTIFY_WECHAT_SDK_APPROVED` | 0 | 0 | 0, `Config/Base.xcconfig:66` |
| WeChat app ID | Placeholder | Placeholder | `Config/OwnerValues.xcconfig:8` |
| Alipay scheme | Empty | Empty | `Config/Base.xcconfig:57` |
| `QUESTIFY_CITY_GAME_REGION` (city board) | Empty | Empty | Empty outside Debug, `Config/Base.xcconfig:42-44` |
| `QUESTIFY_SIGNUP_NOTICE_URL` (start a topic yourself) | Empty, so hidden | Same | `Config/Release.xcconfig:12` |
| `QUESTIFY_SHARE_BASE_URL` | Empty, so "copy link" is hidden | Same | `Config/OwnerValues.xcconfig:22` |
| `QUESTIFY_ASSOCIATED_DOMAINS` | NO, web links do not open the app | Same | `Config/Base.xcconfig:70` |
| `QUESTIFY_ICP_FILING` | **Your number** | – | Empty, `Config/OwnerValues.xcconfig:19` |
| `CY_WEATHERKIT_ENABLED` | NO | NO | NO, `Config/OwnerValues.xcconfig:30` |
| Usage events | On, after consent and sign-in | Same | No build switch. On unless the person turns it off (`Core/PrivacyAnalyticsPreference.swift:97`). The off switch stays hidden until the server has it (server PR #469). |
| Crash upload | Closed | Closed | `App/PlatformTelemetryWiring.swift:45`, and server flag `appDiagnostics` |
| Push | Closed | Closed | `Core/DevicePushTokenUpload.swift:17` |
| Debug and test hosts | Out | Out | `tools/check_release_excludes.py` passes |

The live values of server flags are UNKNOWN. Read them on the server before the submission build.

---

## 9. What was checked

Run on Linux on 2026-12-22, on `ab92f222b`. **To do:** when batch 20 is in `ui/preview-1220`, run this list again, write the new commit here and at the top, and correct the line numbers in this file.

| Check | Result |
|---|---|
| `check_release_excludes.py` | PASS |
| `check_release_sample_data.py` | PASS, 103 known entries in 18 files, none new |
| `check_info_plist_usage.py` | PASS |
| `check_privacy_manifest.py` | PASS, 17 types |
| `check_release_config.py` | PASS |
| `check_release_preflight.py` | PASS |
| `check_account_deletion_path.py` | PASS. It only checks that the path exists. |
| `check_log_redaction.py` | PASS |
| `check_l2_environment_configs.py` | PASS |
| `check_missing_string_keys.py` | PASS |
| `audit_client_ops_surfaces.py --check` | PASS |
| `lint_no_release_print.py` | PASS |
| `check_design_lint.py` | PASS |
| `check_design_fixture_release_exclusion.py` | PASS |
| `check_account_compliance.py` | Could not run: it needs a folder that is not in this repo |
| `check_gltf_linked.py`, `check_signing_evidence.py` | Not run: they need a built app or signing output |

Not checked: a built app, a real phone, App Store Connect, the live server and its flags, your website, picture and name rights.

Older files kept as they are, because a test or script reads them: `app-privacy-answers.md`, `app-review-notes.md`, `app-store-review-notes.md`, `appstore-screens.md`. **This file is the newer one.**
