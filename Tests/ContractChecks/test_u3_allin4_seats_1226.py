"""ui-3 all-in 4, area seats (12-26).

1. 票夹 claims the companion seats sent to the player's verified phone (`WalletSeatInvitationSource`):
   `POST api/play/seat-invitations/claim-phone` `{}`, then `GET …/mine`. The composition (`guardedSend`) had no branch
   for the claim, so Release refused it. `ReviewedSeatClaimPhoneRoute` admits exactly that request, signed in.
2. Theme checkout: a seat product that 1.0 cannot buy is not listed, and a failed product list is an error with 重试.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def block(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin)]


class SeatClaimAdmission(unittest.TestCase):
    def test_route_matches_only_the_exact_claim(self):
        route = block(read("App/ReviewedProductionRoutes.swift"), "enum ReviewedSeatClaimPhoneRoute", "\n}\n")
        self.assertIn('static let path = "api/play/seat-invitations/claim-phone"', route)
        self.assertIn('request.httpMethod == "POST"', route)
        self.assertIn('parts.query == nil', route)
        self.assertIn('request.value(forHTTPHeaderField: "Authorization")?.utf8.elementsEqual(token.utf8) == true', route)
        self.assertIn('return request.httpBody == Data("{}".utf8)', route)
        self.assertNotIn("hasPrefix", route)

    def test_composition_admits_it_signed_in_behind_the_gates(self):
        root = read("App/AppCompositionRoot.swift")
        branch = block(root, "} else if ReviewedSeatClaimPhoneRoute.accepts(request, baseURL: api.baseURL, token: captured.token) {",
                       "} else if let orientOfficial")
        for gate in ("deployment.productionGatesEnabled", "deployment.playerWritesEnabled",
                     "deployment.regional.market == .china", "captured.isSignedInContentViewer"):
            self.assertIn(gate, branch)
        self.assertEqual(root.count("ReviewedSeatClaimPhoneRoute"), 1)

    def test_wallet_source_still_sends_the_mini_program_shapes(self):
        source = block(read("Core/TicketWalletService.swift"), "public struct WalletSeatInvitationSource", "\n}\n")
        self.assertIn('["api", "play", "seat-invitations", "claim-phone"], method: "POST"', source)
        self.assertIn('body: Data("{}".utf8)', source)
        self.assertIn('["api", "play", "seat-invitations", "mine"], method: "GET"', source)


class ThemeCheckoutProducts(unittest.TestCase):
    def test_seat_products_are_not_listed_while_they_cannot_be_bought(self):
        core = read("Core/TopicPurchaseCheckout.swift")
        self.assertIn("public static let seatProductsOpen = false", core)
        listed = block(core, "public static func listedTicketOptions", "\n    }\n")
        self.assertIn("all.filter { $0.kind == .standard }", listed)
        view = read("App/TopicPurchaseCheckoutView.swift")
        self.assertIn("TopicPurchaseCheckout.listedTicketOptions(", view)
        self.assertNotIn("TopicPurchaseCheckout.ticketOptions(", view)

    def test_a_failed_product_list_offers_retry(self):
        view = read("App/TopicPurchaseCheckoutView.swift")
        self.assertNotIn("(try? await loadProducts?()) ?? []", view)
        load = block(view, "private func loadCatalog() async {", "options = TopicPurchaseCheckout.listedTicketOptions")
        self.assertIn("catalogFailed = true", load)
        self.assertIn("if Task.isCancelled { return }", load)
        self.assertIn('PlayCloseCopy.text("重试", "Retry", locale)', view)
        self.assertIn(".task(id: catalogAttempt)", view)
        self.assertIn("catalogAttempt += 1", block(view, "private func retryCatalog()", "\n    }\n"))
        host = read("App/SessionTopicSelfPlayView.swift")
        self.assertNotRegex(host, re.compile(r"try\? await TopicPurchaseQuoteClient\([^\n]*\.products\(token"))
        self.assertIn(".products(token: token)", host)


if __name__ == "__main__":
    unittest.main()
