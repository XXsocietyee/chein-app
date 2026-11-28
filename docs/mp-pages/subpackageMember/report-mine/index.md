# subpackageMember/report-mine/index

Title: 我的举报

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `openDetail`: opens navigateTo /subpackageMember/report-detail/index
- `loadMore`

## State branches
- state === 'loading'
- not rows.length
- item.createText
- item.etaText
- hasMore

## List fields
- `id`, `targetText`, `reasonText`, `stageText`, `stageTone`, `createText`, `etaText`

## Visible copy
- 我的举报
- 举报记录加载失败
- 还没有举报记录
- {{tab === 'decided' ? '还没有已出结论的举报' : '没有处理中的举报'}}
- 加载更多
- 已经到底了

## Navigation
- navigateTo /subpackageMember/report-detail/index
- switchTab /pages/member/index/index

## API
- /api/community-trust/reports/mine
- /api/community-trust/reports/taxonomy
