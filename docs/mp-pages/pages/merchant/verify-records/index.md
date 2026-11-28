# pages/merchant/verify-records/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 今天:本店今天的有效核销,按主题、再按场次分组;与下面的记录列表各读各的,各有各的失败态
- 2026-11-02 X-5:分段只挂一份,空态与列表之间切换时胶囊滑动而不是重建

## Actions
- `onReachBottom`: calls /api/merchant/finance/redemptions

## State branches
- pageState === 'loading'
- todayState
- todayState === 'ready'
- todayState === 'error'
- session.title
- item.timeText
- pageState === 'empty'  or  pageState === 'ready'
- pageState === 'list-error'
- item.subText

## List fields
- `nameText`, `timeText`, `statusText`, `statusTone`, `subText`

## Visible copy
- 核销记录
- 核销记录加载失败
- 当前身份不能查看核销记录
- 今天的核销加载失败
- {{bucket === 'VERIFIED' ? '还没有已核销记录' : '没有已撤销记录'}}
- 今天

## Navigation
- reLaunch /pages/merchant/index/index

## API
- /api/merchant/access/me
- /api/merchant/finance/redemptions
- /api/merchant/desk/arrivals/today
