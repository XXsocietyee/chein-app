# pages/merchant/index/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 欢迎 + 收入
- M-27(2026-10-27):头像不要描边;换 Logo 后经 identity-sync 广播即时刷新
- 快捷操作
- 售后是有时效的交易待办：只在真实待回应数大于 0 时直达，不挤占四个固定快捷位。
- p2 F-5:加载失败(错误按业主规则留白)且一张卡都没有时,不留孤零零的「项目」标题
- 没有封面:城瘾 logo 灰色占位(走查 v2 R01)
- 2026-09-23 用户裁决:俱乐部要来时写「谁、哪天几点到店」(upcoming-runs,含俱乐部自己开的场次)。
- 更多 · Blackbird 半屏菜单
- BL-76:核销员(MERCHANT_CHECKIN)只有核销与核销记录权限,原先「更多」里没有任何可进的项。
- P1-8:扫不出来时手输核销码。
- 城市定向多据点归属:候选回执不是核销成功,只有点选后才调用选择端点。
- P1-8:手输旧静态码时由店员选「活动票 / 主题票」(服务端不替他猜);点一行即提交。
- 商家台账/分润/提现/装修/据点统一为白色 scene-full；宿主不复制业务正文。
- 隐私授权闸(真弹窗):页内组件,不压页面栈。app.js 在需要授权时调本页 showPrivacyGate()。

## Actions
- `onRefresh`
- `goApplicationProgress`: opens navigateTo /pages/merchant/apply/index
- `toggleBusiness`: says 暂停营业？ / 玩家会看到本店今日已打烊，到店仍可核销。
- `goBrandManage`: opens navigateTo /pages/merchant/decor/index
- `goScanQR`: says 核销入口不对
- `goCustomers`: opens navigateTo /pages/merchant/customer/index
- `goFinance`: opens navigateTo /subpackageA/pages/assetcenter/earnings/index
- `openMoreMenu`
- `goAftercare`: opens navigateTo /pages/merchant/aftercare/index
- `goPredictInbox`: opens navigateTo /pages/merchant/predict/index
- `goPublishedProjects`: opens navigateTo /subpackageA/pages/myproject/index
- `openProjectCard`: opens navigateTo /pages/merchant/game-node/index
- `goInbox`: opens navigateTo /subpackageB/pages/im/list/index
- `openInboxItem`: opens navigateTo /pages/merchant/game-node/index
- `dismissInboxItem`
- `clearInbox`
- `onMoreItem`
- `goManualCode`: says 手输核销码
- `onChapterPick`: calls /api/registration/scan_qr_code_chapter
- `onStationPick`: calls /api/registration/scan_qr_code_station
- `submitSceneForm`

## State branches
- consoleLogin
- consoleError
- consoleStatus
- not consoleStatus
- merchantAccess.canWriteProfile
- merchantAccess.canReadFinance
- dashboardError
- merchantAccess.canVerify
- merchantAccess.canReadCrm
- merchantAccess.canReadAftercare  and  todo.refundCount > 0
- merchantAccess.canManageProjects  and  todo.pendingPredict > 0
- projectCards.length  or  not (joinError  or  hostError)
- joinTotal  or  hostProjectTotal
- not projectCards.length  and  (joinLoading  or  hostLoading  or  todoLoading  or  gameEntryLoading)
- projectCards.length
- img.first(item.thumb)
- item.statusLabel
- item.catLabel
- item.verifyCount
- item.meta
- item.visitText
- joinTotal + hostProjectTotal > projectCards.length
- not projectCards.length  and  not (joinError  or  hostError)  and  merchantAccess.canWriteProfile
- joinError  or  hostError
- inboxAllRead  and  not inboxItems.length
- inboxItems.length
- item.sub
- item.unread  and  not msgOpen  and  inboxItems.length > 1
- msgOpen  or  inboxItems.length === 1
- msgOpen  and  inboxItems.length

## List fields
- `role`, `id`, `ownerId`, `bizType`, `projectSource`, `title`, `statusLabel`, `catLabel`, `verifyCount`, `meta`, `visitText`, `key`, `icon`, `sub`, `time`, `name`, `registrationMerchantId`

## Visible copy
- 登录后查看经营台
- 当前身份不能查看经营台
- 商家工作台加载失败
- 收入没更新成功
- 项目和待办加载失败
- 放弃本轮修改
- 查看申请进度
- 累计收入
- 扫码
- 客户
- 财务
- 更多
- 项目
- 更多项目
- 完善品牌中心
- 我的消息
- 全部
- 都看完了
- 清空
- 协作邀请
- 退款售后
- 核销记录
- 手输码
- 套票到店
- 收款账户
- 管理优惠券
- 品牌资料
- 退款审核中

## Navigation
- navigateTo /subpackageRoam/citystamp/index
- navigateTo /subpackageMember/coupon/coupon
- navigateTo /pages/merchant/aftercare/index
- navigateTo /pages/merchant/bundle-reservations/index
- navigateTo /pages/merchant/verify-records/index
- navigateTo /pages/merchant/payout-account/index
- navigateTo /pages/merchant/apply/index
- navigateTo /pages/merchant/predict/index
- navigateTo /subpackageB/pages/im/list/index
- navigateTo /pages/merchant/ledger/index
- navigateTo /pages/merchant/game-node/index
- navigateTo /subpackageA/pages/assetcenter/earnings/index
- navigateTo /pages/merchant/decor/index
- navigateTo /pages/merchant/customer/index
- navigateTo /pages/topic/merchantinfo/merchantinfo
- navigateTo /subpackageA/pages/myproject/index

## API
- /api/merchant/business-status/update
- /api/merchant/business-status
- /api/merchant/todo-summary
- /api/merchant/upcoming-runs
- /api/merchant/events
- /api/im/conversations
- /api/coop/list
- /api/merchant/access/me
- /api/merchant/info
- /api/user/info
- /api/merchant/dashboard
- /api/registration/merchant/list
- /api/merchant/chapter-application/mine
- /api/project/my
- /api/im/read
- /api/verify/groupcode/redeem
- /api/registration/scan_dynamic_code
- /api/registration/scan_qr_code
- /api/coupon/verification
- /api/merchant/desk/redeem/resolve
- /api/registration/scan_qr_code_chapter
- /api/registration/scan_qr_code_station
