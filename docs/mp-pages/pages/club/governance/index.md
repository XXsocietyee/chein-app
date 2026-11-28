# pages/club/governance/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 申诉对象只写了「当前有效封禁」一句时,用户得自己对时间;把这条封禁的来源与期限摆出来

## Actions
- `reportTarget`
- `appealBan`
- `unbanMember`: says 解除
- `openMemberPicker`
- `openDurationPicker`
- `banSelectedMember`: says 确认封禁  / 封禁后对方立即失去成员身份与群聊入口；解封只恢复申请资格，成员身份不会自动恢复。
- `transferSelectedOwner`
- `pickMember`
- `pickDuration`

## State branches
- state === 'loading'
- mode === 'report'
- mode === 'appeal'  and  banKnown  and  not activeBan
- mode === 'appeal'  and  (not banKnown  or  activeBan)
- activeBan
- activeBan.banReason
- mode === 'manage'
- bans.length
- item.unbanReason
- item.canClubUnban
- mode === 'manage'  and  members.length
- isOwner
- mode not == 'manage'
- cases.length
- item.decisionReason

## List fields
- `targetNickname`, `sourceText`, `bannedAtText`, `expiresText`, `unbanReason`, `status`, `statusText`, `canClubUnban`, `id`, `version`, `typeText`, `reason`, `createTimeText`, `decisionReason`, `memberId`, `nickname`, `days`, `label`

## Visible copy
- 当前身份不能管理成员
- 网络连接失败
- 治理功能暂时不可用
- 暂无可治理成员
- 当前没有可申诉的封禁
- 暂无治理记录
- 暂无已提交工单
- 选择成员
- 选择期限
- 向平台提交治理举报
- 举报目标
- 填写事实并提交平台
- 对当前有效封禁提出申诉
- 封禁中的这条
- 申诉通过后解封，需重新入会
- 填写理由并提交申诉
- 治理记录
- 解封
- 对成员执行
- 封禁原因
- 填写原因并封禁
- 转让主理人
- 转让后你将失去主理人权限
- 我的平台工单

## Navigation
- switchTab /pages/talent/list/index
- redirectTo /pages/club/detail/index

## API
- /api/club/access/me
- /api/club/governance/cases/mine
- /api/club/members
- /api/club/governance/list
- /api/club/governance/ban
- /api/club/governance/unban
- /api/club/governance/owner/transfer
- /api/club/governance/cases/report
- /api/club/governance/cases/appeal
