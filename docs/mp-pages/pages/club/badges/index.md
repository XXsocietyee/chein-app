# pages/club/badges/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `openCreate`
- `openGrant`
- `submitCreate`: calls /api/club/badge/create
- `pickMember`

## State branches
- state === 'loading'
- refreshing
- refreshError
- isOwner
- state === 'empty'
- state === 'ready'
- item.iconUrl
- item.badgeDesc
- createError  and  createUnknown
- grantBadge
- membersState === 'loading'
- item.isOwner

## List fields
- `iconUrl`, `badgeName`, `badgeDesc`, `badgeCode`, `memberId`, `nickname`, `isOwner`

## Visible copy
- 俱乐部勋章
- 勋章列表没加载成功
- 列表没刷新成功
- 还没有俱乐部勋章
- 创建勋章
- 创建结果未确认
- 勋章没有创建
- 颁给谁？
- 成员名单没加载成功
- 暂无成员
- 正在确认勋章列表…
- 颁发
- 创建
- 主理人

## Navigation
- switchTab /pages/talent/list/index

## API
- /api/club/detail
- /api/club/badge/list
- /api/club/badge/create
- /api/club/members
- /api/club/badge/grant
