# Cloud QA results — qa-feature-walkthrough-testing

| Field | Value |
|---|---|
| Date | 2026-12-19 / 2026-12-20 (PT) |
| Chat | Qa feature walkthrough testing |
| App branch | `qa/parity-1219` @ `7a8a0fbd7` |
| Plan | `handoff/FEATURE-WALKTHROUGH-PLAN.md` on `origin/native/launch-1217` §5.3 G-1 |
| Device | iPhone 17 simulator, iOS 26.5, Debug arm64 |
| Backend | TEST only `--e2e-test-host https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech` |
| Batch | G-1 first launch: P01, P02, S01, S14; args `--uitesting-usage-consent-pending --reset-onboarding`; flow r04 |
| Screenshots | `QA/cloud/shots/qa-feature-walkthrough-testing/` |

## Results (G-1, first run)

| ID | Result | Evidence | Screenshots |
|---|---|---|---|
| P01 | FAIL | Fresh launch opened guest home with no 隐私保护 sheet; `permissions.yaml` failed on `authEntry.gate.privacyGuide`. | `p01_first_launch_no_consent_sheet.jpg` |
| P02 | FAIL | G-1 login showed the form with no age alert and a locked phone field; r04 path showed a binary 18 alert; decline was not remembered. | `p02_g1_login_no_age_alert.jpg`, `p02_g1_unknown_age_form_locked.jpg`, `p02_r04_binary_18_alert.jpg`, `p02_decline_not_remembered.jpg`, `p02_adult_form_unlocked.jpg` |
| S01 | FAIL | Home uses a custom dock; 推荐主题 push hides the dock. Guest avatar has no presence dot (that part matches). | `s01_topic_push_dock_hidden.jpg`, `s01_guest_avatar_no_presence_dot.jpg` |
| S14 | FAIL | Under-18 → 暂时无法注册. No under-14 / 14–17 guardian bands and no unknown-age step. | `s14_under18_blocked.jpg` |
| r04 | FAIL | `r04-age-gate.yaml` stopped at `tab.home` because 暂时连不上服务器 covered home after a fresh launch. | `r04_restore_alert_blocks_home.jpg` |

## New issues

| Sev | Where | What | File:line |
|---|---|---|---|
| P0 | Launch consent (P01) | `--uitesting-usage-consent-pending` never shows the 隐私保护 sheet; guest home is usable immediately. Mini-program privacy-gate is mask-locked on first open. | `App/UsageConsentGateView.swift:226` (`cySheet` launch gate); `App/NativeSessionServices.swift:34` |
| P0 | Age gate on G-1 login (P02/S14) | After the G-1 consent-pending launch, 登录城瘾 shows the form with no 你已年满 18 周岁吗？ alert; taps on the phone field do nothing. | `CheinUI/Sources/L01Frame/L01Login.swift:80` |
| P1 | Age gate bands (P02/S14) | Live gate is binary 18. Plan target is under 14 blocked, 14–17 guardian, unknown ≠ adult. | `CheinUI/Sources/L01Frame/L01Login.swift:84` |
| P1 | Decline memory (P02, QA-010) | After 未满 18 周岁 → 返回, the next 登录城瘾 asks age again. | `CheinUI/Sources/L01Frame/L01Login.swift:67` (`questify.ageGate.adult.v1` stores adult only) |
| P1 | Session restore (r04) | Fresh launch + clearKeychain still shows 暂时连不上服务器 / 你在这台设备上的登录仍然保留, covering `tab.home`. TEST features POST returned 200. | `App/QuestifyApp.swift:420` (`SessionRestorationRetryAlert`) |
| P2 | Tab shell (S01) | Plan expects system TabView visible on pushes. Live UI hides the custom dock whenever the nav stack is non-empty. | `CheinUI/Sources/L01Frame/Session.swift:236`; `CheinUI/Sources/L01Frame/Shell.swift:55` |
| P2 | Presentation collision (P01/P02) | Consent-pending launches log `Attempt to present PlatformAlertController` while a `PresentationHostingController` is already presenting; restore/age alerts then fail to appear. | `App/UsageConsentGateView.swift:226` |
