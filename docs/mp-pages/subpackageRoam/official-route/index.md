# subpackageRoam/official-route/index

Title: 线路详情

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `openNode`

## State branches
- state === 'loading'
- route.cover
- not route.nodes.length
- item.address
- item.stayText
- item.img

## List fields
- `order`, `name`, `address`, `stayText`, `img`

## Visible copy
- {{route.name || '线路详情'}}
- 线路加载失败
- 这条线路不存在或已下架
- 这条线路还没有节点

## Navigation
- switchTab /pages/roam/index

## API
- /api/preset/route/info
