# pages/topic/index/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- v13:故事扇形卡滑出后收成返回键右边的一叠小卡,主题名跟在后面
- 缺参/加载失败时不再继续渲染黑色详情骨架。
- PR10 F-W1-12:未登录(无会话 / 401)不是加载失败,给登录引导
- bbb 标准(2026-07-31):首屏请求返回前(既非错误也未加载完成)用骨架屏占位,不留黑屏
- 修改吸顶标签栏，包括顶部状态栏的背景
- 吸顶时的状态栏占位
- 吸顶标签栏(v13:三格等分、选中白字、下面一根 36px 短线弹簧滑动)
- 首屏即可见的大图不走 lazy-load:swiper 内懒加载在真机/工具里常不触发,第二屏上半整块黑(实走 A1)
- 2026-10-31 业主:收藏旁边放分享,进通用分享页(主题卡 + 色块 + 渠道;微信好友在那一页)
- R11 p1 F-12:类型只在封面题签说一次,按钮旁只在作者看审核态时出那一枚
- 页面内的标签栏
- V-22b 业主 2026-10-29「而且删除掉地址吧」:详情 tab 不再放场地/地址卡
- 原型 B T-36 开局前准备:作者配了准备项或可玩时段才出现(B1),行形与上一行相同
- 2026-11-19 业主:节点介绍一章一张卡(章节自己的图 + 玩法数/时长),点开原地展开本章介绍;结局章不出卡
- 出发前:价格与包含 / 同票人数 / 暂停续玩 / 通关所得 / 正文里的实用话,一行一条;全是已有字段,缺就少一条
- 原型 B T-31:已购的城市定向主题整卡可点,进「我的队伍 · 本场招募」
- v13 评价:标题 + 一张深灰卡;没人评价时整张卡就是写评价入口(原「投票」同一个 voteClick)
- v13 故事:扇形章节卡 → 标题与一句话 → 章节卡(照片 + 模糊渐变,点开展开)→ 主要角色(圆头像)
- 角色 Cast v1 · E5 人物:开了角色的主题,在故事正文前排一行头像(54px)· 名字 · 身份的第一小句
- 站间只展示坐标直线距离；接口未提供实际步行时长。
- 投票弹窗标题与关闭出口由共用 sheet 提供。
- 2026-10-22 停靠层:价格按钮/收藏滚出顶栏后飞到这里(右下角 / 顶栏胶囊左侧);故事扇收成顶栏小卡堆

## Actions
- `goBack`: opens navigateBack
- `switchTab`
- `scrollToSecond`
- `onHeroSwipe`
- `onHeroCta`
- `toggleFav`: calls /api/topic/like
- `openShareCard`: calls /api/marketing/product/list
- `onTransferToClub`: calls /api/club/my
- `onGraduateBeta`: calls /api/topic/beta/graduate; says 转为正式主题 / 转正后不再显示 Beta 标记。主题内容、已售出的票和进行中的行程都不受影响。
- `openPrep`
- `onChapterCardTap`
- `bmClick`
- `onLineupTap`
- `openTeamLobby`: opens navigateTo /subpackageRoam/my-teams/index
- `voteClick`
- `onChapterCard`
- `selfPlayBuy`
- `goJoinedPlay`: opens navigateTo /subpackageMember/signup/index
- `goLocation`
- `startPrepPlay`: calls /api/orient/safety/check; opens navigateTo /pages/play/index
- `changePic`
- `previewImage`
- `deleteImage`
- `upLoadImg`
- `submitComment`: calls /api/comment/add
- `onSelfPlayCancel`
- `onBuyPick`
- `onBuyGo`

## State branches
- loadError
- storyCards.length
- index < 3
- currentScreen === 1
- missingTopicId
- not loadError  and  not topicLoaded
- not loadError  and  topicLoaded
- coverImages.length
-  not info.imgUrl
-  info.subtitle  or  info.storyText
- info.subtitle
- not img.list(info.imgArr).length
- img.first(info.imgUrl)
- img.list(info.imgArr).length > 1
- publisher.name
- info.heroIntro
- heroCta.text
- ownerStateText
- merchantClosed  and  is_join == 0
- info.isOwner==1
- info.betaFlag==1
- statBar.length
- index > 0
- item.starList.length
-  activeTab=='0'
- isExplore  and  merchantCards.length
- is_join == 1  and  prep.show
- not prep.loading  and  not prep.error
-  info.chapterCards.length
- card.meta

## List fields
- `img`, `key`, `label`, `starList`, `sub`, `id`, `name`, `sessionTimeText`, `meetingPoint`, `refundRuleText`, `remaining`, `kind`, `targetId`, `role`, `avatar`, `faces`, `title`, `count`, `memberNickname`, `createTime`, `contents`, `identity`, `excerpt`, `meta`, `on`, `text`, `priceText`, `icon`

## Visible copy
- 路线配置中
- 开局前准备
- 评价路线
- 选择承接俱乐部
- 选择举报原因
- 查看详情与报名
- 发布
- 商家暂停营业，暂不可报名
- 移交给俱乐部承接
- Beta 试玩
- 转为正式主题
- 节点介绍
- 活动内容
- 出发前
- 场次
- 余席 —
- 场次内自由顺序，不带队
- 参与品牌
- 组队
- 查看本场全部队伍
- 评价
- 还没有评价
- 写评价
- 查看场次
- 人物
- 主要角色
- 解锁完整体验
- 立即解锁
- 已购？去票夹
- 参与商家
- 可玩时段
- 开始游玩
- 按平台规则，现在不能开始这个主题。
- 添加图片
- 发布评价
- 自玩门票
- 城瘾 · 主题门票
- 合计

## Navigation
- navigateTo /pages/play/index
- navigateTo /subpackageRoam/my-teams/index
- navigateTo /subpackageMember/market/pass/index
- navigateTo /subpackageMember/signup/index
- reLaunch /pages/template/index
- navigateTo /pages/topic/index/index
- navigateTo /pages/gerenziliao/gerenziliao
- navigateTo /pages/address/address
- navigateTo /subpackageMember/orderinfo/orderinfo

## API
- /api/marketing/product/list
- /api/ai/npc/profile
- /api/topic/like_list
- /api/topic/like
- /api/team/nearby
- /api/free-explore/bundle/catalog
- /api/play/setup
- /api/orient/safety/check
- /api/play/nodes
- /api/registration/quote
- /api/comment/add
- /api/topic/beta/graduate
- /api/club/my
- /api/topic/transfer-to-club
- /api/registration/create
- /api/registration/pay
- /api/user/info
- /api/user/address/list
- /api/user/address/action
- /api/topic/info-to-user
