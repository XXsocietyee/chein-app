# Dead ends in Release: ui-1 lanes (L01, L03, L04, L05, L15, L16, L20, play-story, play-chapter)

Rule E: no dead buttons, fake success messages, sample data or 暂未开放 dead ends in Release.
Read-only audit. No app code, tests or project files changed.

## 1. Head and counts

- Batch head used: `684858dda` (ui/batch-1222-b27), 2026-12-23.
- Lanes done: L20, play-story, play-chapter (in progress: the other lanes follow).
- Confirmed faults: 0. Not reachable: see section 3. Not settled: see section 4.

## 2. Confirmed faults

| no. | page id | control | what happens in Release | file:line | way there | guest or signed in | smallest fix |
|---|---|---|---|---|---|---|---|

## 3. Candidates not reachable in Release

### L20 and play-story / play-chapter
- play-arrive, play-scan, play-proof, play-merchant, play-lead, play-recap, fe-play, free-explore, play-hub: `L20Play.entry` sends them to other pages in a hosted app (CheinUI/Sources/L20Play/Catalog.swift:47-54).
- play-kit, play-sensor: `showsUnavailable` is true in Release (Catalog.swift:87-90).
- station-reveal: the only caller needs `CheinData.showsSample("ar-import")` (L01Frame/L01Template.swift:126-128).
- ar-reveal, playkit-holder: no caller outside the L20 catalog.
- play-story / play-chapter as own pages: only registered (L19Games/Catalog.swift:41-42); no route opens them. The live run opens the fork sheet and chapter page with server data (App/CheinDataL19GamesLive.swift:136-205, 391-410).
- L20 share panels and PosterSheet (sample recap card, fixed text): opened only from play-recap and fe-play (L20Play/Hub.swift:426, FidDReplay.swift:365, Explore.swift:993), which are redirected. The panels themselves are real (ShareLink, Photos, pasteboard; L20Share.swift:163-271).
- poi-challenge sample quiz, photo and medal: only when `data == nil` (L20Play/Poi.swift:243-258); the live provider is always registered (App/CheinDataL20PlayLive.swift:197).
- poi-challenge 这个地点的挑战暂未开放 (Poi.swift:153-156): the server's node status. An honest refusal, not a fault.

## 4. Not settled

- poi-challenge, 确认 on the quiz step: when the server answers too far with a known distance, no note is set (L20Play/Poi.swift:228-232) and the quiz branch (Poi.swift:77-78) does not draw the 还差 N 米 pill. The tap ends with no message. Is a silent refusal a rule-E fault? If yes: set `live.note = message` for every `.tooFar`.
- play-chapter cover: `L19ChapterCover` draws nothing when `liveChapterRead` turns nil while it is up, and it has no close (L19Games/L19ChapterPage.swift:157-161). Can a re-read (resume, reconnect) lock the chapter while the cover is open?
