"""all-in 11 imlist (12-26): the live 消息 list marks read, mutes, deletes and marks all read on the server.

Before: the live rows had no row writes (`offersLocalEdits(live: true) == false` left them out) and every failed list
read said 网络异常. Now the live rows use the old screen's writers (MessagingHomeView.rowSwipeActions:
IMConversationRowActions, IMSafetyCoordinator, IMConversationReadAll), each only while its route is issued and both
Release gates admit it; a refused read keeps the server's sentence on the Chinese page.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VIEW = ROOT / "CheinUI/Sources/L06Messages/IMListView.swift"
LIVE = ROOT / "App/CheinDataL06MessagesLive.swift"
CORE_GATE = ROOT / "Core/ChinaReviewedRouteCapability.swift"
APP_ROUTES = ROOT / "App/ReviewedProductionRoutes.swift"
COMPOSITION = ROOT / "App/AppCompositionRoot.swift"
OLD_SCREEN = ROOT / "App/MessagingHomeView.swift"
SWIFT_TESTS = ROOT / "CheinUI/Tests/L06MessagesTests/IMListLiveMenuTests.swift"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def code(text: str) -> str:
    """The source without // comments, so a comment never satisfies a check."""
    return "\n".join(line.split("//", 1)[0] if not line.strip().startswith("///") else "" for line in text.splitlines())


def body(src: str, signature: str) -> str:
    """The text of one function: from its signature to the next declaration at the same indent."""
    start = src.index(signature)
    rest = src[start + len(signature):]
    match = re.search(r"\n    (?:private |static |public |@discardableResult|func |var |// MARK)", rest)
    return signature + (rest[: match.start()] if match else rest)


def list_part(src: str) -> str:
    return src[src.index("// MARK: im-list"): src.index("// MARK: post-detail")]


class BothReleaseGatesAdmitTheThreeWrites(unittest.TestCase):
    def test_core_gate_wires_read_mute_delete(self):
        src = read(CORE_GATE)
        wired = src[src.index("private static let wiredPatterns"):]
        wired = wired[: wired.index("]")]
        for path in ("/api/im/read", "/api/im/mute", "/api/im/delete"):
            self.assertIn(f'"{path}"', wired)
            self.assertRegex(src, re.escape(f'"{path}": .liveInProduction'))

    def test_app_gate_admits_the_three_forms_through_guarded_send(self):
        routes = read(APP_ROUTES)
        form = routes[routes.index("enum ReviewedProductionFormMutationRoute"):]
        form = form[: form.index("enum ReviewedPlayGapRoute")]
        self.assertIn('appendingPathComponent("api/im/delete").absoluteString', form)
        self.assertIn('appendingPathComponent("api/im/read").absoluteString', form)
        self.assertIn('appendingPathComponent("api/im/mute").absoluteString', form)
        self.assertIn('requiredKeys = ["conversation_id", "muted"]', form)
        guarded = read(COMPOSITION)
        self.assertIn("ReviewedProductionFormMutationRoute.accepts(request, baseURL: api.baseURL, token: captured.token)", guarded)


class TheAdapterReusesTheOldScreensWriters(unittest.TestCase):
    def setUp(self):
        self.src = read(LIVE)
        self.part = code(list_part(self.src))

    def test_the_adapter_conforms(self):
        self.assertIn("extension L06MessagesLive: L06IMListRowWriting {}", self.src)
        # The class header stays as test_u3_allin5_posts_1226 pins it.
        self.assertIn("final class L06MessagesLive: L06MessagesData, L06ViewerPicture, L06PostExtraData {", self.src)

    def test_the_old_screen_had_these_writes(self):
        old = read(OLD_SCREEN)
        self.assertIn("IMConversationRowActions(conversation: conversation, identity: identity,", old)
        self.assertIn("owner.permits(.hide(conversationID: conversation.id))", old)
        self.assertIn("IMConversationReadAllView(batch: presentation.batch)", old)

    def test_read_and_mute_go_through_the_row_actions_of_the_session_coordinator(self):
        write = body(self.part, "private func listRowWrite(")
        self.assertIn("IMConversationRowActions(conversation: row, identity: identity, coordinator: coordinator, reader: reader)", write)
        self.assertIn("session.imExpandedNavigation.coordinator(id)", write)
        # A different pending write of the row is never reported as this one; a pending one is resent unchanged.
        self.assertIn("guard actions.action == action else { return .unconfirmed }", write)
        self.assertIn("accepted = await actions.retryUnchanged()", write)
        # The server's yes only; a refusal keeps the server's sentence; anything else is not confirmed.
        self.assertIn("if accepted { return .done }", write)
        self.assertIn("return .failed(message: coordinator.refusal)", write)
        self.assertRegex(write, r"default:\s*\n\s*return \.unconfirmed")
        self.assertNotIn("return .done\n        }\n        switch", write.split("if accepted")[0])

    def test_delete_is_the_reviewed_hide_and_never_resends_another_action(self):
        delete = body(self.part, "func imListDelete(")
        self.assertIn("let action: IMSafetyAction = .hide(conversationID: id)", delete)
        self.assertIn("guard owner.permits(action) else { return .failed(message: nil) }", delete)
        self.assertIn("guard pending == action else { return .failed(message: nil) }", delete)
        self.assertIn("if case .outcomeUnknown = owner.visibleState { await owner.verify() }", delete)
        self.assertRegex(delete, r"case \.outcomeUnknown, \.verifying, \.submitting:\s*\n\s*return \.unconfirmed")
        self.assertIn("case .rejected(_, let message):\n            return .failed(message: message)", delete)
        done = delete[delete.index("case .acknowledged:"): delete.index("return .done")]
        self.assertIn("listRows.removeAll { $0.id == id }", done)

    def test_read_all_is_the_old_screens_batch(self):
        batch = body(self.part, "func imListReadAll(")
        self.assertIn("IMConversationReadAll(conversations: listRows, identity: identity, reader: reader,", batch)
        self.assertIn("await batch.confirm()", batch)
        self.assertRegex(batch, r"case \.acknowledged: read\.append\(item\.id\)")
        self.assertRegex(batch, r"case \.outcomeUnknown, \.submitting: unconfirmed \+= 1")

    def test_a_closed_route_offers_no_button(self):
        offers = body(self.part, "func imListOffers(")
        self.assertIn('session.imRuntimePaths([.imRead, .imMute])?.2 ?? []', offers)
        self.assertIn('paths.contains("api/im/read")', offers)
        self.assertIn('paths.contains("api/im/mute")', offers)
        self.assertIn("row.muted != nil", offers)
        self.assertIn("owner.permits(.hide(conversationID: id))", offers)
        self.assertIn("actions.canPrepare", offers)
        read_all = body(self.part, "var imListOffersReadAll")
        self.assertIn('session.imRuntimePaths([.imRead])?.2.contains("api/im/read") == true', read_all)

    def test_no_read_mark_towards_other_people(self):
        # Read receipts are cut from 1.0: the list only clears the viewer's own unread count (`api/im/read` without a cursor).
        for word in ("readCursor", "reviewOrdinaryRead", "read_to", "ReadReceipt"):
            self.assertNotIn(word, self.part)


class ARefusedListReadIsARefusal(unittest.TestCase):
    def test_the_adapter_tells_a_refusal_from_no_answer(self):
        part = code(list_part(read(LIVE)))
        self.assertIn("return .failed(message: Self.listFailure(error))", part)
        self.assertNotIn('return .failed(message: "")\n        }\n    }', part.split("func conversations()")[1].split("static func listFailure")[0])
        rule = body(part, "static func listFailure(")
        self.assertIn("!failure.isUnauthorized", rule)
        self.assertIn("(400..<500).contains(status) && status != 408", rule)
        self.assertIn("refused = failure.isServerAnswer", rule)
        self.assertIn('return refused ? L06IMListLoadFailure.message(refusal: failure.message) : ""', rule)

    def test_the_page_shows_the_server_sentence_only_through_the_one_rule(self):
        src = code(read(VIEW))
        self.assertIn('detail: Self.errorLine(loadRefusal), actionTitle: CheinCopy(zh: "重试", en: "Retry")', src)
        self.assertNotIn("detail: L06StateCopy.network, actionTitle", src)
        line = body(src, "static func errorLine(")
        self.assertIn("guard let refusal else { return L06StateCopy.network }", line)
        self.assertIn("CheinSafety.serverSentence(refusal.message)", line)
        self.assertIn("return CheinCopy(zh: sentence, en: own.en)", line)

    def test_a_lost_sign_in_is_the_signed_out_page(self):
        load = body(code(read(VIEW)), "private func loadLive(")
        failed = load[load.index("case .failed(let message):"):]
        self.assertLess(failed.index("guard data.isSignedIn else"), failed.index("loadRefusal = L06IMListLoadFailure.refusal(in: message)"))
        self.assertIn('phase = "signed-out"', failed)


class TheLiveRowsDrawTheApprovedActions(unittest.TestCase):
    def setUp(self):
        self.src = code(read(VIEW))

    def test_swipes_on_a_live_conversation(self):
        swipes = body(self.src, "private func swipes(")
        self.assertIn("if live { return Self.liveSwipes(offers(item), read: read, mute: mute, delete: delete) }", swipes)
        # The approved swipe titles (zz-messages.js:107).
        self.assertIn('CheinCopy(zh: "标已读", en: "Mark read")', swipes)
        self.assertIn('CheinCopy(zh: "恢复提醒", en: "Unmute") : CheinCopy(zh: "免打扰", en: "Mute")', swipes)
        self.assertIn('CheinCopy(zh: "删除", en: "Delete")', swipes)
        order = body(self.src, "static func liveSwipes(")
        self.assertLess(order.index("offers.read"), order.index("offers.mute"))
        self.assertLess(order.index("offers.mute"), order.index("offers.delete"))

    def test_long_press_has_the_same_actions(self):
        hold = body(self.src, "private func hold(")
        live = hold[hold.index("if live {"): hold.index("if !live {")]
        self.assertIn('L06MenuItem("标为已读", "Mark as read") { markRead(key) }', live)
        self.assertIn('L06MenuItem(item.muted ? "恢复提醒" : "免打扰", item.muted ? "Unmute" : "Mute") { toggleMute(key) }', live)
        self.assertIn('L06MenuItem("删除会话", "Delete conversation", destructive: true) { remove(key, confirm: true) }', live)

    def test_voiceover_reads_the_swipes_as_actions(self):
        row = read(ROOT / "CheinUI/Sources/L06Messages/IMListRow.swift")
        self.assertIn(".accessibilityActions {", row)
        self.assertIn("Button(action.title.text(lang)) { performSwipe(action) }", row)

    def test_a_message_request_and_a_closed_route_offer_nothing(self):
        offers = body(self.src, "private func offers(")
        self.assertIn("guard live, !item.request, let id = Self.conversationID(item.id), let writer = rowWriter else { return .none }", offers)

    def test_done_only_after_the_server_and_one_request_per_row(self):
        write = body(self.src, "private func write(")
        self.assertIn("!readingAll, !writing.contains(key) else { return }", write)
        self.assertIn("if result == .done {\n                done()", write)
        self.assertIn("CheinSafety.failureText(result)", write)
        self.assertIn("_ = await loadLive()", write)
        mark = body(self.src, "private func markRead(")
        live = mark[: mark.index("return\n        }")]
        self.assertLess(live.index("write(key)"), live.index("setUnread(key, 0)"))

    def test_delete_asks_first_and_has_no_undo_live(self):
        remove = body(self.src, "private func remove(")
        self.assertIn('session.ask(CheinCopy(zh: "删除这个会话？", en: "Delete this conversation?"), message: CheinCopy(zh: "删除后聊天记录将从你的设备上清除，无法恢复。"', remove)
        live = remove[remove.index("if live {"): remove.index("collapse(key)\n            }")]
        self.assertIn("await writer.imListDelete(conversationID: id)", live)
        self.assertNotIn("offerUndo", live)
        self.assertIn('session.toast("已删除", "Deleted")', live)

    def test_read_all_in_the_more_menu(self):
        more = body(self.src, "private var moreItems")
        self.assertIn("Self.morePages(live: live, readAll: live && !readingAll && rowWriter?.imListOffersReadAll == true)", more)
        self.assertIn('case "read-all": L06MenuItem("全部标为已读", "Mark all as read") { readAll() }', more)
        lines = body(self.src, "static func readAllLine(")
        self.assertLess(lines.index("result.unconfirmed > 0"), lines.index("result.isComplete"))
        self.assertIn('CheinCopy(zh: "已全部标为已读", en: "All marked as read")', lines)

    def test_swift_tests_are_written(self):
        tests = read(SWIFT_TESTS)
        for name in ("swipesFollowTheApprovedOrderAndDropClosedRoutes", "readAllSaysDoneOnlyForWhatTheServerConfirmed",
                     "aRefusedListReadIsNotCalledANetworkFailure", "liveMoreMenuShowsReadAllOnlyWhenTheServerCanMarkRead"):
            self.assertIn(f"@Test func {name}()", tests)
        # The earlier pins stay as they were.
        self.assertIn('#expect(IMListView.morePages(live: true) == ["notify-settings", "blocked-users", "report-list"])', tests)
        self.assertIn("#expect(IMListView.offersLocalEdits(live: true) == false)", tests)


if __name__ == "__main__":
    unittest.main()
