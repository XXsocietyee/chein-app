# pages/club/enroll/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 加载中
- 业务失败 / 网络失败:都不能落入空态
- 空态
- 团列表
- 展开:各票种报名人数 + 报名者名单
- C-13:每场票款,与库逐分对账;只有主理人收得到金额。
- 报名者名单

## Actions
- `toggleTeam`
- `goCheckinDetail`: opens navigateTo /pages/club/checkin-detail/index

## State branches
- permissionState === 'loading'
- refreshing
- staleError
- teamsState === 'loading'
- team._open
- team._detailState === 'loading'
- team.summary
- team.summary.signupDeadlineText
- team.sessionMoney.length
- m.cancelled
- team.tickets.length === 0
- not tk.hideEmpty
- tk.totalInventory
- tk.regs.length > 0

## List fields
- (none)

## Visible copy
- 报名名册
- 暂时无法确认查看权限
- 网络连接失败
- 报名名册暂未更新
- 报名名册加载失败
- 还没有城市定向团
- 报名详情加载失败
- 该团暂无票种
- 还没有人报名
- 正在更新报名名册…
- 已取消
- 人

## Navigation
- redirectTo /pages/club/detail/index
- switchTab /pages/talent/list/index
- navigateTo /pages/club/checkin-detail/index

## API
- /api/club/my
- /api/club/detail
- /api/club/topics
- /api/club/topic-registrations
