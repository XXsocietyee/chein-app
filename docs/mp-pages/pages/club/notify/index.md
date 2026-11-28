# pages/club/notify/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 第十轮 f3 第 5 项(p3 F7):不是从具体活动进来时,本场受众三行整行不出,不再挂三遍同一句说明。
- 1121:页内自绘描边钮 → cy-btn secondary(命中区 88rpx,预览中转圈)

## Actions
- `chooseAudience`
- `preview`: calls /api/club/event-notification/preview
- `refreshCampaign`: calls /api/club/event-notification/status
- `retryFailed`: calls /api/club/event-notification/retry
- `send`: calls /api/club/event-notification/send

## State branches
- state === 'loading'
- not item.hidden
- item.hint
- item.countText
- titleError
- contentError
- previewState === 'error'
- campaign
- campaign.processing
- campaign.failedCount > 0

## List fields
- `value`, `disabled`, `label`, `hint`, `countText`

## Visible copy
- 群发通知
- 当前身份不能发通知
- 网络连接失败
- 通知工具暂时不可用
- 受众预览失败
- 选择受众
- 内容
- 标题
- 预览受众
- 重试
- 0 人
- 该分群暂无成员
- 投递状态
- 状态
- 总人数
- 已送达站内
- 待投递
- 投递中
- 失败
- 只重试失败项
- 发送站内通知

## Navigation
- switchTab /pages/talent/list/index

## API
- /api/club/access/me
- /api/club/event-notification/audience-counts
- /api/club/event-notification/preview
- /api/club/event-notification/send
- /api/club/event-notification/retry
- /api/club/event-notification/status
