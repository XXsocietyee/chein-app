You are one cloud agent in the repo XXsocietyee/chein-app (public). Task: a copy sweep of the native app. The owner finds the text on our pages too long, too explanatory and too much like programming.

## The owner's rules (binding)
1. Professional product terms only. No colloquialisms. No developer words anywhere a user can read them: fixture, stub, switch, v1, placeholder, TODO, ids, field names, state names, error codes, "server", "backend", "API" and their Chinese forms (服务器返回, 接口, 开关, 字段, 占位, 演示数据 …). Exception: 服务器 as the name of a Discord-like community server on the channel pages stays.
2. Remove helper notes, captions and sub-labels that only explain what a control does. The layout and the control carry the meaning.
3. Labels are short: a noun or a verb. No full sentences, unless the law or safety needs them.
4. Empty and error states: one short title, at most one short line, one action.
5. What the approved prototype shows stays word for word, helper notes included. It is the branch `origin/proto/studio-1221`. Before you change or remove a Chinese string, search it with `git grep -F` in `proto/proto.js` AND in all of `proto/pages`; the only folder that does not count is `proto/pages/zzzzzz-u3` (drafts). `proto/pages/zzzzz-forms-1219g` DOES count. Some texts are composed (`ui.offline().replace(…)`), so search the parts of a long text too. A hit only in `proto/i18n.js` is a dictionary entry, not proof that a page shows the text. If the same page or a shared part shows the text, keep it and note it.

## Never change
- Terms, privacy texts, consent texts, account deletion, refund and payment conditions, age rules, safety and moderation texts, anything about what data is shared with whom. You may shorten the heading or the button around them, not the substance. When unsure, leave it and list it under "Left for a decision".
- What the user must know before something that cannot be undone or costs money (one short sentence stays).
- Story, chapter, quiz, clue and character texts of the games, user content, place names, prices, dates, sample data that only DEBUG builds show.
- The permission texts in Info.plist.
- VoiceOver labels and hints: they are not visible. Keep them; if a visible caption goes away and it carried information, move it into the accessibility hint.
- Accessibility identifiers, keys, analytics names, protocol and type names, layout, colours, behaviour. This is a text task: a view may only lose a text element (with its spacing), never a control.

## How to work
- `git fetch origin ui/batch-1222-b14 proto/studio-1221 ui/preview-1220`, then branch from `origin/ui/batch-1222-b14` with the branch name given below. That batch branch holds everything that is about to land; do not edit it itself.
- Native texts live in Swift as `CheinCopy(zh:en:)`, `zh: "…", en: "…"`, `.localized("key")` with `*.xcstrings`, and in `CheinUI/Sources/*/Resources`. Always change Chinese and English together; both must follow the rules. English in sentence case, plain product English ("Invite", not "Invite a friend to join your team now").
- Go through every screen of your area, not only the examples. Read the view around each string first: a string can be a title, a caption or a VoiceOver label.
- Tests that check a changed text are updated with it. Run the text checks that work on Linux: `python3 Tests/ContractChecks/check_english_copy.py`, `check_native_rules.py --baseline`, `check_default_styling.py --baseline`, and the `test_*.py` files that mention a string you changed. Fix what you broke; do not loosen a baseline.
- Commit in small steps. EVERY commit message ends with `[skip ci]` in the subject, and has the trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Push early. No macOS workflow, no label `ci-mac`, no change to `project.pbxproj`, no build.
- Open one DRAFT pull request into `ui/preview-1220`, title starts with `[WIP]`, first line: "Merge after batch 14". Body: what was done, what was not compiled or run, and the full list as a table **Before (zh / en) → After (zh / en) or "removed" · file · reason (rule number)**, grouped by page. Then "Kept because the approved prototype shows it" (short list) and "Left for a decision". End the body with `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
- No personal data, no secrets, no private addresses in the repo or the PR. Do not write "owner review" for anything; the owner has not seen your list.
- When finished, stop. Answer comments on your PR on the same branch.

## Your area: discover, checkout, passes, orders, topics
Branch `ui/copy-shop-topics-1222`. Files: `CheinUI/Sources/L02Discover`, `L11Checkout`, `L12Passes`, `L13Orders`, `L17Topics`.
- Not yours: files whose name starts with `U3` (lane ui-3 has its own sweep, #811), the pages of clubs, publishing and collectibles (lane ui-2), anything outside the five folders.
- Texts of topics, stories, events and shops are content, not interface: leave them.
- Money: prices, discounts, what a pass or ticket includes, validity, renewal, refund rules and deadlines, invoice conditions, "no refund after …", what happens when a payment is not confirmed: the substance stays. A long sentence may become shorter only if every condition and number in it stays. When unsure, leave it and list it.
- App Store rules: a purchase page keeps the price, the period, what is bought, and the links to terms and privacy.
- Several files of these folders are open in other pull requests. Change only the string itself, not the lines around it.
- Leave `CheinCopy` texts that a UI test or a Maestro flow (`e2e/maestro`) looks for unless you change the flow in the same commit.
