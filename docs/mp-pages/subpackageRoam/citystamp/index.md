# subpackageRoam/citystamp/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 底垫本模式的地图截图:城市签那两屏是黑玻璃,街道和点位要透得出来(§6.5)
- ══ ② 写签:留言条 + 信箱。写完投进去,机器才吐出上一个人那张 ══
- 留言条:可以拖进投信口,也可以点下面那枚按钮
- 照片是正方形,不是拱形(§6.4)。没拍就是个虚线框,点它去拍
- 信箱是实物照片(抠底 PNG)。只有「信滑进投信口」这一层是叠上去的
- 空着也能投(§6.4):写是代价,但那一句可以不写 —— 拍了照就已经付过了
- ══ ③ 换票:打出来的是上一个来这里的人留的那张 ══
- 拉丝银打印机。撕断之后槽里留一小截纸头
- 没换到票就别画一张空小票:如实说清楚,并留一条回去的路
- TA 那句盖着灰色刮层,刮开六成才解锁「收下,出发」

## Actions
- `onBack`
- `onRetake`
- `onSend`
- `onSave`: says 需要相册权限 / 在设置里允许保存到相册后再存一次。
- `onDone`

## State branches
- step === 'write'
- photo
- step === 'print'
- torn
- not got
- not revealed
- got

## List fields
- `w`, `g`

## Visible copy
- 给下一个来这里的人留一句
- 你留的那句已经投进去了，等下一个人来换。
- 出发
- 签号
- 留签人
- 这一站的某个人
- 留于
- 留给你的一句
- 保存到相册
- 收下，出发

## Navigation
- switchTab /pages/roam/index

## API
- /api/roam/stamp/create
- /api/roam/stamp/exchange
