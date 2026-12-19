import Foundation
import Testing
import CheinDesign

private let cn = URL(string: "https://q.example.cn")!
private let us = URL(string: "https://q.example.com")!
private let allOn = CheinShareFlag.all

@Test func shareLinkBuilderUsesTheRegionHostAndShortPaths() {
    let builder = CheinShareLinkBuilder(hosts: [.cn: cn, .us: us], region: .us, flags: allOn)
    #expect(builder.url(.topic(id: 12))?.absoluteString == "https://q.example.com/t/12")
    #expect(builder.url(.event(token: "AbCdEfGhIjKlMnOpQrStUv"))?.absoluteString == "https://q.example.com/e/AbCdEfGhIjKlMnOpQrStUv")
    #expect(builder.url(.recap(id: 3))?.absoluteString == "https://q.example.com/r/3")
    #expect(builder.url(.stamp(id: 4))?.absoluteString == "https://q.example.com/s/4")
    #expect(builder.url(.team(code: "K3Q7XY"))?.absoluteString == "https://q.example.com/j/K3Q7XY")
    let china = CheinShareLinkBuilder(hosts: [.cn: cn, .us: us], region: .cn, flags: allOn)
    #expect(china.url(.topic(id: 12))?.absoluteString == "https://q.example.cn/t/12")
}

@Test func shareLinkBuilderHidesLinksWithoutHostOrFlags() {
    #expect(CheinShareLinkBuilder(hosts: [:], region: .cn, flags: allOn).url(.topic(id: 1)) == nil)
    #expect(CheinShareLinkBuilder(hosts: [.us: us], region: .cn, flags: allOn).url(.topic(id: 1)) == nil)
    #expect(CheinShareLinkBuilder(hosts: [.cn: cn], region: .cn, flags: []).url(.topic(id: 1)) == nil)
    let linksOnly = CheinShareLinkBuilder(hosts: [.cn: cn], region: .cn, flags: [CheinShareFlag.shareLinks])
    #expect(linksOnly.url(.topic(id: 1)) != nil)
    #expect(linksOnly.url(.team(code: "ABCD")) != nil)
    #expect(linksOnly.url(.event(token: "AbCdEfGhIjKlMnOpQrStUv")) == nil)
    #expect(linksOnly.url(.recap(id: 1)) == nil)
    #expect(linksOnly.url(.stamp(id: 1)) == nil)
    #expect(CheinShareLinkBuilder(hosts: [.cn: cn], region: .cn, flags: ["clubRsvp"]).url(.event(token: "AbCdEfGhIjKlMnOpQrStUv")) == nil)
}

@Test func shareLinkBuilderRejectsUnsafeHosts() {
    for raw in ["http://q.example.cn", "https://q.example.cn/base", "https://u:p@q.example.cn", "https://q.example.cn?x=1"] {
        let builder = CheinShareLinkBuilder(hosts: [.cn: URL(string: raw)!], region: .cn, flags: allOn)
        #expect(builder.hosts.isEmpty, "\(raw)")
    }
}

@Test func shareLinkBuiltPathsCarryNoQueryOrPersonalData() {
    let builder = CheinShareLinkBuilder(hosts: [.cn: cn], region: .cn, flags: allOn)
    for target: CheinShareTarget in [.topic(id: 1), .recap(id: 2), .stamp(id: 3), .team(code: "ABCD"), .event(token: "AbCdEfGhIjKlMnOpQrStUv")] {
        let url = builder.url(target)
        #expect(url?.query == nil)
        #expect(url?.fragment == nil)
        #expect(url?.pathComponents.count == 3)
    }
}

@Test func shareLinkParserRoundTripsEveryKind() {
    let builder = CheinShareLinkBuilder(hosts: [.cn: cn, .us: us], region: .cn, flags: allOn)
    for target: CheinShareTarget in [.topic(id: 12), .recap(id: 3), .stamp(id: 4), .team(code: "K3Q7XY"), .event(token: "AbCd-fGh_jKlMnOpQrStUv")] {
        #expect(builder.target(of: builder.url(target)!) == target)
    }
    #expect(builder.target(of: URL(string: "https://Q.EXAMPLE.COM/t/12")!) == .topic(id: 12))
}

@Test func shareLinkParserRejectsOtherShapes() {
    let builder = CheinShareLinkBuilder(hosts: [.cn: cn], region: .cn, flags: allOn)
    let rejected = [
        "https://evil.example.cn/t/12", "http://q.example.cn/t/12", "https://q.example.cn:8443/t/12",
        "https://q.example.cn/t/012", "https://q.example.cn/t/0", "https://q.example.cn/t/-1", "https://q.example.cn/t/12/",
        "https://q.example.cn/t/12?uid=9", "https://q.example.cn/t/12#x", "https://q.example.cn/t", "https://q.example.cn/x/12",
        "https://q.example.cn/e/short", "https://q.example.cn/e/AbCdEfGhIjKlMnOp%2FQrStUv", "https://q.example.cn/j/ab",
        "https://q.example.cn/j/AB-CD", "https://u@q.example.cn/t/12", "chein://q.example.cn/t/12",
        "https://q.example.cn/pages/topic/index/index?id=12",
    ]
    for raw in rejected {
        #expect(builder.target(of: URL(string: raw)!) == nil, "\(raw)")
    }
}

@Test func shareLinkParserFollowsTheFlags() {
    let url = URL(string: "https://q.example.cn/e/AbCdEfGhIjKlMnOpQrStUv")!
    #expect(CheinShareLinkBuilder(hosts: [.cn: cn], region: .cn, flags: [CheinShareFlag.shareLinks]).target(of: url) == nil)
    #expect(CheinShareLinkBuilder(hosts: [.cn: cn], region: .cn, flags: [CheinShareFlag.shareLinks, "clubRsvp"]).target(of: url)
        == .event(token: "AbCdEfGhIjKlMnOpQrStUv"))
}

@Test func shareTargetKindsAndPaths() {
    #expect(CheinShareTarget.parse(path: "/r/9") == .recap(id: 9))
    #expect(CheinShareTarget.parse(path: "/s/9") == .stamp(id: 9))
    #expect(CheinShareTarget.parse(path: "//t/9") == nil)
    #expect(CheinShareTarget.topic(id: 1).kind == "topic")
    #expect(CheinShareTarget.event(token: "x").requiredFlags == [CheinShareFlag.shareLinks, "clubRsvp"])
}

#if canImport(UIKit)
@Test func shareQRRendersForALink() {
    #expect(CheinShareQR.cgImage("https://q.example.cn/t/12", pixels: 120) != nil)
    #expect(CheinShareQR.cgImage("", pixels: 120) == nil)
}
#endif
