import Foundation
import SceneKit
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
        addTeardownBlock { try FileManager.default.removeItem(at: url) }
        return url
    }

    func testGLBIsConvertedToAUSDZThatRealityKitOpens() async throws {
        let original = try triangle()
        let source = try file("cat.glb", original)
        let candidate = try await TemplateScanModelPipeline.prepare(source, draftID: draft)
        XCTAssertTrue(candidate.converted)
        XCTAssertEqual(candidate.localFile.pathExtension, "usdz")
        XCTAssertTrue(FileManager.default.fileExists(atPath: candidate.localFile.path))
        XCTAssertEqual(candidate.measure.faces, 1)
        XCTAssertEqual(candidate.verdict, .fine)
        let upload = try XCTUnwrap(candidate.upload)
        XCTAssertEqual(upload.name, source.lastPathComponent)
        XCTAssertTrue(upload.data == original, "The original GLB, not the USDZ preview, goes to the server.")
        XCTAssertNotNil(TemplateScanModelStore(draftID: draft).existing("usdz"))
        let reopened = try await TemplateScanModelPipeline.faceCount(candidate.localFile)
        XCTAssertEqual(reopened, 1)
    }

    func testExportUsesIndependentNodeTreesWithoutMovingOrRewritingSourceMaterials() throws {
        let scene = SCNScene()
        let geometry = SCNBox(width: 2, height: 2, length: 2, chamferRadius: 0)
        let material = SCNMaterial()
        material.name = "paper"
        geometry.materials = [material]
        let group = SCNNode()
        group.position = SCNVector3(2, 4, -3)
        let nested = SCNNode(geometry: geometry)
        nested.position = SCNVector3(1, 0, 0)
        group.addChildNode(nested)
        let other = SCNNode(geometry: geometry)
        other.position = SCNVector3(7, 2, 1)
        scene.rootNode.addChildNode(group)
        scene.rootNode.addChildNode(other)

        let first = TemplateScanModelPipeline.exportScene(scene)
        let second = TemplateScanModelPipeline.exportScene(scene)
        let prior = try XCTUnwrap(first.rootNode.childNodes.first)
        let holder = try XCTUnwrap(second.rootNode.childNodes.first)
        XCTAssertFalse(prior === holder)
        XCTAssertTrue(holder.parent === second.rootNode)
        XCTAssertEqual(holder.childNodes.count, 2)
        let copy = try XCTUnwrap(holder.childNodes.first)
        let leaf = try XCTUnwrap(copy.childNodes.first)
        XCTAssertFalse(copy === group || copy === prior.childNodes.first)
        XCTAssertFalse(leaf === nested || holder.childNodes.last === other)
        XCTAssertTrue(copy.parent === holder && leaf.parent === copy)
        XCTAssertEqual(leaf.position.x, 1)
        XCTAssertEqual(leaf.geometry?.firstMaterial?.name, "paper")
        XCTAssertEqual(holder.position.x, -5, accuracy: 0.001)
        XCTAssertEqual(holder.position.y, -1, accuracy: 0.001)
        XCTAssertEqual(holder.position.z, 1, accuracy: 0.001)
        XCTAssertEqual(scene.rootNode.childNodes.count, 2)
        XCTAssertTrue(group.parent === scene.rootNode && other.parent === scene.rootNode)
        XCTAssertTrue(nested.parent === group)
        XCTAssertTrue(nested.geometry === geometry && other.geometry === geometry)
        XCTAssertTrue(geometry.firstMaterial === material)
        XCTAssertEqual(material.name, "paper")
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
