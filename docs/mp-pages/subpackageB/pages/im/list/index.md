# subpackageB/pages/im/list/index

Title: 消息

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 刷新失败但保留上次的列表:提示放在页签下、所有行之上,不夹在会话行中间
- 合作邀请:收到的在收件箱、我发出的在发件箱,点进邀约详情处理。与会话是两套数据源,读不到只在这里局部报错。
- W2-04 收口:收件箱没有邀约时也留「协作邀请 · 邀约提醒」这一行 —— 空列表时最需要先开提醒
- 走查 v2 R03:卡上写邀请语(对方留言),没有留言才退回条款
- PG-018:原「回复/拒绝/接受合作」三钮无绑定,改为单个「去处理」进邀请详情(同卡片 openInvite)
- 骨架
- 错误
- PR10 F-W1-12:未登录(无会话 / 401)给登录引导,不与加载失败一起留白
- 空态
- 列表
- 左滑露出的操作
- 行内容(可滑)
- 危险动作三段式确认(文案在 utils/danger-actions.js)

## Actions
- `onInviteAlertChange`
- `openInvite`: opens navigateTo /pages/coop/invite-detail/index
- `onRowRead`: calls /api/im/read
- `onRowMute`: calls /api/im/mute
- `onRowDelete`
- `openChat`

## State branches
- canSettlePredict
- refreshing
- refreshError
- inviteError  and  not loginRequired
- isMerchantView  and  not loginRequired  and  (activeTab === 'in'  or  invitesOut.length)
- activeTab === 'in'
- activeTab === 'in' ? invitesIn.length : invitesOut.length
- item.topicImgUrl
- item.dateText
- item.targetText
- item.message
- activeTab === 'in'  and  item.status === 0
- loading
- isMerchantView  and  viewList.length  and  (activeTab === 'in' ? invitesIn.length : invitesOut.length)
- item.type==2
- item.type == 3
- item.muted == 1
- item.unread > 0

## List fields
- `inviteId`, `statusText`, `badgeTone`, `partnerName`, `topicImgUrl`, `dateText`, `targetText`, `topicAddressName`, `message`, `termsText`, `timeText`, `conversationId`, `type`, `previewText`

## Visible copy
- 消息
- 预测待答
- 登录后查看消息
- 加载失败
- {{activeTab === 'in' ? '还没有消息' : '还没有发出的邀请'}}
- 正在刷新消息
- 协作邀请
- 邀约提醒
- 去处理
- 标已读
- 删除
- 官方

## Navigation
- navigateTo /pages/coop/invite-detail/index
- navigateTo /pages/merchant/predict/index
- switchTab /pages/talent/list/index
- switchTab /pages/index/index

## API
- /api/im/conversations
- /api/coop/list
- /api/merchant/access/me
- /api/im/read
- /api/im/delete
- /api/im/mute
