# subpackageP3/pages/growthcenter/leaderboard/index

Title: 完整排行榜

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- L09-140:wx:key 只对列表生效 ⇒ 用单元素列表让切榜时整块重挂、重放入场
- PODIUM
- 2nd
- 1st
- 3rd
- list rows 4+
- my highlighted row:只在我不在上面榜单里时钉在末尾(view-model.shouldPinMe)

## Actions
- (no tap handlers)

## State branches
- not top3[0]
- errorMsg
- top3[1]
- top3[1].avatarUrl
- top3[0]
- top3[0].avatarUrl
- top3[2]
- top3[2].avatarUrl
- item.avatarUrl
- item.isMe
- me
- me.avatarUrl

## List fields
- `rank`, `bg`, `avatarUrl`, `memoji`, `initial`, `isMe`, `name`, `scoreText`

## Visible copy
- 完整排行榜
- {{boardAccessDenied ? '当前内容无法查看' : '排行榜加载失败'}}
- 这张榜还没有人上榜

## Navigation
- switchTab /pages/index/index

## API
- /api/growth/leaderboard
