# subpackageTools/monthly-recap/index

Title: 月度回顾

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- R11 p1 F-5:三项全是 0 时不摆大号 0,下面「这一类本月没有记录」已经说了
- 单系列周柱:细柱 + 顶部圆角,最高一根标数,其余点按显示;一个系列不画图例

## Actions
- `prevMonth`
- `nextMonth`
- `onRetry`
- `pickKind`
- `pickWeek`
- `next`

## State branches
- status === 'error'  or  status === 'conflict'  or  status === 'no-permission'
- busy  and  not counts
- counts  and  (counts.routes  or  counts.places  or  counts.stamps)
- weeks.length
- items.length
- hasMore  and  not busy

## List fields
- `label`, `height`, `title`, `dateText`

## Visible copy
- 月度回顾
- 重试
- 正在读取当月记录…
- 次路线完成
- 首次地点
- 城市签
- 这一类本月没有记录
- 读取下一页

## Navigation
- (none)

## API
- (none)
