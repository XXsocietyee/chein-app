# subpackageJourney/pages/settle/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 1 总览:奖杯插图 + 闪光,已通关 / 主题名 / 本关名次 / 两格(分数 · 节点);全是战报事实,没有的格子不出
- R4 完局优惠卡:服务端有可售的通行证 / 城市包 / 时限通票才出;名称与价格原样取服务端
- 2 排行榜:导航栏以下的近全屏弹层(业主「全屏弹窗 高一点不超过微信导航栏」);口径只留 全体 / 队内
- 3 评价:五颗金星依次点亮,点星后出标签片;空提交红字写在字段下面
- 微信分享卡片图:同一版式画在隐藏画布上(onShareAppMessage imageUrl),不另出存图按钮
- 评价已提交:居中弹窗(proto pop-rated)

## Actions
- `openOffer`
- `pickStar`
- `toggleTag`
- `goRank`
- `done`
- `next`
- `submitRate`
- `skipRate`
- `goShare`

## State branches
- state === 'ready'
- state not == 'ready'
- step === 'overview'
- report.rankSub
- report.scored
- report.assistedCount > 0
- report.startModeText
- offer
- stars
- rateError
- report.cover
- shareCard.kicker
- shareCard.meta
- thanks

## List fields
- `on`, `label`

## Visible copy
- 结算
- 本关
- 分数
- 节点
- 辅助完成
- 开局
- 这一局怎么样？
- 城瘾
- 看排行榜
- 完成
- 评价与分享
- 跳过
- 分享
- 谢谢
- 去分享

## Navigation
- (none)

## API
- /api/topic/info-to-user
