# pages/privacy/index

Title: 隐私保护

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 2026-08-06 用户定:两颗并排，不同意在左、同意在右(iOS 惯例:确认动作靠右)
- 设置态只留一张分组列表:每行标题 + 右侧一个动作;待审媒体点开才展开
- PC-168:按用途显示本机采集状态;撤回只停漫游这一用途,别的已获准用途可能仍在定位

## Actions
- `toggleService`
- `openService`
- `openPrivacyContract`
- `disagreePrivacy`: opens navigateBack /pages/index/index, navigateBack
- `enableHomeCityLocation`
- `disableHomeCityLocation`
- `disablePresenceSharing`
- `withdrawRoamLocationConsent`
- `toggleMediaPanel`
- `onMediaLogin`
- `loadOwnMedia`: calls /api/media/asset/list
- `previewOwnMedia`: calls /api/media/asset/{id}/preview
- `checkOwnMedia`: calls /api/media/asset/
- `retryOwnMedia`: calls /api/media/asset/{id}/retry
- `copyApprovedMedia`: calls /api/media/asset/
- `loadOlderMedia`
- `rotateMediaModel`
- `closeMediaPreview`

## State branches
- pendingAuthorization
- submitError
- homeCityError
- mediaOpen
- mediaAccessDenied
- mediaAuthRequired
- mediaError
- not mediaAuthRequired  and  not mediaLoading  and  not mediaError  and  not mediaRows.length
- item.uploadTimeText
- item.reviewReason
- item.reviewState === 'REJECTED'  or  item.reviewState === 'UNAVAILABLE'
- item.reviewState === 'APPROVED'
- mediaHasMore
- mediaPreviewUrl
- mediaPreviewType === 'IMAGE'
- mediaPreviewType === 'MODEL3D'

## List fields
- `typeLabel`, `uploadTimeText`, `stateLabel`, `reviewReason`, `assetId`

## Visible copy
- 隐私保护
- 我们只在你使用相关功能时处理必要信息。
- 我已阅读并同意
- 《用户服务协议》
- 《隐私保护指引》
- 查看《隐私保护指引》
- 暂不同意
- 同意并继续
- 首页城市自动定位
- 开启
- 关闭
- 附近的人位置分享
- 漫游定位
- 撤回
- 我的待审媒体
- 当前账号暂不能读取本人媒体，请刷新重试
- 登录查看本人媒体
- 刷新媒体状态
- 暂无已上传媒体
- 本人预览
- 查询状态
- 重新提审
- 复制已审链接
- 加载更早媒体
- 转动模型
- 关闭本人预览

## Navigation
- reLaunch /pages/shezhi/shezhi
- switchTab /pages/index/index

## API
- /api/media/asset/list
- /api/media/asset/{id}/retry
- /api/media/asset/
- /api/media/asset/{id}/preview
