# Code read A — 2026-12-24

Base: `origin/ui/batch-1222-b28` @ 4a2655a26. Approved look: `origin/proto/studio-1221` `proto/pages`.
No Swift toolchain here: nothing below says that anything compiles.

## #1098 @cbe8f4ed34951b1446b6492b52dd94f03642df20

Listed head was d5f269919; the branch has moved on: own commits cfee5ad7e, d5f269919, 56671aa97, then merge cbe8f4ed3 (batch 28 into the branch). Read at cbe8f4ed3.

- Verdict: `changes` (two small points for a device; the scope in the list is not yet in the PR, see Not read)
- Read: `L17Topics/L17ProjectsLiveSample.swift` (+7 −2), `L17Topics/Projects.swift` (+112 −17), `L17Topics/ProjectsFidSheets.swift` (+93 −1), `L17Topics/Session.swift` (+4 −1), `L17Topics/Sheets.swift` (+2), `L17Topics/host-states.txt` (+1), `L18Publish/L18Audit.swift` (−1), `L18Publish/PublishMapScreen.swift` (+8 −12), `L18Publish/TopicEditorKit.swift` (+27 −2), `Tests/L17TopicsTests/ProjectToolsTests.swift` (+62), `Tests/L18PublishTests/L18ResultToneTests.swift` (+17). Also read around it: `L17Host` (Chrome.swift, toast drawn above the drawn sheet layers), `L17Presented.sampleOnly`, `L17LiveCache.merchantParams`, `L17SendToChat`, `CheinPhotoSave`, `L17ProjectDetail.liveRef/liveShare`, prototype `topic-template/projects.js` sheet `qr`.
- Not read: the PR is `[WIP]`; its text says "points 1 and 2 done, point 3 (project-detail) follows". The parts the list names — club links that lost their ids and the way into creating a club (open/closed check as on the club list) — are **not in this PR yet**: no file in `L08Clubs` or any club entry is touched. Nothing to read for them; the lead should not take them as reviewed. Did not check `topic-merchant-info`'s own live read of `topicId`.
- Merges with 28: yes (no conflict)
- `python3 tools/check_release_sample_data.py`: PASS, 104 known findings, none new (same as base).

| no. | certain? | file:line | what a player sees, with the steps | smallest fix |
|---|---|---|---|---|
| 1 | needs a look | `CheinUI/Sources/L18Publish/PublishMapScreen.swift:274` and `:300` | publish-map live, VoiceOver on: each stop is now an `Annotation` with the stop name as its title *and* a button labelled "第 n 站 <name>". On a device VoiceOver may stop on the system title and on the button, reading the name twice per stop. Not checked on a device. | If it doubles: `.accessibilityHidden(true)` is not possible on the title; instead keep the title and drop the name from the button's label, or check that MapKit merges them. |
| 2 | needs a look | `CheinUI/Sources/L17Topics/ProjectsFidSheets.swift:597-598` with `:645` | project-detail live → 二维码 → 保存图片 → allow: `savedTick += 1` and `session.presented = nil` run together, so the view that carries `.cheinHaptic(.success, trigger: savedTick)` is removed in the same update; the success haptic may not play (the toast does show, it is drawn by `L17Host`). | Fire the success haptic from the host (e.g. a tick on `L17Session`) or close the sheet one turn later. |

- Pages touched: `project-detail` (live and `@live-no-cover`), `publish-map@live`, `publish-topic@merchant-ok` (and every `L18TopicEdResult` card: the why box is grey unless `.bad`).
- On a phone: the map's own titles over a dark, desaturated map (legible? hidden when crowded?); VoiceOver on map seals (no. 1); the QR scans to the theme page; the Photos question and the toast above the QR sheet; the dark cover tile on the light stamp paper.
- Note (not a fault): `@live-no-cover` opens the same row as `@live` (`noCoverID = detailID`), so the two review states show the same thing; the new tests only check the tool list and the tone mapping, not that the page draws `tools`.
- Merge commits: cbe8f4ed3 equal (`merge-tree` tree cfec3bfbe = the commit's tree).
