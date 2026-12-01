# App Review notes: Chein / 城瘾 1.0 (iPhone)

Paste into App Store Connect → App Review Information → Notes. Owner decisions 2026-11-29: iPhone only; redeem codes grant event seats only; background audio kept. Owner decision 2026-12-01 ("v1 without IAP"): this version has no in-app purchase and no in-app payment of any kind; it replaces the 2026-11-29 payment notes (see docs/parity-g9/noiap.md).

## What the app is
Chein is a real-world city exploration and events app. Players join in-person walks, city orienteering rounds and club events at physical venues in their city. The app guides them on site (map, check-ins, photos, scoring) and connects them with local clubs.

## Purchases and payments (Guidelines 3.1.1 / 3.1.3)
- **This version has no in-app purchases and takes no payment of any kind.** There is no StoreKit, WeChat Pay, Alipay, Stripe or Apple Pay flow, for digital or physical items. No screen shows a buy, pay, renew, gift-purchase, top-up or tip button, and no screen tells the user to buy somewhere else.
- **Digital content is used only by accounts that already own it.** A signed-in player sees and uses the tickets, passes and routes their account already holds: the ticket wallet and entry QR code, joining a team with an owned ticket, playing owned routes, their pass status and library, and their order history (read-only).
- **Free events** can be registered for in the app. A paid-only event shows its details (and its listed price as information) with no sign-up button.
- **Redeem codes** come from partner channels (schools, venues) and only create event registrations (seats at in-person events). They never unlock digital content.
- **No withdrawals, payouts or tips.** There is no withdrawal, bank-card, payout or settlement screen, and no host tipping.
- A host may cancel their own event; registrations are refunded by the backend to the original payment. That is a refund, not a payment taken in the app.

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
- The account is already registered for one upcoming ticketed event and is a member of one club, so the reviewer can see the ticket wallet, club home and an event check-in. Its ticket was issued to the account before review; nothing is bought in the app.

## Notes for the reviewer
- The app targets mainland China and the United States, in Simplified Chinese and English (it follows the phone's language).
- Merchant tools are not in this version.

## Push notifications (server settings, not in git)
`apns.enabled=true`, `apns.keyId=ZJ6LZYB3KY`, `apns.teamId=9VHY8N755R`, `apns.keyPath=<server path to AuthKey_ZJ6LZYB3KY.p8>`, bundle `com.chengyinhub.chengyinApp`. Seller: Shanghai Chengyin Technology Co., Ltd.
