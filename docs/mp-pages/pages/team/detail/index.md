# pages/team/detail/index

Title: 队伍详情

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 危险动作三段式确认:文案来自 utils/danger-actions.js,页面只给 key
- l-misc 队伍小程序码:码图白底方块(扫码要白底);微信不可用时只给加入码

## Actions
- `queryCommand`
- `retryCommand`
- `cancelCommand`
- `openInvite`
- `openInviteQr`
- `goJoin`: opens navigateTo /pages/team/join/index
- `onJoinModeChange`
- `rejectApplicant`
- `approveApplicant`
- `kick`
- `quit`
- `disband`
- `openReport`
- `copyJoinCode`

## State branches
- recoveryShown
- commandRecovery.state === 'UNKNOWN'
- loading  and  not team
- refreshing  and  team
- team
- not (leader  and  team.status == 0)
- members.length  or  openSeats.length  or  seatChips.length  or  inviteText
- members.length  or  openSeats.length
- item.role == 1
- seatChips.length  or  inviteText
- inviteText
- team.status == 0
- joined
- not joined
- leader  and  team.status == 0
- commandReject.action === 'join-mode'
- applicantsState
- applicantsState === 'loading'
- not applicants.length
- item.messageText
- commandReject.action === 'handle'
- not members.length
- leader  and  item.role not = 1
- commandReject.action === 'kick'
- boardState === 'loading'  or  boardState === 'error'  or  boardState === 'login'  or  boardState === 'ready'
- boardState === 'loading'
- boardState === 'error'  or  boardState === 'login'
- boardState === 'ready'  and  board
- not board.tasks.length
- rankingState === 'loading'

## List fields
- `label`, `value`, `name`, `sub`, `messageText`, `memberId`, `cells`, `rank`, `title`, `teamDoneCount`

## Visible copy
- 队伍详情
- 入队申请没读到
- 还没有队员
- {{boardState === 'login' ? boardMessage : '队伍进度加载失败'}}
- 暂无节点
- 队伍排名加载失败
- 暂无队伍排名
- 队伍二维码
- 查询原请求
- 按原输入重试
- 终止尚未执行的请求
- 终止只针对未执行的原请求；已经提交的业务不会撤销。
- 正在确认队伍状态…
- 当前成员
- 场次开始
- 队长
- 邀请队友
- 二维码
- 加入队伍
- 公开招募
- 暂无申请
- 拒绝
- 同意
- 队伍成员
- 移出
- 队伍进度
- 全队
- 本场队伍排名
- 解散队伍
- 举报队伍
- 正在加载…
- 加入码
- 复制

## Navigation
- redirectTo /subpackageRoam/my-teams/index
- switchTab /pages/talent/list/index
- navigateTo /pages/team/join/index

## API
- /api/team/info
- /api/orient/team/detail
- /api/team/applications
- /api/orient/team/ranking
- /api/team/quit
- /api/team/kick
- /api/team/disband
