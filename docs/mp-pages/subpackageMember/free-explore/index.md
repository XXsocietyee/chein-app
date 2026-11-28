# subpackageMember/free-explore/index

Title: 自由探索权益

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `reload`: calls /api/free-explore/bundle/order
- `openReserve`
- `loadExitOptions`: calls /api/free-explore/bundle/exit-options
- `loadReviews`: calls /api/merchant/public-home
- `cancelReservation`: calls /api/free-explore/bundle/reservation/{id}/cancel-quote, /api/free-explore/bundle/reservation/{id}/cancel
- `submitReserve`: calls /api/free-explore/bundle/reservation
- `pickStore`
- `confirmReserve`
- `resumeReview`: calls /api/merchant/reviews/create
- `moreReviews`
- `rateReview`
- `submitReview`
- `consentSwap`: calls /api/free-explore/bundle/exit-decision; says 更换商家？ / 改选
- `loadQuote`: calls /api/free-explore/bundle/order/refund-quote

## State branches
- missingParam
- error
- notice
- not featureOff
- swapPending
- catalog
- not catalog.saleEnabled
- pending
- detail
- detail.refundHold
- detail.legacy
- item.content
- item.canReserve  and  not pending  and  not swapPending  and  not reservePending
- (item.status === 'RESERVED'  or  item.status === 'AVAILABLE')  and  not pending  and  not swapPending
- detail.fulfilledMerchants.length
- not detail.reservations.length
- item.canCancel  and  not pending  and  not swapPending
- item.merchantId
- reservePending
- reserveForm  and  not reservePending
- reviewPending
- review
- item.merchantReply
- not review.items.length
- review.hasMore
- review.canCreate  and  not reviewPending
- exitOptions
- not exitOptions.merchantExited
- detail.exitCases.length
- quote

## List fields
- `name`, `unitsText`, `stores`, `statusText`, `content`, `validTo`, `id`, `merchantId`, `startAt`, `offerId`, `merchantName`, `rating`, `merchantReply`, `text`

## Visible copy
- 自由探索权益
- 这笔订单没有套票权益
- 暂无预约记录
- 刷新
- 换店结果确认中
- 暂未开售
- 取消结果确认中
- 预约
- 更换商家
- 已使用的商家
- 商家评价
- 预约记录
- 取消预约
- 使用每月免费取消
- 预约结果确认中
- 重新确认
- 确认预约
- 评价结果确认中
- 商家公开评价
- 暂无公开评价
- 加载更多评价
- 提交评价
- 商家仍可使用，无需更换
- 暂无可更换的商家
- 售后记录
- 查看可退金额

## Navigation
- switchTab /pages/member/index/index

## API
- /api/free-explore/bundle/order
- /api/free-explore/bundle/order/receipt
- /api/free-explore/bundle/catalog
- /api/merchant/public-home
- /api/merchant/reviews/create
- /api/free-explore/bundle/order/refund-quote
- /api/free-explore/bundle/reservation/{id}/cancel-quote
- /api/free-explore/bundle/reservation/{id}/cancel
- /api/free-explore/bundle/exit-options
- /api/free-explore/bundle/exit-decision
- /api/free-explore/bundle/reservation
