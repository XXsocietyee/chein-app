# subpackageMember/market/pass/index

Title: 通行证

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- r3-pass:金色城市通票由碎片拼起(票面字 = 服务端城市 / 类型)
- r2-join 结算摘要:只列报价里真实的支付方式;现金与积分是两种独立方式,现金关闭时该行写原因
- r3-pass:自己用的订单服务端回 PAID 后才出到账分步;礼品不出(好友领取前买家也不能玩)
- 礼品领取码只在购买成功回包里出现一次:发给好友后由对方领取

## Actions
- `loginToBuy`
- `goCheckout`: opens navigateTo /pages/activity/baoming/baoming
- `retryQuote`
- `onBuy`: says 确认购买

## State branches
- state === 'loading'
- card.kind
- card.city
- card.validity
- card.seats
- forGift  or  not card.seats
- card.topics.length
- card.giftAllowed
- checkout.length
- item.note
- buyError
- buy.reason  and  buy.state not == 'buyable'
- buy.state === 'login'
- buy.state === 'checkout'
- buy.state === 'requote'
- buy.state === 'buyable'

## List fields
- `k`, `note`, `v`, `mode`, `label`

## Visible copy
- 礼品已买好
- 类型
- 城市
- 有效期
- 包含人数
- 使用人
- 可游玩作品
- 结算
- 购买
- 去报名
- 重试
- 领取前你和好友都不能游玩
- 发给好友

## Navigation
- redirectTo /subpackageJourney/pages/seats/index
- redirectTo /subpackageMember/market/passes/index
- navigateTo /pages/activity/baoming/baoming

## API
- /api/marketing/product/
- /api/marketing/product/quote
- /api/marketing/product/order
- /api/marketing/product/orders/{id}/pay
- /api/marketing/product/orders/
