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

#Preview("market-loading") {
    L12PassesRoot(pageID: "market", state: "loading")
}

#Preview("market-error") {
    L12PassesRoot(pageID: "market", state: "error")
}

#Preview("market-empty") {
    L12PassesRoot(pageID: "market", state: "empty")
}

#Preview("market-pass") {
    L12PassesRoot(pageID: "market-pass", params: ["id": "m2"])
}

#Preview("market-pass-gift") {
    L12PassesRoot(pageID: "market-pass", state: "gift", params: ["id": "m2"])
}

#Preview("market-pass-en") {
    L12PassesRoot(pageID: "market-pass", params: ["id": "m2"], lang: .en)
}

#Preview("market-pass-signed-out") {
    L12PassesRoot(pageID: "market-pass", state: "signed-out", params: ["id": "m1"])
}

#Preview("market-pass-unavailable") {
    L12PassesRoot(pageID: "market-pass", state: "unavailable", params: ["id": "m3"])
}

#Preview("market-pass-requote") {
    L12PassesRoot(pageID: "market-pass", state: "requote")
}

#Preview("market-pass-loading") {
    L12PassesRoot(pageID: "market-pass", state: "loading")
}

#Preview("market-pass-missing") {
    L12PassesRoot(pageID: "market-pass", state: "missing-param")
}

#Preview("market-pass-order") {
    L12PassesRoot(pageID: "market-pass-order")
}

#Preview("market-pass-order-refund") {
    L12PassesRoot(pageID: "market-pass-order", state: "refund-form")
}

#Preview("market-pass-order-pending") {
    L12PassesRoot(pageID: "market-pass-order", state: "pending")
}

#Preview("market-pass-order-refunding") {
    L12PassesRoot(pageID: "market-pass-order", state: "refunding")
}

#Preview("market-pass-order-refunded") {
    L12PassesRoot(pageID: "market-pass-order", state: "refunded")
}

#Preview("market-pass-order-rejected") {
    L12PassesRoot(pageID: "market-pass-order", state: "refund-rejected")
}

#Preview("market-pass-order-loading") {
    L12PassesRoot(pageID: "market-pass-order", state: "loading")
}

#Preview("market-pass-order-error") {
    L12PassesRoot(pageID: "market-pass-order", state: "error")
}

#Preview("market-pass-order-missing") {
    L12PassesRoot(pageID: "market-pass-order", state: "missing-param")
}

#Preview("market-pass-order-en") {
    L12PassesRoot(pageID: "market-pass-order", lang: .en)
}

#Preview("market-membership") {
    L12PassesRoot(pageID: "market-membership")
}

#Preview("market-membership-active") {
    L12PassesRoot(pageID: "market-membership", state: "active")
}

#Preview("market-membership-en") {
    L12PassesRoot(pageID: "market-membership", lang: .en)
}

#Preview("market-membership-not-open") {
    L12PassesRoot(pageID: "market-membership", state: "not-open")
}

#Preview("market-membership-merchant") {
    L12PassesRoot(pageID: "market-membership", state: "merchant")
}

#Preview("market-membership-loading") {
    L12PassesRoot(pageID: "market-membership", state: "loading")
}

#Preview("market-membership-error") {
    L12PassesRoot(pageID: "market-membership", state: "error")
}

#Preview("market-membership-apple") {
    L12PassesRoot(pageID: "market-membership", state: "apple", lang: .en)
}

#Preview("market-membership-apple-undelivered") {
    L12PassesRoot(pageID: "market-membership", state: "apple-undelivered", lang: .en)
}

#Preview("market-membership-apple-owned") {
    L12PassesRoot(pageID: "market-membership", state: "apple-owned", lang: .en)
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
    L12PassesRoot(pageID: "participation-detail", params: ["id": "c96"])
}

#Preview("participation-detail-completed") {
    L12PassesRoot(pageID: "participation-detail", state: "completed", params: ["id": "c96"])
}

#Preview("participation-detail-cancel-confirm") {
    L12PassesRoot(pageID: "participation-detail", state: "cancel-confirm", params: ["id": "c96"])
}

#Preview("participation-detail-cancelled") {
    L12PassesRoot(pageID: "participation-detail", state: "cancelled", params: ["id": "c96"])
}

#Preview("participation-list · detail") {
    L12PassesRoot(pageID: "participation-list", state: "detail")
}

#Preview("participation-list · filter-empty") {
    L12PassesRoot(pageID: "participation-list", state: "filter-empty")
}

#Preview("participation-list · refreshing") {
    L12PassesRoot(pageID: "participation-list", state: "refreshing")
}

#Preview("participation-detail · cancel") {
    L12PassesRoot(pageID: "participation-detail", state: "cancel", params: ["id": "c96"])
}
