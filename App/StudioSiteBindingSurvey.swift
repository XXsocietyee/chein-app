#if DEBUG
import SwiftUI
import CheinDesign

/// Only an opaque reference from the signed-in author's reviewed originals may be selected.
struct StudioSiteSurvey: Codable, Equatable {
    enum State: String, Codable { case none = "NONE", pending = "PENDING", verified = "VERIFIED", recheck = "RECHECK" }

    struct Photo: Codable, Equatable, Identifiable {
        let assetId, version: Int
        let receipt: String
        let observedAt: Int64
        var id: Int { assetId }

        static let lifetime: Int64 = 30 * 86_400_000
        var valid: Bool {
            assetId > 0 && (0...Int(Int32.max)).contains(version) && observedAt > 0 &&
            observedAt <= Int64.max - Self.lifetime && receipt.utf8.count == 64 &&
            receipt.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
        }
        func fresh(at now: Date) -> Bool {
            let ms = now.timeIntervalSince1970 * 1_000
            return valid && Double(observedAt) <= ms && ms < Double(observedAt + Self.lifetime)
        }
        var date: Date { Date(timeIntervalSince1970: Double(observedAt) / 1_000) }
    }

    struct Page: Decodable {
        let items: [Photo]
        let nextBeforeId: String?

        func valid(before: Int?, now: Date = .now) -> Bool {
            guard items.count <= 20, (before ?? 1) > 0 else { return false }
            var cursor = before
            for item in items {
                guard item.fresh(at: now), cursor.map({ item.assetId < $0 }) ?? true else { return false }
                cursor = item.assetId
            }
            guard let nextBeforeId else { return true }
            guard let next = Int(nextBeforeId), next > 0, String(next) == nextBeforeId else { return false }
            return (before.map { next < $0 } ?? true) && (cursor.map { next <= $0 } ?? true)
        }
    }

    let photo: Photo
    let coordinateSystem: String
    let permissionBasis: String
    let indoorAlternative: String
    let safetyNotice: String
    let residentialDistanceM: Int
    let residentialBasis: String
    let publicAccess, permanent: Bool

    static func safe(_ value: String, limit: Int) -> Bool {
        guard StudioSiteBindingRoute.Search.visible(value, limit: limit) else { return false }
        let text = value.precomposedStringWithCompatibilityMapping.lowercased()
        return !text.contains(#/https?:|(?:经度|纬度|经纬度|latitude|longitude|lng|lat|gps)\s*[:=]|\d{1,3}\.\d{3,}\s*[,、\s]\s*-?\d{1,3}\.\d{3,}/#)
    }

    var valid: Bool {
        photo.valid && ["GCJ-02", "WGS84"].contains(coordinateSystem) && publicAccess && permanent &&
        (1...100_000).contains(residentialDistanceM) && Self.safe(indoorAlternative, limit: 300) &&
        [permissionBasis, safetyNotice, residentialBasis].allSatisfy { Self.safe($0, limit: 200) }
    }

    struct Draft {
        var photo: Photo?
        var permission = "", indoor = "", safety = "", distance = "", residential = ""
        var isPublic = false, permanent = false

        func value(city: String, now: Date = .now) -> StudioSiteSurvey? {
            guard RoamCityGuideCatalog.cities.contains(where: { $0.id == city }),
                  let photo, photo.fresh(at: now), let metres = Int(distance), String(metres) == distance else { return nil }
            let result = StudioSiteSurvey(photo: photo, coordinateSystem: city == "HK" ? "WGS84" : "GCJ-02",
                permissionBasis: permission, indoorAlternative: indoor, safetyNotice: safety,
                residentialDistanceM: metres, residentialBasis: residential, publicAccess: isPublic, permanent: permanent)
            return result.valid ? result : nil
        }
    }
}

@MainActor struct StudioSiteSurveyForm: View {
    @Binding var draft: StudioSiteSurvey.Draft
    let city: String
    let fetch: (Int?) async throws -> StudioSiteSurvey.Page

    private struct Load {
        let id = UUID()
        let before: Int?
    }
    @State private var job: Load?
    @State private var page: StudioSiteSurvey.Page?
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { fields }
            .buttonStyle(.borderless)
            .task(id: job?.id) { await fetchPage() }
            .onDisappear { job = nil; page = nil; failed = false }
    }

    @ViewBuilder private var fields: some View {
        Text("仅可引用本人已审原创图片。观察时间取自素材来源声明，需在 30 天内。不上传照片或读取定位。")
        Button("读取本人可用图片") { load(nil) }
            .disabled(job != nil)
            .accessibilityIdentifier("studio.site.photos")
        if job != nil { ProgressView() }
        if failed { Text("未能核对图片，请重试。") }
        if let page {
            if page.items.isEmpty { Text("本页没有可用图片。") }
            ForEach(page.items) { photo in
                Button {
                    guard photo.fresh(at: .now) else { load(nil); return }
                    draft.photo = photo
                    self.page = nil
                } label: {
                    Text("选择素材 \(photo.assetId) · 版本 \(photo.version) · \(photo.date, format: .dateTime)")
                }
            }
            if let next = page.nextBeforeId.flatMap(Int.init) {
                Button("下一页图片") { load(next) }
            }
        }
        if let selected = draft.photo {
            Text("已选素材 \(selected.assetId) · 版本 \(selected.version) · \(selected.date, format: .dateTime)")
            Button("取消引用图片") { draft.photo = nil }
        }
        LabeledContent("目录坐标系", value: city == "HK" ? "WGS84" : "GCJ-02")
        Text("请核实所选公共地点和图片确实相符。只写已查证的公开事实，不填个人信息、经纬度或答案。无法核实时请选择仅查档。")
        TextField("场地使用许可依据（200 字内）", text: $draft.permission)
        TextField("室内替代方案（300 字内）", text: $draft.indoor)
        TextField("风险与避险说明（200 字内）", text: $draft.safety)
        TextField("距最近住宅的米数（正整数）", text: $draft.distance).keyboardType(.numberPad)
        TextField("住宅距离核实依据（200 字内）", text: $draft.residential)
        Toggle("我已确认此处对公众开放", isOn: $draft.isPublic).toggleStyle(.chein)
        Toggle("我已确认观察对象长期固定", isOn: $draft.permanent).toggleStyle(.chein)
    }

    private func fetchPage() async {
        guard let request = job else { return }
        do {
            let result = try await fetch(request.before)
            guard !Task.isCancelled, job?.id == request.id else { return }
            guard result.valid(before: request.before) else { throw APIError.malformedResponse }
            page = result
        } catch {
            guard !Task.isCancelled, job?.id == request.id else { return }
            failed = true
        }
        job = nil
    }

    private func load(_ before: Int?) {
        guard job == nil else { return }
        page = nil
        failed = false
        job = Load(before: before)
    }
}
#endif
