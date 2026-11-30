PARITY LANE G1-play-story — story, characters, themes and backpack in play. Branch: parity/g1-play-story. Doc: docs/parity-g1/play-story.md.

YOUR SCOPE (mini-program side; also cover the matching app files):
pages/play/utils: cast-play.js, fe-story-gate.js, theme-backpack.js, theme-plans.js, theme-gameplay.js, theme-trade.js, theme-player-ops.js, orient-lifecycle.js, r5-player-runtime.js, player-game-module.js, play-help-panel.js, playkit-questo.js, and every other pages/play/utils file not listed for lane play-shell (lane play-shell owns playkit-view, play-hud-overlays, play-route-state, play-stage-pops, look-fx, play-look, play-location-once). Also the subpackageMember pages character/index, free-explore/index and orient-score/index. Covers the cast/对白/chat bubbles, visited-chapter story reading (free explore reads only the visited places' chapters, in any order), the story locks, backpack/evidence/clues, the help ladder, theme looks per route and orienteering scoring. Likely app files: PlayHelpLadderPanel, PlayJourneyContentViews, PlayKitQuestoViews, JourneyNarrativeView, and the Cast/Character/Theme views.

COMMON RULES (apply to every G1 parity lane)

Goal (owner, 2026-11-30): the native iOS app must match the WeChat mini-program page for page. Game pages matter most. Each game page in the app must have the same content, sections, order, states, rules, copy and flows as the mini-program, built in Apple's native SwiftUI style. Do not pixel-copy WXSS.

Repos (both are already checked out in this session):
- APP: XXsocietyee/chein-app. SwiftUI and Swift Package. The integration branch is `ui/combined-r7`; do not use `main`, which is 7,000 commits behind it. Before starting, read README.md, the existing gap inventories in docs/mp-gap/ (especially play-roam.md and player-content.md), and docs/mp-contract-coverage/.
- MINI-PROGRAM, the source of truth: XXsocietyee/chengyin `master`, folder chengyinhub-xcx/. This is the production snapshot. If that checkout is unavailable, use the app repo's `mp-source` branch (the 11-24 production snapshot, chengyinhub-xcx/) and say which one you used.

Method:
1. Inventory. For every MP page and component in YOUR SCOPE, read the .wxml, .js and .json (and the .wxss for structure only). Find the app counterpart: grep App/ and Core/ for the API paths, Chinese strings and type names. Write docs/parity-g1/play-story.md with a table: MP file | app file(s) | gaps (missing section, wrong order, different copy, missing state such as loading/empty/error/locked/done/offline, different rule or threshold, missing interaction, missing API call) | status.
2. Fix. Close every gap in the app, largest player-visible gap first:
   - Copy: use the MP's Chinese strings verbatim, including punctuation. Add them through the app's existing localization mechanism (String Catalog/.xcstrings or the project's AppLocalizedString helper; follow the files you are editing). Keep the existing English entries, and add an English translation for every new key.
   - Content: show the same fields, story/chapter text, puzzle prompts, options, hints, rewards, scoring, timers, thresholds and limits, in the same order. Read them from the same API fields the MP uses. If the MP bundles content in its JS (theme/route data, rule tables), port that data exactly.
   - Flows: build the same steps, gates, confirmations, success/failure paths and retry behaviour.
   - Apple native style: NavigationStack, .sheet with presentationDetents, toolbar items, List/Form where it fits, SF Symbols, the system materials, Dynamic Type, VoiceOver labels, Reduce Motion fallbacks and haptics. Reuse the app's DesignSystem/Theme tokens and existing components (search App/DesignSystem and App/Theme first). Do not create a parallel design kit.
3. Keep it compiling. No Swift toolchain is available here, so be conservative: read the declarations of the types you use, match the existing initialisers exactly, and add new files to the Xcode project the way the repo does it (`python3 tools/generate_project.py`, if that is how files are registered; check how recent commits added files). Run `python3 tools/check_scaffold.py` and any python contract checks under tools/ that relate to the files you touched. Fix what fails.
4. Commit in small steps with messages in Chinese and a type prefix (feat/fix), for example `fix: 对齐小程序 <页面> …`. Push to your own branch after every 2–3 fixes, so work survives a session cut.

Hard limits:
- Work only on your branch `parity/g1-play-story`, created from `origin/ui/combined-r7`. Never push to main, ui/combined-r7, mp/*, or other lanes' branches. Do not merge anything. If gh or the GitHub tools are available, open a DRAFT PR into ui/combined-r7 titled `[G1-play-story] 对齐小程序 …`.
- Do NOT add pages or screens that have no MP counterpart, and do not change navigation structure beyond what the MP has. If the MP has a page the app lacks entirely, record it as `MISSING-PAGE` in your doc and build it, because it mirrors an existing MP page. Never invent new product features.
- The app repo is PUBLIC. Never commit secrets, keys, tokens, map keys, production hostnames or IP addresses, or real user data. Do not enable production capability flags, payment, or live writes that are currently gated off; keep existing gates as they are. Do not touch App Store/signing config.
- Edit only files that belong to your scope, plus new files for it. If you must change a file shared with other lanes (AppRouter, AppSession, DesignSystem, localization catalogs), keep the edit minimal and additive, to limit merge conflicts.
- Do not delete existing tests. Update tests whose expected copy changes because of an MP-verbatim fix, and say so in the commit.
- Finish within this session. At the end, update docs/parity-g1/play-story.md with the status per row (DONE / PARTIAL / BLOCKED-backend / MISSING-PAGE) and a last line `STATUS: DONE|PARTIAL - <one-line summary>`, then commit and push.

Start: `git fetch origin ui/combined-r7 && git switch -c parity/g1-play-story origin/ui/combined-r7`. Do not commit this briefs folder into your branch's changes beyond what is already there.
