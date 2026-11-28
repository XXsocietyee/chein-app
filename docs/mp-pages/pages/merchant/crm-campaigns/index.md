# pages/merchant/crm-campaigns/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `openDetail`

## State branches
- pageState === 'loading'
- item.timeText
- item.channelText
- detailState === 'loading'
- detail.recipients.length
- item.reasonText

## List fields
- `id`, `titleText`, `statusText`, `summaryText`, `timeText`, `channelText`, `statusTone`, `nameText`, `reasonText`

## Visible copy
- 触达记录
- 触达记录加载失败
- 当前身份不能查看触达记录
- 还没有触达记录
- {{detail ? detail.titleText : '触达明细'}}
- 触达明细加载失败
- 仅显示最近 20 条
- 名单人数
- 已送达
- 未同意
- 频次受限
- 未送达
- 这次触达没有逐人结果

## Navigation
- reLaunch /pages/merchant/index/index

## API
- /api/merchant/access/me
- /api/merchant/crm/campaigns
