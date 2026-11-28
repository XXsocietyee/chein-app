# subpackageJourney/pages/landing/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 同行两端：邀请人 ↔ 你，连线上的光点表示「一起」；领到席位后右侧换成席位号

## Actions
- `onMode`
- `onPrimary`
- `onBrowse`: opens switchTab /pages/index/index

## State branches
- state not == 'ready'
- inviter  and  inviter.avatar
- seatNo
- inviter
- title
- tiles.length
- tiles.length > 1
- item.reason  or  item.sub
- activeTile  and  activeTile.rules.length
- facts.length
- primary  or  actionError
- primary
- actionError

## List fields
- `key`, `name`, `icon`, `k`, `v`

## Visible copy
- 怎么玩
- 先逛逛

## Navigation
- switchTab /pages/index/index
- navigateTo /pages/play/index

## API
- (none)
