# pages/search2/index

Title: 搜索

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 透明语义包装仅保留 C1 标题契约，不提供任何竖向间距。
- 搜索历史:2026-08-04 产品拍板,只走本地 storage(最近 10 条),不上后端、不建表。
- 结构已知的首屏加载走骨架,不写裸文案/虚线占位框(规范 §3.12,C01 文档 P0-D)
- 日期筛选
- 价格筛选
- 双向滑动价格滑块

## Actions
- `popShow`
- `onClearHistory`
- `onHotKeyClick`
- `onCategoryClick`
- `goMap`
- `selectDate`
- `openDatePicker`
- `selectSort`
- `resetFilter`
- `searchFilter`
- `onDatePickerChange`

## State branches
-  searchHistory.length
-  hotkeys.length
- item
- categoryLoading  or  categoryError  or  categoryList.length
- categoryLoading
- activeDate === '1'
- activeDate === '2'
- activeDate === '3'
- activeSort === '1'

## List fields
- `categoryName`

## Visible copy
- 搜索
- 类别加载失败
- 筛选
- 搜索历史
- 清空
- 推荐搜索
- 类别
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

## Navigation
- navigateTo /pages/search2/result/index
- navigateTo /pages/searchmap/index

## API
- /api/category/list
