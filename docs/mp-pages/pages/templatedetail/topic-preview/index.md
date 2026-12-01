# pages/templatedetail/topic-preview/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 扇形卡堆：左右滑切换，点最前面那张翻面

## Actions
- `tapCard`
- `goDetail`: opens navigateTo /pages/templatedetail/topic-detail/index
- `useTemplate`

## State branches
-  loading
-  errorRefused
-  cover
-  item.foot
-  intro.desc  or  intro.chapters.length
-  intro.desc
-  item.guide

## List fields
- (none)

## Visible copy
- 查看详情
- 用这个模板

## Navigation
- switchTab /pages/template/index
- navigateTo /pages/publish/fabu/index
- navigateTo /pages/templatedetail/topic-detail/index

## API
- /api/template/topic-template/info
