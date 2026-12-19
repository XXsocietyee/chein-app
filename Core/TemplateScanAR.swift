import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// 显形 station authoring rules, word for word from the mini-program:
/// `advanced-game-config.js` normalize (scan block) and validate (scan block, same text as the server's
/// `AdvancedGameConfigValidator.validateScan`), plus `app.js chooseDocument(['glb'])` and the
/// `upload-client.js` 10 MB pre-reject for the 3D model.
public enum TemplateScanAR {
    public static let kinds = ["TEXT", "VOICE", "IMAGE", "OVERLAY", "NONE"]
    public static let arModes = ["NONE", "PLANE", "MARKER"]
    /// `upload-client.js` MAX_UPLOAD_FILE_SIZE (server `spring.servlet.multipart.max-file-size=10MB`).
    public static let maximumUploadBytes = 10 * 1024 * 1024
    /// Models: the server's `FileUploadUtils.DEFAULT_MAX_SIZE` (50 MB), the owner's hard block.
    public static let maximumModelBytes = 50 * 1024 * 1024
    /// USDZ is the app's format; GLB is converted to USDZ on device for preview, `.reality` plays as is.
    public static let modelExtensions = ["usdz", "glb", "reality"]
    /// What the backend stores without the draft changes (`AppUploadService.OSS_EXTENSIONS`, "只支持 .glb").
    /// USDZ / .reality are prepared and tried in AR on device, and upload once the server says it takes them.
    public static let serverModelExtensions: Set<String> = ["glb"]

    /// USDZ ships with chengyin #412 (a prerequisite of `collectibles`, #425); `.reality` with #435 (`arRevealFields`).
    public static func serverModelExtensions(flags: LaunchFeatureFlags) -> Set<String> {
        var formats = serverModelExtensions
        if flags.isOn(LaunchFeatureFlags.collectiblesKey) || flags.isOn(LaunchFeatureFlags.arRevealFieldsKey) { formats.insert("usdz") }
        if flags.isOn(LaunchFeatureFlags.arRevealFieldsKey) { formats.insert("reality") }
        return formats
    }
    /// 认一张图: the printed photo's real width, so the model grows at the right size (ARKit needs it).
    public static let markerWidthRangeCm: ClosedRange<Double> = 3...300
    /// Real size of the model's longest side; absent = fit it to the card.
    public static let modelSizeRangeCm: ClosedRange<Double> = 1...800

    public enum Issue: String, CaseIterable, Sendable {
        case kind, replyLength, text, voice, image, overlay, arMode, arKind, marker, markerWidth, modelNeedsAR, modelGLB, modelSize, scale, xp
        public var labelKey: String { "scanAR.error." + rawValue }
    }
    public enum FileIssue: String, Sendable {
        case type, oversize
        public var labelKey: String { "scanAR.file." + rawValue }
    }

    /// OSS signed URLs carry a query string: `.glb` is read from the path.
    public static func isGLB(_ reference: String) -> Bool {
        let path = reference.split(whereSeparator: { $0 == "?" || $0 == "#" }).first.map(String.init) ?? ""
        return path.lowercased().hasSuffix(".glb")
    }

    /// The model's format from its address or file name (signed-URL query ignored).
    public static func modelExtension(_ reference: String) -> String? {
        let path = reference.split(whereSeparator: { $0 == "?" || $0 == "#" }).first.map(String.init) ?? ""
        guard path.contains("."), let ext = path.split(separator: ".").last.map({ $0.lowercased() }),
              modelExtensions.contains(ext) else { return nil }
        return ext
    }

    /// Only .usdz / .glb / .reality, and never more than the server's 50 MB.
    public static func checkModelFile(name: String, size: Int?) -> FileIssue? {
        guard modelExtension(name) != nil else { return .type }
        if let size, size > maximumModelBytes { return .oversize }
        return nil
    }

    private static func text(_ value: TemplateAuthoringJSON?) -> String {
        (value?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
    private static func number(_ value: TemplateAuthoringJSON?) -> Double? {
        guard let value else { return nil }
        if case .null = value { return nil }
        if let text = value.string { return text.isEmpty ? nil : Double(text) }
        return value.number
    }

    /// MP `normalize`: an unknown kind falls back to TEXT; AR only lives on 显形 (any other kind, or no mode, is NONE);
    /// the model goes with AR off; blank media addresses are dropped, not sent as "".
    public static func normalize(_ scan: [String: TemplateAuthoringJSON]) -> [String: TemplateAuthoringJSON] {
        guard scan["enabled"]?.bool == true else { return scan }
        var out = scan
        let kind = scan["kind"]?.string ?? ""
        out["kind"] = .string(kinds.contains(kind) ? kind : "TEXT")
        out["reply"] = .string(text(scan["reply"]))
        out["xp"] = .number(number(scan["xp"]).flatMap { $0.isFinite ? $0 : nil } ?? 0)
        if scan["overlayScale"]?.string?.isEmpty == true || number(scan["overlayScale"]) == nil { out["overlayScale"] = .number(60) }
        else { out["overlayScale"] = .number(number(scan["overlayScale"]) ?? 60) }
        let arMode = scan["arMode"]?.string ?? ""
        let mode = out["kind"]?.string != "OVERLAY" || arMode.isEmpty ? "NONE" : arMode
        out["arMode"] = .string(mode)
        out["markerUrl"] = .string(text(scan["markerUrl"]))
        out["modelUrl"] = .string(mode == "NONE" ? "" : text(scan["modelUrl"]))
        for key in ["audioUrl", "imageUrl", "overlayUrl", "markerUrl", "modelUrl"] where text(out[key]).isEmpty {
            out.removeValue(forKey: key)
        }
        if mode != "MARKER" || number(scan["markerWidthCm"]) == nil { out.removeValue(forKey: "markerWidthCm") }
        else { out["markerWidthCm"] = .number(number(scan["markerWidthCm"]) ?? 0) }
        if out["modelUrl"] == nil || number(scan["modelSizeCm"]) == nil { out.removeValue(forKey: "modelSizeCm") }
        else { out["modelSizeCm"] = .number(number(scan["modelSizeCm"]) ?? 0) }
        return out
    }

    /// MP `validate`: the first problem, in the mini-program's order.
    public static func issue(_ scan: [String: TemplateAuthoringJSON]) -> Issue? {
        guard scan["enabled"]?.bool == true else { return nil }
        let kind = scan["kind"]?.string ?? ""
        guard kinds.contains(kind) else { return .kind }
        let reply = text(scan["reply"])
        if reply.count > 200 { return .replyLength }
        if kind == "TEXT" && reply.isEmpty { return .text }
        if kind == "VOICE" && text(scan["audioUrl"]).isEmpty { return .voice }
        if kind == "IMAGE" && text(scan["imageUrl"]).isEmpty { return .image }
        if kind == "OVERLAY" && text(scan["overlayUrl"]).isEmpty { return .overlay }
        let arMode = scan["arMode"]?.string.flatMap { $0.isEmpty ? nil : $0 } ?? "NONE"
        guard arModes.contains(arMode) else { return .arMode }
        if arMode != "NONE" && kind != "OVERLAY" { return .arKind }
        if arMode == "MARKER" && text(scan["markerUrl"]).isEmpty { return .marker }
        if arMode == "MARKER", let width = number(scan["markerWidthCm"]), !(width.isFinite && markerWidthRangeCm.contains(width)) { return .markerWidth }
        let model = text(scan["modelUrl"])
        if !model.isEmpty {
            if arMode == "NONE" { return .modelNeedsAR }
            if modelExtension(model) == nil { return .modelGLB }
            if let size = number(scan["modelSizeCm"]), !(size.isFinite && modelSizeRangeCm.contains(size)) { return .modelSize }
        }
        if let scale = number(scan["overlayScale"]), scale.isFinite, scale < 20 || scale > 100 { return .scale }
        guard let xp = number(scan["xp"]), xp.isFinite, xp.rounded() == xp, (0...200).contains(xp) else { return .xp }
        return nil
    }
}

extension TemplateAdvancedDraft {
    /// The scan section after the MP normalize (what `serialize()` sends).
    public var normalizedScan: [String: TemplateAuthoringJSON] { TemplateScanAR.normalize(value["scan"]?.object ?? [:]) }
    /// MP `validate` for the scan section (nil = fine or not enabled).
    public var scanARIssue: TemplateScanAR.Issue? { TemplateScanAR.issue(value["scan"]?.object ?? [:]) }
}

/// The creator media upload for the 显形 station, on the same channel the mini-program uses:
/// `POST api/common/uploadOSS` (multipart `file`, plus `bizType` for images, `fileType`/`fileName` for documents).
/// Images come back approved with a URL; a model is staged for review (`assetId` + `reviewState`, no URL) and its
/// URL is read from `GET api/media/asset/{id}` once approved. A rejected one is resubmitted with `POST …/retry`.
public struct TemplateScanMediaUploader: Sendable {
    public enum Kind: Sendable, Equatable { case image(png: Bool), model(fileName: String) }
    public enum Outcome: Equatable, Sendable {
        case approved(url: String)
        case reviewing(assetID: String)
        case rejected(assetID: String, reason: String?)
    }
    public enum Failure: Error, Equatable, Sendable {
        case notSignedIn, oversize, wrongType, rejected(String?), unknown
    }
    public static let uploadPath = "api/common/uploadOSS"
    public static func assetPath(_ id: String) -> String { "api/media/asset/" + id }

    public let baseURL: URL

    public init(baseURL: URL) { self.baseURL = baseURL }

    public func uploadRequest(_ data: Data, kind: Kind, token: String?, boundary: String = "scan-media-" + UUID().uuidString) throws -> URLRequest {
        guard let auth = token, AuthRequestBuilder.isValidToken(auth) else { throw Failure.notSignedIn }
        // Every file, model or image, meets `spring.servlet.multipart.max-file-size` (10 MB) on the server.
        guard data.count <= TemplateScanAR.maximumUploadBytes else { throw Failure.oversize }
        var fields: [(String, String)] = []
        let fileName: String, contentType: String
        switch kind {
        case .image(let png):
            fields = [("bizType", "image_free")]
            fileName = png ? "overlay.png" : "overlay.jpg"; contentType = png ? "image/png" : "image/jpeg"
        case .model(let name):
            guard TemplateScanAR.checkModelFile(name: name, size: data.count) == nil, let ext = TemplateScanAR.modelExtension(name) else { throw Failure.wrongType }
            fields = [("fileType", ext), ("fileName", name)]
            fileName = name; contentType = Self.contentType(ext)
        }
        var body = Data()
        for (name, value) in fields {
            body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n".utf8))
        }
        let safeName = fileName.replacingOccurrences(of: "\"", with: "").replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "")
        body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"\(safeName)\"\r\nContent-Type: \(contentType)\r\n\r\n".utf8))
        body.append(data)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        var request = URLRequest(url: baseURL.appendingPathComponent(Self.uploadPath))
        request.httpMethod = "POST"; request.httpBody = body; request.httpShouldHandleCookies = false
        request.timeoutInterval = 60
        request.setValue(auth, forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        return request
    }

    public func statusRequest(assetID: String, retry: Bool = false, token: String?) throws -> URLRequest {
        guard let auth = token, AuthRequestBuilder.isValidToken(auth) else { throw Failure.notSignedIn }
        guard Self.isAssetID(assetID) else { throw Failure.unknown }
        var request = URLRequest(url: baseURL.appendingPathComponent(Self.assetPath(assetID) + (retry ? "/retry" : "")))
        request.httpMethod = retry ? "POST" : "GET"; request.httpShouldHandleCookies = false; request.timeoutInterval = 30
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue(auth, forHTTPHeaderField: "Authorization")
        return request
    }

    /// Server `MimeTypeUtils.ALLOWED_CONTENT_TYPES` (usdz: chengyin #412, reality: #435).
    static func contentType(_ ext: String) -> String {
        switch ext {
        case "glb": return "model/gltf-binary"
        case "usdz": return "model/vnd.usdz+zip"
        case "reality": return "model/vnd.reality"
        default: return "application/octet-stream"
        }
    }

    /// The upload reply with its `assetId` kept even when approved (collectible create needs both asset ids).
    public struct Receipt: Equatable, Sendable {
        public var assetID: String
        public var outcome: Outcome
    }
    public static func parseReceipt(_ data: Data, status: Int) throws -> Receipt {
        let outcome = try parseUpload(data, status: status)
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw Failure.unknown }
        let assetID = (object["assetId"] as? NSNumber).map { $0.stringValue } ?? (object["assetId"] as? String) ?? ""
        guard isAssetID(assetID) else { throw Failure.unknown }
        return Receipt(assetID: assetID, outcome: outcome)
    }

    static func isAssetID(_ value: String) -> Bool {
        !value.isEmpty && value.count <= 19 && value.first != "0" && value.allSatisfy { $0.isASCII && $0.isNumber }
    }

    /// Upload reply: `{code, msg, url, assetId, reviewState, reviewReason}` at the top level.
    public static func parseUpload(_ data: Data, status: Int) throws -> Outcome {
        guard data.count <= 64 * 1024, let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw Failure.unknown }
        return try outcome(object, status: status)
    }
    /// Status / retry reply: `{code, msg, data: {assetId, reviewState, reviewReason, url}}`.
    public static func parseStatus(_ data: Data, status: Int, assetID: String) throws -> Outcome {
        guard data.count <= 64 * 1024, let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw Failure.unknown }
        var merged = (object["data"] as? [String: Any]) ?? [:]
        merged["code"] = object["code"]; merged["msg"] = object["msg"]
        if merged["assetId"] == nil { merged["assetId"] = assetID }
        return try outcome(merged, status: status)
    }

    private static func outcome(_ object: [String: Any], status: Int) throws -> Outcome {
        let code = (object["code"] as? NSNumber)?.intValue ?? Int(object["code"] as? String ?? "") ?? 0
        let message = object["msg"] as? String
        guard code == 200 else { throw Failure.rejected(message) }
        guard (200..<300).contains(status) else { throw Failure.unknown }
        let assetID = (object["assetId"] as? NSNumber).map { $0.stringValue } ?? (object["assetId"] as? String) ?? ""
        let state = object["reviewState"] as? String
        if let state, state != "APPROVED" {
            guard isAssetID(assetID) else { throw Failure.unknown }
            if state == "REJECTED" || state == "UNAVAILABLE" { return .rejected(assetID: assetID, reason: object["reviewReason"] as? String) }
            return .reviewing(assetID: assetID)
        }
        guard let raw = (object["url"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty,
              raw.utf8.count <= 1024, let url = URL(string: secure(raw)), url.scheme == "https", url.host?.isEmpty == false else { throw Failure.unknown }
        return .approved(url: url.absoluteString)
    }

    /// `upload-client.js`: an OSS reply may be http; media forms require https. Only the OSS scheme is switched.
    static func secure(_ raw: String) -> String {
        guard raw.lowercased().hasPrefix("http://"), let host = URL(string: raw)?.host?.lowercased(),
              host.range(of: #"^[a-z0-9-]+\.oss-[a-z0-9-]+\.aliyuncs\.com$"#, options: .regularExpression) != nil else { return raw }
        return "https://" + raw.dropFirst("http://".count)
    }
}
