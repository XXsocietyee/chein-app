You build the IPHONE side of starting a self-play route without contact details, for the US. Swift, repo XXsocietyee/chein-app. The server side is built at the same time by another agent, from the same agreement.

WHY: version 1.0 also opens in the US. US players sign in with Apple and have no Chinese phone number. Today nobody can start a self-play route without a name and a mainland mobile number, so a US player who buys a pass could not play. In the App Store build the sign-up notice has no address either, which closes the current way for everyone. This task adds a start that collects nothing.

BRANCH: create `ui/us-route-start-1222` from `ui/apple-pass-1222` (draft PR #820, which sells passes through Apple; its agent may still push, so merge that branch into yours before you finish). You are allowed to push `ui/us-route-start-1222` only. The draft pull request goes to `ui/apple-pass-1222` as its base, so the difference stays small.

THE AGREEMENT (both sides build from it; do not change a name silently, write problems in the PR under 'Questions')
1. `POST /api/topic/info-to-user` gets three new fields:
   - `platformPassCovered` (boolean): the signed-in member holds a pass that opens this route now. Always false for guests. `selfPlayPrice` keeps the normal price.
   - `platformPassIncluded` (boolean): a pass opens this route, whether or not this member has one. Same rule as the real coverage check (published, self-play, claimable, on the pass list). False when no pass channel is set up.
   - `contactlessStart` (boolean): this member can start the route now without name and phone, because the server switch is on and the order would cost 0 (free route, or covered by the member's pass). False for guests.
2. `POST /api/registration/create` with `ownerType: 1`, `payChannel: "APP"` and the new optional field `contactless: true`:
   - `realName` and `phone` are not needed. If they are sent, they are ignored and not stored.
   - No `activity_host_data_sharing` consent is needed, because no contact detail is collected or shared.
   - Allowed only if the order costs 0. Otherwise no order is created: `code` 409, `errorCode` `SELF_PLAY_NOT_FREE`.
   - Switch off: `code` 403, `errorCode` `SELF_PLAY_CONTACTLESS_DISABLED`.
   - `requestId` works as today: the same request again gives the same order.
   - After the answer the order is usable at once: the member can open and play the route with no further step.
3. Without `contactless: true` nothing changes for anyone: same required fields, same consent, same messages.

READ FIRST: PR #820 and its files Core/ApplePass.swift, Core/ApplePassDesk.swift, App/AppSession+ApplePass.swift; App/TopicSelfPlaySaleGate.swift; Core/TopicSelfPlayFlow.swift, TopicSelfPlayContracts.swift, TopicSelfPlayHTTPClient.swift (request id, the lock that is written before the order is created, the read after a lost answer); Core/TopicContracts.swift (`platformPassCovered` is already decoded there); the topic detail page in CheinUI and App with every state of its main button; Core/UserMarket.swift; the approved route list in ChinaReviewedRouteCapability and `selfPlaySignupRoutes()` in App/ReviewedPlayerWriteLeases.swift; NATIVE-RULES.md and Tests/ContractChecks.

BUILD
1. Core, fully tested: decode the three fields (missing means false), the contactless request, and a small start flow: one request id per intent, kept on the phone before it is sent, the same id after a lost answer, no second order.
2. The main button of a self-play route when the person's market is the US:
   - signed out: as today, sign in first.
   - `contactlessStart` true: "Start / 开始". One tap creates the order and opens the route exactly where the present flow ends after a successful sign-up. No form, no phone linking, no consent sheet, no price step.
   - not startable, `platformPassIncluded` true and the pass is for sale by the rules of PR #820: "Get Chein Pass / 购买通行证", which opens the pass page. After buying, the member is back on this route, the route is read again and the button says "Start".
   - anything else: the page as it is today.
   - A route that cannot be bought singly shows no single price in the US. Where the price would stand: "Included in Chein Pass / 包含在通行证内" when `platformPassIncluded` is true.
   - `SELF_PLAY_NOT_FREE`: read the route again and show the right button. `SELF_PLAY_CONTACTLESS_DISABLED`: the page as today.
3. China, unknown market, merchant accounts, a server that does not send the fields: nothing changes on screen and no new request is sent. Prove it with tests.
4. Every new state in Catalog.swift with fixture data, so it can be looked at in CheinHost. System controls, Dynamic Type, VoiceOver labels, 44 pt targets, success haptic, no sound.

WORDING, binding: professional product terms, no colloquial words, no developer words, no sentences that explain what a control does. Labels are nouns or verbs. Error and empty states: one short title, at most one short line, one action. Chinese and English for every text. Never mention other places to buy.

CODE RULES: AppSession.swift and AppCompositionRoot.swift have line limits; new code goes into extension files. New files under App/, Core/ and Tests/ need their entries in Questify.xcodeproj (see how PR #820 added its files). Changed routes need the approved list and its test.

TESTS: there is no Mac here, so the app cannot be compiled. Run the Core tests that work on Linux and the Python checks in Tests/ContractChecks that touch your files, and write the real output in the PR. Read your SwiftUI code twice for compile errors: actor isolation, Sendable, availability, exhaustive switches.

RULES
- Push early: a first commit within your first 15 minutes, then often. Every commit message contains [skip ci]. Do not start Mac runs and do not set the label ci-mac.
- DRAFT pull request, title starting with [WIP]. Do not merge anything.
- The repo is public: no secrets, no personal data, no real prices, no remarks about open legal points.
- Do not touch the embedded games, LegalCopy, or pages outside this task.
- If an open PR already does part of this, say so and do not do it twice.
- Commit trailer: Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>. The PR text ends with: 🤖 Generated with [Claude Code](https://claude.com/claude-code)
- PR text: short, plain English. What a player sees, what was tested with results, a table of all new texts in both languages, questions, what is not done, how to look at each state in CheinHost.
