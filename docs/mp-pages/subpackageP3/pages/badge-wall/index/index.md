# subpackageP3/pages/badge-wall/index/index

Title: 勋章墙

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- x-fix2 L-1(2026-11-11):玩家域一律深色,收集册不再挂 theme-light 逃生口
- 主体:单 WebGL canvas
- L0 降级:静态网格
- 计数(参考 mymind):一圈 24 颗点,按已点亮的比例一颗颗亮起;中间枚数,右边一句宋体
- R11 p1 F-12:圆环里的「N / 共 M」已经说了,不再配一句「N 枚勋章。一枚不少。」
- 2026-10-28 业主:一行两个勋章,直接看到勋章长什么样;没解锁的变灰,但还认得出是什么。勋章下面不垫灰色方块。
- x-fix2 M-2:一张图到不了只让这一枚退回徽记/星标,不影响整面墙
- x-fix2 M-2:加载失败按全站口径只留空白遮罩,但收集册页头(标题 + 勋章/邮票/藏品)照常在,整页不再一片空
- 列表模式首屏加载占位:数据未到前不留空白黑屏
- 原生 WebGL 覆盖层:普通 view 会被 canvas 原生层压住,返回必须留在 cover-view 上
- 信息层必须继续使用 cover-view，避免被 WebGL 原生层压住。
- 2026-10-27 owner P-30:去掉「墙 / 列表」切换,只有一页:上面已点亮,下面未解锁
- 请求失败/部分数据失败:身份卡仍可见,但不能把缺失的城市纪念章静默当成完整结果
- 类别小胶囊:放在标题下一行(不跟叉挤在标题行);它就是原来「来源」那一格说的事,来源行因此删掉
- 双样式:珐琅勋章可进 3D 转台细看;发光勋章墙上本体即是终态
- 2026-10-28 珐琅徽章离屏画布:只用来生成徽记图,不显示

## Actions
- `onFbTap`
- `goBack`: opens navigateBack /pages/member/index/index, navigateBack
- `closeSheet`
- `goBadge3d`: opens navigateTo /subpackageP3/pages/badge-3d/index
- `closeFly`
- `onFlyPin`

## State branches
- viewMode === 'list'
- viewMode === 'wall'  and  (not loaded  or  badges.length)
- not glFail  and  not loadFail  and  not partialFail
- item.iconUrl  and  not iconBroken[index]
- viewMode === 'list'  and  badges.length  and  not loadFail  and  not partialFail
- group.title
- item.iconUrl  and  not iconBroken[item._idx]
- viewMode === 'list'  and  (loadFail  or  partialFail)  and  not wallAuthRequired
- viewMode === 'list'  and  not loaded  and  not loadFail  and  not partialFail
- loaded  and  not badges.length  and  not loadFail  and  not partialFail
- viewMode === 'wall'
- loaded
- focusText
- loadFail  or  partialFail  or  (glFail  and  viewMode === 'wall')
- not sheet.iconUrl  and  pins[sheet.pinId]  and  sheet.locked
- sheet.cond
- sheet.style=='enamel'  or  (not sheet.iconUrl  and  sheet.pinId  and  not sheet.locked)
- fly.show

## List fields
- `iconUrl`, `name`, `_idx`

## Visible copy
- 还没有点亮勋章
- 勋章墙
- 正在唤醒勋章…
- 获得时间
- 查看 3D 徽章

## Navigation
- navigateTo /subpackageP3/pages/badge-3d/index
- switchTab /pages/index/index
- switchTab /pages/member/index/index

## API
- /api/medal/wall
- /api/badge/wall-v2
