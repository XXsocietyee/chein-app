# subpackageMember/market/passes/index

Title: 通行证

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- §17.1/§17.2/P6 通行证:可购买只列服务端在售商品;订单与礼品只读本人记录。结构沿积分明细页
- l-pass 通行证(平台会员):服务端 enabled 才出;点进通行证页购买
- 平台兑换码:服务端开关 channel.platform-issued.enabled 打开才出

## Actions
- `goPoints`: opens navigateTo /subpackageMember/points-history/index
- `goMembership`: opens navigateTo /subpackagePass/reveal/index
- `openProduct`: opens navigateTo /subpackageMember/market/pass/index
- `goLibrary`: opens navigateTo /subpackageMember/market/library/index
- `goRedeem`: opens navigateTo /subpackageMember/market/gift/index
- `openPassOrder`: opens navigateTo /subpackageMember/market/pass-order/index

## State branches
- pointBalance not == null
- state === 'loading'
- member
- member.side
- not products.length  and  not member
- item.kind
- item.city
- item.validity
- item.coverCount
- item.price
- tab === 'shop'  and  state === 'ready'
- redeemEnabled
- not orders.length  and  not passOrders.length
- passOrders.length
- item.amount
- item.time
- orders.length
- not giftsBought.length  and  not giftsReceived.length
- giftsBought.length
- item.name
- item.expires
- giftsReceived.length

## List fields
- `id`, `name`, `kind`, `city`, `validity`, `coverCount`, `price`, `key`, `state`, `amount`, `time`, `expires`

## Visible copy
- 通行证
- 加载失败
- 暂无在售通行证
- 还没有通行证订单
- 还没有礼品记录
- 积分
- 积分记录
- 游戏主题库
- 兑换码
- 我送出的
- 我领取的

## Navigation
- navigateTo /subpackageMember/market/gift/index
- navigateTo /subpackagePass/reveal/index
- navigateTo /subpackageMember/points-history/index
- navigateTo /subpackageMember/market/pass/index
- navigateTo /subpackageMember/market/pass-order/index
- navigateTo /subpackageMember/market/library/index
- switchTab /pages/member/index/index

## API
- /api/channel/redeem/status
- /api/platform-pass
- /api/user/info
- /api/marketing/product/list
- /api/marketing/product/orders
- /api/marketing/product/gifts/bought
- /api/marketing/product/gifts/received
- /api/platform-pass/orders
