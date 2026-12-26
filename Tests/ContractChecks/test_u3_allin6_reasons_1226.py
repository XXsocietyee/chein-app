"""ui-3 all-in 6, area reasons (12-26): contracts for the repairs of this branch.

Each test reads the source it pins; the Swift type check runs on ui-3's Mac.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def between(source: str, start: str, end: str) -> str:
    i = source.index(start)
    return source[i: source.index(end, i + len(start))]


class RefusedPostReason(unittest.TestCase):
    """(1) QA-541: a refused post or edit keeps the server's sentence and is no longer pending."""

    def test_service_keeps_the_refusal_sentence(self):
        service = read("Core/SquareWorkspaceService.swift")
        send = between(service, "private func send(", "private func objectData(")
        self.assertIn("refusalNote.message = nil", send)
        self.assertIn('root["msg"] as? String', send)
        self.assertIn("throw SquareWorkspaceFailure.rejected(code)", send)
        self.assertIn("public var lastRefusalMessage: String?", service)
        # The shared case stays as it is (RoamSquareShare and the old screens match it).
        self.assertIn("rejected(Int)", read("Core/SquareWorkspaceContracts.swift"))

    def test_confirm_frees_only_a_refused_write(self):
        coordinator = read("Core/SquareWorkspaceCoordinator.swift")
        confirm = between(coordinator, "public func confirm(", "public func saveServer(")
        self.assertIn("lastRefusal = nil", confirm)
        self.assertIn("var accepted = false", confirm)
        # accepted is set right after the write answered, before any read-back.
        legacy = between(confirm, "try await api.legacyPublish(", "if let id = value.draft.postID")
        self.assertIn("accepted = true", legacy)
        v1 = between(confirm, "let submitted = ", "let fresh = try await freshDetail")
        self.assertIn("accepted = true", v1)
        catch = confirm[confirm.index("} catch {"):]
        self.assertIn("if !accepted, case .rejected? = error as? SquareWorkspaceFailure", catch)
        self.assertIn("pending: false, receipt: nil", catch)
        self.assertIn("lastRefusal = api.lastRefusalMessage", catch)
        self.assertIn('status = "squareWorkspace.unknown"; throw error', catch)

    def test_adapter_passes_the_sentence_and_names_the_network_only_for_it(self):
        live = read("App/CheinDataL06MessagesLive.swift")
        confirm = between(live, "func confirmPost(acceptGuideline: Bool)", "private func renewEditDraft(")
        self.assertIn("coordinator.lastRefusal", confirm)
        self.assertIn("L06PostComposeFailure.refused(sentence).message", confirm)
        self.assertIn("case .invalid, .missingMediaProof, .malformed:", confirm)
        self.assertEqual(confirm.count('return .failed(message: "")'), 1)
        self.assertIn('error is URLError ? "" : L06PostComposeFailure.other.message', live)

    def test_editor_draws_the_refusal_line(self):
        editor = read("CheinUI/Sources/L06Messages/U3PostEditor.swift")
        self.assertIn("public enum L06PostComposeFailure", editor)
        self.assertIn("CheinSafety.serverSentence(server)", editor)
        self.assertIn('"发布未通过，请修改后再试"', editor)
        self.assertIn('"发布失败，请稍后再试"', editor)
        # The network line stays for the network only.
        self.assertIn('"发布失败，请检查网络"', editor)
        sheet = read("CheinUI/Sources/L06Messages/PostComposeSheet.swift")
        self.assertEqual(sheet.count("failKind = L06PostComposeFailure(message: message)"), 2)
        self.assertIn("U3PostFailedLine(reason: failReason, failure: failKind)", sheet)


class OldSquareCommentDelete(unittest.TestCase):
    """(2) GATE B2: `POST api/comment/delete` (multipart `id`, signed in) is admitted exactly, and 删除 is offered."""

    def test_exact_admission(self):
        routes = read("App/ReviewedProductionRoutes.swift")
        form = between(routes, "enum ReviewedProductionFormMutationRoute {", "/// Handover 23 non-money paths.")
        case = between(form, 'case baseURL.appendingPathComponent("api/comment/delete").absoluteString:', "case baseURL.appendingPathComponent(\"api/coupon/qr-token\")")
        self.assertIn('requiredKeys = ["id"]; positiveKey = "id"; requiredTypeField = nil', case)
        # The canonical rebuild keeps the body exact: one positive id, nothing else.
        self.assertIn("return canonical.httpBody == body", form)
        # The branch that runs it asks for a signed-in viewer in the China Release.
        root = read("App/AppCompositionRoot.swift")
        branch = between(root, "} else if ReviewedProductionFormMutationRoute.accepts(request, baseURL: api.baseURL, token: captured.token) {", "} else if")
        self.assertIn("captured.isSignedInContentViewer", branch)
        self.assertIn("deployment.productionGatesEnabled", branch)

    def test_delete_is_offered_and_read_back(self):
        live = read("App/CheinDataL06MessagesLive.swift")
        offer = between(live, "private static func offersDelete(", "private static func failure(")
        self.assertIn('if comment.generation == .legacySquare { return comment.lifecycle != "DELETED" }', offer)
        views = read("CheinUI/Sources/L06Messages/PostViews.swift")
        delete = between(views, "private func deleteLiveComment(_ commentID: Int) {", "/// One answer:")
        self.assertLess(delete.index("if legacy {"), delete.index("let text = CheinSafety.failureText(result)"))
        self.assertIn("await loadLive(postID, keepShown: true)", delete)


class PostHeartWithoutAnswer(unittest.TestCase):
    """(3) The post's own heart without an answer reads the post again."""

    def test_unconfirmed_like_rereads(self):
        views = read("CheinUI/Sources/L06Messages/PostViews.swift")
        like = between(views, "private func likeLive(_ id: Int) {", "private func commentLive(")
        self.assertIn("if result == .unconfirmed { await loadLive(id, keepShown: true) }", like)
        # The heart still changes only after `.done`.
        self.assertLess(like.index("guard result == .done else {"), like.index("liked = next"))


if __name__ == "__main__":
    unittest.main()
