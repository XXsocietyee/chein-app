# pages/topic/merchantapply/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- ===== 阶段一:填写 =====
- 稿 133:310:左封面右三行。没有图就不出图位,右侧自己铺满 —— 不摆灰方块
- 台账按行号的条目不漂。
- ===== 阶段二:提交成功 =====
- 「报名成功不等于中标」从那段长文里拎出来单独放:它是这一屏唯一需要记住的一句
- ===== 底部固定操作区 =====
- 时间选择弹框

## Actions
- `onAddressTap`
- `choosePoiForNode`
- `uploadPic`
- `removePic`
- `openAvailabilityPicker`
- `handleTimePopup`
- `onEditSubmit`
- `onCreateSubmit`
- `goProgress`: opens reLaunch /pages/merchant/index/index, redirectTo /pages/merchant/index/index
- `goHome`: opens reLaunch /pages/merchant/index/index
- `onStartTimeChange`
- `onEndTimeChange`

## State branches
- loadState === 'login'
- topicName  or  chapterName  or  nodeName
- nodeName
- topicName  or  chapterName
- shop.name  or  shop.address  or  shop.businessTime
- shop.cover
- shop.businessTime
- shop.name
- shop.address
- errors.address
- errors.ruleInstructions
- not picUrl
- picUrl
- item
- errors.picUrl
- errors.availabilityRange
- errors.cooperateDate
- submitError
- registrationId
- topicName
- chapterName
- loadState === 'ready'  and  phase === 'form'

## List fields
- (none)

## Visible copy
- 登录后填写报名
- 报名信息加载失败
- {{registrationId ? '这份报名现在不能修改' : '当前身份不能提交商家报名'}}
- 报名暂未保存
- 选择可配合日期
- 可配合时间
- 承接标的
- 你的门店
- 承接地点
- 承接说明
- 承接图片
- 上传现场照片
- 5:3 横图，1–9 张
- 添加照片
- 可配合的时间
- 可配合日期
- 每日可接待时段
- 选填
- 限定人数
- 主理人确认后生效，预计 1–3 天
- 保存修改
- 提交报名
- 查看承接进度
- 返回商家首页
- 开始时间
- 结束时间
- 完成

## Navigation
- reLaunch /pages/merchant/index/index
- redirectTo /pages/merchant/index/index

## API
- /api/merchant/info
- /api/registration/merchant/info
- /api/registration/merchant/update
- /api/registration/merchant/create
