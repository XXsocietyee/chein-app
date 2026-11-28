# pages/merchant/aftercare/detail/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 三轨是并列事实(平台处理/商家意见/款项结果),各占一行,不画成步骤条。
- 313 的「Customer」组:只放昵称(后端按 CRM 读权限下发,不下发手机号等 PII);没有就整组不出。

## Actions
- `onDecisionTap`
- `copyRefundNo`
- `previewResponseEvidence`
- `previewEvidence`
- `removeEvidence`
- `chooseEvidence`
- `goRespondConfirm`
- `submitResponse`

## State branches
- detail
- pageState === 'loading'
- canRespond
- allowedDecisionMap.AGREE
- allowedDecisionMap.REJECT
- allowedDecisionMap.EVIDENCE
- not detail.isManualCase
- not detail.isManualCase  and  not detail.hasRefundAmount
- detail.createTimeText
- detail.platformTakeoverText
- detail.refundDeadlineText
- detail.hasRefundPolicy
- detail.refundPolicyVersionText
- detail.reason
- detail.customerNicknameText
- item.hasEvidence
- respondStep === 0
- decision === 'REJECT'
- decision === 'EVIDENCE'
- evidenceKeys.length
- submitError

## List fields
- `hasEvidence`, `actorText`, `evidenceUnavailable`

## Visible copy
- 退款售后加载失败
- 当前身份不能查看退款售后
- 联系平台客服
- 售后处理未提交
- 同意
- 不同意
- 补充凭证
- 平台处理
- 商家意见
- 款项结果
- 退款金额
- 申请时间
- 已转平台客服
- 可退截止
- 下单时的退款政策
- 申请原因
- 客户
- 昵称
- 处理记录
- 售后凭证
- 查看
- 暂不可查看
- 凭证已上传
- 移除
- 选择图片并上传
- 处理意见
- 说明
- 审核凭证
- 继续

## Navigation
- redirectTo /pages/merchant/aftercare/index
- reLaunch /pages/merchant/index/index

## API
- /api/merchant/access/me
