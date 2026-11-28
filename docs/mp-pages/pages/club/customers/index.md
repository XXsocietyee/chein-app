# pages/club/customers/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 这一行是数据统计,不是标题下的小标题(小标题已全线删除):它随筛选变化,不解释页面。
- 条件直接挂在 cy-search 上:套一层只做内边距的 view 会被状态可见性门禁判成空白分支(它看不见组件内部)
- CU-C-05:筛选/搜索下没结果 ≠ 从来没有客户,别让人以为名单丢了;清掉筛选即回全部
- 分隔线只从头像右侧起(Figma 从 72px 起),所以正文与箭头共用一个带下边框的容器
- 稿子(141:90)这里是细 ›,不是 K2 记录卡上那根带横杠的 →;两个字形是有意区分的

## Actions
- `onFilterTap`
- `openCustomer`

## State branches
- state === 'ready'  or  state === 'empty'
- state === 'loading'
- item.hasRemark
- item.subText

## List fields
- `key`, `label`, `memberId`, `displayName`, `avatar`, `hasRemark`, `metaText`, `subText`

## Visible copy
- 客户
- 当前身份不能查看客户
- 客户名单加载失败
- 没有符合条件的客户
- 还没有客户
- 备注

## Navigation
- redirectTo /pages/club/detail/index
- switchTab /pages/talent/list/index
- navigateTo /pages/club/customer-detail/index

## API
- /api/club/crm/customers/list
