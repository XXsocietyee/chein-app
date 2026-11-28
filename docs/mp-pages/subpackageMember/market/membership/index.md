# subpackageMember/market/membership/index

Title: 城瘾30天通行证

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- l-icons:钥匙是奖励时刻,用 3D 玻璃序列帧(proto/icons A 风格烤帧)
- OR-019:开通与续买统一放底栏;OR-024:开通按钮上方固定同意须知(不自动续费、退款为整单)

## Actions
- `goLibrary`: opens navigateTo /subpackageMember/market/library/index
- `onPlan`
- `goOrder`
- `onBuy`

## State branches
- state === 'loading'
- view.active  and  view.untilText
- view.card.planLabel  or  view.card.badge  or  view.card.teammate
- view.card.planLabel
- view.card.teammate
- view.card.badge
- view.card.progress
- view.count not == null
- view.plans.length
- item.best
- view.facts.length
- buyError
- state === 'ready'  and  view.enabled

## List fields
- `code`, `on`, `line`, `price`, `best`, `k`, `v`

## Visible copy
- 城瘾30天通行证
- 加载失败
- 商家账号没有通行证
- 通行证暂未开放
- 查看包含主题
- 最划算

## Navigation
- navigateTo /pages/topic/index/index
- navigateTo /subpackageMember/market/library/index
- switchTab /pages/member/index/index

## API
- /api/platform-pass
