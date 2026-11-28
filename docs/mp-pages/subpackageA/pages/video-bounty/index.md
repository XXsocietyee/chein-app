# subpackageA/pages/video-bounty/index

Title: 视频悬赏

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- §18 A/B 视频悬赏(作者端)。结构沿积分明细页;投稿表单只在运营下发的活动链接里出现
- r2-join S18A:只做版式整理(输入框与卡同层、去掉提示性占位、空态居中不撑高),上方样式等业主参考图

## Actions
- `submit`: calls /api/video-bounty/submission
- `appeal`: calls /api/video-bounty/submission/{id}/appeal; says 申诉
- `cancel`: calls /api/video-bounty/submission/{id}/cancel; says 取消投稿 / 取消后这条投稿不再参与悬赏

## State branches
- campaignKey  and  topicId
- fieldError.field === 'platform'
- fieldError.field === 'sourceUrl'
- submitError
- tab === 'subs'
- subs.state === 'loading'
- item.url
- item.window
- item.note
- item.canAppeal
- item.canCancel
- accruals.state === 'loading'

## List fields
- `title`, `status`, `url`, `window`, `note`, `canAppeal`, `id`, `canCancel`, `amount`, `views`, `groupViews`, `state`

## Visible copy
- 视频悬赏
- 读取失败
- 还没有投稿
- 还没有应计记录
- 提交投稿
- 申诉
- 取消投稿

## Navigation
- redirectTo /subpackageA/pages/assetcenter/earnings/index

## API
- /api/video-bounty/submission/mine
- /api/video-bounty/accrual/mine
- /api/video-bounty/submission
- /api/video-bounty/submission/{id}/appeal
- /api/video-bounty/submission/{id}/cancel
