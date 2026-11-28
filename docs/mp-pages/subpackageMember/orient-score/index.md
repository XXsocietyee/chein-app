# subpackageMember/orient-score/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- PG-048:custom 导航 + 共享 cy-nav-bar / cy-page-title,与其它二级页一致

## Actions
- `chooseSession`
- `recover`
- `requestManualReview`: says 提交历史操作人工核对 / 将本局历史待办交给计分审核人员核对。登记不会重放原操作，也不会解除原待办。
- `resumeSync`: says 接着同步刚才的任务 / 已经算过的分不会重复计。确认结果前，先不能做新的操作。
- `sync`
- `settle`
- `loadLeaderboard`
- `openAppeal`
- `openDispute`
- `retry`
- `chooseAnother`
- `submitReview`

## State branches
- state === 'choosing'
- notice  or  pending
- pending
- pending  and  not pending.requestId  and  pending.kind not == 'STORAGE'
- pending.kind === 'SYNC'  and  pending.requestId
- score.settlement
- score.canSync
- score.pendingReviewCount not == '0'
- score.canSettle
- score.recoveries.length
- item.note
- boardState === 'error'
- boardState === 'ready'  and  board
- not board.list.length
- board.me
- not score.timeline.length
- item.reversesEntryId
- not score.appeals.length
- score.deadline
- not score.disputes.length
- score.canDispute
- canChoose
- entryId
- form === 'APPEAL'  and  not entryId

## List fields
- `phase`, `startedAt`, `sessionId`, `label`, `value`, `statusText`, `note`, `rank`, `elapsed`, `dimension`, `delta`, `running`, `reason`, `at`, `reversesEntryId`, `entryId`

## Visible copy
- 本局计分
- {{stateTitle || '计分加载中'}}
- 还没有计分记录
- {{form === 'APPEAL' ? '计分申诉' : '成绩争议'}}
- 选择要查看的本人对局
- 查看此局计分
- 查看结果
- 请人工核对
- 继续同步
- 结算结果
- 本局还没结算
- 同步已通过任务
- 结算本局
- 历史操作人工核对
- 本场榜单
- 榜单没加载出来，再点一次试试
- 本场暂无成绩
- 计分时间线
- 已撤销
- 申诉漏记任务
- 计分申诉
- 暂无计分申诉
- 成绩争议
- 暂无成绩争议
- 提出成绩争议
- 刷新计分
- 选择其他对局
- 申诉这一条计分
- 上一步还在确认中，稍后回来看结果
- 提交

## Navigation
- switchTab /pages/member/index/index

## API
- /api/orient/scoring
- /api/play/orient/session/current
