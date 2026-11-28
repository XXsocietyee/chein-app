# pages/merchant/marketing/ai-insight/index

Title: 店铺参谋

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 2026-10-22 owner:页头 = 商家工作台同款问候区(Hi，店名 + 欢迎语 + 店铺头像),不放店铺档案
- 2026-10-23 业主:删去「生成于 … · 次日更新」
- 主卡:大数字 + 环比 + 时间窗 + 逐日格 + 三指标 + 淡紫核销进度(字段缺失 unknown 不画卡)
- M-21:窗口切换只在有逐日数据时出;方块图每次都画(无数据时全浅色格,见 _buildHero)
- 未知和明确为零是两件事：字段缺失只能重试，服务端明确全零才给业务空态。
- 到店时段(facts.checkin.slotBuckets 早/午/晚/夜):柱子从底部长出,最高柱深色斜纹
- 核销率 / 复购率两张小卡
- 新客 vs 回头客
- CU-M-46:回头客是跨窗口口径(窗口内到店 ∩ 窗口前也到过店),与复购率不同批人,这里说清。
- 客源主题(facts.sources):玩家从哪个主题来
- 最近到店玩家:一人一张白卡,不加竖线(2026-10-22 owner)
- 为你推荐的主题:横滑卡,点卡原位展开详情弹层,弹层里再去合作中心申请承接
- 2026-10-30 业主:推荐主题不放「查看全部」,只横滑
- CU-M-85:同名主题(两期「探店日一期」)光看名字分不出是哪一场 ⇒ 卡面补一行场次/主办
- owner 2026-10-23:整卡封面 + 底部渐暗,文字压在渐变上(参考人物卡)
- 2026-10-28 m689:俱乐部合作(Figma 350:557),组件自读合作池
- 推荐联动的商家
- 经营解读(AI 可降级,数据区不连坐)
- PC-233:智能解读与当日缓存同版——喂 AI 的是生成时的经营数据与档案,今天改档案对解读次日生效
- 推荐主题详情弹层:卡片原位形变(ghost)→ 弹层;按钮带 topicId 去合作中心

## Actions
- `onWinTap`
- `onMetricTap`
- `openTopic`
- `goRecPartner`
- `goGrowTip`
- `closeTopic`
- `applyTopic`

## State branches
- not facts
- loading  and  not facts
- loading
- (hero  or  valueCard)  and  factState not == 'unknown'
- hero
- hero.deltaText
- hero.prevText
- hero  and  hero.cells.length
- valueCard  and  valueCard.segs[0].on
- valueCard  and  valueCard.caption
- factState === 'unknown'
- slots
- split
- split.scope
- sources.length
- recentVisitors.length
- recTopics.length
- item.coverUrl
- recPartners.length
- item.logo
- item.reason
- ai  and  (ai.opportunity  or  ai.problem)
- ai.opportunity
- ai.problem
- facts.lowSample
- generatedAt
- growTips.length
- sheetPhase
- ghostStyle
- sheetTopic.coverUrl

## List fields
- `lv`, `delay`, `key`, `label`, `num`, `name`, `sub`, `scope`, `initial`, `pct`, `nickname`, `topicName`, `lastAtText`, `metaText`, `coverUrl`, `memberId`, `logo`, `reason`, `title`, `cta`, `cover`

## Visible copy
- 店铺参谋
- {{errorNeedsLogin ? '请先登录' : errorIsDenied ? '当前身份不能查看店铺数据' : '店铺数据加载失败'}}
- 店铺数据没加载完整
- 正在更新经营数据…
- 近7天
- 近30天
- 近90天
- 今天
- 到店
- 打卡
- 核销
- 到店时段
- 客源主题
- 最近到店玩家
- 为你推荐的主题
- 招商中
- 看看
- 推荐联动的商家
- 看店铺
- 经营解读
- 机会
- 问题
- 数据还少，以下解读仅供参考
- 经营优化
- 场次 · 主办
- 先不用
- 去申请承接

## Navigation
- reLaunch /pages/merchant/marketing/index

## API
- /api/ai/merchant/insight
- /api/merchant/info
