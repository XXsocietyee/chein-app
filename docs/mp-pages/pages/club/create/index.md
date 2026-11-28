# pages/club/create/index

Title: 创建俱乐部

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- ===== 开场屏(四步之前,Figma G0) =====
- 开场胶囊 → 进度条:共享元素形变,几何与约束见 utils/wizard-morph.js
- Strava 向导：细分段先交代当前位置，再进入本步问题。
- 步骤1:俱乐部类型(单选大类)
- 步骤2:活动方向(多选≤3)
- 步骤3:资料(名称/Logo/封面/简介)
- 步骤4:城市(必填)+ 关键词 + 风格
- 底部 CTA

## Actions
- `startForm`
- `pickType`
- `toggleDir`
- `chooseCover`
- `chooseLogo`
- `onNext`

## State branches
- bootstrapState === 'ready'  and  submitState not == 'success'  and  not introMode
- bootstrapState === 'checking'  or  bootstrapState === 'redirecting'
- bootstrapState === 'ready'  and  submitState not == 'success'  and  (introMode  or  morphing)
- morph
- bootstrapState === 'ready'  and  submitState not == 'success'  and  not introMode  and  step === 1
- typeError
- item.icon
- cover
- logo
- nameError
- cityError
- bootstrapState === 'ready'  and  submitState not == 'success'  and  not introMode  and  submitError

## List fields
- `val`, `icon`

## Visible copy
- {{bootstrapState === 'redirecting' ? '正在前往主理人申请' : '正在确认创建资格'}}
- 创建资格未确认
- 登录后创建俱乐部
- 请先成为俱乐部主理人
- 已达创建上限
- {{submissionPending ? '已重新提交，等待审核' : '俱乐部已创建'}}
- 创建没有完成
- 建一个俱乐部
- 开始创建
- 封面 · 16:9 横图
- 俱乐部名称
- 一句话介绍（选填）
- 城市
- 核心关键词（选填）
- 风格/调性（选填）

## Navigation
- redirectTo /pages/club/apply/index
- redirectTo /pages/club/detail/index
- switchTab /pages/talent/list/index

## API
- /api/club/my
- /api/club/name-check
- /api/club/create
