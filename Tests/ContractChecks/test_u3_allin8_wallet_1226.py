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


if __name__ == "__main__":
    unittest.main()
