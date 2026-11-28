# pages/merchant/ledger/index

Title: 订单与结算

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- F-W1-02:无权限是可见的身份说明(不是加载失败),放在导航与标题之后,且下方内容整段不再渲染。
- 固定四段筛选显式开启 shared slab；切换期间 shell 不卸载，只替换下方内容区。
- M-27:副行 = 顾客报名姓名(服务端解密,没有就不出) + 时间 + 状态;不画左侧状态点,零现金右列留空。
- hero:每页只准一个主数字。毛额/调整/待对公降为卡内 key-value,和主数字拉开量级。
- F11:自由探索结算（参考）—— 本店作为合作店铺的参考账;本人若是场次收款人另起一块(没有就不摆)。

## Actions
- `goCoopSettlements`: opens navigateTo /pages/merchant/ledger/index
- `goRedemptionDetail`
- `goAssets`: opens navigateTo /subpackageA/pages/assetcenter/earnings/index
- `goSettlementDetail`: opens navigateTo /pages/coop/settlement-detail/index
- `goBatchDetail`
- `goInbox`: opens navigateTo /subpackageB/pages/im/list/index

## State branches
- accessDenied
- not accessDenied
- routeError
- merchantAccess.canReadFinance
- loading  and  not hasLoaded
- (loading  or  error)  and  hasLoaded
- loading  and  hasLoaded
- error  and  hasLoaded
- summary
- redemptionGroups.length
- item.customerName
- item.timeText
- merchantAccess.canReadFinance  and  item.amountDisplay
- loadingMore
- projectEvents.length
- item.time
- view === 'settlement'
- loading
- settlementLoading.overview  or  settlementErrors.overview
- settlementLoading.overview  and  not overview
- settlementLoading.overview  and  overview
- settlementErrors.overview
- overview
- overview.hasAdjustmentPending
- settleAlertsState === 'allowed'  or  settleAlertsHint
- settlementLoading.entries  and  entries.length
- settlementErrors.entries
- entries.length
- item.coopBreakdown
- settlementLoading.batches  and  batches.length

## List fields
- `title`, `customerName`, `timeText`, `stateVariant`, `stateText`, `amountTone`, `amountDisplay`, `label`, `content`, `time`, `coopDetailId`, `sourceText`, `coopBreakdown`, `batchId`, `periodYm`, `invoiceText`

## Visible copy
- 当前身份不能查看这份商家账本
- 链接已失效
- 核销记录加载失败
- 最新记录暂未取回
- 还没有记录
- 近期动态加载失败
- 最新动态暂未取回
- 近期暂无项目动态
- 结算数据加载失败
- 最新结算暂未取回
- 还没有已成立的收入明细
- 还没有对公结算批次
- 合作分润
- 正在确认最新记录…
- 本月核销
- 待结算
- 已入账
- 正在加载更多…
- 正在更新近期动态…
- 本项目近期收入与核销
- 正在确认商家身份与最新结算…
- 正在更新结算概览…
- 个人账户毛额
- 已执行调整
- 待对公结算
- 去我的资产
- 结算到账提醒
- 收入明细
- 正在更新收入明细…
- 对公结算
- 正在更新对公结算…
- 站内消息

## Navigation
- reLaunch /pages/merchant/index/index
- navigateTo /pages/merchant/ledger/index
- navigateTo /pages/coop/settlement-detail/index
- navigateTo /pages/merchant/aftercare/detail/index
- navigateTo /pages/merchant/ledger/order-detail/index
- navigateTo /pages/merchant/ledger/batch-detail/index
- navigateTo /subpackageA/pages/assetcenter/earnings/index
- navigateTo /subpackageB/pages/im/list/index

## API
- /api/merchant/access/me
- /api/merchant/events
- /api/merchant/finance/redemptions
- /api/merchant/finance/overview
- /api/merchant/finance/settlement-entries
- /api/merchant/finance/public-transfer-batches
