import XCTest
@testable import QuestifyCore

/// Mirrors chengyinhub-xcx `tests/unit/playkit-scan-ar-contract.test.js` (scanModel normalize / validate cases)
/// and the `advanced-game-config.js` scan rules.
final class TemplateScanARTests: XCTestCase {
    private func scan(_ fields: [String: TemplateAuthoringJSON]) -> [String: TemplateAuthoringJSON] {
        var base: [String: TemplateAuthoringJSON] = ["enabled": .bool(true), "kind": .string("OVERLAY"), "reply": .string(""),
            "overlayUrl": .string("/a.png"), "overlayScale": .number(60), "arMode": .string("NONE"), "xp": .number(0)]
        base.merge(fields) { _, new in new }
        return base
    }

    func testMarkerNeedsReferencePhoto() {
        XCTAssertEqual(TemplateScanAR.issue(scan(["arMode": .string("MARKER"), "markerUrl": .string("")])), .marker)
        XCTAssertNil(TemplateScanAR.issue(scan(["arMode": .string("MARKER"), "markerUrl": .string("/m.jpg")])))
        XCTAssertNil(TemplateScanAR.issue(scan(["arMode": .string("PLANE")])))
        XCTAssertEqual(TemplateScanAR.issue(scan(["arMode": .string("GEO")])), .arMode)
    }

    func testOnlyOverlayCanOpenARAndNormalizeVoidsIt() {
        let raw = scan(["kind": .string("TEXT"), "reply": .string("到了"), "arMode": .string("PLANE")])
        XCTAssertEqual(TemplateScanAR.issue(raw), .arKind)
        let out = TemplateScanAR.normalize(raw)
        XCTAssertEqual(out["arMode"], .string("NONE"))
        XCTAssertNil(TemplateScanAR.issue(out))
    }

    func testModelRules() {
        XCTAssertNil(TemplateScanAR.issue(scan(["arMode": .string("PLANE"), "modelUrl": .string("https://cdn/x/cat.glb?Expires=1&Signature=a")])))
        XCTAssertEqual(TemplateScanAR.issue(scan(["arMode": .string("PLANE"), "modelUrl": .string("https://cdn/x/cat.fbx")])), .modelGLB)
        let off = scan(["arMode": .string("NONE"), "modelUrl": .string("https://cdn/x/cat.glb")])
        XCTAssertEqual(TemplateScanAR.issue(off), .modelNeedsAR)
        XCTAssertNil(TemplateScanAR.normalize(off)["modelUrl"], "关了 AR 就没有三维空间放它，留着会被服务端拒")
    }

    func testNormalizeDefaultsAndDropsBlankMedia() {
        let out = TemplateScanAR.normalize(scan(["kind": .string("BOGUS"), "reply": .string("  hi  "), "overlayScale": .string(""),
            "audioUrl": .string(" "), "imageUrl": .string(""), "markerUrl": .string(""), "arMode": .string("PLANE")]))
        XCTAssertEqual(out["kind"], .string("TEXT"))
        XCTAssertEqual(out["reply"], .string("hi"))
        XCTAssertEqual(out["overlayScale"], .number(60))
        XCTAssertEqual(out["arMode"], .string("NONE"))
        for key in ["audioUrl", "imageUrl", "markerUrl", "modelUrl"] { XCTAssertNil(out[key], key) }
        XCTAssertEqual(out["overlayUrl"], .string("/a.png"))
        let missing = TemplateScanAR.normalize(scan(["arMode": .null]).filter { $0.key != "arMode" })
        XCTAssertEqual(missing["arMode"], .string("NONE"), "缺省就是不开")
    }

    func testValidateOrderAndRanges() {
        XCTAssertEqual(TemplateScanAR.issue(scan(["kind": .string("X")])), .kind)
        XCTAssertEqual(TemplateScanAR.issue(scan(["kind": .string("TEXT")])), .text)
        XCTAssertEqual(TemplateScanAR.issue(scan(["kind": .string("VOICE")])), .voice)
        XCTAssertEqual(TemplateScanAR.issue(scan(["kind": .string("IMAGE")])), .image)
        XCTAssertEqual(TemplateScanAR.issue(scan(["overlayUrl": .string("")])), .overlay)
        XCTAssertEqual(TemplateScanAR.issue(scan(["reply": .string(String(repeating: "字", count: 201))])), .replyLength)
        XCTAssertEqual(TemplateScanAR.issue(scan(["overlayScale": .number(10)])), .scale)
        XCTAssertEqual(TemplateScanAR.issue(scan(["xp": .number(201)])), .xp)
        XCTAssertNil(TemplateScanAR.issue(scan(["kind": .string("NONE"), "overlayUrl": .string("")])))
        XCTAssertNil(TemplateScanAR.issue(["enabled": .bool(false), "kind": .string("X")]))
    }

    func testModelFilePreCheck() {
        XCTAssertNil(TemplateScanAR.checkModelFile(name: "Cat.GLB", size: 1024))
        XCTAssertEqual(TemplateScanAR.checkModelFile(name: "cat.gltf", size: 1024), .type)
        XCTAssertEqual(TemplateScanAR.checkModelFile(name: "glb", size: 1024), .type)
        XCTAssertEqual(TemplateScanAR.checkModelFile(name: "cat.glb", size: 10 * 1024 * 1024 + 1), .oversize)
        XCTAssertNil(TemplateScanAR.checkModelFile(name: "cat.glb", size: 10 * 1024 * 1024))
        XCTAssertNil(TemplateScanAR.checkModelFile(name: "cat.glb", size: nil), "size 未知时放行，交给服务端")
    }

    func testSerializeSendsMiniProgramKeys() throws {
        var draft = TemplateAdvancedDraft(); draft.setCreatorEnabled(.scan, true)
        for (key, value) in ["kind": "OVERLAY", "overlayUrl": "https://cdn.example.com/a.png", "arMode": "PLANE", "modelUrl": "https://cdn.example.com/upload/cat.glb", "markerUrl": ""] {
            draft.set("scan", key, .string(value))
        }
        let object = try JSONSerialization.jsonObject(with: Data(try draft.serialize().utf8)) as? [String: Any]
        let sent = try XCTUnwrap(object?["scan"] as? [String: Any])
        XCTAssertEqual(sent["kind"] as? String, "OVERLAY")
        XCTAssertEqual(sent["arMode"] as? String, "PLANE")
        XCTAssertEqual(sent["modelUrl"] as? String, "https://cdn.example.com/upload/cat.glb")
        XCTAssertEqual(sent["overlayScale"] as? Double, 60)
        XCTAssertNil(sent["markerUrl"])
    }
}

final class TemplateScanMediaUploaderTests: XCTestCase {
    private let uploader = TemplateScanMediaUploader(baseURL: URL(string: "https://test.example.com/")!)
    private let token = "Bearer abc.def.ghi"

    func testModelUploadUsesTheDocumentChannel() throws {
        let request = try uploader.uploadRequest(Data([0x67, 0x6C, 0x54, 0x46]), kind: .model(fileName: "cat.glb"), token: token, boundary: "B")
        XCTAssertEqual(request.url?.absoluteString, "https://test.example.com/api/common/uploadOSS")
        XCTAssertEqual(request.httpMethod, "POST")
        let body = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        XCTAssertTrue(body.contains("name=\"fileType\"\r\n\r\nglb\r\n"))
        XCTAssertTrue(body.contains("name=\"fileName\"\r\n\r\ncat.glb\r\n"))
        XCTAssertTrue(body.contains("filename=\"cat.glb\"\r\nContent-Type: model/gltf-binary"))
        XCTAssertFalse(body.contains("bizType"))
    }

    func testOversizeAndWrongTypeNeverLeave() {
        XCTAssertThrowsError(try uploader.uploadRequest(Data(count: 10 * 1024 * 1024 + 1), kind: .model(fileName: "cat.glb"), token: token)) {
            XCTAssertEqual($0 as? TemplateScanMediaUploader.Failure, .oversize)
        }
        XCTAssertThrowsError(try uploader.uploadRequest(Data([1]), kind: .model(fileName: "cat.obj"), token: token)) {
            XCTAssertEqual($0 as? TemplateScanMediaUploader.Failure, .wrongType)
        }
    }

    func testReplies() throws {
        let held = Data(#"{"code":200,"fileName":"upload/x.glb","assetId":42,"reviewState":"HOLD","reviewReason":null,"url":null}"#.utf8)
        XCTAssertEqual(try TemplateScanMediaUploader.parseUpload(held, status: 200), .reviewing(assetID: "42"))
        let image = Data(#"{"code":200,"url":"http://b.oss-cn-hangzhou.aliyuncs.com/upload/a.png?x=1","assetId":7,"reviewState":"APPROVED"}"#.utf8)
        XCTAssertEqual(try TemplateScanMediaUploader.parseUpload(image, status: 200), .approved(url: "https://b.oss-cn-hangzhou.aliyuncs.com/upload/a.png?x=1"))
        let approved = Data(#"{"code":200,"data":{"assetId":42,"reviewState":"APPROVED","url":"https://cdn.example.com/upload/x.glb?sig=1"}}"#.utf8)
        XCTAssertEqual(try TemplateScanMediaUploader.parseStatus(approved, status: 200, assetID: "42"), .approved(url: "https://cdn.example.com/upload/x.glb?sig=1"))
        let rejected = Data(#"{"code":200,"data":{"assetId":42,"reviewState":"REJECTED","reviewReason":"版权"}}"#.utf8)
        XCTAssertEqual(try TemplateScanMediaUploader.parseStatus(rejected, status: 200, assetID: "42"), .rejected(assetID: "42", reason: "版权"))
        let refused = Data(#"{"code":400,"msg":"音频、视频和模型需登录后提交审核"}"#.utf8)
        XCTAssertThrowsError(try TemplateScanMediaUploader.parseUpload(refused, status: 400)) {
            XCTAssertEqual($0 as? TemplateScanMediaUploader.Failure, .rejected("音频、视频和模型需登录后提交审核"))
        }
    }

    func testStatusRequests() throws {
        XCTAssertEqual(try uploader.statusRequest(assetID: "42", token: token).url?.absoluteString, "https://test.example.com/api/media/asset/42")
        let retry = try uploader.statusRequest(assetID: "42", retry: true, token: token)
        XCTAssertEqual(retry.httpMethod, "POST"); XCTAssertEqual(retry.url?.path, "/api/media/asset/42/retry")
        XCTAssertThrowsError(try uploader.statusRequest(assetID: "../1", token: token))
        XCTAssertThrowsError(try uploader.statusRequest(assetID: "42", token: nil))
    }
}
