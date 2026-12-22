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
