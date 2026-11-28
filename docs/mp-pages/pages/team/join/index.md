# pages/team/join/index

Title: 加入队伍

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `queryCommand`
- `retryCommand`
- `cancelCommand`
- `submitCode`
- `goDetail`: opens redirectTo /pages/team/detail/index, navigateBack
- `goBuyTicket`: opens navigateTo /pages/activity/baoming/baoming
- `join`

## State branches
- recoveryShown
- commandRecovery.state === 'UNKNOWN'
- loading  and  not team
- refreshing  and  team
- codeEntry
- team
- joinedSeats.length  or  openSeats.length
- inviteText
- joinError
- joined

## List fields
- (none)

## Visible copy
- 加入队伍
- 查询原请求
- 按原输入重试
- 终止尚未执行的请求
- 终止只针对未执行的原请求；已经提交的业务不会撤销。
- 正在确认邀请状态…
- 下一步
- 当前成员
- 加入方式
- 查看队伍
- 去买这一场的票

## Navigation
- switchTab /pages/talent/list/index
- switchTab /pages/index/index
- navigateTo /pages/activity/baoming/baoming
- redirectTo /pages/team/detail/index

## API
- /api/team/info
