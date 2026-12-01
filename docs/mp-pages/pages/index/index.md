# pages/index/index

Title: 首页

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- Banner 顶到页面顶部，头像浮层，白点在图最底部
- Round5 #8:游客(没有昵称,上面这行不出)也能看到并切换城市:同一行样式,只放现有选城下拉
- x-fix6 L2-1:首页城市定位同意 —— feed 顶部非阻塞卡片(不再是居中弹窗)
- 编辑精选：紧跟 Banner，作为首页首个内容区块
- 无分类但在 Beta 期时这一行也要出,否则 Beta 标识会跟着分类一起消失
- 附近活动：Figma 双列竖卡
- 错误与空态必须分开:请求失败时原码停在 [] 并渲染「正在搜寻…」= 页面永久假装在加载
- 即将上线：Figma 紧凑评论卡横滑
- 原码只判 length:请求失败时整段静默消失,用户看不出「加载失败」还是「本来就没有」
- 全部 Feed
- 2026-10-28 业主:主题必须有图,卡片整张用封面,名字一行压在底部渐变上
- 隐私授权闸(真弹窗):页内组件,不压页面栈。app.js 在需要授权时调本页 showPrivacyGate()。

## Actions
- `onPagerLower`
- `onRefresh`
- `onBannerChange`
- `onHeroBannerTap`
- `goUser`: opens switchTab /pages/member/index/index
- `onTapHomeCity`
- `onLocationPromptDecline`
- `onLocationPromptAgree`
- `onRecoChange`
- `goRecoHero`
- `goActivity`
- `goTopic`
- `onAddressTap`

## State branches
- not _needsRedirect
- item.title
- userInfo.nickname
- city
- not cityPicker
- cityManual  and  not city
- locationPrompt
- recoHero  or  recoCards.length  or  listErr.recommendedTopicList  or  listLoading.recommendedTopicList
- listLoading.recommendedTopicList  and  not recoHero  and  not listLoaded.recommendedTopicList
- listLoading.recommendedTopicList  and  recoHero
- recoCards.length
- item.clubLabel
- item.tags.length  or  item.betaFlag==1
- item.betaFlag==1
- item.tags[0]
- item.statusLabel
- nearbyActivityList.length  or  listErr.nearbyActivityList  or  listLoading.nearbyActivityList
- listLoading.nearbyActivityList  and  not nearbyActivityList.length  and  not listLoaded.nearbyActivityList
- listLoading.nearbyActivityList  and  nearbyActivityList.length
- nearbyActivityList.length
- item.started
- item.distance
- (listLoading.upcomingActivityList  and  not listLoaded.upcomingActivityList)  or  listErr.upcomingActivityList  or  upcomingActivityList.length
- listLoading.upcomingActivityList  and  not upcomingActivityList.length  and  not listLoaded.upcomingActivityList
- listLoading.upcomingActivityList  and  upcomingActivityList.length
- upcomingActivityList.length
- item.addressName  or  item.formattedDateTime
- activeTab === '0'
- item.feedTypeLabel
- bottomTopicFailedPage

## List fields
- `title`, `cover`, `clubLabel`, `statusLabel`, `name`, `metaLine`, `id`, `started`, `formattedDateTime`, `distance`, `feedTypeLabel`, `feedTags`, `latitude`, `longitude`

## Visible copy
- 编辑精选加载失败
- 附近活动加载失败
- 即将上线加载失败
- {{bottomTopicFailedPage > 1 ? '更多主题加载失败' : '主题列表加载失败'}}
- 暂时没有主题
- {{bottomActivityFailedPage > 1 ? '更多活动加载失败' : '活动列表加载失败'}}
- 暂时没有活动
- 玩家
- · 选择城市
- 编辑精选
- 正在更新编辑精选…
- Beta 试玩
- 编辑精选 · 参加条件以详情为准
- 附近活动
- 正在更新附近活动…
- 进行中
- 即将上线
- 正在更新即将上线…
- 价格
- 时间
- 地点
- 正在加载更多
- · 没有更多了 ·

## Navigation
- switchTab /pages/member/index/index
- navigateTo /pages/topic/index/index

## API
- /api/play/scan-entry
- /api/user/setInviter
- /api/merchant/access/me
- /api/topic/list
- /api/activity/list
- /api/user/info
- /api/compliance/consents/latest
- /api/map/reverse-geocode
