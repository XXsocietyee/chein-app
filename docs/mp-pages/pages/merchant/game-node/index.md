# pages/merchant/game-node/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 2026-09-18 ✕统一裁决:打卡码弹层显示时页面导航退场,唯一出口是弹层✕/遮罩,不再双出口
- 可接待时当天操作排在须知前;未开放时仍在须知之后。两处内容相同。
- R9-38(用户裁决 C):暂停期间不做自动免费退,也不新增资金路径;退款统一走平台客服。

## Actions
- `confirmUnknownWrite`
- `retryUnknownWrite`
- `showLiveCheckin`
- `openPauseSheet`
- `openManualVerification`
- `scanSubmission`
- `openDeclineSheet`
- `acceptStation`
- `onChecklistToggle`
- `openServiceTime`
- `submitReady`
- `resumeStation`
- `onDeclineReasonTap`
- `submitDecline`
- `onPauseReasonTap`
- `submitPause`: says 不设备用方案，直接暂停？ / 玩家会看到本站暂停、暂停原因和预计恢复时间，不会被引导到其他节点；如需退款请联系平台客服。
- `onVerifyDecisionTap`
- `onRejectReasonTap`
- `submitVerification`

## State branches
- not checkinVisible
- writeState === 'unknown'
- canRetryUnknownWrite
- viewState === 'loading'
- stations.length > 1
- writeState not == 'unknown'  and  writeMessage
- station.playable
- station.canPause
- station.canVerify
- station.playerTask  or  playMode not == 'ROUTE'
- station.playerTask
- station.canAccept  or  station.canDecline
- station.canDecline
- station.canAccept
- station.canReady
- item.checked
- readyErrors.checklist
- readyErrors.capacity
- readyErrors.date
- readyErrors.time
- station.status === 'PAUSED'
- station.canResume
- not station.playable  and  (station.canPause  or  station.canVerify)
- item.replayed
- not recentReceipts.length
- recap
- fallbackOptions.length
- pauseDraft.playerMessage
- verifyDraft.decision === 'REJECT'
- checkinVisible

## List fields
- `checked`, `label`, `actionText`, `replayed`, `outcomeText`, `code`

## Visible copy
- 本站准备与运行
- 暂无本站任务
- 暂时不能查看本站
- 本站状态加载失败
- 本次进入页面后还没有已确认操作
- 拒绝节点邀请
- 暂停接待
- 核验游戏提交
- 服务时段
- 本站打卡码
- 操作结果待确认
- 确认操作结果
- 重试原操作
- 切换
- 接待容量
- 待核验
- 玩家状态
- 本站运行
- 出示打卡码
- 输入核验编号
- 扫码核验
- 这一站怎么接待
- 你要做的
- 玩家会做什么
- 不能说的
- 这三条会毁掉后面几站的体验 —— 主办方设计的剧情你看不到，也不需要看到。
- 主办方尚未配置本站任务，当前不要引导玩家开始。
- 节点邀请
- 拒绝邀请
- 接受邀请
- 准备清单
- 服务日期
- 准备备注（选填）
- 确认准备完成
- 暂停信息
- 暂停原因
- 预计恢复
- 备用方案
- 暂停期间如需退款请联系平台客服。
- 恢复接待

## Navigation
- reLaunch /pages/merchant/index/index

## API
- /api/merchant/chapter-node/live-checkin-code
