import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the public template reads in `DiscoveryService`
/// (`api/template/{homeData,list,info}`, `api/template/topic-template/{list,info}`) and the
/// template report path catalog. Receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 12.
@MainActor final class K60TemplateDiscoveryContractTests: XCTestCase {
    private final class DiscoveryK60Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [Data] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (replies.isEmpty ? Data() : replies.removeFirst(), 200)
        }
    }

    private let discoveryBase = URL(string: "https://discovery.test/")!

    private func discoveryService(_ wire: DiscoveryK60Recorder) throws -> DiscoveryService {
        DiscoveryService(configuration: try APIConfiguration(baseURL: discoveryBase), transport: wire, coalescesReads: false)
    }

    /// Multipart field names and values from `AuthRequestBuilder.makeFormRequest`.
    private func discoveryFields(_ request: URLRequest) -> [String: String] {
        let text = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        var values: [String: String] = [:]
        for part in text.components(separatedBy: "Content-Disposition: form-data; name=\"").dropFirst() {
            guard let close = part.range(of: "\"\r\n\r\n") else { continue }
            let key = String(part[part.startIndex..<close.lowerBound])
            let rest = part[close.upperBound...]
            let value = rest.range(of: "\r\n").map { String(rest[rest.startIndex..<$0.lowerBound]) } ?? String(rest)
            values[key] = value
        }
        return values
    }

    private func assertDiscoveryPost(_ request: URLRequest, path: String) {
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/" + path)
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
    }

    private func templateRow(_ id: Int, _ title: String, pack: Int = 0) -> String {
        #"{"id":\#(id),"title":"\#(title)","description":"沿着老街找线索","imgUrl":"https://cdn.discovery.test/t/\#(id).jpg","players":"2-6","duration":45,"difficulty":"中等","usageLocation":"户外街区","requiredMaterials":"手机","categoryId":3,"ruleInstructions":"到达地点\n拍照打卡","storyText":"一封旧信","storyImg":"https://cdn.discovery.test/s/\#(id).jpg","validationMethod":2,"questionName":"找到门牌","publisher":"城瘾官方","status":1,"publishStatus":1,"useNum":128,"packType":\#(pack)}"#
    }

    // MARK: pages/template/index (homeData)

    func testTemplateHomeIsJSONPostWithEmptyObjectAndDecodesAllShelves() async throws {
        let wire = DiscoveryK60Recorder()
        wire.replies = [Data(#"{"code":200,"msg":"ok","data":{"total":3,"categoryList":[{"id":3,"categoryName":"城市探索","type":1,"icon":"https://cdn.discovery.test/c/3.png"}],"bannerList":[\#(templateRow(11, "西湖夜游"))],"latestList":[\#(templateRow(12, "老街寻宝", pack: 1))],"recommendList":[],"mustPlayList":[\#(templateRow(13, "运河漫步", pack: 2))],"hotList":[\#(templateRow(11, "西湖夜游"))]}}"#.utf8)]
        let home = try await discoveryService(wire).templateHome(token: "test-token")
        let request = try XCTUnwrap(wire.requests.first)
        assertDiscoveryPost(request, path: "api/template/homeData")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.httpBody, Data("{}".utf8))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(home.total, 3)
        XCTAssertEqual(home.categories.map(\.name), ["城市探索"])
        XCTAssertEqual(home.categories.first?.icon, "https://cdn.discovery.test/c/3.png")
        XCTAssertEqual(home.banner.map(\.id), [11])
        XCTAssertEqual(home.latest.first?.pack, .story)
        XCTAssertTrue(home.recommended.isEmpty)
        XCTAssertEqual(home.mustPlay.first?.pack, .shop)
        XCTAssertEqual(home.hot.map(\.title), ["西湖夜游"])
        XCTAssertFalse(home.isEmpty)
    }

    // MARK: pages/template/index (list)

    func testPlayTemplateListIsMultipartPostWithPagingKeywordPackAndDecodesRows() async throws {
        let wire = DiscoveryK60Recorder()
        wire.replies = [Data(#"{"code":200,"data":{"total":2,"rows":[\#(templateRow(21, "钟楼解谜")),\#(templateRow(22, "古桥问答"))]}}"#.utf8)]
        let rows = try await discoveryService(wire).playTemplates(keyword: "钟楼", packType: .single, token: nil)
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        assertDiscoveryPost(request, path: "api/template/list")
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(discoveryFields(request), ["pageNum": "1", "pageSize": "50", "keyword": "钟楼", "pack_type": "0"])
        XCTAssertEqual(rows.map(\.id), [21, 22])
        let first = try XCTUnwrap(rows.first)
        XCTAssertEqual(first.title, "钟楼解谜")
        XCTAssertEqual(first.playersText, "2-6")
        XCTAssertEqual(first.durationMinutes, 45)
        XCTAssertEqual(first.difficulty, "中等")
        XCTAssertEqual(first.usageLocation, "户外街区")
        XCTAssertEqual(first.requiredMaterials, "手机")
        XCTAssertEqual(first.verification, .photo)
        XCTAssertEqual(first.publisher, "城瘾官方")
        XCTAssertEqual(first.useNum, 128)
    }

    // MARK: pages/templatedetail/templatedetail (info)

    func testPlayTemplateInfoIsMultipartPostWithIDOnlyAndDecodesDetailAndExtras() async throws {
        let wire = DiscoveryK60Recorder()
        let extras = #","reason":null,"rating":"4.8","commentCount":"36","validationMethodStr":"拍照核验","questionA":"红门","questionB":"蓝门","sysCategoryList":[{"categoryName":"城市探索"},{"categoryName":"亲子"}],"imgUrls":"https://cdn.discovery.test/g/1.jpg,https://cdn.discovery.test/g/2.jpg","memberId":"58","productType":1}"#
        var row = templateRow(31, "鼓楼夜读")
        row.removeLast()
        wire.replies = [Data((#"{"code":200,"data":"# + row + extras + "}").utf8)]
        let read = try await discoveryService(wire).playTemplateRead(id: 31, token: "test-token")
        let request = try XCTUnwrap(wire.requests.first)
        assertDiscoveryPost(request, path: "api/template/info")
        XCTAssertEqual(discoveryFields(request), ["id": "31"])
        XCTAssertEqual(read.template.id, 31)
        XCTAssertEqual(read.template.title, "鼓楼夜读")
        XCTAssertEqual(read.template.ruleInstructions, "到达地点\n拍照打卡")
        XCTAssertEqual(read.template.storyText, "一封旧信")
        XCTAssertEqual(read.template.storyImg, "https://cdn.discovery.test/s/31.jpg")
        XCTAssertEqual(read.template.questionName, "找到门牌")
        let detail = try XCTUnwrap(read.extras)
        XCTAssertNil(detail.reason)
        XCTAssertEqual(detail.rating, "4.8")
        XCTAssertEqual(detail.commentCount, 36)
        XCTAssertEqual(detail.validationMethodText, "拍照核验")
        XCTAssertEqual(detail.options.map(\.key), ["A", "B"])
        XCTAssertEqual(detail.options.map(\.text), ["红门", "蓝门"])
        XCTAssertEqual(detail.categoryNames, ["城市探索", "亲子"])
        XCTAssertEqual(detail.imageURLs, ["https://cdn.discovery.test/g/1.jpg", "https://cdn.discovery.test/g/2.jpg"])
        XCTAssertEqual(detail.memberID, 58)
        XCTAssertEqual(detail.productType, 1)
        XCTAssertFalse(detail.isTopicTemplate)
    }

    func testPlayTemplateInfoRefusalMapsTheServerMessage() async throws {
        let wire = DiscoveryK60Recorder()
        wire.replies = [Data(#"{"code":500,"msg":"该玩法已下架"}"#.utf8)]
        do {
            _ = try await discoveryService(wire).playTemplate(id: 31, token: nil)
            XCTFail("expected a refusal")
        } catch {
            XCTAssertEqual(error as? DiscoveryTemplateUnavailable, .offline)
        }
        let request = try XCTUnwrap(wire.requests.first)
        assertDiscoveryPost(request, path: "api/template/info")
        XCTAssertEqual(discoveryFields(request), ["id": "31"])
    }

    // MARK: pages/templatedetail/topic-* (topic-template list + info)

    func testTopicTemplateListIsJSONPostWithEmptyObjectAndDecodesRouteRows() async throws {
        let wire = DiscoveryK60Recorder()
        wire.replies = [Data(#"{"code":200,"data":{"rows":[{"id":701,"name":"运河十二景","subtitle":"一天走完北段","chapterCount":4,"locationCount":12,"totalTime":10800,"categoryIds":"3,8","previewOnly":false,"templateStatus":"VERIFIED","imgUrl":"https://cdn.discovery.test/r/701.jpg"},{"id":702,"name":"老城门","chapterCount":null,"previewOnly":true}]}}"#.utf8)]
        let rows = try await discoveryService(wire).topicTemplates(token: "test-token")
        let request = try XCTUnwrap(wire.requests.first)
        assertDiscoveryPost(request, path: "api/template/topic-template/list")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.httpBody, Data("{}".utf8))
        XCTAssertEqual(rows.map(\.id), [701, 702])
        let first = try XCTUnwrap(rows.first)
        XCTAssertEqual(first.name, "运河十二景")
        XCTAssertEqual(first.subtitle, "一天走完北段")
        XCTAssertEqual(first.chapterCount, 4)
        XCTAssertTrue(first.chapterCountIncluded)
        XCTAssertEqual(first.locationCount, 12)
        XCTAssertEqual(first.totalTime, 10800)
        XCTAssertTrue(first.matchesCategory(8))
        XCTAssertTrue(first.isVerified)
        XCTAssertEqual(first.imgUrl, "https://cdn.discovery.test/r/701.jpg")
        XCTAssertFalse(rows[1].chapterCountIncluded)
        XCTAssertTrue(rows[1].previewOnly)
    }

    func testTopicTemplateInfoIsMultipartPostWithIDOnlyAndDecodesPublicDetail() async throws {
        let wire = DiscoveryK60Recorder()
        wire.replies = [Data(#"{"code":200,"data":{"id":701,"name":"运河十二景","subtitle":"一天走完北段","description":"从拱宸桥出发","imgUrl":"https://cdn.discovery.test/r/701.jpg","totalTime":10800,"totalMileage":8.5,"locationCount":12,"templateCount":12,"templateStatus":"VERIFIED","version":"3","mode":"FREE","addressName":"杭州·拱墅","playerPromise":"不用提前准备道具","author":"城瘾官方","finishMedalName":"运河行者","finishMedalImg":"https://cdn.discovery.test/m/701.png","viewerIsMerchant":false,"viewerIsPublisher":false,"chapters":[],"games":[],"isOfficial":1}}"#.utf8)]
        let detail = try await discoveryService(wire).publicTopicTemplate(id: 701, token: "test-token")
        let request = try XCTUnwrap(wire.requests.first)
        assertDiscoveryPost(request, path: "api/template/topic-template/info")
        XCTAssertEqual(discoveryFields(request), ["id": "701"])
        XCTAssertEqual(detail.id, 701)
        XCTAssertEqual(detail.name, "运河十二景")
        XCTAssertEqual(detail.description, "从拱宸桥出发")
        XCTAssertEqual(detail.totalTime, 10800)
        XCTAssertEqual(detail.totalMileage, Decimal(string: "8.5"))
        XCTAssertEqual(detail.locationCount, 12)
        XCTAssertEqual(detail.templateCount, 12)
        XCTAssertEqual(detail.mode, "FREE")
        XCTAssertEqual(detail.addressName, "杭州·拱墅")
        XCTAssertEqual(detail.playerPromise, "不用提前准备道具")
        XCTAssertEqual(detail.author, "城瘾官方")
        XCTAssertEqual(detail.finishMedalName, "运河行者")
        XCTAssertEqual(detail.finishMedalImg, "https://cdn.discovery.test/m/701.png")
        XCTAssertTrue(detail.isOfficial)
        XCTAssertTrue(detail.chapters.isEmpty)
    }

    // MARK: Template report path catalog (MP P-42 removed the report row; no player sender)

    func testTemplateReportPathsArePinnedPerTargetKind() throws {
        let library = try XCTUnwrap(TemplateContentReportTarget(kind: .library, id: 31))
        let member = try XCTUnwrap(TemplateContentReportTarget(kind: .member, id: 88))
        XCTAssertEqual(library.writePath, "api/template/report")
        XCTAssertEqual(library.detailPath, "api/template/info")
        XCTAssertEqual(member.writePath, "api/template/personal-report")
        XCTAssertEqual(member.detailPath, "api/template/myinfo")
        XCTAssertEqual(TemplateContentReportTarget.writePaths, ["api/template/report", "api/template/personal-report"])
        XCTAssertNil(TemplateContentReportTarget(kind: .library, id: 0))
    }
}
