# pages/merchant/decor/gallery/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `removeGallery`
- `addGallery`
- `save`: calls /api/merchant/decor/save
- `discardChanges`
- `keepEditing`

## State branches
- loadState not == 'login'
- loadState === 'login'
- refreshing
- gallery.length < 9
- loadState === 'ready'
- saveError
- saveReceipt

## List fields
- (none)

## Visible copy
- 门店相册
- 登录后编辑门店相册
- 当前身份不能编辑门店相册
- {{loadErrorKind === 'network' ? '网络没连上' : '相册加载失败'}}
- 暂时无法上传门店相册
- 门店相册暂未保存
- 还没有保存
- 正在刷新门店相册…
- 保存相册
- 离开后，本次相册修改不会保留。
- 放弃修改
- 继续编辑

## Navigation
- redirectTo /pages/merchant/decor/index
- redirectTo /pages/merchant/apply/index

## API
- /api/merchant/coop-profile
- /api/merchant/decor/save
