# pages/activity/official-inbox/index

Title: 官方活动邀约

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `act`

## State branches
- loading
- refreshing
- item._roleNote
- item._capacity
- item._paused
- item.responsibilitySummary
- actionError  and  actionErrorPartyKey === item._partyKey
- item.status==='INVITED'
- item.partyType==='OFFICIAL' and item.role==='ORGANIZER'
- actionBusyPartyKey === item._partyKey

## List fields
- `status`, `_status`, `_roleNote`, `_role`, `_window`, `_capacity`, `_paused`, `responsibilitySummary`, `partyId`

## Visible copy
- 官方活动邀约
- 邀约加载失败
- 暂无待处理的活动职责
- 这次操作没有完成
- 正在同步最新邀约…
- 要换主办，先邀请对方接受，再由你转交
- 正在提交，请稍候

## Navigation
- (none)

## API
- /api/official/v2/party-inbox
- /api/official/v2/organizer-invites/{id}/accept
- /api/official/v2/organizer-invites/{id}/decline
- /api/official/v2/parties/{id}/
