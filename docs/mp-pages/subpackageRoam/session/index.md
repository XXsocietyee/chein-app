# subpackageRoam/session/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 深链兼容壳：PR 600 正文只在 scene-roam-session，页面另保留分享卡工具链。
- 深链页专用分享卡；站内弹窗继续由五宿主的 share 事件契约承接。

## Actions
- `retryShareLink`
- `saveShareCard`
- `closeShare`

## State branches
- sharedState
- sharedState === 'loading'
- geo  and  share.drawing  and  not share.mapImage
- share.drawing
- not share.mapImage
- share.mapImage
- not geo
- share.error
- share.linkReason
- share.linkReason not == 'private'

## List fields
- (none)

## Visible copy
- 本次漫游
- 这条足迹无法打开
- 这条足迹已不再公开
- 分享足迹卡
- 正在生成足迹卡
- 正在打开朋友分享的足迹
- 这次没有记录到轨迹
- 探索度
- 处到达
- 城瘾 · CityFog
- 重试
- 保存到相册
- 微信分享
- 返回本次漫游

## Navigation
- switchTab /pages/roam/index

## API
- (none)
