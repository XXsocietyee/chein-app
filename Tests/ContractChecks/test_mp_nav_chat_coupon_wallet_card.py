"""mp-nav r3 row (36): a system chat card whose action is 我的优惠券 opens the coupon wallet.

MP `subpackageB/pages/im/chat/system-card-target.js` `genericActionInfo` accepts
`/subpackageMember/coupon-wallet/index` on system (senderId 0) generic cards and the chat navigateTo's it.
Native recognized the path but mapped it to `.unsupported`, so the card's button was hidden (a dead card)
although the wallet page (`MPReviewedPageScreen` → `AccountCollectionCouponsView`) exists."""
import unittest
from pathlib import Path
W = Path(__file__).resolve().parents[2]
CONTRACTS = (W / 'Core/IMExpandedContracts.swift').read_text()
REPORT = (W / 'Core/IMChatCardReport.swift').read_text()
HISTORY = (W / 'App/MessagingHistoryView.swift').read_text()
DETAIL = (W / 'App/MessagingMessageDetailView.swift').read_text()
ROUTES = (W / 'App/NativeR2/Social/MessagingCardAnswers.swift').read_text()
PAGES = (W / 'App/MPReviewedPageScreen.swift').read_text()


class ChatCouponWalletCardTests(unittest.TestCase):
    def test_core_maps_the_mp_path_to_a_destination(self):
        self.assertIn('if action == "/subpackageMember/coupon-wallet/index" { return .couponWallet }', REPORT)
        self.assertNotIn('blockedCouponWallet', REPORT + CONTRACTS)
        self.assertIn('case .couponWallet?: return .couponWallet', CONTRACTS)
        self.assertIn('squarePost(Int), couponWallet, review(', CONTRACTS)

    def test_transcript_and_detail_push_the_wallet_page(self):
        self.assertIn('case couponWallet', ROUTES)
        self.assertIn('cardRoute = .couponWallet', HISTORY)
        self.assertIn('expanded?.pageDestination?("subpackageMember/coupon-wallet/index", 0)', HISTORY)
        self.assertIn('case .couponWallet: selectedPage = MessagingDetailPage(path: "subpackageMember/coupon-wallet/index", id: 0)', DETAIL)

    def test_wallet_page_is_a_reviewed_page(self):
        self.assertIn('case "subpackageMember/coupon-wallet/index", "subpackageMember/coupon-qr/index":', PAGES)


if __name__ == '__main__':
    unittest.main()
