# pages/merchant/ledger/order-detail/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 卡1:hero(唯一大数字)+ 记录信息并进来。原「记录信息」只有一两行,单开一卡是纯浪费。

## Actions
- `goAssets`: opens navigateTo /subpackageA/pages/assetcenter/earnings/index

## State branches
- detail
- loadState === 'refreshing'
- detail.canReadFinance  and  not detail.noCash
- detail.amountText not = null
- detail.stateText
- detail.accrualRuleText
- detail.occurredAtText
- detail.refundText
- detail.canReadFinance  and  detail.settlementRoute === 'COOP_ORDER'
- detail.canReadFinance  and  detail.timeline.length
- item.at

## List fields
- `state`, `label`, `at`

## Visible copy
- 核销详情
- 正在更新核销详情
- 核销详情没有更新
- 缺少核销记录信息
- 核销记录不可见
- 核销详情加载失败
- 核销门店
- 计提规则
- 核销时间
- 退款状态
- 结算去向
- 个人账户 · 去我的资产
- 结算进度

## Navigation
- reLaunch /pages/merchant/ledger/index
- navigateTo /subpackageA/pages/assetcenter/earnings/index

## API
- /api/merchant/finance/redemption-detail
