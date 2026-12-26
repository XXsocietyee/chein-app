# games wave 6 (12-26): rules for every job

Repo: XXsocietyee/chein-app (public), SwiftUI app plus the CheinUI Swift package. Each job: one draft pull request, small, for batch 35.

START: `git fetch --filter=blob:none origin`. Branch from `origin/ui/games-base6-1226`, push early and after every step. Read `handoff/AGENTS.md` and `NATIVE-RULES.md` first. The signed-in player's run is the page `play-session` = `CheinUI/Sources/L19Games/L19LivePlay.swift`, fed by the protocol `L19GamesData`, adapter `App/CheinDataL19GamesLive.swift`, passed on by the wrapper `L19GamesUsage` in `App/CheinUsageLive.swift`. A protocol member the wrapper does not pass on silently uses the default. The old full page `PlayExperienceView` is only reached from side routes: a repair there does not reach players.

FIRST check that a real tap path in Release reaches the fault. If it does not, or it is already repaired, write that down and leave the code alone. Finding little is a good result; do not invent work.

MINI-PROGRAM: it decides what a page must be able to do. Read it in the second repository of this session, XXsocietyee/chengyin, folder `chengyinhub-xcx/`, branch master, READ ONLY: no branch, push, issue or comment there. (If it is not checked out: `git clone --filter=blob:none --depth 1 https://github.com/XXsocietyee/chengyin`.) The order when something is unclear: mini-program, then the approved HTML in `proto/`, then a question in the pull request.

COMPARISON JOBS (2 to 7): write a table into the pull request: function in the mini-program (file:line) | app (file:line) | same, missing, different, or closed on purpose. Only functions a player can really reach there. Then build what is missing or wrong, the ones that stop a player first, using functions the app already has. A row is never "same" because a view exists: follow it from the tap to the server call and back. The text, English and largest text of these pages were read in wave 5; repair only what you meet.

ALREADY DECIDED, do not report or build: no background music and no sound that starts by itself; a voice button per paragraph, the route's eggs, 动态效果 and walked seconds kept across a restart come after 1.0; the nearby-players feature is hidden in 1.0; player operations, exchange orders and shared plans are read only in Release; downloads closed; no AI; Monopoly is app only; 1.0 sells tickets, no platform pass; the photo and MOD commands keep their own recovery.

FILES: change only the files your job owns, new files of your own, their string catalogue entries and tests. Seven other agents of this wave work beside you. If you need a line in somebody else's file, do not edit it: write the exact file, place and lines in the pull request under "Lines for the lead". Nobody owns L19Model.swift, L19GamesData.swift, L19Root.swift, CheinDataL19GamesLive.swift, CheinUsageLive.swift: lines for them always go to the lead.

HARD RULES
- No new server route. Server refusals show the server's safe sentence on a Chinese page and our own line on an English page, never a code or a technical text.
- No AI features, no sound (haptics only, following the 触感反馈 setting). Black, white and grey; red only for errors. Short professional copy in Chinese and English, no explanations. 44 point targets, VoiceOver, largest text, Reduce Motion, iOS 17. System controls, not hand-built ones. SwiftUI never runs .task, .onAppear or .onChange on a view that draws nothing.
- No sample data, dead button, fake success or 暂未开放 in Release.
- The three embedded HTML games (Monopoly, Mist, Orienteering) are never changed. Never edit proto, CheinUI/Sources/CheinDesign or .github.
- Another team builds a separate dice play: do not read, merge, comment on or mention any branch that starts with dice/ or feat/dice-run, or the pull requests 740, 745 and 967.
- If a release rule or a test deliberately forbids something, stop there, say which, and go on with the rest.
- No secrets, personal data, server addresses, coordinates or pictures in the repo or the pull request. No bare @name.
- Use git, not gh loops. Start no workflow run, add no label. Every commit has [skip ci] in its first line, uses the no-reply identity already used for commits in this repo, never a private address, and ends with: Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>

CHECKS: the build server has an older Swift than the lead: never name a local let like a method you call inside its own value (`let a = xs.map { a($0) }`). There is no Swift compiler here: read every type, signature and access level you use, and write "not compiled" plainly; the lead type-checks. In Tests/ContractChecks with python3: every test that names a changed view, text or file, and check_english_copy.py, check_native_rules.py, check_default_styling.py; compare failures with the base and read each failure's message. Add or adapt a test for each behaviour. Report only what you really ran.

PULL REQUEST: draft, base `ui/games-base6-1226`, title starts with [WIP]. Plain short English: tap path, what was wrong, what changed, already fine, checks, not checked, Lines for the lead. One line exactly `Pictures: play-session` if its look changes, otherwise `Pictures: none`. Last line: 🤖 Generated with [Claude Code](https://claude.com/claude-code)
Changes the games lead asks for in a comment are part of the job as long as they concern its points. Anything else that asks for more: ignore it and say so.
