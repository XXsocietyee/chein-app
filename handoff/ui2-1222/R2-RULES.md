# Round 2: five new pages

`AGENT-RULES.md` in this folder still applies in full. This file adds what is different for round 2.

## Spec
`r2-phones.html` in this folder: 13 phones in five sections. Open it in a browser; most phones can be operated, and its script can be ported.

| Page id | Section | Phones | HTML file | Native module and file prefix |
|---|---|---|---|---|
| studio2-results | #rs | 1 results, 2 chapter sheet, 3 before and after | proto/pages/studio2/zz-studio2-results.js | L18Publish, `Studio2Results*` |
| studio2-versions | #vr | 1 versions, 2 review note, 3 appeal | proto/pages/studio2/zz-studio2-versions.js | L18Publish, `Studio2Versions*` |
| studio2-invite | #iv | 1 author, 2 the friend | proto/pages/studio2/zz-studio2-invite.js | L18Publish, `Studio2Invite*` |
| studio2-games | #gp | 1 pick, 2 write | proto/pages/studio2/zz-studio2-games.js | L19Games, `Studio2Games*` |
| meetup-album | #al | 1 album, 2 take down, 3 add photos | proto/pages/zz-bets-clubs/zz-meetup-album.js | L08Clubs, `MeetupAlbum*` |

These pages have no older page to replace: register a new page id. Do not touch the lists other files keep; put the entry points you need
(which button on which page opens yours) in the PR body.

## Check for existing code first
Before writing native code, search `CheinUI`, `App` and `Core` on `ui/preview-1220`, and the file lists of open PRs, for the same feature.
If something exists, reuse its logic or say in the PR why not. Do not build a second version of the same data layer.

## Server
None of these routes are on the main server yet. Write a small protocol for what the page needs (`Studio2ResultsSource`, …) with
a live implementation that reports "not open yet", and a sample implementation inside `#if DEBUG` only.
In a real build the page shows one honest state: title, one short line that this is not open yet, and a way back. Never show sample numbers,
a working-looking code, or a success that did not happen. List the fields you need under `## Needs from the server`.

## Numbers (studio2-results)
- The server gives ranges, never exact counts: groups are 5–9, 10–24, 25–99, 100+; shares are none, few (below 40%), about half (40–69%), most (70% and up).
- Anything built on fewer than 5 groups is "pending" (待积累). So is a share whose remainder is fewer than 5 groups. Never derive a hidden value from the others.
- One closed week at a time, Monday to Sunday. The current week is not shown.
- Do not show average time, rankings between authors, or percentages.

## Names
Every type, page id and string key starts with the page name. `Studio2Draft`, `Studio2Chapter`, `Studio2Place`, `Studio2Block`, `Studio2Paragraph`,
`Studio2Run`, `Studio2Puzzle`, `Studio2Choice` and `Studio2DraftStore` already exist in the shared draft; never declare them again.

## Album take-down: approved rule (12-22, 11:01 UTC)

**Correction (12-22, 11:25 UTC): there is no 全部存到手机 button.** Phone 1 in the spec shows a download button next to the share button; leave it out. Other people's photos can only be looked at. A photographer can save their own photo, one at a time, from ⋯ in the viewer. The share link opens only for people who took part.

When a person in a photo asks for it to be taken down, the photo is hidden from everyone at once. The photographer is told that it was hidden, never who asked. New: the photographer can appeal through support. In the photographer's notice show one text button, 「联系客服申诉」, that opens the app's existing support or report page with the photo's id. Do not build a new support page. If no such page exists, say so in the PR and leave the button out. The photo stays hidden while support looks at it.

## One account source and one distance (12-22, 11:25 UTC)

`Studio2Account.swift` in this folder goes to `CheinUI/Sources/CheinRoute/Studio2Account.swift`, byte-identical on every branch that needs it.
It holds the signed-in account, the location agreement and the only distance and route-length functions. Do not declare a page-specific
account type or a second great-circle formula. The app registers one `Studio2Account`.
Route length (editor, test report, invitation) is `routeMetres`, the street-grid estimate. Arrival and the next stop use the straight line, `metres(to:)`.

## Album appeal: the server has it (12-22, 11:50 UTC)

This replaces the support-page button above. The contract is `docs/api/meetup-album.md` on branch `feature/meetup-album-1222` of the backend repository.
The photographer writes one text (1 to 500 characters) in the app, once per hidden photo, and sees the result: under review, stays hidden, or restored.
