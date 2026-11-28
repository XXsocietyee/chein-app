# pages/merchant/citynode/create/index

Title: 报名成为节点

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 据点申请进度:横向步骤条,当前站高亮(参考 Revolut 290/293)。
- ① 店铺玩法:整套配置交给游戏模板配置页
- ② 店址确认:默认档案坐标,但必须让商家点头一次

## Actions
- `viewPicked`

## State branches
- accessState === 'login'
- accessState === 'ready'
- tpl
- tplSummary
- picked
- addressConfirmed
- not shopLoaded
- picked.address
- pickedFromProfile
- not addressConfirmed
- not pickedFromProfile  or  addressConfirmed
- submitError
- readbackError

## List fields
- (none)

## Visible copy
- 报名成为节点
- 登录后配置节点
- 当前身份不能管理节点
- 商家权限加载失败
- 店铺资料没读出来
- 投放申请未提交
- 申请状态更新中
- 放弃未提交草稿吗
- 玩法或店址还没有提交，直接离开会丢失本页草稿。
- 正在确认经营团队权限…
- 配一个自己店铺的玩法就行，商家信息用你的入驻资料
- ① 店铺玩法
- 已配置
- 重新配置
- 去配置玩法
- ② 确认店址
- 确认这个店址
- 重新选择
- 重新选择店址
- 请在地图上选择店门口
- 在地图上标店址

## Navigation
- redirectTo /pages/merchant/citynode/index
- navigateTo /pages/publish/temp/index

## API
- /api/merchant/access/me
- /api/merchant/info
- /api/merchant/city-node/save
- /api/merchant/city-node/list
