# subpackageA/pages/infomation/infomation

Title: 城瘾玩法

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 主张句:粗细混排(细体承接语 + 粗体主张)。层级低于上面的页标题,不抢 H1。
- 三种玩法:说明 + 各自真实入口
- 现成玩法:精选前 N 个,不分页、不做成完整列表(完整列表在发布广场)
- PG-085:不可用条目直接不显示,不再以「即将上线」/「未命名条目」灰行占位
- nodata 此前只在 JS 里算,WXML 从没消费 ⇒ 列表为空时零反馈(C03-R1 修过,别回退)
- 玩法详情 = 三级 ⇒ 页内弹窗,由本页托管;关闭回列表而不是回设置。

## Actions
- `goMode`
- `goTemplateDetail`: opens navigateTo /pages/templatedetail/templatedetail
- `goTemplateSquare`: opens switchTab /pages/template/index
- `goToDetail`

## State branches
- tplLoading
- item.imgUrl
- docsState === 'loading'
- item.usable
- nodata
- sceneCurrent  and  sceneCurrent.id === 'settings-how-to-play-detail'

## List fields
- `icon`, `name`, `key`, `id`, `imgUrl`, `_initial`, `title`, `description`, `_usedText`, `usable`

## Visible copy
- 城瘾玩法
- 现成玩法加载失败
- 还没有上架的现成玩法
- 玩法文档加载失败
- 暂无玩法说明
- 去看看
- 现成玩法
- 开始
- 更多玩法
- 玩法文档

## Navigation
- redirectTo /pages/shezhi/shezhi
- navigateTo /pages/templatedetail/templatedetail
- switchTab /pages/template/index

## API
- /api/template/homeData
- /api/common/infomation_list
