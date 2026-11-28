# pages/shezhi/shezhi

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 用户服务协议:全屏弹窗(协议类长文),不再 navigateTo 跳走
- 隐私与定位:半屏弹窗;微信隐私授权待决策那一路仍留在 pages/privacy 路由页
- 选择注册身份 sheet(Figma 3625-11444)
- 设置内三级/四级与身份申请全部由同一宿主承载；深链路由仍保留给外部打开。
- 隐私授权闸(真弹窗):页内组件,不压页面栈。app.js 在需要授权时调本页 showPrivacyGate()。
- 危险动作三段式确认(文案在 utils/danger-actions.js)

## Actions
- `logout`
- `pickClub`: calls /api/club/my; opens navigateTo /pages/club/detail/index, navigateTo /pages/club/create/index, navigateTo /pages/club/apply/index
- `pickMerchant`: opens navigateTo /pages/merchant/apply/index
- `submitSceneForm`

## State branches
- not isMerchantView  and  not isClubView
- not isMerchantView
- invoiceOn
- hasAccount
- sceneCurrent  and  sceneCurrent.id === 'settings-identity-picker'
- sceneCurrent  and  sceneCurrent.id not == 'settings-identity-picker'
- sceneCurrent.footer

## List fields
- (none)

## Visible copy
- 设置
- 成为俱乐部主理人
- 成为商家
- 城瘾玩法
- 我的收藏
- 邀请与收益
- 隐私与定位
- AI 对话记录
- 营销消息与优惠券
- 帖文处置与申诉
- 投诉建议
- 我的申诉
- 发票
- 用户服务协议
- 账号注销
- 关于
- 放弃本轮修改
- 退出账号
- 商家

## Navigation
- switchTab /pages/member/index/index
- navigateTo /pages/club/detail/index
- navigateTo /pages/club/create/index
- navigateTo /pages/club/apply/index
- navigateTo /pages/merchant/apply/index
- navigateTo /subpackageA/pages/infomation/infomation
- navigateTo /pages/merchant/decor/index
- navigateTo /pages/gerenziliao/gerenziliao
- navigateTo /subpackageJourney/pages/promo/index
- navigateTo /pages/mylike/mylike
- navigateTo /pages/shezhi/marketing/index
- navigateTo /subpackageMember/complaint/index
- navigateTo /subpackageMember/appeal-mine/index
- navigateTo /subpackageMember/invoice/index
- navigateTo /pages/shezhi/about/index
- reLaunch /pages/index/index

## API
- /api/club/my
- /api/logout
- /api/user/info
