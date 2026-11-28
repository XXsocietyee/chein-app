# pages/templatedetail/topic-detail/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 2026-10-30 业主「不能只是占位」:主题模板没有封面时用城市 3D 图标做封面,与玩法模板详情同一套
- 「应用」与右边分享键同一套样式(V-24 业主「应用和旁边分享一样的样式」),点了直接复制进主题配置
- ===== 详情 =====

## Actions
- `useTemplate`
- `previewNode`
- `toggleOpening`

## State branches
-  cover
-  loading
-  loadError  and  not loading
- refusal
-  not loading  and  not loadError
-  official
-  activeTab === 'details'
-  gallery.length > 1
-  opening  or  chapters.length
-  opening
-  openingNeedMore  or  openingExpanded
-  item.no
-  item.text
-  stats.length
-  gallery.length
-  item.teaser
-  item.credit
-  medalName
-  medalImg
-  coverCredit
-  activeTab === 'capabilities'
-  summary.length
-  stops.length
-  item.no  or  item.name
-  stop.game
-  stop.gameIcon
-  stop.doText
-  stop.dur
-  deliveryRows.length

## List fields
- (none)

## Visible copy
- 主题模板没能打开
- 暂无玩法安排
- 官方
- 用这个模板
- 剧情
- 节点
- 通关勋章
- 走完全部节点时点亮
- 采用条件

## Navigation
- switchTab /pages/template/index
- navigateTo /pages/publish/fabu/index

## API
- /api/template/topic-template/info
- /api/media/asset/attribution
