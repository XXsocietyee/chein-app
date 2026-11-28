# pages/club/customer-detail/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- K2-D 无客户权限
- K2-E 加载失败
- K2-B:服务端不下发金额时这里是「无查看权限」,不是 ¥0
- CU-C-06:这一行落地是活动介绍页(topic/index),不是这笔报名的明细 —— 名实相符写「查看活动」
- K2-C 暂无记录
- K2-F:编辑态就地替换「标签与备注」这一段,不另开弹层

## Actions
- `callCustomer`
- `openRecord`: opens navigateTo /pages/topic/index/index
- `cancelEdit`
- `startEdit`
- `removeTag`
- `addTag`
- `saveTagRemark`: calls /api/club/crm/customers/tag-remark

## State branches
- state === 'loading'
- detail.summary.phoneText
- detail.summary.phoneCallable
- detail.records.length
- editing
- not editing
- detail.tags.length
- detail.canEdit
- draftTags.length
- draftError

## List fields
- `topicId`, `title`, `dayText`, `monthText`, `tone`, `statusLabel`

## Visible copy
- 客户
- 当前身份不能查看客户
- 客户详情加载失败
- 暂无参与记录
- 标签与备注没保存成功
- 累计实付
- 客户概览
- 到店次数
- 待核销
- 已退款
- 参与记录
- · 查看活动
- 取消
- 编辑
- 添加
- 保存

## Navigation
- redirectTo /pages/club/customers/index
- navigateTo /pages/topic/index/index

## API
- /api/club/crm/customers/detail
- /api/club/crm/customers/tag-remark
