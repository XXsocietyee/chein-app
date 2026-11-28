# pages/activity/official-organizer/index

Title: 主办控制台

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 发布活动(后端 schedule):仅草稿;发布检查阻塞项必须清零
- 暂停 / 恢复:暂停四项 = 预设选项 + 补充文字,合成后按文本提交
- PG-016:签到出勤只在控制台放行(phase ready)后渲染,随主题根节点与滚动区走

## Actions
- `copyCommandRequestId`
- `queryCommand`
- `retryCommand`
- `cancelCommand`
- `acknowledgeCommand`
- `onAction`
- `onPickPreset`

## State branches
- recoveryShown
- commandRecovery.requestId
- commandRecovery.state === 'UNKNOWN'
- commandRecovery.state === 'APPLIED'  or  commandRecovery.state === 'REJECTED'  or  commandRecovery.state === 'CANCELLED'
- phase === 'loading'
- refreshing
- view.paused  and  view.pausedReason
- not view.paused  and  view.resumeNote
- result
- result.tone === 'success'
- check.known
- check.pass
- not avail.schedule.enabled
- view.paused
- formError.action === 'resume'
- not avail.resume.enabled
- formError.action === 'pause'
- not avail.pause.enabled
- phase === 'ready'

## List fields
- (none)

## Visible copy
- 主办控制台
- 正在确认主办身份
- 只有本场主办方可以使用控制台
- 控制台加载失败
- 还不能提交
- 复制请求号
- 查询原请求
- 按原输入重试
- 终止尚未执行的请求
- 终止只针对未执行的原请求；已经提交的业务不会撤销。
- 确认结果
- 正在读取平台最新记录…
- 发布活动
- 通过发布检查后对报名可见。
- 发布检查已通过。
- 发布检查未通过，需先处理：
- 发布检查结果没读到，下拉刷新后再试。
- 暂停与恢复
- 恢复活动
- 暂停活动

## Navigation
- redirectTo /pages/activity/official-mine/index

## API
- /api/official/events/
- /api/official/my-published
