# pages/merchant/aftercare/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 2026-11-02 X-5:分段只挂一份、放在状态链外:切分段时只有列表区换成骨架,分段不消失不重建
- 列表接口不支持关键词:只在已加载的数据里筛;没有其他真实可筛维度,所以不放「筛选」按钮。
- 筛完可能只剩几行,滚不到底触发不了 scrolltolower,给一个显式入口
- 合计只在这一组确实加载全了才给:搜索中不给,还有下一页时最后一组可能被截断也不给

## Actions
- `loadMore`
- `openDetail`

## State branches
- pageState === 'empty'  or  pageState === 'ready'  or  (pageState === 'loading'  and  listShell)
- pageState === 'loading'
- keyword  and  hasMore
- group.totalText  and  not keyword  and  not (hasMore  and  index === groups.length - 1)
- item.timeText
- item.takeoverText
- item.activityTitleText
- keyword  and  not groups.length
- loadingMore

## List fields
- `recordType`, `manualCaseId`, `refundId`, `titleText`, `statusText`, `refundAmountText`, `timeText`, `statusTone`, `takeoverText`, `activityTitleText`

## Visible copy
- 退款售后
- 售后列表加载失败
- 当前身份不能查看退款售后
- 没有找到
- 正在加载更多…
- 已经到底了

## Navigation
- reLaunch /pages/merchant/index/index
- navigateTo /pages/merchant/aftercare/detail/index

## API
- /api/merchant/access/me
