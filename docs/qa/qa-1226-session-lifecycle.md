# QA-1226 D: account change, expired sign-in, restart, clock and region

Branch `qa/1226-session-lifecycle`, read on `ui/batch-1222-b32` at `915faa21f`. The line numbers below are for that
commit (this branch adds only this file and one test). Found by reading only: nothing was run on a phone and no
product server was called.

First I read the two repairs named in the brief: QA-517 (#1304, `d435e8337`), where the own name and photo now come
from the profile read and are kept across the session answer, and QA-515 (#1302, `83d7f2a15`, `49886a412`), the
theme draft saved after a restart. The member-change path these repairs touch is well covered:
`AppSession.logout` → `forgetMember` (App/AppSession.swift:7516–7545), the identity fence that drops retained owners
(App/AppSession.swift:7096–7136), the expired-page hold (Core/SessionExpiryNotice.swift:39), and keys built with the
account for almost every draft and journal. The findings below are the gaps that are left.

Owner areas: ui-1 kit/home/passport/profiles/settings/sign-in; ui-2 clubs/publishing/theme editor;
ui-3 events/orders/messages/posts/sign-up; games.

## Refresh on batch 34 (2026-12-26, `c2c59fb381`)

Read again on `ui/batch-1222-b34`. D-01, D-02, D-03, D-05, D-06, D-09 and suspicion S-03 are repaired, and D-07 is
repaired except for one key. Open: D-04, D-08, `island.announcedCoopInvites` (D-07) and S-05. Nine lines left
`KNOWN_OPEN` and the check that pinned D-03 is deleted. No new finding. The table of stores below is from the first
reading; only the rows of the findings are updated.

## Findings (most severe first)

### QA1226-D-01 (P1, ui-1): saved participants are one list for the whole phone, shared by every member
- Status on batch 34: **repaired** by `00a0eed64b` (#1444): the phone-wide list is gone, only the member's server list is shown, and the old key is removed.
- Where: `App/AccountView.swift:1407` (`CYParticipantAddressStore.storageKey = "cy.member.participants.v1"`),
  `:1459` (`@AppStorage` of the list), `:583` (the 常用参与人 row opens it). The row picks this local list when
  `session.participantReader` is not configured (`:575`), and `App/AppCompositionRoot.swift:642–644` returns no
  participant access unless `productionGatesEnabled` is on.
- Steps: use a build without production gates (any TEST build). Member A signs in, opens 我的 › 常用参与人 and saves
  a participant (full name, mobile number, last 4 digits of the ID, emergency contact). A signs out. Member B signs in
  on the same phone and opens 常用参与人.
- What the player sees: B sees A's participants, can edit or delete them, and can make one the default. The list is
  in plain UserDefaults. It is not keyed by member and nothing clears it (`forgetMember`,
  `DeletedAccountLocalData.clearCaches` and account deletion do not name it).
- Who reaches it: AccountView opens from the event sign-up "my sign-ups" link (`App/NativeSessionServices.swift:275–281`)
  and from the `pages/member/index/index` route when no tab switch is offered (`App/MPReviewedPageScreen.swift:249–256`).
  In a production build with the participant lease, the server list is shown and this fallback is not reached.
- Smallest repair: key the stored list by namespace and account (or show nothing and "sign in again" when the server
  reader is missing), and remove `cy.member.participants.v1` in `DeletedAccountLocalData.clearCaches`.

### QA1226-D-02 (P2, ui-1 / roam walk): the location purpose consent of one member counts for the next
- Status on batch 34: **repaired** by `dc469bb7c3` (#1444): the answer is removed at sign-out and when the member changes.
- Where: `App/RoamLiveSessionView.swift:105` (`@AppStorage("roamLivePurposeAcceptedV1")`), read at `:1313`
  (`purposeAccepted = storedPurposeAccepted`), and `App/CheinDataL03RoamWalkLive.swift:43` and `:59`. The key is only
  removed when the consent is withdrawn in privacy settings (`App/AppSessionRoamConsent.swift:35`), never at sign-out
  or a member change.
- Steps: A taps GO on a walk and accepts the location purpose card. A signs out. B signs in and taps GO.
- What the player sees: B is never asked. The walk starts and records B's location under consent that A gave.
- Smallest repair: key the answer by account (`roamLivePurposeAcceptedV1.<namespace>.<accountID>`), or remove it in
  `forgetMember`.

### QA1226-D-03 (P2, ui-1 sign-in): after an expired sign-in, a different member signing in never runs the member clean-up
- Status on batch 34: **repaired** by `d49ed45888` (#1444): `commitNewSession` compares with the remembered member (`lastMemberID`, kept over a restart), so `forgetMember` runs. The same member signing in again keeps the drafts. The check that pinned this gap is deleted.
- Where: `App/AppSession.swift:3459`, `if let old = account?.id, old != result.account.id { forgetMember() }`. After a
  401, `expireIfMatching` (`:7599–7618`) has already set `account = nil`, so `old` is nil and `forgetMember` is
  skipped. `commitChannelLogin` (`:3452–3453`) only commits when `account == nil`, so a normal sign-in never meets the
  condition. The expiry path itself does not call `DeletedAccountLocalData.clearCaches()` and does not reset
  `pendingDeepLink` (compare `:7528` and `:7541–7544` with `:7611`). The same happens at a cold start whose saved
  sign-in is refused (`bootstrap`, `:7372–7377`). `noteAccountPersistence` already knows the remembered account
  (App/AppSession+DiscoveryReading.swift:90–98), but it only uses it for play continuation keys.
- Steps: A is signed in, and the server refuses A's token (expired, or signed out on another phone). The 登录已过期
  notice shows. B signs in on the same phone.
- What stays from A: `URLCache.shared` (pictures and answers A loaded through the shared session), the offline play
  nodes cache, the "my data" copy file, A's lead-group outbox, A's certificate labels, A's NPC chat-records answer,
  and a deep link A opened but did not finish (it then opens for B). The keyed stores do not show A's data to B, but
  they stay on the phone until someone signs out on purpose. The comments on `forgetMember` (`:7539`, "a changed member") and
  `LeadGroupOutboxStore` (CheinUI/Sources/L09ClubOffice/LeadGroupStore.swift:306–311) promise that a member change
  clears them.
- Smallest repair: in `commitNewSession`, compare with the remembered account (`rememberedPersistenceAccountID`)
  instead of `account?.id`, or call `forgetMember()` from `noteAccountPersistence` when the transition is
  `.accountSwitch`. An expiry followed by the same member signing in again must keep the held page and drafts, as it
  does now.

### QA1226-D-04 (P3, ui-3 posts): edit history times read in the phone's zone
- Status on batch 34: **open**. Now at `App/SquareWorkspaceView.swift:413`.
- Where: `App/SquareWorkspaceView.swift:397–407`. A server time without a zone is parsed with
  `local.timeZone = TimeZone.current`. The app rule (CheinUI/Sources/CheinRoute/CheinZone.swift:13–14, rule 4) says
  such a text is Beijing time.
- What the player sees: on a phone outside China, the times in 修改历史 are wrong by the gap to Beijing (for example
  16 hours in California).
- Smallest repair: `local.timeZone = CheinZone.beijing` (or `BeijingServerTime.beijing`).

### QA1226-D-05 (P3, games / circle offers): days left of a merchant review are counted from the phone's midnight
- Status on batch 34: **repaired** by `bfa820bb0e` (#1454): the day is read, counted and shown in Beijing time.
- Where: `App/PlayPlayerAndCircleViews.swift:476–485`. The server day (`yyyy-MM-dd`, rule 3: Beijing) is parsed with
  `parser.timeZone = TimeZone.current`.
- What the player sees: outside China, "days left" of the 30-day review window can be off by one around midnight.
- Smallest repair: parse in Beijing time.

### QA1226-D-06 (P3, ui-1 settings): the region and dial code of the last member stay after sign-out
- Status on batch 34: **repaired** by `59f8c592e9` (#1444): both keys go at sign-out, at deletion and when another person signs in. An expiry alone keeps them on purpose.
- Where: `App/UserMarketMemory.swift:12–13`. They are only replaced at the next phone or Apple sign-in (`:36–44`).
  `logout` and `expireIfMatching` do not remove them.
- What the player sees: after a US member signs out, the guest sees the US market (legal pages, support contact,
  search keywords, the event time zone fallback through `CheinZone.eventFallback`) until someone signs in.
- Smallest repair: remove both keys in `forgetMember` and in the expiry path.

### QA1226-D-07 (P3, several areas): smaller settings of one member that the next member inherits
- Status on batch 34: **four** of five repaired: hidden stamps and profile background `5f09d38802` (#1444), upload consent `3f1a88c774` (#1371), story audio answer now kept per member `bfa820bb0e` (#1454). Open: `island.announcedCoopInvites`, now at `App/NativeR2/Island/IslandSources.swift:134`.
- `hiddenStampIDsV1`, `App/RoamReceivedStampMetadataView.swift:350`: received stamps that A hid stay hidden for B.
- `cy_scan_media_upload_consent`, `App/MPGap/AccountPublish/TemplateScanARViews.swift:467`: the creator upload
  consent of A counts for B (ui-2).
- `play.nr2.storyAudio.consented`, `App/NativeR2/Story/NR2StoryReaderParts.swift:245`: the story audio consent (games).
- `l01.userBg`, `CheinUI/Sources/L01Frame/L01BPictures.swift:9`: the profile background A chose is B's (ui-1; read
  live only by the post feed preview today).
- `island.announcedCoopInvites`, `App/NativeR2/Island/IslandSources.swift:133`: invite ids already announced for A
  (ui-3 messages).
- Smallest repair: key each by account, or remove it in `forgetMember`.

### QA1226-D-08 (P3, ui-3 discover): the 今天 / 明天 search filter uses the phone's day
- Status on batch 34: **open**. Now at `CheinUI/Sources/L02Discover/L02DiscoverData.swift:534-548`.
- Where: `CheinUI/Sources/L02Discover/L02DiscoverData.swift:485–500`. The `yyyy-MM-dd` sent to the server is built
  without a time zone, so in the phone's zone. Rule 3 of `CheinZone` gives server days in Beijing.
- What the player sees: a China-market player on a phone in another zone asks for the wrong Beijing day for part of
  every day.
- Smallest repair: `formatter.timeZone = CheinZone.eventFallback()`, or Beijing for the CN market.

### QA1226-D-09 (P3, ui-2 publishing): "today" of the merchant apply calendar is the phone's day
- Status on batch 34: **repaired** by `3f1a88c774` (#1371): `current` and `todayKey` use the Beijing calendar.
- Where: `CheinUI/Sources/L18Publish/L18TpmCalendar.swift:31–39`. `current` and `todayKey` use a Gregorian calendar
  in the phone's zone, while the days offered are server days (Beijing).
- What the player sees: from a phone behind Beijing, yesterday (Beijing) can still be picked, and the server
  refuses it.
- Smallest repair: give the calendar `CheinZone.beijing`.

## Suspicions (not proven by reading)

- S-01: no answer is compared with the server clock (no use of the HTTP `Date` header or any offset, found by grep).
  Countdowns, the sign-up deadline and the ticket windows trust the phone's clock, so a phone that is wrong by hours
  shows a closed event as open, or the reverse, until the server refuses it.
- S-02: the onboarding first-stamp photo (`CheinUI/Sources/L01Frame/OnbStampPhoto.swift:116–120`) is one file for the
  phone. If onboarding can be shown again after a sign-out with the photo step skipped, a second member would see
  the first one's photo (`Onboarding.swift:1374–1380`). I did not confirm when onboarding comes back.
- S-03 (**repaired** by `bfa820bb0e`, #1454: one box per member; old rows without a session id are dropped):
  `NR2XmasCardMemory` (`App/NativeR2/Story/NR2XmasFinaleView.swift:152–165`) stores the card number and claim
  code under `runKey = "<topicID>:<sessionID>"` (`App/PlayExperienceView.swift:1752`). When the route has no session
  id, two members on the same phone share the key, and the second one is shown the first one's claim code. It is the
  Christmas hunt and it is live now, so this is worth a quick check.
- S-04: drafts of chat messages are kept in memory only (`App/MessageActionComposer.swift:47`). If the system ends
  the app, text that was not sent is lost without a word. The live CheinUI chat (`CheinUI/Sources/L06Messages/ChatView.swift:2427`)
  keeps nothing either.
- S-05: progress of an imported external game is stored per game, not per member
  (`Core/ExternalGameImport.swift:1122–1126`).
- S-06: uploads use foreground `URLSession`s (for example `Core/ProjectNodeImageUpload.swift:181`). After hours in
  the background, an upload in flight fails. I did not check every form to see whether it says so and offers a retry.

## Checked, no finding
- Several 401 answers at once: the first one sets `token = nil`, so the others no longer match
  (`expireIfCurrentCredential`, App/AppSession.swift:7593–7597). `SessionExpiryPresentationState` shows one notice and
  one sign-in sheet. The guest choice stays available, so a guest does not get stuck.
- Text typed when the sign-in expires: `ExpiredPageHold` keeps the open page for the same member, and
  `MessageComposerModel` keeps the chat draft for the same account and conversation (App/MessageActionComposer.swift:41–49).
- A walk in progress when the member changes: the roam controller is invalidated (App/AppSession.swift:7111), the
  journal key carries the scope (Core/RoamLiveContracts.swift:63–64), and the Live Activity ends with the phase.
  Local reminders are removed per owner (App/NativePlatformRuntime.swift:72–78). Widgets are cleared when the owner
  changes (test_widget_signout_clear.py).
- API answers are not cached: the shared transport uses an ephemeral session without a URL cache
  (Core/ResponseLimitedHTTPTransport.swift:43–53).
- Fixed-format date parsing: every fixed `dateFormat` that reads server text sets `en_US_POSIX` and a Gregorian
  calendar (checked with a script over all 77 formatters that have a fixed format). Club months are Gregorian on
  purpose (CheinUI/Sources/L08Clubs/ClubDatesSessions.swift:201–208).
- Permissions: the camera, location and pedometer paths of the play kits show a refused state with a link to
  Settings (CheinUI/Sources/L20Play/KitNative.swift:63–150), and so does the first-stamp camera.
- The sign-in token: Keychain, `WhenUnlockedThisDeviceOnly`, not synchronized (App/KeychainTokenStore.swift:15–41).
  No security finding.

## Stores on the phone

Built by the new test's discovery (fixed UserDefaults keys and fixed folders; 129 found). "yes" means removed at
sign-out. "no, keyed" means kept for the same member and not readable by another one. "on purpose" means a setting
of the phone. **no** means an open finding. Not listed: Keychain items (the sign-in token: cleared; the roam history,
private home journal, enrollment, template authoring, image upload and square workspace stores: keyed by scope
through `ProjectEditSecureStorage` or by their own owner key), the App Group widget values (cleared, see the widget
test), and memory-only caches (fenced by the identity change).

| Store | Kind | File | Cleared on sign-out |
|---|---|---|---|
| `activityId` | key | `CheinUI/Sources/L02Discover/U3PushModel.swift` | on purpose: not a stored key: a push payload field, a form field name or a key fragment the discovery picks up |
| `ar-models` | folder | `App/PlayKitRealityModel.swift` | on purpose: crash reports, public theme index, downloaded public models and packages, finished games (Mist, Monopoly) |
| `chein.haptics.enabled` | key | `CheinUI/Sources/CheinDesign/CheinTokens.swift`, `Core/HapticsService.swift` | on purpose: build switch and haptics, phone settings |
| `chein.nativeUI` | key | `App/QuestifyApp.swift` | on purpose: build switch and haptics, phone settings |
| `CheinFrameMeter` | key | `CheinUI/Sources/CheinRoute/CheinPerf.swift` | on purpose: debug frame meter |
| `city.island` | key | `App/CityIslandModel.swift` | yes |
| `city.mono.local.v1` | key | `App/CityKit/CityMonoRules.swift` | on purpose: feature switches and finished games out of scope (Monopoly) |
| `CityActionBudgetOriginal` | folder | `App/AppSession.swift` | no, keyed by member (kept for the same member) |
| `CityGameActions` | folder | `App/ReviewedCityGameLease.swift` | yes |
| `cityIsland.demo` | key | `App/CityIslandModel.swift` | yes |
| `cityLiveOnMapV1` | key | `App/CityKit/CityLiveOnMap.swift` | on purpose: feature switches and finished games out of scope (Monopoly) |
| `CityMonoDeeds` | folder | `App/CityKit/CityMonoGame.swift` | on purpose: crash reports, public theme index, downloaded public models and packages, finished games (Mist, Monopoly) |
| `CityParticipationOriginal` | folder | `App/AppSession.swift` | no, keyed by member (kept for the same member) |
| `club-welcome-note-original` | folder | `App/MPFirstClubApprovals.swift` | no, keyed by member (kept for the same member) |
| `ClubBadgeOriginalRequests` | folder | `App/AppSession.swift` | no, keyed by member (kept for the same member) |
| `ClubGovernanceIntents` | folder | `App/AppSession.swift` | no, keyed by member (kept for the same member) |
| `ClubOrdinaryAdmissionPending` | folder | `App/ClubOrdinaryAdmissionComposition.swift` | no, keyed by member (kept for the same member) |
| `ClubOwnerRefundLocks` | folder | `App/AppSession.swift` | no, keyed by member (kept for the same member) |
| `conversationId` | key | `CheinUI/Sources/L02Discover/U3PushModel.swift` | on purpose: not a stored key: a push payload field, a form field name or a key fragment the discovery picks up |
| `cy.album.seen` | key | `App/DesignSystem/CYAlbum.swift` | on purpose: "shown once" marks and a removed legacy flag; no member data |
| `cy.chapterRead.v1:` | key | `Core/ChapterReadingPosition.swift` | no, keyed by member (kept for the same member) |
| `cy.member.participants.v1` | key | `App/AccountView.swift` | yes (D-01, #1444; the key is only removed now) |
| `cy.play.` | key | `App/PlayRuntimeGapProduction.swift` | on purpose: not a stored key: a push payload field, a form field name or a key fragment the discovery picks up |
| `cy_ai_npc_intro_seen` | key | `App/MerchantStoreCharacterView.swift` | on purpose: "shown once" marks and a removed legacy flag; no member data |
| `cy_kit_draft:` | key | `Core/PlayKitDraftStore.swift` | no, keyed by member (kept for the same member) |
| `cy_map_kind` | key | `Core/MPGap/PlayRoam/PlayRoamGapModels.swift` | on purpose: sound, motion and map display switches of this phone |
| `cy_playTitleCardSeen` | key | `App/PlayThemePresentation.swift` | on purpose: "shown once" marks and a removed legacy flag; no member data |
| `cy_scan_media_upload_consent` | key | `App/MPGap/AccountPublish/TemplateScanARViews.swift` | yes (D-07, #1371) |
| `cy_temp_editor_advanced_open` | key | `App/TemplateAuthoringView.swift` | on purpose: "shown once" marks and a removed legacy flag; no member data |
| `cy_xmas_cards_v1` | key | `App/NativeR2/Story/NR2XmasFinaleView.swift` | replaced by `cy_xmas_cards_v2.` + member (S-03, #1454) |
| `ExternalGames-v1` | folder | `Core/ExternalGameImport.swift` | on purpose: crash reports, public theme index, downloaded public models and packages, finished games (Mist, Monopoly) |
| `hiddenStampIDsV1` | key | `App/RoamReceivedStampMetadataView.swift` | yes (D-07, #1444) |
| `home_city_location_declined` | key | `App/HomeCityLocationConsentHost.swift` | on purpose: "shown once" marks and a removed legacy flag; no member data |
| `homeIndex.manualCity` | key | `App/SearchMapStartArea.swift`, `App/SessionHomeFeedView.swift` … | on purpose: chosen and recent city of the home page, no member data |
| `homeIndex.recentCities` | key | `CheinUI/Sources/L01Frame/L01Home.swift`, `CheinUI/Sources/L02Discover/MapCity.swift` | on purpose: chosen and recent city of the home page, no member data |
| `im-` | key | `CheinUI/Sources/L02Discover/U3PushModel.swift` | on purpose: not a stored key: a push payload field, a form field name or a key fragment the discovery picks up |
| `im-file-drafts` | folder | `App/AppSession.swift` | no, keyed by member (kept for the same member) |
| `im-video-drafts` | folder | `App/AppSession.swift` | no, keyed by member (kept for the same member) |
| `imCoopInviteReminderEnabled` | key | `App/IMInviteReminderController.swift` | on purpose: phone-level switches (the member analytics choice is keyed: privacy_analytics_member_v1) |
| `incoming-share-capture-v1` | key | `Core/DoorReferralContracts.swift` | on purpose: owner mark of the widget board; a guest share link captured before sign-in |
| `island.announcedCoopInvites` | key | `App/NativeR2/Island/IslandSources.swift` | **no** (QA1226-D-07) |
| `l01.home.city` | key | `CheinUI/Sources/L01Frame/L01Home.swift` | on purpose: chosen and recent city of the home page, no member data |
| `l01.home.recent` | key | `CheinUI/Sources/L01Frame/L01Home.swift` | on purpose: chosen and recent city of the home page, no member data |
| `l01.roam.fog` | key | `CheinUI/Sources/L01Frame/L01RoamMapSheets.swift` | on purpose: map display switches of this phone (shareNearby only seeds the switch; the share itself is per session) |
| `l01.roam.mapStyle` | key | `CheinUI/Sources/L01Frame/L01RoamMapSheets.swift` | on purpose: map display switches of this phone (shareNearby only seeds the switch; the share itself is per session) |
| `l01.roam.reduceMotion` | key | `CheinUI/Sources/L01Frame/L01RoamMapSheets.swift` | on purpose: map display switches of this phone (shareNearby only seeds the switch; the share itself is per session) |
| `l01.roam.shareNearby` | key | `CheinUI/Sources/L01Frame/L01RoamMapSheets.swift` | on purpose: map display switches of this phone (shareNearby only seeds the switch; the share itself is per session) |
| `l01.userBg` | key | `CheinUI/Sources/L01Frame/L01BPictures.swift` | yes (D-07, #1444) |
| `l03.mapDisplay.earlier` | key | `CheinUI/Sources/L03RoamLive/L03FogMemory.swift` | on purpose: map display switches of this phone (shareNearby only seeds the switch; the share itself is per session) |
| `l03.mapDisplay.fog` | key | `CheinUI/Sources/L03RoamLive/L03FogMemory.swift` | on purpose: map display switches of this phone (shareNearby only seeds the switch; the share itself is per session) |
| `l08.calendar.subscribed` | key | `CheinUI/Sources/L08Clubs/L08MeetupPages.swift` | on purpose: "shown once" marks and a removed legacy flag; no member data |
| `l18-template-editor` | folder | `CheinUI/Sources/L18Publish/TemplateEditorScreen.swift` | no, keyed by member (kept for the same member) |
| `l19.cityPet.v1.` | key | `CheinUI/Sources/L19Games/L19CityPetModel.swift` | no, keyed by member (kept for the same member) |
| `lead-group.outbox.` | key | `CheinUI/Sources/L09ClubOffice/LeadGroupStore.swift` | yes |
| `merchant-npc-knowledge-review` | key | `Core/MerchantNPCKnowledgeRecoveryMetadata.swift` | no, keyed by member (kept for the same member) |
| `merchant.settleRemind.coopSettle` | key | `App/MerchantLedgerSettlementOverview.swift` | on purpose: phone-level switches (the member analytics choice is keyed: privacy_analytics_member_v1) |
| `MerchantOfferWithdrawal/original-v1` | folder | `App/AppSession.swift` | no, keyed by member (kept for the same member) |
| `MetricKitPending` | folder | `App/MetricKitReporter.swift` | on purpose: crash reports, public theme index, downloaded public models and packages, finished games (Mist, Monopoly) |
| `mist` | folder | `App/MistSession.swift` | on purpose: crash reports, public theme index, downloaded public models and packages, finished games (Mist, Monopoly) |
| `mode` | key | `App/TemplateAuthoringView.swift` | on purpose: not a stored key: a push payload field, a form field name or a key fragment the discovery picks up |
| `model` | folder | `App/MPGap/AccountPublish/TemplateScanModelImport.swift` | on purpose: crash reports, public theme index, downloaded public models and packages, finished games (Mist, Monopoly) |
| `modelSizeCm` | key | `App/MPGap/AccountPublish/TemplateScanARViews.swift` | on purpose: not a stored key: a push payload field, a form field name or a key fragment the discovery picks up |
| `motion2.checklist.done` | key | `App/NativeR2/Motion/MotionR2Flows.swift` | on purpose: "shown once" marks and a removed legacy flag; no member data |
| `nativeR2.cityOrientation` | key | `App/NativeR2/CityOrientation/CityOrientationFlags.swift` | on purpose: feature switches and finished games out of scope (Monopoly) |
| `npcChat.hasRecords` | key | `Core/NPCChatRecordsAnswer.swift` | yes |
| `OfficialActionSafety` | folder | `App/AppSession.swift` | no, keyed by member (kept for the same member) |
| `onboarding.completed.v1` | key | `App/WelcomeView.swift` | on purpose: "shown once" marks and a removed legacy flag; no member data |
| `onboarding.flow.seen.v1` | key | `App/WelcomeView.swift` | on purpose: "shown once" marks and a removed legacy flag; no member data |
| `OnbStamp` | folder | `CheinUI/Sources/L01Frame/OnbStampPhoto.swift` | on purpose: the first stamp photo of onboarding, taken before any sign-in (see the suspicion list of the report) |
| `p3_analytics_queue_v1` | key | `Core/AnalyticsEventClient.swift` | no, keyed by member (kept for the same member) |
| `packages` | folder | `Core/ExternalGameImport.swift` | no, keyed by member (kept for the same member) |
| `page` | key | `CheinUI/Sources/L02Discover/U3PushModel.swift` | on purpose: not a stored key: a push payload field, a form field name or a key fragment the discovery picks up |
| `pass_reveal_seen_v1` | key | `App/PassMembershipViews.swift` | on purpose: "shown once" marks and a removed legacy flag; no member data |
| `passLibrary.network` | key | `App/PassMembershipViews.swift` | no, keyed by member (kept for the same member) |
| `PersonalLocationSharePending` | folder | `App/AppSession.swift` | no, keyed by member (kept for the same member) |
| `play-help-pending:v1` | key | `App/PlayHelpLadderPanel.swift` | no, keyed by member (kept for the same member) |
| `play-nodes-offline` | folder | `Core/PlayNodesOfflineCache.swift` | yes |
| `play.bgmOn` | key | `Core/ChapterStoryContracts.swift` | on purpose: sound, motion and map display switches of this phone |
| `play.freeVisit.purposeShown` | key | `App/FreeExplorationViews.swift` | on purpose: "shown once" marks and a removed legacy flag; no member data |
| `play.headsUp.walkingReminderShown.v1` | key | `Core/HeadsUpSafetyLayer.swift` | on purpose: "shown once" marks and a removed legacy flag; no member data |
| `play.musicOn` | key | `Core/ChapterStoryContracts.swift` | no, keyed by member (kept for the same member) |
| `play.narrationOn` | key | `Core/ChapterStoryContracts.swift` | on purpose: sound, motion and map display switches of this phone |
| `play.nr2.storyAudio.consented` | key | `App/NativeR2/Story/NR2StoryReaderParts.swift` | no, keyed by member (D-07, #1454) |
| `play.voiceOn` | key | `Core/ChapterStoryContracts.swift` | no, keyed by member (kept for the same member) |
| `play_reduced_motion` | key | `Core/ChapterStoryContracts.swift` | on purpose: sound, motion and map display switches of this phone |
| `PlayContentPrefetch` | folder | `App/PlayRecoveryViews.swift` | on purpose: crash reports, public theme index, downloaded public models and packages, finished games (Mist, Monopoly) |
| `preferences.language` | key | `App/QuestifyApp.swift`, `Core/AppPreferences.swift` | on purpose: app language, a phone setting |
| `preferences.userMarket.accountRegion` | key | `App/UserMarketMemory.swift` | yes (D-06, #1444) |
| `preferences.userMarket.signInDialCode` | key | `App/UserMarketMemory.swift` | yes (D-06, #1444) |
| `privacy_analytics_device_unsent_v1` | key | `Core/PrivacyAnalyticsPreference.swift` | on purpose: phone-level switches (the member analytics choice is keyed: privacy_analytics_member_v1) |
| `privacy_analytics_device_v1` | key | `Core/PrivacyAnalyticsPreference.swift` | on purpose: phone-level switches (the member analytics choice is keyed: privacy_analytics_member_v1) |
| `privacy_analytics_member_v1` | key | `Core/PrivacyAnalyticsPreference.swift` | no, keyed by member (kept for the same member) |
| `ProfileLocalCovers-v1` | folder | `Core/ProfileLocalCoverFileStore.swift` | no, keyed by member (kept for the same member) |
| `progress` | folder | `Core/ExternalGameImport.swift` | **no** (QA1226 suspicion S-05) |
| `quest-cert.labels.` | key | `CheinUI/Sources/L05Journey/QuestCertModel.swift` | yes (sign-out only; keyed by member too) |
| `questify.ageGate.adult.v1` | key | `CheinUI/Sources/L01Frame/L01Login.swift` | on purpose: age gate asked once per device (product decision, L01Login.swift) |
| `questify.ageGate.declined.v1` | key | `CheinUI/Sources/L01Frame/L01Login.swift` | on purpose: age gate asked once per device (product decision, L01Login.swift) |
| `Questify/c9-replacement-intent` | folder | `Core/ChapterReplacementInvitationCoordinator.swift` | on purpose: crash reports, public theme index, downloaded public models and packages, finished games (Mist, Monopoly) |
| `Questify/CouponManagementLocks` | folder | `App/SessionCouponManagementView.swift` | no, keyed by member (kept for the same member) |
| `Questify/roam-private-pending-v1` | folder | `Core/RoamPrivatePendingJournal.swift` | no, keyed by member (kept for the same member) |
| `QuestifyOfflineQueue` | folder | `App/SessionOfflineRetrySupport.swift` | no, keyed by member (kept for the same member) |
| `QuestifyParticipantPending-v1` | folder | `Core/ParticipantFileJournal.swift` | no, keyed by member (kept for the same member) |
| `questWidget.cityProgress` | key | `Core/QuestWidgetBoard.swift` | yes |
| `questWidget.community` | key | `Core/QuestWidgetBoard.swift` | yes |
| `questWidget.event` | key | `Core/QuestWidgetBoard.swift` | yes |
| `questWidget.nextStop` | key | `Core/QuestLiveActivityContent.swift` | yes |
| `questWidget.owner` | key | `Core/QuestWidgetBoard.swift` | yes |
| `questWidget.pendingRoute` | key | `Core/QuestWidgetBoard.swift` | yes |
| `questWidget.roamDays` | key | `Core/QuestWidgetBoard.swift` | yes |
| `reg-` | key | `App/CheinDataL03RoamWalkLive.swift` | on purpose: not a stored key: a push payload field, a form field name or a key fragment the discovery picks up |
| `roam_fog_off` | key | `Core/MPGap/PlayRoam/PlayRoamGapModels.swift` | on purpose: sound, motion and map display switches of this phone |
| `roam_reduced_motion` | key | `Core/ChapterStoryContracts.swift` | on purpose: sound, motion and map display switches of this phone |
| `roamLivePurposeAcceptedV1` | key | `App/AppSessionRoamConsent.swift`, `App/CheinDataL03RoamWalkLive.swift` … | yes (D-02, #1444) |
| `saleEndAt` | key | `App/CheinDataL18PublishLive.swift` | on purpose: not a stored key: a push payload field, a form field name or a key fragment the discovery picks up |
| `scan-model-inbox` | folder | `App/MPGap/AccountPublish/TemplateScanModelImport.swift` | on purpose: crash reports, public theme index, downloaded public models and packages, finished games (Mist, Monopoly) |
| `scan-models` | folder | `App/MPGap/AccountPublish/TemplateScanModelImport.swift` | on purpose: crash reports, public theme index, downloaded public models and packages, finished games (Mist, Monopoly) |
| `scene_sound_haptics` | key | `Core/SettingsSoundPreferences.swift` | on purpose: sound, motion and map display switches of this phone |
| `selfPlayQuota` | key | `App/CheinDataL18PublishLive.swift` | on purpose: not a stored key: a push payload field, a form field name or a key fragment the discovery picks up |
| `spotlight.topics.enabled` | key | `App/TopicSpotlightIndexer.swift` | on purpose: phone-level switches (the member analytics choice is keyed: privacy_analytics_member_v1) |
| `SquareCloudDrafts-v1` | folder | `App/SquareCloudComposerView.swift` | no, keyed by member (kept for the same member) |
| `SquarePostMedia` | folder | `App/SquarePostVideoViews.swift` | no, keyed by member (kept for the same member) |
| `story.audio` | key | `App/NativeR2/Island/IslandSources.swift` | on purpose: feature switches and finished games out of scope (Monopoly) |
| `Studio2Drafts` | folder | `CheinUI/Sources/CheinRoute/Studio2Draft.swift`, `CheinUI/Sources/L18Publish/Studio2EditorBlocks.swift` | no, keyed by member (folder per account; removed at account deletion only) |
| `Studio2Results` | folder | `CheinUI/Sources/L18Publish/Studio2ResultsSource.swift` | no, keyed by member (folder per account; removed at account deletion only) |
| `Studio2Site` | folder | `CheinUI/Sources/L18Publish/Studio2SiteStore.swift` | no, keyed by member (folder per account; removed at account deletion only) |
| `ticketId` | key | `CheinUI/Sources/L02Discover/U3PushModel.swift` | on purpose: not a stored key: a push payload field, a form field name or a key fragment the discovery picks up |
| `TopicSpotlight` | folder | `App/TopicSpotlightIndexer.swift` | on purpose: crash reports, public theme index, downloaded public models and packages, finished games (Mist, Monopoly) |
| `u3.inviteResume.shown` | key | `CheinUI/Sources/L01Frame/U3InviteResumeModel.swift` | on purpose: "shown once" marks and a removed legacy flag; no member data |
| `usage_moments_sent_v1` | key | `Core/UsageMoments.swift` | no, keyed by member (kept for the same member) |

## The test

`Tests/ContractChecks/test_qa1226_member_store_clearing.py` finds every fixed UserDefaults key and every fixed folder
under Application Support, Caches or Documents. It fails when one is neither cleared in the member clean-up, keyed by
member, nor listed: `DEVICE` (device settings, with reasons), `KEYED_INSIDE` (keyed in a way the discovery cannot
see, with reasons) or `KNOWN_OPEN` (the findings above). A stale entry fails too, as does a known-open store that
has been repaired. To confirm the test works, I added two throw-away files and removed them afterwards:
an unkeyed `@AppStorage("l06.probe.draftText")` made it fail, and a key built as `prefix + account` passed.

## Not covered
- Keychain items, the App Group and memory-only singletons are not part of the test's discovery. They are checked
  only by reading, above.
- Keys built only at run time (no fixed text) are not discovered. They are almost all built with the account.
- Dice story play, Monopoly, Mist and Orienteering (skipped on purpose). Buttons that never run, refused writes and
  double sends, and routes and fields belong to the other QA agents.
- Restore after the system ends the app was checked for the drafts and journals named above, not for every form.
  Background upload retry (S-06) and onboarding repeat (S-02) are open.
- Non-Gregorian calendars and 12-hour clocks: checked for parsing (POSIX locale everywhere). Display goes through
  `Date.FormatStyle` with the phone's locale, which is correct.
