# pages/merchant/team/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 危险动作三段式确认:文案来自 utils/danger-actions.js,页面只给 key

## Actions
- `onRolePick`
- `removeFromSheet`

## State branches
- accessState === 'loading'
- invitePreview
- hasIncomingInvite
- acceptResult
- hasIncomingInvite  or  acceptResult
- access.canManageOperators
- createdInvite
- canShareCreatedInvite
- roleError
- teamState === 'loading'
- operators.length
- pendingInvites.length
- roleSheet.operator  and  roleSheet.operator.roleCode === item.roleCode
- roleSheet.mode === 'operator'  and  roleSheet.operator

## List fields
- `nickname`, `roleName`, `id`, `expiresAtText`, `roleCode`, `name`, `permissionText`

## Visible copy
- 经营团队
- {{hasIncomingInvite ? '登录后查看邀请' : '登录后查看经营团队'}}
- 当前身份不能查看经营团队
- {{accessErrorIsDenied ? '请确认登录或经营权限' : '经营团队加载失败'}}
- 门店
- 我的岗位
- 团队邀请
- 岗位列表暂未更新
- 团队名单加载失败
- {{item.roleName}}邀请
- {{roleSheet.mode === 'operator' ? '调整岗位' : '选择邀请岗位'}}
- 加入经营团队
- 接受邀请
- 返回
- 立即分享
- 团队成员
- 还没有员工
- 待接受邀请
- 邀请员工
- 进入工作台
- 当前
- 移除

## Navigation
- reLaunch /pages/merchant/index/index
- reLaunch /pages/index/index

## API
- /api/merchant/access/me
- /api/merchant/operators/roles
- /api/merchant/operators/list
- /api/merchant/operators/invite
- /api/merchant/operators/role
- /api/merchant/operators/remove
- /api/merchant/operators/invite/revoke
- /api/merchant/operators/invite/preview
- /api/merchant/operators/invite/accept
