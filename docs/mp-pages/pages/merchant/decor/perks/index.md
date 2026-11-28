# pages/merchant/decor/perks/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 危险动作三段式确认:文案来自 utils/danger-actions.js,页面只给 key
- BL-17 物理返回守卫(照 decor 主页):编辑表单或放弃确认开着时,返回键/侧滑先关最上层,不直接退页。

## Actions
- `askDelete`
- `openForm`
- `save`: calls /api/coop/perk-template/save
- `discardForm`
- `keepForm`

## State branches
- loadState === 'loading'
- deleteError
- refreshing
- not perks.length
- item.retailValue not = null
- item.unitCost not = null
- item.quotaText
- item.validText
- loadState === 'ready'  and  not formVisible
- saveReceipt
- formVisible
- fieldErrors.name
- fieldErrors.retailValue
- fieldErrors.unitCost
- fieldErrors.quota
- fieldErrors.validEnd
- saveError

## List fields
- `name`, `quotaText`, `validText`, `id`

## Visible copy
- {{formVisible ? '添加常备权益' : '常备权益'}}
- 当前身份不能编辑权益
- 权益加载失败
- 常备权益暂未删除
- 还没有常备权益
- 还没有保存
- 成本价
- 有效期
- 放弃修改
- 继续编辑

## Navigation
- redirectTo /pages/merchant/decor/index

## API
- /api/coop/perk-template/list
- /api/coop/perk-template/save
- /api/coop/perk-template/delete
