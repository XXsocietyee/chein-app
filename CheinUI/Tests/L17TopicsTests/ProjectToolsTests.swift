import CheinDesign
import Testing
@testable import L17Topics

/// project-detail's round tools: a live row gets only the tools with a real target, in the approved order, 更多 last.
@MainActor @Suite struct ProjectToolsTests {
    private let link = "https://example.invalid/pages/topic/index/index?id=12"

    @Test func aLiveTopicWithItsIdAndLinkGetsMerchantsAndQR() {
        #expect(L17ProjTools.live(kind: "topic", serverID: 12, link: link) == [.merchants, .qr, .more])
        #expect(L17ProjTools.liveTarget(.merchants, kind: "topic", serverID: 12, link: link) == .page("topic-merchant-info", ["topicId": "12"]))
        #expect(L17ProjTools.liveTarget(.qr, kind: "topic", serverID: 12, link: link) == .sheet(.qrLink(link)))
    }

    @Test func withoutTheNeededIdsOnlyMoreIsLeft() {
        // No share link (no share base, or a theme players can't open): no QR.
        #expect(L17ProjTools.live(kind: "topic", serverID: 12, link: nil) == [.merchants, .more])
        #expect(L17ProjTools.live(kind: "topic", serverID: 12, link: "") == [.merchants, .more])
        // No server id: no merchant page.
        #expect(L17ProjTools.live(kind: "topic", serverID: 0, link: nil) == [.more])
        // An event has no merchant page.
        #expect(L17ProjTools.live(kind: "activity", serverID: 7, link: nil) == [.more])
    }

    @Test func clubsAndCustomersHaveNoLiveTarget() {
        for kind in ["topic", "activity"] {
            #expect(L17ProjTools.liveTarget(.clubs, kind: kind, serverID: 12, link: link) == nil)
            #expect(L17ProjTools.liveTarget(.customers, kind: kind, serverID: 12, link: link) == nil)
            #expect(!L17ProjTools.live(kind: kind, serverID: 12, link: link).contains(.clubs))
            #expect(!L17ProjTools.live(kind: kind, serverID: 12, link: link).contains(.customers))
        }
    }

    @Test func noSampleSheetIsReachableFromALiveRow() {
        for kind in ["topic", "activity", "template"] {
            for id in [0, 12] {
                for shared in [link, nil] {
                    for tool in L17ProjTool.allCases {
                        let target: L17ProjToolTarget? = L17ProjTools.liveTarget(tool, kind: kind, serverID: id, link: shared)
                        if case .sheet(let sheet) = target {
                            #expect(sheet.sampleOnly == false)
                        }
                    }
                }
            }
        }
        #expect(L17Presented.qrLink(link).sampleOnly == false)
        #expect(L17Presented.qr.sampleOnly == true)
    }

    @Test func moreIsAlwaysLastAndTheOrderIsTheApprovedOne() {
        let order: [L17ProjTool] = [.clubs, .merchants, .customers, .qr, .more]
        #expect(L17ProjTool.allCases == order)
        #expect(L17ProjTools.live(kind: "topic", serverID: 12, link: link).last == .more)
        #expect(L17ProjTools.sample(samplesAllowed: true) == order)
        #expect(L17ProjTools.sample(samplesAllowed: false) == [.clubs, .merchants, .customers, .more])
    }

    @Test func theQRIsDrawnFromTheLink() {
        #expect(L17ThemeQR.image(for: "") == nil)
    }
}
