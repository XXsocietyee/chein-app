"""ui-3 all-in 8, 12-26, area wallet: ticket-wallet and ticket-detail (L13Orders) with its adapter.

One class per point; each fails when that fault comes back.
"""
import os
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
L13 = "CheinUI/Sources/L13Orders/"
LIVE = "App/CheinDataL13OrdersLive.swift"


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as handle:
        return handle.read()


def between(text, start, end):
    i = text.index(start)
    return text[i:text.index(end, i + len(start))]


class KeptWalletTests(unittest.TestCase):
    """QA-573: offline the wallet shows the last list the server gave this account, read only."""

    def test_only_a_missing_connection_shows_the_kept_list(self):
        live = read(LIVE)
        own = between(live, "func walletOwn() async -> L13WalletOwn {", "func walletSeats() async")
        catch = own[own.index("} catch {"):]
        self.assertIn("L13KeptWallet.isConnectionLoss(error)", catch)
        self.assertIn("L13KeptWalletStore.shared.load(accountID: owner.accountID, market: owner.market)", catch)
        data = read(L13 + "L13OrdersData.swift")
        loss = between(data, "public static func isConnectionLoss(_ error: Error) -> Bool {", "\n    }\n")
        self.assertIn("error as? URLError", loss)
        for answer in ("httpStatus", "unauthorized", "rejected", "malformed"):
            self.assertNotIn(answer, loss)
        self.assertIn("self.kept = failure == nil ? nil : kept", data)

    def test_a_successful_read_replaces_it_also_empty(self):
        own = between(read(LIVE), "func walletOwn() async -> L13WalletOwn {", "func walletSeats() async")
        done = own[:own.index("} catch {")]
        self.assertIn("L13KeptWalletStore.shared.save(usable + upcoming, accountID: owner.accountID, market: owner.market)", done)
        self.assertNotIn("isEmpty", done)

    def test_keyed_by_account_and_market_never_for_a_guest(self):
        live = read(LIVE)
        owner = between(live, "private static func keptOwner(_ session: AppSession)", "\n    }\n")
        self.assertIn("session.account", owner)
        self.assertIn("session.token != nil", owner)
        self.assertIn("session.storageScope?.service", owner)
        data = read(L13 + "L13OrdersData.swift")
        decode = between(data, "static func decode(_ data: Data, accountID: Int, market: String)", "\n    }\n")
        self.assertIn("file.accountID == accountID, file.market == market", decode)
        load = between(data, "func l13LoadTickets(", "func l13JoinedSeats(")
        self.assertLess(load.index('if data.ticketAccess == .signedOut { return "signed-out" }'), load.index("own.kept"))

    def test_removed_at_sign_out_and_account_deletion(self):
        local = read("App/DeletedAccountLocalData.swift")
        clear = between(local, "@MainActor static func clearCaches(", "\n    }\n")
        self.assertIn("L13KeptWalletStore.shared.removeAll()", clear)
        # clearCaches runs at sign-out (forgetMember) and at deletion (remove).
        self.assertIn("clearCaches(defaults: defaults)", between(local, "@MainActor static func remove(", "\n    }\n"))

    def test_file_protection_and_no_code_token_or_phone(self):
        data = read(L13 + "L13OrdersData.swift")
        store = between(data, "public final class L13KeptWalletStore", "\n}\n")
        self.assertIn(".completeFileProtection", store)
        self.assertIn("isExcludedFromBackup = true", store)
        row = between(data, "struct Row: Codable, Equatable {", "\n    }\n")
        for word in ("code", "token", "qr", "phone", "play", "order", "cover", "team"):
            self.assertNotIn(word, row.lower(), word)
        self.assertIn("tickets.filter { !$0.seat }", data)

    def test_the_kept_deck_is_read_only_with_the_offline_line(self):
        views = read(L13 + "TicketViews.swift")
        self.assertIn('case "normal", "flipped", "qr-error", "locked", "offline": return true', views)
        line = between(views, "private var offlineLine: some View {", "\n    }\n")
        self.assertIn("L13ErrBanner(copy: L13Copy.offlineShort, actionTitle: L13StateCopy.tryAgain) { retryLive() }", line)
        self.assertIn('static let offlineShort = CheinCopy(zh: "网络未连接", en: "You\'re offline")', read(L13 + "Copy.swift"))
        # A kept ticket carries no play: no 开始游戏, no team row.
        kept = between(read(L13 + "L13OrdersData.swift"), "static func ticket(_ row: Row) -> L13Ticket {", "\n    }\n")
        self.assertIn("play: [:]", kept)
        self.assertIn("team: nil", kept)


class EntryCodeOfflineTests(unittest.TestCase):
    """Point 2: each code lives 60 s, so without a connection no code shows, not an old one either."""

    def test_wallet_card_says_it_needs_a_connection_with_retry(self):
        views = read(L13 + "TicketViews.swift")
        live = between(views, "private func resolveLiveCode(_ data: L13OrdersData) async {", "private func finishLaunch()")
        lost = between(live, "case .unreachable:", "case .failed(let message):")
        self.assertIn("liveCode = nil", lost)
        self.assertIn('qr = "offline"', lost)
        content = between(views, "private var codeContent: some View {", "/// `.tb2-link`")
        offline = between(content, '} else if qr == "offline" {', '} else if qr == "ready" {')
        self.assertIn("Button(action: onRetry)", offline)
        self.assertIn("L13Copy.codeNeedsNetwork", offline)
        self.assertIn("L13StateCopy.tryAgain", offline)
        self.assertNotIn("liveCode", offline)
        self.assertIn('static let codeNeedsNetwork = CheinCopy(zh: "入场码需要联网", en: "Connect to show your entry code")',
                      read(L13 + "Copy.swift"))

    def test_ticket_detail_drops_the_code_and_says_it(self):
        views = read(L13 + "TicketViews.swift")
        issue = between(views, "private func issueLive(announce: Bool = false) async {", "private func pullCode(")
        self.assertIn("liveCode = nil", issue)
        lost = between(issue, "case .unreachable:", "case .failed(let message):")
        self.assertIn("noNetwork = true", lost)
        self.assertIn('live = "error"', lost)
        prompt = between(views, "private var retryPrompt: some View {", "/// `.tb2-cd`")
        self.assertIn("noNetwork ? L13Copy.codeNeedsNetwork : L13Copy.codeFailed", prompt)
        self.assertIn("noNetwork ? L13StateCopy.tryAgain : L13Copy.tapRetry", prompt)
        # A pull keeps a code only while its own time lasts.
        pull = between(views, "private func pullCode(_ data: L13OrdersData) async -> Bool {", "private func retry()")
        self.assertIn("if liveCode == nil || Date() >= validUntil {", pull)


class TicketFrontTests(unittest.TestCase):
    """QA-574: the front's VoiceOver name, its validity line at the largest text, the English date."""

    def test_front_is_named_by_its_ticket_with_a_hint(self):
        views = read(L13 + "TicketViews.swift")
        card = between(views, "private func deckCard(_ ticket: L13Ticket, offset: Int, size: CGSize)", "private func interactiveCard")
        self.assertIn(".accessibilityHint(Text(isCurrent && !flipped ? cardHint(ticket) : \"\"))", card)
        access = between(views, "private func cardAccess(_ ticket: L13Ticket, offset: Int) -> String {", "private func go(to next")
        self.assertIn("return ticket.title.text(lang)", access)
        self.assertIn('CheinCopy(zh: "显示入场码", en: "Shows the entry code")', access)

    def test_validity_line_wraps(self):
        views = read(L13 + "TicketViews.swift")
        dot = between(views, "private var statusDot: some View {", "/// `.tb2-front::before")
        self.assertIn(".fixedSize(horizontal: false, vertical: true)", dot)
        self.assertNotIn("lineLimit(1)", dot)

    def test_english_date_in_the_l13_form(self):
        data = read(L13 + "L13OrdersData.swift")
        dates = between(data, "public enum L13TicketDates {", "\n}\n")
        self.assertIn('CheinCopy(zh: "\\(until) 前有效", en: "Valid until \\(L13PageDate.text(until, lang: .en))")', dates)
        ticket = between(read(LIVE), "@MainActor static func ticket(_ row: TicketWalletTicket) -> L13Ticket {", "return L13Ticket(")
        self.assertIn("L13TicketDates.validUntil($0)", ticket)
        self.assertNotIn('en: "Valid until \\($0)"', ticket)


class SamePageFaultsTests(unittest.TestCase):
    """Point 4: the same kinds of fault elsewhere on ticket-wallet and ticket-detail."""

    def test_detail_facts_stack_at_the_largest_text(self):
        card = between(read(L13 + "TicketViews.swift"), "private var ticketCard: some View {", "private func ticketFact(")
        self.assertLess(card.index("if typeSize.isAccessibilitySize {"), card.index("Grid(alignment: .leading"))
        self.assertIn("VStack(alignment: .leading, spacing: 14) {", card)

    def test_detail_time_line_in_english_form(self):
        card = between(read(L13 + "TicketViews.swift"), "private var ticketCard: some View {", "private func ticketFact(")
        self.assertIn("lang == .en ? L13PageDate.text(order.timeLine.en, lang: .en) : order.timeLine.text(lang)", card)

    def test_upcoming_tag_and_seat_validity_in_english_form(self):
        self.assertIn("tag = L13TicketDates.starts(month: day.month, day: day.day)", read(LIVE))
        self.assertNotIn('en: "Starts \\(day.month)/\\(day.day)"', read(LIVE))
        self.assertIn("shown.map { L13TicketDates.validUntil($0) }", read(L13 + "L13CompanionSeat.swift"))


if __name__ == "__main__":
    unittest.main()
