# pages/play/merchant/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 第十二轮 k2(p1 N-4):只能从游玩页进,链接直达给「链接已失效 · 返回」
- F08:扫码到店与拍现场凭证是「我已到店」之外的另两种方式,收在「更多」里
- P1-9:这家店的供给已退出或补位中 —— 不再给「我已到店 / 出示核销码」,只说明状态
- 每日名额用完或没到开始日期:显示服务端给的那句话(与柜台核销被拒同一句),这时不出码
- BL-89:已核销分支内照「地址」同款按钮加「评价安全感受」;原「已核销」不变,资格由后端判定

## Actions
- `goBack`: opens navigateBack /pages/play/index, navigateBack
- `revokeMerchantConsent`
- `openMap`
- `closeSheets`
- `onGamePick`
- `retryGameReadback`
- `submitGame`
- `closeGame`
- `taskGoPhoto`
- `closeTaskCard`
- `moreScan`
- `morePhoto`
- `retryProofReadback`
- `openMore`
- `arriveHere`: says 用一次位置确认你到店了
- `openVerifyCode`
- `openSafetyRating`

## State branches
- notFound
- heroImg
- node.openText
- node.arrived  and  node.photoDesc
- node.arrived  and  node.rule
- feedback
- merchantConsent === 'AGREE'
- node.perk  and  node.perk.name
- node.perk.redeemRule
- node.address
- game.show  or  task.show  or  more.show
- game.show
- not game.done
- node.options
- game.errText
- game.receipt === 'unknown'
- task.show
- node.rule
- more.show
- not node.arrived
- node.arrived  and  not node.selfReported
- degradedMessage
- receipt not == 'unknown'  and  not node.done  and  (not node.arrived  or  not node.selfReported)
- receipt === 'unknown'
- node.merchantId

## List fields
- (none)

## Visible copy
- 链接已失效
- 营业
- 现场
- 现场记录
- 我已到店
- 拍摄现场凭证
- 商家核销
- 现场参考
- 已到店待核销
- 每小时接待
- 预计等待（分）
- 当前门店授权
- 本店权益
- 商家信息
- 导航
- · 再确认一次
- 到店任务
- 稍后再拍
- 扫描门店码
- 拍摄到店凭证
- 取消
- 地址
- 更多
- 结果待确认 · 点这里确认
- 门店调整中
- 评价
- 已核销

## Navigation
- switchTab /pages/index/index
- reLaunch /pages/play/index

## API
- /api/play/photo
- /api/play/answer
- /api/play/arrive
- /api/play/checkin
- /api/play/nodes
- /api/compliance/consents
- /api/compliance/consents/latest
