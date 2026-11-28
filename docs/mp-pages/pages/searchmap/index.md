# pages/searchmap/index

Title: 地图搜索

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 活动卡片:全部结果 Sheet 与 选中对象 Sheet 共用一份标记(§4.3 禁止同类对象在不同列表重画)
- 第十二轮 k7(j4 N6):商家身份看的是浅色底图,返回 / 搜索 / 筛选也跟着用商家浅色
- 结果入口胶囊:四态可达(§4.4③);定位失败时仍在,只在列表也失败时让位给定位条(A30, L05-151)
- 全部结果
- 选中标记对应的对象(§4.4②)
- 筛选(§11:Modal 走共享组件,原 .screen/.pop-cont 私有弹层已删)
- 日期筛选
- 价格筛选
- 双向滑动价格滑块
- 排序

## Actions
- `goActivity`
- `onAddressTap`
- `onMapTap`
- `requestLocation`: says 定位说明 / 用于将地图移到你附近的活动、主题节点与商家节点，并按距离排列结果，仅在本次操作中读取一次位置。
- `recoverLocation`
- `goBack`: opens navigateBack /pages/index/index, navigateBack
- `popShow`
- `openList`
- `loadMoreResults`
- `goTopic`: opens navigateTo /pages/topic/index/index
- `openMerchantCategorySheet`
- `selectDate`
- `openDatePicker`
- `selectSort`
- `resetFilter`
- `searchFilter`
- `onDatePickerChange`

## State branches
- item.imgUrl
- item.topicId
- locationError
- offline
- not (locationError  and  listState === 'error')  and  not bmShow  and  not selShow  and  not popVisible
- listState === 'error'
- listState === 'loading'
- listState === 'ready'  and  noCoordCount > 0
- merchantNodesRefreshing  and  merchantNodeCount
- listRefreshing  and  list.length
- pageError  and  list.length
- hasMore  and  (not pageError  or  pageErrorIsRefresh)
- hasMore
- selected.topicId
- activeDate === '1'
- activeDate === '2'
- activeDate === '3'
- activeSort === '1'

## List fields
- `imgUrl`, `id`, `sysCategoryList`, `name`, `topicId`, `latitude`, `longitude`, `address`, `startDate`, `endDate`

## Visible copy
- {{listState === 'ready' ? '全部 ' + list.length + ' 个结果' : '搜索结果'}}
- 活动加载失败
- 这一带还没有活动
- {{pageErrorIsRefresh ? '这次刷新没有成功' : '更多活动加载失败'}}
- {{selected.name || '活动'}}
- 筛选
- 关联主题路线
- 定位
- 正在更新商家节点…
- 正在更新地图结果…
- 查看活动详情
- 查看关联主题
- 商家发现
- 日期
- 今天
- 明天
- 选择日期
- 价格
- 最低区间
- 最高区间
- 排序
- 最近
- 重置
- 搜索

## Navigation
- navigateTo /pages/topic/index/index
- switchTab /pages/index/index

## API
- /api/activity/list
- /api/city/nodes
