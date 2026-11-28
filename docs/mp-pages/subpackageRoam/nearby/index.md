# subpackageRoam/nearby/index

Title: 附近的队伍

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- marker 图标离屏画布(头像 marker 108 / 远距点 28)
- 2026-10-14 地图优化(用户确认原型):深色计数条 + 地图/列表切换;位置仍在胶囊下 10px(hudTop)
- 2026-10-25 业主:计数条挪到底部横滑卡片的标题;顶部只留筛选(文字,可展开)+ 地图 / 列表(图标)
- 2026-10-25 业主:筛选与地图 / 列表同一行并排(flex),筛选在自己的格子里横滑,不压到图标
- 2026-10-27 owner P-38:地图 / 列表切换从筛选行挪出来,放到右侧筛选行下方、竖排,不再挡住筛选
- 列表模式:范围内全部队伍,点一行 = 点地图上的那支(同一张队伍卡)
- P1 角控件(稿 591:1020 / 591:1022)。开卡片时收起。
- 底栏:范围 · 我的队伍。开任何半屏时收起(9-08 裁决沿用)
- 2026-10-27 owner P-38:附近没有节点时底部也要有卡片带 —— 出一张空态卡,点它放大到全部范围
- 范围、我的队伍都是图标;卡片条在时整体抬到卡片条上方
- 2026-10-28 业主:「范围 1 公里」也变成图标按钮(读屏仍报当前范围)
- G-2:手写 psheet 浮层开着时,物理返回 / 侧滑先关最上层,不退出本页
- P5 队长审批(稿 594:1090)
- v13 下拉:贴在筛选按钮下面的深色菜单,每项带个数,选中打勾;点空白收起
- 点位长成卡:先是点位那张圆照片(白圈),一边放大一边从圆变成圆角卡;展开时按原卡位置裁切再放开
- 官方地点有多张照片:正面就能左右滑,点一下照样翻面
- 官方地点展开后:照片在最上面左右滑,点开看原图
- 官方地点展开:玩法 → 小红书 / 基本信息 → 玩家评价,内容把卡填满
- 网上怎么说:注明出处的报道 / 游记摘录,和玩家评价分开,不冒充玩家
- 失败半屏合同(cy-result-sheet kind=fail):按钮 ≤2,并排小按钮

## Actions
- `goBack`: opens switchTab /pages/roam/index, navigateBack
- `onLayerTap`
- `setViewMode`
- `onListRowTap`
- `openRange`
- `openMapKind`
- `openMyTeamsPage`: opens navigateTo /subpackageRoam/my-teams/index
- `closeSheet`
- `noop`
- `onCardPrimary`
- `onCardSecondary`
- `openTeamReport`
- `onHandle`: says 拒绝这条申请？ / 拒绝后对方不能再申请加入这支队伍。此操作不可撤销。
- `closeLayerSheet`
- `onLayerPickTap`
- `closePoiCard`
- `onPoiFront`
- `onPoiSwipe`
- `onPoiNavigate`
- `onPoiImagePreview`
- `onPoiSources`
- `onPoiSourceCopy`
- `onPoiXhs`
- `onPoiQuote`
- `onReviewStar`
- `onReviewSubmit`: calls /api/comment/add
- `onPoiPhotoCredit`
- `onPoiSecondary`
- `onPoiPrimary`
- `onPoiExpand`

## State branches
- fmStyleReady
- viewMode === 'list'
- item.img
- not listRows.length  and  listLoaded
- nearbyReadAccess  or  loadError
- not sheet  and  viewMode === 'map'
- not listRows.length  and  listLoaded  and  not loadError  and  not nearbyReadAccess
- listRows.length
- item.sub
- myTeamsN
- sheet === 'team'  and  current
- current.faces.length
- current.card.notice
- current.card.primary
- current.card.secondary
- current.card.foot
- sheet === 'leader'  and  current
- item.messageText
- not applicants.length
- layerSheet
- item.hot
- sheet === 'poi'  and  poiCard
- not poiExpand
- poiCard.official  and  poiCard.thumbs.length > 1
- poiCard.ribbon
- poiCard.faces.length  or  poiCard.countText
- poiCard.countText
- poiCard.subName
- poiCard.metaLine
- poiCard.metaStrong

## List fields
- `kind`, `id`, `name`, `badge`, `img`, `sub`, `tone`, `avatar`, `messageText`, `memberId`, `on`, `label`, `hot`, `count`, `k`, `v`, `text`, `time`, `stars`

## Visible copy
- {{nearbyReadAccess === 'denied' ? '当前内容无法查看' : '附近信息获取失败'}}
- 附近暂无节点
- 地图样式
- 范围
- 全部
- 主题队伍
- 举报队伍
- 拒绝
- 同意
- 暂无申请
- 地点玩法
- 已完成
- 小红书
- 复制地点名去搜笔记
- 网上怎么说
- 玩家评价
- 还没有评价。完成挑战后来写第一条。
- 上滑展开

## Navigation
- switchTab /pages/roam/index
- navigateTo /subpackageRoam/my-teams/index
- navigateTo /subpackageRoam/citystamp/index
- navigateTo /pages/play/poi-challenge/index

## API
- /api/team/nearby
- /api/roam/hangout/nearby
- /api/team/applications
- /api/team/my
- /api/team/my-applications
- /api/roam/pois
- /api/city/nodes/
- /api/comment/list
- /api/comment/add
