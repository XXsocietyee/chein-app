# subpackageJourney/pages/report/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `onStateCta`: opens switchTab /pages/index/index, navigateBack
- `openRank`
- `openMemory`
- `openSeats`: opens navigateTo /subpackageJourney/pages/seats/index
- `previewNodePhoto`
- `openSettle`: opens navigateTo /subpackageJourney/pages/settle/index
- `reload`

## State branches
- state === 'loading'
- stateCta
- eyebrow
- report.rankSub
- report.penaltyText
- report.rewardsText
- not report.legacy  and  report.runId
- registrationId
- report.nodes.length
- item.photoUrl
- item.mode
- report.finished
- rankOpen
- memoryState === 'loading'
- memory.participants
- item.showDay
- item.text
- item.pic

## List fields
- `photoUrl`, `name`, `mode`, `scoreText`, `showDay`, `day`, `time`, `text`, `pic`

## Visible copy
- {{report && report.legacy ? '主题记录' : '本局战报'}}
- 加载中
- 榜单
- 本局回忆
- 这一局还没有回忆
- 完成节点
- 用时
- 解谜分
- 名次
- 提示扣减
- 主题背包
- 同行席位
- 节点
- 结算
- 分享
- 刷新结果

## Navigation
- switchTab /pages/index/index
- navigateTo /subpackageJourney/pages/settle/index
- navigateTo /subpackageJourney/pages/seats/index

## API
- (none)
