# App Review notes: Chein / 城瘾 1.0 (iPhone)

Paste into App Store Connect → App Review Information → Notes. Owner decisions 2026-11-29: iPhone only; group/school passes stay on WeChat Pay, with this note; redeem codes grant event seats only; background audio kept.

## What the app is
Chein is a real-world city exploration and events app. Players join in-person walks, city orienteering rounds and club events at physical venues in their city. The app guides them on site (map, check-ins, photos, scoring) and connects them with local clubs.

## Payments (Guideline 3.1.1 / 3.1.3(e))
- **Event registrations and tickets** buy a seat at an in-person event with a fixed date, time, meeting point and host (an activity's detail page shows all four). They are real-world services consumed outside the app, so they are paid with WeChat Pay (China), Stripe or Apple Pay (US) under 3.1.3(e).
- **Group and school platform passes** are bundles of in-person event seats for a group or school class at physical venues (for example, a school's city-walk program). The pass is used by showing up at the venue; it unlocks no digital content, levels or features in the app. It is a real-world service under 3.1.3(e) and is paid the same way as event tickets.
- **Digital goods are not sold.** Workshop templates and any other digital items are not purchasable in this version (the in-app purchase path is off). If they are sold later, they will use In-App Purchase.
- **Redeem codes** come from partner channels (schools, venues) and only create event registrations (seats at in-person events). They never unlock digital content.
- **Host tips** only record an intent to tip an in-person host. No money is taken in the app.

## Background modes (2.5.4)
- **Location (background):** only while the player has started a roam walk or a city orienteering round and the blue location indicator is visible. It records the walked route and on-site check-ins. It stops when the walk ends. Demo: Roam tab → Start roaming → lock the screen and walk; the route keeps recording.
- **Audio (background):** OWNER, before submitting: in this build no audio keeps playing after the screen locks. The story-narration driver that would (`NativePlatformAudioDriver.storyNarration()`) has no caller, and the session builds `PlatformConsumerSessionOwner` without an audio driver. App Review tests this mode, so either wire narration first and then use this line: "Spoken narration of route stories and stop guidance keeps playing during a started walk or round with the screen locked. Demo: <exact path in the demo account> → play the narration → lock the screen.", or remove `audio` from `UIBackgroundModes` and delete this bullet. See release-readiness receipt, owner blocker 6.

## Account and safety
- Sign in with Apple or phone number (China +86, US +1). WeChat sign-in is not in this version. Account deletion: Me → Settings → Delete account (账号注销), next to the user agreement and About.
- User-generated content: every post, comment, profile, club post and chat has Report and Block. Reports are reviewed by our trust team; blocked users disappear from feeds and chats. Players can contact us in Me → Settings → About → Contact (customer service number), and see their reports in Settings → My reports.
- Age rating: 18+ (matches the privacy policy).

## Demo account
- Phone and verification code: entered in App Store Connect → App Review Information → Sign-in (not in this public repo).
- Backend: set `APP_REVIEW_PHONE` (the 11-digit number) and `APP_REVIEW_CODE` (6+ digits) on the production server (hengyin f91e408af). That number then receives no SMS and accepts only that code.
- The account is already registered for one upcoming ticketed event and is a member of one club, so the reviewer can see the ticket wallet, club home and an event check-in.

## Notes for the reviewer
- The app targets mainland China and the United States, in Simplified Chinese and English (it follows the phone's language).
- Merchant tools are not in this version.

## Push notifications (server settings, not in git)
`apns.enabled=true`, `apns.keyId=ZJ6LZYB3KY`, `apns.teamId=9VHY8N755R`, `apns.keyPath=<server path to AuthKey_ZJ6LZYB3KY.p8>`, bundle `com.chengyinhub.chengyinApp`. Seller: Shanghai Chengyin Technology Co., Ltd.
