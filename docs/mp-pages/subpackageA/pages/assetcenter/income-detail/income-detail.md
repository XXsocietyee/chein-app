# subpackageA/pages/assetcenter/income-detail/income-detail

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- G-10 / M-35(2026-10-29):商家从账户收益进来(theme=merchant)整页浅色,含加载骨架
- §19/§27.10:分佣是营销分配投影,与上面的收益明细是两条账,不相加;只在服务端有本人分项时出现

## Actions
- (no tap handlers)

## State branches
- not merchantView  and  revState not == 'hidden'
- revTab === 'income'
- not merchantView

## List fields
- (none)

## Visible copy
- 收益明细

## Navigation
- redirectTo /subpackageA/pages/assetcenter/earnings/index

## API
- (none)
