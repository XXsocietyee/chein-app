# subpackageMember/points-history/index

Title: 积分明细

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `loadMore`

## State branches
- state === 'loading'
- filterEmpty
- item.afterText
- hasMore

## List fields
- `reason`, `timeText`, `deltaText`, `afterText`

## Visible copy
- 积分明细
- 积分明细加载失败
- 还没有积分记录
- {{filter === 'income' ? '还没有获得积分的记录' : '还没有使用积分的记录'}}
- 加载更多
- 已经到底了

## Navigation
- switchTab /pages/member/index/index

## API
- /api/points/list
