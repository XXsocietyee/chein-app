# subpackageMember/coupon/coupon

Title: 我发布的优惠券

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- BL-77:商家口径的累计领取/核销(/api/merchant/coupon-summary),没有券或读失败不展示
- 空状态提示;aaa 标准(标准速查表)——fill 撑满居中+放大

## Actions
- `tpClick`
- `stopCoupon`

## State branches
- loadState === 'loading'
- summaryItems.length
- item.statusText  and  item.statusText not == '进行中'
- loadState === 'ready'  and  list.length === 0
- currentCoupon.code not == '—'
- currentCoupon.canStop

## List fields
- `name`, `startDay`, `endDay`, `statusText`, `couponTypeText`, `remainCount`

## Visible copy
- 优惠券
- 当前身份不能查看优惠券
- 优惠券加载失败
- 还没有优惠券
- 优惠券详情
- 有效期（北京时间）
- 发布批次券码
- 停发该券
- 停发后不可领取，已领券仍可用

## Navigation
- (none)

## API
- /api/coupon/mypublishlist
- /api/merchant/coupon-summary
- /api/coupon/stop
