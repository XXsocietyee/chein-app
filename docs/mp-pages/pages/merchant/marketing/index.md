# pages/merchant/marketing/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 不是商家成员:与经营台/经营团队/品牌中心同一无权限态(锁 + 当前身份 + 申请入驻)。
- M-22:首帧就是骨架(funnelLoading 初值 true),骨架外包固定高度,数据到达不跳版
- 工具入口。前两个是真工具,后两个是发布快捷方式 —— 都是现有路由,不新开页。

## Actions
- `loadMarketingHome`
- `go`: opens navigateTo /subpackageMember/coupon/coupon, navigateTo /pages/merchant/decor/index, navigateTo /pages/publish/activity/index, navigateTo /pages/merchant/marketing/ai-insight/index
- `goManage`
- `goMyContent`
- `goCoopCenter`: opens navigateTo /pages/merchant/coop-center/index

## State branches
- guestLogin
- entryError
- (funnelLoading  and  marketingLoaded)  or  (merchantLoading  and  marketingLoaded)
- funnelLoading  and  not marketingLoaded
- marketingLoaded
- marketingLoaded  and  marketingDataState === 'empty'
- couponCard
- deckGhosts > 1
- deckGhosts > 0
- recruitCount > 0

## List fields
- `action`, `title`, `icon`, `key`, `count`, `ariaLabel`

## Visible copy
- 营销
- 登录后查看营销
- 当前身份不能查看营销
- 你的岗位还不能查看营销数据
- 商家营销加载失败
- 营销数据暂未加载
- 还没有主题和活动
- 还没有优惠券
- 正在更新营销数据…
- 我的内容
- 管理
- 优惠券
- 合作机会
- 进入合作中心

## Navigation
- navigateTo /subpackageMember/coupon/coupon
- navigateTo /pages/merchant/decor/index
- navigateTo /pages/publish/activity/index
- navigateTo /pages/merchant/marketing/ai-insight/index
- navigateTo /pages/merchant/coop-center/index

## API
- /api/merchant/access/me
