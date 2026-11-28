# subpackageP3/pages/object-cards/index/index

Title: 藏品册

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- x-fix2 L-1(2026-11-11):玩家域一律深色,收集册不再挂 theme-light 逃生口
- 点一件:它自己从堆里飞到屏幕中间放大,底下压暗;点空白处飞回去;再点这一件打开下面的详情(转台 / 改名)
- 分类:60% 半屏,全部 + 8 类排成三列,每类一个图标,选中黑底白字
- 放大态:有转台就左右拖着转,有贴纸就看贴纸,都没有是照片卡
- BL-79:名称行本来就带编辑图标,点它进改名(POST /api/object-card/rename)
- BL-79 改名:空名/超长由后端判,报错原文回显在输入框下

## Actions
- `openCats`
- `onGather`
- `closeFly`
- `onFlyItem`
- `pickCat`
- `onRenameStart`
- `onRenameSubmit`: calls /api/object-card/rename

## State branches
- cardCount > 1
- readAccess
- fly.show
- fly.meta
- active
- active.frames.length > 1
- active.category
- active.place
- active.generating

## List fields
- `key`, `label`

## Visible copy
- {{readAccess === 'login' ? '登录后查看自己的册子' : '当前身份不能查看'}}
- 藏品册无法打开
- {{filter === '全部' ? '还没有收过东西' : '这一类还没收过东西'}}
- 分类
- {{active.title || '藏品'}}
- 改名
- 名称
- 物品信息
- 地点
- 3D 生成中
- 保存

## Navigation
- (none)

## API
- /api/object-card/list
- /api/object-card/rename
