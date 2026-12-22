# Continue an invitation after installing (invite-resume)
Drawing: `invite-resume.html`. New id `invite-resume`, shown once: first sign-in after installing, after the last welcome step, before home. Not for someone who came
in through a link that already opened the app.
**Idea:** an empty place that turns into your invitation.
- 有人邀请你吗 / 把收到的链接贴在这里, an empty dashed card with the paste button, 没有邀请 below. Native: the system paste button (`PasteButton`), so iOS shows no
  question and nothing is read before the tap. Never look at the clipboard by ourselves.
- Accepts our own links only: team `/j/<code>`, invitation `/e/<token>`, theme `/t/<id>`, also inside a longer pasted text and as a bare team code. Hosts come from the
  existing link configuration; do not write a domain into the code.
- Found: the card turns over (0.8 s) and shows who and what: 阿柚叫你一起走 · theme · time; title 找到了; button 加入小队 / 去看活动 / 打开主题; 以后再说.
- Not ours: 这不是城瘾的邀请, card shakes slightly, paste again. Expired: 这个邀请过期了 / 请阿柚再发一个. Full: 小队满了. Network: 重试, the pasted text stays.
- 以后再说 or leaving keeps the found invitation in 消息 › 通知; 没有邀请 goes home. Never shown again after either.
- Reuse the reading of links in `App/MPParityDeepLinkEntry.swift` and the existing join calls; the join itself needs no new server route.
**States:** empty, reading, found-team, found-event, found-theme, not-ours, expired, full, already-joined, error.
**Motion:** one card turn; Reduce Motion: fade. **Haptic:** success on found, error on not ours.
