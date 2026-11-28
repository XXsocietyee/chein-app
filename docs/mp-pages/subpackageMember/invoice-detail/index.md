# subpackageMember/invoice-detail/index

Title: 发票详情

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `cancel`
- `reapply`
- `refresh`

## State branches
- missing
- cancelPending
- detail.rejectReason
- detail.titleType
- detail.taxNoMasked
- detail.issuerName
- detail.statusKey === 'issued'  and  detail.invoiceNo
- detail.statusKey === 'issued'  and  detail.issuedText
- detail.status === 'SUBMITTED'  and  not cancelPending
- detail.statusKey === 'rejected'  and  not cancelPending

## List fields
- `orderTitle`

## Visible copy
- 发票详情
- 登录后查看发票
- 发票功能暂未开放
- 发票申请加载失败
- 发票客服
- 撤回结果未确认
- 待确认
- 发票开具中
- 开具中
- 发票已开具
- 已开具
- 申请被驳回
- 已驳回
- 开票已暂停
- 退款核对中
- 申请已撤回
- 已撤回
- 发票信息
- 发票抬头
- 抬头类型
- 税号
- 开票单位
- 发票号
- 开具时间
- 包含订单
- 开票金额
- 撤回申请
- 重新申请
- 刷新
- 联系客服

## Navigation
- (none)

## API
- (none)
