# subpackageMember/market/gift/index

Title: 领取礼品

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- §17.2 领取礼品:领取只把原权益指向本人,不新建订单;失败按原因分别说,不显示他人订单
- 缺领取码 / 领取码无效:与其它缺参页同一个「链接已失效 · 返回」
- r2-join:领取态用礼物图标(不再用通用空态插画/警告三角),整块居中

## Actions
- `goBack`: opens switchTab /pages/member/index/index, navigateBack
- `redeemCode`: calls /api/channel/redeem
- `claim`: calls /api/marketing/product/gifts/claim
- `goOrder`: opens redirectTo /pages/topic/index/index, redirectTo /subpackageMember/market/library/index, redirectTo /subpackageMember/orderinfo/orderinfo, redirectTo /subpackageMember/market/passes/index

## State branches
- state === 'missing'
- mode not == 'code'  and  (state === 'ready'  or  state === 'unknown')
- mode === 'code'
- state === 'failed'
- state === 'unknown'
- mode === 'code'  and  codeOn  and  state not == 'claimed'
- state not == 'claimed'  and  (mode not == 'code'  or  codeOn)

## List fields
- (none)

## Visible copy
- {{mode === 'code' ? '兑换码' : '领取礼品'}}
- 返回
- 还在确认结果，再点一次看看

## Navigation
- redirectTo /pages/topic/index/index
- redirectTo /subpackageMember/market/library/index
- redirectTo /subpackageMember/orderinfo/orderinfo
- redirectTo /subpackageMember/market/passes/index
- switchTab /pages/member/index/index

## API
- /api/channel/redeem/status
- /api/channel/redeem
- /api/marketing/product/gifts/claim
