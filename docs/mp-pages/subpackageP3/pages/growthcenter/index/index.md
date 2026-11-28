# subpackageP3/pages/growthcenter/index/index

Title: 成长中心

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `goLeaderboard`: opens navigateTo /subpackageP3/pages/growthcenter/leaderboard/index
- `goExplore`: opens switchTab /pages/index/index, navigateBack

## State branches
- growthAuthRequired  or  growthAccessDenied
- rankState === 'loading'  and  not rankLoaded
- me  and  me.rank
- not footprintEmpty
- overviewAvailable.center
- overviewState === 'loading'  and  not overviewLoaded
- (index < 2  and  overviewAvailable.center)  or  (index === 2  and  overviewAvailable.completed)  or  (index === 3  and  overviewAvailable.play)
- showBadges
- item.iconUrl
- item.unlockText
- badgeAnnouncement

## List fields
- `label`, `unit`, `iconUrl`, `initial`, `name`, `unlockText`

## Visible copy
- 成长中心
- {{growthAuthRequired ? '登录后查看成长记录' : '当前身份不能查看成长记录'}}
- 总积分榜
- 查看榜单
- 我的足迹
- 我的徽章
- 还没有点亮任何徽章
- 去探索

## Navigation
- navigateTo /subpackageP3/pages/growthcenter/leaderboard/index
- switchTab /pages/index/index

## API
- /api/growth/leaderboard
- /api/growth/center
- /api/play/growth
- /api/play/my-completed
