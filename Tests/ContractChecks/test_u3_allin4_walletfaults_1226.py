"""ui-3 all-in 4, 12-26, area walletfaults: faults 5 to 9 of #1328 (L12Passes, L14Wallet).

One class per repair; each fails when that fault comes back.
"""
import os
import re
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
L12 = "CheinUI/Sources/L12Passes/"
L14 = "CheinUI/Sources/L14Wallet/"


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as handle:
        return handle.read()


def between(text, start, end):
    i = text.index(start)
    j = text.index(end, i + len(start))
    return text[i:j]


def release_part(text, start):
    """The `#else` part of the `#if DEBUG` block that holds `start`."""
    i = text.index(start)
    k = text.rindex("#if DEBUG", 0, i)
    e = text.index("#else", i)
    end = text.index("#endif", e)
    assert k < i < e
    return text[e:end]


class F5LibraryRefusalSentence(unittest.TestCase):
    """market-library: a refused read shows the server's short Chinese sentence, else our line."""

    def test_failed_read_keeps_the_message(self):
        text = read(L12 + "LibraryScreen.swift")
        load = between(text, "private func loadLive(quiet: Bool = false) async -> Bool {", "private func pull() async {")
        self.assertIn("if case .failed(let message) = result, !(quiet && feed != nil) { failure = message }", load)

    def test_error_line_goes_through_the_rule(self):
        text = read(L12 + "LibraryScreen.swift")
        error = between(text, '} else if live == "error" {', "} else if live == \"empty\"")
        self.assertIn("L12Live.reason(failure, fallback: L12Copy.r2CheckNetwork)", error)


class F6RetryWaitsForTheRead(unittest.TestCase):
    """重试 (market-library, participation-list, participation-detail): no timer, no early success haptic."""

    def test_retry_status_awaits_the_read(self):
        body = between(read(L12 + "LibraryScreen.swift"), "struct L12RetryStatus: View {", "struct L12TintChip")
        self.assertIn("let retry: @MainActor () async -> Bool", body)
        self.assertIn("guard !busy else { return }", body)
        self.assertIn("let read: Bool = await retry()", body)
        self.assertNotIn("Task.sleep", body)
        self.assertNotIn(".cheinHaptic(.success", body)

    def test_every_caller_answers_with_its_read(self):
        for name in ("LibraryScreen.swift", "ParticipationListScreen.swift", "ParticipationDetailScreen.swift"):
            text = read(L12 + name)
            call = between(text, "L12RetryStatus(", "} else if")
            self.assertNotIn("Task {", call, name)
            self.assertIn("return true", call, name)


class F7DeclinedRefundLine(unittest.TestCase):
    """market-pass-order@refund-rejected: without a rejectReason the page reads our own line, never ""."""

    def test_no_empty_text(self):
        text = read(L12 + "OrderScreen.swift")
        self.assertIn("private var rejectLine: CheinCopy {", text)
        self.assertIn("Text(rejectLine.text(lang))", text)
        self.assertNotIn('rejectLine?.text(lang) ?? ""', text)


class F8InvoiceWritesSentOnce(unittest.TestCase):
    """撤回申请 and 删除抬头: one request per id while its answer is outstanding."""

    def test_guard_before_the_request(self):
        live = read(L14 + "L14Live.swift")
        for name, key, call in (("func liveCancel(", '"cancel:"', "await live.l14CancelInvoice"),
                                ("func liveDeleteTitle(", '"delete:"', "await live.l14DeleteTitle")):
            body = between(live, name, "\n    }\n\n")
            self.assertIn(key, body, name)
            self.assertLess(body.index("guard !writesInFlight.contains(key) else { return }"), body.index(call), name)
            self.assertLess(body.index("writesInFlight.insert(key)"), body.index(call), name)
            after = body[body.index(call):]
            self.assertIn("self.writesInFlight.remove(key)", after, name)
        self.assertIn("var writesInFlight: Set<String> = []", read(L14 + "L14Model.swift"))


class F9SamplesAreDebugOnly(unittest.TestCase):
    """Sample data is built in Debug only; Release has empty lists and no index into them."""

    def test_l12_samples(self):
        model = read(L12 + "Model.swift")
        for name, empty in (("static let products: [L12Product] = [", "static let products: [L12Product] = []"),
                            ("static let orders: [L12OrderRow] = [", "static let orders: [L12OrderRow] = []"),
                            ("static let themes: [L12Theme] = [", "static let themes: [L12Theme] = []"),
                            ("static let records: [L12Record] = [", "static let records: [L12Record] = []")):
            self.assertIn(empty, release_part(model, name + "\n"), name)
        self.assertNotIn("products[0]", model)
        self.assertNotIn("records[0]", model)

    def test_l14_samples(self):
        model = read(L14 + "L14Model.swift")
        part = release_part(model, "static let titles: [L14Title] = [\n")
        for empty in ("titles: [L14Title] = []", "invoices: [L14Invoice] = []", "applyGroups: [L14ApplyGroup] = []",
                      "recentPoints: [L14PointGroup] = []", "withdrawals: [L14Withdrawal] = []",
                      "olderWithdrawals: [L14Withdrawal] = []"):
            self.assertIn(empty, part)
        self.assertIsNone(re.search(r"L14Fixture\.(invoices|withdrawals)\[0\]", model))
        counterpart = read(L14 + "L14Counterpart.swift")
        self.assertIn("static let counterpart: L14Counterpart? = nil", release_part(counterpart, "static let counterpart: L14Counterpart? = L14Counterpart("))


if __name__ == "__main__":
    unittest.main()
