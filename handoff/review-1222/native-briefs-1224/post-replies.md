You work for ui-3, a design lead of the iOS app 城瘾 / Chein. Repository: XXsocietyee/chein-app (public). One task, one branch, one PR.

Branch: `ui/u3-post-replies-1224` (you are allowed to push this branch), created from the newest commit of `ui/u3-look-social-1224` (#1108, it changes the same file and another agent still works on it). PR base: `ui/u3-look-social-1224`, so the PR shows only your work. Title: `[WIP] like and reply under a comment on the live post page (batch 29)`. Open the PR within the first 15 minutes, its text starts with "On top of #1108". When you finish, merge the newest `ui/u3-look-social-1224` into your branch once more. Batch 29 closes tomorrow, 12-25, about 07:00 UTC and review reads before that: aim to be ready within three hours.

## The fault
The approved page (`proto/studio-1221`, `proto/pages/channel/threads.js`, page `post-detail`) has a heart with a number and a reply button under every comment. The old iOS screen sends both to the server (`App/SquareDetailView.swift`, about lines 933–1170: `.communityCommentLike`, `.communityComment` with a comment as target; `Core/SocialActionContracts.swift`: `POST` / `DELETE api/v1/community/comments/{id}/actions`, and `parentId` in `POST api/v1/community/posts/{id}/comments`). The new native page (`CheinUI/Sources/L06Messages/PostViews.swift`) hides them as soon as the post is a real one (`livePost == nil`, about lines 281, 461–501, 565, 634), so a player can neither like nor answer a comment.

## What to build
1. **Data.** `CheinCommunityData` (`CheinUI/Sources/CheinRoute/CheinCommunity.swift`) gets a like for a comment and a reply to a comment. Give both a default in a protocol extension that answers `.failed(message: nil)`, so that every other type that conforms still compiles. `App/CheinDataCommunityLive.swift` sends them through the same `socialActionCoordinator.sendImmediately` as today, with the target `.comment(postID:commentID:)` and exactly the commands of the old screen. Nothing new is sent. The answer is the server's; nothing counts as done before it.
2. **When it is offered.** The same conditions as the old screen (`Core/SquareCommunityActionAccess.swift`, the community capabilities, `viewerCanComment`, comment policy, a comment that is visible, not a legacy post). First check in `Core/ChinaReviewedRouteCapability.swift` in which list the two paths stand and what that means for the released app against the live server. If a released app refuses one of them, the button for it stays hidden, and you say so in the first lines of the PR text. No button that can only fail.
3. **Like.** The row of the approved page: heart and number (`countText`), filled in the text colour when liked, never red. The tap shows the new state at once and takes it back with the page's existing failure line when the server says no. A second tap while the first is on its way does nothing. A guest gets the sign-in, as for the post's own heart.
4. **Reply.** The reply button and 回复 in the comment's menu set the comment as the target of the reply field at the bottom, as the sample page does today (name of the person, × to leave). Sending goes to the server with the comment as parent. The text stays in the field until the server has answered, and stays after a failure. After success the comments are read again and the new count is the server's.
5. **How an answer to a comment is shown.** Look at what the server returns (`Core/SquareContracts.swift`, `parentID`) and at how the old screen shows it, then use the approved page's own form for an answer. If the approved page has none, show it as a normal comment whose text starts with 回复 and the name, as the old screen or the mini-program does. No new element.
6. **Repost** stays hidden: the server has no action for it.
7. The live sample (`post-detail@live`) shows the row; add a state with one answer to a comment. DEBUG only.

Your files: `CheinUI/Sources/L06Messages/PostViews.swift` and what it needs in `L06MessagesData.swift` / `L06MessagesFixtureData.swift`, `CheinUI/Sources/CheinRoute/CheinCommunity.swift`, `App/CheinDataCommunityLive.swift`, `App/CheinDataL06MessagesLive.swift` (only if the parent id or the visible state of a comment is not passed on), `L06Messages/host-states.txt`, their tests, and one new file in `Tests/ContractChecks`. No new file in `App/`. Do not change the old screen or `Core`.

## Rules
- The approved HTML is the only visual spec. No new element, text or colour. Black, white and grey; red only for errors.
- Nothing may be cut at the largest text size. Touch areas at least 44 pt. VoiceOver: 赞 with the number and the state, 回复 with the person's name. After every `await`: `guard !Task.isCancelled else { return }` where the page may be gone.
- No sample data in Release. No edits in `CheinUI/Sources/CheinDesign`, `proto/games`, `project.pbxproj`, `CheinUI/Package.swift`, shared route tables or string tables; list what you need from there in the PR text.
- iOS 17 is the minimum. One commit per point, push after each. Tests for: like sent, taken back after a failure, double tap, reply with parent, text kept after a failure, hidden when not offered, guest. Every commit message contains `[skip ci]` and ends with
Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
- Run the contract suite with CI's discovery on the parent and on your head: the same failing list. There is no Swift toolchain, so read every change twice (types, optional closures, `@ViewBuilder`, actor isolation, braces) and say plainly what was not compiled.
- No secrets, server addresses or real people's data. No Mac CI runs, no `ci-mac` label, no merge.

The PR text has one table (point, approved, before, after, file, test, commit) and this line, which a script reads, exactly in this form:
Pictures: post-detail post-detail@live
It ends with: 🤖 Generated with [Claude Code](https://claude.com/claude-code)
When finished, comment on the PR: "Ready for ui-3", the head commit, what you tested with the result, and anything you could not check. If ui-3 or review writes a comment on this PR later, that is part of this task: do it, push to the same branch and report again.
