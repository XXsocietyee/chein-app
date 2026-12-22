# ui-1 parity: pictures and three spots with system looks

Repo `XXsocietyee/chein-app` (PUBLIC). You are one agent; do not start others. Goal: every ui-1 page can be shown as a picture pair, HTML | native, and no ui-1 page uses a system look where the HTML has its own.

**Rule.** The HTML is the only visual spec: same layout, order, card shapes, sizes (±4 pt), colours. Native rules only behaviour: navigation, sheets and detents, materials, context menus, Dynamic Type, VoiceOver, haptics. Build from existing CheinDesign components; the page must look like its neighbours. Never `Form`, `List` default styling or `ContentUnavailableView` where the HTML shows our cards.

**Limits.** No macOS runs. Every commit ends its subject with `[skip ci]`. No `project.pbxproj`, no new file in `App/`, no change in `CheinUI/Sources/CheinDesign`, no change in `proto/`. No Mobbin or owner pictures. Never print or commit secrets, addresses of servers, personal data. Draft PRs only. You may push only to `ui/ui1-parity-1222` and `shots/ui1-refs-1222`. Push early, after each part.

## Part 1 · native, branch `ui/ui1-parity-1222` from `origin/ui/batch-1222-b14`
1. `L03RoamLive/L03FogMemory.swift`: the 地图显示 sheet uses `Form`. Draw it as in `proto/pages/roam-journey/zzzzz-fog-memory-1222.js` on `proto/ui1-fog-memory` (`.fm-gl`, `.fm-row`): one card with two rows, title, small line, `.toggleStyle(.chein)`. Keep the system sheet, the close button, the identifiers and the stored keys.
2. `L03RoamLive/RoamWalkLiveView.swift`, `placesSheet`: uses `List` with `.insetGrouped`. Look for the same sheet in the approved HTML (`origin/proto/studio-1221`, `proto/pages/roam-journey`, not `zzzzzz-u3*`). If it is there, match it; if not, use the same card rows as in point 1. Keep refresh, empty and failed behaviour.
3. `L19Games/L19StoryFork.swift`: two `ContentUnavailableView`. Draw both with the same look as the other states of that sheet, HTML `proto/pages/ui1-play/play-story.js` on `proto/ui1-play-story`: icon, one short title, one button.
4. CheinHost (`--page <id> --state <state>`) must show each page in the table of part 2. Where a page or state is missing, add it to that lane's `Catalog.swift` as a sample state (samples are for CheinHost and previews only; a Release build must never show them) and list `id@state` in the lane's `host-states.txt`, one per line, as `L20Play/host-states.txt` does. Do not rename existing ids or states.
5. Run on Linux and report: `check_native_rules.py CheinUI/Sources --baseline Tests/ContractChecks/native-rules-baseline.json`, `check_default_styling.py CheinUI/Sources --baseline Tests/ContractChecks/default-styling-baseline.json`, `check_english_copy.py`, and the `Tests/ContractChecks` tests that name a file you changed. Baselines may only get smaller.

PR into `ui/preview-1220`: title `[WIP] ui-1 parity: map sheet, places, fork, host states`, first line `Merge after batch 14`, a table `HTML page and state | native id@state | was it there`.

## Part 2 · HTML half, branch `shots/ui1-refs-1222` (new, from `origin/proto/studio-1221`)
Render each HTML page with headless Chromium at **402 × 874, device scale 2**, Chinese, dark, the same state and, where possible, the same sample values as the native state. Save as JPEG (quality 85) under `handoff/parity-ref-1220/states/<id>@<state>.jpg`; for the state `normal` under `handoff/parity-ref-1220/all/<id>.jpg`. Use exactly the native `id@state` names of part 1. The prototype pages are on these branches (merge none of them; load the page file on top of the approved prototype when you render):

| HTML branch | Pages |
|---|---|
| `proto/ui1-roam-tab` | roam tab with the tickets, passport |
| `proto/ui1-place-card` | place card, with the faces of who has been here |
| `proto/ui1-team-panel` | team panel, a message from a teammate |
| `proto/ui1-run-report` | run report top, path taken + one more nearby |
| `proto/ui1-play-story` | fork, narration |
| `proto/ui1-play-chapter` | chapter page |
| `proto/ui1-fog-memory` | map with earlier walks, 地图显示 |
| `proto/ui1-walk-share` | share a walk |
| `proto/ui1-st-privacy` | privacy with the new group, consent record |
| `proto/ui1-st-devices` | signed-in devices |
| `proto/ui1-st-support` | support list, one request |
| `proto/ui1-st-update` | update required, settings rows |
| `proto/ui1-st-data-copy` | data copy: before, confirm, ready |

Open every picture once and check it: fonts loaded, no blank picture, no page border, right state. Then put a table into the PR text of part 1: `id@state | HTML picture path | what you saw`. If a page cannot be rendered, say so; never leave out a row silently.

End commit messages with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` and the PR text with `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
