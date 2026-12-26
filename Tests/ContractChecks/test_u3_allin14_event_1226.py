"""u3-allin14 event (12-26): activity-detail gaps against the mini-program, read from the source."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
DETAIL = ROOT / "CheinUI/Sources/L11Checkout/L11LiveDetail.swift"
DATA = ROOT / "CheinUI/Sources/L11Checkout/L11CheckoutData.swift"
LIVE = ROOT / "App/CheinDataL11CheckoutLive.swift"


def read(path: pathlib.Path) -> str:
    return path.read_text(encoding="utf-8")


class HostRowTests(unittest.TestCase):
    def test_host_row_opens_member_profile_from_first_collaborator(self):
        data = read(DATA)
        self.assertIn("public let hostMemberID: String?", data)
        self.assertIn("self.hostMemberID = L11LiveIDs.valid(hostMemberID)", data)
        live = read(LIVE)
        self.assertIn("hostMemberID: detail.people.host?.memberID.map { String($0) }", live)
        detail = read(DETAIL)
        self.assertIn('open(L11Dest("member-profile", params: ["id": member]))', detail)
        self.assertIn(".hostOpens(hostOpener(value))", detail)
        self.assertRegex(detail, r"chevron: openHost != nil, titleWeight: \.semibold, action: openHost\)")


REVIEWS = ROOT / "CheinUI/Sources/L11Checkout/L11LiveReviews.swift"


class ReviewTests(unittest.TestCase):
    def test_section_and_sheet_exist_on_the_live_page(self):
        detail = read(DETAIL)
        self.assertIn("L11LiveReviewsSection(activity: activity, write: writeReview)", detail)
        self.assertIn(".reviewWrites(reviewOpener(value))", detail)
        self.assertIn("L11LiveReviewSheet(activityID: event.id, data: data", detail)
        # Signed out, 写评价 signs in first.
        self.assertIn('if signedIn { reviewOpen = true } else { open(L11Dest("login")) }', detail)

    def test_protocol_members_have_defaults(self):
        data = read(DATA)
        for member in ("func reviewWriteOpen(activityID: String) -> Bool", "var reviewPhotosOpen: Bool { get }",
                       "func postReview(activityID: String, rating: Int, text: String, photos: [String]) async -> L11ReviewWriteResult",
                       "func uploadReviewPhoto(_ data: Data) async -> L11ReviewPhotoResult"):
            self.assertIn(member, data)
        reviews = read(REVIEWS)
        self.assertIn("public extension L11CheckoutData {", reviews)
        self.assertIn("async -> L11ReviewWriteResult { .unavailable }", reviews)

    def test_sheet_sends_once_and_keeps_the_draft(self):
        reviews = read(REVIEWS)
        self.assertIn("guard !busy, ready else { return }", reviews)
        self.assertIn("static let maximumPhotos = 9", reviews)
        self.assertIn("PhotosPicker(selection: $picked", reviews)
        # Only a yes closes; a refusal or no answer keeps what was typed.
        self.assertRegex(reviews, r"case \.posted:\s*reread\(\)\s*close\(\)")
        self.assertRegex(reviews, r"case \.unconfirmed:\s*reread\(\)\s*case")
        self.assertIn("L11ServerSentence.shown(server, lang", reviews)
        self.assertIn("未确认是否发布", reviews)

    def test_live_writer_is_the_apps_review_coordinator(self):
        live = read(LIVE)
        self.assertIn("host.coordinator(.activity(number))", live)
        self.assertIn("if resends { await owner.resend(draft, expected: expected) } else { await owner.submit(draft, expected: expected) }", live)
        self.assertIn('showsRoute("/api/comment/add")', live)
        self.assertIn("session.makePlayerContentImageUploader()", live)
        self.assertIn("reviews: reviews(detail.reviews, hides: hidesAuthor)", live)
        self.assertIn("safety.isBlocked(memberID: nil, authorName: name)", live)


class CancelledTests(unittest.TestCase):
    def test_cancelled_read_with_an_order_leads_to_the_orders(self):
        data = read(DATA)
        self.assertIn("case cancelledWithOrder", data)
        live = read(LIVE)
        self.assertIn("return ownOrders ? .cancelledWithOrder : .cancelled", live)
        detail = read(DETAIL)
        self.assertIn("if case .read(.cancelledWithOrder) = activity {", detail)
        self.assertIn('actionTitle: t("查看我的订单", "View my orders")', detail)
        self.assertIn('private func openOrders() { go(L11Dest("order-list")) }', detail)

    def test_loaded_cancelled_row_has_reason_and_refund_link(self):
        live = read(LIVE)
        self.assertIn("cancelReason: detail.isCancelled ? nonempty(detail.cancelReason) : nil", live)
        self.assertIn("hasOwnOrder: signedIn && detail.signUpFlag == 1", live)
        detail = read(DETAIL)
        self.assertIn('t("原因：\\(reason)", "Reason: \\(reason)")', detail)
        self.assertIn('value: openOrders == nil ? nil : t("退款进度", "Refund"), action: openOrders)', detail)


class TicketTests(unittest.TestCase):
    def test_ticket_text_and_deadline_come_from_the_read(self):
        live = read(LIVE)
        self.assertIn("detail: nonempty(ticket.description)", live)
        self.assertIn("deadline: dateRange(ticket.signupDeadline, nil, .china, locale: locale)", live)
        detail = read(DETAIL)
        self.assertIn('t("报名截止 \\(deadline)", "Sign-up closes \\(deadline)")', detail)
        self.assertIn("if let detail = ticket.detail { lines.append(detail) }", detail)


class PlayTests(unittest.TestCase):
    def test_linked_templates_open_template_detail(self):
        live = read(LIVE)
        self.assertIn("plays: plays(detail.associatedPlays)", live)
        self.assertIn("templateID: row.publicTemplateID.map { String($0) }", live)
        detail = read(DETAIL)
        self.assertIn('go(L11Dest("template-detail", params: ["id": "live-" + templateID]))', detail)
        self.assertIn('CheinPaperSection(t("玩法", "Play"))', detail)
        # The section stands before 票种, as the approved page orders it.
        self.assertLess(detail.index('CheinPaperSection(t("玩法", "Play"))'), detail.index('CheinPaperSection(t("票种", "Tickets"))'))


if __name__ == "__main__":
    unittest.main()
