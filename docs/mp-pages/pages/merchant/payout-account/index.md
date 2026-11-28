# pages/merchant/payout-account/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- PG-083:商户号不直接上屏,改为复制项

## Actions
- `copySubMchid`
- `copySignUrl`

## State branches
- pageState === 'loading'
- account.subMchid
- account.checkedText
- account.stateDesc
- account.signUrl

## List fields
- (none)

## Visible copy
- 收款账户
- 收款账户加载失败
- 当前身份不能查看收款账户
- 收款账户暂未开放
- 还没有开通收款账户
- 开通状态
- 商户号
- 复制
- 更新于

## Navigation
- reLaunch /pages/merchant/index/index

## API
- /api/merchant/access/me
- /api/merchant/payout-account
