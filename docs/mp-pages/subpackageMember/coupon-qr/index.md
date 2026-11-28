# subpackageMember/coupon-qr/index

Title: 优惠券出示

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- R11 p1 F-6:深链直进时自动返回无处可回,留成空白;改为常驻「链接已失效 · 返回」
- 亮码态:出示给商家扫码核销
- 已核销 / 过期 / 已失效:结果态

## Actions
- (no tap handlers)

## State branches
- not (entryState === 'ready'  and  useStatus == 0)
- entryState === 'notmine'
- entryState === 'missing-param'
- entryState === 'ready'  and  useStatus == 0  and  notStarted
- entryState === 'ready'  and  useStatus == 0  and  qrState === 'ready'  and  pollError
- useStatus==1  or  useStatus==2  or  useStatus==3
- coupon.description
- coupon.endTimeText  and  useStatus==2
- useStatus==1
- useTimeText

## List fields
- (none)

## Visible copy
- 这张券不在你的券包里
- 还没到可用时间
- {{coupon.couponName || '优惠券'}}
- 核销状态暂未更新
- 已核销
- 该券已过期
- 该券已失效

## Navigation
- reLaunch /pages/member/index/index

## API
- /api/coupon/status
