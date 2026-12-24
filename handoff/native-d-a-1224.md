# Native behaviour, half A (batch 28): status table

| page | 1 | 2 | 3 | 4 | 5 | 6 | 7 | D | what fails (file:line) | fixed here / after #PR |
|---|---|---|---|---|---|---|---|---|---|---|
| home | ok | ok | ok | ok | ok | - | ok | pass | 7 was FAIL: the live home had no pull to refresh (`L01Frame/L01HomeA1.swift:42`). (The 隐私保护 sheet with a fixed `.medium` detent, `L01HomeA1.swift:1097`, opens only in the review state `privacy`.) | fixed here (343c40e92) |
| roam | ok | ? | FAIL | ok | ok | - | FAIL | fail | 3: `lineLimit(1)` on card titles and subtitles of the tab (`L01Frame/L01Roam.swift:587,591,1067,1072`); 7: live teams and entry cards, no pull to refresh (`L01Roam.swift`). 2: the address search sheet has a fixed `.height` detent (`L01RoamMapParts.swift:555`), review states only | after #1057 (`L01Roam.swift` is still in it): `.lineLimit(typeSize.isAccessibilitySize ? nil : 1)` and `.refreshable` on the tab scroll view |
| clubs | ok | - | ok | ok | ok | - | ok | pass | 4 was FAIL: the pull ring spoke English only (`L01ClubsKit.swift:118`); 7 was FAIL: a failed refresh replaced the clubs with the error box (`L01Clubs.swift:66`) | fixed here (5966b6ebf, fbce914b7) |
| post-feed | ok | ok | ok | ok | ok | - | ok | pass | 4 was FAIL: same pull ring as clubs; 7 was FAIL: a failed refresh replaced the feed with the error box (`L01Frame/L01PostFeed.swift:173-185`) | fixed here (5966b6ebf, 9538826134) |
| template | ok | - | ok | ok | ok | - | ok | pass | 3 was FAIL: card title and tag line `lineLimit(1)` (`L01Template.swift:263,267`), now one line only below the accessibility sizes; 7 was FAIL: a failed refresh replaced the list and said nothing (`L01Template.swift:65,104`) | fixed here (3117a3886) |
| me | ok | ok | ok | ok | ok | - | ok | pass | 7 was FAIL: the live profile had no pull to refresh (`L01Frame/L01Me.swift:33`, `L01MeLive.swift:98`) | fixed here (3568efc7a) |
| login | ok | ok | ok | ok | ok | ok | - | pass | live form is `L01SignInForm` (`L01Login.swift`): system back when pushed, kit search sheet, dock button, `.scrollDismissesKeyboard`, `.send` / `.next` return keys, phone content types from `CheinTextField` | - |
| onb-hero | ok | - | ok | ok | ok | - | - | pass | | - |
| onb-location | ok | - | ok | ok | ok | - | - | pass | live shows only `loc-denied` (`Catalog.swift:217`) | - |
| onb-stamp | ok | ok | ok | ok | ok | - | - | pass | camera as full-screen cover with its labelled × (`Onboarding.swift:1648,1793`); the hold button has a VoiceOver action (`Onboarding.swift:2068`) | - |
| onb-account | ok | ? | ? | ok | ok | - | - | ? | live shows the login page (`Catalog.swift:220`); the account sheet itself is review only | picture onb-account@normal at AX5 (sheet height and text) |
| invite-resume | ok | - | ok | ok | ok | - | - | pass | reachable only through an invitation link; no entry in the app's own pages | - |
| safety-share | - | - | - | - | - | - | - | closed in 1.0 | live shows 此功能暂不可用 (`Catalog.swift:227`); no live entry (`Shell.swift:253` only styles it) | - |
| privacy-nearby | - | - | - | - | - | - | - | closed in 1.0 | live shows 此功能暂不可用 (`Catalog.swift:228`); the settings row is hidden in live (`L15Account/PrivacyScreen.swift:267`) | - |
| roam-start | ok | - | ? | ok | ok | - | - | ? | 3: map and picture frames only (`RoamStartView.swift:121,202`), not yet read at AX5 | picture roam-start@normal at AX5 |
| roam-session | ok | ok | ok | ok | ok | - | - | pass | live walk hides the bar and keeps the kit swipe (`RoamWalkLiveView.swift:158`); places sheet through `cheinPresentation(.tall)` | - |
| roam-map | ok | ok | ? | ok | ok | - | - | ? | 3: the top pills stop at `accessibility1`, the start button and segment at `accessibility2` (`RoamMapView.swift:90,121,434,500`); the pill text has `lineLimit(1)` with `minimumScaleFactor(0.6)` (`RoamMapView.swift:319`). Caps up to `accessibility2` over the map are acceptable (ui-1, 12-24); open question: is any pill text cut? Targets are 44 pt and every control is named. | picture roam-map@normal at AX5 |
| roam-nearby | ok | ? | ? | ? | ok | FAIL | ? | fail | 6: the apply note field has no VoiceOver name and no scroll-to-dismiss (`RoamNearbyView.swift:1140`) | after #1057 |
| poi-detail | ok | ? | ? | ok | ok | ? | - | ? | file in #1063 | after #1063; picture poi-detail@live at AX5 |
| official-routes | ok | - | ok | ok | ok | - | FAIL | fail | 7: a failed refresh sets `mode = "error"` and drops the list (`L03RoamLive/OfficialViews.swift:83`) | after #1057 |
| official-route | ok | - | FAIL | ok | ok | - | - | fail | 3: route title lines `lineLimit(1)` (`OfficialViews.swift:182,187`) | after #1057 |
| place-card | ok | FAIL | ok | ok | ok | - | - | fail | 2: own `.sheet` with a fixed 0.82 detent outside the kit hosts (`PlaceCardSheet.swift:87`); the missing-place sheet opens at `.medium` around one line (`PlaceCardSheet.swift:610`) | open: layout stays for now (ui-1, 12-24); picture place-card@live |
| roam-passport | ok | - | ? | ok | ok | - | ok | ? | 7 was FAIL: no pull to refresh on the live passport (`PassportPage.swift:96`); 3: not judged by reading | 7 fixed here (fcbf412b7); 3: picture roam-passport@live at AX5 |
| roam-history | ok | - | ? | ok | ok | - | ok | ? | 7 was FAIL: no pull to refresh on the live 漫游记录 (`HistoryPage.swift:117`); 3: not judged by reading | 7 fixed here (fcbf412b7); 5 done in #1058 (merged); 3: picture roam-history@live at AX5 |
| roam-record | ok | ok | ok | ok | ok | - | - | pass | live page `L04RecordLive.swift`; share sheet slider is a system `Slider`; haptics through the kit since #1058 (merged) | - |
| city-stamp | ok | ok | ? | ok | ok | ok | - | ? | 6 was FAIL: return on the one-line note started a new line (`CityStampPage.swift:410`); the drag into the mailbox has the 投进去 button (`:360`), the scratch card a VoiceOver action (`:1031`); gated by `CheinCityStampGate` | 6 fixed here (c1d706dc0); 3: picture city-stamp@normal at AX5 |
| citynode-code | ok | - | ok | ok | ok | - | - | pass | | - |
| tools-monthly-recap | ok | - | ? | ok | ok | - | ok | ? | 7 was FAIL: no pull to refresh (`ToolsPages.swift:150`) | 7 fixed here (5b70a76c0); 3: picture at AX5 |
| tools-goals | ok | ? | ? | ok | ok | ? | ok | ? | 7 was FAIL: no pull to refresh (`ToolsPages.swift:675`); 2 and 6: the create sheet not traced | 7 fixed here (5b70a76c0); 3: picture at AX5; question: does the goal form keep its field above the keyboard? |
| tools-anniversary | ok | - | ? | ok | ok | - | ok | ? | 7 was FAIL: no pull to refresh (`ToolsPages.swift:1251`) | 7 fixed here (5b70a76c0); 3: picture at AX5 |
| tools-export | ok | ? | ? | ok | ok | - | - | ? | form-like page, no refresh needed | picture tools-export@normal at AX5 |
| passport-sets | - | - | - | - | - | - | - | closed in 1.0 | live shows `CheinUnavailable` (`L04SeasonPages.swift:47`) | - |
| stamp-set | - | - | - | - | - | - | - | closed in 1.0 | live shows `CheinUnavailable` (`L04SeasonPages.swift:344`); no live button leads here: the app never fills `L01LiveProfile.stampBook` and the home card has no total (ui-1, 12-24) | - |
| stamp-earn | - | - | - | - | - | - | - | closed in 1.0 | live shows `CheinUnavailable` (`L04StampEarn.swift:65`) | - |
| set-reward | - | - | - | - | - | - | - | closed in 1.0 | live shows `CheinUnavailable` (`L04SeasonPages.swift:784`) | - |

pages: 35, D pass: 13, fail: 5, after another PR: 5
