# pages/merchant/apply/index

Title: 商家入驻

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- ===== 头部 =====
- ===== 开场屏(四步之前,Figma M0) =====
- j1 文案表(第十轮 f3):开场只留标题 + 开始入驻;步骤与进度由下一屏 1/4 进度条说明
- 开场胶囊 → 进度条:共享元素形变,几何与约束见 utils/wizard-morph.js
- ===== 审核状态 =====
- ===== 步骤1:基础信息 =====
- M-16(2026-11-02):入驻时就用门店信息同一份「行业类型」胶囊问一次,承接主题按它匹配章节
- ===== 步骤2:经营信息 =====
- ===== 步骤3:资质信息 =====
- ===== 步骤4:预览确认 =====
- ===== 提交成功(帧6) =====
- ===== 底部按钮 =====
- ===== 经营时间选择:周一~周日 + 起止时段(2026-07-31) =====
- 时间面板与经营时间弹窗同级，避免被外层滚动区域裁切。

## Actions
- `startForm`
- `openClaim`
- `openClubGovernance`: opens navigateTo /pages/club/governance/index
- `onApplyAddressTap`
- `openIndustrySheet`
- `chooseLocation`: says 选择店铺位置 / 将打开微信地图，用于标注店铺地址；仅在本次选择时获取位置。
- `openHoursPicker`
- `uploadLicense`
- `removeLicense`
- `removeDerivative`
- `addDerivative`
- `onPickedAddressTap`
- `onNext`
- `onHome`: opens switchTab /pages/index/index
- `onStatusAction`: opens reLaunch /pages/merchant/index/index
- `toggleHoursDay`
- `openHoursTime`
- `confirmHoursPicker`

## State branches
- bootstrapState === 'ready'  and  mode==='form'  and  step<5  and  not introMode
- step < 4
- bootstrapState === 'ready'  and  mode==='form'  and  (introMode  or  morphing)
- morph
- not (bootstrapState === 'ready'  and  mode==='form'  and  introMode  and  not morphing)
- bootstrapState === 'checking-role'
- hasOwnedClubs
- item.canTransfer
- mode==='status'
- apply.address
- mode==='form'  and  step===1  and  not introMode
- fieldErrors.name
- fieldErrors.industryIds
- fieldErrors.phone
- mode==='form'  and  step===2  and  not introMode
- fieldErrors.address
- fieldErrors.businessTime
- mode==='form'  and  step===3  and  not introMode
- not businessLicense
- fieldErrors.businessLicense
- derivatives.length < 6
- mode==='form'  and  step===4  and  not introMode
- address
- businessLicense
- derivatives.length
- not identityRegistered
- fieldErrors.realName
- fieldErrors.idCard
- submitError  and  step===4
- mode==='form'  and  step===5

## List fields
- `name`, `badgeVariant`, `statusText`, `canTransfer`, `id`, `on`, `label`

## Visible copy
- {{mode==='status' ? '审核状态' : (step===5 ? '提交成功' : '')}}
- 正在确认申请资格
- 正在检查已有申请
- 申请暂未提交
- 页面状态暂时不可用
- 行业类型
- 设置经营时间
- 开始营业时间
- 结束营业时间
- 商家入驻
- 标
- 的是必填
- 开始入驻
- 门店已在城瘾上线？认领已有门店
- 主理人身份处理
- 商家账号生效前，须完成俱乐部移交
- 仅已生效的俱乐部可移交
- 前往移交
- 商家入驻申请
- 店铺名称
- 联系电话
- 店铺地址
- 提交申请
- 资料初审
- 审核结果
- 经营时间
- 店铺介绍
- 营业执照
- 品牌形象图（选填）
- 营业时间
- 品牌形象图
- 经营者实名
- 真实姓名
- 身份证号
- 你的申请已提交
- 已提交
- 审核团队审核中
- 资质核验
- 等待上一步完成
- 经营日

## Navigation
- reLaunch /pages/merchant/index/index
- navigateTo /pages/club/governance/index
- switchTab /pages/index/index

## API
- /api/merchant/info
- /api/category/list
- /api/merchant/merchant_registration
