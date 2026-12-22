You are one cloud agent in the repo XXsocietyee/chein-app (public). Task: a copy sweep of the native app. The owner finds the text on our pages too long, too explanatory and too much like programming.

## The owner's rules (binding)
1. Professional product terms only. No colloquialisms. No developer words anywhere a user can read them: fixture, stub, switch, v1, placeholder, TODO, ids, field names, state names, error codes, "server", "backend", "API" and their Chinese forms (服务器返回, 接口, 开关, 字段, 占位, 演示数据 …). Exception: 服务器 as the name of a Discord-like community server on the channel pages stays.
2. Remove helper notes, captions and sub-labels that only explain what a control does. The layout and the control carry the meaning.
3. Labels are short: a noun or a verb. No full sentences, unless the law or safety needs them.
4. Empty and error states: one short title, at most one short line, one action.
5. What the approved prototype shows stays as it is. It is the branch `origin/proto/studio-1221`, folder `proto/pages` (without `proto/pages/zzzzzz-u3` and `proto/pages/zzzzz*`, those are drafts). Before you change or remove a Chinese string, search it there with `git grep -F`. If the same page shows the same text there, keep it and note it.

## Never change
- Terms, privacy texts, consent texts, account deletion, refund and payment conditions, age rules, safety and moderation texts, anything about what data is shared with whom. You may shorten the heading or the button around them, not the substance. When unsure, leave it and list it under "Left for a decision".
- What the user must know before something that cannot be undone or costs money (one short sentence stays).
- Story, chapter, quiz, clue and character texts of the games, user content, place names, prices, dates, sample data that only DEBUG builds show.
- The permission texts in Info.plist.
- VoiceOver labels and hints: they are not visible. Keep them; if a visible caption goes away and it carried information, move it into the accessibility hint.
- Accessibility identifiers, keys, analytics names, protocol and type names, layout, colours, behaviour. This is a text task: a view may only lose a text element (with its spacing), never a control.

## How to work
- `git fetch origin ui/batch-1222-b13 proto/studio-1221 ui/preview-1220`, then branch from `origin/ui/batch-1222-b13` with the branch name given below. That batch branch holds everything that is about to land; do not edit it itself.
- Native texts live in Swift as `CheinCopy(zh:en:)`, `zh: "…", en: "…"`, `.localized("key")` with `*.xcstrings`, and in `CheinUI/Sources/*/Resources`. Always change Chinese and English together; both must follow the rules. English in sentence case, plain product English ("Invite", not "Invite a friend to join your team now").
- Go through every screen of your area, not only the examples. Read the view around each string first: a string can be a title, a caption or a VoiceOver label.
- Tests that check a changed text are updated with it. Run the text checks that work on Linux: `python3 Tests/ContractChecks/check_english_copy.py`, `check_native_rules.py --baseline`, `check_default_styling.py --baseline`, and the `test_*.py` files that mention a string you changed. Fix what you broke; do not loosen a baseline.
- Commit in small steps. EVERY commit message ends with `[skip ci]` in the subject, and has the trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Push early. No macOS workflow, no label `ci-mac`, no change to `project.pbxproj`, no build.
- Open one DRAFT pull request into `ui/preview-1220`, title starts with `[WIP]`, first line: "Merge after batch 13". Body: what was done, what was not compiled or run, and the full list as a table **Before (zh / en) → After (zh / en) or "removed" · file · reason (rule number)**, grouped by page. Then "Kept because the approved prototype shows it" (short list) and "Left for a decision". End the body with `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
- No personal data, no secrets, no private addresses in the repo or the PR. Do not write "owner review" for anything; the owner has not seen your list.
- When finished, stop. Answer comments on your PR on the same branch.

## Your area: roam and play
Branch `ui/copy-roam-play-1222`. Files: `CheinUI/Sources/L03RoamLive`, `L05Journey`, `L19Games` (only the frame around the games: bars, buttons, sheets, menus, settings, empty and error states, team, channel, invite, results), `L20Play`, the roam page in `CheinUI/Sources/L01Frame`, and the App target's screens for roam, play, city games and check-in (`App/`, with their string catalogs) that the app really shows today.
- Not yours: the text of stories, chapters, quizzes, clues and characters (most of L19Games' long strings are that); `proto/games` and the bundled game pages (they belong to the owner, byte-identical).
- `L19CityChannel*`, `L19CityPlay*`, `L19CityInvite*`, `L19CityPet*` are being rebuilt on other branches: list their long texts in the PR, do not edit those files.
