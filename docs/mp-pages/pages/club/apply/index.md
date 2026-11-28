# pages/club/apply/index

Title: 申请俱乐部

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- N1 素色返回行:大标题交给下面的 TitleWrap,右侧 actions 槽放步数
- P-23:已有商家记录的账号进页就说明,并给去商家端的出口(不再填完 4 步才报错,也不自动退出)
- ===== 开场屏(四步之前) =====
- ===== 表单 =====
- 步骤1 主理人实名
- 步骤2 组织经验
- 步骤3 能力自评
- 步骤4 资质证明
- ===== 表单底部按钮 =====
- ===== 完成态(填完即有) =====

## Actions
- `startForm`
- `pickExp`
- `toggleBool`
- `onNext`
- `goCreateClub`: opens redirectTo /pages/club/create/index

## State branches
- bootstrapState === 'ready'  and  mode==='form'
- mode not == 'intro'
- bootstrapState === 'checking-role'
- bootstrapState === 'ready'  and  (mode==='intro'  or  morphing)
- morph
- step===1
- fieldErrors.leaderName
- fieldErrors.phone
- step===2
- fieldErrors.experience
- step===3
- step===4
- submitError  and  step===4
- bootstrapState === 'ready'  and  mode==='done'  and  doneState==='loading'
- bootstrapState === 'ready'  and  mode==='done'  and  doneStatenot =='ready'  and  doneStatenot =='loading'
- bootstrapState === 'ready'  and  mode==='done'  and  doneState==='ready'
- submissionReceipt  and  submissionReceipt.leaderName

## List fields
- (none)

## Visible copy
- {{mode==='done' ? '成为主理人' : stepTitle}}
- {{bootstrapErrorKind === 'no-permission' ? '登录后申请成为主理人' : '主理人资格未确认'}}
- 这个账号已经是商家
- 提交没有完成
- 主理人状态未确认
- 成为主理人
- 实名/昵称
- 联系方式
- 身份说明（选填）
- 联合创始人（选填）
- 联系方式不对外展示
- 最大带队人数（选填）
- 平均参与人数（选填）
- 能设计城市路线
- 能设计任务 · 解谜
- 能带 NPC · 角色
- 能与商家联动
- 持导游 / 旅游资质
- 资质 / 案例图
- 已生效
- 主理人
- 可建俱乐部
- 最多 2 个
- 创建我的俱乐部

## Navigation
- reLaunch /pages/merchant/index/index
- redirectTo /pages/merchant/apply/index
- switchTab /pages/talent/list/index
- redirectTo /pages/club/create/index

## API
- /api/merchant/access/me
- /api/club/become-leader
