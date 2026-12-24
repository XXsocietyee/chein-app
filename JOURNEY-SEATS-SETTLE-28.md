# journey-seats and journey-settle on live data (batch 28, 12-24)

You are a cloud agent of the UI lead ui-1. Read `PAGE-STANDARD.md` on this branch first (rules, checks, how to push, PR form). Your prompt names your page and your branch. One page per agent.

**Why.** In the released app 查看席位 in an order, and the mini-program links to seats and settlement, still open an old screen. The approved page exists natively, but only with sample data. After your work the live app opens the native page, with real data, and no control on it is a sample.

**Base:** `origin/ui/batch-1222-b28`, then merge `origin/ui/journey-invite-live-1224` (#1071, final 7d22c9f82) into your branch. It holds the pattern to copy: `App/CheinDataL05JourneyInviteLive.swift` (thin adapter around the old model), `L05JourneyInviteData.swift` (protocol, `L05HandOver` slot), `JourneyLandingLive.swift` (live page beside the sample page), the scripted provider for `@live`, its tests. **PR:** draft, into `ui/batch-1222-b28`, title `[WIP] Journey: <page> live (batch 28)`.

## The look
The approved HTML is the only visual spec: `proto/pages/roam-journey/journey.js` and the later files that change the page (`zzzz-r4-1219f.js`, `zzzzz-ui1-run-report.js`) on `origin/proto/studio-1221`. The native sample page (`CheinUI/Sources/L05Journey/JourneySeats.swift`, `JourneySettle.swift`) already has that look: take its building blocks, change no spacing, colour or text of the HTML. Something the old screen can do and the HTML does not show goes into the page's existing sheet or menu form, with short professional words; list each such place in the PR. App colours: black, white, grey.

## Data and safety
- The old model stays the only place that talks to the server: `PlayerJourneySeatsModel` / `PlayerJourneySettleModel` (`App/PlayerJourneyReadBindings.swift`), behind the same guards, with the same request ids and the same handling of an answer that never came. No new call, no Core change, no new route grant.
- Money, seats and invitations: a success line only after the server accepted. An unknown answer gets its own state with 查询结果, and is never sent twice.
- A link with a token (seat invitation, referral) comes from the adapter into the share sheet as one value. It never goes into page params, a log, a text field or a picture state. Share sheets go through the kit (`CheinShareTargets`, `L05ShareSheet(name:link:)`).
- Name and phone of a companion are personal data: only in the form and in the call the old screen makes. Never stored, logged or shown again in full. The form clears when it closes or the account changes.
- Params: `registrationId` (seats) or the run's ids (settle) come as digits only, through the root filter. Look how `CheinAppRoot` lets L05 params through and add only the keys you need.
- Not signed in: the page's own signed-out state; 登录 uses `PlayerJourneySignInBridge` (repaired in #1060). After sign-in the page reads again.
- Nothing sample in the live page: a part without data is left out, never filled.

## Page A: `journey-seats`, branch `ui/journey-seats-live-1224`
All nine actions of the old screen: read and read again on show, send a seat invitation and share it, save the card as a picture, withdraw an invitation (asks first), hand a seat to a companion (form with checks), who plays as whom and edit my own profile (native `profile-edit`), 去起点 to the play, the failed and the unknown answers. Ways in to switch: 查看席位 in the native order pages, `JourneyLanding` after a claimed seat, `JourneyReport.swift` ~656, and the link `subpackageJourney/pages/seats/index?registrationId=`.

## Page B: `journey-settle`, branch `ui/journey-settle-live-1224`
The result of a finished run: the numbers, the rank board with its scope and period, the rating (once), the share picture and the link the share issues on tap, and the way on (战报, 再玩一局, only where the target opens). 完局优惠卡 leads to passes, which iOS 1.0 does not sell: leave it out in Release (`MPCommerceGate.passesSoldOnIOS`). Ways in to switch: 结算 in the live report (hidden today, `JourneyReport.swift` ~734; show it when your page can open that run), the play recap if it links there, and the link `subpackageJourney/pages/settle/index`. `settle?pub=1` keeps opening the public activity or topic page.

## So that both agents, and the others, do not collide
- New files for your page: `JourneySeatsLive.swift` + `L05JourneySeatsData.swift` + `App/CheinDataL05JourneySeatsLive.swift` + own test file (B: `…Settle…`). In shared files (`Flow.swift`, `Catalog.swift`, `NativeSessionLinkIntake.swift`, `CheinDataL05JourneyLive.swift`) change only your page's lines.
- The link table is being changed by #1066 (`ui/links-next-1224`): add your link there only through the place #1071 uses in the intake; do not edit `App/MPParityDeepLinkEntry.swift`.
- The rest of L05 is being checked for native behaviour by `ui/native-d-b-1224`; your two pages are yours alone.

## Native behaviour and pictures
The seven checks of `NATIVE-D-28.md` hold for your page: system back, sheet height, largest text, VoiceOver names, haptics through the kit, keyboard in the form, pull to refresh that keeps the content. Add `<page>@live` and one state per outcome you built to the scripted provider and `host-states.txt`. PR text: one line `Pictures: page-id page-id@live …`, one line `Pictures-ax5: page-id@live`.

## Time
Batch 28 closes on 12-24 at 19:00 UTC. Push after each finished part. Switch the ways in LAST, in one commit of its own: until then the old screen stays, so a half page never reaches a player. Write "final: <commit>" in the PR text by 17:00 UTC, or say what is missing.
