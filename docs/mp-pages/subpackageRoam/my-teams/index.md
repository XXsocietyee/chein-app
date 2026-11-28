# subpackageRoam/my-teams/index

Title: 我的队伍

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 地图按钮放进 cy-nav-bar 的 actions 槽:组件按微信胶囊左缘定位,不会被胶囊盖住
- R11 p1 F-5:四格全是 0 时不摆一排 0,下面的空态已经说了「还没有队伍」
- PG-004:登录门只包「我的」;附近招募对游客放行,申请加入时再登录
- 本场招募(原型 B T-31):带场次进来时读本场队伍,满员不列出

## Actions
- `openJoinCode`
- `openMap`
- `switchTab`
- `retryReload`
- `openRow`
- `onRowAction`: says 撤回申请？ / 撤回后可以重新申请。
- `loadOpen`: calls /api/team/nearby
- `openLobbyTeam`: says 申请加入这支队伍？ / 队长同意后会通知你。
- `openNearbyTeam`

## State branches
- not guest  and  not (stats[0].v === 0  and  stats[1].v === 0  and  stats[2].v === 0  and  stats[3].v === 0)
- tab === 'mine'  and  guest
- loading  and  not groups.length
- pending[item.teamId].text
- item.action
- commandReject  and  commandReject.teamId == item.teamId
- lobby  and  (tab === 'open'  or  (not guest  and  not loading  and  not groups.length  and  not mineError))
- lobby.scope
- openLoading
- not openLoading  and  not openError  and  openLoaded  and  not openRows.length
- tab === 'mine'

## List fields
- `k`, `name`, `badge`, `avatars`, `sub`, `tone`, `members`, `action`, `go`

## Visible copy
- 我的队伍
- 登录后查看
- 加入码
- 地图
- 我的
- 队伍获取失败 · 轻点重试
- · 申请数没读到
- 还没有队伍
- 去地图找队伍
- 正在加载…
- 加载失败 · 轻点重试
- 本场暂无招募中的队伍
- 附近在招募
- 正在找附近的队伍…
- 在地图上看
- 附近暂时没有在招募的队伍

## Navigation
- (none)

## API
- /api/team/my
- /api/team/my-applications
- /api/team/applications
- /api/team/nearby
- /api/orient/team/lobby
