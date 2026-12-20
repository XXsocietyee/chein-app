# G-4 English + accessibility — cloud guest results

| Field | Value |
|---|---|
| Date | 2026-12-19, 9:43–10:15 PM PT |
| Chat slug | `qa-accessibility-test-pass` |
| Batch | G-4 of G-1..G-3 screens (S11, S12) |
| Build | `origin/qa/parity-1219` @ `aedbbe924`, Debug, iPhone 17 simulator, arm64 |
| Host | TEST only: `https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech` |
| Launch | `-AppleLanguages (en)`, `QA_CTSIZE` AccessibilityXXXL, `--uitesting-reduce-motion`, `--uitesting-dark`, `--e2e-test-host` |
| Role | Guest. No SMS sign-in. |
| Plan | `handoff/FEATURE-WALKTHROUGH-PLAN.md` on `origin/native/launch-1217` §5.3 |
| Maestro | `e2e/maestro/qa-matrix` on `origin/qa/matrix-1219` |
| Shots | `QA/cloud/shots/qa-accessibility-test-pass/` |

Score: **1 PASS, 15 FAIL**. Logged-in rows were not run.

## Results

| ID | Result | Evidence | Screenshots |
|---|---|---|---|
| P01 | FAIL | At AccessibilityXXXL the consent sheet fills the screen, the title is off-screen, and Agree / Not now sit below the fold and do not scroll into reach. Swipe does not dismiss. At default size, Agree and Not now reach guest home, swipe stays on the sheet, and no grabber shows. Privacy Policy opens “Document not yet provided”. | `p01-consent.jpg`, `p01-default-newbuild.jpg`, `p01-privacy-guide-default.jpg`, `p01-swipe-default.jpg`, `p01-after-agree-default.jpg`, `p01-after-decline-default.jpg` |
| P02 | FAIL | “Are you 18 or older?” appears. Under 18 shows “You can't sign up yet”. 18+ opens the phone form, which clips at AX. A second attempt asks again, so the decline is not remembered. No 14–17 guardian path. Maestro `r04` passed. | `p02-age-alert.jpg`, `p02-under18.jpg`, `p02-adult-form.jpg`, `p02-second-attempt.jpg`, `maestro-r04-age-alert.jpg` |
| S14 | FAIL | Only the under-18 block exists. The plan target is under 14 blocked and 14–17 guardian authorization. | `p02-under18.jpg` |
| S01 | PASS | System tabs Home / Roam / Clubs / Posts are visible. Guest avatar has no presence dot. Profile opens a sign-in wall. | `s01-home.jpg`, `s01-avatar.jpg` |
| P05 | FAIL | Guest can open home and topic list/detail. Roam, Clubs, and Posts require sign-in. Create club asks for login. | `s01-roam.jpg`, `s01-clubs.jpg`, `s01-posts.jpg`, `p05-create-club.jpg`, `p08-topic-list.jpg` |
| P06 | FAIL | Hero and menu are present. At AX, Shanghai wraps as Shan/ghai and Start exploring sits under the dock. Nearby events shows “Couldn't open the event list”. Log: `GET /prod-api/api/official/events: notConfigured`. No empty nearby card. | `p06-home.jpg`, `p06-nearby.jpg`, `p06-home-scrolled.jpg` |
| P07 | FAIL | Search, Filter, and city picker open. “Shanghai” and `zzzzqqq` both show Not found, with only an All chip. Query text truncates. City names wrap. Chinese query 上海 was not typed on the US keyboard. | `p07-search-submitted.jpg`, `p07-empty-submitted.jpg`, `p07-filter.jpg`, `p07-city-picker.jpg` |
| P08 | FAIL | Topic list loads (14 themes). 992001 loads (`POST /api/topic/info-to-user` 200) but title and description stay Chinese, the cover is a placeholder, and the title clips. 993056 loads; “Sign up now” truncates to “Sign up…”. Report flow needs a signed-in player (LOCAL). Maestro `r08` opened the topic, then failed because `tab.home` was hidden. | `p08-topic-list.jpg`, `p08-topic-992001.jpg`, `p08-topic-993056.jpg`, `maestro-r08-topic.jpg` |
| P09 | FAIL | Guest sees chapters 1, 2, and 3 with stop and game counts, not chapter 1 plus skeletons. No buy CTA. Play free covers chapter text. Details / Story / Route wrap mid-word. | `p09-chapters.jpg`, `p09-chapters-scrolled.jpg` |
| P34 | FAIL | `chein://referral/tok` shows “This invite link isn't valid” (`POST /api/referral/landing/referral` 200). `chein://seat/tok` shows “A friend invited you along” with Claim seat / Browse first; the title overlaps the pin and the sheet has a grabber. No real TEST invite token was available. | `p34-referral.jpg`, `p34-seat.jpg` |
| P44 | FAIL | Posts is sign-in gated, so “Pass not available yet” was unreachable as a guest. Maestro `r29` stopped on SMS login. Signed-in pass view is LOCAL. | `p44-posts.jpg` |
| C01 | FAIL | Clubs shows “Log in to view my clubs”. `chein://club/7006` shows “Sign in to view clubs”. Directory is not browsable as a guest. `clubMembership` is false. | `c01-clubs.jpg`, `c01-club-7006.jpg` |
| P48 | FAIL | `chein://topic/992001` and the universal topic link open the topic. A bad id shows “Link has expired”, and Back returns home. Unknown link shows “This page can't be opened”; the Home button is clipped at AX. Maestro `r18` failed on `tab.home` after the topic opened. | `p48-topic.jpg`, `p48-missing.jpg`, `p48-unsupported.jpg`, `p48-missing-back-home.jpg`, `maestro-r18-topic.jpg` |
| S02 | FAIL | Offline banner “You're offline. Content may not be up to date.” and Retry appear. At AX, Retry truncates to “Retry con…” and the cache line truncates. Maestro `r31` passed its offline assertions. | `s02-offline-home.jpg`, `s02-offline-clubs.jpg`, `maestro-r31-offline.jpg` |
| S11 | FAIL | AX5 clips or overlaps the task on consent, home, search, topic, clubs, links, and offline. xSmall English home is readable. Dock icons are labeled “Safari” and “Two People, Filled”. Increase Contrast and a full VoiceOver task pass were not scored in this run. | `p01-consent.jpg`, `p06-home.jpg`, `s02-offline-home.jpg`, `s11-home-xsmall.jpg` |
| S12 | FAIL | Chrome is English. Topic chips, titles, chapter rows, and descriptions stay Chinese. Many English labels truncate or wrap mid-word at AX. | `p08-topic-list.jpg`, `p08-topic-992001.jpg`, `p09-chapters-scrolled.jpg`, `p07-city-picker.jpg` |

## Maestro

| Flow | Result | Note |
|---|---|---|
| r04-age-gate | PASS | Age alert assertions passed under G-4 launch args. |
| r05-home-search | FAIL | Stopped in `ensure-signed-in`: SMS bridge `127.0.0.1:18120` refused. Guest batch has no SMS. |
| r08-topic-detail | FAIL | Topic opened. Assertion `tab.home` failed because the topic hid the tab bar. |
| r18-deeplinks | FAIL | Topic deep link opened. Assertion `tab.home` failed for the same reason. |
| r29-pass | FAIL | Stopped in `ensure-signed-in`: SMS bridge `127.0.0.1:18120` refused. |
| r31-offline | PASS | Offline banner assertions passed. AX truncation is scored under S02 / S11. |

## New issues

| Sev | Where | What | File |
|---|---|---|---|
| P1 | P01 consent, AccessibilityXXXL | Consent body is a non-scrolling `VStack`. At AX the title is off-screen and Agree / Not now are below the fold, so a guest cannot finish or decline the gate. | `App/UsageConsentGateView.swift:60` |
| P1 | P06 Nearby events | `GET /prod-api/api/official/events` fails with `notConfigured`. Screen shows “Couldn't open the event list” / “Connection hiccup”. | `CheinUI/Sources/L02Discover/TopicActivity.swift:537` |
| P1 | P05, C01 guest browse | Roam, Clubs, Posts, and club 7006 require sign-in. Plan expects a guest to browse clubs and roam. | `CheinUI/Sources/L01Frame/L01Clubs.swift:102`, `CheinUI/Sources/L08Clubs/ClubDetail.swift:367` |
| P1 | P09 topic 992001 | Guest sees all three chapters with real stop/game counts. Plan expects only chapter 1 and skeleton placeholders, and no buy CTA. | `CheinUI/Sources/L10Teams/TopicDetailView.swift` |
| P2 | P02 / S14 age gate | Only an under-18 block exists. Decline is `@State`, so a second sign-in asks again. No 14–17 guardian flow. | `CheinUI/Sources/L01Frame/L01Login.swift:69`, `CheinUI/Sources/L01Frame/L01Login.swift:86` |
| P2 | P07 search | Query “Shanghai” returns Not found. Result tabs All / Themes / Clubs with server counts do not appear. | `CheinUI/Sources/L02Discover/Search.swift` |
| P2 | S12 topic list and detail | English launch still shows Chinese topic titles, chips, and chapter rows. | `CheinUI/Sources/L10Teams/TopicDetailView.swift` |
| P2 | S11 dock VoiceOver | Roam icon label is “Safari”; Clubs icon label is “Two People, Filled”. | `CheinUI/Sources/L01Frame/L01Dock.swift:18` |
| P2 | P01 privacy guide, English | Privacy Policy shows “Document not yet provided” for the US-market legal copy. | `Resources/Localizable.xcstrings` (Document not yet provided) |
| P2 | P06, P07, P08, P09, S02 at AX | City chip, Filter, Sign up, Retry, and tab labels clip, wrap mid-word, or sit under the dock. | Home, search, topic detail, offline banner |
| P3 | P34 seat landing | Seat sheet shows a grabber and the title overlaps the pin at AX. Referral fixture `tok` is not a valid TEST invite. | seat landing sheet |
| P3 | P48 unknown link at AX | “This page can't be opened” is shown, but the Home button is clipped at the bottom. | unsupported-link sheet |
| P3 | Maestro r08, r18 | Flows assert `tab.home` after a topic deep link that hides the tab bar. | `e2e/maestro/qa-matrix` on `origin/qa/matrix-1219` |

## Log lines

```text
2026-12-19 21:46:01.460017-0800 Questify: [E2E] composition refused or failed GET /prod-api/api/official/events: notConfigured
2026-12-19 21:47:29.813700-0800 Questify: [E2E] POST /api/topic/info-to-user -> 200 480ms
2026-12-19 21:48:45.183542-0800 Questify: [E2E] POST /api/referral/landing/referral -> 200 409ms
2026-12-19 21:58:30.431280-0800 Questify: [E2E] POST /api/category/list -> error NSURLErrorDomain Code=-1200 TLS
2026-12-19 21:59:22.713985-0800 Questify: [E2E] POST /api/category/list -> 200 533ms
```

The TLS error recovered on the next category list call. Times are PT.
