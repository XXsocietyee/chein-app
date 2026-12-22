# 一对一聊天 (im-chat) to the mini-program layout + three additions to the chat code
**You continue the existing channel-chat branches and draft PRs.** The group chat (`channel-chat`) keeps its new design as it is.
## 1. im-chat
Drawing: third phone of `im-list.html`. The mini-program has this page; the layout goes back to it, inside the same code:
- Top bar: back · 更多 on the right (opens the menu: 免打扰, 查找聊天记录 (switch), 举报, 拉黑). The person's name is centred on its own line under the bar.
- Their messages: 32 pt picture at the top left of every message, name · time above the bubble, bubble corners 4 / 14 / 14 / 14. Mine: white, time above
  on the right, no picture, corners 14 / 4 / 14 / 14. Failed: red retry sign next to the bubble.
- Cards: theme card (picture 16:9, name, km · points, 报名成功 strip on a sign-up card), place card with 导航过去.
- Input: round + outside the field on the left (图片 / 位置 / 路线), field with the send arrow inside.
- States: loading, empty (还没有消息), missing link, conversation closed (这个组局已结束), denied, error + 重试, blocked (不可回复), read-only system account
  (城瘾小助手不接收回复, no input), load earlier messages, waiting for a request to be accepted.
## 2. Poll (`poll.html`)
The form exists in your files. Change: 2 to 10 options (＋ 加一个选项 disappears at 10), question ≤ 200 and option ≤ 100 characters, and 什么时候截止:
不限 / 1 小时后 / 今晚 22:00 / 自己选 (system date picker; must be in the future; server field `deadlineAt`). Closed poll: the top option turns white, the
others grey, footer 已截止 · N 人投票, voting off. The creator's long-press menu has 结束投票 with a confirmation.
## 3. Pictures (third phone of `chat-photos.html`)
Four states of a picture message: sending (ring), 审核中，只有你能看到 (blurred, sender only; others see nothing yet), 这张没有通过审核 (sender), 图片已移除 (others).
Tap on a picture opens the viewer of `chat-photos` (another agent builds it: `P.sheets`/route id `chat-photos`, param `id`, `msg`); until it is merged keep yours.
## 4. New cards (second phone of `send-to-chat.html`)
Render `event` (picture, name, date · place) and `club` (picture, name, city · members) cards. Always load price and places left fresh, never print them on
the card. Unknown card type: one line 请更新后查看.
## 5. Jump to a search result
Opening a chat with a message id scrolls to it and flashes the bubble once (0.6 s; under Reduce Motion a 1 s outline).
## 6. Server rules for requests, edits and recalls (draft server PR, off by default)
Check `status` before the type: status 1 with empty text = recalled. Changes made by others arrive in `changes` of `/api/im/messages` (send `after_change_id=0` on first open, then
`nextChangeId`; ask again while `changesHasMore`), merge by id. Someone I cannot write to because of age looks exactly like a block, same words. A request I sent only ever shows 等待对方接受,
never that it was declined.
