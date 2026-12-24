# Dead ends in Release: lanes L02, L06, L11, L12, L13, L14, L17 (player half), channel, impact pages, widgets-gallery

Read-only code audit. No app code, tests or project files changed.

## 1. Head and counts

- Batch branch `ui/batch-1222-b27`, head used: `684858dda` (2026-12-23). (WORK IN PROGRESS: lanes still being added.)
- Release facts used everywhere below:
  - `CheinData.samplesAllowed` is false outside DEBUG (`CheinUI/Sources/CheinRoute/CheinData.swift:26-32`). `releaseSamplePages` is empty (`:23`).
  - `QUESTIFY_SHARE_BASE_URL` is empty (`Config/OwnerValues.xcconfig:24`, the only definition). So `CheinShareLink.base` is nil and `CheinShareLink.isAvailable` is false (`CheinUI/Sources/CheinDesign/CheinShareLink.swift:6-8`).
  - `CheinUnservedFeature.isShown` is false outside DEBUG (`CheinUI/Sources/CheinRoute/CheinUnservedFeature.swift:38-44`).
- Counts: see the end of this file.

## 2. Confirmed faults

| no. | page id | control (label) | what happens in Release | file:line | way there | guest or signed in | smallest right fix |
|---|---|---|---|---|---|---|---|
| L06-1 | post-detail | 分享 (paperplane in the action row; also long-press › 分享, and ⋯ › 分享 on one's own post) | A sheet titled 分享 opens. It holds only the line 暂时不能分享这条内容. Nothing can be shared. | `CheinUI/Sources/L06Messages/PostViews.swift:88` presents `L06ShareSurface`; `CheinUI/Sources/L06Messages/ChannelViews.swift:154-163` keeps 复制链接 only if `CheinShareLink.isAvailable` and the other four only if `samplesAllowed`, so the list is empty and the dead line is drawn. Controls: `PostViews.swift:641-649` (`shareAct`, drawn always), `:685-690`, `:567` (`holdMenu`), `:1412` (`postMore`). | 帖文 tab (`L01Frame/Catalog.swift:209` `PostFeedPage`) > tap a live post card (`L01Frame/L01PostFeed.swift:482` `session.open("post-detail", params: card.detailParams)`) > `CheinRoutedPage` (`CheinRoute/CheinRoute.swift:323`: post-detail is in `nativeWhenLive` `:175`, so no old screen) > `CheinRoute.view` > `L06Messages/Catalog.swift:268` `PostDetailView` > tap the paperplane (`PostViews.swift:685`, `stageShare()` `:107`). | both (a guest can read a live post) | Replace `L06ShareSurface` at `PostViews.swift:88` with the existing `CheinShareSheet` (`CheinRoute/CheinShareSheet.swift:7`), which uses `CheinShareTargets` (system share sheet 分享到…, copy link only with a link). Or hide `shareAct` and both 分享 menu items while `livePost != nil`. |

## 3. Candidates not reachable in Release

### L06
- channel-info and everything behind it (ChannelAdmin toasts 已保存 / 举报, its `L06ShareSurface`): channel-info has an `unavailableTitle` (`L06Messages/Catalog.swift:42`) and draws the unavailable page (`:151-156`). Notice › 编辑 needs `channelManagement.isShown` (`L06Messages/L06UnservedGate.swift:37-39`).
- chat-photos and its save buttons: only opened from channel-info's 照片 row (`L06Messages/U3ChatPhotosView.swift:6`).
- `U3SendToChat*`: only used by `U3ChatPhotosView` (`U3ChatPhotosView.swift:223`).
- friend-profile (`FriendProfileView`, its `L06ShareSheet`): every live friend-profile route draws "没有找到这位玩家" (`L06Messages/Catalog.swift:37`, `:152-153`); live pages open member-profile (`ChatView.swift:1031-1033`).
- Live chat long-press items 标记 / 保存图片 / 转发 / 撤回 / 删除 (`ChatView.swift:1261-1270`): live chats use `liveMenu` (复制, 举报 only) (`ChatView.swift:1105`, `ChatLive.swift:180-189`).
- Live chat photo viewer save / forward / more: nil when live (`ChatView.swift:1384-1386`).
- Sample ⋯ menu (local mute / block / 举报这条消息): live uses `liveMoreItems` (`ChatView.swift:1834-1836`).
- Sample location toasts (Apple 地图 / 高德 / 腾讯): live uses `tapLive` (`ChatView.swift:971-973`).
- Team invite card with fake 已加入 / 已静音 (`L06TeamInvite.swift`): only on sample bubbles (`ChatView.swift:2600`); the live mapping makes no invite bubbles.
- post-detail sample-only controls (收藏, 不感兴趣, 保存图片, 识别二维码, follow, repost): gated by `samplesAllowed` or `livePost == nil` (`PostViews.swift:568-570`, `:1438-1449`).
- im-requests, social-privacy, channel-create: unavailable page (`L06Messages/Catalog.swift:36`); their live entries are not drawn (`IMListView.swift:696`, `People.swift:318`).

## 4. Not settled

### L06
- post-detail reply bar › 展开编辑 (`PostViews.swift:520`) pushes post-compose with no params, so a new-post editor opens and the typed reply is lost. Is a new-post editor intended here, or must it be a reply to this post?
- Live direct chat: the name button in the hero (`ChatView.swift:223-246`) does nothing when the server sends no peer id (`ChatView.swift:1031-1033`, `U3ChatLive.swift:1557`). Does the server ever omit the peer id for a direct chat?
- Are the community writes (`App/ReviewedPlayerWriteLeases.swift:98-100`) and the IM send grant (`:88`) issued to a normal Release account? If not, like / comment / send fail for everyone.
