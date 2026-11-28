# pages/square/detail/index

Title: 动态

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 分享/扫码直达时栈首只有本页,组件内建 navigateBack 会不动;交给 goBack(有回列表兜底)
- 关联卡头部按参考图收成头像 + @昵称 + 溢出入口；纯文本帖保留原名/时间。
- 用户正文；纯文本帖仍只走这条简洁分支。
- 无关联的普通图帖继续使用原实景图横滑。
- 操作:桃心+数、评论+数、收藏、转发同一排靠左；举报收进头部溢出入口。
- A-04:自己的评论给删除入口(非本人只留举报;后端 /api/comment/delete 也校验归属)
- 新加评论
- 评论弹窗

## Actions
- `goBack`: opens navigateBack /pages/talent/list/index, navigateBack
- `goUserInfoClcik`
- `followClick`: calls /api/user/follow/action
- `openPostActions`
- `previewImage`
- `lickClick`: calls /api/creativesquare/like
- `focusCommentInput`
- `favoriteClick`: calls /api/creativesquare/bookmark
- `commentFollowClick`: calls /api/user/follow/action, /api/comment/list
- `commentLikeClick`: calls /api/comment/like
- `msgClick`
- `reportComment`: calls /api/comment/report; says 举报评论 / 确认举报这条评论？举报后将提交平台审核。
- `deleteComment`: calls /api/comment/delete
- `addComment`
- `addReplyComment`

## State branches
- detailState === 'loading'
- info.hasPlayCover
- not info.hasPlayCover  and  info.isFollowTheUser==0  and  info.memberIdnot =userId
-  info.contents
- info.isCompletionShare
-  info.hasPlayCover  and  not info.isCompletionShare
- not info.isCompletionShare  and  picList.lengthnot =0
- commentsState === 'loading'  and  not list.length
- commentsState === 'ready'  and  nodata
- item.deletedPlaceholder === true  or  item.lifecycle === 'DELETED'
- item.isFollowTheUser==0  and  item.memberId not = userId
- item.memberId == userId
- commentLoadingMore
- commentLoadMoreError
- commentSubmitError
- popShow==false
- commentSubmitting
- replySubmitError
- isMine

## List fields
- `memberNickname`, `formattedCreateTime`, `contents`

## Visible copy
- 动态加载失败
- 链接已失效
- 没有找到这条帖文
- 社区暂未开放
- 这条帖文暂不可用
- 评论加载失败
- 还没有评论
- 更多评论加载失败
- 回复评论
- 选择举报原因
- 返回上一页
- 关注
- 该评论已删除
- 正在加载更多评论…
- 发送中
- 完成

## Navigation
- navigateTo /pages/userinfo/userinfo
- navigateTo /pages/topic/index/index
- navigateTo /pages/play/index
- switchTab /pages/talent/list/index

## API
- /api/comment/add
- /api/user/follow/action
- /api/creativesquare/like
- /api/creativesquare/bookmark
- /api/comment/list
- /api/comment/like
- /api/creativesquare/report
- /api/creativesquare/delete
- /api/comment/report
- /api/comment/delete
- /api/creativesquare/info
