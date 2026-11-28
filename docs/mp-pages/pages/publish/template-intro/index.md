# pages/publish/template-intro/index

Title: 创建节点玩法

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 玩家深底(owner 定稿);商家身份进来时按「商家恒浅」挂商家主题
- x-fix4 A-4:没有精选示例就什么都不画(不写「暂无」说明句、不留一块空态区),主张文案与按钮照常
- 圆圈要从按钮后面过:画布在部分环境按原生层压在最上面,所以按 #tiBtn 的位置在画布上挖掉按钮形状
- 换页:整页虚化时叠一层染色

## Actions
- `goCreate`: opens navigateTo /pages/publish/temp/index

## State branches
- cardCount
- not cardCount  and  cardsLoading
- navigationError

## List fields
- (none)

## Visible copy
- 精选示例暂未加载
- 创建页面没有打开
- 把你玩过的一段路
- 做成别人也能走的玩法

## Navigation
- navigateTo /pages/publish/temp/index

## API
- /api/template/homeData
