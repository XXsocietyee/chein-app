# pages/topic/pricing/partner/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 名称 + 查看 + 申请档案

## Actions
- `goFullProfile`: opens navigateTo /pages/club/detail/index
- `onDetailTap`

## State branches
- invalidLink
- not loaded
- name
- detailItems.length
- item.block
- item.link
- shareMode===1
- shareMode===2

## List fields
- `block`, `v`, `k`, `link`

## Visible copy
- 合作链接已失效
- 合作信息加载失败
- 缺少合作方信息
- 查看
- 暂无档案
- 合作条款
- 结算方式
- 分成比例
- 固定合作费
- 锁定时间
- 开售即锁定

## Navigation
- navigateTo /pages/club/detail/index
- redirectTo /pages/topic/pricing/index
- switchTab /pages/template/index

## API
- /api/topic/pricing/preview
- /api/club/detail
- /api/merchant/public-detail
