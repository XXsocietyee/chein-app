# pages/club/event-ops/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 本场管理(Figma E1)
- 1121:后果写在确认弹窗里(下方 cy-modal content),行内不再重复一遍说明
- p3 F4:还没有可开场主题、也没有系列 ⇒ 只给空态与「发布主题」,不画用不了的排期表单
- 容量与候补(Figma E1)
- 第十二轮 k3(p3 N11):多票种主题沿用各票容量,不给这一栏,也不再写一行解释

## Actions
- `retryCancellationReadback`
- `cancelCurrentOccurrence`: says 取消本场活动
- `callRosterMember`
- `correctAttendance`
- `beginEditSeries`
- `toggleSeriesDates`: calls /api/club/event-ops/series/occurrences
- `cancelSeriesEdit`
- `chooseRecurrence`
- `removeCustomDate`
- `addCustomDate`
- `submitSeries`: calls /api/club/event-ops/series/update-future, /api/club/event-ops/series/create

## State branches
- state === 'loading'
- canManage  and  activityId
- not canCheckin
- cancellationState === 'loading'  or  cancellationState === 'submitting'
- cancellationReason
- cancellationSummary
- cancellationState === 'readback-error'
- canCheckin
- correctionWindowText
- rosterState === 'loading'
- activeRoster.length === 0
- rosterTab === 'waitlist'
- item.phone
- rosterTab not == 'waitlist'
- canManage
- topicsLoaded  and  topics.length === 0  and  seriesState === 'empty'
- seriesState === 'loading'
- expandedSeriesId === item.id
- occurrenceState === 'loading'
- canManage  and  not (topicsLoaded  and  topics.length === 0  and  seriesState === 'empty')
- editingSeriesId
- topics.length === 0
- topics[topicIndex].factsText
- topics[topicIndex].paymentNotice
- seriesWindowWarning
- recurrenceType not == 'CUSTOM_DATES'
- recurrenceType === 'WEEKLY'
- recurrenceType === 'CUSTOM_DATES'
- not editingSeriesId
- leadLoadWarning

## List fields
- `phone`, `memberId`, `correctionVersion`, `id`, `titleText`, `recurrenceLabel`, `value`, `label`

## Visible copy
- 活动运营
- 当前身份不能运营活动
- 网络连接失败
- 活动运营暂时不可用
- 本场取消未完成
- 名册加载失败
- 这一段暂时没有成员
- 暂无可开场的主题
- 系列列表加载失败
- 还没有系列场次
- 确认取消本场？
- 会下架本场、处理退款并终止候补。已核销的部分不退。
- 本场管理
- 本场名册
- 仅核销权限可见
- 主持小费
- 暂不可开通
- 取消本场
- 本场已取消
- 刷新
- 重试取消本场
- 日期清单
- 日期清单（含已过去与已取消的场次）
- 暂无场次
- 添加日期
- 编辑中
- 退出编辑
- 主题
- 已锁定
- 重复方式
- 首次日期
- 场次数
- 移除
- 集合时刻
- 集合前 24 小时停止退款
- 默认负责人
- 容量与候补
- 容量（可选）
- 满员后开启候补
- 候补认领时长

## Navigation
- switchTab /pages/talent/list/index
- navigateTo /pages/publish/fabu/index

## API
- /api/club/access/me
- /api/club/event-ops/topics
- /api/club/members
- /api/club/event-ops/series/list
- /api/club/event-ops/series/occurrences
- /api/club/event-ops/series/detail
- /api/club/event-ops/series/update-future
- /api/club/event-ops/series/create
- /api/club/event-ops/occurrence/status
- /api/club/event-ops/cancel
- /api/club/event-ops/roster
- /api/club/event-ops/attendance/correct
