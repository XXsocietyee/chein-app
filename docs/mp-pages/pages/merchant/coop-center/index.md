# pages/merchant/coop-center/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 稿 234:276:tab 左对齐(官方活动 / 广场),同一行右侧铃铛进协作邀请(收到的 / 我发出的)
- 广场 = 原「可承接」:★ 商家在这里做的是「要不要接这一站」,卡面给 模式/余席/档期/地点/结算方式/招商截止
- CU-M-85:id 供参谋页带 ?topicId= 进来时定位;focus 只标命中那一条。
- 第二轮(owner 参考图):文字全部写在图上,底部黑色渐变托字,不要白色信息栏

## Actions
- `goInbox`: opens navigateTo /subpackageB/pages/im/list/index
- `loadMoreRoutes`: calls /api/merchant/recruit-routes
- `openTopic`: opens navigateTo /pages/topic/merchantinfo/merchantinfo
- `openEvent`: opens navigateTo /pages/activity/official-detail/index

## State branches
- activeTab === 'plaza'
- routesLoading  and  not routes.length
- routesLoading  and  routes.length
- item.cover  and  not item._coverFailed
- item.modeText
- item.seatText
- item.slotText
- item.dateText  or  item.cityText
- item.stationText
- item.stationText  and  item.deadlineShort
- item.deadlineShort
- routeScopeText
- not routes.length
- eventsLoading  and  not events.length
- eventsLoading  and  events.length
- item.recruitmentGapLabel
- item.recruitmentGapText
- not events.length

## List fields
- `id`, `title`, `cover`, `modeText`, `seatTone`, `seatText`, `slotText`, `dateText`, `stationText`, `deadlineShort`, `recruitmentGapLabel`, `recruitmentGapText`

## Visible copy
- 路线加载失败
- 还没有开放的路线
- 官方活动加载失败
- 还没有官方活动
- 合作中心
- 正在刷新开放承接路线…
- 看详情
- 正在刷新官方活动…
- 查看活动

## Navigation
- reLaunch /pages/merchant/marketing/index
- navigateTo /subpackageB/pages/im/list/index
- navigateTo /pages/topic/merchantinfo/merchantinfo
- navigateTo /pages/activity/official-detail/index

## API
- /api/merchant/marketing-home
- /api/merchant/recruit-routes
- /api/official/events
