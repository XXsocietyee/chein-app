# Batch 1222 · city-play port

Branch `ui/batch-1222-cityplay`, base `ui/batch-1222-b9` at 70f0119f2 (already holds batch 8 and the newest r17c,
3134486f9, so no extra r17c merge was needed). Source: `feature/questify-city-play-1220` at f37143db7, merged with a
normal merge commit (3a9120075). Nothing was compiled or run on a device: there is no Swift toolchain here.

## Read this first: new permissions and new data

- **New permission text (kept as the branch has it):**
  - `NSSpeechRecognitionUsageDescription` (Base.xcconfig + InfoPlist.xcstrings, en + zh-Hans). Used only by
    `App/StudioDirectorSpeech.swift`, which is `#if DEBUG`. The text still ships in a Release Info.plist.
  - `NSLocalNetworkUsageDescription` (Chinese only, in `Config/Info.plist`) and `NSBonjourServices`
    `_cy-radio-duet._tcp`. Used by `App/RadioDuet.swift` (MultipeerConnectivity), which is **not** DEBUG-gated:
    the radio's 附近双机 mode is reachable in Release.
  - Reworded by the branch: camera (adds "read a story landmark on device"), motion (adds motion games),
    microphone (adds on-device dictation and chapter rehearsal). Same wording in the camera primer.
  - CheinHost (preview app only) got short preview texts for the two new keys so it cannot crash when asked.
- **New data stored on the device** (from the branch's `docs/ops-safety/client-data-catalog.json`):
  local studio drafts and editions (`LocalStoryStudio`, excluded from backup), opt-in rehearsal counters
  (`PlayReviewEvent` / `PlayReviewView`, off by default, shared only through the share sheet), one radio bookmark
  (`RadioEpisodeView`), local topic-editor drafts (`L18TopicNotebook`, no real name or ID number), route-survey
  records (`StudioRouteSurveyRecord`).
- **New data sent / new server routes:** `api/studio/*` (vault, submissions, trial, public review, crew, companion,
  directory, publisher, releases, sites, memory, season, adaptation, channel) — DEBUG + TEST host only;
  `api/im/ingame/summary?scope=team` and `api/im/ingame/resolve` (team scope) — TEST host only on the China line.
  No production route was opened. No server address was brought over (the TEST host constant in
  `App/E2ETestHostOverride.swift` is the line's own).

## What a player can reach

- **Release:** the home row 零点以前的回声 (RADIO 23) → the radio episode (offline, signed package
  `Resources/Radio/release.qpkg`), its 单人或同屏 / 附近双机 choice, and 创作与试玩 · 待 UI 设计 → the local story
  studio (offline, device only) with its trial play. City play pages read the live station lock. Topic editor
  (发布主题) with live data now saves drafts to the device (保存到本机) instead of the simulated cloud draft, and adds
  place search with coordinates, personal templates per stop and role / chapter voice rehearsal (device only).
  Release story files: `Resources/StudioStories/platform.json`, `zz-dawn.json`, `zz-kite.json`, `zz-lowtide.json`,
  `zz-shadowstage.json`, `zz-wintergarden.json` (+ `README.txt`), plus `Resources/StudioSchemas/*.schema.json`,
  `Resources/StudioField/*` and `Resources/Radio/*`. These come from the branch's own build rule in
  `tools/generate_project.py` (all configurations). No sample account, phone number, URL or test host is in them.
- **Debug only:** speech input, the remote studio pages (`App/Studio*` behind `#if DEBUG`: vault, crew, publisher,
  directory, companion …), the studio environment values in `QuestifyApp`.
- **TEST host only:** every `api/studio/*` request (exact approved request only, `TestHostOnlyRouteAdmission.admitsStudioRequest`)
  and the team-channel lookup. Note: on the line a Debug build talks to TEST by default (QA-001), so in Debug the
  studio lanes are open without `--e2e-test-host`; Release compiles them out.

## Per area

- **Studio authoring:** came over (App/Studio*, LocalStoryStudio*, CheinUI `L18TopicVoice`, `L18TopicNotebook`).
  The topic editor hooks went into today's r2 editor; the old bottom bar with 内容 / 地图 tabs and a 保存到本机 pill
  was not brought back (save is in ⋯ and 完成 on the line). Without live data the prototype keeps its simulated draft.
- **Signed packages and versions:** came over (`Core/QuestPackage.swift`, `QuestRuntime.swift`,
  `QuestStationTrigger.swift`, `contentVersion` on the nodes read, schemas in `docs/release/`).
- **Trial play and testers:** came over (`PlayReviewView`, rehearsal counters, opt-in).
- **Team rooms and channel:** came over (队伍协作 button in the chat, team-only in-game channel, TEST-host lookup).
  The chat's single system bar (QA-257) was already there; the button sits next to ⋯.
- **Radio and voice:** came over (radio episode, duet, sound, walk, filter and spatial games).
- **Themes and stories:** came over; `PlayThemePresentationFacts` keeps the line's `lookTokens` and adds `contentVersion`.
- **Weekly challenge / season, orders and tickets:** came over as the branch has them (season panel, DEBUG/TEST;
  order receipt display; ticket wallet entry). No prices on passes were touched (#697).

## Already there (line version kept)

L19 station page, `kit` flag, fork card and `l19StationPage` protocol default; L19 kit sheet with close button
(the branch's own NavigationStack + close was not added on top); camera / library sheets (`PlayNativeDeviceSheets`);
topic pricing two-decimal money (only the branch's strict "plain decimal" guard was added); E2E host override;
`.github/workflows/ios-tests-hosted.yml` (line version; the branch's opt-in `studio` simulator job was left out —
the code does not need it). `tools/archive_unsigned.py` took the branch's one new usage key.

## Decided against the branch

1. `RegionalLaunchConfiguration`: the branch's "unit tests get an unconfigured composition" was dropped; the line's
   QA-202 rule (hosted unit tests keep the shipped composition) stays.
2. `L19GamesLive.needsStationPage`: the line's rule stays (free explore always opens the station page; other modes
   open it when the sheet cannot finish). The branch limited it to city story. Its test line asserting the opposite
   for mode 2 was not kept (the line's assertions stay).
3. `QuestRuntime.liveStation` story uses the line's `PlayNode.playerLead` (hides seed labels) instead of plain trims.
4. Topic editor: line layout kept (see above); a discard already confirmed does not ask the local-draft question again.
5. Home: the radio row was added as an `L01A1Row` in today's home (`L01HomeA1`), not the old menu layout.

## Fixes the move needed

- Consent (#614/#677): the studio compass now asks `UsageConsentLocationGate.ensure()` first; the studio weather
  chip reads the cached fix only while `UsageConsentLocationGate.allows`.
- `AppCompositionRoot` stayed under its 4184-line ceiling: the studio / team lanes moved to
  `App/CityPlayTransportAdmission.swift` (same gates).
- Ratchets: kit styles on the branch's new screens (`.cheinPrimary`, `.cheinSecondary`, `.toggleStyle(.chein)`,
  `.cheinListSkin()`, `CheinColor.accent`); 37 `native-ok` and 23 `default-ok` notes on game art colours, glyph
  sizes, canvas taps, clip playback, text fields and two-way pickers.
- Tests adapted: `PlayClientCapabilitiesTests` count now includes the line's album and r17 deduction kits;
  `TicketWalletPlayEntryTests` keeps the line's mode-2 rule; `AssetPoints…` and `AcceptanceR2Gate…` keep both sides.

## Left out

- `handoff/`: 487 files (parity-ref-1220 262, parity-pairs-1220 218, five top-level notes, qa-rounds 2).
- `tools/parity/`: 4 files. Nothing the line has there was changed.
- `docs/release/contract-failing-baseline.txt`: the line's file kept.

## Checks (results at the head of this branch)

See the PR text for the numbers. One check fails: `tools/check_info_plist_usage.py` — the two new keys
(`NSLocalNetworkUsageDescription` has no en/zh entry in InfoPlist.xcstrings, and its API pattern does not know
MultipeerConnectivity; `NSSpeechRecognitionUsageDescription` is used only in Debug code). Left as is because the
brief says to keep every Info.plist / xcconfig entry of both sides.

## Open questions

1. The two new permission keys: keep them in Release, move them to Debug, or add the missing English text?
2. The radio, its 附近双机 nearby mode and the local studio are reachable in Release with no flag. I found no flag
   named for "playing together"; no flag was changed. Should 附近双机 be gated?
3. Should the sample stories (`zz-*.json`) ship in Release, as the branch's build rule does?
4. ui-2 still has to connect the studio pages to this engine (not started here).

## Follow-up 12-22: one switch, off in Release (branch `ui/city-play-switch-1222`)

The owner's answer (12-22): the radio, its nearby two-phone mode and the local story studio go behind one switch,
off in Release, on in Debug. This replaces "Open questions" 1–3 above and the "What a player can reach · Release"
list: with this branch a Release build reaches none of them.

- **Switch:** `Core/CityPlaySwitch.swift` (`#if DEBUG`, like `PlayKitPilotGate`). Entries: home row (`QuestifyApp`
  sets `\.localEpisode` only when on), 附近双机 (`RadioDuet`, compiled only in Debug), 创作与试玩 /
  `LocalStoryStudioView`, 队伍协作 (`teamChannelDestination` nil when off). "待 UI 设计" is gone from every screen.
- **Permissions:** speech and local-network texts are `[config=Debug]` lines in `Config/Base.xcconfig`; Bonjour is in
  `Config/Info.Debug.plist` (= `Config/Info.plist` + `NSBonjourServices`). Camera, motion and microphone use batch 13's
  wording. `tools/check_info_plist_usage.py` checks that the Debug-only keys stay Debug only.
- **Sample stories:** `Resources/StudioStories` is Debug-only (Release `EXCLUDED_SOURCE_FILE_NAMES`), checked by
  `tools/check_release_excludes.py` and `tools/check_release_sample_data.py`.
- **Screen fixes** (sign-up, refunds, order lines, ticket page, walking, external-game results) are in their own PR,
  branch `ui/city-play-screen-fixes-1222`; this branch is based on it.

### Before anyone switches the two-phone mode on

1. Pairing: done here. The host allows 5 wrong invitations per code, then advertises a new code
   (`RadioDuetPairing.Attempts`, `RadioDuetLink.renewCode`). The first four digits are still broadcast.
2. Free text between two people (`RadioDuetRound.packet(message:)`, up to 100 characters) has no report or block:
   App Review 1.2 applies. Fixed phrases would avoid it. Not changed here.
3. `NSBonjourServices` lists only `_cy-radio-duet._tcp` (as the branch had it). MultipeerConnectivity usually
   needs the `_udp` entry too; check on two devices before shipping.
4. The local-network and speech texts must move from `[config=Debug]` to plain lines (and the Bonjour key into
   `Config/Info.plist`) in the same change that turns the switch on.
