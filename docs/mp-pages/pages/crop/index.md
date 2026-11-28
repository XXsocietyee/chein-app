# pages/crop/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- waiting 明确为加载态，不使用裸文字占位，也不冒充无源空态。
- M-09:框外整圈压暗(浅色版提亮),图不再被框裁掉;圆形取景就是圆洞;非圆框里画三分线
- 离屏画布:仅用于导出,不可见但必须在渲染树里(display:none 会拿不到节点)

## Actions
- `onCancel`
- `onReset`
- `onConfirm`
- `onUseOriginal`

## State branches
- sourceState === 'missing'
- ready
- not round
- exportError
- sourceState === 'ready'

## List fields
- (none)

## Visible copy
- 没有可裁剪的图片
- 图片没能打开
- 正在准备图片
- 裁剪没有完成
- 还原
- 使用原图

## Navigation
- reLaunch /pages/index/index

## API
- (none)
