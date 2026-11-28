# subpackageP3/pages/stamp-camera/index/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 原型的快门:62 的白圆 + 4px 半透白描边,居中压在卡的底边内。

## Actions
- `onBack`: opens navigateBack /subpackageP3/pages/stamp-album/index/index, navigateBack
- `openSetting`
- `onShutter`
- `onRetake`
- `onSave`

## State branches
- not shot  and  camOn
- not shot  and  not camErr
- camErr
- camErrCanOpenSettings
- shot  and  saveError
- shot

## List fields
- (none)

## Visible copy
- 去设置里开启
- 返回上一页
- 重拍

## Navigation
- redirectTo /subpackageP3/pages/stamp-album/index/index

## API
- /api/roam/stamp/create
