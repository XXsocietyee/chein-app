# Small repairs of batch 27, round 2 (for batch 28)

Branch `ui/pictures-27c-1224`, base and PR target `ui/batch-1222-b28` (newest head). **Finish by 15:00 UTC.** The common rules at the top of `WAVE-B-1224.md` (same branch as this file) apply word for word. Eight small points, one commit each if possible. No kit change (`CheinDesign`): another agent works there.

## 1. The usage data switch in a release build (QA-432)
`Core/TestHostOnlyRouteAdmission.swift` (about 63) keeps `POST /api/privacy/analytics/state` and `POST /api/privacy/analytics/set` for the TEST host only, because chengyin #469 was an open draft. #469 was merged into master on 2026-12-22 (merge commit 7695a38b). So by the file's own rule both belong in `Core/ReleaseReviewedRouteAdmission.swift` `signedInRawRoutes`.
- Move both, with the same strictness as the routes of server #438: exact method, signed-in member's own token. `state` has no body or an empty JSON object, exactly as `Core/PrivacyAnalyticsPreference.swift` sends it; `set` has a JSON object with the one field `enabled` (Bool) and nothing else.
- `TestHostOnlyRouteAdmission.signedInRawRoutes` becomes empty; the comment there says what a new entry needs. Check that an empty list compiles and that no test depends on it being non-empty.
- Follow every place that names the routes: `Tests/CoreTests/ReleaseReviewedRouteAdmissionTests.swift` (the TEST-only list, the new admitted routes, wrong method, wrong body, no token), `Tests/CoreTests/PrivacyAnalyticsPreferenceTests.swift`, `Tests/ContractChecks/release-routes-allowlist.json` (remove both entries if the check then passes), `Tests/ContractChecks/test_privacy_usage_data_signin_sync.py`, `docs/release/app-routes-not-on-master.md` (610, 611), and the mark table (`ChinaReviewedRouteCapability`: `.liveInProduction` or whatever the #438 routes have).
- **The rule of the owner stays: usage data is off until the person turns it on.** Read the whole path (`offersPrivacyAnalytics`, `mayTrack`, `App/CheinDataPrivacyYourDataLive.swift`) and say in the PR, with file:line, that (a) the switch starts off, also when the server answers source DEFAULT; (b) nothing is queued or sent before the person's own yes; (c) when the read fails, for example because the server in use is older, the row stays hidden and nothing is sent; (d) what a guest sees. If the server's DEFAULT answer is `enabled: true`, the app must still show off and send nothing. Repair it if it does not, with a test.

## 2. No AI sentence in 隐私与定位
Version 1.0 has no AI features. `CheinUI/Sources/L15Account/SettingsScreen.swift` about 1124 (`PrivacyLocationSheet`, first paragraph): keep only the location part, the same words as `App/UsageConsentGateView.swift:131`, without a full stop at the end:
zh `位置用于首页城市、附近内容、到点打卡、现场玩法和漫游记录；只有你开启共享，其他玩家才能看到`
en `Location is used for your home city, nearby results, check-ins, on-site play and roam records. Other players see it only if you turn on sharing.`
The link 查看《用户隐私保护指引》 stays. `Resources/MemberProfile.xcstrings` about 1001 has a copy of the sentence: find its key, and if a screen can still show it, change it the same way (with its generator in `tools/`, if it has one). If nothing shows it, leave it and say so. Do not touch `Resources/Localizable.xcstrings` 44/50 (the consent for a photo check, which is off in 1.0). The approved HTML still has the old sentence; the difference is intended, write it in the PR.

## 3. The home and profile seals are drawn in the sans face
`L01Frame/L01MeA1.swift` has a private `L01A1Seal` with `.custom("NotoSerifSC-Bold", fixedSize:)`. That font is only registered by the app target, so elsewhere the glyph falls back to the sans face (see `home`, `me`, `home@signed-out`). The approved HTML draws heavy serif, and the clubs page already does. The kit's `CheinSeal` has the bundled black serif now and the same tile. Make `L01A1Seal` a call to `CheinSeal` with the same values, or replace its uses. Read both once side by side: tile, frame, dash, tilt, shadow must stay the same. The kit's font grows with the text size and the tile does not; the kit limits it with `minimumScaleFactor`. Check that the glyph stays inside the tile.
Same question for `Onboarding.swift` about 480 (`.fontDesign(.serif)` does not give a Chinese serif): the glyph 徐 on `onb-stamp` and its ceremony must be the heavy serif of the HTML. Use the kit's seal font.

## 4. One location pin
The HTML draws a filled drop pin in 首页's city button (`L01HomeA1.swift` 133, 191) and in the first row of `onb-location` (`Onboarding.swift` 837, 932); native shows the needle `mappin`. The chip on `onb-hero` already has the right drop. Use the same drawing in all of these places. No other pins.

## 5. State icons
`me@signed-out` shows an outline person; the HTML and `roam@signed-out` have the filled one (`L01Me.swift` 49, `Session.swift` 1369, `L01ClubsKit.swift` 470, `ImpactSafety.swift` 521 and 598): `person.fill` everywhere. The people icon of `clubs@empty` is about 1.5 times as wide as on `clubs@signed-out`; the HTML has one size (about 32 pt wide). Use one size for the state icon in `L01TabState` and `L01SignedOut`.

## 6. Onboarding headlines
HTML `.onb-h1`: 40 px with line height 1.12, so two lines stand 45 pt apart. The black serif has a natural line height of about 1.45, so native has 58 pt (`onb-hero`), and the same on `onb-stamp` (its own size, see the HTML). Bring the two lines to the HTML's distance at normal text sizes, with public API only and iOS 17 as the lowest version (for example one `Text` per line in a `VStack` with a scaled negative spacing, read as one header by VoiceOver). At accessibility sizes the lines wrap and keep the natural distance. No glyph may be cut off at the top or bottom.

## 7. One wording
`L15Account/UserProfileScreen.swift:202`: `没能刷新，请重试` → `刷新失败，请重试`. Search the lanes L01, L03, L04, L05, L15, L16, L20 for other old forms of this sentence.

## 8. Tests
For each point the smallest test that fails before and passes after: Swift tests in `Tests/CoreTests` or `CheinUI/Tests`, source checks in `Tests/ContractChecks` where Swift cannot be run.

PR line: `Pictures: home home@signed-out me me@signed-out clubs@empty clubs@signed-out onb-hero onb-location onb-stamp privacy settings`
