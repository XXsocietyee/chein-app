# pages/merchant/predict/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 今天不给答案,明天这一轮就作废 —— 这一档要红
- 结算发券且只能结一次,所以要二次确认,并且把后果写清楚;按钮横排(2026-09-18 用户定)

## Actions
- `onPickOption`
- `onCancelPick`
- `onAskConfirm`: says 选对的人会按你配的规则拿到奖励。这一轮只能公布一次，公布后不能改。
- `onOpenRound`

## State branches
- pageState === 'login'
- item.deadlineText
- openId === item.rid
- pickedKey === opt.key

## List fields
- `nodeName`, `playDay`, `deadlineText`, `question`, `betText`, `options`, `rid`, `optionText`

## Visible copy
- 预测待答
- 登录后查看预测
- 待答列表加载失败
- 当前身份不能公布预测答案
- 没有等你给答案的预测
- 公布答案「{{confirm.label}}」？
- 选出正确答案
- 先不给
- 就是这个
- 给答案

## Navigation
- reLaunch /pages/merchant/index/index

## API
- /api/merchant/access/me
- /api/merchant/predict/inbox
- /api/merchant/predict/settle
