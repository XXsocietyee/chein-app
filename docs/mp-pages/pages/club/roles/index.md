# pages/club/roles/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 危险动作三段式确认:文案来自 utils/danger-actions.js,页面只给 key

## Actions
- `revokeRole`
- `openMemberPicker`
- `openRolePicker`
- `toggleCustomerPhoneVisible`
- `assignRole`
- `pickMember`
- `pickRole`

## State branches
- state === 'loading'
- selectedRoleCode === 'EVENT_CHECKIN'
- members.length === 0

## List fields
- `memberName`, `roleSummary`, `expiresText`, `id`, `version`, `roleName`, `memberId`, `nickname`, `roleCode`, `name`, `summary`

## Visible copy
- 角色与权限
- 链接已失效
- 当前身份不能管理角色
- 网络连接失败
- 角色管理暂时不可用
- 暂无成员
- 选择成员
- 选择角色
- 当前委派
- 主理人
- 撤销
- 分配固定角色
- 角色
- 可见客户手机号
- 分配

## Navigation
- switchTab /pages/talent/list/index

## API
- /api/club/access/me
- /api/club/roles/list
- /api/club/members
- /api/club/roles/assign
- /api/club/roles/revoke
