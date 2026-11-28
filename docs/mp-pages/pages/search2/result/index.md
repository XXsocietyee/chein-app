# pages/search2/result/index

Title: 搜索结果

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- owner 10-22:每次打开都让卡片逐张飞进来(回到本页重挂结果,自然重播)

## Actions
- `goResult`
- `loadMoreContent`: calls /api/search/unified
- `runSearch`

## State branches
- clubSearchDenied
- showSearchSkeleton  and  not visibleResults.length
- not keywordEditing  and  not searchLoading  and  not contentLoading  and  not contentError  and  not searchError  and  not visibleResults.length
- contentError
- visibleResults.length
- item.type === 'topic'
- item.cover
- item.tags.length
- contentEnabled
- contentHasMore  and  not contentError

## List fields
- `id`, `sceneId`, `path`, `title`, `cover`, `detail`, `tags`, `cardServiceTag`, `cardServiceText`, `cardAddress`, `cardHours`, `cardCover`, `cardLogo`, `cardCityRole`, `cardDescription`, `cardStatus`, `cardCategoryName`, `clubCard`, `tplRow`, `typeLabel`, `art`, `icon`

## Visible copy
- 没能完成搜索
- 没有找到
- 主题
- 查看
- 加载更多
- 没有更多了
- 重新搜索

## Navigation
- (none)

## API
- /api/search/unified
