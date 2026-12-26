import Foundation

public enum RetainedImageFailure: Error, Equatable {
    case disabled, invalid, stale, reviewRequired, unknown
    case rejected(Int, String?)
}
/// No IM identity crosses this boundary. Field + account + epoch + entity bind each image.
public struct RetainedImageScope: Equatable {
    public enum Destination: Equatable {
        case stamp
        case roamPoster(poiID: Int)
        case publicReview(merchantRowID: Int, registrationID: Int)
        case merchant(merchantRowID: Int, field: MerchantImageField)
        /// Topic editor images. bizType matches mini-program `chooseImage`: cover 3:4, gallery 16:9, rich media free.
        case topicCover, topicGallery, topicRichMedia
        public var uploadBizType: String? {
            switch self {
            case .stamp: return "stamp"
            case .topicCover: return "image_3_4"
            case .topicGallery: return "image_16_9"
            case .topicRichMedia: return "image_free"
            case .roamPoster, .publicReview, .merchant: return nil
            }
        }
    }
    public let accountID: Int
    public let epoch: UUID
    public let realm: String
    public let namespace: String?
    public let resourceID: Int?
    public let accessRevision: UUID?
    public let destination: Destination
    public init(accountID: Int, epoch: UUID, realm: String, destination: Destination, accessRevision: UUID? = nil, resourceID: Int? = nil, namespace: String? = nil) throws {
        guard accountID > 0, let base = URL(string: realm), base.scheme == "https", base.host != nil,
              base.user == nil, base.password == nil else { throw RetainedImageFailure.invalid }
        switch destination {
        case .stamp, .topicCover, .topicGallery, .topicRichMedia: break
        case .roamPoster(let id): guard id > 0 else { throw RetainedImageFailure.invalid }
        case .publicReview(let merchant, let registration): guard merchant > 0, registration > 0 else { throw RetainedImageFailure.invalid }
        case .merchant(let merchant, _): guard merchant > 0 else { throw RetainedImageFailure.invalid }
        }
        self.accountID = accountID; self.epoch = epoch; self.realm = realm; self.destination = destination; self.accessRevision = accessRevision; self.resourceID = resourceID; self.namespace = namespace
    }
}
/// `wechatQrcode`: G2 pages-ops 门店二维码 (MP decor chooseQrcode → /api/merchant/update, free ratio, no crop).
public enum MerchantImageField: String, Equatable { case logo, coverImage, gallery, avatar, imgUrl, wechatQrcode }
/// Constructed only by the native decode/redraw adapter (or @testable tests).
public struct RetainedSelectedImage: Equatable {
    public static let maximumInputBytes = 20 * 1024 * 1024
    public static let maximumBytes = 8 * 1024 * 1024
    public static let maximumDimension = 4096
    public let id: UUID
    public let jpeg: Data
    public let width: Int
    public let height: Int
    init(jpeg: Data, width: Int, height: Int, id: UUID = UUID()) throws {
        guard !jpeg.isEmpty, jpeg.count <= Self.maximumBytes, jpeg.starts(with: [255, 216, 255]),
              (1...Self.maximumDimension).contains(width), (1...Self.maximumDimension).contains(height) else { throw RetainedImageFailure.invalid }
        self.id = id; self.jpeg = jpeg; self.width = width; self.height = height
    }
}
public struct RetainedImageUploadReview: Equatable, Identifiable {
    public let id: UUID
    public let scope: RetainedImageScope
    public let selection: RetainedSelectedImage
    public init(scope: RetainedImageScope, selection: RetainedSelectedImage) { id = UUID(); self.scope = scope; self.selection = selection }
}
/// Only the scoped HTTP uploader can mint this proof. A bare URL is never upload evidence.
public struct RetainedUploadedImage: Equatable, Identifiable {
    public let id: UUID
    public let scope: RetainedImageScope
    public let url: URL
    fileprivate init(review: RetainedImageUploadReview, url: URL) { id = review.selection.id; scope = review.scope; self.url = url }
}
public enum RetainedImageOrigin {
    /// Approved upload-result origins for a live deployment: the API origin plus the https origins listed in the
    /// deployment config (`CYStampImageOrigins`, comma separated). Nothing is hardcoded and plain http is never accepted.
    public static func configured(apiBase: URL, extra: String?) -> Set<String> {
        var result = Set<String>()
        func add(_ url: URL?) {
            guard let url, url.scheme == "https", let host = url.host, !host.isEmpty, url.user == nil, url.password == nil else { return }
            result.insert("https://" + host.lowercased() + (url.port.map { ":\($0)" } ?? ""))
        }
        add(apiBase)
        for part in (extra ?? "").split(separator: ",") { add(URL(string: part.trimmingCharacters(in: .whitespacesAndNewlines))) }
        return result
    }
    /// `uploadOSS` may answer with a plain http address of its own Aliyun OSS bucket. The same object is served over https
    /// and its signature does not cover the scheme, so only the scheme changes (chengyinhub-xcx upload-client.js); every
    /// other address stays as sent. The approved origins still decide whether the address is taken (`accepts`).
    public static func secured(_ raw: String) -> String {
        raw.replacingOccurrences(of: "^http://([a-z0-9-]+\\.oss-[a-z0-9-]+\\.aliyuncs\\.com)(/)", with: "https://$1$2",
                                 options: [.regularExpression, .caseInsensitive])
    }
    public static func accepts(_ url: URL, origins: Set<String>) -> Bool {
        guard url.scheme == "https", let host = url.host, !host.isEmpty, url.user == nil, url.password == nil,
              url.fragment == nil, !url.path.isEmpty, url.path != "/" else { return false }
        let origin = "https://" + host.lowercased() + (url.port.map { ":\($0)" } ?? "")
        return origins.contains(origin)
    }
}
@MainActor public protocol RetainedImageUploading {
    var isConfigured: Bool { get }
    var scope: RetainedImageScope? { get }
    func upload(_ review: RetainedImageUploadReview) async throws -> RetainedUploadedImage
}
@MainActor public struct DisabledRetainedImageUploader: RetainedImageUploading {
    public let isConfigured = false
    public let scope: RetainedImageScope? = nil
    public init() {}
    public func upload(_ review: RetainedImageUploadReview) async throws -> RetainedUploadedImage { throw RetainedImageFailure.disabled }
}
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
/// Legacy uploadOSS: multipart `file`; top-level code/msg/url. No invented media ID/receipt.
@MainActor public struct RetainedImageHTTPUploader: RetainedImageUploading {
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    private let currentScope: () -> RetainedImageScope?
    private let token: () -> String?
    private let enabled: Bool
    private let approvedOrigins: Set<String>
    public var scope: RetainedImageScope? { currentScope() }
    public var isConfigured: Bool { enabled && !approvedOrigins.isEmpty }
    public init(configuration: APIConfiguration, transport: any HTTPTransport, enabled: Bool = false,
                approvedOrigins: Set<String> = [], currentScope: @escaping () -> RetainedImageScope?, token: @escaping () -> String?) {
        self.configuration = configuration; self.transport = transport; self.enabled = enabled
        self.approvedOrigins = approvedOrigins; self.currentScope = currentScope; self.token = token
    }
    public func upload(_ review: RetainedImageUploadReview) async throws -> RetainedUploadedImage {
        guard isConfigured else { throw RetainedImageFailure.disabled }
        guard currentScope() == review.scope, review.scope.realm == configuration.baseURL.absoluteString,
              let auth = token(), AuthRequestBuilder.isValidToken(auth) else { throw RetainedImageFailure.stale }
        let boundary = "retained-image-" + UUID().uuidString
        var request = URLRequest(url: configuration.baseURL.appendingPathComponent("api/common/uploadOSS"))
        request.httpMethod = "POST"; request.timeoutInterval = 30; request.httpShouldHandleCookies = false
        request.setValue(auth, forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        var body = Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"image.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".utf8)
        body.append(review.selection.jpeg)
        if let biz = review.scope.destination.uploadBizType {
            body.append(Data("\r\n--\(boundary)\r\nContent-Disposition: form-data; name=\"bizType\"\r\n\r\n\(biz)".utf8))
        }
        body.append(Data("\r\n--\(boundary)--\r\n".utf8)); request.httpBody = body
        try Task.checkCancellation()
        do {
            let (data, status) = try await transport.send(request)
            guard currentScope() == review.scope, token() == auth, !Task.isCancelled, data.count <= 1024 * 1024 else { throw RetainedImageFailure.unknown }
            let envelope = try JSONDecoder().decode(Envelope.self, from: data)
            if (200..<500).contains(status), envelope.code != 200 { throw RetainedImageFailure.rejected(envelope.code, envelope.msg) }
            guard (200..<300).contains(status), envelope.code == 200, let raw = envelope.url.map(RetainedImageOrigin.secured),
                  let url = URL(string: raw), RetainedImageOrigin.accepts(url, origins: approvedOrigins) else { throw RetainedImageFailure.unknown }
            return RetainedUploadedImage(review: review, url: url)
        } catch let error as RetainedImageFailure { throw error }
        catch { throw RetainedImageFailure.unknown }
    }
    private struct Envelope: Decodable { let code: Int; let msg: String?; let url: String? }
}
@MainActor public final class RetainedImageUploadCoordinator {
    public enum State: Equatable { case idle, reviewing(RetainedImageUploadReview), uploading, uploaded(RetainedUploadedImage), unknown, failed(RetainedImageFailure) }
    public private(set) var state: State = .idle
    public let uploader: any RetainedImageUploading
    private var generation = 0
    private var acknowledgedAttempt: UUID?
    /// Uploads this app is sending now, whichever coordinator sends them: `closeUnansweredStamp` never closes one of these.
    private static var sending: Set<UUID> = []
    public var changed: (() -> Void)?
    private let journal: any ImageUploadJournal
    public init(uploader: any RetainedImageUploading, journal: (any ImageUploadJournal)? = nil) {
        self.uploader = uploader; self.journal = journal ?? UnavailableImageUploadJournal()
        if let scope = uploader.scope {
            do { if let entry = try self.journal.entry(for: ImageUploadTarget(scope: scope)), !entry.phase.permitsNewSelection { state = .unknown } }
            catch { state = .unknown }
        }
    }
    public var locked: Bool { switch state { case .uploading, .unknown: return true; default: return false } }
    public func prepare(_ image: RetainedSelectedImage, scope: RetainedImageScope) {
        guard !locked, uploader.isConfigured, uploader.scope == scope else { return }
        do { if let value = try self.journal.entry(for: ImageUploadTarget(scope: scope)), !value.phase.permitsNewSelection { state = .unknown; changed?(); return } }
        catch { state = .unknown; changed?(); return }
        state = .reviewing(.init(scope: scope, selection: image)); changed?()
    }
    public func confirm(_ review: RetainedImageUploadReview) async {
        guard state == .reviewing(review), uploader.scope == review.scope else { return }
        let target: ImageUploadTarget
        do {
            try Task.checkCancellation()
            target = try ImageUploadTarget(scope: review.scope)
            try journal.begin(target: target, attemptID: review.id)
        } catch { state = .unknown; changed?(); return }
        let stamp = generation; state = .uploading; changed?()
        Self.sending.insert(review.id)
        defer { Self.sending.remove(review.id) }
        do {
            let image = try await uploader.upload(review)
            guard stamp == generation, uploader.scope == review.scope, image.scope == review.scope, !Task.isCancelled else { state = .unknown; changed?(); return }
            // Acknowledgement proves upload only, never application to the local draft.
            // Keep metadata locked on relaunch: URL/proof is intentionally memory-only.
            try journal.record(target: target, attemptID: review.id, phase: .acknowledged)
            acknowledgedAttempt = review.id
            state = .uploaded(image)
        } catch let error as RetainedImageFailure {
            guard stamp == generation else { return }
            if case .rejected = error {
                do { try journal.record(target: target, attemptID: review.id, phase: .rejected); state = .failed(error) }
                catch { state = .unknown }
            } else { state = .unknown }
        } catch { if stamp == generation { state = .unknown } }
        changed?()
    }
    /// Runs one synchronous, proof-checked local consumer. This is NOT server publication.
    /// A process death between local edit and this durable transition remains fail-closed.
    @discardableResult public func applyLocally(_ image: RetainedUploadedImage, consume: (RetainedUploadedImage) -> Bool) -> Bool {
        guard case .uploaded(let current) = state, current == image, uploader.scope == image.scope,
              let attempt = acknowledgedAttempt else { return false }
        guard consume(image) else { return false }
        do {
            try journal.record(target: ImageUploadTarget(scope: image.scope), attemptID: attempt, phase: .locallyApplied)
            acknowledgedAttempt = nil; state = .idle; changed?(); return true
        } catch { state = .unknown; changed?(); return false }
    }
    /// Stamps only. The picture of a stamp whose upload ended without an answer is not a stamp: that needs
    /// `api/roam/stamp/create`, which is sent only with the address of an answered upload. So the attempt is closed and a
    /// new photo may be sent. Finish a kept create (`RoamStampPending`) first. Every other field keeps its lock.
    /// False: there is no open record, it cannot be read or written, or this app is still sending that upload.
    @discardableResult public func closeUnansweredStamp() -> Bool {
        guard state == .unknown else { return !locked }
        guard let scope = uploader.scope, scope.destination == .stamp else { return false }
        do {
            let target = try ImageUploadTarget(scope: scope)
            // No open record: the attempt never became durable, so nothing was sent.
            guard let value = try journal.entry(for: target), !value.phase.permitsNewSelection,
                  !Self.sending.contains(value.attemptID) else { return false }
            try journal.record(target: target, attemptID: value.attemptID,
                               phase: value.phase == .acknowledged ? .locallyApplied : .rejected)
            acknowledgedAttempt = nil; state = .idle; changed?(); return true
        } catch { return false }
    }
    /// Unknown writes stay locked. No retry or fabricated reconciliation endpoint.
    public func clear() { generation += 1; state = locked ? .unknown : .idle; changed?() }
}

/// One stamp from photo to album, for both stamp cameras (集邮相机 and 今日城市签).
///
/// Saves run one after the other and to their end, also when the page is left. A create that never got its answer is
/// finished first, with its kept picture, line and key; only then is a new photo sent. A photo that already became a
/// stamp, or whose create is the kept one, never becomes a second stamp.
@MainActor public final class RoamStampSaver {
    public enum Outcome: Equatable, Sendable {
        case saved(id: Int)
        /// The camera write is not available for this account or deployment.
        case unavailable
        /// The upload got no answer. Nothing is in the album.
        case noAnswer
        /// A create was sent and its answer is missing. The next save finishes it first.
        case unconfirmed
        /// The server said no, with its sentence when it sent one.
        case refused(message: String?)
        /// The server no longer accepts this sign-in.
        case signedOut
        /// This phone cannot read or write its own record of the save, or cannot use the photo.
        case notStored
    }
    public static let shared = RoamStampSaver()
    private struct Photo: Equatable { let count: Int; let hash: Int }
    private struct Sent {
        let accountID: Int, realm: String, namespace: String?
        let photo: Photo
        let key: String
        var stampID: Int?
        func belongs(to scope: RetainedImageScope) -> Bool {
            accountID == scope.accountID && realm == scope.realm && namespace == scope.namespace
        }
    }
    /// The photos whose create was prepared, newest last. Memory only: after a restart no page holds them any more.
    private var sent: [Sent] = []
    private static let remembered = 8
    private var last: Task<Outcome, Never>?
    public init() {}

    /// `photo`: the bytes the page holds (a retry sends the same). `make`: a new coordinator each time, or nil when the
    /// camera is closed. `render`: the 4:5 crop.
    public func save(photo: Data, caption: String, make: @escaping @MainActor () -> RoamStampCaptureCoordinator?,
                     render: @escaping @MainActor (Data) -> RetainedSelectedImage?) async -> Outcome {
        let before = last
        let task = Task { @MainActor () -> Outcome in
            _ = await before?.value
            return await self.run(photo: photo, caption: caption, make: make, render: render)
        }
        last = task
        return await task.value
    }

    private func run(photo: Data, caption: String, make: @MainActor () -> RoamStampCaptureCoordinator?,
                     render: @MainActor (Data) -> RetainedSelectedImage?) async -> Outcome {
        let mark = Self.mark(photo)
        guard let first = make() else { return .unavailable }
        if let id = sent.last(where: { $0.belongs(to: first.scope) && $0.photo == mark })?.stampID { return .saved(id: id) }
        guard first.phase != .unavailable else { return .notStored }
        if let kept = first.pending {
            await first.create()
            let same = sent.contains { $0.key == kept.idempotencyKey && $0.photo == mark }
            switch first.phase {
            case .created(let id):
                became(id, key: kept.idempotencyKey)
                if same { return .saved(id: id) }
            case .failed:
                // Refused for good; its record is gone. The same photo may be sent again on the next tap.
                if same { return .refused(message: nil) }
            default:
                return .unconfirmed
            }
        }
        guard let work = make() else { return .unavailable }
        guard work.pending == nil, work.phase != .unavailable else { return .notStored }
        if work.uploads.locked {
            guard work.uploads.closeUnansweredStamp() else { return .notStored }
            work.cancel()
        }
        guard let image = render(photo) else { return .notStored }
        work.captured(image)
        work.updateCaption(caption)
        guard work.canUpload else { return .notStored }
        await work.upload()
        // The create record can be written although the step after it failed: then the kept create is what counts.
        guard let key = work.pending?.idempotencyKey ?? make()?.pending?.idempotencyKey else {
            if case .failed(.rejected(let code, let message)) = work.uploads.state {
                return code == 401 ? .signedOut : .refused(message: message)
            }
            return work.uploads.closeUnansweredStamp() ? .noAnswer : .notStored
        }
        sent.append(Sent(accountID: work.scope.accountID, realm: work.scope.realm, namespace: work.scope.namespace,
                         photo: mark, key: key, stampID: nil))
        if sent.count > Self.remembered { sent.removeFirst() }
        guard work.phase == .awaitingCreate else { return .unconfirmed }
        await work.create()
        switch work.phase {
        case .created(let id):
            became(id, key: key)
            return .saved(id: id)
        case .failed:
            return .refused(message: nil)
        default:
            return .unconfirmed
        }
    }

    private func became(_ id: Int, key: String) {
        guard let index = sent.lastIndex(where: { $0.key == key }) else { return }
        sent[index].stampID = id
    }

    private static func mark(_ data: Data) -> Photo {
        var hasher = Hasher()
        data.withUnsafeBytes { hasher.combine(bytes: $0) }
        return Photo(count: data.count, hash: hasher.finalize())
    }
}
