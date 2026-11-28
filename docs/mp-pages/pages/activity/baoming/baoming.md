# pages/activity/baoming/baoming

Title: 结算

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 参与人信息（线下活动不涉及配送）
- 已选参与人信息
- M0-5 报名轻表单:线下活动不配送,仅需姓名+手机,不再展示四级地址
- 第五轮 D:参与人信息的输入问题写在这一栏下方
- 详情加载中:给一条可见提示,避免页面只剩参与人信息一行像加载完了
- 加载中先把底栏占住(同高、按钮不可点),加载完只换内容,「付款」不再从底下滑进来
- M1-3 门卡:俱乐部活动对非成员不下发详情。这不是加载失败,重试无意义 —— 只给「去加入俱乐部」。
- 详情加载失败:不摆出金额与付款入口,只给重试
- 活动信息
- R11 p1 F-10:已报名时上面那行「你已报名 · 查看我的报名」就是本页的状态,不再叠「报名已截止」与蓝框
- B-08:多票种时票种行可点开选择;只有一个票种时保持原来的纯展示行。
- F12 亲子票:1 大 1 小一张票,只选儿童年龄(不要姓名),选项只在票种年龄段内
- 第十二轮 k9(p1 N-11):订单金额只在下面有减项时出现;一张票没有优惠时它和票种行、总计是同一个数
- §17.6 促销减免:标签直用服务端 label;有减免时原价划线,应付只看 payAmount
- 单张票时原价就是上面票种行,不重复;多张时才出整单原价划线
- P-32:¥0 票没有可抵扣的金额,整行不出现(不留「-¥0」)
- R11 p1 F-10:没有积分时整行不出现(不留一个「-¥0」和点不出东西的勾)
- 参与人信息选择弹窗
- 拍板 2026-09-16 #10:商家闭店时报名入口先说清原因(点了也会被后端拒),已售不受影响。
- B-08 换票种:多票种时的选择弹层(2026-09-17)。放在 ready 闸内,与页内其它弹层一致。

## Actions
- `goMySignups`: opens navigateTo /pages/member/index/index
- `checkAndShowAddressPopup`
- `onAddressTap`
- `openTicketSheet`
- `toggleDiscount`
- `cancelWaitlist`: calls /api/club/event-ops/waitlist/cancel
- `requestHost`: calls /api/club/event-ops/host/request
- `retryWaitlistStatus`
- `goWaitlistOrder`: opens navigateTo /subpackageMember/orderinfo/orderinfo
- `joinWaitlist`: calls /api/club/event-ops/waitlist/join
- `selectAddress`
- `goToAddressList`: opens navigateTo /pages/address/address
- `toggleHostShare`
- `handlePayment`: calls /api/registration/quote; says 本单不可退 / 该场次已开始，支付后不可退款。确认继续下单？ / 取消只退 50% / 报名成功

## State branches
- pageState === 'missing-param'
- pageState === 'ready'  and  activityInfo.isSignUp === 1
- pageState === 'ready'
- pageState === 'ready'  and  participantState === 'loading'  and  addressList.length === 0
- pageState === 'ready'  and  selectedAddress
- pageState === 'ready'  and  participantError
- pageState === 'loading'
- pageState === 'gate'
- pageState === 'error'
- img.first(activityInfo.imgUrl)  or  img.first(activityInfo.imgArr)
- selectedTicket.meetingPoint
- pageState === 'ready'  and  signupState === 'unavailable'
- pageState === 'ready'  and  signupState === 'closed'  and  not ticketSoldOut  and  activityInfo.isSignUp not == 1
- pageState === 'ready'  and  selectedTicket  and  (promoCatalog.show  or  mkt.rewardCoupon)
- mkt.rewardCoupon
- pageState === 'ready'  and  selectedTicket
- ticketList.length > 1  and  waitlistState not == 'OFFERED'
- childAgeOptions.length
- clubMemberDiscountAmount > 0  or  (pointsUsable not == false  and  selectedTicket.price > 0  and  userInfo.point not = 0)
- clubMemberDiscountAmount > 0  or  clubPrioritySignupEnabled
- clubMemberDiscountAmount > 0
- mkt.show  and  mkt.listAmount not = selectedTicket.price
- mkt.coveredByPass
- pointsUsable not == false  and  selectedTicket.price > 0  and  userInfo.point not = 0
- useDiscount
- pageState === 'ready'  and  selectedTicket  and  deliveryRows.length
- pageState === 'ready'  and  refundTiers.length
- pageState === 'ready'  and  hostResv.show
- hostResv.awaitingPayment  and  waitlistExpiresText
- hostResv.canCancel

## List fields
- `name`, `range`, `label`, `value`, `when`, `result`

## Visible copy
- 结算
- 参与人信息加载失败
- 参与人信息暂未更新
- 活动信息加载失败
- 暂无可用票
- 报名已截止
- 候补状态读取失败
- 选择参与人信息
- 还没有参与人信息
- {{quoteRefusal ? '暂不可报名' : '这次报名还没完成'}}
- 选择票种
- 你已报名这场活动
- 查看我的报名
- 参与人信息
- 活动信息
- 优惠
- 完局奖励
- 费用明细
- 儿童年龄
- 订单金额
- 俱乐部会员权益
- 原价
- 通行证
- 你已可直接游玩
- 积分抵扣
- 总计
- 包含内容
- 退款规则
- 主持预约
- 状态
- 付款截止
- 撤销申请
- 请求主持
- 候补状态
- 正在读取候补状态…
- 名额已为你保留
- 放弃名额
- 候补排队中
- 有名额时系统会按加入顺序保留，请稍后回来刷新。
- 刷新状态

## Navigation
- navigateTo /pages/member/index/index
- navigateTo /pages/address/address
- navigateTo /pages/addressinfo/addressinfo
- redirectTo /pages/activity/list/index
- navigateTo /pages/club/detail/index
- navigateTo /subpackageMember/orderinfo/orderinfo
- redirectTo /subpackageMember/orderinfo/orderinfo

## API
- /api/user/info
- /api/user/address/list
- /api/activity/info
- /api/club/event-ops/waitlist/status
- /api/club/event-ops/waitlist/join
- /api/club/event-ops/host/request
- /api/club/event-ops/waitlist/cancel
- /api/marketing/promotions/catalog
- /api/registration/quote
- /api/registration/create
- /api/registration/pay
- /api/registration/payment-readiness
- /api/registration/cancel
