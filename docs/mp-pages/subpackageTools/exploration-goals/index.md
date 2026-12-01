# subpackageTools/exploration-goals/index

Title: 探索目标

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 选中的目标
- 新目标
- 创建失败(多为日期/数值校验)留在表单里:改完再点创建即可,不给「重试」以免原样重发
- V3-28(2026-11-09 业主「空态的状态我们不是这样的」):换成标准两层插画空态

## Actions
- `loadList`
- `retryOriginal`
- `closeDetail`
- `cancelGoal`: says 取消这个目标？ / 取消后不再统计进度，也不能恢复。此操作不可撤销。
- `pickMetric`
- `stepTarget`
- `pickPeriod`
- `dismissError`
- `create`
- `toggleCreate`
- `openRecord`
- `nextPage`

## State branches
- error  and  not creating
- not guest
- pending
- detail  and  detail.target
- detail.state === 'ACTIVE'  or  detail.state === 'SCHEDULED'
- creating
- error
- rows.length  or  0
- busy  and  not rows.length
- item.pct >= 0
- not busy  and  not rows.length  and  not error
- hasMore  and  not busy
- not creating

## List fields
- `label`, `id`, `target`, `metricText`, `progressText`, `unit`, `badge`, `stateText`, `startDate`, `endDateExclusive`

## Visible copy
- 探索目标
- 还没有探索目标
- 重试
- 以原操作重试
- 收起
- 取消此目标
- 时间段
- 开始
- 结束（不含）
- 知道了
- 创建目标
- 先不定
- 我的目标
- 正在读取…
- 读取更多

## Navigation
- (none)

## API
- (none)
