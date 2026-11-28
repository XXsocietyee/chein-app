# pages/coop/list/index

Title: 协作邀请

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 商家侧协作域:主题必须覆盖导航、标题、正文与弹层，而不是只挂在正文内层。
- 本域是商家/主理人之间的协作(协作邀请 / 候选池 / 保证金),不是玩家面。
- 全站合作只有「收到的 / 我发出的」两个入口;合作池已收编:申请带队在俱乐部详情「可对接的活动」。
- CU-C-75:从某个主题的「查看收到的申请」进来时,先把范围说清楚(并给回到全局的出口)
- 收到的:别人发给我的协作邀约 + 别人对我主题的俱乐部申请(一条请求 = 一条记录)
- 收到的这一路单独报错:只在「收到的」说事,不把池子请求的错误顶到「我发出的」tab 上
- 保证金退款重试:涉资链路状态未知时的兜底入口,与已接受卡的无条件动作分开渲染
- 申请只表意向不成单(§3.6):接受 = 回一张带条款的正式邀约,拒绝 = 婉拒(对方可再申请)
- 承接报名候选(商家报名承接我主题的节点,跨主题聚合):确认占槽
- 报名是意向不是报价:确认只占槽,不生成合作单;条款随之后的邀约走(§3.6)
- 第十二轮 k4(j2 N-01):已中标还没发带条款邀约的,这里随时能补发
- 官方邀约(平台→商家),原合作中心「邀约我的」tab 收编至此
- 邀约提醒订阅须在点击手势内请求;空列表时更需要,所以不挂列表条件
- 我发出的:我发出的协作邀约 + 我提交的俱乐部带队申请
- 我发出的这一路单独报错:收到的池子请求失败不得在这里顶牌
- 同理:发件箱这一路/邀请列表失败时不许落「还没有发出…」

## Actions
- `clearTopicFilter`
- `load`: calls /api/coop/list
- `goChapterRecord`
- `loadApplies`: calls /api/coop/pool/received, /api/coop/pool/mine
- `goInviteDetail`
- `copyPartnerPhone`
- `rejectReceived`
- `acceptReceived`
- `payDeposit`: says 支付结果待确认 / 请勿重复缴纳，稍后刷新合作列表查看保证金状态
- `retryDepositRefund`: calls /api/coop/deposit/refund/retry
- `declineApply`: calls /api/coop/pool/decline; says 拒绝申请 / 拒绝「
- `replyApplyInvite`
- `loadReceivedRegs`: calls /api/coop/candidates/received
- `confirmReg`: calls /api/coop/candidates/confirm; says 确认候选 / 确认该商家占住这个地点？同地点其他待调配报名将自动落选。\n确认后需再向他发出带条款的合作邀约，他接受才成合作单。 / 已占位，接着发邀约 / 现在给「
- `goTermsInvite`
- `rejectOfficialInvite`: says 拒绝邀约
- `acceptOfficialInvite`: says 确认接受邀约
- `loadOfficialInvites`: calls /api/official/merchant-invites
- `cancelSent`: says 取消邀请 / 对方还没处理，取消后这条邀约作废。
- `goInviteOthers`
- `withdrawApply`: calls /api/coop/pool/withdraw; says 撤回申请 / 撤回后商家将不再看到这条申请，之后可重新申请。
- `switchToReceived`

## State branches
- listState === 'login'
- topicScopeText
- actionReceipt
- actionError
- listRefreshing
- listErrorText  and  listState === 'ready'
- chapterState === 'loading'
- chapterError
- tab===0
- listState === 'loading'
- receivedApplyState === 'loading'
- receivedApplyErrorText
- item.identityError
- item.partnerName
- item.viewerPartyName
- item.topicImgUrl  or  item.topicCover
- item.dateText
- item.termsText
- item.supplyStationText
- item.partnerContact
- item.partnerPhone
- item.depositDueText
- item.message
- item.status===0  and  not item.decisionReady
- item.status===0  and  item.decisionReady  and  not item.legacyReadonly  and  not item.identityError
- item.status===1  and  not item.legacyReadonly  and  not item.identityError
- item.depositOwed
- item.depositRefundPending  and  not item.legacyReadonly  and  not item.identityError
- item.peerText
- item.status===0

## List fields
- `rowKey`, `topicName`, `statusText`, `chapterName`, `inviteId`, `identityError`, `badgeTone`, `badgeIcon`, `partnerName`, `viewerPartyName`, `dateText`, `typeText`, `termsText`, `supplyStationText`, `supplyStationNote`, `partnerContact`, `partnerPhone`, `depositDueText`, `message`, `id`, `depositOwed`, `peerText`, `subText`, `applyId`, `clubName`, `scope`, `clubId`, `topicId`, `linkedInviteId`, `auditText`, `topicTitle`, `logo`, `name`, `meta`, `placeText`, `memberId`, `cover`, `titleText`, `actionable`, `reward`, `canWithdraw`

## Visible copy
- 协作邀请
- 登录后查看协作邀请
- 操作未完成
- 章节承接记录未完整更新
- 当前身份不能查看协作邀请
- 协作邀请加载失败
- 邀约信息待确认
- 邀请信息不完整
- 还没有收到协作邀请
- 还没有发出协作邀请
- 看全部
- 正在刷新协作邀请…
- 重试
- 正在加载章节承接记录…
- 正在加载带队申请…
- · 复制
- 查看合作
- 回邀约
- 查看合作详情
- 正在加载承接报名…
- 发邀约
- 来自 平台
- 对方已拒绝，可再邀其他商家。
- 再邀别人
- 去收到的确认

## Navigation
- (none)

## API
- /api/coop/list
- /api/merchant/chapter-application/owner-mine
- /api/merchant/chapter-application/mine
- /api/coop/pool/received
- /api/coop/pool/mine
- /api/coop/candidates/received
- /api/official/merchant-invites
- /api/coop/handle
- /api/coop/pool/withdraw
- /api/coop/pool/decline
- /api/coop/candidates/confirm
- /api/coop/deposit/status
- /api/coop/deposit/create
- /api/coop/deposit/refund/retry
