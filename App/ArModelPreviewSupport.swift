import Foundation
import ModelIO
import RealityKit
import SceneKit
import SceneKit.ModelIO
import GLTFKit2
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Turns an imported model into a USDZ (or keeps `.reality`) so RealityKit and Quick Look can preview it
/// before the author publishes. GLB/glTF go through GLTFKit2; OBJ and STL through ModelIO; FBX is uploaded
/// for server conversion when this phone cannot open it.
/// Based on: GLTFKit2 `GLTFSCNSceneSource`, Apple Model I/O, AR Quick Look.
@MainActor enum ArModelPreviewSupport {
    struct Prepared {
        let sourceName: String
        let format: ArModelFormat
        let inspection: ArModelInspection
        let previewFile: URL?
        let sourceData: Data
        let faceCount: Int
    }

    enum Failure: Error {
        case issue(ArModelImportIssue)
        case unreadable
        case tooManyFaces
    }

    static func prepare(fileName: String, data: Data) async throws -> Prepared {
        switch ArModelImportPolicy.inspect(fileName: fileName, data: data) {
        case .failure(let issue): throw Failure.issue(issue)
        case .success(let inspection):
            let preview = try await previewFile(format: inspection.format, data: data)
            var faces = inspection.faceCount ?? 0
            if let preview, let counted = try? await faceCount(preview) {
                faces = max(faces, counted)
            }
            if faces > ArModelImportPolicy.maximumFaces { throw Failure.tooManyFaces }
            return Prepared(sourceName: fileName, format: inspection.format, inspection: inspection,
                            previewFile: preview, sourceData: data, faceCount: faces)
        }
    }

    static func presentQuickLook(_ file: URL) {
        let named = file.deletingLastPathComponent().appendingPathComponent("preview").appendingPathExtension(file.pathExtension)
        try? FileManager.default.removeItem(at: named)
        let shown = (try? FileManager.default.copyItem(at: file, to: named)) == nil ? file : named
        TemplateScanQuickLook.present(shown)
    }

    private static func previewFile(format: ArModelFormat, data: Data) async throws -> URL? {
        switch format {
        case .usdz, .reality:
            return try stage(data, ext: format == .reality ? "reality" : "usdz")
        case .glb:
            let scene = try await glbScene(data)
            return try writeUSDZ(scene)
        case .gltf:
            let staged = try stage(data, ext: "gltf")
            let asset = try GLTFAsset(url: staged)
            guard let scene = GLTFSCNSceneSource(asset: asset).defaultScene else { throw Failure.unreadable }
            return try writeUSDZ(scene)
        case .obj, .stl:
            let staged = try stage(data, ext: format.rawValue)
            return try modelIOUSDZ(staged)
        case .fbx:
            let staged = try stage(data, ext: "fbx")
            return try? modelIOUSDZ(staged)
        }
    }

    /// Player GLB policy caps files at 20 MB. Import allows 50 MB, so a larger GLB still opens here
    /// after the magic check; GLTFKit2 then builds the SceneKit scene used for the USDZ preview.
    private static func glbScene(_ data: Data) async throws -> SCNScene {
        guard data.count >= 12, data.prefix(4) == Data("glTF".utf8) else { throw Failure.unreadable }
        if data.count <= PlayKitGLBPolicy.maximumBytes, let scene = try? await PlayKitGLBDecoder().scene(from: data) {
            return scene
        }
        let staged = try stage(data, ext: "glb")
        let asset = try GLTFAsset(url: staged)
        guard let scene = GLTFSCNSceneSource(asset: asset).defaultScene else { throw Failure.unreadable }
        return scene
    }

    /// Model I/O on this SDK loads OBJ/STL/FBX but cannot export `.usdz`. SceneKit writes the USDZ
    /// that RealityKit and Quick Look preview before publishing.
    private static func modelIOUSDZ(_ source: URL) throws -> URL {
        let asset = MDLAsset(url: source)
        guard asset.count > 0 else { throw Failure.unreadable }
        let scene = SCNScene(mdlAsset: asset)
        guard !scene.rootNode.childNodes.isEmpty else { throw Failure.unreadable }
        return try writeUSDZ(scene)
    }

    private static func writeUSDZ(_ scene: SCNScene) throws -> URL {
        let out = FileManager.default.temporaryDirectory
            .appendingPathComponent("ar-import", isDirectory: true)
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("usdz")
        try FileManager.default.createDirectory(at: out.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard scene.write(to: out, options: nil, delegate: nil, progressHandler: nil),
              ((try? out.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0) > 0 else { throw Failure.unreadable }
        return out
    }

    private static func faceCount(_ file: URL) async throws -> Int {
        let entity = try await PlayKitRealityModel.entity(file: file)
        return PlayKitRealityModel.faceCount(entity)
    }

    private static func stage(_ data: Data, ext: String) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ar-import", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension(ext)
        try data.write(to: url, options: .atomic)
        return url
    }
}
