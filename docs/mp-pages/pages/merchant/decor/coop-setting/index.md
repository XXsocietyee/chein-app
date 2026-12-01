# pages/merchant/decor/coop-setting/index

Title: 承接设置

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `editField`
- `onSave`: calls /api/merchant/coop-profile/save
- `startEditing`
- `applyEditor`
- `discardChanges`
- `keepEditing`

## State branches
- loadState === 'loading'
- saveError
- saveReceipt
- editing
- editor.key === 'demand'

## List fields
- (none)

## Visible copy
- 当前身份不能编辑承接设置
- {{loadErrorKind === 'network' ? '网络没连上' : '承接设置加载失败'}}
- 暂时无法编辑承接设置
- 接待人数
- 可承接时间
- 收费方式
- 承接设置暂未保存
- 还没有保存
- 承接设置
- 合作诉求
- 完成
- 放弃修改
- 继续编辑

## Navigation
- redirectTo /pages/merchant/decor/index
- redirectTo /pages/merchant/apply/index

## API
- /api/merchant/coop-profile
- /api/merchant/coop-profile/save
