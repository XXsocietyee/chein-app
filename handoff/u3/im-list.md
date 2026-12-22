# 消息 (im-list) — messages, with notifications beside them
Old: `proto/pages/channel/im-list.js`, `zz-messages.js`; `notifications` in `proto/pages/home-search/social.js`. Native: `L06Messages/IMListView.swift`, `IMListRow.swift`, `IMRequests.swift` (Entry).
**Idea:** people first, then the list. Up to three pinned chats sit on top as 82 pt circles; a new message pops out of the avatar as a small bubble.
- Two large titles side by side, 消息 and 通知, each with its unread count; the inactive one is #48484a. Tap or swipe sideways; titles cross-fade, content slides 1:1 with the finger.
- One flat list by time (no groups). Row: 50 pt picture, name, last message, time, count. Muted chats have a grey count. A finished team chat reads 队伍已结束，聊天只读.
- First row 私信请求 only when there are requests: tray icon, names, grey count. Opens `im-requests`.
- Swipe left: 标已读, 静音, 删除 (red). Long press: 置顶 / 取消置顶, 静音, 删除. Pins are stored on the device; the fourth pin asks which to replace.
- Bottom: search field and a round 写消息 button that opens the `im-new` sheet. Native: `.searchable` in the bottom toolbar and a toolbar button.
- 通知: groups 今天 / 这周 / 更早; one line of text, one grey line, and at most one button (加入, 路线, 回关) or one picture. Buttons act in place and turn into 已加入 / 已回关. Keep every notification type the old page has.
- Drop 收件箱 / 发件箱. Merchant invitations (合作邀请) become rows in 通知; the detail sheet stays.
**Motion:** bubble pop .6 s spring (response .4, damping .7) once per new message; row swipe follows the finger; badge change = number roll. **Haptic:** light when a swipe passes the full-swipe point.
**States:** all of im-list's plus 通知: normal, empty, loading, error. **Accessibility:** a pinned circle reads name, unread count and last message.
**Links:** the pen opens `im-new`, the first row opens `im-requests` (both are built by another agent; link to the ids). The id `notifications` opens 消息 with 通知 selected.
