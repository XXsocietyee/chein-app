# My past runs of a theme (topic-records, topic-record)
Drawing: `topic-records.html`. Two new ids: `topic-records` (param `id` = theme) and `topic-record` (param `session`). Entry: one row 我走过 3 次 on the theme page
(`topic-detail`; list it under Shared entries, only shown when there is at least one run).
**Idea:** each run is named by the ending you reached.
- Server, live: `GET /api/play/theme/history?topicId&beforeSessionId&limit`, `GET /api/play/theme/card?sessionId`, `POST /api/play/theme/replay {sessionId}`. Models exist:
  `Core/TopicThemeRecords.swift`, `Core/PlayThemeRecords.swift`; the retired screen `App/TopicThemeRecordsView.swift` shows every field. Add no field.
- List: theme picture fading into black, theme name, 走过 3 次. Unfinished run first as the one white card (scene · 还没走完, 接着走, play button). Finished runs: scene and
  date, ending title large, one or two lines of summary. No title from the server: 走完了. More runs load on scroll.
- One run: ending title largest, summary, up to three numbers (`values`), then what exists of 道具, 勋章, 尾声, 展品, then 找到过的结局 with a tick; the one of this run is
  marked 这一次. Never say how many endings are left (spoiler). `showsDiscoveredEndings` false: no list.
- 再走一次: confirmation that the old record stays, then the server's replay and into the game. Share button: `send-to-chat` with the theme, without the ending.
**States:** normal, only unfinished, empty (还没有走过 + 去看看这个主题), loading, error + 重试, signed out, offline (last loaded list), record: loading, error, replay failed.
**Motion:** tap grows the card into the record page (zoom transition). Reduce Motion: fade.
