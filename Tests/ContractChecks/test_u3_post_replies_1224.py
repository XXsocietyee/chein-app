"""ui-3 batch 29 (12-24): like and reply under a comment on the live post page.

The approved page (proto/studio-1221, threads.js `post-detail`) has a heart with a number and a reply button under every
comment. The native page sends both through the community writer the old screen uses (`.communityCommentLike`,
`.communityComment` on `.comment(postID:commentID:)`), offers them under the old screen's conditions, draws an answer as
the approved page does (`↳ 名字：…`), and keeps repost hidden.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L06 = ROOT / 'CheinUI/Sources/L06Messages'


def code(path):
    return path.read_text(encoding='utf-8')


def body(src, signature):
    """The text of one Swift function, from its signature to its closing brace."""
    start = src.index(signature)
    depth = 0
    for index in range(src.index('{', start), len(src)):
        if src[index] == '{':
            depth += 1
        elif src[index] == '}':
            depth -= 1
            if depth == 0:
                return src[start:index + 1]
    raise AssertionError(signature)


class PostRepliesDataTests(unittest.TestCase):
    def test_protocol_has_both_writes_with_a_failed_default(self):
        src = code(ROOT / 'CheinUI/Sources/CheinRoute/CheinCommunity.swift')
        self.assertIn('func setCommentLike(postID: Int, commentID: Int, liked: Bool) async -> CheinSafetyResult\n', src)
        self.assertIn('func reply(postID: Int, commentID: Int, text: String) async -> CheinSafetyResult\n', src)
        defaults = src[src.index('public extension CheinCommunityData {'):]
        self.assertIn('var sendsCommentActions: Bool { false }', defaults)
        self.assertIn('func setCommentLike(postID: Int, commentID: Int, liked: Bool) async -> CheinSafetyResult { .failed(message: nil) }', defaults)
        self.assertIn('func reply(postID: Int, commentID: Int, text: String) async -> CheinSafetyResult { .failed(message: nil) }', defaults)

    def test_live_sends_the_old_screens_commands_through_the_coordinator(self):
        src = code(ROOT / 'App/CheinDataCommunityLive.swift')
        like = body(src, 'func setCommentLike(')
        self.assertIn('.communityCommentLike(enabled: liked, requestID: UUID().uuidString)', like)
        self.assertIn('target: .comment(postID: postID, commentID: commentID)', like)
        reply = body(src, 'func reply(')
        self.assertIn('.communityComment(text: body, requestID: UUID().uuidString)', reply)
        self.assertIn('target: .comment(postID: postID, commentID: commentID)', reply)
        self.assertIn('session.socialActionCoordinator.sendImmediately(command, target: target, ownerID: owner)', src)
        # Nothing new is sent: no request built here, no path written here.
        self.assertNotIn('URLRequest', src)
        self.assertNotIn('api/v1/community/comments', re.sub(r'///.*', '', src))
        offered = body(src, 'var sendsCommentActions: Bool {')
        self.assertIn('availability(for: .communityCommentLike(enabled: true, requestID: ""), target: probe) == .approved', offered)
        self.assertIn('availability(for: .communityComment(text: "", requestID: ""), target: probe) == .approved', offered)

    def test_the_released_app_admits_all_three_paths(self):
        src = code(ROOT / 'Core/ChinaReviewedRouteCapability.swift')
        self.assertIn('"/api/v1/community/comments/{}/actions": .liveInProduction', src)
        self.assertIn('"/api/v1/community/posts/{}/comments": .liveInProduction', src)
        # The unlike has no mark of its own and is in the owner grant, as the post's own unlike.
        grant = src[src.index('static let socialRoamOwnerGrant'):]
        grant = grant[:grant.index(']')]
        self.assertIn('"/api/v1/community/comments/{}/actions/LIKE"', grant)
        self.assertIn('"/api/v1/community/posts/{}/actions/LIKE"', grant)
        for path in ('/api/v1/community/comments/{}/actions', '/api/v1/community/comments/{}/actions/LIKE',
                     '/api/v1/community/posts/{}/comments'):
            self.assertNotIn('"%s": .missing' % path, src)
            self.assertNotIn('"%s": .newBackendOnly' % path, src)

    def test_live_passes_parent_and_visible_state(self):
        src = code(ROOT / 'App/CheinDataL06MessagesLive.swift')
        self.assertIn('parentID: comment.parentID, rootID: comment.rootID,', src)
        self.assertIn('visible: comment.lifecycle == "PUBLISHED" && comment.approvalState == "VISIBLE"', src)
        self.assertIn('commentsOpen: post.lifecycle == "PUBLISHED" && post.commentPolicy != "OFF"', src)


class PostRepliesPageTests(unittest.TestCase):
    def setUp(self):
        self.src = code(L06 / 'PostViews.swift')

    def test_the_row_follows_the_offer(self):
        row = body(self.src, 'private func replyRow(')
        self.assertIn('if offersCommentLike(reply) || offersCommentReply(reply) {', row)
        self.assertIn('if offersCommentLike(reply) {', row)
        self.assertIn('if offersCommentReply(reply) {', row)
        self.assertNotIn('if livePost == nil {', row)
        menu = body(self.src, 'private func replyMenu(')
        self.assertIn('if offersCommentReply(reply) { items.insert(L06MenuItem("回复", "Reply") { target(reply) }, at: 0) }', menu)

    def test_heart_in_the_text_colour_never_red(self):
        row = body(self.src, 'private func replyRow(')
        self.assertIn('.foregroundStyle(reply.liked ? CheinPaper.ink : threadSecondary)', row)
        self.assertNotRegex(row, r'danger|\.red\b|FF3040|CheinColor\.error')
        self.assertIn('.accessibilityLabel(Text(CheinCopy(zh: "赞", en: "Like").text(lang)))', row)
        self.assertIn('.accessibilityValue(Text(countText(reply.likes)))', row)
        self.assertIn('.accessibilityAddTraits(reply.liked ? .isSelected : [])', row)
        self.assertIn('CheinCopy(zh: "回复 \\(reply.who.zh)", en: "Reply to \\(reply.who.en)")', row)
        self.assertEqual(row.count('.frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)'), 2)

    def test_like_shows_at_once_and_is_taken_back(self):
        like = body(self.src, 'private func likeLiveComment(')
        self.assertTrue(like.split('\n')[1].strip() == 'if asksSignIn() { return }')
        self.assertIn('guard !commentWrites.isLiking(commentID) else { return }', like)
        self.assertIn('show: { setCommentLike(rowID, liked: next', like)
        self.assertIn('setCommentLike(rowID, liked: before.liked, likes: before.likes)', like)
        self.assertIn('guard !Task.isCancelled, liveID == postID', like)
        self.assertIn('CheinSafety.failureText(result)', like)

    def test_reply_keeps_the_text_until_done(self):
        reply = body(self.src, 'private func replyLive(')
        self.assertTrue(reply.split('\n')[1].strip() == 'if asksSignIn() { return }')
        self.assertIn('commentWrites.reply(community, postID: id, commentID: commentID, text: text)', reply)
        self.assertIn('guard !Task.isCancelled, liveID == id', reply)
        failure = reply[reply.index('guard result == .done else {'):]
        failure = failure[:failure.index('return\n') + 7]
        self.assertNotIn('draft', failure)
        self.assertIn('draft = L06CommentWrites.draft(after: result, typed: draft)', reply)
        self.assertIn('await loadLive(id, keepShown: true)', reply)
        send = body(self.src, 'private func sendReply(')
        self.assertIn('replyLive(liveID, to: reply, text: text)', send)
        target = body(self.src, 'private func target(')
        self.assertIn('if asksSignIn() { return }', target)
        self.assertIn('guard offersCommentReply(reply) else { return }', target)

    def test_answer_in_the_approved_form(self):
        rows = body(self.src, 'static func liveReplies(')
        self.assertIn('answers: own,', rows)
        self.assertIn('text: CheinCopy(zh: comment.body, en: comment.body)', rows)
        self.assertNotIn('↳', rows.split('///')[-1])
        self.assertIn('CheinCopy(zh: "↳ \\(who.zh)：\\(text.zh)", en: "↳ \\(who.en): \\(text.en)")', self.src)
        proto = code(ROOT / 'proto/pages/channel/threads.js')
        self.assertIn("'\\n↳ '", proto)

    def test_every_answer_keeps_its_own_actions(self):
        line = body(self.src, 'private func answerLine(')
        self.assertIn('.l06Hold { answerMenuForLine(answer) }', line)
        self.assertIn('.accessibilityElement(children: .ignore)', line)
        self.assertIn('CheinCopy(zh: "\\(answer.who.zh)，\\(answer.text.zh)"', line)
        self.assertIn('.font(.chein(.body))', line)
        self.assertIn('.foregroundStyle(CheinPaper.ink)', line)
        menu = body(self.src, 'private func answerMenu(')
        self.assertIn('contentMenu(text: answer.text, authorID: answer.authorID, mine: answer.mine, deletable: answer.deletable,\n                                target: Self.answerTarget(answer))', menu)
        self.assertIn('stageMenu(answer.who, items: items)', menu)
        comment = body(self.src, 'private func replyMenu(')
        self.assertIn('contentMenu(text: reply.text, authorID: reply.authorID, mine: reply.mine, deletable: reply.deletable,\n                                target: Self.commentTarget(reply))', comment)
        shown = body(self.src, 'static func shownAnswers(')
        self.assertIn('reply.answers.filter { !blocked(memberID($0.authorID)) }', shown)
        row = body(self.src, 'private func replyRow(')
        self.assertIn('ForEach(shownAnswers(reply)) { answer in', row)
        self.assertIn('Text(countText(shownReplyCount(reply)))', row)
        # The sample page uses the same field: one drawing.
        send = body(self.src, 'private func sendReply(')
        self.assertIn('replies[index].answers.append(ThreadAnswer(', send)
        self.assertNotIn('↳', send)

    def test_own_content_offers_delete_after_asking(self):
        menu = body(self.src, 'private func contentMenu(')
        self.assertIn('L06CommentWrites.menuEnd(live: livePost != nil, authorID: authorID, mine: mine, deletable: deletable,', menu)
        self.assertIn('writer: community?.deletesComments == true', menu)
        end = body(self.src, 'static func menuEnd(')
        self.assertIn('guard mine else { return .report }', end)
        self.assertIn('return deletable && writer ? .delete : .nothing', end)
        ask = body(self.src, 'private func askDeleteLive(')
        self.assertIn('stageAsk(CheinCopy(zh: "删除这条评论?", en: "Delete this comment?")', ask)
        self.assertIn('CheinCopy(zh: "此操作不可撤销，评论内容无法找回"', ask)
        self.assertIn('confirm: CheinCopy(zh: "删除评论", en: "Delete comment")', ask)
        delete = body(self.src, 'private func deleteLiveComment(')
        self.assertIn('guard !Task.isCancelled, liveID == postID', delete)
        failure = delete[delete.index('guard result == .done else {'):]
        failure = failure[:failure.index('return\n') + 7]
        self.assertNotIn('remove', failure)
        self.assertLess(delete.index('guard result == .done else {'), delete.index('L06CommentWrites.remove('))
        self.assertIn('session.toast("回复已删除", "Reply deleted")', delete)
        self.assertNotIn('offerUndo', delete)
        self.assertIn('if let rowID = removed.rowID, replyTarget == rowID { replyTarget = nil }', delete)
        self.assertNotIn('draft =', delete)

    def test_writer_deletes_through_the_old_screens_ways(self):
        src = code(ROOT / 'App/CheinDataCommunityLive.swift')
        delete = body(src, 'func deleteComment(')
        self.assertIn('session.squareReader.deleteOwnLegacyComment(commentID: commentID)', delete)
        self.assertIn('SquareDeletionTarget(post: post, comment: comment)', delete)
        self.assertIn('SquarePlayerDeletionHost.coordinator(session)', delete)
        self.assertIn('guard deletingComments.insert(commentID).inserted else', delete)
        defaults = code(ROOT / 'CheinUI/Sources/CheinRoute/CheinCommunity.swift')
        defaults = defaults[defaults.index('public extension CheinCommunityData {'):]
        self.assertIn('var deletesComments: Bool { false }', defaults)
        live = code(ROOT / 'App/CheinDataL06MessagesLive.swift')
        self.assertIn('mine: Self.isOwn(comment, viewer: viewer),', live)
        self.assertIn('guard let target = SquareDeletionTarget(post: post, comment: comment) else { return false }', live)

    def test_repost_stays_hidden_on_a_live_post(self):
        repost = body(self.src, 'private var repostAct: some View {')
        self.assertIn('if livePost == nil {', repost)


class PostRepliesSampleTests(unittest.TestCase):
    def test_reply_state_is_debug_only_and_listed(self):
        sample = code(L06 / 'L06LiveSample.swift').strip()
        self.assertTrue(sample.startswith('#if DEBUG'))
        self.assertTrue(sample.endswith('#endif'))
        self.assertEqual(sample.count('#if DEBUG'), 1)
        self.assertIn('case "live-reply": answer = .reply', sample)
        self.assertIn('extension L06LiveSample: CheinCommunityData {', sample)
        self.assertIn('parentID: 9001, rootID: 9001', sample)
        states = code(L06 / 'host-states.txt').split()
        for state in ('post-detail@live', 'post-detail@live-reply'):
            self.assertIn(state, states)
        page = code(L06 / 'PostViews.swift')
        writer = body(page, 'private var community: (any CheinCommunityData)? {')
        self.assertIn('#if DEBUG\n        if let sample = L06Live.sample as? any CheinCommunityData { return sample }\n        #endif', writer)


if __name__ == '__main__':
    unittest.main()
