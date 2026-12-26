import CheinDesign
import Testing
@testable import L17Topics

/// project-detail's round tools: a live row gets only the tools with a real target, in the approved order, 更多 last.
@MainActor @Suite struct ProjectToolsTests {
    private let link = "https://example.invalid/pages/topic/index/index?id=12"

    @Test func aLiveThemeOfItsOwnHostGetsTheQRButNoMerchants() {
        #expect(L17ProjTools.live(kind: "topic", serverID: 12, link: link, invite: false) == [.qr, .more])
        // topic-merchant-info is the invited merchant's page: its host sees no permission there.
        #expect(L17ProjTools.liveTarget(.merchants, kind: "topic", serverID: 12, link: link, invite: false) == nil)
        #expect(L17ProjTools.liveTarget(.qr, kind: "topic", serverID: 12, link: link, invite: false) == .sheet(.qrLink(link)))
    }

    @Test func anInviteRowWithItsIdGetsMerchants() {
        #expect(L17ProjTools.live(kind: "topic", serverID: 12, link: link, invite: true) == [.merchants, .qr, .more])
        #expect(L17ProjTools.liveTarget(.merchants, kind: "topic", serverID: 12, link: link, invite: true)
            == .page("topic-merchant-info", ["topicId": "12"]))
    }

    @Test func withoutTheNeededIdsOnlyMoreIsLeft() {
        // No share link (no share base, or a theme players can't open): no QR.
        #expect(L17ProjTools.live(kind: "topic", serverID: 12, link: nil, invite: false) == [.more])
        #expect(L17ProjTools.live(kind: "topic", serverID: 12, link: "", invite: false) == [.more])
        // No server id: no merchant page, even for an invite.
        #expect(L17ProjTools.live(kind: "topic", serverID: 0, link: nil, invite: true) == [.more])
        // An event has no merchant page.
        #expect(L17ProjTools.live(kind: "activity", serverID: 7, link: nil, invite: true) == [.more])
    }

    @Test func clubsAndCustomersHaveNoLiveTarget() {
        for kind in ["topic", "activity"] {
            for invite in [true, false] {
                #expect(L17ProjTools.liveTarget(.clubs, kind: kind, serverID: 12, link: link, invite: invite) == nil)
                #expect(L17ProjTools.liveTarget(.customers, kind: kind, serverID: 12, link: link, invite: invite) == nil)
                #expect(!L17ProjTools.live(kind: kind, serverID: 12, link: link, invite: invite).contains(.clubs))
                #expect(!L17ProjTools.live(kind: kind, serverID: 12, link: link, invite: invite).contains(.customers))
            }
        }
    }

    @Test func noSampleSheetIsReachableFromALiveRow() {
        for kind in ["topic", "activity", "template"] {
            for id in [0, 12] {
                for shared in [link, nil] {
                    for invite in [true, false] {
                        for tool in L17ProjTool.allCases {
                            let target: L17ProjToolTarget? = L17ProjTools.liveTarget(tool, kind: kind, serverID: id, link: shared, invite: invite)
                            if case .sheet(let sheet) = target {
                                #expect(sheet.sampleOnly == false)
                            }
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
        #expect(L17ProjTools.live(kind: "topic", serverID: 12, link: link, invite: true).last == .more)
        #expect(L17ProjTools.sample(samplesAllowed: true) == order)
        #expect(L17ProjTools.sample(samplesAllowed: false) == [.clubs, .merchants, .customers, .more])
    }

    @Test func theQRIsDrawnFromTheLink() {
        #expect(L17ThemeQR.image(for: "") == nil)
    }

    // 更多 on a live row: 编辑 for a theme, 查看玩家视角 only where players can open it, never 定价 or 票种.

    @Test func aLiveThemeOnSale() {
        let more: [String] = L17ProjTools.liveMoreIDs(kind: "topic", serverID: 12, status: "进行中")
        #expect(more == ["qa-edit", "qa-player"])
        #expect(!more.contains("qa-tickets"))
        #expect(!more.contains("qa-price"))
        let player = L17ProjTools.playerPage(kind: "topic", serverID: 12, status: "进行中")
        #expect(player?.page == "topic-detail")
        #expect(player?.params == ["id": "12"])
        let tools: [L17ProjTool] = L17ProjTools.live(kind: "topic", serverID: 12, link: link, invite: false, more: !more.isEmpty)
        #expect(tools == [.qr, .more])
        #expect(L17ProjTools.drawsRow(tools))
    }

    // The server locks a theme that has started, so an ended one offers no 编辑.
    @Test func anEndedThemeHasNoEdit() {
        #expect(L17ProjTools.liveMoreIDs(kind: "topic", serverID: 12, status: "已结束").isEmpty)
    }

    @Test func aLiveThemeUnderReview() {
        let more: [String] = L17ProjTools.liveMoreIDs(kind: "topic", serverID: 12, status: "审核中")
        #expect(more == ["qa-edit"])
        #expect(L17ProjTools.playerPage(kind: "topic", serverID: 12, status: "审核中")?.page == nil)
        // Under review there is no share link, so no QR, and its host gets no 商家: only 更多, so no row.
        let tools: [L17ProjTool] = L17ProjTools.live(kind: "topic", serverID: 12, link: nil, invite: false, more: !more.isEmpty)
        #expect(tools == [.more])
        #expect(!L17ProjTools.drawsRow(tools))
    }

    @Test func aLiveEventOnSale() {
        let more: [String] = L17ProjTools.liveMoreIDs(kind: "activity", serverID: 411, status: "报名中")
        #expect(more == ["qa-player"])
        let player = L17ProjTools.playerPage(kind: "activity", serverID: 411, status: "报名中")
        #expect(player?.page == "activity-detail")
        #expect(player?.params == ["id": "411"])
        // An event has no merchant page and no QR here: only 更多, so no row.
        let tools: [L17ProjTool] = L17ProjTools.live(kind: "activity", serverID: 411, link: nil, invite: false, more: !more.isEmpty)
        #expect(tools == [.more])
        #expect(!L17ProjTools.drawsRow(tools))
    }

    @Test func aLiveEventDraft() {
        let more: [String] = L17ProjTools.liveMoreIDs(kind: "activity", serverID: 411, status: "草稿")
        #expect(more.isEmpty)
        #expect(L17ProjTools.playerPage(kind: "activity", serverID: 411, status: "草稿")?.page == nil)
        // An empty menu: no 更多, and with no tool left no row.
        let tools: [L17ProjTool] = L17ProjTools.live(kind: "activity", serverID: 411, link: nil, invite: false, more: !more.isEmpty)
        #expect(tools.isEmpty)
        #expect(!L17ProjTools.drawsRow(tools))
    }

    @Test func theSampleThemeIsNeverAPlayerPageOfALiveRow() {
        for kind in ["topic", "activity", "template"] {
            for status in ["进行中", "报名中", "已上架", "已下架", "审核中", "未通过", "草稿"] {
                let player = L17ProjTools.playerPage(kind: kind, serverID: 7, status: status)
                #expect(player?.params["id"] != "t1")
            }
        }
        #expect(L17ProjTools.playerPage(kind: "topic", serverID: 0, status: "进行中")?.page == nil)
        #expect(L17ProjTools.playerPage(kind: "template", serverID: 7, status: "进行中")?.page == nil)
    }
}
