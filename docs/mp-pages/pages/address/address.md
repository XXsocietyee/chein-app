# pages/address/address

Title: 参与人信息

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- A46 基准：显式 nav 等高占位后紧接标题，不再由各页混用 safeTop 推算。
- 危险动作三段式确认:文案来自 utils/danger-actions.js,页面只给 key

## Actions
- `selectAddress`
- `goEditAddress`
- `deleteAddress`
- `goAddAddress`

## State branches
- loadState === 'loading'
- refreshing
- loadState === 'ready'  and  list.length
- item.isDefault == 1
- loadState === 'ready'  and  not list.length
- loadState === 'error'
- loadState === 'ready'

## List fields
- `fullName`, `mobilePhone`, `id`

## Visible copy
- 参与人信息
- 还没有参与人信息
- 正在更新参与人信息…
- 默认
- 编辑
- 新增参与人信息

## Navigation
- switchTab /pages/member/index/index

## API
- /api/user/address/list
- /api/user/address/delete
