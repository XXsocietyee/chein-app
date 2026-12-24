import Foundation
import Testing
import CheinDesign

@Suite struct CheinMapAppTests {
    private func items(_ url: URL?) -> [String: String] {
        guard let url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        return Dictionary((parts.queryItems ?? []).map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { first, _ in first })
    }

    @Test func eachAppSearchesForTheAddress() {
        let apple = CheinMapApp.apple.url(name: "河畔咖啡", address: "光复路 1 号")
        #expect(apple?.absoluteString.hasPrefix("https://maps.apple.com/?") == true)
        #expect(items(apple)["q"] == "光复路 1 号")
        let amap = CheinMapApp.amap.url(name: "河畔咖啡", address: "光复路 1 号")
        #expect(amap?.scheme == "iosamap" && amap?.host == "poi")
        #expect(items(amap)["name"] == "光复路 1 号")
        let tencent = CheinMapApp.tencent.url(name: "河畔咖啡", address: "光复路 1 号")
        #expect(tencent?.scheme == "qqmap" && tencent?.path == "/search")
        #expect(items(tencent)["keyword"] == "光复路 1 号")
    }

    @Test func noAddressFallsBackToTheName() {
        for app in CheinMapApp.allCases {
            let query = items(app.url(name: "河畔咖啡", address: "—")).values
            #expect(query.contains("河畔咖啡"), "\(app.rawValue)")
            #expect(app.url(name: " ", address: "") == nil, "\(app.rawValue)")
        }
    }

    @Test func signsInAnAddressStayPartOfIt() {
        let url = CheinMapApp.apple.url(name: "", address: "A+B & C 楼")
        #expect(url?.absoluteString.contains("+") == false)
        #expect(items(url)["q"] == "A+B & C 楼")
    }

    @Test func onlyAppleMapsNeedsNoQuestion() {
        let free = CheinMapApp.allCases.filter { $0.queryScheme == nil }
        #expect(free == [.apple])
    }
}
