# 私信请求 (im-requests) — new page id
Old: no prototype page. Native already has a list flow: `L06Messages/IMRequests.swift` (Entry, list, decision bar) — extend its data and rules, replace its look.
**Idea:** one stranger at a time; decide and move on.
- Title 私信请求. A deck of cards, the next two peek out below. Card: 96 pt picture, name, what you share (你们都在外滩夜行俱乐部) or the city, the message, 忽略 and 接受.
- ⋯ on the card: 查看主页, 举报并拉黑 (red). The alert names the person. 忽略 removes the request without telling the sender.
- Under the deck: 接受之前，对方不知道你看过 and the button 谁可以私信我 (opens `social-privacy`).
- 接受 opens nothing by itself: the card flies right, a toast 可以和许言聊天了 with 打开. Last card gone: 都处理完了.
- More than five requests: a small button 列表 switches to a plain list with the same two actions.
- Sender's side (second phone) is a state of the chat: picture, name, one sent message, 对方接受后可以继续聊, and the locked field 等待林夕接受. ⋯ offers 撤回请求 and 拉黑.
**Motion:** the card follows the finger and rotates up to 14°; past 90 pt or a fast flick it leaves with the finger's speed, otherwise it springs back; the deck moves up (.45, .8). **Haptic:** light at the threshold, success on accept.
**States:** normal, one, many, list, empty, loading, error, offline, waiting (sender), declined-silent (looks the same as waiting).
**Rules:** owner decision 33 and App Review 1.2: one text only, report and block always reachable. No endpoint yet, so off outside DEBUG.
**Accessibility:** the card has the actions 接受, 忽略, 举报并拉黑; swiping is never the only way.
**Whose page:** the sender's locked chat is the state `waiting` of `im-requests` in your own file; the chat page belongs to another agent.
