# Cloud QA results — qa-matrix-feature-batch-testing

| Field | Value |
|---|---|
| Date | 2026-12-19 / 2026-12-20 (PT) |
| Chat | Qa matrix feature batch testing |
| App branch | `qa/parity-1219` @ `7a8a0fbd7` |
| Plan | `handoff/FEATURE-WALKTHROUGH-PLAN.md` on `origin/native/launch-1217` §5.3 G-3 |
| Device | iPhone 17 simulator, iOS 27.2, Debug arm64 |
| Backend | TEST only `--e2e-test-host https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech` |
| Batch | G-3 links + offline: P48, S02; flows r18, r31; args `--debug-open-url`, `--e2e-force-offline` |
| Screenshots | `QA/cloud/shots/qa-matrix-feature-batch-testing/` |

## Results (G-3, first run)

| ID | Result | Evidence | Screenshots |
|---|---|---|---|
| P48 | PASS | After **稍后**, `chein://topic/992001` and `993056`, both universal links, missing id, unknown link, and back all landed as specified. Guest `chein://club/7006` showed MP **登录后查看俱乐部**. | `p48_topic_992001.jpg`, `p48_topic_993056.jpg`, `p48_universal_992001.jpg`, `p48_missing_id.jpg`, `p48_unknown_link.jpg`, `p48_club_7006_guest.jpg`, `p48_back_home.jpg` |
| P48 club 7006 signed-in | LOCAL | Guest gate matches MP `loginRequired` with no `memberId`. Club name, join, and member tabs need a signed-in player. | `p48_club_7006_guest.jpg` |
| S02 | FAIL | Home and clubs showed the inset offline banner and **重试连接**. **推荐主题** and topic detail let the banner cover header controls. **重试连接** cleared `--e2e-force-offline` while the simulator stayed online. | `s02_home_offline.jpg`, `s02_clubs_offline.jpg`, `s02_topics_banner_overlap.jpg`, `s02_after_retry.jpg`, `s02_topic_offline_overlap.jpg`, `s02_missing_offline.jpg` |
| r18 | FAIL | `r18-deeplinks.yaml` stopped at `tab.home`. Topic 992001 was already open under **暂时连不上服务器**. | `r18_fail_restore_alert.jpg` |
| r31 | FAIL | `r31-offline.yaml` stopped at `tab.home`. Offline banner was visible under the same restore alert. | `r31_fail_restore_alert.jpg` |

## New issues

| Sev | Where | What | File:line |
|---|---|---|---|
| P1 | Session restore (r18, r31) | Guest cold launch shows **暂时连不上服务器** / **你在这台设备上的登录仍然保留**, covering `tab.home`. TEST `POST /api/topic/info-to-user` still returned 200. Official Maestro flows never dismiss **稍后**. | `App/QuestifyApp.swift:420`; `App/SessionRestorationRetrySection.swift:73`; `App/AppSession.swift:7467` |
| P1 | Offline retry (S02) | `recheck()` reads the real `NWPath` and ignores `simulateOffline`, so **重试连接** clears `--e2e-force-offline` on an online simulator. | `App/OfflineCapsule.swift:42` |
| P2 | Offline inset (S02, QA-043) | Banner is a root `safeAreaInset`, but **推荐主题** and topic detail still draw header controls under it. Home and clubs stay inset. | `App/OfflineCapsule.swift:106`; `CheinUI/Sources/L02Discover/TopicActivity.swift:116`; `CheinUI/Sources/L17Topics/Topics.swift:552` |
| P2 | Force-offline transport (S02) | `--e2e-force-offline` shows the banner and still lets TEST topic reads complete (`info-to-user` 200), including missing id `99999999` which rendered **链接已失效**. | `App/NativeSessionServices.swift:21` |
| P3 | Missing-id log (P48) | UI mapped missing topic `99999999` to **链接已失效**. The `[E2E]` line recorded HTTP 200, so the 404 is in the body, not the transport status. | `App/E2ETestHostOverride.swift:57` |
