# pages/club/group-code/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 返回钮在条件容器之外:出码态(cy-club-game-code-sheet)同样要有退出口,不能只有选场次态才有

## Actions
- `onSelectActivity`
- `goManage`: opens redirectTo /pages/talent/list/index

## State branches
- state === 'selecting'  or  state === 'empty'
- state === 'selecting'
- state === 'empty'

## List fields
- `id`, `name`

## Visible copy
- 选择场次
- 暂无可带队的场次
- 团核销码
- 缺少路线或场次信息
- 当前身份不能出码
- 活动核验团码
- 进入俱乐部管理

## Navigation
- redirectTo /pages/talent/list/index
- switchTab /pages/talent/list/index

## API
- /api/verify/groupcode/issue
- /api/topic/info-to-user
