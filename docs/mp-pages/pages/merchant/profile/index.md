# pages/merchant/profile/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 冷启动进来的没有上一页,只给「返回」等于把人困死;所以回首页恒在,返回按栈深出。

## Actions
- `goHome`: opens switchTab /pages/index/index
- `goBack`: opens navigateBack

## State branches
- state === 'loading'  or  state === 'redirecting'
- state === 'network-error'
- canBack

## List fields
- (none)

## Visible copy
- 商家主页
- 资料加载失败
- 商家不存在或未开放
- 回首页
- 返回上一页

## Navigation
- switchTab /pages/index/index

## API
- /api/merchant/public-home
