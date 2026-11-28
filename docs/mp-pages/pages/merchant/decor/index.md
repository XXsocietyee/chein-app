# pages/merchant/decor/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 2026-11-02 B-1:卡里唯一一格要 canWriteProfile;没有这项权限时整卡不出,不留空白卡
- G-8 / M-12(2026-10-27):商家标签库 —— 图标 + 实底小标签,无灰描边
- p2 F-10(第十轮 f3):删去「让合作发生在店里」头图与图标,页名由导航栏「合作经营」承担;各行无值只留箭头
- M-30(m700):承接摘要(如「免费承接」)与下面「合作诉求」同一行式,标题左、摘要右对齐
- 2026-11-02 M-20:衍生权益与常备权益同类,并进同一张卡紧跟其后(原来单独占末尾一张卡)
- BL-108 已生效权益(只读):不展示价格、不做续费入口
- owner 2026-10-22:联系电话 / 门店微信号 / 门店二维码由商家在此自助维护(原 CU-M-08 只读)
- 经营时间:组件挂在 scroll-view 外的页面根,底部 sheet 不被滚动容器裁切
- 顶边复查(2026-09-18):面板在幕布里垂直居中 ⇒ 可用高度要两头都让开胶囊行(2×sheetTop)
- M-08(2026-10-27):没有图时不再留一大块空白 —— 占位与预览同尺寸(Logo 为居中圆),点它直接选图
- 2026-10-28 业主 m686:不写 5:3 那句;Logo 那句同样是多余说明,一并去掉
- 横排一行:从相册选择在左、使用确认在右(2026-09-18 用户定)

## Actions
- `uploadLogo`
- `uploadCover`
- `goPreview`
- `openField`
- `goStory`
- `toggleTag`
- `openCustomTag`
- `confirmTags`
- `goCoopSetting`: opens navigateTo /pages/merchant/decor/coop-setting/index
- `clearFeatured`
- `retryFeatured`
- `selectFeatured`
- `goPublishActivity`: opens navigateTo /pages/publish/activity/index
- `tapTier`: says 支付结果待确认 / 请勿重复支付，稍后查看已开通权益或联系平台
- `previewQrcode`
- `toggleBasicEditing`
- `confirmField`
- `addCustomTag`
- `discardField`
- `keepEditing`
- `closeImage`
- `chooseEditImage`
- `saveImage`

## State branches
- loadState === 'loading'
- saveError  and  not fieldSheet.show  and  not imageEditor
- view === 'home'
- m.logo
- merchantAccess.canWriteProfile
- m.coverImage
- not merchantAccess.active
- item.iconSrc
- not tags.length
- featuredState === 'loading'
- featuredState === 'error'
- featuredState === 'ready'  and  not featuredList.length
- merchantAccess.canReadMarketing
- checkoutState === 'verifying'
- checkoutState === 'unknown'
- capabilityState === 'loading'
- subscriptionState === 'loading'
- checkoutState === 'entitlementPending'
- capabilityState === 'error'  or  subscriptionState === 'error'  or  checkoutState === 'entitlementUnknown'
- activeSubs.length
- chargeEnabled not == false
- wechatQr
- fieldSheet.multiline
- saveError
- view === 'basic'  and  m
- imageEditor  and  not discardVisible
- imageEditor.value

## List fields
- `value`, `checked`, `iconSrc`, `label`, `id`, `name`, `period`, `key`, `desc`

## Visible copy
- 当前身份不能装修店铺
- 品牌中心加载失败
- 暂时无法装修店铺
- 资料暂未保存
- 门店信息
- 品牌介绍
- 门店相册
- AI 店铺角色
- 合作经营
- 入驻资料
- 一句话介绍
- 合作诉求
- 招牌主推
- 口碑
- 常备权益
- 衍生权益
- 升级权益
- 联系运营开通
- 重新读取权益
- 成为城市节点
- 店铺名称
- 经营类目
- 行业类型
- 联系电话
- 门店微信
- 门店二维码
- 店铺地址
- 经营时间
- 营业执照
- 品牌形象图
- 暂未完成
- 自定义标签
- 还没有保存
- 编辑
- 品牌故事
- 特色标签
- 完成
- 选几个标签，让更多人找到你的店
- 正在载入活动…
- 正在确认支付结果…

## Navigation
- navigateTo /pages/merchant/apply/index
- navigateTo /pages/merchant/decor/index
- navigateTo /pages/merchant/decor/ai-npc/index
- navigateTo /pages/merchant/decor/coop-setting/index
- navigateTo /pages/merchant/decor/gallery/index
- navigateTo /pages/merchant/decor/perks/index
- navigateTo /pages/merchant/reviews/index
- navigateTo /pages/publish/activity/index
- navigateTo /pages/merchant/citynode/index
- reLaunch /pages/merchant/index/index

## API
- /api/merchant/business-status
- /api/merchant/access/me
- /api/merchant/info
- /api/merchant/coop-profile
- /api/merchant/decor/save
- /api/merchant/update
- /api/coop/perk-template/list
- /api/merchant/commerce/capabilities
- /api/merchant/subscription
- /api/merchant/commerce/order/status
- /api/merchant/commerce/order
- /api/merchant/business-status/update
- /api/category/list
- /api/activity/list
