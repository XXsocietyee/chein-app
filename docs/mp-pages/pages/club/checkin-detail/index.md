# pages/club/checkin-detail/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 客户与核销状态
- 服务端已按岗位权限裁过:有权限是号码,没权限是替代说明。前端原样显示。
- 凭证本体
- 六行值一律右对齐到卡片内边缘(照稿)
- 履约轨迹。已退款(railStep = -1)整条不亮 —— 这条单没走完履约。
- MC-038:宿主放进浅色根容器内,确认弹窗跟着主办方浅色

## Actions
- `callParticipant`
- `refund`: calls /api/registration/cancel-by-owner

## State branches
- state === 'loading'
- detail.phoneCallable
- detail.statusTimeText
- detail.topicCover
- detail.orderNo
- detail.canRefund
- refundErrorUnknown

## List fields
- `tone`, `label`

## Visible copy
- 核销详情
- 核销记录不可见
- 核销凭证加载失败
- 退款结果待确认
- 退款没有完成
- 票种
- 下单时间
- 实付
- 核销时间
- 核销门店
- 操作人

## Navigation
- switchTab /pages/index/index

## API
- /api/club/crm/checkin/detail
- /api/registration/cancel-by-owner
