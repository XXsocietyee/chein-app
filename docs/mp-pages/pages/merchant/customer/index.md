# pages/merchant/customer/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- p2 F-9:无客户权限时不再露出筛选 / 管理 / 搜索
- 2026-10-30 P-5 M-03:有筛选条件时「筛选」变实心并带条件数
- 服务端文件确实生成了,但本机这一步没成 —— 不能再写「已就绪」,那与下面的错误同屏矛盾。
- 名单末尾保留数量与结束提示。
- BL-100:触达任务记录(只读,MARKETING_READ);没有记录时不出(2026-11-22 业主拍板 B)。

## Actions
- `toggleFilters`
- `toggleTools`
- `toggleSelectMode`
- `submitBatchTag`: calls /api/merchant/crm/customers/tags/batch
- `downloadExport`
- `retryExportStatus`
- `loadMore`
- `openCustomer`
- `callCustomer`
- `copyCustomerPhone`
- `createExport`: calls /api/merchant/crm/exports
- `goCampaigns`: opens navigateTo /pages/merchant/crm-campaigns/index
- `closeFilters`
- `clearFilters`
- `applySavedSegment`
- `onSegmentTap`
- `onSourceTap`
- `onTagFilterTap`
- `promptSaveSegment`: says 存为分群

## State branches
- not error  and  customerSummaryText
- not noPermission
- canSegment  or  canExport  or  (canCampaigns  and  hasCampaigns)
- selecting
- batchError
- exportState not == 'idle'
- exportState === 'PENDING'  or  exportState === 'RUNNING'
- exportState === 'SUCCESS'  or  exportState === 'DOWNLOAD_FAILED'
- exportError  and  (exportState === 'PENDING'  or  exportState === 'RUNNING')
- exportError
- noPermission
- loading  and  rows.length
- item.selected
- item.tierText
- item.latestNote
- item.phoneText
- not hasMore
- canSegment
- canExport
- canCampaigns  and  hasCampaigns
- savedSegmentsError
- savedSegments.length
- segment === item.key
- sourceType === ''
- sourceType === '1'
- sourceType === '2'
- availableTags.length
- tagId === ''
- tagId === item.id

## List fields
- `memberId`, `displayName`, `selected`, `avatarName`, `tierText`, `latestNote`, `actionText`, `phoneText`, `contactHint`, `id`, `name`, `key`, `label`, `tagName`

## Visible copy
- 标签未添加
- 导出状态更新中
- 当前身份不能查看客户
- 客户名单加载失败
- 保存分群暂未更新
- 选择开始日期
- 选择结束日期
- 客户
- 管理
- 取消批量
- 添加
- 正在生成脱敏 Excel，可继续浏览客户
- 导出文件已生成，这台手机没能下载下来
- 导出已过期，请重新创建
- 导出失败
- 重新查询
- 正在更新客户名单…
- 备注
- 触达记录
- 取消
- 筛选客户
- 重置
- 我的分群
- 客户类型
- 客户来源
- 全部
- 主题
- 活动
- 来源时间
- 客户标签
- 全部标签

## Navigation
- navigateTo /pages/merchant/coop-center/index
- navigateTo /pages/merchant/customer/detail/index
- navigateTo /pages/merchant/crm-campaigns/index

## API
- /api/merchant/access/me
- /api/merchant/crm/customers/list
- /api/merchant/crm/customers/tags/batch
- /api/merchant/crm/segments
- /api/merchant/crm/exports
- /api/merchant/crm/campaigns
