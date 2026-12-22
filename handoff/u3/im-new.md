# 新消息 (im-new) — a sheet, not a page
Old: `im-new` in `proto/pages/channel/zz-social.js`. Native: `L06NewMessages` in `L06Messages/People.swift`.
**Idea:** start talking in one tap. People you talk to often come first.
- Large sheet over 消息: ✕ on the left, title 新消息, search field 搜索朋友或俱乐部成员 (not focused on open, so the people stay visible).
- 常聊: 64 pt pictures in a row, at most eight, by last chat. Then members by club or team: name and one grey line (昨天聊过, 11月加入).
- Tap a person = the sheet closes and the chat opens.
- While typing: 朋友 and club members first, then 其他人 with the button 发请求. No result: 没有找到「…」.
- 发请求 opens a one-text composer in the same sheet: up to 200 characters, no pictures or links, 发送请求. After sending, the chat opens in the waiting state of `im-requests` (second phone). Capability-gated; without it strangers are not listed.
- Drop 新建群聊 (groups come from clubs, topics and teams) and 扫码添加好友 as a row; the scan button can sit in the search field.
**Motion:** the system sheet; result rows fade in, 20 ms apart, at most six. **Haptic:** light on pick.
**States:** normal, searching, no-result, stranger, compose-request, sending, sent, empty (no friends yet: 找俱乐部), loading, error.
