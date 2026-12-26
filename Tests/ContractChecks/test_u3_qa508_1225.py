import unittest
from pathlib import Path

L11 = Path(__file__).resolve().parents[2] / "CheinUI/Sources/L11Checkout"


def read(name):
    return (L11 / name).read_text(encoding="utf-8")


class HostCancelForm(unittest.TestCase):
    """QA-508: the reason box kept the keyboard up, and a free event spoke of refunds."""

    def test_scrolling_closes_the_keyboard(self):
        scroll = read("Chrome.swift").split("struct L11Scroll<")[1].split("private func scroll")[0]
        self.assertIn(".scrollDismissesKeyboard(.interactively)", scroll)

    def test_a_free_event_names_no_refund(self):
        self.assertIn("var isFree: Bool { !tickets.isEmpty && tickets.allSatisfy { $0.price == 0 } }", read("L11CheckoutData.swift"))
        self.assertIn("free: value.isFree", read("L11LiveDetail.swift"))
        form = read("L11LiveHostCancel.swift")
        self.assertEqual(form.count("consequence(paid, free: free, lang)"), 2)
        self.assertIn("L11Pill(title: paid > 0 && !free ?", form)
        self.assertIn("count > 0 && !free", form)
        free = form.split("if free, paid > 0 {")[1].split("}\n")[0]
        self.assertNotIn("退款", free)
        self.assertNotIn("refund", free.lower())

    def test_the_button_of_a_free_event_names_no_refund(self):
        page = read("L11LiveDetail.swift")
        self.assertIn("L11Pill(title: hostCancelTitle, kind: .destructive", page)
        title = page.split("private var hostCancelTitle: String {")[1].split("    }\n")[0]
        self.assertIn('value.isFree { return t("取消活动", "Cancel event") }', title)
        self.assertIn('return t("取消活动并退款", "Cancel event and refund")', title)


if __name__ == "__main__":
    unittest.main()
