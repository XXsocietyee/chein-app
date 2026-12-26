import Foundation
import Testing
@testable import L02Discover

// U3 (12-24, batch 28, audit 7): 我的收藏 › 分享 shares the item's own text, and its link only when there is one.

struct L02SavedShareTests {
    private static let base: (String) -> String? = { "https://share.invalid/\($0)" }
    private static let none: (String) -> String? = { _ in nil }

    @Test func aPostSharesItsTextAndLink() {
        let share = L02SavedShare.post(id: "42", text: "  外滩夜行  ", author: "阿柚", link: Self.base)
        #expect(share?.name == "外滩夜行")
        #expect(share?.text == "外滩夜行")
        #expect(share?.link == "https://share.invalid/pages/square/detail/index?id=42")
    }

    @Test func noBaseMeansNoLink() {
        let share = L02SavedShare.post(id: "42", text: "外滩夜行", author: "阿柚", link: Self.none)
        #expect(share != nil)
        #expect(share?.link == nil)
    }

    @Test func aPostWithoutTextIsNamedByItsAuthor() {
        let share = L02SavedShare.post(id: "42", text: " ", author: "阿柚", link: Self.base)
        #expect(share?.name == "阿柚")
        #expect(share?.text == "")
    }

    @Test func nothingToShareIsNil() {
        #expect(L02SavedShare.post(id: "42", text: "", author: "阿柚", link: Self.none) == nil)
        #expect(L02SavedShare.post(id: "", text: "外滩夜行", author: "阿柚", link: Self.base) == nil)
        #expect(L02SavedShare.topic(id: "t1", name: " ", link: Self.none) == nil)
    }

    @Test func aLongPostIsShortened() {
        let long = String(repeating: "路", count: 120)
        let share = L02SavedShare.post(id: "7", text: long, author: "阿柚", link: Self.none)
        #expect(share?.name.count == 30)
        #expect(share?.text.count == 80)
    }

    @Test func aThemeSharesItsNameAndLink() {
        let share = L02SavedShare.topic(id: "t1", name: "街头寻味猎人", link: Self.base)
        #expect(share?.text == "街头寻味猎人")
        #expect(share?.link == "https://share.invalid/pages/topic/index/index?id=t1")
        #expect(share?.id != L02SavedShare.post(id: "t1", text: "x", author: "y", link: Self.base)?.id)
    }

    // u3-allin14 (12-26): a saved 据点 shares its poi-detail page, and only with that link.
    @Test func aSpotSharesItsPoiPage() {
        let share = L02SavedShare.node(id: " 88 ", name: " 梧桐书房 ", link: Self.base)
        #expect(share?.name == "梧桐书房")
        #expect(share?.link == "https://share.invalid/subpackageRoam/poi-detail/index?poiId=88")
        #expect(share?.id == "node:88")
    }

    @Test func aSpotWithoutLinkOrIdHasNoShare() {
        #expect(L02SavedShare.node(id: "88", name: "梧桐书房", link: Self.none) == nil)
        #expect(L02SavedShare.node(id: "m1", name: "梧桐书房", link: Self.base) == nil)
        #expect(L02SavedShare.node(id: "0", name: "梧桐书房", link: Self.base) == nil)
    }
}
