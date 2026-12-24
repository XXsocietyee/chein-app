# Native behaviour, half A (batch 28): status table

Base `ui/batch-1222-b27` at 356f2834e. Checks 1–7 from `NATIVE-D-28.md`. Kept up to date with the PR text.

| page | 1 | 2 | 3 | 4 | 5 | 6 | 7 | D | what fails (file:line) | fixed here / after #PR |
|---|---|---|---|---|---|---|---|---|---|---|
| home | ok | ok | ok | ok | ok | - | FAIL | fail | 7: the live home (counters, sections, feed from the server) has no pull to refresh (`L01Frame/L01HomeA1.swift:42`). (The 隐私保护 sheet with a fixed `.medium` detent, `L01HomeA1.swift:1097`, opens only in the review state `privacy`.) | fixed here |
| roam | ok | ? | FAIL | ok | ok | - | FAIL | fail | 3: `lineLimit(1)` on card titles and subtitles of the tab (`L01Frame/L01Roam.swift:587,591,1067,1072`); 7: live teams and entry cards, no pull to refresh (`L01Roam.swift`). 2: the address search sheet has a fixed `.height` detent (`L01RoamMapParts.swift:555`), review states only. | after #1057 / #1060 (`L01Roam.swift`: `.lineLimit(typeSize.isAccessibilitySize ? nil : 1)` and `.refreshable` on the tab's scroll view) |
| clubs | ok | - | ok | FAIL | ok | - | FAIL | fail | 4: the custom pull's VoiceOver name is English only and there is no VoiceOver way to refresh (`L01Frame/L01ClubsKit.swift:118`); 7: a failed refresh replaces the shown clubs with the error box (`L01Clubs.swift:60-68`, `live = result`) | 4 fixed here; 7 after #1060 (`L01Clubs.swift` `load()`: on `.failed` keep a loaded value) |
| post-feed | ok | ok | ok | FAIL | ok | - | FAIL | fail | 4: same pull as clubs (`L01ClubsKit.swift:118`); 7: a failed refresh replaces the feed with the error box (`L01Frame/L01PostFeed.swift:173-185`) | fixed here |
| template | ok | - | FAIL | ok | ok | - | FAIL | fail | 3: card title and tag line `lineLimit(1)` (`L01Frame/L01Template.swift:257,261`); 7: a failed refresh replaces the list with the error state and says nothing (`L01Template.swift:59-68,98-108`) | after #1060 |
| me | ok | ok | ok | ok | ok | - | FAIL | fail | 7: the live profile (counts, stamps, posts) has no pull to refresh (`L01Frame/L01Me.swift:33`, `L01MeLive.swift:98`) | fixed here |
| login | ok | ok | ok | ok | ok | ok | - | pass | live form is `L01SignInForm` (`L01Login.swift`): system back when pushed, kit search sheet, dock button, `.scrollDismissesKeyboard`, `.send` / `.next` return keys, phone content types from `CheinTextField` | - |
| onb-hero | ok | - | ok | ok | ok | - | - | pass | | - |
| onb-location | ok | - | ok | ok | ok | - | - | pass | live shows only `loc-denied` (`Catalog.swift:217`) | - |
| onb-stamp | ok | ok | ok | ok | ok | - | - | pass | camera as full-screen cover with its labelled × (`Onboarding.swift:1648,1793`); the hold button has a VoiceOver action (`Onboarding.swift:2068`) | - |
| onb-account | ok | ? | ? | ok | ok | - | - | ? | live shows the login page (`Catalog.swift:220`); the account sheet itself is review only | - |
| invite-resume | ok | - | ok | ok | ok | - | - | pass | reachable only through an invitation link; no entry in the app's own pages | - |
| safety-share | - | - | - | - | - | - | - | closed in 1.0 | live shows 此功能暂不可用 (`Catalog.swift:227`); no live entry (`Shell.swift:253` only styles it) | - |
| privacy-nearby | - | - | - | - | - | - | - | closed in 1.0 | live shows 此功能暂不可用 (`Catalog.swift:228`); the settings row is hidden in live (`L15Account/PrivacyScreen.swift:267`) | - |
| roam-start | ok | - | ? | ok | ok | - | - | ? | 3: map and picture frames only (`RoamStartView.swift:121,202`), not yet read at AX5 | - |
| roam-session | ok | ok | ok | ok | ok | - | - | pass | live walk hides the bar and keeps the kit swipe (`RoamWalkLiveView.swift:158`); places sheet through `cheinPresentation(.tall)` | - |
| roam-map | ok | ok | FAIL | ok | ok | - | - | fail | 3: the start button and the segment of the dock stop at `accessibility2`, the top pills at `accessibility1` (`L03RoamLive/RoamMapView.swift:90,121,434,500`); map labels and pins are decoration and may stay | open (layout over a full-screen map; needs a picture at AX5) |
| roam-nearby | ok | ? | ? | ? | ok | FAIL | ? | fail | 6: the apply note field has no VoiceOver name and no scroll-to-dismiss (`RoamNearbyView.swift:1140`) | after #1057 |
| poi-detail | ok | ? | ? | ok | ok | ? | - | ? | file in #1063 | after #1063 |
| official-routes | ok | - | ok | ok | ok | - | FAIL | fail | 7: a failed refresh sets `mode = "error"` and drops the list (`L03RoamLive/OfficialViews.swift:83`) | after #1057 |
| official-route | ok | - | FAIL | ok | ok | - | - | fail | 3: route title lines `lineLimit(1)` (`OfficialViews.swift:182,187`) | after #1057 |
| place-card | ok | FAIL | ok | ok | ok | - | - | fail | 2: own `.sheet` with a fixed 0.82 detent outside the kit hosts (`PlaceCardSheet.swift:87`); the missing-place sheet opens at `.medium` around one line (`PlaceCardSheet.swift:610`) | open (detent is the approved card height; kit host needs a picture) |
| roam-passport | ok | - | ? | ok | ok | - | FAIL | fail | 7: live passport (stamps, days) without pull to refresh (`L04Passport/PassportPage.swift`) | after #1060 |
| roam-history | ok | - | ? | ok | ? | - | FAIL | fail | 7: live 漫游记录 list without pull to refresh (`L04Passport/HistoryPage.swift`) | after #1058 / #1060 |
| roam-record | ok | ok | ok | ok | ? | - | - | ? | live page `L04RecordLive.swift`; share sheet slider `RecordShareSheet.swift:359` is a system `Slider` (adjustable) | 5: after #1058 (`RecordPage.swift`) |
| city-stamp | ok | ? | ? | ? | ok | ? | - | ? | gated (`CheinCityStampGate`); note field `CityStampPage.swift:399` | after #1060 |
| citynode-code | ok | - | ok | ok | ok | - | - | pass | | - |
| tools-monthly-recap | ok | - | ? | ok | ok | - | FAIL | fail | 7: live recap without pull to refresh (`L04Passport/ToolsPages.swift:6`) | after #1060 |
| tools-goals | ok | ? | ? | ok | ok | ? | FAIL | fail | 7: live goals list without pull to refresh (`ToolsPages.swift:480`) | after #1060 |
| tools-anniversary | ok | - | ? | ok | ok | - | FAIL | fail | 7: live 那年今日 without pull to refresh (`ToolsPages.swift:1028`) | after #1060 |
| tools-export | ok | ? | ? | ok | ok | - | - | ? | form-like page, no refresh needed | - |
| passport-sets | - | - | - | - | - | - | - | closed in 1.0 | live shows `CheinUnavailable` (`L04SeasonPages.swift:47`) | - |
| stamp-set | - | - | - | - | - | - | - | closed in 1.0 | live shows `CheinUnavailable` (`L04SeasonPages.swift:344`); but see Open: live entries still lead here | - |
| stamp-earn | - | - | - | - | - | - | - | closed in 1.0 | live shows `CheinUnavailable` (`L04StampEarn.swift:65`) | - |
| set-reward | - | - | - | - | - | - | - | closed in 1.0 | live shows `CheinUnavailable` (`L04SeasonPages.swift:784`) | - |
