# pages/activity/official-mine/index

Title: 我发布的

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `openEvent`: opens navigateTo /pages/activity/official-detail/index
- `openOrganizer`: opens navigateTo /pages/activity/official-organizer/index
- `openBroadcastStats`: calls /api/official/broadcast/{id}/stats
- `recoverBroadcast`: calls /api/official/broadcast/{id}/recover; says 安全恢复原投递 / 只会按原收件人恢复，结果不明或历史待核的不会重发。

## State branches
- loading  and  not hasLoaded
- refreshing
- not events.length
- item._isV2
- not broadcasts.length
- item._canRecover

## List fields
- `id`, `_title`, `_st`, `_city`, `_isV2`, `_mode`, `_aud`, `_canRecover`

## Visible copy
- 我发布的
- 发布记录加载失败
- 还没发过活动
- 还没发过通知
- 正在更新发布记录…
- 主办控制台 · 发布 / 暂停 / 恢复
- 安全恢复原投递

## Navigation
- redirectTo /pages/activity/list/index
- navigateTo /pages/activity/official-detail/index
- navigateTo /pages/activity/official-organizer/index

## API
- /api/official/my-published
- /api/official/broadcast/{id}/stats
- /api/official/broadcast/{id}/recover
