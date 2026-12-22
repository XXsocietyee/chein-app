# ui-1 lanes, second set: features the app does not have yet

Read `BRIEF.md` first: its steps and rules apply here too. Two changes:
- The design for these lanes is `ui1-play/index.html` on this branch (`design/ui1-1222`).
- Do NOT commit `proto/dist`. Every lane rebuilds the same huge file and they all conflict; it is rebuilt once at the end. Update `manifest.js` only if your page is new.

These features exist in the mini-program or on the server, but not in the app's new screens. Before writing code, look for older code you can reuse: `App/` and `Core/` often already hold a tested client for the route. Reuse the `Core` client; do not reuse the old `App/` screens. If an open PR already contains your feature (check #580, #587, #593, #605, #621), build on it and say so. If the feature already works in a live screen, restyle only what differs from the phone, and say so in the PR.

## play-story: phones A1 and A2

Fork pop-up and chapter narration in the live play page (`CheinUI/Sources/L19Games/L19LivePlay.swift`, `L19GamesData.swift`, `App/CheinDataL19GamesLive.swift`). New views in new files (`L19StoryFork.swift`, `L19Narration.swift`).

- Fork: the mini-program shows a centred card (title, close, options) and submits the playkit action `branch:choose` as `CHOOSE` with the option id from the server's current step. The server decides where the player goes. `Core/PlayContracts.swift` has `PlayRouteState` (`isBranch`, `nodeStates`, `lockReasons`, `decisionLog`). First check whether `L19LiveKitSheet` already carries this playkit; if so, present that kit as this card instead of adding a second submit path.
- Options, texts, pictures and lock reasons come from the server only. No picture: text cards. One submit at a time. Keep the same idempotency key on a retry after an unknown result. On a version conflict, read again and let the player choose again. Make no promise the server does not make (for example "cannot be changed").
- Closing without choosing returns to the story and leaves an entry card there.
- Narration: `audioUrl` of the chapter (and a station's own audio, if the app already decodes one). The bar appears only when there is a URL. It starts only when the player taps (owner: never autoplay, no background music). Use `AVPlayer`, the `.playback` category with `.spokenAudio` mode, pause on interruption without resuming by itself, lock-screen play / pause / position, speeds 1×, 1.25× and 1.5×. It stops when the chapter closes. One player at a time.
- No sentence highlighting: there are no sentence times. Do not add a background audio mode to Info.plist; list it under "Needs a decision" instead.
- Expose the decision log to the run report as plain data (from, to, time).

## walk-share: phone B1

Share a finished walk by link: the `roam-record` page (`CheinUI/Sources/L04Passport/RecordPage.swift`), a new file `RecordShareSheet.swift`, and the live side in the App file that already serves this page.

- Copy the mini-program's rules exactly. Trim both ends 10–40 % of the walked length (default 10, never less). Two audiences in the app: anyone with the link, only me ("friends" is dropped: the app cannot enforce it). "Only me" never creates a link. Trim on the phone BEFORE upload. A place inside a trimmed end loses its coordinates too. The server makes the points coarser again.
- Routes: `POST /api/roam/share/snapshot` with clientTs, sessionId and snapshot returns a token; `GET /api/roam/share/snapshot` with that token needs no sign-in; `POST /api/roam/share/revoke` with an empty body removes ALL of the member's shared walks. `Core` has a publisher for this; use it.
- A failed revoke is remembered per account. The next share first retries it, and no new link is made until it worked.
- 停止分享我的全部足迹: system confirmation first, then revoke.
- A signed-out player, a walk without a saved session id, or an expired track cannot share a link: offer 存成图片 only, with one short reason.
- Opening a link shows the record page read-only. A stopped link shows 这条足迹已不再公开. Link hosts are not decided: use the existing share-link helper if there is one, otherwise list it under "Needs a decision".
- The map is MapKit, flat and dark. Tests: trimming (by length, with interpolated ends), places near the ends, audience rules, order of the revoke retry.

## fog-memory: phone B2

Earlier walks on the roam map and the fog switch (`CheinUI/Sources/L03RoamLive`, `App/CheinDataL03RoamLiveLive.swift`). `Core/RoamTileMemoryReadAccess.swift` and `Core/PersonalFogLedger.swift` already read `GET api/roam/tiles/page` per account.

- Load all pages in the background after the map is up. Never block the map or the walk. Draw earlier tiles one step darker than today's walk, and today's as now. A read error draws only today's walk and shows nothing.
- Clear the tiles at sign-out and account change. Never show another account's tiles. Keep them in memory only, unless `Core` already stores them.
- A layers button on the map opens a small system sheet with two switches: 迷雾 (display only, recording goes on) and 以前走亮的地方. Both are stored on this phone.
- Merge tiles into as few overlays as possible and draw only the visible region. Say in the PR how many tiles you tested.
- The city fog GAME (Mist) is something else: do not touch it and never call this feature by its name.

## play-modules: modules C1, C2 and C3, on pages that already have a PR

Commit on top of the existing branches: `ui/new-ui1-run-report` (#661) for C1 and C2, `ui/new-ui1-place-card` (#650) for C3, and the matching prototype branches `proto/ui1-run-report` and `proto/ui1-place-card`. Never force-push. Put each module in its own new file and keep edits to the page files to one or two lines. Add a short "Added" section to each PR body.

- C1 你走过的路: rows from the server's decision log (`PlayBranchHistoryLog`), own choices only, with time. No log: no module.
- C2 附近还有一条: follow the older native version `App/PlayFinishRouteCardView.swift`. One route that can still be joined, nearest to the last stop, distance in metres, only when the server feature `finishNearbyRoute` is on. No position: measure from the last completed stop. Nothing found: no module.
- C3 谁来过: `POST /api/roam/shop/visitors` for roam places. At most 5 pictures plus the total. 0 people or an error: no module. Only for a place that has a source id.
