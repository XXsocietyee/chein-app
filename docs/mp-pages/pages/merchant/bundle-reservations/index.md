# pages/merchant/bundle-reservations/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `markNoShow`: calls /api/free-explore/bundle/merchant/reservation/{id}/no-show; says 记为未到店？

## State branches
- pageState === 'loading'
- item.canNoShow

## List fields
- `timeText`, `statusText`, `status`, `canNoShow`, `id`

## Visible copy
- 套票预约
- 预约加载失败
- 当前身份不能查看套票预约
- 近期没有套票预约
- 记未到店

## Navigation
- reLaunch /pages/merchant/index/index

## API
- /api/merchant/access/me
- /api/free-explore/bundle/merchant/reservations
- /api/free-explore/bundle/merchant/reservation/{id}/no-show
