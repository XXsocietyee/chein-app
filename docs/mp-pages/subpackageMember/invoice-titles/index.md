# subpackageMember/invoice-titles/index

Title: 发票抬头

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `edit`: opens navigateTo /subpackageMember/invoice-title-edit/index
- `remove`: says 删除发票抬头 / 删除后不影响已提交的申请。

## State branches
- login
- titlePending
- loading  and  not loaded
- not login  and  not unavailable  and  loaded

## List fields
- `titleName`, `line`, `id`

## Visible copy
- 发票抬头
- 登录后管理发票抬头
- 发票功能暂未开放
- 上次保存结果未确认
- 发票抬头加载失败
- 还没有发票抬头
- 编辑
- 新增发票抬头

## Navigation
- navigateTo /subpackageMember/invoice-title-edit/index

## API
- (none)
