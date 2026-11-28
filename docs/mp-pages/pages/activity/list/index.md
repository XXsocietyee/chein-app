# pages/activity/list/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `goMine`: opens navigateTo /pages/activity/official-mine/index
- `goInbox`: opens navigateTo /pages/activity/official-inbox/index
- `openDetail`: opens navigateTo /pages/activity/official-detail/index

## State branches
- tab not == 3
- canPublish  or  events.length  or  (not loading  and  not curError)
- canPublish
- not loading  and  not curError
- tab === 3  and  mineAuthRequired
- loading  and  events.length>0
- events.length>0
- not item._coverStyle
- item.subtitle
- item._gapLabel
- item._gapText
- item.city
- item._pct>=0

## List fields
- `id`, `title`, `_coverStyle`, `_statusVariant`, `_statusText`, `subtitle`, `_gapLabel`, `_gapText`, `_timeText`, `city`

## Visible copy
- 官方活动
- 登录后查看我的活动
- 当前身份不能查看这些活动
- 活动列表没能打开
- 我发布的
- 邀约
- 正在更新活动列表…

## Navigation
- reLaunch /pages/index/index
- navigateTo /pages/activity/official-detail/index
- navigateTo /pages/activity/official-mine/index
- navigateTo /pages/activity/official-inbox/index

## API
- /api/official/can-publish
- /api/official/events
- /api/official/my-events
