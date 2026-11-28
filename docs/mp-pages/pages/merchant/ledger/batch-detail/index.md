# pages/merchant/ledger/batch-detail/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 卡1:hero 唯一大数字 + 状态 chip + 打款事实
- 卡2:对账单。收入/调整/净额本是同一张单,原来被拆成三张卡,是这页「空」的主因。

## Actions
- `copyVoucher`

## State branches
- detail
- loadState === 'refreshing'
- detail.batch.amountText not = null
- detail.batch.invoiceText
- detail.batch.isPaid
- detail.batch.isPaid  and  detail.batch.payVoucherNo
- not detail.earningEntries.length  and  not detail.adjustments.length
- detail.timeline.length
- item.at

## List fields
- `sourceText`, `amountTone`, `amountDisplay`, `state`, `label`, `at`

## Visible copy
- 对公结算
- 正在更新结算详情
- 结算详情没有更新
- 缺少结算批次信息
- 结算批次不可见
- 结算详情加载失败
- 打款日期
- 打款凭证
- 批次对账单
- 本批次没有可列明的条目
- 批次净额
- 打款进度

## Navigation
- reLaunch /pages/merchant/ledger/index

## API
- /api/merchant/finance/public-transfer-batch-detail
