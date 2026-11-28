# pages/topic/pricing/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- CU-C-70 + P-34(第四轮):成团人数空/0 时当场在这一栏下面用红字说清,不再是卡片底部的蓝色提示框。
- CU-C-99:「乙-2」是内部条款编号,不该出现在给主理人看的标题里。
- 第四轮(业主:多票价):作者发了几张票时逐张确认终价,每张预填作者的价、各自对地板校验;一张票照旧用滑块。

## Actions
- `recalculate`
- `onSliderChange`
- `goPartner`: opens navigateTo /pages/topic/merchantinfo/merchantinfo, navigateTo /pages/topic/pricing/partner/index
- `confirmPrice`: calls /api/topic/pricing/confirm; says 终价已确认

## State branches
- loading  and  not hasPreview
- errorText  and  hasPreview
- loading  and  hasPreview
- not isFreeExplore
- subType==='guided'  and  not isFreeExplore  and  not priced
- teamSizeError
- subType==='guided'  and  tickets.length > 1
- item.error
- item.feeText
- referenceText
- not isFreeExplore  or  floorPositive
- selfPriceError
- feeText
- referenceDeltaText
- pendingRows.length
- lineup.length
- priced
- submitError

## List fields
- `price`, `error`, `feeText`, `takeHomeText`, `name`, `money`, `reason`, `termsText`

## Visible copy
- 确认终价
- 定价信息加载失败
- 最新定价暂未取回
- 终价确认失败
- 正在确认最新定价…
- 带队成本
- 本团带队总成本
- 成团人数
- 重新计算地板
- 最低价
- 你的终价
- 平台服务费
- 预计到手
- 结算待处理
- 合作阵容

## Navigation
- redirectTo /pages/topic/index/index
- switchTab /pages/template/index
- navigateTo /pages/topic/merchantinfo/merchantinfo
- navigateTo /pages/topic/pricing/partner/index

## API
- /api/topic/pricing/preview
- /api/club/detail
- /api/merchant/public-detail
- /api/topic/pricing/sale-status
- /api/topic/pricing/settlement-pending
- /api/topic/pricing/confirm
