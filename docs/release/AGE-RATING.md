Replaced by APP-STORE-SUBMISSION.md on 2026-12-22. Kept for history.

# Age rating answers: Chein / 城瘾 1.0 (draft)

Draft for the owner, not filed in App Store Connect. Copy each question's exact wording from App Store Connect when filing; the rows below give the answer and the evidence in the Release build of `crit/safety` (from `native/launch-1217`).

**Target rating: 18+.** The owner decided v1 is for adults only (K02). The app asks "Are you 18 or older?" once per device before sign-in (`CheinUI/Sources/L01Frame/L01Login.swift`), and the in-app legal text's "Rules for minors" section (`CheinUI/Sources/L15Account/LegalCopy.swift`) says people under 18 must not register. The questionnaire answers alone would likely compute a lower rating (user-generated content and chat, no mature content of the app's own). Choose 18+ as the higher age rating in App Store Connect so the store rating matches the app's own rule.

## Content

| Topic | Answer | Evidence and notes |
|---|---|---|
| Cartoon or fantasy violence | None | City walks, check-ins and puzzles. Owner check: story content in the play lane (`docs/release/story-content.md`) if any route has fantasy combat. |
| Realistic violence | None | — |
| Prolonged graphic or sadistic violence | None | — |
| Profanity or crude humour | None | The app's own copy has none. User posts are covered by the UGC answer and moderated. |
| Mature or suggestive themes | None | — |
| Horror or fear themes | None, owner check | Some city story routes may be "night walk" or mystery themed. Answer "Infrequent/Mild" if any route is written as horror. |
| Sexual content or nudity | None | Reported content uses the policy reason `SEXUAL_CONTENT` and is removed by moderation. |
| Alcohol, tobacco or drug use or references | None, owner check | The app does not depict use. Club events can be held at bars or venues that serve alcohol; answer "Infrequent" if event listings commonly feature it. |
| Simulated gambling | None | No chance-based rewards bought or won. |
| Medical or treatment information | None | — |
| Guns or other weapons | None | — |

## Capabilities

| Topic | Answer | Evidence and notes |
|---|---|---|
| User-generated content | Yes | Square posts and comments, club posts, topics, chat messages. Each has Report; authors can be blocked (see `docs/release/app-review-notes.md`). Reports go to `api/community-trust/reports/submit` or the route-specific report endpoints; blocks go to `api/im/block`. |
| Messaging and chat | Yes | Direct and group chat (`App/MessagingHistoryView.swift`), with report message, report peer, block and hide chat. |
| Advertising | No | No ad SDK, no `AdSupport`, no tracking (`Resources/PrivacyInfo.xcprivacy`: `NSPrivacyTracking` false). |
| Unrestricted web access | No | Web views load only the bundled game pages (`CheinUI/Sources/L19Games/L19GameShell.swift`) and allow-listed H5 shells (`App/H5PlatformShellView.swift` `decidePolicyFor` + `H5ShellLoad.allowsNavigation`). There is no free browser. |
| Contests | Owner check | Leaderboards, badges and city challenges exist (growth pages). They award no money or prizes bought in the app. Answer "Yes" if Apple's wording counts free leaderboards. |
| Parental controls | No | — |
| Age assurance | Yes (self-declaration) | One alert before sign-in; not a verified age check. |
| **Shared Location** (new question, answer by 2027-01-12) | **No for this build** | See below. |

### Shared Location: details

Does the app let a person share their location with other users? In this Release build, no screen sends a player's location to another person.

- **Roam walk recording.** The route and check-ins are sent to our server for the player's own walk history, passport and stamps. Other players do not see them.
- **Nearby teams** (`roam-nearby`, `App/CheinDataL03RoamLiveLive.swift`). The player's area is used to look up teams near them. It does not publish the player's position to others.
- **Roam "share live route" and the 110 call button** (`CheinUI/Sources/L03RoamLive/RoamSessionView.swift`, safety sheet). Inside the app these are replaced by "此页面无法共享实时路线或发起求助" (this page can't share your live route or call for help) because `sessionPage` is set. The share form is a prototype: it waits, then claims it is sharing, without calling a server. It only appears in design previews.
- **Personal location share** (`App/PersonalLocationShareHost.swift`, `Core/PersonalLocationShare*`). This code exists, but its only entry point is the old `App/SettingsView.swift`, and settings now renders the native page. It is not reachable in this build.
- **Privacy toggles** "在地图上显示我的状态 / 附近的人可以看到我" (`SocialPrivacyView`) belong to `social-privacy`, which shows as unavailable in Release.

If any of these goes live (live route sharing with friends, people nearby, personal location share), change the answer to **Yes** before that build is submitted. The roam safety sheet must also call a real 110 dial (`tel:`) instead of the demo toast before it is ever shown outside previews.

## Regional notes

- **United States.** 18+ on the store and the in-app question together keep the app out of COPPA scope by design (no knowing collection from under-13s). Apple's Declared Age Range API is not used in v1. If the owner later lowers the age to 13+ or 16+, adopt it then. Some US states require app-level age signals.
- **Mainland China.** The legal text bars people under 18. China's minor-protection rules (personal information of under-14s needs a guardian's consent) do not apply while registration is adults-only. The gate is a self-declaration. Real-name or ID verification is not in v1.
- **Server flag.** The brief describes `agePolicy=adults` as a server flag. No backend branch in `~/chengyin-promo` serves it, so the client always asks. When the server adds it, the client can read it and skip or change the question per market.
