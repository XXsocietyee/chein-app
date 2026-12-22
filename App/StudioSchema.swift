#if DEBUG
import SwiftUI
import CheinDesign
import UniformTypeIdentifiers

enum StudioSchemaRoute: Int, CaseIterable {
    case v1 = 1, v2 = 2

    func request(baseURL: URL, token: String) throws -> URLRequest {
        guard baseURL.scheme == "https", AuthRequestBuilder.isValidToken(token),
              baseURL.user == nil, baseURL.password == nil, baseURL.query == nil, baseURL.fragment == nil,
              let host = baseURL.host, !host.isEmpty else { throw APIError.invalidRequest }
        let url = baseURL.appendingPathComponent("api/studio/preview/schema")
            .appending(queryItems: [URLQueryItem(name: "version", value: String(rawValue))])
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.httpMethod = "GET"
        request.httpShouldHandleCookies = false
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    static func accepts(_ request: URLRequest, baseURL: URL) -> Bool {
        guard request.httpMethod == "GET", !request.httpShouldHandleCookies,
              request.httpBody == nil, request.httpBodyStream == nil,
              let token = request.value(forHTTPHeaderField: "Authorization") else { return false }
        return allCases.contains { route in
            guard let expected = try? route.request(baseURL: baseURL, token: token) else { return false }
            return request.url?.absoluteString == expected.url?.absoluteString &&
                request.allHTTPHeaderFields == expected.allHTTPHeaderFields
        }
    }

    var format: String { self == .v1 ? StudioStory.documentFormat : "chein.studio/2" }

    // Bundle the exact StudioAuthorSchemaTest output. Never resolve a downloaded $ref or evaluate a pattern.
    func contract() throws -> [String: Any] {
        typealias Object = [String: Any]
        guard let url = Bundle.main.url(forResource: "studio-author-v\(rawValue).schema", withExtension: "json"),
              let schema = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? Object,
              schema["$id"] as? String == "urn:chein:studio:\(rawValue)",
              schema["x-chein-maxBytes"] as? Int == StudioStory.fileLimit,
              let available = schema["x-chein-capabilities"] as? [String],
              available.map({ $0 + "@1" }).sorted() == StudioDirectoryRoute.supported,
              let properties = schema["properties"] as? Object,
              (properties["format"] as? Object)?["const"] as? String == format,
              let story = (properties["story"] as? Object)?["properties"] as? Object,
              let defs = schema["$defs"] as? Object,
              let fields = (defs["scene"] as? Object)?["properties"] as? Object,
              (fields["echo"] != nil) == (self == .v2) else { throw APIError.invalidConfiguration }
        for (entry, names) in [(story["style"], StudioStory.Style.allCases.map(\.rawValue)),
                               (fields["game"], StudioStory.Game.allCases.map(\.rawValue)),
                               (fields["route"], StudioStory.Route.allCases.map(\.rawValue)),
                               (defs["field"], Array(StudioField.keys)), (defs["kit"], Array(StudioKitRules.kinds))] {
            guard (entry as? Object)?["enum"] as? [String] == names.sorted() else {
                throw APIError.invalidConfiguration
            }
        }
        return schema
    }
}

struct StudioSchemaDocument: Decodable, FileDocument {
    enum Issue: Error { case format, capabilities }
    static var readableContentTypes: [UTType] { [.json] }
    let route: StudioSchemaRoute
    let bytes: Data

    // Run on the Ajax envelope before Codable can coalesce duplicate keys or round a number.
    static func validateEnvelope(_ data: Data) throws {
        guard data.count <= 96 * 1024, let text = String(data: data, encoding: .utf8),
              let parsed = try? ContentDraftJSON.parse(text), case .object = parsed,
              let decoded = try? JSONDecoder().decode(PlayJSONValue.self, from: data),
              let normalized = try? JSONSerialization.data(withJSONObject: object(decoded)),
              let copy = try? ContentDraftJSON.parse(String(decoding: normalized, as: UTF8.self)),
              parsed == copy else { throw Issue.format }
    }

    init(from decoder: Decoder) throws {
        let wire = try PlayJSONValue(from: decoder)
        guard case .object(let value) = wire, case .string(let id) = value["$id"],
              let version = StudioSchemaRoute.allCases.first(where: { "urn:chein:studio:\($0.rawValue)" == id })
        else { throw Issue.format }
        let local = try version.contract()
        let expected = try JSONDecoder().decode(PlayJSONValue.self, from: JSONSerialization.data(withJSONObject: local))
        guard case .object(let contract) = expected,
              contract["x-chein-capabilities"] == value["x-chein-capabilities"] else { throw Issue.capabilities }
        guard wire == expected else { throw Issue.format }
        self.route = version
        // Save the returned schema only. Never include the AJAX wrapper, login state or draft.
        self.bytes = try JSONSerialization.data(withJSONObject: Self.object(wire),
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    }

    private static func object(_ value: PlayJSONValue) -> Any {
        switch value {
        case .array(let array): return array.map(object)
        case .object(let dictionary): return dictionary.mapValues(object)
        case .string(let string): return string
        case .number(let number): return number
        case .bool(let bool): return bool
        case .null: return NSNull()
        }
    }

    init(configuration: ReadConfiguration) throws { throw APIError.invalidRequest }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: bytes)
    }
}

@MainActor struct StudioSchemaView: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    @Environment(\.scenePhase) private var phase
    @State private var attempt: UUID?
    @State private var documents: [StudioSchemaRoute: StudioSchemaDocument] = [:]
    @State private var issues: [StudioSchemaRoute: String] = [:]
    @State private var selected: StudioSchemaDocument?
    @State private var exporting = false
    @State private var failed = false

    private var active: Bool {
        phase == .active && session === api.session && api.current && (session.account?.id ?? 0) > 0
    }

    var body: some View {
        List {
            if active {
                Section("功能测试 · 待 UI 设计") {
                    Text("只核对格式和玩法清单，不上传草稿。格式一致仍需服务端预检、素材授权和发布审核。")
                    Button("核对两版创作格式") {
                        reset()
                        attempt = UUID()
                    }
                    .disabled(attempt != nil)
                    .accessibilityIdentifier("studio.schema.check")
                    if attempt != nil { ProgressView() }
                    if failed { Text("文件未导出，请重试。") }
                }
                ForEach(StudioSchemaRoute.allCases, id: \.self) { version in
                    Section {
                        Text(version == .v1 ? "普通草稿，场景包含九个必填字段。" : "带选择回应的草稿，至少一场使用回应。")
                        if let issue = issues[version] {
                            Text(verbatim: issue)
                        } else if let document = documents[version] {
                            Text("结构一致 · \(StudioDirectoryRoute.supported.count) 项能力 · \(StudioStory.Style.allCases.count) 种风格")
                            Text("玩法库 \(StudioKitRules.kinds.count) 项 · 场景互动 \(StudioField.keys.count) 项")
                            Button("导出格式文件") {
                                guard active else { return }
                                failed = false
                                selected = document
                                exporting = true
                            }
                            .disabled(attempt != nil)
                            .accessibilityIdentifier("studio.schema.export.\(version.rawValue)")
                        }
                    } header: { Text(verbatim: version.format) }
                }
            }
        }.cheinListSkin()
        .navigationTitle("TEST 创作格式核对")
        .task(id: attempt) {
            guard let id = attempt else { return }
            for route in StudioSchemaRoute.allCases {
                guard active, attempt == id, !Task.isCancelled else { return }
                do {
                    let document = try await api.schema(route)
                    guard active, attempt == id, !Task.isCancelled else { return }
                    guard document.route == route else { throw StudioSchemaDocument.Issue.format }
                    documents[route] = document
                } catch {
                    guard active, attempt == id, !Task.isCancelled else { return }
                    switch error {
                    case StudioSchemaDocument.Issue.capabilities:
                        issues[route] = String(localized: "服务端玩法清单与本机不一致，暂不能导出。")
                    case StudioSchemaDocument.Issue.format, APIError.malformedResponse, is DecodingError:
                        issues[route] = String(localized: "创作格式与本机不一致，暂不能导出。")
                    default:
                        issues[route] = String(localized: "获取失败，请稍后重试。")
                    }
                }
            }
            attempt = nil
        }
        .fileExporter(isPresented: $exporting, document: selected, contentType: .json,
                      defaultFilename: selected.map { "studio-author-v\($0.route.rawValue).schema.json" }) { result in
            guard active else { return }
            selected = nil
            if case .failure = result { failed = true }
        }
        .onChange(of: active) { _, value in if !value { reset() } }
        .onDisappear { reset() }
    }

    private func reset() {
        exporting = false
        selected = nil
        documents = [:]
        issues = [:]
        attempt = nil
        failed = false
    }
}
#endif
