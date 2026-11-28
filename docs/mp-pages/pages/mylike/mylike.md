# pages/mylike/mylike

Title: 我的收藏

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 2026-10-29 业主:收藏从卡片动作行挪进「···」;这里只有「取消收藏」一项
- 返回-标题间距是本批 A46 基准：fixed nav 后只留同高占位，不额外加空档。
- PC-025/PC-180:如实说明取消收藏不撤回已记录的推荐兴趣;推荐偏好/排除尚未上线,说明里不得暗示可用
- PR10 F-W1-12:未登录(无会话 / 401)给登录引导,不与加载失败一起留白

## Actions
- `showRecommendNote`: says 收藏与推荐 / 推荐会参考你的浏览、点赞等行为。取消收藏只会把内容从这里移除，不会撤回已经记录的推荐兴趣。目前还不能设置推荐偏好，也不能把某个内容排除出推荐。
- `goNode`
- `nodeUnfavorite`
- `goTopic`
- `topicUnlike`

## State branches
- ztList1.length
- activeFavoriteTab === 'posts'
- errorMsg  and  loginRequired  and  postList.length === 0
- refreshing
- postList.length  and  not hasMorePosts
- errorMsg  and  loginRequired  and  nodeList.length === 0
- item.merchantName  or  item.merchantAddress
- nodeList.length
- errorMsg  and  loginRequired  and  ztList1.length === 0
- item.categoryText
- ztList1.length  and  not hasMore1

## List fields
- `id`, `name`, `categoryText`

## Visible copy
- 帖文操作
- 我的收藏
- 登录后查看收藏
- 收藏加载失败
- 暂无收藏的帖文
- 暂无收藏的据点
- 暂无收藏的主题
- 推荐说明
- 已加载全部帖文
- 已加载全部据点
- 已加载全部主题

## Navigation
- navigateTo /subpackageRoam/poi-detail/index
- navigateTo /pages/square/detail/index
- navigateTo /pages/topic/index/index

## API
- /api/creativesquare/list
- /api/topic/like_list
- /api/city/nodes/favorites
- /api/city/nodes/{id}/favorite
- /api/topic/like
- /api/creativesquare/bookmark
