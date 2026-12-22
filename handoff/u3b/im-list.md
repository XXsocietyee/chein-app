# 消息 (im-list): back to the mini-program layout
The mini-program has this page, so the first version (big titles, three large pinned pictures, bottom search) was too much of a redesign. The owner's
rule: pages that exist in the mini-program get small improvements only. **You continue the existing branches and draft PRs; replace the first
version's layout, keep its data code, row actions and states that still fit.**
- Top bar: system back · centred inline title 消息 · write button (pen) on the right, opens the `im-new` sheet. No large title, no ⋯.
- Three equal tabs under it: 收件箱 / 发件箱 / 通知 (small unread number after 通知). System segmented control in native. 收件箱 and 发件箱 are the
  mini-program's; 通知 is new and holds what `notifications` showed (link old `notifications` route to this tab).
- 收件箱, top to bottom: 私信请求 row (only when there are requests; opens `im-requests`) → received co-operation invitations (hand icon, partner name,
  status label 待确认 / 已接受 / 已拒绝 / 已过期, time, 邀请你合作 · theme name) → conversations by last message.
- Conversation row: 56 pt picture, bold name, time on the right, one line of preview, unread number. 官方 label on official accounts, bell-off sign and
  grey number when muted. System account 城瘾小助手.
- Swipe left: 标已读 · 免打扰 (恢复提醒 when muted) · 删除 (confirmation, red). Nothing else.
- 发件箱: invitations I sent, same row, 你发出的邀请 · theme name.
- 通知 rows: person or icon, one sentence, time, one picture on the right; 回关 for a new follower. Grouped 今天 / 这周 / 更早.
- States, all from the mini-program: loading (6 skeleton rows), signed out (登录后查看消息 + 登录), error + 重试, error while old rows stay, empty inbox
  (还没有消息), empty sent (还没有发出的邀请), empty notifications (还没有通知), offline.
- Remove: pinned pictures, 置顶 action, the bottom search field, the 频道 redirect stays lifted.
**Motion:** tab content fades 8 pt up; rows as the system list. **Haptic:** light on tab change.
