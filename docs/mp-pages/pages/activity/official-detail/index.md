# pages/activity/official-detail/index

Title: 活动详情

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 集合与联系 / 到场签到(原型 B T-38 / T-39):放在页面内容里,不挂在根节点之外
- 第十二轮 k2(p1 N-3):集合与签到只有 V2 赛事有;轻量发布的 V1 不渲染,不再出常驻「加载失败 · 重试」
- F22:集体进度区始终保留;只有真的配置了合法集体券才承诺「达标发放」,否则如实说明不承诺。
- 主办入口:仅当服务端 publish-check 对当前账号放行(本场主办/协办)才出现,玩家看不到
- 2026-10-31 P-8:分享进通用分享页(一张活动卡 + 色块 + 渠道;微信好友在那一页)

## Actions
- `copyCommandRequestId`
- `queryCommand`
- `retryCommand`
- `cancelCommand`
- `acknowledgeCommand`
- `onMissionTap`
- `openOrganizer`: opens navigateTo /pages/activity/official-organizer/index
- `openShareCard`
- `onCta`

## State branches
- recoveryShown
- commandRecovery.requestId
- commandRecovery.state === 'UNKNOWN'
- commandRecovery.state === 'APPLIED'  or  commandRecovery.state === 'REJECTED'  or  commandRecovery.state === 'CANCELLED'
- e
- loading
- e.coverImg
- e.signed
- e._isV2
- e._taskTotal
- e.subtitle  or  e.story
- e.city
- e._activityCards.length
- item.complete
- e._showStoryDetail
- not e.signed
- e.paused
- boundTopicError
- e.missions.length
- item._topicName
- e._board
- e._board.chip
- e._board.rows.length
- rewards.length
- e.collective  and  e.collective.enabled
- e._hasCollectiveReward
- (e._policyTitle  and  not e.signed)  or  signupBlocked
- e._policyTitle  and  not e.signed
- signupBlocked
- organizerEntry

## List fields
- `title`, `description`, `complete`, `missionCode`, `_titleText`, `_descText`, `_topicName`, `name`, `value`, `rank`

## Visible copy
- 绑定主题名称没读到
- 复制请求号
- 查询原请求
- 按原输入重试
- 终止尚未执行的请求
- 终止只针对未执行的原请求；已经提交的业务不会撤销。
- 确认结果
- 正在更新活动详情…
- 城瘾官方
- 发起
- 参与
- 我的进度
- 有效任务
- 活动周期
- 开放时间
- 活动范围
- 活动任务
- 活动介绍
- 已验证
- 详情信息
- 我的活动任务
- 报名后的到达才计入活动
- 暂无任务
- 赛事榜单
- 暂无成绩
- 活动奖励
- 全城已点亮
- 开启且集体达标、本人保持有效报名并完成全部任务后发放集体奖励
- 未配置集体奖励
- 安全须知
- 按平台规则，你暂时不能报名这一场。
- 主办控制台
- 打开主办控制台

## Navigation
- reLaunch /pages/activity/list/index
- redirectTo /pages/activity/list/index
- navigateTo /pages/activity/official-organizer/index
- navigateTo /pages/topic/index/index
- switchTab /pages/roam/index

## API
- /api/official/events/
- /api/topic/info-to-user
- /api/official/events/{id}/complete
