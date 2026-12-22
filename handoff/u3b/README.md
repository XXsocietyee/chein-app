# u3b · messages back to the mini-program layout + missing features (12-22)

Read `../u3/README.md` first: all its rules (look, words, states, motion, honest data, steps A and B, PR format) apply here too. Differences:
- Open a drawing as `../u3/kit-base.css` + `_kit.html` (the one in THIS folder) + `<page>.html`. Class prefixes in the drawings: `u3-`, `b-`.
- **Two kinds of page.** A page the mini-program has keeps the mini-program's layout; only what the note lists as new is added. A feature
  that nothing had before is built as drawn.
- **Server facts** (backend lead, 12-22). Live on master: conversations, messages, send, read, delete, mute, unread-total, start, block, report, polls.
  Draft server PR `im-dm-gate-group-extras`: requests, edit, recall, pin, search, slow mode. Push sender: being built. Anything not live sits
  behind one capability switch per feature, off outside DEBUG, and is hidden (not greyed out) when off.
- People may send three things in a chat today: text, picture, and two cards: `location` and `route` (route = a theme, by topicId).
  `event` and `club` cards are requested; until the server accepts them the app sends a text line with the link instead.
- Where `../u3/README.md` says the old view stays in place, that is still true: new files only, plus one line in `## Shared entries`.

## Added 12-22, 12:30 UTC (binding)
- **Never claim what the server did not say.** No 在线, 已读, 已送达, 正在输入 or 已定位 unless a field of the server's answer proves it. After sending there are three
  states only: sending, sent (no mark needed), failed with retry.
- **Retry keeps the message's own id** (same client id), so a message can never arrive twice. A timeout is "not confirmed", not "failed": read first, then offer retry.
- **Mute, block, hide from my list, leave are four different actions.** Hiding a chat says 只从你的列表里移除. A team's own chat has no 退出群聊: leaving is on `team-detail`.
- **Nothing from inside a game leaves the game:** no clues, answers, places or team-mates in a chat card, notification, share picture or log.
- **Base your branch on the current `ui/preview-1220` (9174e6044 or later).** It brings the CI rule that branches start no Mac runs. Never add the label `ci-mac`.
- **PR body:** start with a line `**Depends on:**` (PRs, server drafts, or "nothing to compile") and say what stays hidden in release until which data exists.
- **Prototype manifest:** do not commit `proto/manifest.js`; the lead rebuilds it once for all pages.
