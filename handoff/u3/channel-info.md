# 频道信息 (channel-info), with 管理 for admins
Old: `proto/pages/channel/channel-admin.js`; settings from `dc-channel-settings`. Native: `ChannelInfoView` in `L06Messages/ChannelAdmin.swift`.
**Idea:** the group is these people. Group picture in the middle, up to ten members float around it; whoever talked most recently is larger.
- Positions are fixed slots (see the drawing) so nothing overlaps; sizes 30 to 66 pt. Tap a person = profile. Fewer than ten members: fill the inner slots first.
- Name, then 23 人 · club name (tap = club page). Four actions: 静音, 搜索, 置顶, 成员. 成员 opens the full list with search; long press on a person for admins: 设为管理员, 移出.
- Cards: 公告 (hidden when empty), 照片 (count, strip), then 举报 and 退出群聊 in red. Leaving uses a system alert that names the group; the owner sees 解散群聊 in 管理 instead, with an alert.
- Top right: share. Admins also get 管理, a pushed page: 慢速模式 slider with five stops (关, 10 秒, 30 秒, 1 分, 5 分; the sentence above changes: 每人每 30 秒发一条 / 大家可以随时发), 只有管理员能发言, 加入需要同意, 加入申请 (count), 名称, 公告, 管理员.
- Drop: 我在本频道的昵称, 清空聊天记录, 频道颜色. 静音 replaces the separate notification card; its menu offers 全部, 只在 @ 我时, 关闭.
**Motion:** members drift ±6 pt over 6 to 8.5 s, out of phase; still with Reduce Motion or Low Power Mode; on open they spread out from the picture (.6 s spring, 30 ms apart). **Haptic:** selection at each slider stop.
**States:** normal, owner, loading, error, no-permission, signed-out, plus manage and small-group (3 people).
**Accessibility:** the cluster is one element 成员，23 人 with a custom action per person; at AX sizes it becomes a row of pictures.
