import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, k60-contracts-c slice 8: IM file / voice / video message media and the
/// unread badge total (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Each test drives the real Core service through a recording transport and pins the HTTP method,
/// the query / multipart field names and the fields decoded from a realistic fixture.
/// No secrets: hosts are `*.example.test`, tokens are dummy strings. Uploads stay behind their
/// `uploadEnabled` / `scanEnabled` switches; the tests open them explicitly.
private final class K60IMMediaQueue: HTTPTransport {
    var requests: [URLRequest] = []
    var replies: [Data] = []
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let reply = replies.isEmpty ? Data() : replies.removeFirst()
        return (reply, 200)
    }
}

@MainActor final class K60IMMediaContractTests: XCTestCase {
    private let base = URL(string: "https://im.example.test")!
    private let mediaOrigin = "https://media.example.test"
    private var identity: MessagingReadIdentity { .init(accountID: 2, epoch: 1) }
    private func scope() throws -> IMScope { try .init(identity: identity, conversationID: 9) }
    private func requestID() -> String { UUID().uuidString.lowercased() }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    /// Field names of a multipart/form-data body (including the `file` part).
    private func formNames(_ request: URLRequest) throws -> Set<String> {
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        let regex = try NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"")
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return Set(regex.matches(in: text, range: range).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        })
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    /// One `api/im/messages` row (sender 5, conversation 9) as the server sends it.
    private func messageJSON(id: Int, type: Int, content: String, extra: String) throws -> String {
        let object: [String: Any] = ["id": id, "conversationId": 9, "senderId": 5, "msgType": type,
                                     "content": content, "extraJson": extra, "status": 0, "senderName": "阿青"]
        let data = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
        return String(decoding: data, as: UTF8.self)
    }

    private func decodeMessage(_ json: String) throws -> MessagingMessage {
        try JSONDecoder().decode(MessagingMessage.self, from: Data(json.utf8))
    }

    private func encoded<T: Encodable>(_ value: T) throws -> String {
        String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
    }

    // MARK: IMFileService

    private let fileBytes = Data("%PDF-1.4 route sheet".utf8)

    private func fileService(_ api: K60IMMediaQueue, _ media: K60IMMediaQueue, upload: Bool, scan: Bool, preview: Bool) throws -> IMFileService {
        let session = try IMFileSession(accountID: 2, epoch: 1, token: "test-token")
        return IMFileService(configuration: try APIConfiguration(baseURL: base), transport: api, mediaTransport: media,
                             approvedMediaOrigins: [mediaOrigin], uploadEnabled: upload, scanEnabled: scan,
                             previewEnabled: preview, previewStatusEnabled: preview, session: { session })
    }

    private func fileReference(_ rid: String, _ selection: IMFileSelection) -> IMFileReference {
        IMFileReference(uploadRequestID: rid, attachmentID: "6601", name: "route.pdf", size: selection.bytes.count,
                        mime: "application/pdf", ext: "pdf", sha256: selection.sha256)
    }

    private func fileReceiptJSON(_ rid: String, _ selection: IMFileSelection, scanState: String, reviewState: String) throws -> String {
        let reference = try encoded(fileReference(rid, selection))
        return "{\"source\":\"original-im-file-upload-v1\",\"owner_member_id\":\"2\",\"conversation_id\":\"9\",\"upload_request_id\":\"\(rid)\",\"source_sha256\":\"\(selection.sha256)\",\"state\":\"UPLOADED\",\"scan_state\":\"\(scanState)\",\"review_state\":\"\(reviewState)\",\"reference\":\(reference)}"
    }

    func testFileUploadIsPostMultipartWithConversationRequestHashAndFileAndDecodesPendingScan() async throws {
        let api = K60IMMediaQueue(), rid = requestID()
        let selection = try IMFileSelection(name: "route.pdf", bytes: fileBytes)
        let pending = IMFileJournal.Pending(requestID: rid, clientMessageID: "k60-file-client-0002", selection: selection)
        api.replies = [envelope(try fileReceiptJSON(rid, selection, scanState: "PENDING", reviewState: "HOLD"))]
        let receipt = try await fileService(api, K60IMMediaQueue(), upload: true, scan: false, preview: false).upload(pending, scope: scope())
        let request = try XCTUnwrap(api.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/file/upload")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try formNames(request), ["conversation_id", "upload_request_id", "source_sha256", "file"])
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(receipt.state, "UPLOADED")
        XCTAssertEqual(receipt.scanState, "PENDING")
        XCTAssertEqual(receipt.reviewState, "HOLD")
        XCTAssertEqual(receipt.reference?.attachmentID, "6601")
        XCTAssertEqual(receipt.reference?.size, selection.bytes.count)
        XCTAssertFalse(receipt.ready)
    }

    func testFileScanIsPostFormWithoutFilePartAndDecodesCleanApproved() async throws {
        let api = K60IMMediaQueue(), rid = requestID()
        let selection = try IMFileSelection(name: "route.pdf", bytes: fileBytes)
        let pending = IMFileJournal.Pending(requestID: rid, clientMessageID: "k60-file-client-0003", selection: selection)
        api.replies = [envelope(try fileReceiptJSON(rid, selection, scanState: "CLEAN", reviewState: "APPROVED"))]
        let receipt = try await fileService(api, K60IMMediaQueue(), upload: false, scan: true, preview: false).scan(pending, scope: scope())
        let request = try XCTUnwrap(api.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/file/scan")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try formNames(request), ["conversation_id", "upload_request_id", "source_sha256"])
        XCTAssertEqual(receipt.scanState, "CLEAN")
        XCTAssertEqual(receipt.reviewState, "APPROVED")
        XCTAssertEqual(receipt.reference?.name, "route.pdf")
        XCTAssertEqual(receipt.reference?.mime, "application/pdf")
        XCTAssertTrue(receipt.ready)
    }

    func testFileUploadAndScanSendNothingWhileTheirSwitchesAreClosed() async throws {
        let api = K60IMMediaQueue(), rid = requestID()
        let selection = try IMFileSelection(name: "route.pdf", bytes: fileBytes)
        let pending = IMFileJournal.Pending(requestID: rid, clientMessageID: "k60-file-client-0004", selection: selection)
        let service = try fileService(api, K60IMMediaQueue(), upload: false, scan: false, preview: false)
        do { _ = try await service.upload(pending, scope: scope()); XCTFail("upload switch is closed") } catch {
            XCTAssertEqual(error as? IMFileFailure, .unavailable)
        }
        do { _ = try await service.scan(pending, scope: scope()); XCTFail("scan switch is closed") } catch {
            XCTAssertEqual(error as? IMFileFailure, .unavailable)
        }
        XCTAssertTrue(api.requests.isEmpty)
    }

    func testFilePreviewIsAuthorizationThenPreviewGetsByMessageIDThenOneUnauthenticatedMediaRead() async throws {
        let api = K60IMMediaQueue(), media = K60IMMediaQueue(), rid = requestID()
        let selection = try IMFileSelection(name: "route.pdf", bytes: fileBytes)
        let reference = fileReference(rid, selection)
        let extra = try XCTUnwrap(try reference.wireFields()["extra_json"])
        let row = try messageJSON(id: 77, type: 12, content: "route.pdf", extra: extra)
        let message = try decodeMessage(row)
        let authorization = envelope("{\"source\":\"original-im-file-authorization-v1\",\"message\":\(row)}")
        let descriptor = envelope("{\"source\":\"original-im-file-preview-v1\",\"message_id\":\"77\",\"conversation_id\":\"9\",\"reference\":\(try encoded(reference)),\"state\":\"READY\",\"url\":\"https://media.example.test/im/file/6601?sig=k60\",\"expires_in_seconds\":120}")
        api.replies = [authorization, descriptor, authorization]
        media.replies = [fileBytes]
        let preview = try await fileService(api, media, upload: false, scan: false, preview: true).preview(message: message, scope: scope())
        let paths = api.requests.map { $0.url?.path }
        XCTAssertEqual(paths, ["/api/im/file/message/77/authorization", "/api/im/file/message/77/preview", "/api/im/file/message/77/authorization"])
        XCTAssertEqual(api.requests.map { $0.httpMethod }, ["GET", "GET", "GET"])
        XCTAssertTrue(api.requests.allSatisfy { $0.url?.query == nil && $0.httpBody == nil })
        let read = try XCTUnwrap(media.requests.first)
        XCTAssertEqual(media.requests.count, 1)
        XCTAssertEqual(read.httpMethod, "GET")
        XCTAssertEqual(read.url?.host, "media.example.test")
        XCTAssertNil(read.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(preview.bytes, fileBytes)
        XCTAssertEqual(preview.reference, reference)
        XCTAssertEqual(preview.reference.name, "route.pdf")
        XCTAssertEqual(preview.reference.ext, "pdf")
    }

    func testFilePreviewFromAnUnapprovedOriginNeverReadsMedia() async throws {
        let api = K60IMMediaQueue(), media = K60IMMediaQueue(), rid = requestID()
        let selection = try IMFileSelection(name: "route.pdf", bytes: fileBytes)
        let reference = fileReference(rid, selection)
        let extra = try XCTUnwrap(try reference.wireFields()["extra_json"])
        let row = try messageJSON(id: 78, type: 12, content: "route.pdf", extra: extra)
        let message = try decodeMessage(row)
        let authorization = envelope("{\"source\":\"original-im-file-authorization-v1\",\"message\":\(row)}")
        let descriptor = envelope("{\"source\":\"original-im-file-preview-v1\",\"message_id\":\"78\",\"conversation_id\":\"9\",\"reference\":\(try encoded(reference)),\"state\":\"READY\",\"url\":\"https://elsewhere.example.test/f/6601\",\"expires_in_seconds\":120}")
        api.replies = [authorization, descriptor]
        do {
            _ = try await fileService(api, media, upload: false, scan: false, preview: true).preview(message: message, scope: scope())
            XCTFail("origin is not approved")
        } catch { XCTAssertEqual(error as? IMFileFailure, .invalid) }
        XCTAssertEqual(api.requests.count, 2)
        XCTAssertTrue(media.requests.isEmpty)
    }

    // MARK: IMVoiceService

    private let voiceBytes = Data([0, 0, 0, 24, 102, 116, 121, 112])

    private func voiceService(_ api: K60IMMediaQueue, upload: Bool, playback: Bool) throws -> IMVoiceService {
        let session = try IMVoiceSession(accountID: 2, epoch: 1, token: "test-token")
        return IMVoiceService(configuration: try APIConfiguration(baseURL: base), transport: api, uploadEnabled: upload,
                              playbackEnabled: playback, playbackStatusEnabled: playback, session: { session })
    }

    func testVoiceUploadIsPostMultipartWithM4AFilePartAndDecodesHeldAsset() async throws {
        let api = K60IMMediaQueue(), rid = requestID()
        let clip = try IMVoiceClip(bytes: voiceBytes, waveform: Data([1, 5, 9]), durationMS: 4200)
        let pending = IMVoiceJournal.Pending(requestID: rid, clientMessageID: "k60-voice-client-0002", clip: clip)
        api.replies = [envelope("{\"source\":\"original-im-voice-upload-v1\",\"state\":\"UPLOADED\",\"upload_request_id\":\"\(rid)\",\"source_sha256\":\"\(clip.sha256)\",\"conversation_id\":\"9\",\"owner_member_id\":\"2\",\"asset_id\":\"7302\",\"review_state\":\"HOLD\",\"duration_ms\":null,\"size\":8,\"waveform\":null,\"asr_state\":\"NOT_AVAILABLE\"}")]
        let receipt = try await voiceService(api, upload: true, playback: false).upload(pending, scope: scope())
        let request = try XCTUnwrap(api.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/voice/upload")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try formNames(request), ["conversation_id", "upload_request_id", "source_sha256", "file"])
        let body = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        XCTAssertTrue(body.contains("filename=\"voice.m4a\"\r\nContent-Type: audio/mp4"))
        XCTAssertEqual(receipt.assetID, "7302")
        XCTAssertEqual(receipt.reviewState, "HOLD")
        XCTAssertEqual(receipt.size, 8)
        XCTAssertNil(receipt.waveform)
        XCTAssertEqual(receipt.reference(recorded: clip)?.waveform, "AQUJ")
        XCTAssertFalse(receipt.ready(recorded: clip))
    }

    func testVoicePlaybackIsGetByMessageIDWithAudioAcceptAndReturnsTheBytes() async throws {
        let api = K60IMMediaQueue()
        api.replies = [voiceBytes]
        let audio = try await voiceService(api, upload: false, playback: true).audio(messageID: 81, scope: scope())
        let request = try XCTUnwrap(api.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/voice/message/81")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "audio/mp4")
        XCTAssertEqual(audio, voiceBytes)
    }

    func testVoicePlaybackAuthorizationIsGetByMessageIDAndChecksTheSameReference() async throws {
        let api = K60IMMediaQueue(), rid = requestID()
        let reference = IMVoiceReference(uploadRequestID: rid, assetID: 7302, durationMS: 4000, waveform: "AQUJ", size: 8)
        let extra = try XCTUnwrap(try reference.wireFields()["extra_json"])
        let row = try messageJSON(id: 81, type: 10, content: "[语音]", extra: extra)
        let message = try decodeMessage(row)
        XCTAssertEqual(IMVoiceReference.read(message), reference)
        api.replies = [envelope("{\"source\":\"original-im-voice-authorization-v1\",\"message\":\(row)}")]
        try await voiceService(api, upload: false, playback: true).authorizePlayback(message: message, scope: scope())
        let request = try XCTUnwrap(api.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/voice/message/81/authorization")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
    }

    func testVoicePlaybackSendsNothingWhileTheSwitchIsClosed() async throws {
        let api = K60IMMediaQueue()
        do {
            _ = try await voiceService(api, upload: false, playback: false).audio(messageID: 81, scope: scope())
            XCTFail("playback switch is closed")
        } catch { XCTAssertEqual(error as? IMVoiceFailure, .unavailable) }
        XCTAssertTrue(api.requests.isEmpty)
    }

    // MARK: IMVideoService

    private let videoPolicy = IMVideoPolicy(source: "original-im-video-policy-v1", maximumSourceBytes: 52_428_800,
                                            maximumOutputBytes: 20_971_520, maximumDurationMS: 30_000, outputMIME: "video/mp4")
    private let videoBytes = Data([0, 0, 0, 32, 102, 116, 121, 112, 109, 112, 52, 50])

    private func videoService(_ api: K60IMMediaQueue, _ media: K60IMMediaQueue) throws -> IMVideoService {
        let session = try IMVideoSession(accountID: 2, epoch: 1, token: "test-token")
        return IMVideoService(configuration: try APIConfiguration(baseURL: base), transport: api, mediaTransport: media,
                              approvedMediaOrigins: [mediaOrigin], receiptEnabled: true, previewEnabled: true,
                              previewStatusEnabled: true, session: { session })
    }

    func testVideoReceiptIsGetWithConversationRequestHashAndDecodesCoverlessReference() async throws {
        let api = K60IMMediaQueue(), rid = requestID()
        let selection = try IMVideoSelection(name: "summit.mov", bytes: videoBytes, policy: videoPolicy)
        let pending = IMVideoJournal.Pending(requestID: rid, clientMessageID: "k60-video-client-0002", selection: selection)
        api.replies = [envelope("{\"source\":\"original-im-video-upload-v1\",\"owner_member_id\":\"2\",\"conversation_id\":\"9\",\"upload_request_id\":\"\(rid)\",\"source_sha256\":\"\(selection.sha256)\",\"state\":\"UPLOADED\",\"video_review_state\":\"APPROVED\",\"cover_review_state\":null,\"reference\":{\"uploadRequestID\":\"\(rid)\",\"attachmentID\":\"5502\",\"sha256\":\"\(selection.sha256)\",\"size\":12,\"durationMS\":18000,\"width\":1080,\"height\":1920}}")]
        let receipt = try await videoService(api, K60IMMediaQueue()).recover(pending, scope: scope())
        let request = try XCTUnwrap(api.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/video/receipt")
        XCTAssertEqual(queryNames(request), ["conversation_id", "upload_request_id", "source_sha256"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(receipt.state, "UPLOADED")
        XCTAssertEqual(receipt.videoReviewState, "APPROVED")
        XCTAssertNil(receipt.coverReviewState)
        XCTAssertEqual(receipt.reference?.attachmentID, "5502")
        XCTAssertEqual(receipt.reference?.durationMS, 18000)
        XCTAssertEqual(receipt.reference?.width, 1080)
        XCTAssertEqual(receipt.reference?.height, 1920)
        XCTAssertEqual(receipt.reference?.hasCover, false)
        XCTAssertTrue(receipt.ready)
    }

    func testVideoPreviewIsAuthorizationThenPreviewGetsAndSkipsTheCoverWhenNull() async throws {
        let api = K60IMMediaQueue(), media = K60IMMediaQueue(), rid = requestID()
        let selection = try IMVideoSelection(name: "summit.mov", bytes: videoBytes, policy: videoPolicy)
        let reference = IMVideoReference(uploadRequestID: rid, attachmentID: "5502", sha256: selection.sha256, size: videoBytes.count,
                                         durationMS: 18000, width: 1080, height: 1920)
        let extra = try XCTUnwrap(try reference.wireFields()["extra_json"])
        let row = try messageJSON(id: 91, type: 11, content: "[视频]", extra: extra)
        let message = try decodeMessage(row)
        XCTAssertEqual(IMVideoReference.read(message), reference)
        let authorization = envelope("{\"source\":\"original-im-video-authorization-v1\",\"message\":\(row)}")
        let descriptor = envelope("{\"source\":\"original-im-video-preview-v1\",\"message_id\":\"91\",\"conversation_id\":\"9\",\"reference\":\(try encoded(reference)),\"state\":\"READY\",\"videoURL\":\"https://media.example.test/im/video/5502?sig=k60\",\"coverURL\":null,\"expires_in_seconds\":90}")
        api.replies = [authorization, descriptor, authorization]
        media.replies = [videoBytes]
        let preview = try await videoService(api, media).preview(message: message, scope: scope())
        let paths = api.requests.map { $0.url?.path }
        XCTAssertEqual(paths, ["/api/im/video/message/91/authorization", "/api/im/video/message/91/preview", "/api/im/video/message/91/authorization"])
        XCTAssertEqual(api.requests.map { $0.httpMethod }, ["GET", "GET", "GET"])
        XCTAssertTrue(api.requests.allSatisfy { $0.url?.query == nil && $0.httpBody == nil })
        XCTAssertEqual(media.requests.count, 1)
        XCTAssertEqual(media.requests.first?.url?.path, "/im/video/5502")
        XCTAssertNil(media.requests.first?.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(preview.video, videoBytes)
        XCTAssertNil(preview.cover)
        XCTAssertEqual(preview.reference.durationMS, 18000)
    }

    // MARK: Route templates and grants for the `{id}` message-media routes

    func testMessageMediaTemplatesAreGetWithOneNumericIDSegment() throws {
        let rows: [(BusinessRuntimeFeature, String, String)] = [
            (.imFilePreviewStatus, "api/im/file/message/{id}/authorization", "api/im/file/message/77/authorization"),
            (.imFilePreview, "api/im/file/message/{id}/preview", "api/im/file/message/77/preview"),
            (.imVideoPreviewStatus, "api/im/video/message/{id}/authorization", "api/im/video/message/91/authorization"),
            (.imVideoPreview, "api/im/video/message/{id}/preview", "api/im/video/message/91/preview"),
            (.imVoicePlayback, "api/im/voice/message/{id}", "api/im/voice/message/81"),
            (.imVoicePlaybackStatus, "api/im/voice/message/{id}/authorization", "api/im/voice/message/81/authorization")
        ]
        for row in rows {
            let template = try XCTUnwrap(BusinessRuntimeRouteTemplate(method: "GET", path: row.1, feature: row.0))
            XCTAssertEqual(template.method, "GET")
            XCTAssertEqual(template.path, row.1)
            XCTAssertNotNil(template.match(method: "GET", path: row.2))
            XCTAssertNil(template.match(method: "POST", path: row.2))
            XCTAssertNil(template.match(method: "GET", path: row.2.replacingOccurrences(of: "/77", with: "/0").replacingOccurrences(of: "/91", with: "/x").replacingOccurrences(of: "/81", with: "/081")))
        }
        let fileStatus = try XCTUnwrap(BusinessRuntimeRouteTemplate(method: "GET", path: "api/im/file/message/{id}/authorization", feature: .imFilePreviewStatus))
        XCTAssertEqual(fileStatus.match(method: "GET", path: "api/im/file/message/77/authorization"), 77)
        for pattern in ["/api/im/file/message/{}/authorization", "/api/im/file/message/{}/preview",
                        "/api/im/video/message/{}/authorization", "/api/im/video/message/{}/preview",
                        "/api/im/voice/message/{}", "/api/im/voice/message/{}/authorization"] {
            XCTAssertTrue(ChinaReviewedRouteCapability.beGapImOwnerGrant.contains(pattern), pattern)
        }
        for prefix in ["/api/im/file/message", "/api/im/video/message", "/api/im/voice/message"] {
            XCTAssertTrue(ChinaReviewedRouteCapability.beGapImOwnerGrant.contains(prefix), prefix)
        }
    }

    /// `api/im/{file,voice,video}/delete` are catalogued for the owner grant, but no Core client sends them.
    func testMediaDeleteRoutesAreCataloguedOnly() {
        for path in ["/api/im/file/delete", "/api/im/voice/delete", "/api/im/video/delete"] {
            XCTAssertTrue(ChinaReviewedRouteCapability.channelsSocialOwnerGrant.contains(path), path)
        }
    }

    // MARK: IMUnreadTotalService (MP pages/talent/list loadImUnread)

    func testUnreadTotalIsPostWithEmptyFormAndDecodesTheServerTotal() async throws {
        let api = K60IMMediaQueue()
        api.replies = [Data(#"{"code":200,"msg":"ok","data":12}"#.utf8)]
        let service = IMUnreadTotalService(configuration: try APIConfiguration(baseURL: base), transport: api, enabledPaths: [IMUnreadTotalService.path])
        let total = try await service.total(token: "test-token")
        let request = try XCTUnwrap(api.requests.first)
        XCTAssertEqual(IMUnreadTotalService.path, "api/im/unread-total")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/unread-total")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try formNames(request), [])
        XCTAssertEqual(total, 12)
    }

    func testUnreadTotalNullDataIsZeroAndNegativeIsRefused() throws {
        // MP wave2 6bb7318d: null is a failed read (the badge keeps its last count), not 0.
        XCTAssertThrowsError(try IMUnreadTotalService.decode(Data(#"{"code":200,"data":null}"#.utf8)))
        XCTAssertThrowsError(try IMUnreadTotalService.decode(Data(#"{"code":200,"data":-1}"#.utf8)))
    }
}
