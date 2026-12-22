# Round 3: five new pages

`AGENT-RULES.md` applies in full, and so do these parts of `R2-RULES.md`: *Check for existing code first*, *Server*, *Names*, *One account source and one distance*.
Where this file and the drawing differ, this file is newer.

## Spec
`r3-phones.html` in this folder: 13 phones in five sections. Open it in a browser; the phones can be operated, and the script can be ported. The names in it are samples.

| Page id | Section | HTML file | HTML base and PR target | Native module and file prefix |
|---|---|---|---|---|
| studio2-site | #st | proto/pages/studio2/zz-studio2-site.js | proto/studio2-1224 | L18Publish, `Studio2Site*` |
| quest-cert | #ct | proto/pages/roam-journey/zz-quest-cert.js | proto/integrated-1218 | L05Journey, `QuestCert*` |
| station-codes | #pr | proto/pages/zz-bets-clubs/zz-station-codes.js | proto/integrated-1218 | L09ClubOffice, `StationCodes*` |
| invite-log | #ml | proto/pages/zz-bets-clubs/zz-invite-log.js | proto/integrated-1218 | L09ClubOffice, `InviteLog*` |
| lead-group | #rn | proto/pages/zz-bets-clubs/zz-lead-group.js | proto/integrated-1218 | L09ClubOffice, `LeadGroup*` |

Branches: HTML `proto/ui2-<page id>-1222`, native `ui/<page id>-1222` from `ui/preview-1220`. Read this folder from the specs branch, do not merge that branch into yours.
None of the five has an older page to replace. Do not commit `manifest.js`. Name the button and page that should open yours in the PR body.

## Read-only sources
- Studio engine: branch `feature/questify-city-play-1220` at f37143db7 (`App/Studio*.swift`, `App/LocalStoryStudio.swift`, `App/StudioCompletionCards.swift`). It is being ported into preview by the build lead. Do not copy it and do not declare its types again: read it for fields and limits, and keep your own small protocol that one app file can later connect to it.
- Backend: https://github.com/XXsocietyee/chengyin (public, default branch master). Read the real routes and fields there before you write a data type. Never call a server.

## Studio pages: what the phone's position means
The phone's position never opens a chapter. The player goes to the place, reads something there and answers a question (现场问题). People who cannot go read the material the author gives them and answer the same question. The circle of 20-200 m only draws the map and the distance.

## Look of the kit
Use `.cheinPrimary`, `.cheinSecondary`, `CheinButtonStyle(.primary, fullWidth: true)` and `CheinSegmentedChoice`; never `.borderedProminent`, `.bordered` or a default segmented `Picker`. A `Form` or `List` hides its own background and stands on the page's ground.
Page root of a light page: `.environment(\.colorScheme, .light)`, `.cheinPageColorScheme(.light)`, `.cheinRoleBoundary(fixed: .light)`, `.preferredColorScheme(.light)`. A dark page the same with `.dark`.
Before pushing run `Tests/ContractChecks/check_default_styling.py` and `check_native_rules.py` with their baselines. Both must pass without a new entry in the baseline.

## Entries only the page itself can prove
Never show a success, a count, a code or a phone number that did not come from the server or from what the person just did. If the server part is missing, the live source says "not open yet" and the page shows that once, with a way back.
