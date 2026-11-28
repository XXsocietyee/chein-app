# pages/publish/activity/index

Title: 发布活动

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- CR-63:已售出(有已支付报名)后时间与地点锁死。服务端为准,这里说明原因。
- 票单部分 - 支持多个
- j1 F6 / 文案表(第十轮 f3):新建那一路的「默认公开…」提示删去,摘要框变矮;编辑态仍说明保存不改公开范围
- V3-29:「发布者实名」是一节的标题,不是一个字段名 —— 加粗、与上面的票单拉开一档,下面两格与其他字段同一左边线
- 选择模板
- activity-time-picker:start
- activity-time-picker:end
- 发布结果面板(2026-09-06 统一:不再放按钮,收掉直接落项目列表)

## Actions
- `choosePoiForNode`
- `showStartTimePicker`
- `navigateToCategorySelect`
- `showTemp`
- `removeCollaborator`
- `AddCollaborator`
- `removeTicket`
- `addTicket`
- `selectTemp`
- `confirmTemp`
- `onCancel`
- `prevStep`
- `nextStep`
- `submitForm`
- `selectTimePickerPoint`
- `onTimePickerDateChange`
- `onTimePickerTimeChange`
- `submitTimePickerStep`

## State branches
- accessState === 'login'
- activityLoadError
- step === 0
- errors.name
- errors.addressName
- errors.startDate  or  errors.endDate
- timeLocationLocked
- selectedCategoryNames.length > 0
- errors.categoryIds
- step === 1
- errors.content
- errors.description
- errors.imgUrl
- errors.templateId
- step === 2
- ownerLoadError
- item.isOwner==1
- item.isOwnernot =1
- ticketIndex>0
- errors['ticketName' + ticketIndex]
- errors['ticketPrice' + ticketIndex]
- errors['ticketStock' + ticketIndex]
- editingActivityId
- identityRequired
- not identityRegistered
- templateLoadState === 'loading'  and  not tempList.length
- item._reviewing
- item.duration > 0
- submitError
- step < 2

## List fields
- `state`, `title`, `nickname`, `_reviewing`, `imgUrl`, `rating`, `useNum`, `display`

## Visible copy
- 登录后发布活动
- 暂时无法确认身份
- 暂时不能发布活动
- 活动加载失败
- 发起人信息未加载
- 我的模板
- 模板加载失败
- 还没有可用模板
- {{editingActivityId ? '修改没有保存' : '活动尚未发布'}}
- 设置活动时间
- 活动标题
- 活动地点
- 活动日期
- 已售出，时间和地点不可改
- 活动类型
- 请选择活动类型
- 活动说明
- 活动封面
- 选择模板
- 合作者
- 添加合作者
- 删除
- 票面价格
- 票单库存
- 本次保存只更新上面这些内容，不会改变活动的公开范围。
- 添加票单
- 发布者实名
- 真实姓名
- 身份证号
- 审核中
- 完成
- 取消
- 上一步
- 下一步
- 开始
- 日期
- 时间

## Navigation
- redirectTo /subpackageA/pages/myproject/index
- navigateTo /pages/publish/template-intro/index
- switchTab /pages/talent/list/index

## API
- /api/activity/update
- /api/activity/publish
- /api/merchant/access/me
- /api/publish/home
- /api/activity/publish_precheck
- /api/activity/info
- /api/user/info
- /api/template/my-list
