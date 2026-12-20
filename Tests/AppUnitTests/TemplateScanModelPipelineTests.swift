import Foundation
import XCTest
@testable import Questify

/// The 显形 model import on synthetic bytes only: GLB → USDZ on device, format and size gates, the local store.
@MainActor final class TemplateScanModelPipelineTests: XCTestCase {
    private let draft = UUID()
    override func tearDown() { TemplateScanModelStore(draftID: draft).clear() }

    private func triangle() throws -> Data {
        let json: [String: Any] = ["asset": ["version": "2.0"], "scene": 0, "scenes": [["nodes": [0]]],
            "nodes": [["mesh": 0]], "meshes": [["primitives": [["attributes": ["POSITION": 0]]]]],
            "buffers": [["byteLength": 36]], "bufferViews": [["buffer": 0, "byteLength": 36]],
            "accessors": [["bufferView": 0, "componentType": 5126, "count": 3, "type": "VEC3", "min": [0,0,0], "max": [1,1,0]]]]
        var chunk = try JSONSerialization.data(withJSONObject: json, options: [.sortedKeys])
        while chunk.count % 4 != 0 { chunk.append(0x20) }
        var output = Data()
        func append(_ value: UInt32) { for shift in [0,8,16,24] { output.append(UInt8((value >> shift) & 255)) } }
        append(0x46546C67); append(2); append(UInt32(28 + chunk.count + 36)); append(UInt32(chunk.count)); append(0x4E4F534A)
        output.append(chunk); append(36); append(0x004E4942)
        for value: Float in [0,0,0, 1,0,0, 0,1,0] { append(value.bitPattern) }
        return output
    }
    private func file(_ name: String, _ data: Data) throws -> URL {
        // QA-220: the upload keeps the source file name, so the fixture lives in a unique folder under its own name.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(name)
        try data.write(to: url)
        return url
    }

    func testGLBIsConvertedToAUSDZThatRealityKitOpens() async throws {
        let candidate = try await TemplateScanModelPipeline.prepare(try file("cat.glb", triangle()), draftID: draft)
        XCTAssertTrue(candidate.converted)
        XCTAssertEqual(candidate.localFile.pathExtension, "usdz")
        XCTAssertTrue(FileManager.default.fileExists(atPath: candidate.localFile.path))
        XCTAssertEqual(candidate.measure.faces, 1)
        XCTAssertEqual(candidate.verdict, .fine)
        XCTAssertEqual(candidate.upload?.name, "cat.glb", "the server stores GLB today, so the original goes up")
        XCTAssertNotNil(TemplateScanModelStore(draftID: draft).existing("usdz"))
    }

    func testWrongTypeAndFakeGLBStopBeforeAnyDecode() async throws {
        do { _ = try await TemplateScanModelPipeline.prepare(try file("cat.obj", Data([1])), draftID: draft); XCTFail() }
        catch { XCTAssertEqual(error as? TemplateScanModelPipeline.Failure, .type) }
        do { _ = try await TemplateScanModelPipeline.prepare(try file("cat.glb", Data("not a model".utf8)), draftID: draft); XCTFail() }
        catch { XCTAssertEqual(error as? TemplateScanModelPipeline.Failure, .notGLB) }
        do { _ = try await TemplateScanModelPipeline.prepare(try file("cat.usdz", Data("PK no".utf8)), draftID: draft); XCTFail() }
        catch { XCTAssertEqual(error as? TemplateScanModelPipeline.Failure, .unreadable) }
    }

    func testIncomingInboxOnlyTakesModelFiles() throws {
        let inbox = TemplateScanIncomingModel.shared
        inbox.discard()
        XCTAssertFalse(inbox.receive(URL(string: "chein://open/x")!))
        XCTAssertFalse(inbox.receive(try file("note.txt", Data([1]))))
        XCTAssertTrue(inbox.receive(try file("cat.usdz", Data([1]))))
        XCTAssertEqual(inbox.take()?.pathExtension, "usdz")
        XCTAssertNil(inbox.pending)
    }
}
