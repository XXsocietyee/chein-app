# pages/coop/invite-detail/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- p2 F-9:缺参不是加载失败,不能挂 load-failure 留白;只给原因标题 + 一个返回
- 行内错误走统一组件承接(U6:裸错误文案必须带恢复出口;这里是说明态,没有可重试的动作)
- 走查 v2 R03:受邀商家要能一路点进去看整个主题、具体章节与节点,才知道邀的是什么
- 联系方式给不给由后端定(§3.8 只在已接受时下发)。没下发就照实说明,不留空、也不假装有
- CU-M-90:内部条款号(§3.8)只留在上面那条注释里,用户可见文案不出现
- 保证金单独给强调色:它是唯一一条要掏钱的
- BL-103:对方近 90 天履约信用(POST /api/coop/credit,只读);样本为 0 或读不到不展示
- CU-C-27:互评一次性(后端「已评价过该合作」),评过就回读成「已评价 ★N」,不再给空白评分面板
- 第十二轮 k6(p2 N-5):删去申报浮层的结算说明句:引流型合同不结算,标题「申报本次供给」已说清要做什么

## Actions
- `openTopicDetail`: opens navigateTo /pages/topic/index/index
- `copyPhone`
- `openAcceptedProject`: opens navigateTo /pages/topic/merchantinfo/merchantinfo
- `contactPartner`: calls /api/coop/contact; opens navigateTo /subpackageB/pages/im/chat/index
- `openPerkPick`: calls /api/coop/perk-template/list, /api/coop/perks/list
- `reviewCoop`
- `cancelAccepted`: says 取消合作 / 锁价开卖前可取消；锁价后需联系客服协商。
- `explainCancelLocked`
- `reject`
- `accept`
- `withdraw`
- `goDeposit`: opens navigateBack
- `togglePerk`
- `submitPerks`: calls /api/coop/perks/attach

## State branches
- state === 'loading'
- actionReceipt
- actionError
- invite.cover
- invite.timeText
- invite.countdownText
- invite.topicId
- invite.viewerPartyName
- invite.partnerContact  or  invite.status not == 1
- invite.partnerContact
- invite.partnerPhone
- invite.supplyStationText
- invite.slotText
- partnerCredit
- invite.message
- invite.handleReason
- not invite.message  and  not invite.handleReason
- inputKind
- draftError
- invite.status === 1  and  not invite.legacyReadonly
- projectActionVisible
- box === 'received'  and  invite.toType === 'merchant'
- (box === 'received'  or  invite.toType === 'merchant')  and  myReviewStars
- reviewVerifying
- not invite.termsFrozen
- invite.termsFrozen
- invite.legacyReadonly
- depositActionVisible
- perkState === 'loading'
- not perkTemplates.length

## List fields
- `checked`, `name`, `typeText`

## Visible copy
- 协作详情
- 这条邀约不在当前列表里了
- 协作详情加载失败
- 这个操作没完成
- 申报本次供给
- 常备权益加载失败
- 还没有常备权益
- 这次合作打几分
- 主题详情
- 合作条款
- 联系方式
- 复制
- 邀约已结束，无法联系对方
- 合作双方
- 分润
- 核销据点
- 席位
- 保证金
- 留言
- 还没有留言。
- 合作操作
- 进入项目
- 联系合作方
- 申报供给
- 已评价
- 评价
- 确认中…
- 取消合作
- 历史商家节点邀约仅供查看
- 拒绝
- 接受合作
- 撤回邀约
- 去缴纳保证金

## Navigation
- navigateTo /pages/topic/merchantinfo/merchantinfo
- navigateTo /pages/topic/index/index
- navigateTo /subpackageB/pages/im/chat/index
- redirectTo /pages/coop/list/index

## API
- /api/coop/list
- /api/coop/invite/read
- /api/coop/credit
- /api/coop/review/summary
- /api/coop/handle
- /api/coop/contact
- /api/coop/perk-template/list
- /api/coop/perks/list
- /api/coop/perks/attach
- /api/coop/review/save
