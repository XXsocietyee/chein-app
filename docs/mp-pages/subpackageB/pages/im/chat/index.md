# subpackageB/pages/im/chat/index

Title: 聊天

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- M-01(owner 2026-10-27 m676):商家的系统通知把「系统通知」放进导航栏标题,去掉「更多」。
- 顶栏下方 hero 区:只留会话名,不再重复放头像(头像已在每条消息气泡旁展示)。
- 消息流
- 四态分流:加载中 / 坏链接 / 失败 / 真的没消息。原来只有最后一条,前三种全被说成「还没有消息」。
- 位置卡(用户可发)
- 路线卡 / 报名卡(同构:都是 {cardType,topicId},都现拉、永远最新)
- 降级态:拉不到(下架/私密/网络失败都可能)。只认 === null,文案一律泛称「暂不可用」,不能与「加载中」混为一谈
- 自己(右,反色实底)。对齐 Airbnb:自己一侧不放头像;时间贴在气泡正上方、右对齐
- 对方(左,浅灰底)。名字·时间贴气泡正上方一行,用会话对方名 name
- M-01 补:只读会话(系统通知)底部只留输入栏那一行说明,不再叠一行同义的禁用提示。
- BL-87 审核记录回读(GET /api/audit/{taskId}/detail):只读,沿用本半屏的文字行写法
- 路线选择器:复用 /api/topic/list,零新端点
- 危险动作三段式确认(文案在 utils/danger-actions.js)

## Actions
- `onMore`
- `openReportMine`: calls /api/v1/community/notifications/{id}/read; opens navigateTo /subpackageMember/report-mine/index
- `loadMore`: calls /api/im/messages
- `onLocationTap`
- `onRouteTap`: opens navigateTo /subpackageMember/signup/index, navigateTo /pages/topic/index/index
- `onCardTap`
- `onCardBtn`
- `onResend`
- `onPlus`
- `onSend`
- `onRoutePick`

## State branches
- not sysNotice
- type == 2  and  reportEntry
- reportUnread
- loadMoreError
- loadState === 'loading'
- sysNotice  and  item.msgType not = 3  and  not item.activityNotice
- item.msgType == 2
- item.timeDivider  and  (item.msgType == 3  or  item.activityNotice)  and  not sysNotice
- item.msgType == 3  and  (item.card.cardType === 'location'  or  item.card.cardType === 'route'  or  item.card.cardType === 'signup')
- item.senderId not = myId
- item.card.cardType === 'location'
- item.card.address
- item.card.cardType === 'signup'
- topicCache[item.card.topicId]
- topicCache[item.card.topicId].imgUrl
- sysNotice
- item.card.meta
- item.systemRecord
- item.currentOriginalUrl
- item.timeDivider
- item.msgType==2
- item.sending
- item.failed
- item.displayName  or  item.timeDivider
- item.msgType == 3  and  item.senderId == myId  and  (item.sending  or  item.failed)
- type not = 2
- disabled  or  (loadState not == 'ready'  and  sendBlockedMap[loadState])
- not readOnly
- not disabled
- reviewResult

## List fields
- `noticeTime`, `content`, `displayContent`, `timeDivider`, `cardTarget`, `id`, `systemRecord`, `currentOriginalUrl`, `genericButtons`, `sending`, `failed`, `displayName`, `time`, `label`, `name`

## Visible copy
- {{sysNotice ? '城瘾小助手' : ''}}
- 更早消息没有加载
- 这个组局已结束
- {{loadErrorText || '这个会话无法打开'}}
- 消息加载失败
- 还没有消息
- 生成时记录
- 审核记录没有加载
- 选择路线
- 路线没有加载
- 没有找到路线
- 发送
- 更多
- 举报对方
- 我的举报
- 正在加载更早消息
- 加载更早消息
- 城瘾小助手
- 导航过去
- 报名成功
- 查看生成时记录
- 查看当前原单
- 查看详情
- 当前审核记录
- 正在读取当前审核记录…

## Navigation
- navigateTo /subpackageMember/report-mine/index
- redirectTo /subpackageB/pages/im/list/index
- navigateTo /subpackageMember/signup/index
- navigateTo /pages/topic/index/index

## API
- /api/v1/community/notifications
- /api/v1/community/notifications/{id}/read
- /api/im/conversations
- /api/im/messages
- /api/topic/info-to-user
- /api/im/send
- /api/im/send-receipt
- /api/topic/list
- /api/im/read
- /api/im/report
- /api/im/unblock
- /api/im/delete
- /api/im/block
- /api/official/broadcast/{id}/click
