# subpackageJourney/pages/seats/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 1 主题头 + 以谁身份游玩
- 2 一起玩的人 N/M:头像(买家)+ 已领席位号 + 虚线空位;一人票不出
- 3 怎么玩:服务端 choices,≥2 席才出;服务端只给一种玩法时整宽一张卡,不画单选

## Actions
- `onEditMe`: opens navigateTo /pages/gerenziliao/gerenziliao
- `onOpenInvite`
- `onSeatTap`
- `onGoStart`
- `onCancel`

## State branches
- state not == 'ready'
- head
- head.cover
- me  and  me.name
- lobby.showParty
- lobby.canInvite  or  lobby.invited.length
- item.avatar
- item.kind === 'me'
- lobby.multi  and  tiles.length
- item.reason  or  item.sub
- playUrl
- lobby.showParty  and  (lobby.invited.length  or  actionError)
- actionError
- lobby.invited.length
- item.expires
- item.canCancel

## List fields
- `kind`, `tappable`, `no`, `label`, `avatar`, `initial`, `name`, `icon`, `expires`, `canCancel`, `invitationId`

## Visible copy
- 开局大厅
- 编辑
- 一起玩的人
- 邀请
- 房主
- 怎么玩
- 去起点
- 撤回

## Navigation
- switchTab /pages/index/index
- navigateTo /pages/gerenziliao/gerenziliao

## API
- /api/topic/info-to-user
- /api/user/info
