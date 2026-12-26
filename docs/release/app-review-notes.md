# App Review notes: Chein / 城瘾 1.0 (iPhone)

Paste the "Notes" section into App Store Connect → App Review Information → Notes. Everything below describes what the Release build on `crit/safety` (from `native/launch-1217`) does when signed in against a live backend. Each claim names the screen a reviewer can open. Where a screen is not live in this build, the note says so instead of describing it.

Owner decisions this rests on: iPhone only (2026-11-29); v1 has no in-app purchase or in-app payment (2026-12-01, `docs/parity-g9/noiap.md`); the audio background mode is not declared (2026-12-17); v1 is for adults only (K02, 2026-12-18).

## Notes (paste)

**What the app is.** Chein is a real-world city exploration and events app. Players join in-person walks, city orienteering rounds and club events at physical venues. On site the app shows the map, check-ins, photos and scores, and it connects players with local clubs.

**Adults only.** Chein 1.0 is for people 18 and older. The first time the sign-in page opens on a device, a system alert asks "Are you 18 or older?" (你已年满 18 周岁吗？). Choosing "I'm under 18" (未满 18 周岁) closes sign-in and shows that Chein is currently for people 18 and older. The in-app legal text says the same in its "Rules for minors" section (未成年人规则).

**Sign in.** Phone number with an SMS code (+86 in China, +1 in the US) or Sign in with Apple. WeChat sign-in is not in this version.

**Purchases and payments (3.1.1 / 3.1.3).** This version has no in-app purchase and takes no payment of any kind. No screen shows a buy, pay, renew, top-up or tip button, and no screen sends the user to buy elsewhere. A signed-in player uses only what the account already holds: the ticket wallet and entry QR code, owned routes, pass status and read-only order history. Free events can be registered for in the app. A paid-only event shows its details and listed price as information, with no sign-up button. Redeem codes from partners (schools, venues) only create seats at in-person events and never unlock digital content. There are no withdrawal, payout or tipping screens.

**Background location (2.5.4).** The only background mode is location. It is used only while a roam walk or a city orienteering run the player started is in progress, with the blue location indicator visible. A roam walk records the walked route and check-ins, and stops when the walk ends, the player pauses it or signs out. An orienteering run counts walking distance and stops when the run ends. Location permission is "While Using the App"; the app never asks for "Always". To try it: Roam tab → Start roaming → lock the screen and walk.

**Location use and sharing (5.1.1 / 5.1.2).** Location is used to set the home city, show nearby places, teams and events, confirm check-ins and on-site play, and record roam walks. Check-ins, nearby searches and roam walks send the precise location to our server; weather requests send only the centre of a cell about 5 km wide. While a play page is open and in front, the phone also compares its position with the next stops for a nearby-stop alert; these readings stay on the phone, end when the page is left, and the alert can be turned off in the play's tools. Teammates see a player's approximate area (about 500 m) only after that player turns on sharing in a team activity (play page → Tools → Teammates' areas), which is off by default. It ends after 30 minutes, or when the player stops it. No other player sees it.

**User-generated content: report and block (1.2).**
- Square (广场): every post and comment has ⋯ → 举报 (Report). The post menu also has 拉黑作者 (Block author), and tapping an author shows 拉黑 (Block).
- Post detail: Report on the post and on each comment, and 屏蔽 (Block) on the author.
- Clubs: on a club page, hold a post or use its ⋯ menu to report it or block its author. The club's own ⋯ menu reports the club, and each club event can be reported.
- Topics: a topic's ⋯ menu → 举报 offers report reasons.
- Chat: ⋯ in a conversation has 举报这条消息 (Report this message), 举报对方 (Report them), 拉黑 / 解除拉黑 (Block / Unblock) and 隐藏会话 (Hide chat).

Reports go to our trust team with a reason and are reviewed against the community guidelines. Players can follow their reports in Messages → ⋯ → 我的举报 (My reports). Blocking takes effect on the server and on this phone. The blocked person's posts and comments disappear from Square and post detail right away, their club posts disappear from club pages, and they can no longer message the player. Messages → ⋯ → 黑名单 (Blocked) lists the people blocked on this phone and lets the player unblock them.

**Account deletion (5.1.1(v)).** Me → Settings → 账号注销 (Delete account). The player confirms with an SMS code (or Apple for Apple accounts). The request can be withdrawn during the cooling-off period on the same screen.

**Contact.** Me → Settings → About → Contact us (联系我们): live support chat and a support phone number (9:00–21:00).

**Markets and languages.** Mainland China and the United States, in Simplified Chinese and English (the app follows the phone's language). Merchant tools are not in this version.

## Demo account (not pasted publicly)

- Phone and code go in App Store Connect → App Review Information → Sign-in, not in this repo.
- Backend: set `APP_REVIEW_PHONE` (11 digits) and `APP_REVIEW_CODE` (6+ digits) on the production server (hengyin f91e408af). That number then gets no SMS and accepts only that code.
- Before review, register the account for one upcoming event and add it to one club. The reviewer then sees the ticket wallet, a club home and an event check-in. The ticket is issued to the account before review; nothing is bought in the app.
- The age alert appears once on the reviewer's device. Choose "I'm 18 or older".

## Things this note deliberately does not claim

These items are true of the code today. Change the paste text above only after the build changes.

- **Blocked list is per phone.** The backend has no route that lists blocked members, so 黑名单 shows only the people blocked from this phone. Blocks made on another device still apply on the server (feeds, search and chat are filtered there) but are not listed. See `handoff/CRIT-SAFETY-REPORT.md`.
- **Other members' profiles are not available in this build.** Tapping an author opens a page that says the player couldn't be found (`friend-profile` is not live). There is no profile content to report; the author can still be reported and blocked from the post, comment, club post or chat. The native profile screens already have Report and Block wired to the live endpoints for when they go live, and they say "not available yet" when they have no real member ID.
- **Topic reviews** on a live topic are sample content in this build, so reporting a review says it isn't available yet. Reporting the topic itself works.
- **Club post comments** are not shown for live clubs in this build, so there is nothing to report there.
- **The age question is asked on the device**, once, before sign-in. The backend has no age-policy flag yet (`agePolicy=adults` is not implemented server-side), so the client always asks.
- Core contains StoreKit code (`Core/WorkshopStoreKitLauncher.swift`) that nothing references. No screen can start a purchase.

## Push notifications (server settings, not in git)

`apns.enabled=true`, `apns.keyId=ZJ6LZYB3KY`, `apns.teamId=9VHY8N755R`, `apns.keyPath=<server path to AuthKey_ZJ6LZYB3KY.p8>`, bundle `com.chengyinhub.chengyinApp`. Seller: Shanghai Chengyin Technology Co., Ltd.
