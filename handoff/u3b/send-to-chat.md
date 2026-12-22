# Send to a chat (send-to-chat)
Drawing: `send-to-chat.html`, phone 1 (phone 2 shows the result in the chat and belongs to the chat agent). A sheet, id `send-to-chat`; it takes one item:
`{kind: theme | event | club | route | photo, id, title, line, picture}`.
**Idea:** the first thing every share button offers is a person.
- ✕ · 发给朋友 · search. The item as a picture card on top. Eight last chats (people and groups) as 62 pt pictures, four in a row; tap to pick, tap again to
  let go, at most nine. Search finds friends and groups; people who only accept requests are not listed.
- Below: the targets the mini-program's share sheet already has, same order: 微信好友, 朋友圈, 复制链接, 生成海报, then 更多 (system share). In native show
  only targets that really work on that phone; reuse `CheinShareTargets` in CheinDesign.
- One line of text (optional, ≤ 200) and one button: 发给阿柚 / 发给 2 个聊天 / 选一个聊天 (off). After sending the sheet closes and a short 已发送 appears with 打开聊天.
- Sending: one `/api/im/message/send` per chat with its own client id; theme = card `route`; event and club = card when the server accepts it, else
  text with the link. If one of several fails: stay open, keep the failed ones picked, 没有发给林野 · 重试.
- In the prototype replace the shared `share` sheet's content (`P.sheets.share`) from your own file so that every existing share button opens it, except
  the share sheets inside games and export pages. In native write the sheet plus one modifier other pages can call; list the pages under Shared entries.
- Signed out: only the lower row, no people. No chats yet: the lower row plus 搜索朋友.
**States:** normal, picked one, picked several, searching, no result, sending, part failed, signed out, no chats, offline.
**Motion:** the picture shrinks a little and a tick pops in; spring, interruptible. **Haptic:** selection on pick, success on sent.
