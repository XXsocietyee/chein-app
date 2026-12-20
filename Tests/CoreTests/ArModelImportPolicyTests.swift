import XCTest
@testable import QuestifyCore

final class ArModelImportPolicyTests: XCTestCase {
    func testOBJCubeIsWithinBudget() throws {
        let data = Data(ArModelSample.cubeOBJ.utf8)
        let inspection = try ArModelImportPolicy.inspect(fileName: "cube.obj", data: data).get()
        XCTAssertEqual(inspection.format, .obj)
        XCTAssertEqual(inspection.faceCount, 12)
        XCTAssertTrue(inspection.needsServerConversion)
        XCTAssertTrue(ArModelFormat.obj.previewOnDevice)
        XCTAssertFalse(ArModelFormat.fbx.previewOnDevice)
    }

    func testLimitsAndFormats() {
        XCTAssertEqual(ArModelImportPolicy.maximumBytes, 50 * 1024 * 1024)
        XCTAssertEqual(ArModelImportPolicy.maximumFaces, 300_000)
        XCTAssertEqual(ArModelFormat.parse(fileName: "hero.USDZ"), .usdz)
        XCTAssertEqual(ArModelFormat.parse(fileName: "scene.reality"), .reality)
        XCTAssertEqual(ArModelImportPolicy.inspect(fileName: "hero.blend", data: Data([1, 2, 3])).failure, .unsupportedFormat)
        XCTAssertEqual(ArModelImportPolicy.inspect(fileName: "hero.obj", data: Data(count: ArModelImportPolicy.maximumBytes + 1)).failure, .fileTooLarge)
    }

    func testGLTFExternalBuffersAreRefused() {
        let json = #"{"asset":{"version":"2.0"},"buffers":[{"uri":"mesh.bin","byteLength":4}],"meshes":[]}"#
        XCTAssertEqual(ArModelImportPolicy.inspect(fileName: "hero.gltf", data: Data(json.utf8)).failure, .externalResources)
    }

    func testEmbeddedGLTFCountsFaces() throws {
        let json = #"{"asset":{"version":"2.0"},"buffers":[{"uri":"data:application/octet-stream;base64,AAAA","byteLength":3}],"accessors":[{"count":3}],"meshes":[{"primitives":[{"attributes":{"POSITION":0}}]}]}"#
        let inspection = try ArModelImportPolicy.inspect(fileName: "tri.gltf", data: Data(json.utf8)).get()
        XCTAssertEqual(inspection.faceCount, 1)
        XCTAssertTrue(inspection.faceCountVerified)
    }

    func testGrantKeysAdmitImportRoutes() {
        XCTAssertTrue(ChinaReviewedRouteCapability.arModelOwnerGrant.contains("/api/ar-model/imports"))
        XCTAssertEqual(
            ChinaReviewedRouteCapability.arModelGrantKey("/api/ar-model/imports/imp_01/variants/IOS"),
            "/api/ar-model/imports/{}/variants/{}")
        XCTAssertTrue(ChinaReviewedRouteCapability.externalGameOwnerGrant.contains("/api/external-game/submissions/link"))
        XCTAssertTrue(ChinaReviewedRouteCapability.externalGameOwnerGrant.contains("/api/external-game/kinds"))
        XCTAssertTrue(ChinaReviewedRouteCapability.isBackendMissing("/api/external-game/kinds"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/external-game/kinds"))
    }

    func testTestHostAdmitsGamesAndARImportRoutes() {
        defer { TestHostOnlyRouteAdmission.testHostActive = false }
        TestHostOnlyRouteAdmission.testHostActive = true
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/external-game/kinds"))
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/external-game/submissions/link"))
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/ar-model/imports"))
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/ar-model/imports/imp_01"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/pay/create"))
    }
}

private extension Result where Failure == ArModelImportIssue {
    var failure: ArModelImportIssue? {
        if case .failure(let issue) = self { return issue }
        return nil
    }
}
