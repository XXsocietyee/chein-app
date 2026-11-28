# subpackageMember/invoice/index

Title: 我的发票

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `go`
- `cancel`

## State branches
- login
- records.length
- pending  and  recovery === 'unknown'
- loading  and  not loaded
- item.titleType
- item.createText
- item.status === 'SUBMITTED'
- not login  and  not unavailable  and  loaded

## List fields
- `id`, `playerStatus`, `titleName`, `statusKey`, `titleType`, `createText`

## Visible copy
- 我的发票
- 登录后查看发票
- 发票功能暂未开放
- 上次的开票申请结果未确认
- 暂未查到这次申请
- 发票记录加载失败
- 还没有发票申请
- 当前筛选暂无发票申请
- 发票申请
- 开票金额：
- 撤回申请
- 查看详情

## Navigation
- (none)

## API
- (none)
