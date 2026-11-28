# pages/merchant/relation/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- tab 页无返回箭头,标题居中(与商家其余页 / 「我的」同一形态)
- r2 a6-w2-17(业主「商家也可以发的」):发帖入口与俱乐部详情同一形态,点开是全站统一的全屏发帖弹窗
- 未登录不再整屏拦:静默登录后自动加载;登录失败只留这条内联错误 + 重试。
- 俱乐部换新版俱乐部卡；整卡进主页看资料，按钮「发起合作」直达 type=1 邀约表单

## Actions
- `openComposer`

## State branches
- guestLogin
- activeTab === 'feed'
- canCompose
- feedState === 'loading'  and  feedSlow
- pageState === 'loading'
- refreshing
- clubError
- relation.valid(clubs).length
- item.displayName

## List fields
- `canRepost`, `displayName`, `id`

## Visible copy
- 发现
- 登录后查看发现
- 当前身份不能查看商家内容
- 帖文加载失败
- 合作数据加载失败
- 部分俱乐部资料暂不可用
- 暂无可合作俱乐部
- 有什么新鲜好玩的分享吗？
- 正在更新合作对象

## Navigation
- navigateTo /pages/userinfo/userinfo
- navigateTo /pages/square/detail/index
- navigateTo /pages/club/detail/index
- navigateTo /pages/topic/index/index

## API
- /api/merchant/relation-home
- /api/club/my
- /api/club/post/feed
- /api/creativesquare/list
