# pages/merchant/customer/detail/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- E 加载失败(Figma 71:457)
- D 无客户权限(Figma 71:442)
- 客户身份(Figma 71:287)
- 累计实付(Figma 71:308;B 态服务端直接给「无查看权限」)
- 客户概览(Figma 71:298)
- 参与记录(Figma 71:312 / C 态 71:432)
- 标签与备注(Figma 71:334 / C 态 71:439)
- F 编辑标签与备注(Figma 87:339)

## Actions
- `openEditor`
- `removeTag`: says 移除标签 / 只会移除当前客户与该标签的关系。
- `submitTag`
- `cancelCorrection`
- `startCorrection`
- `hideNote`: says 隐藏跟进记录 / 原文会保留在审计记录中，客户时间线不再显示。
- `submitNote`

## State branches
- pageState === 'loading'
- detail.participation.length
- hasTags
- latestNoteText
- not hasTags  and  not latestNoteText
- canEdit
- detail.merchantTags.length
- tagError
- correctsNoteId
- noteError
- noteHistory.length
- item.canManageNote

## List fields
- `day`, `month`, `title`, `statusText`, `label`, `tagName`, `id`, `description`, `typeText`, `canManageNote`, `noteId`, `noteVersion`

## Visible copy
- 客户详情加载失败
- 找不到这位客户
- 当前身份不能查看客户
- 暂无参与记录
- 编辑标签与备注
- 标签未添加
- 备注未保存
- 累计实付
- 客户概览
- 到店次数
- 待核销
- 已退款
- 参与记录
- 标签与备注
- 暂无标签与备注
- 编辑
- 客户标签
- 还没有店内标签
- 客户备注
- 正在更正备注
- 取消更正
- 跟进与触达
- 更正
- 保存

## Navigation
- reLaunch /pages/merchant/customer/index

## API
- /api/merchant/access/me
