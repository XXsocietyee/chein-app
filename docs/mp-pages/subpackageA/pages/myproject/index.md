# subpackageA/pages/myproject/index

Title: 我的项目

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- C6:主结构 = 类型三 tab(主题 / 活动 / 模板)
- ===== 主题 / 活动 =====
- 2026-10-28 业主 m693:列表上方不放发布活动的按钮(没有活动时空态里仍可发起)
- ===== 模板(原 mytemplate 节点玩法列表收编) =====
- 危险动作三段式确认:文案来自 utils/danger-actions.js,页面只给 key

## Actions
- `onCardTap`: opens navigateTo /pages/templatedetail/topic-detail/index, navigateTo /pages/publish/fabu/index, navigateTo /pages/publish/activity/index, navigateTo /pages/topic/merchantinfo/merchantinfo
- `onCardMore`
- `onAddressTap`
- `tplTap`: opens navigateTo /pages/templatedetail/templatedetail
- `tplSubmitMarket`
- `tplToggle`: calls /api/template/updateLibraryStatus; says 从广场下架 / 下架后，其他人不能再从广场选用「
- `tplAudit`
- `tplDelete`
- `onOpsPick`
- `loadAudit`: calls /api/audit/timeline
- `removeAuditAttachment`
- `addAuditAttachment`
- `recoverAuditAppeal`: calls /api/audit/appeal/receipt
- `appealAudit`: calls /api/audit/appeal; says 申诉

## State branches
- authRequired
- projectState === 'loading'
- projectAccessDenied
- loading  and  loaded
- projectState === 'ready'
- item._dot
- item._hasOps
- item._address
- item._showPendingVerify
- projectState === 'ready'  and  list.length === 0
- projectState === 'ready'  and  capped
- item.useNum not = null  and  item.useNum not == ''
- item.useNum not = null  and  item.useNum not == ''  and  item.duration
- item.duration
- item.reason
- item.marketReason
- item._canSubmitMarket
- item._canToggleMarket
- item._audit
- tplLoading  and  not tplLoaded
- tplAccessDenied
- not tplAccessDenied  and  not tplLoading  and  tplErrorMsg  and  not tplLoaded
- tplLoading  and  tplLoaded
- tplLoaded  and  not tplErrorMsg  and  tplList.length===0  and  (loaded  or  projectState === 'error')  and  topicTemplates.length===0
- opsSheet.canEdit  or  opsSheet.canViewApplies  or  opsSheet.canToggle  or  opsSheet.canCancel  or  opsSheet.canAudit  or  opsSheet.canSaveAsTemplate
- opsSheet.canEdit
- opsSheet.canViewApplies
- opsSheet.canToggle
- opsSheet.canCancel
- opsSheet.canAudit

## List fields
- `id`, `_dot`, `_whenText`, `_stateVariant`, `stateText`, `_hasOps`, `title`, `_address`, `latitude`, `longitude`, `_showPendingVerify`, `_pendingVerifyText`, `_showAccept`, `acceptStatusText`, `_marketText`, `_statusShort`, `duration`, `reason`, `marketReason`, `_canSubmitMarket`, `_canToggleMarket`, `_marketStatusTarget`, `_marketActionText`, `_audit`, `marketStatus`, `label`, `sub`

## Visible copy
- 我的项目
- 登录后查看我的项目
- 项目加载中
- 当前身份不能查看这些项目
- 项目加载失败
- 当前身份不能查看这些模板
- 还没有模板
- 审核记录
- 正在同步最新项目…
- 仅显示最近 200 条
- 主题模板
- 节点玩法
- 提交广场
- 删除
- 正在同步最新节点玩法…
- 编辑
- 收到的申请
- 另存为模板
- 加载中
- 重试
- 暂无记录
- 申诉
- 添加申诉图片
- 读取原申诉结果

## Navigation
- navigateTo /pages/templatedetail/topic-detail/index
- navigateTo /pages/publish/fabu/index
- navigateTo /pages/publish/activity/index
- navigateTo /pages/topic/merchantinfo/merchantinfo
- navigateTo /pages/coop/list/index
- navigateTo /pages/templatedetail/templatedetail
- navigateTo /pages/publish/template-intro/index

## API
- /api/merchant/access/me
- /api/project/my
- /api/registration/merchant/list
- /api/merchant/chapter-application/mine
- /api/project/home
- /api/template/topic-template/save-as
- /api/activity/cancel_preview
- /api/topic/cancel_preview
- /api/activity/update_publish_status
- /api/topic/update_user_status
- /api/template/my-list
- /api/audit/timeline
- /api/audit/appeal/receipt
- /api/audit/appeal
- /api/template/updateLibraryStatus
- /api/activity/delete
- /api/topic/delete
- /api/activity/cancel
- /api/topic/cancel
- /api/template/delete
