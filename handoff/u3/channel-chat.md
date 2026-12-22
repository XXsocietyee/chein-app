# 群聊 (channel-chat)
Old: `proto/pages/channel/chat.js`, `_shared.js` (CH.msgsHtml, CH.composer, CH.bindChat). Native: `L06Messages/ChatView.swift`, `ChatParts.swift`.
**Idea:** as quiet as Telegram, but places, routes and polls are cards you can use.
- Top bar: back, glass pill with name and 23 人, group picture. Pill and picture both open `channel-info`.
- Under it one pinned message: title, who pinned it, and one action (路线). Tapping the text jumps to the original and flashes it once.
- Bubbles: mine white with black text on the right, others #1c1c1e on the left. Consecutive messages of one person: name on the first, picture on the last, 3 pt apart. Time inside the bubble. No role tags, no coloured names.
- Cards: place (grey map, name, address; tap = place page), route, photo, poll (one tap votes; bars slide to their share in .7 s and numbers fade in; tap another option to change). System messages are centred grey text.
- Sending state in the bubble: ring → check. Failed: red mark, tap to resend. Keep queued messages when offline.
- Long press: background blurs, the message stays, menu 回复 复制 置顶 | 举报 (others) or 回复 复制 置顶 编辑 | 撤回 (mine). 置顶 only for admins. Native: `.contextMenu` with a preview. 编辑, 撤回, 置顶 are capability-gated.
- ＋ opens the sheet 发送: 图片, 位置, 路线, 投票. Field 发消息…, @ opens the member list. No microphone.
- Read-only: the field is replaced by one line (只有管理员能发言 / 队伍已结束，聊天只读). Slow mode: the send button counts down.
**Motion:** new bubble rises 12 pt with a spring (.35, .8); keyboard and list move together; scroll position holds when older messages load. **Haptic:** light on send, medium when the menu opens, success on vote.
**States:** all states of the old page except `voice`, plus poll-voted, menu, slow.
**One person:** `im-chat` (same old file) gets the same bubbles, menu and field from your one file: no pinned message, no names, no pictures beside the bubbles; the pill shows the person and opens their profile.
