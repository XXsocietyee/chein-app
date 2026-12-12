import CheinDesign
import SwiftUI

#Preview("market") {
    L12PassesRoot(pageID: "market")
}

#Preview("market-en") {
    L12PassesRoot(pageID: "market", lang: .en)
}

#Preview("market-signed-out") {
    L12PassesRoot(pageID: "market", state: "signed-out")
}

#Preview("market-pass") {
    L12PassesRoot(pageID: "market-pass", params: ["id": "m2"])
}

#Preview("market-pass-gift") {
    L12PassesRoot(pageID: "market-pass", state: "gift", params: ["id": "m2"])
}

#Preview("market-pass-order") {
    L12PassesRoot(pageID: "market-pass-order")
}

#Preview("market-pass-order-refund") {
    L12PassesRoot(pageID: "market-pass-order", state: "refund-form")
}

#Preview("market-membership") {
    L12PassesRoot(pageID: "market-membership")
}

#Preview("market-membership-active") {
    L12PassesRoot(pageID: "market-membership", state: "active")
}

#Preview("market-library") {
    L12PassesRoot(pageID: "market-library")
}

#Preview("market-gift") {
    L12PassesRoot(pageID: "market-gift")
}

#Preview("market-gift-code") {
    L12PassesRoot(pageID: "market-gift", state: "code", params: ["mode": "code"])
}

#Preview("pass-reveal") {
    L12PassesRoot(pageID: "pass-reveal")
}

#Preview("pass-reveal-active") {
    L12PassesRoot(pageID: "pass-reveal", state: "active")
}

#Preview("participation-list") {
    L12PassesRoot(pageID: "participation-list")
}

#Preview("participation-detail") {
    L12PassesRoot(pageID: "participation-detail", params: ["id": "r1"])
}

#Preview("participation-detail-completed") {
    L12PassesRoot(pageID: "participation-detail", state: "completed", params: ["id": "r1"])
}
