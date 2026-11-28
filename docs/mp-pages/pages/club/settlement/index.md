# pages/club/settlement/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- F11:本人作为场次收款人的自由探索参考结算,可「标记已结清」;没有就不摆。
- F-16:俱乐部场次的钱由活动结算直接入主理人余额,不在主题分润里;逐场写出来源。

## Actions
- `openPayoutReceiver`: opens navigateTo /pages/club/payout-receiver/index
- `openClubSettlement`: opens navigateTo /pages/club/settlement/index
- `goWithdraw`
- `goTopicSettlement`: opens navigateTo /pages/coop/settlement-detail/index

## State branches
- summary  and  summary.isOwner  and  clubId
- summary  and  clubId
- summary  and  (summary.isOwner  or  summary.personal)  and  (state === 'ready'  or  state === 'empty')
- (state === 'ready'  or  state === 'empty')  and  summary.isOwner  and  clubId
- state === 'loading'
- summary.topics.length
- summary.unverifiedSettledCount
- withdrawState === 'zero'  and  complaintWaiting
- summary.sessions.length
- not summary.personal
- item.merchantFeeText
- item.status === 'void'  or  item.amountStatus not == 'verified'

## List fields
- `clubId`, `name`, `netText`, `dateText`, `grossText`, `feeLabel`, `feeText`, `merchantFeeText`, `payeeText`, `topicId`, `id`, `originalAmountText`, `executedAdjustmentText`, `netAmountText`, `arrivedText`, `paidText`

## Visible copy
- 俱乐部结算
- 网络连接失败
- 结算数据暂不可用
- 还没有平台分润记录
- 个人收款
- 已入账分润
- 联系平台客服提现
- 客诉期结束后可提现
- 仅主理人可发起提现
- 各场次结算
- 各主题结算

## Navigation
- switchTab /pages/talent/list/index
- navigateTo /pages/club/settlement/index
- navigateTo /pages/club/payout-receiver/index
- navigateTo /pages/coop/settlement-detail/index

## API
- /api/club/settlement/mine
- /api/club/settlement/summary
