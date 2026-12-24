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

    @Test func aPointOpensThePlaceItself() throws {
        let point = try #require(CheinMapPoint(latitude: 31.2304, longitude: 121.4737))
        let apple = CheinMapApp.apple.url(name: "河畔咖啡", address: "光复路 1 号", point: point)
        #expect(items(apple)["ll"] == "31.2304,121.4737")
        #expect(items(apple)["q"] == "河畔咖啡")
        let amap = CheinMapApp.amap.url(name: "河畔咖啡", address: "光复路 1 号", point: point)
        #expect(amap?.host == "viewMap")
        #expect(items(amap)["lat"] == "31.2304" && items(amap)["lon"] == "121.4737")
        #expect(items(amap)["poiname"] == "河畔咖啡" && items(amap)["dev"] == "0")
        let tencent = CheinMapApp.tencent.url(name: "河畔;咖啡", address: "光复路 1 号", point: point)
        #expect(tencent?.path == "/marker")
        #expect(items(tencent)["marker"] == "coord:31.2304,121.4737;title:河畔 咖啡;addr:光复路 1 号")
    }

    @Test func aPlaceWithoutANameIsLabelledWithItsAddress() throws {
        let point = try #require(CheinMapPoint(latitude: 31.2304, longitude: 121.4737))
        #expect(items(CheinMapApp.apple.url(name: "", address: "光复路 1 号", point: point))["q"] == "光复路 1 号")
    }

    @Test func aBadPointIsNoPoint() {
        #expect(CheinMapPoint(latitude: nil, longitude: 121.4) == nil)
        #expect(CheinMapPoint(latitude: 0, longitude: 0) == nil)
        #expect(CheinMapPoint(latitude: 121.4, longitude: 31.2) == nil)
        #expect(CheinMapPoint(latitude: .nan, longitude: 1) == nil)
        #expect(CheinMapPoint(latitude: 31.2, longitude: 181) == nil)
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
