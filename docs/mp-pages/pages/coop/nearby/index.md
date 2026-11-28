# pages/coop/nearby/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- bbb 标准:骨架屏代替"正在查找…"文字
- aaa 标准:未定位/空态统一垂直居中 + 放大文字图片(cy-error 原生 fill 变体,不再自己包一层)

## Actions
- `retry`
- `callMerchant`

## State branches
- actionReceipt
- actionError
- pageState === 'loading'
- refreshing
- refreshErrorText
- merchants.length
- item.name
- not item.memberId  and  item.canCall

## List fields
- `name`, `memberId`, `latitude`, `longitude`, `capacity`, `chargeType`, `coopOpen`, `phone`

## Visible copy
- 选择补位操作
- {{pageTitle || '附近商家'}}
- 操作未完成
- 附近暂无商家
- 登录后查看
- 当前无法查看附近商家
- 附近商家加载失败
- 附近商家暂不可用
- 正在刷新附近商家…
- 重试
- 电话联系

## Navigation
- reLaunch /pages/merchant/index/index

## API
- /api/merchant/nearby
- /api/merchant/chapter-application/invitable
- /api/merchant/chapter-application/invite
