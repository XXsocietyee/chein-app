# pages/club/topic-detail/index

Title: 活动详情

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- ① Hero + 标题区:整块按 Figma 绝对坐标排,高度固定 1044rpx(设计 522px)
- D12(2026-11-12 设计评审):没有封面就整块不出,标题区上提到导航下面,不再留一大块深色空地
- ③ 未通过原因(仅 H2)
- ④ 核销(H4 / H5 / H6)
- ⑤ 主题
- ⑥ 接下来(场次)
- ── 导演台(施工文档 §5.4:game-director 那一整页已删,十张卡收编到这里)──
- D1 准备中:准备总览整段。只在「准备中」态出,其余状态它没有意义。
- C-09 第三轮:与页面同一左右留白;开始活动只留底栏那一颗,卡内主键不出(primary-text 置空)。
- 收编时别把这两句丢了:它们各自挡着一个误读。
- D9 已结束:复盘/漏斗/榜单。
- §5-断6:没场次时主键换成「去开场」,原因就地写出来 —— 不留点了没反应的死入口
- ⑦ 固定底部条
- 第十二轮 k4(j2 N-04):开始活动被拒的原因贴在按钮上方,不再只印在队伍进度下面看不见的地方
- D2 结束确认:T2 居中确认,无顶栏无 ✕,只能点按钮(施工文档 §5.4)。
- D4 章节控制 / 手动解锁
- C-04(2026-11-02 用户):放行原因选填。组件本身没有输入位,靠 slot 补;填了进审计记录。
- D5 队伍进度 / 队伍协作
- D7 定向广播
- D8 现场事件(商家暂停 / 兜底 / 驳回)
- 不再拿「还在售卖」当出现条件:已经下架的主题照样可能有已付款未核销的票要退
- 1121:未确认的行自己就写着「未确认，暂无联系方式」,底部那句同义说明撤掉
- CU-C-76:两种「不能发」要说清是哪一种 —— 文案由投影的原因码算好(broadcastDisabledText)
- Figma J5 结束主题确认(T2 居中)。组件只摆样子,请求在宿主。

## Actions
- `onQuickAction`
- `goLedger`: opens navigateTo /pages/club/enroll/index
- `goStory`: opens navigateTo /pages/club/topic-story/index
- `goEventOps`: opens navigateTo /pages/club/event-ops/index
- `onReconcileUnknownWrite`
- `retryUnknownWrite`
- `openOpsTimeSheet`
- `openGenericOps`
- `closeGenericOps`
- `confirmGenericOps`
- `openPlanFallback`
- `goStationMerchants`
- `openManualUnlock`
- `openTeamSheet`
- `openRoleSheet`
- `openIncidentSheet`
- `onToggleLeaderboard`
- `copyRecap`
- `goRules`
- `onPrimary`
- `closeTakeoverRole`
- `confirmTakeoverRole`
- `openEndSession`
- `goEditTopic`: opens navigateTo /pages/publish/fabu/index
- `goPricing`: opens navigateTo /pages/topic/pricing/index
- `goChapterApplications`: opens navigateTo /pages/topic/merchantinfo/merchantinfo
- `openEndTopic`
- `copyPhone`
- `onCustomerFilter`
- `callCustomerRow`
- `goBroadcast`
- `closeOpsTimeSheet`
- `confirmOpsTime`: calls /api/club/lead/edit-ops; says 集合时间已更新
- `onSessionPick`: opens navigateTo /pages/club/event-ops/index

## State branches
- loadError  or  not loaded
- loadError  and  (missingParam  or  loadRefusal)
- topic.cover
- topic.merchantLogo
- topic.verifyModeText
- showReject
- not (directorActive  and  statusKey === 'ended')
- showVerify
- sessions.length
- canManageSessions
- item.kindText
- directorActive
- loadState === 'loading'
- writeLocked  or  writeState === 'storage-error'
- writeState === 'unknown-write'
- canRetryUnknownWrite
- directorActive  and  loadState === 'ready'  and  opsTimeAvailable  and  statusKey not == 'ended'
- directorActive  and  loadState === 'ready'  and  genericOpsKnown  and  genericOpsActions.length
- genericOpsTeams
- genericOpsAction === 'QUEST_GUIDE'  or  genericOpsAction === 'STAFF_MANUAL_SIGN'  and  genericOpsDraft.signedAction === 'QUEST_GUIDE'
- item.options.length
- genericOpsError
- directorActive  and  loadState === 'ready'  and  planFallbackKnown
- planFallbackAvailable
- planFallbackResult
- statusKey === 'preparing'
- statusKey === 'preparing'  and  merchantHoldBlocked
- directorActive  and  loadState === 'ready'  and  stations.length === 0
- directorActive  and  canUnlockChapter
- directorActive  and  loadState === 'ready'  and  (canUnlockChapter  or  directorTeamRows.length  or  (canAssignRoles  and  roleMemberRows.length)  or  incidentRows.length)

## List fields
- `key`, `label`, `disabled`, `icon`, `value`, `text`, `whenText`, `whoText`, `etaText`, `kindText`, `id`, `title`, `optionLabels`, `optionIndex`, `boolean`, `multiline`, `maxLength`, `initial`, `merchantName`, `stationName`, `contactText`, `phone`, `tone`, `displayName`, `timeText`, `phoneText`, `phoneCallable`, `statusCode`, `statusText`, `verifyText`, `dateText`, `countText`, `rows`

## Visible copy
- {{loadRefusal || '链接已失效'}}
- 活动无法打开
- 导演台读取失败
- 网络连接失败
- 还没有可管理的活动局
- 准备总览
- 节点状态
- 队伍进度
- 开始准备后显示节点状态
- 暂无榜单记录
- 活动复盘
- 完成情况
- 榜单
- 节点完成
- 结束这场活动？
- 结束后不能再核销、不能再改队伍与角色；已产生的结算事实会保留。此操作不可撤销。
- 队伍协作
- {{ roleDraft.memberName ? '角色分配 · ' + roleDraft.memberName : '角色分配' }}
- 选择成员
- 分配角色
- 角色接管
- 定向广播
- 现场事件
- 处理方式
- 更多
- 暂时不能查看主题设置
- 主题设置获取失败
- 商家
- {{merchantDeniedReason || '商家信息获取失败'}}
- 商家信息获取失败
- 这个主题还没有承接商家
- 报名参与者
- 报名名单获取失败
- {{customerFilter ? '这一档还没有人' : '还没有人报名'}}
- 报名趋势获取失败
- 还没有带参与日期的报名
- 修改集合时间
- 退出与暂停规则
- 选择场次
- 默认结局收尾

## Navigation
- navigateTo /pages/club/topic-story/index
- navigateTo /pages/club/event-ops/index
- navigateTo /pages/club/enroll/index
- navigateTo /pages/club/detail/index
- navigateTo /pages/club/settlement/index
- navigateTo /pages/club/group-code/index
- navigateTo /pages/publish/fabu/index
- navigateTo /pages/topic/pricing/index
- navigateTo /pages/topic/merchantinfo/merchantinfo
- switchTab /pages/index/index

## API
- /api/club/crm/topic-manage-stats
- /api/topic/info-to-user
- /api/club/lead/edit-ops
- /api/club/recruit/overview
- /api/club/crm/topic-customers
- /api/registration/count_by_date
- /api/club/topic-setting/end
- /api/club/topic-setting/detail
- /api/club/topic-setting/save
