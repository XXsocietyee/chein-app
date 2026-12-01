# subpackageMember/market/pass-order/index

Title: 通行证订单

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 通行证订单详情:状态与退款进度只读服务端订单;沿用我的订单的分组行样式
- OR-048:已退款写金额与时间;未通过写原因,复核找城瘾小助手
- OR-024:退款页补须知(服务端 terms 下发后以服务端为准)

## Actions
- `goAssistant`: opens navigateTo /subpackageB/pages/im/list/index
- `copyOrderNo`
- `onResume`
- `onCancelOrder`: calls /api/platform-pass/orders/{id}/cancel
- `onRefund`
- `onRefundSubmit`: calls /api/platform-pass/orders/{id}/refund-apply
- `onRefundCancel`

## State branches
- state === 'loading'
- row.sub
- row.refund
- row.refundDetail  and  row.refundDetail.kind === 'refunded'
- row.refundDetail.time
- row.refundDetail  and  row.refundDetail.kind === 'rejected'
- row.refundDetail.reason
- row.validTo
- row.time
- refunding  and  terms.length
- refunding
- notice
- row.canResume
- row.canCancel
- row.canRefund  and  not refunding

## List fields
- `name`, `sub`, `amount`, `state`, `refund`, `validTo`, `time`, `k`, `v`, `canResume`, `canCancel`

## Visible copy
- 通行证订单
- 加载失败
- 订单状态
- 退款进度
- 退款金额
- 退款时间
- 未通过原因
- 申请复核
- 联系城瘾小助手
- 有效期至
- 支付时间
- 订单号
- 复制订单号
- 取消订单
- 申请退款
- 提交申请
- 取消

## Navigation
- navigateTo /subpackageB/pages/im/list/index
- redirectTo /subpackageMember/market/passes/index

## API
- /api/platform-pass/orders/
- /api/platform-pass/orders/{id}/cancel
- /api/platform-pass
- /api/platform-pass/orders/{id}/refund-apply
