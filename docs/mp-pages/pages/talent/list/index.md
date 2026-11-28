# pages/talent/list/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- ===== 顶栏(自绘·避开胶囊) =====
- 2026-10-27 P-13:消息入口挪到左上角,图标改铃铛;未读角标贴铃铛左上角、白字
- 2026-09-18 UI-19:一级 tab 页也要有页标题(与商家「模板」tab 同一形态:导航栏居中一行)
- ===== 帖文 =====
- r2-store 通票入口卡:帖文流里的一张卡(不做整屏付费墙);只在服务端有在售通票时出现
- 帖文第三轮:发现 / 俱乐部详情 / 我的 同一张卡同一套动作(点赞、评论、转发、分享、头像「+」关注、点图全屏)
- ===== 俱乐部：单页上「我的」、下「附近」=====
- 创建俱乐部常驻顶部；商户账户互斥，继续隐藏
- .tab-body
- 危险动作三段式确认:文案来自 utils/danger-actions.js,页面只给 key

## Actions
- `onMsgTap`: opens navigateTo /subpackageB/pages/im/list/index
- `goStore`: opens navigateTo /subpackageMember/market/passes/index
- `onClubApply`

## State branches
- imUnread > 0
- activeTopTab === 'feed'
- storeCard
- storeCard.covers.length
- feedState === 'loading'
- feedState === 'refreshing'
- feed.length
- not isMerchantViewer
- not clubsLoaded  and  not clubsError
- clubsState === 'refreshing'
- isMerchantViewer  and  merchantCityState === 'loading'  and  clubsLoaded  and  clubsState not == 'refreshing'
- clubsLoaded
- myClubs.length  or  joinedClubs.length  or  nearbyClubs.length

## List fields
- `id`

## Visible copy
- {{feedLoginRequired ? '登录后查看帖文' : '动态加载失败'}}
- 正在更新帖文
- 还没有帖文
- 正在更新俱乐部
- 正在确认同城范围
- 同城范围暂未确认
- 还没有俱乐部
- 本城还没有俱乐部
- 发现
- 获取通票
- 创建你自己的俱乐部
- 创建俱乐部

## Navigation
- navigateTo /subpackageMember/market/passes/index
- navigateTo /pages/square/detail/index
- navigateTo /pages/club/detail/index
- navigateTo /pages/topic/index/index
- navigateTo /pages/play/index
- navigateTo /pages/userinfo/userinfo
- navigateTo /subpackageB/pages/im/list/index

## API
- /api/marketing/product/list
- /api/club/post/feed
- /api/creativesquare/list
- /api/merchant/info
- /api/club/home
- /api/club/list
- /api/im/unread-total
