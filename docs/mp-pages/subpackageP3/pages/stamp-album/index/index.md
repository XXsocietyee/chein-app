# subpackageP3/pages/stamp-album/index/index

Title: 集邮册

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- x-fix2 L-1(2026-11-11):玩家域一律深色,收集册不再挂 theme-light 逃生口
- 计数是权威口吻的大字:数据没回来就别先说「0 枚」(截图 057 把「0 枚」和「加载中…」同屏了)
- 续页加载才用这行字:首屏走骨架,同页不叠两个加载反馈(微信官方指南)
- 续页失败:已看到的邮票留在原地,只在页尾给这一页的重试(不整屏报错)
- 点开不是新页面:那一枚自己飞到屏幕中间放大,底下压暗;点空白处飞回去

## Actions
- `openFly`
- `retryLoad`
- `closeFly`
- `goCamera`: opens navigateTo /subpackageP3/pages/stamp-camera/index/index

## State branches
- loaded
- readAccess
- loading  and  items.length
- fly.show
- total > 0

## List fields
- `x`, `y`, `rot`, `z`, `picUrl`

## Visible copy
- {{readAccess === 'login' ? '登录后查看自己的册子' : '当前身份不能查看'}}
- 集邮册无法打开
- 还没有邮票
- 正在读取下一页
- 这一页没读到 · 点此重试

## Navigation
- navigateTo /subpackageP3/pages/stamp-camera/index/index

## API
- /api/roam/stamp/list
