# Photos of a chat (chat-photos)
Drawing: `chat-photos.html`, phones 1 and 2 (phone 3 belongs to the chat agent). New id `chat-photos`, parent `channel-info`, params `id` (chat), optional `msg`.
**Idea:** a day you walked together is one block of pictures.
- 照片 + number. Sections by day (12月19日 · 周六 · 14 张), newest first; the first picture of a day is 2 × 2, the rest 1 × 1, 2 pt gaps, three columns.
- Tap: the picture grows from its place to full screen; close shrinks it back (`matchedTransitionSource` / `.navigationTransition(.zoom)` in native).
- Viewer: ✕ · name and time · ⋯ (举报, and 撤回 for my own while allowed). Strip of small pictures below; swipe sideways, pinch, double tap, pull down to close.
- Three actions: 存到相册 (add-only photo permission, asked on first tap; done = a tick in place of the icon), 发给朋友 (opens `send-to-chat`; sends the
  picture again, not a link), 在聊天里看 (opens the chat at that message).
- Pictures under review or removed are never listed. Someone blocked: their pictures are hidden.
- Server: no list of a chat's pictures yet. Ask in the PR for `GET /api/im/media?conversationId&beforeId&limit` → id, senderId, name, url, thumbnail, width, height,
  time. Until then, outside DEBUG, build the list from the messages already loaded on the phone and load older ones as the person scrolls; no total
  number in that case.
**States:** normal, one picture, viewer, saving, saved, save denied (去设置打开), empty (还没有照片), loading (grey tiles), error + 重试, offline (already loaded ones stay).
**Haptic:** light when the strip snaps, success on saved.
