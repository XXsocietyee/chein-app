# pages/merchant/citynode/index

Title: 成为节点

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `goCreate`: opens navigateTo /pages/merchant/citynode/create/index
- `toggleClaim`
- `scanRedeem`
- `cancelClaim`: calls /api/merchant/city-node/claim/cancel
- `showPosterCode`
- `toggleNode`: calls /api/merchant/city-node/offline
- `submitClaim`: calls /api/merchant/city-node/claim

## State branches
- accessState === 'ready'  and  merchantAccess.canManageProjects
- quotaState === 'ready'
- used >= max
- accessState === 'ready'
- merchantAccess.canManageProjects
- merchantAccess.canVerify
- accessState === 'loading'  or  (accessState === 'ready'  and  loading)
- item.auditStatus === 2  and  item.auditReasonText
- item.applicationType === 2  and  item.auditStatus === 0  and  merchantAccess.canManageProjects
- item.actionError
- nodes.length === 0  and  applications.length === 0
- item.tagsText
- item.validationMethod === 4  and  merchantAccess.canVerify
- claimState === 'loading'
- posterSheet.state === 'loading'
- posterSheet.state === 'ready'

## List fields
- `displayName`, `auditReasonText`, `id`, `actionError`, `name`, `templateTitle`, `tagsText`, `poiId`, `status`, `descriptionText`

## Visible copy
- 成为节点
- 节点是什么
- 节点是门店在漫游地图上的打卡点，审核通过后玩家才能看到。
- 节点配额暂未取回
- {{accessState === 'error' ? '商家权限加载失败' : '节点加载失败'}}
- 当前身份不能管理节点
- 认领申请撤回失败
- 还没有节点
- {{item.status === 1 ? '节点下线失败' : '节点上架失败'}}
- 认领平台节点
- 可认领节点加载失败
- 可认领节点没有更新
- 还没有可认领的节点
- 认领申请未提交
- 到店打卡码
- 打卡码加载失败
- 正在读取节点配额
- 投放节点
- 认领节点
- 扫码核销
- 我的节点
- 驳回理由
- 取打卡码
- 长按保存后张贴，长期有效

## Navigation
- reLaunch /pages/merchant/index/index
- navigateTo /pages/merchant/citynode/create/index

## API
- /api/merchant/access/me
- /api/merchant/city-node/list
- /api/merchant/city-node/claimable
- /api/merchant/city-node/claim
- /api/merchant/city-node/claim/cancel
- /api/merchant/city-node/poster-code
- /api/merchant/city-node/offline
- /api/verify/citynode/redeem
- /api/verify/citynode/receipt
