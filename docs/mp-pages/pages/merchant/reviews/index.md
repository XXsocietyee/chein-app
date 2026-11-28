# pages/merchant/reviews/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- PG-029:公开口碑(玩家看商家)走玩家深色,管理态是商家浅色
- 未登录不再整屏拦:管理态静默登录后自动加载;失败只留内联错误 + 重试。拒权与其他商家页同一无权限态。
- CU-M-13:待回复/回复率是经营数据,只给管理态;公开页突出评分与评价本身。
- CU-M-12:「待回复」(公开且未回复)只在管理态出现。
- 待复核的评价状态标签已说明;这里只补「公开中但有举报在平台审核」的那一类。
- CU-M-42:"你的回复"是商家视角用语,公开态访客看到的这条是商家写的回复,必须换称呼。

## Actions
- `recoverReply`
- `copyReplyRequestId`
- `loadMore`
- `setReviewFilter`
- `selectRating`
- `removeImage`
- `chooseImages`
- `submitReview`: calls /api/merchant/reviews/create
- `previewImage`
- `cancelEditReply`
- `tapReplySend`
- `openEditReply`
- `askDeleteReply`
- `openReply`
- `openReport`
- `cancelReport`
- `submitReport`: calls /api/merchant/reviews/manage/report, /api/merchant/reviews/report

## State branches
- mode === 'manage'  and  replyPending
- replyError
- replyRequestId
- mode === 'manage'
- pageState === 'loading'
- mode === 'manage'  and  filterCounts
- filterCounts
- mode === 'public'  and  eligibility.canCreate
- images.length < 9
- submitError
- mode === 'manage'  and  filterLoading
- item.authorAvatar
- item.verifiedRedemption
- mode === 'manage'  and  item.underPlatformReview  and  item.status not == 'PENDING_REVIEW'
- item.imageUrls.length
- item.merchantReply  and  replyReviewId === item.id  and  replyEditing
- item.repliedAtText
- item.canEditReply
- replyReviewId === item.id
- replyReviewId === item.id  and  replyError
- item.canReport
- reportReviewId === item.id
- reportError
- loadingMore

## List fields
- `authorAvatar`, `authorNickname`, `verifiedRedemption`, `stars`, `createTimeText`, `statusClass`, `statusText`, `content`, `imageUrls`, `id`, `merchantReply`, `repliedAtText`, `canEditReply`, `canReport`

## Visible copy
- 联系平台客服
- 当前身份不能管理口碑
- 登录后查看口碑管理
- 评价加载失败
- 商家信息不完整
- 还没有真实到店评价
- 评价未提交
- {{replyPending ? '回复待确认' : '回复提示'}}
- 举报未提交
- 回复结果待确认
- 确认回复是否已发出
- 复制核对编号
- 口碑
- · 商家不能改用户原评
- 待回复
- 本月新增
- 已回复率
- 平均评分
- 全部
- 低分
- 有图
- 平台复审中
- 写下这次体验
- 过审后公开
- 添加图片
- 核销已验证
- 取消
- 修改回复
- 删除回复
- 写下公开回复…
- 举报
- 提交平台复核
- 提交举报
- 正在加载更多…
- 加载更多
- 已经到底了

## Navigation
- (none)

## API
- /api/merchant/reviews/create
- /api/merchant/reviews/manage/report
- /api/merchant/reviews/report
