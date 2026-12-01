# subpackageMember/complaint/index

Title: 投诉与建议

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 三态互斥。首载沿用真实表单结构，避免空态插画切换成四字段表单时整页跳位。
- errorMsg 原样透传,不吞后端文案

## Actions
- `openPickerSheet`
- `submit`: calls /api/coop/complaint/report; opens navigateBack
- `loadHistory`: calls /api/coop/complaint/mine
- `selectPickerOption`

## State branches
- readAccess === 'login'
- loading
- submitError
- not readAccess
- historyAccessError
- item.handleNote

## List fields
- `topicName`, `statusText`, `reason`, `handleNote`, `name`

## Visible copy
- 投诉与建议
- 登录后发起投诉与查看进展
- 当前身份不能发起投诉
- 可投诉活动加载失败
- 暂无可投诉的活动
- 投诉没有提交
- 处理进展不可查看
- 选择投诉活动
- 选择投诉类型
- 投诉活动
- 投诉类型
- 投诉内容
- 联系方式
- 提交投诉
- 我的处理进展
- 刷新进展

## Navigation
- switchTab /pages/member/index/index

## API
- /api/coop/complaint/topics
- /api/coop/complaint/mine
- /api/coop/complaint/report
